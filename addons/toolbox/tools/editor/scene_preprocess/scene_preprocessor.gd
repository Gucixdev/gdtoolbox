@tool
class_name ScenePreprocessor
extends Node
## Put it in a scene to prepare that scene before the game runs. Its steps are the same PreprocessStep resources
## the project-wide list uses (checks, bakes, a call to any method).
##   BEFORE_RUN: the editor runs the steps when you press F5 / F6, on the open scene; a step that edits the scene gets it saved.
##   GAME_START: the steps run in _ready of the running game, first thing, with the parent as the scene root; problems are only logged.

enum When { BEFORE_RUN, GAME_START }

@export var enabled := true
@export var when: When = When.BEFORE_RUN
@export var steps: Array[PreprocessStep] = []

signal done(ctx: PreprocessContext)

func _ready() -> void:
	if Engine.is_editor_hint() or not enabled or when != When.GAME_START:
		return
	run_now()

## Runs the steps now on the parent (or the owner) as the scene root.
func run_now() -> PreprocessContext:
	var ctx := PreprocessContext.new()
	ctx.root = owner if owner != null else get_parent()
	ctx.run_steps(steps, str(name) + "/")
	for w in ctx.warnings:
		push_warning("preprocess: " + w)
	for p in ctx.problems:
		push_error("preprocess: " + p)
	done.emit(ctx)
	return ctx
