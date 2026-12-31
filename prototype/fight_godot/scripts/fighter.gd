class_name Fighter
extends Node2D
## A jointed cut-out fighter. play("clip") animates it; tick() advances one frame.

signal hit(clip: String, which: int)

const SPECS := {
	b = {th=118.0, sh=112.0, sole=Vector2(-24, 56), arm_b=Vector2(16, -122), up_b=80.0, fo_b=68.0, tip_b=22.0, arm_j=Vector2(-14, -116), up_j=106.0, fo_j=122.0, tip_j=44.0, neck=Vector2(2, -140)},
	m = {th=172.0, sh=150.0, sole=Vector2(-32, 86), drop=44.0, hip=-350.0, arm_b=Vector2(24, -150), up_b=125.0, fo_b=112.0, tip_b=20.0, arm_j=Vector2(-20, -150), up_j=125.0, fo_j=112.0, tip_j=20.0, neck=Vector2(2, -182)},
	p = {th=86.0, sh=76.0, sole=Vector2(-38, 60), arm_b=Vector2(36, -148), up_b=88.0, fo_b=112.0, tip_b=36.0, arm_j=Vector2(-26, -148), up_j=88.0, fo_j=112.0, tip_j=36.0, neck=Vector2(8, -184)},
}
const INNER := {hook=Vector2(-50, 190), foot=Vector2(0, -190), kick=Vector2(-30, -120)}
const STAFF := 0.894          # her staff is drawn 726 long; this makes it 649, exactly her height
const ORDER := {
	b = ["up_b", "fore_b", "hand_b", "TAIL", "thigh_b", "shin_b", "foot_b", "thigh_f", "shin_f", "foot_f", "panel", "torso", "head", "collar", "up_j", "hand_j", "fore_j", "heat"],
	m = ["SKIRT_b", "thigh_b", "foot_b", "shin_b", "up_b", "hand_b", "fore_b", "thigh_f", "foot_f", "shin_f", "SKIRT_f", "torso", "crown", "head", "crook_b", "crook_a", "crook_h", "up_j", "hand_j", "fore_j"],
	p = ["up_b", "fore_b", "thigh_b", "shin_b", "foot_b", "thigh_f", "shin_f", "foot_f", "torso", "head", "up_j", "fore_j"],
}
const TEX := {
	b = {up_b="b_up", fore_b="b_fore", thigh_b="b_thigh", shin_b="b_shin", foot_b="b_foot", thigh_f="b_thigh", shin_f="b_shin", foot_f="b_foot", panel="b_panel", torso="b_torso", collar="b_collar", up_j="b_jup", fore_j="b_jfore", heat="b_jheat"},
	m = {crown="m_crown", up_b="m_up", fore_b="m_fore", hand_b="m_grip", thigh_b="m_thigh", shin_b="m_shin", foot_b="m_foot", thigh_f="m_thigh", shin_f="m_shin", foot_f="m_foot", torso="m_torso", up_j="m_up", fore_j="m_fore", hand_j="m_grip", crook_h="m_crook_h", crook_a="m_crook_a", crook_b="m_crook_b"},
	p = {up_b="p_up", fore_b="p_fore", thigh_b="p_thigh", shin_b="p_shin", foot_b="p_foot", thigh_f="p_thigh", shin_f="p_shin", foot_f="p_foot", torso="p_torso", up_j="p_up", fore_j="p_fore"},
}
static var _tex := {}
static var _meta := {}

var kind := "b"
var spec: Dictionary
var facing := 1:
	set(v): facing = v; scale.x = absf(scale.y) * v
var cur := Moves.pose("")
var clip := ""
var keys: Array = []
var hits: Array = []
var f := 0.0
var speed := 1.0
var loop := "idle"
var jitter := 0.0
var parts := {}
var body := CanvasGroup.new()
var light := ShaderMaterial.new()
var glow := Sprite2D.new()
var trail_pts: Array = []
var front := 0
var torn := false
var lift := 0.0
var power := 1.0
var sway := 14.0
var sway_v := 0.0
var last_x := 0.0
var cables: Array = []
var clock := 0.0
var limp := 0.0           # 1 = the arm is overheated and dead
var cold := 0.0           # 1 = the arm runs by itself: pale machine light instead of the warm core
var thread := Color("#e236d4")   # the lit thread in his cables, a thing of hers; every Arise takes some of its colour

