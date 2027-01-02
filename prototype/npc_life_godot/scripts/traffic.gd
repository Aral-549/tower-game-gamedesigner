extends Node3D
## Ground traffic on a lane graph. Right-hand traffic, lane offset 2.2 m. Cars obey lights, brake for
## cars/pedestrians/the player on their path, take right/left/straight turns, park and leave, spawn/despawn
## at portals outside the city.
const City := preload("res://scripts/city.gd")
const Veh := preload("res://scripts/vehicles.gd")
const LANE := 2.2
const PARK_OFF := 4.1
const HALF_LEN := 2.2
const VMAX := 9.0
const ACC := 2.8
const BRK := 6.0
const BOX := 5.0          # half size of the intersection box
const STOP_BACK := 4.6    # stop line distance before the box edge... measured from edge end

class Edge:
	var a: int
	var b: int
	var dir: Vector3
	var right: Vector3
	var p0: Vector3
	var p1: Vector3
	var len: float
	var axis: String
	var stop_s := -1.0        # front must stop here on red (-1: no light)
	var b_is_portal := false
	var a_is_portal := false
	var nexts: Array = []     # edge indices leaving node b (no U-turn)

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

var city
var nodes: Array = []        # {pos, portal, ix, iz}
var edges: Array = []
var cars: Array = []
var portals_out: Array = []  # edge indices that start at a portal
var rng := RandomNumberGenerator.new()
var target_cars := 34
var ped_pts: PackedVector3Array = PackedVector3Array()   # pedestrians/player on or near the road
var focus := Vector3.ZERO    # player position (spawn only off-camera)
var next_id := 1
var dbg := false
var stats := {"spawned": 0, "despawned": 0, "parked": 0}
var park_chance := 0.3
const COLORS := [Color(0.7, 0.1, 0.2), Color(0.1, 0.3, 0.6), Color(0.85, 0.85, 0.9), Color(0.9, 0.6, 0.1),
	Color(0.15, 0.15, 0.2), Color(0.1, 0.5, 0.4), Color(0.5, 0.2, 0.7)]

func setup(c) -> void:
	city = c
	rng.seed = 11
	_build_graph()

func _node_id(ix: int, iz: int) -> int:
	return ix * 4 + iz

func _build_graph() -> void:
	for ix in 4:
		for iz in 4:
			nodes.append({"pos": Vector3(City.R[ix], 0, City.R[iz]), "portal": false, "ix": ix, "iz": iz})
	var links := []
	for ix in 4:
		for iz in 4:
			if ix < 3:
				links.append([_node_id(ix, iz), _node_id(ix + 1, iz)])
			if iz < 3:
				links.append([_node_id(ix, iz), _node_id(ix, iz + 1)])
	for iz in 4:
		nodes.append({"pos": Vector3(-112, 0, City.R[iz]), "portal": true})
		links.append([nodes.size() - 1, _node_id(0, iz)])
		nodes.append({"pos": Vector3(112, 0, City.R[iz]), "portal": true})
		links.append([nodes.size() - 1, _node_id(3, iz)])
	for ix in 4:
		nodes.append({"pos": Vector3(City.R[ix], 0, -112), "portal": true})
		links.append([nodes.size() - 1, _node_id(ix, 0)])
		nodes.append({"pos": Vector3(City.R[ix], 0, 112), "portal": true})
		links.append([nodes.size() - 1, _node_id(ix, 3)])
	for l in links:
		_add_edge(l[0], l[1])
		_add_edge(l[1], l[0])
	for k in edges.size():
		var e: Edge = edges[k]
		for k2 in edges.size():
			var f: Edge = edges[k2]
			if f.a == e.b and f.b != e.a:
				e.nexts.append(k2)
		if e.a_is_portal:
			portals_out.append(k)

func _add_edge(a: int, b: int) -> void:
	var e := Edge.new()
	e.a = a
	e.b = b
	var A: Vector3 = nodes[a]["pos"]
	var B: Vector3 = nodes[b]["pos"]
	e.dir = (B - A).normalized()
	e.right = Vector3(-e.dir.z, 0, e.dir.x)
	e.axis = "x" if absf(e.dir.x) > 0.5 else "z"
	e.a_is_portal = nodes[a]["portal"]
	e.b_is_portal = nodes[b]["portal"]
	e.p0 = A + e.right * LANE + (Vector3.ZERO if e.a_is_portal else e.dir * BOX)
	e.p1 = B + e.right * LANE - (Vector3.ZERO if e.b_is_portal else e.dir * BOX)
	e.len = e.p0.distance_to(e.p1)
	if not e.b_is_portal:
		e.stop_s = e.len - STOP_BACK
	edges.append(e)

