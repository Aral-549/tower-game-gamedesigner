extends Node
## Scripted flying: --flyshots=<folder> takes pictures, --flytour=60 flies the lane both ways and prints FPS.
var g
var f
func wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame
func snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(g.args["flyshots"] + "/" + name + ".jpg", 0.92)
func keys(fwd := 0.0, turn := 0.0, up := 0.0, boost := false) -> void:
	f.auto = {"fwd": fwd, "turn": turn, "up": up, "boost": boost}
func run(game) -> void:
	g = game
	f = g.fly
	g.player.auto = {"move": Vector2.ZERO, "run": false, "jump": false}
	keys()
	if g.args.has("flytour"):
		await tour(float(g.args["flytour"]))
	elif g.args.has("views"):
		await views()
	else:
		await shots()
	get_tree().quit()
func shots() -> void:
	g.player.position = f._exit_spot(f.body.position, f.yaw)
	g.look = g.player.position
	await wait(60)
	await snap("f1_street")
	f.enter(f.near_car())
	await wait(50)
	await snap("f2_swing")
	await wait(90)
	await snap("f3_seat")
	keys(0, 0, 1)
	await wait(50)
	await snap("f4_lift")
	await wait(50)
	keys(1, 0, 0)
	await wait(70)
	await snap("f5_low")
	keys()
	f.reset_to_dock()
	await wait(40)
	await snap("f6_dock")
	keys(1)
	await wait(95)
	await snap("f7_ring")
	await wait(110)
	await snap("f8_lane")
	keys(1, 1)
	await wait(60)
	await snap("f9_turn")
	keys()
## places to judge the ground and the sea from: name, x, height, z, looking toward x, z
const VIEWS := [["g1_street", -40.0, 5.0, 112.0, 0.0, 60.0], ["g2_down", -30.0, 16.0, 95.0, 30.0, 40.0], ["g3_plaza", 40.0, 9.0, 40.0, 90.0, 0.0],
	["i1_ice", 46.0, 7.0, 190.0, 60.0, 120.0], ["i2_ice", 30.0, 9.0, 178.0, 110.0, 176.0], ["s1_coast", 10.0, 11.0, 205.0, 60.0, 500.0], ["s2_west", -215.0, 34.0, 60.0, -500.0, 100.0], ["s3_home", 40.0, 16.0, 215.0, 0.0, 60.0], ["s4_east", 215.0, 22.0, 60.0, 500.0, -100.0]]
func views() -> void:
	f._view_air()
	f.swing = 1.0
	for w in VIEWS:
		f._put(Vector3(w[1], w[2], w[3]), atan2(w[4] - w[1], w[5] - w[3]))
		f.landed = false
		f.cam_yaw = f.yaw
		await wait(70)
		print(JSON.stringify({"stage": "view", "name": w[0], "at": [f.body.position.x, f.body.position.y, f.body.position.z]}))
		await snap(w[0])
	f._view_street(Vector3(20.0, 0.15, 158.0))          # the shore while walking
	for k in 2:
		g.player.position = g.city.nav_point(Vector3([20.0, 60.0][k], 0, [170.0, 150.0][k])) + Vector3(0, 0.1, 0)
		g.look = g.player.position
		await wait(60)
		await snap("w%d_shore" % k)
func tour(secs: float) -> void:
	f._view_air()
	f.reset_to_dock()
	f.swing = 1.0
	await wait(30)
	var dts := []
	var t0 := Time.get_ticks_msec()
	var last := Time.get_ticks_usec()
	var side := 1.0
	while Time.get_ticks_msec() - t0 < secs * 1000.0:
		var s: float = f._lane_s(f.body.position)
		if s > f.lane_len + 6.0:
			side = -1.0
		elif s < -6.0:
			side = 1.0
		var to: Vector2 = f.lane_a + f.lane_d * (f.lane_len + 30.0 if side > 0.0 else -30.0)
		var best := 1e9
		for r in f.rings:              # steer for the next ring in this direction
			var a: float = (r["s"] - s) * side
			if a > 3.0 and a < best:
				best = a
				to = Vector2(r["pos"].x, r["pos"].z)
		var yw := atan2(to.x - f.body.position.x, to.y - f.body.position.z)
		var off := wrapf(yw - f.yaw, -PI, PI)
		keys(1.0 if absf(off) < 0.9 else 0.0, clampf(-off * 2.0, -1.0, 1.0) if absf(off) > 0.05 else 0.0, 0.0, absf(off) < 0.2)
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		dts.append((now - last) / 1000.0)
		last = now
	dts.sort()
	print(JSON.stringify({"stage": "flytour", "avg_fps": snappedf(dts.size() / secs, 0.1), "p99_ms": dts[int(dts.size() * 0.99)], "worst_ms": dts[-1], "under_40fps": dts.filter(func(x): return x > 25.0).size(), "rings": f.passed, "hits": f.hits}))
