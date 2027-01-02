extends Node3D
## Living city on the real (redesigned) city.
## Run:  godot --path . real_city/real_city.tscn            (play)
##       godot --path . real_city/real_city.tscn -- --mode=shots | --mode=movie
const CW := preload("res://real_city/city_src/city_world.gd")
const RcCity := preload("res://real_city/rc_city.gd")
const Traffic := preload("res://real_city/rc_traffic.gd")
const Air := preload("res://real_city/rc_air.gd")
const Mgr := preload("res://real_city/rc_manager.gd")
const Player := preload("res://real_city/rc_player.gd")
const Npc := preload("res://real_city/rc_npc.gd")

var city
var traffic
var air
var mgr
var player
var cam: Camera3D
var hud: Label
var args := {}
var free_cam := false
var cam_pos_t := Vector3.ZERO
var cam_look_t := Vector3.ZERO
var cam_smooth := true
var fps_acc := 0.0
var ready_done := false
var ortho_iso := false

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	Engine.max_physics_steps_per_frame = 24
	Npc.prof_on = args.has("prof")
	city = RcCity.new()
	city.name = "City"
	add_child(city)
	city.build()
	await city.wait_sync()
	city.setup_data()
	if not args.has("nomerge"):
		city.merge_static()
	traffic = Traffic.new()
	traffic.name = "Traffic"
	add_child(traffic)
	traffic.setup(city)
	air = Air.new()
	air.name = "Air"
	add_child(air)
	air.setup(city)
	air.populate(6, 4, 6)
	mgr = Mgr.new()
	mgr.name = "People"
	add_child(mgr)
	mgr.hour = float(args.get("hour", 15.0))
	mgr.day_seconds = float(args.get("daylen", 960.0))
	mgr.setup(city, traffic, air, float(args.get("npcs", 1.0)))
	traffic.target_cars = int(args.get("cars", 60))
	traffic.populate_initial()
	player = Player.new()
	player.name = "Player"
	add_child(player)
	player.mgr = mgr
	player.setup(mgr, city, traffic)
	_place_player()
	cam = Camera3D.new()
	cam.fov = 60
	cam.far = 900
	cam.current = true
	add_child(cam)
	cam.global_position = player.global_position + Vector3(0, 4, 8)
	hud = Label.new()
	hud.position = Vector2(12, 8)
	hud.add_theme_color_override("font_color", Color(0.05, 0.1, 0.2))
	hud.add_theme_color_override("font_outline_color", Color(1, 1, 1))
	hud.add_theme_constant_override("outline_size", 4)
	var cl := CanvasLayer.new()
	cl.add_child(hud)
	add_child(cl)
	if args.get("mode", "play") == "play" and DisplayServer.get_name() != "headless":
		Engine.max_physics_steps_per_frame = 2
		# the play window simulates at 30 Hz (tests, shots and movie keep 60 Hz): one tick of the whole city
		# costs ~15 ms of CPU, so 60 ticks/s alone filled the frame budget
		Engine.physics_ticks_per_second = int(args.get("simhz", 30))
		get_tree().physics_interpolation = true      # people/cars/flyers move smoothly between 30 Hz ticks
		for l in city.find_children("*", "DirectionalLight3D", true, false):
			l.directional_shadow_max_distance = 220.0   # play camera is close; shots/movie keep the full 700 m
	if args.has("noshadow"):
		for l in city.find_children("*", "DirectionalLight3D", true, false):
			l.shadow_enabled = false
	ready_done = true
	var mode: String = args.get("mode", "play")
	if mode == "shots" or mode == "movie":
		var D := preload("res://real_city/rc_director.gd").new()
		D.name = "Director"
		add_child(D)
		D.run(self, mode == "movie")

func _place_player() -> void:
	var hub := CW.m(CW.HUB_PX["rust_brooklyn"])
	var start: Vector3 = city.nav_point(Vector3(hub.x, 0, hub.y))
	player.global_position = Vector3(start.x, 0.3, start.z)
	# a parked car on the nearest street lane, a flying car on the nearest open-snow pad
	var be := -1
	var bd := 1e9
	for i in city.graph.edges.size():
		var e: Dictionary = city.graph.edges[i]
		if e["bridge"] or e["len"] < 40.0:
			continue
		var mid: Vector2 = (city.edge_a(i) + city.edge_b(i)) * 0.5
		var d := mid.distance_to(hub)
		if d < bd:
			bd = d
			be = i
	var e2: Dictionary = city.graph.edges[be]
	var dirv: Vector2 = e2["dir"]
	var q := Vector2(start.x, start.z)
	var cp := Geometry2D.get_closest_point_to_segment(q, city.edge_a(be), city.edge_b(be))
	var right := Vector2(-dirv.y, dirv.x)
	var cpos: Vector2 = cp + right * e2["hw"] * 0.49
	var best_pad := 0
	bd = 1e9
	for k in city.pads.size():
		if city.pads[k]["ground"]:
			var dd: float = (city.pads[k]["pos"] as Vector3).distance_to(start)
			if dd < bd:
				bd = dd
				best_pad = k
	city.pads[best_pad]["busy"] = true
	var pp: Vector3 = city.pads[best_pad]["pos"]
	player.place_vehicles(Vector3(cpos.x, 0.08, cpos.y), atan2(dirv.x, dirv.y), Vector3(pp.x, pp.y + 0.6, pp.z))
	# the player starts on the pavement beside the car, not in the lane (an idle player in the lane held up cars
	# until the gridlock breaker removed them)
	var kerb: float = e2["hw"] * 0.51 + 1.4
	player.global_position = Vector3(cpos.x, 0.3, cpos.y) + Vector3(right.x, 0, right.y) * kerb + Vector3(dirv.x, 0, dirv.y) * -4.0
	var pos3: Vector3 = city.nav_point(player.global_position)
	player.global_position = Vector3(pos3.x, 0.3, pos3.z)

