extends SceneTree
## Photographs what lies outside every door, from a window's height, in the flying look of the game, without people and cars.
## Run from prototype/snowy_anime_godot: godot -s ../../samples/rooms_ink_v1/door_views.gd -- <folder> [only=3,17] [seas: no pictures, only seas.json]
func _initialize():
	var out: String = OS.get_cmdline_user_args()[0]
	var only := []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="): only = Array(a.trim_prefix("only=").split(","))
	DirAccess.make_dir_recursive_absolute(out)
	var sv := SubViewport.new()
	sv.size = Vector2i(1344, 768)
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.own_world_3d = true
	root.add_child(sv)
	var g = load("res://living/living_city.tscn").instantiate()
	sv.add_child(g)
	while not g.ready_done or not g.in_room: await process_frame
	await create_timer(0.8).timeout
	g.room_view.visible = false
	g._leave("")
	g.fly._view_air()
	await process_frame
	g.set_process(false)
	g.set_physics_process(false)
	for l in g.find_children("*", "CanvasLayer", true, false): l.visible = false
	for n in g.mgr.npcs: n.visible = false
	for c in g.traffic.cars: c.node.visible = false
	for k in g.fly.stands:
		if g.fly.stands[k]["node"] != null: g.fly.stands[k]["node"].visible = false
	for n in [g.fly.vis, g.fly.flakes, g.player, g.moth, g.duel.foe, g.missions, g.roam, g.play]: n.visible = false
	for r in g.fly.rings: r["node"].visible = false
	for o in g.fly.others: o["node"].visible = false
	g.cam.fov = 58.0
	var ss = g.get_world_3d().direct_space_state
	var ray := func(a: Vector3, b: Vector3) -> float:
		var h: Dictionary = ss.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 3))
		return a.distance_to(b) if h.is_empty() else a.distance_to(h["position"])
	var seas := {}                       # door -> share of the view that is water, so the painter knows what it looks at
	for i in CityWorld.doors.size():
		if not only.is_empty() and not only.has(str(i)): continue
		if FileAccess.file_exists("%s/%03d.png" % [out, i]) and not "seas" in OS.get_cmdline_user_args(): continue      # goes on where it stopped
		var d: Dictionary = CityWorld.doors[i]
		var p: Vector3 = g.player.clear_spot(Vector3(d["pos"].x, 0.15, d["pos"].y))
		var away := Vector2(g.city.dist_to_solid(Vector2(p.x + 0.4, p.z)) - g.city.dist_to_solid(Vector2(p.x - 0.4, p.z)), g.city.dist_to_solid(Vector2(p.x, p.z + 0.4)) - g.city.dist_to_solid(Vector2(p.x, p.z - 0.4)))
		if away.length() < 0.05: away = Vector2(CityWorld.cam_basis().z.x, CityWorld.cam_basis().z.z)
		away = away.normalized()
		var eye := p + Vector3(away.x, 0, away.y) * 0.6 + Vector3(0, 5.5, 0)
		eye.y = p.y + minf(5.5, ray.call(p + Vector3(away.x, 1, away.y) * Vector3(0.6, 1, 0.6), eye) + 0.4)
		var best := 0.0
		var score := -1.0
		for k in 13:                     # the most interesting way out: open near, houses further on
			var a := atan2(away.x, away.y) + deg_to_rad(-60 + 10 * k)
			var sum := 0.0
			for s in [-22, -11, 0, 11, 22]:
				var v := Vector3(sin(a + deg_to_rad(s)), -0.05, cos(a + deg_to_rad(s)))
				var far: float = ray.call(eye, eye + v * 120.0)
				sum += minf(far, 30.0) + (10.0 if far > 14.0 and far < 110.0 else 0.0)
			if sum > score:
				score = sum
				best = a
		g.cam.global_transform = Transform3D(Basis.from_euler(Vector3(-0.16, best + PI, 0)), eye)
		var wet := 0
		for sx in 24:
			for sy in 14:
				var v: Vector3 = g.cam.global_basis * Vector3((sx / 23.0 * 2.0 - 1.0) * 0.97, 1.0 - sy / 13.0 * 2.0, -1.804 ).normalized()      # 58 degrees high, 7:4
				if v.y > -0.005: continue
				var hit: float = (eye.y + 1.75) / -v.y
				var q: Vector3 = eye + v * hit
				var clear := minf(eye.y / -v.y * 0.96 - 1.0, 395.0)      # the water has a solid plate at street height
				if ray.call(eye, eye + v * minf(hit, 400.0)) > clear and g.fly.surface(q)["kind"] == "water": wet += 1
		seas[i] = snappedf(wet / 336.0, 0.001)
		if "seas" in OS.get_cmdline_user_args(): continue
		for f in 3: await process_frame
		await RenderingServer.frame_post_draw
		sv.get_texture().get_image().save_png("%s/%03d.png" % [out, i])
		print("VIEW ", i, " ", d["room"].get_file(), " ", d["area"], " open ", snappedf(score, 1))
	if only.is_empty(): FileAccess.open(out + "/seas.json", FileAccess.WRITE).store_string(JSON.stringify(seas))
	quit()
