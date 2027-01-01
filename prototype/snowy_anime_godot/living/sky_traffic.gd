extends "res://living/sim/real_city/rc_traffic.gd"
## Every vehicle flies (user, 2026-12-31). The lanes still follow the streets, in two heights above them;
## a skiff sinks to the kerb to park and lifts off again. Only skiffs near the ground care about people.
const LOW := 5.4
const HIGH := 9.4
const DOWN := 0.34                 # resting height on its skids
const CLIMB := 2.6
const CLEAR := 3.2                 # below this a skiff could touch somebody
var fly := {}                      # car id -> {y, bank, pitch, yaw, v}
var all_peds := PackedVector3Array()
var t := 0.0
var guest = null                   # where the player flies (Vector3), so the others go over or under

func alt(c) -> float:
	return fly[c.id]["y"] if fly.has(c.id) else LOW

func _high(c) -> bool:
	return c.id % 2 == 0            # half the cars use the high lane: two short queues instead of a long one

func _cruise(c) -> float:
	var m := _mind(c)
	return (HIGH if _high(c) else LOW) + m["h"] + 0.16 * sin(t * m["slow"] + m["phase"])

# ================================================================= drivers
## Every car has a driver: an own speed, height and temper, and a round of places in the city to visit.
## Half of them go round clockwise, half the other way.
const SOFT := 2.3                  # gentle braking, m/s2
const SIDE := 5.5                  # sideways push a driver accepts in a bend, m/s2
const LIGHT := 45.0                # metres of detour a driver takes to miss a traffic light
const APART := 3.1                 # height between two cars that lets them pass over each other
var minds := {}                    # car id -> driver
var stops_ring: Array = []         # edges worth driving to, sorted by direction from the city's middle
var _cost := {}                    # goal edge -> metres to it from every edge
var _from: Array = []              # edge -> edges that lead into it

func setup(c) -> void:
	super.setup(c)
	_measure_lanes()
	park_chance = 0.0              # cars park where they are going, not wherever they happen to be
	_from.resize(edges.size())
	for k in edges.size():
		_from[k] = []
	for k in edges.size():
		for n in edges[k].nexts:
			_from[n].append(k)
	var mid := Vector3.ZERO
	var good := []
	for k in edges.size():
		if edges[k].len >= 42.0 and edges[k].hw >= 4.0 and not edges[k].stub and _open(k) and rise[k] == null:
			good.append(k)
			mid += (edges[k].p0 + edges[k].p1) * 0.5
	mid /= maxf(good.size(), 1.0)
	good.sort_custom(func(a, b): return _angle(a, mid) < _angle(b, mid))
	stops_ring = good

# ---- what stands in the way of a lane (contract solid_city_v1)
const MAX_UP := 25.0               # nobody climbs higher; a taller obstacle closes the lane
const LAYER := 3.9                 # the high lane passes this much above the low one, also over obstacles
const RISE := 8.0                  # climbing speed when something is ahead, m/s
var rise: Array = []               # edge -> null (free) or the lowest safe height at every metre
var rise_turn := {}                # Vector2i(edge, next edge) -> the same for the turn between them
var shut := {}                     # closed edges
var _force := -1
var _last_turn := {}               # car id -> height needed at the end of the turn it is in
var _car_shape: PhysicsShapeQueryParameters3D

func _open(k: int) -> bool:
	return not shut.has(k)

func _box_hit(p: Vector3, h: Vector3, y: float) -> bool:
	if _car_shape == null:
		_car_shape = PhysicsShapeQueryParameters3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(3.3, 1.7, 5.0)
		_car_shape.shape = b
		_car_shape.collision_mask = 3
	_car_shape.transform = Transform3D(Basis(Vector3.UP, atan2(h.x, h.z)), Vector3(p.x, y + 0.7, p.z))
	return not get_world_3d().direct_space_state.intersect_shape(_car_shape, 1).is_empty()

## lowest height from which the air is free all the way up to MAX_UP; 0 = free anyway, INF = too tall
func _safe_y(p: Vector3, h: Vector3) -> float:
	var y := MAX_UP
	if _box_hit(p, h, y) or _box_hit(p, h, y + 2.0) or _box_hit(p, h, y + LAYER):
		return INF
	while y > 3.6:
		if _box_hit(p, h, y - 0.8):
			return y + 0.3
		y -= 0.8
	return 0.0

