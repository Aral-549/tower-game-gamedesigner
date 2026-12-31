extends RefCounted
## Flying cars: one flat-coloured mesh per colour (COLOR.a = own light). Forward = +Z, length about 4.6 m.
const M := preload("res://living/mats.gd")
const CF := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
static var mat: Material
static var _cache := {}

class MB:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var u := PackedFloat32Array()
	var fine := 1.0             # below 1 the material pattern is drawn larger
	var code := -1.0            # material for the next shapes (mats.gd)
	func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, col: Color) -> void:
		var nn := (d - a).cross(b - a).normalized()
		for p in [a, b, d, a, d, e]:
			v.append(p)
			n.append(nn)
			c.append(col)
			u.append_array(PackedFloat32Array([p.x * fine, p.y * fine, p.z * fine, code]))
	func box(p: Vector3, s: Vector3, col: Color, taper := 0.0) -> void:
		loft([[p.z - s.z * 0.5, s.x * 0.5, p.y - s.y * 0.5, p.y + s.y * 0.5, taper], [p.z + s.z * 0.5, s.x * 0.5, p.y - s.y * 0.5, p.y + s.y * 0.5, taper]], col, p.x)
	## sections along z: [z, half width, bottom y, top y, top inset]
	func loft(secs: Array, col: Color, x := 0.0, top_col = null) -> void:
		var tc: Color = col if top_col == null else top_col
		var ring := func(s: Array) -> Array:
			var h: float = s[3] - s[2]
			return [Vector3(x - s[1], s[2], s[0]), Vector3(x - s[1], s[2] + h * 0.55, s[0]), Vector3(x - s[1] + s[4], s[3], s[0]),
				Vector3(x + s[1] - s[4], s[3], s[0]), Vector3(x + s[1], s[2] + h * 0.55, s[0]), Vector3(x + s[1], s[2], s[0])]
		for i in secs.size() - 1:
			var A: Array = ring.call(secs[i])
			var B: Array = ring.call(secs[i + 1])
			for k in 5:
				quad(A[k], A[k + 1], B[k + 1], B[k], tc if k == 2 else col)
		for e in [[ring.call(secs[0]), false], [ring.call(secs[-1]), true]]:
			var r: Array = e[0]
			if e[1]:
				quad(r[5], r[0], r[1], r[4], col)
				quad(r[4], r[1], r[2], r[3], col)
			else:
				quad(r[0], r[5], r[4], r[1], col)
				quad(r[1], r[4], r[3], r[2], col)
	func mesh() -> ArrayMesh:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_CUSTOM0] = u
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, CF)
		return m

static func _paint(c: Color) -> Color:
	# night colours that sit with the neon-and-snow painting
	var k := c.lerp(Color(0.16, 0.20, 0.32), 0.25)
	return Color(k.r, k.g, k.b, 0.0)

