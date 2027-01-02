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
	"b": ["CABLES", "up_b", "fore_b", "hand_b", "TAIL", "thigh_b", "shin_b", "foot_b", "thigh_f", "shin_f", "foot_f", "panel", "torso", "head", "collar", "up_j", "BLADE", "hand_j", "fore_j", "heat", "PLATES", "FROST_u", "FROST_f"],
	"c": ["HEM_b", "up_b", "fore_b", "hand_b", "thigh_b", "shin_b", "foot_b", "thigh_f", "shin_f", "foot_f", "HEM_f", "torso", "bag", "head", "up_j", "blade", "edge", "RIME", "hand_j", "fore_j", "FROST_u", "FROST_f"],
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
var give := 0.0                      # > 0 stretched forward, < 0 pressed together; springs back
var give_v := 0.0
var parts := {}
var body := CanvasGroup.new()
var light := ShaderMaterial.new()
var clock := 0.0
var sway := 14.0
var sway_v := 0.0
var last_x := 0.0
var cables: Array = []
# what the arm and the blade carry (catch_return_v1); stage.gd sets these, all 0..1
var numb := 0.0                      # frost left on the weapon arm; it melts from the shoulder to the fingers
var rime := 0.0                      # frost on the cutter, from the grip to the tip
var plates := [0.0, 0.0, 0.0]        # how far each plate stands open
var cell := 0.0                      # cold light under them
var vein := 0.0                      # the line of light up the arm
var unfold := 0.0                    # the caught blade
const ICE := Color("#dff4ff")
const CYAN := Color("#54dcff")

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
			"BLADE": d = Node2D.new(); d.draw.connect(_draw_caught.bind(d))
			"PLATES": d = Node2D.new(); d.draw.connect(_draw_plates.bind(d))
			"RIME": d = Node2D.new(); d.draw.connect(_draw_rime.bind(d))
			"FROST_u", "FROST_f": d = Node2D.new(); d.draw.connect(_draw_frost.bind(d, n == "FROST_u"))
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
	o.frost_u = o.up_j
	o.frost_f = o.fore_j
	o.plates = o.fore_j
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
		o.rime = o.blade
	else:
		if p.get("bl", 0.0) > 0.5:
			o.tip_j = o.hand_j * _x(0, Vector2(20, 120))
		o.caught_blade = o.hand_j
	var hip := _x(0, Vector2(0, lerpf(-low, -(spec.th + spec.sh) * 0.9, p.air) + p.y))
	for k in o:
		o[k] = hip * o[k]
	return o

func set_pose(p: Dictionary) -> void:
	cur = p
	scale = Vector2(size * facing * (1.0 + give), size * (1.0 - give * 0.7))
	var o := solve(p)
	for n in parts:
		if n == "cables":
			continue
		if n == "blade" and kind == "b":
			parts[n].transform = o.caught_blade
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

## a little rubber: called once a tick
func spring() -> void:
	give_v = (give_v - give * 0.30) * 0.66
	give = clampf(give + give_v, -0.14, 0.14)

func at(part: String, local := Vector2.ZERO) -> Vector2:
	return transform * (solve(cur)[part] * local)

func foot_tip(o: Dictionary) -> Vector2:
	return o.foot_f * Vector2(0, spec.drop)

## turns shoulder and elbow of the near arm so that a point of the forearm (or of the blade it holds) lies on `to`.
## local = that point seen from the forearm. Returns false when the arm is too short for it.
func meet(p: Dictionary, to: Vector2, local: Vector2) -> bool:
	var o := solve(p)
	var s: Vector2 = o.up_j.origin
	var d: Vector2 = transform.affine_inverse() * to - s
	var l1: float = spec.up_j
	var l2 := local.length()
	var far := d.length()
	if far > l1 + l2 - 1.0 or far < absf(l1 - l2) + 1.0:
		return false
	var dir := atan2(-d.x, d.y)
	var up := dir + acos(clampf((l1 * l1 + far * far - l2 * l2) / (2.0 * l1 * far), -1.0, 1.0))      # the elbow stays low
	var e := d - Vector2(0, l1).rotated(up)
	var fore := atan2(-e.x, e.y) - atan2(-local.x, local.y)
	p.ja = Vector2(rad_to_deg(up), rad_to_deg(wrapf(fore - up, -PI, PI)))
	return true

