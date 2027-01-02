extends Node3D
## The Coat-cutter in the street, the cut to the side view, and the picture of the fight (contract city_villains_v1, first slice).
## duel_rules.gd decides everything that happens; fight2d/stage.gd draws it in 2D, like the Matron fight.
## The first version, with the city's 3D bodies, is kept in old/duel_3d_v1.gd.txt.
const Rules := preload("res://living/duel_rules.gd")
const Puppet := preload("res://living/puppet.gd")
const Outfit := preload("res://living/outfit.gd")
const Mats := preload("res://living/mats.gd")
const Stage2D := preload("res://living/fight2d/stage.gd")
## the fight place: middle, the way the fight runs, the way to the camera
const PLACE := {"at": Vector3(-21.558, 0, 142.014), "along": Vector3(0.99027, 0, 0.13917), "out": Vector3(-0.13917, 0, 0.99027)}
const NEAR := 7.0
const FAR := 10.0
const TOUCH := 2.6
const LINE := "\"Warm coat. Take the battery out, or I cut it out.\""
const KEYS := "A D Move    J Attack, hold: heavy    K Guard    Shift Step    Ctrl Caught power"

var g                                 # living_city
var rules
var stage
var foe                               # the Coat-cutter as a city person, waiting in the street
var active := false                   # the side view is on
var loud := false
var busy := false                     # a cut is running
var beaten := false                   # the street is free until he comes back from the next floor
var spared := 0
var out := false                      # the Coat-cutter has stepped out
var home := Vector3.ZERO              # where they wait in the street
var at := Vector3.ZERO                # where they stand now, street view
var yaw := 0.0
var walk := 0.0                       # walking speed in the street view
var phase := 0.0
var shown := ""
var hold := 0                         # frames the picture stands still after a contact
var press := {}
var late := 0                         # an attack pressed a little too early is kept for a moment
var after := 0
var before := Vector2.ZERO
var steps := {"h": 0.0, "f": 0.0}
var later: Array = []                 # sounds that follow: [ticks, name, db, pitch]
var auto = null                       # scripted keys for checks
var door_home: Dictionary
var ui: CanvasLayer
var bars := {}
var line: Label
var hidden: Array = []                # living_city skips the shadows of these

func setup(game) -> void:
	g = game
	door_home = g.door_now
	foe = Puppet.new()
	add_child(foe)
	foe.setup(_cutter_body(), g.toon)
	foe.breath = 1.0
	stage = Stage2D.new()
	g.add_child(stage)
	stage.setup()
	stage.fell.connect(func(): g.sound.play("battery", -5.0))
	home = g.player.clear_spot(PLACE.at - PLACE.out * 2.6 + Vector3(0, 0.15, 0))
	at = home
	yaw = atan2(PLACE.out.x, PLACE.out.z)
	_ui()
	foe.pose(0.0, "Idle_FoldArms", 0.0)
	g._log({"stage": "duel_ready", "at": [snappedf(at.x, 0.1), snappedf(at.z, 0.1)], "clips": Puppet.clips.size()})

static func _cutter_body() -> ArrayMesh:
	return Outfit._build(false, {"coat": Color(0.34, 0.27, 0.24), "pants": Color(0.20, 0.20, 0.25), "acc": Color(0.66, 0.24, 0.14), "hat": "hood",
		"hem": 0.62, "bag": "satchel", "skin": Color(0.72, 0.50, 0.38), "hair": Color(0.10, 0.09, 0.14), "boot": Color(0.16, 0.13, 0.13),
		"glove": Color(0.15, 0.12, 0.12), "puff": 0.8, "hero": false, "cloth": Mats.CANVAS})

