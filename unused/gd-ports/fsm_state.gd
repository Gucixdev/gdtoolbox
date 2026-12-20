class_name FsmState
extends Node

## One state of an Fsm or Hfsm. Put it as a child of the machine, extend it and override the
## hooks you need. Names are the keys: the node name is what change("Idle") looks up.
##
## Hooks (all optional): enter(prev, msg), exit(next), update(delta), physics_update(delta),
## handle_input(event) -> bool (return true when the event is used, it stops bubbling).
## The signals carry the same data for code that does not want a script per state.

signal entered(prev: StringName, msg: Dictionary)
signal exited(next: StringName)

## The Fsm or Hfsm that owns this state, set by the machine.
var machine: Node

func enter(_prev: StringName, _msg: Dictionary) -> void:
	pass

func exit(_next: StringName) -> void:
	pass

func update(_delta: float) -> void:
	pass

func physics_update(_delta: float) -> void:
	pass

func handle_input(_event: InputEvent) -> bool:
	return false

## Ask the machine to move to another state: change(&"Idle") or, in an Hfsm, change(&"Combat/Attack").
func change(to: StringName, msg: Dictionary = {}) -> bool:
	if machine == null:
		return false
	return machine.change(to, msg)

## Called by the machine, so the script hook and the signal always both fire.
func _enter_state(prev: StringName, msg: Dictionary) -> void:
	enter(prev, msg)
	entered.emit(prev, msg)

func _exit_state(next: StringName) -> void:
	exit(next)
	exited.emit(next)
