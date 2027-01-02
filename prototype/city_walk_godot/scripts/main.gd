extends Node3D
## Floor 1 walk prototype (v2): builds the Neon Market, player, iso camera,
## night environment, calm rain, painterly post, map, enterable places,
## music placeholders and the toggles.
##
## Command line (after `--`):
##   --shot=<png>  --frames=N  --tod=dusk  --mood=broken  --rain=0|1|2
##   --pos=x,z  --zoom=0|1|2  --enter=noodle|shop|apt  --map  --flicker=0

const NIGHT_BG := Color("#0B0E24")
const DUSK_BG := Color("#3A2C5E")
const NIGHT_AMB := Color("#26223e")
const DUSK_AMB := Color("#56487e")
const NIGHT_MOON := Color("#a9b4e8")
const DUSK_MOON := Color("#d9b4d6")
const NIGHT_FOG := Color("#1b1a3a")
const DUSK_FOG := Color("#4a3864")
const RAIN_NAMES := ["OFF", "LIGHT", "HEAVY"]
const RAIN_AMOUNT := [0.0, 0.5, 1.0]

var city: CityGen
var player: Player
var cam: IsoCamera
var env: Environment
var moon: DirectionalLight3D
var rain_mat: ShaderMaterial
var post_mat: ShaderMaterial
var hud: Label
var prompt: Label
var fade: ColorRect
var minimap: MapView
var fullmap: MapView
var music_floor: AudioStreamPlayer
var music_district: AudioStreamPlayer

var dusk := false
var saved := true
var rain_mode := 1
var reduce_flicker := true
var mood_v := 1.0
var dusk_v := 0.0
var inside := ""                # id of the place the player is in
var street_pos := Vector3.ZERO
var street_rot := 0.0
var _busy := false
var _focus_v := 0.0             # 0 street .. 1 inside (darken / blur outside the room)
var _last_inside := ""
var _near_place := {}
var _shot_path := ""
var _shot_frames := 200
var _arg_pos := Vector2.INF
var _arg_enter := ""
var _arg_enter_anim := ""
var _arg_map := false
var _arg_zoom := 0
var _frames := 0

# v3
## Hook for the painted side-view build (prototype/sideview_godot). Copy its
## scene + art into res://sideview/ (paths fixed to res://sideview/...) and V
## shows it instead of the in-project side camera. Not present by default.
const SIDE_VIEW_SCENE := "res://sideview/main.tscn"
const SIDE_SIZE := 13.0               # m of view height in the side view
const SIDE_BACK := 4.8                # camera stands this far into the street, near side
const SIDE_FOV := 36.0                # v4: perspective, so the street has depth
const SIDE_DIST := 21.0               # m from the camera to the aim point
const SIDE_YAW := 17.0                # deg, turned so side walls show
const SIDE_PITCH := -7.0
const SIDE_CLIP := 2.6                # m past the street centre that stays visible
const SIDE_LAMP_STEP := 7.0
var _side_lamps: Array[OmniLight3D] = []
var side_cam: Camera3D
var side_on := false
var _side_along_x := true
var _side_s := 0.0
var _side_scene: Node = null
var _tall_count := 0
var see_v := 0.0                      # 0 .. 1, see-through blend (tall zones only)
var _black := 0.0                     # 1 = current room is small (outside pure black)
var side_hint: Label
var _arg_side := false
var _v2_look := false