func _ui() -> void:
	ui = CanvasLayer.new()
	ui.visible = false
	g.add_child(ui)
	for k in ["h", "p", "f", "b"]:
		var back := ColorRect.new()
		back.color = Color(0.02, 0.03, 0.07, 0.72)
		ui.add_child(back)
		var fill := ColorRect.new()
		fill.color = {"h": Color(0.78, 0.86, 0.95), "p": Color(0.95, 0.56, 0.20), "f": Color(0.74, 0.34, 0.24), "b": Color(0.95, 0.56, 0.20)}[k]
		back.add_child(fill)
		bars[k] = [back, fill, 1.0]
	line = g._label(28)
	g.prompt.get_parent().add_child(line)

# ================================================================= in the street, before the fight
## returns true while it owns the prompt under the hero
func street_tick(dt: float) -> void:
	if beaten or busy or active:
		return
	var p: Vector3 = g.player.position
	var d := Vector2(p.x - at.x, p.z - at.z).length()
	var on_foot: bool = not g.in_room and not g.fly.flying and not g.fly.busy and not g.story.early()
	walk = 0.0
	if on_foot and d < NEAR and not out:
		out = true
		g._log({"stage": "duel", "kind": "steps_out"})
		g.sound.play("cut", -12.0)
	elif out and (not on_foot or d > FAR):
		out = false
		g._log({"stage": "duel", "kind": "walked_away"})
	var goal: Vector3 = at
	if out:
		var to := Vector3(p.x - home.x, 0, p.z - home.z)
		goal = home + to.limit_length(1.5)
	else:
		goal = home
	var mv := Vector3(goal.x - at.x, 0, goal.z - at.z)
	if mv.length() > 0.12 and not (out and d < 2.9):
		var go := mv.normalized() * minf(1.3 * dt, mv.length())
		if g.player._free_at(Vector3(at.x + go.x, 0.1, at.z + go.z)) or not out:
			at += go
			walk = 1.3
	var face := yaw
	if out:
		face = atan2(p.x - at.x, p.z - at.z)
	elif walk > 0.0:
		face = atan2(mv.x, mv.z)
	else:
		face = atan2(PLACE.out.x, PLACE.out.z)
	yaw = lerp_angle(yaw, face, minf(dt * 6.0, 1.0))
	foe.visible = Vector2(g.look.x - at.x, g.look.z - at.z).length() < 45.0
	if foe.visible:
		foe.position = Vector3(at.x, g.city.ground_y(at), at.z)
		foe.rotation = Vector3(0, yaw, 0)
		phase += dt
		if walk > 0.0:
			_show("walk", 0.2)
			foe.pose(dt, "Walk", fposmod(phase * 1.3 / 0.94, 1.33))
		elif out:
			_show("stance", 0.35)
			foe.pose(dt, "Sword_Idle", fposmod(phase, 1.66))
		else:
			_show("fold", 0.4)
			foe.pose(dt, "Idle_FoldArms", fposmod(phase, 2.5))
	for n in g.mgr.npcs:               # people walk round them
		var rel: Vector3 = n.position - at
		rel.y = 0.0
		if n.visible and rel.length() < 0.6:
			n.position = g.city.nav_point(n.position + (rel.normalized() if rel.length() > 0.01 else Vector3.RIGHT) * 1.5 * dt)
	if out and on_foot and g.player.act == "" and (d < TOUCH or (press.get("attack_press", false) and d < NEAR)):
		if _car_near() == "":
			start()
	press.clear()

func _show(what: String, secs: float) -> void:
	if shown != what:
		shown = what
		foe.change(secs)

## S4: a skiff that lands or stands on the spot
func _car_near() -> String:
	for c in g.traffic.cars:
		if Vector2(c.pos.x - PLACE.at.x, c.pos.z - PLACE.at.z).length() < 9.0 and (c.state == "parked" or g.traffic.alt(c) < 3.2):
			return "skiff"
	var b: Vector3 = g.fly.body.position
	if Vector2(b.x - PLACE.at.x, b.z - PLACE.at.z).length() < 9.0 and b.y < 4.0:
		return "own car"
	return ""

