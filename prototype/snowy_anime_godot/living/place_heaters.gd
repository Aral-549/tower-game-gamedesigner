extends SceneTree
## Chooses the 24 heater places once and writes heaters.json (contract heaters_v1). Not part of the game.
## Running it again would move heaters that players have already lit: only do so on purpose, with -- write
const PER := 4
func _initialize():
	var g = load("res://living/living_city.tscn").instantiate()
	root.add_child(g)
	while not g.ready_done: await process_frame
	await physics_frame
	var c = g.city
	var rng := RandomNumberGenerator.new()
	rng.seed = 2027
	var back := CityWorld.cam_basis().z
	var to_cam := Vector2(back.x, back.z).normalized()
	var home := Vector2(g.door_now["pos"])
	var busy := []                       # [place, how far to stay away]
	for d in CityWorld.doors: busy.append([d["pos"], 3.6])
	for d in c.dock_pos: busy.append([d, 9.0])
	for s in c.seats: busy.append([Vector2(s["pos"].x, s["pos"].z), 2.4])
	for s in c.work_spots: busy.append([Vector2(s["pos"].x, s["pos"].z), 1.6])
	for s in c.talk_spots: busy.append([Vector2(s["a"].x, s["a"].z), 2.4])
	for s in c.stops: busy.append([Vector2(s["entry"].x, s["entry"].z), 4.0])
	busy.append([Vector2(g.duel.PLACE["at"].x, g.duel.PLACE["at"].z), 14.0])
	var out := []
	for area in c.DISTRICTS:
		var good := []
		for t in 12000:
			if good.size() >= 160: break
			var p: Vector3 = c.random_walk_point(area, rng)
			var q := Vector2(p.x, p.z)
			var d: float = c.dist_to_solid(q)
			if d < 0.35 or d > 2.2: continue
			var away := Vector2(c.dist_to_solid(q + Vector2(0.1, 0)) - c.dist_to_solid(q - Vector2(0.1, 0)), c.dist_to_solid(q + Vector2(0, 0.1)) - c.dist_to_solid(q - Vector2(0, 0.1)))
			if away.length() < 0.15: continue
			away = away.normalized()
			if away.dot(to_cam) < 0.35: continue
			q -= away * (d - 0.42)
			var side := away.orthogonal()
			if c.dist_to_solid(q + side * 0.7) < 0.2 or c.dist_to_solid(q - side * 0.7) < 0.2: continue
			if c.dist_to_solid(q + side * 0.6) > 0.8 or c.dist_to_solid(q - side * 0.6) > 0.8: continue      # a real wall behind it, not a pole
			if c.street_gap(q + away * 0.9) < 0.9 or CityWorld.area_at(q.x, q.y) != area: continue
			var ok := true
			for b in busy:
				if q.distance_to(b[0]) < b[1]: ok = false; break
			if not ok: continue
			var stand := Vector3(q.x + away.x * 0.95, 0.15, q.y + away.y * 0.95)
			if not g.player._free_at(stand): continue
			var nv: Vector3 = c.nav_point(stand)
			if Vector2(nv.x - stand.x, nv.z - stand.z).length() > 0.3 or not c.reachable(nv): continue
			for h in [[q, 0.5], [q, 1.2], [q + side * 0.6, 0.8], [q - side * 0.6, 0.8], [q + away * 0.95, 0.5], [q + away * 0.95, 1.6]]:
				var a := Vector3(h[0].x, h[1], h[0].y) + Vector3(away.x, 0, away.y) * 0.1
				if not g.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, a + back * 120.0)).is_empty(): ok = false; break
			if ok: good.append([q, away])
		var pick := []
		if area == "rust_brooklyn":      # the first one is round the corner from home
			good.sort_custom(func(a, b): return absf(a[0].distance_to(home) - 12.0) < absf(b[0].distance_to(home) - 12.0))
			print("FIRST ", good[0][0].distance_to(home), " m from home")
		if not good.is_empty(): pick.append(good[0])
		while pick.size() < PER and pick.size() < good.size():      # then always the one farthest from the others
			var best = null
			var bd := -1.0
			for k in good:
				var m := 1e9
				for o in pick: m = minf(m, k[0].distance_to(o[0]))
				if m > bd: bd = m; best = k
			pick.append(best)
		var near := 1e9
		for i in pick.size():
			for j in i: near = minf(near, pick[i][0].distance_to(pick[j][0]))
			out.append({"id": "%s_%d" % [area, i + 1], "area": area, "x": snappedf(pick[i][0].x, 0.001), "z": snappedf(pick[i][0].y, 0.001), "yaw": snappedf(atan2(pick[i][1].x, pick[i][1].y), 0.0001)})
		print("AREA ", area, " good ", good.size(), " picked ", pick.size(), " closest pair ", snappedf(near, 0.1))
	if "write" in OS.get_cmdline_user_args():
		var f := FileAccess.open("res://living/heaters.json", FileAccess.WRITE)
		f.store_string("[\n" + ",\n".join(out.map(func(o): return JSON.stringify(o))) + "\n]\n")
	quit()
