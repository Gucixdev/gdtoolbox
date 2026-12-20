class_name DevWalk
extends DevModule
## Walks the body through `waypoints` and says which it reached. It jumps when it has stopped moving (a kerb, a low wall), so a point
## behind a wall it cannot climb is reported STUCK and the body is put on the point, so the rest of the route is still tested.

@export var waypoints: Array[Vector3] = []
## Horizontal distance and height difference that count as "there".
@export var arrive_radius := 0.7
@export var arrive_height := 1.6
@export var timeout := 30.0
@export var sprint := true
## Every `unstick_every` seconds a bot that moved less than `unstick_min` metres jumps.
@export var unstick_every := 0.35
@export var unstick_min := 0.6

var points: Array[Dictionary] = []    # {index, at, ok, seconds, stopped_at}

func label() -> String:
	return "walk"

func run(bot: DevBot) -> Dictionary:
	points.clear()
	for i in waypoints.size():
		if bot.stopping:
			break
		points.append(await _go(bot, i, waypoints[i]))
	bot.input.clear()
	return {"failed": failed(), "total": points.size(), "points": points}

func _go(bot: DevBot, i: int, target: Vector3) -> Dictionary:
	var t := 0.0
	var check := 0.0
	var last := bot.pos()
	var ok := false
	while t < timeout and not bot.stopping:
		var dt := await bot.step()
		t += dt
		var d := target - bot.pos()
		if Vector2(d.x, d.z).length() < arrive_radius and absf(d.y) < arrive_height:
			ok = true
			break
		bot.steer_to(target, sprint)
		check += dt
		if check > unstick_every:
			var p := bot.pos()
			bot.input.jump = bot.can_jump() and Vector2(p.x - last.x, p.z - last.z).length() < unstick_min
			last = p
			check = 0.0
	bot.input.clear()
	var r := {"index": i, "at": target, "ok": ok, "seconds": t, "stopped_at": bot.pos()}
	if not ok:
		await bot.teleport(target)
	return r

func problems() -> int:
	return failed()

func failed() -> int:
	return points.filter(func(r: Dictionary) -> bool: return not r["ok"]).size()

func report() -> PackedStringArray:
	var out := PackedStringArray()
	for r in points:
		if r["ok"]:
			out.append("walk ok    #%d %s  (%.1fs)" % [r["index"], r["at"], r["seconds"]])
		else:
			out.append("walk STUCK #%d %s  at %s" % [r["index"], r["at"], r["stopped_at"]])
	out.append("walk done: %d of %d failed" % [failed(), points.size()])
	return out
