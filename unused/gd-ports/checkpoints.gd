class_name Checkpoints
extends Node

## Registry of respawn points. Activate one by id, respawn any node at the latest. Works for 2D
## (Node2D, Vector2 positions) and 3D (Node3D) because it stores plain transforms and positions.
##
##   checkpoints.activate(&"bridge", player.global_position)
##   checkpoints.respawn(player)
##   checkpoints.watch(area, &"bridge")       # the first body in group "player" activates it
##
## data() / restore() give a Dictionary for a save file, see the SaveSystem tool.

signal activated(id: StringName)
signal respawned(node: Node, id: StringName)

@export var player_group: StringName = &"player"
## Only a later checkpoint replaces the current one when true, an earlier one is ignored.
@export var forward_only := false

var current: StringName = &""
var _points: Dictionary = {}
var _order: Array[StringName] = []

func activate(id: StringName, position: Variant) -> bool:
	if forward_only and current != &"" and _order.has(id) and _order.find(id) < _order.find(current):
		return false
	if not _points.has(id):
		_order.append(id)
	_points[id] = position
	var changed := current != id
	current = id
	if changed:
		activated.emit(id)
	return changed

func has_point(id: StringName) -> bool:
	return _points.has(id)

func position_of(id: StringName) -> Variant:
	return _points.get(id, null)

## Put a Node2D or Node3D at the current checkpoint. Returns false when there is none.
func respawn(node: Node) -> bool:
	if current == &"" or not _points.has(current):
		return false
	var where: Variant = _points[current]
	if node is Node2D and where is Vector2:
		node.global_position = where
	elif node is Node3D and where is Vector3:
		node.global_position = where
	else:
		return false
	if "velocity" in node:
		node.velocity = node.velocity * 0.0
	respawned.emit(node, current)
	return true

## An Area2D or Area3D becomes a checkpoint at its own position.
func watch(area: Node, id: StringName) -> void:
	area.body_entered.connect(func(body: Node) -> void:
		if body.is_in_group(player_group):
			activate(id, area.global_position))

func data() -> Dictionary:
	return {"current": String(current), "order": _order.map(func(i: StringName) -> String: return String(i)),
		"points": _points.duplicate()}

func restore(saved: Dictionary) -> void:
	_points = saved.get("points", {}).duplicate()
	_order.clear()
	for i in saved.get("order", []):
		_order.append(StringName(i))
	current = StringName(saved.get("current", ""))