func _ready() -> void:
	_setup_input()
	_read_args()
	mood_v = 1.0 if saved else 0.0
	dusk_v = 1.0 if dusk else 0.0
	var brush := _make_brush()
	_setup_env()

	city = CityGen.new()
	city.name = "NeonMarket"
	city.brush_tex = brush
	if not _v2_look:
		city.facade_tex = _tex_opt("res://textures/v3/facade_atlas.png")
		city.asphalt_tex = _tex_opt("res://textures/v3/ground_asphalt.png")
		city.paving_tex = _tex_opt("res://textures/v3/ground_paving.png")
	city.paint_tex = _tex("res://textures/paint_wall.png", brush)
	city.ground_tex = _tex("res://textures/paint_ground.png", brush)
	city.fine_tex = _tex("res://textures/paint_fine.png", brush)
	add_child(city)
	city.build()
	RenderingServer.global_shader_parameter_set("zone_tex", city.zone_texture())
	RenderingServer.global_shader_parameter_set("zone_rect", Vector4(city.origin, city.origin, city.extent, city.extent))

	player = Player.new()
	player.name = "Player"
	player.brush_tex = brush
	player.paint_tex = city.paint_tex
	player.fine_tex = city.fine_tex
	player.position = city.spawn
	if _arg_pos != Vector2.INF:
		player.position = Vector3(_arg_pos.x, 0.05, _arg_pos.y)
	add_child(player)

	cam = IsoCamera.new()
	cam.name = "IsoCamera"
	add_child(cam)
	cam.target = player
	cam.current = true
	cam.set_zoom(_arg_zoom)
	cam.snap()
	player.cam_basis = cam.global_transform.basis

	# v3: a soft key light on the player (what you can use is lit, scenery dark).
	var pl := OmniLight3D.new()
	pl.name = "PlayerKey"
	pl.position = Vector3(0.6, 2.4, 0.8)
	pl.light_color = Color("#cfd8ff")
	pl.light_energy = 0.55
	pl.omni_range = 3.6
	pl.omni_attenuation = 1.6
	player.add_child(pl)

	side_cam = Camera3D.new()
	side_cam.name = "SideCamera"
	side_cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	side_cam.fov = SIDE_FOV
	side_cam.near = 0.3
	side_cam.far = 160.0
	add_child(side_cam)
	for i in 5:
		var lamp := OmniLight3D.new()
		lamp.name = "SideLamp_%d" % i
		lamp.omni_range = 8.0
		lamp.omni_attenuation = 1.2
		lamp.light_energy = 1.5
		lamp.visible = false
		add_child(lamp)
		_side_lamps.append(lamp)

	_setup_zones()
	_setup_layers()
	_setup_music()
	_apply()


# ---------------------------------------------------------------- setup

func _tex_opt(path: String) -> Texture2D:
	if not FileAccess.file_exists(path) and not ResourceLoader.exists(path):
		push_warning("v3 texture missing (v2 look used): " + path)
		return null
	return _tex(path, null)


func _setup_zones() -> void:
	# v3: tall-building zones as Area3D. See-through (circle cutaway, small
	# occluder fade, player silhouette, rain clear circle) and the side view
	# are only on inside these.
	var root := Node3D.new()
	root.name = "TallZones"
	add_child(root)
	for i in city.tall_zones.size():
		var bx: AABB = city.tall_zones[i]
		var a := Area3D.new()
		a.name = "TallZone_%d" % i
		a.monitorable = false
		a.collision_mask = 1
		a.position = bx.get_center()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = bx.size
		cs.shape = sh
		a.add_child(cs)
		root.add_child(a)
		a.body_entered.connect(_on_tall.bind(1))
		a.body_exited.connect(_on_tall.bind(-1))


func _on_tall(body: Node3D, step: int) -> void:
	if body == player:
		_tall_count = maxi(0, _tall_count + step)


