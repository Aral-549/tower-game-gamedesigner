extends SceneTree
## Movement-logic tests. Run:  godot --headless --path . -s tests/test_runner.gd
## Exit code 0 = all pass.
const Npc := preload("res://scripts/npc.gd")
const City := preload("res://scripts/city.gd")
const Ch := preload("res://scripts/character.gd")

var fails := 0
var main

func check(ok: bool, msg: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + msg)
	if not ok:
		fails += 1

func _init() -> void:
	_run()

func _run() -> void:
	Engine.time_scale = 1.0
	_test_lights_pure()
	_test_foot_scale()
	await _test_character_sit_states()
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	while not main.ready_done:
		await physics_frame
	for i in 5:
		await physics_frame
	_test_navmesh()
	await _test_sim_invariants()
	await _test_sit_scripted()
	await _test_car_yields_to_ped()
	await _test_flee()
	print("\nRESULT: %s (%d failures)" % ["OK" if fails == 0 else "FAILED", fails])
	quit(1 if fails > 0 else 0)

# ---------------------------------------------------------------- pure logic
func _test_lights_pure() -> void:
	var c := City.new()
	var bad := 0
	var ped_ok_while_green := 0
	var t := 0.0
	while t < 200.0:
		c.clock = t
		var x := c.light("x")
		var z := c.light("z")
		if x != "R" and z != "R":
			bad += 1
		if (x == "G" or x == "Y") and c.ped_may_cross("x"):
			ped_ok_while_green += 1
		if (z == "G" or z == "Y") and c.ped_may_cross("z"):
			ped_ok_while_green += 1
		t += 0.05
	check(bad == 0, "traffic lights: both axes are never non-red at once")
	check(ped_ok_while_green == 0, "pedestrians may only start crossing while cars on that road have red")
	c.clock = 20.0
	check(c.ped_may_cross("x") or c.ped_may_cross("z"), "pedestrians get a walk window")
	c.free()

func _test_foot_scale() -> void:
	# time scale of walk/jog keeps feet on the ground: scale * clip speed == ground speed
	for v in [1.0, 1.2, 1.7, 1.8]:
		var s := Ch.scale_for(v)
		check(absf(s * Ch.WALK_V - v) < 0.02, "walk anim speed matches ground speed %.1f m/s" % v)
	for v in [3.0, 4.6]:
		var s2 := Ch.scale_for(v)
		var n: float = lerpf(1.8, Ch.JOG_V, clampf((v - 1.8) / 2.8, 0.0, 1.0))
		check(absf(s2 * n - v) < 0.02, "run anim speed matches ground speed %.1f m/s" % v)

func _test_character_sit_states() -> void:
	var c := Ch.new()
	root.add_child(c)
	c.setup(false, Color.RED)
	await process_frame
	c.go("SitIdle")
	var seq := []
	for i in 240:
		c.advance(1.0 / 60.0)
		var n := c.cur()
		if seq.is_empty() or seq[-1] != n:
			seq.append(n)
	check(seq.has("SitEnter") and seq[-1] == "SitIdle", "sit down plays SitEnter then SitIdle: %s" % str(seq))
	var pel := c.skeleton.find_bone("pelvis")
	var y_sit := c.skeleton.get_bone_global_pose(pel).origin.y
	c.go("Move")
	seq = []
	for i in 240:
		c.advance(1.0 / 60.0)
		var n2 := c.cur()
		if seq.is_empty() or seq[-1] != n2:
			seq.append(n2)
	var y_stand := c.skeleton.get_bone_global_pose(pel).origin.y
	check(seq.has("SitExit") and seq[-1] == "Move", "stand up plays SitExit then Move: %s" % str(seq))
	check(y_stand - y_sit > 0.25, "pelvis rises %.2f m when standing up" % (y_stand - y_sit))
	# no popping: pelvis moves smoothly during sit-down (max step per frame)
	c.go("SitIdle")
	var prev := c.skeleton.get_bone_global_pose(pel).origin
	var worst := 0.0
	for i in 150:
		c.advance(1.0 / 60.0)
		var cur := c.skeleton.get_bone_global_pose(pel).origin
		worst = maxf(worst, cur.distance_to(prev))
		prev = cur
	check(worst < 0.03, "no pop while sitting down: max pelvis step %.4f m/frame" % worst)
	c.go("Move")
	for i in 200:
		c.advance(1.0 / 60.0)
	c.go("Hit")
	var seen := false
	for i in 30:
		c.advance(1.0 / 60.0)
		if c.cur() == "Hit":
			seen = true
	check(seen, "flinch (Hit) state plays")
	c.queue_free()