func _measure_lanes() -> void:
	rise.resize(edges.size())
	var wall := {}                     # turns that are too tall
	for k in edges.size():
		var e = edges[k]
		var a := PackedFloat32Array()
		for s in int(e.len) + 2:
			a.append(_safe_y(e.p0 + e.dir * minf(s, e.len), e.dir))
		_keep(a, func(x): rise[k] = x, func(): shut[k] = true)
	var probe := Car.new()
	for k in edges.size():
		for n in edges[k].nexts:
			probe.e = k
			_force = n
			_plan_turn(probe)
			var a := PackedFloat32Array()
			for s in int(probe.turn_len) + 2:
				var u := minf(s, probe.turn_len)
				var h := path_pos(probe, edges[k].len + minf(u + 0.6, probe.turn_len)) - path_pos(probe, edges[k].len + maxf(u - 0.6, 0.0))
				a.append(_safe_y(path_pos(probe, edges[k].len + u), h if h.length() > 0.01 else edges[k].dir))
			var t := Vector2i(k, n)
			_keep(a, func(x): rise_turn[t] = x, func(): wall[t] = true)
	_force = -1
	# only lanes from which every other lane can still be reached stay open
	var out := {}
	var into := {}
	for k in edges.size():
		out[k] = []
		into[k] = []
	for k in edges.size():
		for n in edges[k].nexts:
			if not shut.has(k) and not shut.has(n) and not wall.has(Vector2i(k, n)):
				out[k].append(n)
				into[n].append(k)
	var best := {}
	var seen := {}
	for k in edges.size():
		if shut.has(k) or seen.has(k):
			continue
		var fwd := _reach(out, k)
		var back := _reach(into, k)
		var both := {}
		for x in fwd:
			if back.has(x):
				both[x] = true
				seen[x] = true
		if both.size() > best.size():
			best = both
	var raised := 0
	for k in edges.size():
		if not best.has(k):
			shut[k] = true
		elif rise[k] != null:
			raised += 1
		edges[k].nexts = out[k].filter(func(n): return best.has(n)) if best.has(k) else []
	print(JSON.stringify({"stage": "lanes", "open": best.size(), "closed": shut.size(), "raised": raised, "raised_turns": rise_turn.size()}))

func _keep(a: PackedFloat32Array, raised: Callable, closed: Callable) -> void:
	var top := 0.0
	for y in a:
		top = maxf(top, y)
	if top == INF:
		closed.call()
	elif top > 0.0:
		raised.call(a)

func _reach(next: Dictionary, from: int) -> Dictionary:
	var seen := {from: true}
	var todo := [from]
	while not todo.is_empty():
		for n in next[todo.pop_back()]:
			if not seen.has(n):
				seen[n] = true
				todo.append(n)
	return seen

## safe height at a place on this car's way (s as in path_pos, also past the turn into the next lane)
func _rise_at(c, s: float) -> float:
	var e = edges[c.e]
	var a = null
	var u := s
	if s <= e.len:
		a = rise[c.e]
	elif c.nx >= 0 and s < e.len + c.turn_len:
		a = rise_turn.get(Vector2i(c.e, c.nx))
		u = s - e.len
	elif c.nx >= 0:
		a = rise[c.nx]
		u = s - e.len - c.turn_len
	if a == null or u < 0.0:
		return 0.0
	var y := maxf(a[clampi(floori(u), 0, a.size() - 1)], a[clampi(ceili(u), 0, a.size() - 1)])
	return y + LAYER if y > 0.0 and _high(c) else y

## {y: height needed now, v: speed at which it still gets up in time}
## looked up every third step (or at once on a new lane): the scan of 50 m is the dear part
func _climb(c) -> Dictionary:
	var m := _mind(c)
	var now := Engine.get_physics_frames()
	if m.get("cl_e", -1) != c.e or m.get("cl_nx", -2) != c.nx or now >= m.get("cl_t", 0):
		m["cl"] = _climb_scan(c)
		m["cl_e"] = c.e
		m["cl_nx"] = c.nx
		m["cl_t"] = now + 3
	return m["cl"]

func _climb_scan(c) -> Dictionary:
	var r := {"y": 0.0, "v": INF}
	if rise[c.e] == null and (c.nx < 0 or (rise[c.nx] == null and not rise_turn.has(Vector2i(c.e, c.nx)))):
		if _mind(c).get("up", 0.0) <= 0.0:
			return r
	var y := alt(c)
	for d in range(-3, 48):
		var need := _rise_at(c, c.s + d)
		if d < 0 and c.s + d < 0.0:      # the piece of way just left behind
			need = _mind(c).get("up", 0.0)
		if need <= 0.0:
			continue
		var gap := maxf(float(d) - 3.0, 0.0)
		if d <= 0 or gap < (need - y) / RISE * maxf(c.v, 4.0) + 7.0:
			r["y"] = maxf(r["y"], need)
		if need > y + 0.15:
			r["v"] = minf(r["v"], minf(gap * RISE / (need - y), sqrt(2.0 * SOFT * gap)))
	return r

