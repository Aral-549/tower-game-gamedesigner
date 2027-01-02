extends CanvasLayer
## "Still here": the day they met, six good years, the goodbye. Grey rough version: plain shapes, real controls, timing and text.
## Contract: contracts/still_here_v1.md. The city stands still behind it as on the start screen (g.title stays true).
## Her face is never drawn: she is a hood and a back in every picture.
const Hud := preload("res://living/heat_hud.gd")
const Menu := preload("res://living/menu.gd")
const INK := Hud.INK
const PAPER := Hud.PAPER
const EMBER := Hud.EMBER
const WORDS := "res://living/still.json"
enum {NONE, WALK, CREEP, TAP, QUIET, GRAB, NAME, YEARS, GOODBYE, DOOR, DONE}
const HER := Vector2(0.0, 36.0)     # where she sits: metres across, metres into the picture
const SPOT := Vector2(0.62, 35.45)  # where he stands to tap her: his left hand, his only one, is towards her
const CREEP_AT := 12.0              # metres from her: the picture starts to close in
const REACH := 1.35
const TAPS := [0.42, 0.82]          # when the hand comes down
const TAP_LONG := 1.1
const LENS := 900.0
const SKY := Color(0.060, 0.068, 0.090)
const FAR := Color(0.130, 0.145, 0.180)
const NEAR := Color(0.285, 0.305, 0.350)
const COAT := Color(0.080, 0.088, 0.115)
const RIM := Color(0.47, 0.51, 0.59)
const SKIN := Color(0.60, 0.58, 0.56)

var g
var able := false                   # false in checks and tests
var on := false
var over := false                   # handed over to the workshop, the ink is coming
var c: Control
var words := {"grab": "", "goodbye": "", "later": ""}
var b := NONE
var bt := 0.0                       # seconds in this beat
var clock := 0.0
var key_used := "none"
var pos := Vector2.ZERO
var vel := Vector2.ZERO
var stride := 0.0
var feet := 0
var moved := false
var prints: Array = []
var tap_t := 99.0                   # since T, >= TAP_LONG = hand is down
var tap_n := 0                      # taps heard of this press
var tap_near := false
var taps := 0                       # finished pairs in this beat
var back_t := 99.0                  # her answer
var back_n := 0
var e_at := -9.0
var want_e := false
var reach := -1.0                   # since he reaches for the battery
var cam := Vector3(0, 1.9, -7.0)
var close := false                  # calm camera: already cut to the near picture
var veil := 0.0                     # black over everything
var moment := 0
var mt := 0.0
var did := -1.0                     # when the action of this moment or of the goodbye was done
var left_at := -1.0
var flakes: Array = []
var drifts: Array = []

func setup(game) -> void:
	g = game
	layer = 12
	able = g.args.has("still") or (g.play.keep and get_tree().current_scene == g and not g.args.has("story"))
	c = Control.new()
	c.scale = Vector2.ONE * Hud.BIG
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(_draw)
	add_child(c)
	visible = false
	read_words(WORDS)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for k in 130:
		flakes.append([rng.randf(), rng.randf(), rng.randf_range(0.35, 1.0)])
	for k in 150:
		drifts.append([rng.randf_range(-16.0, 16.0), rng.randf_range(-2.0, 60.0), rng.randf_range(0.3, 1.5)])
	g._log({"stage": "still", "able": able, "beat": g.play.data["still"]})

## a missing or broken file means silence, never a crash
func read_words(path: String) -> void:
	for k in words:
		words[k] = ""
	var js := JSON.new()
	if not FileAccess.file_exists(path) or js.parse(FileAccess.get_file_as_string(path)) != OK or not js.data is Dictionary:
		g._log({"stage": "still", "words_missing": path})
		return
	for k in words:
		if js.data.get(k) is String:
			words[k] = js.data[k].strip_edges()

func wanted() -> bool:
	return able and g.play.data["still"] < DONE

func indoors() -> bool:
	return b >= YEARS

# ================================================================= beats
func begin() -> void:
	on = true
	over = false
	visible = true
	prints.clear()
	g.sound.hush = 0.0
	b = NONE
	_to(maxi(int(g.play.data["still"]), WALK))

func stop() -> void:
	on = false
	visible = false
	b = NONE
	g.sound.hush = 0.0

## asked for in the pause menu
func skip() -> void:
	if on and not over:
		key_used = "skip"
		_to(DONE)

## a beat is saved when it is reached; each one can be started on its own
func _to(n: int) -> void:
	if b != NONE:
		g._log({"stage": "still", "beat": b, "secs": snappedf(bt, 0.1), "key": key_used})
	var fresh := b == NONE
	b = n
	bt = 0.0
	key_used = "none"
	taps = 0
	did = -1.0
	left_at = -1.0
	if n != QUIET:
		want_e = false
	g.play.data["still"] = n
	g.play.save()
	if n == DONE:
		over = true
		g.menu.to_home()
		return
	if fresh:
		tap_t = 99.0
		back_t = 99.0
		reach = -1.0
		vel = Vector2.ZERO
		moved = n > WALK
		pos = Vector2(0.9, 0.0) if n == WALK else Vector2(0.7, HER.y - CREEP_AT) if n == CREEP else SPOT
		close = n > CREEP
		veil = 1.0
		_camera(99.0)
	if n in [NAME, YEARS, GOODBYE]:
		veil = 1.0
		tap_t = 99.0
		back_t = 99.0
	moment = 0
	mt = 0.0
	g.sound.hush = 1.0 if n == GRAB else 0.0

