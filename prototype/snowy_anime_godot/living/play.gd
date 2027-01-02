extends Node3D
## Heat: points, chains and what is kept between games. Contract: contracts/city_play_v1.md
## Knows what happened (rings, bumps, close passes) and what it is worth; heat_hud.gd draws it.
const Hud := preload("res://living/heat_hud.gd")
const FILE := "user://city_play.json"
const CHAIN_MAX := 5
const CHAIN_T := 6.0               # seconds without a ring until the chain ends
const RING_HEAT := 10
const RING_AGAIN := 20.0           # the same ring pays again after this long
const RUN_HEAT := 100
const PASS_HEAT := 5
const HEATER_HEAT := 50
const AREA_HEAT := 300
const PASS_AGAIN := 10.0
const PASS_V := 15.0               # slower than this is parking, not flying close
const WALL_NEAR := 3.5             # metres from the middle of the car
const CAR_NEAR := 5.2
const EMBER := Color(1.1, 0.55, 0.16)

var g                              # living_city
var hud
var data := {}
var chain := 0
var chain_t := 0.0
var now := 0.0                     # seconds of play
var keep := false                  # false in checks and tests: the player's own save is not touched
var file := FILE
var dirty := -1.0                  # seconds until the next save, < 0 = nothing to save
var ring_paid := {}                # ring number -> time it last paid
var run_lane := -1
var run_rings := {}
var lane_rings := {}               # lane -> how many rings it has
var close := {}                    # thing -> {seen, hits}: close to it right now
var close_paid := {}
var pulses: Array = []             # rings of light flying outward: {node, mat, t}
var target: MeshInstance3D         # the next ring of a lane that is not ours glows through this

static func fresh() -> Dictionary:
	return {"v": 1, "heat": 0, "earned": 0, "rings": 0, "runs": {}, "passes": 0, "best_chain": 0,
		"heaters": [], "shards": [], "times": {}, "paints": [], "paint": "", "story": 0, "still": 0, "taught": [], "missions": {}, "moments": 0}

func setup(game) -> void:
	g = game
	file = "user://%s.json" % str(g.args["save"]).validate_filename() if g.args.has("save") else ("user://city_play_still.json" if g.args.has("still") else FILE)
	var check := false
	for a in ["shots", "tour", "flyshots", "flytour", "duelcheck", "film"]:
		check = check or g.args.has(a)
	keep = g.args.has("save") or g.args.has("still") or (get_tree().current_scene == g and not check)
	data = read(file) if keep and (g.args.has("save") or not g.args.has("still")) else fresh()
	for h in g.fly.hoops:
		lane_rings[h[2]] = lane_rings.get(h[2], 0) + 1
	hud = Hud.new()
	add_child(hud)
	hud.setup(g, data["heat"])
	g.fly.ring_passed.connect(_ring)
	g.fly.bumped.connect(_bump)
	target = _torus(Color(0.4, 1.35, 1.6))
	g._log({"stage": "play", "heat": data["heat"], "lanes": lane_rings.size(), "rings": g.fly.hoops.size(), "saved": keep})

# ================================================================= saving
## a broken file is put aside as .bad and the game starts fresh; single wrong fields fall back to their start value
static func read(path: String) -> Dictionary:
	var d := fresh()
	if not FileAccess.file_exists(path):
		if not FileAccess.file_exists(path + ".new"):
			return d
		DirAccess.rename_absolute(path + ".new", path)      # stopped between the two steps of writing
	var got = null
	var js := JSON.new()
	if js.parse(FileAccess.get_file_as_string(path)) == OK:
		got = js.data
	if not got is Dictionary:
		DirAccess.rename_absolute(path, path + ".bad")
		print(JSON.stringify({"stage": "save_broken", "kept_as": path + ".bad"}))
		return d
	for k in d:
		if not got.has(k):
			continue
		if d[k] is int:
			if (got[k] is float or got[k] is int) and is_finite(got[k]) and got[k] >= 0 and got[k] < 1e12:
				d[k] = int(got[k])
		elif typeof(got[k]) == typeof(d[k]):
			d[k] = got[k]
	d["story"] = mini(d["story"], 6)
	if not got.has("story") and (d["earned"] > 0 or not d["heaters"].is_empty()):
		d["story"] = 6                  # a game from before the opening existed
	d["still"] = 10 if d["story"] > 0 else mini(d["still"], 10)      # past the workshop is past the snow
	return d

