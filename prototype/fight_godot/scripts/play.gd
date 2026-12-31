extends "res://scripts/showcase.gd"
## The playable fight. Combat decides, this file shows it: clips, impacts, camera scenes and the bars.
## "-- --log" prints every event; "-- --auto" lets a simple script play (for checking).
## "-- --only=m_hook" makes Matron repeat one attack, for practice.

var c := Combat.new()
var brain := MatronBrain.new(randi())
var press := {attack=0, guard=0, step=0, jump=0, two_taps=0}
var scene := true
var ended := ""
var flip := false
var hud := Control.new()
var shown := {boy=100.0, foe=Combat.FOE_HP}
var help := 900

func _ready() -> void:
	build(); big = true; title.visible = false
	for a in OS.get_cmdline_user_args(): if a.begins_with("--only="): brain.only = a.trim_prefix("--only=")
	c.log_on = "--log" in OS.get_cmdline_user_args()
	boy = add_fighter("b", c.boy.x, 1); bot = add_fighter("m", 900, -1)
	cam.position = Vector2(0, -345); cam.zoom = Vector2(0.62, 0.62)
	var layer := CanvasLayer.new(); layer.layer = 2; add_child(layer)
	hud.set_anchors_preset(Control.PRESET_FULL_RECT); hud.mouse_filter = Control.MOUSE_FILTER_IGNORE; hud.draw.connect(_draw_hud); layer.add_child(hud)
	ticked.connect(_step)
	bot.loop = "walk"; dark = 0.3
	while bot.position.x > c.foe.x: bot.position.x -= 7.5; await ticked
	bot.loop = "fight"; scene = false

func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_pressed() and not e.is_echo():
		if e.physical_keycode == KEY_R: get_tree().reload_current_scene()
		if e.physical_keycode == KEY_ESCAPE: get_tree().quit()

func _input(e: InputEvent) -> void:
	if not e.is_pressed() or e.is_echo(): return
	var k := ""
	if e is InputEventKey:
		k = {KEY_J: "attack", KEY_K: "guard", KEY_SHIFT: "step", KEY_SPACE: "jump", KEY_W: "jump", KEY_UP: "jump", KEY_H: "two_taps"}.get(e.physical_keycode, "")
	elif e is InputEventMouseButton: k = {MOUSE_BUTTON_LEFT: "attack", MOUSE_BUTTON_RIGHT: "guard"}.get(e.button_index, "")
	if k != "": press[k] = 9   # remembered for 9 frames, so an early press still counts

static func key(k: Key) -> bool: return Input.is_physical_key_pressed(k)

func _keys() -> Dictionary:
	var left := key(KEY_A) or key(KEY_LEFT); var right := key(KEY_D) or key(KEY_RIGHT)
	var i := {dir=int(right) - int(left), guard=key(KEY_K) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT), attack=key(KEY_J) or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT),
		guard_press=press.guard == 9, attack_press=press.attack > 0, step=press.step > 0, jump=press.jump > 0, two_taps=press.two_taps > 0}
	return i

func _auto() -> Dictionary:
	var i := {dir=0, guard=false, attack=false, guard_press=false, attack_press=false, step=false, jump=false, two_taps=false}
	var f := c.foe
	if "--clumsy" in OS.get_cmdline_user_args(): i.dir = c.side() if c.gap() > 300.0 else 0; return i
	if f.state == "attack" and f.t < Combat.FOE[f.move].startup:
		var left: int = Combat.FOE[f.move].startup - f.t
		match Combat.FOE[f.move].kind:
			"normal": i.guard_press = left == 5 and randf() < 0.8
			"thrust": i.step = left == 4; i.dir = c.side()
			"sweep": i.jump = left == 12
			"grab": i.step = left == 4; i.dir = -c.side()
	elif f.state in ["rest", "broken"]:
		if c.gap() > 210.0: i.dir = c.side()
		else: i.attack_press = true
	return i

