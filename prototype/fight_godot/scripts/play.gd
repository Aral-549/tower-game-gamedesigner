extends "res://scripts/showcase.gd"
## The playable fight. Combat decides, this file shows it: clips, impacts, camera scenes and the bars.
## "-- --log" prints every event; "-- --auto" lets a simple script play (for checking).
## "-- --only=m_hook" makes Matron repeat one attack, for practice.

var c := Combat.new()
var brain := MatronBrain.new(randi())
var press := {attack=0, guard=0, step=0, jump=0, two_taps=0, ability=0, ability_next=0}
var twin: Fighter = null   # Moth's projected copy
var twin_look := ShaderMaterial.new()
var past: Array = []       # his last poses; the copy plays them half a beat late
var claw := Sprite2D.new() # the claw while it is out on its cable
var claw_from := 0
const NAMES := {hook="Rail Hook", pulse="Pulse Palm", double="Moth Double"}
var scene := true
var ended := ""
var flip := false
var hud := Control.new()
var shown := {boy=100.0, foe=Combat.FOE_HP}
var help := 900
var clang := Color("#bfe6ff")
var held := false              # his claw is in her
var core_out := false          # last life: her core is in his hand, still wired to her
var wire := Node2D.new()
const SAVE := "user://boy.cfg"

func _ready() -> void:
	build(); big = true; title.visible = false
	for a in OS.get_cmdline_user_args(): if a.begins_with("--only="): brain.only = a.trim_prefix("--only=")
	var cfg := ConfigFile.new()
	if cfg.load(SAVE) == OK: c.arise_total = int(cfg.get_value("boy", "arise_total", 0))
	for a in OS.get_cmdline_user_args(): if a.begins_with("--arise="): c.arise_total = int(a.trim_prefix("--arise="))   # for trying the later stages
	c.rng.randomize()
	c.log_on = "--log" in OS.get_cmdline_user_args()
	boy = add_fighter("b", c.boy.x, 1); boy.thread = _thread(c.arise_total); bot = add_fighter("m", 900, -1)
	cam.position = Vector2(0, -345); cam.zoom = Vector2(0.62, 0.62)
	var layer := CanvasLayer.new(); layer.layer = 2; add_child(layer)
	hud.set_anchors_preset(Control.PRESET_FULL_RECT); hud.mouse_filter = Control.MOUSE_FILTER_IGNORE; hud.draw.connect(_draw_hud); layer.add_child(hud)
	wire.z_index = 28; wire.draw.connect(_draw_wire); world.add_child(wire)
	Fighter.dress(claw, "b_jhand0"); claw.scale = Vector2(0.8, 0.8); claw.z_index = 29; claw.visible = false; world.add_child(claw)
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
		k = {KEY_J: "attack", KEY_K: "guard", KEY_SHIFT: "step", KEY_SPACE: "jump", KEY_W: "jump", KEY_UP: "jump", KEY_H: "two_taps", KEY_L: "ability", KEY_E: "ability", KEY_I: "ability_next", KEY_Q: "ability_next"}.get(e.physical_keycode, "")
	elif e is InputEventMouseButton: k = {MOUSE_BUTTON_LEFT: "attack", MOUSE_BUTTON_RIGHT: "guard"}.get(e.button_index, "")
	if k != "": press[k] = 9   # remembered for 9 frames, so an early press still counts

static func key(k: Key) -> bool: return Input.is_physical_key_pressed(k)

func _keys() -> Dictionary:
	var left := key(KEY_A) or key(KEY_LEFT); var right := key(KEY_D) or key(KEY_RIGHT)
	var i := {dir=int(right) - int(left), guard=key(KEY_K) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT), attack=key(KEY_J) or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT),
		guard_press=press.guard == 9, attack_press=press.attack > 0, step=press.step > 0, jump=press.jump > 0, two_taps=press.two_taps > 0, ability=press.ability > 0, ability_next=press.ability_next == 9}
	return i

