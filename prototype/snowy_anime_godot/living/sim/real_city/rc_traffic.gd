extends Node3D
## Ground traffic on the real city's street graph (arterials + bridge decks). Right-hand traffic, one lane each
## way. Cars obey the lights at signalled junctions, take turns at the rest one at a time, brake for cars,
## pedestrians and the player, park at the kerb and pull out, and turn round at dead ends.
## Car 4.4 x 1.9 m on 9 m arterials (two 4.5 m lanes) and 7 m bridge decks. Small streets (5 m) are foot-only.
const Veh := preload("res://living/vehicles.gd")
const HALF_LEN := 2.2
const VMAX := 9.0
const ACC := 2.8
const BRK := 6.0
const BOX_MAX := 6.0
const GROUND := 0.08
const COLORS := [Color(0.7, 0.1, 0.2), Color(0.1, 0.3, 0.6), Color(0.85, 0.85, 0.9), Color(0.9, 0.6, 0.1),
	Color(0.15, 0.15, 0.2), Color(0.1, 0.5, 0.4), Color(0.5, 0.2, 0.7)]

class Edge:
	var ge: int
	var a: int
	var b: int
	var dir: Vector3
	var right: Vector3
	var p0: Vector3
	var p1: Vector3
	var len: float
	var axis := ""
	var stop_s := -1.0        # front must stop here (red light or give-way)
	var lit := false
	var hw := 4.5
	var lane := 2.2
	var box_b := 6.0
	var nexts: Array = []
	var len_full := 0.0
	var stub := false         # short dead-end spur (< 30 m): room for one car turning round, so not a route

class Car:
	var node: Node3D
	var e: int
	var nx := -1
	var s := 0.0
	var v := 0.0
	var turn_pts: PackedVector3Array
	var turn_cum: PackedFloat32Array
	var turn_len := 0.0
	var turn_kind := "straight"
	var state := "drive"      # drive | parking | parked | leaving
	var lat := 0.0
	var park_s := -1.0
	var timer := 0.0
	var heading := Vector3.FORWARD
	var pos := Vector3.ZERO
	var waiting := 0.0
	var id := 0
	var holds := -1           # junction node this car has reserved

var city
var edges: Array = []
var cars: Array = []
var owner_of := {}           # unsignalled junction node -> car id
var rng := RandomNumberGenerator.new()
var target_cars := 60
var ped_pts: PackedVector3Array = PackedVector3Array()
var focus := Vector3.ZERO
var next_id := 1
var dbg := false
var stats := {"spawned": 0, "despawned": 0, "parked": 0, "stuck_reset": 0, "red_runs": 0}
var park_chance := 0.25
var main_comp := 0

func setup(c) -> void:
	city = c
	rng.seed = 11
	var g = city.graph
	var counts := {}
	for n in g.nodes:
		counts[n["comp"]] = counts.get(n["comp"], 0) + n["adj"].size()
	var best := -1
	for k in counts:
		if counts[k] > best:
			best = counts[k]
			main_comp = k
	for i in g.edges.size():
		if g.nodes[g.edges[i]["a"]]["comp"] == main_comp:
			_add_edge(i, g.edges[i]["a"], g.edges[i]["b"])
			_add_edge(i, g.edges[i]["b"], g.edges[i]["a"])
	for k in edges.size():
		var e: Edge = edges[k]
		var deg: int = g.nodes[e.b]["adj"].size()
		e.stub = deg == 1 and e.len_full < 30.0
		for k2 in edges.size():
			var f: Edge = edges[k2]
			if f.a == e.b and (f.b != e.a or deg == 1):
				e.nexts.append(k2)

