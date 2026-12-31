extends Stage
## Plays every move once as one staged fight. Press R to replay. "-- --once" quits at the end.

var boy: Fighter
var bot: Fighter

func _ready() -> void:
	build()
	boy = add_fighter("b", -1300, 1)
	var porter := "--porter" in OS.get_cmdline_user_args()
	bot = add_fighter("p", 330, -1) if porter else add_fighter("m", 760, -1)
	cam.position = Vector2(-100, -285); cam.zoom = Vector2(0.62, 0.62)
	await ticked
	if porter: await _porter()
	else: await _matron()
	if "--once" in OS.get_cmdline_user_args(): get_tree().quit()

func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_pressed() and e.keycode == KEY_R: get_tree().reload_current_scene()

func say(t: String) -> void:
	title.text = t
	print("%6.2fs  %s" % [frame / 60.0, t])

## Starts a clip and stretches its travel so that the fist lands on the target.
func strike(a: Fighter, d: Fighter, n: String, surface := 62.0, spd := 1.35, stand := 0.0) -> Vector2:
	var c: Dictionary = Moves.CLIPS[n]
	var ks := []; var point := {}
	for k in c.keys:
		var p := Moves.pose(k[2], k[3]); ks.append([k[0], k[1], p])
		if k[0] == c.hit: point = p
	a.settle()
	var key: String = "tip_" + (point.trail if point.trail != "" else "jfist")
	var gap: float = absf(d.position.x + d.cur.x * d.scale.x - a.position.x) - surface * absf(d.scale.y)
	var fix: float = gap / a.scale.y - a.solve(point)[key].origin.x
	if a.kind == "m" and stand > 0.0: fix = maxf(absf(d.position.x - a.position.x) - stand, -170.0) - point.x   # her reach is long: she keeps her distance
	elif a.kind == "m": fix = maxf(fix, -point.x)
	for i in ks.size():
		if ks[i][0] >= c.hit: ks[i][2].x += fix
		elif c.has("arc"): ks[i][2].x += fix * float(c.arc[i])
	a.play_keys(n, ks, [c.hit, c.get("hit2", -1)], spd)
	while true:
		var got: Array = await a.hit
		if got[1] == 0: break
	return a.tip(point.trail if point.trail != "" else "jfist")

func approach(gap: float, step := 7.0) -> void:
	await over(bot)
	bot.loop = "walk"
	while absf(bot.position.x - boy.position.x) > gap:
		bot.position.x += step * bot.facing
		await ticked
	bot.loop = "idle"

func mist(n: Fighter, sz := 1.0) -> void:
	for d in [Vector2.LEFT, Vector2.RIGHT]: add_fx("mist", Vector2(n.position.x + n.cur.x * n.scale.x, 0), sz, d)

func over(n: Fighter) -> void:
	while not n.done(): await ticked

func ghosts(n: Fighter, count: int, every := 2, c := Color("#2af0c0")) -> void:
	for i in count:
		ghost(n, c)
		await wait(every)

func _porter() -> void:
	boy.loop = "run"
	say("Side enemy: Porter")
	while boy.position.x < -80:
		boy.position.x += 21
		if frame % 12 == 0: add_fx("mist", Vector2(boy.position.x - 40, 0), 0.8, Vector2.LEFT)
		await ticked
	boy.loop = "idle"
	var at := Vector2.ZERO
	for c in [["light1", "p_hit", 1], ["light2", "p_hit_up", 1], ["light1", "p_hit", 1], ["light3", "p_hit_down", 2]]:
		at = await strike(boy, bot, c[0], 62, 1.6)
		bot.play(c[1], 1.4); impact(at, Vector2(1, -0.8 if c[0] == "light2" else 0.3), c[2], bot); await wait(3)
	await wait(5)
	at = await strike(boy, bot, "heavy", 62, 2.0)
	bot.play("p_blown", 1.4); impact(at, Vector2.RIGHT, 3, bot); mist(boy, 1.4); ghosts(bot, 4, 2, Color("#ff8a2e"))
	await over(boy); boy.play("guard", 2.0)
	await approach(430, 12.0)

	say("Deflect")
	for i in 5:
		at = await strike(bot, boy, "p_jab" if i % 2 == 0 else "p_hook", 105, 1.7 + i * 0.12)
		boy.play("deflect_a" if i % 2 == 0 else "deflect_b", 1.5); impact(at, Vector2(1, -0.6 if i % 2 == 0 else 0.5), 1, bot)
		if i < 4: await wait(4)
	bot.play("p_bounced"); await wait(5)
	say("Vault and back finisher")
	await _vault()
	await _rip()

