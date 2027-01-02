extends Node3D
## Reasons to look around: memory shards, small things that happen in the street, paints for the car. Contract: contracts/roam_v1.md
const Hud := preload("res://living/heat_hud.gd")
const Puppet := preload("res://living/puppet.gd")
const Outfit := preload("res://living/outfit.gd")
const SPOTS := "res://living/shards.json"
const SHARD_HEAT := 75
const MOMENT_HEAT := 30
const GET_FOOT := 1.5
const GET_CAR := 5.0
const PUSH := 1.5                   # m/s more booster speed for every third shard
const PAINTS := [["Snow white", Color(0.86, 0.84, 0.80), 0], ["Ember", Color(0.84, 0.34, 0.12), 150], ["Deep bay", Color(0.10, 0.34, 0.46), 150],
	["Neon pink", Color(0.80, 0.22, 0.52), 300], ["Night", Color(0.13, 0.14, 0.24), 300], ["Old gold", Color(0.80, 0.58, 0.16), 600]]
## first draft, one after another in the order they are found
const LINES := ["She drew rockets on this wall. I held the lamp.", "\"Count the lights with me.\" There were hundreds then.", "We shared one pair of gloves. She always took the left.",
	"The night the first heater went out, she laughed.", "\"If we get lost, go up. You can see home from up.\"", "She fixed our radiator with a spoon.",
	"She stopped sleeping when the lights began to go.", "\"Somebody is taking them. Listen.\" I heard nothing.", "She taught Moth to say my name. It says \"cold\".",
	"Her boots by the door, still wet.", "A map with six crosses. One for each district.", "\"They don't go out. They are put out.\"",
	"She hid her radio where only I would look.", "I told her to let it go. I was so tired.", "The last evening. She let me win at cards.",
	"She looked at the tower the way others look at the sea.", "A light on the first step of the tower. Then none.", "\"Don't follow me.\" So that is where I am going."]
const KINDS := ["battery", "person", "parcel"]

var g                               # living_city
var shards: Array = []              # {id, pos, node, got}
var shard_mat: StandardMaterial3D
var halo_mat: StandardMaterial3D
var burst: CPUParticles3D
var kind := ""                      # the street moment that is there now
var at := Vector3.ZERO
var stage := 0                      # parcel: 1 = carried
var wait := 50.0
var last := -1
var person                          # a puppet for moments
var pose_t := 0.0
var clip := ""
var up := 0.0                       # seconds since the person was helped
var box: MeshInstance3D
var card := false                   # the paint card
var card_a := 0.0
var pick := 0
var layer: CanvasLayer
var c: Control
var rng := RandomNumberGenerator.new()

func setup(game) -> void:
	g = game
	rng.randomize()
	var js = JSON.parse_string(FileAccess.get_file_as_string(SPOTS))
	shard_mat = _flat(Color(0.75, 1.7, 2.1))
	halo_mat = _flat(Color(0.20, 0.55, 0.75))
	halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	halo_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var gr := Gradient.new()
	gr.set_color(0, Color.WHITE)
	gr.set_color(1, Color.BLACK)
	var tx := GradientTexture2D.new()
	tx.gradient = gr
	tx.fill = GradientTexture2D.FILL_RADIAL
	tx.fill_from = Vector2(0.5, 0.5)
	tx.fill_to = Vector2(1.0, 0.5)
	halo_mat.albedo_texture = tx
	var gem := _gem()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 3.0
	for s in js if js is Array else []:
		var n := Node3D.new()
		n.position = Vector3(s["x"], s["y"], s["z"])
		add_child(n)
		for part in [[gem, shard_mat], [q, halo_mat]]:
			var mi := MeshInstance3D.new()
			mi.mesh = part[0]
			mi.material_override = part[1]
			n.add_child(mi)
		var big := 1.3 if s["y"] < 3.0 else 2.6            # those for the car are seen from far
		n.scale = Vector3.ONE * big
		shards.append({"id": s["id"], "pos": n.position, "node": n, "got": g.play.data["shards"].has(s["id"])})
	burst = g.fly._burst(36, 0.9, 1.5, 5.0, 0.10, Color(0.7, 1.5, 1.9))
	person = Puppet.new()
	add_child(person)
	person.setup(Outfit.person(false, 2, 1, 1), g.toon)
	person.breath = 1.0
	person.visible = false
	box = MeshInstance3D.new()
	add_child(box)
	box.visible = false
	layer = CanvasLayer.new()
	layer.layer = 4
	add_child(layer)
	c = Control.new()
	c.scale = Vector2.ONE * Hud.BIG
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(_draw)
	layer.add_child(c)
	restart(false)
	g._log({"stage": "roam", "shards": shards.size(), "found": count(), "paint": g.play.data["paint"]})