func _add_edge(ge: int, a: int, b: int) -> void:
	var g = city.graph
	var e := Edge.new()
	e.ge = ge
	e.a = a
	e.b = b
	var A: Vector2 = g.nodes[a]["pos"]
	var B: Vector2 = g.nodes[b]["pos"]
	var L := A.distance_to(B)
	var d := (B - A) / L
	e.dir = Vector3(d.x, 0, d.y)
	e.right = Vector3(-e.dir.z, 0, e.dir.x)
	e.hw = g.edges[ge]["hw"]
	e.lane = e.hw * 0.49
	var box_a := minf(BOX_MAX, L * 0.3)
	e.box_b = minf(BOX_MAX, L * 0.3)
	e.p0 = Vector3(A.x, GROUND, A.y) + e.right * e.lane + e.dir * box_a
	e.p1 = Vector3(B.x, GROUND, B.y) + e.right * e.lane - e.dir * e.box_b
	e.len = e.p0.distance_to(e.p1)
	e.len_full = L
	var nb: Dictionary = g.nodes[b]
	if nb["light"]:
		e.lit = true
		e.axis = g.axis_of(ge, b)
	# stop line: STOP_LINE metres before the junction centre (same for lights and give-way)
	e.stop_s = e.len - maxf(city.STOP_LINE - e.box_b, 0.8)
	edges.append(e)

# --------------------------------------------------------------- hooks for living/sky_traffic.gd
var _hard := INF             # the speed this tick that must not be passed (full brakes), beside the gentle wish
## gentle speed for a stop `gap` metres ahead; also notes the speed full brakes would need
func _stop_v(gap: float) -> float:
	_hard = minf(_hard, sqrt(2.0 * BRK * maxf(gap, 0.0)))
	return sqrt(2.0 * BRK * maxf(gap, 0.0))
func _top_speed(_c: Car) -> float:
	return VMAX
func _look_ahead(c: Car) -> float:
	return maxf(12.0, c.v * 2.4)
func _pick_next(_c: Car) -> int:
	return -1                # -1: draw a turn at random
func _wish(_c: Car, v_des: float) -> float:
	return v_des
func _speed(c: Car, v_des: float, dt: float) -> float:
	return minf(c.v + ACC * dt, v_des) if c.v < v_des else maxf(c.v - 9.0 * dt, v_des)
func _open(_k: int) -> bool:
	return true              # false: this lane runs into a building, nobody drives there
func _slot(_c: Car, node: int) -> int:
	return node              # what a car reserves at a junction (living: one place per flying height)
func _apart(_c: Car, _o: Car) -> bool:
	return false             # true: the two fly at different heights and cannot touch

# --------------------------------------------------------------- path helpers
func _plan_turn(c: Car) -> void:
	var e: Edge = edges[c.e]
	c.turn_pts = PackedVector3Array()
	c.turn_cum = PackedFloat32Array()
	c.turn_len = 0.0
	c.turn_kind = "none"
	c.nx = -1
	if e.nexts.is_empty():
		return
	var weights := []
	var wsum := 0.0
	for k in e.nexts:
		var f: Edge = edges[k]
		var d := e.dir.dot(f.dir)
		var w := 0.55 if d > 0.7 else (0.25 if e.right.dot(f.dir) > 0 else 0.2)
		if d < -0.9:
			w = 1.0
		if f.stub and e.nexts.size() > 1:
			w = 0.0          # cars queued into short dead-end spurs and locked up turning round (gridlock breaker)
		weights.append(w)
		wsum += w
	var r := rng.randf() * wsum
	var pick: int = e.nexts[0]
	for q in e.nexts.size():
		r -= weights[q]
		if r <= 0.0:
			pick = e.nexts[q]
			break
	var planned := _pick_next(c)
	if planned >= 0:
		pick = planned
	c.nx = pick
	var f: Edge = edges[pick]
	var P0 := e.p1
	var P2 := f.p0
	var d2 := e.dir.dot(f.dir)
	c.turn_kind = "straight"
	var n := 12
	var acc := 0.0
	var prev := P0
	c.turn_pts.append(P0)
	c.turn_cum.append(0.0)
	if d2 < -0.9:
		c.turn_kind = "uturn"
		var C1 := P0 + e.dir * 7.0
		var C2 := P2 + e.dir * 7.0
		for k in range(1, n + 1):
			var t := float(k) / n
			var u := 1.0 - t
			var pt := P0 * u * u * u + C1 * 3.0 * u * u * t + C2 * 3.0 * u * t * t + P2 * t * t * t
			acc += prev.distance_to(pt)
			c.turn_pts.append(pt)
			c.turn_cum.append(acc)
			prev = pt
	else:
		var ctrl := (P0 + P2) * 0.5
		if d2 < 0.97:
			# corner where the two lane lines meet
			var a2 := Vector2(P0.x, P0.z)
			var b2 := Vector2(P0.x + e.dir.x, P0.z + e.dir.z)
			var c2 := Vector2(P2.x, P2.z)
			var d3 := Vector2(P2.x + f.dir.x, P2.z + f.dir.z)
			var den := (b2 - a2).cross(d3 - c2)
			if absf(den) > 0.05:
				var t := (c2 - a2).cross(d3 - c2) / den
				if t > -2.0 and t < 40.0:
					ctrl = P0 + e.dir * t
			c.turn_kind = "right" if e.right.dot(f.dir) > 0 else "left"
		for k in range(1, n + 1):
			var t := float(k) / n
			var pt := P0 * (1 - t) * (1 - t) + ctrl * 2 * t * (1 - t) + P2 * t * t
			acc += prev.distance_to(pt)
			c.turn_pts.append(pt)
			c.turn_cum.append(acc)
			prev = pt
	c.turn_len = acc