func _process(dt: float) -> void:
	if not on:
		return
	dt = minf(dt, 0.05)
	c.size = c.get_viewport_rect().size / Hud.BIG
	clock += dt
	c.queue_redraw()
	if over or g.menu.busy:             # the ink is over it, or the start key is still down
		return
	bt += dt
	_hands(dt)
	var dark := false                   # the picture closes before the next one
	match b:
		WALK, CREEP, TAP:
			_walk(dt)
			var d := pos.distance_to(HER)
			if b == WALK and d < CREEP_AT:
				_to(CREEP)
			elif b == CREEP and d < REACH:
				_to(TAP)
			elif b == TAP and taps > 0:
				_to(QUIET)
		QUIET:
			pos = SPOT
			if reach < 0.0 and bt > 2.0 and want_e:
				reach = 0.0
				key_used = "E"
			if reach >= 0.0:
				reach += dt
			if reach > 0.8 or (reach < 0.0 and bt > 8.0):
				_to(GRAB)
		GRAB:
			reach = maxf(reach, 0.8)
			if bt > 2.3:
				g.sound.hush = 0.0
			dark = bt > 4.0
			if bt > 4.4:
				_to(NAME)
		NAME:
			dark = bt > 3.8
			if bt > 4.2:
				_to(YEARS)
		YEARS:
			mt += dt
			if did < 0.0 and mt > 12.4:     # nobody is kept waiting here
				_act("none")
			if did >= 0.0 and back_t > 90.0 and mt > did + 1.7:
				back_t = 0.0
				back_n = 0
			dark = did >= 0.0 and mt > did + 5.7
			if did >= 0.0 and mt > did + 6.1:
				if moment == 2:
					_to(GOODBYE)
				else:
					moment += 1
					mt = 0.0
					did = -1.0
					back_t = 99.0
					tap_t = 99.0
					veil = 1.0
		GOODBYE:
			if taps > 0 and did < 0.0:
				did = bt
			if did < 0.0 and bt > _asked() + 10.0 and tap_t > TAP_LONG:
				g._log({"stage": "still", "note": "no tap"})
				_to(DOOR)
			elif did >= 0.0 and bt > did + 7.0:
				_to(DOOR)
		DOOR:
			if bt > 7.6:
				_to(DONE)
	veil = move_toward(veil, 1.0 if dark else 0.0, dt / (0.38 if dark else 0.6))
	_camera(dt)

## in the goodbye: when T is offered, after she has spoken
func _asked() -> float:
	return 1.5 + (_long(words["goodbye"]) if words["goodbye"] != "" else 1.5)

static func _long(s: String) -> float:
	return clampf(2.2 + s.length() * 0.062, 2.6, 8.0)

func _hands(dt: float) -> void:
	if tap_t < TAP_LONG:
		tap_t += dt
		while tap_n < 2 and tap_t >= TAPS[tap_n]:
			tap_n += 1
			g.sound.play("body", -20.0, 0.03, 1.5)
		if tap_t >= TAP_LONG and (b != TAP or tap_near):
			taps += 1
		if tap_t >= TAP_LONG:
			tap_t = 99.0
	if back_t < TAP_LONG:
		back_t += dt
		while back_n < 2 and back_t >= TAPS[back_n]:
			back_n += 1
			g.sound.play("body", -19.0, 0.03, 1.2)
		if back_t >= TAP_LONG:
			back_t = 50.0                  # answered

func _tap() -> void:
	if tap_t < TAP_LONG:
		return
	tap_t = 0.0
	tap_n = 0
	tap_near = b == TAP and pos.distance_to(HER) < REACH
	if b != WALK and b != CREEP:
		key_used = "T"
	want_e = tap_near and clock - e_at < 0.15

func _act(k: String) -> void:
	did = mt
	key_used = k
	if moment > 0:
		_tap()
		key_used = k

func _unhandled_key_input(ev: InputEvent) -> void:
	if not on or over or g.menu.busy or g.menu.open or not ev.is_pressed() or ev.is_echo():
		return
	get_viewport().set_input_as_handled()
	var k: int = ev.physical_keycode if ev.physical_keycode != 0 else ev.keycode
	match k:
		KEY_ESCAPE:
			g.menu.pause()
			return
		KEY_F:
			g.menu.toggle_full()
			return
		KEY_M:
			g.sound.toggle()
			return
	if b == NAME and bt > 0.5:
		key_used = OS.get_keycode_string(k)
		bt = maxf(bt, 3.8)
	elif k == KEY_T:
		if b in [WALK, CREEP, TAP]:
			_tap()
		elif b == YEARS and moment > 0 and did < 0.0 and mt > 2.4:
			_act("T")
		elif b == GOODBYE and bt > _asked():
			_tap()
	elif k == KEY_E:
		e_at = clock
		if b == QUIET or (b == TAP and tap_near and tap_t < TAP_LONG):
			want_e = true
		elif b == YEARS and moment == 0 and did < 0.0 and mt > 2.4:
			_act("E")

