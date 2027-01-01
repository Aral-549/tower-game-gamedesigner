extends Node3D
## Flying one car from behind, along the Rust Brooklyn - Steam Seam ring lane. Contract: contracts/sky_lane_flight_v1.md
## living_city.gd owns the street; this node owns everything between "get in" and "get out".
const Veh := preload("res://living/vehicles.gd")
const CW := preload("res://city/city_world.gd")
const LANE := ["rust_brooklyn", "steam_seam"]
const CRUISE := 18.0
const SHIFT_V := 34.0              # boosters
const BURN_RATE := 26.0            # how hard the boosters push, m/s per second
const RING_V := 30.0
const RING_T := 2.0
const BACK_V := 6.0
const LIFT := 11.0
const TURN := 1.45
const REST := 0.30                 # origin of a car standing on its skids, above the surface
const PAD_Y := 44.8
const PAD_R := 6.4
const HOVER := 2.5                 # closest it flies over anything it is not allowed to land on
const TOP_Y := 92.0
const FIGHT := Vector2(-21.558, 142.014)      # duel.gd PLACE
const EDGE := -72.0                # negative: this far out over the sea, past the map edge, is where the car starts to turn back
const COLOR := Color(0.86, 0.84, 0.80)

signal ring_passed(k: int)         # number in `hoops`
signal bumped

var g                              # living_city
var body: CharacterBody3D
var vis: Node3D
var mesh: MeshInstance3D
var trails: Array = []
var flying := false                # the car view is on
var landed := true
var busy := false                  # a fade is running
var v := 0.0                       # forward speed
var hv := Vector3.ZERO             # ground-plane velocity
var vy := 0.0
var yaw := 0.0
var yaw_v := 0.0
var bank := 0.0
var pitch := 0.0
var ring_t := 0.0
var extra_v := 0.0                 # faster boosters, from memory shards (roam.gd)
var burn := 0.0                    # boosters, 0 off .. 1 full
var burning := false
var kick := 0.0                    # camera jolt when they light
var flames: Array = []
var flame_mat: ShaderMaterial
var cinders: CPUParticles3D
var push := Vector3.ZERO
var auto = null                    # scripted keys for checks: {fwd, turn, up, boost}
var last_dock := "rust_brooklyn"
var rings: Array = []              # {node, mat, pos, s, flash}
var lane_a := Vector2.ZERO
var lane_d := Vector2.ZERO
var lane_len := 0.0
var surf := {"y": 0.0, "kind": "none"}
var land_msg := ""
var msg := ""
var msg_t := 0.0
var air_mat: ShaderMaterial
var env_air: Environment
var env_street: Environment
var flake_mat: ShaderMaterial
var flakes: MultiMeshInstance3D
var drift := Vector3.ZERO
var trail_mat: ShaderMaterial
var sparks: CPUParticles3D
var gust: CPUParticles3D
var hoops: Array = []              # every ring of every lane: [centre, axis, lane]; all are solid and all pay
var own_rings := {}                # number in `hoops` -> its entry in `rings`
var others: Array = []             # cars on the other lanes, far company
var fade: ColorRect
var speed_label: Label
var finder: Label
var cam_yaw := 0.0
var cam_pos := Vector3.ZERO
var cam_len := 8.6
var cam_roll := 0.0
var swing := 1.0
var prev_pos := Vector3.ZERO
var hits := 0
var hit_cd := 0.0
var passed := 0
var stuck_probe := 0
# ---- a car always within reach (contract natural_traffic_and_car_access_v1)
const REACH := 5.4                 # E works this far from the middle of a car
const CALL_FAR := 40.0             # furthest landing place from the hero
var coming := false                # the called car is on its way
var call_t := 0.0
var call_len := 1.0
var call_pts: Array = []           # from, two guide points, landing place
var call_yaw := 0.0
var call_yaw0 := 0.0
var call_hold := 0.0
var note_t := 0.0
var stands := {}                   # dock -> {pos, yaw, node, solid, mesh, wait}: a free car at the foot of each dock

func setup(game) -> void:
	g = game
	_car()
	_rings()
	_looks()
	_effects()
	_company()
	_ui()
	var foot := foot_spot("rust_brooklyn")
	_put(foot, _open_yaw(foot))
	_stands()
	g._log({"stage": "fly_ready", "car": [snappedf(foot.x, 0.1), snappedf(foot.z, 0.1)], "rings": rings.size(), "lane_m": snappedf(lane_len, 0.1)})

# ================================================================= building the parts
func _car() -> void:
	body = CharacterBody3D.new()
	body.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	body.collision_mask = 3
	body.wall_min_slide_angle = 0.0
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(2.7, 1.15, 4.4)
	cs.shape = sh
	cs.position.y = 0.66
	body.add_child(cs)
	add_child(body)
	vis = Veh.make_car(COLOR)
	mesh = vis.get_child(0)
	add_child(vis)
	trail_mat = ShaderMaterial.new()
	trail_mat.shader = preload("res://living/trail.gdshader")
	for sx in [-1.10, 1.10]:
		for flat in [true, false]:
			var q := QuadMesh.new()
			q.size = Vector2(0.55, 1.0)
			q.center_offset = Vector3(0, -0.5, 0)
			var mi := MeshInstance3D.new()
			mi.mesh = q
			mi.material_override = trail_mat
			mi.position = Vector3(sx, 0.47, -2.08)
			mi.basis = Basis(Vector3.LEFT, Vector3.BACK, Vector3.UP) if flat else Basis(Vector3.UP, Vector3.BACK, Vector3.RIGHT)
			mi.visible = false
			vis.add_child(mi)
			trails.append(mi)
	# booster fire: a wide orange flame round the blue jet, and cinders that stay behind
	flame_mat = ShaderMaterial.new()
	flame_mat.shader = trail_mat.shader
	flame_mat.set_shader_parameter("tint", Vector3(1.5, 0.50, 0.08))
	for sx in [-1.10, 1.10]:
		for flat in [true, false]:
			var q := QuadMesh.new()
			q.size = Vector2(1.05, 1.0)
			q.center_offset = Vector3(0, -0.5, 0)
			var mi := MeshInstance3D.new()
			mi.mesh = q
			mi.material_override = flame_mat
			mi.position = Vector3(sx, 0.47, -2.02)
			mi.basis = Basis(Vector3.LEFT, Vector3.BACK, Vector3.UP) if flat else Basis(Vector3.UP, Vector3.BACK, Vector3.RIGHT)
			mi.visible = false
			vis.add_child(mi)
			flames.append(mi)
	cinders = CPUParticles3D.new()
	cinders.amount = 46
	cinders.lifetime = 0.55
	cinders.emitting = false
	cinders.local_coords = false
	cinders.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	cinders.emission_box_extents = Vector3(1.25, 0.12, 0.1)
	cinders.position = Vector3(0, 0.47, -2.4)
	cinders.direction = Vector3.BACK
	cinders.spread = 24.0
	cinders.gravity = Vector3(0, -2.0, 0)
	cinders.initial_velocity_min = 1.0
	cinders.initial_velocity_max = 5.0
	cinders.scale_amount_min = 0.4
	cinders.scale_amount_max = 1.0
	var dot := BoxMesh.new()
	dot.size = Vector3.ONE * 0.05
	var hot := StandardMaterial3D.new()
	hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hot.albedo_color = Color(2.2, 0.95, 0.25)
	dot.material = hot
	cinders.mesh = dot
	vis.add_child(cinders)