static func texture(n: String) -> Texture2D:
	if _meta.is_empty(): _meta = JSON.parse_string(FileAccess.get_file_as_string("res://parts/parts.json"))
	if not _tex.has(n):
		var im: Image = load("res://parts/%s.png" % n).get_image()
		im.generate_mipmaps()
		_tex[n] = ImageTexture.create_from_image(im)
	return _tex[n]

static func dress(s: Sprite2D, n: String) -> void:
	s.texture = texture(n)
	s.centered = false
	s.offset = Vector2(_meta[n][0], _meta[n][1]) * 2.0

func setup(k: String, at: float, dir: int, size := 1.0) -> Fighter:
	kind = k; spec = SPECS[k]
	light.shader = load("res://shaders/lit.gdshader"); body.material = light; body.fit_margin = 40.0; body.clear_margin = 40.0
	add_child(body)
	dress(glow, "halo"); var add := CanvasItemMaterial.new(); add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD; glow.material = add; add_child(glow); glow.visible = k != "p"
	for n in ORDER[k]:
		if n.begins_with("SKIRT"):
			var sk := Node2D.new(); sk.draw.connect(_draw_skirt.bind(sk, n.right(1))); parts["skirt_" + n.right(1)] = sk; body.add_child(sk)
			continue
		if n == "TAIL":
			var tail := Node2D.new(); tail.draw.connect(_draw_tail.bind(tail)); parts.tail = tail; body.add_child(tail)
			continue
		var s := Sprite2D.new()
		if TEX[k].has(n): dress(s, TEX[k][n])
		parts[n] = s; body.add_child(s)
	if k == "b":
		var c := Node2D.new(); c.draw.connect(_draw_cables.bind(c)); parts.cables = c
		body.add_child(c); body.move_child(c, 0)
	position = Vector2(at, 0); scale = Vector2(size, size); facing = dir; last_x = at
	apply(Moves.pose({b="READY", p="P_READY", m="M_CALM"}[k]))
	if k == "m": power = 0.0
	return self

func play(n: String, spd := 1.0) -> void:
	var c: Dictionary = Moves.CLIPS[n]
	var ks := []
	for k in c.keys: ks.append([k[0], k[1], Moves.pose(k[2], k[3])])
	play_keys(n, ks, [c.get("hit", -1), c.get("hit2", -1)], spd)

func play_keys(n: String, ks: Array, at_hits: Array, spd := 1.0) -> void:
	settle()
	clip = n; f = 0.0; speed = spd; hits = at_hits
	keys = [[0, "l", cur.duplicate()]] + ks

## Turns the travel of the finished clip into real position, with no visible jump.
func settle() -> void:
	position.x += cur.x * scale.x
	cur.x = 0.0; clip = ""
	cur.ca = wrapf(cur.ca, -180.0, 180.0)
	apply(cur)

func done() -> bool: return clip == "" or f >= keys[-1][0]

func at_frame(fr: float) -> Dictionary:
	for i in range(1, keys.size()):
		if fr <= keys[i][0]:
			var a: Array = keys[i - 1]; var b: Array = keys[i]
			var span: float = b[0] - a[0]
			var u: float = (fr - a[0]) / span
			# Long moves play on twos like drawn anime; fast ones stay on ones. Travel is always smooth.
			var held := u if span <= 6.0 else minf(floorf((fr - a[0]) / 2.0) * 2.0 / span, 1.0)
			if fr >= b[0]: held = 1.0
			var e := Moves.ease_of(b[1], held); var smooth := Moves.ease_of(b[1], u)
			var o := {}
			for k in b[2]:
				var v: Variant = b[2][k]
				if v is float or v is Vector2: o[k] = lerp(a[2][k], v, smooth if k in ["x", "y", "r"] else e)
				else: o[k] = v
			return o
	return keys[-1][2].duplicate()

func tick() -> void:
	clock += 1.0
	if clip != "":
		var before := f
		f += speed
		var p := at_frame(f)
		if p.trail != "":
			for i in range(1, 9):
				var q := at_frame(lerpf(before, f, i / 8.0))
				var tx: Transform2D = global_transform * solve(q)["tip_" + p.trail]
				trail_pts.append([tx.origin, clock + i / 8.0, tx * (INNER.get(p.trail, Vector2(0, -62)) as Vector2)])
		apply(p)
		for i in hits.size():
			if hits[i] > before and hits[i] <= f: hit.emit(clip, i)
		if f >= keys[-1][0]:
			settle()
	elif loop != "":
		apply(call("_" + loop))
	while trail_pts.size() > 0 and clock - trail_pts[0][1] > 5.0: trail_pts.pop_front()
	_secondary()