func path_pos(c: Car, s: float) -> Vector3:
	var e: Edge = edges[c.e]
	if s <= e.len:
		return e.p0 + e.dir * maxf(s, 0.0)
	var u := s - e.len
	if c.turn_pts.is_empty():
		return e.p1 + e.dir * u
	if u >= c.turn_len:
		var f: Edge = edges[c.nx]
		return f.p0 + f.dir * (u - c.turn_len)
	var k := 1
	while k < c.turn_cum.size() - 1 and c.turn_cum[k] < u:
		k += 1
	var t := inverse_lerp(c.turn_cum[k - 1], c.turn_cum[k], u)
	return c.turn_pts[k - 1].lerp(c.turn_pts[k], t)

# --------------------------------------------------------------- spawn
func spawn_at(edge_i: int, s: float, v := VMAX * 0.6) -> Car:
	var c := Car.new()
	c.e = edge_i
	c.s = s
	c.v = v
	c.id = next_id
	next_id += 1
	c.node = Veh.make_car(COLORS[rng.randi() % COLORS.size()])
	add_child(c.node)
	_plan_turn(c)
	_maybe_park(c)
	c.pos = path_pos(c, s)
	c.heading = (edges[edge_i] as Edge).dir
	_apply(c)
	cars.append(c)
	stats["spawned"] += 1
	return c

func _maybe_park(c: Car) -> void:
	var e: Edge = edges[c.e]
	c.park_s = -1.0
	if e.len < 42.0 or e.hw < 4.0:
		return
	if rng.randf() < park_chance:
		c.park_s = rng.randf_range(maxf(c.s + 4.0, 16.0), e.len - 24.0)
		if c.park_s < c.s + 4.0:
			c.park_s = -1.0
		for o in cars:
			if o.state == "parked" and o.e == c.e and absf(o.s - c.park_s) < 7.0:
				c.park_s = -1.0

func populate_initial() -> void:
	var tries := 0
	while cars.size() < target_cars and tries < 800:
		tries += 1
		var k := rng.randi() % edges.size()
		var e: Edge = edges[k]
		if e.len < 26.0 or not _open(k):
			continue
		var s := rng.randf_range(8.0, e.len - 16.0)
		var ok := true
		for o in cars:
			if o.e == k and absf(o.s - s) < 10.0:
				ok = false
			elif o.e != k and (o.pos as Vector3).distance_to(e.p0 + e.dir * s) < 6.0:
				ok = false
		if ok:
			spawn_at(k, s, rng.randf_range(3.0, 7.0))

func tick(dt: float) -> void:
	var drop := []
	_rebuild_grids()
	for c in cars:
		_update(c, dt)
		if c.waiting > 90.0 and c.state == "drive":
			drop.append(c)          # gridlock breaker: remove it, a fresh one appears elsewhere
	for c in drop:
		if dbg:
			print("BREAKER ", _describe(c))
		_remove(c)
		stats["stuck_reset"] += 1
	if cars.size() < target_cars and Engine.get_physics_frames() % 30 == 0:
		var k := rng.randi() % edges.size()
		var e: Edge = edges[k]
		if e.len > 26.0 and _open(k):
			var s := rng.randf_range(8.0, e.len - 16.0)
			var p := e.p0 + e.dir * s
			if p.distance_to(focus) > 60.0:
				var ok := true
				for o in cars:
					if (o.pos as Vector3).distance_to(p) < 9.0:
						ok = false
				if ok:
					spawn_at(k, s, 5.0)

