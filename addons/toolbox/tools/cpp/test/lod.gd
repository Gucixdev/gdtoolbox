extends SceneTree

var fails := 0
func eq(a: Variant, b: Variant, what: String) -> void:
	if str(a) != str(b):
		fails += 1
		print("FAIL ", what, ": got ", a, " want ", b)

func _initialize() -> void:
	run.call_deferred()

func vis(l: Node) -> Array:
	return l.get_children().map(func(c: Node) -> bool: return c.visible)

func run() -> void:
	await process_frame
	var lod: Node3D = ClassDB.instantiate("Lod")
	lod.distances = PackedFloat32Array([10, 30])
	lod.hysteresis = 0.1
	eq(lod.level_for(5, 0), 0, "near")
	eq(lod.level_for(10.5, 0), 0, "inside hysteresis band stays near")
	eq(lod.level_for(11.5, 0), 1, "past the band")
	eq(lod.level_for(9.5, 1), 1, "coming back inside the band stays")
	eq(lod.level_for(8.9, 1), 0, "back under the band")
	eq(lod.level_for(100, 0), 2, "far skips levels")
	eq(lod.level_for(1, 2), 0, "far to near")
	eq(lod.level_for(35, 2), 2, "stays far")
	for n in ["High", "Mid", "Low"]:
		var m := Node3D.new(); m.name = n; lod.add_child(m)
	var viewer := Node3D.new()
	root.add_child(viewer)
	root.add_child(lod)
	lod.target = viewer
	var changes: Array = []
	lod.level_changed.connect(func(l: int) -> void: changes.append(l))
	viewer.position = Vector3(5, 0, 0)
	lod.update_now()
	eq(vis(lod), [true, false, false], "high shown")
	viewer.position = Vector3(20, 0, 0)
	lod.update_now()
	eq(vis(lod), [false, true, false], "mid shown")
	viewer.position = Vector3(50, 0, 0)
	lod.update_now()
	eq(vis(lod), [false, false, true], "low shown")
	eq(changes, [1, 2], "signal on change only")
	lod.update_now()
	eq(changes, [1, 2], "no repeat signal")
	lod.cull_distance = 100.0
	viewer.position = Vector3(150, 0, 0)
	lod.update_now()
	eq(vis(lod), [false, false, false], "culled")
	eq(lod.is_culled(), true, "culled flag")
	viewer.position = Vector3(95, 0, 0)
	lod.update_now()
	eq(lod.is_culled(), true, "still culled inside hysteresis band")
	viewer.position = Vector3(80, 0, 0)
	lod.update_now()
	eq(vis(lod), [false, false, true], "back to low")

	# hierarchy: proxy replaces the group far away and puts the children to sleep
	var h: Node3D = ClassDB.instantiate("HierarchyLod")
	h.proxy_distance = 100.0
	var a := Node3D.new(); a.name = "A"
	var b := Node3D.new(); b.name = "B"
	var proxy := Node3D.new(); proxy.name = "Proxy"
	for c in [a, b, proxy]:
		h.add_child(c)
	h.proxy_path = NodePath("Proxy")
	root.add_child(h)
	h.target = viewer
	viewer.position = Vector3(10, 0, 0)
	h.update_now()
	eq([a.visible, b.visible, proxy.visible], [true, true, false], "near: real children")
	eq(h.is_proxied(), false, "not proxied")
	viewer.position = Vector3(200, 0, 0)
	var sig: Array = []
	h.proxy_changed.connect(func(p: bool) -> void: sig.append(p))
	h.update_now()
	eq([a.visible, b.visible, proxy.visible], [false, false, true], "far: proxy only")
	eq(a.process_mode, Node.PROCESS_MODE_DISABLED, "children asleep")
	eq(proxy.process_mode, Node.PROCESS_MODE_INHERIT, "proxy awake")
	viewer.position = Vector3(95, 0, 0)
	h.update_now()
	eq(h.is_proxied(), true, "hysteresis keeps the proxy at 95")
	viewer.position = Vector3(80, 0, 0)
	h.update_now()
	eq([a.visible, proxy.visible, a.process_mode], [true, false, Node.PROCESS_MODE_INHERIT], "near again")
	eq(sig, [true, false], "proxy signals")
	print("FAILS=", fails)
	quit(1 if fails else 0)