func _idle() -> Dictionary:
	var s := sin(floorf(clock / 5.0) * 5.0 * 0.075)
	if kind == "m": return Moves.pose("M_CALM", {t=2.0 + 1.2 * s, h=-1.5 * s, ja=Vector2(-43 - s, 0.85), ba=Vector2(29 + 2 * s, 0.61)})
	if kind == "p": return Moves.pose("P_READY", {t=4.0 + 2.5 * s, ba=Vector2(-26 - 4 * s, -46), ja=Vector2(-6 + 4 * s, -56)})
	return Moves.pose("READY", {t=14.0 + 2.0 * s, h=4.0 - 2.0 * s, ba=Vector2(-50 + 4 * s, -84 - 3 * s), ja=Vector2(36 - 3 * s, -62 + 4 * s), ft=Vector2(-38 - 2 * s, 44 + 4 * s), heat=0.45 + 0.15 * s})

func _fight() -> Dictionary:
	var s := sin(floorf(clock / 4.0) * 4.0 * 0.085)
	return Moves.pose("M_FIGHT", {t=12.0 + 2.0 * s, h=2.0 - 2.0 * s, ja=Vector2(-58 - 3 * s, 0.7), ca=44.0 + 4.0 * s})

## Guard up: the crook stands between them, she breathes behind it.
func _ward() -> Dictionary:
	var s := sin(floorf(clock / 4.0) * 4.0 * 0.1)
	return Moves.pose("M_FIGHT", {t=2.0 + 1.5 * s, h=6.0, ja=Vector2(-74 - 2 * s, 0.74), ca=6.0 + 2.0 * s, g1=-155.0, g2=20.0, bt=Vector2(24, 26), ft=Vector2(-40, 44)})

func _wild() -> Dictionary:
	var s := sin(floorf(clock / 3.0) * 3.0 * 0.15)
	return Moves.pose("M_WILD", {t=34.0 + 4.0 * s, h=6.0 - 6.0 * s, ba=Vector2(-62 - 7 * s, 0.8 + 0.06 * s), ca=-112.0 + 5.0 * s})

func _jump() -> Dictionary: return Moves.pose("VAULT", {y=lift, ja=Vector2(-110, -40), h=0.0})

func _dive() -> Dictionary: return Moves.pose("VAULT", {y=lift, t=34.0, h=6.0, ja=Vector2(-28, -6), ba=Vector2(120, -30), bt=Vector2(40, 60), ft=Vector2(-50, 90), fist=0, heat=0.9, mood="shout"})

func _greet() -> Dictionary:
	var s := sin(floorf(clock / 4.0) * 4.0 * 0.2)
	return Moves.pose("P_READY", {mood="happy", ba=Vector2(-150 + 18 * s, -20), ja=Vector2(6, -14), h=4.0 * s})

func _walk() -> Dictionary:
	var a := floorf(clock / 2.0) * 2.0 * TAU / (64.0 if kind == "m" else 40.0)
	if kind == "m":
		# A slow, straight-backed walk. The crook lands with every second step.
		var up := maxf(0.0, cos(a))
		return Moves.pose("M_CALM", {t=3.0 + 1.5 * sin(a * 2.0), h=-2.0, bt=Vector2(-4.0 + 24.0 * sin(a), 6.0 + 40.0 * maxf(0.0, -cos(a))), ft=Vector2(-4.0 - 24.0 * sin(a), 6.0 + 40.0 * up),
			bf=maxf(0.0, 24.0 * sin(a)), ff=maxf(0.0, -24.0 * sin(a)), ja=Vector2(-46.0 + 10.0 * sin(a), 0.84 - 0.12 * up), ca=2.0 + 9.0 * sin(a), ba=Vector2(29, 0.61)})
	return Moves.pose("P_READY", {t=9.0 + 3.0 * sin(a * 2.0), h=3.0 * sin(a * 2.0), bt=Vector2(2.0 + 30.0 * sin(a), 8.0 + 40.0 * maxf(0.0, -cos(a))), ft=Vector2(2.0 - 30.0 * sin(a), 8.0 + 40.0 * maxf(0.0, cos(a))),
		ba=Vector2(-20.0 - 26.0 * sin(a), -46), ja=Vector2(-6.0 + 26.0 * sin(a), -50)})

