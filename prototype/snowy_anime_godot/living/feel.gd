extends Node3D
## Weight and life: landings, breath, a soft nudge, Moth's remarks. Changes only what is drawn. Contract: contracts/feel_v1.md
const TALK_GAP := 40.0
const TALK := {
	"chain": ["Five! Five!", "Again! Again!", "Faster than moths!"],
	"bumps": ["Wall. That was a wall.", "My wings! Careful!", "Moth would walk. Moth can't walk."],
	"heater": ["Warm! Stay here!", "One more light. Good.", "They can see us now."],
	"idle": ["Cold feet? Walk.", "Moth smells heat. Somewhere.", "Listen. The lamps hum."]}

var g                               # living_city
var car_t := 9.0                    # seconds since the car touched down
var hero_t := 9.0
var nudge := Vector3.ZERO
var was_air := false
var was_act := ""
var was_caught := false
var bumps: Array = []
var talk_t := 15.0                  # seconds until Moth may speak again
var still := 0.0
var told := {}
var breath_t := 2.0
var snow: CPUParticles3D
var breath: CPUParticles3D

func setup(game) -> void:
	g = game
	snow = g.fly._burst(44, 0.7, 2.0, 4.6, 0.16, Color(0.82, 0.90, 1.0))
	snow.direction = Vector3.UP
	snow.spread = 82.0
	snow.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	snow.emission_ring_axis = Vector3.UP
	snow.emission_ring_height = 0.05
	breath = CPUParticles3D.new()
	breath.one_shot = true
	breath.emitting = false
	breath.amount = 7
	breath.lifetime = 1.3
	breath.explosiveness = 1.0         # all at once: a puff still waiting for its turn is drawn solid black the first time
	breath.local_coords = false
	breath.spread = 14.0
	breath.gravity = Vector3(0, 0.25, 0)
	breath.initial_velocity_min = 0.35
	breath.initial_velocity_max = 0.7
	breath.scale_amount_min = 0.7
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.35))
	grow.add_point(Vector2(1, 1.0))
	breath.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(0.85, 0.92, 1.0, 0.34))
	fade.set_color(1, Color(0.85, 0.92, 1.0, 0.0))
	breath.color_ramp = fade
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 0.34
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	var gr := Gradient.new()
	gr.set_color(0, Color.WHITE)
	gr.set_color(1, Color(1, 1, 1, 0))
	var tx := GradientTexture2D.new()
	tx.gradient = gr
	tx.fill = GradientTexture2D.FILL_RADIAL
	tx.fill_from = Vector2(0.5, 0.5)
	tx.fill_to = Vector2(1.0, 0.5)
	m.albedo_texture = tx
	q.material = m
	breath.mesh = q
	add_child(breath)
	g.fly.bumped.connect(_bump)
	g.fly.ring_passed.connect(func(_k): _talk("chain") if g.play.chain >= 5 else null)

func stop() -> void:
	car_t = 9.0
	hero_t = 9.0
	nudge = Vector3.ZERO
	bumps.clear()
	still = 0.0
	g.player.rig.scale = Vector3.ONE

func _bump() -> void:
	nudge = (nudge - Vector3(g.fly.hv.x, 0, g.fly.hv.z).limit_length(1.0) * 0.25).limit_length(0.25)
	bumps.append(g.play.now)
	bumps = bumps.filter(func(t): return g.play.now - t < 10.0)
	if bumps.size() >= 3:
		bumps.clear()
		_talk("bumps")

func _talk(what: String) -> void:
	if talk_t > 0.0 or not g.ui.idle() or g.story.early() or g.in_room or g.duel.active or g.shots.on or g.title:
		return
	var n: int = told.get(what, 0)
	told[what] = n + 1
	talk_t = TALK_GAP
	g.ui.say("Moth", TALK[what][n % TALK[what].size()])

func _puff(p: Vector3, r: float, n: float) -> void:
	snow.position = p
	snow.emission_ring_radius = r
	snow.emission_ring_inner_radius = r * 0.7
	snow.scale = Vector3.ONE
	snow.scale_amount_max = 0.10 + 0.14 * n
	snow.restart()

## pressed flat at once, back with one small overshoot
static func squash(t: float, secs: float, deep: float) -> float:
	if t >= secs:
		return 0.0
	var x := t / secs
	return deep * exp(-4.5 * x) * cos(x * 7.5) * (1.0 - x) * smoothstep(0.0, 0.08, x + 0.03)

func frame(dt: float) -> void:
	talk_t = maxf(talk_t - dt, 0.0)
	car_t += dt
	hero_t += dt
	# ---- the car
	var air: bool = g.fly.flying and not g.fly.landed
	if was_air and g.fly.flying and g.fly.landed:
		car_t = 0.0
		if g.fly.surf["kind"] != "water":
			_puff(Vector3(g.fly.body.position.x, g.fly.surf["y"] + 0.1, g.fly.body.position.z), 2.0, 1.0)
		g.sound.play("snow", -3.0, 0.02, 0.6)
	was_air = air
	if g.fly.flying:
		var s := squash(car_t, 0.45, 0.13)
		if s != 0.0:
			g.fly.vis.basis = g.fly.vis.basis * Basis().scaled(Vector3(1.0 + s * 0.45, 1.0 - s, 1.0 + s * 0.3))
		nudge = nudge.lerp(Vector3.ZERO, 1.0 - exp(-dt * 9.0))
		g.cam.position += nudge
	# ---- the hero
	var act: String = g.player.act
	if was_act != "" and act == "" and not g.fly.flying and not g.in_room:
		hero_t = 0.0
		var p: Vector3 = g.player.position
		_puff(Vector3(p.x, g.city.ground_y(p) + 0.05, p.z), 0.25, 0.0 if g.player.on_ice else 0.35)
	was_act = act
	var h := squash(hero_t, 0.22, 0.12)
	g.player.rig.scale = Vector3(1.0 + h * 0.5, 1.0 - h, 1.0 + h * 0.5)
	if g.heaters.busy and g.heaters.caught and not was_caught:
		g.view -= 2.0
		_talk("heater") if g.heaters.lit_count() > 1 else null
	was_caught = g.heaters.busy and g.heaters.caught
	# ---- breath and standing about
	var out: bool = not g.in_room and not g.fly.flying and not g.duel.active and not g.title
	if not out:
		still = 0.0
		return
	still = still + dt if g.player.vel.length() < 0.2 and g.ui.idle() else 0.0
	if still > 25.0:
		still = 0.0
		_talk("idle")
	breath_t -= dt * (1.0 if g.player.vel.length() < 4.0 else 1.8)
	if breath_t <= 0.0:
		breath_t = randf_range(2.6, 3.4)
		for w in g.heaters.list:
			if w["lit"] and w["pos"].distance_to(g.player.position) < 4.0:
				return
		var f := Vector3(sin(g.player.yaw), 0, cos(g.player.yaw))
		breath.position = g.player.position + Vector3(0, 1.52, 0) + f * 0.24
		breath.direction = f + Vector3(0, 0.15, 0)
		breath.restart()