func _flat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	return m

## a splinter of ice: two thin pyramids
func _gem() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring := []
	for k in 4:
		ring.append(Vector3(cos(TAU * k / 4.0) * 0.17, 0.06, sin(TAU * k / 4.0) * 0.11))
	for k in 4:
		for tip in [Vector3(0.03, 0.46, 0), Vector3(-0.02, -0.40, 0)]:
			for v in [ring[k], tip, ring[(k + 1) % 4]]:
				st.add_vertex(v)
	var m := st.commit()
	shard_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

## a new game, or the start: everything as the save says
func restart(clear := true) -> void:
	stop()
	for s in shards:
		s["got"] = not clear and g.play.data["shards"].has(s["id"])
	_boosters()
	_paint(g.play.data["paint"])

func stop() -> void:
	kind = ""
	stage = 0
	card = false
	wait = 50.0
	person.visible = false
	box.visible = false

func count() -> int:
	return shards.filter(func(s): return s["got"]).size()

func _boosters() -> void:
	g.fly.extra_v = PUSH * (count() / 3)

# ================================================================= shards
func _shards() -> void:
	var air: bool = g.fly.flying
	var p: Vector3 = g.fly.body.position + Vector3(0, 0.7, 0) if air else g.player.position + Vector3(0, 1.0, 0)
	var r := GET_CAR if air else GET_FOOT
	for s in shards:
		if s["got"] or p.distance_to(s["pos"]) > r:
			continue
		s["got"] = true
		g.play.data["shards"].append(s["id"])
		var n := count()
		burst.position = s["pos"]
		burst.restart()
		g.sound.play("deflect", -12.0, 0.02, 1.4)
		g.play.award(SHARD_HEAT, "shard", s["pos"])
		g.ui.say("", LINES[(n - 1) % LINES.size()])
		if n % 3 == 0:
			_boosters()
			g.play.hud.say("Stronger boosters", "%d of %d shards" % [n, shards.size()])
		else:
			g.play.hud.say("Memory shard", "%d of %d" % [n, shards.size()])

# ================================================================= street moments
func quiet() -> bool:
	return not g.duel.out and _roams()

func _roams() -> bool:
	return not g.title and not g.in_room and not g.fly.flying and not g.fly.busy and not g.duel.active and not g.duel.busy and g.missions.on == "" and g.missions.offer == "" and not g.shots.on and not g.story.early()

## a place the hero can walk to and see, but does not see now
func _place(near: Vector3, r0: float, r1: float, hidden := true) -> Vector3:
	var back := CityWorld.cam_basis().z
	var view: Rect2 = g.get_viewport().get_visible_rect().grow(60.0)
	for t in 40:
		var q := near + Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU) * rng.randf_range(r0, r1)
		q.y = 0.15
		if not g.player._free_at(q) or g.city.on_road(q) or _e_taken(q):
			continue
		var nv: Vector3 = g.city.nav_point(q)
		if Vector2(nv.x - q.x, nv.z - q.z).length() > 0.3 or not g.city.reachable(nv):
			continue
		if hidden and view.has_point(g.cam.unproject_position(q)):
			continue
		var a := q + Vector3(0, 0.9, 0)
		if get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, a + back * 120.0, 3)).is_empty():
			return Vector3(q.x, g.city.ground_y(q), q.z)
	return Vector3.INF

