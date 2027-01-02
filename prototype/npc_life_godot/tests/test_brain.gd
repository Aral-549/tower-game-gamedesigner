extends SceneTree
## Engine-neutral brain tests (no scene, no renderer): godot --headless --path . -s tests/test_brain.gd
const Brain := preload("res://brain/ped_brain.gd")
const Sig := preload("res://brain/signals.gd")
const Sched := preload("res://brain/schedule.gd")
const Motion := preload("res://brain/motion.gd")
var fails := 0

func check(ok: bool, msg: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + msg)
	if not ok:
		fails += 1

func _init() -> void:
	var dt := 1.0 / 60.0
	# --- schedule / density
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var tr := Sched.personal_hours("Tower Row", rng)
	check(Sched.activity(23.0, tr.x, tr.y) == "home", "Tower Row is asleep at 23:00 (empty street)")
	var nm := Sched.personal_hours("Neon Market", rng)
	check(Sched.activity(23.0, nm.x, nm.y) != "home", "Neon Market is awake at 23:00")
	check(Sched.count_for("Neon Market") > 5 * Sched.count_for("Tower Row"), "Neon Market is much denser than Tower Row")
	# --- lights
	var bad := 0
	for k in 640:
		var t := k * 0.05
		if Sig.light("x", t) != "R" and Sig.light("z", t) != "R":
			bad += 1
	check(bad == 0, "lights never green for both axes")
	# --- walk + sit + stand
	var b := Brain.new()
	b.unit = 50.0
	b.pos = Vector2(0, 0)
	var seat := Vector2(500, 300)
	b.cmd_sit(seat, Vector2(0, 1))
	var max_step := 0.0
	var t := 0.0
	var anims := []
	var states_seen := []
	while t < 60.0 and b.state != Brain.S.SITTING:
		b.next_point = b.goal
		b.clock = 100.0
		b.tick(dt)
		var step := b.velocity() * dt
		var step_cap := minf(step.length(), b.max_step_to_goal())
		b.pos += step.normalized() * step_cap if step.length() > 0.0 else Vector2.ZERO
		max_step = maxf(max_step, step.length() / b.unit)
		if anims.is_empty() or anims[-1] != b.anim:
			anims.append(b.anim)
		t += dt
	check(b.state == Brain.S.SITTING, "walks to the seat and sits: anims %s" % str(anims))
	check(anims.has("sit_down") and anims.find("walk") < anims.find("sit_down"), "walk comes before sit_down")
	check(b.pos.distance_to(seat) < 0.1 * b.unit, "ends on the seat approach point (%.2f units off)" % b.pos.distance_to(seat))
	check(max_step < 1.5 * dt + 0.001, "no jump while walking: max step %.4f m/frame" % max_step)
	b.timer = 0.0
	var seq := []
	for i in 400:
		b.tick(dt)
		if seq.is_empty() or seq[-1] != b.anim:
			seq.append(b.anim)
	check(seq.has("stand_up") and b.state == Brain.S.IDLE, "stands up again: %s" % str(seq))
	# --- waits for the light
	var c := Brain.new()
	c.unit = 50.0
	c.pos = Vector2(0, 0)
	c.go_to(Vector2(0, 1000), "wander")
	c.crossing_gate = func(p: Vector2, d: Vector2) -> String: return "x" if p.y < 340.0 and p.y + d.y * 40.0 >= 340.0 else ""
	var waited := false
	var crossed_on_green := false
	t = 0.0
	var clock := 0.0     # x-axis green first: ped must wait
	while t < 80.0 and c.pos.y < 600.0:
		c.clock = clock
		c.next_point = c.goal
		c.tick(dt)
		c.pos += c.velocity() * dt
		if c.state == Brain.S.WAIT_CROSS:
			waited = true
		if c.pos.y > 345.0 and Sig.light("x", clock) == "G" and clock < 12.0:
			crossed_on_green = true
		t += dt
		clock += dt
	check(waited, "pedestrian waits at the curb while cars have green")
	check(not crossed_on_green, "pedestrian does not cross while cars have green")
	check(c.pos.y > 600.0, "pedestrian crosses when the light allows (y=%.0f)" % c.pos.y)
	# --- danger: flinch then run
	var d := Brain.new()
	d.unit = 50.0
	d.pos = Vector2(100, 100)
	d.on_flee_start = func(src: Vector2) -> Vector2: return d.pos + (d.pos - src).normalized() * 800.0
	d.react(Vector2(50, 100), 0.1)
	var top := 0.0
	var order := []
	for i in 60 * 6:
		d.next_point = d.goal
		d.tick(dt)
		d.pos += d.velocity() * dt
		top = maxf(top, d.speed)
		if order.is_empty() or order[-1] != d.state:
			order.append(d.state)
	check(order.has(Brain.S.FLINCH) and order.has(Brain.S.FLEE) and order.find(Brain.S.FLINCH) < order.find(Brain.S.FLEE), "flinches first, then flees")
	check(top > 3.0 and d.pos.x > 200.0, "runs away from the source (speed %.1f m/s, x=%.0f)" % [top, d.pos.x])
	# --- motion helpers
	check(absf(Motion.foot_scale(1.2) * Motion.WALK_V - 1.2) < 0.02, "foot scale keeps walk anim on ground speed")
	check(Motion.flight_speed(0.0, 300.0, 22.0, 5.0) < 2.0 and Motion.flight_speed(300.0, 300.0, 22.0, 5.0) < 1.0, "flight speed ramps from and to rest")
	check(absf(Motion.bank(5.0, 100.0)) <= 0.5, "bank angle clamped")
	print("RESULT: %s (%d failures)" % ["OK" if fails == 0 else "FAILED", fails])
	quit(1 if fails > 0 else 0)
