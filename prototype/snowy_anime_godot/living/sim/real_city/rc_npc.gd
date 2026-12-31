extends Node3D
## (real_city copy of scripts/npc.gd: same behaviour, district tables and walk targets come from the city)
## One pedestrian. All motion goes through `speed` (smoothed) + `yaw` (turn-rate limited) so nothing
## teleports or pops; the animation tree gets the real ground speed so feet match the ground.
const Character := preload("res://living/sim/scripts/character.gd")
const GROUND := 0.08
# the CC0 rigs are 1.83 m (male) / 1.81 m (female); the city sets people at 1.75 m (city.gd CHAR_H, doors 2.2-2.4 m)
const HUMAN_SCALE := 0.956
var hs := 1.0
const Schedule := preload("res://living/sim/brain/schedule.gd")
const CW := preload("res://city/city_world.gd")

enum S { HIDDEN, IDLE, WALKING, ARRIVE, WAIT_CROSS, TURN_SEAT, SIT_ENTER, SITTING, SIT_EXIT,
	TALK_WAIT, TALKING, STOP_WAIT, RIDING, FLINCH, FLEE, PAUSE }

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

# ---- personality (set once in setup): everybody walks, waits and looks differently
var pace := 1.25          # preferred walking speed, m/s
var patience := 0.5       # 0 impatient .. 1 patient: red lights, queues, stuck tolerance
var dwell_mul := 1.0      # multiplies every standing / sitting / chatting time
var curiosity := 0.5      # pauses, look-arounds, window shopping
var sociability := 0.5    # talk spots, walking in a group
var restless := 0.5       # many short trips vs few long ones
var trip_pref := 60.0     # preferred length of a wander trip, m
var space := 0.45         # personal-space radius, m
var side_pref := 1.0      # which side this person passes on (+1 right, -1 left)
var gait_phase := 0.0
var weave := 0.1          # low-frequency heading wobble, rad
# ---- plans
var agenda: Array = []    # upcoming stop kinds, e.g. ["window", "visit", "seat"]
var on_break := false
var exit_pos := Vector3.ZERO   # set while visiting a building: where to come out again
var face_to := Vector3.ZERO    # when set, stand facing this point on arrival
var leader = null
var followers: Array = []
var foff := Vector2.ZERO
var pause_in := 10.0
var pause_kind := "look"
var look_t := 0.0
var look_goal := 0.0
var idle_yaw := 0.0
var idle_turn_t := 3.0
var glance := 0.0
var glance_t := 2.0
# ---- motion safety
var vel := Vector3.ZERO
var _clear_p := Vector3(1e9, 0, 1e9)
var _clear_d := 0.0
var stuck_ref := Vector3.ZERO
var stuck_t := 1.0
var stuck_s := 0
var nudge_t := 0.0
var nudge_dir := Vector3.ZERO
var wait_t := 0.0
var blocked_n := 0
var recoveries := 0
var guard_hits := 0
var _slow := 1.0

# shared by all pedestrians (class level)
static var anti_herd := true            # tests switch it off to measure what it does
static var stat_stuck := 0
static var stat_recover := 0
static var stat_guard := 0              # steps the guard had to change or refuse
static var stat_ray := 0                # steps refused by the physics ray
static var stat_groups := 0
static var dbg: Array = []
static var prof_on := false
static var prof := {}
static var _g_frame := -1
static var _g_dirty := true
static var _g := {}                     # 3 m cells -> walkers, rebuilt once per physics frame
static var _furn_city = null
static var _poles := {}                 # 8 m cells -> thin solids (lamps, pylons) {c, r}
static var _furn := {}                  # 8 m cells -> benches / counters {c, ax, hx, hz}
static var _excl: Array[RID] = []
static var _rq_a: PhysicsRayQueryParameters3D
static var _rq_b: PhysicsRayQueryParameters3D
const GCELL := 3.0
const NAV_TOL := 0.12
const SOLID_MARGIN := 0.12
const BODY_R := 0.22

