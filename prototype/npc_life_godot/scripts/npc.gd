extends Node3D
## One pedestrian. All motion goes through `speed` (smoothed) + `yaw` (turn-rate limited) so nothing
## teleports or pops; the animation tree gets the real ground speed so feet match the ground.
const Character := preload("res://scripts/character.gd")
const City := preload("res://scripts/city.gd")
const Schedule := preload("res://brain/schedule.gd")

enum S { HIDDEN, IDLE, WALKING, ARRIVE, WAIT_CROSS, TURN_SEAT, SIT_ENTER, SITTING, SIT_EXIT,
	TALK_WAIT, TALKING, STOP_WAIT, RIDING, FLINCH, FLEE }

const ACCEL := 2.2
const DECEL := 3.5
const TURN_RATE := 6.0

var mgr
var city
var id := 0
var district := "Neon Market"
var rig
var proxy: MeshInstance3D
var agent: NavigationAgent3D
var state: int = S.HIDDEN
var lod := 0
var speed := 0.0
var yaw := 0.0
var walk_speed := 1.2
var safe_vel := Vector3.ZERO
var have_safe := false
var goal := Vector3.ZERO
var goal_kind := ""
var goal_arg = null
var timer := 0.0
var home_door := Vector3.ZERO
var work: Dictionary = {}
var ws := 7.0       # wake hour
var ss := 23.0      # sleep hour
var slot := ""
var look_yaw := 0.0
var seat_idx := -1
var talk_spot := -1
var talk_slot := 0
var pair_t := 0.0
var stop_idx := -1
var stop_spot := -1
var ride_dest := -1
var pending := false
var react_t := 0.0
var react_src := Vector3.ZERO
var flee_after_exit := false
var flee_t := 0.0
var variant_t := 0.0
var sit_talk_t := 0.0
var frame_i := 0
var last_pos := Vector3.ZERO
var teleports := 0       # test counter: frames with an impossible jump
var max_step := 0.0
var spawned_flag := false # set when (re)appearing from a door, so tests ignore that jump
var snap_t := 0.0

func setup(m, i: int, dn: String, female: bool, rng: RandomNumberGenerator) -> void:
	mgr = m
	city = m.city
	id = i
	district = dn
	name = "NPC_%d" % i
	var pal := [Color(0.85, 0.2, 0.5), Color(0.2, 0.7, 0.9), Color(0.9, 0.7, 0.3), Color(0.5, 0.35, 0.8),
		Color(0.3, 0.8, 0.5), Color(0.8, 0.8, 0.85), Color(0.9, 0.4, 0.2), Color(0.25, 0.3, 0.55)]
	if dn == "Tower Row":
		pal = [Color(0.8, 0.9, 0.95), Color(0.3, 0.8, 0.9), Color(0.9, 0.9, 1.0)]
	rig = Character.new()
	add_child(rig)
	rig.setup(female, pal[rng.randi() % pal.size()], rng.randf_range(0.94, 1.06))
	proxy = MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.25
	cm.height = 1.7
	proxy.mesh = cm
	var pm := StandardMaterial3D.new()
	pm.albedo_color = rig.mesh.material_override.albedo_color
	proxy.material_override = pm
	proxy.position.y = 0.85
	proxy.visible = false
	proxy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(proxy)
	agent = NavigationAgent3D.new()
	agent.radius = 0.38
	agent.height = 1.8
	agent.path_desired_distance = 0.45
	agent.target_desired_distance = 0.5
	agent.max_speed = 6.0
	agent.neighbor_distance = 5.0
	agent.max_neighbors = 6
	agent.time_horizon_agents = 1.6
	agent.avoidance_enabled = true
	agent.path_height_offset = 0.0
	add_child(agent)
	agent.velocity_computed.connect(_on_safe_velocity)
	walk_speed = rng.randf_range(1.0, 1.35) if dn != "Tower Row" else rng.randf_range(1.25, 1.5)
	# sleep window by district: Tower Row sleeps early (empty at night), Neon Market is a night market
	var base = {"Tower Row": [6.5, 21.5], "Neon Market": [11.0, 3.5], "Home Stacks": [7.0, 23.5],
		"Old Rail Yard": [8.0, 1.0], "Low Docks": [7.5, 0.5]}[dn]
	ws = base[0] + rng.randf_range(-1.5, 1.5)
	ss = base[1] + rng.randf_range(-1.0, 1.0)
	visible = false

