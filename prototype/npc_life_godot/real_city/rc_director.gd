extends Node
## Scripted camera for the real city: finds real moments in the live simulation and saves screenshots to
## real_city/shots/ (or films them with --write-movie). Iso shots use the exact camera of
## city/render/overview_iso.png (CityWorld.setup_cam: orthographic, 35 deg down, 45 deg yaw).
const CW := preload("res://real_city/city_src/city_world.gd")
const Npc := preload("res://real_city/rc_npc.gd")
const OUT := "res://real_city/shots/"

var m
var movie := false
var follow: Callable = Callable()
var shots: Array = []

func run(main, is_movie: bool) -> void:
	m = main
	movie = is_movie
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	await _go()

func _process(_d: float) -> void:
	_arrow_update()
	if follow.is_valid() and m and m.cam:
		var r: Array = follow.call()
		if not r.is_empty():
			m.set_cam(r[0], r[1])

func secs(t: float, scale := 1.0) -> void:
	Engine.time_scale = scale
	for i in int(t * 60.0):
		await get_tree().physics_frame
	Engine.time_scale = 1.0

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

func snap(name: String, hold := 1.6) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	if movie:
		await secs(hold)
		return
	var img := await _offscreen()
	img.save_png(ProjectSettings.globalize_path(OUT + name + ".png"))
	shots.append(name)
	print("SHOT ", name)

## render the current camera into a fixed 1600x1059 frame (the window size is up to the window manager;
## 1600x1059 has the aspect of city/render/overview_iso.png)
var _vp: SubViewport
var _vcam: Camera3D
func _offscreen() -> Image:
	if _vp == null:
		_vp = SubViewport.new()
		_vp.size = Vector2i(1600, 1059)
		_vp.world_3d = get_viewport().world_3d
		_vp.msaa_3d = Viewport.MSAA_4X
		_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(_vp)
		_vcam = Camera3D.new()
		_vp.add_child(_vcam)
	var c: Camera3D = m.cam
	_vcam.projection = c.projection
	_vcam.keep_aspect = c.keep_aspect
	_vcam.fov = c.fov
	_vcam.size = c.size
	_vcam.near = c.near
	_vcam.far = c.far
	_vcam.global_transform = c.global_transform
	_vcam.current = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	return _vp.get_texture().get_image()

func _all_lod0(p: Vector3) -> void:
	m.mgr.focus = p
	m.mgr._update_lod()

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

func _iso_at(p: Vector3, size: float) -> void:
	m.set_iso(CW.to_screen(p), size)

func _go() -> void:
	m.mgr.lock_focus = true
	m.mgr.focus = Vector3.ZERO
	m.mgr.force_lod = 2           # far away: capsule stand-ins are enough for the overview
	await secs(0.5)
	await secs(4.0, 6.0)
	if m.args.get("only", "") == "npc":
		m.mgr.force_lod = -1
		await _npc_motion()
		get_tree().quit()
		return
	# 1. the whole city, the same view as overview_iso.png
	var sb := CW.screen_bounds()
	m.set_iso(sb.get_center(), sb.size.y)
	await secs(0.3)
	await snap("01_iso_overview_same_as_city_render", 3.0)
	m.mgr.force_lod = -1
	# 2. iso close-ups, same angle, one per borough hub
	var i := 2
	for d in ["rust_brooklyn", "amber_midtown", "steam_seam", "dead_queens_frozen_bay", "upper_terraces", "tower_core"]:
		var h := CW.m(CW.HUB_PX[d])
		var best := Vector3(h.x, 0, h.y)
		var bn := -1
		for n in m.mgr.npcs:            # busiest spot near the hub
			if not n.visible or n.district != d:
				continue
			var c := 0
			for o in m.mgr.npcs:
				if o.visible and o.position.distance_squared_to(n.position) < 400.0:
					c += 1
			if c > bn:
				bn = c
				best = n.position
		_all_lod0(best)
		_iso_at(best, 46.0)
		await secs(0.4)
		await snap("%02d_iso_%s" % [i, d], 2.0)
		i += 1
	if movie and OS.get_cmdline_user_args().has("--short"):
		await _short_tour()
		get_tree().quit()
		return
	await _sit_sequence()
	await _crosswalk()
	await _talk_and_stop()
	await _air()
	await _flee()
	m.mgr.lock_focus = false
	await _player()
	print("DONE_SHOTS ", shots)
	get_tree().quit()

