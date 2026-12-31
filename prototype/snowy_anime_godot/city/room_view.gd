class_name RoomView
extends Control
## A 2D room: one full-screen anime picture, a walk floor, a door out, and a
## character drawn to the room's height. Emits exited(next_room or "").

signal exited(next_room: String)

const SPEED := 0.32                # picture heights per second
var rooms: Dictionary
var room := ""
var cfg: Dictionary
var pic: TextureRect
var who: Node2D
var prompt: Label
var pos := Vector2(0.5, 0.8)       # 0-1 of the picture
var fade: ColorRect
var busy := false


func _init(rooms_data: Dictionary) -> void:
	rooms = rooms_data
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.02, 0.02, 0.04)
	add_child(bg)
	pic = TextureRect.new()
	pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(pic)
	who = Node2D.new()
	add_child(who)
	_make_char()
	prompt = Label.new()
	prompt.add_theme_font_size_override("font_size", 28)
	prompt.add_theme_color_override("font_outline_color", Color.BLACK)
	prompt.add_theme_constant_override("outline_size", 7)
	add_child(prompt)
	fade = ColorRect.new()
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.color = Color(0, 0, 0, 0)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fade)


func _make_char() -> void:
	# simple stand-in, 1 unit tall, feet at (0,0); scaled to the room's char_h
	var parts := [
		[[-0.14, 0.0], [-0.04, 0.0], [-0.05, -0.36], [-0.13, -0.36], Color(0.16, 0.17, 0.2)],
		[[0.04, 0.0], [0.14, 0.0], [0.13, -0.36], [0.05, -0.36], Color(0.16, 0.17, 0.2)],
		[[-0.2, -0.33], [0.2, -0.33], [0.17, -0.8], [-0.17, -0.8], Color(0.22, 0.27, 0.24)],
		[[-0.26, -0.45], [-0.18, -0.45], [-0.17, -0.78], [-0.24, -0.76], Color(0.22, 0.27, 0.24)],
		[[0.18, -0.45], [0.26, -0.45], [0.24, -0.76], [0.17, -0.78], Color(0.55, 0.58, 0.62)],
	]
	var shadow := Polygon2D.new()
	var sp := PackedVector2Array()
	for i in 16:
		sp.append(Vector2(cos(TAU * i / 16) * 0.24, sin(TAU * i / 16) * 0.06))
	shadow.polygon = sp
	shadow.color = Color(0, 0, 0.1, 0.35)
	who.add_child(shadow)
	for p in parts:
		var pg := Polygon2D.new()
		pg.polygon = PackedVector2Array([Vector2(p[0][0], p[0][1]), Vector2(p[1][0], p[1][1]), Vector2(p[2][0], p[2][1]), Vector2(p[3][0], p[3][1])])
		pg.color = p[4]
		who.add_child(pg)
	var head := Polygon2D.new()
	var hp := PackedVector2Array()
	for i in 20:
		hp.append(Vector2(cos(TAU * i / 20) * 0.1, -0.9 + sin(TAU * i / 20) * 0.11))
	head.polygon = hp
	head.color = Color(0.93, 0.78, 0.66)
	who.add_child(head)
	var hair := Polygon2D.new()
	var hr := PackedVector2Array()
	for i in 11:
		var a := PI + PI * i / 10.0
		hr.append(Vector2(cos(a) * 0.12, -0.93 + sin(a) * 0.12))
	hair.polygon = hr
	hair.color = Color(0.08, 0.07, 0.07)
	who.add_child(hair)


func get_cfg(r: String) -> Dictionary:
	var c: Dictionary = rooms["_default"].duplicate(true)
	if rooms.has(r):
		c.merge(rooms[r], true)
	return c


func enter(r: String, at_exit := true) -> void:
	room = r
	cfg = get_cfg(r)
	# windows repainted to show this borough outside (Kaggle window_views_v1), if present
	var wv := "res://art/_windows/" + r
	if FileAccess.file_exists(wv):
		pic.texture = ImageTexture.create_from_image(Image.load_from_file(wv))
	else:
		pic.texture = load("res://art/" + r)
	var e: Array = cfg["exit"]
	pos = Vector2(e[0], e[1]) if at_exit else _floor_center()
	pos = _clamp_to_floor(pos.lerp(_floor_center(), 0.12))
	visible = true
	busy = false
	fade.color.a = 1.0
	create_tween().tween_property(fade, "color:a", 0.0, 0.35)