func _step() -> void:
	hud.queue_redraw()
	if scene or ended != "": return
	help = maxi(help - 1, 0)
	var i := _auto() if "--auto" in OS.get_cmdline_user_args() else _keys()
	brain.think(c); c.tick(i)
	for k in press: press[k] = maxi(press[k] - 1, 0)
	for e in c.events.duplicate():
		if e.kind in ["swing", "step", "jump", "guard", "taps"]: for k in {swing=["attack"], step=["step"], jump=["jump"], guard=["guard"], taps=["two_taps"]}[e.kind]: press[k] = 0
		_show(e)
		if scene: return
	_sync()

## Plays a clip in place: Combat owns the travel. With `startup`, the wind-up is stretched and the snap stays fast.
func act(n: Fighter, name_: String, startup := -1, spd := 1.0) -> void:
	var k: Dictionary = Moves.CLIPS[name_]; var hit_at: int = 24 if name_ == "m_whirl" else k.get("hit", -1)
	var ks := []; var wind := 1.0
	for q in k.keys: if q[0] < hit_at: wind = q[0]
	var snap := mini(4, startup - 1)
	for q in k.keys:
		var p := Moves.pose(q[2], q[3]); p.x = 0.0
		var at: float = q[0]
		if startup > 0: at = maxf(1.0, at / wind * (startup - snap)) if at < hit_at else startup + (at - hit_at)
		ks.append([at, q[1], p])
	n.play_keys(name_, ks, [], spd)

func relax(n: Fighter) -> void:
	if n.clip in ["", "rest"]: return
	var p: Dictionary = n.call("_" + n.loop); p.x = 0.0
	n.play_keys("rest", [[7, "s", p]], [])

func _sync() -> void:
	var b := c.boy; var f := c.foe
	boy.position.x = b.x; bot.position.x = f.x
	if b.state != "counter": boy.facing = b.face
	bot.facing = f.face
	match b.state:
		"idle":
			boy.loop = "run" if b.run != 0 else "idle"
			if b.run != 0 and boy.clip != "": boy.settle()
			elif boy.clip in ["guard", "deflect_a", "deflect_b", "guard_hit", "kneel", "jump", "two_taps", "thrown"]: relax(boy)
		"air":
			boy.clip = ""; boy.loop = "jump"; boy.lift = b.y
	if f.state == "ready":
		var walking := c.gap() > 490.0
		var want := "walk" if walking and f.phase == 1 else ("fight" if f.phase == 1 else "wild")
		if bot.loop != want: bot.loop = want

func _show(e: Dictionary) -> void:
	var b := c.boy; var f := c.foe
	boy.position.x = b.x; bot.position.x = f.x; boy.facing = b.face; bot.facing = f.face
	var mid := boy.chest() + Vector2(70 * c.side(), -20)
	match e.kind:
		"swing": act(boy, e.move, Combat.BOY[e.move].startup)
		"foe_swing":
			act(bot, e.move, Combat.FOE[e.move].startup)
			if e.move == "m_leap": mist(bot, 1.2)
		"tell":
			act(bot, "m_taps")
			for q in 2: after(12 + 18 * q, func() -> void:
				if c.foe.state == "tell": kick = 0.014; shake = 3; add_fx("sparks", Vector2(bot.tip("foot").x, 0), 0.35, Vector2.UP, RED); mist(bot, 0.4)
				if c.foe.state == "tell" and q == 1: add_fx("alert", bot.head_top() + Vector2(0, -70), 1.0))
		"step": act(boy, "step" if e.dir == c.side() else "step_back", -1, 1.5); ghosts(boy, 5, 2); mist(boy, 0.5)
		"jump": ghosts(boy, 4, 2); mist(boy, 0.6)
		"landed": boy.clip = ""; boy.loop = "idle"; mist(boy, 0.7)
		"guard": act(boy, "guard", -1, 1.6)
		"taps": act(boy, "two_taps", -1, 1.8)
		"healed": spark_at = boy.chest(); spark_power = 1.2
		"hit":
			if e.who == "foe":
				if e.resting: act(bot, "m_hit", -1, 1.3)
				impact(boy.tip("fist" if e.move == "light1" else "jfist"), Vector2(b.face, 0.2), 3 if e.move == "heavy" else (2 if e.move == "light3" else 1), bot)
			else: _boy_hit(e.move)
		"guarded":
			if e.by == "foe": act(bot, "m_guard" if flip else "m_guard2", -1, 1.4); flip = not flip; impact(boy.tip("jfist"), Vector2(-b.face, -0.5), 1, boy, RED)
			else: act(boy, "guard_hit", -1, 1.4); impact(mid, Vector2(f.face, 0.2), 1, boy, Color("#c8d4e6")); mist(boy, 0.7)
		"deflected":
			if e.by == "foe": act(bot, "m_guard", -1, 1.4); act(boy, "hurt", -1, 1.6); impact(mid, Vector2(f.face, -0.5), 2, boy, RED)
			else: act(boy, "deflect_a" if flip else "deflect_b", -1, 1.4); flip = not flip; impact(mid, Vector2(f.face, -0.7), 2, bot); mist(boy, 0.6)
		"countered":
			if e.attack == "thrust": act(boy, "counter", 4); act(bot, "m_pinned"); mist(boy, 1.6)
			else: act(bot, "m_hit", -1, 1.0); ghosts(boy, 4, 2)
			impact(boy.tip() if e.attack == "thrust" else bot.head_top(), Vector2(b.face, -0.4), 3, bot)
		"broken":
			shake = 9
			if e.who == "foe": act(bot, "m_broken"); add_fx("alert", bot.head_top(), 0.8)
			else: boy.play_keys("kneel", [[4, "x", Moves.pose("KNEEL", {mood="hard"})], [400, "l", Moves.pose("KNEEL", {mood="hard"})]], [])
		"recovered": relax(bot)
		"memory_rise": _scene_revive()
		"finisher": _scene_finish(e.last)
		"defeated": if e.who == "boy": _scene_lost()

