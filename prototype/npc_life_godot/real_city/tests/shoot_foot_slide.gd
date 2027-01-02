extends SceneTree
## Close-up of one cruising walker, 3 frames 0.3 s apart.  godot --path . -s real_city/tests/shoot_foot_slide.gd
func _init() -> void:
	await process_frame
	var main = load("res://real_city/real_city.tscn").instantiate()
	root.add_child(main)
	while not main.ready_done:
		await process_frame
	main.set_physics_process(false)
	main.mgr.hour = 9.0
	main.mgr.lock_focus = true
	var dt := 1.0 / 60.0
	var who = null
	for i in 60 * 40:
		main.city.clock += dt
		main.mgr.tick(dt)
		if i % 600 == 0:
			await process_frame
		if i > 60 * 20 and who == null:
			for n in main.mgr.npcs:
				if n.state == 2 and n.speed > 1.1 and n.visible and n.rig.visible:
					who = n
					break
	print("walker ", who.id if who else -1)
	for k in 3:
		for i in 18:
			main.city.clock += dt
			main.mgr.tick(dt)
		var cam: Camera3D = main.cam
		cam.fov = 40
		var side := Vector3(cos(who.yaw), 0, -sin(who.yaw))
		# pick the side (and distance) with a clear line of sight to the walker
		var ss: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
		var tgt: Vector3 = who.global_position + Vector3(0, 0.9, 0)
		var best := tgt + side * 3.2
		for cand in [side * 3.2, -side * 3.2, side * 2.2, -side * 2.2, (side - Vector3(sin(who.yaw), 0, cos(who.yaw))) * 2.5]:
			var q := PhysicsRayQueryParameters3D.create(tgt + cand, tgt)
			if ss.intersect_ray(q).is_empty():
				best = tgt + cand
				break
		cam.global_position = best - Vector3(0, 0.3, 0)
		cam.look_at(who.global_position + Vector3(0, 0.6, 0), Vector3.UP)
		for i in 4:
			await process_frame
		root.get_viewport().get_texture().get_image().save_png("res://real_city/shots/41_foot_slide_clear_view_%d.png" % k)
	quit(0)