func street_frame() -> void:
	line.text = ""
	if active or busy or beaten or not out or g.in_room or g.fly.flying:
		return
	line.text = LINE if _car_near() == "" else "The Coat-cutter waits for the skiff to leave"
	line.reset_size()
	var vs := get_viewport().get_visible_rect().size
	var s: Vector2 = g.cam.unproject_position(at + Vector3(0, 2.15, 0)) - Vector2(line.size.x * 0.5, line.size.y)
	if g.prompt.text != "" and Rect2(s, line.size).grow(30.0).intersects(Rect2(g.prompt.position, g.prompt.size).grow(30.0)):
		s.y = g.prompt.position.y - line.size.y - 60.0      # never under a key prompt
	line.position = s.clamp(Vector2(26, 70), vs - line.size - Vector2(26, 26))

# ================================================================= in and out
## The picture is cut along a slant and its halves slide apart; change() swaps what is behind.
func _cut(change: Callable) -> void:
	var tex: ImageTexture = null
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image()
		if im != null and not im.is_empty():
			tex = ImageTexture.create_from_image(im)
	g.sound.play("cut", -4.0)
	if tex == null:
		change.call()
		return
	var s := get_viewport().get_visible_rect().size
	var k := Vector2(tex.get_size()) / s
	var a := Vector2(0, s.y * 0.70)
	var b := Vector2(s.x, s.y * 0.30)
	var cl := CanvasLayer.new()
	cl.layer = 15
	add_child(cl)
	var halves := []
	for pts in [PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0), b, a]), PackedVector2Array([a, b, s, Vector2(0, s.y)])]:
		var p := Polygon2D.new()
		var uv := PackedVector2Array()
		for q in pts:
			uv.append(q * k)
		p.polygon = pts
		p.texture = tex
		p.uv = uv
		cl.add_child(p)
		halves.append(p)
	change.call()
	for i in 4:                         # the new view needs a few frames to load its paint
		await get_tree().process_frame
	var t := 0.0
	while t < 1.0:
		await get_tree().process_frame
		t = minf(t + get_process_delta_time() / 0.42, 1.0)
		var u := t * t * (3.0 - 2.0 * t)
		halves[0].position = Vector2(-0.12 * s.x, -s.y * 0.75) * u
		halves[1].position = Vector2(0.12 * s.x, s.y * 0.75) * u
	cl.queue_free()

func start() -> void:
	if busy or active:
		return
	busy = true
	g.player.vel = Vector3.ZERO
	g.prompt.text = ""
	line.text = ""
	g._log({"stage": "duel", "kind": "start"})
	await _cut(_view_fight)
	busy = false

func _view_fight() -> void:
	rules = Rules.new(randi() if not g.args.has("seed") else int(g.args["seed"]))
	active = true
	loud = true
	rules.first["slash"] = not g.play.data["taught"].has("f_slash")
	later.clear()
	after = 0
	hold = 0
	late = 0
	press.clear()
	foe.visible = false
	g.snow_rect.visible = false
	g.hint.text = KEYS
	g.prompt.text = ""
	g.fly.finder.visible = false
	stage.begin(rules)
	get_viewport().disable_3d = true     # the street behind the picture is not drawn
	ui.visible = true
	before = Vector2(rules.hero.x, rules.foe.x)
	for k in bars:
		bars[k][2] = 1.0 if not k in ["p", "b"] else 0.0
	g.mgr.danger(PLACE.at, 14.0)
	frame(0.0)

## where the 3D Moth waits meanwhile
func moth_spot() -> Vector3:
	return g.player.position + Vector3(0.6, 2.1, 0)

func _leave_fight() -> void:
	active = false
	g.sound.hush = 0.0
	loud = false
	ui.visible = false
	get_viewport().disable_3d = false
	stage.end()
	g.snow_rect.visible = true
	g.hint.text = g.HINT
	at = home
	out = false
	shown = ""
	foe.visible = not beaten

func _won() -> void:
	busy = true
	beaten = true
	spared += 1
	g._log({"stage": "duel", "kind": "group_beaten", "spared": spared})
	await _cut(_leave_fight)
	busy = false

