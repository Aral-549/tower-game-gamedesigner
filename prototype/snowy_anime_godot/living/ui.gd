extends CanvasLayer
## Everything the game tells the player while playing: goal, key prompts, spoken lines, gifts, place names, the key list.
## Contract: contracts/opening_v1.md, "In-game UI". Points and the heat coil stay in heat_hud.gd.
## The old text labels are kept as the source of words: their text and place are read, this draws them.
const Hud := preload("res://living/heat_hud.gd")
const INK := Hud.INK
const PAPER := Hud.PAPER
const EMBER := Hud.EMBER
const KEYS := ["W", "A", "S", "D", "E", "C", "F", "H", "J", "K", "L", "M", "P", "R", "WASD", "Shift", "Space", "Ctrl", "Esc", "Tab", "Enter", "Backspace"]
const GIFTS := {
	"striker": ["The striker", "Lights a dead heater. Kneel down next to one."],
	"radio": ["Her radio", "Your mentor's. Only noise, so far."],
	"key": ["The car key", "Calls your car, wherever you stand."],
}
const GOAL_T := 6.0

var g
var c: Control
var title: Font
var text: Font
var queue: Array = []              # {who, text} or {gift}: one after another, none is lost
var now = null
var t := 0.0
var goal := ""
var goal_n := ""                   # "1 of 4"
var goal_t := 99.0
var goal_a := 0.0
var place := ""
var place_t := 99.0
var place_seen := {}
var look_t := 0.0
var clock := 0.0
var card := 0.0                    # the key list, 0..1
var card_on := false
var strip: Array = []              # keys taught right now
var strip_t := 0.0
var spot := {}                     # a prompt somebody else asks for: {text, at}
var used: Array = []               # rectangles already taken in this frame

func setup(game) -> void:
	g = game
	layer = 9                          # over the painted shots too: the radio speaks there
	title = g.play.hud.title
	text = g.play.hud.text
	c = Control.new()
	c.scale = Vector2.ONE * Hud.BIG
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(_draw)
	add_child(c)
	for l in [g.prompt, g.hint, g.fly.finder, g.room_view.prompt]:
		l.self_modulate.a = 0.0
	for l in [g.fly.speed_label, g.duel.line]:
		l.add_theme_font_override("font", title if l == g.fly.speed_label else text)
		l.add_theme_font_size_override("font_size", 64 if l == g.fly.speed_label else 48)

# ================================================================= asking for things
func say(who: String, words: String) -> void:
	queue.append({"who": who, "text": words})

func gift(id: String) -> void:
	queue.append({"gift": id})

func idle() -> bool:
	return now == null and queue.is_empty()

func set_goal(words: String, count := "") -> void:
	if words == goal and count == goal_n:
		return
	goal = words
	goal_n = count
	goal_t = 0.0
	g._log({"stage": "goal", "text": words, "count": count})

## keys in the form "WASD walk    Shift run", shown low on the screen for a while, each set once in a game
func teach(id: String, words: String, secs := 8.0) -> void:
	if g.play.data["taught"].has(id):
		return
	g.play.data["taught"].append(id)
	g.play.touch()
	strip = parse(words)
	strip_t = secs

func clear() -> void:
	queue.clear()
	now = null
	goal = ""
	goal_n = ""
	goal_t = 99.0
	place_t = 99.0
	place = ""
	place_seen.clear()
	strip_t = 0.0
	card_on = false
	spot = {}

func _unhandled_key_input(ev: InputEvent) -> void:
	_pressed(ev)

func _unhandled_input(ev: InputEvent) -> void:      # mouse and controller
	if not ev is InputEventKey:
		_pressed(ev)

func _pressed(ev: InputEvent) -> void:
	if g.title or ev is InputEventMouse and not ev is InputEventMouseButton or ev is InputEventJoypadMotion or not ev.is_pressed() or ev.is_echo():
		return
	if g.keys.hit(ev, "help"):
		card_on = not card_on
	elif card_on:
		card_on = false
	if now != null and now.has("gift") and t > 0.5 and t < 2.7:
		t = 2.7                         # any key shortens a gift card, and still does its own work

## "E  Get out        Space  Lift off" -> [["E", "Get out"], ["Space", "Lift off"]]; no key -> ["", words]
static func parse(s: String) -> Array:
	var out := []
	for part in s.split("    ", false):
		var left := ""
		var words: PackedStringArray = part.strip_edges().split(" ", false)
		while words.size() > 1 and KEYS.has(words[0]):
			left += (" " if left != "" else "") + words[0]
			words.remove_at(0)
		if not words.is_empty():
			out.append([left, " ".join(words)])
	return out

