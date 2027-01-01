extends CanvasLayer
## Draws Heat: a heater coil that glows hotter with the chain, embers that fly into it, a brushed line for big moments.
## Shows itself only when something changes. Contract: contracts/city_play_v1.md, "HUD".
const STAY := 4.0
const BIG := 1.75                 # the game draws 2560 wide; sizes below are for about 1460
const FLY := 0.55                  # seconds an ember needs to the coil
const INK := Color(0.035, 0.04, 0.075)
const PAPER := Color(0.96, 0.92, 0.84)
const EMBER := Color(1.0, 0.60, 0.20)
const COLD := Color(0.36, 0.42, 0.52)

var g
var c: Control
var title: Font
var text: Font
var shown := 0.0                   # the number on the screen, counts up to `heat`
var heat := 0
var seen := 0.0                    # seconds it still stays
var alpha := 0.0
var glow := 0.0
var bump := 0.0
var chain := 0
var left := 0.0
var embers: Array = []             # {a, b, t, bend, size}
var pops: Array = []               # {text, at, t}
var banner := {"text": "", "sub": "", "t": 9.0}

func setup(game, start: int) -> void:
	g = game
	layer = 4
	heat = start
	shown = start
	text = _font("BarlowCondensed-Medium.ttf")
	var v := FontVariation.new()
	v.base_font = _font("BigShoulders.ttf")
	v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 800}
	title = v
	c = Control.new()
	c.scale = Vector2.ONE * BIG
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(_draw)
	add_child(c)
	if start > 0:
		seen = STAY

func clear() -> void:
	heat = 0
	shown = 0.0
	seen = 0.0
	embers.clear()
	pops.clear()
	banner["t"] = 9.0

static func _font(nm: String) -> Font:
	var f := FontFile.new()
	return f if f.load_dynamic_font("res://living/font/" + nm) == OK else ThemeDB.fallback_font

func _coil_at() -> Vector2:
	return Vector2(44.0, c.size.y - 62.0)

func _on_screen(at: Vector3) -> Vector2:
	var s: Vector2 = c.size * 0.5
	if not g.cam.is_position_behind(at):
		s = g.cam.unproject_position(at) / BIG
	return s.clamp(Vector2(80, 120), c.size - Vector2(80, 160))

func gain(n: int, total: int, at: Vector3, big := "") -> void:
	heat = total
	seen = STAY
	var from := _on_screen(at)
	pops.append({"text": "+%d" % n, "at": from, "t": 0.0})
	if pops.size() > 6:
		pops.pop_front()
	var count := clampi(4 + n / 12, 4, 14)
	for k in count:
		if embers.size() > 60:
			break
		embers.append({"a": from + Vector2.from_angle(TAU * k / count) * randf_range(20.0, 70.0), "t": -0.025 * k,
			"bend": randf_range(-130.0, 130.0), "size": randf_range(3.0, 6.5)})
	if big != "":
		say(big, "+%d Heat" % n)

func say(line: String, sub := "") -> void:
	banner = {"text": line, "sub": sub, "t": 0.0}

func frame(dt: float, chain_now: int, chain_left: float) -> void:
	visible = not g.duel.active
	c.size = c.get_viewport_rect().size / BIG
	chain = chain_now
	left = chain_left
	seen = STAY if chain > 0 else seen - dt
	alpha = move_toward(alpha, 1.0 if seen > 0.0 or not embers.is_empty() else 0.0, dt * (6.0 if seen > 0.0 else 1.6))
	glow = lerpf(glow, chain / 5.0, 1.0 - exp(-dt * 6.0))
	bump = maxf(bump - dt * 4.5, 0.0)
	banner["t"] += dt
	for e in embers:
		e["t"] += dt / FLY
	var n := embers.size()
	embers = embers.filter(func(e): return e["t"] < 1.0)
	if embers.size() < n:
		bump = 1.0
	if embers.is_empty() or embers.size() < n:      # the number moves when heat arrives, not before
		shown = lerpf(shown, heat, 1.0 - exp(-dt * 14.0)) if not embers.is_empty() else move_toward(lerpf(shown, heat, 1.0 - exp(-dt * 10.0)), heat, dt * 20.0)
	for p in pops:
		p["t"] += dt / 0.9
	pops = pops.filter(func(p): return p["t"] < 1.0)
	if alpha > 0.0 or banner["t"] < 2.6 or not pops.is_empty():
		c.queue_redraw()
		c.visible = true
	else:
		c.visible = false

