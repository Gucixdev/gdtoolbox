# Ideas

Written down so they are not lost. Nothing here is started.

## Single-file plugin downloader

One JSON or Markdown file lists plugins (from GitHub, the Godot asset library, anywhere). The
manager downloads them by copy and paste of that one file. Like an existing plugin of this kind,
but with the toolbox hierarchy, and with enable, disable, download, delete, and a lock that
blocks download or delete per entry.

## godotexp (Godot experience)

Protect and shrink a game on export. Areas: obfuscation, dead code analysis, hardening, safety,
secrets, minimizing, stripping.

- Obfuscate scripts and protect assets against reverse engineering.
- Find unused nodes and resources automatically.
- Release build should compile Godot with only what the project uses and strip the rest, so the binary is as small as possible.

## Empty stubs in `tools/cpp`

Each needs a short spec before any code. Fill the right column, then build it.

| Stub | What should it do? |
|---|---|
| `fx.cpp` | |
| `ui.cpp`, `widget.cpp` | |
| `mats/*` (vat, phong, matcap, anim, blin_phong, springdump_anim) | shader or C++? |
| `dialogue/markdown-dialogue.cpp` | Markdown format of a dialogue |
| `dots/`, `gasp/`, `UE_blueprints/` | |

## Rust and Lean

- `rust/`: rapier physics and bevy, as separate libraries.
- `lean4/`: proofs for the FrameBuffer ring and the queue rules of `Fsm` / `Hfsm`.