func setup(m, i: int, dn: String, female: bool, rng: RandomNumberGenerator) -> void:
	mgr = m
	city = m.city
	id = i
	district = dn
	name = "NPC_%d" % i
	var pal := [Color(0.85, 0.2, 0.5), Color(0.2, 0.7, 0.9), Color(0.9, 0.7, 0.3), Color(0.5, 0.35, 0.8),
		Color(0.3, 0.8, 0.5), Color(0.8, 0.8, 0.85), Color(0.9, 0.4, 0.2), Color(0.25, 0.3, 0.55)]
	if dn == "tower_core":
		pal = [Color(0.8, 0.9, 0.95), Color(0.3, 0.8, 0.9), Color(0.9, 0.9, 1.0)]
	rig = Character.new()
	add_child(rig)
	hs = HUMAN_SCALE * rng.randf_range(0.94, 1.06)
	rig.setup(female, pal[rng.randi() % pal.size()], hs)
	# Root cause of the moonwalk: Walk is on the blend space twice (walk, walk_fast) with separate clip clocks, so at
	# 1.0-1.8 m/s two out-of-phase copies of the same clip are mixed and the stride collapses. sync = one shared clock.
	var loco: AnimationNodeBlendSpace1D = ((rig.tree.tree_root as AnimationNodeStateMachine).get_node("Move") as AnimationNodeBlendTree).get_node("Loco")
	loco.sync = true
	proxy = MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.25
	cm.height = 1.7 * HUMAN_SCALE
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
	agent.avoidance_enabled = false   # Godot avoidance knows nothing about walls: we steer ourselves
	agent.path_height_offset = 0.0
	add_child(agent)
	agent.velocity_computed.connect(_on_safe_velocity)
	pace = clampf(rng.randfn(1.25, 0.2), 0.8, 1.75) + (0.1 if dn == "tower_core" else 0.0)
	walk_speed = pace
	patience = rng.randf()
	dwell_mul = exp(rng.randfn(0.0, 0.5))
	curiosity = rng.randf()
	sociability = rng.randf()
	restless = rng.randf()
	trip_pref = rng.randf_range(25.0, 120.0)
	space = rng.randf_range(0.38, 0.55)
	side_pref = 1.0 if rng.randf() < 0.85 else -1.0
	gait_phase = rng.randf() * TAU
	weave = rng.randf_range(0.04, 0.16)
	pause_in = rng.randf_range(4.0, 22.0)
	idle_yaw = rng.randf() * TAU
	# sleep window by district: Tower Row sleeps early (empty at night), Neon Market is a night market
	var base: Array = city.SLEEP[dn]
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
	spawned_flag = true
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
	exit_pos = Vector3.ZERO
	face_to = Vector3.ZERO
	if slot == "home":
		agenda.clear()
		on_break = false
		go_to(home_door, "hide")
		return
	if slot == "work" and not work.is_empty():
		if agenda.is_empty():
			if not on_break and mgr.rng.randf() < 0.25 + 0.35 * restless:
				agenda = [["window", "visit", "stop", "wander", "plaza"][mgr.rng.randi() % 5]]
				on_break = true
			else:
				on_break = false
				go_to(work["pos"], "post")
				return
		_start_kind(agenda.pop_front())
		return
	if agenda.is_empty():
		_gen_agenda()
	_start_kind(agenda.pop_front())

## a short list of different stops for the next hour or so (the person's own "schedule")
func _gen_agenda() -> void:
	agenda.clear()
	var n: int = 1 + mgr.rng.randi() % 3
	var last := ""
	for i in n:
		var k := _pick_kind()
		if k == last:
			k = "wander"
		agenda.append(k)
		last = k

func _pick_kind() -> String:
	var w := {
		"wander": 18.0 + 14.0 * restless,
		"window": 8.0 + 14.0 * curiosity,
		"visit": 8.0 + 8.0 * (1.0 - restless),
		"seat": 5.0 + 14.0 * (1.0 - restless),
		"talk": (6.0 if district != "rust_brooklyn" else 10.0) + 14.0 * sociability,
		"stop": 4.0 + 4.0 * (1.0 - restless),
		"plaza": 3.0 + 8.0 * sociability,
		"bridge": 1.0 + 5.0 * curiosity,
		"trip": 2.0 + 10.0 * restless,
	}
	var tot := 0.0
	for k in w:
		tot += w[k]
	var r: float = mgr.rng.randf() * tot
	for k in w:
		r -= w[k]
		if r <= 0.0:
			return k
	return "wander"

func _start_kind(kind: String) -> void:
	match kind:
		"seat":
			if _try_seat():
				return
		"talk":
			if _try_talk():
				return
		"stop":
			if _try_stop():
				return
		"window":
			if _try_door("window", 60.0 + 80.0 * restless, false):
				return
		"visit":
			if _try_door("visit", 70.0 + 120.0 * restless, true):
				return
		"plaza":
			var h := CW.m(CW.HUB_PX[district]) if CW.HUB_PX.has(district) else Vector2.ZERO
			var p: Vector3 = city.nav_point(Vector3(h.x, 0, h.y) + Vector3(mgr.rng.randf_range(-7, 7), 0, mgr.rng.randf_range(-7, 7)))
			if position.distance_to(p) > 10.0:
				go_to(p, "plaza")
				_maybe_group()
				return
		"bridge":
			if _try_bridge():
				return
		"trip":
			var d: String = city.DISTRICTS[mgr.rng.randi() % city.DISTRICTS.size()]
			go_to(city.random_walk_point(d, mgr.rng), "wander")
			_maybe_group()
			return
	_wander()

func _try_door(kind: String, reach: float, enter: bool) -> bool:
	if city.doors.is_empty():
		return false
	var best := -1
	var bs := 1e9
	for k in 6:
		var i: int = mgr.rng.randi() % city.doors.size()
		var dd: Dictionary = city.doors[i]
		var dist := position.distance_to(dd["pos"])
		if dist < 8.0:
			continue
		var s: float = absf(dist - reach) / reach + (0.0 if dd["district"] == district else 0.6) + mgr.rng.randf() * 0.4
		if s < bs:
			bs = s
			best = i
	if best < 0:
		return false
	var d2: Dictionary = city.doors[best]
	var f: Vector2 = d2["face"]
	if enter:
		go_to(d2["pos"], "visit", best)
	else:
		go_to(d2["pos"], "window", best)
		face_to = d2["pos"] + Vector3(-f.x, 0, -f.y) * 3.0
		_maybe_group()
	return true

func _try_bridge() -> bool:
	var cands := []
	for i in city.graph.edges.size():
		if city.graph.edges[i]["bridge"]:
			cands.append(i)
	if cands.is_empty():
		return false
	var i: int = cands[mgr.rng.randi() % cands.size()]
	var mid: Vector2 = (city.edge_a(i) + city.edge_b(i)) * 0.5
	var e: Dictionary = city.graph.edges[i]
	var nrm: Vector2 = (e["dir"] as Vector2).orthogonal()
	var p: Vector3 = city.nav_point(Vector3(mid.x, 0, mid.y) + Vector3(nrm.x, 0, nrm.y) * mgr.rng.randf_range(-1.5, 1.5))
	go_to(p, "view")
	face_to = p + Vector3(nrm.x, 0, nrm.y) * (3.0 if mgr.rng.randf() < 0.5 else -3.0)
	return true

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
	_leave_group()
	if seat_idx >= 0:
		city.seats[seat_idx]["occ"] = null
		seat_idx = -1
	if talk_spot >= 0:
		city.talk_spots[talk_spot]["occ"][talk_slot] = null
		talk_spot = -1
	if stop_idx >= 0:
		city.stops[stop_idx]["spots"][stop_spot]["occ"] = null
		stop_idx = -1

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
	if best < 0 or bd > 260.0:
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

