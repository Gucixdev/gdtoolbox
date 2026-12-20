extends SceneTree

# godot --headless --path <project with the built extension> --script res://addons/toolbox/tools/cpp/test/state_buffers.gd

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

func mk(cls: String, nm: String, script: Script = null) -> Node:
	var n: Node = ClassDB.instantiate(cls)
	if script:
		n.set_script(script)
	n.name = nm
	return n

func _initialize() -> void:
	var args := OS.get_cmdline_args()
	var at := args.find("--script")
	DIR = String(args[at + 1]).get_base_dir() if at >= 0 else "res://"
	run.call_deferred()

func run() -> void:
	await process_frame
	var P: Script = load(DIR + "/probe.gd")
	await test_fsm(P)
	await test_hfsm(P)
	await test_input()
	test_frame()
	test_checkpoints()
	print("FAILS=", fails)
	quit(1 if fails else 0)

func test_fsm(P: Script) -> void:
	P.log.clear()
	var f: Node = mk("Fsm", "M")
	var a := mk("FsmState", "A", P)
	var b := mk("FsmState", "B", P)
	f.add_child(a); f.add_child(b)
	root.add_child(f)
	ok(f.get_current() == a, "fsm starts at first child")
	ok(f.is_in(&"A"), "is_in A")
	ok(f.has_state(&"B") and not f.has_state(&"Z"), "has_state")
	ok(not f.change(&"A"), "change to current is false")
	ok(not f.change(&"Z"), "change to missing is false")
	var seen: Array = []
	f.changed.connect(func(from: StringName, to: StringName) -> void: seen.append("%s>%s" % [from, to]))
	var ent: Array = []
	b.entered.connect(func(prev: StringName, msg: Dictionary) -> void: ent.append([prev, msg]))
	P.log.clear()
	ok(f.change(&"B", {"k": 7}), "change A->B")
	eq(P.log, ["exit A->B", "enter B<-A 7"], "fsm hook order")
	eq(seen, ["A>B"], "changed signal")
	eq(ent.size(), 1, "entered signal fired")
	eq(f.get_previous(), "A", "previous")
	ok(f.back(), "back")
	ok(f.is_in(&"A"), "back lands on A")
	# queued change from inside enter(): A goes to B right away, both fully entered
	P.log.clear()
	a.hooks_to_change = "B"
	f.change(&"B"); f.change(&"A")
	ok(f.is_in(&"B"), "queued change ends in B, got " + str(f.get_current().name))
	# update only runs for the current state
	P.log.clear()
	await process_frame
	ok(P.log.size() > 0 and P.log.all(func(e: String) -> bool: return e == "upd B"), "update on current only: " + str(P.log))
	f.active = false
	P.log.clear()
	await process_frame
	eq(P.log, [], "inactive does not update")
	root.remove_child(f); f.free()

func test_hfsm(P: Script) -> void:
	P.log.clear()
	var h: Node = mk("Hfsm", "Root")
	var g := mk("Hfsm", "Grounded")
	g.initial = &"Idle"
	var idle := mk("FsmState", "Idle", P)
	var run := mk("FsmState", "Run", P)
	g.add_child(idle); g.add_child(run)
	var air := mk("Hfsm", "Air")
	var rise := mk("FsmState", "Rise", P)
	var fall := mk("FsmState", "Fall", P)
	air.add_child(rise); air.add_child(fall)
	h.add_child(g); h.add_child(air)
	root.add_child(h)
	eq(h.current_path(), "Grounded/Idle", "initial descent")
	eq(P.log, ["enter Idle<- "], "only the leaf has hooks; got " + str(P.log))
	ok(h.is_in("Grounded") and h.is_in("Grounded/Idle") and not h.is_in("Gro"), "is_in prefix rules")
	P.log.clear()
	ok(h.change(&"Grounded/Run"), "sibling change")
	eq(P.log, ["exit Idle->Grounded/Run", "enter Run<-Grounded/Idle "], "common prefix kept: " + str(P.log))
	P.log.clear()
	ok(h.change(&"Air"), "change to composite")
	eq(h.current_path(), "Air/Rise", "composite descends to first child")
	eq(P.log, ["exit Run->Air", "enter Rise<-Grounded/Run "], "leave group, enter group: " + str(P.log))
	ok(not h.change(&"Air/Rise"), "same leaf is false")
	ok(not h.change(&"Air/Nope"), "bad path is false")
	ok(idle.change(&"Grounded/Idle"), "state.change goes through the root")
	eq(h.current_path(), "Grounded/Idle", "state-initiated change")
	eq(h.get_chain().size(), 2, "chain size")
	var sig: Array = []
	h.changed.connect(func(f: StringName, t: StringName) -> void: sig.append("%s>%s" % [f, t]))
	h.change(&"Air/Fall")
	eq(sig, ["Grounded/Idle>Air/Fall"], "changed signal paths")
	# input goes leaf first, stops where used
	P.log.clear()
	root.push_input(InputEventKey.new())
	eq(P.log, ["in Fall", "in Air"] if false else ["in Fall"], "input leaf first, Air has no hook, got " + str(P.log))
	h.change(&"Grounded/Run")
	P.log.clear()
	root.push_input(InputEventKey.new())
	eq(P.log, ["in Run"], "input used by Run stops there, got " + str(P.log))
	P.log.clear()
	await process_frame
	ok(P.log.size() > 0 and P.log.all(func(e: String) -> bool: return e == "upd Run"), "update runs for the chain, got " + str(P.log))
	root.remove_child(h); h.free()

