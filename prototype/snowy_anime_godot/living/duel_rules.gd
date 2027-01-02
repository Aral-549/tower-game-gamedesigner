extends RefCounted
## Rules of a street fight against one Coat-cutter (contracts/city_villains_v1.md, first slice; catch_return_v1.md; fight_flow_v1.md). No drawing here.
## One line in metres, 60 ticks a second. Call tick(input), then read `events`.
const DEFLECT := 15
const TAP := 18              # a tapped guard stays up this long
const FAR := 1.9             # from here on a punch becomes a dash
const DEFLECT_MASH := 6
const MASH := 30
const HOLD := 24
const STEP := 20
const BROKEN := 90
const TELL := 34
const CLOSE := 0.90          # bodies never come nearer than this
const START_GAP := 3.2
const EDGE := 4.4            # how far from the middle of the place the fight may go
## at = frame of contact; reach = gap between body centres at which it still lands; stop = gap the lunge aims for
const HERO := {
	"light1": {"at": 6, "on": 3, "rest": 12, "hurt": 10.0, "stop": 0.98, "reach": 1.18, "lunge": 1.10},
	"light2": {"at": 6, "on": 3, "rest": 13, "hurt": 10.0, "stop": 0.95, "reach": 1.15, "lunge": 0.70},
	"light3": {"at": 11, "on": 3, "rest": 20, "hurt": 15.0, "stop": 1.17, "reach": 1.37, "lunge": 0.80},
	"heavy": {"at": 17, "on": 3, "rest": 25, "hurt": 25.0, "stop": 1.22, "reach": 1.42, "lunge": 1.10},
	"answer": {"at": 4, "on": 3, "rest": 14, "hurt": 15.0, "stop": 1.10, "reach": 1.30, "lunge": 1.00},
	"return": {"at": 9, "on": 3, "rest": 26, "hurt": 15.0, "stop": 1.50, "reach": 1.70, "lunge": 1.10},
	"dash": {"at": 9, "on": 3, "rest": 18, "hurt": 12.0, "stop": 1.30, "reach": 1.50, "lunge": 1.90},
	"kick": {"at": 7, "on": 3, "rest": 16, "hurt": 10.0, "stop": 1.10, "reach": 1.30, "lunge": 1.10},
	"cross": {"at": 6, "on": 3, "rest": 14, "hurt": 10.0, "stop": 1.00, "reach": 1.20, "lunge": 0.80},
	"upper": {"at": 11, "on": 3, "rest": 22, "hurt": 18.0, "stop": 1.05, "reach": 1.25, "lunge": 0.90},
	"finish": {"at": 15, "on": 4, "rest": 40, "hurt": 0.0, "stop": 1.22, "reach": 1.50, "lunge": 2.00},
}
const FOE := {
	"thrust": {"at": 27, "on": 3, "rest": 30, "hurt": 14.0, "post": 30.0, "stop": 1.55, "reach": 1.75, "lunge": 1.9, "red": false},
	"low": {"at": 25, "on": 3, "rest": 28, "hurt": 10.0, "post": 25.0, "stop": 1.30, "reach": 1.50, "lunge": 1.3, "red": false},
	"flick": {"at": 18, "on": 3, "rest": 24, "hurt": 9.0, "post": 15.0, "stop": 1.30, "reach": 1.50, "lunge": 1.1, "red": false},
	"late": {"at": 50, "on": 3, "rest": 30, "hurt": 12.0, "post": 30.0, "stop": 1.42, "reach": 1.62, "lunge": 1.5, "red": false},
	"slash": {"at": 30, "on": 3, "rest": 30, "hurt": 12.0, "post": 30.0, "stop": 1.42, "reach": 1.62, "lunge": 1.5, "red": false},
	"back": {"at": 24, "on": 3, "rest": 30, "hurt": 12.0, "post": 30.0, "stop": 1.28, "reach": 1.50, "lunge": 0.9, "red": false},
	"snatch": {"at": 22, "on": 4, "rest": 46, "hurt": 20.0, "post": 0.0, "stop": 1.45, "reach": 1.66, "lunge": 1.5, "red": true},
	"cold": {"at": 48, "on": 3, "rest": 36, "hurt": 12.0, "post": 0.0, "stop": 1.42, "reach": 1.62, "lunge": 1.5, "red": false, "catch": "cold_cut"},
}
const FOE_HP := 100.0
const DASH := 5              # his body comes in during the last frames of a blow, not before
const OPEN := 70             # how long he stands open after the last blow of a string is turned
const DOWN := 120            # on one knee
const PRESSED := 3           # blows on his guard until he turns one
## what his balance (100) loses
const LOSES := {"light1": 6.0, "light2": 6.0, "light3": 9.0, "answer": 9.0, "heavy": 13.0, "dash": 4.0, "kick": 9.0, "cross": 7.0, "upper": 12.0, "return": 35.0, "finish": 0.0, "deflect": 15.0}
const NUMB := 240
const CAUGHT := 84           # how long they stand open after a catch
const BRACED := 4.0          # a heavy blow on his raised blade
const GUARDED := 6.0         # a Cold Cut through a held guard

