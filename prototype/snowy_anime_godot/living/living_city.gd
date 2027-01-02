extends Node3D
## Rust Brooklyn, alive: painted city + hero + people + cars + snow. Contract: contracts/living_city_slice_v1.md
## Play:   godot --path . living/living_city.tscn
## Checks: -- --shots=<folder>   scripted pictures      -- --tour=60   scripted walk, prints FPS, quits
##         -- --people=0.6       fewer people            -- --paint=<res folder>  other painting
const CitySim := preload("res://living/city_sim.gd")
const Traffic := preload("res://living/sky_traffic.gd")
const Mgr := preload("res://living/sim/real_city/rc_manager.gd")
const Npc := preload("res://living/sim/real_city/rc_npc.gd")
const Hero := preload("res://living/hero.gd")
const Outfit := preload("res://living/outfit.gd")
const Veh := preload("res://living/vehicles.gd")
const Mats := preload("res://living/mats.gd")
const Paint := preload("res://living/paint.gd")
const Fly := preload("res://living/fly.gd")
const Duel := preload("res://living/duel.gd")
const Sound := preload("res://living/sound.gd")
const Play := preload("res://living/play.gd")
const Heaters := preload("res://living/heaters.gd")
const Menu := preload("res://living/menu.gd")
const Ui := preload("res://living/ui.gd")
const Shots := preload("res://living/shots.gd")
const Story := preload("res://living/story.gd")
const Still := preload("res://living/still.gd")
const Controls := preload("res://living/controls.gd")
const RoomKeys := preload("res://living/room_keys.gd")
const Missions := preload("res://living/missions.gd")
const Roam := preload("res://living/roam.gd")
const Feel := preload("res://living/feel.gd")
const Rooms := preload("res://living/rooms.gd")
const Talk := preload("res://living/talk.gd")
const HINT := "WASD walk    Shift run    Space vault    E use    C call car    Tab goal    L light    M sound    F full screen    Esc menu"
const VIEW := 20.0
const VIEW_RUN := 23.5
const MAX_W := 57.0                 # metres of width the loaded 3x2 cells always cover

var args := {}
var city
var traffic
var mgr
var player                           # rc_npc.gd reads this name
var paint
var ocean
var fly                              # the flying car (contract sky_lane_flight_v1)
var duel                             # the Coat-cutter and the street fight (contract city_villains_v1)
var sound                            # contract city_sound_v1
var play                             # Heat, chains, save (contract city_play_v1)
var heaters                          # street heaters and warm districts (contract heaters_v1)
var menu                             # start screen, settings, pause (contract start_menu_v1)
var ui                               # goal, prompts, lines, gifts (contract opening_v1)
var shots                            # the painted moments
var story                            # the first two minutes
var keys                             # which key does what (contract controls_v1)
var still                            # before them: the day they met
var missions                         # the three jobs (contract missions_v1)
var roam                             # shards, street moments, paints (contract roam_v1)
var feel                             # landings, breath, Moth's remarks (contract feel_v1)
var rooms                            # ink rooms with the true view outside (contract rooms_ink_v1)
var talk                             # what people in the street say (contract street_talk_v1)
var title := false                   # the start screen is up: nobody plays, the city waits
var cam: Camera3D
var front_vp: SubViewport
var front_cam: Camera3D
var world_mat: ShaderMaterial
var toon: ShaderMaterial
var front_mat: ShaderMaterial
var mark_mat: ShaderMaterial
var snow_mat: ShaderMaterial
var prints: MultiMesh
var print_i := 0
var shadows: MultiMesh
var spray: CPUParticles3D
var snow_rect: ColorRect
var prompt: Label
var hint: Label
var room_view: RoomView
var room_vp: SubViewport
var room_rig
var room_last := Vector2.ZERO
var in_room := false
var room_pace := 0.0
var near_door = null
var near_car = null
var door_now: Dictionary
var ready_done := false
var moth: Node3D                      # the hero's lamp drone, also the moving light
var moth_wings: Array[MeshInstance3D] = []
var light := 1.0                      # 0 = old flat light, 1 = volume light (key L)
var view := VIEW
var look := Vector3.ZERO
var hole := 0.0
var clock := 0.0
var fps_t := 0.0
var fps_n := 0
var fps_low := 999.0

