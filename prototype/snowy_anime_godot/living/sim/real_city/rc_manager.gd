extends Node3D
## Population: district density, day clock, LOD, danger events, list of pedestrians on the road for cars.
## (real_city copy of scripts/npc_manager.gd: population per district comes from the city's own doors)
const Npc := preload("res://living/sim/real_city/rc_npc.gd")

var city
var traffic
var air
var rng := RandomNumberGenerator.new()
var npcs: Array = []
var hour := 20.0
var day_seconds := 960.0     # one in-game day in real seconds (40 s per hour)
var focus := Vector3.ZERO    # camera / player position for LOD
var player_pos := Vector3(0, 0, 40)
var player_on_foot := true
var danger_log: Array = []
const Schedule := preload("res://living/sim/brain/schedule.gd")
var _lod_t := 0.0
var _flip := false
var debug := false
var lock_focus := false   # director/tests set focus themselves
var force_lod := -1
var extra_peds := PackedVector3Array()   # tests: fake obstacles
const FAR_EVERY := 3
var throttle_far := true
var _frame := 0

func setup(c, t, a, scale := 1.0) -> void:
	city = c
	traffic = t
	air = a
	rng.seed = 5
	var id := 0
	for dn in city.DISTRICTS:
		var n := int(round(city.people_for(dn) * scale))
		var doors := []
		for d in city.doors:
			if d["district"] == dn:
				doors.append(d)
		var posts := []
		for w in city.work_spots:
			if w["district"] == dn:
				posts.append(w)
		if doors.is_empty():
			continue
		for k in n:
			var npc := Npc.new()
			add_child(npc)
			npc.setup(self, id, dn, rng.randf() < 0.5, rng)
			npc.home_door = doors[rng.randi() % doors.size()]["pos"]
			if not posts.is_empty():
				npc.work = posts[rng.randi() % posts.size()]
			npcs.append(npc)
			id += 1
	for npc in npcs:
		var act: String = npc.activity(hour)
		if act == "home":
			npc.place(npc.home_door, 0.0)
			npc.start_hidden(rng.randf_range(0.0, 20.0))
		else:
			var p: Vector3 = city.random_walk_point(npc.district, rng)
			npc.place(p, rng.randf() * TAU)
			npc.visible = true
			npc.state = Npc.S.IDLE
			npc.timer = rng.randf_range(0.2, 6.0)
			npc.slot = act
			npc.spawned_flag = true

func tick(dt: float) -> void:
	hour = fposmod(hour + dt * 24.0 / day_seconds, 24.0)
	_lod_t -= dt
	if _lod_t <= 0.0:
		_lod_t = 0.4
		_update_lod()
	_frame += 1
	for n in npcs:
		# far people (LOD 2-3, over 75 m away) think every FAR_EVERY ticks with the summed time; near ones every tick
		if n.lod >= 1 and throttle_far and n.state != Npc.S.FLEE and n.state != Npc.S.FLINCH:
			var every: int = FAR_EVERY if n.lod >= 2 else 2       # 38-75 m: every 2nd tick
			if (_frame + n.id) % every == 0:
				n.tick(dt * every)
		else:
			n.tick(dt)
	_flip = not _flip
	if _frame % 2 == 0:
		return                       # the on-road walker list is refreshed every 2nd tick (33 ms)
	var pts := PackedVector3Array()
	for n in npcs:
		if n.visible and n.state != Npc.S.SITTING and city.street_gap(Vector2(n.position.x, n.position.z), true) < 0.3:
			pts.append(n.position)
	if player_on_foot:
		pts.append(player_pos)
	pts.append_array(extra_peds)
	traffic.ped_pts = pts

func _update_lod() -> void:
	for n in npcs:
		if n.state == Npc.S.HIDDEN or n.state == Npc.S.RIDING:
			continue
		var d = n.position.distance_to(focus)
		var l := 0 if d < 38.0 else (1 if d < 75.0 else (2 if d < 150.0 else 3))
		if force_lod >= 0:
			l = force_lod
		n.set_lod(l)

func danger(pos: Vector3, radius: float) -> void:
	danger_log.append([pos, radius, hour])
	for n in npcs:
		if n.state == Npc.S.HIDDEN or n.state == Npc.S.RIDING:
			continue
		var d = n.position.distance_to(pos)
		if d < radius:
			n.react(pos, d / radius * 0.5)

func count_state(s: int) -> int:
	var c := 0
	for n in npcs:
		if n.state == s:
			c += 1
	return c

func visible_count() -> int:
	var c := 0
	for n in npcs:
		if n.visible:
			c += 1
	return c

func district_counts() -> Dictionary:
	var r := {}
	for n in npcs:
		if n.state != Npc.S.HIDDEN and n.state != Npc.S.RIDING:
			r[n.district] = r.get(n.district, 0) + 1
	return r

## spawned_flag semantics: set true on (re)appearance so jump detection ignores the spawn frame
func hour_str() -> String:
	return "%02d:%02d" % [int(hour), int((hour - floorf(hour)) * 60.0)]
