extends Node3D
## Greybox street grid (3x3 blocks, 4x4 intersections) + navmesh + traffic lights + street furniture.
## Replace the visuals with the real city models later; the data (seats, doors, stops, crosswalks,
## pads, lights) is what NPCs/cars/flyers use.
const R := [-72.0, -24.0, 24.0, 72.0]
const RW := 10.0          # road width
const SW := 3.0           # sidewalk width
const CURB := 0.12
const HALF := 19.0        # block half size (incl. sidewalk)
const CYCLE := 32.0       # traffic light cycle seconds
const BuildingShader := preload("res://scripts/building.gdshader")

var clock := 0.0
var blocks: Array = []        # {i,j,c:Vector3,district}
var crosswalks: Array = []    # {rect:Rect2 (x,z,w,h), axis:String, ix,iz, c:Vector3}
var cw_by_node := {}
var seats: Array = []         # {pos,fwd,kind,occ,district,nb(neighbor seat idx or -1)}
var doors: Array = []         # {pos,district}
var stops: Array = []         # {name,kind,entry:Vector3,spots:Array[Dictionary],district,station:int}
var talk_spots: Array = []    # {a:Vector3,b:Vector3,occ:[null,null],district}
var pads: Array = []          # {pos,busy,district,ground}
var buildings: Array = []     # {rect:Rect2,h}
var nav_map: RID
var nav_region: NavigationRegion3D
var sig_mats := {}
var work_spots: Array = []

const DISTRICT_NAMES := ["Tower Row", "Old Rail Yard", "Neon Market", "Home Stacks", "Low Docks"]
const DIST_COL := {
	"Tower Row": [Color(0.04, 0.06, 0.12), Color(0.2, 0.9, 1.0), 0.25],
	"Old Rail Yard": [Color(0.07, 0.05, 0.1), Color(0.55, 0.3, 0.9), 0.2],
	"Neon Market": [Color(0.07, 0.04, 0.1), Color(1.0, 0.25, 0.65), 0.55],
	"Home Stacks": [Color(0.07, 0.06, 0.09), Color(1.0, 0.7, 0.35), 0.5],
	"Low Docks": [Color(0.04, 0.07, 0.09), Color(0.1, 0.8, 0.7), 0.3]}

static func district_of(i: int, j: int) -> String:
	if j == 0:
		return "Tower Row"
	if j == 2:
		return "Low Docks"
	return ["Old Rail Yard", "Neon Market", "Home Stacks"][i]

static func district_at(p: Vector3) -> String:
	var i := clampi(int(floorf((p.x + 72.0) / 48.0)), 0, 2)
	var j := clampi(int(floorf((p.z + 72.0) / 48.0)), 0, 2)
	return district_of(i, j)

func mat(c: Color, emis := Color(0, 0, 0), e := 0.0, rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	if e > 0.0:
		m.emission_enabled = true
		m.emission = emis
		m.emission_energy_multiplier = e
	return m

func box(pos: Vector3, size: Vector3, m: Material, parent: Node = self, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func multibox(xforms: Array, m: Material, shadow := false) -> void:
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE
	mm.mesh = bm
	mm.instance_count = xforms.size()
	for k in xforms.size():
		mm.set_instance_transform(k, xforms[k])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = m
	if not shadow:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)

static func xf(pos: Vector3, size: Vector3, yaw := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw).scaled_local(size), pos)

func build() -> void:
	_environment()
	_blocks()
	_crosswalks()
	_roads_visual()
	_furniture()
	_buildings()
	_lamps_and_signals()
	_build_nav()

# ---------------------------------------------------------------- environment
func _environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.025, 0.07)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.32, 0.34, 0.6)
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.8
	env.glow_bloom = 0.1
	env.fog_enabled = true
	env.fog_light_color = Color(0.12, 0.1, 0.25)
	env.fog_density = 0.004
	we.environment = env
	add_child(we)
	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.7, 0.78, 1.0)
	moon.light_energy = 0.8
	moon.rotation_degrees = Vector3(-48, 200, 0)
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 90.0
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(moon)

# ---------------------------------------------------------------- data
func _blocks() -> void:
	for i in 3:
		for j in 3:
			var c := Vector3((R[i] + R[i + 1]) * 0.5, 0.0, (R[j] + R[j + 1]) * 0.5)
			blocks.append({"i": i, "j": j, "c": c, "district": district_of(i, j)})