func _boy_hit(move: String) -> void:
	var thrown: bool = Combat.FOE[move].kind == "grab"
	# A throw: the rules have already moved him behind her, so the drawing starts in front and flies over.
	var d: float = (330.0 + absf(bot.position.x - c.boy.x)) if thrown else 0.0
	impact(boy.chest() + Vector2(bot.facing * d, 0), Vector2(c.foe.face, -0.2), 2 if Combat.FOE[move].damage < 20.0 else 3, boy, Color("#ff3355"))
	if thrown:
		boy.facing = -bot.facing
		var down := func(r: float, x: float, more := {}) -> Dictionary: var p := {r=r, x=x, mood="shout"}; p.merge(more); return Moves.pose("DOWN", p)
		boy.play_keys("thrown", [[9, "o", down.call(10.0, -d * 0.86, {y=0.0})], [18, "l", down.call(110.0, -d * 0.45, {y=-470.0})], [28, "i", down.call(270.0, 0.0)], [42, "l", down.call(270.0, 0.0)], [60, "s", Moves.pose("READY", {r=360.0})]], [])
		boy.keys[0][2].x = -d; boy.cur.x = -d; boy.apply(boy.cur)
		act(bot, "m_hook"); bot.f = 10.0; ghosts(boy, 9, 2, RED)
	elif c.boy.state != "broken": act(boy, "hurt", -1, 1.5)

## He goes down: a plain fall, or the end of a throw that is already in the air.
func _fall(spd: float) -> void:
	if boy.clip == "thrown":
		scene = true
		while boy.f < 29.0: await ticked
		shake = 12; mist(boy, 1.6); _enter()
		boy.cur.r = -90.0; boy.play_keys("lie", [[1, "l", Moves.pose("DOWN")], [900, "l", Moves.pose("DOWN")]], [])
	else: _enter(); boy.play("fall", spd); mist(boy, 1.2)

func _enter() -> void:
	scene = true; boy.loop = "idle"
	for n: Fighter in [boy, bot]: n.cur.x = 0.0; n.cur.r = 0.0; n.cur.y = 0.0; n.cur.air = 0.0; n.trail_pts.clear()

func _leave() -> void:
	for n: Fighter in [boy, bot]: n.settle(); n.cur.r = 0.0
	c.boy.x = clampf(boy.position.x, -Combat.EDGE, Combat.EDGE); c.foe.x = clampf(bot.position.x, -Combat.EDGE, Combat.EDGE)
	boy.loop = "idle"; bot.loop = "wild" if c.foe.phase == 2 else "fight"
	goal.bars = 0.0; goal.gray = 0.0; dark = 0.55 if c.foe.phase == 2 else 0.3; free_cam()
	for k in press: press[k] = 0
	brain.delay = 40; scene = false

