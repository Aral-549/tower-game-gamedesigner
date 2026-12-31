class_name Stage
extends Node2D
## Presentation layer: camera, freeze frames, flashes, effects, Moth and the memory place.

signal ticked

var world := Node2D.new()
var cam := Camera2D.new()
var post := ShaderMaterial.new()
var title := Label.new()
var bg := Node2D.new()
var layers: Array = []
var flakes := Node2D.new()
var spark_at := Vector2.ZERO
var spark_power := 0.0
var dark := 0.0
var memory := Node2D.new()
var ward := Node2D.new()       # Matron's own place, where the second half is fought
var card := Node2D.new()
var card_col := Color("#0e7f8c")
var card_left := 0
var mentor := Sprite2D.new()
var moth := Node2D.new()
var ribbons := Node2D.new()
var shadows := Node2D.new()
var fighters: Array[Fighter] = []
var fx: Array = []
var snow: Array = []
var frame := 0
var stop := 0
var slow := 1
var shake := 0.0
var cam_at := Vector2(0, -270)
var cam_zoom := 0.62
var cam_roll := 0.0
var cam_ease := 0.12
var follow := true
var big := false
var kick := 0.0
var bw_left := 0
var fades := {slices=0.0, split=0.0, lines=0.0, gray=0.0, bars=0.0}
var goal := {slices=0.0, split=0.0, lines=0.0, gray=0.0, bars=0.0}
var flash := Color(1, 1, 1, 0)
var flash_fade := 0.1
var focus := Vector2.ZERO
var moth_goal := Vector2.ZERO
var moth_free := false
var relief := 1.0        # 0 = the old flat light

func build() -> void:
	RenderingServer.set_default_clear_color(Color("#0b1020"))
	add_child(world)
	bg.z_index = -20
	var pic := Sprite2D.new(); pic.texture = load("res://art/arena.jpg"); pic.centered = false; pic.scale = Vector2(1.5, 1.5); bg.add_child(pic); layers.append([pic, 0.86])
	flakes.z_index = 45; flakes.draw.connect(_draw_flakes); world.add_child(flakes)
	world.add_child(bg)
	memory.z_index = -19; memory.visible = false; memory.draw.connect(_draw_memory); world.add_child(memory)
	ward.z_index = -19; ward.visible = false; ward.draw.connect(_draw_ward); world.add_child(ward)
	card.z_index = -10; card.visible = false; card.draw.connect(_draw_card); world.add_child(card)
	for i in 160: snow.append([Vector2(randf_range(-1300, 1300), randf_range(-1100, 100)), randf_range(2.0, 6.0)])
	Fighter.texture("mentor"); Fighter.dress(mentor, "mentor"); mentor.scale = Vector2(0.62, 0.62); mentor.z_index = -3; mentor.modulate.a = 0.0
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/flat.gdshader"); m.set_shader_parameter("rim", Color(0.62, 0.78, 1.0, 1.0)); mentor.material = m; world.add_child(mentor)
	shadows.z_index = -4; shadows.draw.connect(_draw_shadows); world.add_child(shadows)
	ribbons.z_index = 30; ribbons.draw.connect(_draw_ribbons); world.add_child(ribbons)
	for n in ["moth_w2", "moth_body", "moth_w1"]:
		var s := Sprite2D.new(); Fighter.dress(s, n); s.scale = Vector2(0.4, 0.4); s.name = n
		if n != "moth_body": s.position = Vector2(-4, -10)
		moth.add_child(s)
	moth.z_index = 25; moth.position = Vector2(-500, -500); world.add_child(moth)
	cam.ignore_rotation = false; add_child(cam); cam.make_current()
	var layer := CanvasLayer.new(); add_child(layer)
	var rect := ColorRect.new(); rect.set_anchors_preset(Control.PRESET_FULL_RECT); post.shader = load("res://shaders/post.gdshader"); rect.material = post; layer.add_child(rect)
	title.position = Vector2(48, 566); title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_outline_color", Color("#10141d")); title.add_theme_constant_override("outline_size", 12); layer.add_child(title)