# --------------------------------------------------------------- path helpers
func _plan_turn(c: Car) -> void:
	var e: Edge = edges[c.e]
	c.turn_pts = PackedVector3Array()
	c.turn_cum = PackedFloat32Array()
	c.turn_len = 0.0
	c.turn_kind = "none"
	if e.b_is_portal:
		c.nx = -1
		return
	# choose next edge: straight 55%, right 25%, left 20% (if available)
	var opts: Array = e.nexts
	var weights := []
	var wsum := 0.0
	for k in opts:
		var f: Edge = edges[k]
		var d := e.dir.dot(f.dir)
		var w := 0.55 if d > 0.5 else (0.25 if e.right.dot(f.dir) > 0.5 else 0.2)
		if f.b_is_portal and nodes[f.b]["portal"]:
			w *= 0.6
		weights.append(w)
		wsum += w
	var r := rng.randf() * wsum
	var pick: int = opts[0]
	for q in opts.size():
		r -= weights[q]
		if r <= 0.0:
			pick = opts[q]
			break
	c.nx = pick
	var f: Edge = edges[pick]
	var P0 := e.p1
	var P2 := f.p0
	var ctrl := (P0 + P2) * 0.5
	c.turn_kind = "straight"
	if absf(e.dir.dot(f.dir)) < 0.5:
		ctrl = P0 + e.dir * (P2 - P0).dot(e.dir)
		c.turn_kind = "right" if e.right.dot(f.dir) > 0 else "left"
	var n := 10
	var acc := 0.0
	var prev := P0
	c.turn_pts.append(P0)
	c.turn_cum.append(0.0)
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
	if e.a_is_portal or e.b_is_portal or e.len < 40.0:
		return
	if rng.randf() < park_chance:
		c.park_s = rng.randf_range(maxf(c.s + 4.0, 14.0), e.len - 16.0)
		if c.park_s < c.s + 4.0:
			c.park_s = -1.0
		# no two parked cars close together
		for o in cars:
			if o.state == "parked" and o.e == c.e and absf(o.s - c.park_s) < 7.0:
				c.park_s = -1.0

func populate_initial() -> void:
	var tries := 0
	while cars.size() < target_cars and tries < 400:
		tries += 1
		var k := rng.randi() % edges.size()
		var e: Edge = edges[k]
		if e.a_is_portal or e.b_is_portal:
			continue
		var s := rng.randf_range(12.0, e.len - 12.0)
		var ok := true
		for o in cars:
			if o.e == k and absf(o.s - s) < 9.0:
				ok = false
		if ok:
			spawn_at(k, s, rng.randf_range(3.0, 7.0))

var _spawn_cd := 0.0

func tick(dt: float) -> void:
	_spawn_cd -= dt
	if _spawn_cd <= 0.0 and cars.size() < target_cars:
		_spawn_cd = 0.8
		var k: int = portals_out[rng.randi() % portals_out.size()]
		var e: Edge = edges[k]
		if e.p0.distance_to(focus) > 70.0:
			var free := true
			for o in cars:
				if o.e == k and o.s < 14.0:
					free = false
			if free:
				spawn_at(k, 0.0, VMAX * 0.7)
	var gone := []
	for c in cars:
		_update(c, dt)
		var e: Edge = edges[c.e]
		if e.b_is_portal and c.s >= e.len:
			gone.append(c)
	for c in gone:
		cars.erase(c)
		c.node.queue_free()
		stats["despawned"] += 1