## E already means something here: a mission, a door, a heater
func _e_taken(q: Vector3) -> bool:
	var f := Vector2(q.x, q.z)
	for id in g.missions.people:
		var p: Vector3 = g.missions.people[id]["pos"]
		if f.distance_to(Vector2(p.x, p.z)) < 5.0:
			return true
	for h in g.heaters.list:
		if f.distance_to(Vector2(h["pos"].x, h["pos"].z)) < 4.0:
			return true
	for d in CityWorld.doors:
		if f.distance_to(d["pos"]) < 4.0:
			return true
	return false

func _start() -> void:
	var p := _place(g.player.position, 14.0, 30.0)
	if p == Vector3.INF:
		wait = 5.0
		return
	var k := rng.randi() % KINDS.size()
	if k == last:
		k = (k + 1) % KINDS.size()
	begin(KINDS[k], p)

func begin(what: String, p: Vector3) -> void:
	last = KINDS.find(what)
	kind = what
	at = p
	stage = 0
	up = 0.0
	clip = ""
	box.visible = kind != "person"
	box.position = at
	if box.visible:
		var b = g.Veh.MB.new()
		if kind == "battery":
			b.code = g.Mats.code(g.Mats.MACHINE, 0.9)
			b.box(Vector3(0, 0.16, 0), Vector3(0.30, 0.30, 0.20), Color(0.72, 0.36, 0.15, 0.0), 0.02)
			b.box(Vector3(0, 0.34, 0), Vector3(0.20, 0.06, 0.12), Color(0.17, 0.16, 0.21, 0.0))
		else:
			b.code = g.Mats.code(g.Mats.CANVAS, 0.9)
			b.box(Vector3(0, 0.17, 0), Vector3(0.46, 0.32, 0.34), Color(0.62, 0.45, 0.28, 0.0), 0.02)
			b.box(Vector3(0, 0.17, 0), Vector3(0.08, 0.34, 0.36), Color(0.75, 0.22, 0.24, 0.0))
		box.mesh = b.mesh()
		box.material_override = g.toon
	person.visible = kind == "person"
	person.position = at
	g._log({"stage": "moment", "kind": kind, "what": "starts", "far": snappedf(at.distance_to(g.player.position), 0.1)})

func _end(helped: bool) -> void:
	g._log({"stage": "moment", "kind": kind, "what": "helped" if helped else "gone"})
	if helped:
		g.play.data["moments"] += 1
		g.sound.play("fire1", -8.0, 0.03)
		g.play.award(MOMENT_HEAT, "moment_" + kind, g.player.position + Vector3(0, 1.4, 0))
	wait = rng.randf_range(60.0, 120.0)

func can() -> bool:
	return kind != "" and quiet() and g.player.act == "" and not g.heaters.busy and (
		kind == "person" and up == 0.0 and g.player.position.distance_to(at) < 2.2
		or kind == "parcel" and (stage == 0 and g.player.position.distance_to(at) < 1.8 or stage == 1 and up == 0.0 and g.player.position.distance_to(person.position) < 2.2))

func words() -> String:
	return "E  Warm them up" if kind == "person" else ("E  Take the parcel" if stage == 0 else "E  Give the parcel")

func use() -> void:
	if not can():
		return
	if kind == "person":
		up = 0.01
		g.ui.say("", "\"I can feel my hands again. Thank you.\"")
		_end(true)
	elif stage == 0:
		var to := _place(at, 22.0, 34.0)
		if to == Vector3.INF:
			to = _place(at, 10.0, 34.0, false)
		if to == Vector3.INF:                    # nobody to be found: the finder's reward at once
			box.visible = false
			_end(true)
			kind = ""
			return
		stage = 1
		box.visible = false
		person.position = to
		person.visible = true
		clip = ""
		g.ui.say("Moth", "Somebody lost that. This way!")
		g.sound.play("snow", -6.0)
	else:
		up = 0.01
		g.ui.say("", "\"My parcel! I had given up on it.\"")
		_end(true)

