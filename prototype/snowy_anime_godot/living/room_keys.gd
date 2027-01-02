extends RoomView
## The city's own room view, steered through controls.gd (city/ files stay as they are). Walking is the same as there.
var g

func _init(d: Dictionary) -> void:
	super(d)

func _process(dt: float) -> void:
	if not visible:
		return
	var inp: Vector2 = g.keys.move() if g.keys != null else Vector2.ZERO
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
	var top := 1.0
	var bot := 0.0
	for p in _floor():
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

## the original listens for E: it gets one, whatever key the player uses
func _unhandled_input(ev: InputEvent) -> void:
	if not visible or busy or g.title or not g.keys.hit(ev, "use"):
		return
	var e := InputEventKey.new()
	e.keycode = KEY_E
	e.pressed = true
	super(e)
