extends SceneTree
## Foot-slide measurement for every walking person in the real city.
##   godot --headless --fixed-fps 60 --path . -s real_city/tests/test_foot_slide.gd -- [--secs=120] [--lod=0|1] [--traffic]
## Every 0.5 s window and every person: the stance foot (the lower foot of the real skeleton) is followed in WORLD
## space. If the foot is planted its world velocity is zero. Slip = |sum of stance-foot world steps| / window.
## mismatch = slip / max(ground speed, 0.6 m/s). A window above 15 % is a mismatch. Also counted:
##   glide  = body moves (> 0.4 m/s) while the legs show no stride (rel. foot speed < 0.1 m/s)
##   moonwalk = body stands (< 0.1 m/s) while the legs stride (rel. foot speed > 0.3 m/s)
## Results are split per state / situation. LOD 2-3 draw a capsule (no legs): they are only checked for
## ground-speed jitter (see report).
const Npc := preload("res://real_city/rc_npc.gd")
const WIN := 0.5
var main
var city
var mgr
var args := {}
var secs := 120.0
var lod := 0
var t := 0.0
var done := false
var drv: Node
var acc := {}       # id -> window accumulator
var stats := {}     # category -> [windows, mismatched, glide, moonwalk, sum_mismatch]
var tot_w := 0
var tot_bad := 0
var tot_glide := 0
var tot_moon := 0
var glide_ids := {}
var worst := []
var foot_bones := PackedInt32Array()
var warm := 8.0
var sg_sum := 0.0
var sg_n := 0

func _init() -> void:
	for a in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	secs = float(args.get("secs", 120.0))
	lod = int(args.get("lod", 0))
	await process_frame
	main = load("res://real_city/real_city.tscn").instantiate()
	root.add_child(main)
	while not main.ready_done:
		await process_frame
	city = main.city
	mgr = main.mgr
	main.set_physics_process(false)
	mgr.hour = float(args.get("hour", 9.0))
	mgr.lock_focus = true
	mgr.force_lod = lod
	if not args.has("traffic"):
		main.traffic.ped_pts = PackedVector3Array()
	var sk: Skeleton3D = mgr.npcs[0].rig.skeleton
	for i in sk.get_bone_count():
		var bn := sk.get_bone_name(i).to_lower()
		if bn.contains("foot") and not bn.contains("ik"):
			foot_bones.append(i)
	print("foot bones: ", Array(foot_bones).map(func(i): return sk.get_bone_name(i)))
	drv = Node.new()
	drv.set_script(load("res://real_city/tests/_fs_driver.gd"))
	drv.t = self
	root.add_child(drv)
	while not done:
		await process_frame
	_report()
	quit(0)

func _foots(n) -> Array:
	var sk: Skeleton3D = n.rig.skeleton
	var r := []
	for b in foot_bones:
		r.append(sk.global_transform * sk.get_bone_global_pose(b).origin)
	return r

func category(n, a: Dictionary) -> String:
	var S = Npc.S
	var s: int = a["state"]
	var sp: float = a["dist"] / WIN
	match s:
		S.WALKING, S.FLEE:
			if s == S.FLEE or sp > 2.4:
				return "jog/flee"
			if sp < 0.3:
				return "walk near-stop (<0.3 m/s)"
			if a["yaw"] / WIN > 1.2:
				return "walk turning"
			if a["dv"] > 0.35:
				return "walk accel"
			if a["dv"] < -0.35:
				return "walk decel"
			if a["near"]:
				return "walk avoidance (person < 2 m)"
			if a["group"]:
				return "walk group walker"
			return "walk cruise"
		S.PAUSE:
			return "pause (" + n.rig.cur() + ")"
		S.WAIT_CROSS, S.STOP_WAIT, S.TALK_WAIT:
			return "wait (kerb/stop)"
		S.ARRIVE, S.TURN_SEAT, S.SIT_ENTER, S.SIT_EXIT:
			return "arrive / sit approach"
		S.FLINCH:
			return "flinch"
	return "idle/talk/sit"

