extends SceneTree
## Headless tests for the living city on the real city.
##   godot --headless --fixed-fps 60 --path . -s real_city/tests/test_real_city.gd [-- --quick]
## Part 1 checks the extracted data (fast). Part 2 runs the simulation and watches people, cars and flyers.
const CW := preload("res://real_city/city_src/city_world.gd")
const Npc := preload("res://real_city/rc_npc.gd")
var fails := 0
var checks := 0
var main
var city

func ok(cond: bool, msg: String) -> void:
	checks += 1
	if cond:
		print("  ok   ", msg)
	else:
		fails += 1
		print("  FAIL ", msg)

func _init() -> void:
	await process_frame
	main = load("res://real_city/real_city.tscn").instantiate()
	root.add_child(main)
	while not main.ready_done:
		await process_frame
	city = main.city
	var quick := OS.get_cmdline_user_args().has("--quick")
	_data_tests()
	if not quick:
		await _sim_tests()
	print("RESULT: %s  (%d checks, %d failures)" % ["OK" if fails == 0 else "FAILED", checks, fails])
	quit(1 if fails > 0 else 0)

# ---------------------------------------------------------------- part 1: data
func _data_tests() -> void:
	print("== source of the city")
	var live_path := ProjectSettings.globalize_path("res://").path_join("../snowy_anime_godot/city/city_world.gd").simplify_path()
	var live := FileAccess.get_sha256(live_path) if FileAccess.file_exists(live_path) else ""
	var copy := FileAccess.get_file_as_string("res://real_city/city_src/SOURCE_SHA256.txt").strip_edges()
	ok(live == "" or live == copy, "city_src/city_world.gd matches the live city source (else run real_city/tools/sync_city.sh)")
	print("== street graph")
	var g = city.graph
	ok(g.nodes.size() > 60 and g.edges.size() > 60, "graph has %d nodes, %d edges" % [g.nodes.size(), g.edges.size()])
	var main_comp: int = main.traffic.main_comp
	var boroughs := {}
	for n in g.nodes:
		if n["comp"] == main_comp:
			boroughs[CW.area_at(n["pos"].x, n["pos"].y)] = true
	ok(boroughs.size() == 6, "one connected street network reaches all 6 boroughs (%d)" % boroughs.size())
	var links_ok := 0
	for l in CW.links:
		var a: int = g.node_at(l[1])
		var b: int = g.node_at(l[2])
		var found := false
		for e in g.nodes[a]["adj"]:
			if g.other(e, a) == b and g.edges[e]["bridge"]:
				found = true
		if found and g.nodes[a]["comp"] == main_comp:
			links_ok += 1
	ok(links_ok == CW.links.size(), "all %d bridges are street edges of the main network (%d)" % [CW.links.size(), links_ok])
	ok(city.stats["light_nodes"] >= 10, "signalled junctions: %d" % city.stats["light_nodes"])
	ok(city.crosswalks.size() >= 20, "crossings: %d" % city.crosswalks.size())
	print("== walk navmesh")
	var tot: int = city.stats["nav_polys"]
	var mainp: int = city.stats["polys_main"]
	ok(float(mainp) / tot > 0.97, "main walkable network holds %d of %d polygons" % [mainp, tot])
	for d in city.DISTRICTS:
		ok(city.dist_polys[d].size() > 20, "%s has walkable ground (%d polygons)" % [city.NAMES[d], city.dist_polys[d].size()])
	var crossed := 0
	for l in CW.links:
		var a: Vector3 = city.nav_point(Vector3(l[1].x, 0, l[1].y))
		var b: Vector3 = city.nav_point(Vector3(l[2].x, 0, l[2].y))
		var path := NavigationServer3D.map_get_path(city.nav_map, a, b, true)
		var plen := 0.0
		for i in range(1, path.size()):
			plen += path[i].distance_to(path[i - 1])
		if path.size() > 0 and path[path.size() - 1].distance_to(b) < 0.6 and plen < a.distance_to(b) * 1.6 + 10.0:
			crossed += 1
		else:
			print("   bridge not walkable straight: ", l[0], " path len ", plen, " straight ", a.distance_to(b))
	ok(crossed == CW.links.size(), "people can walk across all %d bridges (%d)" % [CW.links.size(), crossed])
	# roads are closed except at crossings: from one kerb to the other side needs a detour, never a straight line
	var detour := 0
	var tested := 0
	for cw in city.crosswalks:
		if tested >= 12:
			break
		tested += 1
		var c: Vector3 = cw["c"]
		var across: Vector2 = cw["dir"]
		var along := Vector2(-across.y, across.x)
		var off := 12.0 * along
		var p1 := Vector3(c.x + across.x * (cw["hw"] - 0.7) + off.x, 0, c.z + across.y * (cw["hw"] - 0.7) + off.y)
		var p2 := Vector3(c.x - across.x * (cw["hw"] - 0.7) + off.x, 0, c.z - across.y * (cw["hw"] - 0.7) + off.y)
		var a: Vector3 = city.nav_point(p1)
		var b: Vector3 = city.nav_point(p2)
		var path := NavigationServer3D.map_get_path(city.nav_map, a, b, true)
		var len := 0.0
		for i in range(1, path.size()):
			len += path[i].distance_to(path[i - 1])
		if a.distance_to(b) > 5.0 and (len > a.distance_to(b) * 1.5 or path.size() == 0):
			detour += 1
	ok(detour >= tested - 3, "crossing a street 12 m from a crossing needs a detour via the crossing (%d of %d)" % [detour, tested])
	var on_cross := 0
	for cw in city.crosswalks:
		var q: Vector3 = city.nav_point(cw["c"])
		if q.distance_to(cw["c"]) < 0.4:
			on_cross += 1
	ok(on_cross >= city.crosswalks.size() * 0.9, "crossing centres are walkable (%d of %d)" % [on_cross, city.crosswalks.size()])
	print("== places")
	var bad := 0
	for d in city.doors:
		if city.dist_to_solid(Vector2(d["pos"].x, d["pos"].z)) < 0.2:
			bad += 1
	ok(city.doors.size() >= 60 and bad == 0, "%d doors, none inside a wall" % city.doors.size())
	for k in ["seats", "talk_spots", "stops", "work_spots"]:
		ok(city[k].size() >= 8, "%s: %d" % [k, city[k].size()])
	var seat_bad := 0
	for s in city.seats:
		var q: Vector3 = city.nav_point(s["pos"])
		if q.distance_to(s["pos"]) > 0.6 or city.dist_to_solid(Vector2(s["pos"].x, s["pos"].z)) < 0.3:
			seat_bad += 1
	ok(seat_bad == 0, "every seat is on walkable ground, outside walls (%d bad)" % seat_bad)
	for d in city.DISTRICTS:
		var n := 0
		for dr in city.doors:
			if dr["district"] == d:
				n += 1
		ok(n > 0, "%s has doors (%d), people %d" % [city.NAMES[d], n, city.people_for(d)])
	print("== air")
	var kinds: Dictionary = city.stats["pads"]
	ok(kinds.get("dock", 0) == 12, "12 dock-tower landing slots on the city's 6 sky docks")
	ok(kinds.get("ground", 0) >= 5, "open-snow pads: %d" % kinds.get("ground", 0))
	ok(kinds.get("roof", 0) + kinds.get("mega", 0) >= 5, "roof / megastructure pads: %d + %d" % [kinds.get("roof", 0), kinds.get("mega", 0)])
	var pad_clear := true
	for p in city.pads:
		if p["kind"] == "ground" and city.dist_to_solid(Vector2(p["pos"].x, p["pos"].z)) < 5.0:
			pad_clear = false
	ok(pad_clear, "ground pads are clear of buildings")
	var air = main.air
	var all_lane := true
	for ln in air.lanes:
		var pts: Array = air.lane_pts(ln[0], ln[1])
		if pts.size() < 2:
			all_lane = false
			print("   lane ", ln, " has ", pts.size(), " gate points")
	ok(all_lane and air.lanes.size() == CW.LANES.size(), "%d sky lanes of the city have gate points" % air.lanes.size())

