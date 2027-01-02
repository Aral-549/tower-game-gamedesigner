extends Node
## Run inside a COPY of snowy_cyberpunk with addons/npc_life installed:
##   godot --headless --fixed-fps 60 --path <copy> res://tests/verify_2d.tscn
## (see tools/verify_in_copy.sh). Loads their real AmberMidtown scene and adds NpcLife2D + AeroSkiffTraffic.
var fails := 0

func check(ok: bool, msg: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + msg)
	if not ok:
		fails += 1

func _ready() -> void:
	_run()

func _run() -> void:
	var scene: Node2D = load("res://scenes/AmberMidtown.tscn").instantiate()
	add_child(scene)
	await get_tree().physics_frame
	# markers a level designer would place
	var seat := Seat2D.new()
	seat.position = Vector2(1100, 800)
	seat.facing = Vector2.DOWN
	scene.add_child(seat)
	var talk := TalkSpot2D.new()
	talk.position = Vector2(1500, 850)
	scene.add_child(talk)
	var stop := Stop2D.new()
	stop.position = Vector2(900, 900)
	scene.add_child(stop)
	var cw := CrosswalkZone2D.new()
	cw.position = Vector2(1300, 760)
	cw.rect = Rect2(-20, -40, 40, 80)
	scene.add_child(cw)
	var life := NpcLife2D.new()
	life.start_hour = 20.0
	scene.add_child(life)
	var air := AeroSkiffTraffic.new()
	scene.add_child(air)
	while not life.ready_done:
		await get_tree().physics_frame
	check(life.npcs.size() > 0, "NpcLife2D spawned %d people into AmberMidtown/World (Y-sorted parent: %s)" % [life.npcs.size(), str(life.get_parent().get_node("World").y_sort_enabled)])
	# send one visible person to the seat
	var who: NPC2D = null
	for n in life.npcs:
		if not n.hidden_inside:
			who = n
			break
	who.position = seat.global_position + Vector2(-300, 60)
	who._last = who.position
	who.cmd_sit(seat)
	var seq := []
	var t := 0.0
	while t < 90.0 and who.brain.state != NPC2D.S.SITTING:
		await get_tree().physics_frame
		t += 1.0 / 60.0
		var a: String = who.brain.anim
		if seq.is_empty() or seq[-1] != a:
			seq.append(a)
	check(who.brain.state == NPC2D.S.SITTING, "person walks the NavigationRegion2D to the seat and sits: %s" % str(seq))
	check(who.position.distance_to(seat.global_position) < 45.0, "seated next to the seat marker (%.0f px)" % who.position.distance_to(seat.global_position))
	check(who._sit > 0.95, "sit pose fully eased in (%.2f)" % who._sit)
	who.brain.timer = 0.0
	for i in 150:
		await get_tree().physics_frame
	check(who.brain.state != NPC2D.S.SITTING and who._sit < 0.5, "stands up again with an eased transition")
	# danger: crowd flees
	var pick: NPC2D = null
	for n in life.npcs:
		if not n.hidden_inside and n != who:
			pick = n
			break
	life.danger(pick.position + Vector2(40, 0), 400.0)
	var fled := false
	var d0 := pick.position
	for i in 60 * 8:
		await get_tree().physics_frame
		if pick.brain.state == NPC2D.S.FLEE:
			fled = true
	check(fled and pick.position.distance_to(d0) > 150.0, "danger: flinch, then run away (%.0f px)" % pick.position.distance_to(d0))
	# long run: no jumps
	for i in 60 * 60:
		await get_tree().physics_frame
	var jumps := 0
	var ms := 0.0
	for n in life.npcs:
		jumps += n.jumps
		ms = maxf(ms, n.max_step)
	check(jumps == 0, "no NPC jumps or teleports in 60 s (largest step %.1f px/frame)" % ms)
	check(air.stats["takeoffs"] + air.stats["exits"] + air.skiffs.size() > 0, "AeroSkiffTraffic flies skiffs (%d active, takeoffs %d, exits %d)" % [air.skiffs.size(), air.stats["takeoffs"], air.stats["exits"]])
	var seen_walk := false
	print("RESULT: %s (%d failures)" % ["OK" if fails == 0 else "FAILED", fails])
	get_tree().quit(1 if fails > 0 else 0)