func _angle(k: int, mid: Vector3) -> float:
	var p: Vector3 = (edges[k].p0 + edges[k].p1) * 0.5 - mid
	return atan2(p.z, p.x)

func _mind(c) -> Dictionary:
	if minds.has(c.id):
		return minds[c.id]
	var r := RandomNumberGenerator.new()
	r.seed = c.id * 7919 + 5
	var m := {"v": clampf(r.randfn(9.0, 1.1), 6.8, 11.2), "acc": r.randf_range(1.7, 2.9), "h": r.randf_range(-0.28, 0.28),
		"phase": r.randf() * TAU, "slow": r.randf_range(0.22, 0.45), "way": 1 if r.randf() < 0.5 else -1, "goal": -1, "rng": r, "a": 0.0}
	minds[c.id] = m
	_new_goal(c, m)
	return m

## the next place on this driver's round: a quarter to a third of the way round the city
func _new_goal(c, m: Dictionary) -> void:
	var n := stops_ring.size()
	if n == 0:
		return
	var at := stops_ring.find(m["goal"])
	if at < 0:
		at = 0
		var best := INF
		var here: Vector3 = edges[c.e].p0
		for k in n:
			var d: float = here.distance_to(edges[stops_ring[k]].p0)
			if d < best:
				best = d
				at = k
	for tries in 8:
		var g: int = stops_ring[posmod(at + int(m["way"]) * int(n * m["rng"].randf_range(0.18, 0.36)) + tries, n)]
		if g != c.e and _costs(g)[c.e] < INF:
			m["goal"] = g
			return
	m["goal"] = -1

## metres from every edge to the goal edge (worked out once per goal)
func _costs(goal: int) -> PackedFloat32Array:
	if _cost.has(goal):
		return _cost[goal]
	var d := PackedFloat32Array()
	d.resize(edges.size())
	d.fill(INF)
	d[goal] = 0.0
	var open := [goal]
	while not open.is_empty():
		var k: int = open.pop_front()
		for f in _from[k]:
			var nd: float = d[k] + edges[k].len_full + (9.0 if edges[f].dir.dot(edges[k].dir) < 0.7 else 0.0) + (LIGHT if edges[k].lit else 0.0) + (25.0 if rise[k] != null else 0.0)
			if nd < d[f] - 0.01:
				d[f] = nd
				open.append(f)
	_cost[goal] = d
	return d

func _pick_next(c) -> int:
	if _force >= 0:
		return _force
	var m := _mind(c)
	m["up"] = _last_turn.get(c.id, 0.0)
	m["there"] = c.e == m["goal"]      # _maybe_park() is asked right after this
	if c.e == m["goal"] or m["goal"] < 0:
		_new_goal(c, m)
	if m["goal"] < 0:
		return -1
	var d := _costs(m["goal"])
	var best := -1
	var low := INF
	for k in edges[c.e].nexts:
		if edges[k].stub and edges[c.e].nexts.size() > 1 and k != m["goal"]:
			continue
		# not everybody takes the very same street, and a full street is less attractive
		var s: float = d[k] + (LIGHT if edges[k].lit else 0.0) + edges[k].len_full * (1.0 + m["rng"].randf() * 0.35) + 7.0 * _queue(k)
		if s < low:
			low = s
			best = k
	return best if low < INF else -1

func _queue(k: int) -> int:
	var n := 0
	for o in cars:
		if o.e == k and o.v < 2.0 and o.state == "drive":
			n += 1
	return n

## arrived: most drivers park there for a while
func _maybe_park(c) -> void:
	c.park_s = -1.0
	var m := _mind(c)
	var e = edges[c.e]
	if not m.get("there", false) or e.len < 42.0 or e.hw < 4.0 or m["rng"].randf() > 0.8:
		return
	var s: float = m["rng"].randf_range(maxf(c.s + 24.0, 28.0), e.len - 12.0)
	if s > e.len - 12.0:
		return
	for o in cars:
		if o != c and o.e == c.e and (o.state == "parked" and absf(o.s - s) < 7.0 or o.park_s > 0.0 and absf(o.park_s - s) < 7.0):
			return
	# the kerb must be free of buildings, all the way down
	var at: Vector3 = e.p0 + e.dir * s + e.right * (e.hw - 1.0 - e.lane)
	for y in [0.4, 2.0, 3.6]:
		if _box_hit(at, e.dir, y):
			return
	c.park_s = s

