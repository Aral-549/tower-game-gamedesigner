extends Node
## one fixed step per physics frame for test_foot_slide.gd
var t
func _physics_process(_d: float) -> void:
	if t.done:
		return
	var dt := 1.0 / 60.0
	t.city.clock += dt
	t.mgr.tick(dt)
	t.frame_check(dt)
	if t.t >= t.secs:
		t.done = true
