# Golden cases for contracts/controls_v1.md. Run from prototype/snowy_anime_godot (needs no window):
#   godot --headless --fixed-fps 60 --path . -s ../../tests/golden/controls_v1.gd -- --save=test_controls      last line must be: RESULT bad=0
extends SceneTree
var sv: SubViewport
var g
var bad := 0
func ok(c, n):
	if not c: bad += 1
	print("OK   " if c else "BAD  ", n)
func wait(s): await create_timer(s).timeout
func ev_key(k, d := true): var e := InputEventKey.new(); e.keycode = k; e.physical_keycode = k; e.pressed = d; return e
func ev_pad(b, d := true): var e := InputEventJoypadButton.new(); e.button_index = b; e.pressed = d; return e
func ev_ax(a, v): var e := InputEventJoypadMotion.new(); e.axis = a; e.axis_value = v; return e
func ev_m(b, d := true): var e := InputEventMouseButton.new(); e.button_index = b; e.pressed = d; e.position = Vector2(900, 500); return e
func send(e): g.keys._input(e); sv.push_input(e)
func tap(k): send(ev_key(k)); await process_frame; send(ev_key(k, false)); await process_frame
func line(nm): 
	for i in 60:
		if g.menu._lines()[g.menu.at] == nm: return true
		await tap(KEY_DOWN)
	return false
func pic(n):
	if DisplayServer.get_name() != "headless":
		await wait(0.7); await RenderingServer.frame_post_draw
		sv.get_texture().get_image().save_jpg(OS.get_environment("PICS") + "/menu_%s.jpg" % n, 0.9)
