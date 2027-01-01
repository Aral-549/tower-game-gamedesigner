extends CharacterBody3D
## The hero on foot: eased walk and run, slides on road ice, vaults low walls, hops, leaves footprints.
## Rules (contract living_city_slice_v1 cases 1-6): one action at a time, never ends inside a wall.
const Character := preload("res://living/sim/scripts/character.gd")
const Outfit := preload("res://living/outfit.gd")
const Gait := preload("res://living/gait.gd")
const Npc := preload("res://living/sim/real_city/rc_npc.gd")
const WALK := 2.7
const RUN := 7.2
const RADIUS := 0.32
const FLOOR := -0.02                  # where the body origin rests on the city's hidden floor
const HEIGHT_SCALE := 0.956          # 1.75 m, the height the city uses

signal footstep(pos: Vector3, yaw: float, left: bool)
signal sliding(pos: Vector3, vel: Vector3)

var city
var traffic
var rig
var vel := Vector3.ZERO              # ground velocity
var yaw := 0.0
var act := ""                        # "" | vault | hop
var act_t := 0.0
var act_len := 0.0
var from := Vector3.ZERO
var to := Vector3.ZERO
var arc := 0.0
var slide_t := 0.0
var step_acc := 0.0
var left := false
var auto = null                      # scripted input for checks: {move: Vector2, run: bool, jump: bool}
var jump_was := false
var early := 0.0                     # a jump pressed just before the last one ended is kept this long
var on_ice := false
var spawn := Vector3.ZERO
var lean := 0.0
var pace := 0.0                      # true ground speed, lightly smoothed: what the legs follow

func setup(c, t, mat: Material) -> void:
	city = c
	traffic = t
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = RADIUS
	cap.height = 1.7
	cs.shape = cap
	cs.position.y = 0.87
	add_child(cs)
	floor_snap_length = 0.35
	floor_max_angle = deg_to_rad(50)
	rig = make_rig(mat)
	add_child(rig)

static func make_rig(mat: Material) -> Node3D:
	var r = Character.new()
	r.setup(false, Color.WHITE, HEIGHT_SCALE)
	var lib: AnimationLibrary = Character.get_lib()
	var u: Node = Character.GLB_U2.instantiate()
	var p: AnimationPlayer = u.get_node("AnimationPlayer")
	for n in ["ClimbUp_1m", "NinjaJump_Start", "NinjaJump_Idle", "Slide"]:
		if not lib.has_animation(n):
			lib.add_animation(n, p.get_animation(n))
	u.free()
	if not lib.has_animation("Fixing_Kneeling"):
		var m: Node = Character.GLB_M.instantiate()
		lib.add_animation("Fixing_Kneeling", m.get_node("AnimationPlayer").get_animation("Fixing_Kneeling"))
		m.free()
	var sm: AnimationNodeStateMachine = r.tree.tree_root
	Gait.setup(r)
	for pair in [["Vault", "ClimbUp_1m"], ["Hop", "NinjaJump_Idle"]]:
		sm.add_node(pair[0], r._anim(pair[1]))
		r._tr(sm, "Move", pair[0], false, 0.08)
		r._tr(sm, pair[0], "Move", false, 0.14)
	sm.add_node("Kneel", r._anim("Fixing_Kneeling"))
	r._tr(sm, "Move", "Kneel", false, 0.25)
	r._tr(sm, "Kneel", "Move", false, 0.30)
	r.mesh.mesh = Outfit.hero()
	r.mesh.material_override = mat
	r.model.scale *= Vector3(0.92, 1.0, 0.92)
	return r

static func drive(r, v: float, dt: float) -> Dictionary:
	var g := Gait.drive(r, v)
	r.advance(dt)
	return g

## the drawn ground is not the hidden floor: snow, roads and bridges have their own heights
func _stand(lift: float, dt: float) -> void:
	rig.position.y = lerpf(rig.position.y, city.ground_y(position) - FLOOR + lift, minf(dt * 16.0, 1.0))

