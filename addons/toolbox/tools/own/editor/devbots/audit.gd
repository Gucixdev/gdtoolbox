extends SceneTree
## godot --headless --path . --script addons/toolbox/tools/own/editor/devbots/audit.gd -- res://scenes/levels/a.tscn res://scenes/levels/b.tscn
## Prints one line per finding and a count per scene; exit code 1 when anything was found.

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var total := 0
	for path in args:
		var ps := load(path) as PackedScene
		if ps == null:
			print("%s: cannot load" % path)
			total += 1
			continue
		var root := ps.instantiate()
		get_root().add_child(root)
		await process_frame
		var audit := DevAudit.new()
		var found := audit.run(root)
		var by_kind := {}
		for f in found:
			by_kind[f["kind"]] = by_kind.get(f["kind"], 0) + 1
			print("  [%s] %s: %s" % [f["kind"], f["node"].trim_prefix("/root/"), f["detail"]])
		print("%s: %d findings %s (skipped %d rotated boxes)" % [path.get_file(), found.size(), by_kind, audit.skipped])
		total += found.size()
		root.queue_free()
		await process_frame
	quit(1 if total > 0 else 0)
