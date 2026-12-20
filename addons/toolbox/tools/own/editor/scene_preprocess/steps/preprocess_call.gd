class_name PreprocessCall
extends PreprocessStep
## Calls a method on a node of the scene: the way to bake or build with anything that has a method for it
## (ScatterArea.build, a terrain builder, your own prepare()). Path is relative to the scene root; empty is the root.

@export var node_path := NodePath("")
@export var method := ""
@export var args: Array = []
## The call edits the scene: the editor saves it afterwards.
@export var changes_scene := true

func label() -> String:
	return "call %s.%s" % [node_path, method]

func run(ctx: PreprocessContext) -> void:
	if ctx.root == null:
		return
	var n: Node = ctx.root if node_path.is_empty() else ctx.root.get_node_or_null(node_path)
	if n == null:
		found(ctx, "no node at %s" % node_path)
	elif not n.has_method(method):
		found(ctx, "%s has no method %s" % [n.name, method])
	else:
		n.callv(method, args)
		ctx.changed = ctx.changed or changes_scene