func _log(d: Dictionary) -> void:
	print(JSON.stringify(d))

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var cover := CanvasLayer.new()
	cover.layer = 20
	add_child(cover)
	var black := ColorRect.new()
	black.color = Color(0.02, 0.03, 0.07)
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	cover.add_child(black)
	if _with_menu():
		cover.add_child(Menu.picture())      # the tower is there at once, while the city loads
	await get_tree().process_frame
	await get_tree().process_frame
	paint = Paint.new()
	paint.setup(args.get("paint", ""))
	paint.whole_start()
	_materials()
	var t0 := Time.get_ticks_msec()
	city = CitySim.new()
	city.people_scale = float(args.get("people", 1.0))
	city.name = "City"
	add_child(city)
	city.build()
	await city.wait_sync()
	city.setup_data()
	var merged: Dictionary = city.merge_for_paint(world_mat, toon, front_mat)
	_log({"stage": "city", "ms": Time.get_ticks_msec() - t0, "merged": merged, "doors": CityWorld.doors.size()})
	for c in city.get_children():
		if c is Light3D or c is WorldEnvironment:
			c.queue_free()
	await get_tree().physics_frame      # the new bodies must be known before lanes are measured
	await get_tree().physics_frame
	traffic = Traffic.new()
	add_child(traffic)
	traffic.setup(city)
	traffic.target_cars = int(args.get("cars", 46))
	traffic.populate_initial()
	_log({"stage": "cars", "count": traffic.cars.size()})
	keys = Controls.new()
	add_child(keys)
	keys.setup(self)
	player = Hero.new()
	player.keys = keys
	add_child(player)
	player.setup(city, traffic, toon)
	player.rig.mesh.set_instance_shader_parameter("star", 1.0)
	mgr = Mgr.new()
	add_child(mgr)
	mgr.hour = 20.0
	mgr.day_seconds = 7200.0           # it stays evening for a long play
	mgr.setup(city, traffic, null)
	_dress()
	_log({"stage": "people", "count": mgr.npcs.size(), "by_district": mgr.district_counts()})
	_camera_nodes()
	_marks()
	_steam()
	_moth()
	moth.scale = Vector3.ONE * 1.35
	light = float(args.get("light", 1.0))
	_ui()
	for d in CityWorld.doors:
		if d["room"] == "00_references/master_style_boys_workshop.jpg":
			door_now = d
			break
	player.position = Vector3(door_now["pos"].x, 0.15, door_now["pos"].y)
	player.spawn = player.position
	player.footstep.connect(_footstep)
	player.sliding.connect(_slide)
	look = player.position
	fly = Fly.new()
	add_child(fly)
	fly.setup(self)
	await fly.bake_paint()
	ocean = preload("res://living/ocean.gd").new()
	add_child(ocean)
	ocean.setup(paint, toon)
	sound = Sound.new()
	add_child(sound)
	sound.setup(self)
	duel = Duel.new()
	add_child(duel)
	duel.setup(self)
	play = Play.new()
	add_child(play)
	play.setup(self)
	heaters = Heaters.new()
	add_child(heaters)
	heaters.setup(self)
	shots = Shots.new()
	add_child(shots)
	shots.setup(self)
	ui = Ui.new()
	add_child(ui)
	ui.setup(self)
	menu = Menu.new()
	add_child(menu)
	menu.setup(self)
	rooms = Rooms.new()
	add_child(rooms)
	rooms.setup(self)
	story = Story.new()
	add_child(story)
	story.setup(self)
	still = Still.new()
	add_child(still)
	still.setup(self)
	missions = Missions.new()
	add_child(missions)
	missions.setup(self)
	roam = Roam.new()
	add_child(roam)
	roam.setup(self)
	feel = Feel.new()
	add_child(feel)
	feel.setup(self)
	talk = Talk.new()
	add_child(talk)
	talk.setup(self)
	Engine.max_physics_steps_per_frame = 4
	ready_done = true
	_view_update(0.0)
	if _with_menu():
		menu.start_screen()
	await get_tree().process_frame
	await get_tree().process_frame
	cover.queue_free()
	if title:
		if args.has("still"):
			menu.begin(false)
		return
	if args.has("flyshots") or args.has("flytour"):
		var fc = load("res://living/fly_check.gd").new()
		add_child(fc)
		fc.run(self)
	elif args.has("fly"):
		fly.start_on_dock()
	elif args.has("shots") or args.has("tour"):
		var chk = load("res://living/check.gd").new()
		add_child(chk)
		chk.run(self)
	elif args.has("duelcheck"):
		var dc = load("res://living/duel_check.gd").new()
		add_child(dc)
		dc.run(self)
	elif args.has("fight"):            # straight to the Coat-cutter: -- --fight --save=test_fight
		player.position = duel.at + duel.PLACE.out * 5.0 + Vector3(0, 0.1, 0)
		look = player.position
	elif args.has("film"):
		var flm = load("res://living/film.gd").new()
		add_child(flm)
		flm.run(self)
	else:
		_enter(door_now)               # the story starts in the boy's workshop

## the start screen belongs to a game somebody plays, not to checks, tests and the short ways in
func _with_menu() -> bool:
	for a in ["shots", "tour", "flyshots", "flytour", "duelcheck", "film", "fly", "fight"]:
		if args.has(a):
			return false
	return args.has("menu") or get_tree().current_scene == self

