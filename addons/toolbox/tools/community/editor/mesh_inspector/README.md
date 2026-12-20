# mesh_inspector

Third-party plugin. Adds mesh statistics at the top of the Inspector when a `MeshInstance3D` is
selected.

- Plugin name: *Mesh Inspector*, version 1.0.2, author field `@Gamehooe`.
- No licence file and no upstream address came with it. Check the origin before you redistribute it.

## Use

Enable **toolbox** and switch on `community/editor/mesh_inspector`. Select a
`MeshInstance3D`; two foldable sections appear at the top of the Inspector:

- **Mesh Stats**: material count (one per surface), vertex count, face count.
- **Local Bounding Box Stats**: size and volume of the mesh's bounding box. Another
  section, **World Bounding Box Stats**, shows the box with the node's transform applied.

## Notes

- Only `MeshInstance3D` nodes are handled, not a `Mesh` resource opened on its own.
- The counts come from `MeshDataTool`, which can be slow on a very large mesh.

## Files

`mesh_inspector_plugin.gd` (the Inspector hook), `mesh_inspector_control.gd` (the panel),
`meshinspector.gd` (the plugin).
