# gdtoolbox

Auto-loading plugin loader for the Godot 4.7 editor. Drop a sub-plugin folder
into `addons/toolbox/tools/` and it's picked up automatically — no manual
`project.godot` editing, no per-plugin enable dance. A "Toolbox" manager dock
shows every discovered tool with a per-tool enable/disable toggle.

Drop the `addons/` folder into your project's `res://` and enable **toolbox**
in Project Settings → Plugins.

## How it works

- `addons/toolbox/plugin.gd` scans `addons/toolbox/tools/` every few seconds. A
  folder with a `plugin.cfg` is a tool and gets loaded; a folder without one is a
  group that only holds tools. Both nest as deep as you like, and a tool may hold
  child tools. A tool is named by its path below `tools/` (`editor/dock_collapse`).
- An entry runs only while it and everything above it is enabled. Switching a group
  off stops everything inside it without touching the flags of the tools themselves.
  The flags live in `addons/toolbox/tools_config.cfg` (`[tools]` and `[groups]`).
- The **Toolbox** dock (bottom-right by default) shows the same tree with a checkbox
  per entry; entries under a disabled parent are greyed out. Reload works on one
  tool or on a whole group.
- A tool whose files change on disk is reloaded in place, no editor restart.
- **external_nodes** (bundled) puts every class that comes from an addon under one
  **External** entry of the Create New Node dialog, instead of scattering them under
  Node2D, Node3D, Control. It edits the editor's own dialog from outside, so it is the
  tool to switch off first if a Godot update changes that dialog.
- **dock_collapse** (bundled, see below) also hides/shows the Toolbox dock
  itself along with the rest of the editor's side docks.

Layout of `tools/`: `own/` is what I wrote (`own/editor/` changes the editor, `own/extra_nodes/` holds nodes and
resources you use in games), `community/` is what others wrote and keeps its own licence, and `cpp/` is my C++ layer.
A tool is addressed by its path below `tools/`, for example `own/editor/dock_collapse`.

Ships with a bunch of tools pre-installed as a working demo of the
auto-discovery mechanism — some are own tools, several are third-party
(full credit below, each keeps its own license file where it shipped with one).

## Bundled tools

### Own tools

- **dock_collapse** — collapse/expand arrows for the editor's left/right side
  docks (Godot 4.7 `EditorDock`), including the Toolbox dock itself.
- **ezanim** — `AnimPlayer`: one node for fades, pops, slides, wiggles
  (replaces the old separate `EzAnim`/`EzAnimPlayer`/`UIAnim`).
- **mats** — `Mat`: shader material node (matcap/PBR layers over one uber-shader),
  with per-surface override (`surface_idx`) for multi-material meshes. Also ships
  standalone derivative shaders: POM, triplanar PBR, dissolve, outline, SSAO post.
- **ezdialogue** — `DialogueSystem`: plays a `DialogueGraph` resource
  (`start()`/`advance()`/`choose()`, `line`/`choices` signals, branches and
  quests via `DialogueNode`/`DialogueChoice`).
- **ezsave** — `SaveSystem`: Skyrim/Witcher-style saves (manual/quick/rotating
  autosave, continue, thumbnails, `.bak`) behind the autoload `Saves` — track
  a node via group `"save"` + Inspector metadata `save_props`, or
  `Saves.track($Node, ["position", "hp"])` from code.
- **ezui** — `Control3D` puts any `Control` (a `ProgressBar`, a `Label`, a
  whole HUD) into 3D space via an internal `SubViewport` billboarded onto a
  `Sprite3D` — replaces the old separate `EzHealthBar3D`/`ProgressBar3D`
  (for a flat panel/button/bar, just use the built-in `Panel`/`Button`/
  `ProgressBar` directly — `Ez9*` is gone). `UIDynamics` is one-node spring
  physics for UI (hover/press/focus/appear react on their own, pure
  GDScript, no Tweens to hand-wire). `EzUI` is a plain marker node for a UI
  subtree's root. Also still here: **EzParallaxBg** (generic parallax for
  2D or 3D — point an `EzParallaxLayerEntry` at each child's `NodePath` with
  a `shift` float, 0=static/background to 1=moves with the camera 1:1),
  **EzEquipment** (named equipment slots over arbitrary `Resource` items),
  **EzInventory** (generic scroll-to-select hotbar, slot count scales with
  `backpack_level`), and a radial menu (`radial/RadialMenu.gd`).
- **godot_mcp_server** — WebSocket bridge exposing the editor (scene tree,
  properties, project settings, console/errors, running scenes) to an MCP
  client, with a locally-generated auth secret per session.
- **plugin-sync** — syncs a GDScript linter plugin in from a source project.
- **mesh_inspector** — surface, vertex and triangle counts plus local and world
  bounding box size/volume at the top of the Inspector for a `MeshInstance3D` or a
  `Mesh` resource. Counts come from the surface arrays (cheap on big meshes); the
  logic is in `mesh_stats.gd` with tests in `tests/`.

### Third-party tools (bundled with their MIT licenses and original authors)

Each of these is MIT licensed; the license text with the author's copyright line
sits next to the code (`LICENSE` in the tool folder).

- **script-ide** by Marius Hanl
  ([Maran23/script-ide](https://github.com/Maran23/script-ide)) — transforms the Script UI
  into an IDE-like tabbed interface with an improved Outline.
  ([`LICENSE`](addons/toolbox/tools/community/editor/script-ide/LICENSE))
- **dev-console** by cherttov
  ([godot-dev-console](https://github.com/cherttov/godot-dev-console)) — in-game developer
  console to run/output in-game commands.
  ([`LICENSE`](addons/toolbox/tools/dev-console/LICENSE))
- **InstanceDock** by KoBeWi
  ([Godot-Instance-Dock](https://github.com/KoBeWi/Godot-Instance-Dock)) — dedicated
  dock to keep scenes close at hand for instancing.
  ([`LICENSE`](addons/toolbox/tools/community/editor/InstanceDock/LICENSE))
- **inspector_tabs** by PiCode9560
  ([Godot-Inspector-Tabs](https://github.com/PiCode9560/Godot-Inspector-Tabs)) — splits
  the Inspector's property classes into their own tabs.
  ([`LICENSE`](addons/toolbox/tools/community/editor/inspector_tabs/LICENSE))
- **Extra Controls** by Don Tnowe
  ([godot-extra-controls](https://github.com/don-tnowe/godot-extra-controls)) — the
  container and control helpers in `ezui/utils/`.
  ([`LICENSE.tnowe-extra-controls`](addons/toolbox/tools/own/extra_nodes/ezui/utils/LICENSE.tnowe-extra-controls))

## License

MIT (see `LICENSE`). The bundled third-party tools above are MIT too and keep
their own copyright notices in their folders.
