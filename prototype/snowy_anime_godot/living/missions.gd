extends Node3D
## Three missions: a battery for Dead Queens, a race through the rings, the child's stolen heat. Contract: contracts/missions_v1.md
## Points and saving belong to play.gd; the picture on the screen is drawn in _draw() with the strokes of heat_hud.gd.
const Hud := preload("res://living/heat_hud.gd")
const Puppet := preload("res://living/puppet.gd")
const Outfit := preload("res://living/outfit.gd")
const Mats := preload("res://living/mats.gd")
const Npc := preload("res://living/sim/real_city/rc_npc.gd")
const SPOTS := "res://living/missions.json"
const REACH := 2.3
const LIMIT := 120.0
const BUMP := 0.15                  # of the battery's charge
const MISS := 2.0                   # seconds for a missed ring
const COURSE := ["steam_seam", "rust_brooklyn", "dead_queens_frozen_bay", "amber_midtown", "steam_seam"]
const MEDALS := [[45.0, "Gold", 300], [65.0, "Silver", 225], [1e9, "Bronze", 150]]
const COURSE_LIMIT := 150.0
const INFO := {
	"delivery": {"title": "Cold Delivery", "who": "Neighbour", "pay": "150 to 250 Heat",
		"ask": ["My mother sits in the dark in Dead Queens.", "This battery would warm her. Fly gently: every bump drains it."],
		"go": "Bring the battery to Dead Queens", "done": "She is warm", "again": "Take her one more? It is a cold week."},
	"rings": {"title": "Ring Runner", "who": "Pilot", "pay": "150, 225 or 300 Heat",
		"ask": ["Steam Seam, Rust Brooklyn, Dead Queens, Midtown, back.", "My clock starts at the first ring."],
		"go": "Fly to the first ring", "done": "Round the city", "again": "Think you can shave something off that?"},
	"stolen": {"title": "Stolen Heat", "who": "Child", "pay": "200 Heat",
		"ask": ["The one with the hook cut my coat open.", "My battery is gone. I can't feel my hands."],
		"go": "Beat the Coat-cutter", "done": "Warm again", "again": "They are back. They took another one!"},
}

var g                               # living_city
var people := {}                    # id -> {node, pos, yaw, yaw0, t, clip, wave}
var near := ""                      # who can be talked to right now
var offer := ""                     # whose card is open
var on := ""                        # the mission that runs
var failed := ""                    # can be tried again at once
var failed_t := 0.0
var why := ""
var clock := 0.0                    # seconds of the running mission
var charge := 1.0
var carrying := false
var course: Array = []              # numbers in fly.hoops, in flying order
var at := 0                         # next one on the course
var started := false                # the race clock runs
var missed := 0
var busy := false                   # a fade is running
var card_t := 0.0
var card_a := 0.0
var shown := ""                     # card that is being drawn, also while it fades
var stamp := {"t": 9.0, "text": ""}
var slow := 0.0                     # real seconds of slow motion left
var beam: MeshInstance3D
var glow: MultiMesh                 # warm light on the ground at people who were helped
var trail: MultiMesh                # rings already flown burn on
var ring_mat: StandardMaterial3D
var layer: CanvasLayer
var c: Control

