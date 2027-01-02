extends Node3D
## Flying cars and drones on the city's OWN sky lanes (CityWorld.DOCKS_PX / LANES / LANE_Y: six dock towers joined
## by glowing ring gates). Flyers lift off from a pad (dock tower, megastructure roof, tall roof or open snow), fly
## the lane network keeping to the right (1.7 m off the gate centre), bank in turns, keep spacing, and land.
## Pads that are not on a dock climb above every roof (feeder altitude), fly to the lane network and back down.
const CW := preload("res://real_city/city_src/city_world.gd")
const Veh := preload("res://scripts/vehicles.gd")
const Motion := preload("res://brain/motion.gd")
const MAX_BANK := 0.5
const SIDE := 1.7

class Flyer:
	var node: Node3D
	var kind := "car"
	var state := "landed"      # landed | flying | patrol
	var timer := 0.0
	var curve: Curve3D
	var s := 0.0
	var v := 0.0
	var pos := Vector3.ZERO
	var yaw := 0.0
	var bank := 0.0
	var pitch := 0.0
	var from_pad := -1
	var to_pad := -1
	var vmax := 24.0
	var accel := 5.0
	var yaw_rate := 0.0
	var id := 0
	var pv := 0.0
	var dodge := 0.0           # vertical step out of the way of a crossing flyer (m)
	var dock := -1             # patrol: current dock
	var vel := Vector3.ZERO    # world velocity last frame (for crossing right of way)

var city
var flyers: Array = []
var rng := RandomNumberGenerator.new()
var stats := {"takeoffs": 0, "landings": 0}
var dwelling_station := -1       # (no maglev in this city; npc code reads these)
var train_dwell := 0.0
var lanes: Array = []            # [a, b] dock indices
var adj := {}
var feeder_y := 120.0
var dbg := false

func setup(c) -> void:
	city = c
	rng.seed = 21
	var idx := {}
	for i in city.docks.size():
		idx[city.docks[i]] = i
		adj[i] = []
	for ln in CW.LANES:
		var a: int = idx[ln[0]]
		var b: int = idx[ln[1]]
		lanes.append([a, b])
		adj[a].append(b)
		adj[b].append(a)
	var top := 0.0
	for col in city.cols:
		top = maxf(top, col["top"])
	feeder_y = top + 22.0

# ------------------------------------------------------------- lane geometry
func lane_pts(a: int, b: int) -> Array:
	var A: Vector2 = city.dock_pos[a]
	var B: Vector2 = city.dock_pos[b]
	var L := A.distance_to(B)
	var d := (B - A).normalized()
	var right := Vector2(-d.y, d.x)
	var n := int(L / 22.0)
	var out := []
	for i in range(1, n):
		var t := float(i) / n
		var p := A.lerp(B, t) + right * SIDE
		out.append(Vector3(p.x, CW.LANE_Y + sin(t * PI) * 10.0, p.y))
	return out

## shortest dock-to-dock route (list of dock indices) by lane length
func dock_route(a: int, b: int) -> Array:
	var dist := {a: 0.0}
	var prev := {}
	var todo := [a]
	while not todo.is_empty():
		todo.sort_custom(func(p, q): return dist[p] < dist[q])
		var u: int = todo.pop_front()
		if u == b:
			break
		for w in adj[u]:
			var nd: float = dist[u] + (city.dock_pos[u] as Vector2).distance_to(city.dock_pos[w])
			if not dist.has(w) or nd < dist[w]:
				dist[w] = nd
				prev[w] = u
				if not todo.has(w):
					todo.append(w)
	var route := [b]
	while route[0] != a:
		route.push_front(prev[route[0]])
	return route

func _route_pts(route: Array) -> Array:
	var pts := []
	for i in route.size() - 1:
		pts.append_array(lane_pts(route[i], route[i + 1]))
	return pts

func _nearest_dock(p: Vector3) -> int:
	var best := 0
	var bd := 1e9
	for i in city.dock_pos.size():
		var d: float = (city.dock_pos[i] as Vector2).distance_to(Vector2(p.x, p.z))
		if d < bd:
			bd = d
			best = i
	return best

