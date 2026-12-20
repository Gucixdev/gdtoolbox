class_name PreprocessContext
extends RefCounted
## What one ScenePreprocess run knows and finds. Steps read `root` and `scenes` and call problem(), warn() and note().

## The scene being edited (or loaded, from the shell). Null when none is open.
var root: Node
## Scene files to check: the open ones plus the main scene.
var scenes := PackedStringArray()
var problems := PackedStringArray()
var warnings := PackedStringArray()
var notes := PackedStringArray()
## A step that edited the scene says so; the editor then saves it before the run.
var changed := false
var timings := {}          # step label -> ms
var _step := ""

## Something wrong enough to stop the run.
func problem(text: String) -> void:
	problems.append("%s: %s" % [_step, text])

## Worth reading, never stops the run.
func warn(text: String) -> void:
	warnings.append("%s: %s" % [_step, text])

func note(text: String) -> void:
	notes.append("%s: %s" % [_step, text])

## Runs steps in order, each one under its own label. Lives here, not in ScenePreprocess, so a ScenePreprocessor node can use it without a loop of class references.
func run_steps(list: Array[PreprocessStep], prefix := "") -> void:
	for s in list:
		if s == null or not s.enabled:
			continue
		_step = prefix + s.label()
		var t0 := Time.get_ticks_msec()
		s.run(self)
		timings[_step] = Time.get_ticks_msec() - t0

func blocked() -> bool:
	return not problems.is_empty()

func slowest() -> String:
	var best := ""
	var ms := -1
	for k in timings:
		if timings[k] > ms:
			ms = timings[k]
			best = k
	return "%s (%d ms)" % [best, ms]

func report() -> String:
	var out := PackedStringArray()
	for n in notes:
		out.append("note    " + n)
	for w in warnings:
		out.append("warning " + w)
	for p in problems:
		out.append("PROBLEM " + p)
	out.append("scene_preprocess: %s" % ("FAIL, %d problems" % problems.size() if blocked() else "ok, %d warnings" % warnings.size()))
	return "\n".join(out)