func _sit_sequence() -> void:
	var idx := -1
	for k in m.city.seats.size():
		var s: Dictionary = m.city.seats[k]
		if s["kind"] == "stool" and s["occ"] == null and s["district"] == "rust_brooklyn":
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
		var dd: float = n.position.distance_to(spos)
		if n.visible and n.state in [Npc.S.IDLE, Npc.S.WALKING] and dd < bd and dd > 5.0 and m.city.reachable(n.position):
			bd = dd
			npc = n
	if npc == null:
		return
	_all_lod0(spos)
	npc.cmd_sit(idx)
	follow = func(): return [npc.position + Vector3(4, 2.4, 4), npc.position + Vector3(0, 0.9, 0)]
	await until(func(): return npc.position.distance_to(spos + fw * 0.33) < 2.5, 90.0, 4.0)
	_all_lod0(spos)
	var camp := spos + side * 3.6 + Vector3(0, 1.5, 0) - fw * 1.0
	var look := spos + Vector3(0, 0.7, 0) + fw * 0.3
	follow = func(): return [camp, look]
	await snap("08_sit_1_walking_to_stool")
	await until(func(): return npc.state == Npc.S.SIT_ENTER, 20.0, 1.0)
	await secs(0.5)
	await snap("09_sit_2_sitting_down")
	await until(func(): return npc.state == Npc.S.SITTING, 6.0, 1.0)
	await secs(0.5)
	await snap("10_sit_3_seated")
	npc.timer = 0.0
	await until(func(): return npc.state == Npc.S.SIT_EXIT, 5.0, 1.0)
	await secs(0.45)
	await snap("11_sit_4_standing_up")
	await until(func(): return npc.state != Npc.S.SIT_EXIT, 6.0, 1.0)
	follow = Callable()

func _crosswalk() -> void:
	var found_wait := false
	var found_cross := false
	var t := 0.0
	Engine.time_scale = 4.0
	while t < 400.0 and not (found_wait and found_cross):
		await get_tree().physics_frame
		t += 1.0 / 60.0
		if int(t * 60.0) % 20 != 0:
			continue
		for cw in m.city.crosswalks:
			var c: Vector3 = cw["c"]
			var waitp := 0
			var crossing := 0
			for n in m.mgr.npcs:
				if not n.visible or n.position.distance_to(c) > 7.0:
					continue
				if n.state == Npc.S.WAIT_CROSS:
					waitp += 1
				elif n.state == Npc.S.WALKING and n._in_zone(cw, n.position):
					crossing += 1
			var stopped := 0
			for car in m.traffic.cars:
				var e = m.traffic.edges[car.e]
				if e.lit and car.pos.distance_to(c) < 18.0 and car.v < 0.1 and car.waiting > 0.8:
					stopped += 1
			var across: Vector2 = cw["dir"]
			var along := Vector3(-across.y, 0, across.x)
			var camp := c + Vector3(across.x, 0, across.y) * 9.0 + along * 9.0 + Vector3(0, 6.5, 0)
			if waitp >= 1 and stopped >= 1 and not found_wait:
				found_wait = true
				Engine.time_scale = 1.0
				_all_lod0(c)
				m.set_cam(camp, c - along * 3.0)
				await snap("12_crossing_people_wait_cars_stopped_at_red")
				Engine.time_scale = 4.0
				break
			elif crossing >= 1 and found_wait and not found_cross:
				found_cross = true
				Engine.time_scale = 1.0
				_all_lod0(c)
				m.set_cam(camp, c - along * 3.0)
				await snap("13_crossing_people_cross_on_green")
				Engine.time_scale = 4.0
				break
	Engine.time_scale = 1.0

