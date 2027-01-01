extends Node3D
## Street heaters: dead at first, lit by the hero for good; a whole district lit warms its street lamps too.
## Contract: contracts/heaters_v1.md. Points and the save file belong to play.gd.
const Mats := preload("res://living/mats.gd")
const Npc := preload("res://living/sim/real_city/rc_npc.gd")
const SPOTS := "res://living/heaters.json"
const NAMES := {"tower_core": "Tower Core", "amber_midtown": "Amber Midtown", "upper_terraces": "Upper Terraces",
	"steam_seam": "Steam Seam", "rust_brooklyn": "Rust Brooklyn", "dead_queens_frozen_bay": "Dead Queens"}
const REACH := 1.9
const KNEEL := 1.6                  # seconds until the hero may walk again
const CATCH := 1.0                  # when it starts to burn
const POOL := 15.0                  # width of the warm light on the ground
const LIGHTS := 6                   # as in paint.gdshaderinc
const PUFFS := 4

var g                               # living_city
var list: Array = []                # {id, area, pos, face, stand, lit, warm, mat}
var beam_mat: StandardMaterial3D
var near = null                     # the dead heater in reach
var busy := false
var t := 0.0
var now_lit = null                  # the one being lit
var from := Vector3.ZERO
var caught := false
var lamps: Array = []               # {area, pos, wait}: street lamps
var show_t := -1.0                  # seconds until the painting of the warm district; < 0 = none to come
var show_after := false            # Moth speaks when it is over
var warm_t := {}                    # area -> seconds since it became warm
var pools: MultiMesh
var lamp_pools: MultiMesh
var steam: MultiMesh
var sparks: CPUParticles3D
var goal = null                     # where Moth points
var goal_t := 0.0
var pulse := 0.0
var warm_spots: Array = []          # {pos, face (the point to look at), who, left}
var visit_t := 0.0
var extra: Array = []               # other warm lights, from missions.gd: [pos, strength]

func setup(game) -> void:
	g = game
	var js = JSON.parse_string(FileAccess.get_file_as_string(SPOTS))
	var mesh := _mesh()
	var core := _core()
	Npc._furn_build(g.city)
	var saved: Array = g.play.data["heaters"]
	for s in js if js is Array else []:
		var p := Vector2(s["x"], s["z"])
		var face := Vector3(sin(s["yaw"]), 0, cos(s["yaw"]))
		var h := {"id": s["id"], "area": s["area"], "face": face, "lit": saved.has(s["id"]), "warm": 0.0}
		h["pos"] = Vector3(p.x, g.city.ground_y(Vector3(p.x, 0, p.y)), p.y)
		h["stand"] = Vector3(p.x, 0, p.y) + face * 0.80
		var n := Node3D.new()
		n.position = h["pos"]
		n.rotation.y = s["yaw"]
		add_child(n)
		var body := MeshInstance3D.new()
		body.mesh = mesh
		body.material_override = g.toon
		body.set_instance_shader_parameter("frost", 0.7)
		n.add_child(body)
		h["body"] = body
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		h["mat"] = m
		var hot := MeshInstance3D.new()
		hot.mesh = core
		hot.material_override = m
		n.add_child(hot)
		# solid for people and the hero, the way benches are
		var k := Vector2i(floori(p.x / 8.0), floori(p.y / 8.0))
		if not Npc._furn.has(k):
			Npc._furn[k] = []
		Npc._furn[k].append({"c": p, "ax": Vector2(face.z, -face.x), "hx": 0.62, "hz": 0.17})
		h["beam"] = _beam(n)
		if h["lit"]:
			h["warm"] = 1.0
			_warm_place(h)
		list.append(h)
	_lamps()
	pools = g._mm(maxi(list.size(), 1), _quad(), g.mark_mat)
	lamp_pools = g._mm(maxi(lamps.size(), 1), _quad(), g.mark_mat)
	for k in lamps.size():
		lamp_pools.set_instance_custom_data(k, Color(4, 0, 0, 0))
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://living/steam.gdshader")
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	steam = g._mm(maxi(list.size() * PUFFS, 1), q, sm)
	for k in list.size() * PUFFS:
		steam.set_instance_custom_data(k, Color(fposmod(float(k % PUFFS) / PUFFS + k * 0.137, 1.0), 0.30, 0, 0))
	for k in list.size():
		if list[k]["lit"]:
			_show_steam(k)
	for a in NAMES:
		if _count(a) == 4:
			warm_t[a] = 1e3
			_order_lamps(a, Vector3.ZERO)
	_sparks()
	g._log({"stage": "heaters", "count": list.size(), "lit": list.filter(func(h): return h["lit"]).size(), "warm_districts": warm_t.keys(), "lamps": lamps.size()})

