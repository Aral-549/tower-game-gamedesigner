extends CanvasLayer
## The 2D picture of the street fight: the painted street, two cut-outs, Moth and falling snow.
## duel.gd calls begin(), event(), tick(), frame() and end(). It reads duel_rules.gd and never changes it.
const Cutout := preload("res://living/fight2d/cutout.gd")
const Poses := preload("res://living/fight2d/poses.gd")
const Rules := preload("res://living/duel_rules.gd")
const PPM := 300.0                    # stage units in a metre
const FOE_SIZE := 0.95
const PIC := 1.7                      # stage units in a pixel of street.jpg
const FEET := 1715.0                  # the line in street.jpg they stand on

var vp := SubViewport.new()
var rect := TextureRect.new()
var world := Node2D.new()
var street := Sprite2D.new()
var shadows := Node2D.new()
var dots := Node2D.new()              # sparks and thrown-up snow
var flakes := Node2D.new()
var moth := Node2D.new()
var battery := Sprite2D.new()
var hero
var foe
var fixed := Vector2i.ZERO            # checks draw their own 16:9 picture
var token := {"b": "", "c": ""}
var from := {"b": {}, "c": {}}
var age := {"b": 0.0, "c": 0.0}
var steps := {"b": 0.0, "c": 0.0}
var was := {"b": 0.0, "c": 0.0}
var turned := ""                      # which guard picture follows a contact
var blows := 0
var cam := Vector2.ZERO
var zoom := 0.62
var nudge := Vector2.ZERO
var punch := 0.0                      # the picture comes closer for a moment
var jolt := 0.0                       # the one who is hit shakes while the picture stands
var jolted = null
var trail := {"b": [], "c": []}       # where fist and blade were: one solid shape behind a blow
var smear := Node2D.new()
var contact := {"b": "", "c": ""}     # a blow that was just turned: its contact is shown while the picture stands, then the recoil
var sparks_due := 0
var stop := {"b": {}, "c": {}}        # a blow that met the other's weapon: {clip, f, t}; it bounces back instead of passing through
var meet_at := Vector2.ZERO           # where they met
var meet_arm := {"b": 99.0, "c": 99.0}   # ticks since this one's arm turned to meet a blow
const ARM_HOLD := 7.0
var clip_f := {"b": 0.0, "c": 0.0}
var age_trail := {"b": 99, "c": 99}
var bits: Array = []
var snow: Array = []
var bat_v := Vector2.ZERO
var n := 0
var caught_t := 999.0                # since a blow was caught
var click_t := 999.0                 # since the empty plates were tried
var lesson := ""                     # a blow he sees for the first time: his body gives the answer away
var lesson_t := 0.0

signal fell                           # the battery lies in the snow

func _init() -> void:
	layer = 0
	visible = false

func setup() -> void:
	vp.transparent_bg = false
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.texture = vp.get_texture()
	add_child(rect)
	vp.add_child(world)
	var im := Image.load_from_file("res://living/fight2d/street.jpg")
	im.generate_mipmaps()
	street.texture = ImageTexture.create_from_image(im)
	street.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	street.centered = false
	street.scale = Vector2(PIC, PIC)
	street.position = Vector2(-im.get_width() * 0.5, -FEET) * PIC
	world.add_child(street)
	shadows.draw.connect(_draw_shadows)
	world.add_child(shadows)
	foe = Cutout.new()
	world.add_child(foe)
	foe.setup("c", FOE_SIZE)
	hero = Cutout.new()
	world.add_child(hero)
	hero.setup("b", 1.0)
	Cutout.dress(battery, "c_battery")
	battery.scale = Vector2(0.5, 0.5)
	world.add_child(battery)
	for k in ["moth_w2", "moth_body", "moth_w1"]:
		var s := Sprite2D.new()
		Cutout.dress(s, k)
		s.name = k
		s.scale = Vector2(0.4, 0.4)
		s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		if k != "moth_body":
			s.position = Vector2(-4, -10)
		moth.add_child(s)
	world.add_child(moth)
	smear.draw.connect(_draw_smear)
	world.add_child(smear)
	dots.draw.connect(_draw_dots)
	world.add_child(dots)
	flakes.draw.connect(_draw_flakes)
	world.add_child(flakes)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 190:
		snow.append([Vector2(rng.randf_range(-1500, 1500), rng.randf_range(-1500, 500)), rng.randf_range(2.0, 5.5)])

