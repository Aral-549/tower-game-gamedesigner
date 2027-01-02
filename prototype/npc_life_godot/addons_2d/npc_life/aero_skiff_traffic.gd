class_name AeroSkiffTraffic
extends Node2D
## Background Aero-Skiff traffic for Amber Midtown / Upper Terraces / Dead Queens: skiffs lift off from the
## level's SkyDock, cruise on sky lanes (Curve2D splines), and land at another dock or leave off-screen.
## Height is faked: `alt` raises the sprite and scales it up a little; Y-sort is bypassed with a high z_index
## so skiffs are always above buildings. Speed / bank use brain/motion.gd (same code as the 3D flyers).
const Motion := preload("brain/motion.gd")
const SKIFFS := ["res://sprites/vehicles/skiff_01.png", "res://sprites/vehicles/skiff_02.png",
	"res://sprites/vehicles/skiff_03.png", "res://sprites/vehicles/skiff_04.png"]

@export var max_skiffs := 5
@export var spawn_every := 5.0
@export var cruise_alt := 260.0       # px above the ground line
@export var lane_spacing := 46.0      # px between lanes in altitude: lanes never share a height
@export var vmax := 330.0             # px/s
@export var accel := 120.0
@export var sprite_scale := 0.12
@export var bank_max := 0.35
## optional explicit lanes (arrays of ground points); if empty they are generated across `world_rect`
@export var lanes: Array[PackedVector2Array] = []
@export var world_rect := Rect2(0, 0, 2400, 1400)

class Skiff:
	var node: Node2D
	var spr: Sprite2D
	var curve: Curve2D
	var s := 0.0
	var v := 0.0
	var yaw_rate := 0.0
	var heading := 0.0
	var lane := 0
	var alt_off := 0.0     # lane altitude offset
	var from_dock := -1
	var docked := false
	var timer := 0.0
	var pos := Vector2.ZERO
	var alt := 0.0
	var bank := 0.0

var skiffs: Array = []
var docks: Array = []   # Node2D (group "sky_dock") or Vector2 positions
var _cd := 1.0
var rng := RandomNumberGenerator.new()
var stats := {"takeoffs": 0, "landings": 0, "exits": 0}
var textures: Array = []

func _ready() -> void:
	z_index = 60
	z_as_relative = false
	rng.seed = 9
	for p in SKIFFS:
		if ResourceLoader.exists(p):
			textures.append(load(p))
	var lvl := get_parent()
	if lvl and "world_rect" in lvl:
		world_rect = lvl.world_rect
	for d in get_tree().get_nodes_in_group("sky_dock"):
		docks.append(d.global_position)
	# DoorPortal named SkyDock (their scenes) counts as a dock
	if lvl and lvl.has_node("World/Portals/SkyDock"):
		docks.append(lvl.get_node("World/Portals/SkyDock").global_position)
	if lvl and lvl.has_node("Spawns/Plaza"):
		docks.append(lvl.get_node("Spawns/Plaza").global_position)
	if lanes.is_empty():
		for k in 4:
			var y := world_rect.position.y + world_rect.size.y * (0.12 + 0.1 * k)
			lanes.append(PackedVector2Array([Vector2(world_rect.position.x - 300, y), Vector2(world_rect.end.x + 300, y + 60.0 * (k % 2) - 30.0)]))

func _make(curve: Curve2D, lane: int, from_dock := -1) -> Skiff:
	var f := Skiff.new()
	f.node = Node2D.new()
	f.spr = Sprite2D.new()
	if not textures.is_empty():
		f.spr.texture = textures[rng.randi() % textures.size()]
		var ts: Vector2 = f.spr.texture.get_size()
		f.spr.offset = Vector2(-ts.x * 0.5, -ts.y * 0.5)
	f.spr.scale = Vector2.ONE * sprite_scale
	f.node.add_child(f.spr)
	add_child(f.node)
	f.curve = curve
	f.lane = lane
	f.alt_off = lane * lane_spacing
	f.from_dock = from_dock
	return f

func _lane_curve(lane: int, reverse: bool) -> Curve2D:
	var pts: PackedVector2Array = lanes[lane % lanes.size()]
	var c := Curve2D.new()
	c.bake_interval = 6.0
	var arr := Array(pts)
	if reverse:
		arr.reverse()
	for i in arr.size():
		var prev: Vector2 = arr[maxi(i - 1, 0)]
		var nxt: Vector2 = arr[mini(i + 1, arr.size() - 1)]
		var t := (nxt - prev) * 0.25
		c.add_point(arr[i], -t, t)
	return c