func add_fighter(k: String, at: float, dir: int, size := 1.0) -> Fighter:
	var n := Fighter.new(); world.add_child(n); n.setup(k, at, dir, size); n.z_index = 10 if k == "b" else 0
	fighters.append(n)
	return n

func remove(n: Fighter) -> void: fighters.erase(n); n.queue_free()

func wait(n: int) -> void:
	for i in n: await ticked

func _physics_process(_d: float) -> void:
	frame += 1
	_look()
	if card_left > 0:
		card_left -= 1
		if card_left == 0: _card_off()
	if stop > 0:
		stop -= 1
		for n in fighters: n.body.position = Vector2(randf_range(-n.jitter, n.jitter), 0)
		return
	if frame % slow != 0: return
	for n in fighters.duplicate():
		n.body.position = Vector2.ZERO; n.jitter = 0.0
		n.tick()
	for e in fx.duplicate():
		if not e.tick(): fx.erase(e); e.queue_free()
	_moth()
	ribbons.queue_redraw(); flakes.queue_redraw(); shadows.queue_redraw()
	if memory.visible: memory.queue_redraw()
	if ward.visible: ward.queue_redraw()
	ticked.emit()

func _look() -> void:
	if follow and fighters.size() > 0:
		var lo := 1e9; var hi := -1e9
		for n in fighters: var x: float = n.position.x + n.cur.x * n.scale.x; lo = minf(lo, x); hi = maxf(hi, x)
		cam_at = Vector2((lo + hi) * 0.5, -345 if big else -285); cam_zoom = clampf(1280.0 / (hi - lo + (1500.0 if big else 1100.0)), 0.56, 0.82)
	cam.position = cam.position.lerp(cam_at, cam_ease)
	var z := lerpf(cam.zoom.x / (1.0 + kick), cam_zoom, cam_ease)
	kick *= 0.82; z *= 1.0 + kick
	cam.zoom = Vector2(z, z)
	cam.rotation = lerp_angle(cam.rotation, deg_to_rad(cam_roll), cam_ease)
	cam.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake; shake *= 0.86
	for l in layers: l[0].position = Vector2(cam.position.x * l[1] - 1920.0, -1795.0 + (cam.position.y + 285.0) * l[1])
	bg.modulate = Color(0.94, 0.96, 1.0).lerp(Color(0.3, 0.36, 0.56), dark)
	var screen := func(p: Vector2) -> Vector2: return (p - cam.position) * z / Vector2(1280, 720) + Vector2(0.5, 0.5)
	var foot: float = screen.call(Vector2(0, 14)).y
	post.set_shader_parameter("ground", foot); post.set_shader_parameter("wet", 0.0)
	for n in fighters:
		var m := n.light
		m.set_shader_parameter("zoom", z / 0.62); m.set_shader_parameter("ground", foot)
		m.set_shader_parameter("core", screen.call(n.core_at())); m.set_shader_parameter("core_power", (0.15 + n.cur.heat * 0.65) if n.kind == "b" else (n.power * 0.24 if n.kind == "m" else 0.0))
		m.set_shader_parameter("core_col", Color(1.0, 0.55, 0.2) if n.kind == "b" else Color(1.0, 0.1, 0.2))
		m.set_shader_parameter("relief", relief); m.set_shader_parameter("lamp", screen.call(moth.position)); m.set_shader_parameter("lamp_power", 0.9); m.set_shader_parameter("snow", 0.0 if memory.visible else 0.8)
		m.set_shader_parameter("spark", screen.call(spark_at)); m.set_shader_parameter("spark_power", spark_power)
		m.set_shader_parameter("ambient", Color(0.42, 0.5, 0.78) if memory.visible else Color(0.66, 0.52, 0.70) if ward.visible else Color(0.86, 0.92, 1.0).lerp(Color(0.46, 0.52, 0.74), dark))
		m.set_shader_parameter("right_col", Color(0.8, 0.86, 1.0) if memory.visible else Color(1.0, 0.42, 0.42) if ward.visible else Color(1.0, 0.74, 0.46)); m.set_shader_parameter("left_col", Color(0.25, 0.35, 0.8) if memory.visible else Color(0.62, 0.36, 0.72) if ward.visible else Color(0.42, 0.72, 0.98))
	spark_power *= 0.8
	for k in fades: fades[k] = lerpf(fades[k], goal[k], 0.16); post.set_shader_parameter(k, fades[k])   # each fades back to its goal
	post.set_shader_parameter("flash", flash); flash.a = maxf(flash.a - flash_fade, 0.0)
	post.set_shader_parameter("focus", (focus - cam.position) * z / Vector2(1280, 720) + Vector2(0.5, 0.5))
	post.set_shader_parameter("seed", floorf(frame / 3.0))
	post.set_shader_parameter("bw", 1.0 if bw_left > 0 else 0.0); post.set_shader_parameter("invert", 1.0 if bw_left > 0 and int(bw_left / 3.0) % 2 == 1 else 0.0)
	bw_left = maxi(bw_left - 1, 0)

