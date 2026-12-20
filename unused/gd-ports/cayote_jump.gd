class_name CoyoteJump
extends Node

## Jump feel for a CharacterBody2D or CharacterBody3D parent: coyote time (a short window to
## still jump after walking off a ledge) and jump buffering (a press just before landing is
## remembered and fires on touchdown). It also performs the jump, so nothing else is needed:
## add it as a child of the body, set `jump_speed`, keep moving the body yourself.
##
## The file name keeps the original spelling, the class is CoyoteJump.

signal jumped

@export var jump_action: StringName = &"ui_accept"
## Speed along up_direction given to the body on a jump.
@export var jump_speed := 400.0
## Seconds after leaving the floor that a jump still works.
@export var coyote_time := 0.1
## Seconds a press is remembered while in the air.
@export var buffer_time := 0.1
@export var enabled := true

var _coyote := 0.0
var _buffer := 0.0
var _was_on_floor := false
var _jumping := false

## Decide what happens this frame. Pure, so it can be tested without a body.
## Returns true when a jump should be performed now.
func step(delta: float, on_floor: bool, pressed: bool) -> bool:
	if on_floor:
		_coyote = coyote_time
		_jumping = false
	else:
		_coyote = maxf(_coyote - delta, 0.0)
	_buffer = buffer_time if pressed else maxf(_buffer - delta, 0.0)
	_was_on_floor = on_floor
	if _buffer > 0.0 and _coyote > 0.0 and not _jumping:
		_buffer = 0.0
		_coyote = 0.0
		_jumping = true
		return true
	return false

func _physics_process(delta: float) -> void:
	if not enabled or Engine.is_editor_hint():
		return
	var body := get_parent()
	if not (body is CharacterBody2D or body is CharacterBody3D):
		return
	if step(delta, body.is_on_floor(), Input.is_action_just_pressed(jump_action)):
		perform(body)

## Give the body its jump velocity: whatever moves it along up_direction is replaced.
func perform(body: Node) -> void:
	var up = body.up_direction
	body.velocity = body.velocity.slide(up) + up * jump_speed
	jumped.emit()