# ================================================================= how it looks
func _quad() -> PlaneMesh:
	var q := PlaneMesh.new()
	q.size = Vector2.ONE
	return q

## an old cast-iron radiator with a battery box: the big brother of the one in the workshop
func _mesh() -> ArrayMesh:
	var b = g.Veh.MB.new()
	var iron := Color(0.36, 0.30, 0.31, 0.0)
	var dark := Color(0.17, 0.16, 0.21, 0.0)
	var copper := Color(0.72, 0.36, 0.15, 0.0)
	b.code = Mats.code(Mats.MACHINE, 0.9)
	for k in 6:
		b.box(Vector3(-0.50 + k * 0.20, 0.60, 0.0), Vector3(0.065, 0.86, 0.24), iron, 0.015)
	b.box(Vector3(0, 1.08, 0), Vector3(1.14, 0.09, 0.32), iron, 0.03)
	b.box(Vector3(0, 0.13, 0), Vector3(1.14, 0.09, 0.32), dark)
	for x in [-0.48, 0.48]:
		b.box(Vector3(x, 0.05, 0), Vector3(0.10, 0.10, 0.34), dark)
	b.code = Mats.code(Mats.HULL, 0.8)
	b.box(Vector3(0.66, 0.44, 0.0), Vector3(0.20, 0.50, 0.28), copper, 0.03)       # battery box
	b.box(Vector3(0.66, 0.90, -0.04), Vector3(0.07, 0.50, 0.07), copper)           # its pipe
	b.box(Vector3(-0.63, 0.66, -0.05), Vector3(0.07, 1.05, 0.07), copper)
	b.box(Vector3(-0.63, 1.30, -0.05), Vector3(0.13, 0.28, 0.13), dark)            # the chimney the steam comes from
	return b.mesh()

## only seen from the car: a soft amber column over every lit heater
func _beam(n: Node3D) -> MeshInstance3D:
	if beam_mat == null:
		var gr := Gradient.new()
		gr.set_color(0, Color(1.0, 0.50, 0.14))
		gr.set_color(1, Color.BLACK)
		var tx := GradientTexture2D.new()
		tx.gradient = gr
		tx.fill = GradientTexture2D.FILL_RADIAL
		tx.fill_from = Vector2(0.5, 0.5)
		tx.fill_to = Vector2(1.0, 0.5)
		beam_mat = StandardMaterial3D.new()
		beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		beam_mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
		beam_mat.albedo_texture = tx
		beam_mat.albedo_color = Color(0.75, 0.75, 0.75)
	var q := QuadMesh.new()
	q.size = Vector2(6.0, 110.0)
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = beam_mat
	mi.position.y = 34.0
	mi.visible = false
	n.add_child(mi)
	return mi

func _core() -> ArrayMesh:
	var b = g.Veh.MB.new()
	b.box(Vector3(0, 0.60, 0.0), Vector3(0.98, 0.80, 0.19), Color.WHITE)
	b.box(Vector3(0.66, 0.52, 0.15), Vector3(0.09, 0.16, 0.03), Color.WHITE)
	return b.mesh()

