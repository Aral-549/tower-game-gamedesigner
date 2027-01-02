# Golden case: a moment never starts where E already means something else (BUGLOG 2027-01-02). From prototype/snowy_anime_godot:
#   godot --headless --fixed-fps 60 --path . -s ../../tests/golden/moment_spots_v1.gd      last line must be: RESULT bad=0
extends SceneTree
func _initialize():
	var bad := 0
	var g = load("res://living/living_city.tscn").instantiate(); root.add_child(g)
	while not (g.ready_done and g.in_room and not g.room_view.busy): await process_frame
	g.room_view.visible = false; g._leave("")
	var near := {"mission": 0, "door": 0, "heater": 0}; var n := 0; var none := 0
	for id in g.missions.people:
		var p: Vector3 = g.missions.people[id]["pos"]
		for i in 150:
			var q: Vector3 = g.roam._place(p, 0.5, 30.0, false)
			if q == Vector3.INF: none += 1; continue
			n += 1
			for o in g.missions.people: if Vector2(q.x, q.z).distance_to(Vector2(g.missions.people[o]["pos"].x, g.missions.people[o]["pos"].z)) < 5.0: near["mission"] += 1
			for d in CityWorld.doors: if Vector2(q.x, q.z).distance_to(d["pos"]) < 4.0: near["door"] += 1
			for h in g.heaters.list: if Vector2(q.x, q.z).distance_to(Vector2(h["pos"].x, h["pos"].z)) < 4.0: near["heater"] += 1
	print("   places ", n, " nowhere ", none, " too near ", near)
	for k in near:
		if near[k] > 0: bad += 1
		print("OK   " if near[k] == 0 else "BAD  ", "clear of every ", k)
	if n < 400: bad += 1
	print("OK   " if n >= 400 else "BAD  ", "places are still found")
	print("RESULT bad=%d" % bad); quit()
