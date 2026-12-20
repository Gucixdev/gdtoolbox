class_name ScenePreprocess
extends Resource
## The list of steps and the runner. Save one as res://scene_preprocess.tres to choose the steps; without that file the defaults run.

const CONFIG_PATH := "res://scene_preprocess.tres"

@export var enabled := true
@export var steps: Array[PreprocessStep] = []

static func defaults() -> ScenePreprocess:
	var p := ScenePreprocess.new()
	p.steps.append(PreprocessRefs.new())
	p.steps.append(PreprocessScatter.new())
	var audit := PreprocessAudit.new()
	audit.blocking = false
	p.steps.append(audit)
	return p

static func load_config() -> ScenePreprocess:
	if ResourceLoader.exists(CONFIG_PATH):
		var r := load(CONFIG_PATH)
		if r is ScenePreprocess:
			return r
		push_warning("scene_preprocess: %s is not a ScenePreprocess resource, using the defaults" % CONFIG_PATH)
	return defaults()

## Runs the project-wide steps, then the steps of every ScenePreprocessor node in `root` that is set to run before the game.
func run(root: Node, scenes: PackedStringArray) -> PreprocessContext:
	var ctx := PreprocessContext.new()
	ctx.root = root
	ctx.scenes = scenes
	ctx.run_steps(steps)
	if root != null:
		var nodes: Array[Node] = root.find_children("*", "ScenePreprocessor", true, false)
		if root is ScenePreprocessor:
			nodes.append(root)
		for n: ScenePreprocessor in nodes:
			if n.enabled and n.when == ScenePreprocessor.When.BEFORE_RUN:
				ctx.run_steps(n.steps, str(n.name) + "/")
	return ctx
