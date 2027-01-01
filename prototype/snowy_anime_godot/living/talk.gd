extends CanvasLayer
## People in the street notice what he does. Contract: contracts/street_talk_v1.md
## The rules are asked from the top; the first that is true and has people to say it wins (most special first).
const Hud := preload("res://living/heat_hud.gd")
const NEAR := 4.5
const GAP := 14.0
const SECS := 3.6
const LINES := {                    # first draft
	"just_lit": ["Is that... warm?", "You did that?", "Come here, come here, feel this!", "It works again!", "Don't touch it. Just stand."],
	"just_landed": ["Mind the snow, pilot!", "Nice car. Loud car.", "You could land softer."],
	"thief": ["The Coat-cutter is gone? Truly?", "I can wear my good coat again.", "You are the one who beat her.", "Somebody stood up to her. Finally."],
	"here_warm": ["My windows are not frozen any more.", "I slept all night. All of it.", "The children are out again.", "We cooked outside yesterday!", "Look. Water. Not ice."],
	"heard_warm": ["They say Rust Brooklyn is warm.", "When is it our turn?", "My sister moved to Rust Brooklyn. For the heaters.", "Is it true, about the lamps?"],
	"some_lit": ["One more heater is on. Did you see?", "Somebody is lighting them again.", "I walked past a warm wall today.", "It was warm for a whole street corner."],
	"helper": ["You helped my neighbour. Thank you.", "People talk about you. Good things.", "That's the kid with the moth."],
	"high": ["The water is rising. Can you smell it?", "From up there it must look pretty.", "My stairs start under the ice now."],
	"cold": ["Third heater this week. Dead.", "Keep moving. Don't sit down.", "My tea froze. In my hand.", "They don't break. Somebody takes the batteries.", "It was never this dark.", "Two coats. Still cold."],
}

var g                               # living_city
var c: Control
var who = null                      # the person who speaks
var last = null
var words := ""
var t := 0.0
var wait := 20.0
var decks := {}                     # kind -> lines not said yet
var lit_t := 1e9                    # seconds since a heater caught fire
var land_t := 1e9
var lit_n := -1
var was_down := true
var rng := RandomNumberGenerator.new()

func setup(game) -> void:
	g = game
	layer = 3
	rng.randomize()
	c = Control.new()
	c.scale = Vector2.ONE * Hud.BIG
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(_draw)
	add_child(c)

func stop() -> void:
	who = null
	words = ""
	wait = 20.0
	lit_t = 1e9
	land_t = 1e9
	lit_n = -1
	c.queue_redraw()

func quiet() -> bool:
	return not g.title and not g.menu.open and not g.duel.out and not g.heaters.busy and g.ui.idle() and g.ui.strip_t <= 0.0 and g.play.hud.banner["t"] >= 2.6 and g.roam._roams()

## what may be said here and now, the most special first
func kinds() -> Array:
	var out := []
	var n: int = g.heaters.lit_count()
	var here: String = CityWorld.area_at(g.player.position.x, g.player.position.z)
	if lit_t < 20.0:
		out.append("just_lit")
	if land_t < 12.0:
		out.append("just_landed")
	if n == 0:
		out.append("cold")
		return out
	var deeds := []
	if g.duel.beaten:
		deeds.append("thief")
	if g.play.data["moments"] >= 2:
		deeds.append("helper")
	var place := []
	if g.heaters.warm_t.has(here):
		place.append("here_warm")
	elif g.heaters.warm_t.has("rust_brooklyn"):
		place.append("heard_warm")
	elif g.heaters._count(here) > 0:
		place.append("some_lit")
	if here == "dead_queens_frozen_bay":
		place.append("high")
	# deeds and place take turns, or one of them would never be heard
	for a in [deeds, place]:
		if a.size() > 1 and rng.randf() < 0.5:
			a.reverse()
	out.append_array(deeds + place if rng.randf() < 0.5 else place + deeds)
	if not g.heaters.warm_t.has(here):
		out.append("cold")
	return out

func _next(kind: String) -> String:
	var d: Array = decks.get(kind, [])
	if d.is_empty():
		d = LINES[kind].duplicate()
		for k in range(d.size() - 1, 0, -1):
			var j := rng.randi() % (k + 1)
			var x = d[k]
			d[k] = d[j]
			d[j] = x
		if d.size() > 1 and d[-1] == words:
			d.push_front(d.pop_back())
	var s: String = d.pop_back()
	decks[kind] = d
	return s

func _seen(n) -> bool:
	return is_instance_valid(n) and n.visible and n.state in [g.Npc.S.IDLE, g.Npc.S.WALKING, g.Npc.S.SITTING, g.Npc.S.TALKING, g.Npc.S.STOP_WAIT] and not g.duel.hidden.has(n)

func _find():
	var best = null
	var d := NEAR
	var view: Rect2 = Rect2(Vector2.ZERO, g.get_viewport().get_visible_rect().size).grow(-120.0)
	for n in g.mgr.npcs:
		if n == last or not _seen(n):
			continue
		var far: float = n.position.distance_to(g.player.position)
		if far < d and view.has_point(g.cam.unproject_position(n.position + Vector3(0, 1.9, 0))):
			d = far
			best = n
	return best

func frame(dt: float) -> void:
	lit_t += dt
	land_t += dt
	var n: int = g.heaters.lit_count()
	if lit_n >= 0 and n > lit_n:
		lit_t = 0.0
		wait = minf(wait, 4.0)
	lit_n = n
	var down: bool = not g.fly.flying
	if down and not was_down:
		land_t = 0.0
		wait = minf(wait, 2.0)
	was_down = down
	if who != null:
		t += dt
		if t > SECS or not quiet() or not _seen(who) or who.position.distance_to(g.player.position) > 14.0:
			last = who if is_instance_valid(who) else null
			who = null
			wait = GAP * rng.randf_range(1.0, 1.8)
		c.queue_redraw()
		return
	wait = maxf(wait - dt, 0.0)
	if wait > 0.0 or not quiet():
		return
	var p = _find()
	if p == null:
		wait = 0.5
		return
	var k: String = kinds()[0]
	words = _next(k)
	who = p
	t = 0.0
	g._log({"stage": "talk", "kind": k, "id": p.id, "far": snappedf(p.position.distance_to(g.player.position), 0.1)})
	c.queue_redraw()

func box() -> Rect2:
	if who == null or not is_instance_valid(who):
		return Rect2()
	var f: Font = g.play.hud.text
	var w := f.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x + 28.0
	var vs := c.get_viewport_rect().size / Hud.BIG
	var s: Vector2 = g.cam.unproject_position(who.position + Vector3(0, 2.15, 0)) / Hud.BIG
	var r := Rect2(s - Vector2(w * 0.5, 40.0), Vector2(w, 36.0))
	var l: Label = g.prompt
	if l.text != "":
		var key := Rect2(l.position / Hud.BIG, l.size / Hud.BIG).grow(34.0)
		if key.intersects(r):
			r.position.y = key.position.y - r.size.y - 4.0
	r.position = r.position.clamp(Vector2(20, 20), vs - r.size - Vector2(20, 20))
	return r

func _draw() -> void:
	if who == null:
		return
	var a := smoothstep(0.0, 0.25, t) * (1.0 - smoothstep(SECS - 0.5, SECS, t))
	var r := box()
	Hud.stroke(c, r, Color(Hud.INK, 0.72 * a), 41, clampf(t / 0.2, 0.1, 1.0))
	c.draw_string(g.play.hud.text, r.position + Vector2(14, 27), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(Hud.PAPER, 0.94 * a))