func _rings() -> void:
	lane_a = CW.m(CW.DOCKS_PX[LANE[0]])
	# the city lists this lane from Steam Seam to Rust Brooklyn; the rings are the same either way
	var b := CW.m(CW.DOCKS_PX[LANE[1]])
	lane_len = lane_a.distance_to(b)
	lane_d = (b - lane_a) / lane_len
	var n := int(lane_len / 22.0)
	for i in range(1, n):
		var t := float(i) / n
		var p := lane_a.lerp(b, t)
		var tor := TorusMesh.new()
		tor.inner_radius = 3.52
		tor.outer_radius = 4.10
		tor.rings = 48
		tor.ring_segments = 10
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var mi := MeshInstance3D.new()
		mi.mesh = tor
		mi.material_override = m
		mi.position = Vector3(p.x, CW.LANE_Y + sin(t * PI) * 10.0, p.y)
		mi.rotation_degrees = Vector3(90, rad_to_deg(atan2(lane_d.x, lane_d.y)), 0)
		mi.visible = false
		add_child(mi)
		rings.append({"node": mi, "mat": m, "pos": mi.position, "s": lane_len * t, "flash": 0.0})

	for l in CW.LANES.size():
		var ln: Array = CW.LANES[l]
		var a := CW.m(CW.DOCKS_PX[ln[0]])
		var c := CW.m(CW.DOCKS_PX[ln[1]])
		var d := (c - a).normalized()
		var m2 := int(a.distance_to(c) / 22.0)
		for i in range(1, m2):
			var t2 := float(i) / m2
			var p2 := a.lerp(c, t2)
			if not (LANE.has(ln[0]) and LANE.has(ln[1])) and in_lane(p2):
				continue                  # another lane's ring hanging in ours: hidden while flying
			hoops.append([Vector3(p2.x, CW.LANE_Y + sin(t2 * PI) * 10.0, p2.y), Vector3(d.x, 0, d.y), l])
			for r in rings:
				if r["pos"].distance_to(hoops[-1][0]) < 1.0:
					own_rings[hoops.size() - 1] = r

static func in_lane(p: Vector2) -> bool:
	return CW._seg_dist(p, CW.m(CW.DOCKS_PX[LANE[0]]), CW.m(CW.DOCKS_PX[LANE[1]])) < 8.6

func _looks() -> void:
	air_mat = ShaderMaterial.new()
	air_mat.shader = preload("res://living/air.gdshader")
	g.Mats.setup([air_mat])
	g.paint.add(air_mat)
	env_street = g.cam.environment
	env_air = env_street.duplicate()
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://living/sky.gdshader")
	var mi := Image.new()
	if mi.load_png_from_buffer(FileAccess.get_file_as_bytes("res://living/mat/moon.png")) == OK:
		mi.fix_alpha_edges()
		mi.generate_mipmaps()
		sm.set_shader_parameter("moon_tex", ImageTexture.create_from_image(mi))
	var sky := Sky.new()
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	env_air.background_mode = Environment.BG_SKY
	env_air.sky = sky
	env_air.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env_air.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env_air.fog_enabled = true
	env_air.fog_light_color = Color(0.055, 0.080, 0.21)
	env_air.fog_light_energy = 1.0
	env_air.fog_density = 0.0045
	env_air.fog_sky_affect = 0.0
	env_air.glow_intensity = 0.75
	env_air.glow_bloom = 0.02
	env_air.adjustment_enabled = true
	env_air.adjustment_contrast = 1.04
	env_air.adjustment_saturation = 1.0

## One picture of the whole city from the painter's place: how near the nearest surface is at every point.
## With it a wall knows whether the painting really shows it, or the house in front of it.
func bake_paint() -> void:
	if DisplayServer.get_name() == "headless":      # tests without a screen: there is nothing to draw
		return
	var t0 := Time.get_ticks_msec()
	var m: Dictionary = g.paint.meta
	var vp := SubViewport.new()
	vp.world_3d = g.get_world_3d()
	vp.use_hdr_2d = true
	vp.size = Vector2i(6144, roundi(6144.0 * m["m_h"] / m["m_w"]))
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	var c := Camera3D.new()
	c.cull_mask = 1 << 9
	c.environment = g.front_cam.environment
	vp.add_child(c)
	CityWorld.setup_cam(c, Vector2(m["left"] + m["m_w"] * 0.5, m["top"] - m["m_h"] * 0.5), m["m_h"])
	c.current = true
	var fm := ShaderMaterial.new()
	fm.shader = preload("res://living/bake.gdshader")
	fm.set_shader_parameter("cam_back", CityWorld.cam_basis().z)
	for n in g.city.front_nodes:
		n.material_override = fm
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGH)
	for n in g.city.front_nodes:
		n.material_override = g.front_mat
	vp.queue_free()
	_donors(img, m)
	air_mat.set_shader_parameter("near_map", ImageTexture.create_from_image(img))
	air_mat.set_shader_parameter("whole", g.paint.whole_ready())
	air_mat.set_shader_parameter("show", float(g.args.get("show", 0.0)))
	air_mat.set_shader_parameter("map_m", Vector2(m["m_w"], m["m_h"]))
	air_mat.set_shader_parameter("cells", Vector2(m["px_w"], m["px_h"]) / m["cell"])      # the last row is only half painted
	g._log({"stage": "bake_paint", "size": [img.get_width(), img.get_height()], "ms": Time.get_ticks_msec() - t0})

## Walls the painting shows whole. Houses it never saw wear one of these.
func _donors(img: Image, m: Dictionary) -> void:
	var b := CityWorld.cam_basis()
	var found := []
	for w in g.city.big_walls:
		var xf: Transform3D = w[0]
		var s: Vector3 = w[1]
		for ax in [0, 2]:
			var nrm: Vector3 = xf.basis[ax].normalized()
			if nrm.dot(b.z) < 0.0:
				nrm = -nrm
			if nrm.dot(b.z) < 0.35:
				continue
			var side: Vector3 = xf.basis[2 - ax].normalized()
			var wide: float = s[2 - ax]
			var mid: Vector3 = xf.origin + nrm * s[ax] * 0.5
			var h := s.y - 1.0
			# the lower part is usually hidden: use the piece from the top down to the first hidden row
			var rows := 0
			for r in int(h):
				var clear := true
				for c in 9:
					var p: Vector3 = mid + side * wide * (c / 8.0 - 0.5) * 0.94 + Vector3(0, s.y * 0.5 - 0.7 - r, 0)
					var at := Vector2(p.dot(b.x) - m["left"], m["top"] - p.dot(b.y)) / Vector2(m["m_w"], m["m_h"]) * Vector2(img.get_size())
					if at.x < 1 or at.y < 1 or at.x >= img.get_width() - 1 or at.y >= img.get_height() - 1:
						clear = false
						break
					var px := img.get_pixelv(Vector2i(at))
					if absf((px.r + px.g - 64.0) * 8.0 - p.dot(b.z)) > 1.2:
						clear = false
						break
				if not clear:
					break
				rows += 1
			if rows >= 7:
				found.append({"a": minf(rows, 30) * minf(wide, 14.0), "p": mid + Vector3(0, s.y * 0.5 - 0.7 - rows, 0), "s": side, "w": wide * 0.94, "h": float(rows)})
	found.sort_custom(func(x, y): return x["a"] > y["a"])
	var n := mini(found.size(), 24)
	var at := PackedVector4Array()
	var sd := PackedVector4Array()
	for k in n:
		var d: Dictionary = found[k]
		at.append(Vector4(d["p"].x, d["p"].y, d["p"].z, d["w"]))
		sd.append(Vector4(d["s"].x, d["s"].y, d["s"].z, d["h"]))
	at.resize(24)
	sd.resize(24)
	air_mat.set_shader_parameter("give_at", at)
	air_mat.set_shader_parameter("give_side", sd)
	air_mat.set_shader_parameter("give_n", n)
	g._log({"stage": "wall_donors", "walls": g.city.big_walls.size(), "whole": found.size(), "used": n})

