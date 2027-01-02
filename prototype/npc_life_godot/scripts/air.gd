extends Node3D
## Air traffic (flying cars + drones on 3D lanes between rooftop pads) and the maglev ring.
const City := preload("res://scripts/city.gd")
const Veh := preload("res://scripts/vehicles.gd")
const Motion := preload("res://brain/motion.gd")

const LAYER_BASE := 100.0
const LAYER_STEP := 8.0
const MAX_BANK := 0.5

class Flyer:
	var node: Node3D
	var kind := "car"
	var state := "landed"      # landed | flying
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
	var layer := 0
	var vmax := 24.0
	var accel := 5.0
	var yaw_rate := 0.0
	var id := 0
	var pv := 0.0

var dbg := false
var city
var flyers: Array = []
var rng := RandomNumberGenerator.new()
var stats := {"takeoffs": 0, "landings": 0}

# ---- maglev
var ring: PackedVector3Array = PackedVector3Array()
var ring_cum: PackedFloat32Array = PackedFloat32Array()
var ring_len := 0.0
var station_s: Array = []        # ring position of each station centre
var train_cars: Array = []
var train_head := 0.0
var train_v := 0.0
var train_next := 0
var train_dwell := 0.0
var dwelling_station := -1       # station index while the train stands in it, else -1
var train_events: Array = []     # ["arrive", idx] appended; consumer clears
const TRAIN_N := 4
const CAR_LEN := 11.0
const CAR_GAP := 1.5
const RING_Y := 12.0
const RING_HALF := 24.0

func setup(c) -> void:
	city = c
	rng.seed = 21
	_build_ring()

# =============================================================== flyers
func populate(n_cars: int, n_drones: int) -> void:
	var free := []
	for k in city.pads.size():
		if not city.pads[k]["ground"]:
			free.append(k)
	free.shuffle()
	var idx := 0
	for k in n_cars + n_drones:
		if free.is_empty():
			break
		var f := Flyer.new()
		f.id = k + 1
		f.kind = "car" if k < n_cars else "drone"
		f.vmax = 22.0 if f.kind == "car" else 28.0
		f.accel = 5.0 if f.kind == "car" else 7.0
		f.layer = k % 7
		var col := Color.from_hsv(rng.randf(), 0.5, 0.8) if f.kind == "car" else Color(0.15, 0.15, 0.2)
		f.node = Veh.make_flyer(f.kind, col)
		add_child(f.node)
		f.from_pad = free.pop_back() if not free.is_empty() else 0
		city.pads[f.from_pad]["busy"] = true
		f.pos = city.pads[f.from_pad]["pos"]
		f.timer = rng.randf_range(0.0, 8.0)
		f.yaw = rng.randf() * TAU
		flyers.append(f)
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
	var A: Vector3 = city.pads[f.from_pad]["pos"]
	var B: Vector3 = city.pads[f.to_pad]["pos"]
	var alt := LAYER_BASE + f.layer * LAYER_STEP
	var pts := [A, A + Vector3(0, 10, 0), Vector3(A.x, alt - 8.0, A.z), Vector3(A.x, alt, A.z)]
	# Manhattan lane over the avenues: corner then target
	pts.append(Vector3(A.x, alt, B.z))
	pts.append(Vector3(B.x, alt, B.z))
	pts.append(Vector3(B.x, B.y + 26.0, B.z))
	pts.append(Vector3(B.x, B.y + 8.0, B.z))
	pts.append(B + Vector3(0, 0.6, 0))
	# drop duplicates (A.x==B.x etc.)
	var clean := []
	for p in pts:
		if clean.is_empty() or clean[-1].distance_to(p) > 1.0:
			clean.append(p)
	f.curve = Curve3D.new()
	f.curve.bake_interval = 1.0
	for i in clean.size():
		var prev: Vector3 = clean[maxi(i - 1, 0)]
		var nxt: Vector3 = clean[mini(i + 1, clean.size() - 1)]
		var tan := (nxt - prev)
		var l1 = clean[i].distance_to(prev) if i > 0 else 0.0
		var l2 = clean[i].distance_to(nxt) if i < clean.size() - 1 else 0.0
		var hlen := minf(minf(l1, l2) if (l1 > 0.0 and l2 > 0.0) else maxf(l1, l2), 40.0) * 0.35
		var tn := tan.normalized() * hlen if tan.length() > 0.01 else Vector3.ZERO
		if i == 0 or i == clean.size() - 1:
			tn = Vector3(0, hlen if i == 0 else -hlen, 0)
		f.curve.add_point(clean[i], -tn, tn)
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
				if _plan_flight(f):
					pass
				else:
					f.timer = 3.0
			continue
		_fly(f, dt)
	_tick_transit(dt)
	_tick_train(dt)