# --------------------------------------------------------------- per-car logic
func _update(c: Car, dt: float) -> void:
	var e: Edge = edges[c.e]
	var front := c.s + HALF_LEN
	var v_des := VMAX
	if c.state == "parked":
		c.timer -= dt
		c.v = 0.0
		if c.timer <= 0.0 and _rear_clear(c):
			c.state = "leaving"
			c.park_s = c.s
		_apply(c)
		return
	# red light / yellow
	if e.stop_s > 0.0 and front <= e.stop_s + 0.3:
		var gap := e.stop_s - front
		if not city.car_may_go(e.axis, gap, c.v):
			v_des = minf(v_des, sqrt(2.0 * BRK * maxf(gap - 0.35, 0.0)))
	# left turn: give way to oncoming traffic before entering the box
	if c.turn_kind == "left" and front <= e.len + 0.5:
		var gap2 := (e.len - 0.5) - front
		if gap2 < 8.0 and not _left_clear(c, e):
			v_des = minf(v_des, sqrt(2.0 * BRK * maxf(gap2, 0.0)))
	# obstacles ahead along the path
	var look := maxf(12.0, c.v * 2.4)
	var d := 1.5
	var hit := -1.0
	while d <= look:
		var p := path_pos(c, front + d)
		if _blocked(c, p):
			hit = d
			break
		d += 1.5
	if hit > 0.0:
		v_des = minf(v_des, sqrt(2.0 * BRK * maxf(hit - 2.2, 0.0)))
	# parking state machine
	if c.state == "drive" and c.park_s > 0.0 and c.s >= c.park_s - 24.0:
		c.state = "parking"
	if c.state == "parking":
		var prog := clampf((c.s - (c.park_s - 24.0)) / 12.0, 0.0, 1.0)
		c.lat = smoothstep(0.0, 1.0, prog) * (PARK_OFF - LANE)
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
		c.lat = (1.0 - smoothstep(0.0, 1.0, prog2)) * (PARK_OFF - LANE)
		v_des = minf(v_des, 2.0 + c.s - c.park_s)
		if prog2 >= 1.0:
			c.state = "drive"
			c.park_s = -1.0
	# speed
	if c.v < v_des:
		c.v = minf(c.v + ACC * dt, v_des)
	else:
		c.v = maxf(c.v - 9.0 * dt, v_des)
	if c.v < 0.05:
		c.waiting += dt
	else:
		c.waiting = 0.0
	var f0 := c.s + HALF_LEN
	c.s += c.v * dt
	if dbg and e.stop_s > 0.0 and f0 <= e.stop_s and c.s + HALF_LEN > e.stop_s and city.light(e.axis) == "R":
		print("RED RUN car ", c.id, " v ", c.v, " axis ", e.axis, " light ", city.light(e.axis), " t ", fposmod(city.clock, 32.0), " tgreen ", city.time_to_green(e.axis), " state ", c.state, " vdes ", v_des)
	# edge change
	var total := e.len + c.turn_len
	if c.nx >= 0 and c.s >= total:
		c.s -= total
		c.e = c.nx
		_plan_turn(c)
		_maybe_park(c)
	_apply(c)

func _rear_clear(c: Car) -> bool:
	for o in cars:
		if o != c and o.e == c.e and o.s < c.s and c.s - o.s < 22.0 and o.v > 1.0:
			return false
	return true

func _left_clear(c: Car, e: Edge) -> bool:
	# any car on the opposite approach (edge into the same node, opposite direction) close to the box
	for o in cars:
		var oe: Edge = edges[o.e]
		if oe.b == e.b and oe.dir.dot(e.dir) < -0.5 and o.s > oe.len - 22.0 and o.v > 0.5:
			return false
	return true

func _blocked(c: Car, p: Vector3) -> bool:
	for q in ped_pts:
		if absf(q.x - p.x) < 1.7 and absf(q.z - p.z) < 1.7:
			return true
	for o in cars:
		if o == c or o.state == "parked":
			continue
		if absf(o.pos.x - p.x) < 2.0 and absf(o.pos.z - p.z) < 2.0:
			# ignore cars that are behind us
			if (o.pos - c.pos).dot(c.heading) > 0.0:
				return true
	return false

func _apply(c: Car) -> void:
	var p := path_pos(c, c.s)
	var q := path_pos(c, c.s + 1.0)
	var fwd := (q - p)
	fwd.y = 0
	if fwd.length() > 0.01:
		c.heading = c.heading.lerp(fwd.normalized(), 0.25).normalized()
	var e: Edge = edges[c.e]
	var right := Vector3(-c.heading.z, 0, c.heading.x)
	c.pos = p + right * c.lat
	c.pos.y = 0.0
	c.node.position = c.pos
	c.node.rotation.y = atan2(c.heading.x, c.heading.z)