func begin(rules) -> void:
	token = {"b": "", "c": ""}
	turned = ""
	bits.clear()
	nudge = Vector2.ZERO
	punch = 0.0
	jolt = 0.0
	trail = {"b": [], "c": []}
	contact = {"b": "", "c": ""}
	stop = {"b": {}, "c": {}}
	meet_arm = {"b": 99.0, "c": 99.0}
	battery.visible = false
	hero.cables = []
	caught_t = 999.0
	click_t = 999.0
	lesson = ""
	for w in [hero, foe]:
		w.numb = 0.0
		w.rime = 0.0
		w.cell = 0.0
		w.vein = 0.0
		w.unfold = 0.0
		w.plates = [0.0, 0.0, 0.0]
	hero.set_pose(Poses.pose("READY"))
	foe.set_pose(Poses.pose("C_FIGHT"))
	was = {"b": rules.hero.x, "c": rules.foe.x}
	moth.position = Vector2(rules.hero.x * PPM - 190.0, -560.0)
	visible = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	tick(rules, 0)
	for i in 30:
		hero.cloth()
		foe.cloth()
	frame(0.0, rules)

func end() -> void:
	visible = false
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED

# ================================================================= what the rules say, in pictures
func event(e: Dictionary, rules) -> void:
	var toward: float = rules.hero.face
	match e.kind:
		"hit":
			var hard: bool = e.move in ["heavy", "light3", "snatch"]
			if e.who == "foe":
				blows += 1
				token.c = ""
				nudge = Vector2(toward * (34.0 if hard else 18.0), 0)
				_strike(foe, 0.07 if hard else 0.03, 9.0 if hard else 5.0)
			else:
				token.b = ""
				nudge = Vector2(-toward * (36.0 if hard else 24.0), 0)
				_strike(hero, 0.07 if hard else 0.05, 9.0)
			_dust(rules.foe.x if e.who == "foe" else rules.hero.x, 1.0 if hard else 0.6)
		"deflect":
			blows += 1
			contact.c = e.move
			stop.c = {"new": true, "clip": e.move}
			turned = "deflect_b" if e.move == "back" else "deflect_a"
			token.b = ""
			_sparks(16 + 7 * mini(e.streak, 4))
			nudge = Vector2(toward * 16.0, -10.0)
			_strike(foe, 0.045 + 0.015 * mini(e.streak, 4), 8.0)
			_dust(rules.hero.x, 0.7)
		"guarded":
			stop.b = {"new": true, "clip": _hero_clip(e.move)}
			if rules.foe.state == "block":
				token.c = ""
			_sparks(8 if e.move != "heavy" else 16)
			nudge = Vector2(toward * (10.0 if e.move != "heavy" else 26.0), 0)
			_strike(foe, 0.02 if e.move != "heavy" else 0.05, 5.0)
			_dust(rules.foe.x, 0.4)
		"turned":
			contact.b = e.move
			stop.b = {"new": true, "clip": _hero_clip(e.move)}
			token.c = ""
			token.b = ""
			_sparks(26)
			nudge = Vector2(-toward * 28.0, -6.0)
			_strike(hero, 0.06, 8.0)
			_dust(rules.hero.x, 0.9)
		"foe_broken":
			token.c = ""
			_sparks(30)
			_strike(foe, 0.10, 11.0)
			_dust(rules.foe.x, 1.4)
		"finish":
			token.c = ""
			nudge = Vector2(toward * 60.0, 0)
			_strike(foe, 0.17, 16.0)
			_dust(rules.foe.x, 2.6)
			_sparks(20)
		"block":
			stop.c = {"new": true, "clip": e.move}
			turned = "guard_hit"
			token.b = ""
			_sparks(5)
			nudge = Vector2(-toward * 7.0, 0)
		"caught":
			turned = "caught"
			caught_t = 0.0
			lesson = ""
			_chips(hero.at("fore_j", Vector2(0, 50)), 16)
			nudge = Vector2(toward * 5.0, 4.0)
		"return_hit":
			_chips(foe.at("fore_j", Vector2(0, 30)), 18)
			nudge = Vector2(toward * 34.0, 0)
			_strike(foe, 0.09, 10.0)
		"numb":
			_chips((hero if e.who == "hero" else foe).at("fore_j", Vector2(0, 40)), 10)
		"no_power":
			click_t = 0.0
		"step":
			_dust(rules.hero.x, 0.9)
		"foe_swing":
			stop.c = {}
		"swing":
			stop.b = {}
			_dust(rules.hero.x, 0.9 if e.move in ["heavy", "light3", "return", "finish"] else 0.25)
		"scramble":
			_dust(rules.foe.x, 0.8)

