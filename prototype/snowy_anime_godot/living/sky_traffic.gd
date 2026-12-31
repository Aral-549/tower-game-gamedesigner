extends "res://living/sim/real_city/rc_traffic.gd"
## Every vehicle flies (user, 2026-12-31). The lanes still follow the streets, in two heights above them;
## a skiff sinks to the kerb to park and lifts off again. Only skiffs near the ground care about people.
const LOW := 5.4
const HIGH := 9.4
const DOWN := 0.34                 # resting height on its skids
const CLIMB := 2.6
const CLEAR := 3.2                 # below this a skiff could touch somebody
var fly := {}                      # car id -> {y, bank, pitch, yaw, v}
var all_peds := PackedVector3Array()
var t := 0.0
var guest = null                   # where the player flies (Vector3), so the others go over or under

func alt(c) -> float:
	return fly[c.id]["y"] if fly.has(c.id) else LOW

func _cruise(c) -> float:
	return (HIGH if c.id % 3 == 0 else LOW) + 0.25 * sin(c.id * 2.4)

func tick(dt: float) -> void:
	t += dt
	# people only matter to skiffs that are landing, parked or taking off
	all_peds = ped_pts
	var near := PackedVector3Array()
	for p in all_peds:
		for c in cars:
			if alt(c) < CLEAR and absf(c.pos.x - p.x) < 9.0 and absf(c.pos.z - p.z) < 9.0:
				near.append(p)
				break
	ped_pts = near
	super.tick(dt)
	ped_pts = all_peds
	var live := {}
	for c in cars:
		live[c.id] = true
		if not fly.has(c.id):
			fly[c.id] = {"y": DOWN if c.state == "parked" else _cruise(c), "bank": 0.0, "pitch": 0.0, "yaw": c.node.rotation.y, "v": c.v}
		var f: Dictionary = fly[c.id]
		var want := _cruise(c)
		if c.state == "parked":
			want = DOWN if c.timer > 3.0 else 1.6
		elif c.state == "parking":
			want = maxf(DOWN, minf(want, (c.park_s - c.s) * 0.55))
		elif c.state == "leaving":
			want = minf(want, 1.6 + maxf(c.s - c.park_s, 0.0) * 0.45)
		if want < f["y"] and f["y"] < CLEAR + 0.6 and _someone_below(c):
			want = f["y"]              # wait above until they have walked on
		if guest != null and c.state != "parked":
			var gd := Vector2(guest.x - c.pos.x, guest.z - c.pos.z).length()
			if gd < 24.0 and absf(guest.y - f["y"]) < 3.6:
				want = guest.y + 4.2 if guest.y < 7.4 or f["y"] > guest.y else maxf(guest.y - 4.2, CLEAR + 0.4)
				f["y"] = move_toward(f["y"], want, 3.0 * dt)
		f["y"] = move_toward(f["y"], want, CLIMB * dt * clampf(absf(want - f["y"]) + 0.15, 0.15, 1.0))
		var yaw: float = c.node.rotation.y
		var rate := wrapf(yaw - f["yaw"], -PI, PI) / dt
		f["yaw"] = yaw
		f["bank"] = lerpf(f["bank"], clampf(-rate * 0.32, -0.38, 0.38), minf(dt * 4.0, 1.0))
		f["pitch"] = lerpf(f["pitch"], clampf((c.v - f["v"]) / dt * 0.022, -0.14, 0.10), minf(dt * 3.0, 1.0))
		f["v"] = c.v
		var air := clampf((f["y"] - DOWN) / 1.5, 0.0, 1.0)
		c.node.position.y = f["y"] + sin(t * 1.7 + c.id) * 0.09 * air
		c.node.rotation.z = f["bank"] * air
		c.node.rotation.x = f["pitch"] * air
	for k in fly.keys():
		if not live.has(k):
			fly.erase(k)

func _someone_below(c) -> bool:
	var r := Vector3(-c.heading.z, 0, c.heading.x)
	for p in all_peds:
		var d: Vector3 = p - c.pos
		if absf(d.dot(c.heading)) < 3.1 and absf(d.dot(r)) < 1.9:
			return true
	return false
