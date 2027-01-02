extends SceneTree
const R := preload("res://living/duel_rules.gd")
static func fight(sd, how) -> Array:
	var r = R.new(sd); r.first = {}; var rng := RandomNumberGenerator.new(); rng.seed = sd * 7 + 1
	var plan := 0; var did := -1; var ev := {}
	for k in 60 * 180:
		var i := {"dir": 0, "attack": false, "attack_press": false, "guard": false, "guard_press": false, "step": false, "power": false}
		if how == "mash": i.dir = r.side(); i.attack_press = k % 8 == 0
		elif how == "heavy": i.dir = r.side(); i.attack = k % 60 < 50; i.attack_press = k % 60 == 0
		elif how == "hold": i.guard = true; i.guard_press = k == 0
		else:
			var f = r.foe
			if f.state == "attack" and did != r.frame - f.t:
				if f.t == 1: plan = 1 if rng.randf() < (0.5 if how == "half" else 0.85) else 0
				if f.move == "snatch":
					if f.t == 8: i.step = plan == 1; i.dir = -r.side()
				elif f.t == r.foe_at() - 6 and plan: i.guard_press = true
				i.guard = f.move != "snatch" and plan and f.t >= r.foe_at() - 6
			elif f.state in ["stunned", "hurt", "broken"]:
				if r.hero.power != "" and r.hero.numb == 0 and how != "nopower": i.power = k % 6 == 0
				else: i.attack_press = k % 6 == 0
				i.dir = r.side()
			elif r.gap() > 2.3: i.dir = r.side()
		r.tick(i)
		for e in r.events: ev[e.kind] = ev.get(e.kind, 0) + 1
		if r.over != "": return [r.over, k / 60.0, ev]
	return ["time", 180.0, ev]
func _initialize():
	for how in ["mash", "heavy", "hold", "half", "good"]:
		var w := 0; var l := 0; var t := 0.0; var all := {}
		for sd in 200:
			var q = fight(sd + 1, how); w += int(q[0] == "won"); l += int(q[0] == "lost"); t += q[1]
			for e in q[2]: all[e] = all.get(e, 0) + q[2][e]
		print("RESULT ", how, " won ", w, " lost ", l, " secs ", snappedf(t / 200, 0.1), " ", all)
	quit()
