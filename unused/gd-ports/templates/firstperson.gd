class_name FirstPersonController
extends CharacterBody3D

## First-person body. Add a Camera3D as a child (or set `camera`); the body turns left and right,
## the camera pitches. Mouse is captured while it runs; Escape (ui_cancel) releases it.
## WASD-style movement from four actions, jump, sprint.

@export var camera: Camera3D
@export var walk_speed := 5.0
@export var sprint_speed := 8.0
@export var jump_speed := 5.0
@export var acceleration := 40.0
@export var air_control := 0.3
@export var mouse_sensitivity := 0.0022
@export var pitch_limit := 85.0
@export var capture_mouse := true
@export var forward_action: StringName = &"ui_up"
@export var back_action: StringName = &"ui_down"
@export var left_action: StringName = &"ui_left"
@export var right_action: StringName = &"ui_right"
@export var jump_action: StringName = &"ui_accept"
## Empty = no sprint.
@export var sprint_action: StringName = &""

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
var _pitch := 0.0

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	if camera == null:
		for child in get_children():
			if child is Camera3D:
				camera = child
	if capture_mouse:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		look(event.relative)
	elif event.is_action_pressed(&"ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and capture_mouse:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

## Turn by a mouse delta in pixels.
func look(relative: Vector2) -> void:
	rotate_y(-relative.x * mouse_sensitivity)
	_pitch = clampf(_pitch - relative.y * mouse_sensitivity, deg_to_rad(-pitch_limit), deg_to_rad(pitch_limit))
	if camera:
		camera.rotation.x = _pitch

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var input := Input.get_vector(left_action, right_action, forward_action, back_action)
	var sprint := sprint_action != &"" and Input.is_action_pressed(sprint_action)
	velocity = step(velocity, delta, input, is_on_floor(), Input.is_action_just_pressed(jump_action), sprint)
	move_and_slide()

## input.y < 0 is forward, as Input.get_vector gives it.
func step(v: Vector3, delta: float, input: Vector2, on_floor: bool, jump: bool, sprint: bool) -> Vector3:
	var wish := (global_transform.basis * Vector3(input.x, 0.0, input.y)).normalized() * (sprint_speed if sprint else walk_speed)
	var rate := acceleration * (1.0 if on_floor else air_control) * delta
	v.x = move_toward(v.x, wish.x, rate)
	v.z = move_toward(v.z, wish.z, rate)
	if not on_floor:
		v.y -= gravity * delta
	elif jump:
		v.y = jump_speed
	return v