func _top_speed(c) -> float:
	var m := _mind(c)
	return m["v"] * (1.0 + 0.06 * sin(t * m["slow"] * 0.8 + m["phase"] * 2.0))

func _look_ahead(c) -> float:
	return maxf(12.0, c.v * c.v / (2.0 * SOFT) + 5.0)

func _stop_v(gap: float) -> float:
	super._stop_v(gap)
	return sqrt(2.0 * SOFT * maxf(gap, 0.0))

## slower for a bend, and towards a red light just fast enough to get there when it turns green
func _wish(c, v_des: float) -> float:
	var e = edges[c.e]
	if c.turn_len > 0.0 and c.turn_kind != "straight" and c.nx >= 0:
		var turn: float = PI if c.turn_kind == "uturn" else maxf(acos(clampf(e.dir.dot(edges[c.nx].dir), -1.0, 1.0)), 0.2)
		var vt := clampf(sqrt(SIDE * c.turn_len / turn), 2.6, 8.0)
		v_des = minf(v_des, sqrt(vt * vt + 2.0 * SOFT * maxf(e.len - c.s, 0.0)))
	var up: Dictionary = _climb(c)
	_last_turn[c.id] = _rise_at(c, edges[c.e].len + maxf(c.turn_len - 0.5, 0.0)) if c.nx >= 0 else 0.0
	if up["v"] < v_des:
		v_des = up["v"]
		_hard = minf(_hard, maxf(up["v"] * 1.6, 0.0))
	if c.state in ["drive", "leaving"]:
		if e.lit:
			v_des = minf(v_des, _glide(e, e.stop_s - c.s - HALF_LEN))
		elif c.nx >= 0 and edges[c.nx].lit:
			v_des = minf(v_des, _glide(edges[c.nx], e.len + c.turn_len + edges[c.nx].stop_s - c.s - HALF_LEN))
	return v_des

func _glide(e, gap: float) -> float:
	if gap < 1.0 or gap > 110.0 or city.light(e.axis) != "R":
		return INF
	return maxf(gap / maxf(city.time_to_green(e.axis), 0.5), 1.2)

## two cars about to come closer than a car's width: the one with the lower number goes over (high lane) or under (low lane)
func _pass_over(c) -> float:
	for o in _near(_cgrid, c.pos):
		if o.id <= c.id or o.state == "parked" or _apart(c, o):
			continue
		var rel: Vector3 = o.pos - c.pos
		rel.y = 0.0
		if rel.length() < 6.5 and (rel.length() < 3.6 or c.heading.dot(o.heading) < 0.8):
			return 1.75 if _high(c) else -1.75
	return 0.0

func _speed(c, v_des: float, dt: float) -> float:
	var m := _mind(c)
	if c.state == "leaving" and c.lat > 0.4:      # let the car beside or just ahead go first
		for o in _near(_cgrid, c.pos):
			if o != c and o.e == c.e and o.state != "parked" and o.s > c.s - 1.0 and o.s < c.s + 7.0 and absf(alt(o) - alt(c)) < 3.1:
				return maxf(c.v - 6.0 * dt, 0.0)
	var want: float = clampf((v_des - c.v) / 0.35, -3.6, m["acc"])
	m["a"] = move_toward(m["a"], want, 7.0 * dt)
	var v: float = maxf(c.v + m["a"] * dt, 0.0)
	if v > v_des and c.v <= v_des:          # reached the wished speed: no overshoot
		v = v_des
		m["a"] = 0.0
	if v > _hard:                            # the gentle way is not enough: full brakes
		v = maxf(_hard, c.v - 9.0 * dt)
	return v

func _slot(c, node: int) -> int:
	return node * 2 + (1 if _high(c) else 0)

func _apart(c, o) -> bool:
	# one layer = one queue, even while the car in front is already higher; a parked-height car is under both
	# and the high-lane car must really be the upper one: near a climb the low one can already be above it
	return _high(c) != _high(o) and (alt(c) - alt(o)) * (1.0 if _high(c) else -1.0) > APART

## another car is in the way just above (rising) or just below (sinking)
func _shaft_blocked(c, y: float, want: float) -> bool:
	for o in _near(_cgrid, c.pos):
		if o == c or o.state == "parked" and want > y or Vector2(o.pos.x - c.pos.x, o.pos.z - c.pos.z).length() > 5.4:
			continue
		var oy := alt(o)
		if (want > y and oy > y + 0.5 and oy < y + 3.0) or (want < y and oy < y - 0.5 and oy > y - 3.0):
			return true
	return false