func _on_safe_velocity(v: Vector3) -> void:
	safe_vel = v
	have_safe = true

# --------------------------------------------------------------- schedule
func activity(h: float) -> String:
	return Schedule.activity(h, ws, ss)

func _slot_now() -> String:
	return activity(mgr.hour)

# --------------------------------------------------------------- placement
func place(p: Vector3, face_yaw: float) -> void:
	position = p
	yaw = face_yaw
	rotation.y = yaw
	last_pos = p
	speed = 0.0
	have_safe = false

func start_hidden(t: float) -> void:
	state = S.HIDDEN
	timer = t
	visible = false
	agent.avoidance_enabled = false

func appear(p: Vector3, face_yaw: float) -> void:
	place(p, face_yaw)
	visible = true
	spawned_flag = true
	state = S.IDLE
	timer = 0.3
	rig.go("Move")
	rig.set_speed(0.0)
	_apply_lod()

func nearest_door() -> Vector3:
	return home_door

# --------------------------------------------------------------- goals
func go_to(p: Vector3, kind: String, arg = null) -> void:
	goal = p
	goal_kind = kind
	goal_arg = arg
	agent.target_position = p
	state = S.WALKING
	rig.go("Move")

func plan_next() -> void:
	slot = _slot_now()
	_release_all()
	if slot == "home":
		go_to(home_door, "hide")
	elif slot == "work" and not work.is_empty():
		go_to(work["pos"], "post")
	else:
		_choose_hang()

## scripted: send this person to sit on a given seat (used by the director and tests)
func cmd_sit(idx: int) -> void:
	_release_all()
	pending = false
	slot = _slot_now()
	var s2: Dictionary = city.seats[idx]
	s2["occ"] = self
	seat_idx = idx
	go_to(s2["pos"] + s2["fwd"] * 0.33, "seat", idx)

func _release_all() -> void:
	if seat_idx >= 0:
		city.seats[seat_idx]["occ"] = null
		seat_idx = -1
	if talk_spot >= 0:
		city.talk_spots[talk_spot]["occ"][talk_slot] = null
		talk_spot = -1
	if stop_idx >= 0:
		city.stops[stop_idx]["spots"][stop_spot]["occ"] = null
		stop_idx = -1

func _choose_hang() -> void:
	var r: float = mgr.rng.randf()
	var w_seat := 0.3
	var w_talk := 0.3 if district == "Neon Market" else 0.2
	var w_stop := 0.12
	if r < w_seat and _try_seat():
		return
	if r < w_seat + w_talk and _try_talk():
		return
	if r < w_seat + w_talk + w_stop and _try_stop():
		return
	_wander()

func _try_seat() -> bool:
	var best := -1
	var bd := 1e9
	for k in city.seats.size():
		var s: Dictionary = city.seats[k]
		if s["occ"] != null:
			continue
		var d = position.distance_to(s["pos"]) + mgr.rng.randf() * 25.0
		if s["district"] != district:
			d += 40.0
		if d < bd:
			bd = d
			best = k
	if best < 0 or bd > 130.0:
		return false
	var s2: Dictionary = city.seats[best]
	s2["occ"] = self
	seat_idx = best
	go_to(s2["pos"] + s2["fwd"] * 0.33, "seat", best)
	return true

func _try_talk() -> bool:
	var best := -1
	var bd := 1e9
	var bslot := 0
	for k in city.talk_spots.size():
		var t: Dictionary = city.talk_spots[k]
		var sl := -1
		if t["occ"][0] == null and t["occ"][1] != null:
			sl = 0
		elif t["occ"][1] == null and t["occ"][0] != null:
			sl = 1
		elif t["occ"][0] == null and t["occ"][1] == null:
			sl = mgr.rng.randi() % 2
		if sl < 0:
			continue
		var p: Vector3 = t["a"] if sl == 0 else t["b"]
		var d = position.distance_to(p) + mgr.rng.randf() * 20.0
		if t["occ"][1 - sl] != null:
			d -= 40.0   # someone waits: join them
		if d < bd:
			bd = d
			best = k
			bslot = sl
	if best < 0:
		return false
	talk_spot = best
	talk_slot = bslot
	city.talk_spots[best]["occ"][bslot] = self
	var t2: Dictionary = city.talk_spots[best]
	go_to(t2["a"] if bslot == 0 else t2["b"], "talk", best)
	return true

