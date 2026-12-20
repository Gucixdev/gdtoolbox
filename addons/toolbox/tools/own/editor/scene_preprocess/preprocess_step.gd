class_name PreprocessStep
extends Resource
## One check before the run. Extend this, override run(), add the resource to ScenePreprocess.steps.
## Keep it quick (the editor waits) and do not change files: a step reads and reports.

@export var enabled := true
## False: what this step finds is a warning only, the run goes on.
@export var blocking := true

func label() -> String:
	return "step"

func run(_ctx: PreprocessContext) -> void:
	pass

## Finds go through here so `blocking` is honoured in one place.
func found(ctx: PreprocessContext, text: String) -> void:
	if blocking:
		ctx.problem(text)
	else:
		ctx.warn(text)
