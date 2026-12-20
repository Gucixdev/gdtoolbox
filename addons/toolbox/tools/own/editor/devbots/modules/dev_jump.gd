class_name DevJump
extends DevModule
## Measures the body's jump (standing and running: height, distance, time in the air) from where it stands, which must be flat ground,
## and tries given jumps. MapBot reasons with `jump_height` and `jump_reach`; `calibrate` feeds it what the body really does.
## `try_from[i]` -> `try_to[i]`: runs from the first towards the second, jumping when a wall or the end of the ground is ahead, and says
## arrived, fell or timeout.

@export var do_measure := true
## Seconds of running before a running jump, so the body is at full speed.
@export var run_up := 1.0
## A try jumps when something solid is this close ahead at knee height, or the ground ends this close ahead.
@export var look_ahead := 0.9
@export var drop_check := 1.5
@export var try_from: Array[Vector3] = []
@export var try_to: Array[Vector3] = []
@export var try_timeout := 8.0

var measured := {}    # {stand_height, stand_reach, run_height, run_reach, air_time}
var tries: Array[Dictionary] = []    # {from, to, ok, reason, seconds}

func label() -> String:
	return "jump"

var skipped := ""

func run(bot: DevBot) -> Dictionary:
	measured = {}
	tries.clear()
	skipped = "" if bot.can_jump() else "a top-down body does not jump"
	if skipped != "":
		return {"skipped": skipped}
	bot.heading = 0.0
	var start := bot.pos()
	if do_measure:
		var stand := await _jump(bot, false)
		await bot.teleport(start)
		var runs := await _jump(bot, true)
		await bot.teleport(start)
		measured = {"stand_height": stand["height"], "stand_reach": stand["reach"], "run_height": runs["height"], "run_reach": runs["reach"], "air_time": runs["air"]}
	for i in mini(try_from.size(), try_to.size()):
		if bot.stopping:
			break
		var r := await _try(bot, try_from[i], try_to[i])
		r["from"] = try_from[i]
		r["to"] = try_to[i]
		tries.append(r)
	return {"measured": measured, "tries": tries}

func calibrate(map_bot: MapBot) -> void:
	if not measured.is_empty():
		map_bot.jump_height = measured["run_height"]
		map_bot.jump_reach = measured["run_reach"]

func _jump(bot: DevBot, running: bool) -> Dictionary:
	for i in 90:    # a jump from the air measures nothing: wait until the body stands
		if bot.on_floor():
			break
		await bot.step()
	if running:
		bot.go_forward(true, true)
		var t := 0.0
		while t < run_up:
			t += await bot.step()
	var from := bot.pos()
	bot.input.jump = true
	await bot.step()
	await bot.step()
	bot.input.jump = false
	var top := from.y
	var air := 0.0
	var left := false
	while air < 4.0:
		air += await bot.step()
		top = maxf(top, bot.pos().y)
		if not bot.on_floor():
			left = true
		elif left:
			break
	var land := bot.pos()
	bot.input.clear()
	return {"height": top - from.y, "reach": Vector2(land.x - from.x, land.z - from.z).length(), "air": air}

func _try(bot: DevBot, from: Vector3, to: Vector3) -> Dictionary:
	await bot.teleport(from)
	var t := 0.0
	var floor_y := minf(from.y, to.y) - 3.0
	var reason := "timeout"
	var ok := false
	while t < try_timeout and not bot.stopping:
		t += await bot.step()
		if bot.flat_distance(to) < 0.8 and absf(to.y - bot.pos().y) < 1.2 and bot.on_floor():
			ok = true
			reason = "arrived"
			break
		if bot.pos().y < floor_y:
			reason = "fell"
			break
		var on_floor := bot.on_floor()
		bot.steer_to(to, on_floor)
		if not on_floor:    # in the air: let go when the target is about half a second ahead, so a jump does not fly over it
			var v := bot.vel()
			if bot.flat_distance(to) < Vector2(v.x, v.z).length() * 0.45:
				bot.input.move = Vector2.ZERO
		bot.input.jump = on_floor and _needs_jump(bot)
	bot.input.clear()
	return {"ok": ok, "reason": reason, "seconds": t}

func _needs_jump(bot: DevBot) -> bool:
	var p := bot.pos()
	var ahead := bot.ahead()
	if bot.ray_hit(p + Vector3.UP * 0.3, p + Vector3.UP * 0.3 + ahead * look_ahead):
		return true
	return not bot.ray_hit(p + ahead * look_ahead + Vector3.UP * 0.5, p + ahead * look_ahead + Vector3.DOWN * drop_check)

func report() -> PackedStringArray:
	var out := PackedStringArray()
	if skipped != "":
		out.append("jump: skipped, " + skipped)
		return out
	if not measured.is_empty():
		out.append("jump: standing %.2f m high, running %.2f m high and %.2f m far, %.2f s in the air" % [measured["stand_height"], measured["run_height"], measured["run_reach"], measured["air_time"]])
	for r in tries:
		out.append("jump try %s -> %s: %s (%.1fs)" % [r["from"], r["to"], r["reason"], r["seconds"]])
	return out