func _tex(path: String, fallback: Texture2D) -> Texture2D:
	if ResourceLoader.exists(path):
		var t := load(path) as Texture2D
		if t:
			return t
	# Not imported yet (fresh checkout without the editor): load the PNG raw.
	var img := Image.load_from_file(ProjectSettings.globalize_path(path))
	if img == null or img.is_empty():
		push_warning("missing texture " + path)
		return fallback
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _add_action(action: String, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for k in keys:
		var e := InputEventKey.new()
		e.physical_keycode = k
		InputMap.action_add_event(action, e)


func _setup_input() -> void:
	_add_action("move_up", [KEY_W, KEY_UP])
	_add_action("move_down", [KEY_S, KEY_DOWN])
	_add_action("move_left", [KEY_A, KEY_LEFT])
	_add_action("move_right", [KEY_D, KEY_RIGHT])
	_add_action("run", [KEY_SHIFT])
	_add_action("interact", [KEY_E])
	_add_action("toggle_map", [KEY_TAB, KEY_M])
	_add_action("toggle_rain", [KEY_R])
	_add_action("toggle_zoom", [KEY_Z])
	_add_action("toggle_flicker", [KEY_F])
	_add_action("toggle_time", [KEY_T])
	_add_action("toggle_mood", [KEY_N])
	_add_action("toggle_hud", [KEY_H])
	_add_action("toggle_side", [KEY_V])
	_add_action("skip", [KEY_SPACE])
	_add_action("screenshot", [KEY_F12])
	_add_action("quit", [KEY_ESCAPE])


func _read_args() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			_shot_path = a.substr(7)
		elif a.begins_with("--frames="):
			_shot_frames = int(a.substr(9))
		elif a == "--tod=dusk":
			dusk = true
		elif a == "--mood=broken":
			saved = false
		elif a.begins_with("--rain="):
			rain_mode = clampi(int(a.substr(7)), 0, 2)
		elif a.begins_with("--pos="):
			var p := a.substr(6).split(",")
			_arg_pos = Vector2(float(p[0]), float(p[1]))
		elif a.begins_with("--zoom="):
			_arg_zoom = int(a.substr(7))
		elif a.begins_with("--enter="):
			_arg_enter = a.substr(8)
		elif a.begins_with("--enteranim="):
			_arg_enter_anim = a.substr(12)
		elif a == "--map":
			_arg_map = true
		elif a == "--flicker=0":
			reduce_flicker = false
		elif a == "--side":
			_arg_side = true
		elif a == "--v2look":
			_v2_look = true


func _make_brush() -> Texture2D:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.01
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = 5
	n.domain_warp_enabled = true
	n.domain_warp_amplitude = 25.0
	var t := NoiseTexture2D.new()
	t.width = 512
	t.height = 512
	t.seamless = true
	t.noise = n
	return t


func _setup_env() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_BG
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_normalized = false
	env.glow_intensity = 0.55
	env.glow_strength = 1.0
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.2
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	# v3b: tight glow (small levels only) so neon keeps a crisp core and a
	# soft halo, with no wide color bleed.
	env.set_glow_level(1, 0.8)
	env.set_glow_level(2, 0.55)
	env.set_glow_level(3, 0.18)
	env.set_glow_level(4, 0.0)
	env.set_glow_level(5, 0.0)
	env.fog_enabled = true
	env.fog_sky_affect = 1.0
	env.fog_height = 2.5
	env.fog_height_density = 0.06
	env.ssr_enabled = true
	env.ssr_max_steps = 64
	env.ssr_depth_tolerance = 0.6
	env.ssao_enabled = true
	env.ssao_radius = 1.6
	env.ssao_intensity = 2.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	moon = DirectionalLight3D.new()
	moon.name = "Moon"
	moon.shadow_enabled = true
	moon.shadow_bias = 0.4
	moon.shadow_normal_bias = 3.0
	moon.shadow_blur = 2.0
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	moon.directional_shadow_max_distance = 140.0
	moon.rotation_degrees = Vector3(-38.0, 20.0, 0.0)
	add_child(moon)


func _setup_layers() -> void:
	var post_layer := CanvasLayer.new()
	post_layer.layer = 1
	add_child(post_layer)
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	post_mat = ShaderMaterial.new()
	post_mat.shader = preload("res://shaders/post.gdshader")
	rect.material = post_mat
	post_layer.add_child(rect)

	var rain_layer := CanvasLayer.new()
	rain_layer.layer = 2
	add_child(rain_layer)
	var rr := ColorRect.new()
	rr.set_anchors_preset(Control.PRESET_FULL_RECT)
	rr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rain_mat = ShaderMaterial.new()
	rain_mat.shader = preload("res://shaders/rain.gdshader")
	rr.material = rain_mat
	rain_layer.add_child(rr)

	var hud_layer := CanvasLayer.new()
	hud_layer.layer = 3
	add_child(hud_layer)
	hud = Label.new()
	hud.position = Vector2(18, 14)
	_style_label(hud, 15)
	hud_layer.add_child(hud)
	prompt = Label.new()
	_style_label(prompt, 18)
	prompt.visible = false
	hud_layer.add_child(prompt)
	side_hint = Label.new()
	_style_label(side_hint, 20)
	side_hint.text = "V  Side view"
	side_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	side_hint.anchor_left = 0.5
	side_hint.anchor_right = 0.5
	side_hint.anchor_top = 1.0
	side_hint.anchor_bottom = 1.0
	side_hint.offset_left = -160
	side_hint.offset_right = 160
	side_hint.offset_top = -64
	side_hint.offset_bottom = -30
	side_hint.modulate.a = 0.0
	hud_layer.add_child(side_hint)

	minimap = MapView.new()
	minimap.city = city
	minimap.player = player
	minimap.cam_basis = cam.global_transform.basis
	minimap.clip_contents = true
	minimap.anchor_left = 1.0
	minimap.anchor_right = 1.0
	minimap.offset_left = -250
	minimap.offset_right = -18
	minimap.offset_top = 18
	minimap.offset_bottom = 250
	hud_layer.add_child(minimap)
	fullmap = MapView.new()
	fullmap.city = city
	fullmap.player = player
	fullmap.cam_basis = cam.global_transform.basis
	fullmap.full = true
	fullmap.set_anchors_preset(Control.PRESET_FULL_RECT)
	fullmap.visible = false
	hud_layer.add_child(fullmap)

	var fade_layer := CanvasLayer.new()
	fade_layer.layer = 4
	add_child(fade_layer)
	fade = ColorRect.new()
	fade.color = Color(0.02, 0.02, 0.06, 0.0)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_layer.add_child(fade)
	if _shot_path != "":
		hud.visible = false


func _style_label(l: Label, sz: int) -> void:
	l.add_theme_color_override("font_color", Color("#E8ECF5"))
	l.add_theme_color_override("font_shadow_color", Color("#0B0E24"))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
	l.add_theme_font_size_override("font_size", sz)


func _setup_music() -> void:
	var music := Node.new()
	music.name = "Music"
	add_child(music)
	music_floor = AudioStreamPlayer.new()
	music_floor.name = "Floor1_Theme"
	music.add_child(music_floor)
	music_district = AudioStreamPlayer.new()
	music_district.name = "District_NeonMarket"
	music.add_child(music_district)
	for p in [music_floor, music_district]:
		p.set_meta("todo", "assign an AudioStream; volume follows mood and time of day")


# ---------------------------------------------------------------- state

func _hash(x: float) -> float:
	var v := sin(x * 127.1 + 11.3) * 43758.5453
	return v - floor(v)


func _apply() -> void:
	RenderingServer.global_shader_parameter_set("mood", mood_v)
	var neon := lerpf(1.0, 0.55, dusk_v)
	RenderingServer.global_shader_parameter_set("neon_level", neon)
	RenderingServer.global_shader_parameter_set("reduce_flicker", 1.0 if reduce_flicker else 0.0)
	RenderingServer.global_shader_parameter_set("rain_amount", 0.0 if inside != "" else RAIN_AMOUNT[rain_mode])
	# v3: see-through only in tall-building zones, blended by see_v.
	RenderingServer.global_shader_parameter_set("cut_radius", 2.6 * see_v)
	RenderingServer.global_shader_parameter_set("see_amt", see_v)
	var blk := _focus_v * _black

	# v3: darker scenery (plan doc: ~70 % of the frame near-black; light from
	# windows, signs, lamps). Small rooms: outside goes pure black.
	env.background_color = NIGHT_BG.lerp(DUSK_BG, dusk_v).lerp(Color.BLACK, maxf(blk, 0.35))
	env.ambient_light_color = NIGHT_AMB.lerp(DUSK_AMB, dusk_v)
	env.ambient_light_energy = lerpf(0.26, 0.6, dusk_v) * lerpf(0.8, 1.0, mood_v)
	env.fog_light_color = NIGHT_FOG.lerp(DUSK_FOG, dusk_v)
	env.fog_density = lerpf(0.004, 0.0006, mood_v) * lerpf(1.0, 1.3, dusk_v) * (1.0 - blk)
	env.fog_height_density = lerpf(0.2, 0.06, mood_v) * (1.0 - blk)
	env.glow_intensity = lerpf(0.35, 0.55, mood_v)

	moon.light_color = NIGHT_MOON.lerp(DUSK_MOON, dusk_v)
	moon.light_energy = lerpf(0.16, 0.6, dusk_v) * lerpf(0.7, 1.0, mood_v) * (1.0 - blk)
	moon.rotation_degrees.x = lerpf(-38.0, -16.0, dusk_v)

	var alive_ratio := lerpf(0.2, 1.0, mood_v)
	for l in city.neon_lights:
		var alive := 1.0 if _hash(float(l.get_meta("seed")) * 3.3 + 1.0) < alive_ratio else 0.0
		l.light_energy = float(l.get_meta("base")) * neon * alive

	if side_on:
		env.ambient_light_energy *= 2.2
	post_mat.set_shader_parameter("dusk", dusk_v * 0.6)
	post_mat.set_shader_parameter("black_out", blk)
	rain_mat.set_shader_parameter("amount", 0.0 if inside != "" else RAIN_AMOUNT[rain_mode])
	rain_mat.set_shader_parameter("clear_radius", 0.2 * see_v)
	music_floor.volume_db = lerpf(-14.0, -8.0, mood_v) - dusk_v * 3.0
	music_district.volume_db = lerpf(-30.0, -6.0, mood_v) - dusk_v * 4.0

	hud.text = "FLOOR 1  -  NEON MARKET  (prototype v3)\n" \
		+ "WASD / arrows: walk    Shift: run    E: enter / leave\n" \
		+ "V: side view (tall-building streets only) [%s]    Space: skip door animation\n" % ("ON" if side_on else "OFF") \
		+ "Z: zoom [%s]    Tab / M: map    R: rain [%s]\n" % [cam.zoom_name().to_upper(), RAIN_NAMES[rain_mode]] \
		+ "F: reduce flicker [%s]    T: time [%s]    N: mood [%s]\n" % ["ON" if reduce_flicker else "OFF", "DUSK" if dusk else "NIGHT", "SAVED" if saved else "BROKEN"] \
		+ "F12: screenshot    H: hide this    Esc: quit"


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_time"):
		dusk = not dusk
	elif event.is_action_pressed("toggle_mood"):
		saved = not saved
	elif event.is_action_pressed("toggle_rain"):
		rain_mode = (rain_mode + 1) % 3
	elif event.is_action_pressed("toggle_flicker"):
		reduce_flicker = not reduce_flicker
	elif event.is_action_pressed("toggle_zoom"):
		if inside == "" and not side_on:
			cam.cycle_zoom()
	elif event.is_action_pressed("toggle_side"):
		_set_side(not side_on)
	elif event.is_action_pressed("toggle_map"):
		fullmap.visible = not fullmap.visible
		minimap.visible = not fullmap.visible
	elif _anim_tw != null and (event.is_action_pressed("interact") or event.is_action_pressed("skip")):
		_skip_anim()
	elif event.is_action_pressed("interact"):
		_interact()
	elif event.is_action_pressed("toggle_hud"):
		hud.visible = not hud.visible
	elif event.is_action_pressed("screenshot"):
		var p := "user://shot_%d.png" % Time.get_ticks_msec()
		get_viewport().get_texture().get_image().save_png(p)
		print("Saved ", ProjectSettings.globalize_path(p))
	elif event.is_action_pressed("quit"):
		get_tree().quit()



# ---------------------------------------------------------------- places

func _nearest_place() -> Dictionary:
	if inside != "":
		var d: Dictionary = city.interiors[inside]
		if player.global_position.distance_to(d["door_in"]) < 1.3:
			return {"id": inside, "name": "street", "leave": true}
		return {}
	for p in city.places:
		if player.global_position.distance_to(p["door"]) < 1.7:
			return p
	return {}


func _interact() -> void:
	if _busy or fullmap.visible:
		return
	var p := _nearest_place()
	if p.is_empty():
		return
	if inside != "":
		_start_leave()
	else:
		_start_enter(p["id"])


# ---------------------------------------------------------------- v3b entry animation
# Enter: camera glides in until the building front fills the screen (0.8 s),
# the door swings open (0.45 s), fade to black (0.25 s), the room is shown
# full screen (fade in 0.3 s) and the door closes behind (0.35 s). About 2.1 s.
# Leave is the reverse. Space / E / Esc skip to the end.

var _anim_tw: Tween = null


func _front_fit(id: String) -> Array:
	var d: Dictionary = city.interiors[id]
	var f: Rect2 = (d["foot"] as Rect2).grow(0.8)
	var h := minf(float(d["bldg_h"]), 9.0) + 0.6
	var pts := []
	for cx in [f.position.x, f.end.x]:
		for cz in [f.position.y, f.end.y]:
			for cy in [0.0, h]:
				pts.append(Vector3(cx, cy, cz))
	var vs := get_viewport().get_visible_rect().size
	return cam.fit_points(pts, vs.x / vs.y, 1.02)


func _door(id: String, open: bool, t: float) -> void:
	if not city.doors.has(id):
		return
	var dd: Dictionary = city.doors[id]
	var to: float = dd["open"] if open else 0.0
	_anim_tw.tween_property(dd["pivot"], "rotation:y", to, t).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _start_enter(id: String) -> void:
	if side_on:
		_set_side(false)
	_busy = true
	player.frozen = true
	var fit := _front_fit(id)
	cam.set_interior(true, fit[0], false, fit[1])
	_anim_tw = create_tween()
	_anim_tw.tween_interval(0.8)
	_door(id, true, 0.45)
	_anim_tw.tween_property(fade, "color:a", 1.0, 0.25)
	_anim_tw.tween_callback(_enter.bind(id, true))
	_anim_tw.tween_property(fade, "color:a", 0.0, 0.3)
	_door(id, false, 0.35)
	_anim_tw.tween_callback(_anim_done)


func _start_leave() -> void:
	var id := inside
	_busy = true
	player.frozen = true
	_anim_tw = create_tween()
	_anim_tw.tween_property(fade, "color:a", 1.0, 0.25)
	_anim_tw.tween_callback(func():
		_leave(true)
		if city.doors.has(id):
			city.doors[id]["pivot"].rotation.y = city.doors[id]["open"]
		var fit := _front_fit(id)
		cam.set_interior(true, fit[0], true, fit[1]))
	_anim_tw.tween_property(fade, "color:a", 0.0, 0.3)
	_door(id, false, 0.4)
	_anim_tw.tween_callback(func(): cam.set_interior(false))
	_anim_tw.tween_interval(0.6)
	_anim_tw.tween_callback(_anim_done)


func _anim_done() -> void:
	_busy = false
	player.frozen = false
	fade.color.a = 0.0
	_anim_tw = null
	# The street door panel would stand in front of the full-screen room
	# (front walls are cut low), so hide it once it has closed behind us.
	if inside != "" and city.doors.has(inside):
		city.doors[inside]["pivot"].visible = false


func _skip_anim() -> void:
	if _anim_tw and _anim_tw.is_valid():
		_anim_tw.custom_step(30.0)   # runs every remaining step + callback now


func _set_place_visible(id: String, in_room: bool) -> void:
	# Inside: building shell (walls, upper floors, roof) hides, room shows.
	var d: Dictionary = city.interiors[id]
	(d["bldg"] as Node3D).visible = not in_room
	(d["bldg_body"] as StaticBody3D).collision_layer = 0 if in_room else 1
	(d["room"] as Node3D).visible = in_room
	(d["room_body"] as StaticBody3D).collision_layer = 1 if in_room else 0
	if city.doors.has(id):
		# During the entry animation the door stays until it has closed
		# behind us (_anim_done hides it).
		city.doors[id]["pivot"].visible = not in_room or _anim_tw != null


func _room_fit(id: String) -> Array:
	# v3: frame the whole room (floor to wall tops) on the full screen.
	var d: Dictionary = city.interiors[id]
	var r: Rect2 = d["rect"].grow(0.25)
	var pts := []
	for cx in [r.position.x, r.end.x]:
		for cz in [r.position.y, r.end.y]:
			for cy in [0.0, float(d["wall_h"])]:
				pts.append(Vector3(cx, cy, cz))
	var vs := get_viewport().get_visible_rect().size
	return cam.fit_points(pts, vs.x / vs.y, 1.04)


func _enter(id: String, instant := false) -> void:
	if side_on:
		_set_side(false)
	inside = id
	var d: Dictionary = city.interiors[id]
	_set_place_visible(id, true)
	player.global_position = d["spawn"]
	player.velocity = Vector3.ZERO
	var r: Rect2 = d["rect"]
	_black = 1.0 if d["kind"] == CityGen.ROOM_SMALL else 0.0
	RenderingServer.global_shader_parameter_set("focus_black", _black)
	RenderingServer.global_shader_parameter_set("focus_box", Vector4(r.get_center().x, r.get_center().y, r.size.x * 0.5 + 0.35, r.size.y * 0.5 + 0.35))
	RenderingServer.global_shader_parameter_set("focus_tint", d["tint"])
	var fit := _room_fit(id)
	cam.set_interior(true, fit[0], instant, fit[1])
	minimap.inside_name = d["name"]
	fullmap.inside_name = d["name"]
	minimap.street_pos = d["door_out"]
	fullmap.street_pos = d["door_out"]
	_tween_focus(1.0, instant)


func _leave(instant := false) -> void:
	var d: Dictionary = city.interiors[inside]
	_set_place_visible(inside, false)
	player.global_position = d["door_out"]
	player.velocity = Vector3.ZERO
	inside = ""
	cam.set_interior(false)
	minimap.inside_name = ""
	fullmap.inside_name = ""
	_tween_focus(0.0, instant)


func _tween_focus(to: float, instant: bool) -> void:
	if instant:
		_focus_v = to
		return
	_busy = true
	var tw := create_tween()
	tw.tween_property(self, "_focus_v", to, 0.8).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func(): _busy = false)


