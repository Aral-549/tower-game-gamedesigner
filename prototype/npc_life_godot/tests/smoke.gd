extends SceneTree
## Quick smoke run: godot --headless -s tests/smoke.gd -- --secs=30
func _init() -> void:
	_run()

func _run() -> void:
	Engine.time_scale = 4.0
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	while not main.ready_done:
		await physics_frame
	main.mgr.debug = true
	main.air.dbg = true
	main.traffic.dbg = true
	var secs := 30.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--secs="):
			secs = float(a.split("=")[1])
	var t := 0.0
	var report := 0.0
	while t < secs:
		await physics_frame
		t += 1.0 / 60.0
		report += 1.0 / 60.0
		if report >= 5.0:
			report = 0.0
			var m = main.mgr
			var tele := 0
			var ms := 0.0
			for n in m.npcs:
				tele += n.teleports
				ms = maxf(ms, n.max_step)
			print("t=%.0f hour=%s visible=%d sit=%d talk=%d wait=%d stop=%d flee=%d walking=%d cars=%d (park %d) flyers=%d teleports=%d maxstep=%.3f train=%d" % [
				t, m.hour_str(), m.visible_count(), m.count_state(7), m.count_state(10), m.count_state(4), m.count_state(11), m.count_state(14), m.count_state(2),
				main.traffic.cars.size(), main.traffic.stats["parked"], main.air.flyers.size(), tele, ms, main.air.dwelling_station])
	quit()
