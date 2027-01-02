extends Node
## Looks at the street fight without a player.
##   -- --duelcheck=<folder>                 reach of every blow (case S15), then a scripted fight with pictures
##   -- --duelcheck=<folder> --lose          stands still and loses
##   add --window to save the real window, bars and all, instead of a 16:9 picture of the stage
var g
var d
var n_pic := 0

func wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func snap(nm: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if d.active:
		d.hold = maxi(d.hold, 8)          # the picture shows this very tick
	if d.active and not d.busy and not g.args.has("window"):
		await RenderingServer.frame_post_draw
		d.stage.vp.get_texture().get_image().save_jpg("%s/%02d_%s.jpg" % [g.args["duelcheck"], n_pic, nm], 0.92)
		n_pic += 1
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%02d_%s.jpg" % [g.args["duelcheck"], n_pic, nm], 0.92)
	n_pic += 1

func reach() -> void:
	var R = d.Rules
	var bad := 0
	for who in ["hero", "foe"]:
		var table: Dictionary = R.HERO if who == "hero" else R.FOE
		for m in table:
			var drawn: float = d.stage.drawn(who, m)
			var off: float = drawn - table[m]["stop"]
			if absf(off) > 0.20:
				bad += 1
			g._log({"stage": "reach", "who": who, "move": m, "drawn": snappedf(drawn, 0.01), "rule": table[m]["stop"], "off": snappedf(off, 0.01), "ok": absf(off) <= 0.20})
	g._log({"stage": "reach", "faults": bad})

func keys(more := {}) -> Dictionary:
	var k := {"dir": 0, "attack": false, "guard": false, "attack_press": false, "guard_press": false, "step": false, "power": false}
	k.merge(more, true)
	return k

func run(game) -> void:
	g = game
	d = g.duel
	if not g.args.has("window"):
		d.stage.fixed = Vector2i(1600, 900)
	g.player.auto = {"move": Vector2.ZERO, "run": false, "jump": false}
	await reach()
	g.player.position = d.home + d.PLACE.out * 5.0 + Vector3(0, 0.1, 0)
	g.look = g.player.position
	await wait(20)
	await snap("street")
	await wait(70)
	await snap("steps_out")
	g.player.position = d.at + d.PLACE.out * 2.2
	await wait(4)
	while not d.active:
		await get_tree().physics_frame
	for k in 8:
		await get_tree().process_frame
	await snap("cut")
	d.auto = keys()
	while d.busy:
		await get_tree().physics_frame
	await snap("stand")
	if g.args.has("lose"):
		while d.active:
			await get_tree().physics_frame
			if d.rules.over == "lost" and d.after in [20, 60]:
				await snap("down")
		await wait(150)
		await snap("home")
		get_tree().quit()
		return
	var seen := {}
	var t := 0
	while d.active and t < 3600:
		t += 1
		var r = d.rules
		var h: Dictionary = r.hero
		var f: Dictionary = r.foe
		var k := keys()
		if r.over == "" and d.hold == 0:
			if f.state == "attack" and not r.FOE[f.move].red and f.t == int(r.FOE[f.move].at) - 5 and h.state in ["idle", "guard"]:
				k = keys({"guard": true, "guard_press": true})
			elif f.state == "stunned" and not seen.has("deflect2"):
				k = keys()
			elif f.state == "tell" and f.t > 30 or f.state == "attack" and f.move == "snatch" and f.t >= 12 and f.t <= 16:
				k = keys({"dir": -1, "step": f.state == "attack"})
			elif f.state == "stunned" and seen.has("deflect2"):
				k = keys({"attack": true, "attack_press": h.state == "idle" or h.t % 6 == 0})
			elif f.state == "ready" and r.turns >= 3 and r.gap() > 1.3:
				k = keys({"dir": 1})
			elif f.state == "ready" and r.turns >= 3:
				k = keys({"attack": true, "attack_press": true})
		d.auto = k
		await get_tree().physics_frame
		for w in [["h", h], ["f", f]]:
			var s: Dictionary = w[1]
			var nm := "%s_%s%s" % [w[0], s.state, "_" + s.move if s.state in ["attack", "tell"] else ""]
			var at := 8
			if s.state == "attack":
				at = (r.HERO if w[0] == "h" else r.FOE)[s.move].at
			if s.state != "idle" and s.state != "ready" and s.t == at and not seen.has(nm):
				seen[nm] = true
				await snap(nm)
			if s.state == "attack" and s.t == at / 2 and not seen.has(nm + "_up"):
				seen[nm + "_up"] = true
				await snap(nm + "_up")
		for e in r.events:
			if e.kind == "deflect":
				if seen.has("deflect"):
					seen["deflect2"] = true
				seen["deflect"] = true
				await snap("deflect")
		if r.over == "won" and d.after in [40, 88, 130]:
			await snap("won")
	g._log({"stage": "duelcheck", "ticks": t, "over": d.rules.over})
	while d.busy:
		await get_tree().physics_frame
	await wait(40)
	await snap("street_after")
	get_tree().quit()
