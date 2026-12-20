# cpp

The hot and generic parts of gdtoolbox as one GDExtension, `toolbox.gdextension`. Same
behaviour as the GDScript versions they replace, minus the VM: the state machines and the frame
buffer run every frame, so they are the first things moved.

| Class | What it is |
|---|---|
| `FsmState` | One state. Extend it in GDScript, override `_enter(prev, msg)`, `_exit(next)`, `_update(delta)`, `_physics_update(delta)`, `_handle_input(event) -> bool`. `entered` / `exited` signals fire too. |
| `Fsm` | Flat machine over its `FsmState` children. `change`, `back`, `is_in`, `changed`. A `change` made from inside a hook is queued. |
| `Hfsm` | A state that holds states. `change("Grounded/Run")` leaves and enters only the part of the path that differs. |
| `InputBuffer` | Remembers presses for `window` seconds: `press`, `peek`, `consume`, `age`. |
| `FrameBuffer` | Ring buffer of properties of `targets`, for rewind and ghosts: `record`, `apply`, `start_rewind`. |
| `Checkpoints` | Respawn points for 2D and 3D: `activate`, `respawn`, `watch`, `data` / `restore`. |
| `CoyoteJump`, `XJump` | Jump feel for a `CharacterBody2D/3D` parent: coyote time, buffered press, air jumps, release cut. Pure `step()` / `step_x()`. |
| `Hitbox`, `Hurtbox`, `HitboxFrames` | `smarthitboxes/`: teams, once-per-activation hits, invulnerability, health; `HitboxFrames` builds the shapes per animation frame. |
| `PlatformerMover`, `TopDownMover`, `FirstPersonController`, `ThirdPersonController` | `templates/movers`: bodies that play when dropped in a scene, each with a pure `step()`. |
| `TurnBased`, `CardGame`, `RtsController` | `templates/`: turn order (round robin or timeline), zones and moves of a card game (seeded), 2D RTS selection and orders. |

The tests are in `test/` (headless, run against a project that has the built extension).

Hooks are called `_enter`, not `enter` as in the old `.gd` files, because they are real virtuals now.

## Build

godot-cpp is not vendored. Use any checkout that supports api 4.7.

```sh
GODOT_CPP=/path/to/godot-cpp scons platform=linux target=template_debug
GODOT_CPP=/path/to/godot-cpp scons platform=linux target=template_release
GODOT_CPP=/path/to/godot-cpp scons platform=windows use_mingw=yes target=template_release
```

The libraries land in `bin/`, which `toolbox.gdextension` already points at. The first build also
compiles godot-cpp, which takes a few minutes.

## Other libraries

`entt/` and `flecs/` are separate libraries (own SConstruct and `.gdextension`): `EnttWorld` and `FlecsWorld`, the same calls over two proven ECS engines. See their READMEs.