## where a point of the held blade lies, seen from the forearm
func blade_in_arm(p: Dictionary, local: Vector2) -> Vector2:
	var o := solve(p)
	return o.fore_j.affine_inverse() * (o.blade * local)

func at_pose(p: Dictionary, part: String, local := Vector2.ZERO) -> Vector2:
	return transform * (solve(p)[part] * local)

func chest() -> Vector2:
	return at("torso", Vector2(0, -90))

## how far in front of the body's middle the fist or the cutter reaches in a pose, in stage units
func reach(p: Dictionary, leg := false) -> float:
	var o := solve(p)
	if leg:
		return foot_tip(o).x * size
	return maxf(o.tip_j.origin.x, o.tip_b.origin.x if kind == "b" else 0.0) * size

# ---------------------------------------------------------------- cloth and cables, one tick
func cloth() -> void:
	clock += 1.0
	for n in ["frost_u", "frost_f", "plates", "rime"] + (["blade"] if kind == "b" else []):
		if parts.has(n):
			parts[n].queue_redraw()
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

# ---------------------------------------------------------------- frost, plates and the caught blade (drawn, not painted)
static func _rnd(k: int) -> float:
	return fposmod(sin(k * 127.1 + 311.7) * 43758.5453, 1.0)

static func _inked(n: Node2D, pts: PackedVector2Array, fill: Color, line := 3.0) -> void:
	n.draw_colored_polygon(pts, fill)
	var p := pts.duplicate()
	p.append(p[0])
	n.draw_polyline(p, Color(INK, fill.a), line, true)

## ice on a sleeve: a crust with a wavy edge and a few needles; what is gone is gone from the shoulder down
func _draw_frost(n: Node2D, upper: bool) -> void:
	if numb <= 0.0:
		return
	var long: float = spec.up_j if upper else spec.fo_j + spec.tip_j
	var wide := (30.0 if upper else 34.0) if kind == "b" else 24.0
	var gone := clampf((1.0 - numb) * 2.0 - (0.0 if upper else 1.0), 0.0, 1.0) * long
	if gone >= long - 4.0:
		return
	var l := PackedVector2Array()
	var r := PackedVector2Array()
	for k in 9:
		var y := lerpf(gone, long, k / 8.0)
		var thin := [0.35, 0.8, 1.0, 1.0, 1.0, 1.0, 1.0, 0.8, 0.4][k] as float      # no square ends
		l.append(Vector2(-wide * thin * (0.55 + 0.35 * _rnd(k + 3)), y))
		r.append(Vector2(wide * thin * (0.50 + 0.40 * _rnd(k + 23)), y + 3.0))
	var shape := l.duplicate()
	r.reverse()
	shape.append_array(r)
	n.draw_colored_polygon(shape, Color(ICE, 0.72))
	for k in 7:
		var y := lerpf(0.0, long, _rnd(k + 41))
		if y < gone:
			continue
		var s := -1.0 if k % 2 == 0 else 1.0
		var root := Vector2(s * wide * 0.7, y)
		_inked(n, PackedVector2Array([root + Vector2(0, -7), root + Vector2(s * (14.0 + 12.0 * _rnd(k + 60)), 6), root + Vector2(0, 7)]), ICE, 2.5)
	for k in 4:                          # cracks
		var y := lerpf(gone, long, 0.15 + 0.22 * k)
		n.draw_polyline(PackedVector2Array([Vector2(-wide * 0.5, y), Vector2(-4, y + 7), Vector2(6, y - 3), Vector2(wide * 0.5, y + 6)]), Color(0.42, 0.62, 0.80, 0.8), 2.0, true)

