class_name CityWorld
extends RefCounted
## The whole snowy city as hidden 3D, shaped like the owner's master map
## (Open-City Master Map, NYC-scale). Borough outlines, rivers and the 11
## connectors are traced from that map (image pixels -> metres, 0.4 m per px).
## Buildings copy the shapes in each borough's anime exterior sheet and are
## scattered freely, with winding streets from every bridge to the borough hub.

const PX := 0.4                    # metres per map pixel
const MAP_CX := 676.0
const MAP_CY := 440.0
const X0 := -232.0
const X1 := 262.0
const Z0 := -160.0
const Z1 := 172.0
const CAM_PITCH := -35.0
const CAM_YAW := 45.0
const CAM_DIST := 300.0
const TILE_SIZE := 22.0
const TILE_W := 1344
const TILE_H := 768

# borough outlines in map pixels (x right, y down = south)
const POLY_PX := {
	"tower_core": [[565, 87], [820, 80], [870, 185], [770, 215], [550, 215], [500, 158]],
	"amber_midtown": [[450, 243], [778, 215], [863, 357], [820, 465], [465, 487], [400, 372]],
	"upper_terraces": [[150, 193], [408, 180], [422, 370], [370, 500], [172, 472], [122, 330]],
	"steam_seam": [[370, 498], [905, 465], [950, 543], [555, 585], [337, 563]],
	"rust_brooklyn": [[555, 585], [850, 557], [935, 660], [905, 800], [642, 828], [521, 728]],
	"dead_queens_frozen_bay": [[918, 248], [1248, 230], [1312, 487], [1220, 713], [968, 640], [920, 460]],
}
# connectors traced from the map: [label, a, b, gated]
const LINKS_PX := [
	["Observatory Ridge Road", [403, 199], [522, 177], false],
	["North Perimeter Avenue", [662, 202], [645, 231], false],
	["North Icefield Road", [839, 182], [922, 262], false],
	["West River Skybridge", [408, 319], [437, 328], false],
	["East Ice Causeway", [845, 381], [922, 387], false],
	["Heat Wall Gate", [670, 458], [679, 482], true],
	["West Suspension Overpass", [365, 482], [412, 510], false],
	["East Freight Rail Bridge", [905, 507], [934, 507], false],
	["Steam-Pipe Catacombs", [560, 557], [598, 600], false],
	["Gate 4 Footbridge", [692, 543], [702, 582], true],
	["Frozen Bay Ice Crossing", [908, 672], [973, 646], false],
]
const RIVERS_PX := [
	[[415, 20], [400, 200], [405, 380], [430, 560], [470, 720], [495, 880]],
	[[878, 20], [868, 200], [880, 380], [905, 560], [935, 720], [955, 880]],
]
const HUB_PX := {
	"tower_core": [690, 150], "amber_midtown": [630, 355], "upper_terraces": [270, 335],
	"steam_seam": [640, 525], "rust_brooklyn": [720, 690], "dead_queens_frozen_bay": [1110, 470],
}
const BAY_PX := [[975, 560], [1150, 600], [1215, 700], [975, 640]]

static var surfaces: Array[MeshInstance3D] = []
static var _rng := RandomNumberGenerator.new()
static var polys := {}            # area -> PackedVector2Array (x, z metres)
static var links := []            # [label, Vector2 a, Vector2 b, gated]
static var roads := []            # [Vector2 a, Vector2 b] street segments
static var doors := []            # {pos: Vector2, room: String, area: String, name: String}
static var _door_n := {}

# rooms (2D anime pictures) each borough's doors lead to, in turn
const ROOMS := {
	"rust_brooklyn": ["00_references/master_style_boys_workshop.jpg", "01_boroughs/rust_brooklyn/interior_RB_R1.jpg",
		"01_boroughs/rust_brooklyn/interior_RB_R2.jpg", "03_story_landmarks_and_hero_rooms/prosthetic_chop_shop_interior.jpg",
		"01_boroughs/rust_brooklyn/interior_RB_R3.jpg"],
	"steam_seam": ["01_boroughs/steam_seam/interior_SS_R1.jpg", "01_boroughs/steam_seam/interior_SS_R2.jpg", "01_boroughs/steam_seam/interior_SS_R3.jpg"],
	"amber_midtown": ["01_boroughs/amber_midtown/interior_AM_R1.jpg", "03_story_landmarks_and_hero_rooms/warm_city_robot_repair_bay_interior.jpg",
		"01_boroughs/amber_midtown/interior_AM_R2.jpg", "01_boroughs/amber_midtown/interior_AM_R3.jpg"],
	"upper_terraces": ["01_boroughs/upper_terraces/interior_mothers_quarters_hero.jpg", "01_boroughs/upper_terraces/interior_UT_R2.jpg",
		"01_boroughs/upper_terraces/interior_UT_R3.jpg"],
	"dead_queens_frozen_bay": ["01_boroughs/dead_queens_frozen_bay/interior_DQ_R1.jpg", "01_boroughs/dead_queens_frozen_bay/interior_DQ_R2.jpg",
		"01_boroughs/dead_queens_frozen_bay/interior_DQ_R3.jpg"],
}
const LOBBY := "02_infrastructure_and_vehicles/business_tower_lobby.jpg"


## Front door of a building placed at p facing yaw (deg). Every grand building and
## every third house gets one. Uses no random numbers so the layout never changes.
static func _door(area: String, kind: String, p: Vector2, yaw: float, rad: float) -> void:
	var n: int = _door_n.get(area, 0)
	_door_n[area] = n + 1
	var grand := kind in ["am_arcology", "am_biz", "ss_mega", "rb_block", "ut_spire", "dq_beacon"]
	if not grand and n % 3 != 0:
		return
	var room: String
	if kind in ["am_arcology", "am_biz"]:
		room = LOBBY
	else:
		var list: Array = ROOMS.get(area, [])
		if list.is_empty():
			return
		room = list[(n / 3) % list.size()]
	var f := Vector2(sin(deg_to_rad(yaw)), cos(deg_to_rad(yaw)))
	doors.append({"pos": p + f * (rad + 1.4), "room": room, "area": area, "kind": kind})



static func m(p) -> Vector2:
	return Vector2((p[0] - MAP_CX) * PX, (p[1] - MAP_CY) * PX)


static func _init_shapes() -> void:
	if not polys.is_empty():
		return
	for k in POLY_PX:
		var pa := PackedVector2Array()
		for p in POLY_PX[k]:
			pa.append(m(p))
		polys[k] = pa
	for l in LINKS_PX:
		var a := m(l[1])
		var b := m(l[2])
		var d := (b - a).normalized()
		links.append([l[0], a - d * 6.0, b + d * 6.0, l[3]])


# ---------------------------------------------------------------- camera

static func cam_basis() -> Basis:
	return Basis.from_euler(Vector3(deg_to_rad(CAM_PITCH), deg_to_rad(CAM_YAW), 0), EULER_ORDER_YXZ)


## Camera whose screen centre sits at screen-space point s (right, up) in metres.
static func cam_at(s: Vector2) -> Transform3D:
	var b := cam_basis()
	return Transform3D(b, b.x * s.x + b.y * s.y + b.z * CAM_DIST)