func _try_stop() -> bool:
	var best := -1
	var bd := 1e9
	for k in city.stops.size():
		var s: Dictionary = city.stops[k]
		var d = position.distance_to(s["world"]) + mgr.rng.randf() * 30.0
		if s["kind"] == "maglev":
			d -= 20.0
		if d < bd:
			bd = d
			best = k
	if best < 0:
		return false
	var s2: Dictionary = city.stops[best]
	for q in s2["spots"].size():
		if s2["spots"][q]["occ"] == null:
			s2["spots"][q]["occ"] = self
			stop_idx = best
			stop_spot = q
			go_to(s2["spots"][q]["pos"], "stop", best)
			return true
	return false

func _wander() -> void:
	var b: Dictionary = city.blocks[mgr.rng.randi() % 9]
	if mgr.rng.randf() < 0.7:
		for k in 6:
			var c: Dictionary = city.blocks[mgr.rng.randi() % 9]
			if c["district"] == district:
				b = c
				break
	go_to(city.random_ring_point(b, mgr.rng), "wander")

# --------------------------------------------------------------- reactions
func react(src: Vector3, delay: float) -> void:
	if state == S.HIDDEN or state == S.RIDING or state == S.FLEE or state == S.FLINCH or pending:
		return
	pending = true
	react_t = delay
	react_src = src

func _begin_react() -> void:
	pending = false
	if state in [S.SITTING, S.SIT_ENTER, S.SIT_EXIT]:
		flee_after_exit = true
		if state != S.SIT_EXIT:
			rig.go("Move")
			state = S.SIT_EXIT
		return
	_release_all()
	state = S.FLINCH
	rig.go("Hit")
	# turn away from the source
	timer = 0.6

func _start_flee() -> void:
	_release_all()
	state = S.FLEE
	flee_t = 11.0
	rig.go("Move")
	var away := position - react_src
	away.y = 0
	if away.length() < 0.1:
		away = Vector3(mgr.rng.randf() - 0.5, 0, mgr.rng.randf() - 0.5)
	away = away.normalized()
	var base := atan2(away.x, away.z)
	var best := position
	var bd := -1.0
	for k in 7:
		var a := base + (k - 3) * 0.4
		var cand = city.nav_point(position + Vector3(sin(a), 0, cos(a)) * 32.0)
		var sc = cand.distance_to(react_src) + mgr.rng.randf() * 6.0
		if sc > bd:
			bd = sc
			best = cand
	goal = best
	goal_kind = "flee"
	agent.target_position = best
	# the panic spreads to people nearby
	for n in mgr.npcs:
		if n != self and n.state != S.HIDDEN and n.position.distance_squared_to(position) < 49.0 and mgr.rng.randf() < 0.8:
			n.react(react_src, mgr.rng.randf_range(0.15, 0.7))

# --------------------------------------------------------------- per-frame
func _apply_lod() -> void:
	if state == S.HIDDEN or state == S.RIDING:
		visible = false
		return
	visible = lod <= 3
	rig.visible = lod <= 1
	proxy.visible = lod == 2 or (lod == 3 and false)
	if lod == 3:
		visible = false
	agent.avoidance_enabled = lod == 0 and state in [S.WALKING, S.WAIT_CROSS, S.FLEE]

func set_lod(l: int) -> void:
	if l != lod:
		lod = l
		_apply_lod()

