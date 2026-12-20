class_name MapBot
extends Node3D
## A bot that knows the player's body and checks the map with it. Two jobs, one node:
##
## 1. In the game (a safety net): point `guard` at the player. If the body falls below `kill_y` or leaves `bounds`, it is put back at the last
##    place it stood on solid ground, and `rescued` is emitted. No void deaths from a hole nobody noticed.
##
## 2. In the editor or a headless run: `await analyze()` flood-fills everything the player's capsule can reach from this node's position
##    (walking, stepping up kerbs, dropping off ledges), then again with jumping, then with a little more than a jump (the margin that
##    ledge grabs, crouch jumps or a lucky bounce add). It answers:
##      void       the capsule can walk off an edge into nothing: a way out of the map
##      outside    reachable ground outside `bounds`: a way out you can stand on
##      jump_only  reachable only by jumping: a shortcut past whatever the level meant to be in the way
##      glitch     reachable only with `glitch_margin` more than a jump: a skip that a small change to movement would open
##    and `can_reach(point)` / `reach_report(point)` tell whether a point was reached and by which pass.
##
## The capsule and the step / jump numbers default to this project's player; copy them from yours. Uses only physics queries: no player
## needed, and the level has to be in the tree with its colliders built (wait a couple of physics frames after loading).

signal rescued(from: Vector3, to: Vector3)

@export_group("Body")
@export var radius := 0.35
@export var height := 1.8
@export var step_height := 0.45
@export var jump_height := 1.2
@export var jump_reach := 3.0
@export var floor_max_angle_deg := 50.0
@export_group("Guard (in the game)")
@export var guard: NodePath
@export var kill_y := -200.0
## Leave empty (size 0) for no horizontal limit.
@export var bounds := AABB()
@export_group("Analysis")
## Grid step in metres. 1.0 is quick but misses passages narrower than about 1.3 m (it reports them as blocked); 0.5 is the default.
@export var cell := 0.5
## What a ledge grab or a crouch jump might add to a normal jump.
@export var glitch_margin := 0.5
## Per pass. A pass that hits it is incomplete: `truncated` is set and the report says so.
@export var max_cells := 150000
@export var max_drop := 60.0
@export var extra_starts: Array[Vector3] = []

var findings: Array = []
var passes: Array[Dictionary] = []   # [walk, jump, glitch]: key -> feet position
var cells_used := 0
var truncated := false
var _exclude: Array[RID] = []   # characters standing in the level (the player) are not ground

var _space: PhysicsDirectSpaceState3D
var _shape: CapsuleShape3D
var _q: PhysicsShapeQueryParameters3D
var _safe := Vector3.ZERO
var _ray_missed := false   # set by _floor: the ray hit nothing at all (a real void), as opposed to hitting only unstandable ground
var _safe_t := 0.0
const NONE := Vector3(INF, INF, INF)

# ── guard ────────────────────────────────────────────────────────────────────

func _ready() -> void:
	set_physics_process(not Engine.is_editor_hint() and not guard.is_empty())

func _physics_process(dt: float) -> void:
	var body := get_node_or_null(guard) as CharacterBody3D
	if body == null:
		return
	var p := body.global_position
	var out := p.y < kill_y or (bounds.size != Vector3.ZERO and not bounds.has_point(p))
	if out:
		if _safe != Vector3.ZERO:
			body.global_position = _safe
			body.velocity = Vector3.ZERO
			rescued.emit(p, _safe)
		return
	_safe_t += dt
	if body.is_on_floor() and _safe_t > 0.5:
		_safe_t = 0.0
		_safe = p

# ── analysis ─────────────────────────────────────────────────────────────────