## out of whatever is going on and back home; the start screen covers it
func to_title() -> void:
	still.stop()
	story.stop()
	missions.stop()
	roam.stop()
	feel.stop()
	talk.stop()
	heaters.stop()
	if duel.active:
		duel._leave_fight()
	if in_room:
		room_view.visible = false
		_leave("")
	fly.coming = false
	var foot: Vector3 = fly.foot_spot("rust_brooklyn")
	fly._put(foot, fly._open_yaw(foot))
	fly.landed = true
	fly._view_street(player.clear_spot(Vector3(door_home()["pos"].x, 0.15, door_home()["pos"].y)))
	play.hud.visible = false
	hint.visible = false
	snow_rect.visible = false
	prompt.text = ""
	duel.line.text = ""
	fly.finder.visible = false
	get_viewport().disable_3d = true     # the painted tower covers everything

func from_title() -> void:
	get_viewport().disable_3d = false
	_view_update(0.0)
	_enter(door_home())                # the story starts in the boy's workshop
	story.begin()

func door_home() -> Dictionary:
	return duel.door_home

func new_game() -> void:
	missions.stop()
	play.restart()
	roam.restart()
	heaters.restart()
	duel.beaten = false
	duel.spared = 0
	mgr.hour = 20.0

func _materials() -> void:
	world_mat = ShaderMaterial.new()
	world_mat.shader = preload("res://living/world.gdshader")
	world_mat.set_shader_parameter("snow_lock", float(args.get("snow", 0.6)))
	toon = ShaderMaterial.new()
	toon.shader = preload("res://living/toon.gdshader")
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://living/ink.gdshader")
	toon.next_pass = ink
	front_mat = ShaderMaterial.new()
	front_mat.shader = preload("res://living/front.gdshader")
	front_mat.set_shader_parameter("cam_back", CityWorld.cam_basis().z)
	paint.add(world_mat)
	paint.add(toon)
	Mats.setup([world_mat, toon])
	Veh.mat = toon

func _dress() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 19
	for n in mgr.npcs:
		var female: bool = rng.randf() < 0.5
		n.rig.mesh.mesh = Outfit.person(false, rng.randi() % Outfit.LOOKS.size(), rng.randi() % Outfit.SKIN.size(), rng.randi() % Outfit.HAIR.size())
		if female:
			n.rig.model.scale *= Vector3(0.94, 0.96, 0.94)
		n.rig.mesh.material_override = toon
		n.proxy.material_override = toon
		n.proxy.mesh = null             # past 75 m, always off screen at this camera

func _camera_nodes() -> void:
	cam = Camera3D.new()
	add_child(cam)
	cam.cull_mask = 1
	cam.current = true
	get_viewport().scaling_3d_scale = float(args.get("scale3d", 1.0))
	get_viewport().msaa_3d = Viewport.MSAA_4X
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.02, 0.03, 0.08)
	e.glow_enabled = not args.has("noglow")
	e.glow_intensity = 0.55
	e.glow_bloom = 0.03
	e.glow_hdr_threshold = 0.82
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	cam.environment = e
	front_vp = SubViewport.new()
	front_vp.world_3d = get_world_3d()
	front_vp.use_hdr_2d = true
	front_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(front_vp)
	front_cam = Camera3D.new()
	front_cam.cull_mask = 1 << 9
	var e2 := Environment.new()
	e2.background_mode = Environment.BG_COLOR
	e2.background_color = Color.BLACK
	front_cam.environment = e2
	front_vp.add_child(front_cam)
	front_cam.current = true
	world_mat.set_shader_parameter("front", front_vp.get_texture())

func _mm(count: int, mesh: Mesh, mat: Material) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	for k in count:
		mm.set_instance_transform(k, Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -50, 0)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.custom_aabb = AABB(Vector3(-400, -60, -400), Vector3(800, 200, 800))
	add_child(mi)
	return mm

func _marks() -> void:
	mark_mat = ShaderMaterial.new()
	mark_mat.shader = preload("res://living/mark.gdshader")
	var q := PlaneMesh.new()
	q.size = Vector2.ONE
	prints = _mm(260, q, mark_mat)
	shadows = _mm(160, q, mark_mat)
	var glow := _mm(CityWorld.doors.size(), q, mark_mat)
	for k in CityWorld.doors.size():
		var p: Vector2 = CityWorld.doors[k]["pos"]
		glow.set_instance_transform(k, Transform3D(Basis().scaled(Vector3(3.4, 1, 3.4)), Vector3(p.x, 0.13, p.y)))
		glow.set_instance_custom_data(k, Color(2, 0, 0, 0))
	spray = CPUParticles3D.new()
	spray.emitting = false
	spray.amount = 46
	spray.lifetime = 0.5
	spray.local_coords = false
	spray.direction = Vector3.UP
	spray.spread = 40.0
	spray.initial_velocity_min = 1.5
	spray.initial_velocity_max = 3.6
	spray.gravity = Vector3(0, -9, 0)
	spray.scale_amount_min = 0.05
	spray.scale_amount_max = 0.14
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 6
	sm.rings = 3
	spray.mesh = sm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.80, 0.90, 1.0)
	spray.material_override = m
	add_child(spray)

