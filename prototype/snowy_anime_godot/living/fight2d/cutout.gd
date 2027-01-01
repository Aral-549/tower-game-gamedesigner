extends Node2D
## One jointed, painted cut-out: "b" the boy, "c" the Coat-cutter. set_pose() puts it together; nothing here decides anything.
## Built like Fighter in fight_godot (the Matron fight), without its anime extras.
const Poses := preload("res://living/fight2d/poses.gd")
const DIR := "res://living/fight2d/"
const INK := Color("#10141d")
const SPECS := {
	"b": {th=118.0, sh=112.0, sole=Vector2(-24, 56), drop=31.0, arm_b=Vector2(16, -122), up_b=80.0, fo_b=68.0, tip_b=22.0, arm_j=Vector2(-14, -116), up_j=106.0, fo_j=122.0, tip_j=44.0, neck=Vector2(2, -140)},
	"c": {th=140.0, sh=126.0, sole=Vector2(-32, 76), drop=34.0, arm_b=Vector2(20, -140), up_b=104.0, fo_b=92.0, tip_b=40.0, arm_j=Vector2(-18, -140), up_j=104.0, fo_j=92.0, tip_j=14.0, neck=Vector2(4, -158)},
}
const ORDER := {
	"b": ["CABLES", "up_b", "fore_b", "hand_b", "TAIL", "thigh_b", "shin_b", "foot_b", "thigh_f", "shin_f", "foot_f", "panel", "torso", "head", "collar", "up_j", "hand_j", "fore_j", "heat"],
	"c": ["HEM_b", "up_b", "fore_b", "hand_b", "thigh_b", "shin_b", "foot_b", "thigh_f", "shin_f", "foot_f", "HEM_f", "torso", "bag", "head", "up_j", "blade", "edge", "hand_j", "fore_j"],
}
const TEX := {
	"b": {up_b="b_up", fore_b="b_fore", hand_b="b_hand_open", thigh_b="b_thigh", shin_b="b_shin", foot_b="b_foot", thigh_f="b_thigh", shin_f="b_shin", foot_f="b_foot", panel="b_panel", torso="b_torso", head="b_head_calm", collar="b_collar", up_j="b_jup", hand_j="b_jhand1", fore_j="b_jfore", heat="b_jheat"},
	"c": {up_b="c_up", fore_b="c_fore", hand_b="c_hand_open", thigh_b="c_thigh", shin_b="c_shin", foot_b="c_foot", thigh_f="c_thigh", shin_f="c_shin", foot_f="c_foot", torso="c_torso", bag="c_bag", head="c_head_hard", up_j="c_up", blade="c_blade", edge="c_edge", hand_j="c_hand_grip", fore_j="c_fore"},
}
static var _tex := {}
static var _meta := {}

var kind := "b"
var spec: Dictionary
var size := 1.0
var facing := 1
var cur := {}
var parts := {}
var body := CanvasGroup.new()
var light := ShaderMaterial.new()
var clock := 0.0
var sway := 14.0
var sway_v := 0.0
var last_x := 0.0
var cables: Array = []

static func texture(n: String) -> Texture2D:
	if _meta.is_empty():
		_meta = JSON.parse_string(FileAccess.get_file_as_string(DIR + "parts/parts.json"))
	if not _tex.has(n):
		var im := Image.load_from_file(DIR + "parts/%s.png" % n)
		im.generate_mipmaps()
		_tex[n] = ImageTexture.create_from_image(im)
	return _tex[n]

static func dress(s: Sprite2D, n: String) -> void:
	s.texture = texture(n)
	s.centered = false
	s.offset = Vector2(_meta[n][0], _meta[n][1]) * 2.0

func setup(k: String, sz: float) -> void:
	kind = k
	spec = SPECS[k]
	size = sz
	light.shader = load(DIR + "lit.gdshader")
	body.material = light
	body.fit_margin = 40.0
	body.clear_margin = 40.0
	body.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(body)
	for n in ORDER[k]:
		var d: Node2D
		match n:
			"CABLES": d = Node2D.new(); d.draw.connect(_draw_cables.bind(d))
			"TAIL": d = Node2D.new(); d.draw.connect(_draw_tail.bind(d))
			"HEM_b", "HEM_f": d = Node2D.new(); d.draw.connect(_draw_hem.bind(d, n.to_lower()))
			_: d = Sprite2D.new(); dress(d, TEX[k][n])
		parts[n.to_lower() if n != "HEM_b" and n != "HEM_f" else "hem" + n.right(2)] = d
		body.add_child(d)
	set_pose(Poses.pose("READY" if k == "b" else "C_FIGHT"))

static func _x(deg: float, at: Vector2) -> Transform2D:
	return Transform2D(deg_to_rad(deg), at)