func _auto() -> Dictionary:
	var i := {dir=0, guard=false, attack=false, guard_press=false, attack_press=false, step=false, jump=false, two_taps=false, ability=randf() < 0.02, ability_next=randf() < 0.01}
	var f := c.foe
	if "--clumsy" in OS.get_cmdline_user_args(): i.dir = c.side() if c.gap() > 400.0 else 0; return i
	if f.state == "attack" and f.t < Combat.FOE[f.move].startup:
		var left: int = Combat.FOE[f.move].startup - f.t
		match Combat.FOE[f.move].kind:
			"normal": i.guard_press = left == 5 and randf() < 0.8
			"thrust": i.step = left == 4; i.dir = c.side()
			"sweep": i.jump = left == 12
			"grab": i.step = left == 4; i.dir = -c.side()
	elif c.boy.state == "seize": i.attack_press = c.boy.t == 30
	elif f.state in ["rest", "broken", "ready", "defend"]:
		if c.gap() > 430.0: i.dir = c.side()
		else: i.attack_press = c.frame % 2 == 0
	return i

func _step() -> void:
	hud.queue_redraw(); wire.queue_redraw(); _gear()
	if scene or ended != "": return
	help = maxi(help - 1, 0)
	var i := _auto() if "--auto" in OS.get_cmdline_user_args() else _keys()
	brain.think(c); c.tick(i)
	for k in press: press[k] = maxi(press[k] - 1, 0)
	for e in c.events.duplicate():
		if e.kind in ["swing", "step", "jump", "guard", "taps", "arm"]: for k in {swing=["attack"], step=["step"], jump=["jump"], guard=["guard"], taps=["two_taps"], arm=["ability"]}[e.kind]: press[k] = 0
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
			boy.clip = ""; boy.loop = "dive" if b.dive else "jump"; boy.lift = b.y
		"seize": _grip()
	if f.state in ["defend", "glint"] and bot.loop != "ward": bot.loop = "ward"
	if f.state == "ready":
		var walking := c.her_gap() > 560.0
		var want := "walk" if walking and f.phase == 1 else ("ward" if c.her_gap() < 520.0 else ("fight" if f.phase == 1 else "wild"))
		if bot.loop != want: bot.loop = want