## a random walk target. Candidates are scored on trip length (personal) and on NOT going with the
## crowd around us: that is what keeps a street from filling with people all heading the same way.
func _wander() -> void:
	var best := position
	var bs := 1e9
	var flow := _flow_near(position, 16.0) if anti_herd else Vector2.ZERO
	for i in 6:
		var d := district
		if mgr.rng.randf() >= 0.78:
			d = city.DISTRICTS[mgr.rng.randi() % city.DISTRICTS.size()]
		var p: Vector3 = city.random_walk_point(d, mgr.rng)
		var dv := Vector2(p.x - position.x, p.z - position.z)
		var dist := dv.length()
		if dist < 6.0:
			continue
		var s: float = absf(dist - trip_pref) / trip_pref + mgr.rng.randf() * 0.5
		s += flow.dot(dv / dist) * 1.6
		if s < bs:
			bs = s
			best = p
	if best == position:
		best = city.random_walk_point(district, mgr.rng)
	go_to(best, "wander")
	_maybe_group()

## mean unit heading of walkers within r metres (zero vector when there are few): the local flow
func _flow_near(p: Vector3, r: float) -> Vector2:
	_prep_grid()
	var sum := Vector2.ZERO
	var n := 0
	var cr := ceili(r / GCELL)
	var cx := floori(p.x / GCELL)
	var cz := floori(p.z / GCELL)
	for dx in range(-cr, cr + 1):
		for dz in range(-cr, cr + 1):
			for o in _g.get(Vector2i(cx + dx, cz + dz), []):
				if o != self and o.state == S.WALKING and o.speed > 0.4 and o.position.distance_squared_to(p) < r * r:
					sum += Vector2(o.vel.x, o.vel.z).normalized()
					n += 1
	return sum / (n + 2.0)

# --------------------------------------------------------------- walking groups
func _maybe_group() -> void:
	if leader != null or not followers.is_empty() or mgr.rng.randf() > 0.45 * sociability + 0.05:
		return
	var want := 1 + (1 if mgr.rng.randf() < 0.25 else 0)
	for n in mgr.npcs:
		if want <= 0:
			break
		if n == self or n.state != S.IDLE or n.leader != null or not n.followers.is_empty() or not n.visible:
			continue
		if n.position.distance_squared_to(position) > 14.0 * 14.0 or n.timer < 2.0 or n.sociability < 0.25:
			continue
		n._join(self)
		want -= 1

func _join(l) -> void:
	_release_all()
	agenda.clear()
	leader = l
	l.followers.append(self)
	stat_groups += 1
	foff = Vector2(mgr.rng.randf_range(-1.0, 1.0), mgr.rng.randf_range(-1.2, 0.1)).normalized() * mgr.rng.randf_range(0.9, 1.5)
	var gp: Vector3 = city.nav_point(l.goal + Vector3(foff.x, 0, foff.y))
	go_to(gp, "follow")
	face_to = l.face_to

func _leave_group() -> void:
	for f in followers:
		if is_instance_valid(f) and f.leader == self:
			f.leader = null
	followers.clear()
	if leader != null and is_instance_valid(leader):
		leader.followers.erase(self)
	leader = null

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
	agent.avoidance_enabled = false

func set_lod(l: int) -> void:
	if l != lod:
		lod = l
		_apply_lod()

func tick(dt: float) -> void:
	var tt := Time.get_ticks_usec() if prof_on else 0
	_tick(dt)
	if prof_on:
		prof["tick_total"] = prof.get("tick_total", 0) + Time.get_ticks_usec() - tt

func _tick(dt: float) -> void:
	frame_i += 1
	if id == 0:
		_g_dirty = true
	if frame_i == 2 and state != S.HIDDEN:
		rescue()
	if state == S.HIDDEN:
		timer -= dt
		if timer <= 0.0 and _slot_now() != "home":
			_leave_home()
		return
	if state == S.RIDING:
		_riding(dt)
		return
	# slot change -> re-plan (not while in a panic)
	if frame_i % 30 == id % 30 and state in [S.IDLE, S.WALKING, S.PAUSE, S.STOP_WAIT, S.WAIT_CROSS, S.SITTING, S.TALK_WAIT, S.TALKING]:
		if _slot_now() != slot and goal_kind != "hide":
			if state == S.SITTING:
				timer = 0.0
			elif state in [S.IDLE, S.WALKING, S.PAUSE, S.STOP_WAIT, S.WAIT_CROSS, S.TALK_WAIT, S.TALKING]:
				plan_next()
	if pending:
		react_t -= dt
		if react_t <= 0.0:
			_begin_react()
	match state:
		S.IDLE:
			_move(dt, 0.0)
			_idle_look(dt)
			timer -= dt
			variant_t -= dt
			if variant_t <= 0.0 and timer > 3.0:
				variant_t = randf_range(6.0, 14.0)
				rig.go(["Move", "Move", "Phone", "Fold"][randi() % 4])
			if leader != null:
				if not is_instance_valid(leader) or leader.state in [S.HIDDEN, S.FLEE, S.FLINCH, S.RIDING]:
					leader = null
			if timer <= 0.0:
				rig.go("Move")
				plan_next()
		S.WALKING:
			_walk(dt)
		S.ARRIVE:
			_arrive_move(dt)
		S.WAIT_CROSS:
			_move(dt, 0.0)
			wait_t += dt
			glance_t -= dt
			if city.ped_may_cross(_wait_axis):
				state = S.WALKING
				wait_t = 0.0
			elif wait_t > 40.0 + 90.0 * patience:     # tired of waiting: go somewhere else
				wait_t = 0.0
				agenda.clear()
				_release_all()
				_wander()
		S.PAUSE:
			_pause(dt)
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
	var tp := Time.get_ticks_usec() if prof_on else 0
	_post(dt)
	if prof_on:
		prof["post"] = prof.get("post", 0) + Time.get_ticks_usec() - tp