# ================================================================= walking in the snow
func _walk(dt: float) -> void:
	if tap_t < TAP_LONG:
		vel = Vector2.ZERO
		if tap_near:
			pos = pos.lerp(SPOT, 1.0 - exp(-dt * 11.0))
		return
	var to := Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_down", "ui_up"))
	for k in [[KEY_A, Vector2.LEFT], [KEY_D, Vector2.RIGHT], [KEY_W, Vector2.DOWN], [KEY_S, Vector2.UP]]:
		if Input.is_physical_key_pressed(k[0]):
			to += k[1]
	to = to.limit_length(1.0)
	moved = moved or to != Vector2.ZERO
	var near := smoothstep(CREEP_AT + 2.0, CREEP_AT - 3.0, pos.distance_to(HER))
	vel = vel.lerp(to * lerpf(1.45, 0.85, near), 1.0 - exp(-dt * 7.0))
	# the field turns him back softly: the further out, the less he gets on, and the wind pushes him in
	var wide := lerpf(6.0, 1.5, clampf(pos.y / HER.y, 0.0, 1.0))
	var out := Vector2(signf(pos.x) * maxf(absf(pos.x) - wide, 0.0), minf(pos.y + 1.0, 0.0))
	for a in 2:
		if out[a] != 0.0:
			if signf(vel[a]) == signf(out[a]):
				vel[a] *= 1.0 - clampf(absf(out[a]), 0.0, 1.0)
			pos[a] -= out[a] * minf(dt * 1.2, 1.0)
	pos += vel * dt
	pos.y = minf(pos.y, HER.y - 0.55)   # never in front of her
	stride += vel.length() * dt
	if int(stride / 0.42) > feet:
		feet = int(stride / 0.42)
		prints.append(pos + Vector2(0.09 if feet % 2 == 0 else -0.09, 0.0))
		if prints.size() > 120:
			prints.pop_front()
		g.sound.step(false, true)

func _calm() -> bool:
	return g.menu.set_["calm"]

func _camera(dt: float) -> void:
	if b > NAME:
		return
	var u := smoothstep(CREEP_AT, 1.2, pos.distance_to(HER))
	if _calm():                         # one soft cut instead of closing in
		var now := b > CREEP or close
		if b == CREEP and not close and pos.distance_to(HER) < 4.0:
			veil = move_toward(veil, 1.0, dt / 0.15)
			if veil >= 1.0:
				close = true
				now = true
		u = 1.0 if now else 0.0
	if b == NAME:
		cam = Vector3(0.3, 2.3, HER.y - 15.0 + (0.0 if _calm() else 0.12 * bt))
		return
	var to := Vector3(lerpf(pos.x * 0.75, 0.30, u), lerpf(1.9, 1.05, u), pos.y - lerpf(7.0, 2.45, u))
	cam = to if dt > 90.0 or _calm() else cam.lerp(to, 1.0 - exp(-dt * 3.0))

func _sky() -> float:                   # height of the horizon on the screen
	return c.size.y * 0.34

func _unit() -> float:                  # the lens belongs to the window's height, so all shapes of window show the same people
	return LENS * minf(c.size.y / 823.0, c.size.x / 900.0)

## metres -> screen; z of the answer = screen units for one metre there
func _at(x: float, h: float, z: float) -> Vector3:
	var s := _unit() / maxf(z - cam.z, 0.3)
	return Vector3(c.size.x * 0.5 + (x - cam.x) * s, _sky() + (cam.y - h) * s, s)

# ================================================================= drawing
func _draw() -> void:
	if not on:
		return
	if b <= NAME:
		_field()
	elif b == YEARS:
		_year()
	else:
		_doorway()
	if veil > 0.0:
		c.draw_rect(Rect2(Vector2.ZERO, c.size), Color(0.01, 0.012, 0.02, veil))
	if over:
		return
	_texts()

func _v(p: Vector3) -> Vector2:
	return Vector2(p.x, p.y)

func _poly(pts: Array, col: Color, rim := 0.0) -> void:
	var p := PackedVector2Array(pts)
	c.draw_colored_polygon(p, col)
	if rim > 0.0:
		p.append(p[0])
		c.draw_polyline(p, RIM, rim, true)

func _oval(at: Vector2, r: Vector2, col: Color) -> void:
	c.draw_set_transform(at, 0.0, Vector2(1.0, r.y / maxf(r.x, 0.01)))
	c.draw_circle(Vector2.ZERO, r.x, col)
	c.draw_set_transform(Vector2.ZERO)

## a limb: thick line with a rim and a hand at its end
func _limb(from: Vector2, to: Vector2, w: float, col := COAT, hand := SKIN, bend := 0.12) -> void:
	var mid := (from + to) * 0.5 + Vector2(0, from.distance_to(to) * bend)
	for q in [[RIM, w + 3.0], [col, w]]:
		c.draw_polyline(PackedVector2Array([from, mid, to]), q[0], q[1], true)
		c.draw_circle(mid, q[1] * 0.5, q[0])
	c.draw_circle(to, w * 0.58, hand)

func _snow(a: float, room := Rect2()) -> void:
	var r := room if room.has_area() else Rect2(Vector2.ZERO, c.size)
	for f in flakes:
		var p := Vector2(fposmod(f[0] + clock * 0.012 * f[2] + 0.012 * sin(clock * 0.6 + f[1] * 9.0), 1.0), fposmod(f[1] + clock * 0.055 * f[2], 1.0))
		c.draw_circle(r.position + p * r.size, 2.6 * f[2], Color(0.80, 0.84, 0.92, 0.55 * a * f[2]))

