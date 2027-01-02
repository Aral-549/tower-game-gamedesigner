# Golden cases for contracts/opening_v1.md. Run from prototype/snowy_anime_godot (needs no window):
#   godot --headless --fixed-fps 60 --path . -s ../../tests/golden/opening_v1.gd -- --story --save=test_opening      last line must be: RESULT bad=0
extends SceneTree
# adversarial: try to break the opening
var sv: SubViewport
var g
var bad := 0
func ok(c, n): 
	if not c: bad += 1
	print("OK   " if c else "BAD  ", n)
func key(k, down := true):
	var e := InputEventKey.new(); e.keycode = k; e.physical_keycode = k; e.pressed = down; sv.push_input(e)
func tap(k): key(k); key(k, false)
func wait(s): await create_timer(s).timeout
func until(f: Callable, secs := 25.0):
	var t := 0.0
	while not f.call() and t < secs: await process_frame; t += root.get_process_delta_time()
	return t < secs
func newgame():
	g.play.restart(); g.menu.start_screen(); await wait(1.5); g.menu.begin(true)
	await until(func(): return not g.title and not g.menu.busy)
func cont():
	g.menu._to_start(); await until(func(): return g.title and not g.menu.busy); await wait(1.5)
	g.menu.begin(false); await until(func(): return not g.title and not g.menu.busy)
