extends SceneTree
## Golden cases for contracts/street_talk_v1.md. Run from prototype/snowy_anime_godot, needs no window:
##   godot --headless --fixed-fps 60 --path . -s ../../tests/golden/street_talk_v1.gd      last line must be: RESULT bad=0
var g
var T
var bad := 0
func ok(c: bool, n: String) -> void:
	if not c: bad += 1
	print("OK   " if c else "BAD  ", n)
func wait(s: float) -> void: await create_timer(s, true, false, true).timeout
## puts him next to somebody who can be seen and lets a line come
func meet() -> bool:
	T.who = null
	T.wait = 0.0
	for k in 200:
		var best = null
		for n in g.mgr.npcs:
			if T._seen(n) and n != T.last and CityWorld.area_at(n.position.x, n.position.z) == "rust_brooklyn" and (best == null or n.position.distance_to(g.player.position) < best.position.distance_to(g.player.position)): best = n
		if best != null: g.player.position = g.player.clear_spot(best.position + Vector3(1.5, 0.1, 0))
		await wait(0.15)
		if T.who != null: return true
		T.wait = 0.0
	return false
func _initialize() -> void:
	var sv := SubViewport.new()
	sv.size = Vector2i(800, 450)
	sv.size_2d_override = Vector2i(2560, 1440)
	sv.size_2d_override_stretch = true
	sv.own_world_3d = true
	root.add_child(sv)
	g = load("res://living/living_city.tscn").instantiate()
	sv.add_child(g)
	while not g.ready_done or not g.in_room or g.room_view.busy: await process_frame
	T = g.talk
	await wait(0.8)
	T.wait = 0.0
	await wait(0.5)
	ok(T.who == null, "silent in a room")
	g.room_view.visible = false
	g._leave("")
	g.heaters.restart()
	g.duel.beaten = false
	g.play.data["moments"] = 0
	g.roam.wait = 1e9
	await wait(4.0)
	g.ui.strip_t = 0.0
	ok(await meet(), "1 somebody speaks")
	ok(T.LINES["cold"].has(T.words), "6 nothing lit: only the cold")
	var first = T.who
	await wait(T.SECS + 0.3)
	ok(T.who == null and T.wait >= 13.0, "4 then quiet for a while (%.0f s)" % T.wait)
	ok(T.last == first, "4 the last one is remembered")
	# 3 no line twice before all are said
	var said := {}
	for k in T.LINES["cold"].size(): said[T._next("cold")] = 1
	T.decks.clear()
	said.clear()
	for k in T.LINES["cold"].size(): said[T._next("cold")] = 1
	ok(said.size() == T.LINES["cold"].size(), "3 no line twice before all are said")
	# 5 just lit
	var hs: Array = g.heaters.list.filter(func(h): return h["area"] == "rust_brooklyn")
	g.heaters._light(hs[0])
	await wait(0.1)
	ok(T.wait <= 4.0 and T.kinds()[0] == "just_lit", "5 a fresh heater comes first")
	await wait(4.0)
	g.ui.clear()
	g.play.hud.banner["t"] = 9.0
	ok(await meet() and T.LINES["just_lit"].has(T.words), "5 and is spoken of")
	await wait(4.0)
	T.lit_t = 1e9
	g.duel.beaten = true
	var heads := {}
	for k in 60: heads[T.kinds()[0]] = 1
	ok(heads.has("thief") and heads.has("some_lit") and not heads.has("cold"), "2 deeds and district in turns %s" % [heads.keys()])
	for h in hs: if not h["lit"]: g.heaters._light(h)
	g.heaters.show_t = -1.0
	await wait(0.1)
	T.lit_t = 1e9
	heads.clear()
	for k in 60: heads[T.kinds()[0]] = 1
	ok(heads.has("here_warm") and not heads.has("heard_warm"), "7 warm here")
	g.player.position = g.player.clear_spot(Vector3(CityWorld.doors[50]["pos"].x, 0.15, CityWorld.doors[50]["pos"].y))
	heads.clear()
	for k in 60: heads[T.kinds()[0]] = 1
	ok(heads.has("heard_warm") and not heads.has("here_warm"), "7 elsewhere they have heard of it")
	# silence
	g.play.hud.banner["t"] = 9.0
	await wait(3.0)
	g.ui.clear()
	g.play.hud.banner["t"] = 9.0
	for what in ["somebody else speaks", "mission", "painting", "title", "car", "fight near"]:
		var came: bool = await meet()
		match what:
			"somebody else speaks": g.ui.say("Moth", "x")
			"mission": g.missions.on = "test"
			"painting": g.shots.play("warm")
			"title": g.title = true
			"car": g.fly.flying = true
			"fight near": g.duel.out = true
		ok(came and not T.quiet(), "silent: " + what)
		g.ui.clear()
		g.missions.on = ""
		g.shots.stop()
		g.title = false
		g.fly.flying = false
		g.duel.out = false
	# the speaker goes indoors, or is removed
	ok(await meet(), "somebody speaks again")
	T.who.visible = false
	await wait(0.1)
	ok(T.who == null, "speaker gone: words gone")
	await meet()
	# words and key prompt
	var hit := 0
	for k in 60:
		g.prompt.text = "E  Warm them up"
		g.prompt.reset_size()
		g.prompt.position = g.cam.unproject_position(T.who.position + Vector3(0, 2.0 + 0.02 * k, 0)) - g.prompt.size * 0.5 if T.who != null else Vector2.ZERO
		if T.who != null and T.box().intersects(Rect2(g.prompt.position / T.Hud.BIG, g.prompt.size / T.Hud.BIG)): hit += 1
	ok(hit == 0, "never over a key prompt")
	# long walk: how often
	T.stop()
	g.heaters.show_t = -1.0
	var times := 0
	var had := false
	for k in 180 * 60:
		await physics_frame
		if k % 90 == 0 and T.who == null:
			var n = g.mgr.npcs[(k / 90) % g.mgr.npcs.size()]
			if T._seen(n): g.player.position = g.player.clear_spot(n.position + Vector3(1.5, 0.1, 0))
		if T.who != null and not had: times += 1
		had = T.who != null
	ok(times >= 3 and times <= 13, "%d lines in 3 minutes among people" % times)
	g.to_title()
	ok(T.who == null, "title screen clears it")
	print("RESULT bad=", bad)
	quit()