func _remove(c: Car) -> void:
	_release(c)
	cars.erase(c)
	c.node.queue_free()
	stats["despawned"] += 1

func _release(c: Car) -> void:
	if c.holds >= 0 and owner_of.get(c.holds, -1) == c.id:
		owner_of.erase(c.holds)
	c.holds = -1

# --------------------------------------------------------------- per-car logic
func _update(c: Car, dt: float) -> void:
	var e: Edge = edges[c.e]
	var front := c.s + HALF_LEN
	var jn := _slot(c, e.b)
	_hard = INF
	var v_des := _top_speed(c)
	if c.state == "parked":
		c.timer -= dt
		c.v = 0.0
		if c.timer <= 0.0 and _rear_clear(c):
			c.state = "leaving"
			c.park_s = c.s
		_apply(c)
		return
	# a reservation held from behind another car (that car got in front on a short edge) is given back
	if c.holds >= 0 and c.holds == jn and front <= e.len and not _first_in_line(c):
		_release(c)
	# junction: red light / yellow, or one-at-a-time at unsignalled junctions
	if c.nx >= 0 and front <= e.stop_s + 0.3 and front > e.stop_s - 60.0:
		var gap := e.stop_s - front
		if e.lit:
			if not city.car_may_go(e.axis, gap, c.v):
				v_des = minf(v_des, _stop_v(gap - 0.35))
		else:
			var own = owner_of.get(jn, -1)
			if own == -1 or own == c.id:
				if gap < 2.0 and _node_free_of_others(c, e):
					if c.holds >= 0 and c.holds != jn:
						_release(c)
					owner_of[jn] = c.id
					c.holds = jn
				elif gap >= 2.0:
					pass
				else:
					v_des = minf(v_des, _stop_v(gap - 0.35))
			else:
				v_des = minf(v_des, _stop_v(gap - 0.35))
	elif c.nx >= 0 and not e.lit and e.stop_s < HALF_LEN + 0.3 and c.holds != jn and front <= e.len + 0.3:
		# short edge (9-13 m between junctions): its give-way line lies inside the previous junction, so the check
		# above never ran and cars rolled into the next junction unreserved. Claim it here; else wait at the end.
		var own2 = owner_of.get(jn, -1)
		if (own2 == -1 or own2 == c.id) and _first_in_line(c) and _node_free_of_others(c, e):
			if c.holds >= 0:
				_release(c)
			owner_of[jn] = c.id
			c.holds = jn
		else:
			v_des = minf(v_des, _stop_v(e.len - front - 0.2))
	# the NEXT approach: short edges (9-13 m) leave too little room to stop once on them, so brake for its line now
	if c.nx >= 0:
		var nf: Edge = edges[c.nx]
		if nf.nexts.size() > 0:
			var gapn := e.len + c.turn_len + nf.stop_s - front
			if gapn < 40.0 and gapn > -0.3:
				if nf.lit and not city.car_may_go(nf.axis, gapn, c.v):
					v_des = minf(v_des, _stop_v(gapn - 0.35))
	if c.turn_kind == "left" and e.lit and front <= e.len + 0.5:
		var gap2 := (e.len - 0.5) - front
		if gap2 < 8.0 and not _left_clear(c, e):
			v_des = minf(v_des, _stop_v(gap2))
	# obstacles ahead along the path
	var look := _look_ahead(c)
	var d := 1.5
	var hit := -1.0
	while d <= look:
		var p := path_pos(c, front + d)
		if _blocked(c, p):
			hit = d
			break
		d += 1.5
	if hit > 0.0:
		v_des = minf(v_des, _stop_v(hit - 2.2))
	# parking state machine
	var off := e.hw - 1.0 - e.lane
	if c.state == "drive" and c.park_s > 0.0 and c.s >= c.park_s - 24.0:
		c.state = "parking"
	if c.state == "parking" and c.waiting > 4.0:
		c.state = "leaving"          # the kerb space is taken: give up and pull back into the lane
		c.park_s = c.s - (1.0 - c.lat / maxf(off, 0.01)) * 14.0
	if c.state == "parking":
		var prog := clampf((c.s - (c.park_s - 24.0)) / 12.0, 0.0, 1.0)
		c.lat = smoothstep(0.0, 1.0, prog) * off
		var rem := c.park_s - c.s
		v_des = minf(v_des, maxf(sqrt(2.0 * 2.0 * maxf(rem - 0.2, 0.0)), 0.0) if prog >= 1.0 else 3.5)
		if prog >= 1.0 and rem <= 0.3 and c.v < 0.4:
			c.state = "parked"
			c.v = 0.0
			c.timer = rng.randf_range(20.0, 50.0)
			stats["parked"] += 1
			_apply(c)
			return
	elif c.state == "leaving":
		var prog2 := clampf((c.s - c.park_s) / 14.0, 0.0, 1.0)
		c.lat = (1.0 - smoothstep(0.0, 1.0, prog2)) * off
		v_des = minf(v_des, 2.0 + c.s - c.park_s)
		if prog2 >= 1.0:
			c.state = "drive"
			c.park_s = -1.0
	c.v = _speed(c, _wish(c, v_des), dt)
	if c.v < 0.05:
		c.waiting += dt
	else:
		c.waiting = 0.0
	var f0 := c.s + HALF_LEN
	c.s += c.v * dt
	if e.lit and f0 <= e.stop_s and c.s + HALF_LEN > e.stop_s and city.light(e.axis) == "R" and _red_for(e.axis) > 1.0:
		stats["red_runs"] += 1
		if dbg:
			print("RED RUN car ", c.id, " v ", c.v, " vdes ", v_des, " stop_s ", e.stop_s, " len ", e.len, " f0 ", f0, " state ", c.state, " red_for ", _red_for(e.axis), " turn ", c.turn_kind, " waiting ", c.waiting)
	var total := e.len + c.turn_len
	if c.nx >= 0 and c.s >= total:
		c.s -= total
		c.e = c.nx
		_plan_turn(c)
		_maybe_park(c)
	# leave the junction reservation once the whole car is past the box
	if c.holds >= 0:
		var ce: Edge = edges[c.e]
		# out of the box: past 5.4 m, or already queuing for the next junction (short edges), so a held node never
		# waits on another held node (that was the gridlock)
		if _slot(c, ce.b) != c.holds and (_slot(c, ce.a) != c.holds or c.s > minf(HALF_LEN * 2.0 + 1.0, ce.stop_s - HALF_LEN - 0.5)):
			_release(c)
	_apply(c)