func _show(e: Dictionary) -> void:
	var b := c.boy; var f := c.foe
	boy.position.x = b.x; bot.position.x = f.x; boy.facing = b.face; bot.facing = f.face
	var mid := boy.chest() + Vector2(70 * c.side(), -20)
	match e.kind:
		"swing":
			act(boy, "light1" if c.dead > 0 else e.move, Combat.BOY[e.move].startup)      # with a dead arm he only has his own hand
			if e.move in ["elbow", "answer"]: ghosts(boy, 4, 2); mist(boy, 0.6)
			if e.move == "drop": shake = 10; mist(boy, 1.8)
		"dive": boy.clip = ""; ghosts(boy, 5, 2)
		"arm": act(boy, e.arm); claw_from = c.frame
		"hook":
			if e.hit: impact(claw.position, Vector2(b.face, 0), 2, bot, clang); ghosts(boy, 6, 2)
			else: act(boy, "hook_miss")
		"hook_in": mist(boy, 1.4); shake = 6; act(bot, "m_hit", -1, 1.4)
		"pulse": _pulse_shown(e.hit)
		"double": _twin_on()
		"double_hit":
			impact(Vector2(twin.position.x if twin else b.x, -230), Vector2(f.face, 0), 2, null, Color("#5fe9ff")); _twin_off()
		"double_gone": _twin_off()
		"arm_dead": add_fx("mist", boy.tip("jfist"), 1.0, Vector2(-b.face, -1)); add_fx("sparks", boy.tip("jfist"), 0.6, Vector2.DOWN)
		"arm_back": add_fx("glint", boy.tip("jfist"), 0.7, Vector2.RIGHT, Color("#ffb347"))
		"foe_swing":
			act(bot, e.move, Combat.FOE[e.move].startup)
			if e.move == "m_leap": mist(bot, 1.2)
		"tell":
			act(bot, "m_taps")
			for q in 2: after(12 + 18 * q, func() -> void:
				if c.foe.state == "tell": kick = 0.014; shake = 3; add_fx("sparks", Vector2(bot.tip("foot").x, 0), 0.35, Vector2.UP, RED); mist(bot, 0.4)
				if c.foe.state == "tell" and q == 1: add_fx("alert", bot.head_top() + Vector2(0, -70), 1.0))
		"glint": act(bot, "m_glint", -1, 1.2); spark_at = bot.tip("jfist"); spark_power = 1.4; add_fx("glint", bot.tip("hook"), 1.0, Vector2.RIGHT, clang)
		"her_turn": relax(bot)
		"seize": _seize_shown(e)
		"core_loose": _core_loose()
		"tore_free":
			held = false; core_out = false; slow = 1; goal.gray = 0.0; free_cam(); dark = 0.55 if f.phase == 2 else 0.3
			act(bot, "m_parry", -1, 1.0); act(boy, "hurt", -1, 1.2); impact(mid, Vector2(f.face, -0.3), 2, boy, clang)
		"step": act(boy, "step" if e.dir == c.side() else "step_back", -1, 1.5); ghosts(boy, 5, 2); mist(boy, 0.5)
		"jump": ghosts(boy, 4, 2); mist(boy, 0.6)
		"landed": boy.clip = ""; boy.loop = "idle"; mist(boy, 0.7)
		"guard": act(boy, "guard", -1, 1.6)
		"taps": act(boy, "two_taps", -1, 1.8)
		"healed": spark_at = boy.chest(); spark_power = 1.2
		"hit":
			if e.who == "foe":
				if e.resting: act(bot, "m_hit", -1, 1.3)
				var line: Dictionary = {light3=Vector2(1, -0.5), heavy=Vector2(1, 0.1), drop=Vector2(0.5, 1), rake=Vector2(1, -0.9), answer=Vector2(1, 0.35)}
				if line.has(e.move) and c.dead == 0: add_fx("arc", bot.chest(), 0.75 if e.move in ["heavy", "drop"] else 0.5, line[e.move] * Vector2(b.face, 1), Color("#ffb070"))
				impact(_contact(e.move), Vector2(b.face, 0.2), 3 if e.move == "heavy" else (2 if e.move == "light3" else 1), bot)
			else: _boy_hit(e.move)
		"guarded":
			if e.by == "foe":
				if f.state != "tell" and f.state != "attack":
					match e.style:
						"turn": _block("m_turn", e.move, 1.2)
						"slide": _block("m_slide", e.move, 1.1); mist(bot, 0.9)
						_: _block({light2="m_guard_high", light3="m_guard_low", drop="m_guard_low", rake="m_guard_low"}.get(e.move, "m_guard"), e.move, 1.2)
				impact(_contact(e.move), Vector2(-b.face, -0.9 if e.style == "turn" else -0.3), 2 if e.move == "heavy" else 1, bot, clang)
			else: act(boy, "guard_hit", -1, 1.4); impact(mid, Vector2(f.face, 0.2), 1, boy, Color("#c8d4e6")); mist(boy, 0.7)
		"deflected":
			if e.by == "foe": act(bot, "m_parry", -1, 1.2); act(boy, "hurt", -1, 1.6); impact(mid, Vector2(f.face, -0.5), 2, boy, RED)
			else: act(boy, "deflect_a" if flip else "deflect_b", -1, 1.4); flip = not flip; impact(mid, Vector2(f.face, -0.7), 2, bot); mist(boy, 0.6)
		"countered":
			if e.attack == "thrust": act(boy, "counter", 4); act(bot, "m_pinned"); mist(boy, 1.6)
			else: act(bot, "m_hit", -1, 1.0); ghosts(boy, 4, 2)
			impact(boy.tip() if e.attack == "thrust" else bot.head_top(), Vector2(b.face, -0.4), 3, bot)
		"broken":
			shake = 9
			if e.who == "foe": act(bot, "m_broken"); spark_power = 1.2
			else: boy.play_keys("kneel", [[4, "x", Moves.pose("KNEEL", {mood="hard"})], [400, "l", Moves.pose("KNEEL", {mood="hard"})]], [])
		"recovered": relax(bot)
		"memory_rise": _scene_revive(e)
		"finisher": _scene_finish(e.last)
		"defeated": if e.who == "boy": _scene_lost()

## Her staff is on his fist in the very frame of the blow, and the freeze frame holds that picture.
func _block(clip: String, move: String, spd: float) -> void:
	var u := float(Combat.BOY[move].startup)
	if boy.clip != "" and boy.keys.size() > 1: boy.f = maxf(boy.f, u); boy.apply(boy.at_frame(boy.f))
	act(bot, clip, -1, spd); bot.f = bot.keys[1][0]
	var p: Dictionary = bot.keys[1][2]; var fist := _contact(move)
	var dx := clampf((fist.x - bot.staff_near(fist, p).x) * bot.facing, -110.0, 110.0)
	for i in range(1, bot.keys.size()): bot.keys[i][2].x += dx * (1.0 if i < bot.keys.size() - 1 else 0.0)
	bot.apply(bot.at_frame(bot.f))