func _sparks() -> void:
	sparks = CPUParticles3D.new()
	sparks.amount = 40
	sparks.lifetime = 1.3
	sparks.one_shot = true
	sparks.explosiveness = 0.55
	sparks.emitting = false
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	sparks.emission_box_extents = Vector3(0.45, 0.35, 0.15)
	sparks.direction = Vector3.UP
	sparks.spread = 28.0
	sparks.gravity = Vector3(0, 0.6, 0)
	sparks.initial_velocity_min = 0.8
	sparks.initial_velocity_max = 2.8
	sparks.scale_amount_min = 0.4
	var dot := BoxMesh.new()
	dot.size = Vector3.ONE * 0.05
	var hot := StandardMaterial3D.new()
	hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hot.albedo_color = Color(2.2, 0.95, 0.25)
	dot.material = hot
	sparks.mesh = dot
	add_child(sparks)

func _show_steam(k: int) -> void:
	var h: Dictionary = list[k]
	var side := Vector3(h["face"].z, 0, -h["face"].x)
	for j in PUFFS:
		steam.set_instance_transform(k * PUFFS + j, Transform3D(Basis(), h["pos"] - side * 0.63 + Vector3(0, 1.45, 0)))

## the lamps stand where city_world.gd puts them along the big roads
func _lamps() -> void:
	for r in CityWorld.roads:
		if absf(r[2] - 4.5) > 0.01:
			continue
		var a: Vector2 = r[0]
		var b: Vector2 = r[1]
		var n := int(a.distance_to(b) / 16.0)
		var nrm := (b - a).orthogonal().normalized()
		for k in n:
			var p := a.lerp(b, (k + 0.5) / maxi(1, n)) + nrm * 5.6 * (1 if k % 2 == 0 else -1)
			if CityWorld.walkable(p.x, p.y):
				lamps.append({"area": CityWorld.area_at(p.x, p.y), "pos": Vector3(p.x, 0.15, p.y), "wait": 0.0})

func _order_lamps(area: String, at: Vector3) -> void:
	for l in lamps:
		if l["area"] == area:
			l["wait"] = at.distance_to(l["pos"]) / 45.0       # the warmth runs outward, 45 m per second

## two standing places in front of it, where people warm up
func _warm_place(h: Dictionary) -> void:
	var side := Vector3(h["face"].z, 0, -h["face"].x)
	for s in [-0.55, 0.55]:
		var p: Vector3 = h["pos"] + h["face"] * 1.15 + side * s
		var q: Vector3 = g.city.nav_point(p)
		if Vector2(q.x - p.x, q.z - p.z).length() < 0.4:
			warm_spots.append({"pos": q, "face": h["pos"], "who": null, "left": 0.0})

## now and then somebody who stands about or strolls nearby comes over, stays a while, and goes on with their day
func _visitors(dt: float) -> void:
	visit_t -= dt
	if visit_t > 0.0:
		return
	visit_t = 1.0
	for w in warm_spots:
		var n = w["who"]
		if n != null:
			w["left"] -= 1.0
			if n.state == Npc.S.IDLE and n.goal == w["pos"]:      # turn to the warmth, not somewhere
				n.idle_yaw = atan2(w["face"].x - n.position.x, w["face"].z - n.position.z)
				n.idle_turn_t = 3.0
			if n.goal_kind != "post" or n.goal != w["pos"] or w["left"] <= 0.0:      # something else came up, or warm enough
				if n.goal_kind == "post" and n.goal == w["pos"] and n.state == Npc.S.IDLE:
					n.plan_next()
				w["who"] = null
				w["left"] = randf_range(4.0, 20.0)
			continue
		w["left"] -= 1.0
		if w["left"] > 0.0 or w["pos"].distance_to(g.player.position) > 70.0:
			continue
		var bd := 30.0
		for c in g.mgr.npcs:
			if c.visible and c.state in [Npc.S.IDLE, Npc.S.WALKING] and c.goal_kind in ["wander", "window", "plaza"] and not g.duel.hidden.has(c):
				var d: float = c.position.distance_to(w["pos"])
				if d < bd:
					bd = d
					n = c
		if n != null:
			n._release_all()
			n.go_to(w["pos"], "post")
			n.face_to = w["face"]
			w["who"] = n
			w["left"] = bd / 0.8 + randf_range(25.0, 60.0)