func _stand() -> Dictionary:
	var s := sin(floorf(clock / 6.0) * 6.0 * 0.06)
	return Moves.pose("NEUTRAL", {t=11.0 + 1.5 * s, ja=Vector2(-12 - 2 * s, -24)})

func _run() -> Dictionary:
	var a := floorf(clock / 2.0) * 2.0 * TAU / 26.0
	var fa := 2.0 - 54.0 * sin(a); var fb := 24.0 + 70.0 * maxf(0.0, cos(a))
	var ba := 2.0 + 54.0 * sin(a); var bb := 24.0 + 70.0 * maxf(0.0, -cos(a))
	return Moves.pose("COIL", {t=32.0, h=-6.0, y=-16.0 * absf(sin(a)), ft=Vector2(fa, fb), bt=Vector2(ba, bb), ff=clampf(fa + fb, -10, 70) * 0.6, bf=clampf(ba + bb, -10, 70) * 0.6,
		ba=Vector2(-46.0 * sin(a), -86), ja=Vector2(64 + 6 * sin(a * 2.0), -28), heat=0.5})

static func _x(deg: float, at: Vector2) -> Transform2D: return Transform2D(deg_to_rad(deg), at)
static func _v(x: float, y: float, deg: float) -> Vector2: return Vector2(x, y).rotated(deg_to_rad(deg))

func solve(p: Dictionary) -> Dictionary:
	var o := {}
	var low := 0.0
	for s in ["b", "f"]:
		var g: Vector2 = p[s + "t"]; var ft: float = p[s + "f"]
		var knee := _v(0, spec.th, g.x); var ank := knee + _v(0, spec.sh, g.x + g.y)
		o["thigh_" + s] = _x(g.x, Vector2.ZERO); o["shin_" + s] = _x(g.x + g.y, knee); o["foot_" + s] = _x(ft, ank)
		low = maxf(low, ank.y + maxf(_v(spec.sole.x, spec.get("drop", 31.0), ft).y, _v(spec.sole.y, spec.get("drop", 31.0), ft).y))
	if kind == "m": _hold(p, o, low)
	else: for s in ["b", "j"]:
		var g: Vector2 = p[s + "a"]
		var sh: Vector2 = spec["arm_" + s].rotated(deg_to_rad(p.t))
		var el := sh + _v(0, spec["up_" + s], g.x); var wr := el + _v(0, spec["fo_" + s], g.x + g.y)
		o["up_" + s] = _x(g.x, sh); o["fore_" + s] = _x(g.x + g.y, el); o["hand_" + s] = _x(g.x + g.y, wr)
		o["tip_" + ("fist" if s == "b" else "jfist")] = _x(g.x + g.y, wr + _v(0, spec["tip_" + s], g.x + g.y))
	var neck: Vector2 = spec.neck.rotated(deg_to_rad(p.t))
	o.torso = _x(p.t, Vector2.ZERO); o.head = _x(p.h, neck); o.collar = _x(p.t * 0.6, neck)
	o.panel = _x(p.t * 0.4 + p.ft.x * 0.25 + (sway - 14.0) * 0.12, Vector2.ZERO); o.tail = _x(p.t * 0.4, Vector2.ZERO)
	if kind == "m":
		o.head = o.head * Transform2D(0.0, Vector2(0.86, 0.86), 0.0, Vector2.ZERO)
		o.crown = o.head * Transform2D(deg_to_rad(floorf(clock / 3.0) * 0.8), Vector2(0.8, 0.8), 0.0, Vector2(-10, -82))
		o.skirt_b = _x(p.t * 0.35, Vector2.ZERO); o.skirt_f = o.skirt_b
		o.tip_kick = o["foot_" + ("b" if p.kf == 0 else "f")] * _x(0, Vector2(60, 14))
	o.heat = o.fore_j; o.core = (o.torso * _x(0, Vector2(12, -98))) if kind == "m" else (o.fore_j * _x(0, Vector2(2, 45)))
	var hip := Transform2D(deg_to_rad(p.r), Vector2(p.sx if absf(p.sx) > 0.07 else 0.07, p.sy), 0.0, Vector2(p.x, lerpf(-low * p.sy, spec.get("hip", -210.0), p.air) + p.y))
	for k in o: o[k] = hip * o[k]
	return o