func _moth() -> void:
	moth = Node3D.new()
	add_child(moth)
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 16
	ball.rings = 8
	var wing := PrismMesh.new()
	wing.size = Vector3(0.20, 0.42, 0.02)
	for part in [[ball, Vector3.ZERO, 0.20, Color(0.10, 0.11, 0.15)], [ball, Vector3(0, -0.02, 0.09), 0.13, Color(2.6, 1.25, 0.35)],
			[wing, Vector3(-0.13, 0.17, -0.04), 1.0, Color(0.34, 0.17, 0.07)], [wing, Vector3(0.13, 0.17, -0.04), 1.0, Color(0.34, 0.17, 0.07)]]:
		var mi := MeshInstance3D.new()
		mi.mesh = part[0]
		mi.position = part[1]
		mi.scale = Vector3.ONE * float(part[2])
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = part[3]
		mi.material_override = m
		moth.add_child(mi)
		if part[0] == wing:
			moth_wings.append(mi)

## Moth trails a walking hero and looks around when they stand still; never goes through a wall
func _moth_move(dt: float) -> void:
	moth.visible = not in_room and not fly.flying
	var hp: Vector3 = player.position
	var head := hp + Vector3(0, 1.7, 0)
	var going: float = clampf(player.vel.length() / 2.0, 0.0, 1.0)
	var a := clock * 0.9
	var idle := Vector3(cos(a) * 1.9, 0.35 + 0.35 * sin(clock * 1.7), sin(a) * 1.9)
	var trail: Vector3 = -player.vel.normalized() * 0.9 + Vector3(0, 0.55 + 0.12 * sin(clock * 5.0), 0)
	var want := head + idle.lerp(trail, going)
	var tell: Dictionary = {} if duel.active or heaters.busy or not moth.visible else (missions.guide(hp, dt) if missions.on != "" else _lead(hp, dt))
	if duel.active:
		want = duel.moth_spot()
	elif heaters.busy:
		want = heaters.now_lit["pos"] + heaters.now_lit["face"] * 0.5 + Vector3(0, 1.75, 0)
	elif not tell.is_empty():          # it floats on the side of the nearest dead heater and tugs that way
		var tug: Vector3 = tell["dir"] * (1.5 + 0.35 * tell["beat"])
		want = head + tug + (idle * Vector3(0.28, 1, 0.28)).lerp(Vector3(0, trail.y, 0), going)
	var q := PhysicsRayQueryParameters3D.create(head, want)
	q.exclude = [player.get_rid(), fly.body.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		want = head.lerp(hit["position"], 0.8)
	var was := moth.position
	moth.position = want if dt <= 0.0 or was.distance_to(want) > 12.0 else was.lerp(want, 1.0 - exp(-dt * 5.0))
	var mv := moth.position - was
	if Vector2(mv.x, mv.z).length() > 0.004:
		moth.rotation.y = lerp_angle(moth.rotation.y, atan2(mv.x, mv.z), minf(dt * 8.0, 1.0))
	for k in moth_wings.size():
		moth_wings[k].rotation.z = (1.0 if k == 0 else -1.0) * (0.75 + 0.45 * sin(clock * 38.0))
	var on := light * (1.0 if moth.visible else 0.0) * (0.94 + 0.06 * sin(clock * 7.3))
	if not tell.is_empty():
		on *= 0.85 + 0.35 * tell["beat"]
	for m in [world_mat, toon]:
		m.set_shader_parameter("relief", light)
		m.set_shader_parameter("moth", Vector4(moth.position.x, moth.position.y, moth.position.z, on))

## what Moth points at: something close by, or the nearest dead heater
func _lead(hp: Vector3, dt: float) -> Dictionary:
	var small: Dictionary = roam.guide(hp)
	return small if not small.is_empty() else heaters.guide(hp, dt)

## a shadow that points away from Moth: longer when the lamp is low or far to the side
func _cast(p: Vector3, wide: float, y: float) -> Transform3D:
	var off := Vector2(p.x - moth.position.x, p.z - moth.position.z)
	var d := off.length()
	var pull := light * clampf(1.0 - d / 6.0, 0.0, 1.0) * (1.0 if moth.visible else 0.0) * smoothstep(0.05, 0.6, d)
	if pull <= 0.01:
		return Transform3D(Basis().scaled(Vector3(wide, 1, wide)), Vector3(p.x, y, p.z))
	var dir := off / d
	var grow := pull * clampf(1.6 * d / maxf(moth.position.y - 1.0, 0.5), 0.3, 2.2)
	var c := Vector3(p.x + dir.x * grow * 0.5, y, p.z + dir.y * grow * 0.5)
	return Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.y)).scaled_local(Vector3(wide * 0.85, 1, wide + grow)), c)

