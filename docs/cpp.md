# The C++ layer

`addons/toolbox/tools/cpp` is one GDExtension (`toolbox.gdextension`) with the hot and generic
parts of the toolbox. The GDScript versions they replaced are kept in the trash, not in the tree.

## Classes

| Class | Notes |
|---|---|
| `FsmState`, `Fsm` | Hooks are the virtuals `_enter(prev, msg)`, `_exit(next)`, `_update`, `_physics_update`, `_handle_input -> bool`. A `change` made from inside a hook is queued. |
| `Hfsm` | A state that holds states. `change("A/B")` leaves and enters only the differing part. Update goes parent first, input leaf up. |
| `InputBuffer` | `press`, `peek`, `consume`, `age`, `clear`, window in seconds. |
| `FrameBuffer` | Ring of frames for rewind and ghosts. Changing `targets` or `properties` clears it. |
| `Checkpoints` | 2D and 3D respawn, `data` / `restore` for saving. |
| `CoyoteJump`, `XJump` | Pure `step(delta, on_floor, pressed)`; `XJump.step_x` returns 0 none, 1 ground jump, 2 air jump. |
| `Hitbox`, `Hurtbox` | Teams, one hit per activation, invulnerability by time, optional health and `died`. |
| `HitboxFrames` | Builds hitbox shapes from a per-animation, per-frame rect table; mirrors on `flip_h`. |
| `PlatformerMover`, `TopDownMover`, `FirstPersonController`, `ThirdPersonController` | Each has a pure `step(...)`. Third person builds its own SpringArm3D and Camera3D at runtime. |
| `TurnBased` | `ROUND_ROBIN` (by `initiative`) or `TIMELINE` (by `delay`). `upcoming(n)` does not include the current actor. |
| `CardGame` | Zones are named piles; `seed_value` makes shuffles repeatable. |
| `RtsController` | Drag select, right click order, grid `formation`. Units get `set_selected` / `move_to` when they have them. |

## Rules used in the port

- Virtual node methods (`_ready`, `_process`, input) are real C++ overrides, so GDScript cannot call them. Tests drive them through frames and `push_input`.
- godot-cpp has no `is_instance_valid`: objects are kept by instance id and looked up with `instance_from_id`.
- Logic that matters is a pure function (`step`, `formation`) so it is tested without a scene.

## Build and test

```sh
GODOT_CPP=/path/to/godot-cpp scons platform=linux target=template_debug
godot --headless --path <project with the extension> --script res://addons/toolbox/tools/cpp/test/state_buffers.gd
godot --headless --path <project with the extension> --script res://addons/toolbox/tools/cpp/test/jump_hitbox_templates.gd
```

Both print `FAILS=0` when everything passes. Build in a copy, not in the repo, so `bin/` and object files stay out of the tree.