## something was earned or lit, so there is a game to go on with
func has_game() -> bool:
	return data["earned"] > 0 or not data["heaters"].is_empty() or data["story"] > 0 or data["still"] > 0

## something changed that is worth keeping
func touch() -> void:
	dirty = 2.0 if dirty < 0.0 else dirty

func save_now() -> void:
	if dirty >= 0.0:
		save()

## a new game; the old one is put aside, never over an older one
func restart() -> void:
	if keep and FileAccess.file_exists(file):
		var to := file + ".old"
		var k := 2
		while FileAccess.file_exists(to):
			to = "%s.old%d" % [file, k]
			k += 1
		var e := DirAccess.rename_absolute(file, to)
		g._log({"stage": "save_put_aside", "as": to, "error": e})
	data = fresh()
	dirty = -1.0
	chain = 0
	chain_t = 0.0
	ring_paid.clear()
	close_paid.clear()
	close.clear()
	run_rings.clear()
	run_lane = -1
	hud.clear()

func save() -> void:
	dirty = -1.0
	if not keep:
		return
	var f := FileAccess.open(file + ".new", FileAccess.WRITE)
	if f == null:
		g._log({"stage": "save_failed", "error": FileAccess.get_open_error()})
		return
	f.store_string(JSON.stringify(data))
	f.close()
	if FileAccess.get_file_as_string(file + ".new").is_empty():      # disk full
		g._log({"stage": "save_failed", "error": "empty"})
		return
	var e := DirAccess.rename_absolute(file + ".new", file)
	g._log({"stage": "save", "heat": data["heat"], "error": e})

func _exit_tree() -> void:
	if dirty >= 0.0:
		save()

# ================================================================= earning
## at: where in the world the embers start; big: a line brushed across the screen
func award(n: int, why: String, at: Vector3, big := "") -> void:
	data["heat"] += n
	data["earned"] += n
	dirty = 2.0 if dirty < 0.0 else dirty
	hud.gain(n, data["heat"], at, big)
	g._log({"stage": "heat", "why": why, "plus": n, "heat": data["heat"], "chain": chain})

func heater(id: String, at: Vector3, area: String, lit: int, all: int) -> void:
	if data["heaters"].has(id):
		return
	data["heaters"].append(id)
	award(HEATER_HEAT, "heater", at)
	if lit >= all:
		award(AREA_HEAT, "district", at, area + " is warm")
	else:
		hud.say("%d of %d lit" % [lit, all], area)

func _ring(k: int) -> void:
	var h: Array = g.fly.hoops[k]
	_pulse(h)
	if now - ring_paid.get(k, -1e9) < RING_AGAIN:
		g.sound.play("pass", -18.0)
		return
	ring_paid[k] = now
	chain = mini(chain + 1, CHAIN_MAX)
	chain_t = CHAIN_T
	data["rings"] += 1
	data["best_chain"] = maxi(data["best_chain"], chain)
	g.sound.play("fire%d" % (chain - 1), -7.0 + 0.8 * chain, 0.03)      # each step a bigger burst of fire, no melody
	award(RING_HEAT * chain, "ring", h[0])
	if h[2] != run_lane:
		run_lane = h[2]
		run_rings.clear()
	run_rings[k] = true
	if run_rings.size() >= lane_rings[run_lane]:
		run_rings.clear()
		var key := str(run_lane)
		data["runs"][key] = int(data["runs"].get(key, 0)) + 1
		g.sound.play("run", -3.0, 0.0)
		award(RUN_HEAT, "clean_run", h[0], "Clean run")

func _bump() -> void:
	close.clear()
	if chain > 0:
		_chain_end("bump")

func _chain_end(why: String) -> void:
	g._log({"stage": "chain_end", "why": why, "chain": chain})
	chain = 0
	chain_t = 0.0
	run_rings.clear()

