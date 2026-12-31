class_name Debris
extends Sprite2D
var vel := Vector2.ZERO
var spin := 0.0
var age := 0
func tick() -> bool:
	age += 1
	vel.y += 0.9
	global_position += vel; rotation += spin
	if global_position.y > -14 and vel.y > 0:
		global_position.y = -14; vel = Vector2(vel.x * 0.6, -vel.y * 0.35); spin *= 0.5
	if age > 40: modulate.a -= 0.08
	return modulate.a > 0.05