func _effects() -> void:
	flake_mat = ShaderMaterial.new()
	flake_mat.shader = preload("res://living/flakes.gdshader")
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	mm.mesh = q
	mm.instance_count = 4200
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for k in mm.instance_count:
		mm.set_instance_transform(k, Transform3D.IDENTITY)
		mm.set_instance_custom_data(k, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	flakes = MultiMeshInstance3D.new()
	flakes.multimesh = mm
	flakes.material_override = flake_mat
	flakes.custom_aabb = AABB(Vector3(-900, -300, -900), Vector3(1800, 900, 1800))
	flakes.visible = false
	add_child(flakes)
	sparks = _burst(70, 0.45, 5.0, 14.0, 0.05, Color(3.0, 1.7, 0.5))
	gust = _burst(90, 0.9, 3.0, 7.0, 0.12, Color(0.72, 0.84, 1.0))
	gust.one_shot = false
	gust.explosiveness = 0.0
	gust.spread = 90.0
	gust.flatness = 0.75

func _burst(n: int, life: float, v0: float, v1: float, size: float, c: Color) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = n
	p.lifetime = life
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = v0
	p.initial_velocity_max = v1
	p.gravity = Vector3(0, -12, 0)
	p.scale_amount_min = size * 0.6
	p.scale_amount_max = size * 1.6
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 6
	sm.rings = 3
	p.mesh = sm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	p.material_override = m
	add_child(p)
	return p

func _company() -> void:
	var k := 0
	for ln in CW.LANES:
		if LANE.has(ln[0]) and LANE.has(ln[1]):
			continue
		for back in [false, true]:
			var a := CW.m(CW.DOCKS_PX[ln[1] if back else ln[0]])
			var b := CW.m(CW.DOCKS_PX[ln[0] if back else ln[1]])
			var c := Veh.make_car([Color(0.2, 0.45, 0.7), Color(0.7, 0.2, 0.35), Color(0.75, 0.75, 0.8), Color(0.85, 0.65, 0.15)][k % 4])
			c.visible = false
			add_child(c)
			others.append({"node": c, "a": a, "b": b, "t": fposmod(k * 0.37, 1.0), "len": a.distance_to(b), "over": _lane_over(a, b)})
			k += 1

func _far_y(t: float) -> float:
	return CW.LANE_Y - 0.6 + sin(t * PI) * 10.0 + 17.0 * (1.0 - smoothstep(0.02, 0.20, minf(t, 1.0 - t)))

## how much higher a far car must fly at each 2 m of its way to pass over towers, with a gentle slope before and after
func _lane_over(a: Vector2, b: Vector2) -> PackedFloat32Array:
	var d := (b - a).normalized()
	var n := int(a.distance_to(b) / 2.0) + 1
	var up := PackedFloat32Array()
	for k in n + 1:
		var t := float(k) / n
		var p := a.lerp(b, t) + Vector2(-d.y, d.x) * 1.5
		var h := 0.0
		for tries in 30:
			if _box_free(Vector3(p.x, _far_y(t) + h - 0.3, p.y), atan2(d.x, d.y), 1.2):
				break
			h += 2.5
		up.append(h)
	for k in range(1, n + 1):
		up[k] = maxf(up[k], up[k - 1] - 1.1)
	for k in range(n - 1, -1, -1):
		up[k] = maxf(up[k], up[k + 1] - 1.1)
	return up

func _over_at(o: Dictionary, t: float) -> float:
	var x: float = t * (o["over"].size() - 1)
	return lerpf(o["over"][int(x)], o["over"][mini(int(x) + 1, o["over"].size() - 1)], x - int(x))

func _ui() -> void:
	var cl := CanvasLayer.new()
	cl.layer = 3
	add_child(cl)
	speed_label = g._label(34)
	speed_label.visible = false
	cl.add_child(speed_label)
	finder = g._label(24)
	cl.add_child(finder)
	var fl := CanvasLayer.new()
	fl.layer = 8
	add_child(fl)
	fade = ColorRect.new()
	fade.color = Color(0.62, 0.72, 0.92, 0.0)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fl.add_child(fade)

# ================================================================= where a car may stand
func _ray_down(p: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, maxf(p.y, 0.3) + 1.0, p.z), p + Vector3(0, -130, 0), 3)      # the city has a hidden floor at y = 0
	q.exclude = [body.get_rid(), g.player.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q)

## {y, kind}: pad | street | roof | water, for the ground under a point
func surface(p: Vector3) -> Dictionary:
	var h := _ray_down(p)
	if h.is_empty() or h["position"].y < -0.6:
		return {"y": -1.75, "kind": "water"}
	var y: float = h["position"].y
	if absf(y - PAD_Y) < 0.4 and dock_near(p, PAD_R) != "":
		return {"y": y, "kind": "pad"}
	if y < 0.4 and h["normal"].y > 0.95:
		return {"y": y, "kind": "street" if CW.walkable(p.x, p.z) else "water"}
	return {"y": y, "kind": "roof"}

func dock_near(p: Vector3, r: float) -> String:
	for k in CW.DOCKS_PX:
		if CW.m(CW.DOCKS_PX[k]).distance_to(Vector2(p.x, p.z)) < r:
			return k
	return ""

func _box_free(p: Vector3, yw: float, grow := 0.3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(2.7 + grow, 1.2, 4.5 + grow)
	q.shape = sh
	q.collision_mask = 3
	q.transform = Transform3D(Basis(Vector3.UP, yw), p + Vector3(0, 0.95, 0))
	q.exclude = [body.get_rid(), g.player.get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

## "" when the car may land here, else a short reason
func why_not(p: Vector3, yw: float, s: Dictionary) -> String:
	if s["kind"] == "pad":
		return ""
	if s["kind"] != "street":
		return "Land on a street or a sky dock"
	var at := Vector3(p.x, s["y"] + REST, p.z)
	var f := Vector3(sin(yw), 0, cos(yw))
	var r := Vector3(f.z, 0, -f.x)
	for c in [f * 2.2 + r * 1.3, f * 2.2 - r * 1.3, -f * 2.2 + r * 1.3, -f * 2.2 - r * 1.3]:
		if not CW.walkable(at.x + c.x, at.z + c.z):
			return "No room to land here"
	if not _box_free(at, yw):
		return "No room to land here"
	for n in g.mgr.npcs:
		if n.visible and absf(n.position.x - at.x) < 3.4 and absf(n.position.z - at.z) < 3.4:
			return "Somebody is standing there"
	for c in g.traffic.cars:
		if g.traffic.alt(c) < 4.0 and Vector2(c.pos.x - at.x, c.pos.z - at.z).length() < 5.4:
			return "Another car is there"
	if _exit_spot(at, yw) == Vector3.INF:
		return "No room to get out here"
	return ""

func _exit_spot(p: Vector3, yw: float) -> Vector3:
	var f := Vector3(sin(yw), 0, cos(yw))
	var r := Vector3(f.z, 0, -f.x)
	for o in [r * 2.1, -r * 2.1, r * 2.6 + f, -r * 2.6 - f, f * 3.2, -f * 3.2]:
		var q: Vector3 = Vector3(p.x + o.x, 0.15, p.z + o.z)
		if g.player._free_at(q) and g.city.reachable(g.city.nav_point(q)):
			return q
	return Vector3.INF

func foot_spot(dock: String) -> Vector3:
	var c := CW.m(CW.DOCKS_PX[dock])
	var best := Vector3(c.x, REST, c.y)
	var score := -1.0
	for r in [12.0, 14.0, 16.0, 19.0, 23.0, 28.0, 34.0, 42.0]:
		for k in 24:
			var q: Vector2 = c + Vector2.from_angle(TAU * k / 24.0) * r
			if not CW.walkable(q.x, q.y) or CW.area_at(q.x, q.y) != dock:
				continue
			if q.distance_to(FIGHT) < 13.0:      # a car here would keep the Coat-cutter from ever starting
				continue
			var p := Vector3(q.x, 0.4, q.y)
			var s := surface(p)
			if s["kind"] != "street":
				continue
			var yw := _open_yaw(p)
			if why_not(p, yw, s) != "":
				continue
			var near_doors := 0.0
			for d in CW.doors:
				if d["pos"].distance_to(q) < 4.5:
					near_doors = 6.0
			var sc: float = minf(g.city.dist_to_solid(q), 5.0) - r * 0.12 - near_doors - (3.0 if g.city.on_road(p) else 0.0)
			if sc > score or score < 0.0 and best.y == REST:
				score = sc
				best = Vector3(q.x, s["y"] + REST, q.y)
	return best

func _open_yaw(p: Vector3) -> float:
	var best := 0.0
	var far := -1.0
	for k in 16:
		var a := TAU * k / 16.0
		var d := Vector3(sin(a), 0, cos(a))
		if not _box_free(p, a):
			continue
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1, 0), p + Vector3(0, 1, 0) + d * 40.0, 3)
		q.exclude = [body.get_rid(), g.player.get_rid()]
		var h := get_world_3d().direct_space_state.intersect_ray(q)
		var l: float = 40.0 if h.is_empty() else p.distance_to(h["position"])
		l *= 1.35 + (d.x * lane_d.x + d.z * lane_d.y) * (1.0 if p.distance_to(Vector3(lane_a.x, 0, lane_a.y)) < lane_len * 0.5 else -1.0)      # look towards the lane, not the sea
		if l > far:
			far = l
			best = a
	return best