# ---------------------------------------------------------------- navmesh
func _test_navmesh() -> void:
	var city = main.city
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var ok := 0
	var bad_road := 0
	var tried := 0
	for k in 40:
		var a: Vector3 = city.random_ring_point(city.blocks[rng.randi() % 9], rng)
		var b: Vector3 = city.random_ring_point(city.blocks[rng.randi() % 9], rng)
		var path := NavigationServer3D.map_get_path(city.nav_map, a, b, true)
		tried += 1
		if path.size() >= 2:
			ok += 1
		# any path point on the road must be inside a crosswalk
		for p in path:
			if _strict_road(p):
				var inside := false
				for cw in city.crosswalks_near(p):
					if (cw["rect"] as Rect2).grow(0.6).has_point(Vector2(p.x, p.z)):
						inside = true
				if not inside:
					bad_road += 1
	if ok == 0:
		print("INFO nav debug: maps=", NavigationServer3D.get_maps().size(), " regions=", city.nav_region.get_navigation_map() == city.nav_map)
	check(ok == tried, "navmesh: all %d random sidewalk pairs are connected (%d)" % [tried, ok])
	check(bad_road == 0, "navmesh: walkers only cross roads on crosswalks (%d stray points)" % bad_road)

func _strict_road(p: Vector3) -> bool:
	for k in City.R:
		if absf(p.z - k) < 4.9 or absf(p.x - k) < 4.9:
			return true
	return false

# ---------------------------------------------------------------- long run
func _test_sim_invariants() -> void:
	var mgr = main.mgr
	var traffic = main.traffic
	var city = main.city
	var air = main.air
	var red_runs := 0
	var ped_on_road_green := 0
	var min_sep := 1e9
	var max_bank := 0.0
	var max_dv := 0.0
	var prev_v := {}
	var prev_front := {}
	var car_overlap := 0
	var parked_seen := false
	var states_seen := {}
	var train_stops := 0
	var last_dwell := -1
	var steps := 0
	while steps < 60 * 150:
		await physics_frame
		steps += 1
		# cars: front crossing the stop line while the light has been red for > 2 s
		for c in traffic.cars:
			var e2 = traffic.edges[c.e]
			if e2.stop_s > 0.0 and c.state == "drive":
				var front: float = c.s + 2.2
				var key: String = str(c.id)
				if prev_front.has(key) and prev_front[key][0] == c.e and prev_front[key][1] <= e2.stop_s and front > e2.stop_s:
					if city.light(e2.axis) == "R" and city.light(e2.axis, city.clock - 1.0) == "R":
						red_runs += 1
				prev_front[key] = [c.e, front]
			if c.state == "parked":
				parked_seen = true
		for n in mgr.npcs:
			states_seen[n.state] = true
			# walking inside a crossing's road part while cars on that axis have had green for >3 s
			if n.state == Npc.S.WALKING and city.on_road(n.position):
				for cw in city.crosswalks_near(n.position):
					var r: Rect2 = cw["rect"]
					var road: Rect2 = Rect2(r.position.x, cw["c"].z - 4.5, r.size.x, 9.0) if cw["axis"] == "x" else Rect2(cw["c"].x - 4.5, r.position.y, 9.0, r.size.y)
					if road.has_point(Vector2(n.position.x, n.position.z)):
						var g1: String = city.light(cw["axis"])
						var g2: String = city.light(cw["axis"], city.clock - 8.0)
						if g1 == "G" and g2 == "G":
							ped_on_road_green += 1
		var fl := []
		for f in air.flyers:
			max_bank = maxf(max_bank, absf(f.bank))
			if prev_v.has(f.id):
				max_dv = maxf(max_dv, absf(f.v - prev_v[f.id]) * 60.0)
			prev_v[f.id] = f.v
			if f.state == "flying":
				fl.append(f)
		for i in fl.size():
			for j in range(i + 1, fl.size()):
				min_sep = minf(min_sep, fl[i].pos.distance_to(fl[j].pos))
		if air.dwelling_station != last_dwell:
			if air.dwelling_station >= 0:
				train_stops += 1
				check(air.train_v == 0.0, "maglev stands still while dwelling at station %d" % air.dwelling_station)
			last_dwell = air.dwelling_station
	var teleports := 0
	var max_step := 0.0
	for n in mgr.npcs:
		teleports += n.teleports
		max_step = maxf(max_step, n.max_step)
	check(teleports == 0, "NPCs never teleport (max step %.3f m/frame, limit 0.15)" % max_step)
	check(red_runs == 0, "cars never run a red light (%d)" % red_runs)
	check(ped_on_road_green == 0, "pedestrians do not walk in the road while cars have a long green (%d frames)" % ped_on_road_green)
	check(min_sep > 6.0, "flyers keep separation: min %.1f m" % min_sep)
	check(max_bank <= 0.51, "flyer bank angle limited: max %.2f rad" % max_bank)
	check(max_dv < 14.0, "flyer acceleration smooth: max %.1f m/s^2" % max_dv)
	check(air.stats["takeoffs"] > 0 and air.stats["landings"] > 0, "flyers take off (%d) and land (%d)" % [air.stats["takeoffs"], air.stats["landings"]])
	check(train_stops >= 3, "maglev loop reached %d stations" % train_stops)
	check(traffic.stats["spawned"] > 0, "traffic spawns cars (%d spawned, %d despawned)" % [traffic.stats["spawned"], traffic.stats["despawned"]])
	check(states_seen.has(Npc.S.SITTING) and states_seen.has(Npc.S.WAIT_CROSS) and states_seen.has(Npc.S.TALKING) and states_seen.has(Npc.S.STOP_WAIT),
		"people sit, wait to cross, talk and wait at stops (seen %d states)" % states_seen.size())