## a clip, stretched so that its contact falls on the rules' frame
func _clip(k: String, who, clip: String, mark: String, t: float, hit_at := 0.0, last := 0.0) -> void:
	_mark(k, who, mark)
	var f := t
	var c: Dictionary = Poses.CLIPS[clip]
	if hit_at > 0.0:
		var hit: float = c.hit
		f = t / hit_at * hit if t <= hit_at else hit + (t - hit_at) / maxf(last - hit_at, 1.0) * (Poses.length(clip) - hit)
	var p := Poses.at(clip, f, from[k])
	if hit_at > 0.0 and f < c.hit * 0.94:      # the wind-up is a little too big; the contact itself stays true (S15)
		var base: Dictionary = Poses.POSES["READY" if k == "b" else "C_FIGHT"]
		p.t += (p.t - base.t) * 0.22
		p.h += (p.h - base.h) * 0.22
		p.ba += (p.ba - base.ba) * 0.12
	who.set_pose(p)
	if hit_at > 0.0:
		_follow(k, who, clip, f, float(c.hit))

## a pose made anew every tick, eased into from whatever came before
func _loop(k: String, who, mark: String, p: Dictionary, blend: float) -> void:
	_mark(k, who, mark)
	var u := clampf(age[k] / blend, 0.0, 1.0)
	who.set_pose(Poses.mix(from[k], p, u * u * (3.0 - 2.0 * u)))

func _mark(k: String, who, mark: String) -> void:
	if token[k] != mark:
		token[k] = mark
		from[k] = who.cur
		age[k] = 0.0
	age[k] += 1.0

## steps that keep the feet on the ground: the legs turn by the distance the body moved
func _walk(k: String, p: Dictionary) -> Dictionary:
	var a: float = steps[k]
	var wide := 24.0
	p.ft = Vector2(-8.0 - wide * sin(a), 16.0 + 34.0 * maxf(0.0, cos(a)))
	p.bt = Vector2(-4.0 + wide * sin(a), 16.0 + 34.0 * maxf(0.0, -cos(a)))
	p.ff = maxf(0.0, -14.0 * sin(a))
	p.bf = maxf(0.0, 14.0 * sin(a))
	p.t += 2.0 * sin(a * 2.0)
	return p

func _run(p: Dictionary) -> Dictionary:
	var a: float = steps.c
	var fa := -2.0 - 46.0 * sin(a)
	var fb := 24.0 + 66.0 * maxf(0.0, cos(a))
	var ba := -2.0 + 46.0 * sin(a)
	var bb := 24.0 + 66.0 * maxf(0.0, -cos(a))
	p.merge({t=26.0, h=2.0, y=-12.0 * absf(sin(a)), ft=Vector2(fa, fb), bt=Vector2(ba, bb), ff=clampf(fa + fb, -10, 70) * 0.6, bf=clampf(ba + bb, -10, 70) * 0.6,
		ba=Vector2(-44.0 * sin(a), -80), ja=Vector2(44.0 * sin(a), -74), mood="scared"}, true)
	return p