## how far the hand is down on the thing it taps, 0..1
static func _down(t: float) -> float:
	var v := 0.0
	for q in TAPS:
		v = maxf(v, 1.0 - clampf(absf(t - q) / 0.15, 0.0, 1.0))
	return v

## the quiet sign of a tap: one soft ring that opens
func _rings(at: Vector2, t: float, col := PAPER) -> void:
	for q in TAPS:
		var u: float = (t - q) / 0.55
		if u > 0.0 and u < 1.0:
			c.draw_arc(at, 8.0 + 30.0 * u, 0, TAU, 40, Color(col, 0.55 * (1.0 - u)), 2.5, true)

func _field() -> void:
	var hz := _sky()
	c.draw_rect(Rect2(0, 0, c.size.x, hz + 1.0), SKY)
	c.draw_polygon(PackedVector2Array([Vector2(0, hz), Vector2(c.size.x, hz), c.size, Vector2(0, c.size.y)]), PackedColorArray([FAR, FAR, NEAR, NEAR]))
	for d in drifts:                     # low drifts, so that walking is seen
		var p := _at(d[0], 0.0, d[1])
		if d[1] - cam.z > 0.8 and p.z > 8.0:
			_oval(_v(p), Vector2(d[2], 0.045) * p.z, Color(0.40, 0.43, 0.49, 0.40 * smoothstep(8.0, 40.0, p.z)))
	for q in prints:
		if q.y - cam.z > 0.8:
			var p := _at(q.x, 0.0, q.y)
			_oval(_v(p), Vector2(0.055, 0.022) * p.z, Color(0.13, 0.14, 0.18, 0.8))
	_her_sitting()
	_boy_snow()
	_snow(1.0)

func _shoulder() -> Vector2:            # the place on her he taps
	var p := _at(HER.x, 0.0, HER.y)
	return _v(p) + Vector2(0.20, -0.66) * p.z

func _battery() -> Vector2:
	var p := _at(HER.x, 0.0, HER.y)
	return _v(p) + Vector2(0.23, -0.27) * p.z

func _her_sitting() -> void:
	var q := _at(HER.x, 0.0, HER.y)
	var o := _v(q)
	var s := q.z
	_oval(o + Vector2(0, 0.02) * s, Vector2(0.62, 0.10) * s, Color(0.15, 0.16, 0.20))
	var rim := clampf(s * 0.010, 0.0, 3.0)
	_poly([o + Vector2(-0.44, 0.03) * s, o + Vector2(-0.36, -0.34) * s, o + Vector2(-0.24, -0.68) * s, o + Vector2(0.24, -0.68) * s, o + Vector2(0.36, -0.34) * s, o + Vector2(0.44, 0.03) * s], COAT, rim)
	_poly([o + Vector2(-0.18, -0.64) * s, o + Vector2(-0.17, -0.86) * s, o + Vector2(-0.07, -1.0) * s, o + Vector2(0.07, -1.0) * s, o + Vector2(0.17, -0.86) * s, o + Vector2(0.18, -0.64) * s], COAT.lightened(0.05), rim)
	# snow that has been falling on her for a while
	for k in [[-0.20, -0.695, 0.10], [0.17, -0.695, 0.09], [0.0, -1.005, 0.09]]:
		_oval(o + Vector2(k[0], k[1]) * s, Vector2(k[2], 0.026) * s, Color(0.66, 0.70, 0.78))
	var glow := 0.75 + 0.25 * sin(clock * 1.3)
	for k in 3:
		c.draw_circle(_battery(), (0.035 + 0.045 * k) * s, Color(EMBER, (0.55 - 0.18 * k) * glow))

func _boy_snow() -> void:
	var q := _at(pos.x, 0.0, pos.y)
	var s := q.z
	var hand := Vector2(-0.19, -0.40)
	var o := _v(q)
	var target := o + hand * s
	if tap_t < TAP_LONG and tap_near:
		var inn := smoothstep(0.0, 0.3, tap_t) * (1.0 - smoothstep(0.95, TAP_LONG, tap_t) * 0.35)
		target = target.lerp(_shoulder() + Vector2(0.03, -0.10 * (1.0 - _down(tap_t))) * s, inn)
	elif tap_t < TAP_LONG:              # nobody there: he taps the air
		target = target.lerp(o + Vector2(-0.24, -0.80 + 0.08 * _down(tap_t)) * s, smoothstep(0.0, 0.3, tap_t) * (1.0 - smoothstep(0.9, TAP_LONG, tap_t)))
	elif b == QUIET or b == GRAB:
		var wait := _shoulder() + Vector2(0.10, -0.12) * s
		target = wait.lerp(_battery() + Vector2(0.05, 0.0) * s, smoothstep(0.0, 0.8, maxf(reach, 0.0)))
	_boy(o, s, 1.0, target, sin(stride * 7.5) * clampf(vel.length(), 0.0, 1.0), true)
	if b == TAP and tap_near:
		_rings(_shoulder(), tap_t)
	if b == GRAB:                        # her hand, out of the coat, around his wrist
		var h := _at(HER.x, 0.0, HER.y)
		var shut := smoothstep(0.0, 0.14, bt)
		var wrist := target + Vector2(0.07, -0.02) * s
		var from := _v(h) + Vector2(0.24, -0.58) * h.z
		_limb(from, from.lerp(wrist, shut), 0.10 * s, COAT.lightened(0.07), SKIN.lightened(0.12), 0.28)
		for k in 3:
			c.draw_line(wrist + Vector2(-0.03 + 0.03 * k, -0.045) * s, wrist + Vector2(-0.02 + 0.03 * k, 0.05) * s, Color(SKIN.lightened(0.25), shut), 0.018 * s, true)

