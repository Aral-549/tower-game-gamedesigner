extends Node3D
## Population: district density, day clock, LOD, danger events, list of pedestrians on the road for cars.
const Npc := preload("res://scripts/npc.gd")
const City := preload("res://scripts/city.gd")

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
# people per district (Tower Row empty & clean, Neon Market crowded)
const Schedule := preload("res://brain/schedule.gd")
var density: Dictionary = Schedule.DENSITY
var _lod_t := 0.0
var _flip := false
var debug := false
var lock_focus := false   # director/tests set focus themselves
var force_lod := -1
var extra_peds := PackedVector3Array()   # tests: fake obstacles

func setup(c, t, a, scale := 1.0) -> void:
	city = c
	traffic = t
	air = a
	rng.seed = 5
	var id := 0
	for dn in density:
		var n := int(round(density[dn] * scale))
		var doors := []
		for d in city.doors:
			if d["district"] == dn:
				doors.append(d)
		var posts := []
		for w in city.work_spots:
			if w["district"] == dn:
				posts.append(w)
		for k in n:
			var npc := Npc.new()
			add_child(npc)
			npc.setup(self, id, dn, rng.randf() < 0.5, rng)
			npc.home_door = doors[rng.randi() % doors.size()]["pos"]
			if not posts.is_empty():
				npc.work = posts[rng.randi() % posts.size()]
			npcs.append(npc)
			id += 1
	# initial placement, spread out; the ones that should be asleep start hidden
	for npc in npcs:
		var act: String = npc.activity(hour)
		if act == "home":
			npc.place(npc.home_door, 0.0)
			npc.start_hidden(rng.randf_range(0.0, 20.0))
		else:
			var b: Dictionary = city.blocks[rng.randi() % 9]
			for q in 8:
				var cand: Dictionary = city.blocks[rng.randi() % 9]
				if cand["district"] == npc.district:
					b = cand
					break
			var p: Vector3 = city.random_ring_point(b, rng)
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
	for n in npcs:
		n.tick(dt)
	_flip = not _flip
	var pts := PackedVector3Array()
	for n in npcs:
		if n.visible and n.state != Npc.S.SITTING and city.on_road(n.position):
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
