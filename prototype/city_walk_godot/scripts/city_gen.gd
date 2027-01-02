class_name CityGen
extends Node3D
## Builds the Neon Market district at real sizes, from modular parts.
##
## v2 level design for the locked iso camera (camera sits at +X +Z, looks
## toward -X -Z):
## - Facades the camera sees are the +X / +Z ones. A building hides the ground
##   behind it for about 1.22 x its height (30 deg pitch, 45 deg yaw), so each
##   lot gets a height cap from its distance to the street behind it.
## - Lots on the camera side of a street (north row of every block, west end
##   of every row) are stage-set buildings: ground floor only with a painted
##   cut top, or open lots (low walls, railings, parked vehicles).
## - Tall buildings stand on the far side of each street; real towers (with
##   chamfers and spires) only in the back ring, where nothing is behind them.
## - Every building gets its own seed-driven paint and modules: storefronts
##   with awnings, roller shutters, recessed doors, hanging signs; window
##   frames, sills, ledges, cornices, balconies, fire escapes, AC units, pipes,
##   gutters; setbacks; flat or slanted roofs with tanks, fans, antennas, sheds.
## - Every block has its own light pocket (pink neon, cyan shop, amber stall,
##   cold moon alley or a dark gap).
## - Three enterable places with a room built inside the real building.
## Small parts are batched into MultiMeshes per material (cheap to draw).

@export var seed_value := 7
@export var blocks := 5                # blocks per side (5 x 5)
@export var block_size := 36.0         # m, one city block
@export var street_width := 10.0       # m, curb to curb incl. sidewalks
@export var sidewalk := 1.8            # m
@export var floor_height := 3.2        # m per storey
@export var ground_height := 3.8       # m, shop floor
@export var max_floors := 6
@export var max_lights := 150          # OmniLights (cost)

const DOOR_W := 1.1
const DOOR_H := 2.2
const HIDE_K := 1.22                   # ground hidden behind a wall per m of height
const STAGE_MIN := 6.0                 # below this height cap a lot is stage-set

# STYLE_BIBLE palette
const NAVY := Color("#0B0E24")
const INDIGO := Color("#1C1F4A")
const VIOLET := Color("#3A2C6B")
const LILAC := Color("#6E5A9E")
const MOON := Color("#E8ECF5")
const MAGENTA := Color("#FF2E9A")
const PINK := Color("#FF7AC8")
const CYAN := Color("#2EE6F0")
const AMBER := Color("#FFB45C")
const COLD := Color("#BFD0FF")

# District style. Neon Market: dense, stacked, signs everywhere.
const DISTRICT := {"name": "NEON MARKET", "sign_rate": 0.85, "blade_rate": 0.6, "awning_rate": 0.7,
	"shutter_rate": 0.35, "fire_escape": 0.35, "balcony": 0.35, "setback": 0.45, "slant_roof": 0.2}

enum Z { PINK_NEON, CYAN_SHOP, AMBER_STALL, MOON_ALLEY, DARK_GAP }
const ZONES := {
	Z.PINK_NEON: {"name": "pink neon", "tint": Color(0.30, 0.07, 0.22), "amb": 0.5, "neon": [MAGENTA, PINK], "lamp": PINK, "lit": 0.9, "win": Vector2(0.5, 0.8), "pools": 3},
	Z.CYAN_SHOP: {"name": "cyan shop", "tint": Color(0.04, 0.2, 0.25), "amb": 0.55, "neon": [CYAN, COLD], "lamp": Color("#9FEFF5"), "lit": 1.0, "win": Vector2(0.75, 1.0), "pools": 3},
	Z.AMBER_STALL: {"name": "amber stall", "tint": Color(0.3, 0.15, 0.05), "amb": 0.65, "neon": [AMBER, PINK], "lamp": AMBER, "lit": 1.6, "win": Vector2(0.0, 0.55), "pools": 3},
	Z.MOON_ALLEY: {"name": "moon alley", "tint": Color(0.09, 0.12, 0.26), "amb": 0.85, "neon": [CYAN], "lamp": COLD, "lit": 0.55, "win": Vector2(0.88, 1.0), "pools": 1},
	Z.DARK_GAP: {"name": "dark gap", "tint": Color(0.02, 0.02, 0.06), "amb": 0.22, "neon": [], "lamp": null, "lit": 0.25, "win": Vector2(0.0, 0.55), "pools": 0},
}

# Wall paint per material: 1 concrete, 2 brick, 3 rusted metal, 4 tiles, 5 plaster.
const WALL_BASES := {
	1: [Color("#2b2a3d"), Color("#26283a"), Color("#312c42")],
	2: [Color("#3d2530"), Color("#43272b"), Color("#35222f")],
	3: [Color("#302a2d"), Color("#38292a"), Color("#2b2a31")],
	4: [Color("#243044"), Color("#2a2f47"), Color("#2d3549")],
	5: [Color("#34284e"), Color("#2e2447"), Color("#3b2d57")],
}

# v3: facade atlas cell per wall material (see toon.gdshader for the cells).
# shortcut: cell 4 (tower) came out abstract in both Kaggle passes, so it is
# not used; regenerate it before giving towers their own sheet.
const SHEETS := {1: [5, 1, 3], 2: [3, 0], 3: [2, 5], 4: [0, 5], 5: [1, 0, 5]}
const TALL_H := 12.0                   # m; a "tall" building
const TALL_FRAC := 0.16                # block is a tall zone when tall buildings cover this much of it

var brush_tex: Texture2D
var facade_tex: Texture2D              # v3 painted atlas (null = v2 look)
var asphalt_tex: Texture2D
var paving_tex: Texture2D
var tall_zones: Array[AABB] = []       # v3: see-through + side view allowed here
var paint_tex: Texture2D
var ground_tex: Texture2D
var fine_tex: Texture2D
var neon_lights: Array[OmniLight3D] = []
var holo: Node3D
var extent := 0.0
var origin := 0.0
var pitch := 0.0
var spawn := Vector3.ZERO
var zones: Array = []                  # [i][j] -> Z
var buildings: Array = []              # {rect: Rect2 (x, z), h: float, place: String, stage: bool}
var block_rects: Array[Rect2] = []
var plaza_rect := Rect2()
var places: Array = []                 # {id, name, door: Vector3, color}
var interiors := {}                    # id -> room data (see _make_room)
var doors := {}                        # v3b: id -> {pivot: Node3D, open: rad}
var stats := {"stage": 0, "open": 0, "tall": 0, "towers": 0}

var rng := RandomNumberGenerator.new()
var _rng_sheet := RandomNumberGenerator.new()   # v3 extras; keeps `rng` (layout) as in v2
var _toon_shader: Shader = preload("res://shaders/toon.gdshader")
var _neon_shader: Shader = preload("res://shaders/neon.gdshader")
var _wall_mat: ShaderMaterial
var _dark_mat: ShaderMaterial
var _metal_mat: ShaderMaterial
var _trim_mat: ShaderMaterial          # sills, ledges, cornices (big, no fade)
var _rail_mat: ShaderMaterial          # railings, poles, small metal (fades)
var _rust_mat: ShaderMaterial
var _wood_mat: ShaderMaterial
var _shutter_mat: ShaderMaterial
var _section_mat: ShaderMaterial
var _tire_mat: ShaderMaterial
var _car_mats: Array[ShaderMaterial] = []
var _fabric_mats: Array[ShaderMaterial] = []
var _neon_by_color := {}
var _body: StaticBody3D
var _cur_body: StaticBody3D
var _group: Node3D = null              # when set, parts go here (place buildings)
var _batches := {}                     # material id -> {mat, box: [], cyl: []}
var _win := {}                         # node id -> {node, xf: [], cd: []}
var _prev_paint := Vector2(-1, -1)
var _zone_now: int = Z.PINK_NEON
var _unit_box := BoxMesh.new()
# v4 object bundles (contracts/object_bundle.md): world/objects/index.csv rows by
# build index, and one texture layer per painted street face.
const OBJ_DIR := "res://world/objects/"
const FACE_PX := 512
var objects := {}                      # build index (int) -> row Dictionary
var face_arr: Texture2DArray
var _face_layer := {}                  # "b_004/z" -> layer
var _unit_cyl := CylinderMesh.new()


func build() -> void:
	rng.seed = seed_value
	_rng_sheet.seed = seed_value * 31 + 5
	_unit_cyl.top_radius = 0.5
	_unit_cyl.bottom_radius = 0.5
	_unit_cyl.height = 1.0
	_unit_cyl.radial_segments = 12
	_load_objects()
	_make_materials()
	_body = StaticBody3D.new()
	_body.name = "Collision"
	add_child(_body)
	_cur_body = _body

	pitch = block_size + street_width
	extent = blocks * block_size + (blocks + 1) * street_width
	origin = -extent * 0.5
	var o := origin
	var mid := int(blocks / 2.0)
	_pick_zones(mid)

	_ground(o)
	for i in blocks:
		for j in blocks:
			var bx := o + street_width + i * pitch
			var bz := o + street_width + j * pitch
			_zone_now = zones[i][j]
			block_rects.append(Rect2(bx, bz, block_size, block_size))
			_block_pad(bx, bz)
			if i == mid and j == mid:
				plaza_rect = Rect2(bx, bz, block_size, block_size)
				_plaza(bx, bz)
			else:
				_block(bx, bz)
			_camera_side_props(bx, bz)
			_light_pockets(bx, bz)
	_street_life(o)
	_cables(o)
	_border(o)
	_extra_detail(o)
	_flush()
	_find_tall_zones(o)
	spawn = Vector3(4.0, 0.05, o + street_width * 0.5 + (mid + 1) * pitch)


# ---------------------------------------------------------------- zones

func _pick_zones(mid: int) -> void:
	var weights := [Z.PINK_NEON, Z.PINK_NEON, Z.CYAN_SHOP, Z.CYAN_SHOP, Z.AMBER_STALL,
		Z.MOON_ALLEY, Z.MOON_ALLEY, Z.DARK_GAP, Z.DARK_GAP]
	zones.clear()
	for i in blocks:
		var col := []
		for j in blocks:
			var z: int = weights[rng.randi() % weights.size()]
			for tries in 12:
				var bad: bool = (i > 0 and zones[i - 1][j] == z) or (j > 0 and col[j - 1] == z)
				if not bad:
					break
				z = weights[rng.randi() % weights.size()]
			col.append(z)
		zones.append(col)
	zones[mid][mid] = Z.AMBER_STALL
	zones[mid][mid + 1] = Z.PINK_NEON
	if zones[mid + 1][mid] == Z.AMBER_STALL:
		zones[mid + 1][mid] = Z.CYAN_SHOP


func zone_texture() -> ImageTexture:
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var raw := []
	for y in n:
		for x in n:
			var wx := origin + (x + 0.5) / n * extent
			var wz := origin + (y + 0.5) / n * extent
			var i := clampi(int(floor((wx - origin - street_width * 0.5) / pitch)), 0, blocks - 1)
			var j := clampi(int(floor((wz - origin - street_width * 0.5) / pitch)), 0, blocks - 1)
			var zd: Dictionary = ZONES[zones[i][j]]
			var t: Color = zd["tint"]
			raw.append(Color(t.r, t.g, t.b, zd["amb"]))
	for y in n:
		for x in n:
			var acc := Color(0, 0, 0, 0)
			var c := 0
			for dy in range(-2, 3):
				for dx in range(-2, 3):
					acc += raw[clampi(y + dy, 0, n - 1) * n + clampi(x + dx, 0, n - 1)]
					c += 1
			img.set_pixel(x, y, acc / float(c))
	return ImageTexture.create_from_image(img)


func zone_name_at(p: Vector3) -> String:
	var i := clampi(int(floor((p.x - origin - street_width * 0.5) / pitch)), 0, blocks - 1)
	var j := clampi(int(floor((p.z - origin - street_width * 0.5) / pitch)), 0, blocks - 1)
	return ZONES[zones[i][j]]["name"]


# ---------------------------------------------------------------- materials