## from behind; o = between the feet, s = units for a metre, high = times 1.08 m; one_arm: the right sleeve hangs empty
func _boy(o: Vector2, s: float, high: float, hand: Vector2, step: float, one_arm: bool) -> void:
	var h := s * high
	var rim := clampf(s * 0.010, 0.0, 3.0)
	var bob := Vector2(0, -0.015 * absf(step)) * h
	for k in [-1, 1]:
		var lift := maxf(step * k, 0.0) * 0.07
		c.draw_line(o + Vector2(0.075 * k, -0.36) * h + bob, o + Vector2(0.08 * k, -0.02 - lift) * h, RIM, 0.10 * h + rim)
		c.draw_line(o + Vector2(0.075 * k, -0.36) * h + bob, o + Vector2(0.08 * k, -0.02 - lift) * h, COAT, 0.10 * h)
	var p := o + bob
	if one_arm:                          # flat, no hand, moves a little in the wind
		var sway := 0.03 * sin(clock * 1.7) + 0.03 * step
		_poly([p + Vector2(0.13, -0.78) * h, p + Vector2(0.19, -0.75) * h, p + Vector2(0.235 + sway, -0.47) * h, p + Vector2(0.175 + sway, -0.46) * h], COAT.lightened(0.10), rim)
	else:
		_limb(p + Vector2(0.15, -0.74) * h, p + Vector2(0.21, -0.38) * h, 0.065 * h, Color(0.32, 0.30, 0.30), Color(0.55, 0.42, 0.30), 0.0)
	_poly([p + Vector2(-0.14, -0.80) * h, p + Vector2(0.14, -0.80) * h, p + Vector2(0.20, -0.28) * h, p + Vector2(-0.20, -0.28) * h], COAT, rim)
	_limb(p + Vector2(-0.14, -0.74) * h, hand, 0.075 * h)
	c.draw_circle(p + Vector2(0, -0.93) * h, 0.125 * h + rim, RIM)
	c.draw_circle(p + Vector2(0, -0.93) * h, 0.125 * h, COAT.lightened(0.03))
	_poly([p + Vector2(-0.14, -0.79) * h, p + Vector2(0.14, -0.79) * h, p + Vector2(0.11, -0.85) * h, p + Vector2(-0.11, -0.85) * h], Color(0.34, 0.20, 0.17))

# ----------------------------------------------------------------- rooms: fixed pictures, middle of the window = 0,0
func _mid() -> Transform2D:
	var s := minf(c.size.y / 823.0, c.size.x / 1100.0)
	return Transform2D(0.0, Vector2(s, s), 0.0, c.size * 0.5)

## screen place of a point in a fixed picture
func _on(p: Vector2) -> Vector2:
	return _mid() * p

func _line(a: Vector2, z: Vector2, col: Color, w: float) -> void:
	c.draw_line(_on(a), _on(z), col, w * _mid().get_scale().x, true)

func _shape(pts: Array, col: Color, rim := 2.5) -> void:
	_poly(pts.map(func(p): return _on(p)), col, rim)

func _ball(at: Vector2, r: float, col: Color, rim := 2.5) -> void:
	var s := _mid().get_scale().x
	if rim > 0.0:
		c.draw_circle(_on(at), r * s + rim, RIM)
	c.draw_circle(_on(at), r * s, col)

func _arm(from: Vector2, to: Vector2, w: float, col := COAT, hand := SKIN, bend := 0.12) -> void:
	_limb(_on(from), _on(to), w * _mid().get_scale().x, col, hand, bend)

## she from behind, at the left front of the table: a hood and shoulders
func _her_back(o: Vector2) -> void:
	_shape([o + Vector2(-190, 420), o + Vector2(-165, 60), o + Vector2(-85, -10), o + Vector2(85, -10), o + Vector2(165, 60), o + Vector2(190, 420)], COAT.lightened(0.04), 3.0)
	_shape([o + Vector2(-88, 15), o + Vector2(-90, -95), o + Vector2(-48, -165), o + Vector2(48, -165), o + Vector2(90, -95), o + Vector2(88, 15)], COAT.lightened(0.09), 3.0)

