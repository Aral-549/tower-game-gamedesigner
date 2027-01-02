extends SceneTree
## Headless test of pedestrian motion in the real city (rc_npc.gd).
##   godot --headless --fixed-fps 60 --path . -s real_city/tests/test_npc_motion.gd -- [--secs=300] [--ablate] [--traffic]
## Runs the people (and, with --traffic, the cars) for N simulated seconds and counts:
##   positions inside a collision shape, positions off the navmesh, steps that cross a building wall,
##   direction coherence of walkers on each street (both ways must flow), variety of destinations / pauses,
##   groups, stuck time. --ablate turns the anti-herd goal choice off to show what it does.
const CW := preload("res://real_city/city_src/city_world.gd")
const Npc := preload("res://real_city/rc_npc.gd")
var fails := 0
var checks := 0
var main
var city
var mgr
var args := {}
var secs := 300.0
var t := 0.0
var frame := 0
var drv: Node
var done := false
# counters
var in_solid := 0
var off_nav := 0
var worst_nav := 0.0
var crossed := 0
var jumps := 0
var edge_pos := {}
var edge_neg := {}
var coh: Array = []
var coh_n: Array = []
var kinds := {}          # npc id -> {goal kind: true}
var seen_states := {}
var still_s := {}        # npc id -> consecutive seconds walking without moving
var max_still := 0
var last_pos := {}
var sec_t := 0.0
var max_group := 0
var paces := []
var street_samples := 0
var pause_count := 0
var prev_state := {}
var nav_checked := 0
var phase2 := false
var forced: Array = []
var forced_steps := 0
var forced_blocked := 0
var crossed_before := 0
var solid_before := 0
var _t_start := 0
var test_us := 0

func ok(cond: bool, msg: String) -> void:
	checks += 1
	if cond:
		print("  ok   ", msg)
	else:
		fails += 1
		print("  FAIL ", msg)

func _init() -> void:
	for a in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	secs = float(args.get("secs", 300.0))
	await process_frame
	main = load("res://real_city/real_city.tscn").instantiate()
	root.add_child(main)
	while not main.ready_done:
		await process_frame
	city = main.city
	mgr = main.mgr
	main.set_physics_process(false)
	Npc.anti_herd = not args.has("ablate")
	mgr.hour = 9.0
	mgr.debug = args.has("debug")
	Npc.prof_on = args.has("prof")
	for n in mgr.npcs:
		paces.append(n.pace)
	if not args.has("traffic"):
		main.traffic.ped_pts = PackedVector3Array()
	_guard_unit_test()
	_t_start = Time.get_ticks_usec()
	drv = Node.new()
	drv.set_script(load("res://real_city/tests/_npc_driver.gd"))
	drv.t = self
	root.add_child(drv)
	while not done:
		await process_frame
	_report()
	print("RESULT: %s  (%d checks, %d failures)" % ["OK" if fails == 0 else "FAILED", checks, fails])
	quit(1 if fails > 0 else 0)

# ---------------------------------------------------------------- unit: the guard refuses to cross a wall
func _guard_unit_test() -> void:
	print("== guard: a step into / through a building is refused")
	var n = null
	for c in mgr.npcs:
		if c.state != Npc.S.HIDDEN:
			n = c
			break
	var tried := 0
	var bad := 0
	var home: Vector3 = n.position
	for col in city.cols:
		if tried >= 60:
			break
		var poly: PackedVector2Array = col["poly"]
		var ctr := Vector2.ZERO
		for p in poly:
			ctr += p
		ctr /= poly.size()
		# a point just outside the first edge, then a step to the centre of the solid
		var a: Vector2 = poly[0]
		var b: Vector2 = poly[1]
		var mid := (a + b) * 0.5
		var out := (mid - ctr).normalized()
		var start := Vector3(mid.x + out.x * 0.5, 0.08, mid.y + out.y * 0.5)
		var ns: Vector3 = city.nav_point(start)
		if Vector2(ns.x - start.x, ns.z - start.z).length() > 0.05 or city.dist_to_solid(Vector2(start.x, start.z)) < 0.3:
			continue
		tried += 1
		n.position = Vector3(ns.x, 0.08, ns.z)
		n._clear_d = 0.0
		# a step 15 times longer than any real step (1.5 m), straight into the solid
		var target := Vector3(ns.x - out.x * 1.5, 0.08, ns.z - out.y * 1.5)
		var r: Vector3 = n._guard(n.position, target)
		if city.dist_to_solid(Vector2(r.x, r.z)) <= 0.0 or Vector2(r.x - ns.x, r.z - ns.z).length() > 1.0:
			bad += 1
	n.position = home
	n._clear_d = 0.0
	ok(tried >= 20, "guard probe: %d buildings / walls tried" % tried)
	ok(bad == 0, "guard probe: no step ended inside a solid or on the far side (%d bad of %d)" % [bad, tried])

