extends Node
## The first two minutes: the heater at home goes out, until the player roams freely. Contract: contracts/opening_v1.md
## A step is saved as soon as it is reached, so a game that is closed half way goes on from the last thing received.
enum {HOME, DARK, ROBBED, READY, FIRST, WARM, FREE}
const SHOP := "00_references/master_style_boys_workshop.jpg"
const RADIATOR := Vector2(0.650, 0.650)      # where the boy stands for it, in the picture
const BENCH := Vector2(0.565, 0.815)
const REACH := 0.085
const GOALS := {DARK: "Look at the radiator", ROBBED: "Take what you need", READY: "Go outside", FIRST: "Light the street heater"}
const PARTS := "res://living/fight2d/parts/"

var g
var on := false                    # false in checks and tests: everything is unlocked
var line: Array = []               # what happens next: [kind, ...]
var now = null
var wait := 0.0
var still := 0.0                   # seconds in this step
var cold := 0.0
var rm: ShaderMaterial
var moth: Node2D
var wings: Array = []
var moth_at := Vector2(0.44, 0.60)
var moth_up := 0.0                 # 0 = asleep on the bench
var goal_t := 0.0
var used := false                  # the E of this step was pressed

func setup(game) -> void:
	g = game
	on = g.args.has("story") or (g.play.keep and g._with_menu())
	rm = ShaderMaterial.new()
	rm.shader = preload("res://living/room.gdshader")
	# the workshop floor without the bench and the crate on it (city/rooms.json only knows a rough one)
	g.room_view.rooms[SHOP] = g.room_view.rooms.get(SHOP, {}).duplicate(true)
	g.room_view.rooms[SHOP].merge({"floor": [[0.605, 0.625], [0.685, 0.605], [0.965, 0.775], [0.925, 0.845], [0.765, 0.745], [0.635, 0.80], [0.635, 0.965], [0.41, 0.965], [0.585, 0.785]], "exit": [0.50, 0.93]}, true)
	moth = Node2D.new()
	for nm in ["moth_w2", "moth_body", "moth_w1"]:
		var s := Sprite2D.new()
		s.texture = load(PARTS + nm + ".png")
		if nm != "moth_body":
			s.offset = Vector2(-60, -66)
			s.position = Vector2(-14, -8)
			wings.append(s)
		moth.add_child(s)
	g.room_view.add_child(moth)
	g.room_view.move_child(moth, g.room_view.fade.get_index())
	g._log({"stage": "story", "on": on, "step": step()})

func step() -> int:
	return int(g.play.data["story"]) if on else FREE

## nothing dangerous and no place names yet
func early() -> bool:
	return step() < FREE

func has_key() -> bool:
	return step() >= FREE

func _to(n: int) -> void:
	g.play.data["story"] = n
	g.play.touch()
	still = 0.0
	used = false
	g._log({"stage": "story", "step": n})
	g.ui.set_goal(GOALS.get(n, ""))

## a game starts or goes on, at home
func begin() -> void:
	stop()
	still = 0.0
	used = false
	moth_up = 1.0 if step() >= DARK else 0.0
	cold = 1.0 if _dark() else 0.0
	moth_at = Vector2(0.44, 0.60)
	if step() == HOME:
		g.room_view.pos = Vector2(0.70, 0.67)
		g.room_last = g.room_view.pos
		g.ui.teach("walk", "WASD Walk")
	else:
		g.ui.set_goal(GOALS.get(step(), ""))

func stop() -> void:
	line.clear()
	now = null
	wait = 0.0
	goal_t = 0.0
	g.shots.stop()
	g.ui.clear()

## the workshop stays cold until the whole district is warm
func _dark() -> bool:
	return on and step() >= DARK and not g.heaters.warm_t.has("rust_brooklyn")

func _shop() -> bool:
	return g.in_room and g.room_view.room == SHOP

func no_key() -> void:
	if g.ui.idle():
		g.ui.say("", "No key yet.")

