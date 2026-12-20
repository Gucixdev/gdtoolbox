class_name Hfsm
extends FsmState

## Hierarchical state machine. An Hfsm is a state that holds states, so they nest:
##
##   Hfsm            (root: no FsmState parent, it drives everything)
##   |- Grounded     (Hfsm, initial = Idle)
##   |  |- Idle
##   |  `- Run
##   `- Air          (Hfsm)
##      |- Rise
##      `- Fall
##
## change("Grounded/Run") takes a path of names from the root. A path that ends on an Hfsm
## continues into its `initial` (or its first child) until it reaches a leaf. Only the part of the
## path that differs from the active one is left and entered: Grounded/Idle -> Grounded/Run exits
## Idle and enters Run, Grounded stays active. update() and physics_update() run for every active
## state from the root down; handle_input() runs from the leaf up and stops at the first true.

signal changed(from: StringName, to: StringName)

@export var initial: StringName = &""
@export var active := true

## Active states, root side first, leaf last. Empty until the machine started.
var chain: Array[FsmState] = []

var _children: Dictionary = {}
var _changing := false
var _queue: Array = []

func _ready() -> void:
	_collect()
	if Engine.is_editor_hint() or not _is_root():
		return
	var first := _first_child_name(self)
	if first != &"":
		change(first)

func _is_root() -> bool:
	return not (get_parent() is FsmState)

func _collect() -> void:
	_children.clear()
	for child in get_children():
		if child is FsmState:
			var state: FsmState = child
			state.machine = _root()
			_children[state.name] = state

func _root() -> Hfsm:
	var node: Node = self
	while node.get_parent() is FsmState:
		node = node.get_parent()
	return node as Hfsm

func _first_child_name(node: Hfsm) -> StringName:
	if node.initial != &"" and node._children.has(node.initial):
		return node.initial
	if node._children.is_empty():
		return &""
	return node._children.keys()[0]

## Path of the active leaf, "Grounded/Run", or "" before the start.
func current_path() -> String:
	var parts: PackedStringArray = []
	for state in chain:
		parts.append(String(state.name))
	return "/".join(parts)

func is_in(path: String) -> bool:
	var now := current_path()
	return now == path or now.begins_with(path + "/")

## Resolve a path to the full chain of states, leaf included, or [] when a name is missing.
func _resolve(path: String) -> Array[FsmState]:
	var out: Array[FsmState] = []
	var level: Hfsm = _root()
	var parts := path.split("/", false)
	for i in parts.size():
		if level == null or not level._children.has(parts[i]):
			return []
		var state: FsmState = level._children[parts[i]]
		out.append(state)
		level = state as Hfsm
	# the path ended on a composite: walk down its initial states
	while level != null:
		var next := _first_child_name(level)
		if next == &"":
			break
		var state: FsmState = level._children[next]
		out.append(state)
		level = state as Hfsm
	return out

func change(to: StringName, msg: Dictionary = {}) -> bool:
	if not _is_root():
		return machine.change(to, msg)
	var target := _resolve(String(to))
	if target.is_empty():
		push_warning("Hfsm %s: no state at path %s" % [name, to])
		return false
	if _changing:
		_queue.append([to, msg])
		return true
	var common := 0
	while common < chain.size() and common < target.size() and chain[common] == target[common]:
		common += 1
	if common == target.size() and common == chain.size():
		return false
	_changing = true
	var from := current_path()
	var leaving: Array[FsmState] = chain.slice(common)
	leaving.reverse()
	for state in leaving:
		state._exit_state(StringName(to))
	chain = chain.slice(0, common)
	for i in range(common, target.size()):
		chain.append(target[i])
		target[i]._enter_state(StringName(from), msg)
	changed.emit(StringName(from), StringName(current_path()))
	_changing = false
	if not _queue.is_empty():
		var next: Array = _queue.pop_front()
		change(next[0], next[1])
	return true

func _process(delta: float) -> void:
	if _is_root() and active and not Engine.is_editor_hint():
		for state in chain:
			state.update(delta)

func _physics_process(delta: float) -> void:
	if _is_root() and active and not Engine.is_editor_hint():
		for state in chain:
			state.physics_update(delta)

func _unhandled_input(event: InputEvent) -> void:
	if not _is_root() or not active or Engine.is_editor_hint():
		return
	for i in range(chain.size() - 1, -1, -1):
		if chain[i].handle_input(event):
			get_viewport().set_input_as_handled()
			return