func _update_prompt() -> void:
	var p := _nearest_place()
	if p.is_empty() or _busy or fullmap.visible:
		prompt.visible = false
		return
	var txt: String = "E  Leave to the street" if p.has("leave") else "E  Enter %s" % p["name"]
	prompt.text = txt
	var sp := get_viewport().get_camera_3d().unproject_position(player.global_position + Vector3(0, 2.4, 0))
	prompt.position = sp - Vector2(prompt.size.x * 0.5, 20)
	prompt.visible = true


# ---------------------------------------------------------------- view

func _update_focus() -> void:
	RenderingServer.global_shader_parameter_set("focus_on", _focus_v)
	post_mat.set_shader_parameter("focus_amt", _focus_v * (1.0 - _black))   # blur only for important places
	if inside == "" and _focus_v <= 0.0:
		return
	# Room rectangle on screen, for the post blur outside it.
	var id := inside if inside != "" else _last_inside
	if id == "":
		return
	_last_inside = id
	var r: Rect2 = city.interiors[id]["rect"]
	var vs := get_viewport().get_visible_rect().size
	var mn := Vector2(1e9, 1e9)
	var mx := Vector2(-1e9, -1e9)
	for cx in [r.position.x, r.end.x]:
		for cz in [r.position.y, r.end.y]:
			for cy in [0.0, 3.2]:
				var s := cam.unproject_position(Vector3(cx, cy, cz)) / vs
				mn = mn.min(s)
				mx = mx.max(s)
	post_mat.set_shader_parameter("focus_rect", Vector4(mn.x - 0.01, mn.y - 0.01, mx.x + 0.01, mx.y + 0.01))


