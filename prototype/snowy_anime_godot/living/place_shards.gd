extends SceneTree
## Chooses the 18 shard places once and writes shards.json (contract roam_v1). Not part of the game.
## Running it again with -- write moves shards that players may have found: only do so on purpose.
func _initialize():
	var g = load("res://living/living_city.tscn").instantiate()
	root.add_child(g)
	while not g.ready_done: await process_frame
	await physics_frame
	var c = g.city
	var rng := RandomNumberGenerator.new()
	rng.seed = 818
	var back := CityWorld.cam_basis().z
	var ss = g.get_world_3d().direct_space_state
	var free := func(p: Vector3, r: float) -> bool:
		var q := PhysicsShapeQueryParameters3D.new()
		var b := SphereShape3D.new()
		b.radius = r
		q.shape = b
		q.collision_mask = 3
		q.transform = Transform3D(Basis(), p)
		return ss.intersect_shape(q, 1).is_empty()
	var out := []
	for area in c.DISTRICTS:
		var found := {"street": [], "low": [], "high": []}
		for t in 9000:
			var w: Vector3 = c.random_walk_point(area, rng)
			var q := Vector2(w.x, w.z)
			if CityWorld.area_at(q.x, q.y) != area: continue
			if found["street"].size() < 60 and t < 5000:
				var d: float = c.dist_to_solid(q)
				var p := Vector3(q.x, 0.15, q.y)
				var ok: bool = d > 0.7 and d < 1.6 and g.player._free_at(p) and c.reachable(c.nav_point(p)) and not c.on_road(p)
				for door in CityWorld.doors: ok = ok and q.distance_to(door["pos"]) > 9.0
				for h in g.heaters.list: ok = ok and q.distance_to(Vector2(h["pos"].x, h["pos"].z)) > 18.0
				for h in [0.5, 1.5]:
					if ok: ok = ss.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, h, 0), p + Vector3(0, h, 0) + back * 120.0)).is_empty()
				if ok: found["street"].append([Vector3(q.x, 1.15, q.y), -c.street_gap(q)])
			if found["low"].size() < 60:
				var a := Vector3(q.x, rng.randf_range(9.0, 20.0), q.y)
				if free.call(a, 4.2) and not free.call(a, 8.0) and _lanes(g, a): found["low"].append([a, -absf(a.y - 12.0)])
			var o := q + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(3.0, 14.0)
			var top := ss.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(o.x, 120, o.y), Vector3(o.x, 3, o.y), 3)) as Dictionary
			if not top.is_empty() and CityWorld.area_at(o.x, o.y) == area:
				var b: Vector3 = top["position"] + Vector3(0, 4.6, 0)
				if b.y < 84.0 and free.call(b, 3.8) and _lanes(g, b): found["high"].append([b, b.y])
		for kind in found:
			var l: Array = found[kind]
			l.sort_custom(func(a, b): return a[1] > b[1])
			var pick = null
			for e in l:
				var ok := true
				for s in out: ok = ok and Vector2(s["x"] - e[0].x, s["z"] - e[0].z).length() > 26.0
				if ok: pick = e[0]; break
			print("SHARD ", area, " ", kind, " of ", l.size(), " -> ", pick)
			if pick != null: out.append({"id": "%s_%s" % [area, kind], "area": area, "x": snappedf(pick.x, 0.01), "y": snappedf(pick.y, 0.01), "z": snappedf(pick.z, 0.01)})
	if "write" in OS.get_cmdline_user_args():
		FileAccess.open("res://living/shards.json", FileAccess.WRITE).store_string("[\n" + ",\n".join(out.map(func(o): return JSON.stringify(o))) + "\n]\n")
	quit()
func _lanes(g, p: Vector3) -> bool:
	for h in g.fly.hoops:
		if h[0].distance_to(p) < 13.0: return false
	return true
