extends RefCounted
## Dresses the CC0 mannequin: colours by body part, puffs up the coat, and adds skinned coat skirts, hoods, hats,
## hair, scarves, bags and the hero's machine arm. One mesh, one material, so a crowd stays cheap.
const Character := preload("res://living/sim/scripts/character.gd")
const M := preload("res://living/mats.gd")
static var _base := {}
static var _made := {}

const SKIN := [Color(0.90, 0.70, 0.58), Color(0.72, 0.50, 0.38), Color(0.50, 0.33, 0.25), Color(0.95, 0.78, 0.66)]
const HAIR := [Color(0.10, 0.09, 0.14), Color(0.30, 0.16, 0.12), Color(0.55, 0.30, 0.16), Color(0.45, 0.45, 0.52)]
## coat, coat dark, trousers, accent, hat kind, coat length, bag   (after art/04_characters_and_drones/lower_city_npcs_sheet)
const LOOKS := [
	[Color(0.18, 0.40, 0.56), Color(0.20, 0.18, 0.26), Color(0.55, 0.36, 0.24), "hood", 0.42, "satchel"],
	[Color(0.78, 0.36, 0.62), Color(0.32, 0.20, 0.26), Color(0.62, 0.40, 0.20), "bobble", 0.46, "box"],
	[Color(0.80, 0.44, 0.18), Color(0.20, 0.30, 0.44), Color(0.55, 0.22, 0.34), "goggles", 0.70, ""],
	[Color(0.16, 0.46, 0.60), Color(0.22, 0.25, 0.34), Color(0.74, 0.76, 0.80), "beanie", 0.74, ""],
	[Color(0.42, 0.44, 0.46), Color(0.34, 0.33, 0.33), Color(0.60, 0.22, 0.16), "hair", 0.80, "pack"],
	[Color(0.44, 0.20, 0.24), Color(0.17, 0.17, 0.24), Color(0.82, 0.62, 0.28), "hood", 0.55, "pack"],
	[Color(0.30, 0.42, 0.34), Color(0.26, 0.22, 0.22), Color(0.78, 0.48, 0.24), "beanie", 0.60, "satchel"],
	[Color(0.62, 0.60, 0.68), Color(0.20, 0.22, 0.32), Color(0.24, 0.52, 0.62), "bobble", 0.50, ""],
	[Color(0.28, 0.24, 0.42), Color(0.16, 0.16, 0.22), Color(0.80, 0.32, 0.50), "hair", 0.40, "satchel"],
]

static func _body(female: bool) -> Dictionary:
	if _base.has(female):
		return _base[female]
	var m: Node = (Character.GLB_F if female else Character.GLB_M).instantiate()
	var sk: Skeleton3D = m.find_child("Skeleton3D", true, false)
	var mi: MeshInstance3D = sk.get_child(0)
	var names := []
	var idx := {}
	for i in mi.skin.get_bind_count():
		var nm: String = mi.skin.get_bind_name(i)
		if nm == "":
			nm = sk.get_bone_name(mi.skin.get_bind_bone(i))
		names.append(nm)
		idx[nm] = i
	var out := {"v": PackedVector3Array(), "n": PackedVector3Array(), "b": PackedInt32Array(), "w": PackedFloat32Array(), "i": PackedInt32Array(),
		"names": names, "idx": idx}
	for s in mi.mesh.get_surface_count():
		var a: Array = mi.mesh.surface_get_arrays(s)
		var off: int = out["v"].size()
		out["v"].append_array(a[Mesh.ARRAY_VERTEX])
		out["n"].append_array(a[Mesh.ARRAY_NORMAL])
		out["b"].append_array(PackedInt32Array(Array(a[Mesh.ARRAY_BONES])))
		out["w"].append_array(PackedFloat32Array(Array(a[Mesh.ARRAY_WEIGHTS])))
		for q in a[Mesh.ARRAY_INDEX]:
			out["i"].append(q + off)
	m.free()
	_base[female] = out
	return out