static func _hook(u: float) -> Vector2:            # the middle of the cutter's blade, guard to tip
	if u < 0.58:
		return Vector2(5, lerpf(30.0, 96.0, u / 0.58))
	return Vector2(5, 96).bezier_interpolate(Vector2(6, 118), Vector2(20, 130), Vector2(46, 131), (u - 0.58) / 0.42)

func _draw_rime(n: Node2D) -> void:
	if rime <= 0.0:
		return
	var pts := PackedVector2Array()
	for k in 21:
		pts.append(_hook(rime * k / 20.0))
	n.draw_polyline(pts, Color(CYAN, 0.35), 34.0, true)
	n.draw_polyline(pts, INK, 25.0, true)
	n.draw_polyline(pts, ICE, 19.0, true)
	n.draw_circle(pts[-1], 9.5, ICE, true, -1, true)
	for k in 12:                         # needles stand up behind the growing edge
		var u := (k + 0.5) / 12.0
		if u > rime:
			break
		var at_ := _hook(u)
		var out := (_hook(minf(u + 0.03, 1.0)) - _hook(maxf(u - 0.03, 0.0))).normalized().orthogonal() * (1.0 if k % 2 == 0 else -1.0)
		var tall := (12.0 + 12.0 * _rnd(k)) * clampf((rime - u) * 8.0, 0.0, 1.0)
		var side := out.orthogonal() * 6.0
		_inked(n, PackedVector2Array([at_ + out * 8.0 - side, at_ + out * (8.0 + tall) + side * 0.8, at_ + out * 8.0 + side]), ICE, 2.5)

## three plates over the cells of the forearm; they open away from the arm like shutters
func _draw_plates(n: Node2D) -> void:
	var any: float = maxf(plates[0], maxf(plates[1], plates[2]))
	if vein > 0.0:                       # a line of cold light that runs up from the wrist
		n.draw_line(Vector2(-22, 112), Vector2(-22, lerpf(112.0, 2.0, vein)), Color(CYAN, 0.4), 11.0, true)
		n.draw_line(Vector2(-22, 112), Vector2(-22, lerpf(112.0, 2.0, vein)), ICE, 4.0, true)
	if any <= 0.01 and cell <= 0.01:
		return
	n.draw_rect(Rect2(-16, 19, 34, 51), Color("#0b2a3a").lerp(CYAN, cell))
	for k in 3:
		var y := 21.0 + 17.0 * k
		if cell > 0.0:
			n.draw_rect(Rect2(-11, y + 2, 24, 10), Color(ICE, cell))
	for k in 3:
		var y := 18.0 + 17.0 * k
		var o: float = plates[k]
		var hinge := Vector2(20, y)
		var far := Vector2(-39, 0).lerp(Vector2(30, -13), o)
		_inked(n, PackedVector2Array([hinge, hinge + far, hinge + far + Vector2(0, 16), hinge + Vector2(0, 16)]), Color("#8fa0b8").lerp(Color("#d4e6f4"), o * 0.6), 3.0)

## the villain's own cutter, in slices of flat cold light that slide out of the wrist one after another
func _draw_caught(n: Node2D) -> void:
	if unfold <= 0.0:
		return
	var c := 5
	for k in c:
		var on := clampf(unfold * c - k, 0.0, 1.0)
		if on <= 0.0:
			break
		var a := PackedVector2Array()
		var b := PackedVector2Array()
		for j in 7:
			var u := (k + j / 6.0 * 0.94 * on) / c
			var p := _hook(u) * 1.12 + Vector2(-4, -8)
			var d := (_hook(minf(u + 0.02, 1.0)) - _hook(maxf(u - 0.02, 0.0))).normalized().orthogonal() * lerpf(17.0, 9.0, u)
			a.append(p + d)
			b.append(p - d)
		b.reverse()
		a.append_array(b)
		_inked(n, a, CYAN.lerp(ICE, 0.35 + 0.12 * k), 3.5)

