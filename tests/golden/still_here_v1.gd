# Golden cases for contracts/still_here_v1.md. Run from prototype/snowy_anime_godot (needs no window):
#   godot --headless --fixed-fps 60 --path . -s ../../tests/golden/still_here_v1.gd -- --still --story --save=test_still      last line must be: RESULT bad=0
extends SceneTree
# adversarial: try to break the first scene
const Play := preload("res://living/play.gd")
var sv: SubViewport
var g
var s
var bad := 0
func ok(c, n):
	if not c: bad += 1
	print("OK   " if c else "BAD  ", n)
func key(k, down := true, echo := false):
	var e := InputEventKey.new(); e.keycode = k; e.physical_keycode = k; e.pressed = down; e.echo = echo; sv.push_input(e)
func tap(k): key(k); key(k, false)
func wait(t): await create_timer(t).timeout
func until(f: Callable, secs := 60.0):
	var t := 0.0
	while not f.call() and t < secs: await process_frame; t += root.get_process_delta_time()
	return t < secs
func cont():
	g.menu._to_start(); await until(func(): return g.title and g.menu.open and not g.menu.busy); await wait(0.3)
	g.menu.begin(false); await until(func(): return not g.menu.busy)
func at(n):                                   # straight to a beat, as Continue does
	g.play.data["still"] = n; g.play.save(); await cont()
