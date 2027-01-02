extends RefCounted
## Rules of a street fight against one Coat-cutter (contracts/city_villains_v1.md, first slice; catch_return_v1.md). No drawing here.
## One line in metres, 60 ticks a second. Call tick(input), then read `events`.
const DEFLECT := 12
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
	"light1": {"at": 9, "on": 3, "rest": 12, "hurt": 10.0, "stop": 0.98, "reach": 1.18, "lunge": 0.75},
	"light2": {"at": 9, "on": 3, "rest": 14, "hurt": 10.0, "stop": 0.95, "reach": 1.15, "lunge": 0.60},
	"light3": {"at": 15, "on": 3, "rest": 22, "hurt": 15.0, "stop": 1.17, "reach": 1.37, "lunge": 0.50},
	"heavy": {"at": 20, "on": 3, "rest": 28, "hurt": 25.0, "stop": 1.22, "reach": 1.42, "lunge": 0.90},
	"answer": {"at": 6, "on": 3, "rest": 16, "hurt": 15.0, "stop": 1.10, "reach": 1.30, "lunge": 0.90},
	"return": {"at": 10, "on": 3, "rest": 26, "hurt": 15.0, "stop": 1.50, "reach": 1.70, "lunge": 0.90},
}
const FOE := {
	"slash": {"at": 30, "on": 3, "rest": 30, "hurt": 12.0, "post": 30.0, "stop": 1.42, "reach": 1.62, "lunge": 1.5, "red": false},
	"back": {"at": 24, "on": 3, "rest": 34, "hurt": 12.0, "post": 30.0, "stop": 1.28, "reach": 1.50, "lunge": 0.9, "red": false},
	"snatch": {"at": 22, "on": 4, "rest": 46, "hurt": 20.0, "post": 0.0, "stop": 1.45, "reach": 1.66, "lunge": 1.5, "red": true},
	"cold": {"at": 48, "on": 3, "rest": 36, "hurt": 12.0, "post": 0.0, "stop": 1.42, "reach": 1.62, "lunge": 1.5, "red": false, "catch": "cold_cut"},
}
const FOE_HP := 45.0
const NUMB := 240
const CAUGHT := 60           # how long they stand open after a catch
const BRACED := 4.0          # a heavy blow on his raised blade
const GUARDED := 6.0         # a Cold Cut through a held guard

var hero := {}
var foe := {}
var events: Array = []
var frame := 0
var over := ""               # "" | "won" | "lost"
var turns := 0               # attacks the Coat-cutter has started
var first := {"slash": true}  # blows the player has never seen come down slower, once in a game
var rng := RandomNumberGenerator.new()

func _init(s := 1) -> void:
	rng.seed = s
	hero = {"x": -START_GAP * 0.5, "face": 1, "state": "idle", "t": 0, "hp": 100.0, "post": 0.0, "calm": 999, "move": "", "spent": false,
		"chain": 0, "guard_at": -999, "window": DEFLECT, "held": 0, "dir": 0, "run": 0.0, "turned_at": -999, "push": 0.0, "again": false, "power": "", "numb": 0, "giving": false}
	foe = {"x": START_GAP * 0.5, "face": -1, "state": "ready", "t": 0, "hp": FOE_HP, "move": "", "spent": false, "queue": [], "wait": 70,
		"run": 0.0, "push": 0.0, "row": 0, "open": 48, "numb": 0, "slow": 1.0, "last": "", "wary": false, "behind": false, "missed": false}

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
		_parried()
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
	elif foe.hp <= 0.0:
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
		h.window = DEFLECT_MASH if frame - h.guard_at <= MASH else DEFLECT
		h.guard_at = frame
	if i.get("power", false) and (h.state in ["idle", "guard"] or h.state == "attack" and h.move != "return" and h.t >= HERO[h.move].at + HERO[h.move].on):
		if h.power != "" and h.numb == 0:
			say("return", {"power": h.power})
			h.power = ""
			h.chain = 0
			h.giving = true
			_swing("return")
			return
		say("no_power")
	match h.state:
		"idle", "guard":
			_free(i)
		"attack":
			var m: Dictionary = HERO[h.move]
			if h.t <= m.at:
				var more: float = gap() - m.stop
				h.x += h.face * clampf(more, 0.0, m.lunge / m.at)
			elif i.attack_press:
				h.again = true              # a press during the blow counts for the next one
			if h.t >= m.at + m.on:
				if i.step or i.guard_press:
					_free(i)
				elif h.held >= HOLD and h.move != "heavy" and h.numb == 0 and h.move != "return":
					h.held = -999
					_swing("heavy")
				elif h.again and not h.move in ["heavy", "return"] and h.t >= m.at + m.on + 4 and h.chain < 3:
					_swing(["light1", "light2", "light3"][h.chain])
				elif h.t >= m.at + m.on + m.rest:
					h.chain = 0
					_go(h, "idle")
		"step":
			h.x += h.dir * (0.155 if h.t <= 11 else 0.02)
			if h.t >= STEP:
				_go(h, "idle")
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
	elif i.guard_press or i.guard or (h.state == "guard" and frame - h.guard_at <= DEFLECT):
		if h.state != "guard":
			h.face = side()
			h.chain = 0
			_go(h, "guard")
			say("guard")
	elif i.attack_press:
		h.chain = 0
		_swing("answer" if frame - h.turned_at <= 22 else "light1")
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