## A few frames of black figures on one colour, held still. Once per blow, never a flicker.
func silhouette(frames: int, c: Color) -> void:
	if card_left > 0: return
	card_col = c; card.visible = true; card.queue_redraw(); card_left = frames; stop = maxi(stop, frames); shadows.visible = false; moth.visible = false
	for n in fighters:
		var m := ShaderMaterial.new(); m.shader = load("res://shaders/figure.gdshader"); n.body.material = m; n.glow.visible = false

func _card_off() -> void:
	card.visible = false; shadows.visible = true; moth.visible = true
	for n in fighters: n.body.material = n.light; n.glow.visible = n.kind != "p"

func _draw_card() -> void:
	var o := cam.position
	card.draw_rect(Rect2(o - Vector2(2600, 1600), Vector2(5200, 3200)), card_col)
	for i in 26:
		var x := -2600.0 + i * 205.0 + 60.0 * sin(i * 12.9); var w := 8.0 + 26.0 * absf(sin(i * 4.7))
		card.draw_line(o + Vector2(x, 900), o + Vector2(x + 900.0, -900), card_col.darkened(0.16 + 0.12 * sin(i * 2.3)), w, true)

## The picture is cut along a slant and its halves slide away; `change` swaps the place behind it.
func slice_to(change: Callable, ticks := 26) -> void:
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	if im == null or im.is_empty(): change.call(); return
	var tex := ImageTexture.create_from_image(im); var s := get_viewport().get_visible_rect().size; var k := Vector2(tex.get_size()) / s
	var a := Vector2(0, s.y * 0.74); var b := Vector2(s.x, s.y * 0.26); var along := (b - a).normalized(); var off := along.orthogonal()
	var layer := CanvasLayer.new(); layer.layer = 1; add_child(layer)
	var halves := []
	for pts in [PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0), b, a]), PackedVector2Array([a, b, s, Vector2(0, s.y)])]:
		var p := Polygon2D.new(); p.polygon = pts; p.texture = tex; var uv := PackedVector2Array()
		for q in pts: uv.append(q * k)
		p.uv = uv; layer.add_child(p); halves.append(p)
	var line := Line2D.new(); line.points = PackedVector2Array([a - along * 60, b + along * 60]); line.width = 5.0; line.default_color = Color.WHITE; layer.add_child(line)
	change.call()
	for i in 7: line.width = 3.0 + i * 0.6; await get_tree().physics_frame
	for i in ticks:
		var u := pow((i + 1.0) / ticks, 2.2)
		halves[0].position = (off * 1.0 - along * 0.35) * u * s.x * 0.62; halves[1].position = (-off * 1.0 + along * 0.35) * u * s.x * 0.62
		if off.y > 0.0: halves[0].position *= -1.0; halves[1].position *= -1.0
		line.modulate.a = 1.0 - u; await get_tree().physics_frame
	layer.queue_free()

