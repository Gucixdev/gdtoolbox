class_name Fsm
extends Node

## Flat finite state machine. Children that are FsmState are the states; the first one (or
## `initial`) starts. For states inside states use Hfsm.
##
##   Fsm
##   |- Idle  (FsmState with a script)
##   |- Run
##   `- Jump
##
## change() inside enter()/exit() is queued and runs after the current change finishes, so a
## state can hand over to another one straight from enter() without re-entering itself.

signal changed(from: StringName, to: StringName)

@export var initial: StringName = &""
## Run update()/physics_update()/handle_input() of the current state automatically.
@export var active := true

var current: FsmState
var previous: StringName = &""
var states: Dictionary = {}

var _changing := false
var _queue: Array = []

func _ready() -> void:
	_collect()
	if Engine.is_editor_hint():
		return
	var first := initial
	if first == &"" and not states.is_empty():
		first = states.keys()[0]
	if first != &"":
		change(first)

func _collect() -> void:
	states.clear()
	for child in get_children():
		if child is FsmState:
			var state: FsmState = child
			state.machine = self
			states[state.name] = state

func has_state(state_name: StringName) -> bool:
	return states.has(state_name)

func is_in(state_name: StringName) -> bool:
	return current != null and current.name == state_name

## Move to a state. Returns false when it does not exist or is already current.
func change(to: StringName, msg: Dictionary = {}) -> bool:
	if not states.has(to):
		push_warning("Fsm %s: no state named %s" % [name, to])
		return false
	if _changing:
		_queue.append([to, msg])
		return true
	if is_in(to):
		return false
	_changing = true
	var from: StringName = current.name if current else &""
	if current:
		current._exit_state(to)
	current = states[to]
	previous = from
	current._enter_state(from, msg)
	changed.emit(from, to)
	_changing = false
	if not _queue.is_empty():
		var next: Array = _queue.pop_front()
		change(next[0], next[1])
	return true

## Go back to the state before the current one.
func back(msg: Dictionary = {}) -> bool:
	return previous != &"" and change(previous, msg)

func _process(delta: float) -> void:
	if active and current and not Engine.is_editor_hint():
		current.update(delta)

func _physics_process(delta: float) -> void:
	if active and current and not Engine.is_editor_hint():
		current.physics_update(delta)

func _unhandled_input(event: InputEvent) -> void:
	if active and current and not Engine.is_editor_hint():
		if current.handle_input(event):
			get_viewport().set_input_as_handled()
