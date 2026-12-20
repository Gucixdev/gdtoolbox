# dock_collapse

Two small arrows on the left and right edge of the central viewport. One click closes
every dock on that side of the editor, the next click opens them again, so the 2D/3D
view and the script editor get the whole window when you need it.

Godot 4.7 only: it uses `EditorDock`.

## Use

1. Enable **toolbox**, then leave `own/editor/dock_collapse` switched on in the Toolbox dock.
2. Click the arrow at the middle of the left or right edge of the centre view.
   - first click: the docks on that side close, one after the other;
   - second click: they open again.

The arrows follow the viewport when you resize it. The editor output prints which docks
each arrow controls (`[dock_collapse] docks on the left: ...`).

## Limits

- The **FileSystem** dock is never touched. It is often moved by hand, and a generic
  collapse closed it in places where it was not expected.
- Docks are closed one by one with `close()` / `open()`. Which tab of a dock group is
  active after reopening is up to Godot and cannot be set from here.
- Godot has no public API for the dock layout. The plugin looks up the editor's own
  nodes by name (`DockVSplitLeftL`, `DockVSplitLeftR`, `DockVSplitRightL`,
  `DockVSplitRightR`, `DockVSplitCenter`). If a Godot update renames them, the arrows
  do not appear and the plugin prints a warning. Nothing else breaks.
- Other ways to collapse the split containers (hiding them, `set_collapsed`, setting
  `split_offsets`, simulating a drag) were tried and did not hold. Closing docks one by
  one was the only one that worked.

## Files

| File | What it does |
|---|---|
| `plugin.gd` | Finds the docks and the centre view, creates the two arrows. |
| `dock_edge_arrow.gd` | The arrow button: placement and the close/open toggle. |
