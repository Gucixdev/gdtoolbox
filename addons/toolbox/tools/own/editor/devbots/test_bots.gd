extends SceneTree
## godot --headless --path . --script addons/toolbox/tools/own/editor/devbots/test_bots.gd
## DevBot and its modules in all three drives, against a tiny world: KEYS and REMOTE drive stand-in controllers that read keys / a
## `remote` object like a first-person player, SELF moves a plain body.

class Ctl extends CharacterBody3D:
	var remote: Object    # KEYS bots leave it null; a REMOTE bot puts its DevInput here
	var speed := 5.0
	var sprint := 8.0
	var jump := 5.0
	var g := 14.0
	func _physics_process(dt: float) -> void:
		velocity.y -= g * dt
		var m := Vector2.ZERO
		var run := false
		var jmp := false
		if remote != null:
			m = remote.move
			run = remote.sprint
			jmp = remote.jump
		else:
			m = Vector2(float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)), float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W)))
			run = Input.is_key_pressed(KEY_SHIFT)
			jmp = Input.is_key_pressed(KEY_SPACE)
		if is_on_floor() and jmp:
			velocity.y = jump
		var dir := (basis * Vector3(m.x, 0.0, m.y)).normalized()
		var s := sprint if run else speed
		velocity.x = dir.x * s
		velocity.z = dir.z * s
		move_and_slide()

## A module that is random on purpose: the determinism check has to catch it.
class Rnd extends DevModule:
	func label() -> String:
		return "rnd"
	func run(_bot: DevBot) -> Dictionary:
		return {"v": randf()}

var fails := 0

func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL ", what)

func box(at: Vector3, size: Vector3) -> void:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	b.add_child(cs)
	b.position = at + Vector3(0, -size.y * 0.5, 0)
	root.add_child(b)

func ctl(at: Vector3) -> Ctl:
	var c := Ctl.new()
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	c.add_child(cs)
	c.position = at
	root.add_child(c)
	return c

func _init() -> void:
	# floor top at y 0; a 3 m wall, a 0.7 m block, a 3 m ledge, an island far away
	box(Vector3(0, 0, 0), Vector3(120, 1, 120))
	box(Vector3(0, 1.5, -12), Vector3(6, 3, 0.5))
	box(Vector3(-10, 0.35, -6), Vector3(4, 0.7, 4))
	box(Vector3(10, 1.5, -6), Vector3(4, 3, 4))
	box(Vector3(300, 0, 300), Vector3(14, 1, 14))
	for i in 5:
		await physics_frame

	var g := float(ProjectSettings.get_setting("physics/3d/default_gravity"))
	for mode in [DevBot.Drive.KEYS, DevBot.Drive.REMOTE, DevBot.Drive.SELF]:
		await suite(mode, g)
	await extras()
	await extras2()
	await extras3()
	print("bots check: ", "ok" if fails == 0 else "%d failed" % fails)
	quit(fails)

func suite(mode: DevBot.Drive, grav: float) -> void:
	var name: String = DevBot.Drive.keys()[mode]
	var bot := DevBot.new()
	root.add_child(bot)
	bot.drive = mode
	var gv := 14.0
	if mode == DevBot.Drive.SELF:
		bot.make_body(Vector3(0, 0.05, 0), root)
		gv = grav
	else:
		bot.body = ctl(Vector3(0, 0.05, 0))
	for i in 10:
		await physics_frame

	var walk := DevWalk.new()
	walk.waypoints = [Vector3(0, 0, -8), Vector3(8, 0, -8), Vector3(8, 0, 0), Vector3(0, 0, -18)]
	walk.timeout = 8.0
	var jump := DevJump.new()
	jump.try_from = [Vector3(-10, 0.05, 2), Vector3(10, 0.05, 2)]
	jump.try_to = [Vector3(-10, 0.7, -6), Vector3(10, 3.0, -6)]
	jump.try_timeout = 6.0
	bot.modules = [walk, jump]
	var res := await bot.run()
	check(res.size() == 2 and res[0]["module"] == "walk" and res[1]["module"] == "jump", "%s: two results in order" % name)
	check(walk.points.size() == 4 and walk.points[0]["ok"] and walk.points[1]["ok"] and walk.points[2]["ok"], "%s: open waypoints reached" % name)
	check(not walk.points[3]["ok"], "%s: the waypoint behind the 3 m wall is STUCK" % name)
	check(bot.body.global_position.distance_to(Vector3(0, 0, -18)) < 5.0 or jump.tries.size() == 2, "%s: ran on after a stuck point" % name)
	check(jump.tries[0]["ok"], "%s: the 0.7 m block can be climbed (%s)" % [name, jump.tries[0]["reason"]])
	check(not jump.tries[1]["ok"], "%s: the 3 m ledge cannot" % name)

	# measure on the plain floor
	var m := DevJump.new()
	bot.modules = [m]
	await bot.teleport(Vector3(20, 0.05, 20))
	await bot.run()
	var jv := bot.jump_velocity if mode == DevBot.Drive.SELF else 5.0
	var expect := jv * jv / (2.0 * gv)
	check(absf(m.measured["stand_height"] - expect) < expect * 0.15, "%s: standing jump %.2f m, expected %.2f" % [name, m.measured["stand_height"], expect])
	check(m.measured["run_reach"] > m.measured["stand_reach"] + 1.0, "%s: a running jump goes further" % name)
	var mb := MapBot.new()
	m.calibrate(mb)
	check(is_equal_approx(mb.jump_height, m.measured["run_height"]), "%s: calibrate sets MapBot" % name)
	print("%s: %s | %s" % [name, "\n".join(walk.report()).replace("\n", " ; ").substr(0, 60), m.report()[0]])
	bot.body.queue_free()
	bot.queue_free()
	await physics_frame