func _put(p: Vector3, yw: float) -> void:
	yaw = yw
	yaw_v = 0.0
	v = 0.0
	vy = 0.0
	hv = Vector3.ZERO
	push = Vector3.ZERO
	ring_t = 0.0
	burn = 0.0
	burning = false
	bank = 0.0
	pitch = 0.0
	body.position = p
	body.rotation = Vector3(0, yaw, 0)
	body.velocity = Vector3.ZERO
	body.reset_physics_interpolation()
	body.force_update_transform()
	prev_pos = p
	vis.transform = Transform3D(body.basis, p)

# ================================================================= a car within reach
const STAND_COLORS := [Color(0.20, 0.45, 0.70), Color(0.75, 0.25, 0.35), Color(0.85, 0.65, 0.15), Color(0.15, 0.50, 0.45), Color(0.78, 0.78, 0.84), Color(0.50, 0.30, 0.70)]
func _stands() -> void:
	for dock in CW.DOCKS_PX:
		stands[dock] = {"pos": Vector3.INF, "yaw": 0.0, "node": null, "solid": null, "state": "parked", "wait": 0.0, "n": stands.size()}
		if dock != LANE[0]:            # the hero's own car stands there at the start
			_fill_stand(dock)

func _fill_stand(dock: String) -> void:
	var st: Dictionary = stands[dock]
	var p := foot_spot(dock)
	var yw := _open_yaw(p)
	if why_not(p, yw, surface(p)) != "":
		st["wait"] = 5.0               # no room just now: look again a little later
		return
	st["pos"] = p
	st["yaw"] = yw
	var node := Veh.make_car(STAND_COLORS[st["n"] % STAND_COLORS.size()])
	node.position = p
	node.rotation.y = yw
	add_child(node)
	st["node"] = node
	var solid := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(2.5, 1.3, 4.3)
	cs.shape = sh
	cs.position.y = 0.6
	solid.add_child(cs)
	solid.position = p
	solid.rotation.y = yw
	add_child(solid)
	st["solid"] = solid

func _empty_stand(st: Dictionary) -> void:
	st["node"].queue_free()
	st["solid"].free()                 # at once: the car that is taken must not touch it
	st["node"] = null
	st["solid"] = null
	st["wait"] = 20.0

## a taken car is replaced after a while, never while the hero can see it happen
func _stands_tick(dt: float) -> void:
	for dock in stands:
		var st: Dictionary = stands[dock]
		if st["node"] != null:
			continue
		st["wait"] -= dt
		if st["wait"] > 0.0:
			continue
		st["wait"] = 3.0
		var c := CW.m(CW.DOCKS_PX[dock])
		var at := Vector3(c.x, 0, c.y)
		if at.distance_to(g.player.position) > 110.0 and Vector2(body.position.x - at.x, body.position.z - at.z).length() > 50.0:
			_fill_stand(dock)
			return                     # one search per tick is enough

func note(text: String) -> void:
	msg = text
	note_t = 2.6

## C on foot: the hero's own car flies in and lands on the nearest clear place
func call_car() -> void:
	if busy or flying or coming or g.in_room or g.player.act != "":
		return
	if g.duel != null and (g.duel.active or g.duel.busy):      # no car in the middle of a street fight
		return
	var pp: Vector3 = g.player.position
	if landed and body.position.distance_to(pp) < 9.0:
		note("Your car is right here")
		return
	var spot := _call_spot(pp)
	if spot.is_empty():
		note("No room for a car here. Try a wider street")
		g._log({"stage": "car_refused", "why": "no room", "at": [snappedf(pp.x, 0.1), snappedf(pp.z, 0.1)]})
		return
	var to: Vector3 = spot["pos"]
	var from := body.position
	var top := 0.0
	var ok := false
	if from.distance_to(to) < 60.0:    # near enough to be seen leaving: it really flies over
		for h in [16.0, 26.0, 38.0, 52.0, 66.0]:
			if _path_free([from, from + Vector3(0, h, 0), to + Vector3(0, h, 0), to], yaw, spot["yaw"]):
				top = h
				ok = true
				break
	if ok:
		call_pts = [from, from + Vector3(0, top, 0), to + Vector3(0, top, 0), to]
		call_len = clampf(3.6 + from.distance_to(to) / 22.0 + top / 16.0, 4.5, 9.0)
	else:                              # from far away: the last part of its flight, in from above
		for k in 9:
			var away := Vector3(sin(spot["yaw"] + TAU * k / 8.0), 0, cos(spot["yaw"] + TAU * k / 8.0)) if k < 8 else Vector3.ZERO      # last: straight down
			from = to - away * 34.0 + Vector3(0, 48.0, 0)
			call_pts = [from, from + away * 24.0 - Vector3(0, 10, 0), to + Vector3(0, 24.0, 0), to]
			if _path_free(call_pts, spot["yaw"], spot["yaw"]):
				break
		call_len = 6.0
		yaw = spot["yaw"]
	call_yaw0 = yaw
	call_yaw = spot["yaw"]
	call_t = 0.0
	call_hold = 0.0
	coming = true
	landed = false
	_put(from, yaw)
	g._log({"stage": "car_called", "from_far": not ok, "walk_m": snappedf(to.distance_to(pp), 0.1), "secs": snappedf(call_len, 0.1)})

func _call_spot(pp: Vector3) -> Dictionary:
	var old := body.position           # the car must not be in its own way
	for rad in [4.6, 5.6, 6.8, 8.0, 10.0, 12.5, 15.0, 18.0, 22.0, 27.0, 33.0, CALL_FAR]:
		var best := {}
		var room := -1.0
		for k in 16:
			var q: Vector3 = pp + Vector3(cos(TAU * k / 16.0), 0, sin(TAU * k / 16.0)) * rad
			if not CW.walkable(q.x, q.z) or g.city.dist_to_solid(Vector2(q.x, q.z)) < 1.6:
				continue
			q.y = 0.4
			var s := surface(q)
			if s["kind"] != "street" or not _open_sky(q):
				continue
			for a in 4:
				var yw := PI * 0.25 * a
				var w: float = g.city.dist_to_solid(Vector2(q.x, q.z)) - (1.5 if g.city.on_road(q) else 0.0)
				if w > room and why_not(q, yw, s) == "" and not _near_doorway(q):
					room = w
					best = {"pos": Vector3(q.x, s["y"] + REST, q.z), "yaw": yw}
		if not best.is_empty():
			return best
	return {}

func _near_doorway(q: Vector3) -> bool:
	for d in CW.doors:
		if d["pos"].distance_to(Vector2(q.x, q.z)) < 3.6:
			return true
	return false

