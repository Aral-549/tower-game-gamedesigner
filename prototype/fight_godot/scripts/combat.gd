class_name Combat
extends RefCounted
## Rules of contracts/combat_v1.md and combat_v2.md for the boy against a boss. No drawing here: read `events` after tick().
## Not built yet: normal and mini enemies, the vault, Hard-light Plate and Overclock.

const DEFLECT := 12
const DEFLECT_MASH := 6
const MASH := 30
const STEP := 18
const HOLD := 24
const BROKEN := 120
const TELL := 44
const OPEN := 20          # first frames of her rest: she can be hurt
const LET_GO := 40        # frames without a hit before she stops defending
const GLINT := 14
const PARRY := 18         # after the glint: any hit is turned back
const SEIZE_FROM := 12    # a press before this is part of the first one
const SEIZE_FOR := 60
const STEADY := 0.55      # a boss takes only this share of any balance damage
const BLOCKED := 0.45     # and of that, this share when she blocks on purpose
const FOE_HP := 160.0
const EDGE := 1250.0
const WALL := 360.0       # arm's length: nobody walks past her staff while she stands
const CLOSE := 130.0      # body to body, only when she is broken
const STAFF := 150.0      # how far in front of her the staff is held
const BODY := 45.0
const HOLD_FROM := 460.0  # the deathblow starts from here
const KINDS := ["normal", "thrust", "sweep", "grab"]
const BOY := {
	light1 = {startup=6, active=3, recovery=12, health=10.0, posture=8.0, tip=250.0, lunge=170.0},
	light2 = {startup=7, active=3, recovery=13, health=10.0, posture=8.0, tip=200.0, lunge=150.0},
	light3 = {startup=11, active=3, recovery=18, health=10.0, posture=8.0, tip=290.0, lunge=170.0},
	elbow = {startup=9, active=3, recovery=16, health=12.0, posture=12.0, tip=170.0, lunge=360.0},
	rake = {startup=7, active=3, recovery=16, health=8.0, posture=6.0, tip=190.0, lunge=0.0},
	drop = {startup=2, active=4, recovery=24, health=18.0, posture=16.0, tip=280.0, lunge=0.0},
	answer = {startup=5, active=3, recovery=16, health=14.0, posture=16.0, tip=295.0, lunge=170.0},
	heavy = {startup=16, active=3, recovery=24, health=25.0, posture=25.0, tip=350.0, lunge=240.0},
}
## The arm. at = frame it works, till = frame he is free again.
const ARM := {
	hook = {heat=30.0, at=16, till=36, reach=950.0},
	pulse = {heat=40.0, at=14, till=36, reach=480.0},
	double = {heat=35.0, at=8, till=20, reach=0.0},
}
const ARMS := ["hook", "pulse", "double"]
const DOUBLE_FOR := 90
const DEAD_FOR := 180
const COOLING := 0.05
## stand = how close she comes; reach = how far the hit goes.
const FOE := {
	m_down = {kind="normal", damage=14.0, posture=14.0, startup=26, active=4, recovery=12, reach=640.0, stand=520.0, move=260.0},
	m_up = {kind="normal", damage=12.0, posture=12.0, startup=24, active=4, recovery=10, reach=450.0, stand=390.0, move=140.0},
	m_spin = {kind="normal", damage=16.0, posture=18.0, startup=28, active=4, recovery=12, reach=700.0, stand=545.0, move=220.0},
	m_jab = {kind="normal", damage=9.0, posture=10.0, startup=22, active=3, recovery=9, reach=640.0, stand=530.0, move=140.0},
	m_late = {kind="normal", damage=22.0, posture=26.0, startup=46, active=4, recovery=20, reach=640.0, stand=510.0, move=200.0},
	m_leap = {kind="normal", damage=24.0, posture=30.0, startup=46, active=5, recovery=22, reach=800.0, stand=645.0, move=900.0},
	m_thrust = {kind="thrust", damage=28.0, posture=0.0, startup=26, active=5, recovery=26, reach=740.0, stand=585.0, move=700.0},
	m_sweep = {kind="sweep", damage=24.0, posture=0.0, startup=28, active=5, recovery=24, reach=650.0, stand=510.0, move=420.0},
	m_hook = {kind="grab", damage=30.0, posture=0.0, startup=30, active=4, recovery=40, reach=710.0, stand=555.0, move=320.0},
	m_kick = {kind="normal", damage=13.0, posture=14.0, startup=20, active=4, recovery=9, reach=385.0, stand=345.0, move=300.0},
	m_heel = {kind="normal", damage=18.0, posture=20.0, startup=26, active=4, recovery=12, reach=385.0, stand=340.0, move=300.0},
	m_whirl = {kind="normal", damage=15.0, posture=16.0, startup=30, active=4, recovery=12, reach=620.0, stand=480.0, move=320.0},
}

