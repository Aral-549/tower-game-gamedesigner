extends CanvasLayer
## Start screen, settings and pause. Contract: contracts/start_menu_v1.md
## The menu belongs to the tower, not to one floor: its sign and its light mark the chosen line, ten marks tell how high we are.
## Runs while the game stands still (pause), so everything here counts its own time.
const Hud := preload("res://living/heat_hud.gd")
const TITLE := "Tower Game"
const FILE := "user://settings.json"
const INK := Hud.INK
const PAPER := Hud.PAPER
const SLANT := -0.035              # the whole block leans a little
const ROW := 66.0
const PAGES := {
	"start": {"lines": ["continue", "new", "settings", "quit"]},
	"pause": {"lines": ["back", "settings", "title", "quit"]},
	"settings": {"lines": ["music", "sounds", "full", "calm", "controls", "return"]},
	"controls": {"lines": ["keyboard", "pad", "swap", "dead", "normal", "return"]},
	"keyboard": {"lines": []},
	"pad": {"lines": []},
	"normal": {"lines": ["keepkeys", "reset"]},
	"sure": {"lines": ["keep", "over"]},
	"skip": {"lines": ["stay", "leave"]},
}
const WORDS := {"continue": "Continue", "new": "New game", "settings": "Settings", "quit": "Quit", "back": "Back to the game",
	"title": "Start screen", "music": "Music", "sounds": "Sounds", "full": "Full screen", "calm": "Calm camera", "return": "Back",
	"keep": "Keep my game", "over": "Start over",
	"skip": "Skip this scene", "stay": "Stay here", "leave": "Skip it",
	"controls": "Controls", "keyboard": "Keyboard and mouse", "pad": "Controller", "swap": "Swap A and B", "dead": "Stick dead zone", "normal": "Back to normal",
	"keepkeys": "Keep my keys", "reset": "Back to normal"}
const HEADS := {"pause": "Paused", "settings": "Settings", "sure": "Start over?", "skip": "Skip it?", "controls": "Controls", "keyboard": "Keyboard and mouse", "pad": "Controller", "normal": "Change all back?"}
const SEEN := 7                     # lines of a long list on the screen at once
const PICTURE := "res://living/title/tower.jpg"
const FLOOR := 1                   # the floor the player has reached
const FLOORS := 10
const LIGHT := Color(0.24, 0.93, 1.0)      # the light inside the tower: the one accent
const DIM := Color(0.42, 0.50, 0.64)
## each line leans the picture a little: [right, down], and brings the tower nearer
const LEAN := {"continue": [Vector2(0.5, -0.5), 1.035], "new": [Vector2(0.5, -0.5), 1.035], "keep": [Vector2(0.5, -0.5), 1.035],
	"settings": [Vector2(-0.2, 0.7), 1.0], "quit": [Vector2(-0.8, 0.4), 0.985], "over": [Vector2(0, 0.6), 1.0]}
const SHAFT := 24.0                # where the shaft of light runs
const SHOW := 1.6                  # the opening
const KEYS_OK := [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_E]
const ASK := 8.0                   # seconds a new key is waited for

var g                              # living_city
var c: Control
var ink: ColorRect
var ink_mat: ShaderMaterial
var title_font: Font
var text_font: Font
var open := false                  # the menu has the keys
var page := "start"
var from_page := "start"           # where settings goes back to
var at := 0
var heat := {}                     # line -> 0..1, how brightly its sign shines
var t := 0.0                       # since this page came up
var show_t := 0.0                  # since the start screen came up
var alpha := 0.0
var busy := false                  # a wipe is running
var want_pause := false            # Esc came at a moment that cannot stop; the menu opens right after
var hot := 0.0                     # the tower lights up: a game starts
var sparks: Array = []
var stick := 0
var top := 0                       # first line shown of a long list
var asking := ""                   # the action that gets a new key
var ask_t := 0.0
var note := ""
var note_t := 99.0
var drag := -1
var lift := -1.0                   # height of the sign on its shaft; it rides from line to line
var lean := Vector2.ZERO
var zoom := 1.0
var sway := 0.0
var pic: TextureRect                # the painted tower, only on the start screen
var snow: ColorRect
var saved := false                 # there is a game to go on with
var keep := false                  # settings are written
var dirty := -1.0
var set_ := {"music": 8, "sounds": 8, "full": false, "calm": false}
var clicks: Array[AudioStreamPlayer] = []