func tick(rules, after: int) -> void:
	n += 1
	var h: Dictionary = rules.hero
	var f: Dictionary = rules.foe
	hero.position = Vector2(h.x * PPM, 0)
	foe.position = Vector2(f.x * PPM, 0)
	hero.facing = h.face
	foe.facing = f.face
	for k in ["b", "c"]:
		var who: Dictionary = h if k == "b" else f
		var sz := 1.0 if k == "b" else FOE_SIZE
		var leg := 230.0 if k == "b" else 266.0
		var moved: float = (who.x - was[k]) * PPM * who.face
		was[k] = who.x
		var stride := 4.0 * leg * sin(deg_to_rad(24.0)) * sz if f.state != "yield" else 800.0
		steps[k] += moved / stride * TAU
	# ---- the boy
	match h.state:
		"attack":
			var m: Dictionary = Rules.HERO[h.move]
			_clip("b", hero, _hero_clip(h.move, h.numb > 0), "%s%d" % [h.move, h.chain], h.t, m.at, m.at + m.on + m.rest)
			turned = ""
		"guard":
			if turned != "" and age.b > (22.0 if turned != "caught" else 36.0) and token.b == turned:
				turned = ""
			if turned != "":
				_clip("b", hero, turned, turned, age.b + 1.0 if token.b == turned else 1.0)
			else:
				_clip("b", hero, "guard", "guard", age.b + 1.0 if token.b == "guard" else 1.0)
		"step":
			var clip := "step" if h.dir == h.face else "step_back"
			_clip("b", hero, clip, clip, h.t)
		"hurt", "broken", "down", "rocked":
			_clip("b", hero, h.state, h.state, h.t)
		_:
			turned = ""
			var s := sin(n * 0.075)
			if rules.over == "won" and after > 34:
				_loop("b", hero, "ease", Poses.pose("", {t=10.0 + 1.2 * s, ja=Vector2(-12 - 1.5 * s, -24), heat=0.25}), 34.0)
			else:
				var p := Poses.pose("READY", {t=14.0 + 1.6 * s, h=4.0 - 1.5 * s, ba=Vector2(-50 + 3 * s, -84 - 2 * s), ja=Vector2(36 - 2 * s, -62 + 3 * s), heat=0.45})
				if absf(h.run) > 0.25:
					_loop("b", hero, "walk", _walk("b", p), 9.0)
				else:
					_loop("b", hero, "stand", p, 9.0)
	# ---- the Coat-cutter
	match f.state:
		"attack":
			var m: Dictionary = Rules.FOE[f.move]
			_clip("c", foe, f.move, "%s%d_%d" % [f.move, rules.turns, f.queue.size()], f.t, rules.foe_at(), rules.foe_at() + m.on + m.rest)
		"tell":
			_clip("c", foe, "tell", "tell%d" % rules.turns, f.t / f.slow)
		"hurt":
			_clip("c", foe, "c_hurt" if blows % 2 == 0 else "c_hurt2", "hurt%d" % blows, f.t)
		"broken":
			_clip("c", foe, "knocked", "knocked", minf(f.t, 108.0) if f.hp <= 0.0 else float(f.t))
		"stunned", "scramble", "parry", "block":
			_clip("c", foe, "pulled" if f.state == "stunned" and f.open == Rules.CAUGHT else f.state, f.state, f.t)
		"yield":
			if after <= 92:
				_clip("c", foe, "give_up", "give_up", after)
			else:
				_loop("c", foe, "flee", _run(Poses.pose("C_FIGHT")), 10.0)
		_:
			var tired: float = 1.0 - f.bal / 100.0      # his balance is seen on him
			var s := sin(n * (0.062 + 0.07 * tired)) * (1.0 + 1.6 * tired)
			var p := Poses.pose("C_FIGHT", {t=18.0 + 12.0 * tired + 1.8 * s, h=-2.0 + 14.0 * tired - 1.5 * s, ba=Vector2(-58 + 24 * tired - 3 * s, -44 + 3 * s), ja=Vector2(38 - 12 * tired + 2 * s, -88 + 30 * tired - 3 * s), w=-26.0 + 4.0 * s})
			if absf(f.run) > 0.25:
				_loop("c", foe, "walk", _walk("c", p), 12.0)
			else:
				_loop("c", foe, "stand", p, 12.0)
	_arm(h, f, rules)
	if h.state == "attack" and h.t == Rules.HERO[h.move].at - 2 or h.state == "step" and h.t == 1:
		hero.give_v += 0.055
	if f.state == "attack" and f.t == rules.foe_at() - 4 or f.state == "scramble" and f.t == 1:
		foe.give_v += 0.055
		_dust(f.x, 0.8)
	hero.spring()
	foe.spring()
	_clash("b", hero, foe, h.numb > 0)
	_clash("c", foe, hero, h.numb > 0)
	for w in [["b", hero], ["c", foe]]:
		var k: String = w[0]
		if contact[k] != "" and not stop[k].is_empty():      # shown by _clash
			token[k] = ""
			contact[k] = ""
		if contact[k] != "":
			var clip := "give" if contact[k] == "return" else contact[k] as String
			var hit: float = Poses.CLIPS[clip].hit
			_follow(k, w[1], clip, hit, hit)
			w[1].set_pose(Poses.at(clip, hit, from[k]))
			token[k] = ""
			contact[k] = ""
		for i in mini(9, trail[k].size()) if age_trail[k] > 1 else 0:
			trail[k].pop_front()
		age_trail[k] += 1
	if sparks_due > 0:
		_throw(sparks_due, h)
		sparks_due = 0
	hero.cloth()
	foe.cloth()
	for b in bits:
		b.p += b.v
		b.v = b.v * b.drag + Vector2(0, b.fall)
		b.life -= 1.0
	bits = bits.filter(func(b): return b.life > 0.0)
	if battery.visible and bat_v != Vector2.ZERO:
		bat_v.y += 1.1
		battery.position += bat_v
		battery.rotation += 0.13
		if battery.position.y > -12.0:
			battery.position.y = -12.0
			battery.rotation = PI / 2 + 0.2
			bat_v = Vector2.ZERO
			_dust(battery.position.x / PPM, 0.5)
			fell.emit()

