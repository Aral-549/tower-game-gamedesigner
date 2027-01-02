# Golden case: landing pads are dark plates with lit rings, never one blank glowing disc (BUGLOG 2027-01-02). Needs a (hidden) display:
#   ~/.cache/tower-art/hidden/gd.sh --path . -s ../../tests/golden/landing_pads_v1.gd      last line must be: RESULT bad=0
extends SceneTree
func _initialize():
	var bad := 0
	var sv := SubViewport.new(); sv.size = Vector2i(1344,768); sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS; sv.own_world_3d = true; root.add_child(sv)
	var g = load("res://living/living_city.tscn").instantiate(); sv.add_child(g)
	while not (g.ready_done and g.in_room and not g.room_view.busy): await process_frame
	g.room_view.visible = false; g._leave(""); g.fly._view_air(); await process_frame
	g.set_process(false); g.set_physics_process(false)
	for l in g.find_children("*", "CanvasLayer", true, false): l.visible = false
	for c in g.traffic.cars: c.node.visible = false
	for n in g.mgr.npcs: n.visible = false
	var seen := 0
	for p in g.city.pads:
		if p["kind"] != "ground": continue
		var at: Vector3 = p["pos"]; var eye := at + Vector3(0, 9, 0.01)
		g.cam.global_transform = Transform3D(Basis.looking_at(Vector3.DOWN, Vector3.FORWARD), eye); g.cam.fov = 58.0
		for f in 4: await process_frame
		await RenderingServer.frame_post_draw
		var im: Image = sv.get_texture().get_image(); var lit := 0; var n := 0
		for y in range(4, 764, 8): for x in range(292, 1052, 8):                  # 9 x 9 m round the middle of the pad
			var c := im.get_pixel(x, y); n += 1
			if c.r > 0.85 and c.g > 0.7 and c.b < 0.85: lit += 1
		var share := float(lit) / n; seen += 1
		var fine := share > 0.03 and share < 0.35; if not fine: bad += 1
		print("OK   " if fine else "BAD  ", "pad at ", at.snappedf(0.1), " lit part ", snappedf(share, 0.01))
	if seen < 6: bad += 1; print("BAD  only ", seen, " pads seen")
	print("RESULT bad=%d" % bad); quit()