func block_at(i: int, j: int) -> Dictionary:
	return blocks[i * 3 + j]

func _crosswalks() -> void:
	for ix in 4:
		for iz in 4:
			var c := Vector3(R[ix], 0, R[iz])
			var key := ix * 4 + iz
			cw_by_node[key] = []
			var defs := [
				# arm dir, axis (axis of the cars on that arm), needs blocks (i,j pairs)
				[Vector2(1, 0), "x", ix <= 2 and iz - 1 >= 0 and iz <= 2],
				[Vector2(-1, 0), "x", ix - 1 >= 0 and iz - 1 >= 0 and iz <= 2],
				[Vector2(0, 1), "z", iz <= 2 and ix - 1 >= 0 and ix <= 2],
				[Vector2(0, -1), "z", iz - 1 >= 0 and ix - 1 >= 0 and ix <= 2]]
			for d in defs:
				if not d[2]:
					continue
				var dir: Vector2 = d[0]
				var r: Rect2
				if d[1] == "x":
					var x0 := c.x + (6.0 if dir.x > 0 else -8.0)
					r = Rect2(x0, c.z - 5.6, 2.0, 11.2)
				else:
					var z0 := c.z + (6.0 if dir.y > 0 else -8.0)
					r = Rect2(c.x - 5.6, z0, 11.2, 2.0)
				var cw := {"rect": r, "axis": d[1], "ix": ix, "iz": iz, "c": Vector3(r.get_center().x, 0, r.get_center().y)}
				crosswalks.append(cw)
				cw_by_node[key].append(cw)

func crosswalks_near(p: Vector3) -> Array:
	var ix := clampi(roundi((p.x + 72.0) / 48.0), 0, 3)
	var iz := clampi(roundi((p.z + 72.0) / 48.0), 0, 3)
	return cw_by_node[ix * 4 + iz]

# ---------------------------------------------------------------- traffic lights
## traffic-light rules live in brain/signals.gd (engine neutral); these wrappers use this city's clock
const Sig := preload("res://brain/signals.gd")
func light(axis: String, t := -1.0) -> String:
	return Sig.light(axis, clock if t < 0.0 else t)

func time_to_green(axis: String) -> float:
	return Sig.time_to_green(axis, clock)

func ped_may_cross(axis: String) -> bool:
	return Sig.ped_may_cross(axis, clock)

func car_may_go(axis: String, gap: float, v: float) -> bool:
	return Sig.car_may_go(axis, clock, gap, v)

func _process(delta: float) -> void:
	_update_light_mats()

func _update_light_mats() -> void:
	for axis in ["x", "z"]:
		var s := light(axis)
		sig_mats[axis + "R"].emission_energy_multiplier = 3.0 if s == "R" else 0.05
		sig_mats[axis + "Y"].emission_energy_multiplier = 3.0 if s == "Y" else 0.05
		sig_mats[axis + "G"].emission_energy_multiplier = 3.0 if s == "G" else 0.05

func _lamps_and_signals() -> void:
	var cols := {"R": Color(1, 0.1, 0.1), "Y": Color(1, 0.8, 0.1), "G": Color(0.1, 1, 0.3)}
	var lists := {}
	for axis in ["x", "z"]:
		for k in ["R", "Y", "G"]:
			sig_mats[axis + k] = mat(cols[k] * 0.3, cols[k], 0.05)
			lists[axis + k] = []
	var poles := []
	for ix in 4:
		for iz in 4:
			for sx in [-1, 1]:
				for sz in [-1, 1]:
					var bi: int = ix - 1 if sx < 0 else ix
					var bj: int = iz - 1 if sz < 0 else iz
					if bi < 0 or bi > 2 or bj < 0 or bj > 2:
						continue
					var p := Vector3(R[ix] + sx * 5.6, 0, R[iz] + sz * 5.6)
					poles.append(xf(p + Vector3(0, 2.2, 0), Vector3(0.14, 4.4, 0.14)))
					for k_i in 3:
						var k: String = ["R", "Y", "G"][k_i]
						var y := 4.9 - k_i * 0.34
						# x-axis head sits toward the x arm, z-axis head toward the z arm
						lists["x" + k].append(xf(p + Vector3(-sx * 0.3, y, 0), Vector3(0.22, 0.26, 0.22)))
						lists["z" + k].append(xf(p + Vector3(0, y, -sz * 0.3), Vector3(0.22, 0.26, 0.22)))
	multibox(poles, mat(Color(0.12, 0.12, 0.16)), true)
	for key in lists:
		multibox(lists[key], sig_mats[key])
	# street lamps on sidewalks (emissive heads, no real light: cheap)
	var lamp_poles := []
	var lamp_heads := []
	for b in blocks:
		var c: Vector3 = b["c"]
		for t in [-12.0, 0.0, 12.0]:
			for side in 4:
				var pp := _side_point(c, side, t, 0.5)
				lamp_poles.append(xf(pp + Vector3(0, 2.5, 0), Vector3(0.12, 5.0, 0.12)))
				lamp_heads.append(xf(pp + Vector3(0, 5.0, 0), Vector3(0.5, 0.15, 0.5)))
	multibox(lamp_poles, mat(Color(0.1, 0.1, 0.14)), false)
	multibox(lamp_heads, mat(Color(1, 0.8, 0.5), Color(1.0, 0.75, 0.45), 2.5))