var boy := {}
var foe := {}
var events: Array = []
var frame := 0
var revivals := 0
var over := false
var log_on := false
var arise_total := 0      # the whole game; the owner of the save file sets it
var rng := RandomNumberGenerator.new()
var was_pressed := false
var heat := 0.0
var dead := 0              # frames the arm still hangs
var arm := 0               # which ability is chosen
var copy := {x=0.0, left=0}

func _init(s := 1) -> void:
	rng.seed = s
	boy = {x=-420.0, y=0.0, vy=0.0, face=1, state="idle", t=0, hp=100.0, max=100.0, post=0.0, calm=999, move="", spent=false, chain=0, guard_at=-999, window=DEFLECT, dir=0, held=0, run=0, how="", from=0.0, from_y=0.0, step_n=0, start={}, dive=false, turned_at=-999, hooked=false}
	foe = {x=420.0, y=0.0, face=-1, state="ready", t=0, hp=FOE_HP, max=FOE_HP, post=0.0, calm=999, move="", spent=false, queue=[], rest=40, lives=2, phase=1, blocks=0, limit=4, style="", numb=false, landed=false, same=0, since=0, slide=0.0, eager=false, broke_by=""}

func say(kind: String, more := {}) -> void:
	var e := {kind=kind, frame=frame}
	e.merge(more); events.append(e)
	if log_on: print(JSON.stringify(e))

func gap() -> float: return absf(foe.x - boy.x)
## She cannot answer a blow right now: broken, or caught in a real opening.
func open_now() -> bool: return foe.state in ["broken", "seized"] or foe.state != "tell" and not _would_defend()
## Where a blow of his should stop: fist on the staff, or fist on the body.
func stop_at(m: Dictionary) -> float: return m.tip + (BODY if open_now() else STAFF)
func wall() -> float: return CLOSE if foe.state in ["broken", "seized"] else WALL
func side() -> int: return 1 if foe.x >= boy.x else -1
## Whom she sees: the copy, while it stands.
func mark() -> float: return copy.x if copy.left > 0 else boy.x
func her_gap() -> float: return absf(foe.x - mark())
func her_side() -> int: return 1 if foe.x >= mark() else -1
func guarding() -> bool: return boy.state == "guard"
static func arise_stage(total: int) -> int: return 1 if total <= 3 else (2 if total <= 8 else 3)

func set_state(f: Dictionary, s: String) -> void: f.state = s; f.t = 0; f.spent = false

## Input keys: dir (-1, 0, 1), guard (held), guard_press, attack_press, attack (held), step, jump, two_taps.
func tick(i: Dictionary) -> void:
	events.clear()
	if over: return
	frame += 1
	_arm(i); _boy(i); _foe()
	var mine := _boy_lands(); var hers := _foe_lands()   # both are decided before either is applied
	if mine: _hurt_foe()
	if hers: _hurt_boy()
	boy.x = clampf(boy.x, -EDGE, EDGE)
	_calm(boy, guarding()); _calm(foe, false)
	if boy.hp <= 0.0 and not over:
		if revivals < 2:
			revivals += 1; arise_total += 1; boy.hp = 50.0; boy.post = 0.0; boy.y = 0.0; set_state(boy, "idle")
			if foe.state == "broken": foe.t = 0      # her open guard waits for him
			else: _stand_down()
			say("memory_rise", {n=revivals, total=arise_total, stage=arise_stage(arise_total)})
		else: over = true; set_state(boy, "down"); say("defeated", {who="boy"})

	was_pressed = i.attack_press

func _stand_down() -> void: foe.queue = []; foe.rest = 50; foe.blocks = 0; foe.slide = 0.0; foe.broke_by = ""; set_state(foe, "ready")

