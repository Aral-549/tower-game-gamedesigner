# Golden cases for contracts/feel_v1.md. Run from prototype/snowy_anime_godot (needs no window):
#   godot --headless --fixed-fps 60 --path . -s ../../tests/golden/feel_v1.gd      last line must be: RESULT bad=0
extends SceneTree
# adversarial pass for feel_v1
var sv; var g; var F; var bad := 0
func ok(c, n):
	if not c: bad += 1
	print("OK   " if c else "BAD  ", n)
func wait(s): await create_timer(s, true, false, true).timeout
func frames(n, f: Callable):
	for i in n: await process_frame; f.call()
func _initialize():
	sv = SubViewport.new(); sv.size = Vector2i(800,450); sv.size_2d_override = Vector2i(2560,1440); sv.size_2d_override_stretch = true
	sv.own_world_3d = true; root.add_child(sv)
	g = load("res://living/living_city.tscn").instantiate(); sv.add_child(g)
	while not g.ready_done or not g.in_room or g.room_view.busy: await process_frame
	F = g.feel; await wait(0.8); g.room_view.visible = false; g._leave(""); await wait(0.3)
	g.player.position = g.player.clear_spot(Vector3(15, 0.15, 125)); var P = g.player
	# hop: dips, springs back, jump kept
	var lo := [1.0, 1.0]; var m := [0]
	P.auto = {"move": Vector2.ZERO, "run": false, "jump": true}; await frames(3, func(): pass); P.auto = {"move": Vector2.ZERO, "run": false, "jump": false}
	while P.act_t < P.act_len - 0.10: await process_frame
	P.auto = {"move": Vector2.ZERO, "run": false, "jump": true}; await frames(2, func(): pass); P.auto = {"move": Vector2.ZERO, "run": false, "jump": false}
	await frames(14, func(): m[0] += 1 if P.act != "" else 0); ok(m[0] >= 8, "3 early jump follows at once (%d of 14)" % m[0])
	await wait(0.5); await frames(40, func(): lo[0] = minf(lo[0], P.rig.scale.y)); await wait(0.3); ok(P.rig.scale.is_equal_approx(Vector3.ONE), "2 hero back to size")
	m[0] = 0; await frames(60, func(): m[0] += 1 if P.act != "" else 0); ok(m[0] == 0, "3 no endless jumping")
	P.auto = {"move": Vector2.ZERO, "run": false, "jump": true}; await frames(3, func(): pass); P.auto = null; lo[0] = 1.0; await frames(70, func(): lo[0] = minf(lo[0], P.rig.scale.y)); print("   hero lowest ", snappedf(lo[0], 0.001)); ok(lo[0] < 0.97 and lo[0] > 0.90, "2 dips by up to 8 %")
	# landing
	var foot = g.fly.foot_spot("rust_brooklyn"); g.fly._view_air(); g.fly._put(foot + Vector3(0, 4, 0), g.fly._open_yaw(foot)); g.fly.landed = false; g.fly.auto = {"fwd": 0.0, "turn": 0.0, "up": -1.0, "boost": false}
	lo[1] = 1.0; var hi := [1.0]; var turns := [0, 0.0, 0.0]; var t := 0
	while t < 300:
		await process_frame
		t += 1
		var y = g.fly.vis.basis.y.length()
		lo[1] = minf(lo[1], y)
		hi[0] = maxf(hi[0], y)
		if t % 20 == 0: print("   dbg ", t, " y ", snappedf(g.fly.body.position.y, 0.01), " landed ", g.fly.landed, " car_t ", snappedf(F.car_t, 0.01), " air ", F.was_air, " kind ", g.fly.surf)
		if g.fly.landed and F.car_t > 0.6 and F.car_t < 5.0: break
	print("   car lowest ", snappedf(lo[1], 0.001), " highest ", snappedf(hi[0], 0.001)); ok(g.fly.landed and lo[1] < 0.96 and lo[1] > 0.90, "1 car pressed by up to 9 %"); ok(hi[0] < 1.05, "1 small overshoot"); ok(absf(g.fly.vis.basis.y.length() - 1.0) < 0.001, "1 normal size again")
	# bump: one move, no shaking
	g.fly.hv = Vector3(20, 0, 0); var x := []; g.fly.bumped.emit(); await frames(25, func(): x.append(F.nudge.length())); g.fly.hv = Vector3.ZERO
	var falls := true
	for i in range(1, x.size()): falls = falls and x[i] <= x[i - 1] + 0.0001
	ok(x[0] <= 0.25 and falls and x[-1] < 0.01, "4 one move, settles (%.2f to %.3f)" % [x[0], x[-1]])
	for i in 200: g.fly.bumped.emit()
	ok(F.nudge.length() <= 0.2501, "4 many bumps stay small"); await wait(0.2); ok(F.bumps.size() < 3, "bump list stays small")
	# leave in the middle
	F.car_t = 0.0; g.fly.auto = null; g.fly._view_street(g.player.spawn); await frames(3, func(): pass); ok(absf(g.fly.vis.basis.y.length() - 1.0) < 0.001, "leaving the car in the middle: normal size")
	F.hero_t = 0.0; g.to_title(); ok(P.rig.scale.is_equal_approx(Vector3.ONE), "title in the middle: normal size"); sv.disable_3d = false
	# talking
	g.ui.clear(); F.talk_t = 0.0; F._talk("idle"); F._talk("bumps"); ok(g.ui.queue.size() + (1 if g.ui.now != null else 0) == 1, "7 never twice"); g.ui.clear(); F.talk_t = 0.0; g.ui.say("Child", "x"); F._talk("idle"); ok(g.ui.queue.size() == 1, "7 never over others"); g.ui.clear()
	g.story.on = true; g.play.data["story"] = 2; F.talk_t = 0.0; F._talk("idle"); ok(g.ui.queue.is_empty(), "7 silent in the opening")
	print("RESULT bad=", bad); quit()