func tick(dt: float) -> void:
	frame_i += 1
	if state == S.HIDDEN:
		timer -= dt
		if timer <= 0.0 and _slot_now() != "home":
			_leave_home()
		return
	if state == S.RIDING:
		_riding(dt)
		return
	# slot change -> re-plan (not while in a panic)
	if frame_i % 30 == id % 30 and state in [S.IDLE, S.WALKING, S.STOP_WAIT, S.WAIT_CROSS, S.SITTING, S.TALK_WAIT, S.TALKING]:
		if _slot_now() != slot and goal_kind != "hide":
			if state == S.SITTING:
				timer = 0.0
			elif state in [S.IDLE, S.WALKING, S.STOP_WAIT, S.WAIT_CROSS, S.TALK_WAIT, S.TALKING]:
				plan_next()
	if pending:
		react_t -= dt
		if react_t <= 0.0:
			_begin_react()
	match state:
		S.IDLE:
			_move(dt, 0.0)
			timer -= dt
			variant_t -= dt
			if variant_t <= 0.0 and timer > 3.0:
				variant_t = randf_range(6.0, 14.0)
				rig.go(["Move", "Move", "Phone", "Fold"][randi() % 4])
			if timer <= 0.0:
				rig.go("Move")
				plan_next()
		S.WALKING:
			_walk(dt)
		S.ARRIVE:
			_arrive_move(dt)
		S.WAIT_CROSS:
			_move(dt, 0.0)
			if city.ped_may_cross(_wait_axis):
				state = S.WALKING
		S.TURN_SEAT:
			_move(dt, 0.0)
			var f: Vector3 = city.seats[seat_idx]["fwd"]
			_turn_to(atan2(f.x, f.z), dt)
			if absf(wrapf(atan2(f.x, f.z) - yaw, -PI, PI)) < 0.12:
				rig.go("SitIdle")
				state = S.SIT_ENTER
				timer = 3.0
		S.SIT_ENTER:
			timer -= dt
			if rig.cur() == "SitIdle" or timer <= 0.0:
				state = S.SITTING
				timer = randf_range(25.0, 80.0)
				sit_talk_t = randf_range(4.0, 10.0)
		S.SITTING:
			timer -= dt
			sit_talk_t -= dt
			var nb: int = city.seats[seat_idx]["nb"]
			if sit_talk_t <= 0.0:
				sit_talk_t = randf_range(5.0, 12.0)
				if nb >= 0 and city.seats[nb]["occ"] != null and city.seats[nb]["occ"].state == S.SITTING:
					rig.go("SitTalk" if rig.cur() == "SitIdle" else "SitIdle")
				else:
					rig.go("SitIdle")
			if timer <= 0.0:
				rig.go("Move")
				state = S.SIT_EXIT
		S.SIT_EXIT:
			if rig.cur() == "Move":
				if flee_after_exit:
					flee_after_exit = false
					_start_flee()
				else:
					state = S.IDLE
					timer = 0.4
					_release_all()
		S.TALK_WAIT:
			_move(dt, 0.0)
			var t: Dictionary = city.talk_spots[talk_spot]
			var partner = t["occ"][1 - talk_slot]
			timer -= dt
			if partner != null:
				var pp: Vector3 = partner.position
				_turn_to(atan2(pp.x - position.x, pp.z - position.z), dt)
				if partner.state == S.TALK_WAIT or partner.state == S.TALKING:
					if partner.state == S.TALK_WAIT and id < partner.id:
						pair_t = randf_range(12.0, 30.0)
						partner.pair_t = pair_t
						partner.state = S.TALKING
						partner.rig.go("Talk")
						state = S.TALKING
						rig.go("Talk")
			if timer <= 0.0 and state == S.TALK_WAIT:
				_release_all()
				rig.go("Move")
				plan_next()
		S.TALKING:
			_move(dt, 0.0)
			pair_t -= dt
			var t2: Dictionary = city.talk_spots[talk_spot]
			var pr = t2["occ"][1 - talk_slot]
			if pr != null:
				_turn_to(atan2(pr.position.x - position.x, pr.position.z - position.z), dt)
			if pair_t <= 0.0 or pr == null or (pr.state != S.TALKING and pr.state != S.TALK_WAIT):
				rig.go("Move")
				_release_all()
				state = S.IDLE
				timer = 0.5
		S.STOP_WAIT:
			_move(dt, 0.0)
			timer -= dt
			variant_t -= dt
			if variant_t <= 0.0:
				variant_t = randf_range(5.0, 12.0)
				rig.go(["Move", "Phone", "Fold"][randi() % 3])
			var st: Dictionary = city.stops[stop_idx]
			if st["kind"] == "maglev" and mgr.air.dwelling_station == st["station"] and mgr.air.train_dwell > 4.0:
				_board(st)
			elif timer <= 0.0:
				rig.go("Move")
				_release_all()
				plan_next()
		S.FLINCH:
			_move(dt, 0.0)
			timer -= dt
			if timer <= 0.0 and rig.cur() == "Move":
				_start_flee()
		S.FLEE:
			flee_t -= dt
			_walk(dt)
			if flee_t <= 0.0 or (agent.is_navigation_finished() and flee_t < 8.0):
				state = S.IDLE
				timer = randf_range(2.0, 5.0)
				rig.go("Move")
	_post(dt)