static func fresh() -> Dictionary:
	return {"music": 8, "sounds": 8, "full": false, "calm": false}

## anything that makes no sense falls back to its normal value
static func read(path: String) -> Dictionary:
	var d := fresh()
	if not FileAccess.file_exists(path):
		return d
	var js := JSON.new()
	if js.parse(FileAccess.get_file_as_string(path)) != OK or not js.data is Dictionary:
		print(JSON.stringify({"stage": "settings_broken", "file": path}))
		return d
	for k in d:
		var v = js.data.get(k)
		if d[k] is bool:
			if v is bool:
				d[k] = v
		elif (v is float or v is int) and is_finite(v) and v >= 0 and v <= 10:
			d[k] = int(round(v))
	return d

## the part of the settings that belongs to controls.gd; it checks every word of it itself
static func read_keys(path: String) -> Variant:
	var js := JSON.new()
	if not FileAccess.file_exists(path) or js.parse(FileAccess.get_file_as_string(path)) != OK or not js.data is Dictionary:
		return null
	return js.data.get("controls")

func setup(game) -> void:
	g = game
	layer = 16
	process_mode = Node.PROCESS_MODE_ALWAYS
	title_font = g.play.hud.title
	text_font = g.play.hud.text
	keep = g.play.keep
	if keep:
		set_ = read(FILE)
		g.keys.unpack(read_keys(FILE))
	pic = picture()
	pic.visible = false
	add_child(pic)
	snow = ColorRect.new()
	snow.set_anchors_preset(Control.PRESET_FULL_RECT)
	snow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	snow.visible = false
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://living/snowfall.gdshader")
	snow.material = sm
	add_child(snow)
	c = Control.new()
	c.scale = Vector2.ONE * Hud.BIG
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(_draw)
	add_child(c)
	ink = ColorRect.new()
	ink.set_anchors_preset(Control.PRESET_FULL_RECT)
	ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ink_mat = ShaderMaterial.new()
	ink_mat.shader = preload("res://living/wipe.gdshader")
	ink.material = ink_mat
	ink.visible = false
	add_child(ink)
	for k in 3:
		var p := AudioStreamPlayer.new()
		p.bus = "Effects"
		add_child(p)
		clicks.append(p)
	g.sound.music.process_mode = Node.PROCESS_MODE_ALWAYS      # the music goes on while the city stands still
	_apply_sound()
	if keep and set_["full"]:
		_window(true)
	c.visible = false

## the painted tower over the whole window
static func picture() -> TextureRect:
	var r := TextureRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.texture = load(PICTURE)
	var m := ShaderMaterial.new()
	m.shader = preload("res://living/tower_title.gdshader")
	var s := r.texture.get_size()
	m.set_shader_parameter("pic_aspect", s.x / s.y)
	var vs := DisplayServer.window_get_size()
	if vs.y > 0:
		m.set_shader_parameter("view_aspect", float(vs.x) / vs.y)
	r.material = m
	return r

func _log(d: Dictionary) -> void:
	d["stage"] = "menu"
	g._log(d)

func _play(nm: String, db: float, pitch := 1.0) -> void:
	var all: Array = g.sound.takes.get(nm, [])
	if all.is_empty() or g.sound.muted:
		return
	var p: AudioStreamPlayer = clicks.pop_front()
	clicks.append(p)
	p.stream = all[0]
	p.volume_db = db
	p.pitch_scale = pitch
	p.play()

# ================================================================= settings
func _apply_sound() -> void:
	for b in [["Music", "music"], ["Street", "sounds"], ["Effects", "sounds"]]:
		var k := AudioServer.get_bus_index(b[0])
		if k >= 0:
			var u: float = set_[b[1]] / 8.0      # 8 is how the game was mixed
			AudioServer.set_bus_volume_db(k, linear_to_db(maxf(u * u, 0.0001)))

func _window(full: bool) -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if full else DisplayServer.WINDOW_MODE_WINDOWED)

func set_value(k: String, v) -> void:
	if set_[k] == v:
		return
	set_[k] = v
	dirty = 0.6
	if k == "full":
		_window(v)
	elif k != "calm":
		_apply_sound()
	_log({"set": k, "to": v})

func toggle_full() -> void:
	set_value("full", not set_["full"])

