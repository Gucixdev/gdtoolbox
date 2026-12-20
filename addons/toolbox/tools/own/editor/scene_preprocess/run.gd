extends SceneTree
## Shell: godot --headless --path . --script addons/toolbox/tools/own/editor/scene_preprocess/run.gd -- res://scenes/levels/a.tscn [more scenes]
## Loads each scene, runs the steps on it and prints the report. Exit code 1 when a step found a problem. No scenes: files only (the main scene).

func _init() -> void:
	var scenes := PackedStringArray()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("res://"):
			scenes.append(a)
	if scenes.is_empty():
		var main := str(ProjectSettings.get_setting("application/run/main_scene", ""))
		if main != "":
			scenes.append(main)
	call_deferred("_go", scenes)

func _go(scenes: PackedStringArray) -> void:
	var cfg := ScenePreprocess.load_config()
	var bad := false
	for s in scenes:
		var ps := load(s) as PackedScene
		if ps == null:
			print("PROBLEM %s does not load" % s)
			bad = true
			continue
		var node := ps.instantiate()
		root.add_child(node)
		var ctx := cfg.run(node, scenes)
		print("== ", s)
		print(ctx.report())
		bad = bad or ctx.blocked()
		node.free()
	quit(1 if bad else 0)