const RED := Color("#e0405a")

func after(n: int, what: Callable) -> void:
	await wait(n)
	what.call()

## One boss attack that the boy deflects. The spark sits on his arm, where the crook meets it.
func clash(c: String, spd: float, flip: bool, power := 1) -> void:
	await strike(bot, boy, c, 30, spd, Combat.FOE[c].stand)      # the same distances as the real fight
	boy.play("deflect_a" if flip else "deflect_b", 1.6)
	var at := boy.chest() + Vector2(70 * boy.facing, -40 if flip else 20)
	impact(at, Vector2(bot.facing, -0.7), power, boy, Color("#ff8a2e") if flip else RED); mist(boy, 0.5)

func close_in(gap: float, step := 9.0) -> void:
	await over(bot)
	while absf(bot.position.x - boy.position.x) > gap: bot.position.x += step * bot.facing; await ticked

func dash(to: float) -> void:
	boy.settle(); boy.loop = "run"
	while absf(bot.position.x - boy.position.x) > to: boy.position.x += 26 * boy.facing; await ticked
	boy.loop = "idle"

func punish(moves: Array, spd := 1.7) -> void:
	for i in moves.size():
		var at := await strike(boy, bot, moves[i], 50, spd)
		bot.play("m_hit", 1.5); impact(at, Vector2(boy.facing, 0.4 - 0.4 * (i % 3)), 2 if i == moves.size() - 1 else 1, bot); await wait(3)

