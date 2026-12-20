extends SceneTree
## godot --headless --path . --script addons/toolbox/tools/own/editor/scene_preprocess/test_preprocess.gd
var fails := 0

func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL ", what)

class Probe extends Node3D:
	var hits := 0
	func bake() -> void:
		hits += 1

func _init() -> void:
	call_deferred("_go")

func _go() -> void:
	# --- refs: a scene that wants a texture that is not there
	var f := FileAccess.open("user://pp_missing.tscn", FileAccess.WRITE)
	f.store_string('[gd_scene load_steps=2 format=3]\n[ext_resource type="Texture2D" path="res://nope/gone.png" id="1"]\n[node name="N" type="Sprite3D"]\ntexture = ExtResource("1")\n')
	f.close()
	var refs := PreprocessRefs.new()
	var ctx := PreprocessContext.new()
	ctx.scenes = PackedStringArray(["user://pp_missing.tscn"])
	ctx.run_steps([refs])
	check(ctx.blocked() and "nope/gone.png" in ctx.problems[0], "refs: missing texture found (%s)" % [ctx.problems])
	refs.blocking = false
	ctx = PreprocessContext.new()
	ctx.scenes = PackedStringArray(["user://pp_missing.tscn"])
	ctx.run_steps([refs])
	check(not ctx.blocked() and ctx.warnings.size() == 1, "refs: non blocking is only a warning")
	ctx = PreprocessContext.new()
	ctx.scenes = PackedStringArray([str(ProjectSettings.get_setting("application/run/main_scene"))])
	ctx.run_steps([PreprocessRefs.new()])
	check(not ctx.blocked(), "refs: the real main scene has no missing files (%s)" % [ctx.problems])

	# --- scatter checks
	var world := Node3D.new()
	root.add_child(world)
	var empty := ScatterArea.new()
	empty.name = "Empty"
	world.add_child(empty)
	var bad := ScatterArea.new()
	bad.name = "BadModel"
	bad.models = PackedStringArray(["res://nope/x.glb"])
	bad.density = 100.0
	bad.size = Vector2(100, 100)
	bad.max_items = 50
	world.add_child(bad)
	ctx = PreprocessContext.new()
	ctx.root = world
	ctx.run_steps([PreprocessScatter.new()])
	check(ctx.problems.size() == 2, "scatter: no models + missing model (%s)" % [ctx.problems])
	check(ctx.warnings.size() == 1 and "max_items" in ctx.warnings[0], "scatter: cap warning (%s)" % [ctx.warnings])

	# --- call step and the ScenePreprocessor node
	var probe := Probe.new()
	probe.name = "Probe"
	world.add_child(probe)
	var call := PreprocessCall.new()
	call.node_path = NodePath("Probe")
	call.method = "bake"
	var sp := ScenePreprocessor.new()
	sp.steps = [call] as Array[PreprocessStep]
	world.add_child(sp)
	var cfg := ScenePreprocess.new()
	var rep := cfg.run(world, PackedStringArray())
	check(probe.hits == 1 and rep.changed, "node: BEFORE_RUN steps ran once and marked the scene changed (hits %d)" % probe.hits)
	sp.when = ScenePreprocessor.When.GAME_START
	rep = cfg.run(world, PackedStringArray())
	check(probe.hits == 1, "node: GAME_START is not run before the run")
	var sp2 := ScenePreprocessor.new()
	sp2.when = ScenePreprocessor.When.GAME_START
	sp2.steps = [call] as Array[PreprocessStep]
	world.add_child(sp2)    # _ready runs it, as in a game
	check(probe.hits == 2, "node: GAME_START ran in _ready (hits %d)" % probe.hits)
	call.node_path = NodePath("Nobody")
	rep = sp2.run_now()
	check(rep.blocked(), "call: a missing node is a problem")
	sp.enabled = false

	# --- nav bake
	var nr := NavigationRegion3D.new()
	nr.navigation_mesh = NavigationMesh.new()
	nr.navigation_mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(20, 0.5, 20)
	cs.shape = box
	body.add_child(cs)
	nr.add_child(body)
	world.add_child(nr)
	var bare := NavigationRegion3D.new()
	bare.name = "Bare"
	world.add_child(bare)
	ctx = PreprocessContext.new()
	ctx.root = world
	ctx.run_steps([PreprocessNavBake.new()])
	check(ctx.changed and nr.navigation_mesh.get_polygon_count() > 0, "nav: baked polygons %d" % nr.navigation_mesh.get_polygon_count())
	check(ctx.problems.size() == 1 and "Bare" in ctx.problems[0], "nav: a region without a mesh resource is a problem (%s)" % [ctx.problems])

	# --- the report text and a disabled step
	check("FAIL" in ctx.report(), "report says FAIL when blocked")
	var off := PreprocessCall.new()
	off.enabled = false
	off.method = "nothing"
	ctx = PreprocessContext.new()
	ctx.root = world
	ctx.run_steps([off])
	check(not ctx.blocked(), "a disabled step does not run")
	print("scene_preprocess check: ", "ok" if fails == 0 else "%d failed" % fails)
	quit(1 if fails else 0)
