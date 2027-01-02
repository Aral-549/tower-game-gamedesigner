extends Node
## Windowed screenshots of the 2D adapter inside a copy of the game: see tools/shots_in_copy.sh
var out_dir := ""

func _ready() -> void:
	_run()

func _snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir + "/" + n + ".png")
	print("SHOT ", n)

func _run() -> void:
	out_dir = OS.get_environment("SHOTS_DIR")
	var scene: Node2D = load("res://scenes/AmberMidtown.tscn").instantiate()
	add_child(scene)
	await get_tree().physics_frame
	var seat := Seat2D.new()
	seat.position = Vector2(1180, 860)
	scene.add_child(seat)
	var seat2 := Seat2D.new()
	seat2.position = Vector2(1240, 860)
	scene.add_child(seat2)
	var talk := TalkSpot2D.new()
	talk.position = Vector2(1500, 880)
	scene.add_child(talk)
	var life := NpcLife2D.new()
	life.people = {"AmberMidtown": 30}
	scene.add_child(life)
	var air := AeroSkiffTraffic.new()
	air.spawn_every = 1.5
	air.max_skiffs = 6
	scene.add_child(air)
	while not life.ready_done:
		await get_tree().physics_frame
	var pl: Node2D = scene.get_node("World/Player")
	pl.position = Vector2(1240, 930)
	var shown := 0
	for n in life.npcs:
		if not n.hidden_inside and shown < 2:
			n.position = Vector2(1000 + shown * 120, 900)
			n._last = n.position
			n.cmd_sit(seat if shown == 0 else seat2)
			shown += 1
	Engine.time_scale = 3.0
	for i in 60 * 4:
		await get_tree().physics_frame
	Engine.time_scale = 1.0
	await _snap("2d_01_street_people_and_skiffs")
	for i in 40:
		await get_tree().physics_frame
	await _snap("2d_02_people_sitting")
	life.danger(Vector2(1240, 900), 420.0)
	for i in 30:
		await get_tree().physics_frame
	await _snap("2d_03_flinch")
	for i in 60:
		await get_tree().physics_frame
	await _snap("2d_04_crowd_running")
	get_tree().quit()