func setup(game) -> void:
	g = game
	var js = JSON.parse_string(FileAccess.get_file_as_string(SPOTS))
	var looks := {
		"delivery": [{"coat": Color(0.62, 0.30, 0.22), "pants": Color(0.24, 0.22, 0.30), "acc": Color(0.88, 0.66, 0.30), "hat": "bobble"}, 1.0],
		"delivery_to": [{"coat": Color(0.42, 0.34, 0.52), "pants": Color(0.25, 0.23, 0.30), "acc": Color(0.85, 0.80, 0.72), "hat": "hood"}, 0.94],
		"rings": [{"coat": Color(0.20, 0.42, 0.46), "pants": Color(0.18, 0.19, 0.25), "acc": Color(0.95, 0.55, 0.18), "hat": "goggles"}, 1.02],
		"stolen": [{"coat": Color(0.80, 0.62, 0.24), "pants": Color(0.25, 0.28, 0.42), "acc": Color(0.75, 0.25, 0.22), "hat": "hood"}, 0.70]}
	var base := {"hem": 0.62, "bag": "", "skin": Color(0.72, 0.50, 0.38), "hair": Color(0.10, 0.09, 0.14), "boot": Color(0.16, 0.13, 0.13),
		"glove": Color(0.15, 0.12, 0.12), "puff": 0.9, "hero": false, "cloth": Mats.CANVAS}
	var back := CityWorld.cam_basis().z
	for id in looks:
		if not js is Dictionary or not js.has(id):
			continue
		var p := Vector3(js[id]["x"], 0.0, js[id]["z"])
		p.y = g.city.ground_y(p)
		var body := Puppet.new()
		add_child(body)
		var o: Dictionary = base.duplicate()
		o.merge(looks[id][0], true)
		body.setup(Outfit._build(false, o), g.toon)
		body.breath = 1.0
		body.scale = Vector3.ONE * looks[id][1]
		body.position = p
		var yw := atan2(back.x, back.z)
		body.rotation.y = yw
		body.visible = false
		people[id] = {"node": body, "pos": p, "yaw": yw, "yaw0": yw, "t": randf() * 3.0, "clip": "", "wave": 0.0, "tall": looks[id][1]}
		var k := Vector2i(floori(p.x / 8.0), floori(p.z / 8.0))      # solid, the way heaters are
		if not Npc._furn.has(k):
			Npc._furn[k] = []
		Npc._furn[k].append({"c": Vector2(p.x, p.z), "ax": Vector2(1, 0), "hx": 0.20, "hz": 0.20})
	_course()
	_lights()
	layer = CanvasLayer.new()
	layer.layer = 4
	add_child(layer)
	c = Control.new()
	c.scale = Vector2.ONE * Hud.BIG
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(_draw)
	layer.add_child(c)
	g.fly.ring_passed.connect(_ring)
	g.fly.bumped.connect(_bump)
	g._log({"stage": "missions", "people": people.size(), "course": course.size(), "done": g.play.data["missions"]})

## the rings of four lanes, one after another
func _course() -> void:
	for j in COURSE.size() - 1:
		var from := CityWorld.m(CityWorld.DOCKS_PX[COURSE[j]])
		for l in CityWorld.LANES.size():
			var ln: Array = CityWorld.LANES[l]
			if not (ln.has(COURSE[j]) and ln.has(COURSE[j + 1])):
				continue
			var own := []
			for k in g.fly.hoops.size():
				if g.fly.hoops[k][2] == l:
					own.append(k)
			own.sort_custom(func(a, b): return _flat(g.fly.hoops[a][0]).distance_to(from) < _flat(g.fly.hoops[b][0]).distance_to(from))
			course.append_array(own)

static func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)

func _lights() -> void:
	beam = g.heaters._beam(self)
	beam.material_override = beam.material_override.duplicate()
	beam.material_override.albedo_color = Color(0.9, 1.1, 1.5)
	beam.visible = false
	glow = g._mm(maxi(people.size(), 1), g.heaters._quad(), g.mark_mat)
	ring_mat = StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	ring_mat.albedo_color = Color(1.1, 0.55, 0.16)
	var tor := TorusMesh.new()
	tor.inner_radius = 3.30
	tor.outer_radius = 4.32
	tor.rings = 48
	tor.ring_segments = 12
	trail = g._mm(maxi(course.size(), 1), tor, ring_mat)

func _gone(mm: MultiMesh) -> void:
	for k in mm.instance_count:
		mm.set_instance_transform(k, Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -50, 0)))

# ================================================================= talking
func times(id: String) -> int:
	var n = g.play.data["missions"].get(id, 0)      # a damaged save may hold anything
	return maxi(int(n), 0) if n is float or n is int else 0