## point on the sidewalk of block centre c. side 0=N(-z) 1=S(+z) 2=W(-x) 3=E(+x). along = offset along the side,
## d = distance from the road-side edge towards the building.
func _side_point(c: Vector3, side: int, along: float, d: float) -> Vector3:
	match side:
		0: return c + Vector3(along, 0, -HALF + d)
		1: return c + Vector3(along, 0, HALF - d)
		2: return c + Vector3(-HALF + d, 0, along)
		_: return c + Vector3(HALF - d, 0, along)

## unit vector pointing from the building towards the road for that side
static func side_out(side: int) -> Vector3:
	return [Vector3(0, 0, -1), Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(1, 0, 0)][side]

# ---------------------------------------------------------------- roads
func _roads_visual() -> void:
	var ground := box(Vector3(0, -0.5, 0), Vector3(420, 1.0, 420), mat(Color(0.03, 0.035, 0.06)), self, false)
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(420, 1.0, 420)
	cs.shape = sh
	sb.add_child(cs)
	sb.position = Vector3(0, -0.5, 0)
	add_child(sb)
	var road_m := mat(Color(0.065, 0.07, 0.1), Color(0, 0, 0), 0.0, 0.5)
	var dashes := []
	var stripes := []
	for k in 4:
		box(Vector3(0, 0.01, R[k]), Vector3(230, 0.02, RW), road_m, self, false)
		box(Vector3(R[k], 0.012, 0), Vector3(RW, 0.02, 230), road_m, self, false)
		var t := -108.0
		while t < 108.0:
			var near := false
			for q in R:
				if absf(t - q) < 8.0:
					near = true
			if not near:
				dashes.append(xf(Vector3(t, 0.03, R[k]), Vector3(2.5, 0.01, 0.15)))
				dashes.append(xf(Vector3(R[k], 0.03, t), Vector3(0.15, 0.01, 2.5)))
			t += 6.0
	multibox(dashes, mat(Color(0.9, 0.75, 0.3)))
	# sidewalks
	var sw_m := mat(Color(0.2, 0.2, 0.28))
	for b in blocks:
		var c: Vector3 = b["c"]
		box(c + Vector3(0, CURB * 0.5, 0), Vector3(2 * HALF, CURB, 2 * HALF), sw_m, self, false)
		# collision for the whole block (buildings + sidewalk)
		var body := StaticBody3D.new()
		var col := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(2 * HALF, CURB, 2 * HALF)
		col.shape = bs
		body.add_child(col)
		body.position = c + Vector3(0, CURB * 0.5, 0)
		body.collision_layer = 1
		add_child(body)
	# crosswalks (raised table to the curb height so walkers stay level)
	var cw_m := mat(Color(0.12, 0.12, 0.17))
	for cw in crosswalks:
		var r: Rect2 = cw["rect"]
		var c: Vector3 = cw["c"]
		box(Vector3(c.x, CURB * 0.5 + 0.005, c.z), Vector3(r.size.x, CURB, r.size.y), cw_m, self, false)
		var n := 10
		for k in n:
			if cw["axis"] == "x":
				stripes.append(xf(Vector3(c.x, CURB + 0.012, r.position.y + 0.55 + k * 1.1), Vector3(1.8, 0.01, 0.5)))
			else:
				stripes.append(xf(Vector3(r.position.x + 0.55 + k * 1.1, CURB + 0.012, c.z), Vector3(0.5, 0.01, 1.8)))
	multibox(stripes, mat(Color(0.85, 0.87, 0.95)))

