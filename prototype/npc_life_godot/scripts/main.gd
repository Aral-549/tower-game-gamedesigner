extends Node3D
## Living city demo. Run: godot --path . (play) | -- --mode=shots (screenshots) | -- --mode=movie
const City := preload("res://scripts/city.gd")
const Traffic := preload("res://scripts/traffic.gd")
const Air := preload("res://scripts/air.gd")
const Mgr := preload("res://scripts/npc_manager.gd")
const Player := preload("res://scripts/player.gd")
const Npc := preload("res://scripts/npc.gd")

var city
var traffic
var air
var mgr
var player
var cam: Camera3D
var hud: Label
var args := {}
var free_cam := false          # director owns the camera
var cam_pos_t := Vector3.ZERO
var cam_look_t := Vector3.ZERO
var cam_smooth := true
var sim_dt := 1.0 / 60.0
var fps_acc := 0.0

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	Engine.max_physics_steps_per_frame = 24
	city = City.new()
	city.name = "City"
	add_child(city)
	city.build()
	traffic = Traffic.new()
	traffic.name = "Traffic"
	add_child(traffic)
	traffic.setup(city)
	air = Air.new()
	air.name = "Air"
	add_child(air)
	air.setup(city)
	air.populate(4, 3)
	mgr = Mgr.new()
	mgr.name = "People"
	add_child(mgr)
	mgr.hour = float(args.get("hour", 20.0))
	mgr.day_seconds = float(args.get("daylen", 960.0))
	await get_tree().physics_frame      # let the navigation map sync before spawning walkers
	await get_tree().physics_frame
	mgr.setup(city, traffic, air, float(args.get("npcs", 1.0)))
	traffic.populate_initial()
	player = Player.new()
	player.name = "Player"
	add_child(player)
	player.mgr = mgr
	player.setup(mgr, city, traffic)
	var start := Vector3(7, 0.5, 17.5)
	player.global_position = start
	player.place_vehicles(Vector3(9.0, 0.0, 28.1), PI * 0.5 + PI * 0.0, Vector3(0, 0.3, -48))
	cam = Camera3D.new()
	cam.fov = 60
	cam.far = 600
	cam.current = true
	add_child(cam)
	cam.global_position = start + Vector3(0, 4, 8)
	hud = Label.new()
	hud.position = Vector2(12, 8)
	hud.add_theme_color_override("font_color", Color(0.8, 0.95, 1))
	hud.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	hud.add_theme_constant_override("outline_size", 4)
	var cl := CanvasLayer.new()
	cl.add_child(hud)
	add_child(cl)
	ready_done = true
	if args.get("mode", "play") == "shots":
		var D := preload("res://scripts/director.gd").new()
		D.name = "Director"
		add_child(D)
		D.run(self, false)
	elif args.get("mode", "play") == "perf":
		var D3 := preload("res://scripts/director.gd").new()
		D3.name = "Director"
		add_child(D3)
		D3.m = self
		D3.perf()
	elif args.get("mode", "play") == "movie":
		var D2 := preload("res://scripts/director.gd").new()
		D2.name = "Director"
		add_child(D2)
		D2.run(self, true)

var ready_done := false

func _physics_process(delta: float) -> void:
	if not ready_done:
		return
	# Engine.time_scale scales `delta`; always simulate in fixed 1/60 s sub-steps so fast-forward stays accurate
	var dt := 1.0 / 60.0
	for i in clampi(roundi(delta * 60.0), 1, 24):
		city.clock += dt
		player.tick(dt)
		mgr.tick(dt)
		traffic.tick(dt)
		air.tick(dt)

func _process(delta: float) -> void:
	if not ready_done:
		return
	_camera(delta)
	fps_acc += delta
	if fps_acc > 0.25:
		fps_acc = 0.0
		var hud_txt := "%s  FPS %d   people on street %d (sit %d, talk %d, wait-cross %d, flee %d)   cars %d   flyers %d\n" % [
			mgr.hour_str(), Engine.get_frames_per_second(), mgr.visible_count(),
			mgr.count_state(Npc.S.SITTING), mgr.count_state(Npc.S.TALKING), mgr.count_state(Npc.S.WAIT_CROSS),
			mgr.count_state(Npc.S.FLEE), traffic.cars.size(), air.flyers.size()]
		hud_txt += "WASD move  Shift run  E enter/exit vehicle  F fire a gunshot (people flee)  Space/C up/down (flyer)  arrows/mouse camera"
		hud.text = hud_txt

func _camera(dt: float) -> void:
	if free_cam:
		cam.global_position = cam.global_position.lerp(cam_pos_t, 1.0 if not cam_smooth else minf(dt * 4.0, 1.0))
		cam.look_at(cam_look_t if not cam_smooth else cam.global_position + (cam_look_t - cam.global_position), Vector3.UP)
		return
	var prm: Array = player.cam_params()
	if player.mode != "foot":
		player.cam_yaw = lerp_angle(player.cam_yaw, prm[2] + PI, minf(dt * 2.5, 1.0))
	var t: Vector3 = player.cam_target()
	var dirc := Vector3(sin(player.cam_yaw), 0, cos(player.cam_yaw))
	var want: Vector3 = t + dirc * prm[0] + Vector3(0, prm[1], 0)
	cam.global_position = cam.global_position.lerp(want, minf(dt * 6.0, 1.0))
	cam.look_at(t + Vector3(0, 1.3, 0), Vector3.UP)

func set_cam(p: Vector3, look: Vector3, smooth := false) -> void:
	free_cam = true
	cam_smooth = smooth
	cam_pos_t = p
	cam_look_t = look
	if not smooth:
		cam.global_position = p
		cam.look_at(look, Vector3.UP)