func test_input() -> void:
	var b: Node = mk("InputBuffer", "B")
	b.window = 0.1
	root.add_child(b)
	ok(not b.peek(&"jump"), "nothing yet")
	eq(b.age(&"jump"), -1.0, "age none")
	b.press(&"jump")
	ok(b.peek(&"jump"), "peek after press")
	await process_frame
	ok(b.age(&"jump") > 0.0, "age grows with frames, got " + str(b.age(&"jump")))
	ok(b.consume(&"jump"), "consume")
	ok(not b.consume(&"jump"), "consumed once")
	b.press(&"jump")
	await create_timer(0.25).timeout
	ok(not b.peek(&"jump"), "expired")
	b.press(&"a"); b.clear()
	ok(not b.peek(&"a"), "clear")
	var ev := InputEventAction.new()
	ev.action = &"ui_accept"; ev.pressed = true
	root.push_input(ev)
	ok(b.peek(&"ui_accept"), "action event buffers (default action ui_accept)")
	root.remove_child(b); b.free()

func test_frame() -> void:
	var t := Node2D.new()
	root.add_child(t)
	var fb: Node = mk("FrameBuffer", "F")
	fb.capacity = 5
	fb.targets = [t]
	fb.properties = PackedStringArray(["position"])
	root.add_child(fb)
	for i in 8:
		t.position = Vector2(i, 0)
		fb.tick()
	eq(fb.frame_count(), 5, "ring capped")
	t.position = Vector2(99, 99)
	ok(fb.apply(0), "apply newest")
	eq(t.position, Vector2(7, 0), "newest is 7")
	ok(fb.apply(4), "apply oldest")
	eq(t.position, Vector2(3, 0), "oldest kept is 3")
	ok(not fb.apply(5), "out of range")
	var s: Array = []
	fb.rewind_started.connect(func() -> void: s.append("start"))
	fb.rewind_finished.connect(func() -> void: s.append("end"))
	fb.start_rewind()
	ok(fb.is_rewinding(), "rewinding")
	fb.tick()
	eq(t.position, Vector2(7, 0), "first rewind tick restores newest")
	eq(fb.frame_count(), 4, "frame popped")
	fb.rewind_speed = 2
	fb.tick()
	eq(t.position, Vector2(5, 0), "speed 2")
	fb.tick()
	ok(not fb.is_rewinding(), "stops when empty")
	eq(s, ["start", "end"], "signals")
	eq(fb.frame_count(), 0, "empty")
	# freed target does not crash
	fb.recording = true
	fb.tick()
	t.free()
	fb.tick()
	ok(fb.apply(0), "apply with freed target survives")
	fb.set_properties(PackedStringArray(["position", "rotation"]))
	eq(fb.frame_count(), 0, "changing properties drops frames")
	root.remove_child(fb); fb.free()

func test_checkpoints() -> void:
	var c: Node = mk("Checkpoints", "C")
	root.add_child(c)
	var who := CharacterBody2D.new()
	root.add_child(who)
	ok(not c.respawn(who), "no checkpoint yet")
	ok(c.activate(&"a", Vector2(10, 20)), "activate new")
	ok(not c.activate(&"a", Vector2(10, 20)), "same one again is no change")
	who.velocity = Vector2(5, 5)
	ok(c.respawn(who), "respawn")
	eq(who.global_position, Vector2(10, 20), "moved")
	eq(who.velocity, Vector2.ZERO, "velocity zeroed")
	c.activate(&"b", Vector2(100, 0))
	c.forward_only = true
	ok(not c.activate(&"a", Vector2(1, 1)), "forward_only ignores earlier")
	eq(c.get_current(), "b", "current b")
	c.forward_only = false
	var saved: Dictionary = c.data()
	var c2: Node = mk("Checkpoints", "C2")
	root.add_child(c2)
	c2.restore(saved)
	eq(c2.get_current(), "b", "restored current")
	eq(c2.position_of(&"a"), Vector2(10, 20), "restored points")
	var w := Node3D.new(); root.add_child(w)
	c2.activate(&"three", Vector3(1, 2, 3))
	ok(c2.respawn(w), "3d respawn")
	eq(w.global_position, Vector3(1, 2, 3), "3d position")
	ok(not c2.respawn(who), "2d node, 3d checkpoint refuses")
	# watch: Area2D body_entered with a player in the group
	var area := Area2D.new(); area.position = Vector2(50, 60); root.add_child(area)
	c.watch(area, &"zone")
	var body := Node2D.new()
	area.body_entered.emit(body)
	ok(not c.has_point(&"zone"), "not in group")
	body.add_to_group(&"player")
	area.body_entered.emit(body)
	ok(c.has_point(&"zone") and c.get_current() == &"zone", "watch activates")
	eq(c.position_of(&"zone"), Vector2(50, 60), "at area position")
