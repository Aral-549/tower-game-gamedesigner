extends Node
## drives people (and optionally cars) one fixed step per physics frame for the motion test
var t
var n_steps := 0
func _physics_process(_d: float) -> void:
	if t.done:
		return
	var dt := 1.0 / 60.0
	t.city.clock += dt
	t.mgr.tick(dt)
	if t.args.has("traffic"):
		t.main.traffic.tick(dt)
	t.frame_check(dt)
	if t.t >= t.secs:
		if not t.phase2 and not t.args.has("noforce"):
			t.start_forced()
			t.secs += 20.0
		else:
			t.done = true
