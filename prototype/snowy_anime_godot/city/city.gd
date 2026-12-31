extends Node3D
## The whole snowy city, Disco Elysium style: hidden 3D you walk in, anime paint you see.
## Keys: WASD / arrows walk, G = show the hidden 3D, F = full screen, Esc = quit.

const PAINT_DIR := "res://city/paint/"        # cells.json + cells/cell_CC_RR.jpg from Kaggle
const GUIDE_DIR := "res://city/guide/"        # same layout, made from the plain renders (before paint)
const VIEW_M := 34.0                          # camera height in metres (1:1 pixels at 1440p)
const SPEED := 7.0
const SPAWN := Vector3(17.6, 0.2, 100.0)       # Rust Brooklyn hub

var dir := ""
var meta: Dictionary
var mat: ShaderMaterial
var orig := {}
var cache := {}
var win := Vector2i(-99, -99)
var show_grey := false
var cam: Camera3D
var player: CharacterBody3D
var hud: Label
var area_name := {}
var room_view: RoomView
var in_room := false
var near_door = null
var door_marks: Array[MeshInstance3D] = []
var prompt: Label
const CHAR_H := 1.75                          # metres; doors are 2.2-2.4 m


func _ready() -> void:
	CityWorld.build(self)
	dir = PAINT_DIR if FileAccess.file_exists(PAINT_DIR + "cells.json") else GUIDE_DIR
	meta = JSON.parse_string(FileAccess.get_file_as_string(dir + "cells.json"))
	var b := CityWorld.cam_basis()
	mat = ShaderMaterial.new()
	mat.shader = load("res://city/projected_cells.gdshader")
	mat.set_shader_parameter("cam_right", b.x)
	mat.set_shader_parameter("cam_up", b.y)
	mat.set_shader_parameter("left_top", Vector2(meta["left"], meta["top"]))
	mat.set_shader_parameter("px_per_m", Vector2(meta["px_w"] / meta["m_w"], meta["px_h"] / meta["m_h"]))
	mat.set_shader_parameter("cell", float(meta["cell"]))
	mat.set_shader_parameter("cam_back", b.z)
	for s in CityWorld.surfaces:
		orig[s] = s.material_override
		s.material_override = mat
	for c in get_children():
		if c is Light3D:
			c.visible = false
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/WORLD_MAP_GRAPH.json"))
	for bo in g["boroughs"]:
		area_name[bo["id"]] = bo["name"]
	_make_player()
	cam = Camera3D.new()
	add_child(cam)
	cam.current = true
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Label.new()
	hud.position = Vector2(24, 20)
	hud.add_theme_font_size_override("font_size", 26)
	hud.add_theme_color_override("font_outline_color", Color.BLACK)
	hud.add_theme_constant_override("outline_size", 6)
	layer.add_child(hud)
	prompt = Label.new()
	prompt.add_theme_font_size_override("font_size", 28)
	prompt.add_theme_color_override("font_outline_color", Color.BLACK)
	prompt.add_theme_constant_override("outline_size", 7)
	layer.add_child(prompt)
	_make_doors()
	var rl := CanvasLayer.new()
	rl.layer = 5
	add_child(rl)
	room_view = RoomView.new(JSON.parse_string(FileAccess.get_file_as_string("res://city/rooms.json")))
	rl.add_child(room_view)
	room_view.visible = false
	room_view.exited.connect(_leave_room)
	# start inside the boy's workshop (WORLD_MAP_GRAPH starting_spawn)
	for d in CityWorld.doors:
		if d["room"] == "00_references/master_style_boys_workshop.jpg":
			set_meta("door", d)
			player.position = Vector3(d["pos"].x, 0.2, d["pos"].y)
			_enter_room(d)
			break


func _make_doors() -> void:
	for d in CityWorld.doors:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.9
		cm.bottom_radius = 0.9
		cm.height = 0.06
		mi.mesh = cm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(1.0, 0.8, 0.4, 0.55)
		mi.material_override = m
		mi.position = Vector3(d["pos"].x, 0.12, d["pos"].y)
		add_child(mi)
		door_marks.append(mi)


func _room_title(r: String) -> String:
	return r.get_file().get_basename().replace("interior_", "").replace("_", " ")


func _enter_room(d: Dictionary) -> void:
	in_room = true
	set_meta("door", d)
	room_view.enter(d["room"], true)


func _leave_room(_next: String) -> void:
	in_room = false
	var d: Dictionary = get_meta("door")
	player.position = Vector3(d["pos"].x, 0.2, d["pos"].y)
	player.velocity = Vector3.ZERO