func _initialize():
	sv = SubViewport.new(); sv.size = Vector2i(1600,900); sv.size_2d_override = Vector2i(2560,1440); sv.size_2d_override_stretch = true
	sv.own_world_3d = true; sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS; root.add_child(sv)
	g = load("res://living/living_city.tscn").instantiate(); sv.add_child(g)
	while not g.ready_done: await process_frame
	await wait(0.5)
	await newgame()
	ok(g.story.step() == 0 and g.in_room, "new game starts at step 0 in the workshop")
	# the exit before anything
	g.room_view.pos = Vector2(0.5, 0.93); await wait(0.1); tap(KEY_E); await wait(0.5)
	ok(g.in_room, "5 cannot leave at step 0"); ok(g.ui.now != null and "without Moth" in g.ui.now.get("text", ""), "5 says why")
	ok(await until(func(): return g.story.step() == 1), "heater goes out though the line was up")
	await until(func(): return g.story.line.is_empty() and g.story.now == null)
	g.room_view.pos = Vector2(0.5, 0.93); await wait(0.1)
	for k in 6: tap(KEY_E)
	await wait(0.6); ok(g.in_room and g.ui.queue.is_empty(), "5 cannot leave at step 1, mashing E makes one line")
	# walk from everywhere to the targets with real floor clamping
	var fl = g.room_view._floor(); var inside := true
	for p in [g.story.RADIATOR, g.story.BENCH, Vector2(0.5,0.93), Vector2(0.70,0.67)]:
		if not Geometry2D.is_point_in_polygon(p, fl): inside = false; print("outside ", p)
	ok(inside, "all places lie on the floor")
	# walk on foot: bench front to radiator to exit
	g.room_view.pos = Vector2(0.5, 0.93); var got := false
	Input.action_press("ui_right"); await wait(0.6); Input.action_press("ui_up"); await until(func(): return not g.story._spot().is_empty(), 6.0)
	got = not g.story._spot().is_empty(); Input.action_release("ui_right"); Input.action_release("ui_up"); print("   at ", g.room_view.pos)
	ok(got, "radiator reachable on foot from the door")
	# pause in a beat
	tap(KEY_E); await wait(0.3); tap(KEY_ESCAPE); await wait(0.5); ok(paused, "10 Esc pauses in a beat"); var st = g.story.still; await wait(0.7); ok(g.story.still == st, "10 the beat waits")
	tap(KEY_ESCAPE); ok(await until(func(): return g.story.step() == 2), "10 goes on after the pause")
	# quit in the middle
	await cont(); ok(g.story.step() == 2 and g.in_room and g.ui.goal != "", "3 Continue at step 2")
	g.room_view.pos = g.story.BENCH; await until(func(): return not g.story._spot().is_empty(), 5.0); tap(KEY_E); await wait(0.3)
	await cont(); ok(g.story.step() == 2, "3 stopped during the gift: bench again, step %d" % g.story.step())
	await wait(0.3); g.room_view.pos = g.story.BENCH; await until(func(): return not g.story._spot().is_empty(), 5.0); tap(KEY_E)
	ok(await until(func(): return g.story.step() == 3), "3 bench works again")
	g.room_view.pos = Vector2(0.5, 0.93); await wait(0.1); tap(KEY_E); ok(await until(func(): return not g.in_room, 4.0), "door opens with the striker")
	await wait(0.5); ok(g.story.step() == 4, "street: step 4")
	tap(KEY_C); await wait(0.3); ok(not g.fly.coming and not g.fly.flying, "9 no car before the key")
	g.player.position = g.fly.body.position + Vector3(2.0, 0, 0); await wait(0.3); ok(g.near_car == null, "9 no way into a car")
	g.player.position = g.duel.home + Vector3(1, 0, 0); await wait(0.8); ok(not g.duel.out, "8 Coat-cutter stays away")
	# back inside another house and out
	g._enter(CityWorld.doors[3]); await wait(0.6); ok(g.story.cold == 0.0 and (g.room_view.pic.material == null or float(g.room_view.pic.material.get_shader_parameter("cold")) == 0.0), "other rooms are not dark")
	g.room_view.visible = false; g._leave(""); await wait(0.3); ok(g.story.step() == 4, "still step 4 after another room")
	# another heater first
	var h = g.heaters.list.filter(func(x): return x["id"] == "steam_seam_2")[0]
	g.player.position = Vector3(h["stand"].x, 0.15, h["stand"].z); await wait(0.4); tap(KEY_E)
	ok(await until(func(): return g.story.step() == 5, 5.0), "7 another heater counts")
	# run into a house during the sequence
	await wait(1.0); g._enter(g.door_home()); await wait(1.0)
	await cont(); ok(g.story.step() == 5, "3 stopped in step 5"); 
	g.room_view.pos = Vector2(0.5, 0.93); await wait(0.1); tap(KEY_E); await until(func(): return not g.in_room, 4.0)
	ok(await until(func(): return g.story.step() == 6, 40.0), "3 step 5 plays again outside, key given")
	await wait(1.5); ok(g.ui.goal.begins_with("Light "), "goal: " + g.ui.goal + " " + g.ui.goal_n)
	tap(KEY_C); await wait(0.3); ok(g.fly.coming or g.fly.msg != "" or g.fly.busy, "car answers after the key")
	tap(KEY_H); await wait(0.4); ok(g.ui.card > 0.9, "12 H"); tap(KEY_H); await wait(0.4); ok(g.ui.card < 0.1, "12 H again")
	await wait(3.0)
	await cont(); await wait(1.0); ok(g.story.step() == 6 and g.in_room and g.ui.now == null, "2 Continue after the opening: nothing plays"); ok(g.story.cold > 0.9, "workshop is still cold")
	g.room_view.pos = Vector2(0.5, 0.93); await wait(0.1); tap(KEY_E); ok(await until(func(): return not g.in_room, 4.0), "2 door is free")
	# long queue, none lost
	for k in 5: g.ui.say("Moth", "line %d" % k)
	var seen := {}; var t := 0.0
	while t < 14.0: 
		if g.ui.now != null and g.ui.now.has("text"): seen[g.ui.now["text"]] = 1
		await process_frame; t += root.get_process_delta_time()
	ok(range(5).all(func(k): return seen.has("line %d" % k)), "lines wait for each other")
	# new game afterwards
	await newgame(); ok(g.story.step() == 0 and g.heaters.lit_count() == 0 and g.play.data["taught"].size() <= 1 and g.story.moth_up == 0.0, "1 new game: all from the start")
	# save files
	var P = g.play; var f = "user://storytest.json"
	for c in [['{"v":1,"heat":50,"earned":50}', 6], ['{"v":1,"heat":0,"earned":0}', 0], ['{"story":99,"earned":5}', 6], ['{"story":-4}', 0], ['{"story":"x","earned":5}', 0], ['{"story":3,"taught":"no"}', 3]]:
		var w = FileAccess.open(f, FileAccess.WRITE); w.store_string(c[0]); w.close(); var d = P.read(f); ok(d["story"] == c[1] and d["taught"] is Array, "4 save %s -> %s" % [c[0], d["story"]])
	DirAccess.remove_absolute(f)
	print("RESULT bad=", bad); quit()