var transit: Array = []
var _transit_cd := 2.0

## through traffic: enters at one edge of the city on a lane at its own altitude and leaves at the opposite edge
func _tick_transit(dt: float) -> void:
	_transit_cd -= dt
	if _transit_cd <= 0.0 and transit.size() < 8:
		_transit_cd = rng.randf_range(3.0, 6.0)
		var f := Flyer.new()
		f.id = 100 + stats["takeoffs"] + transit.size() + int(rng.randf() * 1000)
		f.kind = "car" if rng.randf() < 0.5 else "drone"
		f.vmax = 20.0 if f.kind == "car" else 26.0
		f.accel = 5.0
		f.layer = rng.randi() % 7
		f.node = Veh.make_flyer(f.kind, Color.from_hsv(rng.randf(), 0.5, 0.8))
		add_child(f.node)
		var alt := 45.0 + f.layer * 8.0 + (4.0 if rng.randf() < 0.5 else 0.0)
		var lane: float = City.R[rng.randi() % 4] + (-3.0 if rng.randf() < 0.5 else 3.0)
		var a := Vector3(-140, alt, lane)
		var b := Vector3(140, alt, lane)
		if rng.randf() < 0.5:
			a = Vector3(lane, alt, -140)
			b = Vector3(lane, alt, 140)
		if rng.randf() < 0.5:
			var tmp := a
			a = b
			b = tmp
		f.curve = Curve3D.new()
		f.curve.bake_interval = 1.0
		f.curve.add_point(a)
		f.curve.add_point(a.lerp(b, 0.5) + Vector3(0, 0, 0))
		f.curve.add_point(b)
		f.pos = a
		f.yaw = atan2(b.x - a.x, b.z - a.z)
		f.v = f.vmax
		f.state = "transit"
		transit.append(f)
	for f in transit.duplicate():
		var total = f.curve.get_baked_length()
		f.s += f.v * dt
		var np = f.curve.sample_baked(minf(f.s, total), true)
		f.pos = np
		f.node.position = np
		f.node.basis = Basis(Vector3.UP, f.yaw)
		if f.s >= total:
			transit.erase(f)
			f.node.queue_free()

