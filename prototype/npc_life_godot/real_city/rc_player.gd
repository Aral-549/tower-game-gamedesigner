extends CharacterBody3D
## (real_city copy of scripts/player.gd: walkable limits and roof heights come from the real city)
## Walk / run / drive a car / fly a flying car. E enters or leaves the nearest player vehicle.
const Character := preload("res://scripts/character.gd")
const Veh := preload("res://scripts/vehicles.gd")
const CW := preload("res://real_city/city_src/city_world.gd")
const Npc := preload("res://real_city/rc_npc.gd")

var mgr
var city
var traffic
var rig
var mode := "foot"            # foot | car | fly
var car: Node3D
var flyer: Node3D
var cam_yaw := 0.0
var yaw := 0.0
var speed := 0.0
var vspeed := 0.0
var car_v := 0.0
var car_yaw := 0.0
var fly_v := 0.0
var fly_yaw := 0.0
var fly_pitch := 0.0
var fly_bank := 0.0
var auto := {}                # scripted input override (tests, screenshots)
var _screech_t := 0.0
var hits := 0
var obstacle: NavigationObstacle3D

func setup(m, c, t) -> void:
	mgr = m
	city = c
	traffic = t
	_make_actions()
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.7
	cs.name = "CollisionShape3D"
	cs.shape = cap
	cs.position.y = 0.85
	add_child(cs)
	rig = Character.new()
	add_child(rig)
	rig.setup(false, Color(0.2, 0.95, 1.0), 0.956)   # 1.75 m, the height the city uses
	floor_snap_length = 0.35
	floor_max_angle = deg_to_rad(60)
	obstacle = NavigationObstacle3D.new()
	obstacle.radius = 0.5
	obstacle.avoidance_enabled = true
	add_child(obstacle)
	car = Veh.make_car(Color(0.1, 0.8, 0.9))
	add_child(car)
	car.top_level = true
	flyer = Veh.make_flyer("car", Color(0.95, 0.3, 0.7))
	add_child(flyer)
	flyer.top_level = true

func _make_actions() -> void:
	var map := {"move_fwd": KEY_W, "move_back": KEY_S, "move_left": KEY_A, "move_right": KEY_D, "run": KEY_SHIFT,
		"interact": KEY_E, "noise": KEY_F, "up": KEY_SPACE, "down": KEY_C, "cam_l": KEY_LEFT, "cam_r": KEY_RIGHT}
	for a in map:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
			var ev := InputEventKey.new()
			ev.physical_keycode = map[a]
			InputMap.action_add_event(a, ev)

func inp(a: String) -> float:
	if auto.has(a):
		return float(auto[a])
	return Input.get_action_strength(a)

func place_vehicles(car_pos: Vector3, car_yaw0: float, fly_pos: Vector3) -> void:
	car.global_position = car_pos
	car_yaw = car_yaw0
	car.rotation.y = car_yaw
	flyer.global_position = fly_pos
	fly_yaw = 0.0

func pos() -> Vector3:
	match mode:
		"car": return car.global_position
		"fly": return flyer.global_position
	return global_position

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		cam_yaw -= ev.relative.x * 0.003
	if ev is InputEventMouseButton and ev.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func tick(dt: float) -> void:
	cam_yaw += (inp("cam_l") - inp("cam_r")) * 1.8 * dt
	if Input.is_action_just_pressed("interact") or auto.get("interact_once", false):
		auto.erase("interact_once")
		_interact()
	if Input.is_action_just_pressed("noise") or auto.get("noise_once", false):
		auto.erase("noise_once")
		mgr.danger(pos(), 22.0)
	match mode:
		"foot": _foot(dt)
		"car": _drive(dt)
		"fly": _fly(dt)
	mgr.player_pos = pos()
	mgr.player_on_foot = mode != "fly"
	if not mgr.lock_focus:
		mgr.focus = pos()
	traffic.focus = pos()

func _interact() -> void:
	if mode == "foot":
		var dc := global_position.distance_to(car.global_position)
		var df := global_position.distance_to(flyer.global_position)
		if dc < 5.0 and dc <= df:
			mode = "car"
		elif df < 6.0:
			mode = "fly"
			fly_yaw = flyer.rotation.y
		if mode != "foot":
			rig.visible = false
			$CollisionShape3D.disabled = true
	else:
		var v: Node3D = car if mode == "car" else flyer
		var out := Vector3(cos(v.rotation.y), 0, -sin(v.rotation.y)) * 2.6   # left side of the vehicle
		var np: Vector3 = city.nav_point(v.global_position + out)
		if mode == "fly" and v.global_position.y > 3.0:
			return
		global_position = np + Vector3(0, 0.2, 0)
		mode = "foot"
		rig.visible = true
		$CollisionShape3D.disabled = false
		velocity = Vector3.ZERO
		speed = 0.0