## seconds the light on `axis` has been red (yellow-dilemma cars that went on yellow get 1 s grace, as in the greybox)
func _red_for(axis: String) -> float:
	var u := fposmod(city.clock - (16.0 if axis == "z" else 0.0), 32.0)
	return u - 14.0 if u >= 14.0 else 0.0

## "don't block the box": only enter an unsignalled junction when the exit lane has room for this car
func _node_free_of_others(c: Car, e: Edge) -> bool:
	for o in cars:
		if o != c and not _apart(c, o) and o.e == c.nx and o.s < HALF_LEN * 2.0 + 3.0:
			return false
	return true

func _describe(c: Car, depth := 0) -> String:
	var e: Edge = edges[c.e]
	var s := "car %d e%d(%d->%d len %.1f lit %s nexts %d) s %.1f stop %.1f state %s turn %s nx %d hold %d owner_b %d wait %.0f" % [
		c.id, c.e, e.a, e.b, e.len, e.lit, e.nexts.size(), c.s, e.stop_s, c.state, c.turn_kind, c.nx, c.holds,
		owner_of.get(_slot(c, e.b), -1), c.waiting]
	if depth < 3:
		var front := c.s + HALF_LEN
		var d := 1.5
		while d <= 12.0:
			var p := path_pos(c, front + d)
			for o in cars:
				if o != c and o.state != "parked" and absf(o.pos.x - p.x) < 2.0 and absf(o.pos.z - p.z) < 2.0 and (o.pos - c.pos).dot(c.heading) > 0.0:
					return s + "\n   <- blocked at %.1f by " % d + _describe(o, depth + 1)
			for q in ped_pts:
				if absf(q.x - p.x) < 1.7 and absf(q.z - p.z) < 1.7:
					return s + "\n   <- blocked by a pedestrian at %.1f" % d
			d += 1.5
		var own = owner_of.get(_slot(c, e.b), -1)
		if own != -1 and own != c.id:
			for o in cars:
				if o.id == own:
					return s + "\n   <- junction held by " + _describe(o, depth + 1)
	return s

