class_name StreetWorld
extends RefCounted
## Builds the hidden 3D Rust Brooklyn street. Same code for the paint render and the game.

const X_MIN := -30.0
const X_MAX := 30.0
const CAM_PITCH := -36.0
const CAM_SIZE := 22.0           # ortho height in metres
const CAM_DIST := 60.0
const CAM_TARGET_Y := 5.0
const CAM_TARGET_Z := -6.0
const PAINT_W := 2880
const PAINT_H := 768

static var surfaces: Array[MeshInstance3D] = []


static func cam_transform(x: float) -> Transform3D:
	var b := Basis.from_euler(Vector3(deg_to_rad(CAM_PITCH), 0, 0))
	var target := Vector3(x, CAM_TARGET_Y, CAM_TARGET_Z)
	return Transform3D(b, target + b.z * CAM_DIST)


static func setup_cam(cam: Camera3D, x: float, size := CAM_SIZE) -> void:
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.size = size
	cam.near = 1.0
	cam.far = 160.0
	cam.global_transform = cam_transform(x)


static func _mat(c: Color, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	if glow > 0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
	return m


static func box(root: Node3D, pos: Vector3, size: Vector3, c: Color, collide := true, glow := 0.0) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = _mat(c, glow)
	root.add_child(mi)
	surfaces.append(mi)
	if collide:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		sb.position = pos
		sb.add_child(cs)
		root.add_child(sb)


static func cyl(root: Node3D, pos: Vector3, r: float, h: float, c: Color, rot := Vector3.ZERO, collide := true, half := false) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = 32
	mi.mesh = cm
	mi.position = pos
	mi.rotation_degrees = rot
	mi.material_override = _mat(c)
	root.add_child(mi)
	surfaces.append(mi)
	if collide:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = r
		sh.height = h
		cs.shape = sh
		sb.position = pos
		sb.rotation_degrees = rot
		sb.add_child(cs)
		root.add_child(sb)


static func windows(root: Node3D, x0: float, x1: float, y0: float, rows: int, z: float, gap := 1.6) -> void:
	for r in rows:
		var x := x0
		while x <= x1:
			box(root, Vector3(x, y0 + r * 2.6, z), Vector3(0.9, 1.2, 0.08), Color(1.0, 0.72, 0.35), false, 1.2)
			x += gap


static func grp(root: Node3D, pos: Vector3, yaw: float) -> Node3D:
	var g := Node3D.new()
	g.position = pos
	g.rotation_degrees.y = yaw
	root.add_child(g)
	return g


static func build(root: Node3D) -> void:
	surfaces.clear()
	var rust := Color(0.55, 0.3, 0.2)
	var rust2 := Color(0.45, 0.38, 0.32)
	var metal := Color(0.42, 0.46, 0.5)
	var snow := Color(0.8, 0.84, 0.9)
	var road := Color(0.35, 0.37, 0.42)
	var wood := Color(0.4, 0.27, 0.18)
	# ground: road, sidewalks, snow banks
	box(root, Vector3(0, -0.25, 1.5), Vector3(110, 0.5, 9), road)
	box(root, Vector3(0, -0.1, -4.0), Vector3(110, 0.4, 3), Color(0.6, 0.62, 0.66))
	box(root, Vector3(0, -0.1, 7.0), Vector3(110, 0.4, 3), Color(0.6, 0.62, 0.66))
	box(root, Vector3(0, -0.2, -20), Vector3(110, 0.6, 30), snow)
	box(root, Vector3(0, -0.2, 14), Vector3(110, 0.6, 12), snow)
	# back wall of far city (sky stand-in) so the paint camera sees no void
	box(root, Vector3(0, 18, -46), Vector3(120, 60, 1), Color(0.55, 0.66, 0.8), false)
	for i in 26:
		var x := -50.0 + i * 4.0
		var h := 9.0 + float((i * 37) % 13) * 1.5
		var zb := -27.0 - float((i * 17) % 5) * 1.5
		box(root, Vector3(x, h * 0.5, zb), Vector3(3.4, h, 3.4), Color(0.4, 0.46, 0.58).lerp(Color(0.5, 0.4, 0.38), float(i % 3) * 0.3), false)
		box(root, Vector3(x, h + 0.2, zb), Vector3(3.6, 0.4, 3.6), snow, false)
		windows(root, x - 0.8, x + 0.8, 2.5, int(h / 2.8), zb + 1.75, 1.6)
	# filler homes between and behind the main four
	var fill := [[-44, -11, 10, 6, 7], [-34, -12, -8, 7, 9], [-15, -18, 14, 6, 11], [-1, -17, -6, 5, 8],
		[13, -19, 20, 6, 12], [33, -11, 15, 7, 8], [43, -12, -10, 6, 10], [30, -20, 0, 6, 13], [-28, -20, 5, 6, 12]]
	for f in fill:
		var fg := grp(root, Vector3(f[0], 0, f[1]), float(f[2]))
		var col: Color = [rust, rust2, metal, Color(0.36, 0.4, 0.46)][abs(int(f[0])) % 4]
		box(fg, Vector3(0, f[4] * 0.5, 0), Vector3(f[3], f[4], 5), col)
		box(fg, Vector3(0, f[4] + 0.25, 0), Vector3(f[3] + 0.6, 0.5, 5.6), snow)
		windows(fg, -f[3] * 0.5 + 1.0, f[3] * 0.5 - 1.0, 2.2, int(f[4] / 2.8), 2.55, 1.6)
	# --- house 1: stacked tin shack, turned
	var g := grp(root, Vector3(-22, 0, -10), 22)
	box(g, Vector3(0, 2.5, 0), Vector3(8, 5, 6), rust)
	box(g, Vector3(1, 6.5, -0.5), Vector3(6, 3, 5), rust2)
	box(g, Vector3(1, 8.3, -0.5), Vector3(7, 0.6, 6), snow)
	box(g, Vector3(0, 5.2, 0), Vector3(9, 0.4, 7), snow)
	box(g, Vector3(0, 1.2, 3.1), Vector3(1.4, 2.4, 0.2), wood)
	windows(g, -3, 3, 2.8, 1, 3.05, 2.0)
	windows(g, -1, 2.6, 6.6, 1, 2.05, 1.8)
	cyl(g, Vector3(3, 10, -1), 0.35, 4, metal)
	box(g, Vector3(-4.5, 1.0, 3), Vector3(1.2, 2, 1.2), wood)
	# --- house 2: half-dome hut, turned the other way
	g = grp(root, Vector3(-7, 0, -10), -18)
	cyl(g, Vector3(0, 0, 0), 4.2, 9, rust2, Vector3(0, 0, 90))
	box(g, Vector3(0, 0.9, 4.6), Vector3(1.6, 2.2, 0.3), wood)
	box(g, Vector3(0, 2.9, 4.7), Vector3(2.6, 0.3, 1.0), snow, false)
	box(g, Vector3(-2.5, 2.0, 4.5), Vector3(1.0, 1.0, 0.1), Color(1, 0.72, 0.35), false, 1.2)
	box(g, Vector3(2.5, 2.0, 4.5), Vector3(1.0, 1.0, 0.1), Color(1, 0.72, 0.35), false, 1.2)
	cyl(g, Vector3(2, 5.5, -1), 0.3, 3, metal)
	# --- house 3: stair tower
	g = grp(root, Vector3(6, 0, -11), 30)
	box(g, Vector3(0, 7, 0), Vector3(5, 14, 5), rust)
	box(g, Vector3(0, 14.3, 0), Vector3(5.6, 0.6, 5.6), snow)
	windows(g, -1.4, 1.4, 2.5, 5, 2.55, 1.4)
	for st in 7:
		box(g, Vector3(3.2, 0.9 + st * 1.9, 2.8 - (st % 2) * 1.6), Vector3(1.4, 0.2, 1.6), metal, false)
	box(g, Vector3(3.9, 7, 2), Vector3(0.15, 14, 0.15), metal, false)
	# --- house 4: shop with awning
	g = grp(root, Vector3(21, 0, -10), -12)
	box(g, Vector3(0, 3, 0), Vector3(10, 6, 6), Color(0.35, 0.4, 0.45))
	box(g, Vector3(0, 3.6, 3.4), Vector3(10.4, 0.25, 1.6), Color(0.7, 0.3, 0.25), false)
	box(g, Vector3(0, 1.5, 3.05), Vector3(6, 2.4, 0.1), Color(1, 0.72, 0.35), false, 1.0)
	box(g, Vector3(0, 6.2, 0), Vector3(10.6, 0.4, 6.6), snow)
	box(g, Vector3(0, 7.6, 0), Vector3(3, 2.4, 0.2), Color(0.3, 0.8, 0.95), false, 1.0)
	# lamps, crates, bins along the sidewalk
	for x in [-26.0, -14.0, -1.0, 13.0, 26.0]:
		cyl(root, Vector3(x, 2.2, -2.8), 0.12, 4.4, metal)
		box(root, Vector3(x, 4.5, -2.4), Vector3(0.5, 0.3, 0.9), Color(1, 0.8, 0.5), false, 3.0)
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(x, 4.2, -2.0)
		lamp.light_color = Color(1, 0.75, 0.45)
		lamp.light_energy = 2.0
		lamp.omni_range = 8
		root.add_child(lamp)
	box(root, Vector3(-3, 0.5, -3.5), Vector3(1, 1, 1), wood)
	box(root, Vector3(-2, 0.4, -3.4), Vector3(0.8, 0.8, 0.8), wood)
	box(root, Vector3(15, 0.6, 7.5), Vector3(1.2, 1.2, 0.8), metal)
	box(root, Vector3(-17, 0.6, 7.5), Vector3(3, 0.5, 0.6), wood)
	# invisible end walls
	for x in [X_MIN - 0.5, X_MAX + 0.5]:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(1, 10, 40)
		cs.shape = sh
		sb.position = Vector3(x, 5, 0)
		sb.add_child(cs)
		root.add_child(sb)
	# light
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.light_energy = 0.55
	sun.light_color = Color(0.85, 0.9, 1.0)
	sun.shadow_enabled = true
	root.add_child(sun)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.55, 0.66, 0.8)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.6, 0.68, 0.82)
	e.ambient_light_energy = 0.45
	env.environment = e
	root.add_child(env)
