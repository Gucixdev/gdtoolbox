# entt

[EnTT](https://github.com/skypjack/entt) as a Godot class. It builds to its own library
(`libentt`), separate from `toolbox`, so you load it only if you want it.

`EnttWorld` (a `RefCounted`) keeps entities as ints and components as Variants under a name.
Each name is one EnTT sparse-set pool, so `query` walks the smallest pool and checks the rest.

```gdscript
var w := EnttWorld.new()
var e := w.create()
w.set_component(e, "hp", 10)
w.set_component(e, "enemy", true)
for id in w.query(["hp"], ["dead"]):   # has hp, has no dead
    w.set_component(id, "hp", w.get_component(id, "hp") - 1)
```

| Call | |
|---|---|
| `create()`, `destroy(e)`, `alive(e)`, `count()`, `entities()`, `clear()` | Entity life. Ids carry a version, so a recycled slot gets a new id. |
| `set_component(e, name, value)`, `get_component(e, name, default)`, `has_component`, `remove_component`, `components_of(e)` | Components. Reading a dead entity or an unknown name returns the default. |
| `query(with, without)` | Sorted entity ids that have every `with` and none of `without`. |

Build: `GODOT_CPP=/path/to/godot-cpp scons platform=linux target=template_debug`. EnTT main needs
C++20, so this SConstruct swaps godot-cpp's `-std=c++17` for `-std=c++20`.
Tests: `test/world.gd` (headless, same file as flecs, with the class name changed).
EnTT is MIT, kept in `third_party/` with its LICENSE; only `src/entt` is vendored.