func frame_check(dt: float) -> void:
	t += dt
	for n in mgr.npcs:
		var id: int = n.id
		var ok: bool = n.state != Npc.S.HIDDEN and n.state != Npc.S.RIDING and n.rig.visible and n.rig.tree != null
		if not ok:
			acc.erase(id)
			continue
		var f := _foots(n)
		var a: Dictionary = acc.get(id, {})
		if a.is_empty() or n.spawned_flag:
			acc[id] = {"t": 0.0, "p0": n.position, "pp": n.position, "f": f, "slip": Vector3.ZERO, "dist": 0.0,
				"yaw": 0.0, "yawp": n.yaw, "v0": n.speed, "state": n.state, "dv": 0.0, "rel": 0.0, "near": false,
				"group": false, "bad": false}
			continue
		var pf: Array = a["f"]
		# stance foot = the lower one at the previous frame
		var k := 0 if pf[0].y <= pf[1].y else 1
		var dfoot: Vector3 = f[k] - pf[k]
		dfoot.y = 0
		var dbody: Vector3 = n.position - a["pp"]
		dbody.y = 0
		a["slip"] += dfoot
		a["sfwd"] = a.get("sfwd", 0.0) + (dfoot.dot(dbody.normalized()) if dbody.length() > 1e-5 else 0.0)
		a["dist"] += dbody.length()
		# stride seen from the body: stance foot step minus the body step
		a["rel"] += (dfoot - dbody).length() if dbody.length() < 1.0 else 0.0
		a["yaw"] += absf(wrapf(n.yaw - a["yawp"], -PI, PI))
		a["yawp"] = n.yaw
		a["pp"] = n.position
		a["f"] = f
		a["t"] += dt
		if n.leader != null or not n.followers.is_empty():
			a["group"] = true
		if (id + int(t * 2.0)) % 6 == 0 and not a["near"]:
			for o in mgr.npcs:
				if o != n and o.state != Npc.S.HIDDEN and o.state != Npc.S.RIDING and o.position.distance_squared_to(n.position) < 4.0:
					a["near"] = true
					break
		if a["t"] >= WIN - 1e-4:
			a["dv"] = n.speed - a["v0"]
			if t > warm:
				_close(n, a)
			acc[id] = {"t": 0.0, "p0": n.position, "pp": n.position, "f": f, "slip": Vector3.ZERO, "dist": 0.0,
				"yaw": 0.0, "yawp": n.yaw, "v0": n.speed, "state": n.state, "dv": 0.0, "rel": 0.0, "near": false,
				"group": false, "bad": false}
		else:
			a["state"] = n.state if a["state"] != Npc.S.FLEE else a["state"]

func _close(n, a: Dictionary) -> void:
	var sp: float = a["dist"] / a["t"]
	var slip: float = (a["slip"] as Vector3).length() / a["t"]
	var mism := slip / maxf(sp, 0.6)
	var relv: float = a["rel"] / a["t"]   # foot speed seen from the body (stride speed)
	var glide := sp > 0.4 and relv < 0.1
	var moon := sp < 0.1 and relv > 0.3
	var c := category(n, a)
	var s: Array = stats.get(c, [0, 0, 0, 0, 0.0])
	s[0] += 1
	s[4] += mism
	if mism > 0.15:
		s[1] += 1
	if glide:
		s[2] += 1
		glide_ids[n.id] = true
	if moon:
		s[3] += 1
		glide_ids[n.id] = true
	stats[c] = s
	tot_w += 1
	if mism > 0.15:
		tot_bad += 1
	if glide:
		tot_glide += 1
	if moon:
		tot_moon += 1
	if mism > 0.5 and worst.size() < 12:
		worst.append("t=%.1f npc %d %s speed %.2f slip %.2f signed %.2f stride %.2f cmd_speed %.2f" % [t, n.id, c, sp, slip, a.get("sfwd", 0.0) / a["t"], relv, n.speed])
	if c == "walk cruise":
		sg_sum += a.get("sfwd", 0.0) / a["dist"]
		sg_n += 1

func _report() -> void:
	print("== FOOT SLIDE  lod=%d  secs=%.0f  windows=%d" % [lod, secs, tot_w])
	var keys := stats.keys()
	keys.sort()
	for k in keys:
		var s: Array = stats[k]
		print("  %-34s windows %6d  >15%%: %5.1f %%  mean %5.1f %%  glide %d  moonwalk %d" % [k, s[0], 100.0 * s[1] / maxf(s[0], 1), 100.0 * s[4] / maxf(s[0], 1), s[2], s[3]])
	print("  TOTAL windows %d  mismatch>15%%: %.2f %%   glide %d  moonwalk-in-place %d  people involved %d" % [tot_w, 100.0 * tot_bad / maxf(tot_w, 1), tot_glide, tot_moon, glide_ids.size()])
	print("  cruise signed foot/body travel ratio (0 ideal, +1 foot rides with body, -1 clip twice too fast): %.2f" % (sg_sum / maxf(sg_n, 1)))
	for w in worst:
		print("   worst: ", w)