# ================================================================= each frame
func frame(dt: float) -> void:
	visible = not g.title
	c.size = c.get_viewport_rect().size / Hud.BIG
	clock += dt
	t += dt
	strip_t -= dt
	if now != null and t > _long(now):
		now = null
	if now == null and not queue.is_empty() and visible and not (g.shots.on and queue[0].has("gift")):
		now = queue.pop_front()
		t = 0.0
		if now.has("gift"):
			g.sound.play("run", -12.0, 0.0)
	goal_t += dt
	var want: bool = goal != "" and not g.duel.active and (goal_t < GOAL_T or g.missions.on != "" or g.keys.held("goal"))
	goal_a = move_toward(goal_a, 1.0 if want else 0.0, dt * 4.0)
	card = move_toward(card, 1.0 if card_on else 0.0, dt * 6.0)
	_places(dt)
	c.queue_redraw()

static func _long(q: Dictionary) -> float:
	return 3.2 if q.has("gift") else clampf(1.5 + q["text"].length() * 0.052, 2.0, 5.0)

func _places(dt: float) -> void:
	place_t += dt
	look_t -= dt
	if look_t > 0.0 or g.in_room or g.duel.active or g.story.early():
		return
	look_t = 0.5
	var p: Vector3 = g.player.position
	var a := CityWorld.area_at(p.x, p.z)
	if a == place:
		return
	place = a
	if clock - place_seen.get(a, -99.0) > 60.0:
		place_t = 0.0
	place_seen[a] = clock

# ================================================================= drawing, 1460 wide at 16:9
func _w(f: Font, s: String, size: int) -> float:
	return f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

func _put(f: Font, s: String, p: Vector2, size: int, col: Color) -> void:
	c.draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color(INK, col.a * col.a))
	c.draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

func _key_w(s: String) -> float:
	s = g.keys.say(s)
	return maxf(_w(text, s, 25) + 16.0, 34.0)

func _key(s: String, p: Vector2, a: float) -> float:
	return _key_on(c, s, p, a)

func _key_on(c: Control, s: String, p: Vector2, a := 1.0) -> float:      # the same key on somebody else's picture
	var w := _key_w(s)
	s = g.keys.say(s)
	c.draw_rect(Rect2(p, Vector2(w, 34)), Color(PAPER, a))
	c.draw_rect(Rect2(p + Vector2(0, 31), Vector2(w, 5)), Color(0.62, 0.56, 0.48, a))      # the key's lower edge
	c.draw_string(text, p + Vector2((w - _w(text, s, 25)) * 0.5, 25.5), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Color(INK, a))
	return w

## keys and words in one row, its middle at `mid`; stays inside the window
func _row(parts: Array, mid: Vector2, a: float, size := 30) -> void:
	var w := 0.0
	for q in parts:
		w += (_key_w(q[0]) + 10.0 if q[0] != "" else 0.0) + _w(text, q[1], size) + 26.0
	w -= 26.0
	var x := clampf(mid.x - w * 0.5, 34.0, maxf(c.size.x - w - 34.0, 34.0))
	var y := clampf(mid.y, 40.0, c.size.y - 40.0)
	if x < 290.0 and y > c.size.y - 120.0 and g.play.hud.alpha > 0.0:      # the heat coil is there
		y = c.size.y - 120.0
	used.append(Rect2(x - 20, y - 24, w + 40, 48))
	Hud.stroke(c, Rect2(x - 14, y - 22, w + 28, 44), Color(INK, 0.80 * a), 31)
	for q in parts:
		if q[0] != "":
			x += _key(q[0], Vector2(x, y - 18), a) + 10.0
		_put(text, q[1], Vector2(x, y + 10), size, Color(PAPER, a))
		x += _w(text, q[1], size) + 26.0

func _draw() -> void:
	used.clear()
	if g.shots.on:                     # a painting shows nothing but what is said
		if now != null and now.has("text"):
			_line(now)
		return
	if not g.duel.active:
		_prompts()
		if goal_a > 0.0:
			_goal()
		if place_t < 3.0:
			_place()
	if strip_t > 0.0 and not strip.is_empty():
		_row(strip, Vector2(c.size.x * 0.5, c.size.y - 42.0), clampf(strip_t / 0.5, 0.0, 1.0), 27)
	if now != null and not g.duel.active:
		if now.has("gift"):
			_gift(now["gift"])
		else:
			_line(now)
	if card > 0.0:
		_card()