## The part of him that touches her: the elbow for the elbow, else a fist.
func _contact(move: String) -> Vector2:
	if move == "elbow" and c.dead == 0: return boy.global_transform * ((boy.solve(boy.cur).fore_j as Transform2D) * Vector2(0, -20))
	return boy.tip(_fist(move))

func _fist(move: String) -> String: return "fist" if move == "light1" or c.dead > 0 else "jfist"

## Everything the arm drags along: the dead hang, the flying claw, the projected copy.
func _gear() -> void:
	var b := c.boy
	var hang: bool = c.dead > 0 and not scene and b.state in ["idle", "attack", "step", "air", "hurt", "arm"] and not (b.state == "arm" and b.t < Combat.ARM[b.move].till)
	boy.limp = move_toward(boy.limp, 1.0 if hang else 0.0, 0.12)
	if c.dead > 0 and not scene and c.dead % 14 == 0: add_fx("mist", boy.tip("jfist"), 0.3, Vector2(-boy.facing, -1))
	var t := c.frame - claw_from
	var out: bool = b.state == "arm" and b.move == "hook" and t >= 8 and not scene and t < 28
	claw.visible = out; boy.parts.hand_j.visible = not out
	if out:
		var hand: Vector2 = boy.global_transform * (boy.solve(boy.cur).hand_j as Transform2D).origin; var far := Vector2(b.x + b.face * minf(c.gap(), Combat.ARM.hook.reach), -250)
		if b.hooked: far = bot.chest()
		var u := clampf((t - 7) / 9.0, 0.0, 1.0)
		if t > 16 and not b.hooked: u = clampf(1.0 - (t - 16) / 11.0, 0.0, 1.0)
		claw.position = hand.lerp(far, u); claw.rotation = (far - hand).angle() - PI / 2.0
	past.append([boy.cur, boy.facing])
	if past.size() > 9: past.pop_front()
	if twin:
		twin.facing = past[0][1]; var p: Dictionary = past[0][0].duplicate(); p.x = 0.0; twin.apply(p)
		twin_look.set_shader_parameter("t", c.frame / 3.0)

func _twin_on() -> void:
	if twin: twin.queue_free()
	twin = Fighter.new(); world.add_child(twin); twin.setup("b", c.copy.x, boy.facing); twin.z_index = 9
	twin_look = ShaderMaterial.new(); twin_look.shader = load("res://shaders/figure.gdshader")
	twin_look.set_shader_parameter("scan", 1.0); twin_look.set_shader_parameter("col", Color(0.36, 0.92, 1.0, 0.9))
	twin.body.material = twin_look; twin.glow.visible = false
	add_fx("glint", moth.position, 0.8, Vector2.RIGHT, Color("#5fe9ff")); add_fx("pool", Vector2(c.copy.x, 2), 0.5, Vector2.RIGHT, Color("#5fe9ff"))

## The copy slides apart in slices.
func _twin_off() -> void:
	if not twin: return
	var n := twin; var look := twin_look; twin = null
	for i in 14: look.set_shader_parameter("tear", (i + 1) / 14.0); await ticked
	n.queue_free()

## The palm opens and every light near goes out, then comes back in two steps.
func _pulse_shown(got: bool) -> void:
	var at := boy.tip("jfist"); var ice := Color("#8fe8ff"); var was := bot.power
	add_fx("hexa", at, 0.9, Vector2.RIGHT, ice); add_fx("pool", Vector2(at.x, 2), 0.9, Vector2.RIGHT, ice); shake = 9; stop = 5; spark_at = at; spark_power = 2.0
	if got: act(bot, "m_hit", -1, 0.8); bot.jitter = 5.0
	dark = 1.0; bot.power = 0.0
	after(16, func() -> void: if not scene: dark = 0.8; bot.power = was * 0.4)
	after(26, func() -> void: if not scene: dark = _night(); bot.power = was)

func _night() -> float: return 0.55 if c.foe.phase == 2 else 0.3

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
	scene = true; _twin_off(); claw.visible = false; boy.parts.hand_j.visible = true; boy.limp = 0.0; boy.loop = "idle"
	for n: Fighter in [boy, bot]: n.cur.x = 0.0; n.cur.r = 0.0; n.cur.y = 0.0; n.cur.air = 0.0; n.trail_pts.clear()

func _leave() -> void:
	for n: Fighter in [boy, bot]: n.settle(); n.cur.r = 0.0
	c.boy.x = clampf(boy.position.x, -Combat.EDGE, Combat.EDGE); c.foe.x = clampf(bot.position.x, -Combat.EDGE, Combat.EDGE)
	boy.loop = "idle"; bot.loop = "wild" if c.foe.phase == 2 else "fight"
	goal.bars = 0.0; goal.gray = 0.0; dark = 0.55 if c.foe.phase == 2 else 0.3; free_cam()
	for k in press: press[k] = 0
	brain.delay = 40; scene = false

