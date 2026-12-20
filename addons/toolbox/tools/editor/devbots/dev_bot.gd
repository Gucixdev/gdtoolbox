class_name DevBot
extends Node
## One test bot with swappable modules, for 3D and 2D. It owns a CharacterBody3D or a CharacterBody2D and a list of DevModule resources
## (walk a route, measure jumps, map what can be reached, wander at random, fly a camera tour, stand as a damage dummy), and runs them one
## after another. Add it, fill `modules` in the Inspector or in code, call `await run()`, read `report()`. Nothing in your game has to
## know about it.
##   var bot := DevBot.new(); add_child(bot)
##   bot.body = player
##   bot.add_jump(); bot.add_map(); bot.add_monkey(60.0)
##   await bot.run(); print("\n".join(bot.report()))
##
## The modules never touch the body: they talk to the bot in one language that is the same in 2D and 3D. Positions are Vector3 in metres
## with y up and x to the right; a 2D body is converted (pixels_per_unit pixels to the metre). `layout_2d`: SIDE is a platformer (gravity,
## y up, z is always 0), TOP is a view from above (no gravity: the screen's x and y are x and z, y is 0).
##
## `drive` is how the body is moved:
##   KEYS    presses the keys WASD, Shift and Space (changeable below). The body's own controller does the moving, so its real speed,
##           jump and collisions are tested. Keys are global: a human playing at the same time fights the bot, and two bots share them.
##   REMOTE  the body has a `remote` property (any Object); the bot puts its DevInput there and the controller reads move, sprint and
##           jump from it instead of the keyboard. Independent of the keyboard, but the controller needs those few lines.
##           In 3D `move` is relative to the body (y -1 is forward), in 2D it is the screen's x and y.
##   SELF    the bot moves the body itself (gravity, acceleration, jump). Works on any plain CharacterBody2D/3D, with no controller and no
##           window, and several bots at once. It tests the level's geometry, not your controller's feel: set the numbers to match it.

enum Drive { KEYS, REMOTE, SELF }

signal module_done(index: int, result: Dictionary)
signal finished(results: Array[Dictionary])

## A CharacterBody3D or a CharacterBody2D.
@export var body: Node
enum Layout2D { SIDE, TOP }
@export var layout_2d := Layout2D.SIDE
@export var pixels_per_unit := 64.0
@export var modules: Array[DevModule] = []
@export var drive := Drive.KEYS
## Every random choice a module makes comes from this (DevMonkey unless it has a seed of its own): the same seed, the same run.
@export var rng_seed := 1
## Runs every module twice from the same start and compares the results; a difference is reported as NONDETERMINISTIC.
## Modules that measure time (DevFly) are left out of the comparison.
@export var check_determinism := false
## After a run the body goes back to where it stood when the run began, so the next run starts the same and gives the same report.
@export var return_home := true
@export_group("Own movement (Drive.SELF), in metres and seconds")
@export var speed := 4.5
@export var sprint_speed := 8.0
@export var jump_velocity := 5.0
@export var ground_accel := 45.0
@export var air_accel := 8.0
@export_group("Keys (Drive.KEYS)")
@export var key_forward := KEY_W
@export var key_back := KEY_S
@export var key_left := KEY_A
@export var key_right := KEY_D
@export var key_jump := KEY_SPACE
@export var key_sprint := KEY_SHIFT

var input := DevInput.new()
var results: Array[Dictionary] = []
var current: DevModule
var stopping := false
var is_2d := false
## 2D only: the direction a random walk goes in, in radians (0 is to the right).
var heading := 0.0
var _side := 1.0
var _mode := Drive.KEYS
var _down := {}