func _steam() -> void:
	# every chimney of the hidden 3D is a tall thin cylinder that belongs to a building group
	var tops := []
	for c in city.chimneys:
		if CityWorld.area_at(c.x, c.z) in ["rust_brooklyn", "steam_seam", "tower_core"]:
			tops.append(c)
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://living/steam.gdshader")
	var use := []
	for k in tops.size():
		if k % 5 < 3:
			use.append(tops[k])
	var per := 9
	var mm := _mm(use.size() * per, q, mat)
	for k in use.size():
		for j in per:
			mm.set_instance_transform(k * per + j, Transform3D(Basis(), use[k]))
			mm.set_instance_custom_data(k * per + j, Color(fposmod(float(j) / per + k * 0.137, 1.0), 0.8 + 0.3 * fposmod(k * 0.37, 1.0), 0, 0))
	_log({"stage": "steam", "chimneys": use.size()})

func _label(size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.07))
	l.add_theme_constant_override("outline_size", 7)
	return l

func _ui() -> void:
	var cl := CanvasLayer.new()
	add_child(cl)
	snow_rect = ColorRect.new()
	snow_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	snow_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	snow_mat = ShaderMaterial.new()
	snow_mat.shader = preload("res://living/snowfall.gdshader")
	snow_rect.material = snow_mat
	cl.add_child(snow_rect)
	prompt = _label(28)
	cl.add_child(prompt)
	hint = _label(24)
	hint.text = HINT
	hint.position = Vector2(26, 20)
	cl.add_child(hint)
	var rl := CanvasLayer.new()
	rl.layer = 5
	add_child(rl)
	room_view = RoomKeys.new(JSON.parse_string(FileAccess.get_file_as_string("res://city/rooms.json")))
	room_view.g = self
	room_view.visible = false
	rl.add_child(room_view)
	room_view.exited.connect(_leave)
	# the same hero indoors: a small picture of the 3D figure instead of the flat stand-in
	room_vp = SubViewport.new()
	room_vp.own_world_3d = true
	room_vp.transparent_bg = true
	room_vp.size = Vector2i(560, 760)
	room_vp.msaa_3d = Viewport.MSAA_4X
	room_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(room_vp)
	var rm: ShaderMaterial = toon.duplicate()
	rm.set_shader_parameter("indoor", 1.0)
	var ink: ShaderMaterial = toon.next_pass.duplicate()
	ink.set_shader_parameter("w", 0.012)
	rm.next_pass = ink
	room_rig = Hero.make_rig(rm)
	room_vp.add_child(room_rig)
	var rc := Camera3D.new()
	rc.projection = Camera3D.PROJECTION_ORTHOGONAL
	rc.size = 2.1
	rc.position = Vector3(0, 0.95 + 3.0 * 0.32, 3.0)
	rc.rotation.x = -0.31
	room_vp.add_child(rc)
	rc.current = true
	for c in room_view.who.get_children().slice(1):
		c.queue_free()
	var sp := Sprite2D.new()
	sp.texture = room_vp.get_texture()
	sp.scale = Vector2.ONE * (1.0 / 640.0)
	sp.position = Vector2(0, -0.45)
	room_view.who.add_child(sp)

func _enter(d: Dictionary) -> void:
	in_room = true
	sound.play("door", -8.0)
	door_now = d
	player.vel = Vector3.ZERO
	room_view.enter(d["room"], true)
	room_last = room_view.pos
	room_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	snow_rect.visible = false
	hint.visible = false
	prompt.text = ""

func _leave(_next: String) -> void:
	in_room = false
	sound.play("door", -8.0)
	room_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	snow_rect.visible = true
	hint.visible = true
	player.position = player.clear_spot(Vector3(door_now["pos"].x, 0.15, door_now["pos"].y))
	player.vel = Vector3.ZERO
	player.velocity = Vector3.ZERO
	look = player.position
	for n in mgr.npcs:                  # nobody stands in the doorway we step out of
		if n.visible and n.position.distance_to(player.position) < 0.9 and n.state == Npc.S.IDLE:
			n.plan_next()

func _footstep(p: Vector3, yaw: float, left: bool) -> void:
	sound.step(player.on_ice or city.on_road(p), player.vel.length() > 4.0)
	if player.on_ice or city.on_road(p):
		return
	var side := Vector3(cos(yaw), 0, -sin(yaw)) * (0.10 if left else -0.10)
	_print(Transform3D(Basis(Vector3.UP, yaw).scaled_local(Vector3(0.17, 1, 0.34)), Vector3(p.x, city.ground_y(p) + 0.025, p.z) + side), 1.0)