class Sk:
	var v: PackedVector3Array
	var n: PackedVector3Array
	var c := PackedColorArray()
	var b: PackedInt32Array
	var w: PackedFloat32Array
	var i: PackedInt32Array
	var idx: Dictionary
	var u := PackedFloat32Array()
	var code := -1.0            # material for the next shapes (mats.gd)
	func pt(p: Vector3, nn: Vector3, col: Color, ws: Array) -> int:
		v.append(p)
		n.append(nn.normalized())
		c.append(col)
		u.append_array(PackedFloat32Array([p.x, p.y, p.z, code]))
		for k in 4:
			b.append(idx[ws[k][0]] if k < ws.size() else 0)
			w.append(ws[k][1] if k < ws.size() else 0.0)
		return v.size() - 1
	## rings: [y, rx, rz, cz]; weights from the callable(p) -> [[bone, w]..]
	func lathe(rings: Array, col: Color, wf: Callable, seg := 14, cap := true, cx := 0.0, trim = null, a0 := 0.0, a1 := TAU) -> void:
		var prev := []
		for r_i in rings.size():
			var r: Array = rings[r_i]
			var row := []
			for k in seg + 1:
				var a := lerpf(a0, a1, float(k) / seg)
				var p := Vector3(cx + sin(a) * r[1], r[0], r[3] + cos(a) * r[2])
				var cc: Color = trim if (trim != null and r_i == rings.size() - 1) else col
				row.append(pt(p, Vector3(sin(a) / maxf(r[1], 0.02), 0.25 / maxf(r[1], 0.02) * (0.6 if r[1] > 0.05 else 4.0), cos(a) / maxf(r[2], 0.02)), cc, wf.call(p)))
			if r_i > 0:
				for k in seg:
					i.append_array(PackedInt32Array([prev[k], row[k + 1], prev[k + 1], prev[k], row[k], row[k + 1]]))
			prev = row
		if cap:
			var r2: Array = rings[-1]
			var t := pt(Vector3(cx, r2[0], r2[3]), Vector3.UP, col, wf.call(Vector3(cx, r2[0], r2[3])))
			for k in seg:
				i.append_array(PackedInt32Array([prev[k], t, prev[k + 1]]))
	func box(p: Vector3, s: Vector3, col: Color, bone: String, rot := Basis.IDENTITY) -> void:
		for ax in 3:
			for sg in [-1.0, 1.0]:
				var nn := Vector3.ZERO
				nn[ax] = sg
				var u := Vector3.ZERO
				u[(ax + 1) % 3] = 1.0
				var t := Vector3.ZERO
				t[(ax + 2) % 3] = 1.0
				var q := []
				for uv in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
					# corner normals lean outward so the ink line has no gaps
					var loc: Vector3 = nn + u * uv[0] + t * uv[1]
					q.append(pt(p + rot * (loc * s * 0.5), rot * (nn * 1.6 + loc * 0.5), col, [[bone, 1.0]]))
				i.append_array(PackedInt32Array([q[0], q[1], q[2], q[0], q[2], q[3]]))
	func spike(root: Vector3, tip: Vector3, wide: float, col: Color, tipcol: Color, bone: String) -> void:
		var d := (tip - root).normalized()
		var s := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
		var u := s.cross(d)
		var ring := []
		for k in 4:
			var a := TAU * k / 4.0
			var o := s * cos(a) * wide + u * sin(a) * wide * 0.55
			ring.append(pt(root + o, o, col, [[bone, 1.0]]))
		var t := pt(tip, d, tipcol, [[bone, 1.0]])
		for k in 4:
			i.append_array(PackedInt32Array([ring[k], t, ring[(k + 1) % 4]]))
	func mesh() -> ArrayMesh:
		for k in range(0, i.size(), 3):       # every triangle faces the way its normals point (the ink line needs it)
			var pa := v[i[k]]
			if (v[i[k + 1]] - pa).cross(v[i[k + 2]] - pa).dot(n[i[k]] + n[i[k + 1]] + n[i[k + 2]]) > 0.0:
				var q := i[k + 1]
				i[k + 1] = i[k + 2]
				i[k + 2] = q
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_CUSTOM0] = u
		a[Mesh.ARRAY_BONES] = b
		a[Mesh.ARRAY_WEIGHTS] = w
		a[Mesh.ARRAY_INDEX] = i
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		return m