## no other car ahead of c on its edge (a car may only reserve the junction when it is the first in the queue;
## a reservation made from second place locked the junction for the car in front)
func _first_in_line(c: Car) -> bool:
	for o in cars:
		if o != c and not _apart(c, o) and o.e == c.e and o.s > c.s and o.state != "parked":
			return false
	return true

func _rear_clear(c: Car) -> bool:
	for o in cars:
		if o != c and o.e == c.e and o.s < c.s and c.s - o.s < 22.0 and o.v > 1.0:
			return false
	return true

func _left_clear(c: Car, e: Edge) -> bool:
	for o in cars:
		var oe: Edge = edges[o.e]
		if not _apart(c, o) and oe.b == e.b and oe.dir.dot(e.dir) < -0.5 and o.s > oe.len - 22.0 and o.v > 0.5:
			return false
	return true

## spatial hash (GCELL m) of cars and pedestrians, rebuilt once per tick: _blocked() was 60 cars x 15 probes x
## (60 cars + 100 peds) per tick, the biggest simulation cost
const GCELL := 6.0
var _cgrid := {}
var _pgrid := {}
func _rebuild_grids() -> void:
	_cgrid.clear()
	_pgrid.clear()
	for o in cars:
		var k := Vector2i(floori(o.pos.x / GCELL), floori(o.pos.z / GCELL))
		if _cgrid.has(k):
			_cgrid[k].append(o)
		else:
			_cgrid[k] = [o]
	for q in ped_pts:
		var k := Vector2i(floori(q.x / GCELL), floori(q.z / GCELL))
		if _pgrid.has(k):
			_pgrid[k].append(q)
		else:
			_pgrid[k] = [q]

func _near(grid: Dictionary, p: Vector3) -> Array:
	var cx := floori(p.x / GCELL)
	var cz := floori(p.z / GCELL)
	var out := []
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var l = grid.get(Vector2i(cx + dx, cz + dz))
			if l != null:
				out.append_array(l)
	return out

func _blocked(c: Car, p: Vector3) -> bool:
	for q in _near(_pgrid, p):
		if absf(q.x - p.x) < 1.7 and absf(q.z - p.z) < 1.7:
			return true
	for o in _near(_cgrid, p):
		if o == c or o.state == "parked" or _apart(c, o):
			continue
		if c.turn_kind == "uturn" and o.turn_kind == "uturn" and c.s > edges[c.e].len and o.s > edges[o.e].len:
			continue                 # two cars turning round at the same dead end swing past each other
		if absf(o.pos.x - p.x) < 2.0 and absf(o.pos.z - p.z) < 2.0:
			if (o.pos - c.pos).dot(c.heading) > 0.0:
				if (c.pos - o.pos).dot(o.heading) > 0.0 and o.v < 0.3 and _has_way(c, o):
					continue     # both stopped nose to nose (paths cross in a turn): one goes first, not neither
				return true
	return false

## right of way in a nose-to-nose standoff: the car holding a junction, else the lower id
func _has_way(c: Car, o: Car) -> bool:
	if (c.holds >= 0) != (o.holds >= 0):
		return c.holds >= 0
	return c.id < o.id

func _apply(c: Car) -> void:
	var p := path_pos(c, c.s)
	var q := path_pos(c, c.s + 1.0)
	var fwd := (q - p)
	fwd.y = 0
	if fwd.length() > 0.01:
		c.heading = c.heading.lerp(fwd.normalized(), 0.25).normalized()
	var right := Vector3(-c.heading.z, 0, c.heading.x)
	c.pos = p + right * c.lat
	c.pos.y = GROUND
	c.node.position = c.pos
	c.node.rotation.y = atan2(c.heading.x, c.heading.z)