func _dock_curve(dock: Vector2, lane: int, depart: bool) -> Curve2D:
	# lift off the dock, climb with a swing, join the lane; (landing = reversed)
	var pts: PackedVector2Array = lanes[lane % lanes.size()]
	var a: Vector2 = pts[0]
	var b: Vector2 = pts[pts.size() - 1]
	var join := Vector2(clampf(dock.x, a.x, b.x), a.lerp(b, inverse_lerp(a.x, b.x, clampf(dock.x, a.x, b.x))).y)
	var c := Curve2D.new()
	c.bake_interval = 6.0
	var mid := dock.lerp(join, 0.5)
	var arr := [dock, mid + Vector2(120, 0), join + Vector2(300, 0), b]
	if not depart:
		arr = [a, join - Vector2(300, 0), mid - Vector2(120, 0), dock]
	for i in arr.size():
		var prev: Vector2 = arr[maxi(i - 1, 0)]
		var nxt: Vector2 = arr[mini(i + 1, arr.size() - 1)]
		var t: Vector2 = (nxt - prev) * 0.25
		c.add_point(arr[i], -t, t)
	return c

func _physics_process(dt: float) -> void:
	_cd -= dt
	if _cd <= 0.0 and skiffs.size() < max_skiffs:
		_cd = spawn_every * rng.randf_range(0.7, 1.3)
		var lane := rng.randi() % lanes.size()
		var used := false
		for s in skiffs:
			if s.lane == lane:
				used = true
		if not used:
			var from_dock := -1
			var curve: Curve2D
			if not docks.is_empty() and rng.randf() < 0.5:
				from_dock = rng.randi() % docks.size()
				curve = _dock_curve(docks[from_dock], lane, true)
				stats["takeoffs"] += 1
			else:
				curve = _lane_curve(lane, rng.randf() < 0.5)
			var f := _make(curve, lane, from_dock)
			f.pos = curve.get_point_position(0)
			f.v = 0.0 if from_dock >= 0 else vmax * 0.8
			skiffs.append(f)
	for f in skiffs.duplicate():
		_step(f, dt)

func _step(f: Skiff, dt: float) -> void:
	var total := f.curve.get_baked_length()
	var v_des := vmax
	if f.from_dock >= 0:
		v_des = minf(vmax, Motion.flight_speed(f.s, total * 2.0, vmax, accel))   # slow ramp after lift-off
	# keep apart from a skiff ahead on a nearby lane
	for o in skiffs:
		if o != f:
			var rel: Vector2 = o.pos - f.pos
			if rel.length() < 160.0 and absf(o.alt - f.alt) < lane_spacing * 0.9 and rel.normalized().dot(Vector2.from_angle(f.heading)) > 0.5:
				v_des = minf(v_des, maxf(o.v * 0.85, 20.0))
	f.v = Motion.approach(f.v, v_des, accel, accel * 1.4, dt)
	f.s = minf(f.s + f.v * dt, total)
	var np := f.curve.sample_baked(f.s, true)
	var ahead := f.curve.sample_baked(minf(f.s + 20.0, total), true) - np
	var hd := atan2(ahead.y, ahead.x) if ahead.length() > 0.5 else f.heading
	var dy := wrapf(hd - f.heading, -PI, PI)
	f.yaw_rate = lerpf(f.yaw_rate, dy / maxf(dt, 0.0001), 0.1)
	f.heading = hd
	f.pos = np
	# fake altitude: 0 on the dock, climbs over the first ~25% of the path, cruises, ends on lane exit
	var climb := 1.0 if f.from_dock < 0 else smoothstep(0.0, 1.0, clampf(f.s / 500.0, 0.0, 1.0))
	f.alt = (cruise_alt + f.alt_off) * climb
	f.bank = lerpf(f.bank, Motion.bank(f.yaw_rate, f.v * 0.02, bank_max), minf(dt * 4.0, 1.0))
	f.node.position = np + Vector2(0, -f.alt)
	f.spr.rotation = f.bank * 0.6 + clampf(ahead.y / maxf(ahead.length(), 1.0), -0.3, 0.3) * 0.2
	f.spr.flip_h = ahead.x < 0.0
	f.node.scale = Vector2.ONE * (1.0 + 0.25 * climb)
	if f.s >= total - 0.5:
		skiffs.erase(f)
		f.node.queue_free()
		stats["exits"] += 1
