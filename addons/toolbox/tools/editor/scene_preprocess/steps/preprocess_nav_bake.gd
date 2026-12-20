class_name PreprocessNavBake
extends PreprocessStep
## Bakes the navigation mesh of every NavigationRegion3D in the scene. The baked mesh is stored in the scene, so the game starts without baking.

func label() -> String:
	return "nav bake"

func run(ctx: PreprocessContext) -> void:
	if ctx.root == null:
		return
	var regions: Array[Node] = ctx.root.find_children("*", "NavigationRegion3D", true, false)
	if ctx.root is NavigationRegion3D:
		regions.append(ctx.root)
	for r: NavigationRegion3D in regions:
		if r.navigation_mesh == null:
			found(ctx, "%s has no NavigationMesh resource" % r.name)
			continue
		r.bake_navigation_mesh(false)    # synchronous: the result is stored before the run starts
		ctx.changed = true
		ctx.note("%s baked, %d polygons" % [r.name, r.navigation_mesh.get_polygon_count()])