var hero := {}
var foe := {}
var events: Array = []
var frame := 0
var over := ""               # "" | "won" | "lost"
var ended := false            # the finishing blow has landed
var turns := 0               # attacks the Coat-cutter has started
var first := {"slash": true}  # blows the player has never seen come down slower, once in a game
var rng := RandomNumberGenerator.new()

func _init(s := 1) -> void:
	rng.seed = s
	hero = {"x": -START_GAP * 0.5, "face": 1, "state": "idle", "t": 0, "hp": 100.0, "post": 0.0, "calm": 999, "move": "", "spent": false,
		"chain": 0, "guard_at": -999, "window": DEFLECT, "held": 0, "dir": 0, "run": 0.0, "turned_at": -999, "push": 0.0, "again": false, "power": "", "numb": 0, "giving": false, "pressed_at": -999, "streak": 0, "stepped_at": -999}
	foe = {"x": START_GAP * 0.5, "face": -1, "state": "ready", "t": 0, "hp": FOE_HP, "move": "", "spent": false, "queue": [], "wait": 70,
		"run": 0.0, "push": 0.0, "row": 0, "open": 48, "numb": 0, "slow": 1.0, "last": "", "string": "", "missed": false, "bal": 100.0, "bal_at": -999, "pressed": 0, "pressed_at": -999}

func say(kind: String, more := {}) -> void:
	var e := {"kind": kind, "frame": frame}
	e.merge(more)
	events.append(e)

func gap() -> float:
	return absf(foe.x - hero.x)

func side() -> int:
	return 1 if foe.x >= hero.x else -1

func _go(f: Dictionary, s: String) -> void:
	f.state = s
	f.t = 0
	f.spent = false

## input: dir (-1 0 1), attack (held), attack_press, guard (held), guard_press, step (press)
func tick(i: Dictionary) -> void:
	events.clear()
	frame += 1
	if over != "":
		hero.t += 1
		foe.t += 1
		hero.run = 0.0
		_slide(hero)
		_slide(foe)
		return
	for f in [hero, foe]:
		if f.numb > 0:
			f.numb -= 1
			if f.numb == 0:
				say("numb_over", {"who": "hero" if f == hero else "foe"})
	_hero(i)
	_foe()
	_slide(hero)
	_slide(foe)
	_apart()
	var mine := _hero_lands()             # both are decided before either is applied
	var theirs := _foe_lands()
	if mine and _foe_guards():
		mine = false
		_guarded()
	elif mine:
		_hurt_foe()
	if theirs and (foe.state == "attack" or mine):
		_hurt_hero(theirs and mine)
	if hero.giving and (hero.state != "attack" or hero.move != "return" or hero.t >= HERO["return"].at + HERO["return"].on):
		hero.giving = false
		say("return_lost")
	hero.calm += 1
	if hero.calm > 50 and hero.state != "broken":
		hero.post = maxf(hero.post - 0.35, 0.0)
	if hero.hp <= 0.0:
		over = "lost"
		_go(hero, "down")
		hero.power = ""
		hero.numb = 0
		_go(foe, "ready")
		foe.queue = []
		foe.run = 0.0
		say("lost")
	elif ended:
		over = "won"
		_go(foe, "yield")
		hero.power = ""
		hero.numb = 0
		foe.numb = 0
		foe.queue = []
		foe.run = 0.0
		if hero.state in ["guard", "step"]:
			_go(hero, "idle")
		say("won")