static func to_screen(p: Vector3) -> Vector2:
	var b := cam_basis()
	return Vector2(p.dot(b.x), p.dot(b.y))


static func setup_cam(cam: Camera3D, s: Vector2, size := TILE_SIZE) -> void:
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.size = size
	cam.near = 20.0
	cam.far = 520.0
	cam.global_transform = cam_at(s)



# ---------------------------------------------------------------- mesh helpers

static func _mat(c: Color, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
	return m


static func _add(root: Node3D, mesh: Mesh, pos: Vector3, rot: Vector3, c: Color, glow: float, shape: Shape3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot
	mi.material_override = _mat(c, glow)
	root.add_child(mi)
	surfaces.append(mi)
	if shape != null:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = shape
		sb.position = pos
		sb.rotation_degrees = rot
		sb.add_child(cs)
		root.add_child(sb)
	return mi


static func box(root: Node3D, pos: Vector3, size: Vector3, c: Color, collide := true, glow := 0.0, rot := Vector3.ZERO) -> void:
	var m := BoxMesh.new()
	m.size = size
	var sh: Shape3D = null
	if collide:
		sh = BoxShape3D.new()
		(sh as BoxShape3D).size = size
	_add(root, m, pos, rot, c, glow, sh)


static func cyl(root: Node3D, pos: Vector3, r_bot: float, r_top: float, h: float, c: Color, collide := true, rot := Vector3.ZERO, seg := 24, glow := 0.0) -> void:
	var m := CylinderMesh.new()
	m.bottom_radius = r_bot
	m.top_radius = r_top
	m.height = h
	m.radial_segments = seg
	var sh: Shape3D = null
	if collide:
		sh = CylinderShape3D.new()
		(sh as CylinderShape3D).radius = max(r_bot, r_top)
		(sh as CylinderShape3D).height = h
	_add(root, m, pos, rot, c, glow, sh)


static func dome(root: Node3D, pos: Vector3, r: float, c: Color, glow := 0.0) -> void:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r
	m.is_hemisphere = true
	_add(root, m, pos, Vector3.ZERO, c, glow, null)


static func prism(root: Node3D, pos: Vector3, size: Vector3, c: Color, collide := true, rot := Vector3.ZERO) -> void:
	var m := PrismMesh.new()
	m.size = size
	var sh: Shape3D = null
	if collide:
		sh = BoxShape3D.new()
		(sh as BoxShape3D).size = Vector3(size.x * 0.7, size.y, size.z)
	_add(root, m, pos, rot, c, 0.0, sh)


static func grp(root: Node3D, pos: Vector3, yaw: float) -> Node3D:
	var g := Node3D.new()
	g.position = pos
	g.rotation_degrees.y = yaw
	root.add_child(g)
	return g


static func win(root: Node3D, x0: float, x1: float, y0: float, rows: int, z: float, gap := 1.7, w := 0.9, h := 1.2) -> void:
	for r in rows:
		var x := x0
		while x <= x1 + 0.01:
			box(root, Vector3(x, y0 + r * 2.7, z), Vector3(w, h, 0.08), WIN, false, 1.2)
			x += gap


static func ring_win(root: Node3D, y: float, r: float, n: int) -> void:
	for i in n:
		var a := TAU * i / n
		box(root, Vector3(sin(a) * r, y, cos(a) * r), Vector3(0.9, 1.2, 0.08), WIN, false, 1.2, Vector3(0, rad_to_deg(a), 0))


static func snow_cap(root: Node3D, pos: Vector3, size: Vector3) -> void:
	box(root, pos, Vector3(size.x + 0.5, 0.45, size.z + 0.5), SNOW, false)


static func tree(root: Node3D, pos: Vector3, h := 5.0) -> void:
	cyl(root, pos + Vector3(0, 0.6, 0), 0.2, 0.2, 1.2, WOOD, true, Vector3.ZERO, 6)
	cyl(root, pos + Vector3(0, 1.2 + h * 0.5, 0), h * 0.3, 0.0, h, PINE, false, Vector3.ZERO, 10)


static func lamp(root: Node3D, pos: Vector3) -> void:
	cyl(root, pos + Vector3(0, 2.2, 0), 0.12, 0.12, 4.4, METAL, true, Vector3.ZERO, 8)
	box(root, pos + Vector3(0, 4.5, 0), Vector3(0.6, 0.35, 0.6), LAMP, false, 2.0)

# ---------------------------------------------------------------- palette

const SNOW := Color(0.82, 0.86, 0.92)
const ICE := Color(0.55, 0.7, 0.82)
const WATER := Color(0.2, 0.3, 0.42)
const ROAD := Color(0.36, 0.38, 0.44)
const WALK := Color(0.6, 0.62, 0.67)
const WIN := Color(1.0, 0.72, 0.35)
const LAMP := Color(1.0, 0.82, 0.55)
const METAL := Color(0.4, 0.45, 0.5)
const STEEL := Color(0.32, 0.38, 0.46)
const RUST := Color(0.55, 0.3, 0.2)
const RUST2 := Color(0.45, 0.36, 0.3)
const WOOD := Color(0.4, 0.27, 0.18)
const IVORY := Color(0.86, 0.82, 0.74)
const TEAL := Color(0.25, 0.42, 0.5)
const STONE := Color(0.5, 0.5, 0.52)
const PINE := Color(0.2, 0.35, 0.3)
const AMBER := Color(1.0, 0.65, 0.3)
const BLACK := Color(0.08, 0.09, 0.12)

# ---------------------------------------------------------------- building kinds (from the anime sheets)

static func rb_shack(g: Node3D) -> void:          # stacked tin shack with outside stairs
	var c: Color = [RUST, RUST2, Color(0.5, 0.42, 0.32)][_rng.randi() % 3]
	box(g, Vector3(0, 2.5, 0), Vector3(7, 5, 6), c)
	box(g, Vector3(0.8, 6.6, -0.4), Vector3(5, 3.2, 4.6), RUST2)
	prism(g, Vector3(0.8, 9.0, -0.4), Vector3(5.6, 1.6, 5.0), RUST, false)
	snow_cap(g, Vector3(0, 5.2, 0), Vector3(7, 0, 6))
	win(g, -2.4, 2.4, 2.4, 1, 3.05, 2.4)
	win(g, -0.8, 2.6, 6.4, 1, 1.95, 1.7)
	box(g, Vector3(-1.5, 1.2, 3.1), Vector3(1.3, 2.4, 0.2), WOOD, false)
	for s in 5:
		box(g, Vector3(3.9, 0.5 + s * 1.0, 2.0 - s * 0.9), Vector3(1.2, 0.2, 1.0), METAL, false)
	cyl(g, Vector3(-2.5, 9.0, -1.5), 0.3, 0.3, 4, METAL, false, Vector3.ZERO, 8)


static func rb_dome(g: Node3D) -> void:           # half-cylinder dome hut
	cyl(g, Vector3(0, 0, 0), 3.8, 3.8, 8, RUST2, true, Vector3(90, 0, 0), 24)
	box(g, Vector3(0, 1.1, 4.1), Vector3(1.5, 2.2, 0.3), WOOD, false)
	box(g, Vector3(-2.0, 1.8, 4.05), Vector3(0.9, 0.9, 0.1), WIN, false, 1.2)
	box(g, Vector3(2.0, 1.8, 4.05), Vector3(0.9, 0.9, 0.1), WIN, false, 1.2)
	cyl(g, Vector3(1.5, 4.6, -1.5), 0.3, 0.3, 2.5, METAL, false, Vector3.ZERO, 8)


static func rb_tower(g: Node3D) -> void:          # tall stair tower
	var h := _rng.randf_range(11, 16)
	box(g, Vector3(0, h * 0.5, 0), Vector3(4.6, h, 4.6), RUST)
	box(g, Vector3(0, h + 1.2, 0), Vector3(3.4, 2.4, 3.4), RUST2)
	snow_cap(g, Vector3(0, h + 2.5, 0), Vector3(3.4, 0, 3.4))
	win(g, -1.2, 1.2, 2.4, int(h / 2.7), 2.35, 1.2)
	for s in int(h / 1.9):
		box(g, Vector3(3.0, 0.9 + s * 1.9, 1.4 - (s % 2) * 2.2), Vector3(1.4, 0.2, 2.0), METAL, false)
	box(g, Vector3(3.7, h * 0.5, 0), Vector3(0.15, h, 0.15), METAL, false)


static func ss_stack(g: Node3D) -> void:          # stacked boxy pipe blocks
	var n := _rng.randi_range(3, 5)
	for i in n:
		var p := Vector3(_rng.randf_range(-2.5, 2.5), 2.0 + i * 3.4, _rng.randf_range(-2.0, 2.0))
		box(g, p, Vector3(4.2, 3.2, 3.8), STEEL, i == 0)
		snow_cap(g, p + Vector3(0, 1.75, 0), Vector3(4.2, 0, 3.8))
		win(g, p.x - 1.0, p.x + 1.0, p.y - 0.2, 1, p.z + 1.95, 2.0)
	box(g, Vector3(0, 1.6, 0), Vector3(7, 3.2, 6), STEEL)
	cyl(g, Vector3(2.8, n * 3.4 + 2.0, -1.5), 0.45, 0.45, 5, METAL, false, Vector3.ZERO, 10)
	cyl(g, Vector3(-3.8, 4, 0), 0.5, 0.5, 8, METAL, false, Vector3(0, 0, 0), 10)
	box(g, Vector3(0, 3.4, 3.4), Vector3(5, 0.25, 1.4), TEAL, false)


static func ss_smoke(g: Node3D) -> void:          # tall narrow smokestack tower
	var h := _rng.randf_range(14, 20)
	box(g, Vector3(0, h * 0.5, 0), Vector3(4, h, 4), Color(0.28, 0.33, 0.4))
	box(g, Vector3(-0.8, h * 0.5, 1.6), Vector3(1.6, h, 1.4), STEEL, false)
	win(g, 0.6, 1.4, 2.5, int(h / 2.7), 2.05, 1.0)
	cyl(g, Vector3(1.0, h + 2.5, 0), 0.6, 0.5, 5, METAL, false, Vector3.ZERO, 10)
	for s in int(h / 3.0):
		box(g, Vector3(0, 1.5 + s * 3.0, 0), Vector3(4.6, 0.25, 4.6), METAL, false)


static func ss_gantry(g: Node3D) -> void:         # blocks on steel legs with a walkway
	for x in [-3.0, 3.0]:
		for z in [-2.0, 2.0]:
			box(g, Vector3(x, 2.5, z), Vector3(0.5, 5, 0.5), STEEL)
	box(g, Vector3(0, 6.4, 0), Vector3(9, 3, 5), Color(0.35, 0.42, 0.5), false)
	snow_cap(g, Vector3(0, 8.1, 0), Vector3(9, 0, 5))
	win(g, -3.2, 3.2, 6.2, 1, 2.55, 2.1)
	cyl(g, Vector3(-2.5, 9.5, 0), 0.4, 0.4, 3, METAL, false, Vector3.ZERO, 8)
	cyl(g, Vector3(2.5, 9.8, 0), 0.4, 0.4, 3.6, METAL, false, Vector3.ZERO, 8)


static func am_curve(g: Node3D) -> void:          # curved ivory terrace tower
	var lv := _rng.randi_range(3, 5)
	for i in lv:
		var r := 4.6 - i * 0.7
		cyl(g, Vector3(0, 1.5 + i * 3.2, 0), r, r - 0.3, 3.0, IVORY, i == 0, Vector3.ZERO, 28)
		ring_win(g, 1.5 + i * 3.2, r - 0.1, 7)
		cyl(g, Vector3(0, 3.05 + i * 3.2, 0), r + 0.4, r + 0.4, 0.2, SNOW, false, Vector3.ZERO, 28)
	dome(g, Vector3(0, 0.0 + lv * 3.2, 0), 4.6 - lv * 0.7, Color(0.95, 0.7, 0.4), 0.6)
	tree(g, Vector3(3.5, 0, 3.0), 3.0)


static func am_pod(g: Node3D) -> void:            # pod house on curved legs
	for a in [0.0, 120.0, 240.0]:
		var v := Vector3(sin(deg_to_rad(a)), 0, cos(deg_to_rad(a))) * 2.2
		box(g, v + Vector3(0, 3, 0), Vector3(0.9, 6, 0.9), IVORY, true, 0.0, Vector3(0, a, 12))
	cyl(g, Vector3(0, 7.5, 0), 4.0, 4.4, 3.4, IVORY, false, Vector3.ZERO, 8)
	ring_win(g, 7.5, 4.2, 8)
	cyl(g, Vector3(0, 9.4, 0), 4.6, 4.6, 0.3, SNOW, false, Vector3.ZERO, 8)


static func am_biz(g: Node3D) -> void:            # business tower
	var h := _rng.randf_range(34, 44)
	box(g, Vector3(0, h * 0.5, 0), Vector3(9, h, 9), Color(0.7, 0.68, 0.64))
	for x in [-4.6, 4.6]:
		box(g, Vector3(x, h * 0.5, 4.6), Vector3(0.5, h, 0.5), IVORY, false)
	win(g, -3.0, 3.0, 3.0, int(h / 2.7) - 1, 4.55, 1.5, 1.1, 1.6)
	box(g, Vector3(0, 1.6, 4.7), Vector3(3, 3.2, 0.2), AMBER, false, 1.4)
	snow_cap(g, Vector3(0, h + 0.2, 0), Vector3(9, 0, 9))
	cyl(g, Vector3(0, h + 3, 0), 0.2, 0.2, 6, METAL, false, Vector3.ZERO, 6)


static func am_dock(g: Node3D) -> void:           # aero-skiff sky dock: tower + round pad
	cyl(g, Vector3(-4, 9, 0), 2.2, 2.0, 18, IVORY)
	ring_win(g, 6, 2.1, 6)
	ring_win(g, 12, 2.0, 6)
	cyl(g, Vector3(3, 3, 0), 7, 7, 6, Color(0.75, 0.73, 0.68))
	cyl(g, Vector3(3, 6.15, 0), 7.2, 7.2, 0.3, SNOW, false, Vector3.ZERO, 32)
	cyl(g, Vector3(3, 6.35, 0), 4, 4, 0.1, AMBER, false, Vector3.ZERO, 32, 0.8)
	box(g, Vector3(3.5, 6.8, 0.5), Vector3(4.5, 1.2, 2.2), Color(0.8, 0.6, 0.4), false)


static func ut_dome(g: Node3D) -> void:           # observatory dome on stone base
	cyl(g, Vector3(0, 2.5, 0), 5.5, 5.0, 5, STONE)
	dome(g, Vector3(0, 5.0, 0), 4.2, Color(0.9, 0.7, 0.35), 0.5)
	ring_win(g, 2.6, 5.2, 8)
	for s in 5:
		box(g, Vector3(0, 0.3 + s * 0.5, 6.0 + (4 - s) * 0.7), Vector3(3, 0.5, 0.7), STONE, false)
	tree(g, Vector3(-5, 0, 3), 4.0)


static func ut_terrace(g: Node3D) -> void:        # stepped terraces with trees
	for i in 3:
		var w := 10.0 - i * 2.6
		box(g, Vector3(0, 1.6 + i * 3.2, -i * 0.8), Vector3(w, 3.2, w - 1.0), STONE, i == 0)
		win(g, -w * 0.5 + 1.2, w * 0.5 - 1.2, 1.4 + i * 3.2, 1, (w - 1.0) * 0.5 - i * 0.8 + 0.05, 2.0)
		snow_cap(g, Vector3(0, 3.25 + i * 3.2, -i * 0.8), Vector3(w, 0, w - 1.0))
		tree(g, Vector3(w * 0.4, 3.2 + i * 3.2, (w - 1) * 0.35 - i * 0.8), 2.6)


static func ut_twin(g: Node3D) -> void:           # two pillar houses joined by a bridge
	for x in [-4.0, 4.0]:
		cyl(g, Vector3(x, 4, 0), 1.6, 2.6, 8, STEEL)
		box(g, Vector3(x, 9.2, 0), Vector3(4.6, 2.8, 4.6), Color(0.45, 0.55, 0.65), false)
		win(g, x - 1.2, x + 1.2, 9.0, 1, 2.35, 1.2)
		snow_cap(g, Vector3(x, 10.8, 0), Vector3(4.6, 0, 4.6))
	box(g, Vector3(0, 9.4, 0), Vector3(4, 1.2, 1.8), TEAL, false)


static func dq_light(g: Node3D) -> void:          # lighthouse
	cyl(g, Vector3(0, 6, 0), 3.0, 2.2, 12, TEAL)
	cyl(g, Vector3(0, 12.8, 0), 2.8, 2.8, 0.4, WOOD, false)
	cyl(g, Vector3(0, 14, 0), 1.6, 1.6, 2, LAMP, false, Vector3.ZERO, 12, 2.0)
	cyl(g, Vector3(0, 16.0, 0), 2.0, 0.2, 2, TEAL, false, Vector3.ZERO, 12)
	ring_win(g, 5, 2.75, 5)
	ring_win(g, 9, 2.45, 5)
	box(g, Vector3(0, 1.2, 3.0), Vector3(1.3, 2.4, 0.4), WOOD, false)


static func dq_hull(g: Node3D) -> void:           # boat-hull house with deck
	cyl(g, Vector3(0, 2.4, 0), 4.6, 4.6, 4.8, TEAL, true, Vector3.ZERO, 10)
	cyl(g, Vector3(0, 5.6, 0), 3.4, 3.0, 2.2, Color(0.3, 0.5, 0.6), false, Vector3.ZERO, 10)
	cyl(g, Vector3(0, 6.9, 0), 3.6, 3.6, 0.35, SNOW, false, Vector3.ZERO, 10)
	cyl(g, Vector3(1, 8.5, 0), 0.4, 0.4, 3, METAL, false, Vector3.ZERO, 8)
	ring_win(g, 2.6, 4.6, 6)
	cyl(g, Vector3(0, 4.9, 0), 5.2, 5.2, 0.25, WOOD, false, Vector3.ZERO, 16)


static func dq_aframe(g: Node3D) -> void:         # A-frame fishing hut on stilts
	for x in [-2.5, 2.5]:
		for z in [-2.5, 2.5]:
			box(g, Vector3(x, 1.5, z), Vector3(0.4, 3, 0.4), WOOD)
	box(g, Vector3(0, 3.1, 0), Vector3(6, 0.3, 6), WOOD, false)
	prism(g, Vector3(0, 6.2, 0), Vector3(6, 6, 5.4), Color(0.7, 0.4, 0.25), false)
	box(g, Vector3(0, 4.6, 2.75), Vector3(1.2, 1.6, 0.1), WIN, false, 1.0)
	box(g, Vector3(3.4, 5.5, 0), Vector3(0.3, 11, 0.3), WOOD, false, 0.0, Vector3(0, 0, -14))
	box(g, Vector3(-3.4, 5.5, 0), Vector3(0.3, 11, 0.3), WOOD, false, 0.0, Vector3(0, 0, 14))

# ---------------------------------------------------------------- map shapes

static func _poly_slab(root: Node3D, pts: PackedVector2Array, y: float, depth: float, c: Color) -> void:
	var idx := Geometry2D.triangulate_polygon(pts)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in idx.size():
		var p: Vector2 = pts[idx[i]]
		st.set_normal(Vector3.UP)
		st.add_vertex(Vector3(p.x, y, p.y))
	var n := pts.size()
	for i in n:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % n]
		var nn := Vector3(b.y - a.y, 0, -(b.x - a.x)).normalized()
		for v in [Vector3(a.x, y, a.y), Vector3(b.x, y, b.y), Vector3(b.x, y - depth, b.y),
				Vector3(a.x, y, a.y), Vector3(b.x, y - depth, b.y), Vector3(a.x, y - depth, a.y)]:
			st.set_normal(nn)
			st.add_vertex(v)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mt := _mat(c)
	mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mt
	root.add_child(mi)
	surfaces.append(mi)


static func _strip(root: Node3D, a: Vector2, b: Vector2, w: float, y: float, h: float, c: Color, collide := false) -> void:
	var d := b - a
	var yaw := -rad_to_deg(atan2(d.y, d.x))
	var mid := (a + b) * 0.5
	box(root, Vector3(mid.x, y, mid.y), Vector3(d.length() + w * 0.3, h, w), c, collide, 0.0, Vector3(0, yaw, 0))


static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))