static func _v(x: float, y: float, deg: float) -> Vector2:
	return Vector2(x, y).rotated(deg_to_rad(deg))

## every part's place for a pose; the lowest foot stands on y = 0
func solve(p: Dictionary) -> Dictionary:
	var o := {}
	var low := 0.0
	for s in ["b", "f"]:
		var g: Vector2 = p[s + "t"]
		var ft: float = p[s + "f"]
		var knee := _v(0, spec.th, g.x)
		var ank := knee + _v(0, spec.sh, g.x + g.y)
		o["thigh_" + s] = _x(g.x, Vector2.ZERO)
		o["shin_" + s] = _x(g.x + g.y, knee)
		o["foot_" + s] = _x(ft, ank)
		low = maxf(low, ank.y + maxf(_v(spec.sole.x, spec.drop, ft).y, _v(spec.sole.y, spec.drop, ft).y))
	for s in ["b", "j"]:
		var g: Vector2 = p[s + "a"]
		var sh: Vector2 = spec["arm_" + s].rotated(deg_to_rad(p.t))
		var el := sh + _v(0, spec["up_" + s], g.x)
		var wr := el + _v(0, spec["fo_" + s], g.x + g.y)
		o["up_" + s] = _x(g.x, sh)
		o["fore_" + s] = _x(g.x + g.y, el)
		o["hand_" + s] = _x(g.x + g.y, wr)
		o["tip_" + s] = _x(g.x + g.y, wr + _v(0, spec["tip_" + s], g.x + g.y))
	var neck: Vector2 = spec.neck.rotated(deg_to_rad(p.t))
	o.torso = _x(p.t, Vector2.ZERO)
	o.head = _x(p.h, neck)
	o.collar = _x(p.t * 0.6, neck)
	o.panel = _x(p.t * 0.4 + p.ft.x * 0.25 + (sway - 14.0) * 0.12, Vector2.ZERO)
	o.tail = _x(p.t * 0.4, Vector2.ZERO)
	o.cables = Transform2D.IDENTITY
	o.heat = o.fore_j
	o.core = o.fore_j * _x(0, Vector2(2, 45))
	if kind == "c":
		o.hem_b = _x(p.t * 0.35, Vector2.ZERO)
		o.hem_f = o.hem_b
		o.bag = _x(p.t * 0.25 + (sway - 14.0) * 0.5, Vector2(-26, 14).rotated(deg_to_rad(p.t * 0.5)))
		o.blade = o.hand_j * Transform2D(deg_to_rad(p.w), Vector2(p.fl, 1.0), 0.0, Vector2(1, 12))
		o.edge = o.blade
		o.tip_j = o.blade * _x(0, Vector2(40, 132))
	var hip := _x(0, Vector2(0, lerpf(-low, -(spec.th + spec.sh) * 0.9, p.air) + p.y))
	for k in o:
		o[k] = hip * o[k]
	return o

func set_pose(p: Dictionary) -> void:
	cur = p
	scale = Vector2(size * facing, size)
	var o := solve(p)
	for n in parts:
		if n == "cables":
			continue
		var half := 0.5 if parts[n] is Sprite2D else 1.0
		parts[n].transform = o[n] * Transform2D(0.0, Vector2(half, half), 0.0, Vector2.ZERO)
	if kind == "b":
		dress(parts.hand_b, "b_hand_" + p.hs)
		dress(parts.hand_j, "b_jhand%d" % p.fist)
		dress(parts.head, "b_head_" + p.mood)
		parts.heat.modulate.a = p.heat
	else:
		dress(parts.head, "c_head_" + p.mood)
		parts.edge.visible = p.red > 0.02
		parts.edge.modulate.a = p.red

func at(part: String, local := Vector2.ZERO) -> Vector2:
	return transform * (solve(cur)[part] * local)

func chest() -> Vector2:
	return at("torso", Vector2(0, -90))

## how far in front of the body's middle the fist or the cutter reaches in a pose, in stage units
func reach(p: Dictionary) -> float:
	var o := solve(p)
	return maxf(o.tip_j.origin.x, o.tip_b.origin.x if kind == "b" else 0.0) * size

