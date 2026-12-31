extends Node2D
## Draws the key frames of clips as rows, for checking poses. Args after "--": output png, kind, then clip names ("+" = torn).
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var torn := false; var rows: Array = []
	for n in a.slice(2):
		if n == "+": torn = true
		else: rows.append([n, torn])
	RenderingServer.set_default_clear_color(Color("#8fabbd"))
	var made: Array = []
	for r in rows.size():
		var ks: Array = Moves.CLIPS[rows[r][0]].keys; var c := 0
		for k in ks:
			if c >= 6 or k[0] >= 900: continue
			var n := Fighter.new(); add_child(n); n.setup(a[1], 0, 1); n.loop = ""
			if rows[r][1]: n.tear(); n.loop = ""
			var p := Moves.pose(k[2], k[3]); p.x = 0.0; n.apply(p)
			n.position = Vector2(500 + c * 1000, 1000 + r * 1150); n.last_x = n.position.x; made.append(n)
			var l := Label.new(); l.text = "%s %d" % [rows[r][0], k[0]]; l.add_theme_font_size_override("font_size", 60); l.position = n.position + Vector2(-400, 20); add_child(l); c += 1
	var cam := Camera2D.new(); add_child(cam); var z := minf(1280.0 / 6000.0, 720.0 / (rows.size() * 1150.0 + 100.0)); cam.zoom = Vector2(z, z); cam.position = Vector2(3000, (rows.size() * 1150.0 + 100) / 2.0)
	for n in made: n.light.set_shader_parameter("ambient", Color(0.9, 0.95, 1)); n.light.set_shader_parameter("zoom", 0.3)
	for i in 12: for n in made: n._secondary()
	for i in 4: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(a[0]); get_tree().quit()