var _wait_axis := "x"

func _leave_home() -> void:
	var at := home_door
	if exit_pos != Vector3.ZERO:
		at = exit_pos
		exit_pos = Vector3.ZERO
	appear(at, yaw)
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

const FOOT_K := 1.35
var anim_v := 0.0
var lod_acc := 0.0
var _nav_ok := false

func _anim_speed(dt: float) -> void:
	# true ground speed (what the body really did last frame), lightly smoothed; never the commanded speed
	var real := position.distance_to(last_pos) / maxf(dt, 1e-4)
	anim_v = lerpf(anim_v, real, clampf(dt * 12.0, 0.0, 1.0))
	var v := anim_v / hs
	var pos := v
	var sc: float = rig.scale_for(v) * FOOT_K
	if v < 1.8:
		# walk clip foot speed (m/s at scale 1, weight 1) measured with test_foot_slide: 0.98 / FOOT_K.
		# Below that, weight and cadence both shrink with sqrt(v) so stride length and cadence ease to a stop together.
		var vw := 0.98 / FOOT_K
		sc = v / vw
		pos = 1.0
		if v < 0.12:
			sc = 0.05
			pos = 0.0            # dead zone: a body that is (nearly) still shows the idle pose, no stepping
		elif v < vw:
			sc = sqrt((v - 0.12) / (vw - 0.12))
			pos = sc
	rig.tree.set("parameters/Move/Loco/blend_position", clampf(pos, 0.0, 6.0))
	rig.tree.set("parameters/Move/Scale/scale", maxf(sc, 0.05))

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
	if want == 0.0 and state in [S.IDLE, S.WALKING, S.PAUSE, S.WAIT_CROSS, S.STOP_WAIT]:
		glance_t -= dt
		if glance_t <= 0.0:
			glance_t = randf_range(1.5, 6.0) / (0.4 + curiosity)
			glance = 0.0 if randf() < 0.35 else randf_range(-0.9, 0.9)
		want = glance
	look_yaw = move_toward(look_yaw, want, 3.5 * dt)
	if lod <= 1:
		rig.set_look(look_yaw)
		_anim_speed(dt)
		if lod == 0:
			rig.advance(dt)
		else:
			lod_acc += dt   # LOD 1: every 2nd frame, with the exact time it missed (no speed-up, no frozen pose)
			if frame_i % 2 == id % 2:
				rig.advance(lod_acc)
				lod_acc = 0.0
	rotation.y = yaw
	position.y = GROUND
	var step := position.distance_to(last_pos)
	if not spawned_flag:
		if step > max_step:
			max_step = step
		if step > maxf(6.5 * dt, 0.6):
			teleports += 1
			if mgr.debug:
				print("JUMP npc ", id, " state ", state, " goal ", goal_kind, " step ", step, " lod ", lod, " pos ", position, " nav ", city.nav_point(position), " next ", agent.get_next_path_position(), " speed ", speed, " goal ", goal)
	spawned_flag = false
	last_pos = position
	if proxy.visible:
		proxy.position.y = 0.85

func _turn_to(target_yaw: float, dt: float) -> void:
	var d := wrapf(target_yaw - yaw, -PI, PI)
	# slow bodies turn slowly: a fast pivot on planted feet drags the feet sideways. Panic keeps the fast turn.
	var rate := TURN_RATE if state == S.FLEE else clampf(1.0 + speed * 1.1, 1.0, 2.6)
	yaw += clampf(d, -rate * dt, rate * dt)

func _move(dt: float, target_speed: float) -> void:
	if speed < target_speed:
		speed = minf(speed + ACCEL * dt, target_speed)
	else:
		speed = maxf(speed - DECEL * dt, target_speed)

# --------------------------------------------------------------- walking
func _in_zone(cw: Dictionary, p: Vector3) -> bool:
	var c: Vector3 = cw["c"]
	var across: Vector2 = cw["dir"]
	var rel := Vector2(p.x - c.x, p.z - c.z)
	return absf(rel.dot(across)) < cw["hw"] - 1.2 and absf(rel.dot(Vector2(-across.y, across.x))) < 2.0

func _crosswalk_gate() -> bool:
	# true if we must hold at the kerb: the next step enters a crossing whose light says no
	var ahead := position + Vector3(sin(yaw), 0, cos(yaw)) * 0.8
	for cw in city.crosswalks_near(position):
		if _in_zone(cw, position):
			continue
		if _in_zone(cw, ahead) and not city.ped_may_cross(cw["axis"]):
			_wait_axis = cw["axis"]
			return true
	return false

