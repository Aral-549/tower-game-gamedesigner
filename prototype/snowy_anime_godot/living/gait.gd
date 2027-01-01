extends RefCounted
## One step cycle for walk, jog and sprint, so a foot on the ground stays where it is.
## The clips have different lengths (1.33, 0.93, 0.67 s). Mixed as they are, the legs drift out of step and the body
## skates. Here every clip is stretched to one second and starts with the left foot furthest forward; the playing
## speed is then simply "step cycles per second".
const FORWARD := {"Walk": 0.057, "Jog_Fwd": 0.891, "Sprint": 0.915}      # where in each clip the left foot is furthest forward
## measured on the 1.83 m rig: [blend place, metres covered by one cycle (two steps), how far the soles would sink]
const TABLE := [[0.0, 0.0, 0.015], [0.5, 0.66, 0.040], [0.75, 0.99, 0.032], [1.0, 1.31, 0.015], [1.1, 1.72, 0.017], [1.2, 2.20, 0.031],
	[1.3, 2.80, 0.041], [1.4, 3.35, 0.046], [1.5, 3.80, 0.048], [1.6, 4.21, 0.046], [1.7, 4.56, 0.041], [1.8, 4.82, 0.033],
	[1.9, 5.12, 0.021], [2.0, 5.52, 0.015], [2.5, 5.73, 0.032], [3.0, 5.99, 0.037]]
## cycles per second a person uses at a speed (m/s of a 1.83 m body)
const CADENCE := [[0.9, 0.69], [1.6, 1.22], [3.0, 1.40], [8.5, 1.64]]
const STILL := 0.12                   # slower than this is standing

static func setup(rig) -> void:
	var bt: AnimationNodeBlendTree = (rig.tree.tree_root as AnimationNodeStateMachine).get_node("Move")
	var bs := AnimationNodeBlendSpace1D.new()
	bs.min_space = 0.0
	bs.max_space = 3.0
	bs.sync = true
	var idle := AnimationNodeAnimation.new()
	idle.animation = "Idle"
	bs.add_blend_point(idle, 0.0, -1, &"idle")
	var k := 1.0
	for clip in FORWARD:
		var a := AnimationNodeAnimation.new()
		a.animation = clip
		a.use_custom_timeline = true
		a.timeline_length = 1.0
		a.stretch_time_scale = true
		a.start_offset = FORWARD[clip]
		a.loop_mode = Animation.LOOP_LINEAR
		bs.add_blend_point(a, k, -1, StringName(clip))
		k += 1.0
	bt.disconnect_node("Scale", 0)
	bt.remove_node("Loco")
	bt.add_node("Loco", bs)
	bt.connect_node("Scale", 0, "Loco")

static func _look(t: Array, x: float, from: int, to: int) -> float:
	if x <= t[0][from]:
		return t[0][to]
	for i in range(1, t.size()):
		if x <= t[i][from]:
			return lerpf(t[i - 1][to], t[i][to], inverse_lerp(t[i - 1][from], t[i][from], x))
	return t[-1][to]

## Poses the legs for a true ground speed (m/s). Returns {step: metres per step, lift: raise the figure by this much}
static func drive(rig, speed: float) -> Dictionary:
	var size: float = rig.model.scale.z
	var v := speed / size
	var place := 0.0
	var beat := 1.0                     # standing: the idle clip at its own speed
	if v >= STILL:
		if v < CADENCE[0][0]:           # slow: shorter and fewer steps together
			beat = CADENCE[0][1] * sqrt(v / CADENCE[0][0])
		else:
			beat = _look(CADENCE, v, 0, 1)
		place = _look(TABLE, v / beat, 1, 0)
		beat = v / maxf(_look(TABLE, place, 0, 1), 0.05)
	rig.tree.set("parameters/Move/Loco/blend_position", place)
	rig.tree.set("parameters/Move/Scale/scale", beat)
	return {"step": maxf(v / beat * 0.5 * size, 0.3), "lift": _look(TABLE, place, 0, 2) * rig.model.scale.y}
