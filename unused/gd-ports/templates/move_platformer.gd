class_name PlatformerMover
extends CharacterBody2D

## Side-scroller body: run with acceleration, gravity, jump. Drop it on a CharacterBody2D with a
## CollisionShape2D and it plays. For coyote time, a buffered press and double jumps add an XJump
## child, which then owns the jump; set `own_jump` to false in that case.

@export var run_speed := 220.0
@export var acceleration := 1600.0
@export var friction := 1800.0
@export var air_control := 0.6
@export var jump_speed := 420.0
@export var gravity_scale := 1.0
@export var max_fall_speed := 900.0
## false when a CoyoteJump or XJump child handles jumping.
@export var own_jump := true
@export var left_action: StringName = &"ui_left"
@export var right_action: StringName = &"ui_right"
@export var jump_action: StringName = &"ui_accept"

var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity", 980.0)

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	velocity = step(velocity, delta, Input.get_axis(left_action, right_action), is_on_floor(),
			own_jump and Input.is_action_just_pressed(jump_action))
	move_and_slide()

## One tick of movement as a pure function of the inputs, so it can be tested and reused.
func step(v: Vector2, delta: float, axis: float, on_floor: bool, jump: bool) -> Vector2:
	var control := 1.0 if on_floor else air_control
	if axis != 0.0:
		v.x = move_toward(v.x, axis * run_speed, acceleration * control * delta)
	else:
		v.x = move_toward(v.x, 0.0, friction * control * delta)
	if not on_floor:
		v.y = minf(v.y + gravity * gravity_scale * delta, max_fall_speed)
	elif jump:
		v.y = -jump_speed
	return v