func _build_curve(pts: Array) -> Curve3D:
	var clean := []
	for p in pts:
		if clean.is_empty() or clean[-1].distance_to(p) > 1.0:
			clean.append(p)
	var cv := Curve3D.new()
	cv.bake_interval = 1.0
	for i in clean.size():
		var prev: Vector3 = clean[maxi(i - 1, 0)]
		var nxt: Vector3 = clean[mini(i + 1, clean.size() - 1)]
		var tan: Vector3 = nxt - prev
		var l1: float = clean[i].distance_to(prev) if i > 0 else 0.0
		var l2: float = clean[i].distance_to(nxt) if i < clean.size() - 1 else 0.0
		var hlen := minf(minf(l1, l2) if (l1 > 0.0 and l2 > 0.0) else maxf(l1, l2), 40.0) * 0.35
		var tn := tan.normalized() * hlen if tan.length() > 0.01 else Vector3.ZERO
		if i == 0 or i == clean.size() - 1:
			tn = Vector3(0, hlen if i == 0 else -hlen, 0)
		cv.add_point(clean[i], -tn, tn)
	return cv

## full flight path from pad A to pad B
func plan_path(pa: Dictionary, pb: Dictionary) -> Array:
	var A: Vector3 = pa["pos"]
	var B: Vector3 = pb["pos"]
	var pts := [A, A + Vector3(0, 8, 0)]
	var a_dock: int = pa["dock"]
	var b_dock: int = pb["dock"]
	if a_dock < 0 and b_dock < 0 and Vector2(A.x, A.z).distance_to(Vector2(B.x, B.z)) < 260.0:
		pts.append(Vector3(A.x, feeder_y, A.z))
		pts.append(Vector3(B.x, feeder_y, B.z))
	else:
		var da: int = a_dock if a_dock >= 0 else _nearest_dock(A)
		var db: int = b_dock if b_dock >= 0 else _nearest_dock(B)
		if a_dock < 0:
			var D: Vector2 = city.dock_pos[da]
			pts.append(Vector3(A.x, feeder_y, A.z))
			pts.append(Vector3(D.x, feeder_y, D.y))
			pts.append(Vector3(D.x, CW.LANE_Y + 10.0, D.y))
		if da != db:
			pts.append_array(_route_pts(dock_route(da, db)))
		if b_dock < 0:
			var E: Vector2 = city.dock_pos[db]
			pts.append(Vector3(E.x, CW.LANE_Y + 10.0, E.y))
			pts.append(Vector3(E.x, feeder_y, E.y))
			pts.append(Vector3(B.x, feeder_y, B.z))
	pts.append(Vector3(B.x, B.y + 30.0, B.z))
	pts.append(Vector3(B.x, B.y + 9.0, B.z))
	pts.append(B + Vector3(0, 0.6, 0))
	return pts

# ------------------------------------------------------------- flyers
func populate(n_cars: int, n_drones: int, n_patrol: int) -> void:
	var free := []
	for k in city.pads.size():
		free.append(k)
	free.shuffle()
	for k in n_cars + n_drones:
		if free.is_empty():
			break
		var f := _make(k, "car" if k < n_cars else "drone")
		f.from_pad = free.pop_back()
		city.pads[f.from_pad]["busy"] = true
		f.pos = city.pads[f.from_pad]["pos"]
		f.timer = rng.randf_range(0.0, 8.0)
		f.yaw = rng.randf() * TAU
		flyers.append(f)
		_apply(f)
	for k in n_patrol:
		var f := _make(100 + k, "car" if rng.randf() < 0.5 else "drone")
		f.state = "patrol"
		f.dock = rng.randi() % city.dock_pos.size()
		_patrol_next(f, true)
		flyers.append(f)

func _make(id: int, kind: String) -> Flyer:
	var f := Flyer.new()
	f.id = id + 1
	f.kind = kind
	f.vmax = 22.0 if kind == "car" else 28.0
	f.accel = 5.0 if kind == "car" else 7.0
	var col := Color.from_hsv(rng.randf(), 0.5, 0.8) if kind == "car" else Color(0.15, 0.15, 0.2)
	f.node = Veh.make_flyer(kind, col)
	add_child(f.node)
	return f

