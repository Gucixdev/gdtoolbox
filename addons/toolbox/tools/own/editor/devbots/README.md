# devbots

Bots that test a game so you do not have to walk every metre yourself.

## DevBot (the one to add) and its modules

One node, `DevBot`. It owns a `CharacterBody3D` and a list of modules, runs them one after another and writes one report. The modules
are small resources in `modules/`, each in its own file; you pick which ones go in the `modules` array in the Inspector or in code.

```gdscript
var bot := DevBot.new(); add_child(bot)
bot.body = player
bot.add_jump()                       # measures the real jump...
bot.add_map().must_walk_to = [bonfire_pos]   # ...DevMap uses it, and checks the bonfire can be walked to
bot.add_monkey(60.0)
await bot.run()
bot.write_report("user://devbot.md")  # + devbot.json
quit(bot.exit_code())
```

| Module | What it does |
|---|---|
| `DevWalk` | `waypoints`: walks them, jumps when it stops moving, says reached or STUCK per point and puts a stuck body on the waypoint so the rest of the route is still tested. |
| `DevJump` | Measures standing and running jump (height, distance, air time) from flat ground. `try_from[i]` -> `try_to[i]`: runs, jumps at walls and edges, brakes in the air, says arrived / fell / timeout. `calibrate(map)` feeds the numbers to a MapBot. |
| `DevMap` | Floods what the capsule can reach on foot, with a jump and with a little more: ways out of the map (void, outside `bounds`), jump-only shortcuts, glitch skips. `must_walk_to` / `must_jump_to` are places that have to be reachable (a bonfire, a door). Takes the jump from a `DevJump` before it in the list. Uses MapBot inside. |
| `DevMonkey` | Random keys for `duration` seconds: counts falls (and rescues them), stuck places, launches, cells visited. |
| `DevFly` | A camera tour: `add_stop`, `add_scan`, `add_walk_stops`; a picture per stop and ms, draws, primitives, video memory. `max_draws`, `max_prims`, `max_ms` are budgets, a view over one is a problem. Needs a window. |
| `DevDummy` | The bot stands as a training dummy: `bot.take_damage(amount, element, source)` is logged, a label shows total, hits and DPS, `by_element` splits it. |

Write your own: extend `DevModule`, override `run(bot)` (a coroutine; write `bot.input`, use `await bot.step()`), `report()`, `problems()`.

**2D and 3D.** `body` is a `CharacterBody3D` or a `CharacterBody2D`; the modules do not know which. They talk to the bot in one language:
`pos()` (Vector3 in metres, y up), `vel()`, `on_floor()`, `steer_to(point)`, `go_forward()`, `turn()`, `ray_hit(a, b)`, `make_label()`.
A 2D body is converted (`pixels_per_unit`, 64 by default). `layout_2d` is `SIDE` (a platformer: gravity, y up) or `TOP` (a view from
above: no gravity, so no jumping; `DevJump` says it is skipped). `DevMap` is 3D only for now and says so in the report.
`make_body_2d(at)` makes a plain 2D body.

**How it moves the body (`drive`).** `KEYS` presses WASD, Shift and Space, so the body's own controller moves it and its real speed, jump
and collisions are tested (the keys are global: a human playing at the same time fights the bot). `REMOTE`: if the body has a `remote`
property the bot puts its `DevInput` there and the controller reads move, sprint and jump from it, independent of the keyboard. `SELF`:
the bot moves any plain `CharacterBody3D` itself, with no controller and no window, several bots at once; set the numbers to match your
player. `make_body(at)` makes a plain capsule body for it.

**Deterministic and controlled.** All randomness comes from `rng_seed`; the same seed gives the same run and the same report (no dates,
no paths). `check_determinism` runs every module twice and flags the ones whose results differ as NONDETERMINISTIC (`DevFly` is left out,
its timings depend on the machine). `problems()` counts what the modules found wrong, `exit_code()` is 0 or 1 for a CI job, and
`report_markdown()` / `write_report(path)` end in PASS or FAIL.

In a level scene (`scripts/level.gd` here) the flags build one bot: `--walk="x,y,z;..."`, `--jump`, `--monkey=SECONDS`, `--perf=N`
(windowed), `--drive=keys|remote|self`.

## MapBot

The engine inside `DevMap`, also usable alone as a node: a guard that puts a falling player back, and `analyze()`.

MapBot's own docs:

One node, two jobs.

**Guard, in the game.** Set `guard` to the player's `CharacterBody3D`, give it a `kill_y` and optionally `bounds`. A body that falls
below `kill_y` or leaves `bounds` is put back at the last place it stood on solid ground, `rescued(from, to)` is emitted. No death by
a hole nobody noticed.

**Analysis, in the editor or headless.** Put the node where the player may stand and `await analyze()`. It floods every cell the
player's capsule can reach with physics queries only (no player needed, colliders must exist, so wait a few physics frames after
loading), three times:

| pass | what the capsule may do | what it adds to the report |
|---|---|---|
| walk | walk, step up kerbs (`step_height`), climb slopes up to `floor_max_angle_deg`, drop off ledges | `void` (an edge with nothing below), `outside` (reachable ground outside `bounds`) |
| jump | plus a jump of `jump_height`, `jump_reach` far | `jump_only`: places you reach only by jumping, i.e. shortcuts past whatever was meant to be in the way |
| glitch | plus `glitch_margin` more height and one more metre | `glitch`: skips that a small change to movement (a ledge grab, a crouch jump) would open |

`can_reach(point, pass)` and `reach_report(point)` ("walk", "jump", "glitch" or "no") answer for a single point, which is how you
check that a route or a bonfire is reachable without playing.

Numbers default to this project's player (capsule 0.35 × 1.8, step 0.45, jump 1.2). Copy them from yours.

Findings are `{kind, node, at, detail}`, one per 4 m so a long ledge does not make a hundred lines.

### Limits worth knowing

- The grid (`cell`, default 0.5 m) decides what passage it can see. At 1.0 m a 1 m wide gap is reported as blocked, which looked like 113
  glitch skips in one level and was 5 real ones at 0.5 m. Prefer 0.5.
- `max_cells` is per pass. A pass that hits it sets `truncated`, and then the diff between passes is not trustworthy.
- It models standing, walking and one jump. Wall-clipping through thin geometry, physics bugs, moving platforms and enemies are not covered.
- It says what is reachable, not what is intended: every `jump_only` line needs a human to say "yes, that is the jump the level wants".

## DevAudit (class, no node)

Static checks of a loaded scene: `z_fight` (coplanar faces of different materials) and `texture` (an empty or missing texture a shader reads).

```
godot --headless --path . --script addons/toolbox/tools/own/editor/devbots/audit.gd -- res://scenes/levels/a.tscn
```

## Tests

```
godot --headless --path . --script addons/toolbox/tools/own/editor/devbots/test_bots.gd
godot --headless --path . --script addons/toolbox/tools/own/editor/devbots/test_map_bot.gd
```

`test_bots.gd` runs DevBot with its modules in all three drives against a tiny world (a wall that cannot be climbed, a block that can, a\nledge that cannot, an island with open edges): walk, jump, map, monkey, fly, dummy, the report file and the determinism check, with a\nmodule that is random on purpose to prove the check catches it.

builds a small map with a kerb, a 1 m wall, a platform, an open edge and a 3 m wall, and checks each of them, plus the guard.
