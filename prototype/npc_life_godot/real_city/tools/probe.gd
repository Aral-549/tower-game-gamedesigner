extends SceneTree
const RC := preload("res://real_city/rc_city.gd")
func _init() -> void:
	var t0 := Time.get_ticks_msec()
	await process_frame
	var c := RC.new()
	root.add_child(c)
	c.build()
	print("build ms ", Time.get_ticks_msec() - t0, " stats ", c.stats)
	print("graph nodes ", c.graph.nodes.size(), " edges ", c.graph.edges.size(), " comps ", c.graph.components(), " warn ", c.graph.warnings)
	print("cols ", c.cols.size(), " groups ", c.groups.size(), " crossings ", c.crosswalks.size())
	await c.wait_sync()
	t0 = Time.get_ticks_msec()
	c.setup_data()
	print("setup ms ", Time.get_ticks_msec() - t0, " stats ", c.stats)
	print("doors ", c.doors.size(), " seats ", c.seats.size(), " talk ", c.talk_spots.size(), " stops ", c.stops.size(), " pads ", c.pads.size(), " work ", c.work_spots.size())
	for d in c.DISTRICTS: print(d, " polys ", c.dist_polys[d].size(), " people ", c.people_for(d))
	quit()
