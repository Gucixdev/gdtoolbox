# Roadmap

What is done, what is next, and what is only an idea. Details live in `docs/`.

## Done

- Auto-loading tool manager with hierarchy, per-tool enable/disable, reload on change.
- C++ layer (`addons/toolbox/tools/cpp`), tested headless in Godot 4.7.2:
  `Fsm`, `FsmState`, `Hfsm`, `InputBuffer`, `FrameBuffer`, `Checkpoints`, `CoyoteJump`, `XJump`,
  `Hitbox`, `Hurtbox`, `HitboxFrames`, `PlatformerMover`, `TopDownMover`, `FirstPersonController`,
  `ThirdPersonController`, `TurnBased`, `CardGame`, `RtsController`. See `docs/cpp.md`.
- `Lod` and `HierarchyLod` (`cpp/lod.cpp`): distance levels with hysteresis and culling; a group swaps to a proxy far away and its children stop processing. Test: `cpp/test/lod.gd`.
- The old GDScript versions of everything ported to C++ are kept in `unused/gd-ports/` (`.gdignore`, so Godot never scans them).
- ECS plugins: `EnttWorld` (EnTT) and `FlecsWorld` (flecs), same API, separate libraries. See `docs/ecs.md`.

## Next

- [ ] Release builds for Linux and Windows of `toolbox`, `entt`, `flecs`; load the release library in a test once.
- [ ] Decide whether the built binaries are committed or published as release assets.
- [ ] flecs: systems, observers, pairs (relationships), `ecs_progress`, a cached query handle.
- [ ] EnTT / flecs: a node wrapper that runs systems each physics frame.
- [ ] The 27 empty ECS component files from the old core (attack, health, mana, ...): fill them, or replace them by named components on `EnttWorld` / `FlecsWorld`.
- [ ] Single-file plugin downloader (see `docs/ideas.md`).
- [ ] godotexp: obfuscation, stripping, minimal export build (see `docs/ideas.md`).

## Ideas from other engines

- [ ] Cell streaming (Bethesda style): a grid of cells loaded and freed around the player, with a changes-only save per cell.
- [ ] Lock-on with target switching, poise and stagger, parry/riposte windows, roll i-frames (FromSoftware style).
- [ ] Bloodstain: drop on death, recover by returning; replay it with `FrameBuffer`.
- [ ] LOD for physics and AI (tick rate by distance), not only meshes.
- [ ] GAS style attributes, timed effects and tags (Epic). Fills the 27 empty stat components. First pick.
- [ ] Deterministic fixed-step simulation with fixed-point math, for replay and rollback (Riot).
- [ ] Entity I/O: named outputs and inputs wired in data (Valve Source).
- [ ] Response rules: pick a line by matching context (Valve), feeds `markdown-dialogue`.
- [ ] Director: pacing from a stress meter (Left 4 Dead). Lag compensation by rewinding hitboxes with `FrameBuffer`.
- [ ] Fog of war: a visibility grid per team (Riot).
- [ ] Ability data: cost, cooldown, cast time, charges in one struct (Riot).
- [ ] Reaction table between elements, fire plus oil (Larian, Nintendo).
- [ ] Threat table for aggro and weighted loot affixes (Blizzard). Chunk streaming and noise worldgen (Mojang).

## Empty stubs in `tools/cpp` (waiting for a spec)

Files and folders that exist but hold nothing yet. Each line says what it is guessed to be.
None of them is started until its scope is written down in `docs/ideas.md`.

| Path | Guess |
|---|---|
| `fx.cpp` | Screen and sprite effects (shake, flash, hit stop, trails). |
| `ui.cpp`, `widget.cpp` | UI helpers and reusable widgets. |
| `mats/{vat,phong,matcap,anim,blin_phong,springdump_anim}.cpp` | Materials. They are shaders, so likely `.gdshader` plus a thin class, not C++ logic. |
| `dialogue/markdown-dialogue.cpp` | Dialogue graph parsed from a Markdown file (needs the format first). |
| `dots/` | Unity DOTS style data-oriented layer. Probably covered by `entt/` and `flecs/`. |
| `gasp/` | Unknown (Game Animation Sample Project?). |
| `UE_blueprints/` | Unknown (Unreal Blueprints style visual scripting?). |

## Other languages

- `rust/`: rapier and bevy, only a one-line readme so far.
- `lean4/`: empty. Meant for proofs of the C++ pieces (frame buffer ring, queue rules of the FSMs).
