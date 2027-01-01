# Golden cases for contracts/rooms_ink_v1.md (cases 2, 3, 6 and broken files). Run from prototype/snowy_anime_godot:
#   godot --headless --fixed-fps 60 --path . -s ../../tests/golden/rooms_ink_v1.gd      last line must be: RESULT bad=0
extends SceneTree
# adversarial pass for rooms_ink_v1: own folder of files in user://, so the real pictures do not matter
var g; var bad := 0
func ok(c, n):
	if not c: bad += 1
	print("OK   " if c else "BAD  ", n)
func wait(s): await create_timer(s, true, false, true).timeout
func out(): 
	g.room_view.visible = false; g._leave(""); await wait(0.2)
func pic(p, w, h, c):
	var im := Image.create(w, h, false, Image.FORMAT_RGB8); im.fill(c)
	if p.ends_with("png"):
		im.fill_rect(Rect2i(w / 4, h / 4, w / 4, h / 4), Color.WHITE); im.save_png(p)
	else: im.save_jpg(p)
func _initialize():
	var sv := SubViewport.new(); sv.size = Vector2i(800,450); sv.size_2d_override = Vector2i(2560,1440); sv.size_2d_override_stretch = true; sv.own_world_3d = true; root.add_child(sv)
	g = load("res://living/living_city.tscn").instantiate(); sv.add_child(g)
	while not g.ready_done or not g.in_room or g.room_view.busy: await process_frame
	var R = g.rooms; var D := "user://rooms_test/"; DirAccess.make_dir_recursive_absolute(D + "views")
	for f in DirAccess.get_files_at(D): DirAccess.remove_absolute(D + f)
	for f in DirAccess.get_files_at(D + "views"): DirAccess.remove_absolute(D + "views/" + f)
	R.dir = D; await wait(0.5); await out()
	var ds: Array = CityWorld.doors; var m: ShaderMaterial = g.story.rm
	var by := {}
	for i in ds.size(): by[ds[i]["room"].get_file().get_basename()] = by.get(ds[i]["room"].get_file().get_basename(), []) + [i]
	var nm := "interior_RB_R1"; var a: int = by[nm][0]; var b: int = by[nm][1]
	# nothing there: old picture, no glass
	g._enter(ds[a]); await wait(0.6); ok(not R.on and g.room_view.pic.texture != null and float(m.get_shader_parameter("open")) == 0.0, "no files: old picture stays"); await out()
	# picture only
	pic(D + nm + ".jpg", 320, 180, Color.RED); g._enter(ds[a]); await wait(0.6); ok(R.on and float(m.get_shader_parameter("open")) == 0.0, "picture without glass and view: no glass"); await out()
	pic(D + nm + "_glass.png", 320, 180, Color.BLACK); pic(D + "views/%03d.jpg" % a, 64, 36, Color.GREEN); pic(D + "views/%03d.jpg" % b, 64, 36, Color.BLUE)
	g._enter(ds[a]); await wait(0.6); var v1 = m.get_shader_parameter("view"); ok(float(m.get_shader_parameter("open")) == 1.0 and v1.get_image().get_pixel(5,5).g > 0.5, "view of this door")
	var ar: Vector4 = m.get_shader_parameter("area"); ok(ar.distance_to(Vector4(0.25, 0.25, 0.25, 0.25)) < 0.03, "glass place found %s" % ar); await out()
	ok(m.get_shader_parameter("view") == null and not R.on, "pictures let go outside")
	g._enter(ds[b]); await wait(0.6); ok(m.get_shader_parameter("view").get_image().get_pixel(5,5).b > 0.5, "same room through another door: other view"); await out()
	# broken files
	for p in [D + "views/%03d.jpg" % a, D + nm + "_glass.png", D + nm + ".jpg"]:
		var f := FileAccess.open(p, FileAccess.WRITE); f.store_string("broken"); f.close()
		g._enter(ds[a]); await wait(0.6); ok(g.room_view.pic.texture != null and float(m.get_shader_parameter("open")) == 0.0, "broken " + p.get_file() + ": room still shown"); await out()
	# in and out quickly, and a linked room
	for k in 12: g._enter(ds[(k * 7) % ds.size()]); await process_frame; g.room_view.visible = false; g._leave(""); await process_frame
	await wait(0.5); ok(not g.in_room and R.key == "", "fast in and out")
	var lb: int = by["business_tower_lobby"][0]; pic(D + "business_tower_upper_office.jpg", 320, 180, Color.RED)
	g._enter(ds[lb]); await wait(0.5); var on1 = R.on; g.room_view.enter("02_infrastructure_and_vehicles/business_tower_upper_office.jpg", false); await wait(0.5); ok(not on1 and R.on, "lift to the painted office"); await out()
	# real files: how long does coming in take
	R.dir = R.DIR; var t := Time.get_ticks_msec(); g._enter(ds[a]); await process_frame; await process_frame; print("   coming in took ", Time.get_ticks_msec() - t, " ms"); await out()
	print("RESULT bad=", bad); quit()