func _fly(f: Flyer, dt: float) -> void:
	var total := f.curve.get_baked_length()
	var rem := total - f.s
	var v_des := Motion.flight_speed(f.s, total, f.vmax, f.accel)
	var fwd := (f.curve.sample_baked(minf(f.s + 6.0, total), true) - f.pos)
	if fwd.length() > 0.01:
		fwd = fwd.normalized()
		for o in flyers:
			if o == f or o.state != "flying":
				continue
			var rel: Vector3 = o.pos - f.pos
			var d := rel.length()
			if d < 35.0 and absf(rel.y) < 9.0 and rel.normalized().dot(fwd) > 0.4:
				v_des = minf(v_des, maxf(o.v * 0.8, (d - 12.0) * 0.7))
	if f.v < v_des:
		f.v = minf(f.v + f.accel * dt, v_des)
	else:
		f.v = maxf(f.v - f.accel * 1.4 * dt, v_des)
	if dbg and absf(f.v - f.pv) / dt > 15.0:
		print("DV flyer ", f.id, " v ", f.pv, " -> ", f.v, " s ", f.s, "/", f.curve.get_baked_length())
	f.pv = f.v
	f.s = minf(f.s + f.v * dt, total)
	var np := f.curve.sample_baked(f.s, true)
	var ahead := f.curve.sample_baked(minf(f.s + 4.0, total), true) - np
	var vel := (np - f.pos) / maxf(dt, 0.0001)
	f.pos = np
	var hv := Vector3(ahead.x, 0, ahead.z)
	if hv.length() > 0.3:
		var ty := atan2(hv.x, hv.z)
		var dy := wrapf(ty - f.yaw, -PI, PI)
		var max_rate := 1.6
		var step := clampf(dy, -max_rate * dt, max_rate * dt)
		f.yaw += step
		f.yaw_rate = lerpf(f.yaw_rate, step / dt, 0.1)
	var lat_acc := f.yaw_rate * Vector2(vel.x, vel.z).length()
	var tb := clampf(atan(lat_acc / 9.8) * 1.2, -MAX_BANK, MAX_BANK)
	f.bank = lerpf(f.bank, -tb, minf(dt * 3.0, 1.0))
	var tp := clampf(-ahead.y / maxf(ahead.length(), 1.0) * 0.5, -0.35, 0.35)
	f.pitch = lerpf(f.pitch, tp, minf(dt * 3.0, 1.0))
	_apply(f)
	if f.s >= total - 0.02:
		f.state = "landed"
		city.pads[f.from_pad]["busy"] = false
		f.from_pad = f.to_pad
		f.to_pad = -1
		f.timer = rng.randf_range(6.0, 18.0)
		f.bank = 0.0
		f.pitch = 0.0
		stats["landings"] += 1

func _apply(f: Flyer) -> void:
	f.node.position = f.pos
	f.node.basis = Basis(Vector3.UP, f.yaw) * Basis(Vector3.RIGHT, f.pitch) * Basis(Vector3.FORWARD, f.bank)