# ================================================================= drawing
## a stroke of a wide brush: ragged ends, slightly wavy edges; same seed = same stroke. part 0..1 = how far it is painted
static func stroke(on: CanvasItem, r: Rect2, col: Color, sd: int, part := 1.0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var top := PackedVector2Array()
	var low := PackedVector2Array()
	var n := 22
	var w := r.size.x * part
	for k in n + 1:
		var x := r.position.x + w * k / n
		top.append(Vector2(x, r.position.y + rng.randf_range(-2.0, 2.5)))
		low.append(Vector2(x, r.end.y + rng.randf_range(-2.5, 2.0)))
	low.reverse()
	on.draw_colored_polygon(top + low, col)
	var hairs := maxi(7, int(r.size.y / 5.5)) if r.size.y > 64.0 else 7
	for k in hairs:                      # bristles at both ends
		var y := lerpf(r.position.y + 3.0, r.end.y - 3.0, k / (hairs - 1.0))
		var h := r.size.y / (hairs + 2.0) * (rng.randf_range(0.5, 1.25) if hairs > 7 else 1.0)
		on.draw_line(Vector2(r.position.x + 1.0, y), Vector2(r.position.x - rng.randf_range(4.0, 26.0), y + 1.0), col, h)
		on.draw_line(Vector2(r.position.x + w - 1.0, y), Vector2(r.position.x + w + rng.randf_range(4.0, 34.0), y - 1.0), col, h)

func brush(r: Rect2, col: Color, sd: int, part := 1.0) -> void:
	stroke(c, r, col, sd, part)

static func hot(k: float) -> Color:
	return COLD.lerp(Color(0.85, 0.25, 0.08), smoothstep(0.0, 0.35, k)).lerp(EMBER, smoothstep(0.3, 0.7, k)).lerp(Color(1.0, 0.88, 0.62), smoothstep(0.75, 1.0, k))

func _draw() -> void:
	if alpha > 0.0:
		_gauge()
	for p in pops:
		var t: float = p["t"]
		var s := 1.0 + 0.5 * exp(-t * 14.0)
		var col := Color(PAPER, 1.0 - smoothstep(0.55, 1.0, t))
		_words(title, p["text"], p["at"] - Vector2(0, 46.0 * (1.0 - pow(1.0 - t, 3.0))), int(40 * s), col, true)
	var to := _coil_at() + Vector2(64, 10)
	for e in embers:
		var t := clampf(e["t"], 0.0, 1.0)
		t = t * t * (3.0 - 2.0 * t)
		var mid: Vector2 = (e["a"] + to) * 0.5 + (to - e["a"]).orthogonal().normalized() * e["bend"]
		var q: Vector2 = e["a"].lerp(mid, t).lerp(mid.lerp(to, t), t)
		c.draw_circle(q, e["size"] * 2.1, Color(EMBER, 0.20))
		c.draw_circle(q, e["size"] * (1.0 - 0.4 * t), Color(1.0, 0.80, 0.48))
	if banner["t"] < 2.6:
		_banner()

func _gauge() -> void:
	var o := _coil_at()
	var num := str(int(round(shown)))
	var nw := title.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, 42).x
	brush(Rect2(o + Vector2(-14, -22), Vector2(170.0 + nw + (64.0 if chain > 1 else 0.0), 62)), Color(INK, 0.84 * alpha), 5)
	# the coil: nine loops of wire; the chain heats it from the left, the time left cools the last loop
	var loops := 9
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var steps := loops * 12
	for k in steps + 1:
		var u := float(k) / steps
		var a := u * loops * TAU
		pts.append(o + Vector2(u * 112.0 + 9.0 * sin(a), 9.0 - 15.0 * cos(a)))
		var lit := clampf((glow * (0.55 + 0.45 * left) - u) * 5.0 + 0.5, 0.0, 1.0) if chain > 0 else 0.0
		cols.append(Color(hot(lit * (0.45 + 0.55 * glow) + 0.35 * bump * (1.0 - u)), alpha))
	if glow > 0.02:
		c.draw_polyline(pts, Color(EMBER, 0.16 * glow * alpha), 13.0, true)
	c.draw_polyline_colors(pts, cols, 4.2, true)
	_words(title, num, o + Vector2(136, 25), 42 + int(5 * bump), Color(PAPER, alpha))
	if chain > 1:
		_words(title, "x%d" % chain, o + Vector2(148 + nw + 8, 25), 42, Color(EMBER, alpha))

func _banner() -> void:
	var t: float = banner["t"]
	var a := 1.0 - smoothstep(2.1, 2.6, t)
	var w := maxf(title.get_string_size(banner["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, 84).x + 130.0, 380.0)
	var r := Rect2(Vector2((c.size.x - w) * 0.5, c.size.y * 0.17), Vector2(w, 104))
	var part := 1.0 - pow(1.0 - clampf(t / 0.32, 0.0, 1.0), 3.0)
	brush(r, Color(INK, 0.90 * a), 11, maxf(part, 0.02))
	var on := smoothstep(0.16, 0.34, t) * a
	_words(title, banner["text"], r.position + Vector2(w * 0.5, 80), 84, Color(PAPER, on), true)
	if banner["sub"] != "":
		_words(text, banner["sub"], r.position + Vector2(w * 0.5, 142), 32, Color(EMBER, smoothstep(0.45, 0.65, t) * a), true)

## outlined text on a baseline
func _words(f: Font, s: String, at: Vector2, size: int, col: Color, middle := false) -> void:
	if middle:
		at.x -= f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * 0.5
	c.draw_string_outline(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, Color(INK, col.a * col.a))
	c.draw_string(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