func extras() -> void:
	# MonkeyBot on an island with open edges (SELF, several bots at once need no keyboard)
	var bot := DevBot.new()
	root.add_child(bot)
	bot.drive = DevBot.Drive.SELF
	var other := DevBot.new()
	root.add_child(other)
	other.drive = DevBot.Drive.SELF
	other.make_body(Vector3(300, 0.05, 300), root)
	var mk := DevMonkey.new()
	mk.duration = 25.0
	mk.kill_y = -20.0
	other.modules = [mk]
	bot.make_body(Vector3(-40, 0.05, 40), root)
	var wk := DevWalk.new()
	wk.waypoints = [Vector3(-40, 0, 30), Vector3(-30, 0, 30)]
	bot.modules = [wk]
	await physics_frame
	await physics_frame
	bot.run.call_deferred()    # both at once
	await other.run()
	check(mk.summary["distance"] > 10.0 and mk.summary["cells"] >= 2, "monkey: it moved (%.0f m, %d cells)" % [mk.summary["distance"], mk.summary["cells"]])
	check(other.body.global_position.y > -21.0, "monkey: a fall is rescued")
	check(mk.summary["falls"].size() > 0, "monkey: the island edge was found")
	for line in mk.report():
		print(line)
	for i in 30:
		await physics_frame
	check(wk.points.size() == 2 and wk.points[0]["ok"], "two bots at once: the second one walked its own route")

	# DevFly, array of different modules in one run
	var b3 := DevBot.new()
	root.add_child(b3)
	b3.drive = DevBot.Drive.SELF
	b3.make_body(Vector3(0, 0.05, 20), root)
	var fly := DevFly.new()
	fly.settle_frames = 1
	fly.perf_frames = 2
	fly.add_stop("a", Vector3(0, 2, 5), Vector3(0, 1, -5))
	fly.add_stop("b", Vector3(5, 2, 5), Vector3(0, 1, -5))
	fly.add_scan(AABB(Vector3(0, 0, 0), Vector3(20, 0, 20)), 30.0, 10.0)
	check(fly.stops.size() == 11, "fly: 2 stops + a 3x3 scan, got %d" % fly.stops.size())
	var dm := DevDummy.new()
	dm.duration = 1.0
	dm.window = 5.0
	b3.modules = [fly, dm]
	var hits := [0]
	dm.hit.connect(func(_a: float, _e: StringName, _s: Object) -> void: hits[0] += 1)
	b3.run.call_deferred()
	await create_timer(0.5).timeout
	check(b3.current == dm or b3.current == fly, "a module is current while running")
	await b3.finished
	check(fly.rows.size() == 11 and fly.rows[0].has("ms") and fly.rows[0].has("draws"), "fly: a row per stop with the numbers")
	check(fly.report().size() > 1, "fly: a report")

	# DevDummy: hits through the bot, DPS, a body in the group while it runs
	var b4 := DevBot.new()
	root.add_child(b4)
	b4.drive = DevBot.Drive.SELF
	b4.make_body(Vector3(0, 0.05, 25), root)
	var d := DevDummy.new()
	d.duration = 0.0
	d.max_health = 30.0
	d.respawn_after = 0.2
	b4.modules = [d]
	b4.run.call_deferred()
	await create_timer(0.3).timeout
	check(b4.body.is_in_group("dummy"), "dummy: the body is in the group while it runs")
	b4.take_damage(10.0)
	b4.take_damage(20.0, &"fire")
	check(is_equal_approx(d.total, 30.0) and d.hits == 2 and is_equal_approx(d.by_element[&"fire"], 20.0), "dummy: totals")
	check(is_equal_approx(d.dps(), 6.0), "dummy: dps over the window is %.1f, expected 6" % d.dps())
	b4.take_damage(5.0)    # dead now: ignored
	check(d.hits == 2, "dummy: a dead dummy takes no hits")
	await create_timer(0.4).timeout
	b4.take_damage(5.0)
	check(d.hits == 3, "dummy: it stands up again")
	b4.stop()
	await b4.finished
	check(not b4.body.is_in_group("dummy"), "dummy: out of the group when it ends")

