extends Control
## Anime-style snowy city viewer.
## Each area (borough) has its pictures. Exits come from WORLD_MAP_GRAPH.json.
## Keys: Left/Right = next picture in area, Tab = try 1 / try 2, F = full screen, 1-9 = take exit.

const ART := "res://art/"
var graph: Dictionary
var areas := {}          # id -> {name, pics:[rel], exits:[...]}
var area_id := ""
var pic_i := 0
var use_try2 := false

var pic: TextureRect
var fade: ColorRect
var title: Label
var info: Label
var exit_box: VBoxContainer


func _ready() -> void:
	graph = JSON.parse_string(FileAccess.get_file_as_string(ART + "WORLD_MAP_GRAPH.json"))
	for b in graph["boroughs"]:
		var pics: Array = []
		for key in ["hero_interiors", "landmark_assets"]:
			for p in b.get(key, []):
				pics.append(p)
		if b.has("assets_folder"):
			var folder: String = b["assets_folder"]
			var files := Array(DirAccess.get_files_at(ART + folder)).filter(func(f): return f.ends_with(".jpg"))
			files.sort()
			# exteriors first: the street is where you arrive
			files.sort_custom(func(a, c): return a.begins_with("exteriors") and not c.begins_with("exteriors"))
			for f in files:
				pics.insert(0 if f.begins_with("exteriors") else pics.size(), folder + "/" + f)
		areas[b["id"]] = {"name": b.get("name", b["id"]), "pics": pics, "exits": b.get("exits", [])}
	_build_ui()
	var start: Dictionary = graph.get("starting_spawn", {})
	go_area(start.get("borough", "rust_brooklyn"), start.get("scene", ""))


func _build_ui() -> void:
	pic = TextureRect.new()
	pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(pic)
	fade = ColorRect.new()
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.color = Color(0, 0, 0, 0)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fade)
	var panel := PanelContainer.new()
	panel.position = Vector2(40, 40)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.07, 0.12, 0.72)
	sb.set_corner_radius_all(14)
	sb.set_content_margin_all(22)
	panel.add_theme_stylebox_override("panel", sb)
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)
	title = Label.new()
	title.add_theme_font_size_override("font_size", 46)
	col.add_child(title)
	info = Label.new()
	info.add_theme_font_size_override("font_size", 24)
	info.modulate = Color(0.8, 0.88, 1.0)
	col.add_child(info)
	exit_box = VBoxContainer.new()
	exit_box.add_theme_constant_override("separation", 6)
	col.add_child(exit_box)
	var help := Label.new()
	help.text = "← → pictures   1-9 exits   Tab try 1/2   F full screen"
	help.add_theme_font_size_override("font_size", 20)
	help.modulate = Color(1, 1, 1, 0.6)
	col.add_child(help)


func go_area(id: String, scene := "") -> void:
	if not areas.has(id):
		return
	area_id = id
	var pics: Array = areas[id]["pics"]
	pic_i = max(0, pics.find(scene)) if scene != "" else 0
	_rebuild_exits()
	_show(true)


func go_scene(name: String) -> void:
	for id in areas:
		for i in areas[id]["pics"].size():
			if areas[id]["pics"][i].get_file().get_basename() == name:
				area_id = id
				pic_i = i
				_rebuild_exits()
				_show(true)
				return


func _rebuild_exits() -> void:
	for c in exit_box.get_children():
		c.queue_free()
	var n := 1
	for e in areas[area_id]["exits"]:
		var b := Button.new()
		var lock := "  🔒" if e.get("access", "open") == "gated" else ""
		b.text = "%d  %s%s" % [n, e["label"], lock]
		b.add_theme_font_size_override("font_size", 26)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(_take_exit.bind(e))
		exit_box.add_child(b)
		n += 1


func _take_exit(e: Dictionary) -> void:
	if e.has("target_scene"):
		go_scene(e["target_scene"])
	else:
		go_area(e["target_borough"])


func _show(animate := false) -> void:
	var pics: Array = areas[area_id]["pics"]
	if pics.is_empty():
		return
	var rel: String = pics[pic_i]
	var path := ART + ("_try2/" if use_try2 else "") + rel
	if not ResourceLoader.exists(path):
		path = ART + rel
	if animate:
		var tw := create_tween()
		tw.tween_property(fade, "color:a", 1.0, 0.18)
		tw.tween_callback(func(): pic.texture = load(path))
		tw.tween_property(fade, "color:a", 0.0, 0.3)
	else:
		pic.texture = load(path)
	title.text = areas[area_id]["name"]
	info.text = "%s   (%d / %d)   try %d" % [rel.get_file().get_basename().replace("_", " "),
		pic_i + 1, pics.size(), 2 if use_try2 else 1]


func _unhandled_input(ev: InputEvent) -> void:
	if not (ev is InputEventKey and ev.pressed and not ev.echo):
		return
	var pics: Array = areas[area_id]["pics"]
	match ev.keycode:
		KEY_RIGHT:
			pic_i = (pic_i + 1) % pics.size(); _show(true)
		KEY_LEFT:
			pic_i = (pic_i - 1 + pics.size()) % pics.size(); _show(true)
		KEY_TAB:
			use_try2 = not use_try2; _show()
		KEY_F:
			var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
		KEY_ESCAPE:
			get_tree().quit()
		_:
			var k: int = ev.keycode - KEY_1
			var ex: Array = areas[area_id]["exits"]
			if k >= 0 and k < ex.size():
				_take_exit(ex[k])
