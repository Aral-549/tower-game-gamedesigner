extends SceneTree
## Renders the hidden street from the paint camera: color.png + depth.png (2880x768).
## Run: godot --rendering-driver opengl3 --path . -s res://tools/render_street.gd

const OUT := "res://street/render/"


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var vp := SubViewport.new()
	vp.size = Vector2i(StreetWorld.PAINT_W * 2, StreetWorld.PAINT_H * 2)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_4X
	root.add_child(vp)
	var world := Node3D.new()
	vp.add_child(world)
	StreetWorld.build(world)
	var cam := Camera3D.new()
	world.add_child(cam)
	StreetWorld.setup_cam(cam, 0.0)
	cam.current = true
	await _snap(vp, "color.png")
	var dm := ShaderMaterial.new()
	dm.shader = load("res://street/depth.gdshader")
	for s in StreetWorld.surfaces:
		s.material_override = dm
	await _snap(vp, "depth.png")
	print("render ok ", vp.size / 2)
	quit()


func _snap(vp: SubViewport, name: String) -> void:
	for i in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.resize(StreetWorld.PAINT_W, StreetWorld.PAINT_H, Image.INTERPOLATE_LANCZOS)
	img.save_png(ProjectSettings.globalize_path(OUT + name))