func cut(at: Vector2, zoom: float, roll := 0.0) -> void:
	follow = false; cam_at = at; cam_zoom = zoom; cam_roll = roll
	cam.position = at; cam.zoom = Vector2(zoom, zoom); cam.rotation = deg_to_rad(roll); kick = 0.0

func glide(at: Vector2, zoom: float, k := 0.05, roll := 0.0) -> void:
	follow = false; cam_at = at; cam_zoom = zoom; cam_ease = k; cam_roll = roll

func free_cam() -> void: follow = true; cam_ease = 0.12; cam_roll = 0.0

func add_fx(k: String, at: Vector2, sz := 1.0, d := Vector2.RIGHT, c := Color("#ff8a2e")) -> void:
	var e := Fx.make(k, at, sz, d, c); world.add_child(e); fx.append(e)

## Contact. Power: 0 graze, 1 light, 2 solid, 3 heavy, 4 finishing blow.
func impact(at: Vector2, d: Vector2, power: int, victim: Fighter = null, c := Color("#ff8a2e")) -> void:
	if victim: at = at.lerp(victim.chest(), 0.25)
	focus = at; spark_at = at; spark_power = [0.5, 0.9, 1.3, 1.8, 2.4][power]
	stop = [1, 2, 4, 6, 9][power]
	shake = [1.0, 3.0, 6.0, 11.0, 18.0][power]
	kick = [0.0, 0.008, 0.02, 0.045, 0.07][power]
	fades.split = [0.0, 0.0, 0.15, 0.4, 0.8][power]
	var sz: float = [0.4, 0.6, 0.9, 1.3, 1.8][power]
	add_fx("cut", at, sz, d.rotated(PI / 2.0 + randf_range(-0.5, 0.5)), c); add_fx("sparks", at, sz, d, c)
	if power == 4: bw_left = 5
	if victim: victim.jitter = 2.0 + power * 2.0

func ghost(n: Fighter, c := Color("#2af0c0")) -> void:
	var g: Node2D = Node2D.new(); g.z_index = n.z_index - 1; g.global_transform = n.global_transform
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/flat.gdshader"); m.set_shader_parameter("col", c)
	for k in n.parts:
		if n.parts[k] is Sprite2D and k != "heat":
			var s: Sprite2D = n.parts[k].duplicate(); s.material = m; g.add_child(s)
	world.add_child(g)
	for i in 10:
		m.set_shader_parameter("col", Color(c, 0.22 * (1.0 - i / 10.0)))
		await ticked
	g.queue_free()

func shatter(n: Fighter, push: Vector2) -> void:
	for k in n.parts:
		if n.parts[k] is Sprite2D and n.parts[k].texture:
			var s: Sprite2D = n.parts[k]; var d := Debris.new()
			var mid := s.offset + s.texture.get_size() * 0.5
			d.texture = s.texture; d.z_index = 20; world.add_child(d)
			d.modulate = Color(0.78, 0.84, 1.0); d.global_transform = s.global_transform; d.global_position = s.global_transform * mid
			d.vel = push * randf_range(0.4, 1.3) + Vector2(randf_range(-7, 7), randf_range(-13, -2)); d.spin = randf_range(-0.3, 0.3)
			fx.append(d)
	remove(n)

func _moth() -> void:
	var t := frame * 0.05
	if not moth_free and fighters.size() > 0:
		var b := fighters[0]
		moth_goal = b.chest() + Vector2(-150 * b.facing + 18 * sin(t), -190 + 16 * sin(t * 1.9))
	moth.position = moth.position.lerp(moth_goal, 0.09)
	var fl := sin(frame * 1.1) * 26.0
	moth.get_node("moth_w1").rotation_degrees = fl; moth.get_node("moth_w2").rotation_degrees = 26 + fl