func _arm(i: Dictionary) -> void:
	if copy.left > 0:
		copy.left -= 1
		if copy.left == 0: say("double_gone")
	if dead > 0:
		dead -= 1; heat = 100.0 * dead / DEAD_FOR
		if dead == 0: say("arm_back")
	else: heat = maxf(heat - COOLING, 0.0)
	if i.get("ability_next", false): arm = (arm + 1) % ARMS.size(); say("arm_chosen", {arm=ARMS[arm]})

func _use(what: String) -> void:
	boy.face = side(); boy.chain = 0; boy.move = what; boy.from = boy.x; boy.hooked = false; set_state(boy, "arm")
	heat += ARM[what].heat; say("arm", {arm=what})
	if heat >= 100.0: heat = 100.0; dead = DEAD_FOR; say("arm_dead")

func _arm_works() -> void:
	var b := boy; var f := foe; var a: Dictionary = ARM[b.move]
	match b.move:
		"double": copy = {x=b.x, left=DOUBLE_FOR}; say("double")
		"pulse":
			var got: bool = gap() <= a.reach and f.state != "broken"
			if got:
				f.numb = true; f.queue = []; f.slide = 0.0
				if f.state in ["defend", "glint", "ready"]: f.blocks = 0; f.landed = false; f.rest = 40; set_state(f, "rest")
			say("pulse", {hit=got})
		"hook":
			var leaping: bool = f.state == "attack" and f.move == "m_leap"
			b.hooked = gap() <= a.reach and gap() > 380.0 and not leaping
			say("hook", {hit=b.hooked})

func _boy(i: Dictionary) -> void:
	var b := boy; b.t += 1; b.run = 0
	b.held = b.held + 1 if i.attack else 0
	if i.guard_press:
		b.window = DEFLECT_MASH if frame - b.guard_at <= MASH else DEFLECT
		b.guard_at = frame
	match b.state:
		"idle", "guard": _free(i)
		"arm":
			var a: Dictionary = ARM[b.move]
			if b.t == a.at: _arm_works(); b.from = b.x
			if b.move == "double" and b.t > a.at and b.t <= a.at + 10: b.x -= b.face * 27.0      # he slips out of his own copy
			if b.move == "hook" and b.hooked and b.t > a.at and b.t <= a.at + 12:
				b.x = lerpf(b.from, foe.x - b.face * 300.0, pow((b.t - a.at) / 12.0, 1.6))
				if b.t == a.at + 12:
					if foe.state in ["ready", "defend", "glint"]: foe.blocks = 0; foe.landed = false; foe.rest = 34; foe.queue = []; set_state(foe, "rest"); press(foe, 10.0)
					set_state(b, "idle"); say("hook_in")
			elif b.t >= a.till + (14 if b.move == "hook" else 0): set_state(b, "idle")
		"attack":
			var m: Dictionary = BOY[b.move]
			if b.move == "rake" and b.t > m.startup and b.t <= m.startup + 10: b.x -= b.face * 15.0
			if b.t <= m.startup:
				var more := gap() - stop_at(m)
				b.x += b.face * clampf(more, -4.0, m.lunge / m.startup)      # he also leans back when he is too near for this blow
			if b.t >= m.startup + m.active:
				if i.step or i.guard_press or i.jump: _free(i)
				elif i.attack_press and foe.state == "broken" and gap() < HOLD_FROM: _take_hold()      # she broke during his combo
				elif b.held >= HOLD and b.move != "heavy" and dead == 0: b.held = -999; _swing("heavy")
				elif i.attack_press and b.move != "heavy" and b.t >= m.startup + m.active + 3: _swing(_flavour(i) if b.move != _flavour(i) and _flavour(i) != "" else ["light1", "light2", "light3"][b.chain % 3])
				elif b.t >= m.startup + m.active + m.recovery: b.chain = 0; set_state(b, "idle")
		"step":
			var near := 200.0 if b.dir == side() and foe.state == "attack" and FOE[foe.move].kind == "thrust" else -9999.0
			if (foe.x - b.x) * b.dir > near or near < 0.0: b.x += b.dir * (32.0 if b.t <= 11 else 6.0)
			if b.t >= STEP: b.face = side(); set_state(b, "idle")
		"air":
			if i.attack_press and foe.state == "broken" and gap() < HOLD_FROM: _seize("air"); return
			if i.attack_press and not b.dive and b.y < -60.0: b.dive = true; b.vy = 21.0; b.face = side(); say("dive")
			b.x += b.dir * (8.0 if not b.dive else 3.0); b.y += b.vy; b.vy += 0.95
			if b.y >= 0.0 and b.dive: b.y = 0.0; b.dive = false; _swing("drop")
			elif b.y >= 0.0: b.y = 0.0; b.face = side(); set_state(b, "idle"); say("landed")
		"hurt": if b.t >= 18: set_state(b, "idle")
		"thrown": if b.t >= 62: b.face = side(); set_state(b, "idle")
		"counter": if b.t >= 22: set_state(b, "idle")
		"broken": if b.t >= BROKEN: b.post = 0.0; set_state(b, "idle")
		"seize": _hold_on(i); return
		"two_taps":
			if i.step or i.guard_press: _free(i)
			elif b.t >= 60: b.hp = minf(b.hp + 15.0, b.max); set_state(b, "idle"); say("healed")
	if not b.state in ["step", "air", "thrown"] and gap() < CLOSE: b.x -= side() * minf(CLOSE - gap(), 12.0)
	b.x = clampf(b.x, -EDGE, EDGE)