func _talk_and_stop() -> void:
	await until(func(): return _npc_by(Npc.S.TALKING) != null, 200.0)
	var tk = _npc_by(Npc.S.TALKING)
	if tk:
		_all_lod0(tk.position)
		var f := Vector3(sin(tk.yaw), 0, cos(tk.yaw))
		m.set_cam(tk.position + Vector3(f.z, 0, -f.x) * 3.5 + Vector3(0, 1.5, 0) + f * 0.6, tk.position + f * 0.6 + Vector3(0, 1.1, 0))
		await secs(0.4)
		await snap("14_two_people_talking")
	await until(func(): return _npc_by(Npc.S.STOP_WAIT) != null, 200.0)
	var sw = _npc_by(Npc.S.STOP_WAIT)
	if sw:
		_all_lod0(sw.position)
		m.set_cam(sw.position + Vector3(3.0, 1.8, 3.5), sw.position + Vector3(0, 1.0, 0))
		await secs(0.3)
		await snap("15_waiting_at_bus_stop")

func _fl(min_y: float):
	for f in m.air.flyers:
		if f.state == "flying" and f.v > 12.0 and f.pos.y > min_y:
			return f
	return null

func _lander(kind: String):
	for f in m.air.flyers:
		if f.state == "landed" and f.timer > 1.5 and f.timer < 9.0 and m.city.pads[f.from_pad]["kind"] == kind:
			return f
	return null

func _air() -> void:
	# a flyer on one of the city's sky lanes, among the ring gates
	await until(func(): return _fl(44.0) != null, 120.0)
	var f = _fl(44.0)
	if f:
		follow = func(): return [f.pos - Basis(Vector3.UP, f.yaw) * Vector3(0, -5, 18), f.pos]
		await secs(1.2)
		await snap("16_flying_car_on_sky_lane")
		follow = Callable()
	# lift-off from a sky dock tower
	for kind in ["dock", "ground"]:
		await until(func(): return _lander(kind) != null, 160.0)
		var l = _lander(kind)
		if l:
			var pp: Vector3 = l.pos
			_all_lod0(pp)
			var camp: Vector3 = pp + Vector3(15, 6, 15)
			follow = func(): return [camp, l.pos + Vector3(0, 2, 0)]
			await until(func(): return l.state == "flying", 30.0, 2.0)
			await secs(0.8)
			await snap("17_takeoff_%s_a" % kind)
			await secs(2.4)
			await snap("18_takeoff_%s_b_climb" % kind)
			follow = Callable()
	# landing on a megastructure / tower roof
	var lf = null
	await until(func():
		for q in m.air.flyers:
			if q.state == "flying" and q.to_pad >= 0 and m.city.pads[q.to_pad]["kind"] in ["roof", "mega", "dock"] and q.curve.get_baked_length() - q.s < 60.0:
				lf = q
				return true
		return false, 200.0)
	if lf:
		var B: Vector3 = m.city.pads[lf.to_pad]["pos"]
		follow = func(): return [B + Vector3(16, 9, 16), lf.pos]
		await until(func(): return lf.curve.get_baked_length() - lf.s < 12.0, 30.0, 1.0)
		await snap("19_flyer_landing_on_roof")
		follow = Callable()
	# the lane network wide (iso, same angle as the city render), all flyers visible
	var dc := Vector3.ZERO
	for p in m.city.dock_pos:
		dc += Vector3(p.x, CW.LANE_Y, p.y) / m.city.dock_pos.size()
	_iso_at(dc, 210.0)
	await secs(0.3)
	await snap("20_iso_air_lanes")