func _draw_shadows() -> void:
	for n in fighters:
		var o: Vector2 = n.global_transform * n.solve(n.cur).torso.origin
		var k := clampf(1.0 + (o.y + 200.0) / 700.0, 0.35, 1.0)
		shadows.draw_set_transform(Vector2(o.x, 2), 0, Vector2(1, 0.12)); shadows.draw_circle(Vector2.ZERO, 150.0 * k * n.scale.y, Color(0.10, 0.16, 0.32, 0.42), true, -1, true)
	shadows.draw_set_transform(Vector2.ZERO)

func _draw_ribbons() -> void:
	for n in fighters:
		var pts: Array = n.trail_pts
		var c := Color("#ff8a2e") if n.kind == "b" else Color("#d3203f")
		for i in range(1, pts.size()):
			var a: Array = pts[i - 1]; var b: Array = pts[i]
			var la := clampf(1.0 - (n.clock - a[1]) / 5.0, 0.0, 1.0); var lb := clampf(1.0 - (n.clock - b[1]) / 5.0, 0.0, 1.0)
			var ia: Vector2 = a[0].lerp(a[2], la); var ib: Vector2 = b[0].lerp(b[2], lb)
			for tri in [[a[0], b[0], ib, la, lb, 0.0], [a[0], ib, ia, la, 0.0, 0.0]]:
				if absf((tri[1] - tri[0]).cross(tri[2] - tri[0])) > 1.0:
					ribbons.draw_polygon(PackedVector2Array([tri[0], tri[1], tri[2]]), PackedColorArray([Color(c, tri[3] * 0.75), Color(c, tri[4] * 0.75), Color(c, 0.0)]))
			if a[0].distance_to(b[0]) > 0.5: ribbons.draw_line(a[0], b[0], Color(1, 1, 1, lb * 0.95), 1.0 + 5.0 * lb, true)

## Her ward: a long dark hall, one huge lamp over the table, beds in rows. Snow still falls inside.
func _draw_ward() -> void:
	var o := cam.position; var far := o.x * 0.9; var near := o.x * 0.55
	for i in 24:
		var u := i / 23.0
		ward.draw_rect(Rect2(o.x - 2600, -1600 + i * 70, 5200, 72), Color("#0a0713").lerp(Color("#4a1230"), u * u))
	var c := Vector2(far + 60, -640)
	ward.draw_line(c, c + Vector2(0, -900), Color("#0d0610"), 40.0, true)
	for i in 5:      # the light it throws down
		var w := 150.0 + 70.0 * i
		ward.draw_polygon(PackedVector2Array([c + Vector2(-150, 0), c + Vector2(150, 0), c + Vector2(w * 1.9, 660), c + Vector2(-w * 1.9, 660)]), PackedColorArray([Color(1, 0.5, 0.5, 0.07), Color(1, 0.5, 0.5, 0.07), Color(1, 0.3, 0.35, 0.0), Color(1, 0.3, 0.35, 0.0)]))
	ward.draw_set_transform(c, 0.0, Vector2(1.0, 0.42))      # a wide surgical lamp, seen from below
	for i in 5: ward.draw_circle(Vector2.ZERO, 330.0 + i * 60.0, Color(1.0, 0.2, 0.28, 0.045), true, -1, true)
	ward.draw_circle(Vector2.ZERO, 300, Color("#0d0610"), true, -1, true); ward.draw_circle(Vector2.ZERO, 284, Color("#8d2338"), false, 5.0, true)
	for i in 7:
		var q := Vector2.ZERO if i == 0 else Vector2(182, 0).rotated(i * PI / 3.0 + 0.3)
		for k in [[84, Color("#4a1024")], [70, Color("#b52a3f")], [52, Color("#ff8a80")], [34, Color("#fff1ea")]]: ward.draw_circle(q, k[0], k[1], true, -1, true)
	ward.draw_set_transform(Vector2.ZERO)
	for i in range(-7, 8):      # columns and hanging sheets
		var x := far + i * 330.0 + 150.0
		if absf(x - c.x) < 400.0: continue
		ward.draw_rect(Rect2(x, -1500, 46, 1500), Color("#160a1a")); ward.draw_rect(Rect2(x + 40, -1500, 5, 1500), Color("#7a2038"))
		if i % 2 == 0:
			var p := PackedVector2Array([Vector2(x + 60, -900), Vector2(x + 280, -900)])
			for k in 9: p.append(Vector2(x + 280 - k * 27.5, -250 + 16 * sin(k * 2.1 + frame * 0.02 + i)))
			ward.draw_colored_polygon(p, Color("#2a0f24"))
	for i in range(-8, 9):      # beds, each with its small light still on
		var x := near + i * 300.0
		ward.draw_rect(Rect2(x, -104, 190, 26), Color("#0c0712")); ward.draw_rect(Rect2(x - 6, -170, 12, 170), Color("#0c0712")); ward.draw_rect(Rect2(x + 184, -132, 10, 132), Color("#0c0712"))
		ward.draw_circle(Vector2(x, -182), 34, Color(0.6, 0.9, 1.0, 0.10), true, -1, true); ward.draw_circle(Vector2(x, -182), 7, Color("#c9f2ff"), true, -1, true)
	for i in 14:
		var u := i / 13.0
		ward.draw_rect(Rect2(o.x - 2600, i * 30.0, 5200, 31), Color("#2b1026").lerp(Color("#08060e"), u))
	for i in 9: ward.draw_rect(Rect2(c.x - 190 + 14 * i * sin(i * 2.0), 6 + i * 30, 380 - 26 * i, 5), Color(1.0, 0.35, 0.42, 0.30 * (1.0 - i / 9.0)))