func _print(t: Transform3D, kind: float) -> void:
	prints.set_instance_transform(print_i, t)
	prints.set_instance_custom_data(print_i, Color(kind, clock, 0, 0))
	print_i = (print_i + 1) % prints.instance_count

func _slide(p: Vector3, v: Vector3) -> void:
	spray.position = p + Vector3(0, 0.12, 0)
	spray.emitting = true
	if v.length() > 1.0:
		_print(Transform3D(Basis(Vector3.UP, atan2(v.x, v.z)).scaled_local(Vector3(0.34, 1, v.length() / 45.0 + 0.06)), Vector3(p.x, city.ground_y(p) + 0.025, p.z)), 3.0)

func _physics_process(_d: float) -> void:
	if not ready_done:
		return
	var dt := 1.0 / Engine.physics_ticks_per_second
	city.clock += dt
	if title:
		return
	if fly.flying:
		fly.tick(dt)
		player.position = Vector3(fly.body.position.x, 0.15, fly.body.position.z)      # people and traffic live around the car
	else:
		fly.street_tick(dt)
	traffic.guest = fly.body.position if (fly.flying and not fly.landed) or fly.coming else null
	mgr.player_pos = player.position if not fly.flying or fly.body.position.y < 3.0 else player.position + Vector3(0, -60, 0)
	mgr.player_on_foot = not in_room and not fly.flying
	mgr.focus = player.position
	traffic.focus = player.position
	if player.slide_t <= 0.0:
		spray.emitting = false
	if duel.active:
		duel.tick(dt)
	else:
		if not in_room and not fly.flying and not fly.busy and not duel.busy and not heaters.busy and not shots.on and not roam.card:
			player.tick(dt)
		duel.street_tick(dt)
	heaters.tick(dt)
	missions.tick(dt)
	roam.tick(dt)
	mgr.tick(dt)
	traffic.tick(dt)
	play.tick(dt)

func _process(dt: float) -> void:
	if not ready_done:
		return
	clock += dt
	mark_mat.set_shader_parameter("now", clock)
	if in_room:
		var mv: Vector2 = room_view.pos - room_last
		room_last = room_view.pos
		# one figure is 1.77 m tall on the picture, so its height tells how many metres a step across the picture is
		var px: Vector2 = mv * room_view._pic_rect().size
		var sp := px.length() * 1.77 / maxf(room_view.who.scale.y, 1.0) / maxf(dt, 0.001)
		if sp > 12.0:                   # a door to the next room, not a step
			sp = 0.0
		room_pace = lerpf(room_pace, sp, minf(dt * 12.0, 1.0))
		if sp > 0.02:
			var ang := atan2(absf(mv.x) * 1.8, mv.y) if absf(mv.x) > 0.0001 else (0.0 if mv.y > 0.0 else PI)
			room_rig.rotation.y = lerp_angle(room_rig.rotation.y, ang, minf(dt * 12.0, 1.0))
		Hero.drive(room_rig, room_pace, dt)
	_moth_move(dt)
	sound.frame(dt)
	if title:
		_count_fps(dt)
		return
	duel.street_frame()
	if duel.active:
		duel.frame(dt)
		_lamps_and_shadows()
	elif fly.flying:
		fly.frame(dt)
		look = Vector3(fly.vis.position.x, 0.0, fly.vis.position.z)
		_lamps_and_shadows()
	else:
		_view_update(dt)
		_doors()
		fly.street_frame()
	missions.frame(dt)
	roam.frame(dt)
	feel.frame(dt)
	talk.frame(dt)
	heaters.frame(dt)
	play.frame(dt)
	story.frame(dt)
	shots.frame(dt)
	ui.frame(dt)
	_count_fps(dt)

func _count_fps(dt: float) -> void:
	fps_t += dt
	fps_n += 1
	fps_low = minf(fps_low, 1.0 / maxf(dt, 0.0001))
	if fps_t >= 10.0:
		_log({"stage": "fps", "avg": snappedf(fps_n / fps_t, 0.1), "slowest_frame": snappedf(fps_low, 0.1), "people_seen": mgr.visible_count(), "cars": traffic.cars.size()})
		fps_t = 0.0
		fps_n = 0
		fps_low = 999.0

func _hidden() -> bool:
	var b := CityWorld.cam_basis().z
	var ss := get_world_3d().direct_space_state
	var n := 0
	for h in [0.4, 1.0, 1.6]:
		var a: Vector3 = player.position + Vector3(0, h, 0)
		var q := PhysicsRayQueryParameters3D.create(a, a + b * 90.0)
		q.exclude = [player.get_rid(), fly.body.get_rid()]
		if not ss.intersect_ray(q).is_empty():
			n += 1
	return n >= 2