func _flee() -> void:
	var best: Vector3 = Vector3.ZERO
	var bn := -1
	for n in m.mgr.npcs:
		if not n.visible:
			continue
		var c := 0
		for o in m.mgr.npcs:
			if o.visible and o.position.distance_squared_to(n.position) < 100.0:
				c += 1
		if c > bn:
			bn = c
			best = n.position
	_all_lod0(best)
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
	m.ortho_iso = false
	m.cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	m._place_player()
	p.mode = "foot"
	p.cam_yaw = p.car.rotation.y + PI
	m.mgr.focus = p.pos()
	m.mgr._update_lod()
	p.auto = {"move_fwd": 1.0, "run": 1.0}
	await secs(1.5)
	await snap("25_player_running")
	p.auto = {}
	p.global_position = p.car.global_position + Vector3(0, 0.3, 0) - p.car.global_transform.basis.x * 2.0
	await secs(0.2)
	p.auto = {"interact_once": true}
	await secs(0.2)
	p.auto = {"move_fwd": 1.0}
	await secs(3.0)
	await snap("26_player_driving")
	p.auto = {}
	await secs(2.0)
	p.auto = {"interact_once": true}
	await secs(0.3)
	p.auto = {}
	p.global_position = p.flyer.global_position + Vector3(2.0, 0.3, 0)
	p.mode = "foot"
	p.rig.visible = true
	await secs(0.2)
	p.auto = {"interact_once": true}
	await secs(0.2)
	p.auto = {"move_fwd": 1.0, "up": 1.0}
	await secs(4.0)
	p.auto = {"move_fwd": 1.0, "up": 1.0, "move_left": 0.6}
	await secs(2.0)
	await snap("27_player_flying")
	p.auto = {}

## about 40 s of film: overview, a street at the iso angle, people at a crossing, a flyer, a crowd running
func _short_tour() -> void:
	var h := CW.m(CW.HUB_PX["rust_brooklyn"])
	_all_lod0(Vector3(h.x, 0, h.y))
	_iso_at(Vector3(h.x, 0, h.y), 46.0)
	await secs(6.0)
	await _crosswalk()
	await secs(3.0)
	var f = _fl(44.0)
	if f:
		follow = func(): return [f.pos - Basis(Vector3.UP, f.yaw) * Vector3(0, -5, 18), f.pos]
		await secs(7.0)
		follow = Callable()
	await _flee()


# ------------------------------------------------------------------ natural pedestrian motion (shots 30..36)
## arrows over every walker, coloured by heading (hue = compass direction): a herd would be one colour
var _arrows: Array = []
var _arrows_on := false

func _arrow_update() -> void:
	var k := 0
	if _arrows_on:
		for n in m.mgr.npcs:
			if n.visible and n.lod <= 1 and n.state == Npc.S.WALKING and n.vel.length() > 0.3 and n.position.distance_to(m.mgr.focus) < 45.0:
				if k >= _arrows.size():
					var mi := MeshInstance3D.new()
					var pm := PrismMesh.new()
					pm.size = Vector3(0.5, 0.9, 0.18)
					mi.mesh = pm
					var mt := StandardMaterial3D.new()
					mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
					mi.material_override = mt
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					add_child(mi)
					_arrows.append(mi)
				var a: MeshInstance3D = _arrows[k]
				k += 1
				var hd := atan2(n.vel.x, n.vel.z)
				a.visible = true
				a.global_position = n.position + Vector3(0, 2.3, 0)
				a.rotation = Vector3(-PI * 0.5, hd + PI, 0)       # prism tip points along the heading
				(a.material_override as StandardMaterial3D).albedo_color = Color.from_hsv(fposmod(hd / TAU, 1.0), 0.9, 1.0)
	for i in range(k, _arrows.size()):
		_arrows[i].visible = false