# ---------------------------------------------------------------- part 2: simulation
## in cruise: not within 25 m (path) of its take-off or landing pad (dock slots sit 5 m apart, like parking bays)
func _cruising(f) -> bool:
	return f.state == "patrol" or (f.state == "flying" and f.s > 25.0 and f.curve.get_baked_length() - f.s > 25.0)

func _sim_tests() -> void:
	print("== simulation (fast-forward)")
	var mgr = main.mgr
	var traffic = main.traffic
	var air = main.air
	mgr.lock_focus = true
	mgr.focus = Vector3(1000, 0, 1000)     # nobody close: cheap LOD
	main.player.set_physics_process(false)
	traffic.dbg = true          # prints the blocking chain of any car the gridlock breaker removes
	Engine.time_scale = 4.0
	var worst_street := -99.0
	var off_street := 0
	var ped_in_wall := 0
	var ped_on_road_wrong := 0
	var parked_seen := false
	var min_sep := 1e9
	var sep_info := ""
	var max_bank := 0.0
	var max_dv := 0.0
	var prev_v := {}
	var lane_dev_ok := 0
	var lane_dev_n := 0
	var T := 150.0 * 60.0
	var jumps := 0
	for i in int(T):
		await physics_frame
		# cars stay on the street surface
		for c in traffic.cars:
			var gap: float = city.street_gap(Vector2(c.pos.x, c.pos.z), false)
			worst_street = maxf(worst_street, gap)
			if gap > 0.0:
				off_street += 1
		if i % 20 == 0:
			for n in mgr.npcs:
				if n.visible and n.state in [Npc.S.WALKING, Npc.S.WAIT_CROSS]:
					if city.dist_to_solid(Vector2(n.position.x, n.position.z)) < 0.05:
						ped_in_wall += 1
					elif city.street_gap(Vector2(n.position.x, n.position.z), true) < -0.2:
						var in_cross := false
						for cw in city.crosswalks_near(n.position):
							if n._in_zone(cw, n.position) or absf((n.position - cw["c"]).length()) < 6.0:
								in_cross = true
						# bridge decks are open to walkers
						var on_bridge := false
						for e in city.graph.edges:
							if e["bridge"]:
								var q := Vector2(n.position.x, n.position.z)
								var a: Vector2 = city.graph.nodes[e["a"]]["pos"]
								var b: Vector2 = city.graph.nodes[e["b"]]["pos"]
								if q.distance_to(Geometry2D.get_closest_point_to_segment(q, a, b)) < 4.0:
									on_bridge = true
						if not in_cross and not on_bridge:
							ped_on_road_wrong += 1
		# flyers
		if i % 6 == 0:
			var fl: Array = air.flyers.filter(func(f): return f.state != "landed")
			for f in air.flyers:
				if f.state == "landed":
					prev_v.erase(f)      # a landing and the next take-off are not one speed step
			for a in fl:
				max_bank = maxf(max_bank, absf(a.bank))
				if prev_v.has(a):
					# 6 physics frames at time_scale 4 are 24 simulation ticks = 0.4 s (was divided by 0.1 s)
					max_dv = maxf(max_dv, absf(a.v - prev_v[a]) / (6.0 / 60.0 * Engine.time_scale))
				prev_v[a] = a.v
				for b in fl:
					if a.id < b.id and _cruising(a) and _cruising(b):
						var dd: float = a.pos.distance_to(b.pos)
						if dd < min_sep:
							min_sep = dd
							sep_info = "flyers %d %s and %d %s at %s, v %.1f / %.1f, dodge %.1f / %.1f" % [a.id, a.state, b.id, b.state, a.pos, a.v, b.v, a.dodge, b.dodge]
		if i % 60 == 0:
			for n in mgr.npcs:
				jumps += 0
	Engine.time_scale = 1.0
	var tele := 0
	for n in mgr.npcs:
		tele += n.teleports
	ok(off_street == 0, "cars stayed on the streets (worst %.2f m past the edge, %d off-street frames)" % [worst_street, off_street])
	ok(traffic.stats["red_runs"] == 0, "cars never ran a red light (red runs %d)" % traffic.stats["red_runs"])
	ok(traffic.stats["parked"] > 0, "cars parked at the kerb (%d)" % traffic.stats["parked"])
	ok(traffic.stats["stuck_reset"] <= 2, "no gridlock (cars removed by the breaker: %d)" % traffic.stats["stuck_reset"])
	ok(traffic.cars.size() >= 50, "traffic keeps going (%d cars)" % traffic.cars.size())
	var moving := 0
	for c in traffic.cars:
		if c.v > 1.0:
			moving += 1
	ok(moving >= 10, "cars are moving (%d of %d)" % [moving, traffic.cars.size()])
	ok(ped_in_wall == 0, "walkers never inside walls (%d)" % ped_in_wall)
	ok(ped_on_road_wrong == 0, "walkers only on a street surface at crossings or bridges (%d violations)" % ped_on_road_wrong)
	ok(tele == 0, "no walker jumped (teleports %d)" % tele)
	var sit: int = mgr.count_state(Npc.S.SITTING)
	var talk: int = mgr.count_state(Npc.S.TALKING)
	print("   people: sitting ", sit, " talking ", talk, " visible ", mgr.visible_count())
	var out := 0
	for n in mgr.npcs:
		if n.state != Npc.S.HIDDEN and n.state != Npc.S.RIDING:
			out += 1
	ok(out >= 60, "people out in the city: %d of %d" % [out, mgr.npcs.size()])
	ok(air.stats["takeoffs"] > 0 and air.stats["landings"] > 0, "flyers took off %d and landed %d times" % [air.stats["takeoffs"], air.stats["landings"]])
	ok(min_sep > 3.0, "cruising flyers never touch (closest %.1f m; opposite lanes pass 3.4 m apart)" % min_sep)
	print("   closest pair: ", sep_info)
	ok(max_bank <= 0.51, "banking within limit (%.2f rad)" % max_bank)
	ok(max_dv <= 11.0, "smooth speed changes (max %.1f m/s2)" % max_dv)
	# cars stop at red: find a lit approach with a red light and a car close to the stop line
	var stopped_at_red := 0
	for c in traffic.cars:
		var e = traffic.edges[c.e]
		if e.lit and city.light(e.axis) == "R" and c.v < 0.3 and (e.stop_s - (c.s + 2.2)) < 3.0 and (e.stop_s - (c.s + 2.2)) > -0.5:
			stopped_at_red += 1
	print("   cars waiting at a red line right now: ", stopped_at_red)
	# danger: a gunshot makes people flinch and flee
	var vis: Array = mgr.npcs.filter(func(n): return n.state in [Npc.S.IDLE, Npc.S.WALKING])
	if vis.size() > 0:
		var centre: Vector3 = vis[0].position
		var near := 0
		for n in vis:
			if n.position.distance_to(centre) < 20.0:
				near += 1
		mgr.danger(centre, 22.0)
		for i in 240:
			await physics_frame
		var fled: int = mgr.count_state(Npc.S.FLEE) + mgr.count_state(Npc.S.FLINCH)
		ok(fled >= 1, "a gunshot made people flinch or run (%d of %d nearby)" % [fled, near])