## S14: no Arise in the city. He wakes at home, an hour later.
func _lost() -> void:
	busy = true
	loud = false
	await g.fly._fade_to(1.0, 0.9)
	_leave_fight()
	g.fly._view_street(g.player.clear_spot(Vector3(door_home["pos"].x, 0.15, door_home["pos"].y)))
	g.mgr.hour = fposmod(g.mgr.hour + 1.0, 24.0)
	g._enter(door_home)
	g._log({"stage": "duel", "kind": "woke_at_home", "hour": snappedf(g.mgr.hour, 0.1)})
	await get_tree().create_timer(0.5).timeout
	await g.fly._fade_to(0.0, 1.0)
	busy = false

# ================================================================= keys
func key(ev: InputEvent) -> bool:
	var k := ""
	for q in [["attack", "attack_press"], ["guard", "guard_press"], ["run", "step"], ["power", "power"]]:
		if g.keys.hit(ev, q[0]):
			k = q[1]
	if k == "":
		return false
	press[k] = true
	return active

func _input_state() -> Dictionary:
	if auto != null:
		return auto
	var x: float = g.keys.move().x
	return {"dir": int(signf(x)) if absf(x) > 0.2 else 0, "attack": g.keys.held("attack"), "guard": g.keys.held("guard"), "attack_press": press.get("attack_press", false),
		"guard_press": press.get("guard_press", false), "step": press.get("step", false), "power": press.get("power", false)}

# ================================================================= one tick of the fight
func tick(dt: float) -> void:
	if busy and after == 0:
		return                          # the picture is still opening
	if hold > 0:
		hold -= 1
		return
	var i := _input_state()
	if rules.over != "":
		i = {"dir": 0, "attack": false, "guard": false, "attack_press": false, "guard_press": false, "step": false, "power": false}
	elif i.attack_press and not i.get("power", false) and rules.hero.state in ["step", "hurt", "rocked"]:
		late = 12
	elif late > 0:
		late -= 1
		if not rules.hero.state in ["step", "hurt", "rocked"]:
			i = i.duplicate()
			i.attack_press = true
			late = 0
	press.clear()
	rules.tick(i)
	for e in rules.events:
		_event(e)
	_ends()
	stage.tick(rules, after)
	_sounds()

func _event(e: Dictionary) -> void:
	var s = g.sound
	var log := {"stage": "duel", "gap": snappedf(rules.gap(), 0.01)}
	log.merge(e)
	g._log(log)
	stage.event(e, rules)
	match e.kind:
		"swing":
			s.play("heavy" if e.move in ["heavy", "light3"] else "swing", -7.0)
		"foe_swing":
			if e.move != "snatch":
				s.play("windup", -4.0 if e.move != "cold" else -8.0, 0.05, 1.0 if e.move != "cold" else 0.6)
				_first(e.move)
		"tell":
			s.play("warning", -5.0, 0.02)
			_first(e.move)
		"step":
			s.play("slide", -12.0)
		"hit":
			s.play("body", -3.0 if e.who == "hero" or e.move in ["heavy", "light3"] else -6.0)
			hold = 9 if e.move in ["heavy", "light3", "snatch"] else 4
		"deflect":
			s.play("deflect", -2.0 + mini(e.streak, 3), 0.02, 0.94 + 0.10 * mini(e.streak, 4))
			hold = 7
		"guarded":
			s.play("block" if e.move != "heavy" else "broken", -4.0, 0.05, 1.15)
			hold = 4 if e.move != "heavy" else 7
		"turned":
			s.play("deflect", 0.0, 0.02, 0.72)
			hold = 7
		"foe_broken":
			s.play("broken", 0.0, 0.0, 0.85)
			s.play("fall", -6.0)
			hold = 14
		"finish":
			s.play("body", 2.0, 0.0, 0.8)
			s.play("broken", -2.0, 0.0, 0.7)
			hold = 18
		"block":
			s.play("block", -4.0)
			hold = 2
		"broken":
			s.play("broken", -3.0)
		"caught":
			hold = 8
			for k in 3:
				later.append([2 + 6 * k, "block", -9.0, 1.5 + 0.25 * k])
		"return":
			for k in 3:
				later.append([2 + 3 * k, "block", -12.0, 2.0 - 0.25 * k])
			later.append([8, "blade", -4.0, 1.25])
		"return_hit":
			hold = 7
		"no_power":
			s.play("block", -14.0, 0.0, 0.7)
		"numb":
			s.play("broken", -12.0, 0.0, 0.7)
		"scramble":
			s.play("slide", -12.0)
		"won":
			hold = maxi(hold, 7)
			loud = false
		"lost":
			s.play("fall", -3.0)
			loud = false

