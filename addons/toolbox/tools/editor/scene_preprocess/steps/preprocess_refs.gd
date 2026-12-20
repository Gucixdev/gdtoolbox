class_name PreprocessRefs
extends PreprocessStep
## Every file a scene depends on still exists, followed through nested scenes, materials and scripts.

func label() -> String:
	return "refs"

func run(ctx: PreprocessContext) -> void:
	var seen := {}
	var missing := {}      # path -> the first file that wants it
	for s in ctx.scenes:
		_walk(s, seen, missing)
	ctx.note("%d files followed from %d scenes" % [seen.size(), ctx.scenes.size()])
	for path in missing:
		found(ctx, "%s is missing (wanted by %s)" % [path, missing[path]])

func _walk(path: String, seen: Dictionary, missing: Dictionary) -> void:
	if seen.has(path) or not (path.begins_with("res://") or path.begins_with("user://")):
		return
	seen[path] = true
	if not FileAccess.file_exists(path):
		return
	for d in ResourceLoader.get_dependencies(path):
		# "uid://...::Type::res://path" or just a path; a moved file keeps its uid, and the path part is then the old one
		var parts := d.split("::")
		var dep := parts[parts.size() - 1]
		if dep.begins_with("uid://"):
			if ResourceUID.has_id(ResourceUID.text_to_id(dep)):
				dep = ResourceUID.get_id_path(ResourceUID.text_to_id(dep))
			else:
				missing[dep] = path
				continue
		if dep.begins_with("res://") and not FileAccess.file_exists(dep) and not ResourceLoader.exists(dep):
			if not missing.has(dep):
				missing[dep] = path
		else:
			_walk(dep, seen, missing)