# ---------------------------------------------------------------- per frame (called by the driver)
func frame_check(dt: float) -> void:
	var tq := Time.get_ticks_usec()
	_frame_check(dt)
	test_us += Time.get_ticks_usec() - tq

func _frame_check(dt: float) -> void:
	frame += 1
	t += dt
	var check_nav := frame % 3 == 0
	var cur := {}
	for n in mgr.npcs:
		if n.state == Npc.S.HIDDEN or n.state == Npc.S.RIDING:
			continue
		var p: Vector3 = n.position
		cur[n.id] = p
		var q := Vector2(p.x, p.z)
		if last_pos.has(n.id):
			var lp: Vector3 = last_pos[n.id]
			var step := lp.distance_to(p)
			if step > 1.0:
				jumps += 1      # (re)appearance at a door or a rescue: not a walk
			elif step > 0.0005 and _segment_crosses_solid(Vector2(lp.x, lp.z), q):
				crossed += 1
		if check_nav and (frame / 3) % 4 == n.id % 4:
			nav_checked += 1
			if city.dist_to_solid(q) <= 0.0:
				in_solid += 1
				if in_solid <= 6:
					print("  INSOLID npc %d state %d kind %s pos %s lod %d seat %d frame_i %d guard_hits %d" % [n.id, n.state, n.goal_kind, p, n.lod, n.seat_idx, n.frame_i, n.guard_hits])
			var np: Vector3 = city.nav_point(p)
			var d := Vector2(np.x - p.x, np.z - p.z).length()
			worst_nav = maxf(worst_nav, d)
			if d > 0.2:
				off_nav += 1
		if prev_state.get(n.id, -1) != n.state:
			if n.state == Npc.S.PAUSE:
				pause_count += 1
			prev_state[n.id] = n.state
		seen_states[n.state] = seen_states.get(n.state, 0) + 1
	last_pos = cur
	if phase2:
		for n in forced:
			n.nudge_t = 5.0
			n.stuck_s = -50
			forced_steps += 1
			if n.blocked_n > 0:
				forced_blocked += 1
	sec_t += dt
	if sec_t >= 1.0:
		sec_t = 0.0
		_second()

func _segment_crosses_solid(a: Vector2, b: Vector2) -> bool:
	var mid := (a + b) * 0.5
	for idx in city._solid_near(mid):
		var c: Dictionary = city.cols[idx]
		var bb: Rect2 = c["bb"]
		if not bb.grow(0.05).has_point(a) and not bb.grow(0.05).has_point(b):
			continue
		var poly: PackedVector2Array = c["poly"]
		var ia := Geometry2D.is_point_in_polygon(a, poly)
		var ib := Geometry2D.is_point_in_polygon(b, poly)
		if ib and not ia:
			return true
		if ia and ib:
			return true
		for i in poly.size():
			if Geometry2D.segment_intersects_segment(a, b, poly[i], poly[(i + 1) % poly.size()]) != null:
				return true
	return false