func _free(i: Dictionary) -> void:
	var b := boy
	if i.step: b.dir = i.dir if i.dir != 0 else -side(); b.chain = 0; b.face = side(); set_state(b, "step"); say("step", {dir=b.dir})
	elif i.jump: b.vy = -19.0; b.dir = i.dir; b.face = side(); b.dive = false; set_state(b, "air"); say("jump")
	elif i.guard_press or i.guard or (b.state == "guard" and frame - b.guard_at <= DEFLECT):
		if b.state != "guard": b.face = side(); b.chain = 0; set_state(b, "guard"); say("guard")
	elif i.attack_press:
		if foe.state == "broken" and gap() < HOLD_FROM: _take_hold()
		else: b.chain = 0; _swing(_flavour(i) if _flavour(i) != "" else "light1")
	elif i.get("ability", false) and dead == 0: _use(ARMS[arm])
	elif i.two_taps: set_state(b, "two_taps"); say("taps")
	else:
		if b.state == "guard" or b.state == "attack" or b.state == "two_taps": set_state(b, "idle")
		if i.dir != 0: b.run = i.dir; b.face = i.dir; b.x += i.dir * (10.0 if i.dir != side() else clampf(gap() - wall(), 0.0, 10.0))
		else: b.face = side()

## Direction and timing choose the blow: straight after a deflect, towards her, away from her.
func _flavour(i: Dictionary) -> String:
	if frame - boy.turned_at <= 22: return "answer"
	if i.dir == side() and gap() > 420.0: return "elbow"
	if i.dir == -side(): return "rake"
	return ""

func _swing(m: String) -> void:
	if m == "answer": boy.turned_at = -999
	boy.move = m; boy.chain += 1; boy.face = side(); set_state(boy, "attack"); say("swing", {move=m})

func _take_hold() -> void: _seize("behind" if foe.face == side() else ("counter" if foe.broke_by == "thrust" else "front"))

## Deathblow, first press: he takes hold of her. The next presses are read in _hold_on().
func _seize(how: String) -> void:
	var b := boy
	b.face = side(); b.how = how; b.from = b.x; b.from_y = b.y; b.step_n = 1; b.chain = 0
	b.y = 0.0 if how != "air" else b.y
	set_state(b, "seize"); set_state(foe, "seized"); say("seize", {how=how, last=foe.lives == 1})

func _hold_on(i: Dictionary) -> void:
	var b := boy
	if b.t <= 9: b.x = lerpf(b.from, clampf(foe.x - b.face * (190.0 if b.step_n == 1 else 330.0), -EDGE, EDGE), b.t / 9.0); b.y = lerpf(b.from_y, 0.0, b.t / 9.0)
	if b.t >= SEIZE_FROM and i.attack_press and not was_pressed:      # only a new press counts
		if foe.lives == 1 and b.step_n < 2: b.step_n += 1; b.t = 0; b.from = b.x; b.from_y = 0.0; say("core_loose"); return
		_finish(); return
	if b.t > SEIZE_FOR:
		foe.post = 60.0; foe.hp = maxf(foe.hp, 30.0); _stand_down(); b.x = clampf(b.x - b.face * 160.0, -EDGE, EDGE)
		set_state(b, "hurt"); say("tore_free")

func _finish() -> void:
	foe.lives -= 1; foe.broke_by = ""; foe.post = 0.0; foe.hp = foe.max; foe.queue = []; boy.post = 0.0
	set_state(boy, "idle")
	if foe.lives <= 0: over = true; say("finisher", {last=true}); say("defeated", {who="foe"})
	else: foe.phase = 2; _stand_down(); say("finisher", {last=false})