func _foot(dt: float) -> void:
	var f := Vector3(-sin(cam_yaw), 0, -cos(cam_yaw))
	var r := Vector3(cos(cam_yaw), 0, -sin(cam_yaw))
	var dirv := f * (inp("move_fwd") - inp("move_back")) + r * (inp("move_right") - inp("move_left"))
	var target := 0.0
	if dirv.length() > 0.1:
		dirv = dirv.normalized()
		target = 4.6 if inp("run") > 0.5 else 1.7
		var ty := atan2(dirv.x, dirv.z)
		yaw += clampf(wrapf(ty - yaw, -PI, PI), -9.0 * dt, 9.0 * dt)
	speed = move_toward(speed, target, (6.0 if target > speed else 8.0) * dt)
	var hv := Vector3(sin(yaw), 0, cos(yaw)) * speed
	var nxp := global_position + hv * dt
	if not CW.walkable(nxp.x, nxp.z):
		if CW.walkable(nxp.x, global_position.z):
			hv.z = 0.0
		elif CW.walkable(global_position.x, nxp.z):
			hv.x = 0.0
		else:
			hv = Vector3.ZERO
	velocity.x = hv.x
	velocity.z = hv.z
	velocity.y = velocity.y - 20.0 * dt if not is_on_floor() else -1.0
	var prev := global_position
	move_and_slide()
	# same guarantee as the pedestrians: never inside a solid, benches and counters are solid too
	var gp := global_position
	var fp: Vector3 = Npc.furn_push(city, gp)
	gp = Vector3(fp.x, gp.y, fp.z)
	if city.dist_to_solid(Vector2(gp.x, gp.z)) <= 0.1:
		gp = Vector3(prev.x, gp.y, prev.z)
		speed = 0.0
	global_position = gp
	rig.rotation.y = yaw
	rig.set_speed(speed / 0.956)
	rig.advance(dt)
	obstacle.velocity = hv

func _drive(dt: float) -> void:
	var thr := inp("move_fwd") - inp("move_back")
	var acc := 7.0 if thr > 0.0 else 9.0
	var vmax := 20.0
	if thr != 0.0:
		car_v = move_toward(car_v, thr * (vmax if thr > 0 else 6.0), acc * dt)
	else:
		car_v = move_toward(car_v, 0.0, 4.0 * dt)
	var steer := (inp("move_left") - inp("move_right"))
	car_yaw += steer * clampf(absf(car_v) / 6.0, 0.0, 1.0) * 1.6 * dt * signf(car_v)
	var d := Vector3(sin(car_yaw), 0, cos(car_yaw))
	var np: Vector3 = car.global_position + d * car_v * dt
	if city.in_building(np, 1.4) or not CW.walkable(np.x, np.z):
		car_v = -car_v * 0.25
	else:
		car.global_position = np
	for o in traffic.cars:
		var dd: Vector3 = o.pos - car.global_position
		if dd.length() < 2.6 and dd.dot(d * signf(car_v + 0.001)) > 0.0:
			car_v *= 0.5
	car.rotation.y = car_yaw
	# pedestrians: run-over check (they flinch and flee) + engine noise warns people ahead
	_screech_t -= dt
	if absf(car_v) > 5.0 and _screech_t <= 0.0:
		_screech_t = 1.0
		mgr.danger(car.global_position + d * 6.0, 9.0)
	if absf(car_v) > 3.0:
		for n in mgr.npcs:
			if n.visible and n.position.distance_squared_to(car.global_position) < 2.5:
				hits += 1
				n.react(car.global_position, 0.0)
				mgr.danger(n.position, 8.0)
	global_position = car.global_position
	obstacle.velocity = d * car_v

func _fly(dt: float) -> void:
	var thr := inp("move_fwd") - inp("move_back")
	fly_v = move_toward(fly_v, thr * 28.0 if thr != 0.0 else 0.0, 9.0 * dt if thr != 0.0 else 4.0 * dt)
	var steer := inp("move_left") - inp("move_right")
	fly_yaw += steer * 1.1 * dt
	fly_bank = lerpf(fly_bank, steer * 0.5 * clampf(fly_v / 10.0, 0.0, 1.0), minf(dt * 3.0, 1.0))
	var vert := inp("up") - inp("down")
	vspeed = move_toward(vspeed, vert * 9.0, 14.0 * dt)
	fly_pitch = lerpf(fly_pitch, -clampf(vspeed / 30.0, -0.3, 0.3) - clampf(fly_v / 28.0, 0.0, 1.0) * 0.12, minf(dt * 3.0, 1.0))
	var d := Vector3(sin(fly_yaw), 0, cos(fly_yaw))
	var p: Vector3 = flyer.global_position + d * fly_v * dt + Vector3(0, vspeed * dt, 0)
	var floor_y: float = maxf(city.roof_at(p) + 1.5, 0.9 if city.on_road(p) else 1.0)
	if city.roof_at(p) > 0.0 and p.y < city.roof_at(p) + 1.5:
		# above a roof: cannot sink into it; flying into the wall is blocked
		if flyer.global_position.y < city.roof_at(p):
			p = flyer.global_position
			fly_v *= 0.2
	p.y = maxf(p.y, floor_y if city.roof_at(p) > 0.0 else 0.9)
	flyer.global_position = p
	flyer.basis = Basis(Vector3.UP, fly_yaw) * Basis(Vector3.RIGHT, fly_pitch) * Basis(Vector3.FORWARD, fly_bank)
	global_position = p

func cam_target() -> Vector3:
	return pos()

func cam_params() -> Array:
	match mode:
		"car": return [9.0, 3.8, car_yaw]
		"fly": return [15.0, 5.0, fly_yaw]
	return [5.5, 2.6, 0.0]
