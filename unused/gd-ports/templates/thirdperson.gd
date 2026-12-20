class_name ThirdPersonController
extends CharacterBody3D

## Third-person body with an orbiting camera. The body walks relative to the camera and turns
## toward where it goes. It builds its own SpringArm3D + Camera3D under a pivot at runtime, so
## the camera does not clip through walls and nothing has to be set up in the scene.

@export var walk_speed := 5.0
@export var jump_speed := 5.0
@export var acceleration := 30.0
@export var turn_speed := 12.0
@export var mouse_sensitivity := 0.003
@export var arm_length := 4.0
@export var pivot_height := 1.5
@export var pitch_min := -60.0
@export var pitch_max := 30.0
@export var forward_action: StringName = &"ui_up"
@export var back_action: StringName = &"ui_down"
@export var left_action: StringName = &"ui_left"
@export var right_action: StringName = &"ui_right"
@export var jump_action: StringName = &"ui_accept"
## The mesh or model that turns toward the movement. Empty = the body itself does not turn.
@export var model: Node3D

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
var pivot: Node3D
var arm: SpringArm3D
var camera: Camera3D
var _yaw := 0.0
var _pitch := deg_to_rad(-15.0)

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	pivot = Node3D.new()
	pivot.name = "CameraPivot"
	pivot.top_level = true
	add_child(pivot)
	arm = SpringArm3D.new()
	arm.spring_length = arm_length
	arm.add_excluded_object(get_rid())
	pivot.add_child(arm)
	camera = Camera3D.new()
	arm.add_child(camera)
	camera.make_current()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_apply_camera()

func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		orbit(event.relative)
	elif event.is_action_pressed(&"ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func orbit(relative: Vector2) -> void:
	_yaw -= relative.x * mouse_sensitivity
	_pitch = clampf(_pitch - relative.y * mouse_sensitivity, deg_to_rad(pitch_min), deg_to_rad(pitch_max))
	_apply_camera()

func _apply_camera() -> void:
	if pivot:
		pivot.rotation = Vector3(_pitch, _yaw, 0.0)

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if pivot:
		pivot.global_position = global_position + Vector3.UP * pivot_height
	var input := Input.get_vector(left_action, right_action, forward_action, back_action)
	velocity = step(velocity, delta, input, is_on_floor(), Input.is_action_just_pressed(jump_action))
	move_and_slide()
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	if model and flat.length() > 0.1:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-flat.x, -flat.z), turn_speed * delta)

## Walk direction is relative to the camera yaw. input.y < 0 is forward.
func step(v: Vector3, delta: float, input: Vector2, on_floor: bool, jump: bool) -> Vector3:
	var wish := Basis(Vector3.UP, _yaw) * Vector3(input.x, 0.0, input.y)
	wish = wish.normalized() * walk_speed
	v.x = move_toward(v.x, wish.x, acceleration * delta)
	v.z = move_toward(v.z, wish.z, acceleration * delta)
	if not on_floor:
		v.y -= gravity * delta
	elif jump:
		v.y = jump_speed
	return v
