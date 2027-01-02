extends SceneTree
## Renders the hidden city.
##   -- overview : city/render/overview_top.png + overview_iso.png
##   -- tiles    : city/render/tiles/c_<col>_<row>.jpg + d_<col>_<row>.png and tiles.json
##   -- tiles2   : same, but each tile covers half the metres (2x detail) -> city/render_x2/
## Run: godot --rendering-driver opengl3 --path . -s res://tools/render_city.gd -- tiles

var OUT := "res://city/render/"
var ZOOM := 1.0


func _init() -> void:
	var mode := "overview"
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		mode = args[0]
	if mode == "tiles2":
		OUT = "res://city/render_x2/"
		ZOOM = 2.0
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT + "tiles"))
	var vp := SubViewport.new()
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_4X
	root.add_child(vp)
	var world := Node3D.new()
	vp.add_child(world)
	CityWorld.build(world)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.current = true
	print("parts ", CityWorld.surfaces.size())
	if mode == "overview":
		vp.size = Vector2i(2048, 2048)
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = 520
		cam.near = 1
		cam.far = 400
		cam.global_transform = Transform3D(Basis.from_euler(Vector3(-PI / 2, 0, 0)), Vector3(15, 200, 6))
		await _snap(vp, OUT + "overview_top.png", Vector2i(2048, 2048))
		var sb := CityWorld.screen_bounds()
		vp.size = Vector2i(2400, int(2400 * sb.size.y / sb.size.x))
		CityWorld.setup_cam(cam, sb.get_center(), sb.size.y)
		await _snap(vp, OUT + "overview_iso.png", vp.size)
	else:
		await _tiles(vp, cam)
	quit()


func _tiles(vp: SubViewport, cam: Camera3D) -> void:
	var sb := CityWorld.screen_bounds()
	var th := CityWorld.TILE_SIZE / ZOOM
	var tw := th * CityWorld.TILE_W / CityWorld.TILE_H
	var cols := int(ceil(sb.size.x / tw))
	var rows := int(ceil(sb.size.y / th))
	vp.size = Vector2i(CityWorld.TILE_W * 2, CityWorld.TILE_H * 2)
	var meta := {"cols": cols, "rows": rows, "tile_w": CityWorld.TILE_W, "tile_h": CityWorld.TILE_H,
		"tile_m_w": tw, "tile_m_h": th, "left": sb.position.x, "top": sb.end.y, "tiles": {}}
	var dm := ShaderMaterial.new()
	dm.shader = load("res://city/depth.gdshader")
	var orig := {}
	for s in CityWorld.surfaces:
		orig[s] = s.material_override
	for pass_i in 2:
		for s in CityWorld.surfaces:
			s.material_override = orig[s] if pass_i == 0 else dm
		for n in vp.get_child(0).get_children():
			if n is WorldEnvironment and pass_i == 1:
				n.environment.background_color = Color.BLACK
			if n is Light3D:
				n.visible = pass_i == 0
		vp.msaa_3d = Viewport.MSAA_4X if pass_i == 0 else Viewport.MSAA_DISABLED
		# packed depth must not be resized (it would mix the two channels)
		vp.size = Vector2i(CityWorld.TILE_W, CityWorld.TILE_H) * (2 if pass_i == 0 else 1)
		for r in rows:
			for c in cols:
				var centre := Vector2(sb.position.x + (c + 0.5) * tw, sb.end.y - (r + 0.5) * th)
				CityWorld.setup_cam(cam, centre, th)
				var name := ("c_%02d_%02d.jpg" if pass_i == 0 else "d_%02d_%02d.png") % [c, r]
				await _snap(vp, OUT + "tiles/" + name, Vector2i(CityWorld.TILE_W, CityWorld.TILE_H), 3)
				if pass_i == 0:
					# which borough sits under this tile's centre (ray to the ground)
					var b := CityWorld.cam_basis()
					var o := CityWorld.cam_at(centre).origin
					var d := -b.z
					var t := -o.y / d.y
					var g := o + d * t
					meta["tiles"]["%d_%d" % [c, r]] = CityWorld.area_at(g.x, g.z)
		print("pass ", pass_i, " done")
	var f := FileAccess.open(ProjectSettings.globalize_path(OUT + "tiles.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(meta, " "))
	f.close()
	print("tiles ", cols, "x", rows)


func _snap(vp: SubViewport, path: String, out_size: Vector2i, frames := 10) -> void:
	for i in frames:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	if img.get_size() != out_size:
		img.resize(out_size.x, out_size.y, Image.INTERPOLATE_LANCZOS)
	var p := ProjectSettings.globalize_path(path)
	if path.ends_with(".jpg"):
		img.save_jpg(p, 0.95)
	else:
		img.save_png(p)