func _moments(dt: float) -> void:
	if kind == "":
		if quiet():
			wait -= dt
			if wait <= 0.0:
				_start()
		return
	var spot: Vector3 = person.position if stage == 1 else at
	if kind == "battery" and quiet() and g.player.position.distance_to(at) < 1.3:
		box.visible = false
		_end(true)
		kind = ""
		return
	if up > 0.0:
		up += dt
	if g.player.position.distance_to(spot) > 60.0:
		if up == 0.0:
			_end(false)
		kind = ""
		stage = 0
		person.visible = false
		box.visible = false

## Moth leans to it when it is close
func guide(p: Vector3) -> Dictionary:
	var to := Vector3.INF
	var far := 34.0
	if stage == 1 and up == 0.0:
		to = person.position
		far = 80.0
	elif kind != "" and up == 0.0:
		to = at
	elif not g.fly.flying:
		for s in shards:
			if not s["got"] and s["pos"].y < 3.0 and p.distance_to(s["pos"]) < 26.0:
				to = s["pos"]
	if to == Vector3.INF or p.distance_to(to) > far:
		return {}
	var off := Vector3(to.x - p.x, 0, to.z - p.z)
	return {"dir": off.normalized(), "close": clampf(1.0 - off.length() / 40.0, 0.0, 1.0), "beat": 0.5 + 0.5 * sin(g.clock * 5.0)}

# ================================================================= paints
func own_car() -> bool:
	return g.fly.landed and _roams() and g.player.position.distance_to(g.fly.body.position) < 5.4

func _index(nm: String) -> int:
	for k in PAINTS.size():
		if PAINTS[k][0] == nm:
			return k
	return 0

func _paint(nm: String) -> void:
	g.fly.mesh.mesh = g.Veh.car_mesh(PAINTS[_index(nm)][1])

func has(k: int) -> bool:
	return PAINTS[k][2] == 0 or g.play.data["paints"].has(PAINTS[k][0])

func choose() -> void:
	var q: Array = PAINTS[pick]
	if not has(pick):
		if g.play.data["heat"] < q[2]:
			g.ui.say("", "Not enough Heat yet. %d more." % (q[2] - g.play.data["heat"]))
			g.sound.play("block", -14.0)
			return
		g.play.data["heat"] -= q[2]
		g.play.data["paints"].append(q[0])
		g.play.hud.heat = g.play.data["heat"]
		g.play.hud.shown = g.play.data["heat"]
		g.play.hud.seen = Hud.STAY
		g._log({"stage": "heat", "why": "paint", "plus": -q[2], "heat": g.play.data["heat"]})
	g.play.data["paint"] = q[0]
	g.play.touch()
	_paint(q[0])
	burst.position = g.fly.body.position + Vector3(0, 1.0, 0)
	burst.restart()
	g.sound.play("slide", -8.0)
	g._log({"stage": "paint", "paint": q[0]})

func _unhandled_key_input(ev: InputEvent) -> void:
	_key(ev)

func _unhandled_input(ev: InputEvent) -> void:      # mouse and controller
	if not ev is InputEventKey:
		_key(ev)

func _key(ev: InputEvent) -> void:
	if g == null or g.title or ev.is_echo():
		return
	var way := 0
	if card:
		way = int(g.keys.hit(ev, "right") or ev is InputEventJoypadButton and ev.pressed and ev.button_index == JOY_BUTTON_DPAD_RIGHT) - int(g.keys.hit(ev, "left") or ev is InputEventJoypadButton and ev.pressed and ev.button_index == JOY_BUTTON_DPAD_LEFT)
	if g.keys.hit(ev, "paint") and (card or own_car() and g.story.has_key()):
		card = not card
		pick = _index(g.play.data["paint"])
		get_viewport().set_input_as_handled()
	elif way != 0:
		pick = posmod(pick + way, PAINTS.size())
		get_viewport().set_input_as_handled()
	elif card and g.keys.hit(ev, "use"):
		choose()
		get_viewport().set_input_as_handled()

