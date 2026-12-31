extends Node
## Scripted pictures and a scripted walk, so the scene can be looked at and timed without a player.
var g
func wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame
func snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(g.args["shots"] + "/" + name + ".jpg", 0.92)
func run(game) -> void:
	g = game
	g.player.auto = {"move": Vector2.ZERO, "run": false, "jump": false}
	if g.args.has("tour"):
		await tour(float(g.args["tour"]))
	elif g.args.has("lights"):
		await lights()
	else:
		await shots()
	get_tree().quit()
func shots() -> void:
	await wait(60)
	await snap("01_start")
	var crowd = null
	var best := -1
	for n in g.mgr.npcs:
		if not n.visible or n.district != "rust_brooklyn":
			continue
		var c := 0
		for m in g.mgr.npcs:
			if m.visible and m.position.distance_to(n.position) < 9.0:
				c += 1
		if c > best:
			best = c
			crowd = n
	g.player.position = g.city.nav_point(crowd.position + Vector3(1.5, 0, 1.5)) + Vector3(0, 0.1, 0)
	g.look = g.player.position
	await wait(70)
	await snap("02_people")
	var car = null
	for c in g.traffic.cars:
		if c.state == "drive" and c.v > 4.0 and CityWorld.area_at(c.pos.x, c.pos.z) == "rust_brooklyn":
			car = c
	if car != null:
		g.player.position = g.city.nav_point(car.pos + car.heading * 13.0 + Vector3(4, 0, 4)) + Vector3(0, 0.1, 0)
		g.look = g.player.position
		await wait(35)
		await snap("03_car")
	for c in g.traffic.cars:
		if c.state == "parked" and c.timer > 6.0 and CityWorld.area_at(c.pos.x, c.pos.z) == "rust_brooklyn":
			g.player.position = g.city.nav_point(c.pos + Vector3(3, 0, 3)) + Vector3(0, 0.1, 0)
			g.look = g.player.position
			await wait(45)
			await snap("03b_landed")
			break
	if not g.city.barriers.is_empty():
		var b: Dictionary = g.city.barriers[0]
		var o: Vector2 = (b["d"] as Vector2).orthogonal()
		for s in [1.0, -1.0]:
			var p: Vector2 = b["c"] + o * s * 1.0
			if g.player._free_at(Vector3(p.x, 0.1, p.y)):
				o = -o * s
				g.player.position = Vector3(p.x, 0.1, p.y)
				break
		g.player.yaw = atan2(o.x, o.y)
		g.look = g.player.position
		await wait(40)
		g.player.auto["jump"] = true
		await wait(17)
		print("vault act=", g.player.act)
		await snap("04_vault")
		g.player.auto["jump"] = false
	await wait(30)
	g.player.position = g.player.spawn
	g._enter(g.door_now)
	await wait(50)
	await snap("05_room")
	g.room_view.visible = false
	g._leave("")
## the same moment in the old and the new light, at four places
func lights() -> void:
	await wait(60)
	var spots := [g.player.position]
	var ppl: Array = g.mgr.npcs.filter(func(n): return n.visible and n.district == "rust_brooklyn")
	for k in 3:
		if not ppl.is_empty():
			spots.append(ppl[(k * ppl.size()) / 3].position + Vector3(1.5, 0, 1.5))
	for k in spots.size():
		g.player.position = g.city.nav_point(spots[k]) + Vector3(0, 0.1, 0)
		g.look = g.player.position
		await wait(80)
		for on in [0.0, 1.0]:
			g.light = on
			await wait(2)
			await snap("light_%d_%s" % [k, "new" if on > 0.5 else "old"])
	for j in 3:
		await wait(55)
		await snap("moth_%d" % j)
func tour(secs: float) -> void:
	var t0 := Time.get_ticks_msec()
	var n := 0
	var low := 0
	var dts := []
	var goal := Vector3.ZERO
	var path := PackedVector3Array()
	var pi := 0
	var last := Time.get_ticks_usec()
	while Time.get_ticks_msec() - t0 < secs * 1000.0:
		if pi >= path.size():
			goal = g.city.random_walk_point("rust_brooklyn", g.mgr.rng)
			path = NavigationServer3D.map_get_path(g.city.nav_map, g.player.position, goal, true)
			pi = 1
			if path.size() < 2:
				continue
		var d: Vector3 = path[pi] - g.player.position
		d.y = 0
		if d.length() < 0.6:
			pi += 1
		var b := CityWorld.cam_basis()
		var r := Vector3(b.x.x, 0, b.x.z).normalized()
		var f := Vector3(-b.z.x, 0, -b.z.z).normalized()
		g.player.auto["move"] = Vector2(d.normalized().dot(r), -d.normalized().dot(f))
		g.player.auto["run"] = fmod((Time.get_ticks_msec() - t0) / 1000.0, 12.0) > 6.0
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		dts.append((now - last) / 1000.0)
		last = now
		n += 1
	dts.sort()
	print(JSON.stringify({"stage": "tour", "frames": n, "avg_fps": snappedf(n / secs, 0.1), "p99_ms": dts[int(dts.size() * 0.99)], "worst_ms": dts[-1], "over_25ms": dts.filter(func(x): return x > 25.0).size()}))
