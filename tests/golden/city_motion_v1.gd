extends SceneTree
## Regression cases for BUGLOG.md: skating feet, people above or in the ground, people and cars inside drawn objects.
## Run from prototype/snowy_anime_godot, needs no window:
##   godot --headless --fixed-fps 60 --path . -s ../../tests/golden/city_motion_v1.gd      last line must be: RESULT bad=0
var g
var bad := 0
func ok(c: bool, n: String) -> void:
	if not c: bad += 1
	print("OK   " if c else "BAD  ", n)
func wait(s: float) -> void: await create_timer(s, true, false, true).timeout
func med(a: Array) -> float:
	a.sort()
	return a[a.size() / 2] if not a.is_empty() else INF
func skel(rig: Node) -> Skeleton3D: return rig.find_child("Skeleton3D", true, false)
## places of both balls of the feet
func feet(rig: Node) -> Array:
	var sk := skel(rig)
	var out := []
	for b in sk.get_bone_count():
		var nm := sk.get_bone_name(b).to_lower()
		if ("toe" in nm or "ball" in nm) and not ("leaf" in nm or "end" in nm): out.append(sk.global_transform * sk.get_bone_global_pose(b).origin)
	return out
func hits(shape: Shape3D, xf: Transform3D, mask: int) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = xf
	q.collision_mask = mask
	for h in g.get_world_3d().direct_space_state.intersect_shape(q, 8):
		if h["collider"] is StaticBody3D: return true
	return false
func _initialize() -> void:
	var sv := SubViewport.new()
	sv.size = Vector2i(800, 450)
	sv.size_2d_override = Vector2i(2560, 1440)
	sv.size_2d_override_stretch = true
	sv.own_world_3d = true
	root.add_child(sv)
	g = load("res://living/living_city.tscn").instantiate()
	sv.add_child(g)
	while not g.ready_done or not g.in_room or g.room_view.busy: await process_frame
	await wait(0.8)
	g.room_view.visible = false
	g._leave("")
	await wait(0.4)
	print("   foot bones: ", feet(g.player.rig).size())
	# 1 the hero's standing foot, walking and running
	for run in [false, true]:
		var drift := []
		var sink := []
		var track := []
		for start in [Vector3(15, 0.15, 125), Vector3(-40, 0.15, 100), Vector3(60, 0.15, 60)]:
			g.player.position = g.player.clear_spot(start)
			for dir in [Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0), Vector2(0, -1)]:
				g.player.auto = {"move": dir, "run": run, "jump": false}
				await wait(0.8)
				var old: Array = feet(g.player.rig)
				var op: Vector3 = g.player.position
				for k in 50:
					await physics_frame
					await process_frame
					var now: Array = feet(g.player.rig)
					var body: float = Vector2(g.player.position.x - op.x, g.player.position.z - op.z).length()
					op = g.player.position
					var i := 0 if now[0].y < now[1].y else 1
					if body > 0.03 and g.player.act == "" and absf(now[0].y - now[1].y) > 0.03 and old[i].y < old[1 - i].y:
						track.append([now[i].y - g.city.ground_y(now[i]), Vector2(now[i].x - old[i].x, now[i].z - old[i].z).length() / body])
					old = now
		g.player.auto = null
		var low: Array = track.map(func(t): return t[0])
		low.sort()
		for t in track:                  # a standing foot is one at its lowest; in a run both are in the air for a while
			if t[0] < low[low.size() / 10] + 0.012:
				drift.append(t[1])
				sink.append(t[0])
		ok(drift.size() > 60 and med(drift) < 0.20, "1 hero %s: standing foot moves %.0f %% of his speed (%d samples)" % ["runs" if run else "walks", med(drift) * 100.0, drift.size()])
		ok(absf(med(sink)) < 0.08, "2 hero's sole is at the drawn ground (ball of the foot %.3f m above)" % med(sink))
	# 3 people and cars over one minute
	var body := CapsuleShape3D.new()
	body.radius = 0.12
	body.height = 1.2
	var car := BoxShape3D.new()
	car.size = Vector3(1.4, 0.8, 3.0)
	var n := 0
	var inside := 0
	var high := 0
	var cn := 0
	var cin := 0
	var where := {}
	g.player.position = g.player.clear_spot(Vector3(15, 0.15, 125))
	for sec in 120:
		for k in 30: await physics_frame
		for p in g.mgr.npcs:
			n += 1
			if p.visible and hits(body, Transform3D(Basis(), p.position + Vector3(0, 1.0, 0)), 1):
				inside += 1
				var what := "state %d %s at (%d, %d)" % [p.state, p.goal_kind, p.position.x, p.position.z]
				where[what] = where.get(what, 0) + 1
			if p.visible and absf(p.global_position.y - g.city.ground_y(p.position)) > 0.16: high += 1
		for c in g.traffic.cars:
			cn += 1
			if hits(car, Transform3D(c.node.basis.orthonormalized(), Vector3(c.pos.x, g.traffic.alt(c) + 0.9, c.pos.z)), 3): cin += 1
	ok(n > 5000 and inside < n * 0.003, "3 people inside drawn objects: %d of %d" % [inside, n])
	print("   inside: ", where)
	ok(high < n * 0.01, "2 people stand at the drawn ground: %d of %d off" % [high, n])
	ok(cn > 1000 and cin < cn * 0.005, "4 traffic inside drawn objects: %d of %d" % [cin, cn])
	print("RESULT bad=", bad)
	quit()
