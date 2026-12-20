# flecs

[flecs](https://github.com/SanderMertens/flecs) as a Godot class, same calls as `EnttWorld` in
`../entt` so a game can switch between the two. It builds to its own library (`libflecs`).

`FlecsWorld` (a `RefCounted`) owns a flecs world. Each component name becomes a real flecs
component holding a Variant (with ctor/dtor/copy/move hooks), and `query` is a real flecs query:
`with` terms are required, `without` terms use the Not operator.

```gdscript
var w := FlecsWorld.new()
var e := w.create()
w.set_component(e, "hp", 10)
for id in w.query(["hp"], ["dead"]):
    w.set_component(id, "hp", w.get_component(id, "hp") - 1)
```

Calls are the table in `../entt/README.md`. A query is built and freed on every call; cache the
result in GDScript if you run the same one every frame.

Not exposed yet: systems, observers, relationships (pairs), `ecs_progress`. They are in the vendored
flecs, they only need a binding when a game wants them.

Build: `GODOT_CPP=/path/to/godot-cpp scons platform=linux target=template_debug`. flecs is C, so the
SConstruct compiles `third_party/flecs.c` with the C compiler (warnings off for that one file).
Tests: `test/world.gd`.
flecs is MIT, kept in `third_party/` with its LICENSE; only the amalgamated `flecs.c` / `flecs.h` are vendored.