func in_tall_zone() -> bool:
	return _tall_count > 0


func _street_at(p: Vector3) -> Array:
	# Nearest street line to p: [along_x, line coordinate].
	var o := city.origin
	var best_x := INF
	var best_z := INF
	var sx := 0.0
	var sz := 0.0
	for k in city.blocks + 1:
		var s := o + city.street_width * 0.5 + k * city.pitch
		if absf(p.z - s) < best_z:
			best_z = absf(p.z - s)
			sz = s
		if absf(p.x - s) < best_x:
			best_x = absf(p.x - s)
			sx = s
	return [true, sz] if best_z <= best_x else [false, sx]


func _set_side(on: bool) -> void:
	# v3: side view, only in tall-building zones and on the street.
	if on and (inside != "" or not in_tall_zone() or _busy):
		return
	side_on = on
	if on:
		# See-through (cutout, silhouette, rain clear circle) off at once in
		# side view; it blends back in only in iso view inside a tall zone.
		see_v = 0.0
		_apply()
	if not on:
		RenderingServer.global_shader_parameter_set("side_clip", Vector4.ZERO)
		for lamp in _side_lamps:
			lamp.visible = false
	if _side_scene:
		_side_scene.queue_free()
		_side_scene = null
		player.frozen = false
	if on and ResourceLoader.exists(SIDE_VIEW_SCENE):
		# Swap-in hook: the painted side-view scene replaces the side camera.
		var layer := CanvasLayer.new()
		layer.layer = 3
		layer.add_child((load(SIDE_VIEW_SCENE) as PackedScene).instantiate())
		add_child(layer)
		_side_scene = layer
		player.frozen = true
		return
	if on:
		var st := _street_at(player.global_position)
		_side_along_x = st[0]
		_side_s = st[1]
		var yaw := deg_to_rad(SIDE_YAW) + (0.0 if _side_along_x else PI * 0.5)
		side_cam.basis = Basis.from_euler(Vector3(deg_to_rad(SIDE_PITCH), yaw, 0.0))
		_update_side_cam(true)
		side_cam.current = true
		player.cam_basis = side_cam.global_transform.basis
	else:
		cam.current = true
		player.cam_basis = cam.global_transform.basis