func _draw_flakes() -> void:
	if memory.visible: return
	for q in snow:
		q[0] += Vector2(-3.2 - q[1] * 0.7, 2.0 + q[1] * 0.6)
		if q[0].y > 500: q[0] = Vector2(randf_range(-1300, 1500), -900)
		if q[0].x < -1300: q[0].x += 2600
		var at: Vector2 = Vector2(cam.position.x, 0) + q[0]
		flakes.draw_line(at, at + Vector2(3.2 + q[1] * 0.7, -2.0 - q[1] * 0.6) * 1.3, Color(1, 1, 1, 0.75), q[1] * 0.75, true)

func _draw_memory() -> void:
	var o := cam.position
	for i in 24:
		var u := i / 23.0
		memory.draw_rect(Rect2(o.x - 2400, -1500 + i * 66, 4800, 68), Color("#0a1030").lerp(Color("#5a6fa8"), u * u))
	memory.draw_circle(Vector2(o.x + 300, -455), 185, Color("#f4f0e2"), true, -1, true)
	for h in [[0.9, -150.0, Color("#33457a"), 0.0016], [0.7, -70.0, Color("#22305c"), 0.0031]]:
		var p := PackedVector2Array([Vector2(o.x - 2400, 40)])
		for i in 61:
			var x: float = o.x - 2400 + i * 80
			var q: float = x - o.x * h[0]
			p.append(Vector2(x, h[1] - 60 * sin(q * h[3]) - 26 * sin(q * h[3] * 2.7 + 1)))
		p.append(Vector2(o.x + 2400, 40)); memory.draw_colored_polygon(p, h[2])
	memory.draw_rect(Rect2(o.x - 2400, 0, 4800, 1400), Color("#dfe7f5"))
	for s in snow:
		s[0] += Vector2(-1.6 - s[1] * 0.2, 1.2 + s[1] * 0.35)
		if s[0].y > 120: s[0] = Vector2(randf_range(-1300, 1500), -1100)
		if s[0].x < -1300: s[0].x += 2600
		memory.draw_circle(Vector2(o.x, 0) + s[0], s[1], Color(1, 1, 1, 0.85))