func _cruise() -> float:
	var s := pace * (1.0 + 0.07 * sin(mgr.hour * 90.0 + gait_phase))   # slow drift in pace
	if leader != null and is_instance_valid(leader) and leader.state == S.WALKING:
		var d := position.distance_to(leader.position)
		s = leader.pace * clampf(d / 2.2, 0.55, 1.5)
	elif not followers.is_empty():
		var far := 0.0
		for f in followers:
			far = maxf(far, f.position.distance_to(position))
		if far > 4.0:
			s *= 0.65
	return s

func _walk(dt: float) -> void:
	var fleeing := state == S.FLEE
	var tspeed := 4.6 if fleeing else _cruise()
	var p := position
	var tg := Time.get_ticks_usec() if prof_on else 0
	var nxt := agent.get_next_path_position()
	if prof_on:
		prof["agent"] = prof.get("agent", 0) + Time.get_ticks_usec() - tg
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
		wait_t = 0.0
		state = S.WAIT_CROSS
		return
	# a little pause now and then: look around, check the phone (never on the road)
	if state == S.WALKING and gd.length() > 6.0:
		pause_in -= dt
		if pause_in <= 0.0:
			pause_in = randf_range(8.0, 28.0) / (0.4 + curiosity)
			if city.street_gap(Vector2(position.x, position.z), true) > 1.2 and not _near_crossing():
				_begin_pause()
				return
	# heading wobble (slow, personal) so two people never trace the same line
	if not fleeing:
		desired = desired.rotated(Vector3.UP, weave * sin(mgr.hour * 150.0 + gait_phase * 3.0))
	if nudge_t > 0.0:
		nudge_t -= dt
		desired = nudge_dir
	# steering: personal space, oncoming people, benches, the player, cars on a crossing
	var t1 := Time.get_ticks_usec() if prof_on else 0
	var v := _steer(desired * tspeed, desired)
	if prof_on:
		prof["steer"] = prof.get("steer", 0) + Time.get_ticks_usec() - t1
	var sp := v.length()
	if sp > 0.05:
		desired = v / sp
		tspeed = minf(tspeed, sp) if not fleeing else tspeed
	tspeed *= _yield_factor()
	var ty := atan2(desired.x, desired.z)
	var diff := absf(wrapf(ty - yaw, -PI, PI))
	# slow down while turning sharply, so we do not skate sideways
	var turn_slow := 1.0 if fleeing else clampf(1.5 - diff / 0.9, 0.0, 1.0)
	_turn_to(ty, dt)
	_move(dt, tspeed * turn_slow)
	_step(Vector3(sin(yaw), 0, cos(yaw)) * speed * dt, dt)
	_stuck_check(dt)

func _near_crossing() -> bool:
	for cw in city.crosswalks_near(position):
		if (cw["c"] as Vector3).distance_to(position) < 6.0:
			return true
	return false

func _begin_pause() -> void:
	state = S.PAUSE
	var r := randf()
	pause_kind = "phone" if r < 0.25 else ("shop" if r < 0.5 else "look")
	timer = randf_range(1.5, 5.0) * dwell_mul
	look_t = 0.0
	if pause_kind == "phone":
		rig.go("Phone")
	elif pause_kind == "shop":
		look_goal = yaw + (PI * 0.5 if randf() < 0.5 else -PI * 0.5)

func _pause(dt: float) -> void:
	_move(dt, 0.0)
	timer -= dt
	look_t -= dt
	if look_t <= 0.0 and pause_kind != "phone":
		look_t = randf_range(0.8, 2.2)
		if pause_kind == "look":
			look_goal = yaw + randf_range(-2.2, 2.2)
	if pause_kind != "phone":
		yaw += clampf(wrapf(look_goal - yaw, -PI, PI), -0.5 * dt, 0.5 * dt)
	if timer <= 0.0:
		rig.go("Move")
		state = S.WALKING

func _idle_look(dt: float) -> void:
	idle_turn_t -= dt
	if idle_turn_t <= 0.0:
		idle_turn_t = randf_range(2.5, 8.0) / (0.4 + curiosity)
		if face_to != Vector3.ZERO and randf() < 0.7:
			idle_yaw = atan2(face_to.x - position.x, face_to.z - position.z) + randf_range(-0.3, 0.3)
		elif goal_kind != "post":
			idle_yaw = yaw + randf_range(-1.8, 1.8)
	if goal_kind != "post" or face_to != Vector3.ZERO:
		yaw += clampf(wrapf(idle_yaw - yaw, -PI, PI), -0.5 * dt, 0.5 * dt)

# ---------------------------------------------------------------- steering
static func _prep_grid_for(npcs: Array) -> void:
	var f := Engine.get_physics_frames()
	if _g_frame == f and not _g_dirty:
		return
	_g_frame = f
	_g_dirty = false
	_g.clear()
	for n in npcs:
		if n.state == S.HIDDEN or n.state == S.RIDING:
			continue
		var k := Vector2i(floori(n.position.x / GCELL), floori(n.position.z / GCELL))
		if not _g.has(k):
			_g[k] = []
		_g[k].append(n)

func _prep_grid() -> void:
	_prep_grid_for(mgr.npcs)