## Pick the real drive (REMOTE falls back to KEYS when the body has no `remote`) and hook up. `run` calls it.
func attach() -> void:
	assert(body != null, "DevBot: set body")
	is_2d = body is CharacterBody2D
	_mode = drive
	if drive == Drive.REMOTE:
		if "remote" in body:
			body.set("remote", input)
		else:
			push_warning("DevBot: the body has no `remote` property, using KEYS")
			_mode = Drive.KEYS
	if _mode == Drive.SELF and body.get_script() != null:
		push_warning("DevBot: the body has its own script and Drive.SELF moves it too: gravity and movement are applied twice. Use KEYS or REMOTE for a real player.")
	set_physics_process(true)

func detach() -> void:
	input.clear()
	_release_keys()
	if body != null and _mode == Drive.REMOTE and "remote" in body:
		body.set("remote", null)
	set_physics_process(false)

## Names of the modules whose two runs differed (only with check_determinism).
var nondeterministic: PackedStringArray = []

func run() -> Array[Dictionary]:
	attach()
	stopping = false
	nondeterministic = PackedStringArray()
	await settle()
	var start_pos := pos()
	var start_t = body.global_transform
	var live := modules.filter(func(x: DevModule) -> bool: return x != null and x.enabled)
	await _pass()
	if check_determinism and not stopping:
		var first: Array[String] = []
		for r in results:
			first.append(var_to_str(_rounded(r)))
		await teleport(start_pos)
		body.global_transform = start_t
		heading = 0.0
		await settle()
		await _pass()
		for i in mini(first.size(), results.size()):
			if (live[i] as DevModule).deterministic() and first[i] != var_to_str(_rounded(results[i])):
				nondeterministic.append(live[i].label())
	current = null
	if return_home:
		await teleport(start_pos)
		body.global_transform = start_t
		heading = 0.0
	detach()
	finished.emit(results)
	return results

func _pass() -> void:
	results.clear()
	for i in modules.size():
		var b := modules[i]
		if b == null or not b.enabled or stopping:
			continue
		current = b
		var r: Dictionary = await b.run(self)
		r["module"] = b.label()
		results.append(r)
		module_done.emit(i, r)

## How many things the modules found wrong (a stuck waypoint, a fall, a view over budget) plus the non-deterministic ones.
func problems() -> int:
	var n := nondeterministic.size()
	for b in modules:
		if b != null and b.enabled:
			n += b.problems()
	return n

## 0 when nothing was wrong, 1 otherwise: `quit(bot.exit_code())` makes a CI job of it.
func exit_code() -> int:
	return 0 if problems() == 0 else 1

## The report as markdown, the same for the same run: no dates, no times of day, no machine paths. Only fly's timings vary.
func report_markdown(title := "DevBot report") -> String:
	var out := PackedStringArray()
	out.append("# " + title)
	out.append("")
	out.append("seed %d, drive %s, %d modules, determinism check %s" % [rng_seed, Drive.keys()[drive], modules.filter(func(b: DevModule) -> bool: return b != null and b.enabled).size(), "on" if check_determinism else "off"])
	out.append("")
	out.append("| module | problems |")
	out.append("|---|---|")
	for b in modules:
		if b != null and b.enabled:
			out.append("| %s | %d%s |" % [b.label(), b.problems(), " (NONDETERMINISTIC)" if b.label() in nondeterministic else ""])
	out.append("")
	out.append("```")
	out.append_array(report())
	out.append("```")
	out.append("")
	out.append("**%s**: %d problems" % ["PASS" if problems() == 0 else "FAIL", problems()])
	return "\n".join(out)

## Writes the markdown report and, next to it, the results as .json (Vector3 and the like as text). Returns the markdown path.
func write_report(path: String, title := "DevBot report") -> String:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_warning("DevBot: cannot write %s" % path)
		return ""
	f.store_string(report_markdown(title) + "\n")
	f.close()
	var j := FileAccess.open(path.get_basename() + ".json", FileAccess.WRITE)
	if j != null:
		j.store_string(JSON.stringify(_jsonable(results), "\t"))
		j.close()
	return path

