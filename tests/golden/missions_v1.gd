# Golden cases for contracts/missions_v1.md. Run from prototype/snowy_anime_godot:
#   godot --fixed-fps 60 --disable-vsync --path . -s ../../tests/golden/missions_v1.gd      last line must be: RESULT bad=0
extends SceneTree
# adversarial: try to break the missions
var sv; var g; var M; var bad := 0
func ok(c, n):
	if not c: bad += 1
	print("OK   " if c else "BAD  ", n)
func wait(s): await create_timer(s, true, false, true).timeout
func until(f: Callable, secs := 20.0):
	var t0 := Time.get_ticks_msec()
	while not f.call() and Time.get_ticks_msec() - t0 < secs * 1000: await process_frame
	return f.call()
func key(k):
	for d in [true, false]:
		var e := InputEventKey.new(); e.keycode = k; e.physical_keycode = k; e.pressed = d; sv.push_input(e)
func to(id, off := Vector3(1.4, 0.15, -0.5)):
	g.player.position = g.player.clear_spot(M.people[id]["pos"] + off); g.look = g.player.position; await wait(0.3)
func take(id): await to(id); key(KEY_E); await wait(0.5); key(KEY_E); await wait(0.2)
func street(): 
	if g.fly.flying: g.fly._view_street(g.player.spawn)
	await wait(0.1)
# steer like a player: hold forward, turn and rise to the goal
func pilot(goal: Vector3, boost: bool, land := false) -> Dictionary:
	var f = g.fly; var rel: Vector3 = goal - f.body.position - Vector3(0, 0.7, 0)
	var off := wrapf(atan2(rel.x, rel.z) - f.yaw, -PI, PI); var dist := Vector2(rel.x, rel.z).length()
	return {"fwd": 1.0 if absf(off) < 1.2 or dist > 45 else (0.0 if f.v > 9 else 1.0), "turn": clampf(-off * 3.0, -1, 1), "up": clampf(rel.y * 0.5, -1, 1) if absf(rel.y) > 0.8 else 0.0, "boost": boost and absf(off) < 0.3}
func lap(boost: bool) -> float:
	g.fly._view_air(); g.fly.last_dock = "steam_seam"; g.fly.reset_to_dock(); M._begin("rings")
	var secs := 0.0
	while M.on == "rings" and secs < 160.0:
		var h = g.fly.hoops[M.course[M.at]]; var b = g.fly.body.position + Vector3(0, 0.7, 0); var rel = h[0] - b
		var ax: Vector3 = h[1]
		if M.at + 1 < M.course.size() and (g.fly.hoops[M.course[M.at + 1]][0] - h[0]).dot(ax) < 0: ax = -ax
		if M.at + 1 == M.course.size() and (h[0] - g.fly.hoops[M.course[M.at - 1]][0]).dot(ax) < 0: ax = -ax
		var ahead = rel.dot(ax); var side = (rel - ax * ahead).length()
		var aim = h[0] - ax * clampf(side * 1.2, 0.0, 40.0) if ahead > 0 and side > 2.0 else (h[0] - ax * 30.0 if ahead <= 0 else h[0])
		g.fly.auto = pilot(aim, boost)
		if Engine.get_process_frames() % 300 == 0: print("   at ", M.at, " ahead ", snappedf(ahead, 1), " side ", snappedf(side, 1), " t ", snappedf(secs, 1))
		secs += root.get_process_delta_time(); await process_frame
	g.fly.auto = null
	return g.play.data["times"].get("rings", -1.0)