## frost, plates, the caught blade, and what a body does by itself
func _arm(h: Dictionary, f: Dictionary, rules) -> void:
	caught_t += 1.0
	click_t += 1.0
	lesson_t += 1.0
	if lesson_t > 90.0:
		lesson = ""
	# frost: how much there is tells how much time is left
	hero.numb = h.numb / float(Rules.NUMB)
	foe.numb = f.numb / float(Rules.NUMB)
	if f.state == "attack" and f.move == "cold" and not f.spent:
		foe.rime = clampf(f.t / (rules.foe_at() * 26.0 / 30.0), 0.0, 1.0)
		if n % 5 == 0 and foe.rime < 1.0:
			_chips(foe.at("blade", foe._hook(foe.rime)), 1)
	else:
		foe.rime = move_toward(foe.rime, 0.0, 0.07)
	# the plates
	var holds: bool = h.power != ""
	for k in 3:
		var want := 0.0
		if caught_t < 40.0:
			want = 0.0 if caught_t >= 2.0 + 6.0 * k else 1.0      # they close on it one by one
		elif holds:
			want = 0.72 + 0.16 * sin(n * 0.055 - k * 0.7)         # open, breathing
		elif click_t < 16.0:
			want = 0.6 if click_t < 7.0 else 0.0
		elif lesson == "cold":
			want = 0.38
		hero.plates[k] = move_toward(hero.plates[k], want, 0.34 if caught_t < 40.0 or click_t < 16.0 else 0.05)
	hero.cell = move_toward(hero.cell, 1.0 if holds or caught_t < 40.0 else 0.0, 0.12)
	hero.vein = clampf((caught_t - 12.0) / 16.0, 0.0, 1.0) if caught_t < 44.0 else move_toward(hero.vein, 0.0, 0.08) if not holds else 0.55
	var r: Dictionary = Rules.HERO["return"]
	if h.state == "attack" and h.move == "return":
		hero.unfold = smoothstep(2.0, r.at - 1.0, h.t) * (1.0 - smoothstep(r.at + 14.0, r.at + 26.0, h.t))
	else:
		hero.unfold = move_toward(hero.unfold, 0.0, 0.2)
	# the boy
	var p: Dictionary = hero.cur.duplicate()
	var s := sin(n * 0.09)
	var calm: bool = h.state == "idle" and rules.over == ""
	if h.numb > 0:
		var w := smoothstep(0.0, 0.10, hero.numb)
		p.ja = p.ja.lerp(Vector2(14.0 + 4.0 * s, -8.0), w)
		p.fist = 0
		p.heat = 0.0
		if h.state == "guard":
			p.ba = p.ba.lerp(Vector2(-66, -112), w)
			p.hs = "open"
	elif calm and holds:
		if f.state in ["stunned", "hurt"] and f.t > 6:
			p.ja = p.ja.lerp(Vector2(-52, -46), smoothstep(6.0, 18.0, f.t))      # it wants to go there
		else:
			p.ja = p.ja.lerp(Vector2(20.0 + 2.0 * s, -34.0), 0.8)
			p.t += 2.0
		p.fist = 0 if n % 64 < 40 else 1
	elif calm and lesson != "":
		var w := smoothstep(4.0, 22.0, lesson_t) * 0.55
		if lesson == "snatch":
			p.bt = p.bt + Vector2(16, 6) * w
			p.t -= 14.0 * w
		else:
			p.ja = p.ja.lerp(Vector2(-48, -120), w)
	hero.set_pose(p)
	if f.numb > 0 and f.state == "ready":
		var q: Dictionary = foe.cur.duplicate()
		var w := smoothstep(0.0, 0.10, foe.numb)
		q.ja = q.ja.lerp(Vector2(8.0 + 3.0 * s, -12.0), w)
		q.w = lerpf(q.w, 4.0, w)
		foe.set_pose(q)