func _matron() -> void:
	say("Floor boss: Matron")
	big = true; boy.loop = "idle"; boy.position.x = -420; bot.loop = "walk"; dark = 0.35
	cut(Vector2(bot.position.x - 60, -130), 1.25)
	for i in 74:
		bot.position.x += 7.5 * bot.facing
		cam_at = Vector2(bot.position.x - 70, -130 if i < 40 else -520); cam_ease = 0.16 if i < 40 else 0.09
		if i in [14, 46]: mist(bot, 0.7)
		await ticked
	bot.loop = "idle"; await wait(26)
	free_cam(); boy.play("guard", 2.0); await wait(16)

	say("Flowing combo")
	bot.loop = "fight"; await close_in(560, 12.0)
	var chain := ["m_down", "m_up", "m_spin", "m_jab", "m_jab", "m_down", "m_up"]
	for i in chain.size():
		await clash(chain[i], 1.35 + i * 0.07, i % 2 == 0, 2 if chain[i] == "m_spin" else 1); await wait(3)
	# The last hit waits half a beat, so an early block fails.
	bot.play("m_late", 1.15); await wait(8); boy.play("guard", 2.0)
	while (await bot.hit)[1] != 0: pass
	boy.play("guard_hit", 1.3); impact(boy.chest() + Vector2(60 * boy.facing, -40), Vector2(bot.facing, 0.3), 3, boy, RED); mist(boy, 1.5)
	await wait(16)

	say("She blocks too")
	await dash(420)
	for i in 3:
		var at := await strike(boy, bot, ["light1", "light2", "light1"][i], 150, 1.8)
		bot.play("m_guard" if i % 2 == 0 else "m_guard_high", 1.5); impact(at, Vector2(-boy.facing, -0.5), 1, boy, RED); await wait(3)
	bot.play("m_glide", 1.2); ghosts(bot, 5, 2, Color("#8a1a30")); mist(bot, 1.0); await over(boy)

	say("Leaping slam")
	await over(bot)
	after(27, func() -> void: boy.play("step", 1.3); ghosts(boy, 7, 2))
	await strike(bot, boy, "m_leap", -260, 1.25, 645.0)
	var hit_at := bot.tip("hook") * Vector2(1, 0)
	focus = hit_at; shake = 17; kick = 0.05; stop = 4; add_fx("mist", hit_at, 2.4, Vector2.LEFT); add_fx("mist", hit_at, 2.4, Vector2.RIGHT); add_fx("sparks", hit_at, 1.2, Vector2.UP, Color("#eaf4ff"))
	await wait(12); boy.settle()
	boy.facing = 1 if bot.position.x > boy.position.x else -1
	await punish(["light1", "light2"])

	say("Low sweep: jump it")
	await over(boy); bot.settle(); bot.facing = -boy.facing
	after(3, func() -> void:
		boy.play_keys("hop", [[4, "o", Moves.pose("COIL")], [12, "o", Moves.pose("VAULT", {y=-210.0, ja=Vector2(-150, -20)})], [22, "l", Moves.pose("VAULT", {y=-230.0, x=20.0, ja=Vector2(-200, -20)})], [28, "i", Moves.pose("LAND", {x=40.0})]], []); ghosts(boy, 5, 2))
	await strike(bot, boy, "m_sweep", -60, 1.15)
	add_fx("mist", bot.tip("hook") * Vector2(1, 0), 1.6, Vector2(bot.facing, 0)); shake = 4
	await over(boy); await punish(["light3"], 1.8)
	bot.play("m_glide", 1.2); ghosts(bot, 5, 2, Color("#8a1a30")); await over(bot)

	say("Two taps, then the red attack")
	bot.loop = "idle"; boy.play("guard", 2.0); goal.bars = 0.07
	glide((boy.position + bot.position) * 0.5 + Vector2(0, -330), 0.8, 0.08)
	bot.play("m_taps", 0.8)
	for i in 2:
		while (await bot.hit)[1] != i: pass
		var base := Vector2(bot.tip("foot").x, 0)
		kick = 0.016; shake = 3; mist(bot, 0.5); add_fx("sparks", base, 0.35, Vector2.UP, RED)
	add_fx("alert", bot.head_top() + Vector2(0, -70), 1.0); await over(bot)
	bot.loop = "fight"
	after(7, func() -> void: boy.play("counter", 1.6); ghosts(boy, 3, 2))
	await strike(bot, boy, "m_thrust", -40, 1.1)
	bot.play("m_pinned"); impact(boy.tip(), Vector2(boy.facing, -0.4), 3, bot); mist(boy, 1.6); await wait(24)
	goal.bars = 0.0; free_cam(); await over(boy); await punish(["light1", "light2"])

	say("Hook and throw")
	await over(boy); await over(bot)
	await strike(bot, boy, "m_hook", -40, 1.1)
	impact(boy.chest(), Vector2(-bot.facing, 0), 2, boy, RED); boy.play("hurt", 1.2)
	while (await bot.hit)[1] != 1: pass
	var far := absf(bot.position.x - boy.position.x) + 520.0
	boy.play_keys("thrown", [[10, "l", Moves.pose("DOWN", {r=60.0, x=far * 0.4, y=-430.0, mood="shout"})], [20, "l", Moves.pose("DOWN", {r=170.0, x=far * 0.8, y=-300.0, mood="shout"})],
		[27, "i", Moves.pose("DOWN", {r=270.0, x=far})], [32, "o", Moves.pose("DOWN", {r=276.0, x=far + 50.0, y=130.0})], [37, "i", Moves.pose("DOWN", {r=270.0, x=far + 80.0})], [900, "l", Moves.pose("DOWN", {r=270.0, x=far + 80.0})]], [27])
	ghosts(boy, 8, 2, RED)
	await boy.hit
	shake = 15; kick = 0.04; stop = 4; mist(boy, 2.0); await wait(26)
	boy.settle(); boy.cur.r = -90.0; boy.apply(boy.cur); boy.play_keys("lie", [[900, "l", Moves.pose("DOWN")]], [])
	say("Revival")
	await _revive()

	say("Posture break")
	await dash(420)
	await punish(["light1", "light2", "light1", "light2", "light3"], 1.9)
	bot.play("m_broken"); shake = 9; await wait(30)

	await _tear()

	say("Faster, wilder, all kicks")
	await close_in(420, 22.0)
	chain = ["m_kick", "m_heel", "m_whirl", "m_kick", "m_heel", "m_kick"]
	for i in chain.size():
		await clash(chain[i], 1.4 + i * 0.08, i % 2 == 1, 2 if chain[i] == "m_heel" else 1)
		if chain[i] == "m_whirl":
			while (await bot.hit)[1] != 1: pass
			boy.play("deflect_a", 1.7); impact(boy.chest() + Vector2(70 * boy.facing, -60), Vector2(bot.facing, -1), 1, boy)
		await wait(3)
	bot.play("m_bounced", 1.2); await wait(5)
	await punish(["light1", "light2", "light1", "light3"], 2.0)
	bot.play("m_broken"); add_fx("alert", bot.head_top(), 0.9); shake = 9; dark = 0.75; await wait(26)
	await _final()

