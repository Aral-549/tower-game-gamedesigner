extends SceneTree
## Chooses where the mission people stand and writes missions.json (contract missions_v1). Not part of the game.
func _initialize():
	var g = load("res://living/living_city.tscn").instantiate()
	root.add_child(g)
	while not g.ready_done: await process_frame
	await physics_frame
	var c = g.city
	var back := CityWorld.cam_basis().z
	var ss = g.get_world_3d().direct_space_state
	var near_heater := Vector2.ZERO
	for h in g.heaters.list:
		if h["id"] == "rust_brooklyn_4": near_heater = Vector2(h["stand"].x, h["stand"].z)
	var flat := func(v: Vector3) -> Vector2: return Vector2(v.x, v.z)
	var want := {"delivery": [near_heater, 2.5, 9.0], "delivery_to": [flat.call(g.fly.foot_spot("dead_queens_frozen_bay")), 6.0, 20.0],
		"rings": [flat.call(g.fly.foot_spot("steam_seam")), 4.5, 12.0], "stolen": [flat.call(g.duel.PLACE["at"]), 12.5, 24.0]}
	var out := {}
	for id in want:
		var best = null
		var score := 1e9
		for r in range(int(want[id][1] * 2), int(want[id][2] * 2)):
			for k in 32:
				var q: Vector2 = want[id][0] + Vector2.from_angle(TAU * k / 32.0) * r * 0.5
				var p := Vector3(q.x, 0.15, q.y)
				if not CityWorld.walkable(q.x, q.y) or c.on_road(p) or not g.player._free_at(p): continue
				var d: float = c.dist_to_solid(q)
				if d < 0.7: continue
				var nv: Vector3 = c.nav_point(p)
				if Vector2(nv.x - p.x, nv.z - p.z).length() > 0.3 or not c.reachable(nv): continue
				var ok := true
				for door in CityWorld.doors: ok = ok and q.distance_to(door["pos"]) > 3.0
				for h in g.heaters.list: ok = ok and q.distance_to(flat.call(h["pos"])) > 2.4
				for h in [0.3, 1.0, 1.7]:
					for o in [Vector2.ZERO, Vector2(1.6, 0), Vector2(-1.6, 0), Vector2(0, 1.6), Vector2(0, -1.2), Vector2(1.2, 1.2), Vector2(-1.2, 1.2)]:
						var a := p + Vector3(o.x, h, o.y)
						if not ss.intersect_ray(PhysicsRayQueryParameters3D.create(a, a + back * 120.0)).is_empty(): ok = false
				var s := r * 0.5 + 1.5 * absf(d - 1.1)      # near the place asked for, with a wall behind
				if ok and s < score:
					score = s
					best = q
		if best == null:
			print("NO PLACE ", id)
			continue
		out[id] = {"x": snappedf(best.x, 0.01), "z": snappedf(best.y, 0.01)}
		print("PLACE ", id, " ", best, " area ", CityWorld.area_at(best.x, best.y), " wall ", snappedf(c.dist_to_solid(best), 0.1))
	if "write" in OS.get_cmdline_user_args():
		FileAccess.open("res://living/missions.json", FileAccess.WRITE).store_string(JSON.stringify(out, "\t") + "\n")
	for l in CityWorld.LANES.size():
		print("LANE ", l, " ", CityWorld.LANES[l], " rings ", g.fly.hoops.filter(func(h): return h[2] == l).size(), " m ", int(CityWorld.m(CityWorld.DOCKS_PX[CityWorld.LANES[l][0]]).distance_to(CityWorld.m(CityWorld.DOCKS_PX[CityWorld.LANES[l][1]]))))
	print("CLIPS ", g.duel.Puppet.clips.keys())
	quit()
