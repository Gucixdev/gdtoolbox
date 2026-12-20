class_name FrameBuffer
extends Node

## Ring buffer of recent physics frames for chosen nodes and properties: rewind time, replay a
## ghost, show a kill-cam, undo a hit-stop. Every physics frame it stores the values of
## `properties` for each node in `targets`; rewind() plays them back, newest first.
##
##   targets = [player, enemy];  properties = ["global_position", "velocity"]
##   buffer.start_rewind()       # hold the rewind button: one stored frame is restored per tick
##   buffer.stop_rewind()
##
## Memory is capacity * targets * properties values, nothing else.

signal rewind_started
signal rewind_finished

## Frames kept (60 per second of history at the default physics rate).
@export var capacity := 300
@export var targets: Array[Node] = []
@export var properties: PackedStringArray = ["global_position"]
## Frames restored per physics tick while rewinding.
@export var rewind_speed := 1
@export var recording := true

var rewinding := false

## Oldest first. Each entry is an Array with one Dictionary per target.
var _frames: Array = []

func frame_count() -> int:
	return _frames.size()

func record() -> void:
	var snap: Array = []
	for target in targets:
		var values := {}
		if is_instance_valid(target):
			for prop in properties:
				values[prop] = target.get(prop)
		snap.append(values)
	_frames.append(snap)
	if _frames.size() > capacity:
		_frames.pop_front()

## Apply the frame `ago` ticks back (0 = the newest) without removing anything.
func apply(ago: int) -> bool:
	if ago < 0 or ago >= _frames.size():
		return false
	var snap: Array = _frames[_frames.size() - 1 - ago]
	for i in mini(snap.size(), targets.size()):
		if not is_instance_valid(targets[i]):
			continue
		for prop in snap[i]:
			targets[i].set(prop, snap[i][prop])
	return true

func start_rewind() -> void:
	if rewinding or _frames.is_empty():
		return
	rewinding = true
	rewind_started.emit()

func stop_rewind() -> void:
	if rewinding:
		rewinding = false
		rewind_finished.emit()

func clear() -> void:
	_frames.clear()

## One tick of whatever mode is on. Public so a test or a custom loop can drive it.
func tick() -> void:
	if rewinding:
		for i in rewind_speed:
			if _frames.is_empty():
				break
			apply(0)
			_frames.pop_back()
		if _frames.is_empty():
			stop_rewind()
	elif recording:
		record()

func _physics_process(_delta: float) -> void:
	if not Engine.is_editor_hint():
		tick()