func _tear() -> void:
	say("Second phase")
	dark = 0.75; goal.bars = 0.1; glide(bot.chest() + Vector2(-40 * boy.facing, -60), 1.05, 0.08)
	bot.play("m_tear", 1.1); await bot.hit
	bot.tear(); flash = Color(1.0, 0.75, 0.75, 0.5); shake = 16; kick = 0.06; stop = 5; mist(bot, 2.4); fades.split = 0.6
	for i in 9:
		var d := Debris.new(); d.texture = Fighter.texture("m_skirt_f_torn"); d.scale = Vector2.ONE * randf_range(0.14, 0.34); d.z_index = 20; world.add_child(d)
		d.global_position = bot.chest() + Vector2(randf_range(-60, 60), randf_range(-40, 160)); d.vel = Vector2(randf_range(-13, 13), randf_range(-16, -4)); d.spin = randf_range(-0.25, 0.25); fx.append(d)
	boy.play("guard_hit", 1.2); await wait(34)
	goal.bars = 0.0; dark = 0.55; free_cam(); await over(bot); boy.play("guard", 2.0)

func _vault() -> void:
	var dir := boy.facing
	boy.settle()
	var a := boy.position.x
	glide(Vector2((a + bot.position.x) * 0.5, -430), 0.6, 0.2)
	var head := bot.head_top() + Vector2(0, 34)
	var up := boy.reach(Moves.pose("VAULT", {r=150.0}), head)
	var top := boy.reach(Moves.pose("VAULT", {r=196.0, t=2.0}), head)
	var land := (absf(bot.position.x - a) + 320.0)
	boy.play_keys("vault", [[4, "o", Moves.pose("COIL")], [10, "o", up], [16, "l", top],
		[24, "l", Moves.pose("VAULT", {r=310.0, x=land * 0.86, y=-250.0, ja=Vector2(-80, -40), bt=Vector2(-60, 100), ft=Vector2(-90, 110)})],
		[30, "i", Moves.pose("LAND", {r=360.0, x=land})], [35, "l", Moves.pose("LAND", {r=360.0, x=land + 20})]], [10, 30])
	ghosts(boy, 12, 2)
	await boy.hit
	add_fx("sparks", head, 0.5, Vector2.UP); bot.play("p_hit_down", 1.3)
	await boy.hit
	mist(boy, 1.2); shake = 5
	await wait(5)
	boy.position.x = a + (land + 20) * dir; boy.cur.x = 0.0; boy.cur.r = 0.0; boy.clip = ""; boy.apply(Moves.pose("LAND")); boy.facing = -dir

func _rip() -> void:
	Fighter.dress(bot.parts.torso, "p_torso_open")
	goal.bars = 0.09; dark = 0.6; glide(bot.chest() + Vector2(60, -10), 0.98, 0.16, 4)
	var at := await strike(boy, bot, "rip", 70, 1.5)
	bot.play("p_pierced"); impact(at, Vector2(boy.facing, 0), 3, bot)
	for i in 3: add_fx("sparks", at, 0.4, Vector2(-boy.facing, -0.5)); spark_power = 0.8; await wait(5)
	while (await boy.hit)[1] != 1: pass
	impact(boy.tip(), Vector2(-boy.facing, -1), 2, bot); await wait(7)
	shatter(bot, Vector2(boy.facing * 5, -1)); shake = 6
	await wait(22); goal.bars = 0.0; dark = 0.0; boy.settle(); free_cam()

