extends Node2D
## Calm screen-space rain: thin, steady streaks. No flashes, no lightning.
## Opaque, dim lines (owner: nothing see-through); nearer drops are a little lighter.

const COUNT := 160
const VIEW := Vector2(1920, 1080)
var drops := []  # [pos: Vector2, len: float, speed: float, color: Color]


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in COUNT:
		var depth := rng.randf()
		drops.append([Vector2(rng.randf() * VIEW.x, rng.randf() * VIEW.y),
				lerp(14.0, 30.0, depth), lerp(520.0, 980.0, depth),
				Color(0.17, 0.17, 0.27).lerp(Color(0.33, 0.32, 0.46), depth)])


func _process(delta: float) -> void:
	if not visible:
		return
	for d in drops:
		d[0] += Vector2(-0.12, 1.0) * d[2] * delta
		if d[0].y > VIEW.y + 40:
			d[0].y -= VIEW.y + 80
			d[0].x = fposmod(d[0].x + 397.0, VIEW.x + 200.0) - 100.0
	queue_redraw()


func _draw() -> void:
	for d in drops:
		var p: Vector2 = d[0]
		draw_line(p, p + Vector2(-0.12, 1.0) * d[1], d[3], 1.0)