# ================================================================= E in the workshop
func _spot() -> Array:
	if not _shop() or g.room_view.busy or g.shots.on or used or not line.is_empty() or now != null:
		return []
	if step() == DARK and g.room_view.pos.distance_to(RADIATOR) < REACH:
		return ["E Look inside", RADIATOR]
	if step() == ROBBED and g.room_view.pos.distance_to(BENCH) < REACH:
		return ["E Take the striker and the radio", BENCH]
	return []

func _unhandled_key_input(ev: InputEvent) -> void:
	_key(ev)

func _unhandled_input(ev: InputEvent) -> void:      # mouse and controller
	if not ev is InputEventKey:
		_key(ev)

func _key(ev: InputEvent) -> void:
	if not on or g.title or step() >= READY or not _shop() or not g.keys.hit(ev, "use"):
		return
	get_viewport().set_input_as_handled()       # the door does not open before the boy has what he needs
	var s := _spot()
	if s.is_empty():
		var near = g.room_view.get_meta("near", null)
		if near != null and g.ui.idle() and line.is_empty() and now == null:
			g.ui.say("", "Too dark out there without Moth." if step() == HOME else "Not without something to light it.")
		return
	used = true
	if step() == DARK:
		line = [["shot", "slot"], ["say", "", "Cut clean. Somebody was in here."], ["say", "Moth", "Thief! Thief!"], ["step", ROBBED]]
	else:
		line = [["sound", "battery"], ["gift", "striker"], ["gift", "radio"], ["step", READY], ["say", "", "There's a heater right outside. Dead for weeks."]]

# ================================================================= each step
func frame(dt: float) -> void:
	_room(dt)
	if not on or g.title:
		return
	still += dt
	_run(dt)
	match step():
		HOME:
			if still > 4.5 and line.is_empty() and now == null and _shop():
				line = [["sound", "windup"], ["shot", "radiator"], ["step", DARK], ["wait", 0.9], ["say", "Moth", "Cold. Cold. Why cold?"],
					["say", "", "Great. I was getting too comfortable."]]
		READY:
			if not g.in_room:
				_to(FIRST)
				g.ui.teach("run", "Shift Run    Space Vault")
				if g.heaters.lit_count() == 0:
					line.append(["say", "Moth", "There! There! Dead one!"])
		FIRST:
			if g.heaters.lit_count() > 0 and not g.heaters.busy:
				_to(WARM)
		WARM:
			if not used and not g.in_room and not g.heaters.busy:
				used = true
				_neighbours()
				line = [["wait", 0.8], ["shot", "lit"], ["wait", 3.0], ["say", "Neighbour", "You got one lit? Nobody has lit one in weeks."], ["wait", 0.5],
					["shot", "city"], ["wait", 0.8], ["sound", "radio"], ["shot", "radio"],
					["talk", "Radio", "...if the lights come back on..."], ["talk", "Radio", "...don't..."],
					["say", "", "...That was her."], ["say", "Moth", "Up! See more from up!"], ["gift", "key"], ["step", FREE]]
		FREE:
			_goal(dt)

func _run(dt: float) -> void:
	if now != null:
		var busy := false
		match now[0]:
			"wait":
				wait -= dt
				busy = wait > 0.0
			"say", "gift":
				busy = not g.ui.idle()
			"shot":
				busy = g.shots.on and not (now[1] == "radio" and g.shots.t > 1.0)      # the voice speaks over it
		if busy:
			return
		now = null
	if line.is_empty() or g.fly.busy or (g.in_room and g.room_view.busy):
		return
	now = line.pop_front()
	match now[0]:
		"wait":
			wait = now[1]
		"say", "talk":
			g.ui.say(now[1], now[2])
		"gift":
			g.ui.gift(now[1])
		"sound":
			g.sound.play(now[1], -8.0, 0.0)
		"step":
			_to(now[1])
			if now[1] == FREE:
				g.ui.teach("car", "C Call your car    H All keys", 9.0)
		"shot":
			if not g.shots.play(now[1]) and now[1] == "city":
				g.play.hud.say("Floor 1", "The Frozen City")