func analyze() -> Array:
	findings.clear()
	passes.clear()
	cells_used = 0
	truncated = false
	_space = get_world_3d().direct_space_state
	_shape = CapsuleShape3D.new()
	_shape.radius = radius - 0.02
	_shape.height = height
	_q = PhysicsShapeQueryParameters3D.new()
	_q.shape = _shape
	_q.margin = 0.0
	_q.collide_with_areas = false
	_exclude.clear()
	for n in get_tree().root.find_children("*", "CollisionObject3D", true, false):
		if n is CharacterBody3D or n is RigidBody3D:
			_exclude.append(n.get_rid())
	_q.exclude = _exclude
	var starts: Array[Vector3] = [global_position]
	starts.append_array(extra_starts)
	var specs := [[0.0, 0.0, "walk"], [jump_height, jump_reach, "jump"], [jump_height + glitch_margin, jump_reach + 1.0, "glitch"]]
	for s in specs:
		passes.append(_flood(starts, s[0], s[1], s[2] == "walk"))
	_diff(passes[0], passes[1], "jump_only", "reachable only by jumping")
	_diff(passes[1], passes[2], "glitch", "reachable with %.2f m more than a jump" % glitch_margin)
	return findings

func can_reach(p: Vector3, pass_index := 1) -> bool:
	return _near(passes[pass_index], p) != NONE if pass_index < passes.size() else false

## "walk", "jump", "glitch" or "no": the cheapest way the capsule gets within a cell of `p`.
func reach_report(p: Vector3) -> String:
	for i in passes.size():
		if _near(passes[i], p) != NONE:
			return ["walk", "jump", "glitch"][i]
	return "no"

func _key(p: Vector3) -> Vector3i:
	return Vector3i(roundi(p.x / cell), roundi(p.y * 2.0), roundi(p.z / cell))

func _near(visited: Dictionary, p: Vector3) -> Vector3:
	for dy in [0, 1, -1, 2, -2, 3, -3]:
		for dx in [0, 1, -1]:
			for dz in [0, 1, -1]:
				var k := Vector3i(roundi(p.x / cell) + dx, roundi(p.y * 2.0) + dy, roundi(p.z / cell) + dz)
				if visited.has(k):
					return visited[k]
	return NONE

func _fits(feet: Vector3) -> bool:
	_q.transform = Transform3D(Basis(), feet + Vector3(0, height * 0.5 + 0.03, 0))
	return _space.intersect_shape(_q, 1).is_empty()

## True when the capsule can travel from feet position a to b without touching anything.
func _clear(a: Vector3, b: Vector3) -> bool:
	_q.transform = Transform3D(Basis(), a + Vector3(0, height * 0.5 + 0.03, 0))
	_q.motion = b - a
	var r := _space.cast_motion(_q)
	_q.motion = Vector3.ZERO
	return r.size() == 2 and r[0] >= 0.999

## Highest standable floor at (x, z) at or below y_from, no deeper than `depth`. NONE when there is none (void).
func _floor(x: float, z: float, y_from: float, depth: float) -> Vector3:
	var from := Vector3(x, y_from, z)
	var ray := PhysicsRayQueryParameters3D.create(from, from - Vector3(0, depth, 0))
	ray.exclude = _exclude
	var min_n := cos(deg_to_rad(floor_max_angle_deg))
	_ray_missed = false
	for i in 4:
		var h := _space.intersect_ray(ray)
		if h.is_empty():
			_ray_missed = i == 0   # a miss after an unstandable hit is only the retry ray leaving the ground, not a void
			return NONE
		if (h.normal as Vector3).y >= min_n and _fits(h.position):
			return h.position
		ray.from = h.position - Vector3(0, 0.05, 0)
		if ray.from.y <= ray.to.y:
			return NONE
	return NONE