## The brain calls this. Unknown attacks are refused.
func foe_attack(chain: Array) -> bool:
	for n in chain:
		if not FOE.has(n) or not FOE[n].kind in KINDS: push_error("combat: unknown attack %s" % n); return false
	if foe.state != "ready" or chain.is_empty(): return false
	foe.queue = chain.duplicate(); foe.landed = false; _next(); return true

func _next() -> void:
	foe.move = foe.queue.pop_front(); foe.face = -her_side()
	if FOE[foe.move].kind != "normal": set_state(foe, "tell"); say("tell", {move=foe.move})
	else: set_state(foe, "attack"); say("foe_swing", {move=foe.move})

func _foe() -> void:
	var f := foe; f.t += 1
	match f.state:
		"ready":
			f.face = -her_side()
			if her_gap() > 560.0: f.x += f.face * (5.0 if f.phase == 1 else 8.0)
		"tell": if f.t >= TELL: f.face = -her_side(); set_state(f, "attack"); say("foe_swing", {move=f.move})
		"attack":
			var m: Dictionary = FOE[f.move]
			if f.t <= m.startup and (mark() - f.x) * f.face > m.stand: f.x += f.face * minf(m.move / m.startup, her_gap() - m.stand)
			if f.t >= m.startup + m.active + m.recovery:
				if f.queue.is_empty(): set_state(f, "rest")
				else: _next()
		"rest": if f.t >= f.rest: set_state(f, "ready")
		"defend":
			f.since += 1; f.face = -side()
			if absf(f.slide) > 1.0: f.x += f.slide * 0.2; f.slide *= 0.8
			if f.since >= LET_GO: f.blocks = 0; f.eager = true; set_state(f, "ready"); say("her_turn")
		"glint": if f.t >= GLINT + PARRY: _answer()
		"broken": if f.t >= BROKEN: f.post = 50.0; f.hp = maxf(f.hp, 30.0); _stand_down(); say("recovered")
	_give_ground()
	f.x = clampf(f.x, -EDGE, EDGE)

## Case 28: free again and he is inside her staff, so she glides back out.
func _give_ground() -> void:
	var f := foe
	if not (f.state in ["ready", "defend", "glint"] or f.state == "rest" and not open_now()): return
	if boy.state in ["step", "air", "thrown"] or gap() >= WALL: return
	var need := minf(WALL - gap(), 16.0); var way := float(side())
	if absf(f.x + way * need) < EDGE: f.x += way * need
	else: boy.x -= way * need

func _boy_lands() -> bool:
	if boy.state != "attack" or boy.spent: return false
	var m: Dictionary = BOY[boy.move]
	return boy.t >= m.startup and boy.t < m.startup + m.active and gap() <= stop_at(m) + 60.0 and boy.face == side()

func _foe_lands() -> bool:
	if foe.state != "attack" or foe.spent: return false
	var m: Dictionary = FOE[foe.move]
	return foe.t >= m.startup and foe.t < m.startup + m.active and her_gap() <= m.reach and foe.face == -her_side()

func _hurt_foe() -> void:
	var m: Dictionary = BOY[boy.move]; var f := foe
	boy.spent = true
	if f.state == "broken": return
	if f.state == "glint":
		if f.t < GLINT: press(f, m.posture * 0.5); say("guarded", {by="foe", move=boy.move, style="block"}); return
		press(boy, 30.0); f.post = maxf(f.post - 12.0, 0.0); say("deflected", {by="foe"})
		if boy.state != "broken": set_state(boy, "hurt"); boy.t = 6
		_answer(); return
	if f.state == "tell": press(f, m.posture); say("guarded", {by="foe", move=boy.move, style="block"})      # the red attack still comes
	elif _can_defend(): _defend(m)
	else:
		var resting: bool = f.state == "rest" or f.t >= FOE[f.move].startup + FOE[f.move].active
		f.hp = maxf(f.hp - m.health, 0.0); say("hit", {who="foe", move=boy.move, resting=resting}); press(f, m.posture)
	if f.hp <= 0.0 and f.state != "broken": _break(f)

## v2 case 1: free to act, past the open part of her rest, or early in a normal wind-up.
func _can_defend() -> bool:
	if not _would_defend(): return false
	if foe.numb: foe.numb = false; return false      # Pulse Palm: her next defence is gone
	return true

