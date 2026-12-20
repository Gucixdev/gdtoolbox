# ECS plugins

Two proven engines, each in its own library so you load only the one you want.

| | `entt/` | `flecs/` |
|---|---|---|
| Class | `EnttWorld` | `FlecsWorld` |
| Engine | EnTT (C++20 header-only) | flecs (C, amalgamated) |
| Components | one sparse-set pool per name, Variant values | one flecs component per name, Variant values with lifecycle hooks |
| Query | smallest pool walked, others checked | real flecs query, `Not` operator for exclusion |

Both are `RefCounted` and have the same calls: `create`, `destroy`, `alive`, `count`, `entities`,
`clear`, `set_component`, `get_component`, `has_component`, `remove_component`, `components_of`,
`query(with, without)`. `query` returns sorted ids. A recycled slot gets a new id.

Switching engines in a game is changing the class name.

## Not done

- flecs systems, observers, pairs, `ecs_progress`.
- A node that runs systems every physics frame for either engine.
- Typed (non-Variant) components for speed; Variant storage is the price of GDScript access.

## Build

`GODOT_CPP=... scons platform=linux target=template_debug` inside `entt/` or `flecs/`. Only debug for Linux is built so far.
Third-party sources are in each `third_party/` with their MIT license.