func _year() -> void:
	var u := mt - did if did >= 0.0 else -1.0       # since the action
	var ans := back_t if back_t < TAP_LONG else 99.0
	if moment == 2:
		_night(u, ans)
		return
	c.draw_rect(Rect2(Vector2.ZERO, c.size), Color(0.095, 0.092, 0.105))
	_ball(Vector2(120, -250), 150, Color(EMBER, 0.05), 0.0)
	_ball(Vector2(120, -250), 70, Color(EMBER, 0.09), 0.0)
	_ball(Vector2(120, -250), 16, EMBER.lightened(0.2), 0.0)
	# the boy, across the table, looking at us
	var old := 0.0 if moment == 0 else 14.0          # he has grown a little
	var h := Vector2(190, -40 - old)
	_shape([h + Vector2(-70, 150 + old), h + Vector2(-52, 48), h + Vector2(52, 48), h + Vector2(70, 150 + old)], Color(0.20, 0.21, 0.26))
	_ball(h, 50, SKIN)
	_shape([h + Vector2(-54, -2), h + Vector2(-46, -46), h + Vector2(0, -62), h + Vector2(46, -46), h + Vector2(54, -2), h + Vector2(24, -24), h + Vector2(-20, -22)], COAT, 0.0)
	for k in [-1, 1]:
		_ball(h + Vector2(18 * k, 6), 4.5, INK, 0.0)
	if u > 2.2:
		c.draw_arc(_on(h + Vector2(0, 18)), 12.0 * _mid().get_scale().x, 0.3, PI - 0.3, 14, INK, 3.0, true)      # he smiles
	_shape([Vector2(-560, 110), Vector2(520, 110), Vector2(640, 330), Vector2(-700, 330)], Color(0.215, 0.195, 0.185))
	if moment == 0:
		var cup := Vector2(-40, 190).lerp(Vector2(110, 160), smoothstep(0.5, 2.0, mt)).lerp(Vector2(214, 126), smoothstep(0.35, 0.9, u))
		var to := Vector2(262, 118).lerp(cup + Vector2(32, 0), smoothstep(0.0, 0.35, u))
		_arm(h + Vector2(54, 70), to, 24, Color(0.20, 0.21, 0.26))       # his left hand: on our right, he faces us
		_shape([cup + Vector2(-24, -28), cup + Vector2(24, -28), cup + Vector2(19, 24), cup + Vector2(-19, 24)], Color(0.62, 0.34, 0.22))
		for k in 3:                      # steam
			var y := fposmod(clock * 0.35 + k / 3.0, 1.0)
			_ball(cup + Vector2(9 * sin(clock + k * 2.0), -40 - 62 * y), 7 + 9 * y, Color(0.8, 0.82, 0.88, 0.20 * sin(PI * y)), 0.0)
		var mine := Vector2(-70, 205).lerp(Vector2(72, 172), smoothstep(0.5, 2.0, mt)).lerp(Vector2(-90, 215), smoothstep(0.2, 1.1, u))
		if ans < TAP_LONG:
			mine += Vector2(0, 16.0 * _down(ans) - 16.0)
		_arm(Vector2(-230, 180), mine, 40, COAT.lightened(0.10), SKIN.lightened(0.05))
		_rings(_on(mine), ans, EMBER)
	else:
		# his first right arm, of junk; on our left because he faces us
		var made := smoothstep(0.6, 1.8, mt)
		var palm := Vector2(36, 168)
		if tap_t < TAP_LONG:
			palm = palm.lerp(Vector2(-62, 186 - 18.0 * (1.0 - _down(tap_t))), smoothstep(0.0, 0.3, tap_t) * (1.0 - smoothstep(0.95, TAP_LONG, tap_t)))
		_arm(h + Vector2(54, 70), Vector2(262, 126), 24, Color(0.20, 0.21, 0.26))
		_arm(h + Vector2(-54, 66), palm, 20, Color(0.40, 0.34, 0.30), Color(0.62, 0.42, 0.26), 0.05)
		for k in 4:                      # the fingers open for the first time
			var d := Vector2.from_angle(PI + 0.5 - (0.15 + 0.33 * made) * k + 0.4 * (1.0 - made)) * lerpf(14.0, 34.0, made)
			_line(palm, palm + d, Color(0.72, 0.50, 0.30), 7.0)
		_ball(h + Vector2(-80, 104), 9, Color(EMBER, 0.35 + 0.65 * made), 0.0)
		var hers := Vector2(-96, 210)
		if ans < TAP_LONG:
			hers = hers.lerp(Vector2(60, 140 - 18.0 * (1.0 - _down(ans))), smoothstep(0.0, 0.3, ans) * (1.0 - smoothstep(0.95, TAP_LONG, ans)))
		_arm(Vector2(-230, 180), hers, 40, COAT.lightened(0.10), SKIN.lightened(0.05))
		_rings(_on(Vector2(-62, 186)), tap_t)
		_rings(_on(Vector2(60, 140)), ans, EMBER)
	_her_back(Vector2(-330, 60))