func _patrol_next(f: Flyer, random_start := false) -> void:
	var nb: Array = adj[f.dock]
	var to: int = nb[rng.randi() % nb.size()]
	var pts: Array = lane_pts(f.dock, to)
	var D: Vector2 = city.dock_pos[f.dock]
	var E: Vector2 = city.dock_pos[to]
	pts.push_front(Vector3(D.x, CW.LANE_Y + 6.0, D.y))
	pts.append(Vector3(E.x, CW.LANE_Y + 6.0, E.y))
	f.curve = _build_curve(pts)
	f.s = rng.randf() * f.curve.get_baked_length() * 0.8 if random_start else 0.0
	if random_start:
		f.v = f.vmax * 0.85
	f.pos = f.curve.sample_baked(f.s, true) + Vector3(0, f.dodge, 0)
	f.dock = to
	if random_start:
		var ah := f.curve.sample_baked(minf(f.s + 4.0, f.curve.get_baked_length()), true) - f.pos
		f.yaw = atan2(ah.x, ah.z)
		_apply(f)

func _plan_flight(f: Flyer) -> bool:
	var cand := []
	for k in city.pads.size():
		if k != f.from_pad and not city.pads[k]["busy"]:
			cand.append(k)
	if cand.is_empty():
		return false
	f.to_pad = cand[rng.randi() % cand.size()]
	city.pads[f.to_pad]["busy"] = true
	f.curve = _build_curve(plan_path(city.pads[f.from_pad], city.pads[f.to_pad]))
	f.s = 0.0
	f.v = 0.0
	f.state = "flying"
	stats["takeoffs"] += 1
	return true

func tick(dt: float) -> void:
	for f in flyers:
		if f.state == "landed":
			f.v = move_toward(f.v, 0.0, f.accel * dt)
			f.timer -= dt
			if f.timer <= 0.0:
				if not _plan_flight(f):
					f.timer = 3.0
			continue
		_fly(f, dt)