func put(path, text): var f := FileAccess.open(path, FileAccess.WRITE); f.store_string(text); f.close()
func _initialize():
	sv = SubViewport.new(); sv.size = Vector2i(1600,900); sv.size_2d_override = Vector2i(2560,1440); sv.size_2d_override_stretch = true
	sv.own_world_3d = true; sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS; root.add_child(sv)
	g = load("res://living/living_city.tscn").instantiate(); sv.add_child(g)
	while not g.ready_done: await process_frame
	s = g.still
	await wait(0.3); g.play.restart(); g.menu.start_screen(); await wait(0.5); g.menu.begin(true); g.menu.begin(true)
	await until(func(): return s.on and not g.menu.busy)
	ok(s.b == 1 and g.title and not g.in_room, "1 new game starts in the snow")
	await wait(9.0); ok(s.b == 1 and not s.moved and s.pos.y == 0.0, "2 waiting: nothing moves on")
	for k in 9: tap(KEY_E)
	ok(s.b == 1, "5 E far away does nothing")
	tap(KEY_T); await wait(1.4); ok(s.b == 1 and s.tap_n == 2 and not s.tap_near, "4 T far away taps the air")
	# walk away, every direction
	for d in ["ui_left", "ui_right", "ui_down"]:
		Input.action_press(d); await wait(14.0)
		var p = s._at(s.pos.x, 0.5, s.pos.y); var h = s._at(s.HER.x, 0.5, s.HER.y)
		ok(p.x > 40 and p.x < s.c.size.x - 40 and p.y > 0 and p.y < s.c.size.y, "3 %s: he stays in the picture %s" % [d, s.pos])
		ok(h.x > 20 and h.x < s.c.size.x - 20, "3 %s: she stays in the picture" % d); Input.action_release(d)
	# pause and the clock
	tap(KEY_ESCAPE); await wait(0.4); var t0 = s.bt; ok(paused and g.menu.open, "10 Esc pauses"); await wait(0.6); ok(s.bt == t0, "10 the beat waits")
	tap(KEY_T); tap(KEY_ESCAPE); await until(func(): return not paused); ok(s.tap_t > 1.1, "10 keys in the pause do not reach the scene"); await wait(0.3); ok(s.bt > t0 and s.b == 1, "10 goes on")
	# a full run without waiting, timed
	g.play.restart(); await cont(); var run := Time.get_ticks_msec(); var secs := 0.0; var seen := [s.b]; var back := 0
	Input.action_press("ui_up")
	while s.on and secs < 220.0:
		if seen[-1] != s.b:
			if s.b < seen[-1] and s.b != 0: back += 1
			if s.b != 0: seen.append(s.b)
		if s.b == 3 and s.tap_t > 1.1 and s.pos.distance_to(s.HER) < s.REACH: tap(KEY_T)
		if s.b == 4 and s.bt > 2.0 and not s.want_e: tap(KEY_E)
		if s.b == 7 and s.did < 0.0 and s.mt > 2.4: tap(KEY_E if s.moment == 0 else KEY_T)
		if s.b == 8 and s.bt > s._asked() and s.did < 0.0 and s.tap_t > 1.1: tap(KEY_T)
		await process_frame; secs += root.get_process_delta_time()
	Input.action_release("ui_up"); print("   beats ", seen, " secs ", secs)
	ok(seen.filter(func(x): return x < 10) == [1,2,3,4,5,6,7,8,9] and back == 0, "1 beats 1 to 9 in order, each once")
	ok(secs >= 90.0 and secs <= 150.0, "16 length %.1f s" % secs)
	await until(func(): return not g.menu.busy); ok(not g.title and g.in_room and g.story.step() == 0 and g.play.data["still"] == 10 and not sv.disable_3d, "1 then the workshop")
	ok(g.sound.hush == 0.0, "sound is back")
	await cont(); ok(not s.on and g.in_room, "12 Continue after it: not again")
	# hammering
	await at(3); ok(s.b == 3, "11 Continue at beat 3")
	for k in 9: tap(KEY_E)
	await wait(0.5); ok(s.b == 3, "5 E before the taps")
	for k in 9: tap(KEY_T)
	await wait(0.3)
	for k in 9: tap(KEY_T)
	await until(func(): return s.b == 4, 3.0); ok(s.b == 4 and s.tap_n == 2, "6 many T: two taps"); ok(not s.want_e, "5 the early E is forgotten")
	ok(await until(func(): return s.b == 5, 9.0), "7 the grab comes by itself"); ok(g.sound.hush == 1.0, "silence at the grab")
	tap(KEY_ESCAPE); await wait(0.5); ok(paused, "10 Esc in the grab"); await cont(); ok(s.b == 5, "11 quit in the grab, Continue: same beat")
	await at(3); tap(KEY_E); tap(KEY_T); await until(func(): return s.b == 4); await wait(1.0); ok(s.b == 4 and s.reach < 0.0, "the silence is kept"); ok(await until(func(): return s.b == 5, 3.2), "E and T together: E is not lost")
	await at(3); key(KEY_T); for k in 200: key(KEY_T, true, true); await process_frame
	ok(s.b == 4 and s.tap_n == 2, "T held: one pair"); key(KEY_T, false)
	await at(6); await wait(0.8); tap(KEY_SPACE); ok(await until(func(): return s.b == 7, 0.6), "any key shortens the title")
	# nobody presses anything
	await at(7); ok(await until(func(): return s.b == 8, 75.0), "the good years pass by themselves")
	ok(await until(func(): return s.b == 9, 30.0), "8 no T: she goes")
	await at(8); await until(func(): return s.bt > s._asked()); var b0 = s.back_t
	var hit := 0
	while s.b == 8: tap(KEY_T); hit += 1; await wait(0.1)
	ok(s.b == 9 and b0 > 90.0 and s.back_t > 90.0, "9 hammered %d times: no answer, and it ends" % hit)
	# skip
	for n in [1, 5, 7, 9]:
		await at(n); tap(KEY_ESCAPE); await wait(0.3); ok(g.menu._lines()[1] == "skip", "13 skip is offered in beat %d" % n)
		tap(KEY_DOWN); tap(KEY_ENTER); await wait(0.1); ok(s.b == n and g.menu.page == "skip", "13 asks first")
		tap(KEY_ENTER); await wait(0.1); ok(s.b == n and g.menu.page == "pause", "13 Stay here")
		tap(KEY_ENTER); tap(KEY_DOWN); tap(KEY_ENTER); tap(KEY_ENTER); await until(func(): return not s.on and not g.menu.busy, 6.0)
		ok(not s.on and g.in_room and not paused and not g.title and g.play.data["still"] == 10, "13 skipped from beat %d" % n)
	tap(KEY_ESCAPE); await wait(0.4); ok(not g.menu._lines().has("skip"), "no skip in the normal pause"); tap(KEY_ESCAPE); await until(func(): return not paused)
	# the start screen from the scene, and a new game from there
	await at(5); tap(KEY_ESCAPE); await wait(0.3); g.menu._to_start(); await until(func(): return not g.menu.busy); ok(not s.on and not s.visible and g.menu.saved and g.sound.hush == 0.0, "start screen out of the scene")
	g.menu.begin(true); await until(func(): return not g.menu.busy); ok(s.on and s.b == 1 and s.pos.y < 1.0, "new game: from the first step")
	# calm camera
	g.menu.set_["calm"] = true; await at(2); var c0 = s.cam.y; Input.action_press("ui_up"); await wait(3.0); ok(s.cam.y == c0, "calm: does not close in"); await until(func(): return s.b == 3); Input.action_release("ui_up"); ok(s.close, "calm: one cut"); await wait(1.0); ok(s.veil == 0.0, "calm: the picture is back"); g.menu.set_["calm"] = false
	# window shapes
	for z in [Vector2i(1920,1440), Vector2i(3360,1440), Vector2i(1000,1440)]:
		sv.size_2d_override = z; await at(3); await wait(0.5); var p = s._at(s.pos.x, 0.5, s.pos.y); var h = s._at(s.HER.x, 0.5, s.HER.y)
		ok(p.x > 60 and p.x < s.c.size.x - 60 and h.x > 60 and p.y < s.c.size.y - 40, "%s both in the picture" % z)
	sv.size_2d_override = Vector2i(2560,1440)
	# words
	for t in ["", "{", "[]", "{\"goodbye\": 5}"]:
		put("user://test_words.json", t); s.read_words("user://test_words.json"); ok(s.words["goodbye"] == "" and s.words.size() == 3, "broken words: " + t)
	s.read_words("res://nope.json"); await at(8); ok(await until(func(): return s.b == 9, 20.0), "no words: the goodbye in silence")
	ok(await until(func(): return not s.on, 12.0), "no words: on to the workshop"); s.read_words(s.WORDS); ok(s.words["goodbye"] != "", "words are back")
	# saves
	var f := "user://test_still_old.json"
	for q in [['{"v":1,"heat":5,"earned":5}', 10], ['{"v":1,"story":3}', 10], ['{"v":1,"still":4}', 4], ['{"v":1,"still":99}', 10], ['{"v":1,"still":-3}', 0], ['{"v":1,"still":"x"}', 0], ['{"v":1,"still":10,"story":0}', 10]]:
		put(f, q[0]); ok(Play.read(f)["still"] == q[1], "12 save %s -> %d" % q)
	await until(func(): return not g.menu.busy)
	s.able = false; g.play.restart(); g.menu.start_screen(); await wait(0.3); g.menu.begin(true); await until(func(): return not g.menu.busy); ok(not s.on and g.in_room, "14 checks and tests: no snow")
	print("RESULT bad=", bad); quit()