## velocity we want to move with: the wanted velocity plus personal-space push (social force),
## a sidestep for people who would meet us head on, and a push away from benches / counters
func _steer(vwant: Vector3, dirn: Vector3) -> Vector3:
	if lod > 2:
		return vwant
	_prep_grid()
	var push := Vector2.ZERO
	var fwd := Vector2(dirn.x, dirn.z)
	var cx := floori(position.x / GCELL)
	var cz := floori(position.z / GCELL)
	var slow := 1.0
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for o in _g.get(Vector2i(cx + dx, cz + dz), []):
				if o == self:
					continue
				var rel := Vector2(o.position.x - position.x, o.position.z - position.z)
				var dist := rel.length()
				if dist > 3.0 or dist < 0.001:
					continue
				var away := -rel / dist
				var r: float = space + o.space
				push += away * 1.4 * exp((r - dist) / 0.3)          # social force: A * exp((r - d) / B)
				var ov := Vector2(o.vel.x, o.vel.z)
				var rv := ov - Vector2(vel.x, vel.z)
				var rv2 := rv.length_squared()
				if rv2 > 0.04:
					var tc := -rel.dot(rv) / rv2                      # time of closest approach
					if tc > 0.0 and tc < 2.5:
						var miss := rel + rv * tc
						if miss.length() < r + 0.25:
							# pass on our own side (right for most people): lanes form, but both ways
							var side := Vector2(fwd.y, -fwd.x) * side_pref
							if miss.length() > 0.05 and miss.normalized().dot(side) > 0.4:
								side = -side
							push += side * 0.9 * (1.0 - tc / 2.5)
				if dist < 1.3 and fwd.dot(rel / dist) > 0.7 and Vector2(o.vel.x, o.vel.z).length() < 0.3:
					slow = minf(slow, maxf((dist - r) / 0.8, 0.25))   # someone standing right ahead: ease off
	if mgr.player_on_foot:
		var rp := Vector2(mgr.player_pos.x - position.x, mgr.player_pos.z - position.z)
		var dpl := rp.length()
		if dpl < 2.5 and dpl > 0.001:
			push += -rp / dpl * 1.4 * exp((space + 0.4 - dpl) / 0.3)
	push += furn_repel(city, position)
	push += poles_repel(city, position, fwd)
	if push.length() > 1.6:
		push = push.normalized() * 1.6
	var v := Vector3(vwant.x * slow + push.x, 0, vwant.z * slow + push.y)
	return v

## people give way to a moving car while they are on its carriageway (crossings, bridges)
func _yield_factor() -> float:
	if lod > 1 or state == S.FLEE:
		return 1.0
	if city.street_gap(Vector2(position.x, position.z), true) > 0.3:
		return 1.0
	var f := Vector3(sin(yaw), 0, cos(yaw))
	for c in mgr.traffic.cars:
		if c.state == "parked" or c.v < 0.8:
			continue
		var rel: Vector3 = position - c.pos
		rel.y = 0
		var ahead: float = rel.dot(c.heading)
		if ahead > 0.0 and ahead < 7.0 and absf(rel.cross(c.heading).y) < 2.2 and f.dot(c.heading) > -0.9:
			return 0.0
	return 1.0

# ---------------------------------------------------------------- the guard: no position is ever inside a solid
## Every position change goes through here. It (1) pushes people out of benches/counters, (2) slides them along
## the edge of the navmesh (the baked walkable area, which already leaves out buildings, walls, pylons, lamps),
## (3) refuses any step that would end inside a collision shape of the city, and (4) refuses any step whose
## segment hits a physics body (ray at knee and chest height). A refused step leaves the person where they were.
func _step(delta: Vector3, dt: float) -> void:
	var t0 := Time.get_ticks_usec() if prof_on else 0
	var old := position
	var np := position + delta
	np.y = GROUND
	var res := _guard(old, np)
	if res.distance_squared_to(np) > 1e-6:
		guard_hits += 1
		stat_guard += 1
	position = res
	if prof_on:
		prof["guard"] = prof.get("guard", 0) + Time.get_ticks_usec() - t0
	vel = (position - old) / maxf(dt, 0.0001)
	if res.distance_squared_to(old) < 1e-8 and delta.length_squared() > 1e-6:
		blocked_n += 1
		speed = maxf(speed - 4.0 * dt, 0.0)
	else:
		blocked_n = maxi(blocked_n - 1, 0)

func _guard(old: Vector3, np: Vector3, slide := true) -> Vector3:
	var tf := Time.get_ticks_usec() if prof_on else 0
	if seat_idx < 0:
		var pushed := furn_push(city, np)
		np += (pushed - np).limit_length(0.06)
	if prof_on:
		prof["furn"] = prof.get("furn", 0) + Time.get_ticks_usec() - tf
	var tn := Time.get_ticks_usec() if prof_on else 0    # gradual: someone who just stood up from a bench walks out of it
	# shortcut: the navmesh snap runs on every 8th step per person (a step is under 0.1 m), when upgrading: per-step again
	if slide and (frame_i + id) % 8 != 0 and _nav_ok:
		pass
	else:
		var q: Vector3 = city.nav_point(np)
		_nav_ok = true
		if (q.x - np.x) * (q.x - np.x) + (q.z - np.z) * (q.z - np.z) > NAV_TOL * NAV_TOL:
			np = Vector3(q.x, np.y, q.z)             # slide along the walkable edge
			if seat_idx < 0 and furn_push(city, np).distance_squared_to(np) > 0.0036:
				return old
	if prof_on:
		prof["nav"] = prof.get("nav", 0) + Time.get_ticks_usec() - tn
	var ts := Time.get_ticks_usec() if prof_on else 0
	var sok := _solid_ok(np)
	if prof_on:
		prof["solid"] = prof.get("solid", 0) + Time.get_ticks_usec() - ts
	if not sok:
		return old
	var t2 := Time.get_ticks_usec() if prof_on else 0
	var hit := _ray_hit(old, np)
	if prof_on:
		prof["ray"] = prof.get("ray", 0) + Time.get_ticks_usec() - t2
	if hit.is_empty():
		return np
	stat_ray += 1
	if dbg.size() < 14 and slide:
		var hp: Vector3 = hit["position"]
		var cs = (hit["collider"] as Node).get_child(0)
		dbg.append("hit %s d_solid_at_hit=%.2f shape=%s xf=%s id=%d" % [hp, city.dist_to_solid(Vector2(hp.x, hp.z)), cs.shape.get_class(), str(cs.shape.size) if cs.shape is BoxShape3D else str(cs.shape.radius), id])
	if not slide:
		return old
	# a physics body is in the way: slide along its face (remove the part of the step that goes into it)
	var n := Vector3(hit["normal"].x, 0, hit["normal"].z)
	if n.length_squared() < 1e-6:
		return old
	n = n.normalized()
	var dl := np - old
	dl -= n * dl.dot(n)
	return _guard(old, old + dl + n * 0.02, false)