func _view_update(dt: float) -> void:
	var vs := get_viewport().get_visible_rect().size
	var asp := vs.x / vs.y
	var fast := clampf((player.vel.length() - 3.5) / 3.5, 0.0, 1.0)
	view = lerpf(view, 12.5 if missions.offer != "" else lerpf(VIEW, VIEW_RUN, fast), minf(dt * (3.0 if missions.offer != "" else 1.8), 1.0))
	var size := minf(view, MAX_W / asp)
	var ahead: Vector3 = player.position + player.vel * 0.42 + Vector3(0, 1.0, 0)
	ahead.y = 1.0
	look = look.lerp(ahead, 1.0 if dt <= 0.0 else 1.0 - exp(-dt * 4.5))
	var s := CityWorld.to_screen(look)
	CityWorld.setup_cam(cam, s, size)
	CityWorld.setup_cam(front_cam, s, size)
	var want := Vector2i((get_window().size * 0.5).ceil()).max(Vector2i(16, 16))
	if front_vp.size != want:
		front_vp.size = want
	paint.update(s, Vector2(size * asp, size))
	hole = move_toward(hole, 1.0 if _hidden() else 0.0, dt * 4.0)
	world_mat.set_shader_parameter("hole", smoothstep(0.0, 1.0, hole))
	world_mat.set_shader_parameter("hero", player.position)
	front_mat.set_shader_parameter("hero", player.position)
	front_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if hole > 0.0 else SubViewport.UPDATE_DISABLED
	snow_mat.set_shader_parameter("view_m", Vector2(size * asp, size))
	snow_mat.set_shader_parameter("cam_m", s)
	_lamps_and_shadows()

func _lamps_and_shadows() -> void:
	var near := []
	var k := 0
	var hp: Vector3 = player.position
	if not in_room and not fly.flying:
		shadows.set_instance_transform(k, _cast(hp, 1.05, city.ground_y(hp) + 0.03))
		shadows.set_instance_custom_data(k, Color(0, 0, 0, 0))
		k = 1
	if duel.foe.visible and not in_room:
		shadows.set_instance_transform(k, _cast(duel.foe.position, 1.05, city.ground_y(duel.foe.position) + 0.031))
		shadows.set_instance_custom_data(k, Color(0, 0, 0, 0))
		k += 1
	var fp: Vector3 = fly.vis.position
	if fp.distance_to(Vector3(look.x, fp.y, look.z)) < 48.0:
		var sy: float = fly.surf["y"] if fly.flying else city.ground_y(fp)
		shadows.set_instance_transform(k, Transform3D(Basis(Vector3.UP, fly.yaw).scaled_local(Vector3(4.6, 1, 7.0)), Vector3(fp.x, maxf(sy, 0.08) + 0.035, fp.z)))
		shadows.set_instance_custom_data(k, Color(0, clampf((fp.y - sy) / 10.0, 0.0, 1.0), 1, 0))
		k += 1
	for c in traffic.cars:
		var d: float = c.pos.distance_to(look)
		if d < 48.0:
			if c.state != "parked":
				near.append([d, c])
			if k < shadows.instance_count:
				shadows.set_instance_transform(k, Transform3D(Basis(Vector3.UP, c.node.rotation.y).scaled_local(Vector3(4.6, 1, 7.0) * (1.0 + traffic.alt(c) * 0.03)), Vector3(c.pos.x, city.ground_y(c.pos) + 0.028, c.pos.z)))
				shadows.set_instance_custom_data(k, Color(0, traffic.alt(c) / 10.0, 1, 0))
				k += 1
	for dock in fly.stands:
		var st: Dictionary = fly.stands[dock]
		if st["node"] != null and k < shadows.instance_count and st["pos"].distance_to(look) < 48.0:
			shadows.set_instance_transform(k, Transform3D(Basis(Vector3.UP, st["yaw"]).scaled_local(Vector3(4.6, 1, 7.0)), Vector3(st["pos"].x, city.ground_y(st["pos"]) + 0.028, st["pos"].z)))
			shadows.set_instance_custom_data(k, Color(0, 0, 1, 0))
			k += 1
	for n in mgr.npcs:
		if k < shadows.instance_count and n.visible and n.lod == 0 and not duel.hidden.has(n):
			shadows.set_instance_transform(k, _cast(n.position, 0.95, city.ground_y(n.position) + 0.029))
			shadows.set_instance_custom_data(k, Color(0, 0, 0, 0))
			k += 1
	for j in range(k, shadows.instance_count):
		shadows.set_instance_transform(j, Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -50, 0)))
	near.sort_custom(func(a, b): return a[0] < b[0])
	var pos := PackedVector4Array()
	var dir := PackedVector4Array()
	if fly.flying:                     # the player's own headlights
		var nose: Vector3 = fly.vis.basis.z
		var np: Vector3 = fp + nose * 2.0 + Vector3(0, 0.5, 0)
		var na := (nose + Vector3(0, -0.16, 0)).normalized()
		pos.append(Vector4(np.x, np.y, np.z, 1.0))
		dir.append(Vector4(na.x, na.y, na.z, 0))
	for e in near.slice(0, 12 - pos.size()):
		var c = e[1]
		var y: float = traffic.alt(c)
		var p: Vector3 = c.pos + c.heading * 1.9 + Vector3(0, y + 0.35, 0)
		var aim: Vector3 = (c.heading * 9.0 + Vector3(0, -y, 0)).normalized()      # the beam lands about 9 m ahead
		pos.append(Vector4(p.x, p.y, p.z, clampf((48.0 - e[0]) / 10.0, 0.0, 1.0)))
		dir.append(Vector4(aim.x, aim.y, aim.z, 0))
	var n_l := pos.size()
	pos.resize(12)
	dir.resize(12)
	for m in [world_mat, toon, fly.air_mat]:
		m.set_shader_parameter("lamp_pos", pos)
		m.set_shader_parameter("lamp_dir", dir)
		m.set_shader_parameter("lamp_n", n_l)

