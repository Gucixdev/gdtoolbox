# InstanceDock

Third-party plugin. A dock that stores scenes you instance often, so they are one click away
instead of a trip through the FileSystem dock.

- Author: KoBeWi, version 1.4.
- Upstream: [KoBeWi/Godot-Instance-Dock](https://github.com/KoBeWi/Godot-Instance-Dock).
- Licence: `LICENSE` in this folder.

## Use

Enable **toolbox** and switch on `community/editor/InstanceDock`. A dock with slots
appears. It stores scenes in slots for instancing into the open scene. The upstream repository
documents the controls and the options in detail.

The dock registers its own project settings; look for them in *Project Settings* (turn on
*Advanced Settings*). The slot scene is `Scenes/InstanceSlot.tscn`.

## Notes

- Translations are in `Translations/` (`InstanceDock.pot` is the template).
- The plugin loads its dock scene by the full path
  `res://addons/toolbox/tools/community/editor/InstanceDock/Scenes/InstanceDock.tscn`. If you
  move the folder, update that path in `InstanceDockPlugin.gd`.

## Files

`InstanceDockPlugin.gd`, `PluginUtils.gd`, `Scenes/`, `Scripts/`, `Textures/`, `Translations/`.
