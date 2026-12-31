class_name Combat
extends RefCounted
## Rules of contracts/combat_v1.md for the boy against a boss. No drawing here: read `events` after tick().
## Not built yet: normal enemies and the vault (cases 12 to 14).

const DEFLECT := 12
const DEFLECT_MASH := 6
const MASH := 30
const STEP := 18
const HOLD := 24
const BROKEN := 120
const TELL := 44
const FOE_HP := 160.0
const EDGE := 1250.0
const KINDS := ["normal", "thrust", "sweep", "grab"]
const BOY := {
	light1 = {startup=6, active=3, recovery=12, health=10.0, posture=8.0, reach=215.0, lunge=120.0},
	light2 = {startup=7, active=3, recovery=13, health=10.0, posture=8.0, reach=215.0, lunge=100.0},
	light3 = {startup=11, active=3, recovery=18, health=10.0, posture=8.0, reach=235.0, lunge=130.0},
	heavy = {startup=16, active=3, recovery=24, health=25.0, posture=25.0, reach=250.0, lunge=220.0},
}
## stand = how close she comes; reach = how far the hit goes.
const FOE := {
	m_down = {kind="normal", damage=14.0, posture=14.0, startup=26, active=4, recovery=12, reach=460.0, stand=340.0, move=260.0},
	m_up = {kind="normal", damage=12.0, posture=12.0, startup=24, active=4, recovery=10, reach=440.0, stand=340.0, move=140.0},
	m_spin = {kind="normal", damage=16.0, posture=18.0, startup=28, active=4, recovery=12, reach=470.0, stand=340.0, move=220.0},
	m_jab = {kind="normal", damage=9.0, posture=10.0, startup=22, active=3, recovery=9, reach=470.0, stand=340.0, move=140.0},
	m_late = {kind="normal", damage=22.0, posture=26.0, startup=46, active=4, recovery=20, reach=460.0, stand=330.0, move=200.0},
	m_leap = {kind="normal", damage=24.0, posture=30.0, startup=46, active=5, recovery=22, reach=470.0, stand=300.0, move=900.0},
	m_thrust = {kind="thrust", damage=28.0, posture=0.0, startup=26, active=5, recovery=26, reach=560.0, stand=420.0, move=700.0},
	m_sweep = {kind="sweep", damage=24.0, posture=0.0, startup=28, active=5, recovery=24, reach=500.0, stand=330.0, move=420.0},
	m_hook = {kind="grab", damage=30.0, posture=0.0, startup=30, active=4, recovery=40, reach=430.0, stand=330.0, move=320.0},
	m_kick = {kind="normal", damage=13.0, posture=14.0, startup=20, active=4, recovery=9, reach=370.0, stand=280.0, move=300.0},
	m_heel = {kind="normal", damage=18.0, posture=20.0, startup=26, active=4, recovery=12, reach=350.0, stand=260.0, move=300.0},
	m_whirl = {kind="normal", damage=15.0, posture=16.0, startup=30, active=4, recovery=12, reach=460.0, stand=330.0, move=320.0},
}

var boy := {}
var foe := {}
var events: Array = []
var frame := 0
var revivals := 0
var over := false
var log_on := false

func _init() -> void:
	boy = {x=-420.0, y=0.0, vy=0.0, face=1, state="idle", t=0, hp=100.0, max=100.0, post=0.0, calm=999, move="", spent=false, chain=0, guard_at=-999, window=DEFLECT, dir=0, held=0, run=0}
	foe = {x=420.0, y=0.0, face=-1, state="ready", t=0, hp=FOE_HP, max=FOE_HP, post=0.0, calm=999, move="", spent=false, queue=[], rest=40, lives=2, phase=1, lights=0}

func say(kind: String, more := {}) -> void:
	var e := {kind=kind, frame=frame}
	e.merge(more); events.append(e)
	if log_on: print(JSON.stringify(e))

func gap() -> float: return absf(foe.x - boy.x)
func side() -> int: return 1 if foe.x >= boy.x else -1
func guarding() -> bool: return boy.state == "guard"

func set_state(f: Dictionary, s: String) -> void: f.state = s; f.t = 0; f.spent = false

## Input keys: dir (-1, 0, 1), guard (held), guard_press, attack_press, attack (held), step, jump, two_taps.
func tick(i: Dictionary) -> void:
	events.clear()
	if over: return
	frame += 1
	_boy(i); _foe()
	var mine := _boy_lands(); var hers := _foe_lands()   # both are decided before either is applied
	if mine: _hurt_foe()
	if hers: _hurt_boy()
	boy.x = clampf(boy.x, -EDGE, EDGE)
	_calm(boy, guarding()); _calm(foe, false)
	if boy.hp <= 0.0 and not over:
		if revivals < 2: revivals += 1; boy.hp = 50.0; boy.post = 0.0; boy.y = 0.0; set_state(boy, "idle"); _stand_down(); say("memory_rise", {n=revivals})
		else: over = true; set_state(boy, "down"); say("defeated", {who="boy"})