var _wait_axis := "x"

func _leave_home() -> void:
	appear(home_door, yaw)
	plan_next()

func _board(st: Dictionary) -> void:
	# walk into the station entrance; handled as hide at the door
	go_to(st["entry"], "board", st["station"])

func _riding(dt: float) -> void:
	timer -= dt
	var a = mgr.air
	if (a.dwelling_station == ride_dest and a.train_dwell > 3.0) or timer < -60.0:
		var st: Dictionary = {}
		for s in city.stops:
			if s["kind"] == "maglev" and s["station"] == ride_dest:
				st = s
		appear(st["entry"], yaw)
		plan_next()

func _post(dt: float) -> void:
	# look at the player, animate, move bookkeeping
	var want := 0.0
	if state in [S.IDLE, S.STOP_WAIT, S.TALK_WAIT, S.WAIT_CROSS, S.WALKING] and lod <= 1:
		var pp: Vector3 = mgr.player_pos
		var d := pp - position
		d.y = 0
		var dist := d.length()
		if dist < 8.0 and dist > 0.3:
			var rel := wrapf(atan2(d.x, d.z) - yaw, -PI, PI)
			if absf(rel) < 1.9:
				want = clampf(rel, -1.0, 1.0)
	look_yaw = move_toward(look_yaw, want, 3.5 * dt)
	if lod <= 1:
		rig.set_look(look_yaw)
		rig.set_speed(speed)
		if lod == 0:
			rig.advance(dt)
		elif frame_i % 3 == id % 3:
			rig.advance(dt * 3.0)
	rotation.y = yaw
	position.y = City.CURB
	var step := position.distance_to(last_pos)
	if not spawned_flag:
		if step > max_step:
			max_step = step
		if step > maxf(6.5 * dt, 0.15):
			teleports += 1
			if mgr.debug:
				print("JUMP npc ", id, " state ", state, " goal ", goal_kind, " step ", step, " lod ", lod, " pos ", position, " nav ", city.nav_point(position), " next ", agent.get_next_path_position(), " speed ", speed, " goal ", goal)
	spawned_flag = false
	last_pos = position
	if proxy.visible:
		proxy.position.y = 0.85

func _turn_to(target_yaw: float, dt: float) -> void:
	var d := wrapf(target_yaw - yaw, -PI, PI)
	yaw += clampf(d, -TURN_RATE * dt, TURN_RATE * dt)

func _move(dt: float, target_speed: float) -> void:
	if speed < target_speed:
		speed = minf(speed + ACCEL * dt, target_speed)
	else:
		speed = maxf(speed - DECEL * dt, target_speed)

# --------------------------------------------------------------- walking
func _crosswalk_gate() -> bool:
	# true if we must hold at the curb: the next step enters a crossing whose light says no
	var dirv := Vector3(sin(yaw), 0, cos(yaw))
	var ahead := position + dirv * 0.8
	for cw in city.crosswalks_near(position):
		var r: Rect2 = cw["rect"]
		var road: Rect2
		if cw["axis"] == "x":
			road = Rect2(r.position.x, cw["c"].z - 5.0, r.size.x, 10.0)
		else:
			road = Rect2(cw["c"].x - 5.0, r.position.y, 10.0, r.size.y)
		var p2 := Vector2(position.x, position.z)
		if not road.has_point(p2) and road.grow(0.1).has_point(Vector2(ahead.x, ahead.z)):
			if not city.ped_may_cross(cw["axis"]):
				_wait_axis = cw["axis"]
				return true
	return false

