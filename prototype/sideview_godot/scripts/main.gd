extends Node3D
## Side-view travel street, floor 1, as a 2.5D scene.
## Painted layers are opaque cards placed at real Z depths in 3D. A perspective camera
## looks straight down -Z and only slides left/right with the player (no orbit, no
## rotation, no zoom), so parallax and occlusion come from real distance.
## Each card is a long quad whose texture repeats; it is moved by whole tiles to stay
## under the camera, so the street never ends.
## Controls: A/D or arrows walk, Shift run, E enter door, R toggle rain.
## Debug args (after `--`): --screenshot=<path> (auto-walk, save, quit), --autowalk

const TEX_W := 3072.0
const TEX_H := 1024.0
const FOV := 30.0                       # vertical, degrees: mild perspective
const FRAME_H := 14.0                   # metres visible at the street card
const D0 := FRAME_H / (2.0 * 0.26795)   # camera distance to the street card (tan 15 deg)
const CAM_Y := FRAME_H / 2.0
# name, z (m), card height / frame height, card bottom (frame heights from frame bottom)
const LAYERS := [
	["sky", -600.0, 1.16, -0.06],
	["far", -260.0, 0.95, -0.02],
	["mid", -120.0, 0.90, -0.08],
	["near", -45.0, 0.92, -0.24],
	["street", 0.0, 0.78, 0.0],
	["fg", 8.0, 1.0, 0.0],
	["fg_near", 14.0, 1.0, -0.04],
]
const DOORS := [
	{"px": 880.0, "label": "Enter Noodle Corner", "color": Color(1.0, 0.62, 0.3)},
	{"px": 2140.0, "label": "Enter Shop", "color": Color(0.25, 0.85, 0.95)},
]
const WALK_Y_PX := 840.0   # painted sidewalk line the player walks on (layer px)
const PLAYER_H := 2.6      # metres on the street card (1.75 m person, nearer than the wall)
const DIM_MARK := Color(0.32, 0.3, 0.42)
const LIT_MARK := Color(0.91, 0.93, 0.96)
const WALK := 2.4
const RUN := 5.2

var cards := []            # [MeshInstance3D, tile_w, tiles]
var street_px := 0.0       # metres per layer pixel on the street card
var street_tile := 0.0
var player: Node2D
var player_card: Sprite3D
var cam: Camera3D
var rain: Node2D
var prompt: Label
var fade: ColorRect
var help: Label
var markers := []
var near_door := -1
var busy := false
var t := 0.0
var px := 0.0              # player x (m)
var shot_path := ""
var autowalk := false


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--screenshot="):
			shot_path = a.split("=", true, 1)[1]
			autowalk = true
		elif a == "--autowalk":
			autowalk = true

	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.043, 0.055, 0.141)
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	e.glow_enabled = true            # tight neon glow on the brightest paint only
	for lv in 7:                     # small radii only, so colours do not bleed together
		e.set_glow_level(lv, 1.0 if lv <= 1 else 0.0)
	e.glow_intensity = 0.45
	e.glow_strength = 0.8
	e.glow_bloom = 0.0
	e.glow_hdr_threshold = 0.85
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.environment = e
	add_child(env)

	for l in LAYERS:
		_add_card(l[0], l[1], l[2], l[3])
	# fog bands are baked opaque into the lower part of far/mid/near (owner: nothing
	# see-through), so there are no fog cards here

	var street_h: float = FRAME_H * 0.78
	street_px = street_h / TEX_H
	street_tile = (load("res://art/street.png") as Texture2D).get_width() * street_px  # doors only in variant A

	# player: the 2D silhouette drawn into a small viewport, shown on a card
	var vp := SubViewport.new()
	vp.size = Vector2i(180, 270)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	player = preload("res://scripts/player.gd").new()
	player.position = Vector2(90, 258)
	vp.add_child(player)
	add_child(vp)
	player_card = Sprite3D.new()
	player_card.texture = vp.get_texture()
	player_card.pixel_size = PLAYER_H / 250.0
	player_card.centered = true
	player_card.offset = Vector2(0, 135 - 12)   # feet at the node origin
	player_card.shaded = false
	player_card.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD  # opaque cut-out, no blending
	add_child(player_card)
	px = DOORS[0].px * street_px - 7.0

	for i in DOORS.size():  # a small opaque diamond marker above each door
		var d: Dictionary = DOORS[i]
		var mk := MeshInstance3D.new()
		var pm := QuadMesh.new()  # a square turned 45 degrees = diamond
		pm.size = Vector2(0.2, 0.2)
		mk.mesh = pm
		mk.rotation_degrees = Vector3(0, 0, 45)
		var mm := StandardMaterial3D.new()
		mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mm.albedo_color = DIM_MARK
		mk.material_override = mm
		add_child(mk)
		markers.append([mk, d.px])

	cam = Camera3D.new()
	cam.fov = FOV
	cam.position = Vector3(px, CAM_Y, D0)
	add_child(cam)
	cam.make_current()

	_build_2d_overlays()
	if shot_path != "":
		get_tree().create_timer(3.0).timeout.connect(_take_shot)


func _frame_h(z: float) -> float:
	return FRAME_H * (D0 - z) / D0


