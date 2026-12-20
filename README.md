# gdtoolbox

A plugin loader for the Godot 4.7 editor, and a set of tools that come with it. Drop a tool
folder into `addons/toolbox/tools/` and it is found and loaded: no editing of `project.godot`,
no enabling plugin by plugin. A **Toolbox** dock lists every tool with a switch.

## Install

1. Copy the `addons/` folder into your project's `res://`.
2. Project Settings → Plugins → enable **toolbox**.
3. Open the **Toolbox** dock (bottom right by default) and switch on the tools you want.

The C++ layer in `tools/cpp/` is a GDExtension and has to be built first; see its README.
Everything else is plain GDScript.

## How it works

- `addons/toolbox/plugin.gd` scans `addons/toolbox/tools/` every few seconds. A folder with a
  `plugin.cfg` is a tool and is loaded. A folder without one is a group that only holds tools.
  Both nest as deep as you like.
- A tool is named by its path below `tools/`, for example `own/editor/dock_collapse`.
- A tool runs only while it and every group above it is on. Switching a group off stops
  everything inside it and leaves the tools' own switches alone. The switches are saved in
  `addons/toolbox/tools_config.cfg` (`[tools]` and `[groups]`).
- A tool whose files change on disk is reloaded in place, with no editor restart. The dock can
  reload one tool or a whole group.

## Layout of `tools/`

```
tools/
  own/          what I wrote
    editor/       changes the editor
    extra_nodes/  nodes and resources you use in games
  community/    what others wrote, with their own licence
    editor/
  cpp/          my C++ layer, one GDExtension
```

Every tool has its own README with the details. Start there.

### own/editor

| Tool | What it does |
|---|---|
| [better_filesystem](addons/toolbox/tools/own/editor/better_filesystem/README.md) | A file browser in the bottom panel that replaces the FileSystem dock: fuzzy filter, favorites, saved views, thumbnails, "Used by". |
| [devbots](addons/toolbox/tools/own/editor/devbots/README.md) | Test bots for a game: walk, jump, map reachability, random soak test, camera tour. One report, same seed same result. |
| [dock_collapse](addons/toolbox/tools/own/editor/dock_collapse/README.md) | Arrows at the viewport edges that close and open the side docks. |
| [external_nodes](addons/toolbox/tools/own/editor/external_nodes/README.md) | Groups every addon class under one **External** entry of *Create New Node*. |
| [scene_preprocess](addons/toolbox/tools/own/editor/scene_preprocess/README.md) | Checks and bakes before F5/F6 and before a scene starts. Also runs from the shell, for CI. |

### own/extra_nodes

| Tool | What it does |
|---|---|
| [ezanim](addons/toolbox/tools/own/extra_nodes/ezanim/README.md) | `AnimPlayer`: fades, pops, slides, wiggles and sequences in one node. |
| [ezsave](addons/toolbox/tools/own/extra_nodes/ezsave/README.md) | `Saves` autoload: manual slots, quicksave, rotating autosave, Continue, thumbnails. |
| [ezui](addons/toolbox/tools/own/extra_nodes/ezui/README.md) | Spring-physics UI (`UIDynamics`), `Control3D`, radial menu, inventory, parallax, containers. |
| [mats](addons/toolbox/tools/own/extra_nodes/mats/README.md) | One material node with layers on a modular shader: matcap, PBR, parallax, triplanar, noise. |
| [scatter](addons/toolbox/tools/own/extra_nodes/scatter/README.md) | `ScatterArea`: fills an area with grass, rocks or any model as MultiMeshes. |
| [spring](addons/toolbox/tools/own/extra_nodes/spring/README.md) | Exact spring-damper animation, stable at any frame time. |

### community

| Tool | By | Licence file |
|---|---|---|
| [script-ide](addons/toolbox/tools/community/editor/script-ide/README.md): the Script editor as an IDE with an outline | Marius Hanl, [Maran23/script-ide](https://github.com/Maran23/script-ide) | yes |
| [InstanceDock](addons/toolbox/tools/community/editor/InstanceDock/README.md): a dock of scenes to instance | KoBeWi, [Godot-Instance-Dock](https://github.com/KoBeWi/Godot-Instance-Dock) | yes |
| [inspector_tabs](addons/toolbox/tools/community/editor/inspector_tabs/README.md): the Inspector split into tabs | PiCode, [Godot-Inspector-Tabs](https://github.com/PiCode9560/Godot-Inspector-Tabs) | yes |
| [godot_mcp_server](addons/toolbox/tools/community/editor/godot_mcp_server/README.md): editor side of an MCP bridge | `godot-mcp-enhanced` | no |
| [mesh_inspector](addons/toolbox/tools/community/editor/mesh_inspector/README.md): mesh statistics in the Inspector | `@Gamehooe` | no |
| [plugin-sync](addons/toolbox/tools/community/editor/plugin-sync/README.md): runs a project's sync script | unknown | no |

### cpp

`tools/cpp/` holds the hot and generic parts as one GDExtension (`toolbox.gdextension`): state
machines, input and frame buffers, checkpoints, jump feel, hitboxes, movers, turn-based and card
game templates, and bindings for `entt` and `flecs`. See
[`tools/cpp/README.md`](addons/toolbox/tools/cpp/README.md) for the classes and the build, and
`docs/` for the design notes. `ROADMAP.md` lists what is next.

## Add your own tool

Make a folder under `own/` (or `community/`) with a `plugin.cfg` and a `plugin.gd`, the same as
any Godot editor plugin. Within a few seconds it shows up in the dock. Put a README next to it.

## Licence

The toolbox and my own code under `own/` and `cpp/` are MIT, see `LICENSE`. These keep their own
licence files: `script-ide`, `InstanceDock`, `inspector_tabs`, the Extra Controls in
`own/extra_nodes/ezui/utils/`, and the vendored `entt`, `flecs` and `dev-console` in `cpp/`.
The three community tools marked "no" above came without a licence file, and
`CollapsibleContainer` in `ezui` has none here either: check their origin before you reuse them.
