extends Node2D
## Placeholder player: a dark coat silhouette with a faint pink rim, drawn in code.
## Origin is at the feet. About 200 px tall (doors are about 250 px).

var facing := 1.0
var phase := 0.0
var speed_now := 0.0

const BODY := Color(0.05, 0.05, 0.12)
const RIM := Color(0.62, 0.32, 0.52)  # opaque, dim pink rim
const SHADOW := Color(0.03, 0.03, 0.07)


func move(dir: float, speed: float, delta: float) -> void:
	var target := dir * speed
	speed_now = move_toward(speed_now, target, 1600.0 * delta)
	position.x += speed_now * delta
	if dir != 0.0:
		facing = sign(dir)
	phase += abs(speed_now) * delta * 0.032
	queue_redraw()


func _draw() -> void:
	var f := facing
	var moving: float = clamp(abs(speed_now) / 200.0, 0.0, 1.0)
	var swing := sin(phase) * 18.0 * moving
	var bob: float = abs(cos(phase)) * 3.0 * moving
	# soft shadow on the wet pavement
	draw_set_transform(Vector2(0, 2), 0, Vector2(1, 0.18))
	draw_circle(Vector2.ZERO, 40, SHADOW)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	# legs
	draw_line(Vector2(-4, -88 - bob), Vector2(-4 + swing, 0), BODY, 13)
	draw_line(Vector2(4, -88 - bob), Vector2(4 - swing, 0), BODY, 13)
	# long coat
	var coat := PackedVector2Array([
		Vector2(-20 * f, -165 - bob), Vector2(18 * f, -165 - bob),
		Vector2(24 * f, -70 - bob), Vector2(-26 * f, -66 - bob)])
	draw_colored_polygon(coat, BODY)
	# arms
	draw_line(Vector2(-14 * f, -158 - bob), Vector2(-14 * f - swing * 0.7, -92 - bob), BODY, 10)
	draw_line(Vector2(14 * f, -158 - bob), Vector2(14 * f + swing * 0.7, -94 - bob), BODY, 10)
	# head + hood
	draw_circle(Vector2(2 * f, -182 - bob), 15, BODY)
	# rim light on the back edge (the neon side)
	draw_line(Vector2(-20 * f, -164 - bob), Vector2(-26 * f, -68 - bob), RIM, 2)
	draw_arc(Vector2(2 * f, -182 - bob), 15, PI * 0.6 if f > 0 else -PI * 0.4,
			PI * 1.3 if f > 0 else PI * 0.3, 10, RIM, 2)
