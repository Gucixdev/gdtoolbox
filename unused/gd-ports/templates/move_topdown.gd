class_name TopDownMover
extends CharacterBody2D

## Top-down body: eight-way walk with acceleration, optional dash. Speed does not grow on the
## diagonals. `facing` is the last non-zero direction, useful for animations and attacks.

signal dashed

@export var speed := 180.0
@export var acceleration := 1400.0
@export var friction := 1600.0
@export var dash_speed := 520.0
@export var dash_time := 0.15
@export var dash_cooldown := 0.6
@export var left_action: StringName = &"ui_left"
@export var right_action: StringName = &"ui_right"
@export var up_action: StringName = &"ui_up"
@export var down_action: StringName = &"ui_down"
## Empty = no dash.
@export var dash_action: StringName = &""

var facing := Vector2.DOWN
var _dash_left := 0.0
var _cooldown := 0.0

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var input := Input.get_vector(left_action, right_action, up_action, down_action)
	if dash_action != &"" and Input.is_action_just_pressed(dash_action):
		dash(input)
	velocity = step(velocity, delta, input)
	move_and_slide()

func dash(direction: Vector2) -> bool:
	if _cooldown > 0.0:
		return false
	var dir := direction if direction != Vector2.ZERO else facing
	velocity = dir.normalized() * dash_speed
	_dash_left = dash_time
	_cooldown = dash_cooldown
	dashed.emit()
	return true

func step(v: Vector2, delta: float, input: Vector2) -> Vector2:
	_cooldown = maxf(_cooldown - delta, 0.0)
	if input != Vector2.ZERO:
		facing = input.normalized()
	if _dash_left > 0.0:
		_dash_left -= delta
		return v
	if input != Vector2.ZERO:
		return v.move_toward(input * speed, acceleration * delta)
	return v.move_toward(Vector2.ZERO, friction * delta)