func _open_sky(q: Vector3) -> bool:
	for o in [Vector3.ZERO, Vector3(1.6, 0, 1.6), Vector3(-1.6, 0, 1.6), Vector3(1.6, 0, -1.6), Vector3(-1.6, 0, -1.6)]:
		var h := _ray_down(Vector3(q.x, 95.0, q.z) + o)
		if h.is_empty() or h["position"].y > 0.6:
			return false
	return true

func _curve(pts: Array, x: float) -> Vector3:
	return (pts[0] as Vector3).bezier_interpolate(pts[1], pts[2], pts[3], x)

func _path_free(pts: Array, y0: float, y1: float) -> bool:
	for k in range(2, 23):
		var x := k / 24.0
		if not _box_free(_curve(pts, x), lerp_angle(y0, y1, smoothstep(0.1, 0.8, x)), 0.5):
			return false
	return true

func _call_tick(dt: float) -> void:
	var was := body.position
	var x := clampf(call_t / call_len, 0.0, 1.0)
	var low: bool = was.y < 7.0 and x > 0.5
	var taken := low and was.y > 2.6 and _spot_taken(call_pts[3])
	if taken:                          # somebody stands there: wait above them
		call_hold += dt
		if call_hold > 6.0:            # they stay: take another place, starting from up here
			coming = false
			landed = false
			_put(was, yaw)
			var s := _call_spot(g.player.position)
			if s.is_empty():
				call_hold = 0.0
			else:
				var old := call_pts
				var free := false
				for up in [14.0, 24.0, 36.0, 50.0]:
					call_pts = [was, was + Vector3(0, up, 0), s["pos"] + Vector3(0, up, 0), s["pos"]]
					if _path_free(call_pts, yaw, s["yaw"]):
						free = true
						break
				if not free:               # no clear way over there: keep waiting here
					call_pts = old
					call_hold = 0.0
					coming = true
					return
				call_yaw0 = yaw
				call_yaw = s["yaw"]
				call_len = 5.5
				call_t = 0.0
				call_hold = 0.0
			coming = true
		return
	call_t += dt
	x = clampf(call_t / call_len, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - x, 1.8)
	e = lerpf(x * x * (3.0 - 2.0 * x), e, 0.35)      # gentle start, long soft settling
	var p := _curve(call_pts, e)
	yaw = lerp_angle(call_yaw0, call_yaw, smoothstep(0.1, 0.8, e))
	body.position = p
	body.rotation = Vector3(0, yaw, 0)
	prev_pos = p
	var mv := (p - was) / dt
	var f := Vector3(sin(yaw), 0, cos(yaw))
	var ease_in := smoothstep(0.0, 2.5, p.y - float(call_pts[3].y))
	pitch = lerpf(pitch, clampf(mv.dot(f) * 0.014, -0.2, 0.2) * ease_in, minf(dt * 4.0, 1.0))
	bank = lerpf(bank, clampf(mv.dot(Vector3(f.z, 0, -f.x)) * 0.016, -0.25, 0.25) * ease_in, minf(dt * 4.0, 1.0))
	vis.transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, -bank), p)
	gust.emitting = p.y < 6.0
	if gust.emitting:
		gust.position = Vector3(p.x, 0.15, p.z)
	if x >= 1.0:
		_call_end()
		g._log({"stage": "car_arrived", "walk_m": snappedf(p.distance_to(g.player.position), 0.1)})

func _call_end() -> void:
	coming = false
	landed = true
	gust.emitting = false
	_put(call_pts[3], call_yaw)

func _spot_taken(p: Vector3) -> bool:
	var f := Vector3(sin(call_yaw), 0, cos(call_yaw))
	var r := Vector3(f.z, 0, -f.x)
	var who := [g.player.position] if not g.in_room else []
	for n in g.mgr.npcs:
		if n.visible:
			who.append(n.position)
	for q in who:
		var d: Vector3 = q - p
		if absf(d.dot(f)) < 2.8 and absf(d.dot(r)) < 1.9:
			return true
	return false

# ================================================================= in and out
## the landed car the hero could take: this one, or one of the city's
func near_car() -> Variant:
	if flying or busy:
		return null
	var pp: Vector3 = g.player.position
	var best = null
	var d := REACH
	if landed and pp.distance_to(body.position) < d:
		best = self
		d = pp.distance_to(body.position)
	for c in g.traffic.cars:
		if c.state == "parked" and g.traffic.alt(c) < 0.45 and pp.distance_to(c.pos) < d:
			best = c
			d = pp.distance_to(c.pos)
	for k in stands:
		if stands[k]["node"] != null and pp.distance_to(stands[k]["pos"]) < d:
			best = stands[k]
			d = pp.distance_to(stands[k]["pos"])
	return best

func car_gap(c) -> float:
	return g.player.position.distance_to(body.position if c is Node else (c["pos"] if c is Dictionary else c.pos))

func enter(c) -> void:
	if busy or flying or c == null:
		return
	busy = true
	if coming and not (c is Node):     # another car was nearer: the called one is not needed
		coming = false
		gust.emitting = false
	if c is Dictionary:
		mesh.mesh = c["node"].get_child(0).mesh
		_empty_stand(c)
		_put(c["pos"], c["yaw"])
	elif not (c is Node):
		if not is_instance_valid(c.node):
			busy = false
			return
		var yw: float = c.node.rotation.y
		var p := _clear_pose(Vector3(c.pos.x, 0.08 + REST, c.pos.z), yw)
		if p == Vector3.INF:
			busy = false
			say("It is stuck")
			return
		mesh.mesh = c.node.get_child(0).mesh
		g.traffic._remove(c)
		_put(p, yw)
	landed = true
	g.player.vel = Vector3.ZERO
	g._log({"stage": "fly_enter", "own": c is Node})
	await _fade_to(1.0, 0.22)
	_view_air()
	swing = 0.0
	await _fade_to(0.0, 0.35)
	busy = false

## the city sometimes parks a car partly inside a round wall; the nearest place where it is free
func _clear_pose(p: Vector3, yw: float) -> Vector3:
	if _box_free(p, yw, 0.1):
		return p
	for d in [0.3, 0.6, 1.0, 1.5, 2.1, 2.8, 3.6]:
		for k in 16:
			var q: Vector3 = p + Vector3(sin(TAU * k / 16.0), 0, cos(TAU * k / 16.0)) * d
			if CW.walkable(q.x, q.z) and _box_free(q, yw, 0.1):
				return q
	return Vector3.INF

func start_on_dock() -> void:
	_view_air()
	reset_to_dock()
	swing = 1.0

func leave() -> void:
	if busy or not flying:
		return
	if not landed:
		say("Land first")
		return
	busy = true
	var out := Vector3.INF
	if surf["kind"] != "pad":
		out = _exit_spot(body.position, yaw)
	await _fade_to(1.0, 0.25)
	if out == Vector3.INF:          # a dock pad: the lift takes hero and car down to the street
		var d := dock_near(body.position, 60.0)
		var foot := foot_spot(d if d != "" else last_dock)
		_put(foot, _open_yaw(foot))
		out = _exit_spot(foot, yaw)
	_view_street(out)
	g._log({"stage": "fly_leave", "at": [snappedf(out.x, 0.1), snappedf(out.z, 0.1)]})
	await _fade_to(0.0, 0.3)
	busy = false

func _fade_to(a: float, secs: float) -> void:
	var from := fade.color.a
	var t := 0.0
	while t < secs:
		await get_tree().process_frame
		t += get_process_delta_time()
		fade.color.a = lerpf(from, a, clampf(t / secs, 0.0, 1.0))
	fade.color.a = a