func _would_defend() -> bool:
	match foe.state:
		"ready", "defend": return true
		"rest": return foe.landed or foe.t >= OPEN      # an opening is earned: her blow must have been turned, dodged or missed
		"attack": return FOE[foe.move].kind == "normal" and foe.t < FOE[foe.move].startup * 2 / 3 or foe.landed and foe.t >= FOE[foe.move].startup + FOE[foe.move].active
	return false

func _defend(m: Dictionary) -> void:
	var f := foe
	if f.state != "defend": f.blocks = 0; f.limit = rng.randi_range(3, 5); f.queue = []; set_state(f, "defend")
	f.since = 0; f.blocks += 1
	var ways := ["block", "turn", "slide"]
	if f.same >= 2: ways.erase(f.style)
	var way: String = ways[rng.randi_range(0, ways.size() - 1)]
	f.same = f.same + 1 if way == f.style else 1
	f.style = way; f.slide = -f.face * (150.0 if way == "slide" else 36.0)
	press(f, m.posture * BLOCKED); say("guarded", {by="foe", move=boy.move, style=way})
	if f.state == "defend" and f.blocks >= f.limit: set_state(f, "glint"); say("glint")

## One attack back, then the fight is open again.
func _answer() -> void:
	foe.blocks = 0; set_state(foe, "ready")
	var pick: Array = ["m_kick", "m_heel", "m_whirl"] if foe.phase == 2 else ["m_up", "m_spin", "m_jab"]
	foe_attack([pick[rng.randi_range(0, 2)]])

func _hurt_boy() -> void:
	var m: Dictionary = FOE[foe.move]; var b := boy
	if copy.left > 0: foe.spent = true; copy.left = 0; foe.queue = []; say("double_hit"); return      # she cut the copy: an opening
	if b.state == "step":
		var toward: bool = b.dir == side()
		if m.kind == "thrust" and toward and b.t <= 12: foe.spent = true; _counter("thrust"); return
		if m.kind == "grab" and not toward and b.t <= 12: foe.spent = true; say("dodged"); return
		if b.t >= 3 and b.t <= 10: return
	if m.kind == "sweep" and b.state == "air" and b.y < -40.0: foe.spent = true; b.vy = -15.0; b.dir = -side(); _counter("sweep"); return
	if b.state == "thrown" or b.state == "counter": return
	foe.spent = true
	if m.kind == "normal" and b.state == "guard":
		if frame - b.guard_at <= b.window: b.turned_at = frame; heat = heat if dead > 0 else maxf(heat - 12.0, 0.0); say("deflected", {by="boy", move=foe.move}); press(foe, 20.0)
		else: say("guarded", {by="boy", move=foe.move}); b.x -= side() * 30.0; press(b, m.posture)
		return
	foe.landed = true; b.hp = maxf(b.hp - m.damage, 0.0); b.y = 0.0; b.chain = 0
	say("hit", {who="boy", move=foe.move})
	if b.state != "broken" or m.kind == "grab": set_state(b, "thrown" if m.kind == "grab" else "hurt")
	if m.kind == "grab": b.x = clampf(foe.x - side() * -1 * 380.0, -EDGE, EDGE)
	else: b.x -= side() * 40.0

func _counter(kind: String) -> void:
	if kind == "thrust": set_state(boy, "counter")
	foe.queue = []; foe.t = FOE[foe.move].startup + FOE[foe.move].active
	foe.broke_by = kind; say("countered", {attack=kind}); press(foe, 35.0)
	if foe.state != "broken": foe.broke_by = ""

func press(f: Dictionary, n: float) -> void:
	f.post = minf(f.post + n * (STEADY if is_same(f, foe) else 1.0), 100.0); f.calm = 0
	if f.post >= 100.0 and f.state != "broken": _break(f)

func _break(f: Dictionary) -> void:
	f.post = 100.0
	if is_same(f, foe): f.queue = []
	set_state(f, "broken"); say("broken", {who="boy" if is_same(f, boy) else "foe"})

func _calm(f: Dictionary, guard: bool) -> void:
	f.calm += 1
	if f.calm > 60 and f.state != "broken": f.post = maxf(f.post - 0.22 * (2.0 if guard else 1.0) * (0.5 if f.hp < f.max * 0.5 else 1.0), 0.0)
