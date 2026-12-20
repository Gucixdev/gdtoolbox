# external_nodes

Puts every node and resource class that comes from an addon under one **External**
entry of the *Create New Node* and *Create Resource* dialogs. Without it, addon classes
are scattered under `Node2D`, `Node3D`, `Control` and so on, mixed with the built-in ones.

## Use

Enable **toolbox** and leave `own/editor/external_nodes` on. Open *Create New Node*
(Ctrl+A in the scene dock): an **External** entry holds everything your addons add. It
is regrouped again after every edit of the search box, so searching still works.

## What counts as external

A class is external when its script lives under `res://addons/`. To change that, edit
`EXTERNAL_PATHS` at the top of `plugin.gd`. `GROUP_NAME` is the entry's title.

## How it works and what can go wrong

The dialog is an editor-internal class with no API. The plugin finds it, then moves the
dialog's own tree items under a new `External` item. Items are moved, never copied or freed,
because the dialog keeps pointers to them. Subclasses of an external class move with it.

- Dialogs are created lazily (every resource picker owns one), so the plugin keeps looking
  for new ones. The intervals are the constants `FIND_EVERY` (2 s) and `POLL_SECONDS` (0.25 s).
- If it cannot find something it expects, the dialog stays as the editor built it.
- It depends on the dialog's internals. If a Godot update changes the dialog and the
  list looks wrong, switch this tool off in the Toolbox dock. Nothing else depends on it.

## Files

`plugin.gd` only.