# =============================================================== maglev
func _build_ring() -> void:
	var r := 6.0
	var h := RING_HALF
	# rounded square, counter-clockwise from top-left corner start, sampled every ~1 m
	var corners := [Vector3(h, 0, -h), Vector3(h, 0, h), Vector3(-h, 0, h), Vector3(-h, 0, -h)]
	var pts := PackedVector3Array()
	var segs := 4
	for i in segs:
		var c: Vector3 = corners[i]
		var cn: Vector3 = corners[(i + 1) % 4]
		var cp: Vector3 = corners[(i + 3) % 4]
		var a := c + (cp - c).normalized() * r
		var b := c + (cn - c).normalized() * r
		# straight segment from previous arc end towards this arc start is added implicitly by sampling
		for k in 9:
			var t := k / 8.0
			pts.append(a * (1 - t) * (1 - t) + c * 2 * t * (1 - t) + b * t * t)
	# resample uniformly at 1 m
	var raw := pts
	raw.append(pts[0])
	ring = PackedVector3Array()
	ring_cum = PackedFloat32Array()
	var acc := 0.0
	var cum := PackedFloat32Array([0.0])
	for i in range(1, raw.size()):
		acc += raw[i].distance_to(raw[i - 1])
		cum.append(acc)
	ring_len = acc
	var n := int(ring_len)
	for k in n:
		var d := ring_len * k / n
		var j := 1
		while j < cum.size() - 1 and cum[j] < d:
			j += 1
		var t := inverse_lerp(cum[j - 1], cum[j], d)
		var p := raw[j - 1].lerp(raw[j], t)
		p.y = RING_Y
		ring.append(p)
		ring_cum.append(d)
	# visuals: rail + pylons
	var rail_m := StandardMaterial3D.new()
	rail_m.albedo_color = Color(0.12, 0.13, 0.2)
	rail_m.emission_enabled = true
	rail_m.emission = Color(0.2, 0.9, 1.0)
	rail_m.emission_energy_multiplier = 0.6
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	bm.size = Vector3(1, 1, 1)
	mm.mesh = bm
	mm.instance_count = ring.size()
	for k in ring.size():
		var nx := ring[(k + 1) % ring.size()]
		var d := nx - ring[k]
		var yaw := atan2(d.x, d.z)
		mm.set_instance_transform(k, Transform3D(Basis(Vector3.UP, yaw).scaled_local(Vector3(3.4, 0.5, 1.3)), ring[k] - Vector3(0, 0.3, 0)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = rail_m
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color(0.1, 0.1, 0.15)
	for k in range(0, ring.size(), 24):
		var pil := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(1.2, RING_Y - 0.6, 1.2)
		pil.mesh = cm
		pil.material_override = pm
		pil.position = Vector3(ring[k].x, (RING_Y - 0.6) * 0.5, ring[k].z)
		add_child(pil)
	# stations along the ring (positions match the entrance kiosks in city.gd)
	var spos := [Vector3(0, 0, -24), Vector3(-24, 0, 0), Vector3(24, 0, 0), Vector3(-12, 0, 24), Vector3(12, 0, 24)]
	station_s = []
	for sp in spos:
		station_s.append(ring_s_of(sp))
		var plat := MeshInstance3D.new()
		var pbm := BoxMesh.new()
		pbm.size = Vector3(5.0, 0.3, 40.0) if absf(sp.x) < 30 and absf(sp.z) > 20 and absf(sp.z - 0.0) > 20 else Vector3(40.0, 0.3, 5.0)
		if absf(sp.z) > 20:
			pbm.size = Vector3(40.0, 0.3, 5.0)
		else:
			pbm.size = Vector3(5.0, 0.3, 40.0)
		plat.mesh = pbm
		plat.material_override = rail_m
		plat.position = Vector3(sp.x, RING_Y - 0.15, sp.z)
		add_child(plat)
	# train
	for k in TRAIN_N:
		var c := Veh.make_train_car()
		add_child(c)
		train_cars.append(c)
	train_head = station_s[0] + 24.0 + 30.0
	train_next = 0
	_place_train()

func ring_s_of(p: Vector3) -> float:
	var best := 0.0
	var bd := 1e9
	for k in ring.size():
		var d := Vector2(ring[k].x - p.x, ring[k].z - p.z).length()
		if d < bd:
			bd = d
			best = ring_cum[k]
	return best

func ring_at(s: float) -> Vector3:
	s = fposmod(s, ring_len)
	var n := ring.size()
	var f := s / ring_len * n
	var i := int(f) % n
	return ring[i].lerp(ring[(i + 1) % n], f - floorf(f))

func _tick_train(dt: float) -> void:
	var train_len := TRAIN_N * CAR_LEN + (TRAIN_N - 1) * CAR_GAP
	if train_dwell > 0.0:
		train_dwell -= dt
		train_v = 0.0
		if train_dwell <= 0.0:
			dwelling_station = -1
			train_next = (train_next + 1) % station_s.size()
	else:
		# distance (along ring) from the head to where the head must stop for the next station
		var stop_head: float = station_s[train_next] + train_len * 0.5
		var dist := fposmod(stop_head - train_head, ring_len)
		var v_des := minf(14.0, sqrt(2.0 * 1.6 * maxf(dist - 0.1, 0.0)) + 0.35)
		# only brake for stations when approaching (dist small), never when far
		if train_v < v_des:
			train_v = minf(train_v + 1.6 * dt, v_des)
		else:
			train_v = maxf(train_v - 2.4 * dt, v_des)
		train_head += train_v * dt
		var rem := fposmod(stop_head - train_head, ring_len)
		if (dist < 0.8 and train_v < 0.45) or (rem > ring_len * 0.5 and dist < 3.0):
			train_head = stop_head
			train_v = 0.0
			train_dwell = 9.0
			dwelling_station = train_next
			train_events.append(["arrive", train_next])
	_place_train()

func _place_train() -> void:
	for k in TRAIN_N:
		var sc := train_head - k * (CAR_LEN + CAR_GAP) - CAR_LEN * 0.5
		var p := ring_at(sc)
		var f := ring_at(sc + 4.0) - ring_at(sc - 4.0)
		var c: Node3D = train_cars[k]
		c.position = p
		c.rotation.y = atan2(f.x, f.z)
