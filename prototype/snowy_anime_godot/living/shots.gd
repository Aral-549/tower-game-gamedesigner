extends CanvasLayer
## The big moments as full-screen paintings that move like drawings. Contract: contracts/opening_v1.md, "Painted shots".
## A painting that is missing is simply skipped: play() returns false and the story goes on.
const Hud := preload("res://living/heat_hud.gd")
const DIR := "res://living/shots/"
const FADE := 0.38
## heart = where the light is in the picture; from/to = [zoom, sideways, up]
const SHOTS := {
	"radiator": {"secs": 4.6, "heart": Vector2(0.56, 0.62), "from": [1.04, 0.018, 0.0], "to": [1.14, -0.012, 0.0]},
	"slot": {"secs": 3.6, "heart": Vector2(0.50, 0.48), "from": [1.08, -0.012, 0.0], "to": [1.18, 0.012, 0.0]},
	"lit": {"secs": 6.0, "heart": Vector2(0.836, 0.46), "from": [1.08, -0.011, 0.0], "to": [1.18, 0.011, 0.0]},
	"city": {"secs": 6.0, "heart": Vector2(0.58, 0.42), "from": [1.20, -0.012, 0.060], "to": [1.12, 0.012, -0.040]},
	# the view of "city" again, now with the lamps of the streets he has warmed
	"warm": {"secs": 9.0, "base": "city", "heart": Vector2(0.735, 0.775), "from": [1.42, 0.0, 0.0], "to": [1.06, 0.0, 0.0]},
	"radio": {"secs": 6.5, "heart": Vector2(0.742, 0.54), "from": [1.09, 0.018, 0.0], "to": [1.22, -0.012, 0.0]},
}

var g
var on := false
var id := ""
var t := 0.0
var left := -1.0                   # seconds of the fade out, < 0 = not leaving
var r: ColorRect
var m: ShaderMaterial
var c: Control

func setup(game) -> void:
	g = game
	layer = 8
	visible = false
	r = ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m = ShaderMaterial.new()
	m.shader = preload("res://living/shot.gdshader")
	r.material = m
	add_child(r)
	c = Control.new()
	c.scale = Vector2.ONE * Hud.BIG
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(_draw)
	add_child(c)

func has(nm: String) -> bool:
	if SHOTS[nm].has("base") and not (ResourceLoader.exists(DIR + nm + ".jpg") and has(SHOTS[nm]["base"])):
		return false
	return ResourceLoader.exists(DIR + nm + ".jpg") or (ResourceLoader.exists(DIR + nm + "_back.jpg") and ResourceLoader.exists(DIR + nm + "_cut.png"))

func play(nm: String) -> bool:
	if not has(nm):
		g._log({"stage": "shot_missing", "shot": nm})
		return false
	var cut := ResourceLoader.exists(DIR + nm + "_cut.png")
	var base: String = SHOTS[nm].get("base", nm)
	var tx: Texture2D = load(DIR + base + ("_back.jpg" if cut else ".jpg"))
	m.set_shader_parameter("lit", load(DIR + nm + ".jpg") if base != nm else null)
	m.set_shader_parameter("layer", 1.0 if cut else 0.0)
	m.set_shader_parameter("cut", load(DIR + nm + "_cut.png") if cut else null)
	m.set_shader_parameter("pic", tx)
	m.set_shader_parameter("pic_aspect", float(tx.get_width()) / tx.get_height())
	var deep := ResourceLoader.exists(DIR + nm + "_near.png")
	m.set_shader_parameter("deep", 1.0 if deep else 0.0)
	m.set_shader_parameter("near", load(DIR + nm + "_near.png") if deep else null)
	m.set_shader_parameter("heart", SHOTS[nm]["heart"])
	id = nm
	t = 0.0
	left = -1.0
	on = true
	g.room_view.set_process(false)      # nobody walks behind the painting
	g.player.vel = Vector3.ZERO
	_show()
	visible = true
	g._log({"stage": "shot", "shot": nm})
	return true

func stop() -> void:
	if on:
		g.room_view.set_process(true)
	on = false
	visible = false

func _input(ev: InputEvent) -> void:
	if not on or g.title or g.menu.open or g.menu.busy:
		return
	if ev is InputEventKey and ev.keycode in [KEY_ESCAPE, KEY_M, KEY_F] or g.keys.menu_key(ev):
		return
	if ev is InputEventKey or ev is InputEventMouseButton or ev is InputEventJoypadButton:
		get_viewport().set_input_as_handled()
		if ev.is_pressed() and not ev.is_echo() and t > FADE and left < 0.0:
			left = FADE
			g._log({"stage": "shot_skipped", "shot": id, "at": snappedf(t, 0.1)})