func _prompts() -> void:
	if not spot.is_empty():
		_row(parse(spot["text"]), spot["at"] / Hud.BIG, 1.0)
	elif g.in_room:
		var l: Label = g.room_view.prompt
		if l.text != "" and not g.room_view.busy:
			_row(parse(l.text), (l.position + Vector2(60, 22)) / Hud.BIG, 1.0)
	if g.in_room:
		return
	for l in [g.prompt, g.fly.finder]:
		if l == g.fly.finder and (strip_t > 0.0 or g.missions.offer != "" or not g.story.has_key()):
			continue                     # one thing at a time on the lower edge, and no car before its key
		if l == g.fly.finder and place_t < 3.0 and (l.position.y + l.size.y * 0.5) / Hud.BIG < 170.0:
			continue                     # the district's name is up there just now
		if l.text != "" and l.visible:
			_row(parse(l.text), (l.position + l.size * 0.5) / Hud.BIG, 1.0 if l == g.prompt else 0.85, 30 if l == g.prompt else 25)

func _goal() -> void:
	var a := goal_a
	var w := _w(title, goal, 40)
	var wn := _w(title, goal_n, 40) + 18.0 if goal_n != "" else 0.0
	var on := 1.0 - pow(1.0 - clampf(goal_t / 0.3, 0.0, 1.0), 3.0)
	Hud.stroke(c, Rect2(34, 28, w + wn + 32, 54), Color(INK, 0.84 * a), 33, maxf(on, 0.05))
	_put(title, goal, Vector2(50, 70), 40, Color(PAPER, a * on))
	if goal_n != "":
		_put(title, goal_n, Vector2(50 + w + 18, 70), 40, Color(EMBER, a * on))

func _place() -> void:
	if g.play.hud.banner["t"] < 2.6:
		return
	var a := smoothstep(0.0, 0.35, place_t) * (1.0 - smoothstep(2.3, 3.0, place_t))
	var s: String = g.heaters.NAMES.get(place, "")
	var w := _w(title, s, 60)
	var p := Vector2((c.size.x - w) * 0.5, 118)
	_put(title, s, p, 60, Color(PAPER, a))
	c.draw_line(p + Vector2(w * 0.5 * (1.0 - a), 16), p + Vector2(w * (0.5 + 0.5 * a), 16), Color(EMBER, a), 3.0)

func _line(q: Dictionary) -> void:
	var long := _long(q)
	var a := smoothstep(0.0, 0.16, t) * (1.0 - smoothstep(long - 0.25, long, t))
	var who: String = q["who"]
	var all: String = q["text"]
	var rows := _wrap(all, 34, minf(c.size.x - 160.0, 900.0))
	var wn := _w(title, who, 32) + 20.0 if who != "" else 0.0
	var w := 0.0
	for r in rows:
		w = maxf(w, _w(text, r, 34))
	var high := 46.0 + 40.0 * (rows.size() - 1)
	var box := Rect2((c.size.x - w - wn) * 0.5 - 22.0, c.size.y - 176.0 - high, w + wn + 44.0, high + 14.0)
	for k in 6:                          # never over a key prompt
		for u in used:
			if u.intersects(box):
				box.position.y = u.position.y - box.size.y - 12.0
	Hud.stroke(c, box, Color(INK, 0.86 * a), 35, clampf(t / 0.18, 0.1, 1.0))
	if who != "":
		_put(title, who, box.position + Vector2(22, 42), 32, Color(EMBER, a))
	var left := int(t * 48.0)            # the words are written quickly, letter by letter
	for k in rows.size():
		_put(text, rows[k].left(left), box.position + Vector2(22 + wn, 42 + 40 * k), 34, Color(PAPER, a))
		left = maxi(left - rows[k].length(), 0)

func _wrap(s: String, size: int, wide: float) -> Array:
	var out := [""]
	for word in s.split(" "):
		var more: String = word if out[-1] == "" else out[-1] + " " + word
		if _w(text, more, size) > wide and out[-1] != "":
			out.append(word)
		else:
			out[-1] = more
	return out

func _gift(id: String) -> void:
	var inn := 1.0 - pow(1.0 - clampf(t / 0.32, 0.0, 1.0), 3.0)
	var a := 1.0 - smoothstep(2.85, 3.2, t)
	var wide := maxf(_w(title, GIFTS[id][0], 64), _w(text, GIFTS[id][1], 31)) + 250.0
	var o := Vector2((c.size.x - wide) * 0.5, c.size.y * 0.36 - 20.0 * (1.0 - inn))
	Hud.stroke(c, Rect2(o, Vector2(wide, 170)), Color(INK, 0.92 * a), 37, maxf(inn, 0.04))
	var on := smoothstep(0.14, 0.34, t) * a
	c.draw_circle(o + Vector2(106, 85), 62.0, Color(EMBER, 0.13 * on))
	c.draw_set_transform(o + Vector2(106, 85), 0.0, Vector2.ONE * (1.0 + 0.25 * exp(-t * 9.0)))
	_thing(id, on)
	c.draw_set_transform(Vector2.ZERO)
	_put(title, GIFTS[id][0], o + Vector2(200, 82), 64, Color(PAPER, on))
	_put(text, GIFTS[id][1], o + Vector2(202, 126), 31, Color(EMBER, on))