## somebody is struck: the picture leans in, he is pressed together and shakes
func _strike(who, near: float, shake: float) -> void:
	punch = maxf(punch, near)
	jolted = who
	jolt = shake
	who.give_v -= 0.05 + near * 0.5

func _hero_clip(move: String, numb := false) -> String:
	return "give" if move == "return" else "light1" if numb and move.begins_with("light") else move

## what strikes in this clip: fist, other fist, foot, or the middle of the blade
func _tip(k: String, who, p: Dictionary, clip: String) -> Vector2:
	if k == "c":
		return who.at_pose(p, "blade", Vector2(5, 75))
	if clip == "kick":
		return who.transform * who.foot_tip(who.solve(p))
	return who.at_pose(p, "tip_b" if clip in ["light1", "cross"] else "tip_j")

## Two weapons meet. The blow stops at the first point where the other can have his forearm or blade in its way,
## his arm turns to that point, and afterwards the blow bounces back.
func _clash(k: String, who, other, numb: bool) -> void:
	var o := "c" if k == "b" else "b"
	meet_arm[o] += 1.0
	var q: Dictionary = stop[k]
	if q.is_empty():
		if meet_arm[o] < ARM_HOLD + 8.0:
			_turn_arm(o, other)
		return
	if q.has("new"):
		q.erase("new")
		q.t = 0.0
		var hit: float = Poses.CLIPS[q.clip].hit
		var wall: float = other.position.x + other.facing * (140.0 if o == "b" else 118.0)
		q.f = hit
		meet_arm[o] = 99.0
		var can: bool = o == "c" or not numb
		for i in 31:
			var f := lerpf(hit * 0.90, hit * 1.04, i / 30.0)
			var c := _tip(k, who, Poses.at(q.clip, f, from[k]), q.clip)
			if (c.x - wall) * who.facing < -6.0:
				continue
			if can and other.meet(other.cur.duplicate(), c, _guard_point(o, other)):
				q.f = f
				meet_at = c
				meet_arm[o] = 0.0
				break
		if meet_arm[o] > 0.0:
			meet_at = _tip(k, who, Poses.at(q.clip, q.f, from[k]), q.clip)
		clip_f[k] = 0.0
		trail[k].clear()
		_follow(k, who, q.clip, q.f, hit)
		q.pose = Poses.at(q.clip, q.f, from[k])
	q.t += 1.0
	# the recoil: back along the way it came, then the body's own next move takes over
	if q.t <= 9.0 or k == "b" and q.t <= 14.0:
		var away := Poses.at(q.clip, Poses.CLIPS[q.clip].hit * 0.91, from[k])
		var back := 0.0 if q.t <= 1.0 else 0.55 * Poses.ease_of("o", clampf((q.t - 1.0) / 7.0, 0.0, 1.0))
		if q.t <= 1.0 or token[k] != "" and not contact[k] != "":
			var body: Dictionary = Poses.mix(q.pose, away, back)
			who.set_pose(Poses.mix(body, who.cur, clampf((q.t - 3.0) / 8.0, 0.0, 1.0)))
	else:
		stop[k] = {}
	_turn_arm(o, other)

## the point of the guarding arm that takes the blow
func _guard_point(k: String, who) -> Vector2:
	return Vector2(10, 78) if k == "b" else who.blade_in_arm(who.cur, Vector2(5, 62))

func _turn_arm(k: String, who) -> void:
	if meet_arm[k] > ARM_HOLD + 8.0:
		return
	var p: Dictionary = who.cur.duplicate()
	if who.meet(p, meet_at, _guard_point(k, who)):
		p.ja = p.ja.lerp(who.cur.ja, smoothstep(1.0, ARM_HOLD + 4.0, meet_arm[k]))
		who.set_pose(p)

## the path of the blade through the blow, in small steps, so that it is an arc even when the blow takes two ticks
func _follow(k: String, who, clip: String, f: float, hit: float) -> void:
	var was_f: float = clip_f[k]
	clip_f[k] = f
	var start := hit * 0.90
	if f <= start or was_f >= hit * 1.12:
		return
	if was_f > f or was_f < start:
		was_f = start
	var l: Array = trail[k]
	for i in 20:
		var p := Poses.at(clip, lerpf(was_f, f, (i + 1) / 20.0), from[k])
		if k == "b" and clip == "kick":
			l.append([who.transform * who.foot_tip(who.solve(p)), who.at_pose(p, "shin_f")])
		elif k == "b" and clip in ["light1", "cross"]:
			l.append([who.at_pose(p, "tip_b"), who.at_pose(p, "fore_b", Vector2(0, 30))])
		elif k == "b":
			l.append([who.at_pose(p, "tip_j"), who.at_pose(p, "fore_j", Vector2(0, 50))])
		else:
			l.append([who.at_pose(p, "tip_j"), who.at_pose(p, "blade", Vector2(5, 10))])
	while l.size() > 44:
		l.pop_front()
	age_trail[k] = 0