func _view_air() -> void:
	flying = true
	for n in g.city.painted_nodes:
		n.material_override = air_mat
	for n in g.city.still_skiffs:
		n.visible = false
	g.toon.set_shader_parameter("air", 1.0)
	g.cam.environment = env_air
	g.cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	g.cam.near = 0.15
	g.cam.far = 3600.0
	g.ocean.mat.set_shader_parameter("air", 1.0)
	g.front_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	g.snow_rect.visible = false
	g.player.visible = false
	g.player.get_child(0).disabled = true
	g.prompt.text = ""
	g.hint.text = "W S speed    A D turn    Space up    Ctrl down    Shift boosters    E get out    R back to dock"
	flakes.visible = true
	speed_label.visible = true
	finder.visible = false
	for r in rings:
		r["node"].visible = true
	for o in others:
		o["node"].visible = true
	cam_yaw = yaw
	cam_pos = vis.position
	cam_len = 8.6

func _view_street(at: Vector3) -> void:
	flying = false
	swing = 1.0
	for n in g.city.painted_nodes:
		n.material_override = g.world_mat
	for n in g.city.still_skiffs:
		n.visible = true
	g.toon.set_shader_parameter("air", 0.0)
	g.ocean.mat.set_shader_parameter("air", 0.0)
	g.cam.environment = env_street
	g.snow_rect.visible = true
	g.player.visible = true
	g.player.get_child(0).disabled = false
	g.player.position = at if at != Vector3.INF else g.player.spawn
	g.player.vel = Vector3.ZERO
	g.player.velocity = Vector3.ZERO
	g.player.act = ""
	g.look = g.player.position
	g.hint.text = g.HINT
	flakes.visible = false
	speed_label.visible = false
	gust.emitting = false
	for t in trails + flames:
		t.visible = false
	cinders.emitting = false
	burn = 0.0
	burning = false
	for r in rings:
		r["node"].visible = false
	for o in others:
		o["node"].visible = false
	vis.transform = Transform3D(Basis(Vector3.UP, yaw), body.position)
	g._view_update(0.0)

func reset_to_dock() -> void:
	if not flying:
		return
	var c := CW.m(CW.DOCKS_PX[last_dock])
	var to := lane_d if last_dock == LANE[0] else -lane_d
	if not LANE.has(last_dock):
		to = (lane_a - c).normalized()
	_put(Vector3(c.x, PAD_Y + 2.6, c.y), atan2(to.x, to.y))
	landed = false
	cam_yaw = yaw
	g._log({"stage": "fly_reset", "dock": last_dock})

func say(t: String) -> void:
	msg = t
	msg_t = 1.4

# ================================================================= flying (physics step)
func _keys() -> Dictionary:
	if auto != null:
		return auto
	if busy:
		return {"fwd": 0.0, "turn": 0.0, "up": 0.0, "boost": false}
	var on := func(k: int) -> float: return 1.0 if Input.is_physical_key_pressed(k) else 0.0
	return {"fwd": clampf(on.call(KEY_W) + on.call(KEY_UP) - on.call(KEY_S) - on.call(KEY_DOWN), -1.0, 1.0),
		"turn": clampf(on.call(KEY_D) + on.call(KEY_RIGHT) - on.call(KEY_A) - on.call(KEY_LEFT), -1.0, 1.0),
		"up": on.call(KEY_SPACE) - on.call(KEY_CTRL), "boost": on.call(KEY_SHIFT) > 0.0}

func _lane_s(p: Vector3) -> float:
	return (Vector2(p.x, p.z) - lane_a).dot(lane_d)

func tick(dt: float) -> void:
	prev_pos = body.position
	var i := _keys()
	msg_t = maxf(msg_t - dt, 0.0)
	hit_cd = maxf(hit_cd - dt, 0.0)
	var p := body.position
	surf = surface(p)
	if landed:
		burn = 0.0
		if i["up"] > 0.0:
			landed = false
			vy = 2.0
			g._log({"stage": "fly_lift", "y": snappedf(p.y, 0.1)})
		else:
			bank = lerpf(bank, 0.0, minf(dt * 6.0, 1.0))
			pitch = lerpf(pitch, 0.0, minf(dt * 6.0, 1.0))
			return
	var d := dock_near(p, 14.0)
	if d != "" and p.y > 30.0:
		last_dock = d
	# ---- speed along the nose
	ring_t = maxf(ring_t - dt, 0.0)
	var want := 0.0
	burning = i["boost"] and i["fwd"] >= 0.0      # Shift alone also drives forward
	if burning and burn < 0.15:
		kick = 1.0
		g.sound.play("ignite", -5.0)
	burn = move_toward(burn, 1.0 if burning else 0.0, dt * (5.0 if burning else 2.2))
	if i["fwd"] > 0.0 or burning:
		want = SHIFT_V + extra_v if burning else CRUISE
	elif i["fwd"] < 0.0:
		want = -BACK_V
	if ring_t > 0.0 and i["fwd"] >= 0.0:
		want = maxf(want, lerpf(CRUISE, RING_V, ring_t / RING_T)) + (4.0 * ring_t / RING_T if burning else 0.0)
	var rate := (BURN_RATE if burning else 11.0) if want > v else 9.0
	if i["fwd"] < 0.0 and v > 0.0:
		rate = 24.0
	v = move_toward(v, want, rate * dt)
	yaw_v = lerpf(yaw_v, -float(i["turn"]) * TURN * lerpf(1.0, 0.78, clampf(absf(v) / RING_V, 0.0, 1.0)), minf(dt * 5.0, 1.0))
	# ---- the edge of the map turns the car back
	var out := Vector2(maxf(absf(p.x - (CW.X0 + CW.X1) * 0.5) - ((CW.X1 - CW.X0) * 0.5 - EDGE), 0.0), maxf(absf(p.z - (CW.Z0 + CW.Z1) * 0.5) - ((CW.Z1 - CW.Z0) * 0.5 - EDGE), 0.0))
	if out.length() > 0.0:
		var home := Vector2((CW.X0 + CW.X1) * 0.5 - p.x, (CW.Z0 + CW.Z1) * 0.5 - p.z)
		var off := wrapf(atan2(home.x, home.y) - yaw, -PI, PI)
		var k := clampf(out.length() / 14.0, 0.0, 1.0)
		if absf(off) > 0.5:
			yaw_v = lerpf(yaw_v, signf(off) * 1.9, k)
		if msg_t <= 0.0:
			say("Turning back to the city")
	yaw = wrapf(yaw + yaw_v * dt, -PI, PI)
	var f := Vector3(sin(yaw), 0, cos(yaw))
	# ---- height
	var up: float = i["up"]
	vy = lerpf(vy, up * LIFT, minf(dt * 3.6, 1.0))
	_guide(i, f, dt)
	land_msg = ""
	var floor_y: float = surf["y"] + HOVER
	if up < 0.0 and p.y < surf["y"] + 7.0:
		land_msg = why_not(p, yaw, surf)
		if land_msg == "" and absf(v) < 4.0:
			floor_y = surf["y"] + REST
			vy = maxf(vy, -clampf((p.y - floor_y) * 1.6 + 0.5, 0.5, LIFT))
			v = move_toward(v, 0.0, 14.0 * dt)
			if p.y <= floor_y + 0.06:
				landed = true
				_settle(floor_y)
				return
		elif land_msg == "":
			land_msg = "Slow down to land"
		if land_msg != "" and p.y < floor_y + 0.8:
			say(land_msg)
	if surf["kind"] == "pad" and up >= 0.0:
		floor_y = surf["y"] + 1.2
	if p.y < floor_y and up <= 0.0 or p.y < floor_y - 0.4:
		if floor_y - p.y < 4.0:          # further than that means it hangs beside a wall, not over a roof
			vy = maxf(vy, minf((floor_y - p.y) * 3.0, 6.0))
	elif vy < 0.0:
		vy = maxf(vy, -maxf((p.y - floor_y) * 2.6, 0.0))
	if p.y > TOP_Y:
		vy = minf(vy, (TOP_Y - p.y) * 2.0)
	# ---- move
	hv = hv.lerp(f * v, minf(dt * 4.2, 1.0))
	push = push.lerp(Vector3.ZERO, minf(dt * 5.0, 1.0))
	body.rotation = Vector3(0, yaw, 0)
	body.velocity = Vector3(hv.x, vy, hv.z) + push
	var asked := body.velocity
	var was_at := body.position
	body.move_and_slide()
	# wedged under a roof the engine frees the car in one leap: let it slide out over a few steps instead
	body.position = was_at + (body.position - was_at).limit_length(asked.length() * dt + 0.12)
	for k in body.get_slide_collision_count():
		var c := body.get_slide_collision(k)
		_hit(c.get_position(), c.get_normal(), maxf(-asked.dot(c.get_normal()), 0.0))
		if up < 0.0 and c.get_normal().y > 0.3 and msg_t <= 0.0:
			say("No room to land here")
	if body.get_slide_collision_count() > 0:
		var real := body.get_real_velocity()
		hv = Vector3(real.x, 0, real.z).limit_length(maxf(hv.length(), 1.0))
		v = clampf(v, -BACK_V, maxf(hv.dot(f) + 1.5, 1.5)) if v > 0.0 else maxf(v, hv.dot(f) - 1.5)
		if absf(real.y) < absf(vy):
			vy = real.y
	_cars()
	_ring_check(p)
	var lim := Vector3(clampf(body.position.x, CW.X0 + EDGE - 26.0, CW.X1 - EDGE + 26.0), clampf(body.position.y, 0.2, TOP_Y + 4.0), clampf(body.position.z, CW.Z0 + EDGE - 26.0, CW.Z1 - EDGE + 26.0))
	if not body.position.is_finite():
		reset_to_dock()
	elif lim != body.position:
		body.position = lim
	bank = lerpf(bank, clampf(yaw_v * (0.10 + absf(v) * 0.022), -0.62, 0.62), minf(dt * 5.0, 1.0))
	pitch = lerpf(pitch, clampf(-vy * 0.028 + (want - v) * 0.006, -0.32, 0.32), minf(dt * 4.0, 1.0))