## Results compared to the millimetre: a body that settles on the floor differs from itself in the ninth decimal place, which is not a difference.
func _rounded(v: Variant) -> Variant:
	match typeof(v):
		TYPE_DICTIONARY:
			var d := {}
			for k in v:
				d[k] = _rounded(v[k])
			return d
		TYPE_ARRAY:
			return (v as Array).map(_rounded)
		TYPE_FLOAT:
			return snappedf(v, 0.001)
		TYPE_VECTOR2:
			return (v as Vector2).snapped(Vector2.ONE * 0.001)
		TYPE_VECTOR3:
			return (v as Vector3).snapped(Vector3.ONE * 0.001)
		_:
			return v

func _jsonable(v: Variant) -> Variant:
	match typeof(v):
		TYPE_DICTIONARY:
			var d := {}
			for k in v:
				d[str(k)] = _jsonable(v[k])
			return d
		TYPE_ARRAY:
			return (v as Array).map(_jsonable)
		TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING, TYPE_NIL:
			return v
		_:
			return str(v)

## Ends the running module early (a dummy with no end, a long monkey run).
func stop() -> void:
	stopping = true

func report() -> PackedStringArray:
	var out := PackedStringArray()
	for b in modules:
		if b != null and b.enabled:
			out.append_array(b.report())
	if not nondeterministic.is_empty():
		out.append("NONDETERMINISTIC: " + ", ".join(nondeterministic))
	return out

## One-line ways to fill `modules`; each returns the module so it can be tuned.
func add_walk(points: Array) -> DevWalk:
	var b := DevWalk.new()
	b.waypoints.assign(points)
	modules.append(b)
	return b

func add_jump() -> DevJump:
	var b := DevJump.new()
	modules.append(b)
	return b

func add_monkey(seconds := 30.0) -> DevMonkey:
	var b := DevMonkey.new()
	b.duration = seconds
	modules.append(b)
	return b

func add_map() -> DevMap:
	var b := DevMap.new()
	modules.append(b)
	return b

func add_fly() -> DevFly:
	var b := DevFly.new()
	modules.append(b)
	return b

func add_dummy(seconds := 10.0) -> DevDummy:
	var b := DevDummy.new()
	b.duration = seconds
	modules.append(b)
	return b

## A plain capsule body (0.35 x 1.8 m, a nose showing -Z) for Drive.SELF or for a bot with no player to borrow.
func make_body(at: Vector3, parent: Node = null) -> CharacterBody3D:
	var c := CharacterBody3D.new()
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	c.add_child(cs)
	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.35
	cm.height = 1.8
	mi.mesh = cm
	mi.position.y = 0.9
	c.add_child(mi)
	var nose := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.12, 0.12, 0.3)
	nose.mesh = bm
	nose.position = Vector3(0.0, 1.5, -0.4)
	c.add_child(nose)
	(parent if parent != null else get_parent()).add_child(c)
	c.global_position = at
	body = c
	is_2d = false
	return c

## The same in 2D, in the current `layout_2d`: SIDE a 0.7 x 1.8 m box standing on its feet, TOP a 0.7 m disc. `at` is in the bot's units.
func make_body_2d(at: Vector3, parent: Node = null) -> CharacterBody2D:
	var c := CharacterBody2D.new()
	var cs := CollisionShape2D.new()
	var poly := Polygon2D.new()
	var u := pixels_per_unit
	if layout_2d == Layout2D.SIDE:
		var r := RectangleShape2D.new()
		r.size = Vector2(0.7, 1.8) * u
		cs.shape = r
		cs.position.y = -0.9 * u
		poly.polygon = PackedVector2Array([Vector2(-0.35, 0.0) * u, Vector2(0.35, 0.0) * u, Vector2(0.35, -1.8) * u, Vector2(-0.35, -1.8) * u])
	else:
		var circ := CircleShape2D.new()
		circ.radius = 0.35 * u
		cs.shape = circ
		var pts := PackedVector2Array()
		for i in 16:
			pts.append(Vector2.from_angle(TAU * i / 16.0) * 0.35 * u)
		poly.polygon = pts
	c.add_child(cs)
	poly.color = Color(0.85, 0.6, 0.2)
	c.add_child(poly)
	c.motion_mode = CharacterBody2D.MOTION_MODE_GROUNDED if layout_2d == Layout2D.SIDE else CharacterBody2D.MOTION_MODE_FLOATING
	(parent if parent != null else get_parent()).add_child(c)
	body = c
	is_2d = true
	set_pos(at)
	return c

