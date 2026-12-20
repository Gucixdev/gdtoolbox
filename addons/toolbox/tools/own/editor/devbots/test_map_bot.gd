extends SceneTree
## godot --headless --path . --script addons/toolbox/tools/own/editor/devbots/test_map_bot.gd
## A small map with known flaws; the bot has to find each one and stay quiet about the rest.
##   floor 0..20 x 0..10 at y=0, a hole is not there: the east edge at x=20 is open (void)
##   a 0.3 m kerb in the middle (walkable), a 1.0 m block (jump only) leading to a platform with a 1.0 m rise on top (glitch, 2.0)
##   a wall along z=10 that is 3 m high (nothing beyond it is reachable)
var fails := 0

func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL ", what)

func _box(pos: Vector3, size: Vector3) -> void:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	b.position = pos
	root.add_child(b)

func _initialize() -> void:
	_box(Vector3(10, -0.5, 5), Vector3(20, 1, 10))            # floor, top at y=0
	_box(Vector3(6, 0.15, 5), Vector3(1, 0.3, 10))            # a kerb across the floor
	_box(Vector3(10, 0.5, 5), Vector3(1, 1.0, 10))            # a 1.0 m wall across: jump only
	_box(Vector3(10.5, 0.5, 5), Vector3(0.2, 1.0, 10)) # thickens it a little
	_box(Vector3(14, 0.5, 5), Vector3(4, 1.0, 10))            # platform behind it, top at y=1.0
	_box(Vector3(10, 1.5, 10.5), Vector3(20, 3, 1))           # 3 m wall along z=10
	_box(Vector3(17, 1.5, 5), Vector3(0.6, 3, 10))            # a 3 m wall across the platform
	await physics_frame
	await physics_frame
	var bot := MapBot.new()
	bot.position = Vector3(2, 0, 5)
	bot.cell = 0.5
	bot.bounds = AABB(Vector3(-1, -5, -1), Vector3(40, 20, 12))
	root.add_child(bot)
	await physics_frame
	var f := bot.analyze()
	print("cells ", bot.cells_used)
	for x in f:
		print("  ", x.kind, "  ", x.detail)
	check(bot.can_reach(Vector3(4, 0, 5), 0), "walk: open floor")
	check(bot.can_reach(Vector3(7, 0, 5), 0), "walk: past a 0.3 m kerb (a step)")
	check(not bot.can_reach(Vector3(13, 1, 5), 0), "walk: the platform behind a 1 m wall is not reachable on foot")
	check(bot.reach_report(Vector3(13, 1, 5)) == "jump", "the platform is reachable by jumping (%s)" % bot.reach_report(Vector3(13, 1, 5)))
	check(bot.reach_report(Vector3(19, 0, 5)) == "walk" or bot.reach_report(Vector3(19, 0, 5)) == "no", "sanity: far floor")
	var kinds := {}
	for x in f:
		kinds[x.kind] = kinds.get(x.kind, 0) + 1
	check(kinds.has("void"), "void edge found (the open edges of the floor)")
	var false_void := 0
	for x in f:
		if x.kind == "void" and x.at.x > 4.5 and x.at.x < 8.0 and x.at.z > 1.0 and x.at.z < 9.0:
			false_void += 1
	check(false_void == 0, "no void reported next to the kerb (%d)" % false_void)
	check(kinds.has("jump_only"), "the jump-only platform is reported")
	check(not bot.can_reach(Vector3(10, 0, 12), 2), "behind the 3 m wall: unreachable even with the glitch margin")
	# the guard: a body below kill_y goes back to where it last stood
	var body := CharacterBody3D.new()
	var bc := CollisionShape3D.new()
	var cs := CapsuleShape3D.new()
	bc.shape = cs
	body.add_child(bc)
	body.position = Vector3(3, 0.05, 5)
	root.add_child(body)
	var g := MapBot.new()
	g.guard = NodePath("../Body")
	body.name = "Body"
	g.kill_y = -10.0
	root.add_child(g)
	var rescued := [false]
	g.rescued.connect(func(_a, _b): rescued[0] = true)
	for i in 80:
		await physics_frame
		body.velocity.y -= 0.2
		body.move_and_slide()
	body.global_position = Vector3(3, -50, 5)
	await physics_frame
	await physics_frame
	check(rescued[0] and body.global_position.y > -1.0, "guard puts a fallen body back on the ground (%s)" % body.global_position)
	print("map bot check: ", "ok" if fails == 0 else "%d failed" % fails)
	quit(1 if fails else 0)