func lit_count() -> int:
	return list.filter(func(h): return h["lit"]).size()

## stops a lighting that is going on; the hero is taken elsewhere
func stop() -> void:
	show_t = -1.0
	show_after = false
	if busy:
		busy = false
		now_lit = null
		near = null
		g.player.rig.go("Move")

## a new game: all of them cold again
func restart() -> void:
	stop()
	for w in warm_spots:
		var n = w["who"]
		if n != null and n.goal_kind == "post" and n.goal == w["pos"]:
			n.plan_next()
	warm_spots.clear()
	warm_t.clear()
	goal = null
	var gone := Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -50, 0))
	for k in list.size():
		list[k]["lit"] = false
		list[k]["warm"] = 0.0
		pools.set_instance_transform(k, gone)
		for j in PUFFS:
			steam.set_instance_transform(k * PUFFS + j, gone)
	for k in lamps.size():
		lamp_pools.set_instance_transform(k, gone)
		lamp_pools.set_instance_custom_data(k, Color(4, 0, 0, 0))

func _count(area: String) -> int:
	return list.filter(func(h): return h["lit"] and h["area"] == area).size()

# ================================================================= lighting one
func can() -> bool:
	return near != null and not busy and not g.in_room and not g.fly.flying and not g.fly.busy and not g.duel.active and not g.duel.busy and g.player.act == ""

func begin() -> void:
	if not can():
		return
	now_lit = near
	near = null
	busy = true
	caught = false
	t = 0.0
	g.player.vel = Vector3.ZERO
	g.player.velocity = Vector3.ZERO
	from = g.player.position
	g.player.rig.go("Kneel")
	g._log({"stage": "heater", "kind": "kneel", "id": now_lit["id"]})

func tick(dt: float) -> void:
	near = null
	if not g.duel.active:
		_visitors(dt)
	if not busy:
		if g.in_room or g.fly.flying or g.duel.active:
			return
		var best := REACH
		for h in list:
			if not h["lit"]:
				var d: float = Vector2(g.player.position.x - h["pos"].x, g.player.position.z - h["pos"].z).length()
				if d < best:
					best = d
					near = h
		return
	t += dt
	var p = g.player
	var to := Vector3(now_lit["stand"].x, from.y, now_lit["stand"].z)
	p.position = from.lerp(to, smoothstep(0.0, 0.30, t))
	p.yaw = lerp_angle(p.yaw, atan2(-now_lit["face"].x, -now_lit["face"].z), 1.0 - exp(-dt * 12.0))
	p.lean = 0.0
	p.rig.rotation = Vector3(0, p.yaw, 0)
	p._stand(p.drive(p.rig, 0.0, dt)["lift"], dt)
	if t >= CATCH and not caught:
		caught = true
		_light(now_lit)
	if t >= KNEEL:
		busy = false
		now_lit = null
		p.pace = 0.0
		p.rig.go("Move")

func _light(h: Dictionary) -> void:
	h["lit"] = true
	g.sound.play("fire3", -4.0, 0.03)
	sparks.transform = Transform3D(Basis(Vector3.UP, atan2(h["face"].x, h["face"].z)), h["pos"] + Vector3(0, 0.6, 0))
	sparks.restart()
	_show_steam(list.find(h))
	_warm_place(h)
	var n := _count(h["area"])
	goal_t = 0.0
	if n >= 4:
		warm_t[h["area"]] = 0.0
		_order_lamps(h["area"], h["pos"])
		if h["area"] == "rust_brooklyn":
			show_t = 2.6
		g.sound.play("run", -4.0, 0.0)
	g.play.heater(h["id"], h["pos"] + Vector3(0, 0.8, 0), NAMES[h["area"]], n, 4)