## aero-skiff, after art/02_infrastructure_and_vehicles/aero_skiff_variants: long nose, glass canopy, engine pods
static func car_mesh(color: Color) -> ArrayMesh:
	if _cache.has(color):
		return _cache[color]
	var b := MB.new()
	b.fine = 0.5
	var kind := int(absf(color.r * 97.0 + color.g * 31.0 + color.b * 13.0)) % 3
	var body := _paint(color)
	var low := Color(body.r * 0.62, body.g * 0.62, body.b * 0.70, 0.0)
	# second colour, 137.5 degrees round the wheel from the first; white and black cars get his copper
	var two := _paint(Color(0.86, 0.42, 0.14) if color.s < 0.3 else Color.from_hsv(fposmod(color.h + 0.381966, 1.0), color.s * 0.85, clampf(color.v, 0.45, 0.85)))
	var dark := Color(0.13, 0.14, 0.21, 0.0)
	var glass := Color(0.10, 0.26, 0.38, 0.0)
	var amber := Color(1.0, 0.56, 0.18, 1.0)
	var jet := Color(0.30, 0.90, 1.0, 1.0) if kind != 1 else Color(1.0, 0.45, 0.75, 1.0)
	b.code = M.code(M.HULL, 0.75)
	# hull: pointed nose (+z), broad shoulders, cut tail
	b.loft([[-2.15, 0.62, 0.30, 0.86, 0.12], [-1.4, 0.80, 0.16, 1.00, 0.16], [0.0, 0.84, 0.10, 0.98, 0.18], [1.2, 0.70, 0.14, 0.80, 0.18], [1.95, 0.42, 0.22, 0.58, 0.14], [2.3, 0.16, 0.30, 0.44, 0.06]], body)
	b.code = M.code(M.MACHINE, 0.95)
	b.loft([[-1.9, 0.60, 0.02, 0.20, 0.0], [0.2, 0.62, -0.04, 0.16, 0.0], [1.7, 0.36, 0.08, 0.24, 0.0]], dark)
	# canopy
	b.code = M.GLASS
	b.loft([[-1.15, 0.46, 0.90, 1.06, 0.12], [-0.55, 0.56, 0.90, 1.40, 0.20], [0.35, 0.54, 0.86, 1.36, 0.20], [1.25, 0.34, 0.72, 0.84, 0.10]], glass)
	b.code = M.code(M.HULL, 0.75)
	b.loft([[-1.2, 0.30, 1.02, 1.20, 0.08], [-0.60, 0.36, 1.32, 1.46, 0.10], [-0.25, 0.34, 1.33, 1.45, 0.10]], two)
	for sx in [-1.0, 1.0]:
		var x: float = sx * 1.10
		if kind == 2:              # four round lifters
			for z in [-1.25, 0.95]:
				b.code = M.code(M.HULL, 0.75)
				b.loft([[z - 0.62, 0.20, 0.22, 0.52, 0.05], [z - 0.34, 0.44, 0.16, 0.60, 0.10], [z + 0.34, 0.44, 0.16, 0.60, 0.10], [z + 0.62, 0.20, 0.22, 0.52, 0.05]], two, sx * 1.12)
				b.box(Vector3(sx * 1.12, 0.12, z), Vector3(0.62, 0.07, 0.78), jet)
				b.code = M.code(M.MACHINE, 0.95)
				b.box(Vector3(sx * 1.12, 0.62, z), Vector3(0.40, 0.05, 0.46), dark)
		else:                      # long side pods
			b.loft([[-2.0, 0.17, 0.30, 0.66, 0.06], [-1.6, 0.27, 0.20, 0.76, 0.10], [0.1, 0.27, 0.18, 0.72, 0.10], [0.75, 0.13, 0.28, 0.56, 0.06]], two, x)
			b.box(Vector3(x, 0.14, -0.75), Vector3(0.36, 0.07, 1.5), jet)
			b.box(Vector3(x + sx * 0.27, 0.46, -0.6), Vector3(0.05, 0.09, 1.25), amber)
		b.box(Vector3(x, 0.47, -2.03), Vector3(0.26, 0.20, 0.10), jet)
		b.box(Vector3(sx * 0.30, 0.44, 2.02), Vector3(0.26, 0.08, 0.16), Color(1.0, 0.90, 0.68, 1.0))
		b.box(Vector3(sx * 0.38, 0.74, -2.14), Vector3(0.34, 0.09, 0.08), Color(1.0, 0.14, 0.22, 1.0))
		b.box(Vector3(sx * 0.55, -0.16, 0.0), Vector3(0.08, 0.12, 2.0), dark)      # landing skids
		if kind != 2:
			b.loft([[-2.25, 0.03, 0.90, 1.42, 0.0], [-1.45, 0.03, 0.90, 1.02, 0.0]], two, sx * 0.62)
	if kind == 1:                  # taxi sign
		b.box(Vector3(0, 1.55, -0.45), Vector3(0.5, 0.15, 0.22), amber)
	_cache[color] = b.mesh()
	return _cache[color]

static func make_car(color: Color) -> Node3D:
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = car_mesh(color)
	mi.material_override = mat
	mi.set_instance_shader_parameter("frost", 0.12)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
	return n