func _scene_revive(e: Dictionary) -> void:
	scene = true; c.copy.left = 0; _twin_off(); claw.visible = false; boy.parts.hand_j.visible = true; boy.limp = 0.0; held = false; slow = 1
	var cfg := ConfigFile.new(); cfg.set_value("boy", "arise_total", e.total)
	if OS.get_cmdline_user_args().is_empty(): cfg.save(SAVE)      # only a real game counts, not tests
	bot.play_keys("rest", [[10, "s", bot.call("_" + ("wild" if bot.torn else "idle"))]], [])
	var from := frame
	await _fall(1.5); await over_or(boy, 26); await _arise(e.stage, e.n > 1, e.total)
	if c.log_on: print(JSON.stringify({stage="arise_shown", ticks=frame - from, look=e.stage}))
	var broken: bool = c.foe.state == "broken"
	_leave()
	if broken: bot.play("m_broken"); bot.f = 20.0

func over_or(n: Fighter, most: int) -> void:
	for i in most:
		if n.clip == "lie" or (n.clip == "fall" and n.f > 34.0): return
		await ticked

func _thread(total: int) -> Color: return Color("#e236d4").lerp(Color("#5b6273"), clampf(total / 9.0, 0.0, 1.0))

static func mix(a: Dictionary, b: Dictionary, u: float) -> Dictionary:
	var o := {}
	for k in b: o[k] = lerp(a[k], b[k], u) if b[k] is float or b[k] is Vector2 else (b[k] if u > 0.5 else a[k])
	return o

