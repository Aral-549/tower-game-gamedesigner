extends SceneTree
## Golden cases for contracts/heaters_v1.md case 10. Run from prototype/snowy_anime_godot, needs no window:
##   godot --headless --fixed-fps 60 --path . -s ../../tests/golden/warm_shot_v1.gd      last line must be: RESULT bad=0
var g
var bad := 0
func ok(c: bool, n: String) -> void:
	if not c: bad += 1
	print("OK   " if c else "BAD  ", n)
func wait(s: float) -> void: await create_timer(s, true, false, true).timeout
func cold() -> void:
	g.shots.stop()
	g.heaters.restart()
	g.ui.clear()
	g.player.position = g.player.clear_spot(Vector3(15, 0.15, 125))
func all_lit(area := "rust_brooklyn") -> void:
	for h in g.heaters.list:
		if h["area"] == area: g.heaters._light(h)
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
	cold()
	var n := 0
	for h in g.heaters.list:
		if h["area"] == "rust_brooklyn" and n < 3:
			n += 1
			g.heaters._light(h)
	await wait(4.0)
	ok(not g.shots.on, "three heaters: no painting")
	cold(); all_lit(); await wait(1.5)
	ok(not g.shots.on, "the street is seen first")
	await wait(1.6)
	ok(g.shots.on and g.shots.id == "warm", "then the painting")
	var p: Vector3 = g.player.position
	g.player.auto = {"move": Vector2(1, 0), "run": true, "jump": false}
	await wait(3.0)
	ok(g.player.position.distance_to(p) < 0.05, "nobody walks behind it")
	g.player.auto = null
	await wait(5.8)
	ok(not g.shots.on, "it ends by itself after 9 s")
	await wait(0.5)
	ok(g.ui.now != null and g.ui.now.get("who", "") == "Moth", "Moth speaks afterwards")
	await wait(8.0)
	ok(not g.shots.on and g.heaters.show_t < 0.0, "only once")
	cold(); all_lit(); await wait(4.0)
	var ev := InputEventKey.new()
	ev.keycode = KEY_E
	ev.physical_keycode = KEY_E
	ev.pressed = true
	g.shots._input(ev)
	await wait(0.6)
	ok(not g.shots.on, "a key shortens it")
	cold(); all_lit("steam_seam"); await wait(4.0)
	ok(not g.shots.on, "another district: no Rust Brooklyn picture")
	cold(); all_lit(); g.missions.on = "test"; await wait(4.0)
	var held: bool = not g.shots.on
	g.missions.on = ""
	await wait(0.3)
	ok(held and g.shots.on, "waits for the end of a mission")
	cold(); all_lit(); g._enter(CityWorld.doors[0]); await wait(4.0)
	held = not g.shots.on
	g.room_view.visible = false
	g._leave("")
	await wait(0.5)
	ok(held and g.shots.on, "waits while he is in a room")
	cold(); all_lit(); g.fly._view_air(); await wait(4.0)
	held = not g.shots.on
	g.fly._view_street(g.player.spawn)
	await wait(0.5)
	ok(held and g.shots.on, "waits while he flies")
	cold(); all_lit(); await wait(1.0); g.heaters.restart(); await wait(4.0)
	ok(not g.shots.on, "new game in between: nothing left over")
	cold(); all_lit(); await wait(3.5); g.to_title(); await wait(0.3)
	ok(not g.shots.on, "title screen during it: gone")
	print("RESULT bad=", bad)
	quit()
