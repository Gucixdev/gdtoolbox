@tool
class_name HitboxFrames
extends Node2D

## Per-frame hitboxes from an animation. Add it under a Hitbox next to an AnimatedSprite2D (or
## set `sprite`), then describe, for each animation and frame number, the rectangles that hurt.
## While that animation plays, the Hitbox gets one CollisionShape2D per rectangle on the active
## frames and is switched off on the others.
##
## `boxes` is  { "attack": { 2: [Rect2(0, -8, 24, 16)], 3: [Rect2(0, -8, 32, 16)] } }
## in the Hitbox's local pixels (flip_h mirrors them around its origin). The editor draws the current frame's
## rectangles on the sprite while you scrub, so you can place them by eye: set the values in the
## `boxes` property of the inspector, or call set_box() from a tool script.

@export var sprite: AnimatedSprite2D
@export var boxes: Dictionary = {}
@export var preview := true:
	set(value):
		preview = value
		_refresh_preview()

var _hitbox: Hitbox
var _shapes: Array[CollisionShape2D] = []

func _ready() -> void:
	_hitbox = get_parent() as Hitbox
	if sprite == null and _hitbox != null:
		for sibling in _hitbox.get_parent().get_children():
			if sibling is AnimatedSprite2D:
				sprite = sibling
	if sprite == null:
		return
	sprite.frame_changed.connect(_on_frame)
	sprite.animation_changed.connect(_on_frame)
	_on_frame()

## Rectangles for an animation frame, [] when there are none.
func rects(animation: StringName, frame: int) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var per_anim: Dictionary = boxes.get(String(animation), boxes.get(animation, {}))
	for r in per_anim.get(frame, []):
		out.append(r)
	return out

func set_box(animation: StringName, frame: int, rect_list: Array[Rect2]) -> void:
	var per_anim: Dictionary = boxes.get(String(animation), {})
	if rect_list.is_empty():
		per_anim.erase(frame)
	else:
		per_anim[frame] = rect_list
	boxes[String(animation)] = per_anim
	_on_frame()

func _on_frame() -> void:
	if sprite == null:
		return
	var list := rects(sprite.animation, sprite.frame)
	if not Engine.is_editor_hint() and _hitbox != null:
		_apply(list)
	_refresh_preview()

func _apply(list: Array[Rect2]) -> void:
	for shape in _shapes:
		shape.queue_free()
	_shapes.clear()
	for r in list:
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		var local := r
		if sprite.flip_h:
			local = Rect2(-r.position.x - r.size.x, r.position.y, r.size.x, r.size.y)
		rect.size = local.size
		shape.shape = rect
		shape.position = local.position + local.size * 0.5
		_hitbox.add_child(shape)
		_shapes.append(shape)
	_hitbox.active = not list.is_empty()

func _refresh_preview() -> void:
	if Engine.is_editor_hint() and is_inside_tree():
		queue_redraw()

func _draw() -> void:
	if not Engine.is_editor_hint() or not preview or sprite == null:
		return
	for r in rects(sprite.animation, sprite.frame):
		draw_rect(r, Color(1, 0.2, 0.2, 0.35))
		draw_rect(r, Color(1, 0.2, 0.2), false, 1.0)