func tick(dt: float) -> void:
	t += dt
	# people only matter to skiffs that are landing, parked or taking off
	all_peds = ped_pts
	var near := PackedVector3Array()
	for p in all_peds:
		for c in cars:
			if alt(c) < CLEAR and absf(c.pos.x - p.x) < 9.0 and absf(c.pos.z - p.z) < 9.0:
				near.append(p)
				break
	ped_pts = near
	super.tick(dt)
	ped_pts = all_peds
	var live := {}
	for c in cars:
		live[c.id] = true
		if not fly.has(c.id):
			fly[c.id] = {"y": DOWN if c.state == "parked" else maxf(_cruise(c), _climb_start(c)), "bank": 0.0, "pitch": 0.0, "yaw": c.node.rotation.y, "v": c.v}
		var f: Dictionary = fly[c.id]
		var want := _cruise(c)
		if c.state == "parked":
			want = DOWN if c.timer > 3.0 else 1.6
		elif c.state == "parking":
			want = maxf(DOWN, minf(want, (c.park_s - c.s) * 0.55))
		elif c.state == "leaving":
			want = minf(want, 1.6 + maxf(c.s - c.park_s, 0.0) * 0.45)
		if c.state == "drive":
			f["dodge"] = move_toward(f.get("dodge", 0.0), _pass_over(c), 2.6 * dt)
			want += f["dodge"]
		if want < f["y"] and f["y"] < CLEAR + 0.6 and _someone_below(c):
			want = f["y"]              # wait above until they have walked on
		if absf(want - f["y"]) > 0.03 and _shaft_blocked(c, f["y"], want):
			want = f["y"]
		if guest != null and c.state != "parked":
			var gd := Vector2(guest.x - c.pos.x, guest.z - c.pos.z).length()
			if gd < 24.0 and absf(guest.y - f["y"]) < 3.6:
				want = guest.y + 4.2 if guest.y < 7.4 or f["y"] > guest.y else maxf(guest.y - 4.2, CLEAR + 0.4)
				f["y"] = move_toward(f["y"], want, 3.0 * dt)
		var floor_y: float = _climb(c)["y"] if c.state in ["drive", "leaving"] else 0.0
		if floor_y > want:
			want = floor_y
			if floor_y > f["y"] + 0.03 and _shaft_blocked(c, f["y"], floor_y):
				want = f["y"]          # somebody right above: wait for them (_climb keeps the car back meanwhile)
		var pull := RISE if floor_y > f["y"] else (4.5 if f["y"] > HIGH + 1.5 else CLIMB)
		var was_y: float = f["y"]
		f["y"] = move_toward(f["y"], want, pull * dt * clampf(absf(want - f["y"]) + 0.15, 0.15, 1.0))
		f["vy"] = lerpf(f.get("vy", 0.0), (f["y"] - was_y) / dt, minf(dt * 4.0, 1.0))
		var yaw: float = c.node.rotation.y
		var rate := wrapf(yaw - f["yaw"], -PI, PI) / dt
		f["yaw"] = yaw
		f["bank"] = lerpf(f["bank"], clampf(-rate * 0.32, -0.38, 0.38), minf(dt * 4.0, 1.0))
		f["pitch"] = lerpf(f["pitch"], clampf((c.v - f["v"]) / dt * 0.022, -0.14, 0.10), minf(dt * 3.0, 1.0))
		f["v"] = c.v
		var air := clampf((f["y"] - DOWN) / 1.5, 0.0, 1.0)
		c.node.position.y = f["y"] + sin(t * 1.7 + c.id) * 0.09 * air
		var side: float = 0.30 * sin(t * _mind(c)["slow"] * 1.3 + _mind(c)["phase"]) * air      # nobody holds a ruler-straight line
		c.node.position += Vector3(-c.heading.z, 0, c.heading.x) * side
		c.node.rotation.z = f["bank"] * air
		c.node.rotation.x = (f["pitch"] - clampf(f["vy"] * 0.045, -0.26, 0.26)) * air
	for k in fly.keys():
		if not live.has(k):
			fly.erase(k)
			minds.erase(k)
			_last_turn.erase(k)

func _climb_start(c) -> float:
	var y := 0.0
	for d in range(-4, 14):
		y = maxf(y, _rise_at(c, c.s + d))
	return y

func _someone_below(c) -> bool:
	var r := Vector3(-c.heading.z, 0, c.heading.x)
	for p in all_peds:
		var d: Vector3 = p - c.pos
		if absf(d.dot(c.heading)) < 3.1 and absf(d.dot(r)) < 1.9:
			return true
	return false