static func _edge_dist(p: Vector2, pts: PackedVector2Array) -> float:
	var best := 1e9
	for i in pts.size():
		best = min(best, _seg_dist(p, pts[i], pts[(i + 1) % pts.size()]))
	return best


static func area_at(x: float, z: float) -> String:
	_init_shapes()
	var p := Vector2(x, z)
	for k in polys:
		if Geometry2D.is_point_in_polygon(p, polys[k]):
			return k
	var best := "rust_brooklyn"
	var bd := 1e9
	for k in polys:
		var d := _edge_dist(p, polys[k])
		if d < bd:
			bd = d
			best = k
	return best


## On foot: on borough land or on a connector deck.
static func walkable(x: float, z: float) -> bool:
	_init_shapes()
	var p := Vector2(x, z)
	for k in polys:
		if Geometry2D.is_point_in_polygon(p, polys[k]) and _edge_dist(p, polys[k]) > 0.8:
			return true
	for l in links:
		if _seg_dist(p, l[1], l[2]) < 3.4:
			return true
	return false


static func screen_bounds() -> Rect2:
	_init_shapes()
	var r := Rect2(to_screen(Vector3(X0, 0, Z0)), Vector2.ZERO)
	for p in [Vector3(X1, 0, Z0), Vector3(X0, 0, Z1), Vector3(X1, 0, Z1), Vector3(X0, 60, Z0), Vector3(X1, 60, Z0), Vector3(X0, 60, Z1), Vector3(X1, 60, Z1)]:
		r = r.expand(to_screen(p))
	var t := m(HUB_PX["tower_core"])
	r = r.expand(to_screen(Vector3(t.x, 80, t.y - 20)))
	return r.grow(4.0)