## one solid shape between where the blade was and where it is, thin at its old end
func _draw_smear() -> void:
	for k in trail:
		var l: Array = trail[k]
		var c: Color = Color(0.86, 0.93, 1.0) if k == "c" else Color(1.0, 0.80, 0.52)
		if k == "c" and foe.rime > 0.1 or k == "b" and hero.unfold > 0.1:
			c = Color(0.60, 0.92, 1.0)
		if k == "c" and foe.cur.red > 0.1:
			c = Color(1.0, 0.36, 0.28)
		for i in range(1, l.size()):
			var u0 := float(i - 1) / l.size()
			var u1 := float(i) / l.size()
			var q := PackedVector2Array([l[i - 1][0], l[i][0], l[i][0].lerp(l[i][1], u1), l[i - 1][0].lerp(l[i - 1][1], u0)])
			if not Geometry2D.triangulate_polygon(q).is_empty():
				smear.draw_colored_polygon(q, Color(c, 0.60 * u1 * u1))

## ice chips: they fall, they do not fly about
func _chips(at: Vector2, count: int) -> void:
	for i in count:
		bits.append({"p": at + Vector2(randf_range(-22, 22), randf_range(-16, 16)), "v": Vector2(randf_range(-3.0, 3.0), randf_range(-3.5, 1.0)), "life": randf_range(18.0, 34.0), "full": 34.0, "drag": 0.95, "fall": 0.32, "r": randf_range(2.0, 5.0)})

func drop_battery() -> void:
	battery.visible = true
	battery.position = foe.at("bag", Vector2(10, 0))
	battery.rotation = 0.0
	bat_v = Vector2(foe.facing * 3.0, -9.0)

# ================================================================= small things
func _sparks(count: int) -> void:
	sparks_due = maxi(sparks_due, count)          # thrown once both stand in their contact pose

func _throw(count: int, h: Dictionary) -> void:
	var c: Vector2 = meet_at if minf(meet_arm.b, meet_arm.c) < 2.0 or h.state != "attack" else _tip("b", hero, hero.cur, _hero_clip(h.move, h.numb > 0))
	for i in count:
		var v := Vector2.from_angle(randf_range(-PI - 0.3, 0.3)) * randf_range(7.0, 26.0)
		bits.append({"p": c + v * randf_range(0.5, 3.5), "v": v, "life": randf_range(10.0, 20.0), "full": 20.0, "drag": 0.90, "fall": 0.7, "r": 0.0})      # already open while the picture stands

func _dust(x: float, power: float) -> void:
	for i in int(7 + 12 * power):
		bits.append({"p": Vector2(x * PPM + randf_range(-60, 60), randf_range(-8, 6)), "v": Vector2(randf_range(-4.5, 4.5), randf_range(-4.5, -0.8)) * (0.6 + 0.5 * power),
			"life": randf_range(16.0, 34.0), "full": 34.0, "drag": 0.93, "fall": 0.12, "r": randf_range(3.0, 11.0)})

func _draw_dots() -> void:
	for b in bits:
		var k: float = clampf(b.life / b.full, 0.0, 1.0)
		if b.r > 0.0:
			dots.draw_circle(b.p, b.r * (1.3 - 0.5 * k), Color(0.80, 0.86, 1.0, 0.55 * k), true, -1, true)
		else:
			dots.draw_line(b.p, b.p - b.v * 2.0, Color(1.0, 0.62, 0.25, k), 7.0, true)
			dots.draw_line(b.p, b.p - b.v * 1.7, Color(1.0, 0.93, 0.74, k), 3.0, true)

func _draw_shadows() -> void:
	for w in [hero, foe]:
		shadows.draw_set_transform(Vector2(w.position.x + 6.0 * w.facing, 2), 0, Vector2(1, 0.13))
		for r in [[165.0, 0.14], [135.0, 0.20], [100.0, 0.22]]:
			shadows.draw_circle(Vector2.ZERO, r[0], Color(0.07, 0.07, 0.24, r[1]), true, -1, true)
	shadows.draw_set_transform(Vector2.ZERO)

