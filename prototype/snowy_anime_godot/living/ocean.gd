extends Node3D
## The winter sea round the city: one flat sheet to the horizon, a map of how far the shore is, icebergs and light buoys.
const CW := preload("res://city/city_world.gd")
const V := preload("res://living/vehicles.gd")
const M := preload("res://living/mats.gd")
const Y := -1.76                   # just over the old frozen slab and rivers, which are no longer drawn
const MARGIN := 100.0
const STEP := 2.0
var mat: ShaderMaterial
var floats: Array = []             # [node, resting height, phase]

func setup(paint, toon: Material) -> void:
	mat = ShaderMaterial.new()
	mat.shader = preload("res://living/ocean.gdshader")
	paint.add(mat)
	var t0 := Time.get_ticks_msec()
	var box := Rect2(CW.X0 - MARGIN, CW.Z0 - MARGIN, CW.X1 - CW.X0 + MARGIN * 2, CW.Z1 - CW.Z0 + MARGIN * 2)
	var w := int(box.size.x / STEP)
	var h := int(box.size.y / STEP)
	var rows := []
	rows.resize(h)
	var job := WorkerThreadPool.add_group_task(func(r: int): rows[r] = _row(r, w, box.position), h)
	WorkerThreadPool.wait_for_group_task_completion(job)
	var all := PackedFloat32Array()
	for r in rows:
		all.append_array(r)
	var img := Image.create_from_data(w, h, false, Image.FORMAT_RF, all.to_byte_array())
	img.convert(Image.FORMAT_RH)
	mat.set_shader_parameter("shore", ImageTexture.create_from_image(img))
	mat.set_shader_parameter("shore_box", Vector4(box.position.x, box.position.y, box.size.x, box.size.y))
	var pm := PlaneMesh.new()
	pm.size = Vector2(6000, 6000)
	pm.subdivide_width = 24
	pm.subdivide_depth = 24
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.material_override = mat
	mi.position = Vector3(0, Y, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_things(toon)
	print(JSON.stringify({"stage": "ocean", "shore_map": [w, h], "floating": floats.size(), "ms": Time.get_ticks_msec() - t0}))

static func _row(r: int, w: int, at: Vector2) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(w)
	for c in w:
		var p := at + Vector2(c + 0.5, r + 0.5) * STEP
		var best := 1e9
		for k in CW.polys:
			var pts: PackedVector2Array = CW.polys[k]
			var d: float = CW._edge_dist(p, pts)
			best = minf(best, -d if Geometry2D.is_point_in_polygon(p, pts) else d)
		out[c] = clampf(best, 0.0, 128.0) / 128.0
	return out

static func shore_m(p: Vector2) -> float:
	var best := 1e9
	for k in CW.polys:
		if Geometry2D.is_point_in_polygon(p, CW.polys[k]):
			return 0.0
		best = minf(best, CW._edge_dist(p, CW.polys[k]))
	return best

func _things(toon: Material) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var mid := Vector2((CW.X0 + CW.X1) * 0.5, (CW.Z0 + CW.Z1) * 0.5)
	for i in 26:
		var ang := i * 2.39996 + 0.4        # golden angle: spread all round, never in rows
		var berg := i % 13 < 8
		var far := rng.randf_range(300.0, 620.0) if berg else rng.randf_range(225.0, 330.0)
		var p := mid + Vector2(cos(ang), sin(ang)) * far
		if shore_m(p) < (55.0 if berg else 22.0):
			continue
		var m := V.MB.new()
		if berg:
			var s := rng.randf_range(9.0, 24.0)
			m.code = M.code(M.SNOW, 0.55)
			var side := Color(0.62, 0.76, 0.98, 0.10)
			for k in 3:                       # a few leaning slabs make one berg
				var q: float = s * [1.0, 0.72, 0.5][k]
				var o: float = s * [0.0, 0.62, -0.70][k]
				var top: float = q * rng.randf_range(0.55, 1.05)
				m.loft([[o - q * 0.62, q * 0.30, -2.0, top * 0.35, q * 0.10], [o - q * 0.15, q * 0.52, -2.0, top, q * 0.16], [o + q * 0.30, q * 0.46, -2.0, top * 0.72, q * 0.14], [o + q * 0.66, q * 0.22, -2.0, top * 0.20, q * 0.06]], side.lerp(Color(0.85, 0.93, 1.0, 0.14), k * 0.3))
		else:
			m.code = M.code(M.HULL, 0.7)
			m.loft([[-1.1, 0.7, -0.6, 0.5, 0.3], [0.0, 1.2, -0.6, 0.6, 0.4], [1.1, 0.7, -0.6, 0.5, 0.3]], Color(0.75, 0.30, 0.12, 0.0))
			m.box(Vector3(0, 2.0, 0), Vector3(0.34, 3.0, 0.34), Color(0.16, 0.18, 0.28, 0.0))
			m.box(Vector3(0, 3.8, 0), Vector3(0.95, 0.8, 0.95), [Color(1.0, 0.25, 0.55, 0.9), Color(0.15, 0.85, 1.0, 0.9), Color(1.0, 0.62, 0.2, 0.9)][i % 3])
		var mi := MeshInstance3D.new()
		mi.mesh = m.mesh()
		mi.material_override = toon
		mi.position = Vector3(p.x, Y, p.y)
		mi.rotation.y = rng.randf() * TAU
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		floats.append([mi, 0.35 if berg else 0.22, rng.randf() * TAU, 0.012 if berg else 0.09])

func _process(_dt: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	for f in floats:
		var n: MeshInstance3D = f[0]
		n.position.y = Y + sin(t * 0.8 + f[2]) * f[1]
		n.rotation.x = sin(t * 0.7 + f[2]) * f[3]
		n.rotation.z = cos(t * 0.6 + f[2] * 2.0) * f[3]