func _stand_down() -> void: foe.queue = []; foe.rest = 50; set_state(foe, "ready")

func _boy(i: Dictionary) -> void:
	var b := boy; b.t += 1; b.run = 0
	b.held = b.held + 1 if i.attack else 0
	if i.guard_press:
		b.window = DEFLECT_MASH if frame - b.guard_at <= MASH else DEFLECT
		b.guard_at = frame
	match b.state:
		"idle", "guard": _free(i)
		"attack":
			var m: Dictionary = BOY[b.move]
			if b.t <= m.startup and gap() > 170.0: b.x += b.face * minf(m.lunge / m.startup, gap() - 170.0)
			if b.t >= m.startup + m.active:
				if i.step or i.guard_press or i.jump: _free(i)
				elif b.held >= HOLD and b.move != "heavy": b.held = -999; _swing("heavy")
				elif i.attack_press and b.move != "heavy" and b.t >= m.startup + m.active + 3: _swing(["light1", "light2", "light3"][b.chain % 3])
				elif b.t >= m.startup + m.active + m.recovery: b.chain = 0; set_state(b, "idle")
		"step":
			var near := 200.0 if b.dir == side() and foe.state == "attack" and FOE[foe.move].kind == "thrust" else -9999.0
			if (foe.x - b.x) * b.dir > near or near < 0.0: b.x += b.dir * (32.0 if b.t <= 11 else 6.0)
			if b.t >= STEP: b.face = side(); set_state(b, "idle")
		"air":
			b.x += b.dir * 8.0; b.y += b.vy; b.vy += 0.95
			if b.y >= 0.0: b.y = 0.0; b.face = side(); set_state(b, "idle"); say("landed")
		"hurt": if b.t >= 18: set_state(b, "idle")
		"thrown": if b.t >= 62: b.face = side(); set_state(b, "idle")
		"counter": if b.t >= 22: set_state(b, "idle")
		"broken": if b.t >= BROKEN: b.post = 0.0; set_state(b, "idle")
		"two_taps":
			if i.step or i.guard_press: _free(i)
			elif b.t >= 60: b.hp = minf(b.hp + 15.0, b.max); set_state(b, "idle"); say("healed")
	if not b.state in ["step", "air", "thrown"] and gap() < 130.0: b.x -= side() * minf(130.0 - gap(), 12.0)
	b.x = clampf(b.x, -EDGE, EDGE)

func _free(i: Dictionary) -> void:
	var b := boy
	if i.step: b.dir = i.dir if i.dir != 0 else -side(); b.chain = 0; b.face = side(); set_state(b, "step"); say("step", {dir=b.dir})
	elif i.jump: b.vy = -19.0; b.dir = i.dir; b.face = side(); set_state(b, "air"); say("jump")
	elif i.guard_press or i.guard or (b.state == "guard" and frame - b.guard_at <= DEFLECT):
		if b.state != "guard": b.face = side(); b.chain = 0; set_state(b, "guard"); say("guard")
	elif i.attack_press:
		if foe.state == "broken" and gap() < 380.0: _finish()
		else: b.chain = 0; _swing("light1")
	elif i.two_taps: set_state(b, "two_taps"); say("taps")
	else:
		if b.state == "guard" or b.state == "attack" or b.state == "two_taps": set_state(b, "idle")
		if i.dir != 0: b.run = i.dir; b.face = i.dir; b.x += i.dir * 10.0
		else: b.face = side()

func _swing(m: String) -> void:
	boy.move = m; boy.chain += 1; boy.face = side(); set_state(boy, "attack"); say("swing", {move=m})

func _finish() -> void:
	foe.lives -= 1; foe.post = 0.0; foe.hp = foe.max; foe.queue = []; boy.post = 0.0
	set_state(boy, "idle")
	if foe.lives <= 0: over = true; say("finisher", {last=true}); say("defeated", {who="foe"})
	else: foe.phase = 2; _stand_down(); say("finisher", {last=false})

## The brain calls this. Unknown attacks are refused.
func foe_attack(chain: Array) -> bool:
	for n in chain:
		if not FOE.has(n) or not FOE[n].kind in KINDS: push_error("combat: unknown attack %s" % n); return false
	if foe.state != "ready" or chain.is_empty(): return false
	foe.queue = chain.duplicate(); _next(); return true

func _next() -> void:
	foe.move = foe.queue.pop_front(); foe.face = -side()
	if FOE[foe.move].kind != "normal": set_state(foe, "tell"); say("tell", {move=foe.move})
	else: set_state(foe, "attack"); say("foe_swing", {move=foe.move})

