class_name RtsController
extends Node2D

## Mouse control for a real-time strategy game in 2D: drag a box to select units, right-click to
## order them somewhere, left-click a single unit to pick it, Shift adds to the selection.
##
## A unit is any Node2D in the group `unit_group` ("units" by default). If it has set_selected(bool)
## it is told when it is picked; orders go to move_to(Vector2) when present, otherwise
## the unit's global_position is set directly. Selected units spread into a grid around the
## clicked point so they do not stack.
##
## The selection box is drawn by this node, so it is placed in the scene root (not under the
## camera) and draws in world space.

signal selection_changed(units: Array)
signal order_given(units: Array, target: Vector2)

@export var unit_group: StringName = &"units"
@export var select_button := MOUSE_BUTTON_LEFT
@export var order_button := MOUSE_BUTTON_RIGHT
## Pixels the pointer must move before a click becomes a box.
@export var drag_threshold := 6.0
@export var formation_spacing := 32.0
@export var box_color := Color(0.3, 1.0, 0.3, 0.9)

var selected: Array[Node2D] = []
var _dragging := false
var _start := Vector2.ZERO
var _now := Vector2.ZERO

func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return
	if event is InputEventMouseButton:
		var pos := get_global_mouse_position()
		if event.button_index == select_button:
			if event.pressed:
				_start = pos
				_now = pos
				_dragging = true
			elif _dragging:
				_dragging = false
				_release(pos, event.shift_pressed)
				queue_redraw()
		elif event.button_index == order_button and event.pressed:
			order(pos)
	elif event is InputEventMouseMotion and _dragging:
		_now = get_global_mouse_position()
		queue_redraw()

func _release(pos: Vector2, additive: bool) -> void:
	if _start.distance_to(pos) < drag_threshold:
		var unit := unit_at(pos)
		select_units([unit] if unit else [], additive)
	else:
		select_rect(Rect2(_start, pos - _start).abs(), additive)

func units() -> Array[Node2D]:
	var out: Array[Node2D] = []
	for n in get_tree().get_nodes_in_group(unit_group):
		if n is Node2D:
			out.append(n)
	return out

func unit_at(pos: Vector2, radius: float = 20.0) -> Node2D:
	var best: Node2D = null
	var best_d := radius
	for u in units():
		var d := u.global_position.distance_to(pos)
		if d <= best_d:
			best = u
			best_d = d
	return best

func select_rect(rect: Rect2, additive: bool = false) -> void:
	var picked: Array = []
	for u in units():
		if rect.has_point(u.global_position):
			picked.append(u)
	select_units(picked, additive)

func select_units(list: Array, additive: bool = false) -> void:
	if not additive:
		for u in selected:
			_mark(u, false)
		selected.clear()
	for u in list:
		if not selected.has(u):
			selected.append(u)
			_mark(u, true)
	selection_changed.emit(selected)

func _mark(unit: Node2D, on: bool) -> void:
	if is_instance_valid(unit) and unit.has_method(&"set_selected"):
		unit.set_selected(on)

## Send the selected units to `target`, spread into a square grid centred on it.
func order(target: Vector2) -> void:
	selected = selected.filter(func(u: Node2D) -> bool: return is_instance_valid(u))
	if selected.is_empty():
		return
	var spots := formation(target, selected.size())
	for i in selected.size():
		var u := selected[i]
		if u.has_method(&"move_to"):
			u.move_to(spots[i])
		else:
			u.global_position = spots[i]
	order_given.emit(selected, target)

func formation(center: Vector2, n: int) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var side := ceili(sqrt(float(n)))
	var origin := center - Vector2(side - 1, side - 1) * formation_spacing * 0.5
	for i in n:
		out.append(origin + Vector2(i % side, i / side) * formation_spacing)
	return out

func _draw() -> void:
	if _dragging and _start.distance_to(_now) >= drag_threshold:
		var rect := Rect2(to_local(_start), to_local(_now) - to_local(_start)).abs()
		draw_rect(rect, Color(box_color, 0.15))
		draw_rect(rect, box_color, false, 1.0)