# ================================================================= steps and frames
func tick(dt: float) -> void:
	if g.in_room or g.duel.active or g.title:
		return
	_shards()
	_moments(dt)
	if card and not own_car():
		card = false

func frame(dt: float) -> void:
	var see: bool = not g.in_room and not g.duel.active and not g.story.early()
	for s in shards:
		var n: Node3D = s["node"]
		n.visible = see and not s["got"]
		if n.visible:
			n.position = s["pos"] + Vector3(0, 0.10 * sin(g.clock * 1.7 + s["pos"].x), 0)
			n.get_child(0).rotation.y = g.clock * 1.1
	if person.visible:
		pose_t += dt
		var off: Vector3 = g.player.position - person.position
		if off.length() < 8.0 or clip == "":
			person.rotation.y = lerp_angle(person.rotation.y, atan2(off.x, off.z), minf(dt * 4.0, 1.0))
		var want := "Idle"
		if kind == "person" and up == 0.0:
			want = "Crouch_Idle"
		if want != clip:
			clip = want
			person.change(0.5)
		var waves: bool = up > 0.3 and up < 4.0 or stage == 1 and up == 0.0
		person.raise_l = move_toward(person.raise_l, (0.85 + 0.15 * sin(pose_t * 7.0)) if waves else 0.0, dt * 4.0)
		person.twist = 0.05 * sin(pose_t * 21.0) if kind == "person" and up == 0.0 else 0.0
		if person.position.distance_to(g.look) < 45.0:
			person.pose(dt, clip, fposmod(pose_t, person.clips[clip]["len"]))
	if box.visible and kind == "battery":
		g.heaters.extra.append([at + Vector3(0, 0.5, 0), 0.35 + 0.15 * sin(g.clock * 2.5)])
	elif kind == "person" and up > 0.0:
		g.heaters.extra.append([at + Vector3(0, 1.0, 0.3), 0.7 * clampf(up, 0.0, 1.0)])
	card_a = move_toward(card_a, 1.0 if card else 0.0, dt * 5.0)
	layer.visible = not g.title and not g.shots.on
	c.visible = card_a > 0.0
	if c.visible:
		c.size = c.get_viewport_rect().size / Hud.BIG
		c.queue_redraw()

func _put(f: Font, s: String, p: Vector2, size: int, col: Color) -> void:
	c.draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, Color(Hud.INK, col.a * col.a))
	c.draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

func _draw() -> void:
	var a := card_a
	var hud = g.play.hud
	var w := 690.0
	var o := Vector2((c.size.x - w) * 0.5, c.size.y - 320.0)
	Hud.stroke(c, Rect2(o, Vector2(w, 250)), Color(Hud.INK, 0.93 * a), 53)
	_put(hud.title, PAINTS[pick][0], o + Vector2(34, 66), 56, Color(Hud.PAPER, a))
	for k in PAINTS.size():
		var r := Rect2(o + Vector2(36 + 104 * k, 92), Vector2(90, 62))
		Hud.stroke(c, r.grow(-3.0), Color(PAINTS[k][1], a * (1.0 if has(k) else 0.55)), 60 + k)
		if k == pick:
			c.draw_rect(r.grow(5.0), Color(Hud.EMBER, a), false, 4.0)
	var x := o.x + 36.0
	var y := o.y + 186.0
	for q in [["A", ""], ["D", "Choose"], ["E", "Put it on" if has(pick) else "Buy for %d Heat" % PAINTS[pick][2]], ["P", "Close"]]:
		x += g.ui._key_on(c, q[0], Vector2(x, y), a) + 8.0
		if q[1] != "":
			_put(hud.text, q[1], Vector2(x + 4, y + 27), 30, Color(Hud.PAPER, a))
			x += hud.text.get_string_size(q[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x + 30.0