func _initialize():
	sv = SubViewport.new(); sv.size = Vector2i(1600,900); sv.size_2d_override = Vector2i(2560,1440); sv.size_2d_override_stretch = true
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS; sv.own_world_3d = true; root.add_child(sv)
	g = load("res://living/living_city.tscn").instantiate(); sv.add_child(g)
	while not g.ready_done: await process_frame
	M = g.missions
	await until(func(): return g.in_room and not g.room_view.busy); await wait(0.8); g.room_view.visible = false; g._leave(""); await wait(0.3)
	for id in M.people:
		var p = M.people[id]["pos"]; ok(g.city.reachable(g.city.nav_point(p)) and g.player._free_at(p + Vector3(0,0.15,0)), "reachable and free: " + id)
	# before the opening is over
	g.story.on = true; g.play.data["story"] = 4; await to("delivery"); ok(not M.can() and not M.people["delivery"]["node"].visible, "1 nobody there before the opening ends"); g.story.on = false
	# offer, walk away, mash E
	await to("delivery"); ok(M.can(), "1 prompt"); key(KEY_E); key(KEY_E); key(KEY_E); ok(M.offer == "delivery" and M.on == "", "2 mashing E does not accept blindly")
	await to("stolen"); await wait(0.2); ok(M.offer == "" and M.on == "", "2 walking away closes it")
	await take("delivery"); ok(M.on == "delivery" and M.carrying and absf(M.clock) < 1.0, "3 taken"); ok(g.fly.coming or g.fly.body.position.distance_to(g.player.position) < 25, "3 car comes or is near")
	await to("rings"); ok(not M.can(), "two missions never at once"); await to("stolen"); ok(not M.can(), "two missions never at once (child)")
	var t: float = M.clock; g._enter(g.door_now); await wait(0.7); ok(M.clock - t < 0.15, "14 clock waits in a room (%.2f)" % (M.clock - t)); key(KEY_BACKSPACE); ok(M.on == "delivery", "Backspace in a room does nothing")
	await until(func(): return not g.room_view.busy); g.room_view.visible = false; g._leave("")
	g.paused if false else null
	key(KEY_ESCAPE); await wait(0.3); var pc = M.clock; await wait(0.5); ok(M.clock - pc < 0.05, "pause stops the clock"); key(KEY_ESCAPE); await wait(0.4); ok(not paused, "pause ends")
	key(KEY_BACKSPACE); ok(M.on == "" and g.ui.goal != M.INFO["delivery"]["go"], "15 left the job")
	await wait(1.3); ok(g.play.data["heat"] == 0, "15 nothing earned")
	# fail by bumps, retry twice fast
	await take("delivery"); for i in 9: M._bump()
	ok(M.on == "" and M.failed == "delivery", "4 empty battery fails once"); key(KEY_ENTER); key(KEY_ENTER); ok(await until(func(): return M.on == "delivery" and not M.busy), "6 Enter tries again"); ok(M.charge == 1.0 and g.player.position.distance_to(M.people["delivery"]["pos"]) < 6, "6 back at the start")
	M.clock = 119.8; await wait(0.5); ok(M.failed == "delivery", "6 time over"); await wait(11.0); key(KEY_ENTER); await wait(0.2); ok(M.on == "" and not M.busy, "retry offer ends by itself")
	# a real delivery by car
	await take("delivery"); g.fly.coming = false; var foot = g.fly.foot_spot("rust_brooklyn"); g.fly._put(foot, g.fly._open_yaw(foot)); g.fly.landed = true; g.fly._view_air()
	var goal: Vector3 = g.fly.foot_spot("dead_queens_frozen_bay"); var phase := 0; var t1 := Time.get_ticks_msec()
	while phase < 3 and Time.get_ticks_msec() - t1 < 110000 and M.on == "delivery":
		var b = g.fly.body.position; var flat := Vector2(b.x - goal.x, b.z - goal.z).length()
		if phase == 0: g.fly.auto = {"fwd": 0.0, "turn": 0.0, "up": 1.0, "boost": false}; phase = 1 if b.y > 60 else 0
		elif phase == 1: g.fly.auto = pilot(Vector3(goal.x, 60, goal.z), false); phase = 2 if flat < 9 else 1
		elif phase == 2:
			g.fly.auto = {"fwd": 0.0 if flat < 3.0 else clampf(flat * 0.1, 0.0, 1.0) * (1.0 if g.fly.v < 3.0 else 0.0), "turn": pilot(goal, false)["turn"] if flat > 2.0 else 0.0, "up": -1.0, "boost": false}
			if g.fly.landed: phase = 3
		await process_frame
	g.fly.auto = null; print("   flight phase ", phase, " clock ", snappedf(M.clock, 0.1), " charge ", M.charge, " car ", g.fly.body.position)
	ok(phase == 3, "5 a car can land near the goal"); g.fly.leave(); await until(func(): return not g.fly.flying and not g.fly.busy); print("   walk left ", snappedf(g.player.position.distance_to(M.people["delivery_to"]["pos"]), 0.1), " m")
	await to("delivery_to"); var h0 = g.play.data["heat"]; key(KEY_E); key(KEY_E); await wait(0.1); ok(M.on == "" and g.play.data["missions"].get("delivery") == 1, "5 handed over once"); print("   paid ", g.play.data["heat"] - h0)
	ok(Engine.time_scale < 1.0, "slow motion on"); await wait(0.9); ok(Engine.time_scale == 1.0, "slow motion ends"); await to("delivery_to"); ok(not M.can(), "nobody asks twice")
	h0 = g.play.data["heat"]; await take("delivery"); await to("delivery_to"); key(KEY_E); await wait(0.1); ok(g.play.data["heat"] - h0 < 90 and g.play.data["heat"] > h0, "13 again pays a third: %d" % (g.play.data["heat"] - h0))
	# title in slow motion
	g.to_title(); ok(Engine.time_scale == 1.0, "16 title ends slow motion"); g.get_viewport().disable_3d = false
	# the child
	g.duel.beaten = true; await take("stolen"); ok(M.on == "stolen" and not g.duel.beaten, "10 Coat-cutter is back"); await to("stolen"); ok(not M.can(), "11 child takes nothing before the fight")
	g.player.position = g.player.clear_spot(g.duel.at + Vector3(0, 0.15, 1.5)); ok(await until(func(): return g.duel.active, 8.0), "10 fight starts"); print("   near: ", g.duel._car_near(), " car to place ", g.fly.body.position.distance_to(g.duel.PLACE.at), " title ", g.title, " out ", g.duel.out, " d ", g.player.position.distance_to(g.duel.at)); g.duel._lost(); await wait(3.0); await until(func(): return not g.duel.busy); ok(M.on == "stolen" and g.in_room, "12 lost: at home, mission still on")
	await until(func(): return not g.room_view.busy); g.room_view.visible = false; g._leave(""); await wait(0.2)
	g.player.position = g.player.clear_spot(g.duel.home + Vector3(0, 0.15, 1.5)); await until(func(): return g.duel.active, 8.0); g.duel._won(); await until(func(): return not g.duel.busy and not g.duel.active); await wait(0.2); ok(M.carrying, "11 has the battery")
	await to("stolen"); key(KEY_E); await wait(0.2); ok(g.play.data["missions"].get("stolen") == 1 and M.helped("stolen"), "11 child is warm")
	# stop in the middle
	await wait(1); await take("stolen"); g.new_game(); ok(M.on == "" and g.play.data["missions"].is_empty(), "16 new game clears"); 
	# races
	for n in [[false, "no boosters"], [true, "boosters"]]:
		g.play.data["times"].erase("rings"); var hits = g.fly.hits; var r = await lap(n[1] if n[1] is bool else n[0]); print("   LAP ", n[1], " ", r, " s, missed ", M.missed, ", hits ", g.fly.hits - hits); ok(r > 0, "9 lap " + n[1])
	await street()
	# damaged save
	g.play.data["times"] = {"rings": "x", "delivery": []}; g.play.data["missions"] = {"delivery": "abc", "rings": -4, "stolen": null}
	await to("rings"); key(KEY_E); await wait(0.5); key(KEY_E); await wait(0.2); ok(M.on == "rings", "damaged save does not stop a mission"); for j in M.course: M._ring(j)
	await wait(0.3); ok(M.on == "", "damaged save: finish"); await wait(1.0)
	print("RESULT bad=", bad, " scale ", Engine.time_scale); quit()