func _initialize():
	var had = FileAccess.get_file_as_string("user://settings.json") if FileAccess.file_exists("user://settings.json") else null      # the player's own file comes back at the end
	sv = SubViewport.new(); sv.size = Vector2i(1600,900); sv.size_2d_override = Vector2i(2560,1440); sv.size_2d_override_stretch = true
	sv.own_world_3d = true; sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS; root.add_child(sv)
	g = load("res://living/living_city.tscn").instantiate(); sv.add_child(g)
	while not g.ready_done: await process_frame
	await wait(0.5)
	var K = g.keys; var T = K.TABLE
	# broken settings
	for junk in [null, 5, "x", [], {}, {"keys": 3, "pads": "a"}, {"keys": {"nope": "k:65", "attack": 7, "guard": "k:", "run": "z:1", "jump": "k:4194305", "use": "k:-4", "tap": "m:4"}}, {"dead": NAN, "swap": "yes"}, {"pads": {"up": "j:3", "attack": "j:6", "guard": "a:9"}}, {"keys": {"attack": "k:69"}}, {"pads": {"attack": "j:9"}}]:
		K.unpack(junk); var same := true
		for a in T: same = same and K.keys[a] == T[a][2] and K.pads[a] == T[a][4]
		ok(same and K.dead == 2 and not K.swap, "17 junk %s" % str(junk).left(60))
	K.unpack({"dead": 99}); ok(K.dead == 5, "dead zone 99 -> 5")
	# random trades keep every action on exactly one key
	K.back_to_normal(); var r := RandomNumberGenerator.new(); r.seed = 3; var fine := true
	var pool := ["k:81", "k:69", "k:87", "k:74", "m:3", "m:1", "k:32", "k:4194325", "k:76", "m:8"]
	for i in 3000:
		K.give(T.keys()[r.randi() % T.size()], pool[r.randi() % pool.size()], false)
		fine = fine and not K._double(K.keys) and not K.keys.values().has("")
	ok(fine, "4 3000 trades, no double and none empty")
	var p = K.pack(); var was = K.keys.duplicate(); p = JSON.parse_string(JSON.stringify(p)); K.back_to_normal(); K.unpack(p); ok(K.keys == was, "3 survives saving as text")
	K.back_to_normal()
	# a stolen second key
	K.give("use", "k:74", false); ok(K.hit(ev_key(KEY_J), "use") and not K.hit(ev_key(KEY_J), "attack"), "second key given away stops attacking"); K.back_to_normal()
	# trigger
	var hits := 0
	for v in [0.1, 0.4, 0.49, 0.5, 0.7, 1.0, 0.6, 0.45, 0.4, 0.55, 0.9, 0.3, 0.1, 0.6]:
		var e = ev_ax(5, v); K._input(e); hits += int(K.hit(e, "power")); hits += 0 if not K.hit(e, "attack") else 100
	ok(hits == 2, "15 trigger presses %d" % hits); K._input(ev_ax(5, 0.0)); ok(not K.held("power"), "15 trigger let go")
	ok(K.shape(Vector2(0.15, 0), 2) == Vector2.ZERO and K.shape(Vector2(0.5, 0), 2).length() < 0.7 and is_equal_approx(K.shape(Vector2(1, 0), 2).length(), 1.0), "13 14 stick")
	K.swap = true; ok(K.hit(ev_pad(1), "jump") and K.hit(ev_pad(0), "run"), "A and B swapped"); K.swap = false
	# into the game, then the real pages
	g.play.restart(); g.menu.start_screen(); await wait(1.5); send(ev_key(KEY_A)); await wait(0.2); g.menu.begin(true)
	var t := 0
	while (g.title or g.menu.busy) and t < 2000: await process_frame; t += 1
	ok(not g.title, "game starts"); await wait(1.0)
	send(ev_pad(6)); send(ev_pad(6, false)); await wait(0.6); ok(g.menu.page == "pause" and paused, "controller Menu button pauses (page %s)" % g.menu.page); await pic("pause_pad")
	ok(K.pad and K.label("use") == "X", "10 prompts turn to the controller: " + K.label("use"))
	send(ev_pad(1)); send(ev_pad(1, false)); await wait(0.6); ok(not paused, "B goes back to the game")
	send(ev_key(KEY_ESCAPE)); send(ev_key(KEY_ESCAPE, false)); await wait(0.6)
	ok(await line("settings"), "settings line"); await tap(KEY_ENTER); await wait(0.5)
	ok(await line("controls"), "controls line"); await tap(KEY_ENTER); await wait(0.5); ok(g.menu.page == "controls", "controls page"); await pic("controls")
	ok(await line("keyboard"), "keyboard line"); await tap(KEY_ENTER); await wait(0.5); await pic("keyboard")
	ok(await line("attack"), "attack line"); await tap(KEY_ENTER); await wait(0.1); ok(g.menu.asking == "attack", "asks for a key"); await pic("asking")
	await tap(KEY_UP); ok(g.menu.asking == "attack" and K.keys["attack"] == "m:1", "8 arrows refused"); await pic("refused")
	await tap(KEY_ESCAPE); ok(g.menu.asking == "" and g.menu.page == "keyboard" and K.keys["attack"] == "m:1", "6 Esc changes nothing")
	await tap(KEY_ENTER); await wait(0.1); await tap(KEY_E); ok(K.keys["attack"] == "k:69" and K.keys["use"] == "m:1", "4 traded"); await pic("traded")
	ok(g.menu.page == "keyboard" and g.menu.asking == "", "the new key does nothing else")
	await line("guard"); await tap(KEY_ENTER); await wait(0.1); send(ev_m(3)); send(ev_m(3, false)); await wait(0.1); ok(K.keys["guard"] == "m:3", "mouse button taken: " + K.keys["guard"])
	await tap(KEY_ENTER); await wait(9.0); ok(g.menu.asking == "", "7 gives up after 8 s")
	await wait(1.0); var saved = g.menu.read_keys("user://settings.json"); ok(saved is Dictionary and saved["keys"].get("attack") == "k:69", "3 is in the file")
	await tap(KEY_ESCAPE); await wait(0.5); await line("pad"); await tap(KEY_ENTER); await wait(0.5); await line("attack"); await tap(KEY_ENTER); await wait(0.1)
	await tap(KEY_Q); ok(g.menu.asking == "attack", "keyboard key refused on the controller page"); send(ev_ax(4, 0.9)); await wait(0.1); ok(K.pads["attack"] == "a:4", "trigger taken: " + K.pads["attack"]); send(ev_ax(4, 0.0)); await pic("pad")
	await tap(KEY_ESCAPE); await wait(0.5); await line("normal"); await tap(KEY_ENTER); await wait(0.5); await pic("normal"); ok(g.menu._lines()[g.menu.at] == "keepkeys", "9 stands on keep"); await line("reset"); await tap(KEY_ENTER); await wait(0.5); ok(K.keys["attack"] == "m:1" and K.pads["attack"] == "j:10", "9 back to normal")
	for i in 6:
		if paused: await tap(KEY_ESCAPE); await wait(0.5)
	ok(not paused, "back in the game")
	if had == null: DirAccess.remove_absolute("user://settings.json")
	else: var w = FileAccess.open("user://settings.json", FileAccess.WRITE); w.store_string(had); w.close()
	print("RESULT bad=", bad); quit()