## two people nearby come to the first warm heater
func _neighbours() -> void:
	var spots: Array = g.heaters.warm_spots.filter(func(w): return w["who"] == null)
	var near: Array = g.mgr.npcs.filter(func(n): return n.visible and n.state in [g.Npc.S.IDLE, g.Npc.S.WALKING] and not g.duel.hidden.has(n))
	near.sort_custom(func(a, b): return a.position.distance_squared_to(g.player.position) < b.position.distance_squared_to(g.player.position))
	for k in mini(mini(spots.size(), near.size()), 2):
		near[k]._release_all()
		near[k].go_to(spots[k]["pos"], "post")
		near[k].face_to = spots[k]["face"]
		spots[k]["who"] = near[k]
		spots[k]["left"] = 60.0

## after the opening: the district Moth points at
func _goal(dt: float) -> void:
	goal_t -= dt
	if goal_t > 0.0 or g.in_room or g.fly.flying or g.duel.active or g.missions.on != "":
		return
	goal_t = 1.0
	var h = g.heaters.goal
	if h == null or h["lit"]:
		if g.heaters.lit_count() == g.heaters.list.size():
			g.ui.set_goal("")
		return
	g.ui.set_goal("Light " + g.heaters.NAMES[h["area"]], "%d of 4" % g.heaters._count(h["area"]))

# ================================================================= how the workshop looks
func _room(dt: float) -> void:
	var v = g.room_view
	moth.visible = g.in_room and moth_up > 0.0
	if not g.in_room:
		g.rooms.frame(rm)
		g.ui.spot = {}
		return
	var shop := _shop()
	var want := 1.0 if shop and _dark() else 0.0
	cold = want if not shop or g.shots.on else move_toward(cold, want, dt / 1.5)
	g.rooms.frame(rm)
	v.pic.material = rm if shop or g.rooms.on else null
	v.who.modulate = Color.WHITE.lerp(Color(0.62, 0.74, 1.0), cold)
	if step() >= DARK:
		moth_up = move_toward(moth_up, 1.0, dt / 0.9)
	# Moth: behind the boy's shoulder, or over the thing that matters now
	var side := -0.045 if v.who.scale.x > 0.0 else 0.045
	var to: Vector2 = v.pos + Vector2(side, -0.34)
	if shop and not used and line.is_empty() and now == null:
		if step() == DARK:
			to = Vector2(0.60, 0.40)
		elif step() == ROBBED:
			to = Vector2(0.47, 0.50)
		elif step() == READY:
			to = Vector2(0.50, 0.72)
	to.y += 0.012 * sin(g.clock * 2.2)
	moth_at = moth_at.lerp(Vector2(0.44, 0.60).lerp(to, smoothstep(0.0, 1.0, moth_up)), 1.0 - exp(-dt * 3.0))
	var r: Rect2 = v._pic_rect()
	moth.position = r.position + moth_at * r.size
	moth.scale = Vector2.ONE * r.size.y / 1440.0 * 0.62 * (0.4 + 0.6 * moth_up) * Vector2(1.0 if moth_at.x <= to.x + 0.01 else -1.0, 1.0)
	var beat := floorf(g.clock * 12.0) / 12.0       # drawn on twos
	for k in wings.size():
		wings[k].rotation = 0.35 * sin(beat * 31.0) + (0.45 if k == 0 else 0.0)
	rm.set_shader_parameter("cold", cold)
	rm.set_shader_parameter("lamp", moth_at)
	rm.set_shader_parameter("lamp_on", moth_up * cold)
	var s := _spot()
	g.ui.spot = {} if s.is_empty() else {"text": s[0], "at": v.who.position + Vector2(0, -v.who.scale.y - 46.0)}