func _revive(turned := true) -> void:
	goal.gray = 0.9; goal.bars = 0.1; dark = 0.8
	glide(boy.global_transform * boy.solve(boy.cur).torso.origin + Vector2(0, -170), 0.98, 0.08); await wait(12)
	flash = Color(0.8, 0.86, 1.0, 0.7); flash_fade = 0.06
	memory.visible = true; bg.visible = false; bot.visible = false; moth.visible = false; goal.gray = 0.0; fades.gray = 0.0; shadows.visible = false; dark = 0.0
	if turned: for n: Fighter in [boy, bot]: n.settle(); n.facing = -n.facing
	boy.play("revive1", 1.5)
	var hx := boy.position.x + 60 * boy.facing
	cut(Vector2(hx - 40, -235), 0.84); glide(Vector2(hx, -225), 0.96, 0.03)
	mentor.position = Vector2(hx - 175 * boy.facing, -243); mentor.scale = Vector2(0.52, 0.52); mentor.modulate.a = 1.0
	for i in 52:
		mentor.material.set_shader_parameter("col", Color(0.03, 0.04, 0.1, minf(i / 14.0, 0.96))); mentor.material.set_shader_parameter("gaps", maxf(0.0, (i - 34) * 0.05))
		await ticked
	await boy.hit
	memory.visible = false; bg.visible = true; bot.visible = true; moth.visible = true; shadows.visible = true; mentor.modulate.a = 0.0
	flash = Color(1, 0.94, 0.86, 0.75); flash_fade = 0.1
	impact(boy.chest(), Vector2.UP, 3); mist(boy, 3.0); spark_power = 2.4
	bot.play("m_bounced"); goal.bars = 0.0; free_cam(); await wait(20)

func _final() -> void:
	var at := Vector2.ZERO
	say("Final finisher")
	goal.bars = 0.1; glide((boy.chest() + bot.head_top()) * 0.5, 0.95, 0.2, -4)
	at = await strike(boy, bot, "grab", 10, 1.5)
	bot.play("m_held"); impact(bot.head_top() + Vector2(0, 70), Vector2(boy.facing, -0.4), 2, bot)
	for i in 10: bot.power = 0.6 + 0.6 * (i % 2); boy.jitter = 2; shake = 2.0 + i * 0.3; await wait(2)
	focus = boy.chest(); goal.lines = 0.6
	at = await strike(boy, bot, "final", 20, 2.2)
	goal.lines = 0.0
	impact(at, Vector2(boy.facing, 0), 4, bot); add_fx("line", at, 1.0, Vector2(boy.facing, -0.2))
	cut(at + Vector2(40 * boy.facing, -60), 0.8, -5); glide(at + Vector2(60 * boy.facing, -70), 0.62, 0.04, 0)
	bot.play("m_die", 0.7); dark = 0.9
	for i in 44: bot.power = maxf(0.0, 1.0 - i / 40.0) * (1.0 if i % 5 < 3 else 0.35); await ticked
	bot.power = 0.0; shatter(bot, Vector2(boy.facing * 2, 0)); shake = 7; add_fx("mist", at * Vector2(1, 0), 2.5, Vector2(boy.facing, 0))
	await wait(40); dark = 0.0; await over(boy)

	say("Two taps")
	big = false; boy.loop = "stand"; moth_free = true; moth_goal = boy.position + Vector2(190 * boy.facing, -330)
	glide(boy.position + Vector2(40 * boy.facing, -250), 0.95, 0.06); await wait(12)
	boy.play("two_taps", 1.3)
	for i in 2:
		while (await boy.hit)[1] != i: pass
		kick = 0.012; spark_at = boy.tip("fist"); spark_power = 0.5
	await over(boy); await wait(30)