# ---------------------------------------------------------------- grand cyberpunk buildings

const PINK := Color(1.0, 0.3, 0.7)
const CYAN := Color(0.3, 0.9, 1.0)
const NEONS := [Color(1.0, 0.3, 0.7), Color(0.3, 0.9, 1.0), Color(1.0, 0.65, 0.3), Color(0.6, 0.45, 1.0)]


static func neon(g: Node3D, pos: Vector3, size: Vector3, rot := Vector3.ZERO) -> void:
	box(g, pos, size, NEONS[_rng.randi() % NEONS.size()], false, 2.2, rot)


static func rb_block(g: Node3D) -> void:          # tall rusted tenement with signs and walkways
	var h := _rng.randf_range(22, 34)
	box(g, Vector3(0, h * 0.5, 0), Vector3(8, h, 7), RUST)
	box(g, Vector3(-2.5, h + 2, -1), Vector3(3, 4, 3), RUST2)
	snow_cap(g, Vector3(0, h + 0.2, 0), Vector3(8, 0, 7))
	win(g, -2.8, 2.8, 2.5, int(h / 2.7), 3.55, 1.4)
	for i in 3:
		box(g, Vector3(0, 6 + i * 8, 3.9), Vector3(8.4, 0.25, 1.2), METAL, false)
	neon(g, Vector3(4.1, h * 0.6, 1.5), Vector3(0.3, 6, 1.4))
	neon(g, Vector3(0, 4.2, 3.65), Vector3(4, 1.0, 0.15))


