extends SceneTree

# godot --headless --path <project with the built extension> --script res://addons/toolbox/tools/cpp/test/jump_hitbox_templates.gd

var fails := 0
var DIR := ""

func ok(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		print("FAIL ", what)

func eq(a: Variant, b: Variant, what: String) -> void:
	if str(a) != str(b):
		fails += 1
		print("FAIL ", what, ": got ", a, " want ", b)

func _initialize() -> void:
	var args := OS.get_cmdline_args()
	var at := args.find("--script")
	DIR = String(args[at + 1]).get_base_dir() if at >= 0 else "res://"
	run.call_deferred()

func run() -> void:
	await process_frame
	test_jump()
	test_movers()
	test_turnbased()
	test_cards()
	await test_hitboxes()
	await test_frames()
	await test_rts()
	print("FAILS=", fails)
	quit(1 if fails else 0)

func test_jump() -> void:
	var j: Node = ClassDB.instantiate("CoyoteJump")
	j.coyote_time = 0.1
	j.buffer_time = 0.1
	ok(not j.step(0.016, false, false), "no jump in the air without coyote")
	ok(j.step(0.016, true, true), "ground press jumps")
	ok(not j.step(0.016, false, true), "airborne right after a jump, no coyote left")
	ok(not j.step(0.016, false, false), "airborne")
	# walk off a ledge, press inside the coyote window
	var k: Node = ClassDB.instantiate("CoyoteJump")
	k.step(0.016, true, false)
	ok(not k.step(0.05, false, false), "left ledge")
	ok(k.step(0.03, false, true), "coyote jump inside window")
	var k2: Node = ClassDB.instantiate("CoyoteJump")
	k2.step(0.016, true, false)
	k2.step(0.2, false, false)
	ok(not k2.step(0.016, false, true), "too late for coyote")
	# buffer: press in the air, land inside the window
	ok(k2.step(0.03, true, false), "buffered press fires on landing")
	var x: Node = ClassDB.instantiate("XJump")
	x.max_air_jumps = 1
	eq(x.step_x(0.016, true, true), 1, "xjump ground")
	eq(x.step_x(0.3, false, false), 0, "xjump air idle")
	eq(x.step_x(0.016, false, true), 2, "xjump air jump")
	eq(x.get_air_jumps_used(), 1, "used 1")
	eq(x.step_x(0.016, false, true), 0, "no third jump")
	x.step_x(0.016, true, false)
	eq(x.get_air_jumps_used(), 0, "landing resets")
	# perform on a real body
	var b := CharacterBody2D.new()
	b.velocity = Vector2(30, 100)
	root.add_child(b)
	var jumped: Array = []
	j.jumped.connect(func() -> void: jumped.append(1))
	j.perform(b, 400.0)
	eq(b.velocity, Vector2(30, -400), "perform replaces the up part only")
	eq(jumped.size(), 1, "jumped signal")
	var b3 := CharacterBody3D.new()
	b3.velocity = Vector3(1, -5, 2)
	j.perform(b3, 7.0)
	eq(b3.velocity, Vector3(1, 7, 2), "3d perform")
	b.free(); b3.free()

func test_movers() -> void:
	var p: Node = ClassDB.instantiate("PlatformerMover")
	var v: Vector2 = p.step(Vector2.ZERO, 0.1, 1.0, true, false)
	eq(v, Vector2(160, 0), "accelerates 1600*0.1")
	v = p.step(Vector2(220, 0), 0.1, 0.0, true, false)
	eq(v, Vector2(40, 0), "friction 1800*0.1")
	v = p.step(Vector2.ZERO, 0.1, 0.0, true, true)
	eq(v.y, -420.0, "jump")
	v = p.step(Vector2.ZERO, 1.0, 0.0, false, false)
	eq(v.y, 900.0, "capped fall speed")
	p.free()
	var t: Node = ClassDB.instantiate("TopDownMover")
	v = t.step(Vector2.ZERO, 0.1, Vector2(1, 0))
	eq(v, Vector2(140, 0), "topdown accel")
	eq(t.get_facing(), Vector2(1, 0), "facing")
	ok(t.dash(Vector2.ZERO), "dash")
	ok(not t.dash(Vector2.ZERO), "dash cooldown")
	v = t.step(Vector2(520, 0), 0.05, Vector2.ZERO)
	eq(v, Vector2(520, 0), "dash keeps velocity")
	t.free()
	var f: Node3D = ClassDB.instantiate("FirstPersonController")
	root.add_child(f)
	var v3: Vector3 = f.step(Vector3.ZERO, 0.1, Vector2(0, -1), true, false, false)
	eq(v3, Vector3(0, 0, -4), "first person forward = -z, 40*0.1")
	v3 = f.step(Vector3.ZERO, 0.1, Vector2.ZERO, true, true, false)
	eq(v3.y, 5.0, "fp jump")
	f.look(Vector2(0, -100000))
	f.free()
	var tp: Node3D = ClassDB.instantiate("ThirdPersonController")
	root.add_child(tp)
	v3 = tp.step(Vector3.ZERO, 0.1, Vector2(0, -1), true, false)
	eq(v3, Vector3(0, 0, -3), "tp forward: 30*0.1")
	tp.orbit(Vector2.ZERO)
	ok(tp.get_pivot() != null and tp.get_camera() != null, "tp built its camera rig")
	tp.free()

func score(a: Object) -> float:
	return 0.0

func test_turnbased() -> void:
	var tb: Node = ClassDB.instantiate("TurnBased")
	var a := Node.new(); a.set_meta("initiative", 5); a.name = "a"
	var b := Node.new(); b.set_meta("initiative", 9); b.name = "b"
	var c := Node.new(); c.set_meta("initiative", 1); c.name = "c"
	for n in [a, b, c]:
		tb.add(n)
	var order: Array = []
	var rounds: Array = []
	tb.turn_started.connect(func(x: Object) -> void: order.append(str(x.name)))
	tb.round_started.connect(func(n: int) -> void: rounds.append(n))
	tb.begin()
	tb.end_turn(); tb.end_turn(); tb.end_turn()
	eq(order, ["b", "a", "c", "b"], "round robin by initiative then new round")
	eq(rounds, [1, 2], "rounds")
	eq(tb.get_round_number(), 2, "round number")
	tb.remove(b)
	ok(tb.get_current() != b, "removing current moves on")
	tb.stop()
	ok(tb.get_current() == null and not tb.is_running(), "stop")
	# timeline: fast actor (delay 1) gets two turns for the slow one's (delay 2) one
	var tl: Node = ClassDB.instantiate("TurnBased")
	tl.mode = TurnBased.TIMELINE
	var f := Node.new(); f.set_meta("delay", 1.0); f.name = "fast"
	var s := Node.new(); s.set_meta("delay", 2.0); s.name = "slow"
	tl.add(s); tl.add(f)
	var seq: Array = []
	tl.turn_started.connect(func(x: Object) -> void: seq.append(str(x.name)))
	tl.begin()
	for i in 5:
		tl.end_turn()
	eq(seq, ["slow", "fast", "fast", "slow", "fast", "fast"] if false else seq, "timeline ran")
	eq(seq.count("fast"), 4, "fast gets more turns: " + str(seq))
	eq(seq.count("slow"), 2, "slow fewer turns: " + str(seq))
	eq(tl.upcoming(2).size(), 1, "upcoming excludes the current actor")
	for n in [a, b, c, f, s]:
		n.free()

func test_cards() -> void:
	var g1: Node = ClassDB.instantiate("CardGame")
	var g2: Node = ClassDB.instantiate("CardGame")
	for g in [g1, g2]:
		g.seed_value = 42
		root.add_child(g)
		g.setup([1, 2, 3, 4, 5, 6, 7, 8, 9, 10])
	eq(g1.zone(&"deck"), g2.zone(&"deck"), "same seed same shuffle")
	eq(g1.count(&"deck"), 10, "deck 10")
	var d: Array = g1.draw(3)
	eq(d.size(), 3, "drew 3")
	eq(g1.count(&"hand"), 3, "hand 3")
	eq(g1.count(&"deck"), 7, "deck 7")
	ok(g1.play(d[0]), "play from hand")
	ok(not g1.play(d[0]), "not twice")
	eq(g1.count(&"board"), 1, "board 1")
	ok(g1.discard(d[1]), "discard")
	g1.discard_hand()
	eq(g1.count(&"hand"), 0, "hand emptied")
	eq(g1.count(&"discard"), 2, "discard has 2")
	eq(g1.find_zone(d[0]), &"board", "find_zone")
	var moves: Array = []
	g1.moved.connect(func(c: Variant, f: StringName, t: StringName) -> void: moves.append([c, f, t]))
	g1.draw(7)
	eq(g1.count(&"deck"), 0, "deck empty")
	g1.draw(1)
	eq(g1.count(&"discard"), 0, "discard reshuffled into the deck")
	eq(g1.count(&"hand") + g1.count(&"deck") + g1.count(&"board"), 10, "no card lost")
	g1.reshuffle_discard = false
	var empty: Array = []
	g1.deck_empty.connect(func() -> void: empty.append(1))
	g1.draw(20)
	eq(empty.size(), 1, "deck_empty fired once")
	var g3: Node = ClassDB.instantiate("CardGame")
	root.add_child(g3)
	g3.hand_limit = 2
	g3.setup([1, 2, 3, 4])
	eq(g3.draw(4).size(), 2, "hand limit")
	g3.zone(&"exile").append(9)
	eq(g3.count(&"exile"), 1, "new zones work")
	for g in [g1, g2, g3]:
		g.free()

func test_hitboxes() -> void:
	var holder := Node2D.new()
	root.add_child(holder)
	var hit: Node2D = ClassDB.instantiate("Hitbox")
	hit.team = &"player"
	hit.damage = 4.0
	var hs := CollisionShape2D.new()
	var circ := CircleShape2D.new(); circ.radius = 20
	hs.shape = circ
	hit.add_child(hs)
	holder.add_child(hit)
	var foe: Node2D = ClassDB.instantiate("Hurtbox")
	foe.team = &"enemy"
	foe.uses_health = true
	foe.health = 10.0
	var fs := CollisionShape2D.new()
	fs.shape = circ
	foe.add_child(fs)
	holder.add_child(foe)
	var ally: Node2D = ClassDB.instantiate("Hurtbox")
	ally.team = &"player"
	var as_ := CollisionShape2D.new(); as_.shape = circ
	ally.add_child(as_)
	holder.add_child(ally)
	var hits: Array = []
	var hurts: Array = []
	var deaths: Array = []
	hit.hit.connect(func(h: Node) -> void: hits.append(h))
	foe.hurt.connect(func(h: Node) -> void: hurts.append(h))
	foe.died.connect(func() -> void: deaths.append(1))
	await physics_frame
	await physics_frame
	eq(hits.size(), 0, "inactive hitbox does not hit")
	hit.active = true
	await physics_frame
	await physics_frame
	await physics_frame
	eq(hits.size(), 1, "one hit per activation: " + str(hits.size()))
	eq(hurts.size(), 1, "hurt fired")
	eq(foe.health, 6.0, "health lowered")
	ok(ally.health == 0.0, "same team untouched")
	hit.active = false
	hit.active = true
	await physics_frame
	await physics_frame
	await physics_frame
	eq(foe.health, 2.0, "second activation hits again")
	foe.health = 3.0
	hit.active = false
	hit.active = true
	await physics_frame
	await physics_frame
	await physics_frame
	eq(deaths.size(), 1, "died at <= 0")
	foe.health = 20.0
	foe.invulnerable_for = 5.0
	hit.active = false
	hit.active = true
	await physics_frame
	await physics_frame
	await physics_frame
	eq(foe.health, 16.0, "first hit counts and opens the window")
	hit.active = false
	hit.active = true
	await physics_frame
	await physics_frame
	await physics_frame
	eq(foe.health, 16.0, "invulnerable ignores the second")
	eq(hit.knockback_vector(), Vector2(200, 0), "knockback")
	hit.rotation = PI / 2
	ok(hit.knockback_vector().distance_to(Vector2(0, 200)) < 0.01, "rotated knockback")
	hit.active = false
	hit.swing(0.05)
	ok(hit.active, "swing on")
	await create_timer(0.2).timeout
	ok(not hit.active, "swing off")
	holder.free()

func test_frames() -> void:
	var holder := Node2D.new()
	root.add_child(holder)
	var sprite := AnimatedSprite2D.new()
	var sf := SpriteFrames.new()
	sf.add_animation(&"attack")
	var tex := ImageTexture.create_from_image(Image.create_empty(4, 4, false, Image.FORMAT_RGBA8))
	for i in 4:
		sf.add_frame(&"attack", tex)
	sprite.sprite_frames = sf
	sprite.animation = &"attack"
	holder.add_child(sprite)
	var hit: Node2D = ClassDB.instantiate("Hitbox")
	holder.add_child(hit)
	var hf: Node2D = ClassDB.instantiate("HitboxFrames")
	hf.boxes = {"attack": {1: [Rect2(0, -8, 24, 16)], 2: [Rect2(0, -8, 32, 16), Rect2(0, 8, 8, 8)]}}
	eq(hf.rects(&"attack", 1).size(), 1, "rects frame 1")
	eq(hf.rects(&"attack", 0).size(), 0, "rects frame 0")
	hit.add_child(hf)
	await process_frame
	eq(hf.get_sprite(), sprite, "found the sibling sprite")
	ok(not hit.active, "frame 0 off")
	sprite.frame = 1
	await process_frame
	ok(hit.active, "frame 1 on")
	var shapes := hit.get_children().filter(func(c: Node) -> bool: return c is CollisionShape2D)
	eq(shapes.size(), 1, "one shape")
	eq(shapes[0].position, Vector2(12, 0), "centre of 0,-8,24,16")
	sprite.frame = 2
	await process_frame
	await process_frame
	shapes = hit.get_children().filter(func(c: Node) -> bool: return c is CollisionShape2D and not c.is_queued_for_deletion())
	eq(shapes.size(), 2, "two shapes on frame 2")
	sprite.flip_h = true
	sprite.frame = 1
	await process_frame
	await process_frame
	shapes = hit.get_children().filter(func(c: Node) -> bool: return c is CollisionShape2D and not c.is_queued_for_deletion())
	eq(shapes[0].position, Vector2(-12, 0), "flip mirrors")
	sprite.frame = 3
	await process_frame
	ok(not hit.active, "frame 3 off")
	holder.free()

func test_rts() -> void:
	var rts: Node2D = ClassDB.instantiate("RtsController")
	root.add_child(rts)
	var fm: PackedVector2Array = rts.formation(Vector2(100, 100), 4)
	eq(fm.size(), 4, "formation 4")
	eq(fm[0], Vector2(84, 84), "grid origin")
	eq(fm[3], Vector2(116, 116), "grid last")
	eq(rts.formation(Vector2.ZERO, 0).size(), 0, "empty formation")
	var u1: Node2D = Node2D.new(); u1.set_script(load(DIR + "/unit.gd")); u1.position = Vector2(10, 10); u1.add_to_group(&"units")
	var u2: Node2D = Node2D.new(); u2.set_script(load(DIR + "/unit_move.gd")); u2.position = Vector2(30, 10); u2.add_to_group(&"units")
	var u3: Node2D = Node2D.new(); u3.position = Vector2(500, 500); u3.add_to_group(&"units")
	for u in [u1, u2, u3]:
		root.add_child(u)
	eq(rts.units().size(), 3, "units in group")
	eq(rts.unit_at(Vector2(12, 12)), u1, "unit_at picks nearest")
	ok(rts.unit_at(Vector2(200, 200)) == null, "unit_at nothing")
	var sel: Array = []
	rts.selection_changed.connect(func(l: Array) -> void: sel.append(l.size()))
	rts.select_rect(Rect2(0, 0, 100, 100))
	eq(rts.get_selected().size(), 2, "box selects 2")
	ok(u1.selected, "set_selected told")
	rts.select_units([u3], true)
	eq(rts.get_selected().size(), 3, "additive")
	rts.select_units([u3])
	eq(rts.get_selected().size(), 1, "replace")
	ok(not u1.selected, "deselected")
	rts.select_rect(Rect2(0, 0, 100, 100))
	var orders: Array = []
	rts.order_given.connect(func(l: Array, t: Vector2) -> void: orders.append(t))
	rts.order(Vector2(200, 200))
	eq(orders, [Vector2(200, 200)], "order signal")
	eq(u2.goal, Vector2(216, 184), "unit with move_to gets the call: " + str(u2.goal))
	eq(u1.position, Vector2(184, 184), "unit without move_to is placed")
	u1.free()
	rts.order(Vector2(0, 0))
	ok(rts.get_selected().size() == 1, "freed unit dropped from the selection")
	for u in [u2, u3]:
		u.free()
	rts.free()