static func _solid(c: Color, glow := 0.0) -> Color:
	return Color(c.r, c.g, c.b, glow)

static func person(female: bool, look: int, skin: int, hair: int) -> ArrayMesh:
	var key := "%s_%d_%d_%d" % [female, look, skin, hair]
	if _made.has(key):
		return _made[key]
	var L: Array = LOOKS[look]
	_made[key] = _build(female, {"coat": L[0], "pants": L[1], "acc": L[2], "hat": L[3], "hem": L[4], "bag": L[5],
		"skin": SKIN[skin], "hair": HAIR[hair], "boot": Color(0.24, 0.16, 0.14), "glove": Color(0.18, 0.13, 0.13), "puff": 1.0, "hero": false,
		"cloth": [M.QUILT, M.QUILT, M.QUILT, M.QUILT, M.CANVAS, M.CANVAS, M.WOOL, M.QUILT, M.CANVAS][look]})
	return _made[key]

static func hero() -> ArrayMesh:
	if not _made.has("hero"):
		_made["hero"] = _build(false, {"coat": Color(0.20, 0.25, 0.36), "pants": Color(0.15, 0.16, 0.25), "acc": Color(0.52, 0.22, 0.62), "hat": "fringe",
			"hem": 0.66, "bag": "", "skin": Color(0.93, 0.76, 0.64), "hair": Color(0.10, 0.10, 0.17), "boot": Color(0.30, 0.21, 0.17),
			"glove": Color(0.93, 0.76, 0.64), "puff": 0.55, "hero": true, "cloth": M.CANVAS})
	return _made["hero"]