static func ss_mega(g: Node3D) -> void:           # giant heat plant stack
	var h := _rng.randf_range(40, 55)
	cyl(g, Vector3(0, h * 0.5, 0), 6.0, 4.5, h, Color(0.3, 0.34, 0.4), true, Vector3.ZERO, 20)
	for i in int(h / 9):
		cyl(g, Vector3(0, 6 + i * 9, 0), 6.3 - i * 0.2, 6.3 - i * 0.2, 0.6, METAL, false, Vector3.ZERO, 20)
		neon(g, Vector3(0, 7 + i * 9, 5.8 - i * 0.2), Vector3(3, 0.5, 0.2))
	cyl(g, Vector3(0, h + 1.5, 0), 4.6, 4.6, 3, Color(0.25, 0.28, 0.32), false, Vector3.ZERO, 20)
	for a in [0.0, 120.0, 240.0]:
		box(g, Vector3(sin(deg_to_rad(a)) * 9, 3, cos(deg_to_rad(a)) * 9), Vector3(1.4, 6, 9), STEEL, true, 0.0, Vector3(0, a, 0))


static func am_arcology(g: Node3D) -> void:       # huge stepped ivory arcology with light bands
	var h := _rng.randf_range(70, 95)
	var r := 11.0
	var y := 0.0
	var lv := 4
	for i in lv:
		var hh := h / lv
		cyl(g, Vector3(0, y + hh * 0.5, 0), r, r * 0.85, hh, IVORY, i == 0, Vector3.ZERO, 8)
		cyl(g, Vector3(0, y + hh * 0.5, 0), r * 0.93, r * 0.8, hh * 0.15, AMBER, false, Vector3.ZERO, 8, 1.6)
		cyl(g, Vector3(0, y + hh + 0.2, 0), r * 0.88, r * 0.88, 0.4, SNOW, false, Vector3.ZERO, 8)
		y += hh
		r *= 0.78
	cyl(g, Vector3(0, y + 6, 0), 0.4, 0.1, 12, METAL, false, Vector3.ZERO, 6)
	box(g, Vector3(0, y + 12.5, 0), Vector3(0.6, 0.6, 0.6), PINK, false, 4.0)
	neon(g, Vector3(0, h * 0.35, 10.2), Vector3(5, 8, 0.2))


static func ut_spire(g: Node3D) -> void:          # tall stone observatory spire on the cliff
	cyl(g, Vector3(0, 4, 0), 7, 6, 8, STONE)
	cyl(g, Vector3(0, 22, 0), 3.2, 2.2, 28, STONE, true, Vector3.ZERO, 12)
	dome(g, Vector3(0, 36, 0), 4.5, Color(0.9, 0.7, 0.35), 0.8)
	ring_win(g, 14, 3.0, 6)
	ring_win(g, 24, 2.6, 6)
	tree(g, Vector3(5, 8, 3), 3.0)


static func dq_beacon(g: Node3D) -> void:         # giant harbour lighthouse
	cyl(g, Vector3(0, 15, 0), 5, 3.2, 30, TEAL, true, Vector3.ZERO, 16)
	cyl(g, Vector3(0, 31, 0), 4.4, 4.4, 0.6, WOOD, false, Vector3.ZERO, 16)
	cyl(g, Vector3(0, 33.5, 0), 2.6, 2.6, 4, LAMP, false, Vector3.ZERO, 16, 3.0)
	cyl(g, Vector3(0, 37, 0), 3.2, 0.2, 3, TEAL, false, Vector3.ZERO, 16)
	ring_win(g, 10, 4.3, 6)
	ring_win(g, 20, 3.8, 6)


static func sky_dock(g: Node3D, tall := 34.0) -> void:   # aero-skiff dock tower with a pad at lane height
	cyl(g, Vector3(0, tall * 0.5, 0), 3.0, 2.4, tall, IVORY)
	ring_win(g, tall * 0.4, 2.6, 6)
	ring_win(g, tall * 0.7, 2.5, 6)
	cyl(g, Vector3(0, tall + 0.4, 0), 9, 9, 0.8, Color(0.75, 0.73, 0.68), false, Vector3.ZERO, 32)
	cyl(g, Vector3(0, tall + 0.85, 0), 6, 6, 0.1, CYAN, false, Vector3.ZERO, 32, 1.4)
	skiff(g, Vector3(2.5, tall + 1.6, 1), 30)