func _scene_revive() -> void:
	scene = true; await _fall(1.3); bot.play_keys("rest", [[8, "s", bot.call("_" + ("wild" if bot.torn else "fight"))]], [])
	await wait(30)
	await _revive(false); _leave()

func _scene_lost() -> void:
	scene = true; await _fall(1.1); goal.gray = 0.9; goal.bars = 0.1; dark = 0.8
	glide(boy.position + Vector2(-140 * boy.facing, -240), 0.85, 0.05); await wait(80); ended = "Matron keeps him.  R: fight again"

func _scene_finish(last: bool) -> void:
	_enter(); bot.play("m_broken"); bot.f = 20.0
	if last: await _final(); ended = "Matron is down.  R: fight again"; return
	var at := await strike(boy, bot, "light3", 50, 1.4)
	impact(at, Vector2(boy.facing, 0.3), 4, bot); await wait(14)
	await _tear(); _leave()

func _bar(at: Vector2, w: float, h: float, u: float, col: Color, back := -1.0) -> void:
	hud.draw_rect(Rect2(at - Vector2(2, 2), Vector2(w + 4, h + 4)), Color(0.05, 0.07, 0.13, 0.75))
	if back > u: hud.draw_rect(Rect2(at, Vector2(w * back, h)), Color(0.95, 0.9, 0.82, 0.8))
	hud.draw_rect(Rect2(at, Vector2(w * clampf(u, 0, 1), h)), col)

## Posture grows from the middle outwards.
func _posture(mid: Vector2, w: float, u: float) -> void:
	if u <= 0.01: return
	hud.draw_rect(Rect2(mid - Vector2(w * 0.5 + 2, 5), Vector2(w + 4, 10)), Color(0.05, 0.07, 0.13, 0.55))
	hud.draw_rect(Rect2(mid - Vector2(w * u * 0.5, 3), Vector2(w * u, 6)), Color("#ffb347").lerp(Color("#ff3a2e"), clampf(u * 1.6 - 0.6, 0, 1)))
	hud.draw_rect(Rect2(mid - Vector2(1.5, 7), Vector2(3, 14)), Color("#fff2dc"))

func _text(at: Vector2, s: String, size := 20, center := false, col := Color("#f4f7fb")) -> void:
	var f := ThemeDB.fallback_font; var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var p := at - Vector2(w * 0.5 if center else 0.0, 0)
	hud.draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 8, Color("#10141d")); hud.draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

func _draw_hud() -> void:
	shown.boy = move_toward(shown.boy, c.boy.hp, 0.6); shown.foe = move_toward(shown.foe, c.foe.hp, 0.8)
	if ended != "": _text(Vector2(640, 360), ended, 34, true); return
	if scene: return
	_text(Vector2(48, 52), "Matron", 22)
	for i in c.foe.lives: hud.draw_rect(Rect2(140 + i * 22, 37, 14, 14), Color("#d3203f"))
	_bar(Vector2(48, 64), 380, 9, c.foe.hp / c.foe.max, Color("#d3203f"), shown.foe / c.foe.max)
	_posture(Vector2(660, 40), 400, c.foe.post / 100.0)
	_bar(Vector2(48, 664), 300, 11, c.boy.hp / 100.0, Color("#2ad0a8"), shown.boy / 100.0)
	for i in 2: hud.draw_rect(Rect2(48 + i * 22, 640, 14, 14), Color("#9fc0ff") if i < 2 - c.revivals else Color(0.05, 0.07, 0.13, 0.7))
	_posture(Vector2(640, 668), 360, c.boy.post / 100.0)
	if c.foe.state == "broken": _text(Vector2(640, 600), "Attack now to finish", 28, true, Color("#ffd9a0"))
	if help > 0: _text(Vector2(640, 706), "A D move    J hit, hold for heavy    K guard    Shift step    Space jump    H two taps to heal", 17, true)