func _save_settings() -> void:
	dirty = -1.0
	if not keep:
		return
	var f := FileAccess.open(FILE + ".new", FileAccess.WRITE)
	if f == null:
		_log({"settings_failed": FileAccess.get_open_error()})
		return
	var all := set_.duplicate()
	all["controls"] = g.keys.pack()
	f.store_string(JSON.stringify(all))
	f.close()
	DirAccess.rename_absolute(FILE + ".new", FILE)

func _exit_tree() -> void:
	if dirty >= 0.0:
		_save_settings()

# ================================================================= opening and closing
func _lines() -> Array:
	var l: Array = PAGES[page]["lines"]
	if page == "keyboard" or page == "pad":
		return g.keys.TABLE.keys().filter(func(a): return page == "keyboard" or g.keys.TABLE[a][4] != "") + ["return"]
	if page == "pause" and g.still.on:
		return ["back", "skip"] + l.slice(1)
	return l.slice(1) if page == "start" and not saved else l

func _go(p: String, line := "") -> void:
	page = p
	t = 0.0
	at = maxi(_lines().find(line), 0)
	heat.clear()
	top = 0
	lift = -1.0

## the tower, with nobody in the city to steer
func start_screen() -> void:
	g.title = true
	open = true
	saved = g.play.has_game()
	show_t = 0.0
	alpha = 1.0
	_go("start")
	g.to_title()
	sway = 0.0
	_lean(9.0)
	pic.visible = true
	snow.visible = true
	c.visible = true
	_log({"show": "start", "saved_game": saved})

func pause() -> void:
	if open or busy or (g.title and not g.still.on):
		return
	if not g.still.on and (g.fly.busy or g.duel.busy or g.room_view.busy):      # a picture change is running
		want_pause = true
		return
	want_pause = false
	open = true
	alpha = 0.0
	_go("pause")
	g.play.save_now()
	get_tree().paused = true
	c.visible = true
	_play("slide", -14.0, 1.2)
	_log({"show": "pause"})

## the game goes on only when the keys that were used here are up again
func _resume() -> void:
	busy = true
	open = false
	_log({"pick": "back"})
	await _keys_up()
	get_tree().paused = false
	busy = false

