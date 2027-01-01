extends SceneTree
## Regression cases for BUGLOG.md (city). Run from prototype/snowy_anime_godot, needs no window:
##   godot --headless --fixed-fps 60 --path . -s ../../tests/golden/city_bugs_v1.gd      last line must be: RESULT bad=0
var g
var bad := 0

func ok(c: bool, n: String) -> void:
	if not c: bad += 1
	print("OK   " if c else "BAD  ", n)

func wait(s: float) -> void:
	await create_timer(s, true, false, true).timeout

func in_wall(p: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = g.player.RADIUS
	cap.height = 1.6
	q.shape = cap
	q.transform = Transform3D(Basis(), p + Vector3(0, 1.0, 0))
	q.exclude = [g.player.get_rid()]
	for h in g.get_world_3d().direct_space_state.intersect_shape(q, 4):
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
	var n := 0
	while (not g.ready_done or not g.in_room or g.room_view.busy) and n < 20000:
		await process_frame
		n += 1
	ok(g.ready_done, "1 the city finishes loading without a screen")
	if not g.ready_done:
		print("RESULT bad=", bad)
		quit()
		return
	await wait(0.8)
	g.room_view.visible = false
	g._leave("")
	await wait(1.0)
	ok(g.mgr.npcs.size() > 20, "2 people in the streets (%d)" % g.mgr.npcs.size())

	# 3 leaving every door
	var stuck := []
	for i in CityWorld.doors.size():
		g._enter(CityWorld.doors[i])
		await process_frame
		g.room_view.visible = false
		g._leave("")
		await physics_frame
		await physics_frame
		if in_wall(g.player.position): stuck.append(i)
	ok(stuck.is_empty(), "3 nobody steps out into a wall, %d doors %s" % [CityWorld.doors.size(), stuck])

	# 4 every parked city car lifts off
	var tried := 0
	var wedged := []
	for round_n in 4:                    # cars come down to park as time goes by
		for k in 900: await physics_frame
		for c in g.traffic.cars.duplicate():
			if not c in g.traffic.cars or c.state != "parked" or g.traffic.alt(c) > 0.45: continue
			var at: Vector3 = c.pos
			await g.fly.enter(c)
			if not g.fly.flying: 
				wedged.append(at)
				continue
			tried += 1
			var y0: float = g.fly.body.position.y
			g.fly.auto = {"fwd": 0.0, "turn": 0.0, "up": 1.0, "boost": false}
			for k in 180: await physics_frame
			if g.fly.body.position.y - y0 < 4.0: wedged.append(at)
			g.fly.auto = null
			g.fly._view_street(g.player.spawn)
			await process_frame
	ok(tried > 5 and wedged.is_empty(), "4 parked cars lift off, %d tried %s" % [tried, wedged])

	# 5 and 6 the Coat-cutter
	var D = g.duel
	g.player.position = g.player.clear_spot(D.at + Vector3(4.5, 0.15, 0))
	g.fly._put(D.PLACE.at + Vector3(3.5, 0.4, 0), 0.0)
	g.fly.landed = true
	await wait(0.6)
	ok(D.out and D.line.text.contains("skiff"), "5 he waits while a car stands there")
	var hit := 0
	var seen := 0
	for k in 16:
		var a := TAU * k / 16.0
		g.player.position = D.at + Vector3(cos(a), 0, sin(a)) * 3.4 + Vector3(0, 0.15, 0)
		await wait(0.1)
		if D.line.text != "" and g.prompt.text != "":
			seen += 1
			if Rect2(D.line.position, D.line.size).intersects(Rect2(g.prompt.position, g.prompt.size)): hit += 1
	ok(seen > 0 and hit == 0, "5 his line is never under the key prompt (%d places with both, %d hidden)" % [seen, hit])
	g.fly._put(D.PLACE.at + Vector3(60, 30, 0), 0.0)
	g.fly.landed = false
	for c in g.traffic.cars.duplicate():
		if Vector2(c.pos.x - D.PLACE.at.x, c.pos.z - D.PLACE.at.z).length() < 12.0: g.traffic._remove(c)
	await D.start()
	var words := 0
	for k in 90:
		await process_frame
		if g.prompt.text != "" or g.fly.finder.visible or D.line.text != "": words += 1
	ok(D.active and words == 0, "6 no street prompts over the fight (%d of 90 frames)" % words)
	print("RESULT bad=", bad)
	quit()
