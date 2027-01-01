# Golden cases for two faults seen in the first seconds outside (BUGLOG 2027-01-02). Needs a picture, so a (hidden) display:
#   ~/.cache/tower-art/hidden/gd.sh --fixed-fps 30 --path . -s ../../tests/golden/first_sight_v1.gd      last line must be: RESULT bad=0
extends SceneTree
var bad := 0
func ok(c, n):
	if not c: bad += 1
	print("OK   " if c else "BAD  ", n)
func _initialize():
	var sv := SubViewport.new(); sv.size = Vector2i(3840,2160); sv.size_2d_override = Vector2i(2560,1440); sv.size_2d_override_stretch = true
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS; sv.own_world_3d = true; root.add_child(sv)
	var g = load("res://living/living_city.tscn").instantiate(); sv.add_child(g)
	while not (g.ready_done and g.in_room and not g.room_view.busy): await process_frame
	g.room_view.visible = false; g._leave("")
	g.player.position = g.player.clear_spot(Vector3(-34,0.15,128)); g.look = g.player.position
	g.feel.breath_t = 99.0                                   # the very first breath is the one under test
	for i in 50: await process_frame
	# 1 breath is never darker than the snow behind it (snow here is above 0.6 bright)
	var f := Vector3(sin(g.player.yaw), 0, cos(g.player.yaw))
	var at: Vector3 = g.player.position + Vector3(0, 1.52, 0) + f * 0.42
	for round in 2:
		var low := [1.0, 1.0]
		for part in 2:                                       # without, then with the breath, from the same place
			if part == 1: g.feel.breath_t = 0.0
			for k in 10:
				await process_frame
				await RenderingServer.frame_post_draw
				var im := sv.get_texture().get_image()
				var c: Vector2 = g.cam.unproject_position(at) * 3840.0 / sv.get_visible_rect().size.x
				var sum := 0.0
				for y in range(-4, 5): for x in range(-4, 5): sum += im.get_pixel(int(c.x) + x, int(c.y) + y).get_luminance()
				low[part] = minf(low[part], sum / 81.0)
		print("   brightness without ", snappedf(low[0], 0.01), " with ", snappedf(low[1], 0.01))
		ok(low[1] > low[0] - 0.08, "1 breath %d is pale, not black" % (round + 1))
		g.feel.breath_t = 99.0
		for i in 60: await process_frame
	# 2 the pointer to the car never lies on the district's name
	var hits := 0; var seen := 0
	var u = g.ui; var w: float = u._w(u.title, g.heaters.NAMES["rust_brooklyn"], 60)
	for i in 40:                                             # the car at 40 places around the hero, near enough to show at the top
		var a := TAU * i / 40.0
		g.fly.body.position = g.player.position + Vector3(cos(a), 0, sin(a)) * (10.0 + i % 3)
		u.place = "rust_brooklyn"; u.place_t = 1.0
		await process_frame
		await process_frame
		var name_box := Rect2((u.c.size.x - w) * 0.5, 62, w, 74)
		for r in u.used:
			seen += 1
			if r.intersects(name_box): hits += 1
	ok(seen > 0, "2 rows were drawn (%d)" % seen)
	ok(hits == 0, "2 no row on the district's name (%d)" % hits)
	u.place_t = 99.0
	g.fly.body.position = g.player.position + Vector3(0, 0, -11)
	await process_frame
	await process_frame
	ok(not u.used.is_empty(), "2 pointer is back afterwards")
	print("RESULT bad=%d" % bad); quit()