## a wary Coat-cutter stops plain blows with the cutter unless he is open; a heavy blow and a Return go through
func _foe_guards() -> bool:
	if not foe.wary or hero.move in ["heavy", "return"]:
		return false
	return foe.state in ["ready", "parry", "tell"] or foe.state == "attack" and not foe.missed and (foe.spent or foe.t < foe_at() + FOE[foe.move].on)

func _parried() -> void:
	hero.spent = true
	hero.chain = 3                       # the string ends here
	hero.push = -hero.face * 0.05
	say("parried", {"move": hero.move})
	if foe.state in ["ready", "parry"]:
		_go(foe, "parry")
		foe.t = 0

func _hurt_foe() -> void:
	var m: Dictionary = HERO[hero.move]
	hero.spent = true
	# a heavy blow he sees coming lands on his blade: it still moves him, but hurts little
	var braced: bool = foe.wary and hero.move == "heavy" and not foe.state in ["stunned", "hurt"] and not (foe.state == "attack" and foe.missed)
	foe.hp = maxf(foe.hp - (BRACED if braced else m.hurt), 0.0)
	foe.queue = []
	foe.row += 1
	foe.wary = foe.wary or hero.move == "heavy"
	foe.push = hero.face * (0.075 if hero.move in ["heavy", "light3", "return"] else 0.022)
	foe.behind = false
	_go(foe, "hurt")
	say("hit", {"who": "foe", "move": hero.move, "hp": foe.hp})
	if hero.move == "return":
		hero.giving = false
		foe.numb = NUMB
		say("return_hit")
		say("numb", {"who": "foe"})

# ---------------------------------------------------------------- the Coat-cutter
func _foe() -> void:
	var f := foe
	f.t += 1
	f.run = 0.0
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
			# a heavy blow is slow: seen once, he slips back from it and comes in behind it
			if _slips():
				return
			# he hit the air close by: a good moment
			var missed: bool = hero.state == "attack" and hero.t > HERO[hero.move].at + HERO[hero.move].on and not hero.spent and gap() < 2.4
			if f.t >= f.wait or (missed and f.t > 12):
				_choose()
		"tell":
			if _slips():
				return
			f.face = -side()
			if f.t >= int(TELL * f.slow):
				_begin(f.move)
		"attack":
			var m: Dictionary = FOE[f.move]
			var at := foe_at()
			if f.t <= at and f.t > at / 3:
				f.x += f.face * clampf(gap() - m.stop, 0.0, m.lunge / (at * 2.0 / 3.0))
			if f.t == at + m.on and not f.spent:
				f.missed = true
				say("missed", {"move": f.move})
			if f.t >= at + m.on + (8 if not f.queue.is_empty() else int(m.rest)):
				if f.queue.is_empty():
					_rest()
				else:
					f.face = -side()
					_begin(f.queue.pop_front())
		"hurt":
			if f.t >= (22 if f.row < 2 else 10):
				if f.row >= 2:
					f.row = 0
					_go(f, "scramble")
					f.wary = true                 # from now on he guards himself
					say("scramble")
				else:
					_rest(26)
		"parry":
			if f.t >= 9:
				foe.queue = []
				foe.last = "back"
				_begin("back")
		"stunned":
			if f.t >= f.open:
				_rest(30)
		"scramble":
			f.face = -side()
			if f.behind and f.t >= 20:       # he is past the heavy blow and comes in behind it
				f.behind = false
				f.queue = []
				f.last = "slash"
				_begin("slash")
				return
			if absf(f.x - f.face * 0.1) < EDGE and f.t <= (9 if f.behind else 18):
				f.x -= f.face * 0.095
				f.run = -0.095 * 60.0
			if f.t >= 30:
				_rest(20)

func _slips() -> bool:
	if not foe.wary or hero.state != "attack" or hero.move != "heavy" or hero.t < 7 or hero.t > 12 or gap() > 2.6:
		return false
	foe.behind = true
	_go(foe, "scramble")
	say("scramble")
	return true

func _rest(at_least := 0) -> void:
	foe.wait = at_least + rng.randi_range(34, 78)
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
		_: chain = [["slash"], ["slash", "back"], ["snatch"], ["back"], ["cold"], ["cold"]][rng.randi_range(0, 5)]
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

## frame of contact of the blow that is coming
func foe_at() -> int:
	return int(FOE[foe.move].at * foe.slow)

func _begin(m: String) -> void:
	foe.move = m
	foe.slow = 1.5 if foe.numb > 0 else 1.0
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
		if frame - h.guard_at <= h.window:
			h.turned_at = frame
			h.post = maxf(h.post - 10.0, 0.0)
			foe.queue = []
			var got: String = m.get("catch", "")
			foe.push = -foe.face * (0.03 if got == "" else -0.02)      # caught: pulled forward
			foe.open = 48 if got == "" else CAUGHT
			if h.numb > 0:
				h.numb = 0
				say("numb_over", {"who": "hero"})
			if not traded:
				_go(foe, "stunned")
			say("deflect", {"move": foe.move})
			if got != "":
				h.power = got
				say("caught", {"power": got})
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
	h.calm = 0
	h.push = foe.face * (0.09 if m.red else 0.05)
	_go(h, "hurt")
	say("hit", {"who": "hero", "move": foe.move, "hp": h.hp})
	if m.has("catch"):
		h.numb = NUMB
		say("numb", {"who": "hero"})
