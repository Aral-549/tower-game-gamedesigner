extends Node
## Scripted camera director. Finds real moments in the live simulation (sitting, crossing, cars at a red
## light, take-off, train stop, crowd fleeing...) and saves screenshots to shots/ (or just films them).
const Npc := preload("res://scripts/npc.gd")
const City := preload("res://scripts/city.gd")

var m
var movie := false
var follow: Callable = Callable()
var shots: Array = []
const OUT := "res://shots/"

func run(main, is_movie: bool) -> void:
	m = main
	movie = is_movie
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	await _go()

func _process(_d: float) -> void:
	if follow.is_valid() and m and m.cam:
		var r: Array = follow.call()
		if not r.is_empty():
			m.set_cam(r[0], r[1])

func secs(t: float, scale := 1.0) -> void:
	Engine.time_scale = scale
	var n := int(t * 60.0 / maxf(scale, 1.0)) if false else int(t * 60.0)
	for i in n:
		await get_tree().physics_frame
	Engine.time_scale = 1.0

## wait (fast-forwarding) until cond() or timeout (sim seconds). returns true if cond met
func until(cond: Callable, timeout: float, scale := 4.0) -> bool:
	Engine.time_scale = scale
	var t := 0.0
	var ok := false
	while t < timeout:
		await get_tree().physics_frame
		t += 1.0 / 60.0
		if cond.call():
			ok = true
			break
	Engine.time_scale = 1.0
	return ok

func snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	if movie:
		await secs(1.6)
		return
	var img := get_viewport().get_texture().get_image()
	var path := ProjectSettings.globalize_path(OUT + name + ".png")
	img.save_png(path)
	shots.append(name)
	print("SHOT ", name)

func _npc_by(state: int, near := Vector3.ZERO, maxd := 1e9):
	var best = null
	var bd := maxd
	for n in m.mgr.npcs:
		if n.state == state and n.visible:
			var d: float = n.position.distance_to(near) if near != Vector3.ZERO else 0.0
			if d < bd:
				bd = d
				best = n
	return best

func perf() -> void:
	# GTA-style street view with the player walking through Neon Market; reports FPS
	m.mgr.lock_focus = false
	m.player.auto = {"move_fwd": 1.0}
	await secs(4.0)
	var samples := []
	for i in 60:
		await secs(0.5)
		samples.append(Engine.get_frames_per_second())
		if i == 20:
			m.player.auto = {"move_fwd": 1.0, "run": 1.0, "move_left": 0.3}
	var mn := 1e9
	var avg := 0.0
	for s in samples:
		mn = minf(mn, s)
		avg += s / samples.size()
	var counts := {}
	for n in m.mgr.npcs:
		counts[n.lod] = counts.get(n.lod, 0) + 1
	print("PERF avg_fps=%.1f min_fps=%.1f people_visible=%d lod_counts=%s cars=%d" % [avg, mn, m.mgr.visible_count(), str(counts), m.traffic.cars.size()])
	get_tree().quit()

func _go() -> void:
	m.mgr.lock_focus = true
	m.mgr.focus = Vector3.ZERO
	await secs(0.5)
	# warm-up: let the day run so the street fills with life
	await secs(3.0, 6.0)
	# 1. overview of the whole city
	m.set_cam(Vector3(95, 120, 120), Vector3(0, 0, 0))
	m.mgr.focus = Vector3(0, 0, 0)
	await secs(0.5)
	await snap("01_overview_city")
	# 1b. Neon Market, crowded, from above
	m.set_cam(Vector3(25, 32, 38), Vector3(0, 0, 4))
	await snap("02_neon_market_crowd")
	# 1c. quiet Tower Row plaza (empty and clean)
	m.set_cam(Vector3(14, 12, -30), Vector3(0, 2, -48))
	m.mgr.focus = Vector3(0, 0, -48)
	await secs(0.3)
	await snap("03_tower_row_empty_plaza")
	m.mgr.focus = Vector3.ZERO
	await _sit_sequence()
	await _crosswalk()
	await _talk_and_stop()
	await _air()
	await _maglev()
	await _flee()
	m.mgr.lock_focus = false
	await _player()
	print("DONE_SHOTS ", shots)
	if not movie:
		get_tree().quit()
	else:
		get_tree().quit()