## Two hands on one crook. ja = (direction, reach 0..1) of the near hand from its shoulder; the elbow is solved.
## The crook sits in that hand at grip g1 with angle ca, and the far hand slides to the nearest point it can hold.
func _hold(q: Dictionary, o: Dictionary, low: float) -> void:
	var p := q.duplicate(); p.g1 = q.g1 * STAFF; p.g2 = q.g2 * STAFF
	var full: float = spec.up_j + spec.fo_j
	var sj: Vector2 = spec.arm_j.rotated(deg_to_rad(p.t)); var sb: Vector2 = spec.arm_b.rotated(deg_to_rad(p.t))
	var hj := sj + _v(0, full * clampf(p.ja.y, 0.2, 0.995), p.ja.x)
	# On the ground the crook may scrape the snow but never sink into it.
	if p.air < 0.5 and absf(p.r) < 1.0:
		for _i in 40:
			var hook := maxf(_v(134.0 * p.cf, -304.0 - p.g1, p.ca).y, maxf(_v(75.0 * p.cf, -384.0 - p.g1, p.ca).y, _v(0, -358.0 - p.g1, p.ca).y))
			var iron := _v(0, 254.0 - p.g1, p.ca).y
			if hj.y + hook > low + 16.0: p.ca -= 1.5 * signf(sin(deg_to_rad(p.ca)))
			elif hj.y + iron > low + 6.0 and cos(deg_to_rad(p.ca)) > 0.0: p.g1 += 4.0
			else: break
	var axis := _v(0, 1, p.ca); var mid := hj - axis * float(p.g1)
	var along: float = (sb - mid).dot(axis); var off := ((sb - mid) - axis * along).length()
	var room := sqrt(maxf(full * full * 0.98 - off * off, 0.0))
	var g2 := clampf(clampf(p.g2, along - room, along + room), -224.0, 232.0)
	if absf(g2 - p.g1) < 44.0: g2 = p.g1 + (44.0 if g2 >= p.g1 else -44.0)
	var hb := (mid + axis * g2).lerp(sb + _v(0, full * clampf(p.ba.y, 0.2, 0.995), p.ba.x), p.fr)
	for a in [["j", sj, hj, p.ca], ["b", sb, hb, null]]:
		var d: Vector2 = a[2] - a[1]; var l := clampf(d.length(), 30.0, full - 0.5); var u: float = spec.up_j; var w: float = spec.fo_j
		var base := atan2(-d.x, d.y) + acos(clampf((u * u + l * l - w * w) / (2.0 * u * l), -1.0, 1.0))
		var el: Vector2 = a[1] + Vector2(0, u).rotated(base); var lo := atan2(-(a[2].x - el.x), a[2].y - el.y)
		var wr := el + Vector2(0, w).rotated(lo)
		o["up_" + a[0]] = Transform2D(base, a[1]); o["fore_" + a[0]] = Transform2D(lo, el)
		o["hand_" + a[0]] = Transform2D(deg_to_rad(p.ca) if a[0] == "j" or p.fr < 0.5 else lo, wr)
	o.tip_fist = o.hand_b; o.tip_jfist = o.hand_j
	var ck := Transform2D(deg_to_rad(p.ca), mid) * Transform2D(0.0, Vector2(p.cf, 1.0) * STAFF, 0.0, Vector2.ZERO)
	o.crook_a = ck; o.crook_b = ck; o.crook_h = ck * _x(0, Vector2(0, -255))
	o.tip_hook = ck * _x(0, Vector2(130, -400)); o.tip_foot = ck * _x(0, Vector2(0, 280))

func apply(p: Dictionary) -> void:
	if limp > 0.01:      # the dead arm only hangs and swings
		p = p.duplicate(); p.ja = p.ja.lerp(Vector2(-p.r + (sway - 14.0) * 0.6 + 4.0 * sin(clock * 0.09), -5.0), limp); p.heat = p.heat * (1.0 - limp); p.fist = 0
	cur = p
	var o := solve(p)
	glow.transform = o.core * Transform2D(0.0, Vector2(0.5, 0.5), 0.0, Vector2.ZERO)
	for n in parts:
		if n == "cables": continue
		var half := 0.5 if parts[n] is Sprite2D else 1.0
		parts[n].transform = o[n] * Transform2D(0.0, Vector2(half, half), 0.0, Vector2.ZERO)
	if kind == "b":
		dress(parts.hand_b, "b_hand_" + p.hs); dress(parts.hand_j, "b_jhand%d" % p.fist); dress(parts.head, "b_head_" + p.mood)
		parts.heat.modulate.a = p.heat
		glow.modulate = Color(1.0, 0.5, 0.12, p.heat * p.heat * 0.45).lerp(Color(0.45, 0.85, 1.0, 0.75), cold)
		if front != p.front:
			front = p.front
			for n in ["up_b", "fore_b", "hand_b"]: body.move_child(parts[n], -1 if front else 1 + ["up_b", "fore_b", "hand_b"].find(n))
	elif kind == "m":
		dress(parts.head, "m_head_" + p.mood); dress(parts.hand_b, "m_grip" if p.fr < 0.5 else "m_hand")
		glow.modulate = Color(1.0, 0.1, 0.2, power * (0.26 + 0.08 * sin(clock * 0.2)))
	else:
		dress(parts.head, "p_head_" + p.mood)