## contracts/combat_v2.md E, idea 1: the arm gets up first and brings him along.
## look 1: it helps him. 2: it hauls him. 3: it stands ready before he is awake.
func _arise(look: int, can_skip: bool, total: int) -> void:
	boy.settle(); boy.loop = ""; boy.cur.r = 0.0; press.attack = 0
	var s := boy.facing; var at := boy.position
	var hand := at + Vector2(-206 * s, -2)
	var lie := Moves.pose("DOWN"); var p := lie.duplicate()
	goal.gray = 0.82; goal.bars = 0.1; goal.lines = 0.0; dark = 0.9; moth_free = true; moth_goal = at + Vector2(-60 * s, -330)
	glide(at + Vector2(-90 * s, -150), 1.05, 0.045)
	# She thinks it is over and turns to go.
	bot.settle(); bot.facing = -bot.facing; bot.loop = "wild" if bot.torn else "walk"
	var quick: float = [1.0, 0.75, 0.6][look - 1]
	var skip := func() -> bool: return can_skip and press.attack > 0
	for i in int(24 * quick):
		boy.apply(lie.duplicate()); bot.position.x += 2.4 * bot.facing; await ticked
		if skip.call(): break
	# One finger, then the hand.
	for i in 22:
		if skip.call(): break
		p = lie.duplicate(); var on := i in [4, 5, 11, 12, 13, 17, 18, 19, 20, 21]
		p.fist = 1 if on else 0; p.ja = Vector2(-14 - (5 if on else 0), -10 - (8 if on else 0)); boy.cold = 0.7 if on else 0.15
		boy.apply(p); bot.position.x += 2.4 * bot.facing; await ticked
	# It swings over by itself and digs in.
	boy.cold = 1.0
	var up := Moves.pose("DOWN", {ja=Vector2(-104, -24), fist=0}); var dug := boy.aim(Moves.pose("DOWN", {fist=1, ja=Vector2(-200, -40)}), hand)
	for i in 14:
		if skip.call(): break
		boy.apply(mix(p, up, Moves.ease_of("o", i / 9.0)) if i < 9 else mix(up, dug, Moves.ease_of("x", (i - 8) / 5.0))); await ticked
	boy.apply(dug); stop = 4; shake = 7; spark_at = hand; spark_power = 1.0
	add_fx("sparks", hand, 0.45, Vector2(s, -1.4), clang); add_fx("mist", hand, 1.1, Vector2.LEFT); add_fx("mist", hand, 1.1, Vector2.RIGHT)
	bot.loop = "wild" if bot.torn else "idle"
	# Three pulls, like a jack. Everything else on him just hangs.
	var pulls := [Moves.pose("DOWN", {r=-60.0, y=140.0, x=-14.0, t=4.0, h=-14.0, bt=Vector2(-12, 8), ft=Vector2(-34, 46), fist=1}),
		Moves.pose("DOWN", {r=-30.0, y=104.0, x=-34.0, t=12.0, h=-24.0, bt=Vector2(-46, 40), ft=Vector2(-78, 84), fist=1}),
		Moves.pose("KNEEL", {x=-50.0, t=40.0, h=64.0, fist=1, heat=0.0, mood="closed"})]
	var a := dug
	for n in 3:
		if skip.call(): break
		var pull := int([12, 8, 7][look - 1]); var rest := int([8, 5, 2][look - 1])
		glide(at + Vector2(-60 * s, -190 - 40 * n), 1.0, 0.07)
		for i in pull + rest:
			p = mix(a, pulls[n], Moves.ease_of("x", minf((i + 1.0) / pull, 1.0)))
			p.ba = Vector2(-p.r + 10.0 * sin(i * 0.5) * (1.0 - float(i) / (pull + rest)), -6.0)
			boy.apply(boy.aim(p, hand)); boy.jitter = 1.0
			if i == 1: shake = 2.0 + look; add_fx("sparks", boy.tip("jfist"), 0.2, Vector2(s, -1), clang)
			await ticked
		a = pulls[n]
	# Up. The head is still down.
	var slump := Moves.pose("NEUTRAL", {x=-30.0, t=30.0, h=62.0, ba=Vector2(2, -4), ja=Vector2(-10, -16), fist=1, heat=0.0, mood="closed"})
	if look == 3: slump = Moves.pose("BLOCK", {x=-10.0, t=22.0, h=66.0, ba=Vector2(6, -4), hs="open", heat=0.0, mood="closed"})
	var got_up := int([22, 15, 9][look - 1])
	for i in got_up:
		if skip.call(): break
		var u := (i + 1.0) / got_up
		p = mix(a, slump, Moves.ease_of("s" if look < 3 else "x", u)); p.ba = Vector2(4.0 * sin(i * 0.6), -4)
		if u < 0.45: p = boy.aim(p, hand)
		boy.apply(p); await ticked
	if look == 3: shake = 6; mist(boy, 0.8)
	bot.facing = -bot.facing      # she hears it
	# The hand rises in front of his face. His eyes open last, and the colour comes back without all of hers.
	var see: Dictionary = slump.duplicate() if look == 3 else Moves.pose("NEUTRAL", {x=-30.0, t=20.0, h=34.0, ba=Vector2(4, -8), ja=Vector2(-34, -112), fist=0, heat=0.0, mood="closed"})
	var ready_ := Moves.pose("READY", {x=-30.0})
	glide(at + Vector2(-20 * s, -330), 1.12, 0.09)
	var stare := int([42, 32, 24][look - 1]); var open := int([20, 20, 16][look - 1])
	for i in stare:
		if skip.call(): break
		p = mix(slump, see, Moves.ease_of("s", minf(i / 16.0, 1.0)))
		if i >= open:
			p.mood = "calm" if look == 1 else "hard"; p.h = lerpf(p.h, 16.0, Moves.ease_of("o", minf((i - open) / 8.0, 1.0)))
			goal.gray = 0.0; dark = 0.6
			if look < 3 and i > open + 8: p.fist = 1 if (i / 4) % 2 == 0 and look == 2 else 0
		boy.apply(p); await ticked
	var old := boy.thread; var now := _thread(total); a = boy.cur.duplicate()
	for i in 10:
		var u := (i + 1) / 10.0
		boy.thread = old.lerp(now, u); boy.cold = 1.0 - u; boy.apply(mix(a, ready_, Moves.ease_of("s", u))); await ticked
	boy.cold = 0.0; boy.thread = now; goal.gray = 0.0; moth_free = false

## Deathblow, first press. Time slows and her core is under his hand.
func _seize_shown(e: Dictionary) -> void:
	c.copy.left = 0; _twin_off(); boy.limp = 0.0
	held = true; slow = 2; goal.gray = 0.45; dark = 0.85; press.attack = 0
	boy.settle(); boy.clip = ""; boy.loop = ""
	act(bot, "m_seized"); c.boy.start = boy.cur.duplicate()
	glide(Vector2((c.boy.x + c.foe.x) * 0.5, -300), 0.98, 0.09, -3.0 * c.boy.face)