func _card_material(tex: Texture2D, tiles: int) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR  # binary cut-out, never blended
	m.alpha_scissor_threshold = 0.5
	m.albedo_texture = tex
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.texture_repeat = true
	m.uv1_scale = Vector3(tiles, 1, 1)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _add_card(name_: String, z: float, fill: float, bottom: float) -> void:
	var fh := _frame_h(z)
	var h := fh * fill
	var tex: Texture2D = load("res://art/%s.png" % name_)
	# street.png is 3 shopfront variants wide (A|B|C, 9216 px); the other layers are 3072 px
	var tile := h * tex.get_width() / TEX_H
	var tiles := int(ceil(fh * 1.8 / tile)) + 2
	var mi := MeshInstance3D.new()
	mi.name = name_
	var q := QuadMesh.new()
	q.size = Vector2(tile * tiles, h)
	mi.mesh = q
	mi.material_override = _card_material(tex, tiles)
	mi.position = Vector3(0, CAM_Y - fh / 2.0 + bottom * fh + h / 2.0, z)
	add_child(mi)
	cards.append([mi, tile, tiles])


func _build_2d_overlays() -> void:
	var rain_layer := CanvasLayer.new()
	rain_layer.layer = 5
	rain = preload("res://scripts/rain.gd").new()
	rain_layer.add_child(rain)
	add_child(rain_layer)

	var grade_layer := CanvasLayer.new()
	grade_layer.layer = 10
	var grade := ColorRect.new()
	grade.set_anchors_preset(Control.PRESET_FULL_RECT)
	grade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/grade.gdshader")
	grade.material = mat
	grade_layer.add_child(grade)
	add_child(grade_layer)

	var ui := CanvasLayer.new()
	ui.layer = 15
	prompt = Label.new()
	prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	prompt.position = Vector2(-300, -560)  # above the player's head (player stays centred)
	prompt.size = Vector2(600, 50)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_theme_font_size_override("font_size", 30)
	prompt.add_theme_color_override("font_color", Color(0.91, 0.93, 0.96))
	prompt.add_theme_color_override("font_shadow_color", Color(0.04, 0.05, 0.14, 0.9))
	prompt.add_theme_constant_override("shadow_offset_y", 2)
	prompt.modulate.a = 0.0
	ui.add_child(prompt)
	help = Label.new()
	help.position = Vector2(28, 22)
	help.text = "A / D  walk     Shift  run     E  enter     R  rain"
	help.add_theme_font_size_override("font_size", 20)
	help.add_theme_color_override("font_color", Color(0.91, 0.93, 0.96, 0.7))
	ui.add_child(help)
	add_child(ui)

	var fade_layer := CanvasLayer.new()
	fade_layer.layer = 20
	fade = ColorRect.new()
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.color = Color(0.043, 0.055, 0.141, 0.0)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_layer.add_child(fade)
	add_child(fade_layer)


func _process(delta: float) -> void:
	t += delta
	var dir := 0.0
	if not busy:
		if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
			dir -= 1.0
		if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
			dir += 1.0
		if autowalk:
			dir = 1.0
	var running := Input.is_physical_key_pressed(KEY_SHIFT)
	# player.move works in 2D pixels per second; 100 px = 1 m here
	player.move(dir, (RUN if running else WALK) * 100.0, delta)
	px += player.speed_now / 100.0 * delta
	player.position.x = 90
	player_card.position = Vector3(px, (TEX_H - WALK_Y_PX) * street_px, 0.5)

	# camera slides only: x follows the player softly, never rotates or zooms
	cam.position.x = lerp(cam.position.x, px, 1.0 - exp(-4.0 * delta))
	for c in cards:  # keep every repeating card under the camera, moved by whole tiles
		var tile: float = c[1]
		var tiles: int = c[2]
		var k := floorf(cam.position.x / tile) - floorf(tiles / 2.0)
		c[0].position.x = k * tile + tile * tiles / 2.0

	near_door = -1
	var local := fposmod(px, street_tile)
	for i in DOORS.size():
		var dx: float = abs(local - DOORS[i].px * street_px)
		dx = min(dx, street_tile - dx)
		if dx < 1.1:
			near_door = i
	for i in markers.size():
		var mk: MeshInstance3D = markers[i][0]
		mk.position = Vector3(_nearest_copy(markers[i][1] * street_px), (TEX_H - 470.0) * street_px, 0.6)
		var mm: StandardMaterial3D = mk.material_override  # opaque: brightens when near
		mm.albedo_color = mm.albedo_color.lerp(LIT_MARK if i == near_door else DIM_MARK, min(1.0, delta * 3.0))
	var target := 1.0 if near_door >= 0 and not busy else 0.0
	if near_door >= 0:
		prompt.text = "E   " + DOORS[near_door].label
	prompt.modulate.a = move_toward(prompt.modulate.a, target, delta * 4.0)
	if t > 6.0:
		help.modulate.a = move_toward(help.modulate.a, 0.35, delta * 0.5)


func _nearest_copy(x_in_tile: float) -> float:
	## world x of the copy of a street-tile position closest to the camera
	var base := floorf(cam.position.x / street_tile) * street_tile + x_in_tile
	if base - cam.position.x > street_tile / 2.0:
		base -= street_tile
	elif cam.position.x - base > street_tile / 2.0:
		base += street_tile
	return base


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_R:
			rain.visible = not rain.visible
		elif event.physical_keycode == KEY_E and near_door >= 0 and not busy:
			_enter(near_door)


func _enter(i: int) -> void:
	busy = true
	print("ENTER: ", DOORS[i].label, " (iso interior comes later)")
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 1.0, 0.6)
	tw.tween_interval(0.5)
	tw.tween_property(fade, "color:a", 0.0, 0.6)
	tw.tween_callback(func(): busy = false)


func _take_shot() -> void:
	autowalk = false
	await get_tree().create_timer(1.2).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(shot_path)
	print("saved ", shot_path)
	get_tree().quit()