func _floor() -> PackedVector2Array:
	var pa := PackedVector2Array()
	for p in cfg["floor"]:
		pa.append(Vector2(p[0], p[1]))
	return pa


func _floor_center() -> Vector2:
	var c := Vector2.ZERO
	var f := _floor()
	for p in f:
		c += p
	return c / f.size()


func _clamp_to_floor(p: Vector2) -> Vector2:
	var f := _floor()
	if Geometry2D.is_point_in_polygon(p, f):
		return p
	var best := p
	var bd := 1e9
	for i in f.size():
		var c := Geometry2D.get_closest_point_to_segment(p, f[i], f[(i + 1) % f.size()])
		if c.distance_to(p) < bd:
			bd = c.distance_to(p)
			best = c
	return best.lerp(_floor_center(), 0.01)


## Picture rect on screen (the picture keeps its shape, centred).
func _pic_rect() -> Rect2:
	var vs := size
	var ts := Vector2(16, 9)
	if pic.texture:
		ts = pic.texture.get_size()
	var s: float = min(vs.x / ts.x, vs.y / ts.y)
	var d := ts * s
	return Rect2((vs - d) * 0.5, d)


func _spots() -> Array:
	var out := [{"at": cfg["exit"], "to": cfg.get("exit_to_room", ""), "name": cfg.get("exit_name", "Go outside")}]
	for l in cfg.get("links", []):
		out.append(l)
	return out


func _process(dt: float) -> void:
	if not visible:
		return
	var inp := Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_up", "ui_down"))
	if Input.is_physical_key_pressed(KEY_A): inp.x -= 1
	if Input.is_physical_key_pressed(KEY_D): inp.x += 1
	if Input.is_physical_key_pressed(KEY_W): inp.y -= 1
	if Input.is_physical_key_pressed(KEY_S): inp.y += 1
	var r := _pic_rect()
	if not busy and inp != Vector2.ZERO:
		var step := inp.limit_length(1.0) * SPEED * dt
		step.x *= r.size.y / r.size.x
		var nxt := pos + step
		if Geometry2D.is_point_in_polygon(nxt, _floor()):
			pos = nxt
		elif Geometry2D.is_point_in_polygon(Vector2(nxt.x, pos.y), _floor()):
			pos.x = nxt.x
		elif Geometry2D.is_point_in_polygon(Vector2(pos.x, nxt.y), _floor()):
			pos.y = nxt.y
	# further back = a little smaller
	var f := _floor()
	var top := 1.0
	var bot := 0.0
	for p in f:
		top = min(top, p.y)
		bot = max(bot, p.y)
	var depth: float = clamp((pos.y - top) / max(bot - top, 0.01), 0.0, 1.0)
	var h: float = cfg["char_h"] * r.size.y * lerp(0.82, 1.0, depth)
	who.position = r.position + pos * r.size
	who.scale = Vector2(h, h)
	if inp.x != 0:
		who.scale.x = h * sign(inp.x)
	var near = null
	for sp in _spots():
		if pos.distance_to(Vector2(sp["at"][0], sp["at"][1])) < 0.09:
			near = sp
	prompt.text = ("E  " + near["name"]) if near != null else ""
	prompt.position = who.position + Vector2(-60, -h - 44)
	set_meta("near", near)


func _unhandled_input(ev: InputEvent) -> void:
	if not visible or busy or not (ev is InputEventKey and ev.pressed and not ev.echo):
		return
	if ev.keycode == KEY_E:
		var near = get_meta("near", null)
		if near != null:
			busy = true
			get_viewport().set_input_as_handled()
			var tw := create_tween()
			tw.tween_property(fade, "color:a", 1.0, 0.3)
			tw.tween_callback(func():
				if near.get("to", "") != "":
					enter(near["to"], false)
				else:
					visible = false
					fade.color.a = 0.0
					exited.emit(""))