func _slide(f: Dictionary) -> void:
	f.x = clampf(f.x + f.push, -EDGE, EDGE)
	f.push = f.push * 0.80 if absf(f.push) > 0.002 else 0.0

## nobody stands inside the other; at the edge of the place the other one gives way
func _apart() -> void:
	var need := CLOSE - gap()
	if need <= 0.0:
		return
	var s := float(side())
	hero.x -= s * need * 0.5
	foe.x += s * need * 0.5
	hero.x = clampf(hero.x, -EDGE, EDGE)
	foe.x = clampf(foe.x, -EDGE, EDGE)
	need = CLOSE - gap()
	if need > 0.0:
		if absf(foe.x) >= EDGE:
			hero.x -= s * need
		else:
			foe.x += s * need

# ---------------------------------------------------------------- the hero
func _hero(i: Dictionary) -> void:
	var h := hero
	h.t += 1
	h.run = 0.0
	h.held = h.held + 1 if i.attack else 0
	if i.guard_press:
		h.window = DEFLECT_MASH if frame - h.pressed_at <= MASH else DEFLECT
		h.pressed_at = frame
		h.guard_at = frame
	if i.get("power", false) and (h.state in ["idle", "guard"] or h.state == "attack" and not h.move in ["return", "finish"] and h.t >= HERO[h.move].at + HERO[h.move].on):
		if h.power != "" and h.numb == 0:
			say("return", {"power": h.power})
			h.power = ""
			h.chain = 0
			h.giving = true
			_swing("return")
			return
		say("no_power")
	if i.attack_press and foe.state == "broken" and gap() < 2.9 and h.numb == 0 and (h.state in ["idle", "guard"] or h.state == "attack" and h.move != "finish" and h.t >= HERO[h.move].at + HERO[h.move].on):
		h.chain = 0
		_swing("finish")
		return
	match h.state:
		"idle", "guard":
			_free(i)
		"attack":
			var m: Dictionary = HERO[h.move]
			if i.guard_press and h.t < m.at - 1 and not h.move in ["return", "finish"]:      # he thinks better of it
				h.chain = 0
				_free(i)
				return
			if h.t <= m.at:
				var more: float = gap() - m.stop
				h.x += h.face * clampf(more, 0.0, m.lunge / m.at)
			elif i.attack_press:
				h.again = true              # a press during the blow counts for the next one
			if h.t >= m.at + m.on:
				if i.step or i.guard_press:
					_free(i)
				elif h.held >= 14 and h.chain >= 2 and h.move in ["light1", "light2", "cross"] and h.numb == 0:
					h.held = -999
					_swing("upper")
				elif h.held >= HOLD and h.move != "heavy" and h.numb == 0 and not h.move in ["return", "finish"]:
					h.held = -999
					_swing("heavy")
				elif h.again and not h.move in ["heavy", "return", "finish", "upper"] and h.t >= m.at + m.on + 4 and h.chain < 3:
					_swing("cross" if h.move == "answer" else ["light1", "light2", "light3"][h.chain])
				elif h.t >= m.at + m.on + m.rest:
					h.chain = 0
					_go(h, "idle")
		"step":
			h.x += h.dir * (0.155 if h.t <= 11 else 0.02)
			h.stepped_at = frame
			if i.attack_press and h.t >= 8:
				h.chain = 0
				_swing("kick")
			elif h.t >= STEP:
				_go(h, "idle")
		"rocked":
			if h.t >= 16 or h.t >= 6 and (i.guard_press or i.step):
				_go(h, "idle")
				_free(i)
		"hurt":
			if h.t >= 20:
				_go(h, "idle")
		"broken":
			if h.t >= BROKEN:
				h.post = 0.0
				_go(h, "idle")

