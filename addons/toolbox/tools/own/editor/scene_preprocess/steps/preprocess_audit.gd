class_name PreprocessAudit
extends PreprocessStep
## DevAudit on the open scene: z-fighting CSG faces and empty or broken textures. Needs the devbots addon.

const AUDIT := "res://addons/toolbox/tools/own/editor/devbots/dev_audit.gd"

func label() -> String:
	return "audit"

func run(ctx: PreprocessContext) -> void:
	if ctx.root == null or not ctx.root.is_inside_tree():
		return
	if not ResourceLoader.exists(AUDIT):
		ctx.note("devbots is not installed, skipped")
		return
	var audit = load(AUDIT).new()
	var all: Array = audit.run(ctx.root)
	ctx.note("%d findings" % all.size())
	for f in all:
		found(ctx, "%s %s: %s" % [f.get("kind", "?"), f.get("node", "?"), f.get("detail", "")])