## a storm, and the heater she built: it comes up slowly, once
func _night(u: float, ans: float) -> void:
	var warm := smoothstep(0.8, 6.0, mt) * 0.55 + 0.45 * smoothstep(1.4, 4.0, u)
	c.draw_rect(Rect2(Vector2.ZERO, c.size), Color(0.022, 0.026, 0.040).lerp(Color(0.10, 0.065, 0.045), warm))
	var win := Rect2(_on(Vector2(-470, -290)), Vector2(230, 190) * _mid().get_scale().x)
	c.draw_rect(win, Color(0.11, 0.13, 0.18))
	_snow(1.0, win)
	c.draw_rect(win, Color(0.05, 0.055, 0.075), false, 9.0)
	var f := Vector2(40, 40)
	for k in 4:
		_ball(f, 90.0 + 95.0 * k, Color(EMBER, 0.085 * warm), 0.0)
	_shape([f + Vector2(-75, 130), f + Vector2(-75, -70), f + Vector2(75, -70), f + Vector2(75, 130)], Color(0.10, 0.10, 0.125))
	for k in 5:
		_line(f + Vector2(-48 + 24 * k, -45), f + Vector2(-48 + 24 * k, 85), Color(0.16, 0.13, 0.13).lerp(Color(1.0, 0.62, 0.26), warm), 12.0)
	_line(Vector2(-900, 172), Vector2(900, 172), Color(0.13, 0.12, 0.13), 3.0)
	# both from behind, in front of it
	var his := Vector2(250, 250)
	var hers := Vector2(-190, 210)
	_her_back(hers)
	_shape([his + Vector2(-105, 300), his + Vector2(-78, 20), his + Vector2(78, 20), his + Vector2(105, 300)], COAT.lightened(0.02), 2.0)
	_ball(his + Vector2(0, -38), 66, COAT, 2.0)
	var spot := Vector2(-52, 300)
	var rest := Vector2(120, 380)
	var to := rest
	if tap_t < TAP_LONG:
		to = rest.lerp(spot + Vector2(0, -20.0 * (1.0 - _down(tap_t))), smoothstep(0.0, 0.3, tap_t) * (1.0 - smoothstep(0.95, TAP_LONG, tap_t)))
	_arm(his + Vector2(-72, 50), to, 30)
	_rings(_on(spot), tap_t)
	var there := Vector2(164, 340)
	if ans < TAP_LONG:
		var back := Vector2(-20, 390).lerp(there + Vector2(0, -20.0 * (1.0 - _down(ans))), smoothstep(0.0, 0.3, ans) * (1.0 - smoothstep(0.95, TAP_LONG, ans)))
		_arm(hers + Vector2(150, 110), back, 38, COAT.lightened(0.10), SKIN)
	_rings(_on(there), ans, EMBER)

func _doorway() -> void:
	c.draw_rect(Rect2(Vector2.ZERO, c.size), Color(0.035, 0.038, 0.052))
	var t := bt if b == DOOR else 0.0
	var wide := 1.0 - smoothstep(1.9, 4.0, t)
	var out := 1.0 - smoothstep(4.2, 5.0, t)          # the last line of light
	var half := maxf(190.0 * wide, 2.0)
	var mid := half - 190.0                             # the door closes towards one side
	if out > 0.0:
		_shape([Vector2(mid - half, 230), Vector2(mid + half, 230), Vector2(mid + half * 1.9 + 40 * wide, 420), Vector2(mid - half * 1.9 - 40 * wide, 420)], Color(0.20, 0.215, 0.25, 0.55 * out * maxf(wide, 0.25)), 0.0)
		var a := _on(Vector2(mid - half, -300))
		var r := Rect2(a, _on(Vector2(mid + half, 230)) - a)
		c.draw_rect(r, Color(0.43, 0.465, 0.53, out))
		if wide > 0.02:
			c.draw_rect(Rect2(r.position + Vector2(0, r.size.y * 0.72), Vector2(r.size.x, r.size.y * 0.28)), Color(0.58, 0.61, 0.67))
			_snow(0.9 * wide, r)
			_her_standing(smoothstep(0.2, 3.4, t), mid, half)
		c.draw_rect(r, Color(0.12, 0.12, 0.145, out), false, lerpf(2.0, 12.0, wide))
	# he is twelve; the arm she built him hangs on his right
	var seen := 1.0 - smoothstep(3.2, 4.6, t)
	if seen <= 0.0:
		return
	var o := Vector2(165, 335)
	var hand := o + Vector2(-82, -170)
	if b == GOODBYE and tap_t < TAP_LONG:
		hand = hand.lerp(Vector2(46, -2 - 18.0 * (1.0 - _down(tap_t))), smoothstep(0.0, 0.3, tap_t) * (1.0 - smoothstep(0.95, TAP_LONG, tap_t)))
	_boy(_on(o), 300.0 * _mid().get_scale().x, 1.32, _on(hand), 0.0, false)
	if b == GOODBYE:
		_rings(_on(Vector2(46, -2)), tap_t)
	if seen < 1.0:
		c.draw_rect(Rect2(Vector2.ZERO, c.size), Color(0.035, 0.038, 0.052, 1.0 - seen))
		if out > 0.0:
			_line(Vector2(mid, -300), Vector2(mid, 230), Color(0.43, 0.465, 0.53, out), 4.0)