## Combat code can call this on the bot; the running module (DevDummy) keeps the books.
func take_damage(amount: float, element: StringName = &"", source: Object = null) -> void:
	if current != null and current.has_method("take_damage"):
		current.take_damage(amount, element, source)

## One physics frame; returns its length in seconds.
func step() -> float:
	await get_tree().physics_frame
	return get_physics_process_delta_time()

# ── the common language: modules use these and never the body ────────────────────────────────

## Where the body is: x right, y up, in metres (see the header for 2D).
func pos() -> Vector3:
	if not is_2d:
		return body.global_position
	return _from_px(body.global_position)

func set_pos(v: Vector3) -> void:
	body.global_position = _to_px(v) if is_2d else v

## Velocity in metres per second, in the same axes as pos().
func vel() -> Vector3:
	if not is_2d:
		return body.velocity
	var v: Vector2 = body.velocity / pixels_per_unit
	return Vector3(v.x, -v.y, 0.0) if layout_2d == Layout2D.SIDE else Vector3(v.x, 0.0, v.y)

func zero_vel() -> void:
	body.velocity = Vector2.ZERO if is_2d else Vector3.ZERO

## Standing on something. A top-down body has no gravity and always stands.
func on_floor() -> bool:
	return true if (is_2d and layout_2d == Layout2D.TOP) else body.is_on_floor()

## Can the body jump here? (3D and a 2D platformer.)
func can_jump() -> bool:
	return not (is_2d and layout_2d == Layout2D.TOP)

func _to_px(v: Vector3) -> Vector2:
	return (Vector2(v.x, -v.y) if layout_2d == Layout2D.SIDE else Vector2(v.x, v.z)) * pixels_per_unit

func _from_px(p: Vector2) -> Vector3:
	p /= pixels_per_unit
	return Vector3(p.x, -p.y, 0.0) if layout_2d == Layout2D.SIDE else Vector3(p.x, 0.0, p.y)

## Horizontal distance to a point (in a platformer, along x).
func flat_distance(point: Vector3) -> float:
	var d := point - pos()
	return Vector2(d.x, d.z).length()

## Head for a point: 3D turns the body and pushes forward, a platformer pushes left or right, top-down pushes towards it.
func steer_to(point: Vector3, sprint := false) -> void:
	var d := point - pos()
	input.sprint = sprint
	if not is_2d:
		if Vector2(d.x, d.z).length() > 0.01:
			body.rotation.y = atan2(-d.x, -d.z)
		input.move = Vector2(0.0, -1.0)
	elif layout_2d == Layout2D.SIDE:
		if absf(d.x) > 0.05:
			_side = signf(d.x)
		input.move = Vector2(_side if absf(d.x) > 0.05 else 0.0, 0.0)
	else:
		input.move = Vector2(d.x, d.z).normalized()

## Push the way the body faces (3D: forward; 2D: along `heading`); false stops pushing.
func go_forward(on := true, sprint := false) -> void:
	input.sprint = sprint
	if not on:
		input.move = Vector2.ZERO
	elif not is_2d:
		input.move = Vector2(0.0, -1.0)
	elif layout_2d == Layout2D.SIDE:
		_side = 1.0 if cos(heading) >= 0.0 else -1.0
		input.move = Vector2(_side, 0.0)
	else:
		input.move = Vector2.from_angle(heading)

## Turn by an angle in radians.
func turn(delta: float) -> void:
	if is_2d:
		heading += delta
	else:
		body.rotation.y += delta

