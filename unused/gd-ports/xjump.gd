class_name XJump
extends CoyoteJump

## CoyoteJump plus extra jumps in the air and variable height. `max_air_jumps` = 1 is the
## double jump. Releasing the button while still rising cuts the jump short, so a tap is a hop
## and a hold is a full jump.

signal air_jumped(count: int)

@export var max_air_jumps := 1
## Speed of the extra jumps, 0 = same as jump_speed.
@export var air_jump_speed := 0.0
## While rising, letting go of the button multiplies the upward speed by this. 1 = no cut.
@export_range(0.0, 1.0) var release_cut := 0.5

var air_jumps_used := 0

## Pure decision for one frame, see CoyoteJump.step(). Returns 0 nothing, 1 ground jump, 2 air jump.
func step_x(delta: float, on_floor: bool, pressed: bool) -> int:
	if on_floor:
		air_jumps_used = 0
	if step(delta, on_floor, pressed):
		return 1
	if pressed and not on_floor and _coyote <= 0.0 and air_jumps_used < max_air_jumps:
		air_jumps_used += 1
		_buffer = 0.0
		return 2
	return 0

func _physics_process(delta: float) -> void:
	if not enabled or Engine.is_editor_hint():
		return
	var body := get_parent()
	if not (body is CharacterBody2D or body is CharacterBody3D):
		return
	var kind := step_x(delta, body.is_on_floor(), Input.is_action_just_pressed(jump_action))
	if kind == 1:
		perform(body)
	elif kind == 2:
		var up = body.up_direction
		var speed := air_jump_speed if air_jump_speed > 0.0 else jump_speed
		body.velocity = body.velocity.slide(up) + up * speed
		air_jumped.emit(air_jumps_used)
	if release_cut < 1.0 and Input.is_action_just_released(jump_action):
		var up2 = body.up_direction
		var rise: float = body.velocity.dot(up2)
		if rise > 0.0:
			body.velocity -= up2 * rise * (1.0 - release_cut)