func _free() -> bool:
	return not g.title and not g.in_room and not g.fly.flying and not g.fly.busy and not g.duel.active and not g.duel.busy and not g.heaters.busy and not g.shots.on and not busy and g.story.has_key()

func can() -> bool:
	return near != "" and offer == "" and _free() and g.player.act == ""

func words() -> String:
	if near == "delivery_to" or on == "stolen" and near == "stolen":
		return "E  Give the battery"
	return "E  Talk"

func use() -> void:
	if not can():
		return
	if on == "delivery" and near == "delivery_to" or on == "stolen" and near == "stolen":
		_finish()
		return
	if not INFO.has(near):
		return
	offer = near
	shown = near
	card_t = 0.0
	failed = ""
	g.sound.play("pass", -14.0)
	g._log({"stage": "mission", "id": offer, "kind": "offered"})

## the person the hero may talk to now
func _who_near() -> String:
	if not _free():
		return ""
	var best := ""
	var bd := REACH
	for id in people:
		var d := _flat(g.player.position).distance_to(_flat(people[id]["pos"]))
		if d >= bd:
			continue
		var ok: bool = id != "delivery_to" if on == "" else (id == "delivery_to" and on == "delivery" or id == "stolen" and on == "stolen" and carrying)
		if ok:
			bd = d
			best = id
	return best

func _unhandled_key_input(ev: InputEvent) -> void:
	_key(ev)

func _unhandled_input(ev: InputEvent) -> void:      # mouse and controller
	if not ev is InputEventKey:
		_key(ev)

func _key(ev: InputEvent) -> void:
	if g == null or g.title or busy or ev.is_echo():
		return
	if offer != "" and card_t > 0.25 and g.keys.hit(ev, "use"):
		get_viewport().set_input_as_handled()
		_begin(offer)
	elif on != "" and not g.duel.active and not g.in_room and not g.fly.flying and g.keys.hit(ev, "drop") or on != "" and g.fly.flying and g.keys.plain(ev, KEY_BACKSPACE, "fly"):
		get_viewport().set_input_as_handled()
		_log_end("left")
		_clear()
		g.play.hud.say("Left the job", "It can wait")
	elif failed != "" and _can_retry() and (ev is InputEventKey and ev.pressed and ev.keycode == KEY_ENTER or ev is InputEventJoypadButton and ev.pressed and ev.button_index == JOY_BUTTON_A):
		get_viewport().set_input_as_handled()
		_retry()

func _can_retry() -> bool:
	return not g.in_room and not g.fly.busy and not g.duel.active and not g.duel.busy and not g.heaters.busy

# ================================================================= running
func _begin(id: String) -> void:
	offer = ""
	failed = ""
	on = id
	clock = 0.0
	charge = 1.0
	carrying = id == "delivery"
	at = 0
	started = false
	missed = 0
	_gone(trail)
	g.ui.set_goal(INFO[id]["go"])
	g.play.hud.say(INFO[id]["title"])
	g.sound.play("run", -8.0, 0.0)
	g.ui.strip = g.ui.parse("Backspace Leave the job")
	g.ui.strip_t = 6.0
	if id == "stolen":
		g.duel.beaten = false            # they are back in their place
		g.duel.out = false
	elif not g.fly.flying and g.fly.near_car() == null and g.fly.body.position.distance_to(g.player.position) > 25.0:
		g.fly.call_car()
	g._log({"stage": "mission", "id": id, "kind": "start"})

func _log_end(kind: String) -> void:
	g._log({"stage": "mission", "id": on, "kind": kind, "secs": snappedf(clock, 0.1), "charge": snappedf(charge, 0.01), "missed": missed})

func _clear() -> void:
	on = ""
	offer = ""
	carrying = false
	started = false
	beam.visible = false
	_gone(trail)
	g.ui.strip_t = 0.0
	g.ui.set_goal("")
	g.story.goal_t = 0.0