# ---------------------------------------------------------------- buildings
func _buildings() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var hrange := {"Tower Row": [55.0, 85.0], "Neon Market": [14.0, 30.0], "Home Stacks": [28.0, 46.0],
		"Old Rail Yard": [7.0, 13.0], "Low Docks": [6.0, 11.0]}
	var pad_count := {"Tower Row": 2, "Neon Market": 3, "Home Stacks": 2, "Old Rail Yard": 2, "Low Docks": 2}
	var pad_done := {}
	for b in blocks:
		var c: Vector3 = b["c"]
		var dn: String = b["district"]
		var col: Array = DIST_COL[dn]
		var plaza: bool = (b["i"] == 1 and b["j"] == 0)
		for qx in [-1, 1]:
			for qz in [-1, 1]:
				if plaza:
					continue
				var h := rng.randf_range(hrange[dn][0], hrange[dn][1])
				var size := Vector3(15.0, h, 15.0)
				var pos := c + Vector3(qx * 8.5, h * 0.5, qz * 8.5)
				var m := ShaderMaterial.new()
				m.shader = BuildingShader
				m.set_shader_parameter("base_color", col[0])
				m.set_shader_parameter("win_color", col[1])
				m.set_shader_parameter("density", col[2])
				box(pos, size, m)
				var bb := StaticBody3D.new()
				var bc := CollisionShape3D.new()
				var bsh := BoxShape3D.new()
				bsh.size = size
				bc.shape = bsh
				bb.add_child(bc)
				bb.position = pos
				add_child(bb)
				buildings.append({"rect": Rect2(pos.x - 7.5, pos.z - 7.5, 15, 15), "h": h})
				if dn == "Neon Market":
					# neon sign on the street-facing side
					var sx := Vector3(0, 0, 0)
					var sign_pos := pos + Vector3(-qx * 0.0, 0, 0)
					var side := 2 if qx < 0 else 3
					var sp := _side_point(c, side, qz * 8.5, 3.0) + Vector3(0, 4.5 + rng.randf() * 6.0, 0)
					var sc := Vector3(0.3, 1.2, 4.0)
					box(sp, sc, mat(col[1], col[1], 3.0), self, false)
				var key: String = dn
				if pad_done.get(key, 0) < pad_count[dn] and (qx == -1 and qz == 1 or qx == 1 and qz == -1):
					pad_done[key] = pad_done.get(key, 0) + 1
					var pp := Vector3(pos.x, h + 0.05, pos.z)
					pads.append({"pos": pp, "busy": false, "district": dn, "ground": false})
					var disc := MeshInstance3D.new()
					var cm := CylinderMesh.new()
					cm.top_radius = 5.0
					cm.bottom_radius = 5.0
					cm.height = 0.1
					disc.mesh = cm
					disc.material_override = mat(Color(0.1, 0.1, 0.15), col[1], 1.2)
					disc.position = pp
					add_child(disc)
		if plaza:
			var pp := c + Vector3(0, 0.12, 0)
			pads.append({"pos": pp, "busy": false, "district": dn, "ground": true})
			var disc := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 6.0
			cm.bottom_radius = 6.0
			cm.height = 0.1
			disc.mesh = cm
			disc.material_override = mat(Color(0.1, 0.1, 0.15), col[1], 1.2)
			disc.position = pp
			add_child(disc)
			# plaza benches under lamps
	# doors
	var dm := mat(Color(0.02, 0.02, 0.03), Color(1.0, 0.7, 0.35), 0.6)
	for b in blocks:
		if b["i"] == 1 and b["j"] == 0:
			continue
		var c: Vector3 = b["c"]
		for side in 4:
			for along in [-10.5, 10.5]:
				var p := _side_point(c, side, along, 2.35)
				doors.append({"pos": p + Vector3(0, CURB, 0), "district": b["district"]})
				var wall := _side_point(c, side, along, 2.95)
				var big := Vector3(1.3, 2.2, 0.15) if side < 2 else Vector3(0.15, 2.2, 1.3)
				box(wall + Vector3(0, 1.1 + CURB, 0), big, dm, self, false)
	# collisions for towers are the block bodies; rooftop pads are visual only