func _foe() -> void:
	var f := foe; f.t += 1
	match f.state:
		"ready":
			f.face = -side()
			if gap() > 480.0: f.x += f.face * (5.0 if f.phase == 1 else 8.0)
			elif gap() < 280.0: f.x -= f.face * 3.0
		"tell": if f.t >= TELL: f.face = -side(); set_state(f, "attack"); say("foe_swing", {move=f.move})
		"attack":
			var m: Dictionary = FOE[f.move]
			if f.t <= m.startup and (boy.x - f.x) * f.face > m.stand: f.x += f.face * minf(m.move / m.startup, gap() - m.stand)
			if f.t >= m.startup + m.active + m.recovery:
				if f.queue.is_empty(): set_state(f, "rest")
				else: _next()
		"rest": if f.t >= f.rest: set_state(f, "ready")
		"broken": if f.t >= BROKEN: f.post = 50.0; f.hp = maxf(f.hp, 30.0); _stand_down(); say("recovered")
	f.x = clampf(f.x, -EDGE, EDGE)

func _boy_lands() -> bool:
	if boy.state != "attack" or boy.spent: return false
	var m: Dictionary = BOY[boy.move]
	return boy.t >= m.startup and boy.t < m.startup + m.active and gap() <= m.reach and boy.face == side()

func _foe_lands() -> bool:
	if foe.state != "attack" or foe.spent: return false
	var m: Dictionary = FOE[foe.move]
	return foe.t >= m.startup and foe.t < m.startup + m.active and gap() <= m.reach and foe.face == -side()

func _hurt_foe() -> void:
	var m: Dictionary = BOY[boy.move]; var f := foe
	boy.spent = true
	if f.state == "broken": return
	if f.state == "ready" or f.state == "tell":
		if f.state == "ready" and boy.move != "heavy":
			f.lights += 1
			if f.lights >= 3:
				f.lights = 0; press(boy, 15.0); say("deflected", {by="foe"})
				if boy.state != "broken": set_state(boy, "hurt"); boy.t = 6
				foe_attack(["m_kick", "m_heel"] if f.phase == 2 else ["m_up", "m_down"])
				return
		press(f, m.posture); say("guarded", {by="foe", move=boy.move})
	else:
		f.lights = 0
		var resting: bool = f.state == "rest" or f.t >= FOE[f.move].startup + FOE[f.move].active
		f.hp = maxf(f.hp - m.health, 0.0); say("hit", {who="foe", move=boy.move, resting=resting}); press(f, m.posture)
	if f.hp <= 0.0 and f.state != "broken": _break(f)

func _hurt_boy() -> void:
	var m: Dictionary = FOE[foe.move]; var b := boy
	if b.state == "step":
		var toward: bool = b.dir == side()
		if m.kind == "thrust" and toward and b.t <= 12: foe.spent = true; _counter("thrust"); return
		if m.kind == "grab" and not toward and b.t <= 12: foe.spent = true; say("dodged"); return
		if b.t >= 3 and b.t <= 10: return
	if m.kind == "sweep" and b.state == "air" and b.y < -40.0: foe.spent = true; b.vy = -15.0; b.dir = -side(); _counter("sweep"); return
	if b.state == "thrown" or b.state == "counter": return
	foe.spent = true
	if m.kind == "normal" and b.state == "guard":
		if frame - b.guard_at <= b.window: say("deflected", {by="boy", move=foe.move}); press(foe, 20.0)
		else: say("guarded", {by="boy", move=foe.move}); b.x -= side() * 30.0; press(b, m.posture)
		return
	b.hp = maxf(b.hp - m.damage, 0.0); b.y = 0.0; b.chain = 0
	say("hit", {who="boy", move=foe.move})
	if b.state != "broken" or m.kind == "grab": set_state(b, "thrown" if m.kind == "grab" else "hurt")
	if m.kind == "grab": b.x = clampf(foe.x - side() * -1 * 380.0, -EDGE, EDGE)
	else: b.x -= side() * 40.0

func _counter(kind: String) -> void:
	if kind == "thrust": set_state(boy, "counter")
	foe.queue = []; foe.t = FOE[foe.move].startup + FOE[foe.move].active
	say("countered", {attack=kind}); press(foe, 35.0)

func press(f: Dictionary, n: float) -> void:
	f.post = minf(f.post + n, 100.0); f.calm = 0
	if f.post >= 100.0 and f.state != "broken": _break(f)

func _break(f: Dictionary) -> void:
	f.post = 100.0
	if is_same(f, foe): f.queue = []
	set_state(f, "broken"); say("broken", {who="boy" if is_same(f, boy) else "foe"})

func _calm(f: Dictionary, guard: bool) -> void:
	f.calm += 1
	if f.calm > 60 and f.state != "broken": f.post = maxf(f.post - 0.22 * (2.0 if guard else 1.0) * (0.5 if f.hp < f.max * 0.5 else 1.0), 0.0)
