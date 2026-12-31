extends RefCounted
## Engine-neutral pedestrian brain (ground plane Vector2, any units; set `unit` = units per metre).
## The adapter (3D Node3D, 2D Node2D ...) each tick:  sets `pos`, `next_point` (from its navigation agent),
## `clock` and the callables, calls tick(dt), then moves by `velocity()` and plays `anim`.
## Output anim names: idle walk run sit_down sit stand_up talk talk_sit flinch phone
const Motion := preload("motion.gd")
const Sig := preload("signals.gd")

enum S { IDLE, WALKING, WAIT_CROSS, ARRIVE, TURN_SEAT, SIT_ENTER, SITTING, SIT_EXIT, TALK_WAIT, TALKING,
	STOP_WAIT, FLINCH, FLEE }

# clip lengths (s). Adapters with their own art can overwrite these.
var t_sit_down := 1.3
var t_stand_up := 1.03
var t_flinch := 0.45

var unit := 1.0              # engine units per metre (2D iso sprites: ~50)
var state: int = S.IDLE
var pos := Vector2.ZERO
var yaw := 0.0               # radians, atan2(dir.x, dir.y)  (0 = +y)
var speed := 0.0             # m/s
var anim := "idle"
var timer := 0.0
var goal := Vector2.ZERO
var goal_kind := ""
var next_point := Vector2.ZERO   # next navigation point towards `goal`
var nav_done := false            # navigation says we are at the goal
var walk_speed := 1.2
var clock := 0.0                 # traffic clock
var seat_fwd := Vector2.DOWN     # facing while seated
var flee_from := Vector2.ZERO
var flee_t := 0.0
var pending_react := -1.0
var flee_after_stand := false
var variant_t := 0.0
var pair_t := 0.0
var partner_pos := Vector2.ZERO
var partner_ready := false      # adapter: partner is waiting/talking too
var partner_talking := false
var wait_axis := "x"
## adapter hooks
var crossing_gate := Callable()  # (pos: Vector2, dir: Vector2) -> String axis to wait for, or ""
var on_idle_done := Callable()   # called when a stand-still ends: adapter picks the next goal
var on_flee_start := Callable()  # (from: Vector2) -> Vector2 flee goal
var log: Array = []              # states entered (tests)

func _enter(s: int) -> void:
	state = s
	log.append(s)

func velocity() -> Vector2:
	return Vector2(sin(yaw), cos(yaw)) * speed * unit

func go_to(p: Vector2, kind: String) -> void:
	goal = p
	goal_kind = kind
	nav_done = false
	_enter(S.WALKING)

func cmd_sit(approach: Vector2, fwd: Vector2) -> void:
	seat_fwd = fwd.normalized()
	go_to(approach, "seat")

func react(src: Vector2, delay := 0.0) -> void:
	if state in [S.FLINCH, S.FLEE] or pending_react >= 0.0:
		return
	flee_from = src
	pending_react = delay

func is_seated() -> bool:
	return state in [S.SIT_ENTER, S.SITTING, S.SIT_EXIT]

func tick(dt: float) -> void:
	if pending_react >= 0.0:
		pending_react -= dt
		if pending_react < 0.0:
			pending_react = -1.0
			if is_seated():
				flee_after_stand = true
				if state != S.SIT_EXIT:
					timer = t_stand_up
					anim = "stand_up"
					_enter(S.SIT_EXIT)
			else:
				timer = t_flinch
				anim = "flinch"
				_enter(S.FLINCH)
	match state:
		S.IDLE:
			_slow(dt)
			timer -= dt
			if timer <= 0.0 and on_idle_done.is_valid():
				on_idle_done.call()
		S.WALKING, S.FLEE:
			_walk(dt)
		S.ARRIVE:
			_arrive(dt)
		S.WAIT_CROSS:
			_slow(dt)
			if Sig.ped_may_cross(wait_axis, clock):
				_enter(S.WALKING)
		S.TURN_SEAT:
			_slow(dt)
			var ty := atan2(seat_fwd.x, seat_fwd.y)
			yaw = Motion.turn_toward(yaw, ty, 6.0, dt)
			if absf(wrapf(ty - yaw, -PI, PI)) < 0.12:
				anim = "sit_down"
				timer = t_sit_down
				_enter(S.SIT_ENTER)
		S.SIT_ENTER:
			timer -= dt
			if timer <= 0.0:
				anim = "sit"
				timer = randf_range(25.0, 80.0)
				_enter(S.SITTING)
		S.SITTING:
			timer -= dt
			if timer <= 0.0:
				anim = "stand_up"
				timer = t_stand_up
				_enter(S.SIT_EXIT)
		S.SIT_EXIT:
			timer -= dt
			if timer <= 0.0:
				anim = "idle"
				if flee_after_stand:
					flee_after_stand = false
					_start_flee()
				else:
					timer = 0.4
					_enter(S.IDLE)
		S.TALK_WAIT:
			_slow(dt)
			timer -= dt
			yaw = Motion.turn_toward(yaw, atan2(partner_pos.x - pos.x, partner_pos.y - pos.y), 6.0, dt)
			if partner_ready:
				pair_t = randf_range(12.0, 30.0)
				anim = "talk"
				_enter(S.TALKING)
			elif timer <= 0.0:
				timer = 0.0
				_enter(S.IDLE)
		S.TALKING:
			_slow(dt)
			pair_t -= dt
			if pair_t <= 0.0 or not partner_talking:
				anim = "idle"
				timer = 0.5
				_enter(S.IDLE)
		S.STOP_WAIT:
			_slow(dt)
			timer -= dt
			variant_t -= dt
			if variant_t <= 0.0:
				variant_t = randf_range(5.0, 12.0)
				anim = ["idle", "phone"][randi() % 2]
			if timer <= 0.0:
				anim = "idle"
				timer = 0.0
				_enter(S.IDLE)
		S.FLINCH:
			_slow(dt, 8.0)
			timer -= dt
			if timer <= 0.0:
				_start_flee()
	if state in [S.WALKING, S.FLEE]:
		anim = "run" if state == S.FLEE else ("walk" if speed > 0.25 else "idle")
	elif state in [S.IDLE, S.WAIT_CROSS, S.ARRIVE] and not anim in ["phone", "talk"]:
		anim = "walk" if speed > 0.25 else "idle"

