# ezui

UI nodes for Godot 4 games: spring physics for controls, UI in 3D space, a radial menu,
inventory and equipment, parallax, and a set of containers and helpers.

For a plain panel, button or bar use the built-in `Panel`, `Button` and `ProgressBar`;
the old `Ez9*` NinePatch controls are gone.

Enable **toolbox** and leave `own/extra_nodes/ezui` on. The classes then show up in
*Create New Node*.

## My nodes

### UIDynamics

Spring physics for UI in one node, instead of a Tween per button. Add it as a child of a
`Control` or `Node2D` and pick:

- `style`: `BUTTON_POP`, `BUTTON_SOFT`, `CARD_LIFT`, `APPEAR_POP`, `APPEAR_SLIDE`, `HOVER_WOBBLE`, `CUSTOM`;
- `preset`: `SNAPPY`, `BOUNCY`, `JELLY`, `SMOOTH_SOFT`, `HEAVY`, `SLIDE_QUICK`, `ANTICIPATE`, `CUSTOM`.

Hover, press, focus, disabled and appearing react on their own. The value follows a
damped spring, so you can interrupt in the middle of a hover and nothing jumps. It
animates scale, offset, rotation and `self_modulate.a`, so it does not fight `AnimPlayer`
(`ezanim`). Four solvers: `SPRING`, `SMOOTH`, `SLIDE`, `SECOND_ORDER`. When everything
has settled the node stops its own `_process`. Signals: `settled`, `state_changed`.

### Control3D

Puts any `Control` (a `ProgressBar`, a `Label`, a whole HUD) into the 3D world.

```
Control3D
└── ProgressBar        <- an enemy health bar
```

```gdscript
$Control3D.content.value = hp / max_hp
```

The child is moved at game start into an internal `SubViewport` whose texture hangs on a
billboard. `viewport_size` (default 256x32) is that viewport's resolution. **After start
the Control is no longer at `$Control3D/Bar`**; use `content` (the first Control) or
`viewport.get_node("Bar")`.

### EzUI

A plain marker node for the root of a UI subtree.

### EzParallaxBg

Parallax for 2D or 3D. For each child, add an `EzParallaxLayerEntry` with the child's
`NodePath` and a `shift`: `0` is static (far background), `1` moves with the camera 1:1.

### EzEquipment and EzInventory

`EzEquipment`: named equipment slots over any `Resource` items, nothing game-specific.
`EzInventory`: a hotbar you scroll through; the number of slots follows `backpack_level`.

### RadialMenu and RadialContainer

`RadialMenu` and `RadialContainer` lay children out on a circle; `RadialContainerTheme`
styles it. The container's radius follows its own size and supports texturing and tweening.

### Preprocess

A post-processing effects node (`Preprocess.gd` with `preprocess.gdshader`). Not related to
the `scene_preprocess` tool.

## Containers and helpers (from Extra Controls)

`utils/` holds Don Tnowe's
[godot-extra-controls](https://github.com/don-tnowe/godot-extra-controls) (MIT, the
licence is in `utils/LICENSE.tnowe-extra-controls`). The classes it adds:

`InterpolatedBoxContainer`, `InterpolatedFlowContainer`, `InterpolatedFreeContainer` (children glide to
their place when added or removed), `ScaleContainer`, `MaxSizeContainer`, `ChildTransformContainer`,
`ChildSimpleTransformContainer`, `FlippedHSplitContainer`, `FlippedVSplitContainer`, `DockContainer`,
`Draggable`, `MultiSelection`, `ScrollZoomView`, `DataDropper`, `ViewSwitcher`, `PropertiesBox`,
`UnfoldedOptionButton`, `TextInitMenuButton`, `ThemeIconButton`, `ConnectionLine`,
`ContainerQuantityKeeper`, `RemoteTransformRect`.

Most have a description in the editor's class docs (F1), written by the author.

## CollapsibleContainer

`CollapsibleContainer` and `CollapsiblePanel` come from
[ArshvirGoraya/Godot-Collapsible-Container](https://github.com/ArshvirGoraya/Godot-Collapsible-Container).
No licence file for it sits in this folder. Check the upstream licence before you
reuse it outside this project.

## Files

`UIDynamics.gd`, `UIDynamicsMath.gd`, `UIDynamicsState.gd`, `Control3D.gd`, `EzUI.gd`,
`EzParallaxBg.gd`, `EzParallaxLayerEntry.gd`, `EzEquipment.gd`, `EzInventory.gd`, `radial/`,
`utils/`, `assets/` (icons), `plugin.gd`.
