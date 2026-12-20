extends SceneTree
## godot --headless --path . --script addons/toolbox/tools/own/extra_nodes/scatter/test_scatter.gd

var fails := 0

func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL ", what)

func _initialize() -> void:
	_run()

func _model() -> String:
	DirAccess.make_dir_recursive_absolute("user://_scatter_test")
	var path := "user://_scatter_test/tuft.tscn"
	var m := MeshInstance3D.new()
	m.name = "Tuft"
	m.mesh = BoxMesh.new()
	(m.mesh as BoxMesh).size = Vector3(0.1, 0.4, 0.1)
	var ps := PackedScene.new()
	ps.pack(m)
	ResourceSaver.save(ps, path)
	m.free()
	return path

func _arena(g: ScatterArea.Ground, sz: Vector2, density: float) -> ScatterArea:
	var a := ScatterArea.new()
	a.ground = g
	a.size = sz
	a.density = density
	a.models = PackedStringArray([_model()])
	a.wind = false
	a.keep_transforms = true
	return a

func _local_positions(a: ScatterArea) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for t in a.transforms:
		out.append(t.origin)
	return out

func _run() -> void:
	# PLANE: nothing underneath, no physics needed
	var plane := _arena(ScatterArea.Ground.PLANE, Vector2(10, 10), 2.0)
	plane.position = Vector3(0, 5, 0)
	root.add_child(plane)
	await process_frame
	check(plane.items == 200, "plane: density x area items without any ground (%d)" % plane.items)
	var ps := _local_positions(plane)
	var all_in := true
	for p in ps:
		all_in = all_in and absf(p.x) <= 5.0 and absf(p.z) <= 5.0 and is_zero_approx(p.y)
	check(all_in, "plane: items stay in the rectangle on the arena plane")

	# ellipse is smaller than the rectangle's corner
	var ell := _arena(ScatterArea.Ground.PLANE, Vector2(10, 10), 2.0)
	ell.shape = 1
	root.add_child(ell)
	await process_frame
	var corner := false
	for p in _local_positions(ell):
		corner = corner or (p.x * p.x + p.z * p.z > 25.01)
	check(not corner and ell.items > 100, "ellipse: nothing outside the ellipse")

	# FLOOR: floor under half the arena only
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(10, 1, 20)
	col.shape = box
	body.add_child(col)
	body.position = Vector3(-5, -0.5, 0)   # top at y = 0, covers x -10..0
	root.add_child(body)
	for i in 4:
		await physics_frame   # the body is in the physics space before an arena looks for it
	var floor_a := _arena(ScatterArea.Ground.FLOOR, Vector2(10, 10), 2.0)
	floor_a.position = Vector3(0, 0, 0)    # arena covers x -5..5, floor only under x < 0
	root.add_child(floor_a)
	for i in 5:
		await physics_frame
	var fl := _local_positions(floor_a)
	var over_gap := false
	for p in fl:
		over_gap = over_gap or p.x > 0.05
	check(fl.size() > 20 and not over_gap, "floor: items only where there is floor (%d, over gap: %s)" % [fl.size(), over_gap])
	var on_y := true
	for p in fl:
		on_y = on_y and absf(p.y + 0.02) < 0.01
	check(on_y, "floor: items sit on the hit point")

	# SURFACE: a wall; the arena is turned so that its down points at the wall, items lean along the wall normal
	var wall := StaticBody3D.new()
	var wcol := CollisionShape3D.new()
	var wbox := BoxShape3D.new()
	wbox.size = Vector3(1, 10, 10)
	wcol.shape = wbox
	wall.add_child(wcol)
	wall.position = Vector3(10.5, 0, 0)    # its face is at x = 10, normal -x
	root.add_child(wall)
	for i in 4:
		await physics_frame
	var wa := _arena(ScatterArea.Ground.SURFACE, Vector2(6, 6), 2.0)
	wa.position = Vector3(8.0, 0, 0)
	wa.rotation = Vector3(0, 0, PI * 0.5)  # local down (-y) now points to +x, toward the wall
	wa.reach_down = 4.0
	root.add_child(wa)
	for i in 5:
		await physics_frame
	var ws := _local_positions(wa)
	check(ws.size() > 20, "surface: items on a wall (%d)" % ws.size())
	var lean_ok := true
	for t in wa.transforms:
		var up := (wa.global_transform.basis * t.basis.y).normalized()
		lean_ok = lean_ok and up.dot(Vector3(-1, 0, 0)) > 0.99
	check(lean_ok, "surface: items stand out of the wall along its normal")
	var flat_a := _arena(ScatterArea.Ground.SURFACE, Vector2(6, 6), 2.0)
	flat_a.keep_transforms = true
	flat_a.align_to_normal = 0.0
	flat_a.position = Vector3(8.0, 0, 0)
	flat_a.rotation = Vector3(0, 0, PI * 0.5)
	flat_a.reach_down = 4.0
	root.add_child(flat_a)
	for i in 5:
		await physics_frame
	var upright := true
	for t in flat_a.transforms:
		upright = upright and t.basis.y.normalized().dot(Vector3.UP) > 0.99
	check(upright, "surface: align_to_normal 0 keeps the arena's up")

	# nesting: replace_parent empties the footprint
	var parent := _arena(ScatterArea.Ground.PLANE, Vector2(10, 10), 2.0)
	parent.position = Vector3(40, 0, 0)
	var child := ScatterArea.new()
	child.ground = ScatterArea.Ground.PLANE
	child.size = Vector2(4, 4)
	child.density = 0.0001
	child.replace_parent = true
	child.keep_transforms = true
	parent.add_child(child)
	root.add_child(parent)
	await process_frame
	var hole := false
	for p in _local_positions(parent):
		hole = hole or (absf(p.x) < 2.0 and absf(p.z) < 2.0)
	check(not hole and parent.items > 100, "nesting: replace_parent leaves the child's footprint empty")

	# rebuild does not pile up
	var n0 := plane.get_child_count()
	plane.build()
	check(plane.get_child_count() == n0, "build() again replaces the old items")
	print("scatter check: ", "ok" if fails == 0 else "%d failed" % fails)
	quit(1 if fails else 0)