# ---------------------------------------------------------------- furniture / points of life
func _add_seat(pos: Vector3, fwd: Vector3, kind: String, dn: String) -> int:
	seats.append({"pos": pos, "fwd": fwd, "kind": kind, "occ": null, "district": dn, "nb": -1})
	return seats.size() - 1

func _bench(c: Vector3, side: int, along: float, dn: String) -> void:
	var out := side_out(side)
	var sp := _side_point(c, side, along, 2.7) + Vector3(0, CURB, 0)
	var yaw := atan2(out.x, out.z)
	var bm := mat(Color(0.25, 0.15, 0.1))
	var tang := Vector3(out.z, 0, out.x).abs()
	var seat := box(sp + Vector3(0, 0.42, 0), Vector3(1.9, 0.08, 0.5) if absf(out.z) > 0.5 else Vector3(0.5, 0.08, 1.9), bm, self, false)
	box(sp - out * 0.22 + Vector3(0, 0.75, 0), Vector3(1.9, 0.5, 0.06) if absf(out.z) > 0.5 else Vector3(0.06, 0.5, 1.9), bm, self, false)
	box(sp + Vector3(0, 0.2, 0), Vector3(1.7, 0.4, 0.4) if absf(out.z) > 0.5 else Vector3(0.4, 0.4, 1.7), mat(Color(0.1, 0.1, 0.12)), self, false)
	var tdir := Vector3(1, 0, 0) if absf(out.z) > 0.5 else Vector3(0, 0, 1)
	var s1 := _add_seat(sp + tdir * 0.45, out, "bench", dn)
	var s2 := _add_seat(sp - tdir * 0.45, out, "bench", dn)
	seats[s1]["nb"] = s2
	seats[s2]["nb"] = s1

func _stall(c: Vector3, side: int, along: float, dn: String) -> void:
	var out := side_out(side)
	var tdir := Vector3(1, 0, 0) if absf(out.z) > 0.5 else Vector3(0, 0, 1)
	var cp := _side_point(c, side, along, 2.4) + Vector3(0, CURB, 0)
	var big := Vector3(5.0, 1.0, 0.9) if absf(out.z) > 0.5 else Vector3(0.9, 1.0, 5.0)
	box(cp + Vector3(0, 0.5, 0), big, mat(Color(0.3, 0.1, 0.12)), self, false)
	box(cp + Vector3(0, 2.6, 0), big * Vector3(1, 0.0, 1) + Vector3(0, 0.12, 0) + (Vector3(0.6, 0, 0) if absf(out.z) < 0.5 else Vector3(0, 0, 0)), mat(Color(1, 0.35, 0.6), Color(1, 0.3, 0.6), 2.0), self, false)
	for k in [-1.4, 0.0, 1.4]:
		var sp = cp + out * 1.15 + tdir * k
		box(sp + Vector3(0, 0.22, 0), Vector3(0.4, 0.44, 0.4), mat(Color(0.35, 0.3, 0.3)), self, false)
		# stool facing the counter (towards the building = -out)
		_add_seat(sp + Vector3(0, 0, 0), -out, "stool", dn)
	work_spots.append({"pos": cp + out * 1.2 + tdir * 3.3, "district": dn, "face": -out})

func _talk_spot(c: Vector3, side: int, along: float, dn: String) -> void:
	var tdir := Vector3(1, 0, 0) if absf(side_out(side).z) > 0.5 else Vector3(0, 0, 1)
	var m := _side_point(c, side, along, 1.5) + Vector3(0, CURB, 0)
	talk_spots.append({"a": m - tdir * 0.65, "b": m + tdir * 0.65, "occ": [null, null], "district": dn})