func _core() -> Vector2: return bot.core_at()

func _draw_wire() -> void:
	if claw.visible:
		var from: Vector2 = boy.global_transform * (boy.solve(boy.cur).hand_j as Transform2D).origin; var line := PackedVector2Array(); var loose := 0.0 if c.boy.hooked else 14.0
		for i in 25: line.append(from.lerp(claw.position, i / 24.0) + Vector2(0, loose * sin(PI * i / 24.0) * sin(i * 0.9 + c.frame * 0.8)))
		wire.draw_polyline(line, Color("#10141d"), 13.0, true); wire.draw_polyline(line, Color("#ffb347"), 5.0, true)
	if not core_out: return
	var a := _core(); var b := boy.tip("jfist"); var on := clampf(bot.power, 0.0, 1.0)
	for k in 3:
		var pts := PackedVector2Array(); var sag := 46.0 + 26.0 * k + 5.0 * sin(boy.clock * 0.3 + k)
		for i in 13: pts.append(a.lerp(b, i / 12.0) + Vector2(0, sag * sin(PI * i / 12.0)))
		wire.draw_polyline(pts, Color("#10141d"), 8.0, true); wire.draw_polyline(pts, Color("#5b2430").lerp(Color("#ff4a5c"), on * (0.6 + 0.4 * sin(boy.clock * 0.9 - k))), 2.6, true)
	var hexa := PackedVector2Array(); var small := PackedVector2Array()
	for i in 6: hexa.append(b + Vector2(25, 0).rotated(i * PI / 3.0)); small.append(b + Vector2(15, 0).rotated(i * PI / 3.0))
	wire.draw_colored_polygon(hexa, Color("#10141d")); wire.draw_colored_polygon(small, Color("#2b2f3c").lerp(Color("#ff5266"), on))

## The claw stays on her core while the rules wait for the next press.
func _grip() -> void:
	var b := c.boy; boy.clip = ""; boy.loop = ""
	var base := {front="PUNCH", counter="COIL", behind="PUNCH", air="VAULT"}[b.how] as String
	var more := {front={t=16.0, h=-4.0}, counter={t=30.0, h=-20.0, bt=Vector2(46, 20)}, behind={t=22.0, h=4.0, ba=Vector2(-70, -40)}, air={t=24.0, h=20.0, y=-60.0}}[b.how] as Dictionary
	if b.how == "air" and b.t > 9 or b.step_n > 1: base = "PUNCH"; more = {t=18.0, h=0.0}
	var p := Moves.pose(base, more); p.x = 0.0; p.fist = 0 if b.t < 7 and b.step_n == 1 else 1; p.mood = "hard"; p.heat = 0.5 + 0.4 * minf(b.t / 40.0, 1.0)
	var u := minf(b.t / 7.0, 1.0)
	p = boy.aim(p, Vector2(b.x + b.face * 150.0, -262) if b.step_n > 1 else _core())
	boy.apply(mix(b.start, p, Moves.ease_of("x", u)))
	if b.t == 6 and b.step_n == 1: impact(_core(), Vector2(b.face, 0), 2, bot, clang); boy.trail_pts.clear()
	boy.jitter = 1.5; bot.power = 0.7 + 0.5 * float(int(b.t / 3.0) % 2)
	if b.t % 9 == 0: add_fx("sparks", boy.tip("jfist"), 0.25, Vector2(-b.face, -0.8), clang)

## Last life, second press: the core comes away, still wired to her.
func _core_loose() -> void:
	impact(_core(), Vector2(-c.boy.face, -0.2), 3, bot, clang); fades.slices = 0.8; stop = 8; press.attack = 0
	act(bot, "m_struck", -1, 0.5); c.boy.start = boy.cur.duplicate(); core_out = true

func _scene_lost() -> void:
	scene = true; await _fall(1.1); goal.gray = 0.9; goal.bars = 0.1; dark = 0.8
	glide(boy.position + Vector2(-140 * boy.facing, -240), 0.85, 0.05); await wait(80); ended = "Matron keeps him.  R: fight again"