func _doors() -> void:
	near_door = null
	if in_room:
		prompt.text = ""
		return
	var pp := Vector2(player.position.x, player.position.z)
	var bd := 2.0
	for d in CityWorld.doors:
		var dd: float = pp.distance_to(d["pos"])
		if dd < bd:
			bd = dd
			near_door = d
	if heaters.busy or heaters.can():
		near_door = null
		near_car = null
		prompt.text = "" if heaters.busy else "E  Light the heater"
		prompt.position = cam.unproject_position(player.position + Vector3(0, 2.3, 0)) - Vector2(prompt.size.x * 0.5, 40)
		return
	if missions.offer != "" or missions.can():
		near_door = null
		near_car = null
		prompt.text = missions.words() if missions.can() else ""
		prompt.position = cam.unproject_position(player.position + Vector3(0, 2.3, 0)) - Vector2(prompt.size.x * 0.5, 40)
		return
	if roam.card or roam.can():
		near_door = null
		near_car = null
		prompt.text = roam.words() if roam.can() and not roam.card else ""
		prompt.position = cam.unproject_position(player.position + Vector3(0, 2.3, 0)) - Vector2(prompt.size.x * 0.5, 40)
		return
	near_car = fly.near_car() if story.has_key() else null
	if near_car != null and near_door != null and (bd < 1.2 or fly.car_gap(near_car) > 3.6):
		near_car = null
	if near_car != null:
		prompt.text = "E  Fly this car" + ("    P  Paint it" if near_car is Node else "")
		prompt.position = cam.unproject_position(player.position + Vector3(0, 2.3, 0)) - Vector2(prompt.size.x * 0.5, 40)
		return
	if near_door == null:
		prompt.text = ""
		return
	prompt.text = "E  Go inside"
	prompt.position = cam.unproject_position(player.position + Vector3(0, 2.3, 0)) - Vector2(prompt.size.x * 0.5, 40)

func _unhandled_input(ev: InputEvent) -> void:
	if title:
		return
	if ready_done and not in_room and not fly.flying and duel.key(ev):
		return
	if not ready_done or ev.is_echo():
		return
	if keys.hit(ev, "fly_out" if fly.flying else "use"):
		if fly.busy or duel.active or duel.busy or heaters.busy:
			return
		if heaters.can():
			get_viewport().set_input_as_handled()
			heaters.begin()
		elif missions.can():
			get_viewport().set_input_as_handled()
			missions.use()
		elif roam.can():
			get_viewport().set_input_as_handled()
			roam.use()
		elif fly.flying:
			get_viewport().set_input_as_handled()
			fly.leave()
		elif not in_room and near_car != null and player.act == "":
			get_viewport().set_input_as_handled()
			fly.enter(near_car)
		elif not in_room and near_door != null and player.act == "":
			get_viewport().set_input_as_handled()
			_enter(near_door)
	elif not fly.flying and keys.hit(ev, "car"):
		if not story.has_key():
			story.no_key()
		elif not heaters.busy:
			fly.call_car()
	elif fly.flying and keys.hit(ev, "fly_dock"):
		if not fly.busy:
			fly.reset_to_dock()
	elif keys.menu_key(ev):
		menu.pause()
	else:
		var at := "fly" if fly.flying else "foot"
		if keys.plain(ev, KEY_M, at):
			sound.toggle()
		elif keys.plain(ev, KEY_L, at):
			light = 0.0 if light > 0.5 else 1.0
			_log({"stage": "light", "on": light})
		elif keys.plain(ev, KEY_F, at):
			menu.toggle_full()

func _exit_tree() -> void:
	if paint != null:
		paint.finish()