static func skiff(g: Node3D, pos: Vector3, yaw: float) -> void:
	var s := grp(g, pos, yaw)
	cyl(s, Vector3.ZERO, 1.3, 1.3, 5.0, Color(0.82, 0.8, 0.76), false, Vector3(90, 0, 0), 12)
	box(s, Vector3(0, 0.6, 0.6), Vector3(1.6, 0.6, 2.0), Color(0.3, 0.6, 0.8), false, 0.8)
	box(s, Vector3(0, -0.3, -2.4), Vector3(2.6, 0.3, 0.6), CYAN, false, 2.0)

# ---------------------------------------------------------------- streets (fused grid)
# Research notes (see contracts/paintover_city_v1.md): good streets form a connected
# network with a hierarchy. Continuous arterials (wide, every ~55 m) carry through
# movement and meet the bridges; local streets (narrow, every ~20 m) fill the blocks,
# broken into loops so blocks feel like neighbourhoods. No single hub.

static func _clip(a: Vector2, b: Vector2, pts: PackedVector2Array) -> Array:
	var out := []
	for pl in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([a, b]), pts):
		if pl.size() >= 2 and pl[0].distance_to(pl[pl.size() - 1]) > 6.0:
			out.append([pl[0], pl[pl.size() - 1]])
	return out


static func _grid_lines(pts: PackedVector2Array, ang: float, step: float, off: float) -> Array:
	var u := Vector2(cos(ang), sin(ang))
	var v := u.orthogonal()
	var c := Vector2.ZERO
	for p in pts:
		c += p
	c /= pts.size()
	var lines := []
	for dir_i in 2:
		var along := u if dir_i == 0 else v
		var across := v if dir_i == 0 else u
		var k := -260.0 + off
		while k < 260.0:
			var o := c + across * k
			lines += _clip(o - along * 300.0, o + along * 300.0, pts)
			k += step
	return lines


static func _split(seg: Array, piece: float) -> Array:
	var a: Vector2 = seg[0]
	var b: Vector2 = seg[1]
	var n := int(max(1, round(a.distance_to(b) / piece)))
	var out := []
	for i in n:
		out.append([a.lerp(b, float(i) / n), a.lerp(b, float(i + 1) / n)])
	return out


static func _district(root: Node3D, key: String, kinds: Array, grand: Array, spacing: float, seed: int, ang_deg: float, grand_n := 3) -> void:
	var pts: PackedVector2Array = polys[key]
	_poly_slab(root, pts, 0.0, 3.0, SNOW)
	_rng.seed = seed
	var ang := deg_to_rad(ang_deg)
	var inner := Geometry2D.offset_polygon(pts, -3.0)
	var area_pts: PackedVector2Array = inner[0] if inner.size() > 0 else pts
	var arts := _grid_lines(area_pts, ang, 56.0, _rng.randf_range(0, 20))
	var locs := []
	for s in _grid_lines(area_pts, ang, 30.0, _rng.randf_range(0, 8)):
		var near_art := false
		for a in arts:
			if _seg_dist((s[0] + s[1]) * 0.5, a[0], a[1]) < 7.0 and abs(((s[1] - s[0]) as Vector2).normalized().dot(((a[1] - a[0]) as Vector2).normalized())) > 0.9:
				near_art = true
				break
		if near_art:
			continue
		for p in _split(s, 30.0):
			if _rng.randf() < 0.6:
				locs.append(p)
	# every bridge end joins the nearest arterial with a straight connector
	for l in links:
		for end in [l[1], l[2]]:
			if Geometry2D.is_point_in_polygon(end, pts):
				var best: Vector2 = end
				var bd := 1e9
				for a in arts:
					var cp := Geometry2D.get_closest_point_to_segment(end, a[0], a[1])
					if end.distance_to(cp) < bd:
						bd = end.distance_to(cp)
						best = cp
				arts.append([end, best])
	var my_roads := []
	for a in arts:
		_strip(root, a[0], a[1], 9.0, 0.04, 0.08, ROAD)
		my_roads.append([a[0], a[1], 4.5])
	for s in locs:
		_strip(root, s[0], s[1], 5.0, 0.03, 0.06, Color(0.42, 0.44, 0.5))
		my_roads.append([s[0], s[1], 2.5])
	for r in my_roads:
		roads.append(r)
	# lamps along arterials
	for a in arts:
		var L: float = (a[0] as Vector2).distance_to(a[1])
		var nrm: Vector2 = ((a[1] - a[0]) as Vector2).orthogonal().normalized()
		for k in int(L / 16.0):
			var p: Vector2 = (a[0] as Vector2).lerp(a[1], (k + 0.5) / max(1, int(L / 16.0))) + nrm * 5.6 * (1 if k % 2 == 0 else -1)
			if Geometry2D.is_point_in_polygon(p, pts):
				lamp(root, Vector3(p.x, 0, p.y))
	var placed: Array = []          # [pos, radius]
	var free := func(p: Vector2, rad: float) -> bool:
		if not Geometry2D.is_point_in_polygon(p, pts) or _edge_dist(p, pts) < rad + 1.0:
			return false
		for r in my_roads:
			if _seg_dist(p, r[0], r[1]) < rad * 0.8 + r[2] + 0.3:
				return false
		for l in links:
			if _seg_dist(p, l[1], l[2]) < rad + 5.0:
				return false
		for q in placed:
			if p.distance_to(q[0]) < (rad + q[1]) * 0.85:
				return false
		return true
	var face_to := func(p: Vector2) -> float:
		var nd := 1e9
		var near: Vector2 = p
		for r in my_roads:
			var c := Geometry2D.get_closest_point_to_segment(p, r[0], r[1])
			if p.distance_to(c) < nd:
				nd = p.distance_to(c)
				near = c
		return rad_to_deg(atan2(near.x - p.x, near.y - p.y))
	# grand landmarks first, in the biggest gaps between arterials
	var lo := pts[0]
	var hi := pts[0]
	for p in pts:
		lo = Vector2(min(lo.x, p.x), min(lo.y, p.y))
		hi = Vector2(max(hi.x, p.x), max(hi.y, p.y))
	var made := 0
	for t in 3000:
		if made >= grand_n or grand.is_empty():
			break
		var p := Vector2(_rng.randf_range(lo.x, hi.x), _rng.randf_range(lo.y, hi.y))
		if free.call(p, 10.0):
			placed.append([p, 10.0])
			var k: Callable = grand[made % grand.size()]
			var fy: float = face_to.call(p)
			k.call(grp(root, Vector3(p.x, 0, p.y), fy))
			_door(key, k.get_method(), p, fy, 11.5)
			made += 1
	# then buildings along every street frontage, facing the street
	for r in my_roads:
		var a: Vector2 = r[0]
		var b: Vector2 = r[1]
		var L := a.distance_to(b)
		var d := (b - a).normalized()
		var nrm := d.orthogonal()
		var k := spacing * 0.5
		while k < L:
			for side in [-1.0, 1.0]:
				var rad := spacing * 0.45
				var p = a + d * k + nrm * side * (r[2] + rad + 1.2)
				if _rng.randf() < 0.9 and free.call(p, rad):
					placed.append([p, rad])
					var kind: Callable = kinds[_rng.randi() % kinds.size()]
					var fy := rad_to_deg(atan2(-side * nrm.x, -side * nrm.y)) + _rng.randf_range(-6, 6)
					kind.call(grp(root, Vector3(p.x, 0, p.y), fy))
					_door(key, kind.get_method(), p, fy, rad * 0.75)
			k += spacing * _rng.randf_range(0.9, 1.15)
	for t in 2500:
		var p := Vector2(_rng.randf_range(lo.x, hi.x), _rng.randf_range(lo.y, hi.y))
		var rad := spacing * 0.42
		if free.call(p, rad):
			placed.append([p, rad])
			var kind: Callable = kinds[_rng.randi() % kinds.size()]
			var fy2: float = face_to.call(p)
			kind.call(grp(root, Vector3(p.x, 0, p.y), fy2))
			_door(key, kind.get_method(), p, fy2, rad * 0.75)


