extends SceneTree
## Diagnostics for cars and flyers (not a pass/fail test).
##   godot --headless --fixed-fps 60 --path . -s real_city/tests/diag_traffic.gd -- --secs=60
## Runs the same fast-forward as test_real_city.gd (time_scale 4) and prints every gridlock-breaker removal with
## the chain of what blocked the car, the closest flyer pair and the biggest flyer speed step.
var main

func _init() -> void:
	await process_frame
	main = load("res://real_city/real_city.tscn").instantiate()
	root.add_child(main)
	while not main.ready_done:
		await process_frame
	var secs := 60.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--secs="):
			secs = float(a.split("=")[1])
	var traffic = main.traffic
	var air = main.air
	traffic.dbg = true
	main.mgr.lock_focus = true
	main.mgr.focus = Vector3(1000, 0, 1000)
	main.player.set_physics_process(false)
	Engine.time_scale = 4.0
	var min_sep := 1e9
	var sep_info := ""
	var max_dv := 0.0
	var dv_info := ""
	var prev_v := {}
	var t0 := Time.get_ticks_msec()
	for i in int(secs * 60.0):
		await physics_frame
		if i % 6 == 0:
			var fl: Array = air.flyers.filter(func(f): return f.state != "landed")
			if not OS.get_cmdline_user_args().has("--old-dv"):
				for f in air.flyers:
					if f.state == "landed":
						prev_v.erase(f)
			for a in fl:
				if prev_v.has(a):
					var dv: float = absf(a.v - prev_v[a]) / (0.1 * Engine.time_scale)
					if dv > max_dv:
						max_dv = dv
						dv_info = "flyer %d %s s %.1f/%.1f v %.1f -> %.1f" % [a.id, a.state, a.s, a.curve.get_baked_length(), prev_v[a], a.v]
				prev_v[a] = a.v
				for b in fl:
					if a.id < b.id and _cruising(a) and _cruising(b):
						var d: float = a.pos.distance_to(b.pos)
						if d < min_sep:
							min_sep = d
							sep_info = "flyers %d (%s s %.0f) and %d (%s s %.0f) at %s" % [a.id, a.state, a.s, b.id, b.state, b.s, a.pos]
	Engine.time_scale = 1.0
	print("DIAG sim %.0f s in %.1f real s: breaker %d, red runs %d, parked %d, cars %d" % [secs * 4.0,
		(Time.get_ticks_msec() - t0) / 1000.0, traffic.stats["stuck_reset"], traffic.stats["red_runs"],
		traffic.stats["parked"], traffic.cars.size()])
	print("DIAG flyers: closest %.2f m (%s); max speed step %.1f m/s2 (%s)" % [min_sep, sep_info, max_dv, dv_info])
	quit()

func _cruising(f) -> bool:
	return f.state == "patrol" or (f.state == "flying" and f.s > 25.0 and f.curve.get_baked_length() - f.s > 25.0)