func _solid_ok(np: Vector3) -> bool:
	var dd := Vector2(np.x - _clear_p.x, np.z - _clear_p.z).length()
	if dd < _clear_d:
		return true
	var s: float = city.dist_to_solid(Vector2(np.x, np.z))
	if s <= SOLID_MARGIN:
		return false
	_clear_p = np
	_clear_d = s - SOLID_MARGIN
	return true

## first physics body between a and b at knee or chest height ({} = clear)
func _ray_hit(a: Vector3, b: Vector3) -> Dictionary:
	if a.distance_squared_to(b) < 1e-8:
		return {}
	var ss := get_world_3d().direct_space_state
	if ss == null:
		return {}
	if _rq_a == null:
		_rq_a = PhysicsRayQueryParameters3D.new()
		_rq_b = PhysicsRayQueryParameters3D.new()
		_rq_a.collision_mask = 1
		_rq_b.collision_mask = 1
		var pl = mgr.get_parent().get("player")
		if pl != null:
			_excl = [pl.get_rid()]
		_rq_a.exclude = _excl
		_rq_b.exclude = _excl
	# the ray reaches a body-radius past the step, so a wall is felt before we touch it
	var ext := (b - a).normalized() * 0.12
	_rq_a.from = a + Vector3(0, 0.45, 0)
	_rq_a.to = b + ext + Vector3(0, 0.45, 0)
	var h1 := ss.intersect_ray(_rq_a)
	if not h1.is_empty():
		return h1
	_rq_b.from = a + Vector3(0, 1.25, 0)
	_rq_b.to = b + ext + Vector3(0, 1.25, 0)
	return ss.intersect_ray(_rq_b)

## put somebody who stands in a solid or off the walkable area back on clear ground (spawn, odd events)
func rescue() -> bool:
	var np := position
	var ok := true
	if seat_idx < 0:
		np = furn_push(city, np)
	var q: Vector3 = city.nav_point(np)
	if Vector2(q.x - np.x, q.z - np.z).length() > NAV_TOL:
		np = Vector3(q.x, GROUND, q.z)
		ok = false
	if city.dist_to_solid(Vector2(np.x, np.z)) <= SOLID_MARGIN:
		ok = false
		var bestp := np
		var bd := -1.0
		for k in 16:
			var c: Vector3 = city.nav_point(np + Vector3(cos(k * 0.39), 0, sin(k * 0.39)) * (0.8 + 0.4 * (k % 4)))
			var sd: float = city.dist_to_solid(Vector2(c.x, c.z))
			if sd > bd:
				bd = sd
				bestp = c
		np = Vector3(bestp.x, GROUND, bestp.z)
	if np.distance_squared_to(position) > 1e-6:
		position = np
		spawned_flag = true
		_clear_d = 0.0
		return true
	return false

# ---------------------------------------------------------------- stuck detection and recovery
func _stuck_check(dt: float) -> void:
	stuck_t -= dt
	if stuck_t > 0.0:
		return
	stuck_t = 1.0
	var moved := position.distance_to(stuck_ref)
	stuck_ref = position
	if moved > 0.25:
		stuck_s = 0
		return
	stuck_s += 1
	if stuck_s == 1:
		return
	stat_stuck += 1
	recoveries += 1
	stat_recover += 1
	if stuck_s <= 3:
		# step 1: shuffle sideways and ask for a new path
		var a := yaw + (PI * 0.5 if randf() < 0.5 else -PI * 0.5) + randf_range(-0.5, 0.5)
		nudge_dir = Vector3(sin(a), 0, cos(a))
		nudge_t = 0.9
		agent.target_position = goal
	elif stuck_s <= 6:
		# step 2: this way is blocked: another route point, then on to the goal
		var a2 := randf() * TAU
		var via: Vector3 = city.nav_point(position + Vector3(sin(a2), 0, cos(a2)) * randf_range(3.0, 8.0))
		nudge_dir = (via - position).normalized()
		nudge_t = 1.5
		agent.target_position = goal
	else:
		# step 3: give up on this goal and pick another; push out of anything we overlap
		stuck_s = 0
		rescue()
		_release_all()
		agenda.clear()
		if state == S.FLEE:
			state = S.IDLE
			timer = 2.0
		else:
			_wander()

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
	var stp := minf(speed * dt, dist)
	_step(Vector3(sin(yaw), 0, cos(yaw)) * stp, dt)
	_stuck_check(dt)
	if dist < 0.06 or (dist < 0.2 and speed < 0.05 and diff < 0.5) or (stuck_s >= 2 and dist < 1.2):
		_on_arrive()