## The first time he meets a blow his own body shows the answer (stage.gd); no words in a fight.
func _first(move: String) -> void:
	var id := "f_" + move
	if g.play.data["taught"].has(id) or not move in ["slash", "snatch", "cold"]:
		return
	g.play.data["taught"].append(id)
	g.play.touch()
	stage.lesson = move
	stage.lesson_t = 0.0

func _ends() -> void:
	if rules.over == "":
		return
	after += 1
	if rules.over == "won":
		var fo: Dictionary = rules.foe
		if after == 16:
			stage.drop_battery()
		if after > 92:
			fo.face = 1
			var v := minf((after - 92) * 0.006, 0.105)
			fo.x += v
			fo.run = v * 60.0
		if after == 200 and not busy:
			_won()
	elif after == 110 and not busy:
		_lost()

## steps and blades: the sounds that belong to the picture, not to a rule event
func _sounds() -> void:
	var h: Dictionary = rules.hero
	var f: Dictionary = rules.foe
	for q in later:
		q[0] -= 1
		if q[0] == 0:
			g.sound.play(q[1], q[2], 0.0, q[3])
	later = later.filter(func(q): return q[0] > 0)
	# all sound stops just before a Cold Cut falls
	g.sound.hush = 1.0 if f.state == "attack" and f.move == "cold" and f.t > rules.foe_at() - 14 and f.t < rules.foe_at() - 3 else 0.0
	if f.state == "attack" and f.move != "snatch" and f.t == rules.foe_at() - 7:
		g.sound.play("blade", -3.0)
	if f.state == "attack" and f.move == "snatch" and f.t == 14:
		g.sound.play("heavy", -5.0)
	for w in [["h", h.x - before.x], ["f", f.x - before.y]]:
		steps[w[0]] += absf(w[1])
		if steps[w[0]] > 0.72:
			steps[w[0]] = 0.0
			g.sound.step(false, w[0] == "h")      # they stand on snow
	before = Vector2(h.x, f.x)

# ================================================================= the picture, every drawn frame
func frame(dt: float) -> void:
	stage.frame(dt if hold == 0 else dt * 0.35, rules)
	_bars(dt)

func _bars(dt: float) -> void:
	var vs := get_viewport().get_visible_rect().size
	var want := {"h": rules.hero.hp / 100.0, "p": rules.hero.post / 100.0, "f": rules.foe.hp / Rules.FOE_HP, "b": 1.0 - rules.foe.bal / 100.0}
	var box := {"h": Rect2(40, vs.y - 74, 460, 14), "p": Rect2(40, vs.y - 52, 460, 7), "f": Rect2(vs.x - 340, vs.y - 74, 300, 14), "b": Rect2(vs.x - 340, vs.y - 52, 300, 7)}
	for k in bars:
		var b: Array = bars[k]
		b[2] = lerpf(b[2], want[k], 1.0 - exp(-dt * 12.0))
		b[0].position = box[k].position
		b[0].size = box[k].size
		b[1].position = Vector2(2, 2)
		b[1].size = Vector2((box[k].size.x - 4.0) * b[2], box[k].size.y - 4.0)