func _input_state() -> Dictionary:
	if auto != null:
		return auto
	var m := Vector2.ZERO
	for k in [[KEY_A, -1, 0], [KEY_LEFT, -1, 0], [KEY_D, 1, 0], [KEY_RIGHT, 1, 0], [KEY_W, 0, -1], [KEY_UP, 0, -1], [KEY_S, 0, 1], [KEY_DOWN, 0, 1]]:
		if Input.is_physical_key_pressed(k[0]):
			m += Vector2(k[1], k[2])
	return {"move": m.clamp(-Vector2.ONE, Vector2.ONE), "run": Input.is_physical_key_pressed(KEY_SHIFT), "jump": Input.is_physical_key_pressed(KEY_SPACE)}

func _road_ice(p: Vector3) -> bool:
	for r in CityWorld.roads:
		if CityWorld._seg_dist(Vector2(p.x, p.z), r[0], r[1]) < r[2] - 0.2:
			return true
	return false

func _free_at(p: Vector3) -> bool:
	if not CityWorld.walkable(p.x, p.z):
		return false
	var q := PhysicsShapeQueryParameters3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = RADIUS + 0.03
	cap.height = 1.6
	q.shape = cap
	q.transform = Transform3D(Basis(), p + Vector3(0, 1.0, 0))
	q.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

## the nearest clear standing place to p (some of the city's door points lie partly inside a wall)
func clear_spot(p: Vector3) -> Vector3:
	if _free_at(p):
		return p
	for r in [0.4, 0.8, 1.2, 1.7, 2.3, 3.0, 4.0]:
		for k in 16:
			var q: Vector3 = p + Vector3(cos(TAU * k / 16.0), 0, sin(TAU * k / 16.0)) * r
			if _free_at(q):
				return q
	return spawn

func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b)
	q.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q)

func _try_jump(dir: Vector3) -> void:
	var p := position
	var hit := _ray(p + Vector3(0, 0.45, 0), p + Vector3(0, 0.45, 0) + dir * 1.5)
	if not hit.is_empty() and hit["position"].y >= 0.0:
		var above := _ray(p + Vector3(0, 1.35, 0), p + Vector3(0, 1.35, 0) + dir * 3.0)
		if above.is_empty():
			var d0: float = Vector2(hit["position"].x - p.x, hit["position"].z - p.z).length()
			for extra in [1.15, 1.5, 2.0, 2.6]:
				var land: Vector3 = p + dir * (d0 + extra)
				land.y = p.y
				if _free_at(land):
					_begin("Vault", "vault", land, 0.52, 0.72)
					return
	var fwd := dir * clampf(vel.length() * 0.42, 0.0, 2.4)
	var goal := p
	for k in [1.0, 0.7, 0.4, 0.0]:
		var g: Vector3 = p + fwd * k
		if k == 0.0 or (_free_at(g) and _ray(p + Vector3(0, 0.6, 0), g + Vector3(0, 0.6, 0) + dir * 0.3).is_empty()):
			goal = g
			break
	_begin("Hop", "hop", goal, 0.42, 0.55)

func _begin(state: String, kind: String, land: Vector3, secs: float, height: float) -> void:
	act = kind
	act_t = 0.0
	act_len = secs
	from = position
	to = land
	arc = height
	rig.go(state)