func _free(i: Dictionary) -> void:
	var h := hero
	h.again = false
	if i.step:
		h.face = side()
		h.dir = i.dir if i.dir != 0 else -h.face
		h.chain = 0
		_go(h, "step")
		say("step", {"away": h.dir != h.face})
	elif i.guard_press or (i.guard and not i.attack_press) or (not i.attack_press and h.state == "guard" and frame - h.guard_at <= TAP):
		if h.state != "guard":
			h.face = side()
			h.chain = 0
			_go(h, "guard")
			say("guard")
	elif i.attack_press:
		h.chain = 0
		_swing("answer" if frame - h.turned_at <= 30 else "kick" if frame - h.stepped_at <= 12 else "dash" if gap() > FAR else "light1")
	elif h.held >= HOLD and h.numb == 0:
		h.held = -999
		h.chain = 0
		_swing("heavy")
	else:
		if h.state != "idle":
			_go(h, "idle")
		h.face = side()
		if i.dir != 0:
			var v := 0.050 if i.dir == h.face else 0.034
			if i.dir == h.face:
				v = clampf(gap() - 1.15, 0.0, v)
			h.x += i.dir * v
			h.run = i.dir * h.face * v * 60.0

func _swing(m: String) -> void:
	var h := hero
	if m == "answer":
		h.turned_at = -999
	if h.numb > 0 and m in ["dash", "upper"]:
		m = "light1"
	h.again = false
	h.move = m
	h.chain += 1
	h.face = side()
	_go(h, "attack")
	say("swing", {"move": m})

func _hero_lands() -> bool:
	if hero.state != "attack" or hero.spent:
		return false
	var m: Dictionary = HERO[hero.move]
	return hero.t >= m.at and hero.t < m.at + m.on and gap() <= m.reach and hero.face == side() and not foe.state in ["scramble", "yield"]

## he guards whenever he is not open; a Return goes through
func _foe_guards() -> bool:
	if hero.move in ["return", "finish"]:
		return false
	return foe.state in ["ready", "block", "parry", "tell"] or foe.state == "attack" and not foe.missed

## his guard holds, but it costs him: balance, ground, and every third blow he has to answer
func _guarded() -> void:
	var heavy: bool = hero.move == "heavy"
	hero.spent = true
	if frame - foe.pressed_at > 70:
		foe.pressed = 0
	foe.pressed_at = frame
	foe.push = hero.face * (0.085 if heavy else 0.035)
	if heavy:
		foe.hp = maxf(foe.hp - BRACED, 1.0)
	if foe.state in ["ready", "block", "parry"]:
		foe.pressed += 2 if heavy else 1
		if foe.pressed >= PRESSED:
			foe.pressed = 0
			hero.chain = 0
			hero.push = -hero.face * 0.075
			_go(hero, "rocked")
			_go(foe, "parry")
			say("turned", {"move": hero.move})
			return
		_go(foe, "block")
	say("guarded", {"move": hero.move})
	# beating on him while he is the one who strikes brings little
	_lose(LOSES[hero.move] * (0.2 if foe.state == "attack" else 0.75))

func _lose(much: float) -> void:
	foe.bal = maxf(foe.bal - much, 0.0)
	foe.bal_at = frame
	if foe.bal <= 0.0 or foe.hp <= 0.0:
		foe.queue = []
		_go(foe, "broken")
		say("foe_broken")

