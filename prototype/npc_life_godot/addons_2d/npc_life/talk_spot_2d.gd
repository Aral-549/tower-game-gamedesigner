class_name TalkSpot2D
extends Node2D
## Two people stand `separation` px apart along local x and talk. Place on sidewalks.
@export var separation := 70.0
var occupant := [null, null]

func _ready() -> void:
	add_to_group("npc_talk")

func slot_pos(i: int) -> Vector2:
	return global_position + Vector2((-0.5 if i == 0 else 0.5) * separation, 0).rotated(global_rotation)
