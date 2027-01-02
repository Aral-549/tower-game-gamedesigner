class_name Seat2D
extends Marker2D
## Place on a bench / stool / stoop / noodle-stall seat. `facing` = direction the sitter faces (screen space).
## Position = where the sitter's HIPS go (use the seat's centre, on the ground line of the seat).
@export var facing := Vector2.DOWN
@export var kind := "bench"      # bench | stool | stoop
var occupant: Node = null

func _ready() -> void:
	add_to_group("npc_seat")