static func _build(female: bool, o: Dictionary) -> ArrayMesh:
	var B := _body(female)
	var s := Sk.new()
	s.v = B["v"].duplicate()
	s.n = B["n"].duplicate()
	s.b = B["b"].duplicate()
	s.w = B["w"].duplicate()
	s.i = B["i"].duplicate()
	s.idx = B["idx"]
	var names: Array = B["names"]
	if o["hero"]:       # one normal per point, so the body stays closed and round when it is puffed up
		var sum := {}
		for k in s.v.size():
			var key := Vector3i((s.v[k] * 4000.0).round())
			sum[key] = sum.get(key, Vector3.ZERO) + s.n[k]
		for k in s.v.size():
			s.n[k] = (sum[Vector3i((s.v[k] * 4000.0).round())] as Vector3).normalized()
	var puff: float = o["puff"]
	var cloth: int = o["cloth"]
	var coat := _solid(o["coat"])
	var coatd := _solid((o["coat"] as Color).darkened(0.28))
	var cream := Color(0.90, 0.84, 0.72, 0.0)
	var orange := Color(0.85, 0.46, 0.16, 0.0)
	for k in s.v.size():
		var top := 0
		for q in 4:
			if s.w[k * 4 + q] > s.w[k * 4 + top]:
				top = q
		var bn: String = names[s.b[k * 4 + top]]
		var p: Vector3 = s.v[k]
		var nn: Vector3 = s.n[k]
		var col: Color
		var grow := 0.0
		if bn == "Head":
			col = _solid(o["skin"])
		elif bn == "neck_01":
			col = _solid(o["acc"])
		elif bn.begins_with("thigh"):
			col = _solid(o["pants"])
			grow = 0.012 if not o["hero"] else -0.030
		elif bn.begins_with("calf"):
			col = _solid(o["boot"]) if p.y < 0.36 else _solid(o["pants"])
			grow = 0.022 if p.y < 0.36 else 0.012
		elif bn.begins_with("foot") or bn.begins_with("ball"):
			col = _solid(o["boot"])
			grow = 0.016

		elif bn.begins_with("upperarm") or bn.begins_with("lowerarm") or bn.begins_with("clavicle"):
			col = coat
			grow = 0.026 * puff
			if absf(p.x) > (0.62 if not female else 0.55):
				col = coatd
			if o["hero"] and bn.ends_with("_r") and absf(p.x) > 0.17:
				# the machine arm: rust shoulder, cream shells, orange bands, dark joints
				var ax := absf(p.x)
				grow = 0.036
				if ax < 0.27:
					col = Color(0.58, 0.34, 0.20, 0.0)
					grow = 0.050
				elif ax < 0.31 or (ax > 0.45 and ax < 0.50):
					col = Color(0.16, 0.17, 0.22, 0.0)
					grow = 0.012
				elif (ax > 0.60 and ax < 0.635) or (ax > 0.385 and ax < 0.41):
					col = Color(1.0, 0.56, 0.16, 0.85)
				else:
					col = cream if ax > 0.5 else orange
					grow = 0.046 if ax > 0.5 else 0.034
		elif bn.begins_with("spine") or bn == "pelvis":
			col = coat if absf(p.x) > 0.018 or p.z < 0.0 else coatd
			grow = 0.036 * puff if not o["hero"] else -0.022
			if o["hero"] and absf(p.y - 1.02) < 0.022:
				col = Color(0.55, 0.40, 0.24, 0.0)
		else:       # hands
			col = _solid(o["glove"])
			if o["hero"] and bn.ends_with("_r"):
				col = orange
				grow = 0.014
		var cd := M.NONE
		if bn == "neck_01":
			cd = M.code(M.WOOL, 0.95)
		elif bn.begins_with("thigh") or bn.begins_with("calf"):
			cd = M.code(M.LEATHER, 0.9) if bn.begins_with("calf") and p.y < 0.36 else M.code(M.CANVAS, 0.95)
		elif bn.begins_with("foot") or bn.begins_with("ball"):
			cd = M.code(M.LEATHER, 0.9)
		elif bn.begins_with("upperarm") or bn.begins_with("lowerarm") or bn.begins_with("clavicle"):
			cd = M.code(M.HULL, 0.95, true) if o["hero"] and bn.ends_with("_r") else M.code(cloth, 0.95, true)
		elif bn.begins_with("spine") or bn == "pelvis":
			cd = M.code(cloth, 0.95)
		elif bn != "Head" and not o["hero"]:
			cd = M.code(M.LEATHER, 0.8)
		elif bn != "Head" and bn.ends_with("_r"):
			cd = M.code(M.MACHINE, 0.9, true)
		s.u.append_array(PackedFloat32Array([p.x, p.y, p.z, cd]))
		s.v[k] = p + nn * grow
		s.c.append(col)
	var hd := func(_p: Vector3) -> Array: return [["Head", 1.0]]
	var chest := func(_p: Vector3) -> Array: return [["spine_03", 0.6], ["neck_01", 0.4]]
	var hem_y: float = o["hem"]
	var skirt := func(p: Vector3) -> Array:
		var t := clampf((1.0 - p.y) / 0.5, 0.0, 1.0) * (0.72 if not o["hero"] else 0.90)
		var side := clampf(p.x / 0.24 + 0.5, 0.0, 1.0)
		return [["pelvis", 1.0 - t], ["thigh_l", t * side], ["thigh_r", t * (1.0 - side)]]
	s.code = M.code(cloth, 0.95)
	var rx := 0.165 + 0.022 * puff
	if not o["hero"]:
		s.lathe([[1.08, rx, 0.125 + 0.02 * puff, -0.015], [0.94, rx + 0.022, 0.145 + 0.02 * puff, -0.02], [lerpf(0.94, hem_y, 0.55), rx + 0.045, 0.17 + 0.02 * puff, -0.02],
			[hem_y + 0.05, rx + 0.062, 0.19 + 0.02 * puff, -0.02], [hem_y, rx + 0.066, 0.195 + 0.02 * puff, -0.02]], coat, skirt, 16, false, 0.0, coatd)
	else:
		var body := func(p: Vector3) -> Array:
			if p.y < 1.0:
				return skirt.call(p)
			var hi := clampf((p.y - 1.20) / 0.14, 0.0, 1.0)
			var lo := clampf((1.12 - p.y) / 0.12, 0.0, 1.0)
			return [["spine_03", hi], ["spine_02", (1.0 - hi) * (1.0 - lo)], ["spine_01", (1.0 - hi) * lo * 0.5], ["pelvis", (1.0 - hi) * lo * 0.5]]
		s.lathe([[1.475, 0.095, 0.085, -0.035], [1.455, 0.150, 0.110, -0.035], [1.405, 0.196, 0.140, -0.030], [1.33, 0.204, 0.158, -0.022], [1.22, 0.196, 0.160, -0.015],
			[1.10, 0.180, 0.150, -0.015], [1.02, 0.174, 0.145, -0.015], [0.93, 0.192, 0.158, -0.018], [0.80, 0.222, 0.196, -0.015], [hem_y + 0.05, 0.246, 0.226, -0.015], [hem_y, 0.250, 0.230, -0.015],
			[hem_y + 0.01, 0.232, 0.212, -0.015]], coat, body, 28, false)
		s.code = M.code(M.LEATHER, 0.95)
		s.lathe([[1.045, 0.181, 0.151, -0.015], [1.035, 0.187, 0.157, -0.015], [1.000, 0.188, 0.158, -0.015], [0.990, 0.182, 0.152, -0.015]], Color(0.40, 0.26, 0.16, 0.0), body, 28, false)
	if o["hero"]:       # straight trousers over the mannequin's calves, tucked into boots
		for sd in [["_l", 1.0], ["_r", -1.0]]:
			var leg := func(p: Vector3) -> Array:
				var t := clampf((p.y - 0.46) / 0.12, 0.0, 1.0)
				var f := clampf((0.12 - p.y) / 0.08, 0.0, 0.5)
				return [["thigh" + sd[0], t], ["calf" + sd[0], (1.0 - t) * (1.0 - f)], ["foot" + sd[0], (1.0 - t) * f]]
			s.code = M.code(M.CANVAS, 0.95)
			s.lathe([[0.86, 0.060, 0.064, 0.0], [0.74, 0.070, 0.074, 0.004], [0.64, 0.080, 0.084, 0.008], [0.52, 0.080, 0.084, 0.004], [0.42, 0.083, 0.088, -0.020], [0.33, 0.086, 0.090, -0.035]], _solid(o["pants"]), leg, 18, false, sd[1] * 0.095)
			s.code = M.code(M.LEATHER, 0.95)
			s.lathe([[0.355, 0.080, 0.084, -0.034], [0.350, 0.093, 0.097, -0.035], [0.315, 0.092, 0.096, -0.037], [0.305, 0.084, 0.090, -0.038], [0.20, 0.076, 0.084, -0.046], [0.10, 0.070, 0.082, -0.040]], _solid(o["boot"]), leg, 18, false, sd[1] * 0.095)
	s.code = M.code(M.WOOL, 0.95)
	s.lathe([[1.42, 0.10, 0.10, -0.01], [1.455, 0.128, 0.122, 0.0], [1.50, 0.122, 0.116, 0.005], [1.535, 0.09, 0.09, 0.0]], _solid(o["acc"]), chest, 12, false)
	var hy := 1.665
	var hr: Color = _solid(o["hair"])
	s.code = M.code(cloth, 0.95) if o["hat"] == "hood" else M.code(M.HAIR, 0.9)
	match o["hat"]:
		"hood":
			s.lathe([[1.50, 0.13, 0.12, -0.03], [1.58, 0.142, 0.142, -0.03], [1.70, 0.138, 0.148, -0.03], [1.80, 0.105, 0.115, -0.03], [1.855, 0.04, 0.045, -0.04]], coat, hd, 14, true, 0.0, null, 0.62, TAU - 0.62)
			s.box(Vector3(0, 1.775, 0.075), Vector3(0.17, 0.035, 0.05), hr, "Head")
		"beanie", "bobble", "goggles":
			s.code = M.code(M.WOOL, 0.95)
			var hc := _solid(o["acc"])
			s.lathe([[1.70, 0.112, 0.126, 0.0], [1.735, 0.116, 0.130, 0.0]], _solid((o["acc"] as Color).darkened(0.3)), hd, 14, false)
			s.lathe([[1.735, 0.108, 0.122, 0.0], [1.80, 0.098, 0.110, -0.005], [1.85, 0.055, 0.062, -0.012]], hc, hd)
			s.code = M.code(M.HAIR, 0.9)
			s.lathe([[1.58, 0.100, 0.09, -0.035], [1.71, 0.104, 0.10, -0.03]], hr, hd, 12, false, 0.0, null, 1.6, TAU - 1.6)
			s.code = M.NONE
			if o["hat"] == "bobble":
				s.lathe([[1.84, 0.02, 0.02, -0.012], [1.87, 0.042, 0.042, -0.012], [1.90, 0.04, 0.04, -0.012], [1.925, 0.015, 0.015, -0.012]], cream, hd, 8)
			elif o["hat"] == "goggles":
				for sx in [-0.045, 0.045]:
					s.box(Vector3(sx, 1.745, 0.128), Vector3(0.066, 0.05, 0.035), Color(0.30, 0.85, 0.95, 0.6), "Head")
		"hair":
			s.lathe([[1.60, 0.098, 0.085, -0.04], [1.70, 0.112, 0.105, -0.03]], hr, hd, 12, false, 0.0, null, 1.5, TAU - 1.5)
			s.lathe([[1.70, 0.112, 0.120, -0.005], [1.79, 0.105, 0.115, -0.005], [1.845, 0.06, 0.07, -0.01]], hr, hd)
			for k in 5:
				var a := -0.9 + k * 0.45
				s.spike(Vector3(sin(a) * 0.09, 1.79, cos(a) * 0.09), Vector3(sin(a) * 0.125, 1.70, cos(a) * 0.13), 0.035, hr, hr.lightened(0.1), "Head")
		"fringe":     # the hero: black layered hair, long teal-tipped fringe over one eye, headset
			var teal := Color(0.12, 0.95, 0.82, 0.75)
			s.lathe([[1.60, 0.098, 0.085, -0.045], [1.70, 0.114, 0.106, -0.03]], hr, hd, 18, false, 0.0, null, 1.45, TAU - 1.45)
			s.lathe([[1.70, 0.114, 0.124, -0.008], [1.76, 0.117, 0.128, -0.010], [1.81, 0.104, 0.115, -0.014], [1.845, 0.075, 0.084, -0.018], [1.865, 0.036, 0.042, -0.020]], hr, hd, 18)
			var tuft := func(a: float, y0: float, r0: float, y1: float, r1: float, turn: float, wide: float, tip: Color) -> void:
				s.spike(Vector3(sin(a) * r0, y0, cos(a) * r0 - 0.012), Vector3(sin(a + turn) * r1, y1, cos(a + turn) * r1 - 0.012), wide, hr, tip, "Head")
			for k in 7:      # fringe, swept to one side, open over the right eye
				var a2 := -1.05 + k * 0.34
				tuft.call(a2, 1.815, 0.094, [1.665, 1.700, 1.728, 1.735, 1.722, 1.700, 1.655][k], [0.140, 0.144, 0.146, 0.148, 0.148, 0.148, 0.146][k], [-0.16, -0.20, -0.22, 0.34, 0.34, 0.30, 0.22][k], 0.034, teal if k in [2, 4, 5] else hr)
			for k in 11:     # sides and back, long layer
				var a3 := 1.35 + k * 0.358
				tuft.call(a3, 1.76, 0.100, 1.575 + 0.022 * (k % 3), 0.140 + 0.010 * (k % 2), 0.10 if k % 2 == 0 else -0.10, 0.042, teal if k == 1 else hr)
			for k in 11:     # short upper layer that breaks the outline
				var a4 := 1.1 + k * 0.41
				tuft.call(a4, 1.835, 0.070, 1.735 + 0.018 * (k % 2), 0.158, 0.22 if k % 3 else -0.2, 0.034, hr)
			for k in 5:      # crown
				var a5 := k * 1.257 + 0.4
				tuft.call(a5, 1.845, 0.020, 1.838, 0.110, 0.5, 0.024, hr)
			s.code = M.code(M.MACHINE, 0.8)
			for sx in [-1.0, 1.0]:
				s.box(Vector3(sx * 0.128, hy, -0.005), Vector3(0.035, 0.085, 0.075), Color(0.24, 0.26, 0.34, 0.0), "Head")
				s.box(Vector3(sx * 0.148, hy, -0.005), Vector3(0.012, 0.045, 0.04), Color(1.0, 0.30, 0.62, 1.0), "Head")
			s.code = M.code(M.WOOL, 0.95)
			# scarf tails and coat light lines
			s.box(Vector3(-0.05, 1.28, -0.190), Vector3(0.07, 0.34, 0.022), _solid(o["acc"]), "spine_03", Basis(Vector3.RIGHT, 0.18))
			s.box(Vector3(0.05, 1.31, -0.188), Vector3(0.06, 0.27, 0.022), _solid((o["acc"] as Color).darkened(0.2)), "spine_03", Basis(Vector3.RIGHT, 0.12))
			for sx in [-1.0, 1.0]:
				s.box(Vector3(sx * 0.10, 1.22, 0.124), Vector3(0.014, 0.24, 0.012), Color(0.10, 0.95, 0.88, 0.9), "spine_02")
	s.code = M.NONE
	if o["hat"] != "hood" and not o["hero"]:
		s.box(Vector3(0, 1.645, 0.118), Vector3(0.022, 0.035, 0.03), _solid((o["skin"] as Color).darkened(0.08)), "Head")
	for sx in ([] if o["hero"] else [-0.04, 0.04]):
		s.box(Vector3(sx, 1.675, 0.108), Vector3(0.024, 0.030, 0.012), Color(0.05, 0.05, 0.10, 0.0), "Head")
	s.code = M.code(M.LEATHER, 0.95)
	match o["bag"]:
		"satchel":
			s.box(Vector3(0.235, 0.90, 0.02), Vector3(0.09, 0.22, 0.28), Color(0.36, 0.22, 0.14, 0.0), "pelvis")
			s.box(Vector3(0.0, 1.20, 0.155), Vector3(0.045, 0.52, 0.015), Color(0.30, 0.18, 0.12, 0.0), "spine_02", Basis(Vector3.BACK, -0.62))
		"pack":
			s.box(Vector3(0, 1.24, -0.225), Vector3(0.30, 0.40, 0.17), Color(0.34, 0.24, 0.18, 0.0), "spine_03")
			s.box(Vector3(0, 1.47, -0.225), Vector3(0.34, 0.09, 0.11), _solid(o["acc"]), "spine_03")
		"box":
			s.box(Vector3(0.24, 0.86, 0.06), Vector3(0.10, 0.20, 0.30), Color(0.44, 0.34, 0.32, 0.0), "pelvis")
	return s.mesh()
