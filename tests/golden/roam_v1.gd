# Golden cases for contracts/roam_v1.md. Run from prototype/snowy_anime_godot (needs no window):
#   godot --headless --fixed-fps 60 --path . -s ../../tests/golden/roam_v1.gd      last line must be: RESULT bad=0
extends SceneTree
# adversarial: try to break shards, street moments and paints
var sv; var g; var R; var bad := 0
func ok(c, n):
	if not c: bad += 1
	print("OK   " if c else "BAD  ", n)
func wait(s): await create_timer(s, true, false, true).timeout
func until(f: Callable, secs := 20.0):
	var t := 0.0
	while not f.call() and t < secs: await process_frame; t += root.get_process_delta_time()
	return f.call()
func key(k):
	for d in [true, false]:
		var e := InputEventKey.new(); e.keycode = k; e.physical_keycode = k; e.pressed = d; sv.push_input(e)
func put(p): g.player.position = g.player.clear_spot(Vector3(p.x, 0.15, p.z)); g.player.vel = Vector3.ZERO; g.look = g.player.position; await wait(0.25)
func _initialize():
	sv = SubViewport.new(); sv.size = Vector2i(800,450); sv.size_2d_override = Vector2i(2560,1440); sv.size_2d_override_stretch = true
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS; sv.own_world_3d = true; root.add_child(sv)
	g = load("res://living/living_city.tscn").instantiate(); sv.add_child(g)
	while not g.ready_done or not g.in_room or g.room_view.busy: await process_frame
	R = g.roam; await wait(0.8); g.room_view.visible = false; g._leave(""); await wait(0.3)
	# the own car at its first place must not stop the fight
	await put(g.duel.home + Vector3(0, 0, 1.5)); ok(await until(func(): return g.duel.active, 6.0), "fight starts with the own car at its first place"); print("   why: car '", g.duel._car_near(), "' d ", g.player.position.distance_to(g.duel.at), " out ", g.duel.out, " beaten ", g.duel.beaten, " act ", g.player.act, " busy ", g.duel.busy, " own ", g.fly.body.position.distance_to(g.duel.PLACE.at)); g.duel._won(); await until(func(): return not g.duel.busy and not g.duel.active)
	# moments come by themselves, at a proper time and distance, and are reachable
	await put(Vector3(15, 0, 125)); var seen := {}; var gaps := []
	for n in 9:
		var t := 0.0
		if n > 0:
			if R.wait < 55 or R.wait > 121: bad += 1; print("BAD  wait ", R.wait)
		R.wait = minf(R.wait, 0.5)
		while R.kind == "" and t < 40.0: await process_frame; t += root.get_process_delta_time()
		gaps.append(snappedf(t, 1)); var d = R.at.distance_to(g.player.position)
		if d < 13 or d > 31: bad += 1; print("BAD  distance ", d)
		if not g.city.reachable(g.city.nav_point(R.at)): bad += 1; print("BAD  not reachable ", R.at)
		seen[R.kind] = true; var h = g.play.data["heat"]; var k = R.kind
		await put(R.at + Vector3(0.6, 0, 0.6)); key(KEY_E); key(KEY_E); await wait(0.3)
		if k == "parcel" and R.stage == 1: 
			ok(not R.can(), "parcel: owner is further away"); await put(R.person.position + Vector3(0.8, 0, 0.4)); key(KEY_E); key(KEY_E); await wait(0.3)
		if g.play.data["heat"] - h != 30: bad += 1; print("BAD  ", k, " paid ", g.play.data["heat"] - h)
		await put(g.player.position + Vector3(70, 0, 0) if n % 2 == 0 else Vector3(15, 0, 125) + Vector3(0, 0, 0)); await wait(0.3)
		if R.kind != "" : await put(Vector3(-100, 0, 49)); await wait(0.3)
		if R.kind != "": bad += 1; print("BAD  moment stays ", R.kind, " ", g.player.position.distance_to(R.at))
	print("   gaps ", gaps); ok(seen.size() == 3, "4 all three kinds come")
	# never in a room, in the air, in a mission
	R.stop(); R.wait = 0.5; g._enter(g.door_now); await wait(2.0); ok(R.kind == "", "9 none in a room"); await until(func(): return not g.room_view.busy); g.room_view.visible = false; g._leave("")
	g.missions._begin("stolen"); R.wait = 0.2; await wait(1.5); ok(R.kind == "", "9 none in a mission"); g.missions.stop()
	g.fly._view_air(); R.wait = 0.2; await wait(1.0); ok(R.kind == "", "9 none in the air"); R.wait = 999.0
	# every shard by what it is meant for; the car touches nothing
	var hits = g.fly.hits; var v0 = g.fly.extra_v
	for s in R.shards:
		if s["pos"].y > 3.0:
			g.fly._put(s["pos"] - Vector3(0, 0.7, 0), 0.0); g.fly.landed = false; await wait(0.15)
			if not s["got"]: bad += 1; print("BAD  not taken by car ", s["id"])
	ok(g.fly.hits == hits, "1 no wall at the shards in the air"); g.fly._view_street(g.player.spawn); await wait(0.2)
	for s in R.shards:
		if s["pos"].y < 3.0:
			await put(s["pos"])
			if not s["got"]: bad += 1; print("BAD  not taken on foot ", s["id"], " ", g.player.position, " ", s["pos"])
	ok(R.count() == 18 and g.play.data["shards"].size() == 18, "2 all 18, each once"); ok(absf(g.fly.extra_v - 9.0) < 0.01, "3 boosters +9"); 
	var hh = g.play.data["heat"]; await put(R.shards[0]["pos"]); ok(g.play.data["heat"] == hh, "2 gone for good")
	# flying top speed with the strongest boosters
	g.fly._view_air(); g.fly.last_dock = "steam_seam"; g.fly.reset_to_dock(); g.fly.auto = {"fwd": 1.0, "turn": 0.0, "up": 0.0, "boost": true}; await wait(2.5); print("   top speed ", snappedf(g.fly.hv.length(), 0.1)); ok(g.fly.hv.length() < 50 and g.fly.body.position.is_finite(), "3 speed stays sane"); g.fly.auto = null
	var foot = g.fly.foot_spot("rust_brooklyn"); g.fly._put(foot, g.fly._open_yaw(foot)); g.fly.landed = true; g.fly._view_street(g.player.spawn)
	# paints
	g.play.data["heat"] = 149; await put(foot + Vector3(3, 0, 1)); key(KEY_P); await wait(0.1); ok(R.card, "10 card opens"); key(KEY_D); key(KEY_E); ok(g.play.data["heat"] == 149 and g.play.data["paints"].is_empty(), "11 one Heat short: nothing taken")
	g.play.data["heat"] = 150; key(KEY_E); ok(g.play.data["heat"] == 0 and g.play.data["paint"] == "Ember", "10 exactly enough"); key(KEY_E); ok(g.play.data["heat"] == 0 and g.play.data["paints"].size() == 1, "10 second E does not pay again")
	ok(not g.fly.flying and not g.fly.busy, "E on the card does not start the car"); key(KEY_A); key(KEY_E); ok(g.play.data["paint"] == "Snow white", "10 back to white is free"); for i in 7: key(KEY_A)
	ok(R.pick == 5, "choosing goes round"); key(KEY_P); ok(not R.card, "10 P closes"); key(KEY_P); await put(Vector3(15, 0, 125)); ok(not R.card, "card closes when away")
	# save round trip and damage
	g.play.data["paint"] = "Ember"; var path := "user://roam_test.json"; var f := FileAccess.open(path, FileAccess.WRITE); f.store_string(JSON.stringify(g.play.data)); f.close(); var d2 = g.play.read(path); ok(d2["shards"].size() == 18 and d2["paint"] == "Ember" and d2["moments"] == g.play.data["moments"], "12 save keeps it")
	g.play.data["paint"] = "no such paint"; g.play.data["shards"] = ["x", 3, null, "x"]; R.restart(false); ok(R.count() == 0, "damaged save: no crash"); DirAccess.remove_absolute(path)
	R.begin("parcel", g.player.position + Vector3(1, 0, 0)); g.new_game(); ok(R.kind == "" and R.count() == 0 and g.fly.extra_v == 0.0 and g.play.data["paint"] == "", "new game takes everything back")
	print("RESULT bad=", bad); quit()
