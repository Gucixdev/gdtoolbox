class_name DevInput
extends RefCounted
## What a bot asks of its body this physics frame. Modules write it, DevBot turns it into movement.
## `move` is like Input.get_vector: x right, y back (so forward is -1), in the body's own frame.
var move := Vector2.ZERO
var sprint := false
var jump := false

func clear() -> void:
	move = Vector2.ZERO
	sprint = false
	jump = false