func _fly(f: Flyer, dt: float) -> void:
	var total := f.curve.get_baked_length()
	var v_des := 0.0
	if f.state == "patrol":
		v_des = f.vmax * 0.85
	else:
		v_des = Motion.flight_speed(f.s, total, f.vmax, f.accel)
	var fwd := (f.curve.sample_baked(minf(f.s + 6.0, total), true) - f.pos)
	if fwd.length() > 0.01:
		fwd = fwd.normalized()
		for o in flyers:
			if o == f or o.state == "landed":
				continue
			var rel: Vector3 = o.pos - f.pos
			var d := rel.length()
			var same_way := Vector2(o.vel.x, o.vel.z).dot(Vector2(fwd.x, fwd.z)) > 0.0
			# head-on: only the higher id holds back (both holding = both frozen in the air)
			if d < 35.0 and absf(rel.y) < 5.0 and rel.normalized().dot(fwd) > 0.4 and (same_way or o.id < f.id):
				v_des = minf(v_des, maxf(o.v * 0.8, (d - 12.0) * 0.7))
			elif d < 12.0 + f.v * f.v / (2.0 * f.accel) and absf(rel.y) < 5.0 and rel.dot(o.vel - f.vel) < 0.0 and rel.dot(f.vel) > 0.0 \
					and (rel.dot(o.vel) > -0.5 * d or o.id < f.id):   # a flyer that is (nearly) still counts as ahead
				# a closing flyer at our height (merges, lanes at an angle): the one behind gives way; head-on, the higher id
				v_des = minf(v_des, sqrt(2.0 * f.accel * maxf(d - 9.0, 0.0)))   # stop 9 m short, braking at accel
			elif d < 80.0 and _must_yield(f, o, rel):
				# crossing paths (lanes meet at the docks): the yielding flyer slows so the other passes first
				v_des = minf(v_des, maxf(2.0, (d - 16.0) * 0.35))
	if f.v < v_des:
		f.v = minf(f.v + f.accel * dt, v_des)
	else:
		f.v = maxf(f.v - f.accel * 1.4 * dt, v_des)
	f.pv = f.v
	f.s = minf(f.s + f.v * dt, total)
	# crossing traffic (lane junctions at the docks): the higher id steps up 7 m, eased, never near its pads
	var want := 0.0
	if f.state == "patrol" or (f.s > 25.0 and total - f.s > 45.0):
		for o in flyers:
			if o != f and o.state != "landed" and o.id < f.id:
				var rel: Vector3 = o.pos - f.pos
				var close_v := maxf(-rel.dot(o.vel - f.vel) / maxf(rel.length(), 0.1), 0.0)
				if Vector2(rel.x, rel.z).length() < 24.0 + close_v * 2.0:   # start early when closing fast
					# end at least 7 m above the lower id (its own dodge included); at most 21 m up, else 7 m below
					var base_rel: float = rel.y - (o.dodge - f.dodge)      # o's lane height minus ours
					var up: float = base_rel + o.dodge + 7.0
					var down: float = base_rel + o.dodge - 7.0
					if absf(base_rel + o.dodge) < 7.0:
						want = maxf(want, up) if up <= 21.0 else (want if down >= 0.0 else want)
						if up > 21.0 and down >= 0.0:
							want = maxf(want, down)
	f.dodge = move_toward(f.dodge, want, 4.0 * dt)   # 4 m/s: under the 9.8 m/s2 comfort limit
	var np := f.curve.sample_baked(f.s, true) + Vector3(0, f.dodge, 0)
	var ahead := f.curve.sample_baked(minf(f.s + 4.0, total), true) - np
	var vel := (np - f.pos) / maxf(dt, 0.0001)
	f.vel = vel
	f.pos = np
	var hv := Vector3(ahead.x, 0, ahead.z)
	if hv.length() > 0.3:
		var ty := atan2(hv.x, hv.z)
		var dy := wrapf(ty - f.yaw, -PI, PI)
		var step := clampf(dy, -1.6 * dt, 1.6 * dt)
		f.yaw += step
		f.yaw_rate = lerpf(f.yaw_rate, step / dt, 0.1)
	var lat_acc := f.yaw_rate * Vector2(vel.x, vel.z).length()
	var tb := clampf(atan(lat_acc / 9.8) * 1.2, -MAX_BANK, MAX_BANK)
	f.bank = lerpf(f.bank, -tb, minf(dt * 3.0, 1.0))
	var tp := clampf(-ahead.y / maxf(ahead.length(), 1.0) * 0.5, -0.35, 0.35)
	f.pitch = lerpf(f.pitch, tp, minf(dt * 3.0, 1.0))
	_apply(f)
	if f.s >= total - 0.02:
		if f.state == "patrol":
			_patrol_next(f)
			return
		f.state = "landed"
		city.pads[f.from_pad]["busy"] = false
		f.from_pad = f.to_pad
		f.to_pad = -1
		f.timer = rng.randf_range(6.0, 18.0)
		f.bank = 0.0
		f.pitch = 0.0
		stats["landings"] += 1

## Right of way between two flyers whose paths cross in the next 5 s (closest approach under 10 m). The one that
## has the other ahead of it yields; when both do (head-on-ish), the higher id yields. Opposite lanes that pass
## 3.4 m apart side by side are not a conflict.
func _must_yield(f: Flyer, o: Flyer, rel: Vector3) -> bool:
	var relv := o.vel - f.vel
	var t := 0.0
	if relv.length_squared() > 0.01:
		t = clampf(-rel.dot(relv) / relv.length_squared(), 0.0, 5.0)
	var miss := rel + relv * t
	if miss.length() >= 10.0:
		return false
	if f.vel.length() > 1.0 and o.vel.length() > 1.0 and f.vel.normalized().dot(o.vel.normalized()) < -0.85 and Vector2(miss.x, miss.z).length() >= 3.3:
		return false
	var f_sees := rel.dot(f.vel) > 0.0
	var o_sees := -rel.dot(o.vel) > 0.0
	if f_sees != o_sees:
		return f_sees
	return f.id > o.id

func _apply(f: Flyer) -> void:
	f.node.position = f.pos
	f.node.basis = Basis(Vector3.UP, f.yaw) * Basis(Vector3.RIGHT, f.pitch) * Basis(Vector3.FORWARD, f.bank)