func _stop(c: Vector3, side: int, along: float, dn: String, kind: String, nm: String, station := -1) -> void:
	var out := side_out(side)
	var tdir := Vector3(1, 0, 0) if absf(out.z) > 0.5 else Vector3(0, 0, 1)
	var base := _side_point(c, side, along, 2.45) + Vector3(0, CURB, 0)
	var spots := []
	for k in [-1.4, 0.0, 1.4]:
		spots.append({"pos": _side_point(c, side, along + 0.0, 1.45) + Vector3(0, CURB, 0) + tdir * k, "occ": null, "face": out})
	var sh := Vector3(5.0, 0.12, 1.0) if absf(out.z) > 0.5 else Vector3(1.0, 0.12, 5.0)
	var tint := Color(0.2, 0.9, 1.0) if kind == "maglev" else Color(1.0, 0.7, 0.35)
	box(base + Vector3(0, 2.6, 0), sh, mat(Color(0.1, 0.12, 0.18), tint, 1.5), self, false)
	box(base + Vector3(0, 0.6, 0) - out * 0.35, Vector3(4.6, 1.2, 0.08) if absf(out.z) > 0.5 else Vector3(0.08, 1.2, 4.6), mat(Color(0.12, 0.2, 0.3), tint, 0.4), self, false)
	if kind == "maglev":
		box(base + Vector3(0, 1.4, 0) - out * 0.2, Vector3(1.6, 2.8, 0.6) if absf(out.z) > 0.5 else Vector3(0.6, 2.8, 1.6), mat(Color(0.05, 0.06, 0.1), tint, 1.0), self, false)
	stops.append({"name": nm, "kind": kind, "entry": _side_point(c, side, along, 2.2) + Vector3(0, CURB, 0),
		"spots": spots, "district": dn, "station": station, "world": base})

func _furniture() -> void:
	for b in blocks:
		var c: Vector3 = b["c"]
		var dn: String = b["district"]
		if b["i"] == 1 and b["j"] == 0:
			# Empty plaza: a few benches around the pad, very clean
			for k in 4:
				_plaza_bench(c, k, dn)
			continue
		var n_bench = {"Neon Market": 3, "Tower Row": 1, "Home Stacks": 2, "Old Rail Yard": 2, "Low Docks": 2}[dn]
		for k in n_bench:
			_bench(c, (k * 2 + b["i"] + b["j"]) % 4, [-4.0, 4.0, 0.0][k % 3], dn)
		var n_talk = {"Neon Market": 4, "Tower Row": 1, "Home Stacks": 2, "Old Rail Yard": 2, "Low Docks": 2}[dn]
		for k in n_talk:
			_talk_spot(c, (k + b["i"]) % 4, [-6.5, 6.5][k % 2], dn)
		_talk_spot(c, 1, 14.0, dn)
	# Noodle stalls (Neon Market): hero spot "Noodle Corner" + 2 more
	var nm: Dictionary = block_at(1, 1)
	_stall(nm["c"], 2, 5.0, "Neon Market")
	_stall(nm["c"], 0, -5.0, "Neon Market")
	_stall(nm["c"], 3, 3.0, "Neon Market")
	_stall(block_at(0, 1)["c"], 3, -3.0, "Old Rail Yard")
	# bus stops
	_stop(block_at(1, 1)["c"], 3, -6.5, "Neon Market", "bus", "Market Bus")
	_stop(block_at(2, 1)["c"], 1, 5.0, "Home Stacks", "bus", "Stacks Bus")
	_stop(block_at(0, 2)["c"], 0, 5.0, "Low Docks", "bus", "Docks Bus")
	_stop(block_at(1, 0)["c"], 3, 12.0, "Tower Row", "bus", "Row Bus")
	# maglev stations (entrances; see air.gd for the ring)
	_stop(block_at(1, 0)["c"], 1, 0.0, "Tower Row", "maglev", "Tower Row Station", 0)
	_stop(block_at(0, 1)["c"], 3, 0.0, "Old Rail Yard", "maglev", "Rail Yard Station", 1)
	_stop(block_at(2, 1)["c"], 2, 0.0, "Home Stacks", "maglev", "Stacks Station", 2)
	_stop(block_at(1, 1)["c"], 1, -12.0, "Neon Market", "maglev", "Market Station", 3)
	_stop(block_at(1, 2)["c"], 0, 12.0, "Low Docks", "maglev", "Docks Station", 4)
	# work spots (people standing at their post)
	for b in blocks:
		var c: Vector3 = b["c"]
		for k in 2:
			var side: int = (k * 2 + b["i"]) % 4
			work_spots.append({"pos": _side_point(c, side, [-14.0, 14.0][k], 1.6) + Vector3(0, CURB, 0), "district": b["district"], "face": side_out(side)})