## The unit direction the body is heading in, in pos() axes.
func ahead() -> Vector3:
	if not is_2d:
		return -body.global_transform.basis.z
	if layout_2d == Layout2D.SIDE:
		return Vector3(_side, 0.0, 0.0)
	return Vector3(cos(heading), 0.0, sin(heading))

## Is anything solid between two points (pos() axes)? The body itself does not count.
func ray_hit(a: Vector3, b: Vector3) -> bool:
	if not is_2d:
		var q := PhysicsRayQueryParameters3D.create(a, b)
		q.exclude = [body.get_rid()]
		return not body.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	var q2 := PhysicsRayQueryParameters2D.create(_to_px(a), _to_px(b))
	q2.exclude = [body.get_rid()]
	return not body.get_world_2d().direct_space_state.intersect_ray(q2).is_empty()

## A text label over the body's head (Label3D or Label); set its `text`.
func make_label() -> Node:
	var l: Node
	if is_2d:
		var lab := Label.new()
		lab.position = Vector2(-90.0, -2.6 * pixels_per_unit if layout_2d == Layout2D.SIDE else -1.0 * pixels_per_unit)
		l = lab
	else:
		var l3 := Label3D.new()
		l3.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l3.font_size = 28
		l3.pixel_size = 0.004
		l3.outline_size = 6
		l3.position.y = 2.2
		l = l3
	body.add_child(l)
	return l

## Wait until the body stands (a few frames at most) and has settled, with no velocity and no input.
func settle() -> void:
	input.clear()
	for i in 90:
		await step()
		if on_floor():
			break
	zero_vel()
	await step()

## Put the body somewhere (pos() axes) and stop it, then wait until it stands.
func teleport(to: Vector3) -> void:
	input.clear()
	set_pos(to)
	zero_vel()
	for i in 20:
		await step()
		if on_floor():
			break

func _physics_process(dt: float) -> void:
	if body == null:
		return
	if _mode == Drive.KEYS:
		_press(key_forward, input.move.y < -0.5)
		_press(key_back, input.move.y > 0.5)
		_press(key_left, input.move.x < -0.5)
		_press(key_right, input.move.x > 0.5)
		_press(key_sprint, input.sprint)
		_press(key_jump, input.jump)
	elif _mode == Drive.SELF:
		if is_2d:
			_move_2d(dt)
		else:
			_move_3d(dt)

func _move_3d(dt: float) -> void:
	var b: CharacterBody3D = body
	var on_ground := b.is_on_floor()
	if not on_ground:
		b.velocity += b.get_gravity() * dt
	elif input.jump:
		b.velocity.y = jump_velocity
	var dir := (b.global_basis * Vector3(input.move.x, 0.0, input.move.y)).normalized()
	var v := sprint_speed if input.sprint else speed
	var a := ground_accel if on_ground else air_accel
	b.velocity.x = move_toward(b.velocity.x, dir.x * v, a * dt)
	b.velocity.z = move_toward(b.velocity.z, dir.z * v, a * dt)
	b.move_and_slide()

func _move_2d(dt: float) -> void:
	var b: CharacterBody2D = body
	var u := pixels_per_unit
	var v := (sprint_speed if input.sprint else speed) * u
	if layout_2d == Layout2D.SIDE:
		var on_ground := b.is_on_floor()
		if not on_ground:
			b.velocity += b.get_gravity() * dt
		elif input.jump:
			b.velocity.y = -jump_velocity * u
		b.velocity.x = move_toward(b.velocity.x, input.move.x * v, (ground_accel if on_ground else air_accel) * u * dt)
	else:
		b.velocity = b.velocity.move_toward(input.move.normalized() * v, ground_accel * u * dt)
	b.move_and_slide()

func _press(code: Key, down: bool) -> void:
	if _down.get(code, false) == down:
		return
	_down[code] = down
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)

func _release_keys() -> void:
	for code: Key in _down.keys():
		_press(code, false)

func _exit_tree() -> void:
	_release_keys()
