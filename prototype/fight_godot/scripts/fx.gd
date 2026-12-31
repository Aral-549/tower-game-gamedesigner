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
		"glint":
			var g := sin(u * PI)
			for r in [0.0, PI / 2.0]: _lens(Vector2(-70 if r == 0.0 else -120, 0).rotated(r) * g, Vector2(70 if r == 0.0 else 120, 0).rotated(r) * g, 7.0 * g, Color.WHITE)
		"line":
			_lens(-dir * 2400.0, dir * 2400.0, 16.0 * (1.0 - u) * size, Color.WHITE)
