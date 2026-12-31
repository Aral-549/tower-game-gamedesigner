extends SceneTree
## Tries to break flying (contract sky_lane_flight_v1). Prints counts of faults; it is not a golden test.
## godot --headless --fixed-fps 60 --path . -s res://living/stress_fly.gd -- <landing tries> <random ticks> <seed>
var g
var f
var rng := RandomNumberGenerator.new()
func steps(n: int) -> void:
	for i in n: await physics_frame
func keys(fwd := 0.0, turn := 0.0, up := 0.0) -> void:
	f.auto = {"fwd": fwd, "turn": turn, "up": up, "boost": false}
func _initialize():
	var A := OS.get_cmdline_user_args()
	rng.seed = int(A[2])
	g = load("res://living/living_city.tscn").instantiate()
	root.add_child(g)
	while not g.ready_done: await process_frame
	await steps(300)
	g.room_view.visible = false
	g._leave("")
	f = g.fly
	g.player.auto = {"move": Vector2.ZERO, "run": false, "jump": false}
	keys()
	await landings(int(A[0]))
	await take()
	await random_flight(int(A[1]))
	quit()

## hover over a random place, hold Ctrl for 8 s: either a proper landing, or a clear refusal
func landings(n: int) -> void:
	var c := {"landed": 0, "refused": 0, "neither": 0, "on_person": 0, "bad_place": 0, "in_solid": 0, "no_way_out": 0, "hero_in_wall": 0, "no_lift": 0, "sank": 0}
	var why := {}
	for t in n:
		if not f.flying: f._view_air()
		var p := Vector3.ZERO
		if t % 6 == 0:                # dock pads as well as streets, roofs and water
			var d: Vector2 = CityWorld.m(CityWorld.DOCKS_PX.values()[rng.randi() % 6])
			p = Vector3(d.x + rng.randf_range(-5, 5), 52, d.y + rng.randf_range(-5, 5))
		else:
			for k in 200:
				p = Vector3(rng.randf_range(-190, 220), 0, rng.randf_range(-125, 140))
				p.y = f.surface(Vector3(p.x, 100, p.z))["y"] + 7.0
				if f._box_free(p, 0.0, 0.4) and (CityWorld.walkable(p.x, p.z) or t % 6 == 1): break
		f._put(p, rng.randf() * TAU)
		f.landed = false
		g.player.position = Vector3(p.x, 0.15, p.z)
		keys(0, 0, -1)
		var said := ""
		for i in 480:
			await physics_frame
			if f.msg_t > 0.0: said = f.msg
			if f.landed: break
		keys()
		var q: Vector3 = f.body.position
		if q.y < f.surf["y"] - 0.05: c["sank"] += 1
		if not f.landed:
			c["refused" if said != "" else "neither"] += 1
			why[said] = why.get(said, 0) + 1
			continue
		c["landed"] += 1
		if not f.surf["kind"] in ["street", "pad"]: c["bad_place"] += 1
		if f.surf["kind"] == "street":
			if not f._box_free(q, f.yaw, 0.0): c["in_solid"] += 1
			for m in g.mgr.npcs:
				var rel: Vector3 = m.position - q
				if m.visible and absf(rel.dot(f.body.basis.x)) < 1.2 and absf(rel.dot(f.body.basis.z)) < 2.1: c["on_person"] += 1
		await f.leave()
		if f.flying: c["no_way_out"] += 1
		elif not g.player._free_at(g.player.position): c["hero_in_wall"] += 1
		await steps(3)
		var car = f.near_car()
		if car == null:
			c["no_way_out"] += 1
			continue
		await f.enter(car)
		var y0: float = f.body.position.y
		keys(0, 0, 1)
		await steps(90)
		keys()
		if f.body.position.y < y0 + 5.0: c["no_lift"] += 1
	print("LANDINGS ", c, " refusals ", why)

func take() -> void:
	if f.flying: f._view_street(g.player.spawn)
	f._put(f.foot_spot("rust_brooklyn"), 0.0)
	f.landed = true
	var c := {"took": 0, "refused": 0, "no_lift": 0}
	for pass_n in 3:
		for car in g.traffic.cars.duplicate():
			if not car in g.traffic.cars or car.state != "parked" or g.traffic.alt(car) > 0.45: continue
			await f.enter(car)
			if not f.flying:
				c["refused"] += 1
				continue
			c["took"] += 1
			var y0: float = f.body.position.y
			keys(0, 0, 1)
			await steps(120)
			keys()
			if f.body.position.y < y0 + 5.0:
				c["no_lift"] += 1
				print("  no lift at ", f.body.position)
			f._view_street(g.player.spawn)
			f.landed = true
		await steps(900)
	print("TAKE ", c)

func random_flight(n: int) -> void:
	f._view_air()
	f.reset_to_dock()
	var c := {"nan": 0, "jump": 0, "in_building": 0, "outside": 0, "too_high": 0, "below_floor": 0}
	var last: Vector3 = f.body.position
	for t in n:
		await physics_frame
		if t % 1200 == 1199:
			for k in 60:
				var p := Vector3(rng.randf_range(-190, 220), rng.randf_range(1.5, 30.0), rng.randf_range(-125, 140))
				if f._box_free(p, 0.0, 0.6):
					f._put(p, rng.randf() * TAU)
					f.landed = false
					break
			last = f.body.position
		if t % 37 == 0:
			keys([1.0, 1.0, 1.0, 0.0, -1.0][rng.randi() % 5], [0.0, 0.0, 1.0, -1.0][rng.randi() % 4], [0.0, 0.0, 1.0, -1.0, -1.0][rng.randi() % 5])
		var p2: Vector3 = f.body.position
		if not p2.is_finite(): c["nan"] += 1
		if p2.distance_to(last) > 1.2: c["jump"] += 1
		if g.city.in_building(p2 + Vector3(0, 0.7, 0), -0.25): c["in_building"] += 1
		if p2.x < CityWorld.X0 + f.EDGE - 26.1 or p2.x > CityWorld.X1 - f.EDGE + 26.1 or p2.z < CityWorld.Z0 + f.EDGE - 26.1 or p2.z > CityWorld.Z1 - f.EDGE + 26.1: c["outside"] += 1
		if p2.y > 97.0: c["too_high"] += 1
		if p2.y < 0.15: c["below_floor"] += 1
		last = p2
	print("RANDOM ", c, " hits ", f.hits, " rings ", f.passed)