func _fail(text: String) -> void:
	_log_end("failed")
	failed = on
	failed_t = 9.0
	why = text
	_clear()
	g.play.hud.banner["t"] = 9.0
	g.sound.play("broken", -8.0)

func _finish() -> void:
	var id := on
	near = ""                            # a second E in the same moment finds nobody
	var pay := 200
	var sub := ""
	var better := false
	var best = g.play.data["times"].get(id)
	if not (best is float or best is int):      # a damaged save
		best = null
	if id == "delivery":
		pay = 150 + int(round(100.0 * clampf(1.0 - clock / LIMIT, 0.0, 1.0) * charge))
		sub = "%d %% charge left" % int(round(charge * 100.0))
	elif id == "rings":
		var m := medal(clock)
		pay = m[2]
		sub = "%s   %.1f s" % [m[1], clock]
		better = best != null and medal(best)[2] < pay
	if id != "stolen" and (best == null or clock < best):
		g.play.data["times"][id] = snappedf(clock, 0.01)
		if best != null:
			sub += "   New best"
	if times(id) > 0 and not better:
		pay = int(round(pay / 3.0))
	g.play.data["missions"][id] = times(id) + 1
	_log_end("done")
	var spot: Vector3 = g.fly.body.position if g.fly.flying else g.player.position + Vector3(0, 1.4, 0)
	g.play.award(pay, "mission_" + id, spot, INFO[id]["done"])
	g.play.hud.banner["sub"] = ("%s    +%d Heat" % [sub, pay]) if sub != "" else "+%d Heat" % pay
	stamp = {"t": 0.0, "text": medal(clock)[1] if id == "rings" else "Done"}
	slow = 0.5
	g.sound.play("run", -3.0, 0.0)
	if id == "delivery":
		people["delivery_to"]["wave"] = 6.0
		g.sound.play("fire3", -6.0, 0.03)
	elif id == "stolen":
		people["stolen"]["wave"] = 4.0
		g.sound.play("fire2", -6.0, 0.03)
	var keep_trail := id == "rings"
	_clear()
	if keep_trail:                       # the whole round burns for a moment
		for k in course.size():
			_burn(k)
		trail_t = 5.0

var trail_t := 0.0

static func medal(secs: float) -> Array:
	for m in MEDALS:
		if secs <= m[0]:
			return m
	return MEDALS[-1]

func _burn(k: int) -> void:
	var h: Array = g.fly.hoops[course[k]]
	trail.set_instance_transform(k, Transform3D(Basis.from_euler(Vector3(PI / 2.0, atan2(h[1].x, h[1].z), 0)), h[0]))

func _retry() -> void:
	busy = true
	var id := failed
	failed = ""
	g.fly.coming = false
	await g.fly._fade_to(1.0, 0.3)
	if g.title:
		busy = false
		return
	if id == "rings":
		if not g.fly.flying:
			g.fly._view_air()
		g.fly.last_dock = COURSE[0]
		g.fly.reset_to_dock()
	else:
		var foot: Vector3 = g.fly.foot_spot("rust_brooklyn")
		g.fly._put(foot, g.fly._open_yaw(foot))
		g.fly.landed = true
		g.fly._view_street(g.player.clear_spot(people[id]["pos"] + Vector3(0, 0.15, 1.2)))
	_begin(id)
	await g.fly._fade_to(0.0, 0.3)
	busy = false

## the title screen or a new game: as if nothing had been going on
func stop() -> void:
	if on != "":
		_log_end("stopped")
	_clear()
	failed = ""
	card_a = 0.0
	trail_t = 0.0
	stamp["t"] = 9.0
	slow = 0.0
	Engine.time_scale = 1.0