func _flood(starts: Array[Vector3], jump_h: float, jump_r: float, walk_only: bool) -> Dictionary:
	var visited := {}
	var queue: Array[Vector3] = []
	for s in starts:
		var f := _floor(s.x, s.z, s.y + 1.0, 4.0)
		if f != NONE:
			visited[_key(f)] = f
			queue.append(f)
	var head := 0
	var done := 0
	var dirs: Array[Vector2] = []
	for i in 8:
		dirs.append(Vector2.from_angle(i * PI / 4.0))
	while head < queue.size():
		if done >= max_cells:
			truncated = true
			break
		var p := queue[head]
		head += 1
		done += 1
		cells_used += 1
		for d in dirs:
			var step := d * cell
			var found := _walk_step(p, step)
			if found.is_empty() and jump_h > 0.0:
				found = _jump_step(p, d, jump_h, jump_r)
			if found.is_empty():
				continue
			if found.has("void"):
				if walk_only:
					_add("void", found.void, "walking off the edge here leaves the map (no floor within %.0f m)" % max_drop)
				continue
			var f: Vector3 = found.to
			if bounds.size != Vector3.ZERO and not bounds.has_point(f):
				if walk_only:
					_add("outside", f, "reachable ground outside the bounds")
				continue
			var k := _key(f)
			if not visited.has(k):
				visited[k] = f
				queue.append(f)
	return visited

func _walk_step(p: Vector3, step: Vector2) -> Dictionary:
	var tx := p.x + step.x
	var tz := p.z + step.y
	var slope_rise := tan(deg_to_rad(floor_max_angle_deg)) * step.length()
	var f := _floor(tx, tz, p.y + maxf(step_height, slope_rise) + 0.05, maxf(step_height, slope_rise) + 0.05 + max_drop)
	if f == NONE:
		# a void only when the ray found nothing AND the capsule can really get there; a ray that starts inside a solid also "finds nothing"
		if _ray_missed:
			var at := Vector3(tx, p.y + step_height, tz)
			if _fits(at) and _clear(p + Vector3(0, step_height, 0), at):
				return {"void": Vector3(tx, p.y, tz)}
		return {}
	var rise := f.y - p.y
	var lift := step_height
	if rise > step_height + 0.02:
		# higher than a kerb: fine only on a continuous slope the player may stand on (the middle of the step lies on the line)
		if rise > slope_rise + 0.02:
			return {}
		var mid := _floor(p.x + step.x * 0.5, p.z + step.y * 0.5, p.y + rise + 0.05, rise + 0.1 + max_drop)
		if mid == NONE or absf(mid.y - (p.y + f.y) * 0.5) > 0.12:
			return {}
		lift = rise + 0.02
	var lifted := p + Vector3(0, lift, 0)
	if not _fits(lifted):
		return {}
	if not _clear(lifted, Vector3(tx, lifted.y, tz)):
		return {}
	return {"to": f}

func _jump_step(p: Vector3, d: Vector2, jump_h: float, reach: float) -> Dictionary:
	var top := p + Vector3(0, jump_h, 0)
	if not _fits(top):
		return {}
	var best := {}
	var dist := cell
	while dist <= reach + 0.001:
		var over := Vector3(p.x + d.x * dist, top.y, p.z + d.y * dist)
		if not _clear(top, over):
			break
		var f := _floor(over.x, over.z, top.y, jump_h + max_drop)
		if f != NONE and f.y > p.y + step_height + 0.02 and f.y <= top.y:
			best = {"to": f}
			break   # the nearest ledge is what the jump lands on
		dist += cell
	return best

func _diff(a: Dictionary, b: Dictionary, kind: String, why: String) -> void:
	var seen := {}
	for k in b:
		if a.has(k):
			continue
		var p: Vector3 = b[k]
		if _near(a, p) != NONE:
			continue
		var c := Vector3i(roundi(p.x / 4.0), roundi(p.y / 2.0), roundi(p.z / 4.0))
		if seen.has(c):
			continue
		seen[c] = true
		_add(kind, p, why)

func _add(kind: String, p: Vector3, why: String) -> void:
	for f in findings:
		if f.kind == kind and (f.at as Vector3).distance_to(p) < 4.0:
			return
	findings.append({"kind": kind, "node": name, "at": p, "detail": "%s at (%.1f, %.1f, %.1f)" % [why, p.x, p.y, p.z]})