## in the door, back to us; go 0..1: she walks away into the snow. Her hand almost answers.
func _her_standing(go: float, mid: float, half: float) -> void:
	var k := lerpf(1.0, 0.30, go)
	var o := Vector2(lerpf(-20.0, -95.0, go), lerpf(232.0, 120.0, go))
	if absf(o.x - mid) > half - 30.0:    # behind the closing door
		return
	var step := sin(go * 26.0) * (1.0 if go > 0.0 and go < 1.0 else 0.0)
	for q in [-1, 1]:
		_line(o + Vector2(20 * q, -150) * k, o + Vector2(22 * q, -4 - 10 * maxf(step * q, 0.0)) * k, COAT, 32.0 * k)
	_shape([o + Vector2(-46, -318) * k, o + Vector2(46, -318) * k, o + Vector2(74, -70) * k, o + Vector2(-74, -70) * k], COAT.lightened(0.04), 2.5)
	_shape([o + Vector2(-34, -310) * k, o + Vector2(-35, -368) * k, o + Vector2(-16, -398) * k, o + Vector2(16, -398) * k, o + Vector2(35, -368) * k, o + Vector2(34, -310) * k], COAT.lightened(0.09), 2.5)
	var almost := 0.0
	if b == GOODBYE and did >= 0.0:
		almost = smoothstep(0.7, 1.6, bt - did) * (1.0 - smoothstep(2.6, 3.6, bt - did))
	for q in [-1, 1]:
		var lift := almost if q == 1 else 0.0
		var hand := o + Vector2(70 * q + 14 * lift, -150 - 44 * lift) * k
		_arm(o + Vector2(44 * q, -290) * k, hand, 24.0 * k, COAT.lightened(0.07), SKIN, 0.05)
		for n in 3:                       # open while it lifts, closed again after
			var d := Vector2.from_angle(PI * 0.5 + 0.35 * (n - 1) - 0.5 * lift) * lerpf(15.0, 27.0, lift) * k
			_line(hand, hand + d, SKIN, 6.0 * k)

# ================================================================= words and keys
func _texts() -> void:
	var clear := 1.0 - veil
	match b:
		WALK:
			if bt > 8.0 and not moved:
				_keys("WASD", "Walk", Vector2(c.size.x * 0.5, c.size.y - 60.0), 1.0)
		TAP:
			if tap_t > TAP_LONG and pos.distance_to(HER) < REACH:
				_keys("T", "Tap", _shoulder() + Vector2(-170, -40), clear)
		QUIET:
			if bt > 2.0 and reach < 0.0:
				_keys("E", "Take the battery", _battery() + Vector2(-250, 30), 1.0)
		GRAB:
			_say(words["grab"], bt - 0.7, 2.7)
		NAME:
			_title(smoothstep(0.5, 1.3, bt) * clear)
		YEARS:
			if did < 0.0 and mt > 2.4:
				if moment == 0:
					_keys("E", "Take it", _on(Vector2(330, 230)), clear)
				else:
					_keys("T", "Tap", _on(Vector2(300, 250) if moment == 1 else Vector2(330, 120)), clear)
		GOODBYE:
			_say(words["goodbye"], bt - 1.5, _long(words["goodbye"]))
			if bt > _asked() and did < 0.0 and tap_t > TAP_LONG:
				_keys("T", "Tap", _on(Vector2(-250, 20)), 1.0)
		DOOR:
			var s: String = words["later"]
			var a := smoothstep(5.0, 5.7, bt) * (1.0 - smoothstep(7.0, 7.5, bt))
			if s != "" and a > 0.0:
				var f: Font = g.ui.title
				c.draw_string(f, Vector2((c.size.x - g.ui._w(f, s, 64)) * 0.5, c.size.y * 0.5 + 20.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 64, Color(PAPER, a))

func _keys(k: String, what: String, at: Vector2, a: float) -> void:
	if a <= 0.01:
		return
	var w: float = g.ui._key_w(k) + 12.0 + g.ui._w(g.ui.text, what, 30)
	var x := clampf(at.x - w * 0.5, 40.0, maxf(c.size.x - w - 40.0, 40.0))
	var y := clampf(at.y, 44.0, c.size.y - 44.0)
	Hud.stroke(c, Rect2(x - 14, y - 22, w + 28, 44), Color(INK, 0.85 * a), 31)
	var kw: float = g.ui._key_on(c, k, Vector2(x, y - 18), a)
	c.draw_string(g.ui.text, Vector2(x + kw + 12.0, y + 10), what, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(PAPER, a))

func _say(s: String, t: float, long: float) -> void:
	if s == "" or t <= 0.0 or t >= long:
		return
	var a := smoothstep(0.0, 0.2, t) * (1.0 - smoothstep(long - 0.3, long, t))
	var rows: Array = g.ui._wrap(s, 38, minf(c.size.x - 140.0, 900.0))
	var w := 0.0
	for r in rows:
		w = maxf(w, g.ui._w(g.ui.text, r, 38))
	var high := 46.0 * rows.size() + 16.0
	var o := Vector2((c.size.x - w) * 0.5, c.size.y - 66.0 - high)
	Hud.stroke(c, Rect2(o - Vector2(24, 0), Vector2(w + 48, high)), Color(INK, 0.88 * a), 35)
	for k in rows.size():
		c.draw_string(g.ui.text, o + Vector2((w - g.ui._w(g.ui.text, rows[k], 38)) * 0.5, 42 + 46 * k), rows[k], HORIZONTAL_ALIGNMENT_LEFT, -1, 38, Color(PAPER, a))

func _title(a: float) -> void:
	var s: String = Menu.TITLE.to_upper()
	var f: Font = g.ui.title
	var size := int(minf(150.0, 150.0 * (c.size.x - 120.0) / g.ui._w(f, s, 150)))
	var p := Vector2((c.size.x - g.ui._w(f, s, size)) * 0.5, c.size.y * 0.30)
	c.draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 8, Color(INK, a * a))
	c.draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(PAPER, a))
