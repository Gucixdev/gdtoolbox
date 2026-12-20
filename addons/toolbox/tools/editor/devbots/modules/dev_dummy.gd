class_name DevDummy
extends DevModule
## The bot stands still as a training dummy and keeps the books: every hit is logged and a label over its head shows the total, the hits
## and the damage per second over the last `window` seconds. Weapons, elements and combat numbers are checked against it without an
## enemy to fight. Hits arrive through `bot.take_damage(amount, element, source)`; the body is in the group "dummy" meanwhile.
## `duration` 0 means until `bot.stop()`. `max_health` above 0 makes it die and stand up again after `respawn_after` seconds.

signal hit(amount: float, element: StringName, source: Object)
signal died

@export var duration := 10.0
@export var max_health := 0.0
@export var respawn_after := 3.0
## Seconds the DPS is averaged over.
@export var window := 5.0

var total := 0.0
var hits := 0
var by_element := {}
var hit_log: Array[Dictionary] = []    # {t, amount, element}, newest last
var health := 0.0
var _label: Node
var _dead_until := 0.0

func label() -> String:
	return "dummy"

func run(bot: DevBot) -> Dictionary:
	total = 0.0
	hits = 0
	by_element = {}
	hit_log.clear()
	health = max_health
	_dead_until = 0.0
	bot.input.clear()
	bot.body.add_to_group("dummy")
	_label = bot.make_label()
	_refresh()
	var t := 0.0
	while (duration <= 0.0 or t < duration) and not bot.stopping:
		t += await bot.step()
		bot.input.clear()
		if _dead_until > 0.0 and Time.get_ticks_msec() * 0.001 >= _dead_until:
			_dead_until = 0.0
			health = max_health
		if Engine.get_physics_frames() % 6 == 0:
			_refresh()
	bot.body.remove_from_group("dummy")
	_label.queue_free()
	return {"total": total, "hits": hits, "dps": dps(), "by_element": by_element}

func take_damage(amount: float, element: StringName = &"", source: Object = null) -> void:
	if _dead_until > 0.0:
		return
	total += amount
	hits += 1
	by_element[element] = by_element.get(element, 0.0) + amount
	hit_log.append({"t": Time.get_ticks_msec() * 0.001, "amount": amount, "element": element})
	hit.emit(amount, element, source)
	if max_health > 0.0:
		health -= amount
		if health <= 0.0:
			_dead_until = Time.get_ticks_msec() * 0.001 + respawn_after
			died.emit()
	_refresh()

## Damage per second over the last `window` seconds.
func dps() -> float:
	var now := Time.get_ticks_msec() * 0.001
	var sum := 0.0
	for e in hit_log:
		if now - float(e["t"]) <= window:
			sum += float(e["amount"])
	return sum / window

func _refresh() -> void:
	if _label == null or not is_instance_valid(_label):
		return
	var hp := "" if max_health <= 0.0 else "  hp %d/%d" % [maxf(health, 0.0), max_health]
	_label.set("text", "Σ %d   %d hit   %d dps%s%s" % [total, hits, dps(), hp, "  (dead)" if _dead_until > 0.0 else ""])

func report() -> PackedStringArray:
	return PackedStringArray(["dummy: %d damage in %d hits, %.1f dps%s" % [total, hits, dps(), "" if by_element.is_empty() else "  " + str(by_element)]])