func extras2() -> void:
	# DevMap on the test world: the floor has open edges (void), the island is not reachable from the start, the block is only a jump away
	var bot := DevBot.new()
	root.add_child(bot)
	bot.drive = DevBot.Drive.SELF
	bot.make_body(Vector3(0, 0.05, 40), root)
	var jump := bot.add_jump()
	var map := bot.add_map()
	map.cell = 2.0
	map.must_walk_to = [Vector3(300, 0.05, 300)]
	map.must_jump_to = [Vector3(0, 0.05, 30)]
	await physics_frame
	await bot.run()
	check(map.calibrated and is_equal_approx(map.jump_height, jump.measured["run_height"]), "map: calibrated from the measured jump")
	check(map._kinds().get("void", 0) > 0, "map: the open edges of the floor are found (%s)" % map._kinds())
	check(map.unreachable.size() == 1 and map.unreachable[0]["at"] == Vector3(300, 0.05, 300), "map: the island is unreachable, the near point is not (%d)" % map.unreachable.size())
	check(map.problems() >= 2 and bot.problems() >= 2, "map: problems counted")
	check(bot.report().size() > 2, "map: a report")

	# determinism: the same seed gives the same run twice; a random module is caught
	var d := DevBot.new()
	root.add_child(d)
	d.drive = DevBot.Drive.SELF
	d.make_body(Vector3(-40, 0.05, 40), root)
	d.check_determinism = true
	d.rng_seed = 7
	var w := d.add_walk([Vector3(-40, 0, 30), Vector3(-30, 0, 30)])
	var mk := d.add_monkey(6.0)
	mk.kill_y = -20.0
	await physics_frame
	await physics_frame
	await d.run()
	check(d.nondeterministic.is_empty(), "determinism: the same seed, the same run (%s)" % d.nondeterministic)
	check(w.points.size() == 2, "determinism: the walk ran")
	d.modules.append(Rnd.new())
	await d.run()
	check(d.nondeterministic == PackedStringArray(["rnd"]), "determinism: a random module is caught (%s)" % d.nondeterministic)
	check(d.exit_code() == 1, "determinism: it is a failing run")
	var seed7: float = mk.summary["distance"]
	d.modules.pop_back()
	d.rng_seed = 8
	d.check_determinism = false
	await d.run()
	check(not is_equal_approx(mk.summary["distance"], seed7), "determinism: another seed walks differently")

	# the report file: same text for the same run, PASS/FAIL, a json next to it
	d.rng_seed = 7
	await d.run()
	var path := "user://devbot_test_report.md"
	check(d.write_report(path) == path, "report: written")
	var text := FileAccess.get_file_as_string(path)
	check(text.contains("# DevBot report") and text.contains("| walk |") and (text.contains("**PASS**") or text.contains("**FAIL**")), "report: markdown shape")
	check(FileAccess.file_exists("user://devbot_test_report.json") and JSON.parse_string(FileAccess.get_file_as_string("user://devbot_test_report.json")) is Array, "report: json next to it")
	await d.run()
	d.write_report("user://devbot_test_report2.md")
	check(FileAccess.get_file_as_string("user://devbot_test_report2.md") == text, "report: the same run gives the same file")

## A 2D static box. `c` is its centre in the bot's units (x right, y up for a platformer; x, z for top-down), `size` in metres.
func box2(c: Vector2, size: Vector2, side: bool) -> void:
	var b := StaticBody2D.new()
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = size * 64.0
	cs.shape = r
	b.add_child(cs)
	b.position = (Vector2(c.x, -c.y) if side else c) * 64.0
	root.add_child(b)