## Heat wall: a full ring round the warm city (Amber Midtown), open only where links cross.
static func _ring_wall(root: Node3D, pts: PackedVector2Array, h: float, c: Color, w: float) -> void:
	var ring := Geometry2D.offset_polygon(pts, -2.0)
	var rp: PackedVector2Array = ring[0] if ring.size() > 0 else pts
	for i in rp.size():
		var a: Vector2 = rp[i]
		var b: Vector2 = rp[(i + 1) % rp.size()]
		var L := a.distance_to(b)
		var cuts := []
		for l in links:
			var x = Geometry2D.segment_intersects_segment(a, b, l[1], l[2])
			if x == null:
				continue
			var t: float = a.distance_to(x) / L
			cuts.append(Vector2(t - 7.0 / L, t + 7.0 / L))
			var nrm := (b - a).orthogonal().normalized()
			for sd in [-1.0, 1.0]:      # checkpoint pylons at each opening
				var p: Vector2 = a.lerp(b, t + sd * 7.5 / L)
				box(root, Vector3(p.x, h * 0.6, p.y), Vector3(3, h * 1.2, 3), Color(0.5, 0.36, 0.28))
				box(root, Vector3(p.x + nrm.x * 1.6, h * 0.9, p.y + nrm.y * 1.6), Vector3(0.4, 3, 0.4), AMBER, false, 2.0)
		cuts.sort_custom(func(p, q): return p.x < q.x)
		var t0 := 0.0
		for cu in cuts:
			if cu.x > t0:
				_strip(root, a.lerp(b, t0), a.lerp(b, cu.x), w, h * 0.5, h, c, true)
			t0 = cu.y
		if t0 < 1.0:
			_strip(root, a.lerp(b, t0), b, w, h * 0.5, h, c, true)
		# heat vents on top
		var n := int(L / 14.0)
		for k in n:
			var p := a.lerp(b, (k + 0.5) / max(1, n))
			cyl(root, Vector3(p.x, h + 1.5, p.y), 0.7, 0.7, 3, METAL, false, Vector3.ZERO, 8)


## Sky lanes: glowing ring gates between sky docks, at flying height (not walkable).
const DOCKS_PX := {
	"amber_midtown": [760, 300], "upper_terraces": [300, 260], "dead_queens_frozen_bay": [1060, 330],
	"tower_core": [790, 130], "steam_seam": [820, 515], "rust_brooklyn": [610, 760],
}
const LANES := [["amber_midtown", "upper_terraces"], ["amber_midtown", "dead_queens_frozen_bay"],
	["amber_midtown", "tower_core"], ["upper_terraces", "tower_core"], ["dead_queens_frozen_bay", "tower_core"],
	["amber_midtown", "steam_seam"], ["steam_seam", "rust_brooklyn"], ["rust_brooklyn", "dead_queens_frozen_bay"],
	["upper_terraces", "steam_seam"]]
const LANE_Y := 46.0


static func _sky_lanes(root: Node3D) -> void:
	for k in DOCKS_PX:
		var p := m(DOCKS_PX[k])
		sky_dock(grp(root, Vector3(p.x, 0, p.y), 15), LANE_Y - 2.0)
	_rng.seed = 4242
	for ln in LANES:
		var a := m(DOCKS_PX[ln[0]])
		var b := m(DOCKS_PX[ln[1]])
		var L := a.distance_to(b)
		var d := (b - a).normalized()
		var yaw := rad_to_deg(atan2(d.x, d.y))
		var n := int(L / 22.0)
		for i in range(1, n):
			var t := float(i) / n
			var p := a.lerp(b, t)
			var y := LANE_Y + sin(t * PI) * 10.0
			var tor := TorusMesh.new()
			tor.inner_radius = 3.6
			tor.outer_radius = 4.0
			tor.rings = 24
			_add(root, tor, Vector3(p.x, y, p.y), Vector3(90, yaw, 0), CYAN if i % 2 == 0 else PINK, 2.0, null)
			if _rng.randf() < 0.35:
				skiff(root, Vector3(p.x, y - 0.5, p.y) + Vector3(d.x, 0, d.y) * 8.0, yaw)
		# thin light rail under the lane
		var mid := (a + b) * 0.5
		box(root, Vector3(mid.x, LANE_Y - 5.0, mid.y), Vector3(0.25, 0.25, L), Color(0.6, 0.9, 1.0), false, 1.0, Vector3(0, yaw, 0))