## fast and close past a wall or a car without touching: paid once it is behind
func _close_passes() -> void:
	var f = g.fly
	if f.hv.length() < PASS_V:
		close.clear()
		return
	var at: Vector3 = f.body.position + Vector3(0, 0.7, 0)
	var side := Vector3(cos(f.yaw), 0, -sin(f.yaw))
	var space := get_world_3d().direct_space_state
	for s in [side, -side]:
		var q := PhysicsRayQueryParameters3D.create(at, at + s * WALL_NEAR, 3)
		q.exclude = [f.body.get_rid(), g.player.get_rid()]
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			close[hit["collider_id"]] = {"seen": now, "at": hit["position"]}
	for c in g.traffic.cars:
		_near_car(c.get_instance_id(), Vector3(c.pos.x, g.traffic.alt(c) + 0.7, c.pos.z), c.heading * c.v, at)
	for o in f.others:
		_near_car(o["node"].get_instance_id(), o["node"].position + Vector3(0, 0.7, 0), o["node"].basis.z * 13.0, at)
	for k in close.keys():
		if now - close[k]["seen"] < 0.25:
			continue
		var p: Vector3 = close[k]["at"]
		close.erase(k)
		if now - close_paid.get(k, -1e9) < PASS_AGAIN:
			continue
		close_paid[k] = now
		data["passes"] += 1
		g.sound.play("pass", -12.0)
		award(PASS_HEAT * maxi(chain, 1), "close_pass", p)

func _near_car(k: int, p: Vector3, vel: Vector3, at: Vector3) -> void:
	if absf(p.x - at.x) < CAR_NEAR and absf(p.z - at.z) < CAR_NEAR and p.distance_to(at) < CAR_NEAR and (vel - g.fly.hv).length() > 8.0:
		close[k] = {"seen": now, "at": p}

# ================================================================= light on the rings
func _torus(c: Color, inner := 3.30, outer := 4.32) -> MeshInstance3D:      # wraps right round the painted ring
	var tor := TorusMesh.new()
	tor.inner_radius = inner
	tor.outer_radius = outer
	tor.rings = 48
	tor.ring_segments = 12
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = c
	var mi := MeshInstance3D.new()
	mi.mesh = tor
	mi.material_override = m
	mi.visible = false
	add_child(mi)
	return mi

func _place(mi: MeshInstance3D, h: Array, size := 1.0) -> void:
	mi.position = h[0]
	mi.rotation = Vector3(PI / 2.0, atan2(h[1].x, h[1].z), 0)
	mi.scale = Vector3.ONE * size

func _pulse(h: Array) -> void:
	for p in pulses:
		if p["t"] >= 1.0:
			p["t"] = 0.0
			p["h"] = h
			return
	if pulses.size() < 4:
		pulses.append({"node": _torus(EMBER, 3.94, 4.06), "t": 0.0, "h": h})

# ================================================================= every step, every frame
func tick(dt: float) -> void:
	now += dt
	if chain > 0:
		chain_t -= dt
		if chain_t <= 0.0:
			_chain_end("time")
	if g.fly.flying and not g.fly.landed and not g.fly.busy:
		_close_passes()
	elif not close.is_empty():
		close.clear()
	if chain > 0 and not g.fly.flying:
		_chain_end("out")
	if dirty >= 0.0:
		dirty -= dt
		if dirty <= 0.0:
			save()

func frame(dt: float) -> void:
	for p in pulses:
		p["t"] = minf(p["t"] + dt / 0.5, 1.0)
		var e: float = 1.0 - pow(1.0 - p["t"], 3.0)
		p["node"].visible = p["t"] < 1.0 and g.fly.flying
		_place(p["node"], p["h"], 1.0 + 0.55 * e)
		p["node"].material_override.albedo_color = EMBER * (1.0 - e)
	var k: int = g.fly.next_hoop() if g.fly.flying else -1
	target.visible = k >= 0 and not g.fly.own_ring(k)
	if target.visible:
		_place(target, g.fly.hoops[k])
		target.material_override.albedo_color = Color(0.25, 0.85, 1.0) * (0.95 + 0.25 * sin(g.clock * 5.0))
	hud.frame(dt, chain, chain_t / CHAIN_T)