func _second() -> void:
	var by_edge := {}
	for n in mgr.npcs:
		if not kinds.has(n.id):
			kinds[n.id] = {}
		if n.state != Npc.S.HIDDEN and n.goal_kind != "":
			kinds[n.id][n.goal_kind] = true
		if n.state != Npc.S.WALKING and n.state != Npc.S.ARRIVE:
			still_s[n.id] = 0
			continue
		var moved: float = n.vel.length()
		if moved < 0.15:
			still_s[n.id] = still_s.get(n.id, 0) + 1
			max_still = maxi(max_still, still_s[n.id])
			if still_s[n.id] == 20:
				print("  STILL npc %d state %d kind %s pos %s dsolid %.2f goal %s dgoal %.1f stuck_s %d blocked %d lod %d leader %s followers %d" % [n.id, n.state, n.goal_kind, n.position, city.dist_to_solid(Vector2(n.position.x, n.position.z)), n.goal, n.position.distance_to(n.goal), n.stuck_s, n.blocked_n, n.lod, n.leader != null, n.followers.size()])
		else:
			still_s[n.id] = 0
		if n.state != Npc.S.WALKING or n.speed < 0.4 or moved < 0.3:
			continue
		var p := Vector2(n.position.x, n.position.z)
		var best := -1
		var bd := 1e9
		for i in city.graph.edges.size():
			var e: Dictionary = city.graph.edges[i]
			var dd := p.distance_to(Geometry2D.get_closest_point_to_segment(p, city.edge_a(i), city.edge_b(i)))
			if dd < bd:
				bd = dd
				best = i
		if best < 0 or bd > city.graph.edges[best]["hw"] + 5.0:
			continue
		var h := Vector2(n.vel.x, n.vel.z).normalized()
		var dirv: Vector2 = city.graph.edges[best]["dir"]
		if h.dot(dirv) >= 0.0:
			edge_pos[best] = edge_pos.get(best, 0) + 1
		else:
			edge_neg[best] = edge_neg.get(best, 0) + 1
		if not by_edge.has(best):
			by_edge[best] = []
		by_edge[best].append(h)
	for e in by_edge:
		var lst: Array = by_edge[e]
		if lst.size() >= 4:
			var s := Vector2.ZERO
			for h in lst:
				s += h
			coh.append((s / lst.size()).length())
			coh_n.append(lst.size())
	var grp := 0
	for n in mgr.npcs:
		if n.leader != null and is_instance_valid(n.leader) and n.state == Npc.S.WALKING:
			grp += 1
	max_group = maxi(max_group, grp)

