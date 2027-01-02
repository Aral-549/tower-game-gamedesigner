extends SceneTree
## Screenshots of varied walking: top-down views with each person's last 40 s path drawn in its own colour.
##   godot --path . -s real_city/tests/shoot_npc_motion.gd
var main
var trails := {}
func _init() -> void:
	await process_frame
	main = load("res://real_city/real_city.tscn").instantiate()
	root.add_child(main)
	while not main.ready_done:
		await process_frame
	main.set_physics_process(false)
	main.mgr.hour = 9.0
	var dt := 1.0 / 60.0
	for i in 60 * 120:
		main.city.clock += dt
		main.mgr.tick(dt)
		main.traffic.tick(dt)
		if i % 30 == 0 and i > 60 * 80:
			for n in main.mgr.npcs:
				if n.state != 0 and n.visible:
					if not trails.has(n.id):
						trails[n.id] = []
					trails[n.id].append(n.position)
		if i % 600 == 0:
			await process_frame
	# busiest 70 m cell
	var cells := {}
	for n in main.mgr.npcs:
		if n.visible:
			var k := Vector2i(int(n.position.x / 70.0), int(n.position.z / 70.0))
			cells[k] = cells.get(k, 0) + 1
	var best := Vector2i.ZERO
	var bc := -1
	for k in cells:
		if cells[k] > bc:
			bc = cells[k]
			best = k
	var c := Vector3((best.x + 0.5) * 70.0, 0, (best.y + 0.5) * 70.0)
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	for id in trails:
		var col := Color.from_hsv(fmod(id * 0.618, 1.0), 0.9, 1.0)
		var a: Array = trails[id]
		for j in range(a.size() - 1):
			im.surface_set_color(col)
			im.surface_add_vertex(a[j] + Vector3(0, 3.0, 0))
			im.surface_set_color(col)
			im.surface_add_vertex(a[j + 1] + Vector3(0, 3.0, 0))
	im.surface_end()
	var mi := MeshInstance3D.new()
	mi.mesh = im
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = m
	main.add_child(mi)
	var cam: Camera3D = main.cam
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 90.0
	cam.global_position = c + Vector3(0, 120, 0)
	cam.look_at(c, Vector3(0, 0, -1))
	for i in 5:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png("res://real_city/shots/30_npc_paths_topdown_trails.png")
	mi.visible = false
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 55
	cam.global_position = c + Vector3(28, 22, 28)
	cam.look_at(c, Vector3.UP)
	for i in 5:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png("res://real_city/shots/31_npc_street_mixed_directions.png")
	cam.global_position = c + Vector3(-12, 7, 12)
	cam.look_at(c, Vector3.UP)
	for i in 5:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png("res://real_city/shots/32_npc_street_closeup_groups_and_pauses.png")
	print("shots done at ", c, " trails ", trails.size())
	quit(0)