func _toon(c: Color, grime := 0.35, mat_type := 1.0, fade := false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _toon_shader
	m.set_shader_parameter("albedo", c)
	m.set_shader_parameter("brush_tex", brush_tex)
	m.set_shader_parameter("paint_tex", paint_tex)
	m.set_shader_parameter("fine_tex", fine_tex)
	m.set_shader_parameter("grime", grime)
	m.set_shader_parameter("mat_type", mat_type)
	m.set_shader_parameter("small_fade", fade)
	if facade_tex:
		m.set_shader_parameter("facade_tex", facade_tex)
	if face_arr:
		m.set_shader_parameter("face_tex", face_arr)
	return m


func _load_objects() -> void:
	var f := FileAccess.open(OBJ_DIR + "index.csv", FileAccess.READ)
	if f == null:
		push_warning("objects: no " + OBJ_DIR + "index.csv, flat 3D colors used")
		return
	var head := f.get_csv_line()
	var imgs: Array[Image] = []
	var missing := {}
	var defaults := {"collider": "box", "cutaway": "yes", "paint_z": "no", "paint_x": "no",
		"lit_windows_night": "0.35", "lit_windows_dusk": "0.2", "neon_broken": "0.25", "neon_saved": "1.0",
		"rain_sheen": "0.5", "build_index": ""}
	var n := 1
	while not f.eof_reached():
		var line := f.get_csv_line()
		n += 1
		if line.size() == 1 and line[0].strip_edges() == "":
			continue
		if line.size() != head.size():
			push_warning("objects: index.csv line %d has %d cells, header has %d; skipped" % [n, line.size(), head.size()])
			continue
		var row := defaults.duplicate()
		for k in head.size():
			row[head[k]] = line[k].strip_edges().to_lower() if head[k] in ["collider", "cutaway", "paint_z", "paint_x"] else line[k]
		if row["build_index"] == "":
			continue
		if objects.has(int(row["build_index"])):
			push_warning("objects: build_index %s used twice (%s and %s); last one kept" % [row["build_index"], objects[int(row["build_index"])]["id"], row["id"]])
		objects[int(row["build_index"])] = row
		for face in ["z", "x"]:
			if row["paint_" + face] != "yes":
				continue
			var path: String = OBJ_DIR + row["id"] + "/views/front_" + face + ".png"
			var img: Image = null
			if FileAccess.file_exists(path):
				img = Image.load_from_file(ProjectSettings.globalize_path(path))
			if img == null or img.is_empty():
				missing[row["id"]] = missing.get(row["id"], "") + face
				continue
			img.convert(Image.FORMAT_RGB8)
			img.resize(FACE_PX, FACE_PX, Image.INTERPOLATE_LANCZOS)
			img.generate_mipmaps()
			_face_layer[row["id"] + "/" + face] = imgs.size()
			imgs.append(img)
	for id in missing:
		push_warning("objects: %s has no painted face %s, flat 3D colors used" % [id, missing[id]])
	if imgs.size() > 0:
		face_arr = Texture2DArray.new()
		face_arr.create_from_images(imgs)
	print("objects: %d rows, %d painted faces" % [objects.size(), imgs.size()])


func _obj(idx: int) -> Dictionary:
	return objects.get(idx, {})


func _obj_collide(idx: int) -> bool:
	return _obj(idx).get("collider", "box") != "none"


func _obj_paint(p: Dictionary, idx: int, x0: float, z0: float, w: float, d: float, h: float) -> void:
	# Bundle data for _paint: which face layers, where the faces are, light and cut rules.
	var o := _obj(idx)
	if o.is_empty():
		return
	var lz: float = _face_layer.get(o["id"] + "/z", -1)
	var lx: float = _face_layer.get(o["id"] + "/x", -1)
	p["face"] = Vector4(lz, lx, h + 0.6, 0.92 if (lz >= 0 or lx >= 0) else 0.0)
	p["frect"] = Vector4(x0, z0, w, d)
	p["light"] = Vector4(float(o["lit_windows_night"]), float(o["lit_windows_dusk"]), float(o["neon_broken"]), float(o["neon_saved"]))
	p["flags"] = Vector4(1.0 if o["cutaway"] == "yes" else 0.0, float(o["rain_sheen"]), 0.0, 0.0)


func _neon_mat(c: Color, energy := 2.6) -> ShaderMaterial:
	var key := c.to_html() + str(snappedf(energy, 0.1))
	if not _neon_by_color.has(key):
		var arr: Array[ShaderMaterial] = []
		for k in 4:
			var m := ShaderMaterial.new()
			m.shader = _neon_shader
			m.set_shader_parameter("color", c)
			m.set_shader_parameter("energy", energy)
			m.set_shader_parameter("seed", rng.randf() * 100.0)
			m.set_shader_parameter("flicker", 1.0 if k == 0 else 0.0)
			arr.append(m)
		_neon_by_color[key] = arr
	var a: Array = _neon_by_color[key]
	if rng.randf() < 0.1:
		return a[0]                   # one sign in ten breathes slowly
	return a[1 + rng.randi() % (a.size() - 1)]


func _make_materials() -> void:
	_wall_mat = _toon(Color("#2b2a3d"))
	_dark_mat = _toon(NAVY.lightened(0.03), 0.1, 1.0, true)
	_metal_mat = _toon(Color("#2c2f44"), 0.2, 3.0)
	_trim_mat = _toon(Color("#3a3650"), 0.3, 1.0)
	_rail_mat = _toon(Color("#33364e"), 0.15, 3.0, true)
	_rust_mat = _toon(Color("#3f2a2c"), 0.35, 3.0)
	_wood_mat = _toon(Color("#3a2a26"), 0.2, 5.0)
	_shutter_mat = _toon(Color("#3b3a48"), 0.5, 3.0)
	_section_mat = _toon(Color("#0d0f24"), 0.0, 1.0)
	_tire_mat = _toon(Color("#0c0d16"), 0.0, 1.0)
	for c in [Color("#3a2236"), Color("#26344a"), Color("#4a4a52"), Color("#3b2a22")]:
		_car_mats.append(_toon(c, 0.3, 3.0))
	for c in [Color("#4b2042"), Color("#2b2a55"), Color("#3d1f3a"), Color("#1f3442"), Color("#46301f")]:
		_fabric_mats.append(_toon(c, 0.0, 5.0, true))


func _zone_neon() -> ShaderMaterial:
	var cols: Array = ZONES[_zone_now]["neon"]
	if cols.is_empty():
		return _neon_mat(VIOLET.lightened(0.2), 0.8)
	return _neon_mat(cols[rng.randi() % cols.size()] if rng.randf() < 0.8 else cols[0])


func _has_neon() -> bool:
	return not (ZONES[_zone_now]["neon"] as Array).is_empty()


# ---------------------------------------------------------------- primitives

func _add_node(n: Node3D) -> void:
	if _group:
		_group.add_child(n)
	else:
		add_child(n)


func _mesh(mesh: Mesh, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	_add_node(mi)
	return mi


func _box(size: Vector3, pos: Vector3, mat: Material, collide := false, rot := Vector3.ZERO) -> MeshInstance3D:
	# Own MeshInstance (painted bodies, things that need instance paint).
	var bm := BoxMesh.new()
	bm.size = size
	var mi := _mesh(bm, pos, mat, rot)
	if collide:
		_collide(size, pos, rot)
	return mi


func _batch(mat: Material) -> Dictionary:
	var k := mat.get_instance_id()
	if not _batches.has(k):
		_batches[k] = {"mat": mat, "box": [], "cyl": []}
	return _batches[k]


func _part(size: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO, collide := false) -> void:
	# Small modular part, batched into a MultiMesh (or kept per group).
	if collide:
		_collide(size, pos, rot)
	if _group:
		_box(size, pos, mat, false, rot)
		return
	_batch(mat)["box"].append(Transform3D(Basis.from_euler(rot) * Basis.from_scale(size), pos))


func _cyl(r: float, h: float, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> void:
	if _group:
		var cm := CylinderMesh.new()
		cm.top_radius = r
		cm.bottom_radius = r
		cm.height = h
		cm.radial_segments = 12
		_mesh(cm, pos, mat, rot)
		return
	_batch(mat)["cyl"].append(Transform3D(Basis.from_euler(rot) * Basis.from_scale(Vector3(r * 2.0, h, r * 2.0)), pos))


func _collide(size: Vector3, pos: Vector3, rot := Vector3.ZERO) -> void:
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	cs.position = pos
	cs.rotation = rot
	_cur_body.add_child(cs)


func _paint(mi: MeshInstance3D, size: Vector3, p: Dictionary, stage := false) -> void:
	var c: Color = p["color"]
	var l := c.srgb_to_linear()
	mi.set_instance_shader_parameter("i_color", Vector4(l.r, l.g, l.b, p["mat"]))
	mi.set_instance_shader_parameter("i_stroke", Vector4(p["angle"], p["scale"], p["grime"], p["streaks"]))
	mi.set_instance_shader_parameter("i_size", Vector4(size.x * 0.5, size.y * 0.5, size.z * 0.5, -floor_height if stage else floor_height))
	if p.has("face"):
		mi.set_instance_shader_parameter("i_face", p["face"])
		mi.set_instance_shader_parameter("i_frect", p["frect"])
		mi.set_instance_shader_parameter("i_light", p["light"])
		mi.set_instance_shader_parameter("i_flags", p["flags"])
	if facade_tex:
		mi.set_instance_shader_parameter("i_sheet", Vector4(p.get("sheet", -1.0), p.get("sheet_amt", 0.78), p.get("sheet_tile", 9.0), p.get("roof", 6.0)))


func _light(pos: Vector3, c: Color, energy: float, rng_m: float, seed_v: float, force := false) -> OmniLight3D:
	if neon_lights.size() >= max_lights and not force:
		return null
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = c
	l.light_energy = energy
	l.omni_range = rng_m
	l.omni_attenuation = 1.2
	l.shadow_enabled = false
	l.set_meta("base", energy)
	l.set_meta("seed", seed_v)
	_add_node(l)
	neon_lights.append(l)
	return l


func _add_window(center: Vector3, normal_x: bool, w: float, h: float, lit_seed: float, color_pick: float, frame := 0.0) -> void:
	var b := Basis.from_scale(Vector3(w, h, 1.0))
	if normal_x:
		b = Basis(Vector3.UP, PI * 0.5) * b
	var owner_n: Node3D = _group if _group else self
	var k := owner_n.get_instance_id()
	if not _win.has(k):
		_win[k] = {"node": owner_n, "xf": [], "cd": []}
	_win[k]["xf"].append(Transform3D(b, center))
	_win[k]["cd"].append(Color(lit_seed, color_pick, rng.randf(), frame))


func _flush() -> void:
	var wmat := ShaderMaterial.new()
	wmat.shader = preload("res://shaders/windows.gdshader")
	wmat.set_shader_parameter("fine_tex", fine_tex)
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	for k in _win:
		var w: Dictionary = _win[k]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = q
		mm.instance_count = w["xf"].size()
		for i in w["xf"].size():
			mm.set_instance_transform(i, w["xf"][i])
			mm.set_instance_custom_data(i, w["cd"][i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Windows"
		mmi.multimesh = mm
		mmi.material_override = wmat
		(w["node"] as Node3D).add_child(mmi)
	for k in _batches:
		var b: Dictionary = _batches[k]
		for kind in ["box", "cyl"]:
			var xs: Array = b[kind]
			if xs.is_empty():
				continue
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = _unit_box if kind == "box" else _unit_cyl
			mm.instance_count = xs.size()
			for i in xs.size():
				mm.set_instance_transform(i, xs[i])
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.material_override = b["mat"]
			add_child(mmi)


# ---------------------------------------------------------------- ground

func _ground_mat(c: Color, wet: float, paving: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/wet_ground.gdshader")
	m.set_shader_parameter("brush_tex", brush_tex)
	m.set_shader_parameter("paint_tex", ground_tex)
	m.set_shader_parameter("fine_tex", fine_tex)
	m.set_shader_parameter("albedo", c)
	m.set_shader_parameter("wetness", wet)
	m.set_shader_parameter("paving", paving)
	var ct := paving_tex if paving > 0.5 else asphalt_tex
	if ct:
		m.set_shader_parameter("color_tex", ct)
		m.set_shader_parameter("color_amt", 0.22)   # v3b: 0.4 read as muddy blotches
		m.set_shader_parameter("color_tile", 7.0 if paving > 0.5 else 11.0)
	return m


func _ground(o: float) -> void:
	var size := extent + 120.0
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(size, size)
	g.mesh = pm
	g.material_override = _ground_mat(Color("#1d1f30"), 0.85, 0.0)
	g.name = "Asphalt"
	add_child(g)
	_collide(Vector3(size, 1.0, size), Vector3(0, -0.5, 0))
	# Lane markings, worn.
	var lm := _toon(Color("#5a5560"), 0.0)
	for k in blocks + 1:
		var s := o + street_width * 0.5 + k * pitch
		var t := o
		while t < -o:
			_part(Vector3(1.6, 0.02, 0.12), Vector3(t, 0.015, s), lm)
			_part(Vector3(0.12, 0.02, 1.6), Vector3(s, 0.015, t), lm)
			t += 4.0


func _block_pad(bx: float, bz: float) -> void:
	var s := block_size + sidewalk * 2.0
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(s, s)
	mi.mesh = pm
	mi.material_override = _ground_mat(Color("#272637"), 0.5, 1.0)
	mi.position = Vector3(bx + block_size * 0.5, 0.02, bz + block_size * 0.5)
	add_child(mi)
	for side in 4:
		var off := (s * 0.5) * (1.0 if side % 2 == 0 else -1.0)
		var c := Vector3(bx + block_size * 0.5, 0.06, bz + block_size * 0.5)
		if side < 2:
			c.z += off
			_part(Vector3(s, 0.12, 0.2), c, _trim_mat)
		else:
			c.x += off
			_part(Vector3(0.2, 0.12, s), c, _trim_mat)


# ---------------------------------------------------------------- paint

func _new_paint() -> Dictionary:
	var mats := [1, 1, 2, 2, 3, 4, 5, 5]
	var mt: int = mats[rng.randi() % mats.size()]
	var ci := rng.randi() % 3
	for tries in 8:
		if mt != int(_prev_paint.x):
			break
		mt = mats[rng.randi() % mats.size()]
		ci = rng.randi() % 3
	_prev_paint = Vector2(mt, ci)
	var c: Color = WALL_BASES[mt][ci]
	c = c.lightened(rng.randf_range(0.0, 0.08)) if rng.randf() < 0.5 else c.darkened(rng.randf_range(0.0, 0.15))
	c.h = wrapf(c.h + rng.randf_range(-0.025, 0.025), 0.0, 1.0)
	return {
		"mat": float(mt), "color": c,
		"angle": rng.randf_range(-0.35, 0.35) + (PI * 0.5 if rng.randf() < 0.35 else 0.0),
		"scale": rng.randf_range(0.7, 1.6),
		"grime": rng.randf_range(0.15, 0.7),
		"streaks": rng.randf_range(0.1, 1.0),
		"win": rng.randi() % 5,
		"lit": rng.randf_range(0.5, 1.4) * float(ZONES[_zone_now]["lit"]),
		"tone": rng.randf(),
		"frame": [0.0, 0.5, 1.0][rng.randi() % 3],
		"ledge": rng.randi() % 3,          # 0 none, 1 every floor, 2 every other
		# Own rng, so the v2 layout (same street for before/after) is kept.
		"sheet": float((SHEETS[mt] as Array)[_rng_sheet.randi() % (SHEETS[mt] as Array).size()]),
		"sheet_tile": _rng_sheet.randf_range(8.0, 10.5),
	}


# ---------------------------------------------------------------- blocks

func _block(bx: float, bz: float) -> void:
	# Two rows of lots. Height cap per lot = distance to the street it would
	# hide (north for z, west for x) / HIDE_K, with 3 m of sidewalk allowed.
	var alley := 2.0
	var depth := (block_size - alley) * 0.5
	for row in 2:
		var z0 := bz + row * (depth + alley)
		var x := bx
		while x < bx + block_size - 4.0:
			var w := float([8, 10, 12, 14, 16][rng.randi() % 5])
			w = minf(w, bx + block_size - x)
			if bx + block_size - (x + w) < 5.0:
				w = bx + block_size - x
			var d := depth - rng.randf_range(0.0, 2.0)
			var zz := z0 if row == 0 else z0 + (depth - d)
			var cap := (minf(zz - bz, x - bx) + 3.0) / HIDE_K
			var cx := x + w * 0.5
			var cz := zz + d * 0.5
			if cap < STAGE_MIN:
				if row == 0 and rng.randf() < 0.3:
					_open_lot(cx, cz, w - 0.3, d)
				else:
					_stage_building(cx, cz, w - 0.3, d)
			else:
				var fmax := clampi(int(floor((cap - ground_height - 0.8) / floor_height)) + 1, 1, max_floors)
				var floors := rng.randi_range(maxi(1, fmax - 2), fmax)
				_building(cx, cz, w - 0.3, d, floors)
			x += w
			if rng.randf() < 0.22 and x < bx + block_size - 10.0:
				x += 3.0


func _stage_building(cx: float, cz: float, w: float, d: float) -> void:
	# Near-side building: only the shop floor, top shown as a painted cut.
	stats["stage"] += 1
	var p := _new_paint()
	var h := rng.randf_range(3.4, 4.4)
	var oi := buildings.size()
	_obj_paint(p, oi, cx - w * 0.5, cz - d * 0.5, w, d, h)
	var b := _box(Vector3(w, h, d), Vector3(cx, h * 0.5, cz), _wall_mat, _obj_collide(oi))
	_paint(b, Vector3(w, h, d), p, true)
	# Broken wall stubs along the cut edge (stage-set teeth).
	for k in rng.randi_range(2, 5):
		var along := rng.randf_range(-0.45, 0.45)
		var th := rng.randf_range(0.3, 1.1)
		var tw := rng.randf_range(0.8, 2.6)
		var on_x := rng.randf() < 0.5
		var tp := Vector3(cx + along * w, h + th * 0.5, cz + d * 0.5 - 0.15) if on_x else Vector3(cx + w * 0.5 - 0.15, h + th * 0.5, cz + along * d)
		var ts := Vector3(tw, th, 0.3) if on_x else Vector3(0.3, th, tw)
		var tb := _box(ts, tp, _wall_mat)
		_paint(tb, ts, p, true)
	buildings.append({"rect": Rect2(cx - w * 0.5, cz - d * 0.5, w, d), "h": h, "place": "", "stage": true})
	# Its visible +X / +Z faces still get a shop front (alley / side street).
	_ground_floor(cx, cz, w, d, true, p, {}, h)
	_ground_floor(cx, cz, w, d, false, p, {}, h)


func _open_lot(cx: float, cz: float, w: float, d: float) -> void:
	# Camera-side open lot: low wall, fence, parked vehicle, crates, a lamp.
	stats["open"] += 1
	var p := _new_paint()
	var wall := _box(Vector3(w, 0.9, 0.3), Vector3(cx, 0.45, cz - d * 0.5 + 0.15), _wall_mat, true)
	_paint(wall, Vector3(w, 0.9, 0.3), p)
	for k in int(w / 2.0):
		_part(Vector3(0.06, 1.2, 0.06), Vector3(cx - w * 0.5 + 1.0 + k * 2.0, 1.5, cz - d * 0.5 + 0.15), _rail_mat)
	_part(Vector3(w, 0.05, 0.05), Vector3(cx, 2.05, cz - d * 0.5 + 0.15), _rail_mat)
	_part(Vector3(0.3, 0.9, d), Vector3(cx - w * 0.5 + 0.15, 0.45, cz), _trim_mat, Vector3.ZERO, true)
	_vehicle(Vector3(cx + rng.randf_range(-w, w) * 0.2, 0, cz + rng.randf_range(-1.0, 1.0)), rng.randf() < 0.5)
	for k in rng.randi_range(2, 6):
		_part(Vector3(0.7, 0.5, 0.5), Vector3(cx + rng.randf_range(-w, w) * 0.4, 0.25 + (k % 2) * 0.5, cz + rng.randf_range(-d, d) * 0.35), _wood_mat)
	buildings.append({"rect": Rect2(cx - w * 0.5, cz - d * 0.5, w, d), "h": 0.9, "place": "", "stage": true})


func _vehicle(p: Vector3, van: bool) -> void:
	var m := _car_mats[rng.randi() % _car_mats.size()]
	var ang := rng.randf_range(-0.05, 0.05) + (PI * 0.5 if rng.randf() < 0.5 else 0.0)
	var b := Basis(Vector3.UP, ang)
	var L := 5.0 if van else 4.2
	var body_h := 1.5 if van else 0.75
	_part(Vector3(L, body_h, 1.8), p + Vector3(0, 0.35 + body_h * 0.5, 0), m, Vector3(0, ang, 0), true)
	if not van:
		_part(Vector3(2.2, 0.6, 1.6), p + b * Vector3(-0.3, 1.4, 0), m, Vector3(0, ang, 0))
		_part(Vector3(2.0, 0.5, 1.64), p + b * Vector3(-0.3, 1.4, 0), _dark_mat, Vector3(0, ang, 0))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_cyl(0.33, 0.25, p + b * Vector3(sx * L * 0.33, 0.33, sz * 0.88), _tire_mat, Vector3(PI * 0.5, ang, 0))
	_part(Vector3(0.05, 0.15, 0.4), p + b * Vector3(L * 0.5, 0.8, 0.6), _neon_mat(Color("#ff4060"), 1.2), Vector3(0, ang, 0))


func _building(cx: float, cz: float, w: float, d: float, floors: int, place := "", door := {}) -> void:
	stats["tall"] += 1
	var p := _new_paint()
	var low := floors
	if floors >= 3 and rng.randf() < DISTRICT["setback"] and place == "":
		low = rng.randi_range(1, floors - 1)
	var h_total := ground_height + (floors - 1) * floor_height + 0.6
	var h1 := ground_height + (low - 1) * floor_height + (0.6 if low == floors else 0.0)
	var oi := buildings.size()
	_obj_paint(p, oi, cx - w * 0.5, cz - d * 0.5, w, d, h_total)
	var b := _box(Vector3(w, h1, d), Vector3(cx, h1 * 0.5, cz), _wall_mat, _obj_collide(oi))
	_paint(b, Vector3(w, h1, d), p)
	buildings.append({"rect": Rect2(cx - w * 0.5, cz - d * 0.5, w, d), "h": h_total, "place": place, "stage": false})
	for nx in [true, false]:
		_ground_floor(cx, cz, w, d, nx, p, door, ground_height)
		_upper(cx, cz, w, d, 1, low, nx, p)
	var top_c := Vector3(cx, 0, cz)
	var tw := w
	var td := d
	if low < floors:
		var ix := rng.randf_range(1.5, minf(3.5, w * 0.3))
		var iz := rng.randf_range(1.0, minf(3.0, d * 0.3))
		tw = w - ix
		td = d - iz
		top_c = Vector3(cx - ix * 0.5, 0, cz - iz * 0.5)
		var h2 := h_total - h1
		var p2 := p.duplicate()
		p2["color"] = (p["color"] as Color).lightened(0.05)
		var b2 := _box(Vector3(tw, h2, td), Vector3(top_c.x, h1 + h2 * 0.5, top_c.z), _wall_mat, _obj_collide(oi))
		_paint(b2, Vector3(tw, h2, td), p2)
		_cornice(cx, cz, w, d, h1, 0.25)
		# Terrace railing + clutter on the setback.
		_part(Vector3(0.05, 1.0, d), Vector3(cx + w * 0.5 - 0.1, h1 + 0.5, cz), _rail_mat)
		_part(Vector3(w, 1.0, 0.05), Vector3(cx, h1 + 0.5, cz + d * 0.5 - 0.1), _rail_mat)
		_part(Vector3(1.2, 1.0, 1.0), Vector3(cx + w * 0.5 - ix * 0.5, h1 + 0.5, cz), _rust_mat)
		for nx in [true, false]:
			_upper(top_c.x, top_c.z, tw, td, low, floors, nx, p2)
	_cornice(top_c.x, top_c.z, tw, td, h_total, 0.45)
	_roof(top_c.x, top_c.z, tw, td, h_total)


func _cornice(cx: float, cz: float, w: float, d: float, h: float, t: float) -> void:
	_part(Vector3(w + 0.5, t, d + 0.5), Vector3(cx, h - t * 0.5 + 0.1, cz), _trim_mat)
	_part(Vector3(w + 0.2, 0.5, d + 0.2), Vector3(cx, h + 0.25, cz), _trim_mat)


func _fp(cx: float, cz: float, w: float, d: float, normal_x: bool, u: float, y: float, out: float) -> Vector3:
	if normal_x:
		return Vector3(cx + w * 0.5 + out, y, cz + u)
	return Vector3(cx + u, y, cz + d * 0.5 + out)


func _fs(normal_x: bool, along: float, hgt: float, outw: float) -> Vector3:
	return Vector3(outw, hgt, along) if normal_x else Vector3(along, hgt, outw)


func _win_color(p: Dictionary) -> float:
	var r: Vector2 = ZONES[_zone_now]["win"]
	var t: float = p["tone"] if rng.randf() < 0.6 else rng.randf()
	return lerpf(r.x, r.y, t) * 0.999


func _ground_floor(cx: float, cz: float, w: float, d: float, nx: bool, p: Dictionary, door: Dictionary, gh: float) -> void:
	# Shop floor as bays: recessed door, lit glass, roller shutter or blank
	# wall with posters; plinth, fascia sign, awnings, hanging blade sign.
	var L := d if nx else w
	var lit: float = p["lit"]
	_part(_fs(nx, L, 0.45, 0.1), _fp(cx, cz, w, d, nx, 0.0, 0.22, 0.04), _trim_mat)            # plinth
	_part(_fs(nx, L + 0.1, 0.25, 0.3), _fp(cx, cz, w, d, nx, 0.0, gh - 0.1, 0.12), _trim_mat)  # shop cornice
	var bays := maxi(1, int(round(L / 3.6)))
	var bw := L / bays
	var forced: bool = not door.is_empty() and door["nx"] == nx
	var door_bay := -1
	if forced:
		door_bay = clampi(int(floor((float(door["u"]) + L * 0.5) / bw)), 0, bays - 1)
	elif rng.randf() < 0.85:
		door_bay = rng.randi() % bays
	for k in bays:
		var u := -L * 0.5 + (k + 0.5) * bw
		if forced and k == door_bay:
			u = door["u"]
		var kind: String = "door" if k == door_bay else ["glass", "glass", "shutter", "blank"][rng.randi() % 4]
		if kind == "shutter" and rng.randf() > DISTRICT["shutter_rate"] * 2.0:
			kind = "glass"
		# Pilasters between bays.
		_part(_fs(nx, 0.3, gh - 0.3, 0.2), _fp(cx, cz, w, d, nx, -L * 0.5 + k * bw + 0.15, (gh - 0.3) * 0.5, 0.06), _trim_mat)
		match kind:
			"door":
				# Recessed door: jambs stand out, the panel stays back and dark.
				for s in [-1.0, 1.0]:
					_part(_fs(nx, 0.18, DOOR_H + 0.2, 0.35), _fp(cx, cz, w, d, nx, u + s * (DOOR_W * 0.5 + 0.09), (DOOR_H + 0.2) * 0.5, 0.15), _trim_mat)
				_part(_fs(nx, DOOR_W + 0.55, 0.22, 0.4), _fp(cx, cz, w, d, nx, u, DOOR_H + 0.2, 0.18), _trim_mat)
				_part(_fs(nx, DOOR_W, DOOR_H, 0.04), _fp(cx, cz, w, d, nx, u, DOOR_H * 0.5, 0.01), _section_mat)
				_part(_fs(nx, DOOR_W + 0.3, 0.06, 0.5), _fp(cx, cz, w, d, nx, u, 0.03, 0.25), _trim_mat)     # step
				if forced:
					_part(_fs(nx, DOOR_W - 0.25, DOOR_H - 0.4, 0.03), _fp(cx, cz, w, d, nx, u, DOOR_H * 0.5 - 0.05, 0.04), _neon_mat(AMBER, 0.5))
					_part(_fs(nx, 0.3, 0.15, 0.25), _fp(cx, cz, w, d, nx, u, DOOR_H + 0.45, 0.3), _neon_mat(AMBER, 3.0))
					_light(_fp(cx, cz, w, d, nx, u, 2.7, 1.1), AMBER, 1.8, 6.5, 3.0, true)
				elif rng.randf() < 0.5:
					_add_window(_fp(cx, cz, w, d, nx, u, DOOR_H * 0.5, 0.05), nx, DOOR_W - 0.3, DOOR_H - 0.5, rng.randf() / maxf(lit, 0.2), _win_color(p), 0.5)
			"glass":
				var gw := bw - 0.8
				_add_window(_fp(cx, cz, w, d, nx, u, 1.55, 0.04), nx, gw, 2.0, rng.randf() * 0.7 / maxf(lit, 0.2), _win_color(p), p["frame"])
				_part(_fs(nx, gw + 0.15, 0.12, 0.25), _fp(cx, cz, w, d, nx, u, 0.5, 0.1), _trim_mat)       # sill
				_part(_fs(nx, gw + 0.15, 0.1, 0.12), _fp(cx, cz, w, d, nx, u, 2.6, 0.06), _trim_mat)       # head
			"shutter":
				# Roller shutter: box + corrugation; half-up ones show lit glass.
				var sw := bw - 0.6
				var up := rng.randf() < 0.4
				var sh := 1.0 if up else 2.5
				_part(_fs(nx, sw, sh, 0.08), _fp(cx, cz, w, d, nx, u, 2.75 - sh * 0.5, 0.06), _shutter_mat)
				_part(_fs(nx, sw + 0.2, 0.3, 0.3), _fp(cx, cz, w, d, nx, u, 2.9, 0.15), _metal_mat)       # roll box
				if up:
					_add_window(_fp(cx, cz, w, d, nx, u, 1.05, 0.04), nx, sw - 0.1, 1.4, rng.randf() * 0.5 / maxf(lit, 0.2), _win_color(p), 0.0)
			_:
				if rng.randf() < 0.5:
					var pc := _fabric_mats[rng.randi() % _fabric_mats.size()]
					_part(_fs(nx, 0.6, 0.85, 0.02), _fp(cx, cz, w, d, nx, u + rng.randf_range(-0.5, 0.5), 1.5, 0.03), pc)  # poster
		if rng.randf() < DISTRICT["awning_rate"] * 0.6 and kind != "shutter":
			var tilt := deg_to_rad(16.0)
			var rot := Vector3(0, 0, tilt) if nx else Vector3(-tilt, 0, 0)
			_part(_fs(nx, bw - 0.2, 0.06, 1.3), _fp(cx, cz, w, d, nx, u, 2.95, 0.62), _fabric_mats[rng.randi() % _fabric_mats.size()], rot)
			_part(_fs(nx, bw - 0.2, 0.25, 0.04), _fp(cx, cz, w, d, nx, u, 2.7, 1.25), _fabric_mats[0])   # valance
	# Fascia sign band.
	if rng.randf() < DISTRICT["sign_rate"] and _has_neon():
		var sw := minf(L * 0.7, 7.0)
		var nm := _zone_neon()
		_part(_fs(nx, sw + 0.2, 0.75, 0.12), _fp(cx, cz, w, d, nx, rng.randf_range(-0.8, 0.8), gh + 0.35, 0.08), _dark_mat)
		_part(_fs(nx, sw, 0.5, 0.1), _fp(cx, cz, w, d, nx, rng.randf_range(-0.6, 0.6), gh + 0.35, 0.14), nm)
		_light(_fp(cx, cz, w, d, nx, 0.0, gh, 2.2), nm.get_shader_parameter("color"), 1.8, 9.0, nm.get_shader_parameter("seed"))
	elif rng.randf() < 0.5:
		_part(_fs(nx, minf(L * 0.6, 5.0), 0.6, 0.08), _fp(cx, cz, w, d, nx, 0.0, gh + 0.35, 0.06), _wood_mat)   # painted board
	# Hanging blade sign on a bracket.
	if rng.randf() < DISTRICT["blade_rate"] and _has_neon():
		var bu := (L * 0.5 - 0.8) * (1.0 if rng.randf() < 0.5 else -1.0)
		var nm2 := _zone_neon()
		_part(_fs(nx, 0.05, 0.05, 1.0), _fp(cx, cz, w, d, nx, bu, 3.35, 0.5), _rail_mat)
		_part(_fs(nx, 0.1, 0.9, 0.7), _fp(cx, cz, w, d, nx, bu, 2.85, 0.7), nm2)
	# Drain pipe at one corner.
	if rng.randf() < 0.6:
		var pu := (L * 0.5 - 0.2) * (1.0 if rng.randf() < 0.5 else -1.0)
		_cyl(0.07, gh, _fp(cx, cz, w, d, nx, pu, gh * 0.5, 0.1), _rust_mat)


func _upper(cx: float, cz: float, w: float, d: float, f0: int, f1: int, nx: bool, p: Dictionary) -> void:
	# Upper floors f0 .. f1-1 (floor 0 is the shop floor).
	if f1 <= f0:
		return
	var L := d if nx else w
	var lit: float = p["lit"]
	var base_y := func(f: int) -> float: return ground_height + (f - 1) * floor_height
	var pat: int = p["win"]
	var ww := 1.2
	var wh := 1.5
	var step := 2.6
	var skip := 0.1
	match pat:
		1:
			ww = L - 1.8; wh = 1.1; step = L
		2:
			ww = 1.0; wh = 1.6; step = 1.8
		3:
			ww = 0.6; wh = 2.0; step = 1.5
		4:
			ww = 0.9; wh = 1.2; step = 2.4; skip = 0.45
	var cols := 1 if pat == 1 else int(floor((L - 1.4) / step))
	var start := -(cols - 1) * step * 0.5
	var ledge: int = p["ledge"]
	for f in range(f0, f1):
		var y0: float = base_y.call(f)
		if ledge == 1 or (ledge == 2 and f % 2 == 0):
			_part(_fs(nx, L + 0.1, 0.18, 0.14), _fp(cx, cz, w, d, nx, 0.0, y0, 0.06), _trim_mat)
		for c in cols:
			if ww < 0.4 or rng.randf() < skip:
				continue
			var u := start + c * step
			var y := y0 + 1.55
			_add_window(_fp(cx, cz, w, d, nx, u, y, 0.03), nx, ww, wh, rng.randf() / maxf(lit, 0.2), _win_color(p), p["frame"])
			_part(_fs(nx, ww + 0.2, 0.1, 0.16), _fp(cx, cz, w, d, nx, u, y - wh * 0.5 - 0.05, 0.08), _trim_mat)     # sill
			_part(_fs(nx, ww + 0.1, 0.12, 0.08), _fp(cx, cz, w, d, nx, u, y + wh * 0.5 + 0.06, 0.04), _trim_mat)    # lintel
			if rng.randf() < 0.12:
				_part(_fs(nx, 0.8, 0.55, 0.45), _fp(cx, cz, w, d, nx, u + ww * 0.5 + 0.5, y - 0.6, 0.25), _metal_mat)  # AC unit
				_part(_fs(nx, 0.6, 0.04, 0.42), _fp(cx, cz, w, d, nx, u + ww * 0.5 + 0.5, y - 0.9, 0.24), _rail_mat)
	var top: float = base_y.call(f1)
	# Balconies.
	if rng.randf() < DISTRICT["balcony"] and f1 - f0 >= 2:
		var bu := rng.randf_range(-L * 0.25, L * 0.25)
		for f in range(f0, f1):
			if rng.randf() < 0.6:
				var y0: float = base_y.call(f)
				_part(_fs(nx, 2.4, 0.14, 1.0), _fp(cx, cz, w, d, nx, bu, y0 + 0.07, 0.5), _trim_mat)
				_part(_fs(nx, 2.4, 0.05, 0.05), _fp(cx, cz, w, d, nx, bu, y0 + 1.05, 0.98), _rail_mat)
				for s in 5:
					_part(_fs(nx, 0.04, 0.95, 0.04), _fp(cx, cz, w, d, nx, bu - 1.15 + s * 0.575, y0 + 0.55, 0.98), _rail_mat)
				if rng.randf() < 0.3:
					_part(_fs(nx, 1.6, 0.6, 0.03), _fp(cx, cz, w, d, nx, bu, y0 + 1.6, 0.9), _fabric_mats[rng.randi() % _fabric_mats.size()])  # laundry
	# Fire escape: platforms, railings and zig-zag ladders.
	if rng.randf() < DISTRICT["fire_escape"] and f1 - f0 >= 2 and L > 7.0:
		var fu := (L * 0.5 - 2.0) * (1.0 if rng.randf() < 0.5 else -1.0)
		for f in range(f0, f1):
			var y0: float = base_y.call(f)
			_part(_fs(nx, 3.0, 0.06, 1.2), _fp(cx, cz, w, d, nx, fu, y0 + 0.05, 0.6), _rail_mat)
			_part(_fs(nx, 3.0, 0.04, 0.04), _fp(cx, cz, w, d, nx, fu, y0 + 1.0, 1.18), _rail_mat)
			_part(_fs(nx, 0.04, 1.0, 1.2), _fp(cx, cz, w, d, nx, fu - 1.5, y0 + 0.5, 0.6), _rail_mat)
			_part(_fs(nx, 0.04, 1.0, 1.2), _fp(cx, cz, w, d, nx, fu + 1.5, y0 + 0.5, 0.6), _rail_mat)
			var ang := atan2(floor_height, 2.6) * (1.0 if f % 2 == 0 else -1.0)
			var rot := Vector3(ang, 0, 0) if nx else Vector3(0, 0, ang)
			_part(_fs(nx, 3.0, 0.05, 0.45), _fp(cx, cz, w, d, nx, fu, y0 - floor_height * 0.5, 0.35), _rail_mat, rot)
	# Pipes: vertical drain + gutter at the top, sometimes a horizontal run.
	if rng.randf() < 0.6:
		var pu := (L * 0.5 - 0.25) * (1.0 if rng.randf() < 0.5 else -1.0)
		var y0: float = base_y.call(f0)
		_cyl(0.07, top - y0, _fp(cx, cz, w, d, nx, pu, (top + y0) * 0.5, 0.1), _rust_mat)
		_part(_fs(nx, L, 0.12, 0.16), _fp(cx, cz, w, d, nx, 0.0, top - 0.1, 0.1), _rust_mat)
	if rng.randf() < 0.35:
		var py: float = base_y.call(rng.randi_range(f0, f1 - 1)) + 0.2
		_cyl(0.06, L * 0.8, _fp(cx, cz, w, d, nx, 0.0, py, 0.12), _metal_mat, Vector3(PI * 0.5, 0, 0) if nx else Vector3(0, 0, PI * 0.5))
	# Vertical blade sign high on the facade (Neon Market stacks them).
	if rng.randf() < DISTRICT["blade_rate"] * 0.7 and f1 - f0 >= 2 and _has_neon():
		var bh := minf(rng.randf_range(2.5, 6.0), top - base_y.call(f0) - 0.5)
		var by: float = base_y.call(f0) + bh * 0.5 + 0.3
		var bu := (L * 0.5 - 0.6) * (1.0 if rng.randf() < 0.5 else -1.0)
		var nm := _zone_neon()
		_part(_fs(nx, 0.14, bh, 1.0), _fp(cx, cz, w, d, nx, bu, by, 0.6), nm)
		_part(_fs(nx, 0.06, 0.06, 0.6), _fp(cx, cz, w, d, nx, bu, by + bh * 0.5 + 0.1, 0.3), _rail_mat)
		_light(_fp(cx, cz, w, d, nx, bu, by, 1.8), nm.get_shader_parameter("color"), 2.2, 11.0, nm.get_shader_parameter("seed"))


func _roof(cx: float, cz: float, w: float, d: float, h: float) -> void:
	if rng.randf() < DISTRICT["slant_roof"] and w < 14.0:
		# Slanted corrugated roof falling toward the street (+Z).
		var ang := deg_to_rad(rng.randf_range(12.0, 22.0))
		var rise := tan(ang) * d
		_part(Vector3(w + 0.3, 0.12, d / cos(ang) + 0.3), Vector3(cx, h + rise * 0.5 + 0.5, cz), _shutter_mat, Vector3(ang, 0, 0))
		_part(Vector3(w, rise, 0.2), Vector3(cx, h + 0.5 + rise * 0.5, cz - d * 0.5), _trim_mat)
	for k in rng.randi_range(1, 4):
		var px := cx + rng.randf_range(-w, w) * 0.3
		var pz := cz + rng.randf_range(-d, d) * 0.3
		match rng.randi() % 6:
			0:
				var r := rng.randf_range(0.7, 1.2)
				var th := rng.randf_range(1.6, 2.4)
				for lx in [-0.5, 0.5]:
					for lz in [-0.5, 0.5]:
						_part(Vector3(0.08, 1.0, 0.08), Vector3(px + lx * r, h + 1.0, pz + lz * r), _metal_mat)
				_cyl(r, th, Vector3(px, h + 1.5 + th * 0.5, pz), _rust_mat if rng.randf() < 0.6 else _metal_mat)
				_cyl(r * 0.6, 0.3, Vector3(px, h + 1.65 + th, pz), _metal_mat)
			1:
				_part(Vector3(1.4, 0.5, 1.4), Vector3(px, h + 0.75, pz), _metal_mat)
				_cyl(0.6, 0.35, Vector3(px, h + 1.15, pz), _dark_mat)
			2:
				var ah := rng.randf_range(3.0, 6.5)
				_part(Vector3(0.07, ah, 0.07), Vector3(px, h + 0.5 + ah * 0.5, pz), _rail_mat)
				for c in rng.randi_range(1, 3):
					_part(Vector3(0.9, 0.04, 0.04), Vector3(px, h + 0.5 + ah * (0.55 + c * 0.13), pz), _rail_mat, Vector3(0, rng.randf() * PI, 0))
				_part(Vector3(0.12, 0.12, 0.12), Vector3(px, h + 0.5 + ah, pz), _neon_mat(Color("#ff4060"), 1.5))
			3:
				_part(Vector3(0.08, 1.2, 0.08), Vector3(px, h + 1.1, pz), _metal_mat)
				_cyl(0.7, 0.08, Vector3(px, h + 1.8, pz), _metal_mat, Vector3(deg_to_rad(55), deg_to_rad(45), 0))
			4:
				var s := Vector3(rng.randf_range(1.6, 3.0), rng.randf_range(2.0, 2.5), rng.randf_range(1.6, 2.6))
				_part(s, Vector3(px, h + 0.5 + s.y * 0.5, pz), _rust_mat if rng.randf() < 0.5 else _wood_mat)
				_part(Vector3(s.x + 0.3, 0.1, s.z + 0.3), Vector3(px, h + 0.55 + s.y, pz), _shutter_mat, Vector3(0.1, 0, 0))
			_:
				for a in rng.randi_range(2, 4):
					_part(Vector3(0.9, 0.7, 0.7), Vector3(px + a * 1.1 - 1.5, h + 0.85, pz), _metal_mat)
	if rng.randf() < 0.3 and _has_neon():
		var pw := minf(w * 0.7, 7.0)
		var py := h + 3.0
		_part(Vector3(0.12, 2.6, 0.12), Vector3(cx - pw * 0.4, h + 1.8, cz + d * 0.3), _metal_mat)
		_part(Vector3(0.12, 2.6, 0.12), Vector3(cx + pw * 0.4, h + 1.8, cz + d * 0.3), _metal_mat)
		var nm := _zone_neon()
		_part(Vector3(pw, 1.6, 0.12), Vector3(cx, py, cz + d * 0.3), nm)
		_light(Vector3(cx, py, cz + d * 0.3 + 2.0), nm.get_shader_parameter("color"), 2.4, 14.0, nm.get_shader_parameter("seed"))


# ---------------------------------------------------------------- camera side

func _camera_side_props(bx: float, bz: float) -> void:
	# The sidewalks on the camera side of the streets (block's north edge and
	# west edge) stay open: railings, low walls, stalls, vehicles, pipes.
	var y_off := 0.0
	# North sidewalk (z just below bz), running along x.
	var x := bx + 1.0
	while x < bx + block_size - 2.0:
		var r := rng.randf()
		var z := bz - 0.6
		if r < 0.3:
			var L := rng.randf_range(3.0, 6.0)
			_part(Vector3(L, 0.05, 0.05), Vector3(x + L * 0.5, 1.0, z), _rail_mat)
			_part(Vector3(L, 0.05, 0.05), Vector3(x + L * 0.5, 0.55, z), _rail_mat)
			for k in int(L / 1.5) + 1:
				_part(Vector3(0.05, 1.0, 0.05), Vector3(x + k * 1.5, 0.5, z), _rail_mat)
			x += L + 1.5
		elif r < 0.45:
			var L2 := rng.randf_range(2.0, 4.0)
			_part(Vector3(L2, 0.8, 0.35), Vector3(x + L2 * 0.5, 0.4, z), _trim_mat, Vector3.ZERO, true)
			x += L2 + 1.5
		elif r < 0.62:
			_vehicle(Vector3(x + 2.5, y_off, bz - sidewalk - 1.3), rng.randf() < 0.3)
			x += 6.0
		elif r < 0.72:
			# Small street stall (low, open).
			var fab := _fabric_mats[rng.randi() % _fabric_mats.size()]
			_part(Vector3(1.8, 0.9, 0.8), Vector3(x + 0.9, 0.45, z - 0.2), _wood_mat, Vector3.ZERO, true)
			_part(Vector3(2.2, 0.05, 1.4), Vector3(x + 0.9, 2.2, z - 0.2), fab, Vector3(-0.15, 0, 0))
			for sx in [0.0, 1.8]:
				_part(Vector3(0.05, 2.2, 0.05), Vector3(x + sx, 1.1, z + 0.2), _rail_mat)
			_part(Vector3(0.2, 0.2, 0.2), Vector3(x + 0.9, 1.9, z), _neon_mat(AMBER, 2.4))
			x += 3.5
		elif r < 0.8:
			# Low pipe run along the curb.
			var L3 := rng.randf_range(4.0, 8.0)
			_cyl(0.18, L3, Vector3(x + L3 * 0.5, 0.35, z), _rust_mat, Vector3(0, 0, PI * 0.5))
			x += L3 + 1.0
		else:
			x += rng.randf_range(2.0, 4.0)
	# West sidewalk (x just below bx), running along z: fewer props.
	var zz := bz + 2.0
	while zz < bz + block_size - 2.0:
		var r2 := rng.randf()
		if r2 < 0.3:
			var L4 := rng.randf_range(3.0, 5.0)
			_part(Vector3(0.05, 0.05, L4), Vector3(bx - 0.6, 1.0, zz + L4 * 0.5), _rail_mat)
			for k in int(L4 / 1.5) + 1:
				_part(Vector3(0.05, 1.0, 0.05), Vector3(bx - 0.6, 0.5, zz + k * 1.5), _rail_mat)
			zz += L4 + 2.0
		elif r2 < 0.45:
			var v := Vector3(bx - sidewalk - 1.3, 0, zz + 2.5)
			_vehicle(v, false)
			zz += 6.0
		else:
			zz += rng.randf_range(3.0, 6.0)


# ---------------------------------------------------------------- light pockets

func _light_pockets(bx: float, bz: float) -> void:
	var zd: Dictionary = ZONES[_zone_now]
	var n: int = zd["pools"]
	if n == 0 or zd["lamp"] == null:
		return
	for k in n:
		var along := rng.randf_range(4.0, block_size - 4.0)
		var c: Color = zd["lamp"]
		if not (zd["neon"] as Array).is_empty() and rng.randf() < 0.5:
			c = zd["neon"][rng.randi() % zd["neon"].size()]
		var p := Vector3(bx + block_size + 2.5, 3.2, bz + along) if k % 2 == 0 else Vector3(bx + along, 3.2, bz + block_size + 2.5)
		_light(p, c, 3.4, 13.0, rng.randf() * 100.0)


# ---------------------------------------------------------------- plaza + places

func _plaza(bx: float, bz: float) -> void:
	var c := Vector3(bx + block_size * 0.5, 0.0, bz + block_size * 0.5)
	for i in 4:
		for j in 3:
			if (i == 1 and j == 1) or (i == 3 and j == 2):
				continue
			_stall(c + Vector3(-11.0 + i * 7.3, 0.0, -9.0 + j * 9.0))
	holo = Node3D.new()
	holo.name = "HoloFish"
	holo.position = c + Vector3(0, 19.0, 0)
	add_child(holo)
	var hm := ShaderMaterial.new()
	hm.shader = preload("res://shaders/holo.gdshader")
	var body := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	body.mesh = sm
	body.scale = Vector3(1.2, 1.4, 4.5)
	body.material_override = hm
	holo.add_child(body)
	var tail := MeshInstance3D.new()
	var pr := PrismMesh.new()
	pr.size = Vector3(3.0, 2.5, 0.2)
	tail.mesh = pr
	tail.rotation = Vector3(0, PI * 0.5, PI * 0.5)
	tail.position = Vector3(0, 0, 5.2)
	tail.material_override = hm
	holo.add_child(tail)
	_part(Vector3(0.5, 12.0, 0.5), c + Vector3(0, 6.0, 0), _metal_mat, Vector3.ZERO, true)
	_part(Vector3(1.4, 0.6, 1.4), c + Vector3(0, 12.2, 0), _metal_mat)
	_light(c + Vector3(0, 14.0, 0), PINK, 3.0, 22.0, 1.0, true)
	_places(c)


func _begin_group(name_: String) -> Node3D:
	var g := Node3D.new()
	g.name = name_
	add_child(g)
	_group = g
	var b := StaticBody3D.new()
	b.name = "Body"
	g.add_child(b)
	_cur_body = b
	return g


func _end_group() -> void:
	_group = null
	_cur_body = _body


func _places(c: Vector3) -> void:
	# Noodle Corner: one-floor annex (x 4..10, z 12..17.6), stall + stools under
	# an outside stair on its +Z face, side door on +X.
	var g := _begin_group("Place_noodle")
	var ncx := c.x + 7.0
	var ncz := c.z + 14.8
	var p := _new_paint()
	p["mat"] = 2.0
	p["color"] = Color("#43272b")
	var oi := buildings.size()
	_obj_paint(p, oi, ncx - 3.0, ncz - 2.8, 6.0, 5.6, 3.6)
	var nb := _box(Vector3(6.0, 3.6, 5.6), Vector3(ncx, 1.8, ncz), _wall_mat, _obj_collide(oi))
	_paint(nb, Vector3(6.0, 3.6, 5.6), p)
	buildings.append({"rect": Rect2(ncx - 3.0, ncz - 2.8, 6.0, 5.6), "h": 3.6, "place": "noodle", "stage": false})
	_ground_floor(ncx, ncz, 6.0, 5.6, true, p, {"nx": true, "u": 0.0}, 3.6)
	_cornice(ncx, ncz, 6.0, 5.6, 3.6, 0.25)
	var sz := ncz + 2.8 + 0.55
	var x_bot := ncx - 2.8
	var x_top := ncx + 2.6
	for s in 18:
		var t := (s + 0.5) / 18.0
		_box(Vector3(0.3, 0.06, 1.0), Vector3(lerpf(x_bot, x_top, t), (s + 1) * 0.2, sz), _rail_mat)
	var run := x_top - x_bot
	var ang := atan2(3.6, run)
	var slen := sqrt(run * run + 3.6 * 3.6)
	for side in [-0.52, 0.52]:
		_box(Vector3(slen, 0.22, 0.06), Vector3((x_bot + x_top) * 0.5, 1.8, sz + side), _rust_mat, false, Vector3(0, 0, ang))
		_box(Vector3(slen, 0.04, 0.04), Vector3((x_bot + x_top) * 0.5, 2.75, sz + side), _rail_mat, false, Vector3(0, 0, ang))
	_box(Vector3(0.1, 3.6, 0.1), Vector3(x_top, 1.8, sz + 0.5), _rail_mat, true)
	_collide(Vector3(2.4, 1.3, 1.1), Vector3(x_bot + 1.2, 0.65, sz))
	var cx2 := ncx + 1.4
	_box(Vector3(2.2, 1.0, 0.7), Vector3(cx2, 0.5, sz - 0.15), _wood_mat, true)
	_box(Vector3(2.4, 0.06, 0.85), Vector3(cx2, 1.03, sz - 0.1), _metal_mat)
	for k in 3:
		_cyl(0.15, 0.12, Vector3(cx2 - 0.7 + k * 0.7, 1.12, sz - 0.2), _rust_mat)
		_cyl(0.04, 0.7, Vector3(cx2 - 0.7 + k * 0.7, 0.35, sz + 1.0), _rail_mat)
		_cyl(0.22, 0.08, Vector3(cx2 - 0.7 + k * 0.7, 0.72, sz + 1.0), _fabric_mats[0])
		_box(Vector3(0.16, 0.22, 0.16), Vector3(cx2 - 0.7 + k * 0.7, 1.95, sz), _neon_mat(AMBER, 3.0))
	_box(Vector3(2.0, 0.4, 0.08), Vector3(cx2, 2.5, sz + 0.5), _neon_mat(MAGENTA, 2.4))
	_light(Vector3(cx2, 1.8, sz + 1.0), AMBER, 2.0, 7.0, 2.0, true)
	_end_group()
	var door := Vector3(ncx + 3.0 + 0.8, 0.05, ncz)
	places.append({"id": "noodle", "name": "Noodle Corner", "door": door, "color": MAGENTA})
	_anim_door("noodle", Vector3(ncx + 3.0, 0.0, ncz), true)
	_make_room("noodle", "Noodle Corner", g, Rect2(ncx - 2.75, ncz - 2.55, 5.5, 5.1), Rect2(ncx - 3.0, ncz - 2.8, 6.0, 5.6), true, door, ROOM_IMPORTANT)

	# Kiosk 24: 2 floors (x 12.6..18, z -8..0), door on +X.
	g = _begin_group("Place_shop")
	var kx := c.x + 15.3
	var kz := c.z - 4.0
	_building(kx, kz, 5.4, 8.0, 2, "shop", {"nx": true, "u": 1.0})
	_box(Vector3(0.1, 0.5, 2.6), Vector3(kx + 2.85, ground_height + 0.35, kz + 1.0), _neon_mat(CYAN, 2.2))
	_light(Vector3(kx + 4.5, 2.6, kz + 1.0), Color("#9FEFF5"), 2.4, 9.0, 4.0, true)
	_end_group()
	door = Vector3(kx + 2.7 + 0.8, 0.05, kz + 1.0)
	places.append({"id": "shop", "name": "Kiosk 24", "door": door, "color": CYAN})
	_anim_door("shop", Vector3(kx + 2.7, 0.0, kz + 1.0), true)
	_make_room("shop", "Kiosk 24", g, Rect2(kx - 2.45, kz - 3.75, 4.9, 7.5), Rect2(kx - 2.7, kz - 4.0, 5.4, 8.0), true, door, ROOM_SMALL)

	# Stack Apt 1B: 4 floors (x 12.6..18, z 2..17.6), door on +Z (spawn street).
	g = _begin_group("Place_apt")
	var ax := c.x + 15.3
	var az := c.z + 9.8
	_building(ax, az, 5.4, 15.6, 4, "apt", {"nx": false, "u": 0.0})
	_end_group()
	door = Vector3(ax, 0.05, az + 7.8 + 0.8)
	places.append({"id": "apt", "name": "Stack Apt 1B", "door": door, "color": AMBER})
	_anim_door("apt", Vector3(ax, 0.0, az + 7.8), false)
	_make_room("apt", "Stack Apt 1B", g, Rect2(ax - 2.45, az + 2.2, 4.9, 5.35), Rect2(ax - 2.7, az - 7.8, 5.4, 15.6), false, door, ROOM_SMALL)


func _stall(p: Vector3) -> void:
	var fabric := _fabric_mats[rng.randi() % _fabric_mats.size()]
	_part(Vector3(2.6, 1.0, 1.3), p + Vector3(0, 0.5, 0), _rust_mat if rng.randf() < 0.5 else _wood_mat, Vector3.ZERO, true)
	_part(Vector3(2.6, 2.0, 0.15), p + Vector3(0, 1.0, -1.0), _metal_mat, Vector3.ZERO, true)
	for sx in [-1.25, 1.25]:
		_part(Vector3(0.08, 2.5, 0.08), p + Vector3(sx, 1.25, 0.6), _rail_mat)
	_part(Vector3(3.2, 0.08, 2.6), p + Vector3(0, 2.6, -0.1), fabric, Vector3(deg_to_rad(10.0), 0, 0))
	var lamp := _neon_mat(AMBER, 3.0)
	_part(Vector3(0.25, 0.25, 0.25), p + Vector3(0, 2.3, 0.4), lamp)
	if rng.randf() < 0.6:
		_light(p + Vector3(0, 2.0, 1.0), AMBER, 1.5, 6.0, lamp.get_shader_parameter("seed"))
	for k in rng.randi_range(0, 2):
		_part(Vector3(0.6, 0.45, 0.45), p + Vector3(rng.randf_range(-1.6, 1.6), 0.23, rng.randf_range(0.9, 1.4)), _wood_mat)


# ---------------------------------------------------------------- street life

func _street_life(o: float) -> void:
	for k in blocks + 1:
		var s := o + street_width * 0.5 + k * pitch
		for t in range(blocks):
			var a := o + street_width + t * pitch + block_size * 0.5
			_zone_now = zones[t][clampi(k, 0, blocks - 1)]
			var lamp = ZONES[_zone_now]["lamp"]
			if rng.randf() < 0.55:
				var lp := Vector3(a, 0.0, s + street_width * 0.5 - 0.7)
				_part(Vector3(0.14, 5.0, 0.14), lp + Vector3(0, 2.5, 0), _rail_mat, Vector3.ZERO, true)
				_part(Vector3(0.9, 0.12, 0.3), lp + Vector3(0, 5.0, -0.4), _neon_mat(lamp, 1.8) if lamp != null else _dark_mat)
				if lamp != null:
					_light(lp + Vector3(0, 4.6, -0.8), lamp, 1.6, 9.0, rng.randf() * 100.0)


func _cables(o: float) -> void:
	for k in range(1, blocks):
		var s := o + street_width * 0.5 + k * pitch
		for n in 6:
			var a := rng.randf_range(o + 10.0, -o - 10.0)
			var y := rng.randf_range(6.5, 9.5)
			var len_ := street_width + 1.5
			var along_x := rng.randf() < 0.5
			var p := Vector3(s, y, a) if along_x else Vector3(a, y, s)
			var sz := Vector3(len_, 0.04, 0.04) if along_x else Vector3(0.04, 0.04, len_)
			_part(sz, p, _dark_mat)
			if rng.randf() < 0.4:
				_part(Vector3(0.3, 0.4, 0.3), p + Vector3(0, -0.4, 0), _neon_mat(PINK, 1.6))


# ---------------------------------------------------------------- v3 detail + zones

func _sag_cable(a: Vector3, b: Vector3, sag: float, thick: float, mat: Material) -> void:
	# A drooping cable as 5 straight segments.
	var n := 5
	var prev := a
	for k in range(1, n + 1):
		var t := float(k) / n
		var p := a.lerp(b, t) - Vector3(0, sag * sin(PI * t), 0)
		var d := p - prev
		var bas := Basis.looking_at(d.normalized(), Vector3.UP if absf(d.normalized().y) < 0.95 else Vector3.RIGHT)
		_part(Vector3(thick, thick, d.length() + 0.02), (prev + p) * 0.5, mat, bas.get_euler())
		prev = p


func _extra_detail(o: float) -> void:
	# Denser street clutter like the refs: drooping cable bundles over every
	# street, conduit bundles, junction boxes and small sign boxes on the
	# camera-facing walls of tall buildings. Own rng: the v2 layout stays.
	var r := _rng_sheet
	for k in blocks + 1:
		var s := o + street_width * 0.5 + k * pitch
		for n in 9:
			var a := r.randf_range(o + 6.0, -o - 6.0)
			var y := r.randf_range(5.5, 9.0)
			var along_x := r.randf() < 0.5
			var half := street_width * 0.5 + 0.8
			for strand in r.randi_range(1, 3):
				var dy := strand * 0.12
				var off := strand * 0.18
				var pa := Vector3(s - half, y + dy, a + off) if along_x else Vector3(a + off, y + dy, s - half)
				var pb := Vector3(s + half, y + dy + r.randf_range(-0.6, 0.6), a + off) if along_x else Vector3(a + off, y + dy + r.randf_range(-0.6, 0.6), s + half)
				_sag_cable(pa, pb, r.randf_range(0.4, 1.3), 0.05, _dark_mat)
	for b in buildings:
		if b["stage"] or b["place"] != "" or b["h"] < 7.5:
			continue
		var rect: Rect2 = b["rect"]
		var h: float = b["h"]
		for nx in [true, false]:
			var L := rect.size.y if nx else rect.size.x
			var cx := rect.get_center().x
			var cz := rect.get_center().y
			var w := rect.size.x
			var d := rect.size.y
			# Conduit bundle up the facade.
			var u := (L * 0.5 - r.randf_range(0.5, 1.6)) * (1.0 if r.randf() < 0.5 else -1.0)
			for c in r.randi_range(2, 4):
				_cyl(0.035 + c * 0.01, h - 1.0, _fp(cx, cz, w, d, nx, u + c * 0.11, h * 0.5, 0.12), _metal_mat if c % 2 == 0 else _rust_mat)
			# Junction boxes and meters above the shop floor.
			for j in r.randi_range(1, 4):
				var ju := r.randf_range(-L * 0.4, L * 0.4)
				var js := Vector3(r.randf_range(0.3, 0.7), r.randf_range(0.4, 0.9), 0.22)
				_part(_fs(nx, js.x, js.y, js.z), _fp(cx, cz, w, d, nx, ju, ground_height + r.randf_range(0.5, 2.2), 0.11), _metal_mat if r.randf() < 0.6 else _rust_mat)
			# Cable droop along the facade under the roof.
			var y0 := h - r.randf_range(0.8, 2.0)
			var a := _fp(cx, cz, w, d, nx, -L * 0.45, y0, 0.2)
			var bb := _fp(cx, cz, w, d, nx, L * 0.45, y0, 0.2)
			_sag_cable(a, bb, r.randf_range(0.3, 0.9), 0.04, _dark_mat)
			# Small lit sign box, only on facades in neon zones.
			if r.randf() < 0.45:
				var zi := clampi(int(floor((cx - o - street_width * 0.5) / pitch)), 0, blocks - 1)
				var zj := clampi(int(floor((cz - o - street_width * 0.5) / pitch)), 0, blocks - 1)
				_zone_now = zones[zi][zj]
				if _has_neon():
					var su := r.randf_range(-L * 0.35, L * 0.35)
					var sy := r.randf_range(ground_height + 1.5, h - 1.5)
					_part(_fs(nx, 0.9, 0.6, 0.16), _fp(cx, cz, w, d, nx, su, sy, 0.1), _dark_mat)
					_part(_fs(nx, 0.75, 0.45, 0.05), _fp(cx, cz, w, d, nx, su, sy, 0.2), _zone_neon())


func _find_tall_zones(o: float) -> void:
	# A block is a tall zone when it has a building >= TALL_H. The zone also
	# covers the streets around it (that is where the player walks).
	var _tops := []
	for br in block_rects:
		# Tall area = tall-building floor area (>= TALL_H) is a big part of the block.
		var tall_area := 0.0
		for b in buildings:
			var r: Rect2 = b["rect"]
			if br.has_point(r.get_center()) and not b["stage"] and b["h"] >= TALL_H:
				tall_area += r.get_area()
		var frac := tall_area / br.get_area()
		_tops.append(snappedf(frac, 0.01))
		if frac >= TALL_FRAC:
			var g := br.grow(street_width * 0.5 + 1.0)
			tall_zones.append(AABB(Vector3(g.position.x, -1.0, g.position.y), Vector3(g.size.x, 12.0, g.size.y)))
	# Back ring of towers (north and west edge).
	var e := -o
	tall_zones.append(AABB(Vector3(o - 4.0, -1.0, o - 4.0), Vector3(extent + 8.0, 12.0, street_width + 4.0)))
	tall_zones.append(AABB(Vector3(o - 4.0, -1.0, o - 4.0), Vector3(street_width + 4.0, 12.0, extent + 8.0)))
	print("tall zones: ", tall_zones.size() - 2, " of ", block_rects.size(), " blocks + 2 edge strips (edge ", e, ") tops ", _tops)


func _border(o: float) -> void:
	# Back ring (north / west, far from the camera): real towers with chamfers
	# and spires. Front ring (south / east, camera side): low sheds.
	var e := -o
	for side in 4:
		var pos := -e - 6.0
		var t := -e
		while t < e:
			var w := rng.randf_range(10.0, 18.0)
			var back := side < 2
			var h := rng.randf_range(20.0, 48.0) if back else rng.randf_range(3.5, 6.0)
			var c: Vector3
			if side == 0:
				c = Vector3(t + w * 0.5, 0, pos)
			elif side == 1:
				c = Vector3(pos, 0, t + w * 0.5)
			elif side == 2:
				c = Vector3(t + w * 0.5, 0, -pos)
			else:
				c = Vector3(-pos, 0, t + w * 0.5)
			if back:
				_tower(c, w * 0.9, h)
			else:
				var size := Vector3(w, h, 12.0) if side == 2 else Vector3(12.0, h, w)
				var sb := _box(size, c + Vector3(0, h * 0.5, 0), _wall_mat, true)
				_paint(sb, size, _new_paint(), true)
			t += w


func _tower(c: Vector3, w: float, h: float) -> void:
	stats["towers"] += 1
	var p := _new_paint()
	var cm := CylinderMesh.new()
	cm.radial_segments = 8               # octagon = chamfered corners
	cm.top_radius = w * 0.55
	cm.bottom_radius = w * 0.58
	cm.height = h
	var mi := _mesh(cm, c + Vector3(0, h * 0.5, 0), _wall_mat, Vector3(0, PI / 8.0, 0))
	_paint(mi, Vector3(50.0, h, 50.0), p)
	_collide(Vector3(w, h, w), c + Vector3(0, h * 0.5, 0))
	# Window bands on the two camera faces.
	for f in range(1, int(h / floor_height) - 1):
		if rng.randf() < 0.55:
			var y := f * floor_height + 1.5
			for nxv in [true, false]:
				var off := w * 0.5 + 0.02
				var pos := c + (Vector3(off, y, 0) if nxv else Vector3(0, y, off))
				_add_window(pos, nxv, w * 0.45, 1.1, rng.randf() / 0.4, rng.randf(), 1.0)
	# Stepped crown + spire.
	var top := h
	if rng.randf() < 0.7:
		var c2 := CylinderMesh.new()
		c2.radial_segments = 8
		c2.top_radius = w * 0.35
		c2.bottom_radius = w * 0.38
		c2.height = 4.0
		var m2 := _mesh(c2, c + Vector3(0, h + 2.0, 0), _wall_mat, Vector3(0, PI / 8.0, 0))
		_paint(m2, Vector3(50.0, 4.0, 50.0), p)
		top += 4.0
	if rng.randf() < 0.6:
		var sp := CylinderMesh.new()
		sp.top_radius = 0.0
		sp.bottom_radius = 0.6
		sp.height = rng.randf_range(6.0, 14.0)
		sp.radial_segments = 6
		_mesh(sp, c + Vector3(0, top + sp.height * 0.5, 0), _metal_mat)
		_part(Vector3(0.2, 0.2, 0.2), c + Vector3(0, top + sp.height, 0), _neon_mat(Color("#ff4060"), 2.0))
	if _has_neon() and rng.randf() < 0.5:
		var nm := _zone_neon()
		_part(Vector3(0.2, h * 0.3, 1.6), c + Vector3(w * 0.56, h * 0.6, 0), nm)


# ---------------------------------------------------------------- rooms

## Room kinds (v3). Every new room picks one:
## ROOM_SMALL: apartment, shop, small interiors. The room fills the screen and
##   everything outside it is pure black.
## ROOM_IMPORTANT: key places (Noodle Corner ...). Full-screen scene, the
##   outside stays faintly visible (dim, gray, slightly blurred).
const ROOM_SMALL := "small"
const ROOM_IMPORTANT := "important"
const ROOM_WALL_H := 3.2
const ROOM_LOW_WALL := 0.45            # front (camera-side) walls are cut this low


func _make_room(id: String, nm: String, bldg: Node3D, r: Rect2, foot: Rect2, door_nx: bool, door_out: Vector3, kind := ROOM_SMALL) -> void:
	# A room inside the real building's ground floor. Hidden until entered;
	# then the building shell hides and this shows (far walls full height,
	# near walls low, no roof). Rest of the footprint = dark section slab.
	var g := Node3D.new()
	g.name = "Room_" + id
	add_child(g)
	_group = g
	var rb := StaticBody3D.new()
	g.add_child(rb)
	_cur_body = rb
	var o := Vector3(r.get_center().x, 0, r.get_center().y)
	var w := r.size.x
	var d := r.size.y
	var style: Dictionary = {
		"noodle": {"wall": [2.0, Color("#4a2a2e")], "floor": [4.0, Color("#2e2428")], "tint": Vector4(0.36, 0.22, 0.12, 1.0),
			"key": AMBER, "fill": Color("#ffcf9a"), "rim": Color("#ff7ac8")},
		"shop": {"wall": [4.0, Color("#2a3850")], "floor": [4.0, Color("#232a3a")], "tint": Vector4(0.2, 0.28, 0.34, 1.0),
			"key": Color("#dff6ff"), "fill": Color("#9fefff"), "rim": Color("#2ee6f0")},
		"apt": {"wall": [5.0, Color("#3a2c50")], "floor": [5.0, Color("#33261f")], "tint": Vector4(0.24, 0.15, 0.11, 0.8),
			"key": Color("#ffb070"), "fill": Color("#c08a6a"), "rim": Color("#8a9cff")},
	}[id]
	var slab := _box(Vector3(foot.size.x, 0.04, foot.size.y), Vector3(foot.get_center().x, 0.02, foot.get_center().y), _section_mat)
	slab.name = "Section"
	var fp := _new_paint()
	fp["mat"] = style["floor"][0]
	fp["color"] = style["floor"][1]
	fp["grime"] = 0.1
	fp["roof"] = 8.0                   # painted floor (paving cell)
	fp["sheet_amt"] = 0.35
	fp["sheet_tile"] = 4.0
	var fl := _box(Vector3(w, 0.06, d), o + Vector3(0, 0.03, 0), _wall_mat)
	_paint(fl, Vector3(w, 0.06, d), fp)
	var wp := _new_paint()
	wp["mat"] = style["wall"][0]
	wp["color"] = style["wall"][1]
	wp["sheet"] = 7.0                  # painted interior wall cell
	wp["sheet_amt"] = 0.6
	wp["sheet_tile"] = 4.5
	var hh := 3.2
	var gap := 1.3
	var du := (door_out.z - o.z) if door_nx else (door_out.x - o.x)
	var walls := [[Vector3(0.2, hh, d), o + Vector3(-w * 0.5 - 0.1, hh * 0.5, 0)],
		[Vector3(w + 0.4, hh, 0.2), o + Vector3(0, hh * 0.5, -d * 0.5 - 0.1)]]
	# Near walls (+X, +Z): low, with the door gap in the door wall.
	var lw := ROOM_LOW_WALL
	var near_x := [Vector3(0.2, lw, d), o + Vector3(w * 0.5 + 0.1, lw * 0.5, 0)]
	var near_z := [Vector3(w, lw, 0.2), o + Vector3(0, lw * 0.5, d * 0.5 + 0.1)]
	var other: Array = near_z if door_nx else near_x
	walls.append(other)
	var L := d if door_nx else w
	var a0 := -L * 0.5
	var a1 := du - gap * 0.5
	var b0 := du + gap * 0.5
	var b1 := L * 0.5
	for seg in [[a0, a1], [b0, b1]]:
		var sl: float = seg[1] - seg[0]
		if sl < 0.05:
			continue
		var mid: float = (seg[0] + seg[1]) * 0.5
		if door_nx:
			walls.append([Vector3(0.2, lw, sl), o + Vector3(w * 0.5 + 0.1, lw * 0.5, mid)])
		else:
			walls.append([Vector3(sl, lw, 0.2), o + Vector3(mid, lw * 0.5, d * 0.5 + 0.1)])
	for wl in walls:
		var b := _box(wl[0], wl[1], _wall_mat, true)
		_paint(b, wl[0], wp)
	# Invisible full-height fence on the low walls (door gap stays open).
	_collide(Vector3((other[0] as Vector3).x, 3.0, (other[0] as Vector3).z), (other[1] as Vector3) + Vector3(0, 1.1, 0))
	for k in range(3, walls.size()):
		var sz: Vector3 = walls[k][0]
		_collide(Vector3(sz.x, 3.0, sz.z), (walls[k][1] as Vector3) + Vector3(0, 1.1, 0))
	# Door frame in the gap.
	for s in [-1.0, 1.0]:
		var fpos := o + (Vector3(w * 0.5 + 0.1, 1.1, du + s * gap * 0.5) if door_nx else Vector3(du + s * gap * 0.5, 1.1, d * 0.5 + 0.1))
		_box(Vector3(0.12, 2.2, 0.12), fpos, _metal_mat)
	# Skirting.
	_box(Vector3(0.06, 0.15, d), o + Vector3(-w * 0.5 + 0.03, 0.08, 0), _dark_mat)
	_box(Vector3(w, 0.15, 0.06), o + Vector3(0, 0.08, -d * 0.5 + 0.03), _dark_mat)
	_furnish(id, o, w, d)
	# Own lighting: key practical, soft wide fill, gentle rim from the back.
	_light(o + Vector3(0, 2.6, 0), style["key"], 2.2, 7.5, 1.0, true)
	_light(o + Vector3(w * 0.3, 3.5, d * 0.4), style["fill"], 0.9, 10.0, 2.0, true)
	_light(o + Vector3(-w * 0.45, 2.8, -d * 0.45), style["rim"], 1.1, 6.0, 3.0, true)
	_group = null
	_cur_body = _body
	g.visible = false
	rb.collision_layer = 0
	var inward := Vector3(-1.6, 0, 0) if door_nx else Vector3(0, 0, -1.6)
	var door_in := door_out + inward * 0.75
	interiors[id] = {"name": nm, "room": g, "room_body": rb, "bldg": bldg, "bldg_body": bldg.get_node("Body"),
		"spawn": door_out + inward * 1.3, "door_in": door_in, "door_out": door_out, "door_nx": door_nx,
		"rect": r, "center": o + Vector3(0, 1.0, 0), "tint": style["tint"], "kind": kind,
		"wall_h": ROOM_WALL_H, "foot": foot, "bldg_h": _place_height(id)}


func _place_height(id: String) -> float:
	for b in buildings:
		if b["place"] == id:
			return b["h"]
	return 4.0


func _anim_door(id: String, face_center: Vector3, nx: bool) -> void:
	# v3b: a real door panel on a hinge, opened / closed by the entry
	# animation in main.gd. Sits just in front of the lit door recess.
	var pivot := Node3D.new()
	pivot.name = "Door_" + id
	var panel := MeshInstance3D.new()
	var bm := BoxMesh.new()
	var glass := MeshInstance3D.new()
	var gm := BoxMesh.new()
	if nx:
		pivot.position = face_center + Vector3(0.07, 0.0, -DOOR_W * 0.5)
		bm.size = Vector3(0.06, DOOR_H, DOOR_W)
		panel.position = Vector3(0.0, DOOR_H * 0.5, DOOR_W * 0.5)
		gm.size = Vector3(0.02, 0.5, DOOR_W * 0.55)
		glass.position = Vector3(0.035, DOOR_H * 0.68, DOOR_W * 0.5)
	else:
		pivot.position = face_center + Vector3(-DOOR_W * 0.5, 0.0, 0.07)
		bm.size = Vector3(DOOR_W, DOOR_H, 0.06)
		panel.position = Vector3(DOOR_W * 0.5, DOOR_H * 0.5, 0.0)
		gm.size = Vector3(DOOR_W * 0.55, 0.5, 0.02)
		glass.position = Vector3(DOOR_W * 0.5, DOOR_H * 0.68, 0.035)
	panel.mesh = bm
	panel.material_override = _shutter_mat
	glass.mesh = gm
	var nm := ShaderMaterial.new()       # own material: no layout rng use
	nm.shader = _neon_shader
	nm.set_shader_parameter("color", AMBER)
	nm.set_shader_parameter("energy", 1.4)
	glass.material_override = nm
	pivot.add_child(panel)
	pivot.add_child(glass)
	add_child(pivot)
	# Swing outward (toward the street / camera): +X face turns +, +Z face -.
	doors[id] = {"pivot": pivot, "open": deg_to_rad(95.0) if nx else deg_to_rad(-95.0)}


func _furnish(id: String, o: Vector3, w: float, d: float) -> void:
	var bw := -w * 0.5
	var bz := -d * 0.5
	match id:
		"noodle":
			_box(Vector3(w - 1.6, 1.0, 0.75), o + Vector3(-0.4, 0.5, bz + 0.6), _wood_mat, true)
			_box(Vector3(w - 1.4, 0.06, 0.9), o + Vector3(-0.4, 1.03, bz + 0.65), _metal_mat)
			for k in 4:
				var sx := bw + 1.0 + k * (w - 2.4) / 3.0
				_cyl(0.04, 0.7, o + Vector3(sx, 0.35, bz + 1.5), _metal_mat)
				_cyl(0.22, 0.08, o + Vector3(sx, 0.72, bz + 1.5), _fabric_mats[0])
				_cyl(0.17, 0.3, o + Vector3(sx, 1.2, bz + 0.5), _rust_mat)
			_box(Vector3(w - 2.0, 0.06, 0.35), o + Vector3(-0.4, 2.0, bz + 0.18), _wood_mat)
			for k in 7:
				_cyl(0.12, 0.1, o + Vector3(bw + 1.0 + k * 0.5, 2.08, bz + 0.2), _metal_mat)
			_box(Vector3(2.2, 0.5, 0.06), o + Vector3(-0.4, 2.6, bz + 0.04), _neon_mat(MAGENTA, 2.0))
			for k in 3:
				_box(Vector3(0.2, 0.25, 0.2), o + Vector3(bw + 1.2 + k * 1.5, 2.6, bz + 1.6), _neon_mat(AMBER, 3.0))
			_box(Vector3(1.0, 0.75, 0.8), o + Vector3(bw + 1.0, 0.38, d * 0.5 - 1.2), _wood_mat, true)
			for k in 2:
				_cyl(0.2, 0.45, o + Vector3(bw + 0.6 + k * 0.8, 0.23, d * 0.5 - 0.5), _fabric_mats[2])
			_add_window(o + Vector3(bw + 0.02, 1.7, 0.6), true, 1.6, 1.1, 0.0, 0.7, 0.5)
		"shop":
			for sh in 3:
				_box(Vector3(0.5, 0.05, d - 1.5), o + Vector3(bw + 0.3, 0.5 + sh * 0.6, -0.4), _metal_mat)
				_box(Vector3(w - 1.8, 0.05, 0.5), o + Vector3(-0.6, 0.5 + sh * 0.6, bz + 0.3), _metal_mat)
				for k in int(d - 2.0):
					_box(Vector3(0.35, 0.3, 0.3), o + Vector3(bw + 0.3, 0.7 + sh * 0.6, bz + 1.0 + k * 0.9), _fabric_mats[(k + sh) % _fabric_mats.size()])
				for k in int(w - 2.0):
					_box(Vector3(0.3, 0.3, 0.35), o + Vector3(bw + 1.0 + k * 0.8, 0.7 + sh * 0.6, bz + 0.3), _fabric_mats[(k + sh + 2) % _fabric_mats.size()])
			_box(Vector3(1.1, 2.0, 0.7), o + Vector3(w * 0.5 - 0.8, 1.0, bz + 0.4), _metal_mat, true)
			_box(Vector3(0.9, 1.6, 0.04), o + Vector3(w * 0.5 - 0.8, 1.05, bz + 0.77), _neon_mat(Color("#9FEFF5"), 0.9))
			_box(Vector3(0.7, 1.0, 1.8), o + Vector3(w * 0.5 - 1.0, 0.5, d * 0.5 - 2.2), _wood_mat, true)
			_box(Vector3(0.3, 0.3, 0.4), o + Vector3(w * 0.5 - 1.0, 1.15, d * 0.5 - 2.4), _dark_mat)
			_box(Vector3(2.0, 0.4, 0.06), o + Vector3(0, 2.6, bz + 0.04), _neon_mat(CYAN, 1.8))
			_box(Vector3(1.2, 0.04, 0.3), o + Vector3(0, 3.0, 0), _neon_mat(Color("#dff6ff"), 1.6))
		"apt":
			_box(Vector3(2.0, 0.35, 1.5), o + Vector3(bw + 1.1, 0.18, bz + 0.85), _wood_mat, true)
			_box(Vector3(1.9, 0.18, 1.4), o + Vector3(bw + 1.1, 0.44, bz + 0.85), _fabric_mats[1])
			_box(Vector3(0.5, 0.12, 1.1), o + Vector3(bw + 0.35, 0.6, bz + 0.85), _fabric_mats[0])
			_box(Vector3(1.4, 0.06, 0.6), o + Vector3(w * 0.5 - 1.1, 0.75, bz + 0.35), _wood_mat, true)
			_box(Vector3(0.6, 0.4, 0.04), o + Vector3(w * 0.5 - 1.1, 1.05, bz + 0.12), _neon_mat(CYAN, 0.9))
			_box(Vector3(0.5, 0.45, 0.5), o + Vector3(w * 0.5 - 1.1, 0.23, bz + 0.9), _fabric_mats[3])
			_box(Vector3(2.2, 0.02, 1.6), o + Vector3(0.2, 0.07, 0.3), _fabric_mats[2])
			_box(Vector3(0.3, 1.6, 1.2), o + Vector3(bw + 0.2, 0.8, d * 0.5 - 1.2), _wood_mat, true)
			_cyl(0.18, 0.4, o + Vector3(w * 0.5 - 0.4, 0.2, bz + 1.5), _rust_mat)
			_add_window(o + Vector3(-0.2, 1.7, bz + 0.02), false, 1.6, 1.2, 0.0, 0.7, 1.0)
			_box(Vector3(0.2, 0.3, 0.2), o + Vector3(0.6, 1.0, bz + 0.4), _neon_mat(AMBER, 3.0))