func _ring(k: int) -> void:
	if on != "rings":
		return
	var hit := -1
	for j in range(at, mini(at + 3, course.size())):
		if course[j] == k:
			hit = j
			break
	if hit < 0 or not started and hit != 0:
		return
	if not started:
		started = true
		clock = 0.0
		g.ui.set_goal("Round the city", "1 of %d" % course.size())
	missed += hit - at
	clock += MISS * (hit - at)
	if hit > at:
		g.play.hud.say("+%d s" % int(MISS * (hit - at)), "Ring missed")
	_burn(hit)
	at = hit + 1
	g.ui.set_goal("Round the city", "%d of %d" % [at, course.size()])
	if at >= course.size():
		_finish()

func _bump() -> void:
	if on == "delivery":
		charge = maxf(charge - BUMP, 0.0)
		g._log({"stage": "mission", "id": on, "kind": "bump", "charge": snappedf(charge, 0.01)})
		if charge <= 0.01:
			_fail("The battery is empty")

## where the running mission wants the player, or null
func target() -> Variant:
	match on:
		"delivery":
			return people["delivery_to"]["pos"]
		"rings":
			return g.fly.hoops[course[at]][0] if at < course.size() else null
		"stolen":
			return people["stolen"]["pos"] if carrying else g.duel.at
	return null

## Moth points at it
func guide(p: Vector3, _dt: float) -> Dictionary:
	var to = target()
	if to == null:
		return {}
	var off := Vector3(to.x - p.x, 0, to.z - p.z)
	return {"dir": off.normalized(), "close": clampf(1.0 - off.length() / 70.0, 0.0, 1.0), "beat": 0.5 + 0.5 * sin(g.clock * 4.0)}

func tick(dt: float) -> void:
	near = _who_near()
	if offer != "" and (not _free() or _flat(g.player.position).distance_to(_flat(people[offer]["pos"])) > REACH + 0.9):
		offer = ""
	for id in people:                    # people walk round them
		for n in g.mgr.npcs:
			if not n.visible:
				continue
			var rel: Vector3 = n.position - people[id]["pos"]
			rel.y = 0.0
			if rel.length() < 0.6:
				n.position = g.city.nav_point(n.position + (rel.normalized() if rel.length() > 0.01 else Vector3.RIGHT) * 1.5 * dt)
	if on == "" or busy:
		return
	var waits: bool = g.in_room or g.duel.active or g.duel.busy or g.fly.busy
	if on == "delivery" and not waits:
		clock += dt
		if clock >= LIMIT:
			_fail("Too late, the battery is cold")
	elif on == "rings" and started and not waits:
		clock += dt
		if clock >= COURSE_LIMIT:
			_fail("The pilot stopped the clock")
	elif on == "stolen" and not carrying and g.duel.beaten and not waits:
		carrying = true
		g.ui.set_goal("Bring the battery back")
		g._log({"stage": "mission", "id": on, "kind": "has_battery"})

# ================================================================= how it looks
func helped(id: String) -> bool:
	return id == "delivery_to" and times("delivery") > 0 or id == "stolen" and times("stolen") > 0 and on != "stolen"

