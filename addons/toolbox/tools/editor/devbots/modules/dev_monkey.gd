class_name DevMonkey
extends DevModule
## A soak test: random keys for `duration` seconds. It does not know the level; it wanders, jumps, turns and sprints, like a player who
## does not read the signs. Run it for minutes after a change to movement or collision and read the report.
##   falls      the body dropped below `kill_y` (a hole in the world); it is put back on the last ground and goes on
##   stuck      it pushed forward for `stuck_time` seconds and moved less than `stuck_min` metres; the place is listed
##   launched   the speed went above `max_speed`: something threw the body, a physics bug or a bad collider
##   cells      how many 2 m cells it visited, a rough measure of how much of the level it covered
## The same `rng_seed` gives the same wandering, so a finding can be run again.

@export var duration := 30.0
## -1 means the bot's own `rng_seed`.
@export var rng_seed := -1
## Below this height a body counts as fallen out of the world. 0 means 60 m under where it started.
@export var kill_y := 0.0
@export var max_speed := 40.0
@export var stuck_time := 2.5
@export var stuck_min := 0.4
@export var jump_rate := 0.6    # jumps per second on average while on the ground
@export var cell := 2.0

var summary := {}

func label() -> String:
	return "monkey"

func run(bot: DevBot) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = bot.rng_seed if rng_seed < 0 else rng_seed
	bot.heading = 0.0
	var floor_kill := kill_y if kill_y != 0.0 else bot.pos().y - 60.0
	var t := 0.0
	var next_turn := 0.0
	var safe := bot.pos()
	var safe_t := 0.0
	var anchor := bot.pos()
	var anchor_t := 0.0
	var last := bot.pos()
	var distance := 0.0
	var jumps := 0
	var cells := {}
	var falls: Array[Vector3] = []
	var stuck: Array[Vector3] = []
	var launched: Array[Vector3] = []
	var jump_until := 0.0
	while t < duration and not bot.stopping:
		var dt := await bot.step()
		t += dt
		if t >= next_turn:
			bot.turn(rng.randf_range(-0.6, 0.6) if rng.randf() < 0.7 else rng.randf_range(-3.14, 3.14))
			bot.go_forward(rng.randf() < 0.92, rng.randf() < 0.5)
			next_turn = t + rng.randf_range(0.3, 1.6)
		if t >= jump_until:
			bot.input.jump = false
			if bot.can_jump() and bot.on_floor() and rng.randf() < jump_rate * dt:
				bot.input.jump = true
				jump_until = t + 0.1
				jumps += 1
		var p := bot.pos()
		distance += Vector2(p.x - last.x, p.z - last.z).length()
		last = p
		cells[Vector3i(floori(p.x / cell), floori(p.y / 3.0), floori(p.z / cell))] = true
		if p.y < floor_kill:
			falls.append(p)
			await bot.teleport(safe)
			anchor = bot.pos()
			anchor_t = t
			continue
		if bot.vel().length() > max_speed and (launched.is_empty() or launched[-1].distance_to(p) > 4.0):
			launched.append(p)
		if bot.on_floor() and t - safe_t > 1.0:
			safe = p
			safe_t = t
		if t - anchor_t > stuck_time:
			if Vector2(p.x - anchor.x, p.z - anchor.z).length() < stuck_min and (stuck.is_empty() or stuck[-1].distance_to(p) > 2.0):
				stuck.append(p)
				bot.turn(rng.randf_range(1.5, 3.0))    # get out of the corner and go on
			anchor = p
			anchor_t = t
	bot.input.clear()
	summary = {"seconds": t, "distance": distance, "jumps": jumps, "cells": cells.size(), "falls": falls, "stuck": stuck, "launched": launched}
	return summary

## Falls, stuck places and launches. Cells visited are information, not a problem.
func problems() -> int:
	if summary.is_empty():
		return 0
	return summary["falls"].size() + summary["stuck"].size() + summary["launched"].size()

func report() -> PackedStringArray:
	var out := PackedStringArray()
	if summary.is_empty():
		return out
	out.append("monkey: %.0fs, %.0f m walked, %d jumps, %d cells visited" % [summary["seconds"], summary["distance"], summary["jumps"], summary["cells"]])
	for k in ["falls", "stuck", "launched"]:
		var a: Array = summary[k]
		out.append("monkey %-8s %d%s" % [k, a.size(), "" if a.is_empty() else "  " + ", ".join(a.slice(0, 5).map(func(v: Vector3) -> String: return str(v.snapped(Vector3.ONE * 0.1))))])
	return out