func _hurt_foe() -> void:
	var m: Dictionary = HERO[hero.move]
	hero.spent = true
	if foe.state == "broken":            # whatever blow it is, it is the last one
		ended = true
		hero.giving = false
		foe.hp = 0.0
		foe.push = hero.face * 0.20
		say("finish", {"move": hero.move})
		return
	foe.hp = maxf(foe.hp - m.hurt, 0.0)
	foe.queue = []
	foe.row += 1
	foe.push = hero.face * (0.11 if hero.move in ["heavy", "light3", "return"] else 0.035)
	_go(foe, "hurt")
	say("hit", {"who": "foe", "move": hero.move, "hp": foe.hp})
	if hero.move == "return":
		hero.giving = false
		foe.numb = NUMB
		say("return_hit")
		say("numb", {"who": "foe"})
	_lose(LOSES[hero.move])

# ---------------------------------------------------------------- the Coat-cutter
func _foe() -> void:
	var f := foe
	f.t += 1
	f.run = 0.0
	if frame - f.bal_at > 90 and f.state != "broken":
		f.bal = minf(f.bal + 0.25, 100.0)
	match f.state:
		"ready":
			f.face = -side()
			f.row = 0
			var want := 2.15 + 0.25 * sin(frame * 0.021)
			var v := clampf((gap() - want) * 0.12, -0.030, 0.034)
			if absf(v) < 0.006:
				v = 0.0
			if absf(f.x + f.face * v) < EDGE:
				f.x += f.face * v
				f.run = v * 60.0
			# he hit the air close by: a good moment
			var missed: bool = hero.state == "attack" and hero.t > HERO[hero.move].at + HERO[hero.move].on and not hero.spent and gap() < 2.4
			if f.t >= f.wait or (missed and f.t > 12):
				_choose()
		"tell":
			f.face = -side()
			if f.t >= int(TELL * f.slow):
				_begin(f.move)
		"attack":
			var m: Dictionary = FOE[f.move]
			var at := foe_at()
			if f.t <= at and f.t > at - DASH:
				f.x += f.face * clampf(gap() - m.stop, 0.0, m.lunge / DASH)
			if f.t == at + m.on and not f.spent:
				f.missed = true
				say("missed", {"move": f.move})
			if f.t >= at + m.on + (5 if not f.queue.is_empty() else int(m.rest)):
				if f.queue.is_empty():
					_rest()
				else:
					f.face = -side()
					var next: String = f.queue.pop_front()
					_begin(next, 1.0 if next in ["flick", "late"] else 0.85)
		"hurt":
			if f.t >= (24 if f.row < 3 else 14):      # a whole string of three lands
				if f.row >= 3:
					f.row = 0
					_go(f, "scramble")
					say("scramble")
				else:
					_rest()
		"block":
			if f.t >= 16:
				_rest()
				f.wait = rng.randi_range(4, 20)
		"parry":
			if f.t >= 8:
				foe.queue = []
				foe.last = "back"
				if rng.randf() < 0.6:
					_begin("back", 1.5)
				else:
					_begin("thrust", 1.35)
		"broken":
			if f.t >= DOWN and f.hp > 0.0:
				f.bal = 50.0
				_rest()
		"stunned":
			if f.t >= f.open:
				_rest()
		"scramble":
			f.face = -side()
			if absf(f.x - f.face * 0.1) < EDGE and f.t <= 12:
				f.x -= f.face * 0.14
				f.run = -0.14 * 60.0
			if f.t >= 22:
				_rest()

func _rest() -> void:
	foe.wait = rng.randi_range(18, 45)
	_go(foe, "ready")

## The first blow is always one plain cut, the second the red one, then two cuts: each lesson alone before they mix.
func _choose() -> void:
	turns += 1
	var chain: Array
	match turns:
		1: chain = ["slash"]
		2: chain = ["snatch"]
		3: chain = ["slash", "back"]
		4: chain = ["cold"]
		5: chain = ["thrust"]
		6: chain = ["low", "slash"]
		_: chain = _string()
	if chain[0] == "cold" and (foe.numb > 0 or foe.last == "cold"):
		chain = ["slash"]                # a numb arm cannot do it, and never twice running
	if foe.numb > 0:
		chain = chain.slice(0, 1)
	foe.last = chain[0]
	foe.slow = 1.5 if foe.numb > 0 else 1.0
	foe.queue = chain.slice(1)
	if FOE[chain[0]].red:
		foe.move = chain[0]
		_go(foe, "tell")
		say("tell", {"move": chain[0]})
	else:
		_begin(chain[0])