func _keys_up() -> void:
	var w := 0.0
	while is_inside_tree():
		var ok := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		for k in KEYS_OK:
			ok = ok or Input.is_physical_key_pressed(k)
		for d in Input.get_connected_joypads():
			ok = ok or Input.is_joy_button_pressed(d, JOY_BUTTON_A)
		var way := false
		for k in [KEY_W, KEY_S, KEY_A, KEY_D, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
			way = way or Input.is_physical_key_pressed(k)
		if not ok and (not way or w > 0.6):
			return
		await get_tree().process_frame
		w += get_process_delta_time()

func _tween(secs: float, f: Callable) -> void:
	var u := 0.0
	while u < 1.0 and is_inside_tree():
		await get_tree().process_frame
		u = minf(u + minf(get_process_delta_time(), 0.05) / secs, 1.0)
		f.call(u)

## ink over the picture, change() behind it, ink away
func _wipe(change: Callable) -> void:
	ink.visible = true
	ink_mat.set_shader_parameter("gone", 0.0)
	_play("slide", -9.0, 0.8)
	await _tween(0.5, func(u): ink_mat.set_shader_parameter("cover", u))
	if not is_inside_tree():
		return
	change.call()
	for k in 4:                         # the new picture loads behind the ink
		await get_tree().process_frame
	await _tween(0.5, func(u): ink_mat.set_shader_parameter("gone", u))
	ink_mat.set_shader_parameter("cover", 0.0)
	ink.visible = false

func begin(new: bool) -> void:
	if busy:
		return
	busy = true
	_log({"pick": "new" if new else "continue"})
	_play("fire3", -5.0)
	for k in 46:
		sparks.append({"at": _sign_at(at) + Vector2(randf_range(-10, 10), randf_range(-16, 16)), "v": Vector2(randf_range(-70, 70), randf_range(-380, -60)), "t": -randf() * 0.35})
	await _tween(0.42, func(u): hot = u)
	await _wipe(func():
		open = false
		c.visible = false
		pic.visible = false
		snow.visible = false
		hot = 0.0
		sparks.clear()
		g.title = false
		if new:
			g.new_game()
		if g.still.wanted():           # first the day they met; it calls to_home() at its end
			g.title = true
			g.still.begin()
			return
		g.from_title()
		g.room_view.busy = true)       # nobody walks off while the start key is still down
	await _keys_up()
	if not is_inside_tree():
		return
	g.room_view.busy = false
	busy = false

## the first scene is over or skipped: ink, then the workshop
func to_home() -> void:
	busy = true
	await _wipe(func():
		get_tree().paused = false
		open = false
		c.visible = false
		g.still.stop()
		g.title = false
		g.from_title()
		g.room_view.busy = true)
	await _keys_up()
	if not is_inside_tree():
		return
	g.room_view.busy = false
	busy = false

func _to_start() -> void:
	busy = true
	_log({"pick": "title"})
	await _wipe(func():
		get_tree().paused = false
		start_screen()
		show_t = SHOW * 0.45)
	busy = false

func _quit() -> void:
	busy = true
	_log({"pick": "quit"})
	g.play.save_now()
	if dirty >= 0.0:
		_save_settings()
	get_tree().quit()

# ================================================================= keys, mouse, gamepad
func _input(ev: InputEvent) -> void:
	if not open:
		if busy and (ev is InputEventKey or ev is InputEventMouseButton or ev is InputEventJoypadButton):
			get_viewport().set_input_as_handled()
		return
	if ev is InputEventMouseMotion:
		if ev.relative != Vector2.ZERO and not busy:
			_mouse(ev.position, drag >= 0)
		return
	if not (ev is InputEventKey or ev is InputEventMouseButton or ev is InputEventJoypadButton or ev is InputEventJoypadMotion):
		return
	get_viewport().set_input_as_handled()
	if busy:
		return
	if asking != "":
		_answer(ev)
		return
	if ev is InputEventMouseButton and ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and _lines().size() > SEEN + 1:
		_move(-1 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
		return
	if ev is InputEventMouseButton:
		if ev.button_index != MOUSE_BUTTON_LEFT:
			return
		if not ev.pressed:
			drag = -1
		elif not _skip() and _mouse(ev.position, true):
			if _lines()[at] in ["music", "sounds"]:
				drag = at
			else:
				_pick()
		return
	if ev is InputEventJoypadMotion:
		if ev.axis == JOY_AXIS_LEFT_Y:
			var way := 0 if absf(ev.axis_value) < 0.4 else int(signf(ev.axis_value)) if absf(ev.axis_value) > 0.6 else stick
			if way != stick and way != 0:
				_move(way)
			stick = way
		return
	if not ev.is_pressed():
		return
	var key: int = g.keys.code(ev) if ev is InputEventKey else 0
	if ev is InputEventJoypadButton:      # the pad speaks the menu's keys
		var yes := JOY_BUTTON_B if g.keys.swap else JOY_BUTTON_A
		key = {JOY_BUTTON_DPAD_UP: KEY_UP, JOY_BUTTON_DPAD_DOWN: KEY_DOWN, JOY_BUTTON_DPAD_LEFT: KEY_LEFT, JOY_BUTTON_DPAD_RIGHT: KEY_RIGHT, yes: KEY_ENTER,
			(JOY_BUTTON_A + JOY_BUTTON_B - yes): KEY_ESCAPE, JOY_BUTTON_START: KEY_ESCAPE}.get(ev.button_index, 0)
	if key == KEY_UP or key == KEY_W or ev.is_action_pressed("ui_up", true):
		_move(-1)
	elif key == KEY_DOWN or key == KEY_S or ev.is_action_pressed("ui_down", true):
		_move(1)
	elif key == KEY_LEFT or key == KEY_A or ev.is_action_pressed("ui_left", true):
		_change(-1)
	elif key == KEY_RIGHT or key == KEY_D or ev.is_action_pressed("ui_right", true):
		_change(1)
	elif ev.is_echo():
		return
	elif key in KEYS_OK or ev.is_action_pressed("ui_accept"):
		if not _skip():
			_pick()
	elif key == KEY_ESCAPE or ev.is_action_pressed("ui_cancel"):
		if not _skip():
			_back()
	elif key == KEY_F:
		toggle_full()
	elif key == KEY_M:
		g.sound.toggle()
	else:
		_skip()

## the first key during the opening only ends the opening
func _skip() -> bool:
	if page != "start" or show_t >= SHOW * 0.75:
		return false
	show_t = SHOW
	return true

func _move(way: int) -> void:
	if _skip():
		return
	at = posmod(at + way, _lines().size())
	_scroll()
	_play("pass", -20.0, 1.0 + 0.04 * at)

func _change(way: int) -> void:
	var k: String = _lines()[at]
	if k == "music" or k == "sounds":
		set_value(k, clampi(set_[k] + way, 0, 10))
		_play("fire0", -16.0)
	elif k == "dead":
		g.keys.dead = clampi(g.keys.dead + way, 1, 5)
		dirty = 0.6
		_play("fire0", -16.0)
	elif k in ["full", "calm", "swap"]:
		_pick()

func _pick() -> void:
	var k: String = _lines()[at]
	if (page == "keyboard" or page == "pad") and k != "return":
		asking = k
		ask_t = 0.0
		note_t = 99.0
		_play("fire0", -14.0)
		return
	match k:
		"controls", "keyboard", "pad", "normal":
			_go(k)
		"swap":
			g.keys.swap = not g.keys.swap
			dirty = 0.6
			_log({"set": "swap", "to": g.keys.swap})
		"keepkeys":
			_back()
		"reset":
			g.keys.back_to_normal()
			dirty = 0.6
			_log({"set": "controls", "to": "normal"})
			_back()
		"continue":
			begin(false)
		"new":
			if saved:
				_go("sure")
			else:
				begin(true)
		"over":
			begin(true)
		"keep":
			_go("start", "new")
		"skip":
			_go("skip")
		"stay":
			_back()
		"leave":
			_log({"pick": "skip"})
			g.still.skip()
		"settings":
			from_page = page if page != "controls" else from_page
			_go("settings")
		"return":
			_back()
		"back":
			_resume()
		"title":
			_to_start()
		"quit":
			_quit()
		"full", "calm":
			set_value(k, not set_[k])
			_play("fire0", -14.0)
	if k in ["settings", "return", "keep"] or page == "sure" and k == "new":
		_play("fire0", -14.0)

func _back() -> void:
	match page:
		"settings":
			if dirty >= 0.0:
				_save_settings()
			_go(from_page, "settings")
		"controls":
			_go("settings", "controls")
		"keyboard", "pad", "normal":
			_go("controls", page)
		"sure":
			_go("start", "new")
		"skip":
			_go("pause", "skip")
		"pause":
			_resume()

## a new key for one action; Esc or waiting changes nothing
func _answer(ev: InputEvent) -> void:
	if g.keys.menu_key(ev):
		asking = ""
		_play("pass", -18.0)
		return
	var s: String = g.keys.read_event(ev, page == "pad")
	if s == "":
		if ev is InputEventKey and ev.pressed and not ev.echo and page == "keyboard":
			note = "The menu needs that key"
			note_t = 0.0
		return
	var other: String = g.keys.give(asking, s, page == "pad")
	note = "Traded with: " + g.keys.TABLE[other][0] if other != "" else ""
	note_t = 0.0
	asking = ""
	dirty = 0.6
	_play("fire1", -12.0)

func _scroll() -> void:
	if _lines().size() > SEEN + 1:
		top = clampi(top, maxi(at - SEEN + 1, 0), at)
	else:
		top = 0

## the line under the mouse becomes the chosen one; on a volume line the place tells how loud
func _mouse(p: Vector2, held: bool) -> bool:
	var q: Vector2 = _lay().affine_inverse() * (p / Hud.BIG)
	if drag >= 0:
		_slide_to(q.x)
		return true
	for k in _lines().size():
		if not _shown(k):
			continue
		var y := _row_y(k)
		if q.y > y - 50.0 and q.y < y + 22.0 and q.x > 10.0 and q.x < 670.0:
			if k != at:
				if _skip():
					return false
				at = k
				_play("pass", -20.0, 1.0 + 0.04 * at)
			if held:
				_slide_to(q.x)
			return true
	return false

func _slide_to(x: float) -> void:
	var k: String = _lines()[at]
	if (k == "music" or k == "sounds") and x > 410.0:
		set_value(k, clampi(int(round((x - 430.0) / 19.0)), 0, 10))

# ================================================================= each frame
func _process(dt: float) -> void:
	dt = minf(dt, 0.1)
	if dirty >= 0.0:
		dirty -= dt
		if dirty < 0.0:
			_save_settings()
	if want_pause and not open and not busy:
		pause()
	ink_mat.set_shader_parameter("aspect", c.size.x / maxf(c.size.y, 1.0))
	if not c.visible:
		return
	c.size = c.get_viewport_rect().size / Hud.BIG
	t += dt
	show_t += dt
	note_t += dt
	if asking != "":
		ask_t += dt
		if ask_t > ASK:
			asking = ""
	alpha = move_toward(alpha, 1.0 if open else 0.0, dt / (0.25 if open else 0.16))
	var l := _lines()
	for k in l:
		heat[k] = move_toward(heat.get(k, 0.0), 1.0 if k == l[at] else 0.0, dt / 0.18)
	var goal := _sign_at(at).y
	lift = goal if lift < 0.0 or t < dt * 1.5 and page != "start" else lerpf(lift, goal, 1.0 - exp(-dt * 16.0))
	for s in sparks:
		s["t"] += dt
		if s["t"] > 0.0:
			s["at"] += s["v"] * dt
			s["v"] += Vector2(20, 150) * dt
	if g.title:
		_lean(dt)
	c.queue_redraw()
	if alpha <= 0.0 and not open:
		c.visible = false

func _lean(dt: float) -> void:
	var l: Array = LEAN.get(_lines()[at], LEAN["settings"])
	var calm: bool = set_["calm"]
	var e := 1.0 - exp(-dt * 1.9)
	lean = lean.lerp(Vector2.ZERO if calm else l[0], e)
	zoom = lerpf(zoom, 1.0 if calm else l[1], e)
	if not calm:
		sway += dt
	var vs := c.get_viewport_rect().size
	var m: ShaderMaterial = pic.material
	m.set_shader_parameter("lean", lean + Vector2(0.35 * sin(sway * 0.11), 0.25 * sin(sway * 0.17)))
	m.set_shader_parameter("zoom", zoom + 0.05 * hot * hot * (0.0 if calm else 1.0))
	m.set_shader_parameter("still", 1.0 if calm else 0.0)
	m.set_shader_parameter("fire", hot)
	m.set_shader_parameter("view_aspect", vs.x / maxf(vs.y, 1.0))
	snow.material.set_shader_parameter("view_m", Vector2(20.0 * vs.x / maxf(vs.y, 1.0), 20.0))
	snow.material.set_shader_parameter("cam_m", Vector2(lean.x, -lean.y) * 0.4)

# ================================================================= drawing (1460 wide at 16:9)
## everything sits on one slightly leaning sheet; low windows make it smaller
func _lay() -> Transform2D:
	var s := clampf(minf(c.size.y / 823.0, c.size.x / 900.0), 0.5, 1.3)
	return Transform2D(SLANT, Vector2(s, s), 0.0, Vector2(70.0 * s, 52.0 * s))

func _row_y(k: int) -> float:
	return (470.0 if page == "start" else 262.0) + ROW * (k - top)

func _shown(k: int) -> bool:
	return _lines().size() <= SEEN + 1 or k >= top and k < top + SEEN

func _word(id: String) -> String:
	return g.keys.TABLE[id][0] if (page == "keyboard" or page == "pad") and id != "return" else WORDS[id]

func _sign_at(k: int) -> Vector2:
	return Vector2(SHAFT, _row_y(k) - 20.0)

static func _out(u: float) -> float:
	return 1.0 - pow(1.0 - clampf(u, 0.0, 1.0), 3.0)

func _draw() -> void:
	var first: bool = page == "start"
	var now := show_t if first else 9.0
	var a := alpha
	if not g.title or g.still.on:
		c.draw_rect(Rect2(Vector2.ZERO, c.size), Color(INK, 0.50 * a))
	# the left side falls into shadow, so words need no boxes behind them
	var dark := Color(INK, (0.62 if g.title else 0.80) * a * (smoothstep(0.2, 0.9, now) if first else 1.0))
	var far := c.size.x * 0.58
	c.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(far * 0.45, 0), Vector2(far * 0.45, c.size.y), Vector2(0, c.size.y)]), PackedColorArray([dark, Color(dark, dark.a * 0.72), Color(dark, dark.a * 0.72), dark]))
	c.draw_polygon(PackedVector2Array([Vector2(far * 0.45, 0), Vector2(far, 0), Vector2(far, c.size.y), Vector2(far * 0.45, c.size.y)]), PackedColorArray([Color(dark, dark.a * 0.72), Color(INK, 0), Color(INK, 0), Color(dark, dark.a * 0.72)]))
	c.draw_set_transform_matrix(_lay())
	var l := _lines()
	var end := _row_y(top + mini(l.size(), SEEN if l.size() > SEEN + 1 else l.size()) - 1) + 20.0
	# the shaft: it opens from the top down, the sign rides on it
	var fall := _out((now - 0.15) / 0.9) if first else _out(t / 0.3)
	if fall > 0.0:
		var top := Vector2(SHAFT, 8.0)
		var low := Vector2(SHAFT, lerpf(8.0, end, fall))
		c.draw_line(top, low, Color(LIGHT, 0.09 * a), 13.0)
		c.draw_line(top, low, Color(LIGHT, (0.55 + 0.45 * hot) * a), 2.2 + 3.0 * hot)
	# title
	if first:
		var words := TITLE.to_upper().split(" ")
		var wide := 560.0
		var y := 8.0
		for k in words.size():
			var size := int(clampf(100.0 * wide / title_font.get_string_size(words[k], HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x, 90.0, 222.0))
			y += size * 0.80
			var u := _out((now - 0.40 - 0.14 * k) / 0.55)
			if u > 0.0:
				_words(title_font, words[k], Vector2(60.0 + 46.0 * (1.0 - u), y), size, Color(PAPER, u * a))
			y += size * 0.07
	else:
		var u := _out(t / 0.25)
		_words(title_font, HEADS[page], Vector2(60.0 + 30.0 * (1.0 - u), 112), 88 if page in ["keyboard", "normal"] else 122, Color(PAPER, u * a))
		if page == "sure":
			_words(text_font, "Your saved game is put aside.", Vector2(62, 166), 34, Color(PAPER, 0.85 * u * a))
	# lines
	if page == "pause" and g.keys.lost:
		_words(text_font, "The controller is gone. Plug it in, or go on with the keyboard.", Vector2(62, 166), 34, Color(PAPER, 0.85 * a))
	elif note_t < 4.0 and note != "":
		_words(text_font, note, Vector2(62, 166), 34, Color(LIGHT, 0.9 * a))
	for k in l.size():
		if not _shown(k):
			continue
		var u := _out((now - 0.85 - 0.07 * k) / 0.3) if first and now < SHOW else _out((t - 0.04 * k) / 0.2)
		if u > 0.0:
			_line(k, l[k], u, a)
	_sign(Vector2(SHAFT, lift), hot, (clampf((now - 0.8) / 0.3, 0.0, 1.0) if first else 1.0) * a)
	# small print along the lower edge
	var foot := clampf((now - 1.3) / 0.3, 0.0, 1.0) * a
	var tell := "Up  Down  choose      Enter  pick"
	if g.keys.pad:
		tell = "Stick  choose      %s  pick" % g.keys.name_of("j:1" if g.keys.swap else "j:0")
	if asking != "":
		tell = "Press the new %s" % ("button" if page == "pad" else "key or mouse button")
	elif l[at] in ["music", "sounds", "full", "calm", "swap", "dead"]:
		tell = "Up  Down  choose      Left  Right  change"
	if page != "start":
		tell += "      %s  back" % (g.keys.name_of("j:0" if g.keys.swap else "j:1") if g.keys.pad else "Esc")
	var y := maxf(end + 62.0, 760.0)
	if page in ["start", "pause"] and (saved or not first):
		_words(text_font, "Floor %d of %d" % [FLOOR, FLOORS], Vector2(62, y), 30, Color(PAPER, foot))
		for k in FLOORS:               # one mark for each floor, taller the higher
			var x := 206.0 + 17.0 * k
			c.draw_line(Vector2(x, y - 1), Vector2(x, y - 8 - 1.7 * k), Color(LIGHT if k < FLOOR else DIM, (1.0 if k < FLOOR else 0.75) * foot), 8.0)
		_words(text_font, tell, Vector2(406, y), 26, Color(PAPER, 0.70 * foot))
	else:
		_words(text_font, tell, Vector2(62, y), 26, Color(PAPER, 0.70 * foot))
	for s in sparks:
		if s["t"] > 0.0 and s["t"] < 0.9:
			var k: float = 1.0 - s["t"] / 0.9
			c.draw_circle(s["at"], 7.0 * k, Color(LIGHT, 0.22 * k * a))
			c.draw_circle(s["at"], 3.2 * k, Color(0.85, 1.0, 1.0, a))
	c.draw_set_transform_matrix(Transform2D.IDENTITY)

func _line(k: int, id: String, u: float, a: float) -> void:
	var h: float = heat.get(id, 0.0)
	h = h * h * (3.0 - 2.0 * h)
	var y := _row_y(k)
	var x := 62.0 + 18.0 * h + 30.0 * (1.0 - u)
	var col := Color(PAPER.lerp(Color(0.70, 0.98, 1.0), h), (0.72 + 0.28 * h) * u * a)
	if h > 0.01:                       # a dry brush of light under the chosen one
		var w := title_font.get_string_size(_word(id), HORIZONTAL_ALIGNMENT_LEFT, -1, 60).x
		var n := 24
		for j in n:
			var f := float(j) / n
			c.draw_line(Vector2(SHAFT + (w + 90.0) * h * f, y + 12), Vector2(SHAFT + (w + 90.0) * h * (f + 1.0 / n), y + 12), Color(LIGHT, 0.75 * (1.0 - f) * h * a), 3.0)
	_words(title_font, _word(id), Vector2(x, y), 60, col)
	if (page == "keyboard" or page == "pad") and id != "return":
		var s: String = "..." if asking == id else g.keys.name_of((g.keys.pads if page == "pad" else g.keys.keys)[id])
		_words(title_font, s, Vector2(470, y), 52, Color(LIGHT if asking == id or h > 0.5 else Color(0.72, 0.77, 0.86), u * a))
	elif id == "swap":
		_words(title_font, "On" if g.keys.swap else "Off", Vector2(470, y), 52, Color(LIGHT if g.keys.swap else Color(0.72, 0.77, 0.86), u * a))
	elif id == "dead":
		for j in 5:
			c.draw_line(Vector2(474 + 19 * j, y - 4), Vector2(474 + 19 * j, y - 18 - 4.0 * j), Color(LIGHT if j < g.keys.dead else DIM, (1.0 if j < g.keys.dead else 0.6) * u * a), 9.0)
	if id == "music" or id == "sounds":
		for j in 10:
			var on: bool = j < set_[id]
			c.draw_line(Vector2(440 + 19 * j, y - 4), Vector2(440 + 19 * j, y - 18 - 2.6 * j), Color(LIGHT if on else DIM, (1.0 if on else 0.6) * u * a), 9.0)
	elif set_.has(id) and page == "settings":
		_words(title_font, "On" if set_[id] else "Off", Vector2(436, y), 52, Color(LIGHT if set_[id] else Color(0.72, 0.77, 0.86), u * a))

## the sign over the tower's door: a diamond with a slit of light through it
func _sign(o: Vector2, burst: float, a: float) -> void:
	var tall := 34.0 + 90.0 * burst
	for w in [[20.0, 0.12], [10.0, 0.25], [4.0, 1.0]]:      # wide and faint to thin and bright
		var half: float = w[0] * (0.5 + 1.0 * burst)
		c.draw_colored_polygon(PackedVector2Array([o + Vector2(0, -tall), o + Vector2(half, 0), o + Vector2(0, tall), o + Vector2(-half, 0)]),
			Color(LIGHT.lerp(Color.WHITE, 0.5 if w[0] < 5.0 else 0.0), w[1] * a))
	var r := 16.0
	c.draw_colored_polygon(PackedVector2Array([o + Vector2(0, -r), o + Vector2(r, 0), o + Vector2(0, r), o + Vector2(-r, 0)]), Color(INK, 0.85 * a))
	c.draw_polyline(PackedVector2Array([o + Vector2(0, -r), o + Vector2(r, 0), o + Vector2(0, r), o + Vector2(-r, 0), o + Vector2(0, -r)]), Color(LIGHT, a), 3.2, true)
	c.draw_colored_polygon(PackedVector2Array([o + Vector2(0, -7), o + Vector2(5, 0), o + Vector2(0, 7), o + Vector2(-5, 0)]), Color(1, 1, 1, a))

func _words(f: Font, s: String, p: Vector2, size: int, col: Color) -> void:
	c.draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, Color(INK, col.a * col.a))
	c.draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
