# Golden cases for contracts/catch_return_v1.md. Run from prototype/snowy_anime_godot (needs no window):
#   godot --headless --path . -s ../../tests/golden/catch_return_v1.gd      last line must be: RESULT bad=0
extends SceneTree
const R := preload("res://living/duel_rules.gd")
const Sim := preload("res://living/duel_sim.gd")
var bad := 0
func ok(c, n):
	if not c: bad += 1
	print("OK   " if c else "BAD  ", n)
func keys(more := {}):
	var k := {"dir": 0, "attack": false, "attack_press": false, "guard": false, "guard_press": false, "step": false, "power": false}
	k.merge(more, true); return k
## a Cold Cut right in front of him; guard = frames before contact that guard goes down, -1 = never, 99 = held from the start
func cold(guard: int):
	var r = R.new(5); r.first = {}; r.foe.x = r.hero.x + r.side() * 1.6; r._begin("cold"); var seen := {}
	for k in 60:
		var left: int = r.foe_at() - r.foe.t
		r.tick(keys({"guard": guard >= 0 and left <= guard, "guard_press": left == guard or guard == 99 and k == 0}))
		for e in r.events: seen[e.kind] = true
		if seen.has("caught") or seen.has("block") or seen.has("hit"): break
	return [r, seen]
func _initialize():
	var q = cold(5); ok(q[1].has("caught") and q[0].hero.power == "cold_cut" and q[0].hero.hp == R.new(1).hero.hp and q[0].foe.state == "stunned", "guard in time catches it, no harm")
	var r = q[0]
	while r.hero.state != "idle" and r.hero.state != "guard": r.tick(keys())
	var hp: float = r.foe.hp; var s := {}
	for k in 30:
		r.tick(keys({"power": k == 0, "attack_press": k == 0, "guard_press": k == 0, "dir": r.side()}))
		for e in r.events: s[e.kind] = s.get(e.kind, 0) + 1
	ok(s.get("return", 0) == 1 and s.has("return_hit") and r.foe.hp == hp - 15.0 and r.foe.numb > 0 and r.hero.power == "", "power key wins over the others, gives it back once: 15 harm, his arm is numb")
	r._begin("slash"); ok(r.foe_at() == int(R.FOE["slash"].at * 1.5), "a numb Coat-cutter winds up slower")
	q = cold(99); ok(q[1].has("block") and q[0].hero.numb > 0 and q[0].hero.power == "", "a held guard: through it, arm numb"); ok(is_equal_approx(R.new(1).hero.hp - q[0].hero.hp, 6.0), "a held guard costs 6")
	r = q[0]; r.hero.power = "cold_cut"; r.hero.state = "idle"; r.foe.state = "ready"; r.foe.t = 0; s = {}
	r.tick(keys({"power": true}))
	for e in r.events: s[e.kind] = true
	ok(s.has("no_power") and not s.has("return") and r.hero.power != "", "a numb arm cannot return, and keeps it")
	q = cold(-1); ok(q[1].has("hit") and is_equal_approx(R.new(1).hero.hp - q[0].hero.hp, 12.0) and q[0].hero.numb > 0, "no guard: 12 and numb")
	r = R.new(2); r.tick(keys({"power": true})); ok(r.events.any(func(e): return e.kind == "no_power"), "nothing held: only a click")
	# fight_flow_v1
	r = R.new(3); r.first = {}; r.foe.x = r.hero.x + r.side() * 1.1; s = {}; var hp0: float = r.foe.hp
	for k in 70:
		r.foe.wait = 999; r.tick(keys({"attack_press": r.hero.state == "idle" or r.hero.t > 8, "dir": r.side()}))
		for e in r.events: s[e.kind] = s.get(e.kind, 0) + 1
	ok(s.get("guarded", 0) >= 2 and s.get("turned", 0) == 1 and r.foe.bal < 100.0 and r.foe.hp == hp0, "flow 1 2: blows on his guard cost balance, the third is turned %s" % s)
	r = R.new(3); r._lose(100.0); ok(r.foe.state == "broken" and r.over == "", "flow 8: empty balance puts him on a knee"); r.foe.x = r.hero.x + r.side() * 2.0; s = {}
	for k in 40:
		r.tick(keys({"attack_press": k == 2}))
		for e in r.events: s[e.kind] = true
	ok(s.has("finish") and r.over == "won", "flow 9: one press finishes")
	r = R.new(3); r._lose(100.0); r.foe.x = r.hero.x + r.side() * 4.0
	for k in R.DOWN + 2: r.tick(keys())
	ok(r.foe.state != "broken" and r.foe.bal >= 50.0 and r.over == "", "nobody finishes him: up again with half his balance")
	r = R.new(3); r.foe.hp = 5.0; r.foe.state = "stunned"; r.foe.x = r.hero.x + r.side() * 1.0
	for k in 12: r.tick(keys({"attack_press": k == 0}))
	ok(r.foe.state == "broken" and r.over == "", "no health left: on his knee, waiting for the last blow")
	# fight_patterns_v1
	var moves = func(gap0: float, script: Callable) -> Array:
		var q2 = R.new(3); q2.first = {}; q2.foe.x = q2.hero.x + gap0; var got := []
		for k in 90:
			q2.foe.wait = 999; q2._go(q2.foe, "stunned"); q2.foe.open = 999; q2.foe.hp = 100.0; q2.foe.bal = 100.0
			q2.tick(script.call(k, q2))
			for e in q2.events:
				if e.kind == "swing": got.append(e.move)
		return got
	ok(moves.call(2.6, func(k, _q): return keys({"attack_press": k == 1}))[0] == "dash", "pat 1: from far a dash")
	ok(moves.call(1.5, func(k, _q): return keys({"step": k == 1, "dir": 1 if k == 1 else 0, "attack_press": k == 14}))[0] == "kick", "pat 2: out of a step a kick")
	var mv: Array = moves.call(1.1, func(k, q2): q2.hero.turned_at = q2.frame if k == 0 else q2.hero.turned_at; return keys({"attack_press": k % 4 == 1}))
	ok(mv.slice(0, 3) == ["answer", "cross", "light3"], "pat 3: answer, cross, hammer %s" % str(mv))
	ok("upper" in moves.call(1.1, func(k, _q): return keys({"attack": k < 3 or k > 10, "attack_press": k in [1, 11]})), "pat 4: second blow held, the uppercut")
	mv = moves.call(2.6, func(k, q2): q2.hero.numb = 200; return keys({"attack_press": k == 1})); ok(mv[0] == "light1", "pat 5: numb arm, no dash")
	r = R.new(3); r._swing("heavy"); r.tick(keys()); r.tick(keys({"guard": true, "guard_press": true})); ok(r.hero.state == "guard", "pat 13: guard drops an own blow")
	r = R.new(3); r.tick(keys({"guard_press": true})); var up := 0
	while r.hero.state == "guard" and up < 60: r.tick(keys()); up += 1
	ok(up == R.TAP or up == R.TAP + 1, "pat 14: a tap keeps the guard up %d" % up)
	var twice := 0; var all := {}
	for sd in 40:
		r = R.new(sd); r.turns = 6; var was := ""
		for k in 30:
			r.foe.bal = 100.0 if k < 15 else 40.0; r._choose(); twice += int(r.foe.string == was); was = r.foe.string; all[was] = true
	ok(twice == 0 and all.size() == 14, "pat 11 12: %d different strings, none twice running" % all.size())
	for w in [["mash", 0, 59], ["heavy", 0, 59], ["hold", 0, 59], ["half", 141, 200]]:      # cases 19, 20 and A6
		var won := 0
		for sd in 200: won += int(Sim.fight(sd + 1, w[0])[0] == "won")
		ok(won >= w[1] and won <= w[2], "%s wins %d of 200" % [w[0], won])
	print("RESULT bad=", bad); quit()