func _update_side_cam(instant := false) -> void:
	var p := player.global_position
	var aim := Vector3(p.x, 3.6, _side_s - 1.5) if _side_along_x else Vector3(_side_s - 1.5, 3.6, p.z)
	var want := aim + side_cam.basis.z * SIDE_DIST
	side_cam.position = want if instant else side_cam.position.lerp(want, 1.0 - exp(-5.0 * get_process_delta_time()))
	var axis := Vector2(0, 1) if _side_along_x else Vector2(1, 0)
	RenderingServer.global_shader_parameter_set("side_clip", Vector4(axis.x, axis.y, _side_s + SIDE_CLIP, 1.0))
	# Street lamps sit on a fixed world grid and are reused as the player walks.
	var first := int(round((p.x if _side_along_x else p.z) / SIDE_LAMP_STEP)) - 2
	for n in _side_lamps.size():
		var idx := first + n
		var s := idx * SIDE_LAMP_STEP
		var lamp := _side_lamps[n]
		lamp.position = Vector3(s, 2.8, _side_s - 0.8) if _side_along_x else Vector3(_side_s - 0.8, 2.8, s)
		lamp.light_color = [Color("#FF2E9A"), Color("#2EE6F0"), Color("#FFB45C")][posmod(idx, 3)]
		lamp.visible = true