const CALM := ["slash back", "thrust", "low back", "flick flick slash", "thrust back", "snatch", "cold", "cold"]
const ROUGH := ["slash back slash", "flick flick thrust", "back low slash", "slash late", "thrust back slash", "low flick flick slash", "late", "snatch", "cold", "cold"]

func _string() -> Array:
	var from: Array = ROUGH if foe.bal < 55.0 or foe.hp < 60.0 else CALM
	var s: String = foe.string
	while s == foe.string:
		s = from[rng.randi_range(0, from.size() - 1)]
	foe.string = s
	return Array(s.split(" "))

## frame of contact of the blow that is coming
func foe_at() -> int:
	return int(FOE[foe.move].at * foe.slow)

func _begin(m: String, pace := 1.0) -> void:
	foe.move = m
	foe.slow = (1.5 if foe.numb > 0 else 1.0) * pace
	if first.get(m, false):
		first[m] = false
		foe.slow = maxf(foe.slow, 1.4)
	foe.missed = false
	_go(foe, "attack")
	say("foe_swing", {"move": m})

func _foe_lands() -> bool:
	if foe.state != "attack" or foe.spent:
		return false
	var m: Dictionary = FOE[foe.move]
	return foe.t >= foe_at() and foe.t < foe_at() + m.on and gap() <= m.reach and foe.face == -side()

func _hurt_hero(traded: bool) -> void:
	var m: Dictionary = FOE[foe.move]
	var h := hero
	# stepping into the snatch does not save him, any other step does
	if h.state == "step" and h.t >= 2 and h.t <= 13 and not (m.red and h.dir == h.face):
		foe.spent = true
		foe.queue = []
		foe.missed = true
		say("dodged", {"move": foe.move})
		return
	foe.spent = true
	if not m.red and h.state == "guard":
		if frame - h.guard_at <= h.window + (6 if m.has("catch") else 0):
			h.turned_at = frame
			h.pressed_at = -999              # a good deflect is no mashing: the next one has the full window
			h.streak += 1
			var goes_on: bool = not foe.queue.is_empty() and not m.has("catch")
			h.post = maxf(h.post - 10.0, 0.0)
			var got: String = m.get("catch", "")
			foe.push = -foe.face * ((0.02 if goes_on else 0.06) if got == "" else -0.02)      # caught: pulled forward
			foe.open = OPEN if got == "" else CAUGHT
			if h.numb > 0:
				h.numb = 0
				say("numb_over", {"who": "hero"})
			if not goes_on and not traded:
				_go(foe, "stunned")
			say("deflect", {"move": foe.move, "streak": h.streak, "last": not goes_on})
			if not goes_on:
				h.streak = 0
			if got != "":
				h.power = got
				say("caught", {"power": got})
			_lose(LOSES["deflect"])
		elif m.has("catch"):             # it goes for the arm that guards
			h.hp = maxf(h.hp - GUARDED, 0.0)
			h.calm = 0
			h.push = foe.face * 0.035
			h.numb = NUMB
			say("block", {"move": foe.move})
			say("numb", {"who": "hero"})
		else:
			h.calm = 0
			h.post = minf(h.post + m.post, 100.0)
			h.push = foe.face * 0.035
			say("block", {"move": foe.move})
			if h.post >= 100.0:
				_go(h, "broken")
				say("broken")
		return
	h.hp = maxf(h.hp - m.hurt, 0.0)
	h.chain = 0
	h.streak = 0
	h.calm = 0
	h.push = foe.face * (0.14 if m.red else 0.08)
	_go(h, "hurt")
	say("hit", {"who": "hero", "move": foe.move, "hp": h.hp})
	if m.has("catch"):
		h.numb = NUMB
		say("numb", {"who": "hero"})