func _scene_finish(last: bool) -> void:
	scene = true; slow = 1; press.attack = 0
	if c.boy.how == "behind": bot.facing = boy.facing
	var at := _core(); var s := boy.facing
	if last: await _shut_off(at); ended = "Matron is down.  R: fight again"; return
	# The arm fires on the frame of the press.
	var p := boy.aim(Moves.pose("PUNCH", {t=40.0, h=6.0, x=26.0, fist=1}), at + Vector2(60 * s, -20))
	boy.cur = p; boy.apply(p); boy.play_keys("drive", [[12, "l", p], [20, "x", Moves.pose("READY", {t=-6.0, ja=Vector2(70, -60), x=-20.0, mood="shout"})], [34, "s", Moves.pose("READY", {x=-20.0})]], [])
	bot.play("m_struck")
	impact(at, Vector2(s, 0), 3, bot, clang); stop = 14; shake = 16; fades.slices = 0.25; silhouette(7, Color("#c9651a"))
	for k in 3: after(1 + 4 * k, func() -> void: add_fx("arc", at, 1.5 - 0.25 * k, [Vector2(s, -0.35), Vector2(s * 0.5, 1), Vector2(s, 0.55)][k], Color("#ffb070")))
	add_fx("sparks", at + Vector2(90 * s, -10), 1.5, Vector2(s, -0.2), clang)
	held = false; goal.gray = 0.0; glide(at + Vector2(40 * s, 0), 0.8, 0.1); await wait(40)
	boy.cur.x = 0.0; await slice_to(func() -> void: ward.visible = true; boy.position.x -= 250.0 * s)      # the cut hides that he is a step further back
	await _tear(); _leave()

## Third press on her last life: he closes his hand and the light goes out. No explosion.
func _shut_off(at: Vector2) -> void:
	var s := boy.facing; var hold := boy.cur.duplicate()
	impact(boy.tip("jfist"), Vector2(-s, -0.4), 2, null, clang); stop = 10; fades.slices = 1.0
	held = false; bot.play("m_off"); glide(at + Vector2(-30 * s, 10), 1.12, 0.05); goal.bars = 0.1; goal.gray = 0.7
	for i in 46:
		bot.power = maxf(0.0, 1.0 - i / 30.0) * (1.0 if i % 7 < 5 else 0.5); boy.apply(hold.duplicate()); await ticked
	bot.power = 0.0; core_out = false; add_fx("mist", boy.tip("jfist"), 0.3, Vector2(s, 0)); boy.play_keys("lower", [[30, "s", Moves.pose("NEUTRAL")]], []); goal.gray = 0.0; await over(boy)
	boy.loop = "stand"; dark = 0.5; moth_free = true; moth_goal = boy.position + Vector2(-170 * s, -330); glide(boy.position + Vector2(20 * s, -250), 0.9, 0.06); await wait(12)
	boy.play("two_taps", 1.3); await over(boy); goal.bars = 0.0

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

## The deathblow mark: four corners that close on her core while time runs out.
func _mark() -> void:
	var f := c.foe; var u := 0.0
	if f.state == "broken": u = 1.0 - float(f.t) / Combat.BROKEN
	elif c.boy.state == "seize" and c.boy.t >= Combat.SEIZE_FROM: u = 1.0 - float(c.boy.t - Combat.SEIZE_FROM) / (Combat.SEIZE_FOR - Combat.SEIZE_FROM)
	else: return
	var at := (_core() - cam.position) * cam.zoom.x + Vector2(640, 360)
	var r := 20.0 + 46.0 * u; var red := Color("#ff2f45"); var near: bool = c.gap() < Combat.HOLD_FROM or f.state != "broken"
	if not near: red.a = 0.45
	for q in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var k: Vector2 = at + q * r
		for w in [[7.0, Color(0.05, 0.06, 0.1, red.a * 0.8)], [3.0, red]]: hud.draw_polyline(PackedVector2Array([k - Vector2(q.x * 15, 0), k, k - Vector2(0, q.y * 15)]), w[1], w[0], true)
	hud.draw_rect(Rect2(at - Vector2(5, 5), Vector2(10, 10)), red)
	if near: _text(at + Vector2(0, r + 34), "J", 24, true, Color("#fff2f2"))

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
	var hot: float = c.heat / 100.0
	_bar(Vector2(48, 684), 300, 6, hot, Color("#6d7688") if c.dead > 0 else Color("#ffb347").lerp(Color("#ff4a2a"), hot))
	_text(Vector2(104, 655), "arm dead" if c.dead > 0 else NAMES[Combat.ARMS[c.arm]], 18, false, Color("#9aa4b5") if c.dead > 0 else Color("#ffd9a6"))
	_mark()
	if help > 0: _text(Vector2(640, 706), "A D move    J hit, hold for heavy    K guard    Shift step    Space jump    H heal    L use arm    I change arm", 17, true)