func _plaza_bench(c: Vector3, k: int, dn: String) -> void:
	var ang := k * PI * 0.5 + PI * 0.25
	var p := c + Vector3(cos(ang), 0, sin(ang)) * 11.0 + Vector3(0, CURB, 0)
	var face := (c - p).normalized()
	face.y = 0
	var m := mat(Color(0.16, 0.18, 0.24), Color(0.2, 0.9, 1.0), 0.5)
	box(p + Vector3(0, 0.2, 0), Vector3(1.8, 0.4, 0.5), m, self, false).rotation.y = atan2(face.x, face.z)
	var tdir := Vector3(face.z, 0, -face.x)
	var s1 := _add_seat(p + tdir * 0.45 - face * 0.0, face, "bench", dn)
	var s2 := _add_seat(p - tdir * 0.45, face, "bench", dn)
	seats[s1]["nb"] = s2
	seats[s2]["nb"] = s1

# ---------------------------------------------------------------- navmesh
func _quad(arr: PackedVector3Array, x0: float, z0: float, x1: float, z1: float, y: float) -> void:
	var a := Vector3(x0, y, z0)
	var b := Vector3(x1, y, z0)
	var c := Vector3(x1, y, z1)
	var d := Vector3(x0, y, z1)
	arr.append_array([a, b, c, a, c, d])

func _build_nav() -> void:
	var map := get_world_3d().navigation_map
	NavigationServer3D.map_set_cell_size(map, 0.15)
	NavigationServer3D.map_set_cell_height(map, 0.1)
	var faces := PackedVector3Array()
	for b in blocks:
		var c: Vector3 = b["c"]
		var o := HALF
		var i := HALF - SW
		_quad(faces, c.x - o, c.z - o, c.x + o, c.z - i, CURB)
		_quad(faces, c.x - o, c.z + i, c.x + o, c.z + o, CURB)
		_quad(faces, c.x - o, c.z - i, c.x - i, c.z + i, CURB)
		_quad(faces, c.x + i, c.z - i, c.x + o, c.z + i, CURB)
	for cw in crosswalks:
		var r: Rect2 = cw["rect"]
		if cw["axis"] == "x":
			_quad(faces, r.position.x, r.position.y - 0.5, r.end.x, r.end.y + 0.5, CURB)
		else:
			_quad(faces, r.position.x - 0.5, r.position.y, r.end.x + 0.5, r.end.y, CURB)
	var nm := NavigationMesh.new()
	nm.cell_size = 0.15
	nm.cell_height = 0.1
	nm.agent_radius = 0.3
	nm.agent_height = 1.8
	nm.agent_max_climb = 0.25
	nm.agent_max_slope = 45.0
	var src := NavigationMeshSourceGeometryData3D.new()
	src.add_faces(faces, Transform3D.IDENTITY)
	NavigationServer3D.bake_from_source_geometry_data(nm, src)
	nav_region = NavigationRegion3D.new()
	nav_region.navigation_mesh = nm
	add_child(nav_region)
	nav_map = nav_region.get_navigation_map()

func nav_point(p: Vector3) -> Vector3:
	return NavigationServer3D.map_get_closest_point(nav_map, p)

## random walkable point inside a block's sidewalk ring (for placing NPCs at start)
func random_ring_point(b: Dictionary, rng: RandomNumberGenerator) -> Vector3:
	var side := rng.randi() % 4
	return _side_point(b["c"], side, rng.randf_range(-15.0, 15.0), rng.randf_range(0.8, 2.0)) + Vector3(0, CURB, 0)

# ---------------------------------------------------------------- helpers for others
func on_road(p: Vector3) -> bool:
	for k in R:
		if absf(p.z - k) < RW * 0.5 + 0.4 or absf(p.x - k) < RW * 0.5 + 0.4:
			return true
	return false

func in_building(p: Vector3, margin := 0.0) -> bool:
	for b in blocks:
		var c: Vector3 = b["c"]
		if absf(p.x - c.x) < HALF - SW + margin and absf(p.z - c.z) < HALF - SW + margin:
			return true
	return false

func roof_at(p: Vector3) -> float:
	for b in buildings:
		var r: Rect2 = b["rect"]
		if r.has_point(Vector2(p.x, p.z)):
			return b["h"]
	return 0.0