func frame(dt: float) -> void:
	if not on:
		return
	t += dt
	if left < 0.0 and t > SHOTS[id]["secs"] - FADE and (id != "radio" or not _speaking() or t > 14.0):
		left = FADE
	if left >= 0.0:
		left -= dt
		if left < 0.0:
			stop()
			return
	_show()

func _show() -> void:
	var s: Dictionary = SHOTS[id]
	var u := clampf(t / s["secs"], 0.0, 1.0)
	var calm: bool = g.menu.set_["calm"]
	var e := 0.5 if calm else u
	var vs := c.get_viewport_rect().size
	c.size = vs / Hud.BIG
	var tens: float = floorf(t * 12.0) / 12.0
	var p := {"view_aspect": vs.x / maxf(vs.y, 1.0), "zoom": lerpf(s["from"][0], s["to"][0], e),
		"pan": Vector2(lerpf(s["from"][1], s["to"][1], e), lerpf(s["from"][2], s["to"][2], e)), "beat": tens, "now": t,
		"glow": 1.0, "cold": 0.0, "frost": 0.0, "snow": 0.0, "sway": 0.0, "lamp_on": 0.0,
		"fire": Vector4(), "point": Vector3(), "cone": Vector4(), "wind": Vector4(), "steam": Vector3(), "breath": Vector3(), "wave": Vector4(),
		"show": smoothstep(0.0, FADE, t) * (1.0 if left < 0.0 else smoothstep(0.0, FADE, left))}
	match id:
		"radiator":
			var out := smoothstep(0.9, 2.9, tens)
			p["glow"] = 1.0 - out
			p["cold"] = out
			p["frost"] = smoothstep(2.0, 4.4, t)
		"slot":
			p["cold"] = 0.75
			p["glow"] = 0.35
			p["frost"] = 0.45
			p["sway"] = 1.0
			p["lamp_on"] = 1.0
			p["wind"] = Vector4(0.50, 0.42, 0.12, 0.26)      # the torn wires
			p["lamp"] = Vector2(lerpf(0.22, 0.60, smoothstep(0.2, 2.4, t)), 0.42 + 0.03 * sin(t * 2.0))
		"lit":
			p["glow"] = smoothstep(0.7, 2.1, floorf(t * 12.0) / 12.0)
			p["cold"] = 0.7 * (1.0 - p["glow"])
			p["snow"] = 0.8
			p["fire"] = Vector4(0.836, 0.458, 0.027, 0.20)
			p["wind"] = Vector4(0.465, 0.20, 0.085, 0.17)
			p["steam"] = Vector3(0.80, 0.18, 0.5 * p["glow"])
			p["breath"] = Vector3(0.515, 0.235, fposmod(t * 0.42 + 0.35, 1.0))
		"city":
			p["snow"] = 1.0
			p["glow"] = 0.1              # the city has no lamps, except the one he lit
			p["point"] = Vector3(0.735, 0.775, smoothstep(0.5, 1.5, t))
		"warm":
			var slow := smoothstep(0.0, 1.0, u)
			p["zoom"] = 1.2 if calm else lerpf(s["from"][0], s["to"][0], slow)
			p["snow"] = 1.0
			p["glow"] = 1.0
			p["point"] = Vector3(0.735, 0.775, smoothstep(0.1, 0.8, t))
			p["wave"] = Vector4(0.735, 0.775, 1.75 * smoothstep(0.8, 6.6, t), 1.0)
		"radio":
			p["snow"] = 0.7
			p["glow"] = 0.25 + 0.55 * smoothstep(0.3, 0.9, t) + 0.35 * _voice()
			p["cone"] = Vector4(0.742, 0.54, 0.165, 0.075 * _voice())
	for k in p:
		m.set_shader_parameter(k, p[k])
	c.queue_redraw()

## her words are on the screen or still to come
func _speaking() -> bool:
	return (g.ui.queue + ([g.ui.now] if g.ui.now != null else [])).any(func(q): return q.get("who", "") == "Radio")

## how loud she is right now: soft swells while the words are on the screen
func _voice() -> float:
	if g.ui.now == null or g.ui.now.get("who", "") != "Radio":
		return 0.12
	var b := floorf(t * 12.0) / 12.0
	return clampf(0.45 + 0.35 * sin(b * 9.0) + 0.25 * sin(b * 5.3 + 1.0), 0.0, 1.0)