func _draw_flakes() -> void:
	for q in snow:
		flakes.draw_circle(Vector2(cam.x, 0) + q[0], q[1], Color(0.93, 0.96, 1.0, 0.30 + 0.10 * q[1]), true, -1, true)

# ================================================================= every drawn frame
func frame(dt: float, rules) -> void:
	var size := fixed if fixed != Vector2i.ZERO else get_window().size.max(Vector2i(64, 64))
	if vp.size != size:
		vp.size = size
	var won: bool = rules.over == "won"
	var hx: float = rules.hero.x * PPM
	var fx: float = rules.foe.x * PPM
	var apart := absf(fx - hx) if not won else 560.0
	var mid: float = (hx + fx) * 0.5 if not won else hx + 190.0 * hero.facing
	var base := minf(size.y / 720.0, size.x / 1080.0)
	var want := clampf(1280.0 / (apart + 1120.0), 0.60, 0.78) * base
	var ease_k := 1.0 - exp(-dt * 4.0) if dt > 0.0 else 1.0
	zoom = lerpf(zoom, want, ease_k)
	var half := size.x * 0.5 / zoom
	var room := maxf(street.texture.get_width() * 0.5 * PIC - half - 20.0, 0.0)
	cam = cam.lerp(Vector2(clampf(mid, -room, room), -size.y * 0.30 / zoom), ease_k)
	nudge *= exp(-dt * 12.0)
	punch *= exp(-dt * 9.0)
	jolt *= exp(-dt * 30.0)
	hero.position.x = hx
	foe.position.x = fx
	if jolted != null and jolt > 0.5:
		jolted.position.x += jolt * (1.0 if Engine.get_process_frames() % 4 < 2 else -1.0)
	var c := cam + nudge
	var z := zoom * (1.0 + punch)
	vp.canvas_transform = Transform2D(0.0, Vector2(z, z), 0.0, Vector2(size) * 0.5 - c * z)
	for q in snow:
		q[0] += Vector2(-40.0 - q[1] * 14.0, 70.0 + q[1] * 30.0) * dt
		if q[0].y > 500.0:
			q[0].y -= 2000.0
		if q[0].x < -1500.0:
			q[0].x += 3000.0
	var t := n * 0.05
	var spot: Vector2 = Vector2(hx - 170.0 * hero.facing + 18.0 * sin(t), -560.0 + 16.0 * sin(t * 1.9))
	if lesson == "cold" or rules.hero.power != "":      # Moth shows where it will happen, and stays with what the arm holds
		spot = hero.at("fore_j", Vector2(0, 30)) + Vector2(-150.0 * hero.facing, -40.0 + 8.0 * sin(t * 1.9))
	moth.modulate.v = 1.0 if caught_t > 14.0 else lerpf(0.35, 1.0, absf(caught_t - 7.0) / 7.0)      # one slow blink
	moth.position = moth.position.lerp(spot, 1.0 - exp(-dt * 5.0))
	moth.scale.x = hero.facing
	var flap := sin(n * 0.55) * 22.0
	moth.get_node("moth_w1").rotation_degrees = flap
	moth.get_node("moth_w2").rotation_degrees = 26.0 + flap
	var screen := func(p: Vector2) -> Vector2: return (p - c) * z / Vector2(size) + Vector2(0.5, 0.5)
	for w in [hero, foe]:
		var m: ShaderMaterial = w.light
		m.set_shader_parameter("zoom", zoom * 720.0 / size.y / 0.62)
		m.set_shader_parameter("ground", screen.call(Vector2(0, 14)).y)
		m.set_shader_parameter("lamp", screen.call(moth.position))
		m.set_shader_parameter("core", screen.call(w.at("core")))
		m.set_shader_parameter("core_power", 0.12 + 0.45 * w.cur.heat if w == hero else 0.0)
	shadows.queue_redraw()
	dots.queue_redraw()
	smear.queue_redraw()
	flakes.queue_redraw()

## S15: how far apart the bodies are when the drawn blow just touches
func drawn(who: String, move: String) -> float:
	var w = hero if who == "hero" else foe
	var clip := "give" if move == "return" else move
	var p: Dictionary = Poses.at(clip, Poses.CLIPS[clip].hit, Poses.pose("READY" if who == "hero" else "C_FIGHT"))
	return (w.reach(p, Poses.CLIPS[clip].has("leg")) + 42.0) / PPM