func _report() -> void:
	var wall := (Time.get_ticks_usec() - _t_start) / 1e6
	print("TIMING wall %.1f s for %.0f sim s; test bookkeeping %.1f s; npc prof (s): %s" % [wall, t, test_us / 1e6, Npc.prof.keys().map(func(k): return "%s=%.1f" % [k, Npc.prof[k] / 1e6])])
	print("== results after %.0f simulated seconds (%s)" % [t, "anti-herd OFF" if args.has("ablate") else "anti-herd ON"])
	var vis := 0
	for n in mgr.npcs:
		if n.state != Npc.S.HIDDEN:
			vis += 1
	print("  people %d (%d out now), frames %d, position checks on navmesh/solid %d, moves checked for tunnelling %d" % [mgr.npcs.size(), vis, frame, nav_checked, frame])
	print("MEASURE inside_solid=%d off_navmesh=%d worst_off_nav=%.3f tunnel_crossings=%d big_jumps(appear)=%d" % [in_solid, off_nav, worst_nav, crossed, jumps])
	ok(in_solid == 0, "positions inside a collision shape: %d" % in_solid)
	ok(off_nav == 0, "positions off the navmesh (> 0.2 m): %d (worst %.3f m)" % [off_nav, worst_nav])
	ok(crossed == 0, "steps that cross a building / wall / pylon: %d" % crossed)
	if forced.size() > 0:
		print("MEASURE forced_into_solids people=%d steps=%d refused_or_slid=%d tunnel_crossings_in_phase=%d inside_solid_in_phase=%d" % [forced.size(), forced_steps, forced_blocked, crossed - crossed_before, in_solid - solid_before])
		ok(forced.size() >= 10, "forced-walk test had %d people pushed straight at buildings for 20 s" % forced.size())
		ok(crossed - crossed_before == 0 and in_solid - solid_before == 0, "forced into walls: no tunnelling, nobody inside")
	var tele := 0
	for n in mgr.npcs:
		tele += n.teleports
	ok(tele == 0, "no impossible jumps while walking: %d" % tele)
	# flow
	var mean_c := 0.0
	for c in coh:
		mean_c += c
	mean_c = mean_c / maxf(coh.size(), 1.0)
	var mean_n := 0.0
	for c in coh_n:
		mean_n += c
	mean_n = mean_n / maxf(coh_n.size(), 1.0)
	# what pure chance gives for n random headings: sqrt(pi / (4 n)) (reference only)
	var chance := sqrt(PI / (4.0 * maxf(mean_n, 1.0)))
	var edges_ok := 0
	var edges_all := 0
	var minor_sum := 0.0
	var lo := 1.0
	for e in city.graph.edges.size():
		var a: int = edge_pos.get(e, 0)
		var b: int = edge_neg.get(e, 0)
		if a + b < 40:
			continue
		edges_all += 1
		var minor := float(mini(a, b)) / float(a + b)
		minor_sum += minor
		lo = minf(lo, minor)
		if minor >= 0.2:
			edges_ok += 1
	print("MEASURE street_coherence_mean=%.3f (samples %d, mean walkers %.1f, chance for random headings %.2f)" % [mean_c, coh.size(), mean_n, chance])
	print("MEASURE streets_with_traffic_data=%d both_ways_ok=%d mean_minor_direction_share=%.2f lowest=%.2f" % [edges_all, edges_ok, minor_sum / maxf(edges_all, 1.0), lo])
	ok(coh.size() >= 20, "street samples with >= 4 walkers: %d" % coh.size())
	ok(mean_c < 0.55, "mean direction coherence of walkers on a street %.3f < 0.55 (1 = everybody the same way)" % mean_c)
	ok(edges_all >= 8 and float(edges_ok) / maxf(edges_all, 1.0) >= 0.8, "both directions flow on %d of %d busy streets (minor share >= 20 %%)" % [edges_ok, edges_all])
	# variety
	var ksum := 0.0
	var kn := 0
	var kall := {}
	for id in kinds:
		kn += 1
		ksum += kinds[id].size()
		for k in kinds[id]:
			kall[k] = kall.get(k, 0) + 1
	print("MEASURE destination_kinds_per_person=%.2f all=%s" % [ksum / maxf(kn, 1.0), kall])
	ok(kall.size() >= 7, "different destination types used: %d" % kall.size())
	ok(ksum / maxf(kn, 1.0) >= 3.0, "destination types per person in the run: %.2f >= 3" % (ksum / maxf(kn, 1.0)))
	var pm := 0.0
	for p in paces:
		pm += p
	pm /= paces.size()
	var pv := 0.0
	for p in paces:
		pv += (p - pm) * (p - pm)
	pv = sqrt(pv / paces.size())
	print("MEASURE preferred_pace mean=%.2f sd=%.2f  pauses=%d  max_group_walkers=%d  groups_formed=%d" % [pm, pv, pause_count, max_group, Npc.stat_groups])
	ok(pv > 0.12, "personal walking speeds differ (sd %.2f m/s)" % pv)
	ok(pause_count > 50, "people pause / look around while walking: %d pauses" % pause_count)
	ok(Npc.stat_groups > 5, "walking groups formed: %d (largest walking together now: %d)" % [Npc.stat_groups, max_group])
	print("MEASURE stuck_events=%d recoveries=%d longest_walk_without_progress=%d s  guard_steps_changed=%d ray_refused=%d" % [Npc.stat_stuck, Npc.stat_recover, max_still, Npc.stat_guard, Npc.stat_ray])
	for l in Npc.dbg:
		print("  DBG ", l)
	ok(max_still < 25, "nobody stays stuck while walking for 25 s or more (longest %d s)" % max_still)

## phase 2: walkers are pushed straight at the nearest building / lamp / wall for 20 s (the path planner is overridden)
func start_forced() -> void:
	phase2 = true
	crossed_before = crossed
	solid_before = in_solid
	for n in mgr.npcs:
		if forced.size() >= 40:
			break
		if n.state != Npc.S.WALKING or n.lod > 2:
			continue
		var p := Vector2(n.position.x, n.position.z)
		var best := -1
		var bd := 25.0
		for idx in city._solid_near(p):
			var c: Dictionary = city.cols[idx]
			var d: float = (c["bb"] as Rect2).get_center().distance_to(p)
			if d < bd and c["top"] > 3.0:
				bd = d
				best = idx
		if best < 0:
			continue
		var ctr: Vector2 = (city.cols[best]["bb"] as Rect2).get_center()
		var dv := ctr - p
		n.nudge_dir = Vector3(dv.x, 0, dv.y).normalized()
		n.nudge_t = 5.0
		n.stuck_s = -50
		forced.append(n)