# ------------------------------------------------------------------ scenes
func _sit_sequence() -> void:
	# a noodle stool: send the nearest free person to sit, film the whole thing
	var idx := -1
	for k in m.city.seats.size():
		var s: Dictionary = m.city.seats[k]
		if s["kind"] == "stool" and s["occ"] == null and s["district"] == "Neon Market":
			idx = k
			break
	if idx < 0:
		return
	var s2: Dictionary = m.city.seats[idx]
	var spos: Vector3 = s2["pos"]
	var fw: Vector3 = s2["fwd"]
	var side := Vector3(fw.z, 0, -fw.x)
	var npc = null
	var bd := 1e9
	for n in m.mgr.npcs:
		if n.visible and n.state in [Npc.S.IDLE, Npc.S.WALKING] and n.position.distance_to(spos) < bd and n.position.distance_to(spos) > 4.0:
			bd = n.position.distance_to(spos)
			npc = n
	if npc == null:
		return
	m.mgr.focus = spos
	for n in m.mgr.npcs:
		n.lod = -1
	m.mgr._update_lod()
	npc.cmd_sit(idx)
	var camp := spos - fw * 0.0 + side * 3.6 + Vector3(0, 1.5, 0) - fw * 1.0
	var look := spos + Vector3(0, 0.7, 0) + fw * 0.3
	follow = func(): return [camp, look]
	await until(func(): return npc.position.distance_to(spos + fw * 0.33) < 2.2, 40.0, 3.0)
	await snap("04_sit_1_walking_to_stool")
	await until(func(): return npc.state == Npc.S.SIT_ENTER, 20.0, 1.0)
	await secs(0.35)
	await snap("05_sit_2_sitting_down_a")
	await secs(0.4)
	await snap("06_sit_3_sitting_down_b")
	await until(func(): return npc.state == Npc.S.SITTING, 6.0, 1.0)
	await secs(0.5)
	await snap("07_sit_4_seated")
	npc.timer = 0.0
	await until(func(): return npc.state == Npc.S.SIT_EXIT, 5.0, 1.0)
	await secs(0.45)
	await snap("08_sit_5_standing_up")
	await until(func(): return npc.state != Npc.S.SIT_EXIT, 6.0, 1.0)
	follow = Callable()

func _crosswalk() -> void:
	# find a moment where a pedestrian waits at a curb and cars wait at the red light
	var best_c := Vector3.ZERO
	var found_wait := false
	var found_cross := false
	var t := 0.0
	Engine.time_scale = 4.0
	while t < 240.0 and not (found_wait and found_cross):
		await get_tree().physics_frame
		t += 1.0 / 60.0
		if int(t * 60.0) % 20 != 0:
			continue
		for ix in range(1, 3):
			for iz in range(1, 3):
				var c := Vector3(City.R[ix], 0, City.R[iz])
				var waitp := 0
				var crossing := 0
				for n in m.mgr.npcs:
					if not n.visible:
						continue
					var dd: float = n.position.distance_to(c)
					if dd < 12.0:
						if n.state == Npc.S.WAIT_CROSS:
							waitp += 1
						elif n.state == Npc.S.WALKING and m.city.on_road(n.position):
							crossing += 1
				var stopped := 0
				for car in m.traffic.cars:
					if car.pos.distance_to(c) < 16.0 and car.v < 0.1 and car.waiting > 0.8:
						stopped += 1
				if waitp >= 1 and stopped >= 1 and not found_wait:
					found_wait = true
					best_c = c
					Engine.time_scale = 1.0
					m.mgr.focus = c
					m.mgr._update_lod()
					var cp := c + Vector3(-13, 9, 15)
					m.set_cam(cp, c + Vector3(3, 0, 0))
					await snap("09_crosswalk_people_wait_cars_stopped_at_red")
					Engine.time_scale = 4.0
				elif crossing >= 1 and stopped >= 1 and found_wait and not found_cross:
					found_cross = true
					Engine.time_scale = 1.0
					m.mgr.focus = c
					m.mgr._update_lod()
					m.set_cam(c + Vector3(-12, 8, 14), c + Vector3(3, 0, 0))
					await snap("10_crosswalk_people_crossing_cars_yield")
					await secs(1.0)
					await snap("11_crosswalk_people_crossing_b")
					Engine.time_scale = 4.0
	Engine.time_scale = 1.0

func _talk_and_stop() -> void:
	await until(func(): return _npc_by(Npc.S.TALKING) != null, 120.0)
	var tk = _npc_by(Npc.S.TALKING)
	if tk:
		m.mgr.focus = tk.position
		m.mgr._update_lod()
		var f := Vector3(sin(tk.yaw), 0, cos(tk.yaw))
		var camp: Vector3 = tk.position + Vector3(f.z, 0, -f.x) * 3.5 + Vector3(0, 1.5, 0) + f * 0.6
		m.set_cam(camp, tk.position + f * 0.6 + Vector3(0, 1.1, 0))
		await secs(0.4)
		await snap("12_two_people_talking")
	await until(func(): return _npc_by(Npc.S.STOP_WAIT) != null, 120.0)
	var sw = _npc_by(Npc.S.STOP_WAIT)
	if sw:
		m.mgr.focus = sw.position
		m.mgr._update_lod()
		var st: Dictionary = m.city.stops[sw.stop_idx]
		var camp2: Vector3 = sw.position + Vector3(2.5, 1.6, 3.0)
		m.set_cam(camp2, sw.position + Vector3(0, 1.0, 0))
		await secs(0.3)
		await snap("13_waiting_at_transit_stop")