## The point of her staff nearest to a point in the world.
func staff_near(at: Vector2, p: Dictionary) -> Vector2:
	var k: Transform2D = global_transform * (solve(p).crook_a as Transform2D)
	return Geometry2D.get_closest_point_to_segment(at, k * Vector2(0, -400), k * Vector2(0, 280))

func core_at() -> Vector2: return glow.global_position
func tip(which := "jfist") -> Vector2: return global_transform * solve(cur)["tip_" + which].origin
func head_top() -> Vector2: return global_transform * (solve(cur).head * Vector2(0, -92 if kind == "p" else -120))
func chest() -> Vector2: return global_transform * (solve(cur).torso * Vector2(0, -90))

## Moves a pose so that the claw touches a point in the world.
func reach(p: Dictionary, target: Vector2) -> Dictionary:
	p.x = 0.0; p.y = 0.0
	var d: Vector2 = global_transform.affine_inverse() * target - solve(p).tip_jfist.origin
	p.x = d.x; p.y = d.y
	return p

## Bends the near arm so that the claw reaches a point in the world. bend: 1 or -1, which way the elbow goes.
func aim(p: Dictionary, target: Vector2, bend := 1.0) -> Dictionary:
	var hip: Transform2D = (solve(p).torso as Transform2D) * _x(-p.t, Vector2.ZERO)
	var sh: Vector2 = (spec.arm_j as Vector2).rotated(deg_to_rad(p.t))
	var d: Vector2 = (global_transform * hip).affine_inverse() * target - sh
	var u: float = spec.up_j; var w: float = spec.fo_j + spec.tip_j
	var l := clampf(d.length(), absf(u - w) + 3.0, u + w - 2.0)
	var base := atan2(-d.x, d.y) + bend * acos(clampf((u * u + l * l - w * w) / (2.0 * u * l), -1.0, 1.0))
	var el := sh + Vector2(0, u).rotated(base); var to := sh + d.normalized() * l
	var a := rad_to_deg(base); var b := rad_to_deg(atan2(-(to.x - el.x), to.y - el.y)) - a
	p.ja = Vector2(p.ja.x + wrapf(a - p.ja.x, -180.0, 180.0), wrapf(b, -180.0, 180.0))
	return p

func _secondary() -> void:
	var gx: float = position.x + cur.x * scale.x
	var v := (gx - last_x) * facing; last_x = gx
	sway_v = (sway_v + (14.0 + clampf(v * 2.4, -30, 90) + absf(cur.t) * 0.5 - sway) * 0.16) * 0.74
	sway += sway_v
	if kind == "m": parts.skirt_b.queue_redraw(); parts.skirt_f.queue_redraw()
	if kind != "b": return
	parts.tail.queue_redraw()
	var root: Vector2 = global_transform * (solve(cur).collar * Vector2(-26, 0))
	if cables.is_empty() or cables[0][0][0].distance_to(root) > 700.0:
		cables = []
		for c in 2:
			var a := []
			for i in 11: a.append([root + Vector2(-14.0 * i * facing, 4.0 * i), root + Vector2(-14.0 * i * facing, 4.0 * i)])
			cables.append(a.map(func(q): return q))
	for c in 2:
		var a: Array = cables[c]
		if a[0][0].distance_to(root) > 700.0: for q in a: q[0] = root; q[1] = root
		for i in range(1, a.size()):
			var q: Vector2 = a[i][0]
			var wind := Vector2(-facing * (0.9 + 0.7 * sin(clock * 0.13 + i * 0.6 + c * 1.7)), 0.75 + 0.5 * sin(clock * 0.21 + i * 0.8 + c))
			a[i][0] = q + (q - a[i][1]) * 0.86 + wind; a[i][1] = q
		a[0][0] = root + Vector2(0, c * 9.0)
		for _k in 5:
			for i in range(1, a.size()):
				var d: Vector2 = a[i][0] - a[i - 1][0]; var L := (15.0 - c * 3.0) * absf(scale.y)
				var fix: Vector2 = d.normalized() * (d.length() - L)
				if i == 1: a[i][0] -= fix
				else: a[i][0] -= fix * 0.5; a[i - 1][0] += fix * 0.5
			a[0][0] = root + Vector2(0, c * 9.0)
		for i in a.size(): a[i][0].y = minf(a[i][0].y, global_position.y + 4.0)
	parts.cables.queue_redraw()

