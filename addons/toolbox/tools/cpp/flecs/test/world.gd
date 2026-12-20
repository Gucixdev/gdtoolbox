extends SceneTree

# godot --headless --path <project with flecs.gdextension built> --script res://addons/toolbox/tools/cpp/flecs/test/world.gd

var fails := 0
func eq(a: Variant, b: Variant, what: String) -> void:
	if str(a) != str(b):
		fails += 1
		print("FAIL ", what, ": got ", a, " want ", b)

func _initialize() -> void:
	var w: RefCounted = ClassDB.instantiate("FlecsWorld")
	var a: int = w.create()
	var b: int = w.create()
	var c: int = w.create()
	eq(w.count(), 3, "count")
	w.set_component(a, "hp", 10)
	w.set_component(b, "hp", 5)
	w.set_component(c, "name", "bob")
	w.set_component(a, "enemy", true)
	w.set_component(b, "pos", Vector2(1, 2))
	eq(w.get_component(b, "pos"), Vector2(1, 2), "vector component")
	eq(w.get_component(c, "hp", -1), -1, "default when missing")
	eq(w.get_component(a, "nope", "x"), "x", "default for unknown name")
	eq(w.has_component(a, "enemy"), true, "has")
	w.set_component(a, "hp", 7)
	eq(w.get_component(a, "hp"), 7, "overwrite")
	eq(Array(w.query(["hp"])), [a, b], "query hp")
	eq(Array(w.query(["hp"], ["enemy"])), [b], "query without")
	eq(Array(w.query(["hp", "enemy"])), [a], "query two")
	eq(Array(w.query(["ghost"])), [], "unknown component")
	eq(Array(w.query([])), [], "empty query")
	var comps := Array(w.components_of(a)); comps.sort()
	eq(comps, ["enemy", "hp"], "components_of")
	eq(w.remove_component(a, "enemy"), true, "remove")
	eq(w.remove_component(a, "enemy"), false, "remove twice")
	eq(w.destroy(b), true, "destroy")
	eq(w.alive(b), false, "dead")
	eq(w.get_component(b, "hp", "gone"), "gone", "dead entity reads default")
	eq(w.set_component(b, "hp", 1), false, "set on dead")
	eq(w.count(), 2, "count after destroy")
	var d: int = w.create()
	ok_ne(d, b, w)
	eq(Array(w.query(["hp"])), [a], "destroyed entity left the pool")
	for i in 20000:
		w.set_component(w.create(), "bulk", i)
	eq(w.query(["bulk"]).size(), 20000, "bulk")
	w.clear()
	eq(w.count(), 0, "clear")
	print("FAILS=", fails)
	quit(1 if fails else 0)

func ok_ne(d: int, b: int, w: RefCounted) -> void:
	if d == b:
		fails += 1
		print("FAIL recycled id equals old id (version should differ)")
