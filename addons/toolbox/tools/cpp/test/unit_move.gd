extends Node2D
var goal := Vector2(-1, -1)
func move_to(p: Vector2) -> void:
	goal = p