func _slow(dt: float, d := 3.5) -> void:
	speed = Motion.approach(speed, 0.0, 2.2, d, dt)

func _start_flee() -> void:
	flee_t = 11.0
	anim = "run"
	if on_flee_start.is_valid():
		goal = on_flee_start.call(flee_from)
	nav_done = false
	goal_kind = "flee"
	_enter(S.FLEE)

func _walk(dt: float) -> void:
	var fleeing := state == S.FLEE
	var target_speed := 4.6 if fleeing else walk_speed
	if fleeing:
		flee_t -= dt
		if flee_t <= 0.0 or (nav_done and flee_t < 8.0):
			timer = randf_range(2.0, 5.0)
			anim = "idle"
			_enter(S.IDLE)
			return
	var to_goal := goal - pos
	var dist_m := to_goal.length() / unit
	if not fleeing and goal_kind != "wander" and dist_m < 0.9:
		_enter(S.ARRIVE)
		return
	if not fleeing and (nav_done or dist_m < 0.6):
		_arrived()
		return
	var d := next_point - pos
	if d.length() < 0.05 * unit:
		d = to_goal
	var dir := d.normalized() if d.length() > 0.0001 else Vector2(sin(yaw), cos(yaw))
	if not fleeing and crossing_gate.is_valid():
		var ax: String = crossing_gate.call(pos, dir)
		if ax != "" and not Sig.ped_may_cross(ax, clock):
			wait_axis = ax
			_enter(S.WAIT_CROSS)
			return
	var ty := atan2(dir.x, dir.y)
	var diff := absf(wrapf(ty - yaw, -PI, PI))
	yaw = Motion.turn_toward(yaw, ty, 6.0, dt)
	var slow := 1.0 if diff < 0.7 else (0.35 if diff < 1.6 else 0.0)
	speed = Motion.approach(speed, target_speed * slow, 2.2, 3.5, dt)

func _arrive(dt: float) -> void:
	var gd := goal - pos
	var dist_m := gd.length() / unit
	var ty := atan2(gd.x, gd.y)
	if dist_m > 0.05:
		yaw = Motion.turn_toward(yaw, ty, 6.0, dt)
	var diff := absf(wrapf(ty - yaw, -PI, PI))
	var ts := minf(1.0, maxf(dist_m * 2.0, 0.25)) * (1.0 if diff < 0.5 else 0.0)
	speed = Motion.approach(speed, ts, 2.2, 3.5, dt)
	if dist_m < 0.06 or (dist_m < 0.2 and speed < 0.05 and diff < 0.5):
		_arrived()

## adapters call this to clamp the last step so we never overshoot the goal
func max_step_to_goal() -> float:
	return pos.distance_to(goal)

func _arrived() -> void:
	speed = 0.0
	match goal_kind:
		"seat":
			_enter(S.TURN_SEAT)
		"talk":
			timer = 25.0
			_enter(S.TALK_WAIT)
		"stop":
			timer = randf_range(25.0, 70.0)
			variant_t = randf_range(2.0, 6.0)
			_enter(S.STOP_WAIT)
		_:
			timer = randf_range(2.0, 9.0)
			_enter(S.IDLE)