func frame(dt: float) -> void:
	if slow > 0.0:
		slow -= dt / maxf(Engine.time_scale, 0.01)
		Engine.time_scale = 0.4 if slow > 0.0 and not g.title else 1.0
	var see: bool = g.story.has_key() and not g.in_room and not g.duel.active
	g.heaters.extra.clear()
	var i := 0
	for id in people:
		var p: Dictionary = people[id]
		var body = p["node"]
		body.visible = see and p["pos"].distance_to(g.look) < 45.0
		var w := 1.0 if see and helped(id) else 0.0
		glow.set_instance_custom_data(i, Color(4, w * 0.8, 0, 0))
		glow.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(7, 1, 7) if w > 0.0 else Vector3.ONE * 0.001), Vector3(p["pos"].x, 0.142, p["pos"].z) if w > 0.0 else Vector3(0, -50, 0)))
		if w > 0.0:
			g.heaters.extra.append([p["pos"] + Vector3(0, 1.0 if id == "stolen" else 1.8, 0.35), 0.8])
		i += 1
		if not body.visible:
			continue
		p["t"] += dt
		p["wave"] = maxf(p["wave"] - dt, 0.0)
		var to: Vector3 = g.player.position - p["pos"]
		var face: float = atan2(to.x, to.z) if to.length() < 7.0 and not g.fly.flying else p["yaw0"]
		p["yaw"] = lerp_angle(p["yaw"], face, minf(dt * 4.0, 1.0))
		body.rotation.y = p["yaw"]
		var clip := "Idle_Talking" if offer == id else ("Idle" if helped(id) or p["wave"] > 0.0 or id == "rings" else "Idle_FoldArms")
		if clip != p["clip"]:
			p["clip"] = clip
			body.change(0.35)
		body.raise_l = move_toward(body.raise_l, (0.85 + 0.15 * sin(p["t"] * 7.0)) if p["wave"] > 0.0 else 0.0, dt * 4.0)
		body.twist = 0.05 * sin(p["t"] * 21.0) * (1.0 if id == "stolen" and not helped(id) else 0.0)      # shivering
		body.pose(dt, clip, fposmod(p["t"], body.clips[clip]["len"]))
	var to = target()
	beam.visible = to != null and g.fly.flying and on != "rings"
	if beam.visible:
		beam.position = to + Vector3(0, 34.0, 0)
	if trail_t > 0.0:
		trail_t -= dt
		if trail_t <= 0.0 and on == "":
			_gone(trail)
	ring_mat.albedo_color = Color(1.1, 0.55, 0.16) * (0.8 if on != "" or trail_t > 1.0 else clampf(trail_t, 0.0, 1.0))
	card_t += dt
	failed_t -= dt
	if failed_t <= 0.0:
		failed = ""
	stamp["t"] += dt
	card_a = move_toward(card_a, 1.0 if offer != "" else 0.0, dt * 4.0)
	c.size = c.get_viewport_rect().size / Hud.BIG
	layer.visible = not g.title and not g.shots.on and not g.duel.active
	c.queue_redraw()

func _put(f: Font, s: String, p: Vector2, size: int, col: Color) -> void:
	c.draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, Color(Hud.INK, col.a * col.a))
	c.draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

func _w(f: Font, s: String, size: int) -> float:
	return f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