# ---------------------------------------------------------------- cloth and cables, one tick
func cloth() -> void:
	clock += 1.0
	var v := (position.x - last_x) * facing / size
	last_x = position.x
	sway_v = (sway_v + (14.0 + clampf(v * 2.0, -30, 80) + absf(cur.t) * 0.4 - sway) * 0.14) * 0.76
	sway += sway_v
	if kind == "c":
		parts.hem_b.queue_redraw()
		parts.hem_f.queue_redraw()
		return
	parts.tail.queue_redraw()
	var root := at("collar", Vector2(-26, 0))
	if cables.is_empty() or cables[0][0][0].distance_to(root) > 700.0:
		cables = []
		for c in 2:
			var a := []
			for i in 11:
				var q := root + Vector2(-14.0 * i * facing, 4.0 * i)
				a.append([q, q])
			cables.append(a)
	for c in 2:
		var a: Array = cables[c]
		for i in range(1, a.size()):
			var q: Vector2 = a[i][0]
			var wind := Vector2(-facing * (0.7 + 0.5 * sin(clock * 0.09 + i * 0.6 + c * 1.7)), 0.85 + 0.4 * sin(clock * 0.15 + i * 0.8 + c))
			a[i][0] = q + (q - a[i][1]) * 0.86 + wind
			a[i][1] = q
		a[0][0] = root + Vector2(0, c * 9.0)
		for _k in 5:
			for i in range(1, a.size()):
				var d: Vector2 = a[i][0] - a[i - 1][0]
				var fix: Vector2 = d.normalized() * (d.length() - (15.0 - c * 3.0) * size)
				if i == 1:
					a[i][0] -= fix
				else:
					a[i][0] -= fix * 0.5
					a[i - 1][0] += fix * 0.5
			a[0][0] = root + Vector2(0, c * 9.0)
		for q in a:
			q[0].y = minf(q[0].y, 4.0)
	parts.cables.queue_redraw()

func _draw_cables(n: Node2D) -> void:
	for a in cables:
		var pts := PackedVector2Array()
		for q in a:
			pts.append(transform.affine_inverse() * q[0])
		n.draw_polyline(pts, INK, 17.0, true)
		n.draw_polyline(pts, Color("#e236d4"), 2.5, true)
		var e := pts[-1]
		var d := (pts[-1] - pts[-2]).normalized()
		var s := d.orthogonal()
		var plug := PackedVector2Array([e - d * 5 - s * 11, e + d * 14 - s * 11, e + d * 14 + s * 11, e - d * 5 + s * 11])
		n.draw_colored_polygon(plug, Color("#7b87a0"))
		plug.append(plug[0])
		n.draw_polyline(plug, INK, 3.5, true)

## the Coat-cutter's hem: the painted panel is bent row by row so that it lags and ripples
func _draw_hem(n: Node2D, which: String) -> void:
	var t := texture("c_" + which)
	var o := Vector2(_meta["c_" + which][0], _meta["c_" + which][1])
	var sz := t.get_size() * 0.5
	var lift := (sway - 14.0) * (0.8 if which == "hem_b" else 0.55)
	var at_uv := func(u: float, v: float) -> Vector2:
		var k := pow(v, 1.4)
		return o + Vector2(sz.x * u - lift * k * 1.2 + 7.0 * k * sin(clock * 0.08 - v * 3.0 + (1.2 if which == "hem_b" else 0.0)), sz.y * v - absf(lift) * k * 0.45)
	for r in 10:
		var a := r / 10.0
		var b := (r + 1) / 10.0
		n.draw_polygon(PackedVector2Array([at_uv.call(0.0, a), at_uv.call(1.0, a), at_uv.call(1.0, b), at_uv.call(0.0, b)]), PackedColorArray([Color.WHITE]),
			PackedVector2Array([Vector2(0, a), Vector2(1, a), Vector2(1, b), Vector2(0, b)]), t)

func _draw_tail(n: Node2D) -> void:
	var b := -sway
	var s := absf(sway)
	var g := func(x: float, y: float, k: float) -> Vector2: return Vector2(x + b * k, y - s * k * 0.32)
	var p := PackedVector2Array([Vector2(6, -6), Vector2(-36, -6)])
	var c1: Vector2 = g.call(-46.0, 75.0, 0.4)
	var e1: Vector2 = g.call(-58.0, 156.0, 1.0)
	for i in range(1, 9):
		p.append(Vector2(-36, -6).bezier_interpolate(c1, c1, e1, i / 8.0))
	var e2: Vector2 = g.call(-26.0, 136.0, 0.9)
	var c2: Vector2 = g.call(-10.0, 75.0, 0.3)
	for i in range(0, 8):
		p.append(e2.bezier_interpolate(c2, c2, Vector2(6, -6), i / 8.0))
	n.draw_colored_polygon(p, Color("#1a2640"))
	p.append(p[0])
	n.draw_polyline(p, INK, 4.0, true)
	var l := PackedVector2Array([g.call(-52.0, 142.0, 0.97), g.call(-28.0, 126.0, 0.87)])
	n.draw_polyline(l, INK, 7.0, true)
	n.draw_polyline(l, Color("#2af0c0"), 3.0, true)