func _settle(y: float) -> void:
	body.position.y = y
	v = 0.0
	vy = 0.0
	hv = Vector3.ZERO
	push = Vector3.ZERO
	yaw_v = 0.0
	g._log({"stage": "fly_land", "on": surf["kind"], "at": [snappedf(body.position.x, 0.1), snappedf(body.position.z, 0.1)]})

## a light hand on the wheel: near the next ring the car drifts towards its middle, unless the player steers away
func _guide(i: Dictionary, f: Vector3, dt: float) -> void:
	var k := next_hoop()
	if k < 0 or i["fwd"] <= 0.0 or i["up"] != 0.0:
		return
	var rel: Vector3 = hoops[k][0] - (body.position + Vector3(0, 0.7, 0))
	var ahead := rel.dot(f)
	var side := (rel - f * ahead - Vector3(0, rel.y, 0))
	if ahead < 1.0 or ahead > 34.0 or side.length() > 8.0 or absf(rel.y) > 12.0:
		return
	vy = lerpf(vy, clampf(rel.y / maxf(ahead / maxf(v, 6.0), 0.35), -7.0, 7.0), minf(dt * 5.0, 1.0))
	if i["turn"] == 0.0:
		push += side.limit_length(3.0) * 9.0 * dt      # push fades at 5 per second, so this settles near 1.8 m/s per metre off

## the ring ahead on any lane: in front of the nose, and hanging across our way
func next_hoop() -> int:
	var at := body.position + Vector3(0, 0.7, 0)
	var f := Vector3(sin(yaw), 0, cos(yaw))
	var best := -1
	var bd := 60.0
	for k in hoops.size():
		var rel: Vector3 = hoops[k][0] - at
		var ahead := rel.dot(f)
		if ahead < 1.0 or ahead > bd or absf(hoops[k][1].dot(f)) < 0.5 or Vector2(rel.x, rel.z).length() > ahead * 1.3 or absf(rel.y) > 14.0:
			continue
		best = k
		bd = ahead
	return best

## this ring is one of the lane's glowing ones, which light up by themselves
func own_ring(k: int) -> bool:
	return own_rings.has(k)

func _ring_check(from: Vector3) -> void:
	for r in rings:
		r["flash"] = maxf(r["flash"] - 1.0 / 60.0, 0.0)
	var a := from + Vector3(0, 0.7, 0)
	var b := body.position + Vector3(0, 0.7, 0)
	for k in hoops.size():
		var h: Array = hoops[k]
		if absf(h[0].x - b.x) > 6.0 or absf(h[0].z - b.z) > 6.0:
			continue
		var da: float = (a - h[0]).dot(h[1])
		var db: float = (b - h[0]).dot(h[1])
		if (da > 0.0) == (db > 0.0) or a.lerp(b, da / (da - db)).distance_to(h[0]) >= 2.75:
			continue
		ring_t = RING_T
		v = maxf(v, 0.0) if v < CRUISE * 0.5 else maxf(v, RING_V - 4.0)
		passed += 1
		if own_rings.has(k):
			own_rings[k]["flash"] = 0.9
		g._log({"stage": "fly_ring", "n": k, "lane": h[2], "speed": snappedf(hv.length(), 0.1)})
		ring_passed.emit(k)
	var me := body.position + Vector3(0, 0.7, 0)
	for h in hoops:
		var rel: Vector3 = me - h[0]
		if absf(rel.y) > 5.6 or rel.length_squared() > 32.0:
			continue
		var ax := rel.dot(h[1])
		var flat: Vector3 = rel - h[1] * ax
		var rad := flat.length()
		var tube := Vector2(ax, rad - 3.8)
		if tube.length() < 1.05:
			var away: Vector3 = (h[1] * tube.x + flat / maxf(rad, 0.01) * tube.y).normalized()
			body.move_and_collide(away * (1.05 - tube.length()))
			_hit(me - away, away, maxf(-Vector3(hv.x, vy, hv.z).dot(away), 0.0))

func _hit(at: Vector3, n: Vector3, hard: float) -> void:
	if hard < 2.5 or hit_cd > 0.0:
		return
	hit_cd = 0.25
	hits += 1
	bumped.emit()
	push += n * minf(hard * 0.25, 4.0)
	v *= 0.55
	hv *= 0.7
	ring_t = 0.0
	sparks.position = at
	sparks.direction = n
	sparks.restart()
	sparks.emitting = true
	g._log({"stage": "fly_hit", "hard": snappedf(hard, 0.1), "at": [snappedf(at.x, 0.1), snappedf(at.y, 0.1), snappedf(at.z, 0.1)]})

## other flying cars are not in the physics world: keep a car's length from them
func _cars() -> void:
	var p := body.position
	for c in g.traffic.cars:
		_part(p, Vector3(c.pos.x, g.traffic.alt(c), c.pos.z), c.heading)
	for o in others:
		_part(p, o["node"].position, o["node"].basis.z)

func _part(p: Vector3, q: Vector3, h: Vector3) -> void:
	var rel := p - q
	if absf(rel.y) > 1.7 or absf(rel.x) > 5.5 or absf(rel.z) > 5.5:
		return
	var l := clampf(rel.dot(h), -1.6, 1.6)
	var o := rel - h * l
	o.y *= 1.4
	if o.length() < 2.9:
		var n := o.normalized() if o.length() > 0.05 else Vector3.UP
		body.move_and_collide(n * (2.9 - o.length()))
		_hit(p - n, n, maxf(-hv.dot(n), 0.0))