## where a near place of the painting is on the screen now
func _place(p: Vector2) -> Vector2:
	var heart: Vector2 = SHOTS[id]["heart"]
	var va: float = c.size.x / maxf(c.size.y, 1.0)
	var pa: float = m.get_shader_parameter("pic_aspect")
	var k := Vector2(1.0, pa / va) if va > pa else Vector2(va / pa, 1.0)
	var z: float = m.get_shader_parameter("zoom")
	var q: Vector2 = heart + (p - m.get_shader_parameter("pan") - heart) * z * (1.0 + 0.5 * (z - 1.0))
	return ((q - Vector2(0.5, 0.5)) / k + Vector2(0.5, 0.5)) * c.size

func _draw() -> void:
	var a: float = m.get_shader_parameter("show")
	if id == "city":
		_floor_name(a, "FLOOR 1", "The Frozen City", 1.5)
	elif id == "warm":
		_floor_name(a, "RUST BROOKLYN", "%d of 6 districts warm" % maxi(g.heaters.warm_t.size(), 1), 4.6)
	elif id == "radio":
		_waves(a)
	elif id == "lit":
		_sparks(a)

## a name, brushed on with two strokes
func _floor_name(a: float, big: String, small: String, from: float) -> void:
	var title: Font = g.play.hud.title
	var text: Font = g.play.hud.text
	var k := clampf(minf(c.size.x / 1460.0, c.size.y / 823.0), 0.6, 1.2)
	var one := 1.0 - pow(1.0 - clampf((t - from) / 0.5, 0.0, 1.0), 3.0)
	if one <= 0.0:
		return
	var o := Vector2(90.0 * k, c.size.y - 210.0 * k)
	Hud.stroke(c, Rect2(o, Vector2(title.get_string_size(big, HORIZONTAL_ALIGNMENT_LEFT, -1, 112).x + 90.0, 120) * k), Color(Hud.INK, 0.92 * a), 21, one)
	c.draw_string(title, o + Vector2(34, 96) * k, big, HORIZONTAL_ALIGNMENT_LEFT, -1, int(112 * k), Color(Hud.PAPER, a * smoothstep(from + 0.2, from + 0.6, t)))
	var two := 1.0 - pow(1.0 - clampf((t - from - 0.6) / 0.4, 0.0, 1.0), 3.0)
	if two > 0.0:
		Hud.stroke(c, Rect2(o + Vector2(20, 128) * k, Vector2(text.get_string_size(small, HORIZONTAL_ALIGNMENT_LEFT, -1, 42).x + 56.0, 52) * k), Color(Hud.EMBER, a), 23, two)
		c.draw_string(text, o + Vector2(44, 167) * k, small, HORIZONTAL_ALIGNMENT_LEFT, -1, int(42 * k), Color(Hud.INK, a * smoothstep(from + 0.7, from + 1.1, t)))

## the voice: ragged brush arcs leave the radio, one new drawing 12 times a second
func _waves(a: float) -> void:
	var o := _place(SHOTS[id]["heart"])
	var rng := RandomNumberGenerator.new()
	for k in 3:
		var u := fposmod(t * 0.42 + k / 3.0, 1.0)
		var rad := c.size.y * (0.20 + 0.34 * u)
		rng.seed = int(t * 12.0) * 7 + k
		for side in [0.0, PI]:
			var pts := PackedVector2Array()
			for j in 15:
				pts.append(o + Vector2.from_angle(side - 0.52 + 1.04 * j / 14.0) * (rad + rng.randf_range(-3.0, 3.0)))
			c.draw_polyline(pts, Color(Hud.EMBER, 0.75 * a * _voice() * sin(u * PI)), 4.0 + 7.0 * (1.0 - u), true)

func _sparks(a: float) -> void:
	var o := _place(Vector2(0.836, 0.62))
	var tens := floorf(t * 12.0) / 12.0
	for k in 26:
		var h := fposmod(k * 0.618, 1.0)
		var u := fposmod(tens * (0.25 + 0.2 * h) + h * 3.0, 1.0)
		var p := o + Vector2((h - 0.5) * 240.0 + 40.0 * sin(u * 5.0 + k), 30.0 - u * c.size.y * 0.5)
		c.draw_circle(p, 3.6 * (1.0 - u), Color(1.0, 0.72, 0.32, a * smoothstep(1.0, 1.9, t) * sin(u * PI)))