func _draw() -> void:
	var hud = g.play.hud
	if card_a > 0.0 and shown != "":
		_card(hud)
	if on == "delivery" or on == "rings" and started:
		var left := LIMIT - clock if on == "delivery" else clock
		var s := "%d:%04.1f" % [int(left / 60.0), fposmod(left, 60.0)]
		Hud.stroke(c, Rect2(34, 92, 150, 50), Color(Hud.INK, 0.84), 41)
		_put(hud.title, s, Vector2(50, 130), 38, Hud.PAPER if on == "rings" or left > 15.0 else Hud.EMBER)
		if on == "delivery":
			Hud.stroke(c, Rect2(204, 104, 190, 26), Color(Hud.INK, 0.84), 43)
			Hud.stroke(c, Rect2(210, 110, 178.0 * charge, 14), Hud.hot(charge), 45)
	_marker(hud)
	if failed != "":
		var w := maxf(_w(hud.title, why, 46), 420.0) + 60.0
		var o := Vector2((c.size.x - w) * 0.5, c.size.y * 0.30)
		Hud.stroke(c, Rect2(o, Vector2(w, 128)), Color(0.07, 0.12, 0.22, 0.92), 47)
		_put(hud.title, why, o + Vector2(30, 54), 46, Color(0.72, 0.84, 1.0))
		g.ui._key_on(c, "Enter", o + Vector2(30, 76))
		_put(hud.text, "Try again", o + Vector2(44 + g.ui._key_w("Enter"), 103), 30, Hud.PAPER)
	if stamp["t"] < 2.4:
		var t: float = stamp["t"]
		var a := smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(1.9, 2.4, t))
		var size := 1.0 + 0.9 * exp(-t * 16.0)
		var wide := _w(hud.title, stamp["text"], 54) + 44.0
		c.draw_set_transform(Vector2(c.size.x * 0.5 + 250.0, c.size.y * 0.5 - 20.0), -0.14, Vector2.ONE * size)
		c.draw_rect(Rect2(-wide * 0.5, -38, wide, 76), Color(Hud.INK, 0.75 * a))
		c.draw_rect(Rect2(-wide * 0.5, -38, wide, 76), Color(Hud.EMBER, a), false, 5.0)
		c.draw_string(hud.title, Vector2(-wide * 0.5 + 22, 19), stamp["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, 54, Color(Hud.EMBER, a))
		c.draw_set_transform(Vector2.ZERO)

## a small arrowhead over the goal with the metres; at the edge of the window when it is out of sight
func _marker(hud) -> void:
	var to = target()
	if to == null or g.in_room or busy:
		return
	var from: Vector3 = g.fly.body.position if g.fly.flying else g.player.position
	var d: float = from.distance_to(to)
	if d < 7.0:
		return
	var p: Vector3 = to + Vector3(0, 0.0 if on == "rings" else 2.9, 0)
	var s: Vector2 = g.cam.unproject_position(p) / Hud.BIG
	var mid := c.size * 0.5
	if g.cam.is_position_behind(p):
		s = mid + (mid - s).normalized() * c.size.x
	var lim := Rect2(Vector2(90, 170), c.size - Vector2(180, 340))
	var off := not lim.has_point(s)
	if off:
		var v := s - mid
		var k := minf(lim.size.x * 0.5 / maxf(absf(v.x), 1.0), lim.size.y * 0.5 / maxf(absf(v.y), 1.0))
		s = lim.get_center() + v * k
	var dir := (s - mid).normalized() if off else Vector2.DOWN
	var n := dir.orthogonal()
	var pts := PackedVector2Array([s + dir * 16.0, s + n * 11.0 - dir * 5.0, s - n * 11.0 - dir * 5.0])
	c.draw_colored_polygon(pts, Hud.EMBER)
	pts.append(pts[0])
	c.draw_polyline(pts, Hud.INK, 3.0, true)
	var txt := "%d m" % int(d)
	_put(hud.text, txt, s + Vector2(-_w(hud.text, txt, 28) * 0.5, -16.0) - dir * 10.0, 28, Hud.PAPER)

func _card(hud) -> void:
	var q: Dictionary = INFO[shown]
	var a := card_a
	var said: Array = q["ask"] if times(shown) == 0 else [q["again"]]
	var w := _w(hud.title, q["title"], 66)
	for s in said:
		w = maxf(w, _w(hud.text, s, 32))
	w += 72.0
	var h := 196.0 + 40.0 * said.size()
	var o := Vector2(c.size.x * 0.5 - w * 0.5, c.size.y - h - 70.0)
	Hud.stroke(c, Rect2(o, Vector2(w, h)), Color(Hud.INK, 0.93 * a), 49, maxf(1.0 - pow(1.0 - clampf(card_t / 0.35, 0.0, 1.0), 3.0), 0.05))
	var x := o.x + 36.0
	_put(hud.text, q["who"], Vector2(x, o.y + 38), 28, Color(Hud.EMBER, a))
	_put(hud.title, q["title"], Vector2(x, o.y + 96), 66, Color(Hud.PAPER, a))
	for k in said.size():
		_put(hud.text, said[k], Vector2(x, o.y + 136 + 40 * k), 32, Color(Hud.PAPER, a))
	var y := o.y + h - 52.0
	g.ui._key_on(c, "E", Vector2(x, y), a)
	_put(hud.text, "Take it", Vector2(x + g.ui._key_w("E") + 14.0, y + 27), 30, Color(Hud.PAPER, a))
	var best = g.play.data["times"].get(shown)
	var pay: String = q["pay"] + ("    Best %.1f s" % best if best is float or best is int else "")
	_put(hud.text, pay, Vector2(x + g.ui._key_w("E") + 136.0, y + 27), 30, Color(Hud.EMBER, a))
