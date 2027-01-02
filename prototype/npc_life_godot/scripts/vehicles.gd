extends RefCounted
## Procedural vehicle visuals (greybox). Replace with real models later; only the root Node3D matters.

static func _m(c: Color, e := 0.0, ec := Color.BLACK) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.45
	m.metallic = 0.3
	if e > 0.0:
		m.emission_enabled = true
		m.emission = ec
		m.emission_energy_multiplier = e
	return m

static func _b(parent: Node3D, pos: Vector3, size: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

## ground car, forward = +Z, origin at ground, length 4.4
static func make_car(color: Color) -> Node3D:
	var n := Node3D.new()
	_b(n, Vector3(0, 0.55, 0), Vector3(1.9, 0.6, 4.4), _m(color))
	_b(n, Vector3(0, 1.05, -0.2), Vector3(1.7, 0.5, 2.3), _m(Color(0.05, 0.08, 0.12)))
	_b(n, Vector3(0, 0.62, 2.21), Vector3(1.5, 0.15, 0.05), _m(Color.WHITE, 3.0, Color(1, 0.95, 0.8)))
	_b(n, Vector3(0, 0.62, -2.21), Vector3(1.5, 0.15, 0.05), _m(Color(1, 0.1, 0.1), 2.5, Color(1, 0.05, 0.05)))
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_b(n, Vector3(sx * 0.95, 0.3, sz * 1.4), Vector3(0.2, 0.6, 0.6), _m(Color(0.02, 0.02, 0.03)))
	return n

## flyer: kind "car" or "drone"; forward = +Z
static func make_flyer(kind: String, color: Color) -> Node3D:
	var n := Node3D.new()
	if kind == "car":
		_b(n, Vector3(0, 0.4, 0), Vector3(2.0, 0.55, 4.6), _m(color))
		_b(n, Vector3(0, 0.85, 0.3), Vector3(1.5, 0.4, 1.8), _m(Color(0.05, 0.1, 0.16)))
		for sx in [-1, 1]:
			for sz in [-1, 1]:
				var d := _b(n, Vector3(sx * 1.25, 0.15, sz * 1.5), Vector3(0.9, 0.08, 0.9), _m(Color(0.1, 0.1, 0.15), 3.0, Color(0.2, 0.9, 1.0)))
		_b(n, Vector3(1.05, 0.5, 0), Vector3(0.1, 0.1, 0.1), _m(Color.GREEN, 4.0, Color.GREEN))
		_b(n, Vector3(-1.05, 0.5, 0), Vector3(0.1, 0.1, 0.1), _m(Color.RED, 4.0, Color.RED))
	else:
		_b(n, Vector3(0, 0.2, 0), Vector3(0.9, 0.35, 1.1), _m(color))
		_b(n, Vector3(0, 0.2, 0.56), Vector3(0.3, 0.2, 0.05), _m(Color.WHITE, 4.0, Color(1, 0.3, 0.5)))
		for sx in [-1, 1]:
			for sz in [-1, 1]:
				_b(n, Vector3(sx * 0.7, 0.3, sz * 0.7), Vector3(0.7, 0.04, 0.7), _m(Color(0.1, 0.1, 0.15), 2.0, Color(1.0, 0.3, 0.6)))
	return n

static func make_train_car() -> Node3D:
	var n := Node3D.new()
	_b(n, Vector3(0, 1.4, 0), Vector3(2.9, 2.6, 11.0), _m(Color(0.75, 0.8, 0.9)))
	_b(n, Vector3(0, 1.7, 0), Vector3(2.95, 0.7, 10.0), _m(Color(0.05, 0.1, 0.2), 1.2, Color(0.2, 0.9, 1.0)))
	_b(n, Vector3(0, 0.1, 0), Vector3(2.0, 0.3, 10.0), _m(Color(0.1, 0.1, 0.15), 2.0, Color(0.2, 0.9, 1.0)))
	return n
