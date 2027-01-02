class_name Stop2D
extends Marker2D
## Bus / maglev / sky-dock waiting point. Several Stop2D with the same `stop_name` form one stop.
@export var stop_name := "stop"
@export var talk_partner_slot := false
var occupant: Node = null

func _ready() -> void:
	add_to_group("npc_stop")