func _npc_motion() -> void:
	m.mgr.lock_focus = true
	# densest street spot (most walkers within 30 m) after letting the city run
	await secs(40.0, 8.0)
	var best := Vector3.ZERO
	var bc := -1
	for n in m.mgr.npcs:
		if n.state != Npc.S.WALKING:
			continue
		var c := 0
		for o in m.mgr.npcs:
			if o.state == Npc.S.WALKING and o.position.distance_squared_to(n.position) < 900.0:
				c += 1
		if c > bc:
			bc = c
			best = n.position
	_all_lod0(best)
	_arrows_on = true
	set_process(true)
	_iso_at(best, 60.0)
	await secs(0.4)
	await snap("30_npc_walkers_heading_colours_no_herd")
	_iso_at(best, 36.0)
	await secs(6.0, 1.0)
	await snap("31_npc_walkers_heading_colours_6s_later")
	_arrows_on = false
	_arrow_update()
	# a person pausing to look around
	await until(func(): return _npc_by(Npc.S.PAUSE) != null, 120.0, 8.0)
	var ps = _npc_by(Npc.S.PAUSE)
	if ps:
		_all_lod0(ps.position)
		follow = func(): return [ps.position + Vector3(2.6, 1.7, 2.6), ps.position + Vector3(0, 1.1, 0)]
		await secs(0.8)
		await snap("32_npc_pause_look_around")
		follow = Callable()
	# window shopping: standing at a door looking at it
	await until(func():
		for n in m.mgr.npcs:
			if n.state == Npc.S.IDLE and n.goal_kind == "window" and n.visible and n.speed < 0.05:
				return true
		return false, 200.0, 8.0)
	var ws = null
	for n in m.mgr.npcs:
		if n.state == Npc.S.IDLE and n.goal_kind == "window" and n.visible and n.speed < 0.05:
			ws = n
			break
	if ws:
		_all_lod0(ws.position)
		var fv := Vector3(sin(ws.yaw), 0, cos(ws.yaw))
		follow = func(): return [ws.position - fv * 3.0 + Vector3(fv.z, 0, -fv.x) * 1.6 + Vector3(0, 1.6, 0), ws.position + fv * 0.6 + Vector3(0, 1.2, 0)]
		await secs(0.8)
		await snap("33_npc_window_shopping")
		follow = Callable()
	# a walking group
	await until(func():
		for n in m.mgr.npcs:
			if n.state == Npc.S.WALKING and n.leader != null and n.visible and n.vel.length() > 0.8:
				return true
		return false, 300.0, 8.0)
	var gl = null
	for n in m.mgr.npcs:
		if n.state == Npc.S.WALKING and n.leader != null and n.visible and n.vel.length() > 0.8:
			gl = n.leader
			break
	if gl:
		_all_lod0(gl.position)
		follow = func():
			var fv := Vector3(sin(gl.yaw), 0, cos(gl.yaw))
			return [gl.position - fv * 4.5 + Vector3(fv.z, 0, -fv.x) * 2.2 + Vector3(0, 2.2, 0), gl.position + fv * 1.0 + Vector3(0, 1.0, 0)]
		await secs(1.0)
		await snap("34_npc_walking_group")
		follow = Callable()
	# two people passing in opposite directions on one street
	await until(func(): return _pair_passing() != [], 300.0, 8.0)
	var pr: Array = _pair_passing()
	if pr != []:
		var a = pr[0]
		var b = pr[1]
		_all_lod0(a.position)
		follow = func():
			var mid: Vector3 = (a.position + b.position) * 0.5
			var ax: Vector3 = (b.position - a.position)
			ax.y = 0
			ax = ax.normalized()
			return [mid + Vector3(ax.z, 0, -ax.x) * 5.0 + Vector3(0, 2.0, 0), mid + Vector3(0, 1.0, 0)]
		await secs(0.3)
		await snap("35_npc_passing_head_on_side_step")
		follow = Callable()
	print("DONE_NPC_SHOTS ", shots)

func _pair_passing() -> Array:
	for a in m.mgr.npcs:
		if not (a.visible and a.state == Npc.S.WALKING and a.lod == 0 and a.vel.length() > 0.8):
			continue
		for b in m.mgr.npcs:
			if b == a or not (b.visible and b.state == Npc.S.WALKING and b.vel.length() > 0.8):
				continue
			var d: float = a.position.distance_to(b.position)
			if d < 2.6 and d > 0.7 and a.vel.normalized().dot(b.vel.normalized()) < -0.8:
				return [a, b]
	return []