func _draw_cables(n: Node2D) -> void:
	for a in cables:
		var pts := PackedVector2Array()
		for q in a: pts.append(n.get_global_transform().affine_inverse() * q[0])
		n.draw_polyline(pts, Color("#10141d"), 17.0, true)
		n.draw_polyline(pts, thread, 2.5, true)
		var e := pts[-1]; var d := (pts[-1] - pts[-2]).normalized(); var s := d.orthogonal()
		var plug := PackedVector2Array([e - d * 5 - s * 11, e + d * 14 - s * 11, e + d * 14 + s * 11, e - d * 5 + s * 11])
		n.draw_colored_polygon(plug, Color("#7b87a0"))
		plug.append(plug[0]); n.draw_polyline(plug, Color("#10141d"), 3.5, true)

## Matron's coat: the painted panel is bent row by row so that it lags, lifts and ripples.
func _draw_skirt(n: Node2D, which: String) -> void:
	var name_ := "m_skirt_%s%s" % [which, "_torn" if torn else ""]
	var t := texture(name_); var o := Vector2(_meta[name_][0], _meta[name_][1]); var sz := t.get_size() * 0.5
	var lift := (sway - 14.0) * (0.95 if which == "b" else 0.75); var rows := 12
	var at := func(u: float, v: float) -> Vector2:
		var k := pow(v, 1.4)
		return o + Vector2(sz.x * u - lift * k * 1.5 + 13.0 * k * sin(clock * 0.11 - v * 3.4 + (1.2 if which == "b" else 0.0)), sz.y * v - absf(lift) * k * 0.62)
	for r in rows:
		var a := float(r) / rows; var b := float(r + 1) / rows
		n.draw_polygon(PackedVector2Array([at.call(0.0, a), at.call(1.0, a), at.call(1.0, b), at.call(0.0, b)]), PackedColorArray([Color.WHITE]),
			PackedVector2Array([Vector2(0, a), Vector2(1, a), Vector2(1, b), Vector2(0, b)]), t)

## Second phase: sleeves gone, coat in rags, core showing.
func tear() -> void:
	torn = true; loop = "wild"; power = 1.0
	for n in ["torso", "up_b", "fore_b", "up_j", "fore_j"]: dress(parts[n], TEX.m[n] + "_torn")

func _draw_tail(n: Node2D) -> void:
	var b := -sway; var s := absf(sway)
	var g := func(x: float, y: float, k: float) -> Vector2: return Vector2(x + b * k, y - s * k * 0.32)
	var p := PackedVector2Array([Vector2(6, -6), Vector2(-36, -6)])
	var c1: Vector2 = g.call(-46.0, 75.0, 0.4); var e1: Vector2 = g.call(-58.0, 156.0, 1.0)
	for i in range(1, 9): p.append(Vector2(-36, -6).bezier_interpolate(c1, c1, e1, i / 8.0))
	var e2: Vector2 = g.call(-26.0, 136.0, 0.9); var c2: Vector2 = g.call(-10.0, 75.0, 0.3)
	for i in range(0, 8): p.append(e2.bezier_interpolate(c2, c2, Vector2(6, -6), i / 8.0))
	n.draw_colored_polygon(p, Color("#1a2640"))
	p.append(p[0]); n.draw_polyline(p, Color("#10141d"), 4.0, true)
	var l := PackedVector2Array([g.call(-52.0, 142.0, 0.97), g.call(-28.0, 126.0, 0.87)])
	n.draw_polyline(l, Color("#10141d"), 7.0, true); n.draw_polyline(l, Color("#2af0c0"), 3.0, true)
