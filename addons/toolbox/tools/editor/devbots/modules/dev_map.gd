class_name DevMap
extends DevModule
## Where can the body go? Floods everything its capsule can reach from where it stands (on foot, with a jump, with a little more than a
## jump) and reports ways out of the map, shortcuts past what the level meant to be in the way, and skips a small change to movement
## would open. This is MapBot's analysis as a module, so DevBot is the only thing you add. With `calibrate_from_jump` it uses the jump
## the body really does, measured by a DevJump that ran before this one in the same bot (put DevJump first).
##   void        the capsule can walk off an edge into nothing: a way out of the map  (a problem)
##   outside     reachable ground outside `bounds`, if you set them                    (a problem)
##   jump_only   reachable only by jumping: a shortcut                                 (listed)
##   glitch      reachable only with `glitch_margin` more than a jump                  (listed)
## `must_walk_to` and `must_jump_to` are places that have to be reachable (a bonfire, a door, the boss arena); one that is not is a problem.

@export var cell := 0.5
@export var glitch_margin := 0.5
@export var max_cells := 150000
@export var step_height := 0.45
@export var jump_height := 1.2
@export var jump_reach := 3.0
@export var bounds := AABB()
@export var extra_starts: Array[Vector3] = []
@export var must_walk_to: Array[Vector3] = []
@export var must_jump_to: Array[Vector3] = []
@export var calibrate_from_jump := true
## Count jump-only shortcuts and glitch skips as problems too (off: only listed).
@export var shortcuts_are_problems := false

var findings: Array = []
var unreachable: Array[Dictionary] = []    # {at, needs, got}
var truncated := false
var cells_used := 0
var calibrated := false

func label() -> String:
	return "map"

var skipped := ""

func run(bot: DevBot) -> Dictionary:
	skipped = "the analysis is 3D only" if bot.is_2d else ""
	if skipped != "":
		return {"skipped": skipped}
	var m := MapBot.new()
	m.cell = cell
	m.glitch_margin = glitch_margin
	m.max_cells = max_cells
	m.step_height = step_height
	m.jump_height = jump_height
	m.jump_reach = jump_reach
	m.bounds = bounds
	m.extra_starts = extra_starts
	for c in bot.body.get_children():
		if c is CollisionShape3D and c.shape is CapsuleShape3D:
			m.radius = c.shape.radius
			m.height = c.shape.height
	calibrated = false
	if calibrate_from_jump:
		for b in bot.modules:
			if b is DevJump and not b.measured.is_empty():
				b.calibrate(m)
				calibrated = true
	jump_height = m.jump_height
	jump_reach = m.jump_reach
	var host := bot.body.get_parent()
	host.add_child(m)
	m.global_position = bot.pos()
	await bot.step()
	await bot.step()
	findings = m.analyze().duplicate()
	truncated = m.truncated
	cells_used = m.cells_used
	unreachable.clear()
	for p in must_walk_to:
		if not m.can_reach(p, 0):
			unreachable.append({"at": p, "needs": "walk", "got": m.reach_report(p)})
	for p in must_jump_to:
		if not m.can_reach(p, 1):
			unreachable.append({"at": p, "needs": "jump", "got": m.reach_report(p)})
	m.queue_free()
	return {"findings": findings.size(), "kinds": _kinds(), "unreachable": unreachable.size(), "cells": cells_used, "truncated": truncated}

func _kinds() -> Dictionary:
	var d := {}
	for f in findings:
		d[f["kind"]] = d.get(f["kind"], 0) + 1
	return d

func problems() -> int:
	var k := _kinds()
	var n := int(k.get("void", 0)) + int(k.get("outside", 0)) + unreachable.size()
	if shortcuts_are_problems:
		n += int(k.get("jump_only", 0)) + int(k.get("glitch", 0))
	return n

func report() -> PackedStringArray:
	var out := PackedStringArray()
	if skipped != "":
		out.append("map: skipped, " + skipped)
		return out
	var k := _kinds()
	out.append("map: %d cells%s, jump %.2f m high %.2f m far%s: %d void, %d outside, %d jump-only, %d glitch" % [cells_used, " (TRUNCATED, incomplete)" if truncated else "", jump_height, jump_reach, " (measured)" if calibrated else "", k.get("void", 0), k.get("outside", 0), k.get("jump_only", 0), k.get("glitch", 0)])
	for f in findings.slice(0, 12):
		out.append("map %-9s %s" % [f["kind"], f["detail"]])
	if findings.size() > 12:
		out.append("map ... and %d more" % (findings.size() - 12))
	for u in unreachable:
		out.append("map UNREACHABLE %s needs %s, got %s" % [u["at"], u["needs"], u["got"]])
	return out
