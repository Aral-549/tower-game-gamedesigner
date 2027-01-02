class_name CrosswalkZone2D
extends Node2D
## A painted crossing. `rect` (local) is the ROAD part. `axis` is the axis the CARS drive along ("x" or "z";
## in the iso street: "x" = along the street). People wait at the kerb until `Signals` says walk.
@export var rect := Rect2(-30, -60, 60, 120)
@export var axis := "x"

func _ready() -> void:
	add_to_group("npc_crosswalk")

func contains_global(p: Vector2, grow := 0.0) -> bool:
	return rect.grow(grow).has_point(to_local(p))
