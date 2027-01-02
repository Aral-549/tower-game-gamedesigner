extends Node3D
## Paint-over test street. The hidden 3D street shows the anime painting,
## projected from the fixed paint camera. The player walks in real 3D.
## Keys: WASD / arrows walk, Tab = try 1 / try 2, G = show the hidden 3D, F = full screen, Esc = quit.

const PAINTS := ["res://street/paint/street_paint_t1.png", "res://street/paint/street_paint_t2.png"]
const FALLBACK := "res://street/render/color.png"
const SPEED := 6.0

var mat: ShaderMaterial
var orig := {}
var try_i := 0
var show_grey := false
var cam: Camera3D
var player: CharacterBody3D
var hud: Label


func _ready() -> void:
	StreetWorld.build(self)
	var aspect := float(StreetWorld.PAINT_W) / StreetWorld.PAINT_H
	var proj := Projection.create_orthogonal_aspect(StreetWorld.CAM_SIZE, aspect, 1.0, 160.0, false)
	mat = ShaderMaterial.new()
	mat.shader = load("res://street/projected.gdshader")
	mat.set_shader_parameter("paint_vp", proj * Projection(StreetWorld.cam_transform(0.0).affine_inverse()))
	for s in StreetWorld.surfaces:
		orig[s] = s.material_override
		s.material_override = mat
	for c in get_children():
		if c is Light3D:
			c.visible = false     # the painting already has its light
	_load_paint()
	# front edge so the player stays inside the painted road
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(120, 10, 1)
	cs.shape = sh
	sb.position = Vector3(0, 5, 5.5)
	sb.add_child(cs)
	add_child(sb)
	_make_player()
	cam = Camera3D.new()
	add_child(cam)
	StreetWorld.setup_cam(cam, 0.0)
	cam.current = true
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Label.new()
	hud.position = Vector2(24, 20)
	hud.add_theme_font_size_override("font_size", 26)
	hud.add_theme_color_override("font_outline_color", Color.BLACK)
	hud.add_theme_constant_override("outline_size", 6)
	layer.add_child(hud)
	_hud()


func _load_paint() -> void:
	var path: String = PAINTS[try_i]
	var tex: Texture2D
	if FileAccess.file_exists(path):
		tex = ImageTexture.create_from_image(Image.load_from_file(path))
	else:
		tex = ImageTexture.create_from_image(Image.load_from_file(FALLBACK))
		path = FALLBACK + " (no painting yet)"
	mat.set_shader_parameter("paint", tex)
	set_meta("paint_path", path)


func _make_player() -> void:
	player = CharacterBody3D.new()
	player.position = Vector3(-12, 0.1, 1)
	add_child(player)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	player.add_child(cs)
	var parts := [[CapsuleMesh.new(), Vector3(0, 0.75, 0), Color(0.2, 0.24, 0.22)],
		[SphereMesh.new(), Vector3(0, 1.62, 0), Color(0.93, 0.78, 0.66)],
		[SphereMesh.new(), Vector3(0, 1.75, -0.03), Color(0.1, 0.08, 0.08)]]
	parts[0][0].radius = 0.36; parts[0][0].height = 1.4
	parts[1][0].radius = 0.22; parts[1][0].height = 0.44
	parts[2][0].radius = 0.24; parts[2][0].height = 0.3
	for p in parts:
		var mi := MeshInstance3D.new()
		mi.mesh = p[0]
		mi.position = p[1]
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = p[2]
		mi.material_override = m
		player.add_child(mi)
	var shadow := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(1.2, 0.8)
	shadow.mesh = q
	shadow.position.y = 0.03
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_color = Color(0.05, 0.07, 0.15, 0.35)
	shadow.material_override = sm
	player.add_child(shadow)


func _physics_process(dt: float) -> void:
	var v := Vector3(Input.get_axis("ui_left", "ui_right"), 0, Input.get_axis("ui_up", "ui_down"))
	if Input.is_physical_key_pressed(KEY_A): v.x -= 1
	if Input.is_physical_key_pressed(KEY_D): v.x += 1
	if Input.is_physical_key_pressed(KEY_W): v.z -= 1
	if Input.is_physical_key_pressed(KEY_S): v.z += 1
	v = v.limit_length(1.0) * SPEED
	player.velocity = Vector3(v.x, player.velocity.y - 20.0 * dt, v.z)
	player.move_and_slide()
	if player.is_on_floor():
		player.velocity.y = 0
	var vs := get_viewport().get_visible_rect().size
	var half_view := StreetWorld.CAM_SIZE * vs.x / vs.y * 0.5
	var half_paint := StreetWorld.CAM_SIZE * float(StreetWorld.PAINT_W) / StreetWorld.PAINT_H * 0.5
	var lim: float = max(0.0, half_paint - half_view)
	var cx: float = lerp(cam.global_position.x - StreetWorld.cam_transform(0).origin.x, clamp(player.position.x, -lim, lim), 0.12)
	cam.global_transform = StreetWorld.cam_transform(cx)


func _hud() -> void:
	hud.text = "Rust Brooklyn street (paint-over test)   try %d%s\nWASD walk   Tab try 1/2   G hidden 3D   F full screen" % [
		try_i + 1, "   [hidden 3D]" if show_grey else ""]


func _unhandled_input(ev: InputEvent) -> void:
	if not (ev is InputEventKey and ev.pressed and not ev.echo):
		return
	match ev.keycode:
		KEY_TAB:
			try_i = 1 - try_i; _load_paint(); _hud()
		KEY_G:
			show_grey = not show_grey
			for s in StreetWorld.surfaces:
				s.material_override = orig[s] if show_grey else mat
			for c in get_children():
				if c is Light3D:
					c.visible = show_grey
			_hud()
		KEY_F:
			var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
		KEY_ESCAPE:
			get_tree().quit()