func _make_player() -> void:
	player = CharacterBody3D.new()
	player.position = SPAWN
	add_child(player)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	player.add_child(cs)
	player.scale = Vector3.ONE * (CHAR_H / 1.86)
	var body := CapsuleMesh.new()
	body.radius = 0.36
	body.height = 1.4
	var head := SphereMesh.new()
	head.radius = 0.22
	head.height = 0.44
	var hair := SphereMesh.new()
	hair.radius = 0.24
	hair.height = 0.3
	for p in [[body, Vector3(0, 0.75, 0), Color(0.2, 0.24, 0.22)], [head, Vector3(0, 1.62, 0), Color(0.93, 0.78, 0.66)],
			[hair, Vector3(0, 1.75, -0.03), Color(0.1, 0.08, 0.08)]]:
		var mi := MeshInstance3D.new()
		mi.mesh = p[0]
		mi.position = p[1]
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = p[2]
		mi.material_override = m
		player.add_child(mi)


func _cell_tex(c: int, r: int) -> Texture2D:
	var key := Vector2i(c, r)
	if cache.has(key):
		return cache[key]
	var path := dir + "cells/cell_%02d_%02d.jpg" % [c, r]
	var tex: Texture2D = null
	if c >= 0 and r >= 0 and FileAccess.file_exists(path):
		tex = ImageTexture.create_from_image(Image.load_from_file(path))
	if cache.size() > 24:
		cache.clear()
	cache[key] = tex
	return tex


func _update_window() -> void:
	var vs := get_viewport().get_visible_rect().size
	var ppm: float = meta["px_h"] / meta["m_h"]
	var s := CityWorld.to_screen(cam.global_position)
	var half := Vector2(VIEW_M * vs.x / vs.y * 0.5, VIEW_M * 0.5)
	var px := Vector2(s.x - half.x - meta["left"], meta["top"] - (s.y + half.y)) * ppm
	var w := Vector2i(floor(px.x / meta["cell"]), floor(px.y / meta["cell"]))
	if w == win:
		return
	win = w
	mat.set_shader_parameter("win_origin", Vector2(w))
	for r in 2:
		for c in 3:
			mat.set_shader_parameter("c%d%d" % [c, r], _cell_tex(w.x + c, w.y + r))


func _physics_process(dt: float) -> void:
	if in_room:
		prompt.text = ""
		return
	var inp := Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_up", "ui_down"))
	if Input.is_physical_key_pressed(KEY_A): inp.x -= 1
	if Input.is_physical_key_pressed(KEY_D): inp.x += 1
	if Input.is_physical_key_pressed(KEY_W): inp.y -= 1
	if Input.is_physical_key_pressed(KEY_S): inp.y += 1
	# screen-relative walking: up on the keys = up on the screen
	var b := CityWorld.cam_basis()
	var fwd := Vector3(-b.z.x, 0, -b.z.z).normalized()
	var right := Vector3(b.x.x, 0, b.x.z).normalized()
	var v := (right * inp.x - fwd * inp.y).limit_length(1.0) * SPEED
	# stay on land or bridges (water and map edges block)
	var nx := player.position + Vector3(v.x, 0, v.z) * dt
	if not CityWorld.walkable(nx.x, nx.z):
		if CityWorld.walkable(nx.x, player.position.z):
			v.z = 0
		elif CityWorld.walkable(player.position.x, nx.z):
			v.x = 0
		else:
			v = Vector3.ZERO
	player.velocity = Vector3(v.x, player.velocity.y - 20.0 * dt, v.z)
	player.move_and_slide()
	if player.is_on_floor():
		player.velocity.y = 0
	if player.position.y < -6:
		player.position = SPAWN
		player.velocity = Vector3.ZERO
	CityWorld.setup_cam(cam, CityWorld.to_screen(player.position + Vector3(0, 1, 0)), VIEW_M)
	_update_window()
	mat.set_shader_parameter("player_pos", player.position)
	near_door = null
	var pp := Vector2(player.position.x, player.position.z)
	for d in CityWorld.doors:
		if pp.distance_to(d["pos"]) < 2.2:
			near_door = d
	if near_door != null:
		prompt.text = "E  enter " + _room_title(near_door["room"])
		var sp := cam.unproject_position(player.position + Vector3(0, CHAR_H + 0.6, 0))
		prompt.position = sp + Vector2(-80, -40)
	else:
		prompt.text = ""
	var a := CityWorld.area_at(player.position.x, player.position.z)
	hud.text = "%s%s\nWASD walk   E enter   G hidden 3D   F full screen   (%s)" % [area_name.get(a, a),
		"   [hidden 3D]" if show_grey else "", "anime paint" if dir == PAINT_DIR else "plain guide, paint not in yet"]


func _unhandled_input(ev: InputEvent) -> void:
	if not (ev is InputEventKey and ev.pressed and not ev.echo):
		return
	if in_room:
		return
	match ev.keycode:
		KEY_E:
			if near_door != null:
				_enter_room(near_door)
		KEY_G:
			show_grey = not show_grey
			for s in CityWorld.surfaces:
				s.material_override = orig[s] if show_grey else mat
			for c in get_children():
				if c is Light3D:
					c.visible = show_grey
		KEY_F:
			var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
		KEY_ESCAPE:
			get_tree().quit()