func _air() -> void:
	var a = m.air
	# a flyer in cruise
	await until(func(): return _fl("flying", 30.0) != null, 120.0)
	var f = _fl("flying", 30.0)
	if f:
		m.mgr.focus = Vector3(f.pos.x, 0, f.pos.z)
		follow = func(): return [f.pos + Vector3(-14, 6, -16), f.pos]
		await secs(0.6)
		await snap("14_flying_car_cruise")
		follow = Callable()
	# take-off: pick a landed flyer about to leave
	await until(func(): return _lander() != null, 120.0)
	var l = _lander()
	if l:
		var pp: Vector3 = l.pos
		m.mgr.focus = Vector3(pp.x, 0, pp.z)
		var camp: Vector3 = pp + Vector3(16, 7, 16)
		follow = func(): return [camp, l.pos + Vector3(0, 3, 0)]
		await until(func(): return l.state == "flying", 30.0, 2.0)
		await snap("15_takeoff_a")
		await secs(1.2)
		await snap("16_takeoff_b")
		await secs(2.0)
		await snap("17_takeoff_c_banking_away")
		follow = Callable()
	# several flyers in one view: wide high shot of the lane layer
	m.set_cam(Vector3(60, 110, 60), Vector3(0, 80, 0))
	await snap("18_air_lanes_wide")

func _fl(st: String, min_speed: float):
	for f in m.air.flyers:
		if f.state == st and f.v > min_speed * 0.6 and f.pos.y > 60.0:
			return f
	return null

func _lander():
	for f in m.air.flyers:
		if f.state == "landed" and f.timer > 1.5 and f.timer < 9.0:
			return f
	return null

func _maglev() -> void:
	var a = m.air
	await until(func(): return a.dwelling_station >= 0 and a.train_dwell > 4.0, 200.0)
	var st: int = a.dwelling_station
	if st >= 0:
		var sp: Vector3 = Vector3(0, 0, 0)
		for s in m.city.stops:
			if s["kind"] == "maglev" and s["station"] == st:
				sp = s["world"]
		m.mgr.focus = sp
		m.mgr._update_lod()
		var tp: Vector3 = a.train_cars[0].position
		m.set_cam(Vector3(tp.x + 22.0, 6.0, tp.z + 22.0), Vector3(tp.x, 11, tp.z))
		await secs(0.3)
		await snap("19_maglev_at_station")
	await until(func(): return a.train_v > 10.0, 60.0)
	var hp: Vector3 = a.train_cars[0].position
	follow = func(): return [a.train_cars[1].position + Vector3(20, 6, 20), a.train_cars[1].position]
	await secs(0.5)
	await snap("20_maglev_moving")
	follow = Callable()

func _flee() -> void:
	# densest cluster in Neon Market -> gunshot
	var best: Vector3 = Vector3(0, 0, 0)
	var bn := -1
	for n in m.mgr.npcs:
		if not n.visible or n.state == Npc.S.HIDDEN:
			continue
		var c := 0
		for o in m.mgr.npcs:
			if o.visible and o.position.distance_squared_to(n.position) < 100.0:
				c += 1
		if c > bn:
			bn = c
			best = n.position
	m.mgr.focus = best
	for n in m.mgr.npcs:
		n.lod = -1
	m.mgr._update_lod()
	var camp := best + Vector3(-9, 7, 10)
	follow = func(): return [camp, best]
	await secs(0.5)
	await snap("21_crowd_before_gunshot")
	m.mgr.danger(best, 22.0)
	await secs(0.35)
	await snap("22_crowd_flinch")
	await secs(1.0)
	await snap("23_crowd_running_away")
	await secs(2.0)
	await snap("24_crowd_fled")
	follow = Callable()

func _player() -> void:
	var p = m.player
	m.free_cam = false
	p.global_position = Vector3(8, 0.5, 17.5)
	p.mode = "foot"
	m.mgr.focus = p.pos()
	m.mgr._update_lod()
	p.auto = {"move_fwd": 1.0, "run": 1.0}
	await secs(1.2)
	await snap("25_player_running")
	p.auto = {}
	# get in the car
	p.global_position = p.car.global_position + Vector3(0, 0.3, -2.0)
	await secs(0.2)
	p.auto = {"interact_once": true}
	await secs(0.2)
	p.auto = {"move_fwd": 1.0}
	await secs(3.0)
	await snap("26_player_driving")
	p.auto = {"interact_once": true}
	await secs(0.3)
	p.auto = {}
	# fly
	p.global_position = p.flyer.global_position + Vector3(2.0, 0.3, 0)
	p.mode = "foot"
	p.rig.visible = true
	await secs(0.2)
	p.auto = {"interact_once": true}
	await secs(0.2)
	p.auto = {"move_fwd": 1.0, "up": 1.0}
	await secs(3.0)
	await snap("27_player_flying")
	p.auto = {}