func extras3() -> void:
	# 2D platformer (SIDE): a floor, a 0.7 m block at x 6..8, a 3 m wall at x 12, a 3 m ledge at x 16..20
	box2(Vector2(0, -0.5), Vector2(120, 1), true)
	box2(Vector2(7, 0.35), Vector2(2, 0.7), true)
	box2(Vector2(12, 1.5), Vector2(0.5, 3), true)
	box2(Vector2(18, 1.5), Vector2(4, 3), true)
	var bot := DevBot.new()
	root.add_child(bot)
	bot.drive = DevBot.Drive.SELF
	bot.layout_2d = DevBot.Layout2D.SIDE
	bot.make_body_2d(Vector3(0, 0.05, 0), root)
	var walk := bot.add_walk([Vector3(3, 0, 0), Vector3(9, 0, 0), Vector3(14, 0, 0)])
	walk.timeout = 8.0
	var jump := bot.add_jump()
	jump.try_from = [Vector3(4, 0.05, 0), Vector3(10, 0.05, 0)]
	jump.try_to = [Vector3(7, 0.7, 0), Vector3(18, 3.0, 0)]
	jump.try_timeout = 6.0
	jump.run_up = 0.3
	var dm := bot.add_dummy(0.5)
	var fly := bot.add_fly()
	fly.settle_frames = 1
	fly.perf_frames = 2
	fly.add_stop("a", Vector3(0, 2, 0), Vector3.ZERO)
	var mp := bot.add_map()
	var mb := DevBot.new()    # the monkey gets free floor of its own
	root.add_child(mb)
	mb.drive = DevBot.Drive.SELF
	mb.layout_2d = DevBot.Layout2D.SIDE
	mb.make_body_2d(Vector3(-30, 0.05, 0), root)
	var mk := mb.add_monkey(8.0)
	mk.kill_y = -20.0
	await physics_frame
	await physics_frame
	await bot.run()
	await mb.run()
	check(bot.is_2d, "2D: the bot knows its body is 2D")
	check(walk.points.size() == 3 and walk.points[0]["ok"] and walk.points[1]["ok"], "2D side: the waypoints before and past the 0.7 m block are reached (%s)" % [walk.report()])
	check(not walk.points[2]["ok"], "2D side: the waypoint behind the 3 m wall is STUCK")
	var expect := 5.0 * 5.0 / (2.0 * 980.0 / 64.0)
	check(not jump.measured.is_empty() and absf(jump.measured["stand_height"] - expect) < expect * 0.2, "2D side: standing jump %s m, expected %.2f" % [jump.measured.get("stand_height"), expect])
	check(jump.tries.size() == 2 and jump.tries[0]["ok"], "2D side: the 0.7 m block can be climbed (%s)" % [jump.tries])
	check(jump.tries.size() == 2 and not jump.tries[1]["ok"], "2D side: the 3 m ledge cannot")
	check(mk.summary["distance"] > 3.0, "2D side: the monkey moved (%s)" % mk.summary["distance"])
	check(fly.rows.size() == 1, "2D side: the camera tour ran")
	check(mp.skipped != "" and mp.problems() == 0, "2D: the map module says it is 3D only")
	check(dm.hits == 0 and not bot.body.is_in_group("dummy"), "2D side: the dummy ended cleanly")
	bot.body.queue_free()
	bot.queue_free()

	# 2D top-down (TOP): a long wall at x 10, open ground otherwise
	box2(Vector2(10, 500), Vector2(0.5, 40), false)
	var t := DevBot.new()
	root.add_child(t)
	t.drive = DevBot.Drive.SELF
	t.layout_2d = DevBot.Layout2D.TOP
	t.make_body_2d(Vector3(0, 0, 500), root)
	var td := t.add_dummy(0.5)
	var tw := t.add_walk([Vector3(5, 0, 505), Vector3(5, 0, 496), Vector3(15, 0, 500)])
	tw.timeout = 6.0
	var tj := t.add_jump()
	var tm := t.add_monkey(5.0)
	await physics_frame
	await physics_frame
	var tdone := [false]
	t.run.call_deferred()
	await create_timer(0.1).timeout
	t.take_damage(7.0, &"frost")
	await t.finished
	check(tw.points.size() == 3 and tw.points[0]["ok"] and tw.points[1]["ok"], "2D top: open points reached (%s)" % [tw.report()])
	check(not tw.points[2]["ok"], "2D top: the point behind the long wall is STUCK")
	check(tj.skipped != "", "2D top: jumping is skipped")
	check(tm.summary["distance"] > 3.0, "2D top: the monkey moved")
	check(td.hits == 1 and is_equal_approx(td.total, 7.0), "2D top: the dummy counted the hit")
	for line in walk.report() + tw.report() + jump.report():
		print("2D| ", line)