func _poly(pts: Array, col: Color, line := 3.0) -> void:
	var p := PackedVector2Array(pts)
	c.draw_colored_polygon(p, col)
	p.append(p[0])
	c.draw_polyline(p, Color(0.02, 0.02, 0.04, col.a), line, true)

## small ink-and-colour drawings of what is given
func _thing(id: String, a: float) -> void:
	var iron := Color(0.30, 0.33, 0.42, a)
	var copper := Color(0.80, 0.42, 0.18, a)
	var hot := Color(1.0, 0.80, 0.42, a)
	match id:
		"striker":
			_poly([Vector2(-40, 34), Vector2(-28, 46), Vector2(8, 10), Vector2(-4, -2)], copper)
			for k in 3:
				c.draw_line(Vector2(-33 + 10 * k, 25 - 10 * k), Vector2(-20 + 10 * k, 38 - 10 * k), Color(0.02, 0.02, 0.04, a), 3.0)
			_poly([Vector2(-8, -6), Vector2(12, 14), Vector2(24, 2), Vector2(4, -18)], iron)
			c.draw_line(Vector2(14, -8), Vector2(27, -21), Color(0.75, 0.80, 0.90, a), 6.0)
			for k in 7:
				var d := Vector2.from_angle(-0.78 + (k - 3) * 0.42)
				c.draw_line(Vector2(30, -24) + d * 7.0, Vector2(30, -24) + d * (20.0 if k % 2 == 1 else 13.0), hot, 3.0)
		"radio":
			c.draw_line(Vector2(24, -24), Vector2(44, -52), Color(0.70, 0.75, 0.85, a), 4.0)
			_poly([Vector2(-44, -24), Vector2(40, -24), Vector2(44, 34), Vector2(-40, 34)], iron)
			c.draw_circle(Vector2(-16, 6), 18.0, Color(0.02, 0.02, 0.04, a))
			for k in 4:
				c.draw_line(Vector2(-30, -3 + 6 * k), Vector2(-2, -3 + 6 * k), Color(0.45, 0.50, 0.60, a), 2.0)
			_poly([Vector2(10, -12), Vector2(34, -12), Vector2(35, 4), Vector2(11, 4)], hot, 2.0)
			c.draw_line(Vector2(21, 3), Vector2(27, -10), Color(0.6, 0.1, 0.05, a), 2.5)
			c.draw_circle(Vector2(22, 19), 7.0, copper)
		"key":
			c.draw_arc(Vector2(-22, 20), 17.0, 0, TAU, 28, Color(0.02, 0.02, 0.04, a), 14.0, true)
			c.draw_arc(Vector2(-22, 20), 17.0, 0, TAU, 28, copper, 8.0, true)
			_poly([Vector2(-14, 2), Vector2(-4, 12), Vector2(44, -36), Vector2(34, -46)], copper)
			_poly([Vector2(20, -10), Vector2(30, 0), Vector2(36, -6), Vector2(27, -17)], copper)
			_poly([Vector2(32, -22), Vector2(41, -13), Vector2(47, -19), Vector2(39, -28)], copper)

func _card() -> void:
	var l := parse(g.hint.text)
	l.append(["H", "this list"])
	var n := ceili(l.size() / 2.0)
	var o := Vector2(c.size.x * 0.5 - 330.0, c.size.y * 0.5 - 30.0 * n - 60.0)
	Hud.stroke(c, Rect2(o, Vector2(660, 60 * n + 110)), Color(INK, 0.93 * card), 39, maxf(card, 0.05))
	_put(title, "Keys", o + Vector2(34, 70), 56, Color(PAPER, card))
	for k in l.size():
		var p := o + Vector2(36 + 330 * (k / n), 96 + 58 * (k % n))
		var w := _key(l[k][0], p, card) if l[k][0] != "" else 0.0
		_put(text, l[k][1].capitalize() if l[k][1].length() < 1 else l[k][1], p + Vector2(w + 14, 27), 30, Color(PAPER, card))
