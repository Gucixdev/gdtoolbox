class_name TurnBased
extends Node

## Turn order for a battle or a board game. Add actors (any Object), and the node tells you
## whose turn it is. Two modes:
##   ROUND_ROBIN  everyone acts once per round, highest `initiative` first
##   TIMELINE     an actor's next turn comes after its `delay` (smaller = sooner), like
##                ATB / CTB systems: a fast actor gets more turns
##
## An actor is anything with `initiative` (ROUND_ROBIN) or `delay` (TIMELINE) as a property or
## meta value; both default to 0. Typical loop:
##   tb.turn_started.connect(func(a): a.take_turn())      # call tb.end_turn() when it is done

signal round_started(number: int)
signal turn_started(actor: Object)
signal turn_ended(actor: Object)
signal actor_removed(actor: Object)

enum Mode { ROUND_ROBIN, TIMELINE }

@export var mode := Mode.ROUND_ROBIN

var actors: Array[Object] = []
var current: Object
var round_number := 0
var running := false

var _queue: Array[Object] = []
## TIMELINE: actor -> time its next turn happens.
var _ready_at: Dictionary = {}
var _clock := 0.0

func add(actor: Object) -> void:
	if actors.has(actor):
		return
	actors.append(actor)
	if mode == Mode.TIMELINE:
		_ready_at[actor] = _clock + _value(actor, &"delay")
	elif running:
		_queue.append(actor)

func remove(actor: Object) -> void:
	actors.erase(actor)
	_queue.erase(actor)
	_ready_at.erase(actor)
	actor_removed.emit(actor)
	if actor == current:
		current = null
		if running:
			_next()

func begin() -> void:
	if actors.is_empty():
		return
	running = true
	round_number = 0
	_clock = 0.0
	_queue.clear()
	if mode == Mode.TIMELINE:
		for a in actors:
			_ready_at[a] = _value(a, &"delay")
	_next()

func stop() -> void:
	running = false
	current = null

func end_turn() -> void:
	if not running or current == null:
		return
	var done := current
	if mode == Mode.TIMELINE:
		_ready_at[done] = _clock + maxf(_value(done, &"delay"), 0.001)
	current = null
	turn_ended.emit(done)
	_next()

## Who acts after the current one, without advancing. TIMELINE shows the next `count` turns.
func upcoming(count: int = 3) -> Array[Object]:
	var out: Array[Object] = []
	if mode == Mode.ROUND_ROBIN:
		for a in _queue:
			if out.size() < count:
				out.append(a)
		return out
	var order := actors.duplicate()
	order.sort_custom(func(a: Object, b: Object) -> bool: return _ready_at[a] < _ready_at[b])
	for a in order:
		if a != current and out.size() < count:
			out.append(a)
	return out

func _next() -> void:
	if not running or actors.is_empty():
		return
	if mode == Mode.ROUND_ROBIN:
		if _queue.is_empty():
			round_number += 1
			_queue = actors.duplicate()
			_queue.sort_custom(func(a: Object, b: Object) -> bool:
				return _value(a, &"initiative") > _value(b, &"initiative"))
			round_started.emit(round_number)
		current = _queue.pop_front()
	else:
		var soonest: Object = actors[0]
		for a in actors:
			if _ready_at[a] < _ready_at[soonest]:
				soonest = a
		_clock = _ready_at[soonest]
		current = soonest
		round_number += 1
	turn_started.emit(current)

func _value(actor: Object, key: StringName) -> float:
	if key in actor:
		return float(actor.get(key))
	if actor.has_meta(key):
		return float(actor.get_meta(key))
	return 0.0
