class_name Fx
extends Node2D
## Small, fast effects: metal sparks, a thin contact cut, low mist, snow kicked off the ground.

var kind := ""
var age := 0
var life := 8
var size := 1.0
var dir := Vector2.RIGHT
var col := Color.WHITE
var bits: Array = []

static func make(k: String, at: Vector2, sz := 1.0, d := Vector2.RIGHT, c := Color("#ff8a2e")) -> Fx:
	var n := Fx.new(); n.kind = k; n.position = at; n.size = sz; n.dir = d.normalized(); n.col = c; n.z_index = 40
	match k:
		"sparks":
			n.life = 20
			for i in int(20 * sz): n.bits.append([Vector2.ZERO, n.dir.rotated(randfn(0.0, 0.45)) * randf_range(10, 52) * sqrt(sz), randf_range(0.4, 1.0)])
		"cut": n.life = 7
		"mist":
			n.life = 26; n.z_index = 5
			for i in int(6 * sz): n.bits.append([Vector2(randf_range(-20, 20), -4), Vector2(n.dir.x * randf_range(4, 15), randf_range(-1.6, -0.1)) * sqrt(sz), randf_range(16, 34) * sz])
		"alert": n.life = 22
		"glint": n.life = 16
		"arc": n.life = 40; n.z_index = 28
		"pool":
			n.life = 24; n.z_index = -3; var add := CanvasItemMaterial.new(); add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD; n.material = add
		"hexa": n.life = 20; n.z_index = 26
		"line": n.life = 10
	return n

func tick() -> bool:
	age += 1
	for b in bits:
		b[0] += b[1]
		if kind == "sparks": b[1] = b[1] * 0.86 + Vector2(0, 1.3)
		else: b[1] *= 0.9
	queue_redraw()
	return age < life

func _lens(a: Vector2, b: Vector2, w: float, c: Color) -> void:
	var s := (b - a).normalized().orthogonal() * w; var m := (a + b) * 0.5
	if w > 0.3: draw_colored_polygon(PackedVector2Array([a, m + s, b, m - s]), c)

func _draw() -> void:
	var u := float(age) / life
	match kind:
		"sparks":
			for b in bits:
				var w: float = 3.4 * b[2] * (1.0 - u)
				if w > 0.4: draw_line(b[0], b[0] - b[1] * 1.2, Color(col, 0.95), w + 2.6, true); draw_line(b[0], b[0] - b[1] * 0.9, Color.WHITE, w, true)
		"cut":
			var L := 190.0 * size * (0.55 + u); var w := 11.0 * size * (1.0 - u)
			_lens(-dir * L, dir * L, w * 1.8, Color(col, 0.55)); _lens(-dir * L, dir * L, w, Color.WHITE)
			var o := dir.orthogonal() * L * 0.34
			_lens(-o, o, w * 0.6, Color.WHITE)
		"mist":
			for b in bits: draw_circle(b[0], b[2] * (0.6 + u), Color(0.96, 0.98, 1.0, 0.5 * (1.0 - u)), true, -1, true)
		"alert":
			var a := clampf(4.0 * (1.0 - u), 0.0, 1.0); var k := 1.0 + 1.3 * pow(1.0 - minf(u * 4.0, 1.0), 3.0)
			var red := Color(1.0, 0.1, 0.24, a)
			for r in [0.0, PI / 2.0]: _lens(Vector2(-92, 0).rotated(r + PI / 4.0) * k, Vector2(92, 0).rotated(r + PI / 4.0) * k, 13.0, red)
			draw_arc(Vector2.ZERO, 50.0 * k, 0, TAU, 40, red, 5.0, true)
			for r in [0.0, PI / 2.0]: _lens(Vector2(-58, 0).rotated(r + PI / 4.0) * k, Vector2(58, 0).rotated(r + PI / 4.0) * k, 4.5, Color(1, 0.92, 0.92, a))
		"arc":      # a cut that stays in the air: long, thin, sharp at both ends
			var r := 520.0 * size; var grow := minf(age / 3.0, 1.0); var thick := 30.0 * size * pow(1.0 - u, 1.6); var n := 26
			var mid := -dir * r; var a0 := dir.angle() - 0.95; var outer := PackedVector2Array(); var inner := PackedVector2Array()
			for i in n + 1:
				var k := float(i) / n; var d := Vector2.from_angle(a0 + 1.9 * grow * k); var w := thick * pow(sin(PI * k), 1.5)
				outer.append(mid + d * (r + w)); inner.append(mid + d * (r - w * 0.35))
			for i in n:
				if thick <= 0.6: break
				var w := Color(1, 1, 1, 0.96 if age < 26 else 0.96 * (1.0 - (age - 26) / 14.0)); var ws := PackedColorArray([w, w, w])
				for q in [PackedVector2Array([outer[i], outer[i + 1], inner[i + 1]]), PackedVector2Array([outer[i], inner[i + 1], inner[i]])]: draw_primitive(q, ws, PackedVector2Array())
			draw_polyline(outer, Color(col, 0.75 * (1.0 - u)), 3.0, true)
		"pool":
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.13))
			for i in 5: draw_circle(Vector2.ZERO, (120.0 + 95.0 * i) * size, Color(col, 0.11 * (1.0 - u)), true, -1, true)
		"hexa":
			for w in [[0.0, 7.0], [0.14, 2.5]]:
				var rr: float = 430.0 * size * (1.0 - pow(1.0 - u, 3.0)) * (1.0 - w[0]); var pts := PackedVector2Array()
				for i in 7: pts.append(Vector2(rr, 0).rotated(i * PI / 3.0 + 0.2 + u * 0.3))
				draw_polyline(pts, Color(col, 0.9 * (1.0 - u)), w[1] * (1.0 - u * 0.6), true)
		"glint":
			var g := sin(u * PI)
			for r in [0.0, PI / 2.0]: _lens(Vector2(-70 if r == 0.0 else -120, 0).rotated(r) * g, Vector2(70 if r == 0.0 else 120, 0).rotated(r) * g, 7.0 * g, Color.WHITE)
		"line":
			_lens(-dir * 2400.0, dir * 2400.0, 16.0 * (1.0 - u) * size, Color.WHITE)
