class_name PreprocessScatter
extends PreprocessStep
## ScatterArea arenas in the open scene: they have models, the models load, and the arena does not ask for more items than its cap lets through.

func label() -> String:
	return "scatter"

func run(ctx: PreprocessContext) -> void:
	if ctx.root == null:
		return
	var arenas: Array[Node] = ctx.root.find_children("*", "Node3D", true, false).filter(func(n): return n is ScatterArea)
	if ctx.root is ScatterArea:
		arenas.append(ctx.root)
	ctx.note("%d scatter arenas" % arenas.size())
	for a: ScatterArea in arenas:
		var name := str(ctx.root.get_path_to(a)) if a != ctx.root else str(a.name)
		var models := a._models()
		if models.is_empty():
			found(ctx, "%s has no models (nor does a parent arena)" % name)
			continue
		for m in models:
			if not ResourceLoader.exists(m):
				found(ctx, "%s: model %s does not exist" % [name, m])
		var area := a.size.x * a.size.y * (1.0 if a.shape == 0 else PI * 0.25)
		var want := int(area * a.density)
		if want > a.max_items:
			ctx.warn("%s asks for about %d items but max_items is %d, the rest is dropped without a message" % [name, want, a.max_items])
