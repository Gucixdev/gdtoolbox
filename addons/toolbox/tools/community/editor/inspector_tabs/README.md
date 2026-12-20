# inspector_tabs

Third-party plugin. Splits the Inspector into tabs, one per class in the node's inheritance chain
(for example `Node3D`, `MeshInstance3D`, your script), instead of one long list.

- Author: PiCode, version 0.10-stable.
- Upstream: [PiCode9560/Godot-Inspector-Tabs](https://github.com/PiCode9560/Godot-Inspector-Tabs).
- Licence: `LICENSE` in this folder.

## Use

Enable **toolbox** and switch on `community/editor/inspector_tabs`. Select a node: the
Inspector shows tabs at its edge.

### Settings

Four editor settings, under `inspector_tabs/` in *Editor → Editor Settings*:

| Setting | What it changes |
|---|---|
| `tab_layout` | Where the tabs sit. |
| `tab_style` | How a tab looks. |
| `tab_property_mode` | How properties are shown in a tab. |
| `merge_abstract_class_tabs` | Whether abstract classes get their own tab or are merged. |

The exact choices of each are listed in the editor's settings window.

## Notes

- It reads your project's global class list to place script classes into tabs.
- It adds descriptions to its own editor settings by finding the editor's settings window
  from outside (`editor_settings_description.gd`), so a Godot update can break that part. If the
  Inspector looks wrong, switch the tool off in the Toolbox dock.

## Files

`plugin.gd`, `inspector_tabs.gd` (the tab logic), `editor_settings_description.gd`.