func tick(dt: float) -> void:
	var i := _input_state()
	var b := CityWorld.cam_basis()
	var fwd := Vector3(-b.z.x, 0, -b.z.z).normalized()
	var right := Vector3(b.x.x, 0, b.x.z).normalized()
	var mv: Vector2 = i["move"]
	var want := (right * mv.x - fwd * mv.y).limit_length(1.0)
	var pressed: bool = i["jump"] and not jump_was
	jump_was = i["jump"]
	early = 0.15 if pressed else maxf(early - dt, 0.0)
	if act != "":
		act_t += dt
		var t := minf(act_t / act_len, 1.0)
		position = from.lerp(to, t)
		position.y = lerpf(from.y, to.y, t) + sin(t * PI) * arc
		_stand(drive(rig, vel.length(), dt)["lift"], dt)
		if t >= 1.0:
			act = ""
			position = to
			rig.go("Move")
			footstep.emit(position, yaw, true)
			footstep.emit(position, yaw, false)
		return
	var facing := Vector3(sin(yaw), 0, cos(yaw))
	if pressed or early > 0.0:
		early = 0.0
		_try_jump(want.normalized() if want.length() > 0.2 else facing)
		if act != "":
			var d := to - from
			if Vector2(d.x, d.z).length() > 0.3:
				yaw = atan2(d.x, d.z)
			return
	on_ice = _road_ice(position)
	var top := RUN if i["run"] else WALK
	var target := want * top
	var sp := vel.length()
	var acc := 18.0 if target.length() > sp else 22.0
	var turning := sp > 4.4 and target.length() > 0.5 and vel.normalized().dot(target.normalized()) < 0.72
	var braking := sp > 5.0 and target.length() < 0.5
	if on_ice and (turning or braking):
		slide_t = 0.28
	if slide_t > 0.0:
		slide_t -= dt
		acc = 13.0
		sliding.emit(position, vel)
	vel = vel.move_toward(target, acc * dt)
	var nx := position + vel * dt
	if not CityWorld.walkable(nx.x, nx.z):
		if CityWorld.walkable(nx.x, position.z):
			vel.z = 0.0
		elif CityWorld.walkable(position.x, nx.z):
			vel.x = 0.0
		else:
			vel = Vector3.ZERO
	var before := position
	velocity = Vector3(vel.x, velocity.y - 20.0 * dt, vel.z)
	move_and_slide()
	if is_on_floor():
		velocity.y = 0.0
	position = Npc.furn_push(city, position)
	_dodge_cars()
	if position.y < -6.0 or not position.is_finite():
		position = spawn
		vel = Vector3.ZERO
	var moved := (position - before)
	moved.y = 0.0
	var real := moved.length() / dt
	if real < sp * 0.5:                 # pushed against a wall: stop running on the spot
		vel = vel.limit_length(maxf(real + 1.2, 0.0))
	if want.length() > 0.1:
		var ty := atan2(want.x, want.z)
		var dy := wrapf(ty - yaw, -PI, PI)
		yaw += clampf(dy, -13.0 * dt, 13.0 * dt)
		lean = lerpf(lean, clampf(-dy * 0.25, -0.22, 0.22) * minf(sp / RUN, 1.0), minf(dt * 9.0, 1.0))
	else:
		lean = lerpf(lean, 0.0, minf(dt * 9.0, 1.0))
	rig.rotation = Vector3(0.0, yaw, lean)
	pace = lerpf(pace, minf(real, RUN + 0.5), minf(dt * 14.0, 1.0))
	var gait := drive(rig, pace, dt)
	_stand(gait["lift"], dt)
	step_acc += moved.length()
	if step_acc > gait["step"]:
		step_acc = 0.0
		left = not left
		footstep.emit(position, yaw, left)

## skiffs that are down at the kerb are solid; the ones overhead are not in the way
func _dodge_cars() -> void:
	for c in traffic.cars:
		var rel: Vector3 = position - c.pos
		if absf(rel.x) > 3.5 or absf(rel.z) > 3.5 or traffic.alt(c) > 1.9:
			continue
		var h: Vector3 = c.heading
		var r := Vector3(-h.z, 0, h.x)
		var lz := rel.dot(h)
		var lx := rel.dot(r)
		var ez := 2.25 + RADIUS - absf(lz)
		var ex := 1.40 + RADIUS - absf(lx)
		if ex > 0.0 and ez > 0.0:
			var push: Vector3 = r * ex * signf(lx if lx != 0.0 else 1.0) if ex < ez else h * ez * signf(lz if lz != 0.0 else 1.0)
			if test_move(global_transform, push):
				push = -push.normalized() * 0.0
			position += push