func _on_arrive() -> void:
	speed = 0.0
	stuck_s = 0
	idle_turn_t = randf_range(1.5, 4.0)
	match goal_kind:
		"hide":
			_release_all()
			state = S.HIDDEN
			visible = false
			timer = randf_range(5.0, 15.0)
			agent.avoidance_enabled = false
		"visit":
			# step into a building for a while, come out of the same door
			_release_all()
			exit_pos = goal
			state = S.HIDDEN
			visible = false
			timer = randf_range(10.0, 70.0) * dwell_mul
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
			timer = randf_range(25.0, 70.0) * dwell_mul
			variant_t = randf_range(2.0, 6.0)
		"post":
			state = S.IDLE
			timer = randf_range(20.0, 45.0) * dwell_mul
		"window", "view", "plaza":
			state = S.IDLE
			timer = randf_range(5.0, 18.0) * dwell_mul
		"follow":
			state = S.IDLE
			timer = randf_range(4.0, 14.0) * dwell_mul
		_:
			state = S.IDLE
			timer = randf_range(2.0, 9.0) * dwell_mul
	if state != S.HIDDEN:
		_apply_lod()

# ---------------------------------------------------------------- benches and counters (visual only in the city)
static func _furn_build(city) -> void:
	if _furn_city == city:
		return
	_furn_city = city
	_furn.clear()
	_poles.clear()
	for c in city.cols:
		var bb: Rect2 = c["bb"]
		if bb.size.x < 1.6 and bb.size.y < 1.6:
			var ctr := bb.get_center()
			var k := Vector2i(floori(ctr.x / 8.0), floori(ctr.y / 8.0))
			if not _poles.has(k):
				_poles[k] = []
			_poles[k].append({"c": ctr, "r": maxf(bb.size.x, bb.size.y) * 0.5})
	var add := func(c: Vector2, ax: Vector2, hx: float, hz: float) -> void:
		var k := Vector2i(floori(c.x / 8.0), floori(c.y / 8.0))
		if not _furn.has(k):
			_furn[k] = []
		_furn[k].append({"c": c, "ax": ax, "hx": hx, "hz": hz})
	for i in city.seats.size():
		var s: Dictionary = city.seats[i]
		var f := Vector2(s["fwd"].x, s["fwd"].z)
		var ax := Vector2(-f.y, f.x)                       # along the bench / counter
		if s["kind"] == "bench" and s["nb"] > i:
			var o: Dictionary = city.seats[s["nb"]]
			var c := Vector2((s["pos"].x + o["pos"].x) * 0.5, (s["pos"].z + o["pos"].z) * 0.5)
			add.call(c - f * 0.06, ax, 0.95, 0.30)
		elif s["kind"] == "stool":
			var c2 := Vector2(s["pos"].x, s["pos"].z)
			add.call(c2, ax, 0.2, 0.2)
			add.call(c2 + f * 1.1, ax, 0.6, 0.45)

static func furn_push(city, p: Vector3) -> Vector3:
	_furn_build(city)
	var k := Vector2i(floori(p.x / 8.0), floori(p.z / 8.0))
	for pass_i in 2:
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				for r in _furn.get(Vector2i(k.x + dx, k.y + dz), []):
					var rel := Vector2(p.x, p.z) - (r["c"] as Vector2)
					var ax: Vector2 = r["ax"]
					var az := Vector2(-ax.y, ax.x)
					var lx := rel.dot(ax)
					var lz := rel.dot(az)
					var ex: float = r["hx"] + BODY_R - absf(lx)
					var ez: float = r["hz"] + BODY_R - absf(lz)
					if ex > 0.0 and ez > 0.0:
						if ex < ez:
							rel += ax * (ex * signf(lx if lx != 0.0 else 1.0))
						else:
							rel += az * (ez * signf(lz if lz != 0.0 else 1.0))
						p.x = (r["c"] as Vector2).x + rel.x
						p.z = (r["c"] as Vector2).y + rel.y
	return p

static func furn_repel(city, p: Vector3) -> Vector2:
	_furn_build(city)
	var out := Vector2.ZERO
	var k := Vector2i(floori(p.x / 8.0), floori(p.z / 8.0))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for r in _furn.get(Vector2i(k.x + dx, k.y + dz), []):
				var rel := Vector2(p.x, p.z) - (r["c"] as Vector2)
				var ax: Vector2 = r["ax"]
				var az := Vector2(-ax.y, ax.x)
				var cl := Vector2(clampf(rel.dot(ax), -r["hx"], r["hx"]), clampf(rel.dot(az), -r["hz"], r["hz"]))
				var local := Vector2(rel.dot(ax), rel.dot(az))
				var away := local - cl
				var dd := away.length()
				if dd < 0.9 and dd > 0.001:
					var w := ax * away.x + az * away.y
					out += w / dd * (0.9 - dd) * 1.5
	return out

## thin solids the navmesh bake loses (lamp poles are thinner than its cells): steer around them,
## passing on the side we are already on
static func poles_repel(city, p: Vector3, fwd: Vector2) -> Vector2:
	_furn_build(city)
	var out := Vector2.ZERO
	var k := Vector2i(floori(p.x / 8.0), floori(p.z / 8.0))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for o in _poles.get(Vector2i(k.x + dx, k.y + dz), []):
				var rel := Vector2(p.x, p.z) - (o["c"] as Vector2)
				var d := rel.length()
				var reach: float = o["r"] + 1.0
				if d < reach and d > 0.001:
					var w := (reach - d) / 1.0
					var away := rel / d
					var side := Vector2(-away.y, away.x)
					if side.dot(fwd) < 0.0:
						side = -side
					out += away * 1.6 * w + side * 1.0 * w
	return out
