@tool
extends EditorPlugin
## Runs the ScenePreprocess steps (the project list and the ScenePreprocessor nodes of the open scene) when the editor is about to run the project. Returning false from _build cancels the run.
## The steps run on the editor thread, so they have to be quick: the total is reported and a slow one is called out.

const SLOW_MS := 1500

func _build() -> bool:
	var cfg := ScenePreprocess.load_config()
	if not cfg.enabled:
		return true
	var paths := PackedStringArray(EditorInterface.get_open_scenes())
	var main := str(ProjectSettings.get_setting("application/run/main_scene", ""))
	if main != "" and not paths.has(main):
		paths.append(main)
	var t0 := Time.get_ticks_msec()
	var rep := cfg.run(EditorInterface.get_edited_scene_root(), paths)
	var ms := Time.get_ticks_msec() - t0
	for w in rep.warnings:
		push_warning("scene_preprocess: " + w)
	for p in rep.problems:
		push_error("scene_preprocess: " + p)
	if rep.changed and EditorInterface.get_edited_scene_root() != null:
		EditorInterface.save_scene()
	if rep.blocked():
		push_error("scene_preprocess: run cancelled, %d problems (%d ms). Fix them, or set enabled = false in res://scene_preprocess.tres." % [rep.problems.size(), ms])
		return false
	if ms > SLOW_MS:
		push_warning("scene_preprocess: took %d ms and the editor waited for it. Disable the slow step: %s" % [ms, rep.slowest()])
	return true