func _test_sit_scripted() -> void:
	var mgr = main.mgr
	var city = main.city
	var idx := -1
	for k in city.seats.size():
		if city.seats[k]["occ"] == null:
			idx = k
			break
	var npc = null
	var bd := 1e9
	for n in mgr.npcs:
		if n.state in [Npc.S.IDLE, Npc.S.WALKING] and n.position.distance_to(city.seats[idx]["pos"]) < bd:
			bd = n.position.distance_to(city.seats[idx]["pos"])
			npc = n
	main.mgr.force_lod = 0
	main.mgr._update_lod()
	npc.cmd_sit(idx)
	var seq := []
	var steps := 0
	var s: Dictionary = city.seats[idx]
	while steps < 60 * 90 and npc.state != Npc.S.SITTING:
		await physics_frame
		steps += 1
		if seq.is_empty() or seq[-1] != npc.state:
			seq.append(npc.state)
	check(npc.state == Npc.S.SITTING, "scripted person walks to a seat and sits (states %s)" % str(seq))
	var pel: Vector3 = npc.rig.skeleton.get_bone_global_pose(npc.rig.skeleton.find_bone("pelvis")).origin
	var world_pel: Vector3 = npc.rig.skeleton.to_global(pel)
	var err := Vector2(world_pel.x - s["pos"].x, world_pel.z - s["pos"].z).length()
	check(err < 0.35, "seated pelvis sits on the seat (offset %.2f m)" % err)
	check(world_pel.y < 0.75, "seated pelvis is low (%.2f m)" % world_pel.y)
	npc.timer = 0.0
	steps = 0
	while steps < 60 * 10 and npc.state == Npc.S.SITTING:
		await physics_frame
		steps += 1
	while steps < 60 * 10 and npc.state == Npc.S.SIT_EXIT:
		await physics_frame
		steps += 1
	check(npc.state != Npc.S.SITTING and npc.state != Npc.S.SIT_EXIT, "person stands up again and releases the seat")
	main.mgr.force_lod = -1

func _test_car_yields_to_ped() -> void:
	var traffic = main.traffic
	# put a fake pedestrian on the road in front of a moving car
	var car = null
	var wait := 0
	while car == null and wait < 60 * 30:
		wait += 1
		await physics_frame
		for c in traffic.cars:
			if c.state == "drive" and c.v > 3.0 and traffic.edges[c.e].len > 30.0 and c.s > 4.0 and c.s < traffic.edges[c.e].len - 22.0 and c.turn_kind != "left":
				car = c
				break
	if car == null:
		check(false, "found a moving car for the yield test")
		return
	var block: Vector3 = traffic.path_pos(car, car.s + 14.0)
	var min_gap := 1e9
	var steps := 0
	var stopped := false
	while steps < 60 * 6:
		main.mgr.extra_peds = PackedVector3Array([block])
		await physics_frame
		steps += 1
		var d: float = car.pos.distance_to(block)
		min_gap = minf(min_gap, d)
		if car.v < 0.05:
			stopped = true
	main.mgr.extra_peds = PackedVector3Array()
	check(stopped and min_gap > 1.8, "car stops for a pedestrian on the road (stopped=%s, closest %.1f m)" % [stopped, min_gap])

func _test_flee() -> void:
	var mgr = main.mgr
	var pick = null
	for n in mgr.npcs:
		if n.visible and n.state in [Npc.S.IDLE, Npc.S.WALKING]:
			pick = n
			break
	var src: Vector3 = pick.position + Vector3(4, 0, 0)
	mgr.danger(src, 20.0)
	var seq := []
	var steps := 0
	var d0: float = pick.position.distance_to(src)
	var maxspeed := 0.0
	while steps < 60 * 12:
		await physics_frame
		steps += 1
		maxspeed = maxf(maxspeed, pick.speed)
		if seq.is_empty() or seq[-1] != pick.state:
			seq.append(pick.state)
	check(seq.has(Npc.S.FLINCH) and seq.has(Npc.S.FLEE), "danger: person flinches then flees (states %s)" % str(seq))
	check(maxspeed > 3.0, "fleeing speed reaches running (%.1f m/s)" % maxspeed)
	check(pick.position.distance_to(src) > d0 + 5.0, "person ends up farther from the danger (%.1f -> %.1f m)" % [d0, pick.position.distance_to(src)])
	var fled := 0
	for n in mgr.npcs:
		if n.state == Npc.S.FLEE:
			fled += 1
	print("INFO  people still fleeing/spread: %d" % fled)