func _walk(dt: float) -> void:
	var fleeing := state == S.FLEE
	var tspeed := 4.6 if fleeing else walk_speed
	var p := position
	var nxt := agent.get_next_path_position()
	var d := nxt - p
	d.y = 0
	var gd := goal - p
	gd.y = 0
	if state == S.WALKING and gd.length() < 0.9 and goal_kind != "wander" and goal_kind != "flee":
		state = S.ARRIVE
		return
	if state == S.WALKING and (agent.is_navigation_finished() or gd.length() < 0.6):
		_on_arrive()
		return
	if d.length() < 0.05:
		d = gd
	var desired := d.normalized() if d.length() > 0.001 else Vector3(sin(yaw), 0, cos(yaw))
	if not fleeing and state == S.WALKING and _crosswalk_gate():
		state = S.WAIT_CROSS
		return
	# avoidance (LOD0): hand our wanted velocity to the server, use the answer next frame
	var vwant := desired * tspeed
	if agent.avoidance_enabled:
		agent.velocity = vwant
		if have_safe and safe_vel.length() > 0.05:
			var sd := safe_vel
			sd.y = 0
			desired = desired.lerp(sd.normalized(), 0.7).normalized()
			tspeed = minf(tspeed, maxf(sd.length() + 0.3, 0.4))
	var ty := atan2(desired.x, desired.z)
	var diff := absf(wrapf(ty - yaw, -PI, PI))
	# slow down while turning sharply, so we do not skate sideways
	var turn_slow := 1.0 if diff < 0.7 else (0.35 if diff < 1.6 else 0.0)
	_turn_to(ty, dt)
	_move(dt, tspeed * turn_slow)
	position += Vector3(sin(yaw), 0, cos(yaw)) * speed * dt
	_snap_nav(dt)

func _snap_nav(dt: float) -> void:
	# avoidance can push people off the walkable area: ease them back (max 1.5 m/s, never a jump)
	if lod != 0:
		return
	var q: Vector3 = city.nav_point(position)
	var off := Vector2(q.x - position.x, q.z - position.z)
	var l := off.length()
	if l > 0.04:
		off = off / l * minf(l, 1.5 * dt)
		position.x += off.x
		position.z += off.y

func _arrive_move(dt: float) -> void:
	var gd := goal - position
	gd.y = 0
	var dist := gd.length()
	var ty := atan2(gd.x, gd.z)
	if dist > 0.05:
		_turn_to(ty, dt)
	var diff := absf(wrapf(ty - yaw, -PI, PI))
	var tspeed := minf(1.0, maxf(dist * 2.0, 0.25)) * (1.0 if diff < 0.5 else 0.0)
	_move(dt, tspeed)
	var step := minf(speed * dt, dist)
	position += Vector3(sin(yaw), 0, cos(yaw)) * step
	if dist < 0.06 or (dist < 0.2 and speed < 0.05 and diff < 0.5):
		_on_arrive()

func _on_arrive() -> void:
	speed = 0.0
	match goal_kind:
		"hide":
			_release_all()
			state = S.HIDDEN
			visible = false
			timer = randf_range(5.0, 15.0)
			agent.avoidance_enabled = false
		"board":
			_release_all()
			state = S.RIDING
			visible = false
			ride_dest = (int(goal_arg) + 1 + randi() % 4) % 5
			timer = 0.0
			agent.avoidance_enabled = false
		"seat":
			state = S.TURN_SEAT
		"talk":
			state = S.TALK_WAIT
			timer = 25.0
		"stop":
			state = S.STOP_WAIT
			timer = randf_range(25.0, 70.0)
			variant_t = randf_range(2.0, 6.0)
		"post":
			state = S.IDLE
			timer = randf_range(20.0, 45.0)
		_:
			state = S.IDLE
			timer = randf_range(2.0, 9.0)
	if state != S.HIDDEN:
		_apply_lod()