func _process(delta: float) -> void:
	var k := 1.0 - exp(-3.0 * delta)
	mood_v = lerpf(mood_v, 1.0 if saved else 0.0, k)
	dusk_v = lerpf(dusk_v, 1.0 if dusk else 0.0, k)
	# v3: see-through blends in / out (about 0.7 s) only in tall zones.
	var see_t := 1.0 if (in_tall_zone() and inside == "" and not side_on and _anim_tw == null) else 0.0
	see_v = move_toward(see_v, see_t, delta * 1.4)
	if side_on and not in_tall_zone():
		_set_side(false)
	if side_on and _side_scene == null:
		_update_side_cam()
	var hint_t := 1.0 if (in_tall_zone() and inside == "" and not fullmap.visible and _anim_tw == null) else 0.0
	side_hint.text = "V  Back to iso view" if side_on else "V  Side view"
	side_hint.modulate.a = move_toward(side_hint.modulate.a, hint_t, delta * 3.0)
	_apply()
	_update_focus()
	_update_prompt()
	if inside != "" and not _busy:
		# Walked out through the door gap.
		var d: Dictionary = city.interiors[inside]
		var r: Rect2 = d["rect"]
		var pp := player.global_position
		if pp.x > r.end.x + 0.5 or pp.z > r.end.y + 0.5:
			_start_leave()
	var vs := get_viewport().get_visible_rect().size
	var sp := get_viewport().get_camera_3d().unproject_position(player.global_position + Vector3(0, 1.0, 0))
	rain_mat.set_shader_parameter("player_uv", sp / vs)
	if city.holo:
		var t := Time.get_ticks_msec() / 1000.0
		var base := Vector3(0, 19.0, 0)
		city.holo.position = base + Vector3(cos(t * 0.2) * 7.0, sin(t * 0.5) * 0.5, sin(t * 0.2) * 7.0)
		city.holo.rotation.y = -t * 0.2
	_frames += 1
	if _frames == 5:
		if _arg_enter != "" and city.interiors.has(_arg_enter):
			_enter(_arg_enter, true)
		if _arg_enter_anim != "" and city.interiors.has(_arg_enter_anim):
			_start_enter(_arg_enter_anim)
			print("enter anim started: ", _arg_enter_anim)
		if _arg_map:
			fullmap.visible = true
			minimap.visible = false
	if _frames == 12:
		print("tall zone at start: ", in_tall_zone(), " pos ", player.global_position)
		if _arg_side:
			_set_side(true)
			print("side view: ", side_on)
	if _shot_path != "" and _frames == _shot_frames:
		var img := get_viewport().get_texture().get_image()
		var err := img.save_png(_shot_path)
		print("SHOT ", _shot_path, " err=", err)
		get_tree().quit()