# ================================================================= every drawn frame
func frame(dt: float) -> void:
	var fr := Engine.get_physics_interpolation_fraction()
	var pos := prev_pos.lerp(body.position, fr) if not landed else body.position
	var bob := 0.0
	if not landed:
		bob = sin(g.clock * 1.9) * 0.10 * clampf(1.0 - absf(v) / 8.0, 0.0, 1.0)
	vis.transform = Transform3D(Basis(Vector3.UP, yaw + yaw_v * (fr - 1.0) / 60.0) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, -bank), pos + Vector3(0, bob, 0))
	_company_move(dt)
	var power := 0.0 if landed else clampf(absf(v) / CRUISE, 0.0, 1.0) + (1.0 if ring_t > 0.0 else 0.0) * ring_t / RING_T
	trail_mat.set_shader_parameter("power", power)
	kick = maxf(kick - dt * 3.2, 0.0)
	var fire := 0.0 if landed else burn
	flame_mat.set_shader_parameter("power", fire * 1.7)
	for t in flames:
		t.visible = fire > 0.03
		t.scale = Vector3(0.6 + 0.4 * fire + 0.35 * kick, 0.3 + (3.4 + 0.5 * sin(g.clock * 31.0)) * fire + 2.2 * kick * fire, 1)
	cinders.emitting = fire > 0.5
	for t in trails:
		t.visible = power > 0.03
		t.scale = Vector3(1, 0.3 + 5.0 * power, 1)
	var low: bool = not landed and body.position.y - surf["y"] < 7.0
	gust.emitting = low
	if low:
		gust.position = Vector3(pos.x, surf["y"] + 0.15, pos.z)
	_camera(dt, pos)
	drift += Vector3(1.4, -3.0, 0.6) * dt
	drift = Vector3(fposmod(drift.x, 44.0), fposmod(drift.y, 44.0), fposmod(drift.z, 44.0))
	flake_mat.set_shader_parameter("drift", drift)
	flake_mat.set_shader_parameter("cam_vel", Vector3(hv.x, vy, hv.z))
	var nxt = own_rings.get(next_hoop())
	for r in rings:
		var on: bool = nxt != null and is_same(r, nxt)
		var k: float = r["flash"]
		var c := Color(0.25, 0.85, 1.0) * (1.6 + 0.5 * sin(g.clock * 5.0)) if on else Color(0.55, 0.16, 0.42)
		r["mat"].albedo_color = c.lerp(Color(3.0, 3.0, 3.0), clampf(k * 1.2, 0.0, 1.0))
		r["node"].scale = Vector3.ONE * (1.0 + 0.14 * sin(clampf(k / 0.9, 0.0, 1.0) * PI))
	var vs := get_viewport().get_visible_rect().size
	speed_label.text = "%d km/h" % int(hv.length() * 3.6)
	speed_label.position = Vector2(vs.x - speed_label.size.x - 40.0, vs.y - 80.0)
	g.prompt.text = msg if msg_t > 0.0 else ("Space  Lift off        E  Get out" if landed else "")
	g.prompt.position = Vector2((vs.x - g.prompt.size.x) * 0.5, vs.y * 0.90)

func _camera(dt: float, pos: Vector3) -> void:
	var quick := clampf(absf(v) / RING_V, 0.0, 1.0)
	cam_yaw = lerp_angle(cam_yaw, yaw, 1.0 - exp(-dt * 4.0))
	cam_roll = lerpf(cam_roll, clampf(bank * 0.28, -0.17, 0.17), 1.0 - exp(-dt * 4.0))
	var back := Vector3(-sin(cam_yaw), 0, -cos(cam_yaw))
	var from := pos + Vector3(0, 1.1, 0)
	var off := back * (lerpf(7.4, 8.8, quick) + 1.5 * burn) + Vector3(0, 2.7 - clampf(vy * 0.10, -0.9, 0.9), 0)
	if swing < 1.0:                    # from high over the street down to behind the car
		swing = minf(swing + dt / 1.15, 1.0)
		var e := 1.0 - pow(1.0 - swing, 3.0)
		off = (CW.cam_basis().z * 13.0 + Vector3(0, 9.0, 0)).lerp(off, e)
	var full := off.length()
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.45
	q.shape = ball
	q.collision_mask = 3
	q.exclude = [body.get_rid(), g.player.get_rid()]
	q.transform = Transform3D(Basis(), from)
	q.motion = off
	var clear: float = get_world_3d().direct_space_state.cast_motion(q)[0] * full
	cam_len = minf(clear, lerpf(cam_len, full, 1.0 - exp(-dt * 3.0)))
	cam_pos = from + off.normalized() * maxf(cam_len, 0.6)
	var aim := pos + Vector3(0, 1.5, 0) - back * lerpf(5.0, 9.0, quick) + Vector3(0, clampf(vy * 0.10, -1.2, 1.2), 0)
	if swing < 1.0:
		aim = (pos + Vector3(0, 0.8, 0)).lerp(aim, 1.0 - pow(1.0 - swing, 3.0))
	g.cam.global_transform = Transform3D(Basis.looking_at(aim - cam_pos, Vector3.UP) * Basis(Vector3.BACK, cam_roll), cam_pos)
	g.cam.fov = lerpf(g.cam.fov, lerpf(62.0, 82.0, quick) + 9.0 * burn + 5.0 * kick, 1.0 - exp(-dt * (6.0 if burning else 3.0)))

func _company_move(dt: float) -> void:
	for o in others:
		o["t"] = fposmod(o["t"] + dt * 13.0 / o["len"], 1.0)
		var t: float = o["t"]
		var d: Vector2 = (o["b"] - o["a"]) / o["len"]
		var side := Vector2(-d.y, d.x) * 1.5
		var p: Vector2 = o["a"].lerp(o["b"], t) + side
		var gap: float = o["node"].position.distance_to(vis.position)
		o["lift"] = move_toward(o.get("lift", 0.0), 6.5 if gap < 26.0 else 0.0, (7.0 if gap < 26.0 else 2.0) * dt)      # over the player, never into them
		o["node"].position = Vector3(p.x, _far_y(t) + _over_at(o, t) + o["lift"], p.y)
		o["node"].rotation = Vector3(-atan(cos(t * PI) * PI * 10.0 / o["len"]), atan2(d.x, d.y), 0)

## on the street: a small pointer to the waiting car, and nobody walks through it
func street_frame() -> void:
	if note_t > 0.0 and not g.in_room:
		note_t -= get_process_delta_time()
		_show_finder(msg, g.player.position + Vector3(0, 3.4, 0))
		return
	var on: bool = (landed or coming) and not g.in_room and not busy
	var d: float = g.player.position.distance_to(body.position)
	if not on or d <= 9.0 and not coming or d >= 260.0:
		finder.visible = false
		return
	_show_finder("Your car is coming" if coming else ("Your car  %d m      C  Call it" % int(d)), body.position + Vector3(0, 2.6, 0))

func _show_finder(text: String, at: Vector3) -> void:
	finder.visible = true
	finder.text = text
	var vs := get_viewport().get_visible_rect().size
	var s: Vector2 = g.cam.unproject_position(at) - finder.size * 0.5
	finder.position = s.clamp(Vector2(26, 70), vs - finder.size - Vector2(26, 26))

func street_tick(dt: float) -> void:
	_stands_tick(dt)
	if coming:
		_call_tick(dt)
		return
	if not landed:
		return
	var f := Vector3(sin(yaw), 0, cos(yaw))
	var r := Vector3(f.z, 0, -f.x)
	for n in g.mgr.npcs:
		var rel: Vector3 = n.position - body.position
		if not n.visible or absf(rel.x) > 3.0 or absf(rel.z) > 3.0:
			continue
		var ex := 1.65 - absf(rel.dot(r))
		var ez := 2.55 - absf(rel.dot(f))
		if ex > 0.0 and ez > 0.0:
			var side: Vector3 = (r * signf(rel.dot(r)) if ex < ez else f * signf(rel.dot(f)))
			n.position = g.city.nav_point(n.position + side * minf(minf(ex, ez), 2.0 * dt))