static func build(root: Node3D) -> void:
	surfaces.clear()
	roads.clear()
	doors.clear()
	_door_n.clear()
	_init_shapes()
	# ---- frozen sea everywhere under the city, and the two rivers
	box(root, Vector3((X0 + X1) * 0.5, -2.5, (Z0 + Z1) * 0.5), Vector3(X1 - X0 + 80, 1, Z1 - Z0 + 80), Color(0.26, 0.34, 0.45), false)
	for rv in RIVERS_PX:
		for i in rv.size() - 1:
			_strip(root, m(rv[i]), m(rv[i + 1]), 22.0, -1.9, 0.3, WATER)
	_rng.seed = 900
	for i in 60:
		var rv: Array = RIVERS_PX[i % 2]
		var j := _rng.randi() % (rv.size() - 1)
		var p := m(rv[j]).lerp(m(rv[j + 1]), _rng.randf())
		box(root, Vector3(p.x + _rng.randf_range(-6, 6), -1.6, p.y), Vector3(_rng.randf_range(3, 7), 0.35, _rng.randf_range(2, 5)), ICE, false, 0.0, Vector3(0, _rng.randf() * 90, 0))
	# ---- boroughs (fused-grid streets, each borough turned its own way)
	_district(root, "rust_brooklyn", [Callable(CityWorld, "rb_shack"), Callable(CityWorld, "rb_dome"), Callable(CityWorld, "rb_tower"), Callable(CityWorld, "rb_block")],
		[Callable(CityWorld, "rb_block")], 10.0, 11, 8.0, 0)
	_district(root, "steam_seam", [Callable(CityWorld, "ss_stack"), Callable(CityWorld, "ss_smoke"), Callable(CityWorld, "ss_gantry")],
		[Callable(CityWorld, "ss_mega")], 11.0, 22, -4.0, 4)
	_district(root, "amber_midtown", [Callable(CityWorld, "am_curve"), Callable(CityWorld, "am_pod"), Callable(CityWorld, "am_biz"), Callable(CityWorld, "am_biz")],
		[Callable(CityWorld, "am_arcology")], 12.5, 33, 14.0, 4)
	_district(root, "upper_terraces", [Callable(CityWorld, "ut_dome"), Callable(CityWorld, "ut_terrace"), Callable(CityWorld, "ut_twin")],
		[Callable(CityWorld, "ut_spire")], 12.5, 44, -18.0, 3)
	_district(root, "dead_queens_frozen_bay", [Callable(CityWorld, "dq_hull"), Callable(CityWorld, "dq_aframe"), Callable(CityWorld, "dq_hull"), Callable(CityWorld, "dq_light")],
		[Callable(CityWorld, "dq_beacon")], 12.0, 55, 22.0, 2)
	_district(root, "tower_core", [Callable(CityWorld, "ut_twin")], [], 40.0, 66, 0.0, 0)
	# frozen bay (ice patch) with frozen boats
	var bay := PackedVector2Array()
	for p in BAY_PX:
		bay.append(m(p))
	_poly_slab(root, bay, 0.06, 0.1, ICE)
	_rng.seed = 700
	for i in 5:
		var c := bay[0].lerp(bay[2], 0.2 + i * 0.15) + Vector2(_rng.randf_range(-6, 6), _rng.randf_range(-4, 4))
		var bg := grp(root, Vector3(c.x, 0, c.y), _rng.randf_range(-40, 40))
		cyl(bg, Vector3(0, 0.6, 0), 2.4, 1.6, 1.6, TEAL, true, Vector3(90, 0, 0), 10)
		box(bg, Vector3(0, 2.0, 0), Vector3(2, 1.6, 2.4), WOOD, false)
	# ---- tower: monolith, door slit, ice spires
	var t := m(HUB_PX["tower_core"])
	box(root, Vector3(t.x, 35, t.y - 14), Vector3(22, 70, 22), BLACK)
	box(root, Vector3(t.x, 30, t.y - 10), Vector3(28, 60, 12), Color(0.1, 0.11, 0.15))
	box(root, Vector3(t.x, 4.5, t.y - 3.9), Vector3(1.6, 9, 0.2), Color(0.6, 0.95, 1.0), false, 3.0)
	doors.append({"pos": Vector2(t.x, t.y - 1.5), "room": "03_story_landmarks_and_hero_rooms/tower_floor1_white_infinite_space.jpg", "area": "tower_core", "kind": "tower"})
	_rng.seed = 300
	var tp: PackedVector2Array = polys["tower_core"]
	for i in 26:
		var p := Vector2(_rng.randf_range(-100, 100), _rng.randf_range(-60, 40)) * 0.5 + t
		if Geometry2D.is_point_in_polygon(p, tp) and p.distance_to(t) > 22 and _edge_dist(p, tp) > 4:
			cyl(root, Vector3(p.x, 8, p.y), _rng.randf_range(2.5, 4.5), 0.0, _rng.randf_range(12, 24), Color(0.3, 0.33, 0.4), true, Vector3.ZERO, 6)
	# ---- heat wall: full ring round the warm city, checkpoints at every link; fence Steam/Rust
	_ring_wall(root, polys["amber_midtown"], 20.0, Color(0.45, 0.32, 0.26), 4.0)
	_wall_line(root, m([555, 585]), m([850, 557]), "", 3.0, METAL, 0.6, ["Gate 4 Footbridge", "Steam-Pipe Catacombs"])
	# ---- sky lanes for aero-skiffs
	_sky_lanes(root)
	# ---- connectors: decks with rails, gates marked
	for l in links:
		var a: Vector2 = l[1]
		var b: Vector2 = l[2]
		var deck := ICE if l[0] == "Frozen Bay Ice Crossing" else (STEEL if l[0] == "Steam-Pipe Catacombs" else WOOD)
		_strip(root, a, b, 7.0, 0.05, 0.3, deck)
		var nrm := (b - a).orthogonal().normalized()
		if l[0] != "Frozen Bay Ice Crossing":
			for sd in [-1.0, 1.0]:
				_strip(root, a + nrm * 3.4 * sd, b + nrm * 3.4 * sd, 0.25, 0.8, 1.2, METAL)
		if l[3]:
			var mid: Vector2 = (a + b) * 0.5
			for sd in [-1.0, 1.0]:
				var p = mid + nrm * 4.2 * sd
				box(root, Vector3(p.x, 3.5, p.y), Vector3(1.2, 7, 1.2), Color(0.5, 0.36, 0.28))
			_strip(root, mid + nrm * 4.2, mid - nrm * 4.2, 0.6, 7.2, 0.6, AMBER)
		if l[0] == "Steam-Pipe Catacombs":
			_strip(root, a, b, 8.0, 4.3, 0.4, Color(0.35, 0.38, 0.42))
	# ---- floor the player stands on (edges are checked by walkable())
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(X1 - X0 + 40, 1, Z1 - Z0 + 40)
	cs.shape = sh
	sb.position = Vector3((X0 + X1) * 0.5, -0.5, (Z0 + Z1) * 0.5)
	sb.add_child(cs)
	root.add_child(sb)
	# ---- light
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.light_energy = 0.55
	sun.light_color = Color(0.85, 0.9, 1.0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 700
	root.add_child(sun)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.5, 0.6, 0.75)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.6, 0.68, 0.82)
	e.ambient_light_energy = 0.45
	env.environment = e
	root.add_child(env)


## Wall from a to b with openings where the named connectors cross it.
static func _wall_line(root: Node3D, a: Vector2, b: Vector2, gap_name: String, h: float, c: Color, w: float, gaps := []) -> void:
	var names := gaps.duplicate()
	if gap_name != "":
		names.append(gap_name)
	var cuts := []
	for l in links:
		if l[0] in names:
			var x = Geometry2D.segment_intersects_segment(a, b, l[1], l[2])
			var t := 0.5
			if x != null:
				t = a.distance_to(x) / a.distance_to(b)
			else:
				var cp := Geometry2D.get_closest_point_to_segment((l[1] + l[2]) * 0.5, a, b)
				t = a.distance_to(cp) / a.distance_to(b)
			var half := 6.0 / a.distance_to(b)
			cuts.append(Vector2(t - half, t + half))
	cuts.sort_custom(func(p, q): return p.x < q.x)
	var t0 := 0.0
	for cu in cuts:
		if cu.x > t0:
			_strip(root, a.lerp(b, t0), a.lerp(b, cu.x), w, h * 0.5, h, c, true)
		t0 = cu.y
	if t0 < 1.0:
		_strip(root, a.lerp(b, t0), b, w, h * 0.5, h, c, true)
