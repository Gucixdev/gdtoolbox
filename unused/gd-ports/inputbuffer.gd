class_name InputBuffer
extends Node

## Remembers recent action presses so a fighting-game or platformer move can still fire a
## few frames late. Listed actions are recorded when pressed; consume() answers "was this
## pressed within the window?" and removes the press, so one press fires once.
##
##   if buffer.consume(&"attack") and state == IDLE: attack()
##
## Other code (a gamepad layer, AI, a test) can feed it with press().

@export var actions: Array[StringName] = [&"ui_accept"]
## Seconds a press stays available.
@export var window := 0.15

## action -> time of the latest unconsumed press, in seconds on the buffer's own clock.
var _pressed: Dictionary = {}
var _clock := 0.0

func _process(delta: float) -> void:
	_clock += delta

func _input(event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return
	for action in actions:
		if event.is_action_pressed(action, false, true):
			press(action)

func press(action: StringName) -> void:
	_pressed[action] = _clock

## Pressed within the window and not consumed yet? Does not consume.
func peek(action: StringName) -> bool:
	return _pressed.has(action) and _clock - float(_pressed[action]) <= window

## Like peek(), and removes the press when it was there.
func consume(action: StringName) -> bool:
	if not peek(action):
		return false
	_pressed.erase(action)
	return true

## Seconds since the last press, or -1 when there is none.
func age(action: StringName) -> float:
	return _clock - float(_pressed[action]) if _pressed.has(action) else -1.0

func clear() -> void:
	_pressed.clear()