func _physics_process(delta: float) -> void:
	if not ready_done:
		return
	var hz := float(Engine.physics_ticks_per_second)
	var dt := 1.0 / hz
	var prof := args.has("prof")
	# a slow frame in the play window must not ask for 24 catch-up ticks (that was the 1 FPS spiral)
	var cap := 6 if (args.get("mode", "play") == "play" and DisplayServer.get_name() != "headless") else 24
	for i in clampi(roundi(delta * hz), 1, cap):
		city.clock += dt
		var t0 := Time.get_ticks_usec()
		player.tick(dt)
		var t1 := Time.get_ticks_usec()
		mgr.tick(dt)
		var t2 := Time.get_ticks_usec()
		traffic.tick(dt)
		var t3 := Time.get_ticks_usec()
		air.tick(dt)
		if prof:
			var t4 := Time.get_ticks_usec()
			sim_prof["player"] = sim_prof.get("player", 0) + t1 - t0
			sim_prof["people"] = sim_prof.get("people", 0) + t2 - t1
			sim_prof["cars"] = sim_prof.get("cars", 0) + t3 - t2
			sim_prof["air"] = sim_prof.get("air", 0) + t4 - t3
			sim_prof["ticks"] = sim_prof.get("ticks", 0) + 1

var sim_prof := {}
## ms per simulation tick by part (run with -- --prof)
func sim_prof_str() -> String:
	var n: int = maxi(sim_prof.get("ticks", 0), 1)
	var o := "SIM ms/tick (%d ticks):" % n
	for k in ["player", "people", "cars", "air"]:
		o += " %s %.2f" % [k, sim_prof.get(k, 0) / 1000.0 / n]
	o += "\nNPC ms/tick:"
	for k in Npc.prof:
		o += " %s %.2f" % [k, Npc.prof[k] / 1000.0 / n]
	return o

var perf_t := 0.0
var perf_n := 0
var perf_sum := {}
func _perf(delta: float) -> void:
	perf_t += delta
	if perf_t < 8.0:
		return          # warm-up
	perf_n += 1
	for k in ["fps", "proc_ms", "phys_ms", "draw", "prims", "objs", "nodes"]:
		var v := 0.0
		match k:
			"fps": v = Engine.get_frames_per_second()
			"proc_ms": v = Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
			"phys_ms": v = Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
			"draw": v = Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			"prims": v = Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
			"objs": v = Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
			"nodes": v = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
		perf_sum[k] = perf_sum.get(k, 0.0) + v
	if perf_t > 8.0 + float(args.get("perfsecs", 15)):
		var o := "PERF npcs=%d vis=%d cars=%d" % [mgr.npcs.size(), mgr.visible_count(), traffic.cars.size()]
		for k in perf_sum:
			o += "  %s=%.1f" % [k, perf_sum[k] / perf_n]
		print(o)
		if args.has("prof"):
			print(sim_prof_str())
			if city.stats.has("merged_from"):
				print("MERGE %d meshes -> %d" % [city.stats["merged_from"], city.stats["merged_to"]])
		get_tree().quit()

func _process(delta: float) -> void:
	if not ready_done:
		return
	if args.has("perf"):
		_perf(delta)
	_camera(delta)
	fps_acc += delta
	if fps_acc > 0.25:
		fps_acc = 0.0
		var p: Vector3 = player.pos()
		var area: String = CW.area_at(p.x, p.z)
		var t := "%s  %s  FPS %d   people %d (sit %d, talk %d, wait-cross %d, flee %d)   cars %d   flyers %d\n" % [
			mgr.hour_str(), city.NAMES[area], Engine.get_frames_per_second(), mgr.visible_count(),
			mgr.count_state(Npc.S.SITTING), mgr.count_state(Npc.S.TALKING), mgr.count_state(Npc.S.WAIT_CROSS),
			mgr.count_state(Npc.S.FLEE), traffic.cars.size(), air.flyers.size()]
		t += "WASD move  Shift run  E enter/exit vehicle  F gunshot (people flee)  Space/C up/down (flyer)  arrows/mouse camera"
		hud.text = t

func _camera(dt: float) -> void:
	if free_cam:
		if not ortho_iso:
			cam.global_position = cam.global_position.lerp(cam_pos_t, 1.0 if not cam_smooth else minf(dt * 4.0, 1.0))
			cam.look_at(cam_look_t, Vector3.UP)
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
	ortho_iso = false
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 60
	cam.near = 0.05            # the iso camera sets near = 20 m; close-ups need it back
	cam.far = 900
	cam_smooth = smooth
	cam_pos_t = p
	cam_look_t = look
	if not smooth:
		cam.global_position = p
		cam.look_at(look, Vector3.UP)

## the same camera as city/render/overview_iso.png (ortho, 35 deg down, 45 deg yaw)
func set_iso(centre: Vector2, size: float) -> void:
	free_cam = true
	ortho_iso = true
	CW.setup_cam(cam, centre, size)