# ================================================================= Moth and the lights
## the nearest dead heater; one across a bridge counts as 60 m further. Changes its mind only for something clearly nearer
func guide(p: Vector3, dt: float) -> Dictionary:
	goal_t -= dt
	if goal_t <= 0.0 or (goal != null and goal["lit"]):
		goal_t = 1.0
		var here := CityWorld.area_at(p.x, p.z)
		var best = null
		var bd := 1e9
		for h in list:
			if h["lit"]:
				continue
			var d: float = p.distance_to(h["pos"]) + (0.0 if h["area"] == here else 60.0) - (15.0 if h == goal else 0.0)
			if d < bd:
				bd = d
				best = h
		goal = best
	if goal == null:
		return {}
	var off := Vector3(goal["pos"].x - p.x, 0, goal["pos"].z - p.z)
	var close := clampf(1.0 - off.length() / 70.0, 0.0, 1.0)
	pulse = fposmod(pulse + dt * lerpf(0.35, 1.4, close * close), 1.0)
	return {"dir": off.normalized(), "close": close, "beat": 0.5 + 0.5 * sin(pulse * TAU)}

func _painting(dt: float) -> void:
	if show_after and not g.shots.on:
		show_after = false
		g.ui.say("Moth", "Whole street! Warm!")
	if show_t < 0.0:
		return
	show_t = maxf(show_t - dt, 0.0)
	if show_t > 0.0 or busy or g.in_room or g.fly.flying or g.fly.busy or g.duel.active or g.duel.busy or g.missions.on != "" or g.missions.offer != "" or g.roam.card or g.shots.on or g.menu.open or g.player.act != "":
		return                         # it waits for a quiet moment on foot
	show_t = -1.0
	show_after = g.shots.play("warm")

func frame(dt: float) -> void:
	_painting(dt)
	var lights := []
	for k in list.size():
		var h: Dictionary = list[k]
		if h["lit"]:
			h["warm"] = minf(h["warm"] + dt / 1.6, 1.0)
		var w: float = h["warm"] * h["warm"] * (3.0 - 2.0 * h["warm"])
		var ember := 0.5 + 0.5 * sin(g.clock * 1.6 + k * 2.1)
		h["mat"].albedo_color = Color(0.16 + 0.30 * ember, 0.035 + 0.05 * ember, 0.02).lerp(Color(2.3, 0.86, 0.20) * (1.0 + 0.05 * sin(g.clock * 2.3 + k)), w)
		h["beam"].visible = g.fly.flying and w > 0.5
		pools.set_instance_custom_data(k, Color(4, w, 0, 0))
		if w > 0.0:
			var size := POOL * (0.35 + 0.65 * w)
			pools.set_instance_transform(k, Transform3D(Basis().scaled(Vector3(size, 1, size)), Vector3(h["pos"].x, 0.14, h["pos"].z) + h["face"] * 1.2))
			var d: float = h["pos"].distance_to(g.look)
			if d < 34.0:
				lights.append([d, h["pos"] + h["face"] * 0.35 + Vector3(0, 0.85, 0), w])
	for e in extra:
		var d: float = e[0].distance_to(g.look)
		if d < 34.0:
			lights.append([d, e[0], e[1]])
	lights.sort_custom(func(a, b): return a[0] < b[0])
	var v := PackedVector4Array()
	for l in lights.slice(0, LIGHTS):
		v.append(Vector4(l[1].x, l[1].y, l[1].z, l[2] * clampf((34.0 - l[0]) / 6.0, 0.0, 1.0)))
	var n := v.size()
	v.resize(LIGHTS)
	for m in [g.world_mat, g.toon]:
		m.set_shader_parameter("heat", v)
		m.set_shader_parameter("heat_n", n)
	for a in warm_t:
		if warm_t[a] > 60.0 and warm_t[a] < 1e3:
			continue
		for k in lamps.size():
			var l: Dictionary = lamps[k]
			if l["area"] == a:
				var w := smoothstep(0.0, 1.5, warm_t[a] - l["wait"])
				lamp_pools.set_instance_custom_data(k, Color(4, 0.75 * w, 0, 0))
				lamp_pools.set_instance_transform(k, Transform3D(Basis().scaled(Vector3(12, 1, 12)), Vector3(l["pos"].x, 0.145, l["pos"].z)))
		warm_t[a] += dt if warm_t[a] < 1e3 else 1e3
