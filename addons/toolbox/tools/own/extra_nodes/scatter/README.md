# ScatterArea

Fills a rectangle or an ellipse with grass, rocks, plants or any model. All items are drawn with `MultiMeshInstance3D`, one per model part per
16 m cell, so thousands of tufts cost a handful of draw calls and are culled by distance and by cell.

Add a `ScatterArea` node (it is a global class), set `size`, `density` (items per m²) and `models` (res:// paths of glb, gltf or tscn).

## Where the items stand: `ground`

| ground | how | needs collision under the arena |
|---|---|---|
| `FLOOR` | a ray from above finds the floor; a spot with no up-facing floor (a wall, a gap) is dropped (`min_up` is the slope limit) | yes |
| `SURFACE` | a ray along the arena's own down direction; any surface counts and items lean along its normal (`align_to_normal` 0..1). Turn the arena to cover a wall, a ceiling, a cave roof or a slope | yes |
| `PLANE` | no ray: items stand on the arena's own plane (move the node to set the height, `height_jitter` lifts them randomly) | **no** |

`PLANE` is for floating gardens, sky islands, a ceiling you do not want to collide, ground that is not built yet, or a mesh without collision.
`collision_mask`, `reach_up` and `reach_down` shape the rays.

## Nesting

A `ScatterArea` child is an arena inside an arena: tufts of grass in a lawn, a thicket in a meadow. A child without `models` draws from its
parent's. With `replace_parent` the parent leaves the child's footprint empty, so the child is the whole look of that patch.

## Other options

`clump_size` and `clump_radius` (items come in groups), `scale_range`, `tilt`, `seed`, `cull` (metres), `cast_shadows`, `max_items` (a safety cap),
`keep_transforms` (fills `transforms` with where each item stands, for gameplay or tests), `build_in_editor`. `build()` redraws after a change from code.
Wind is an optional hook: `wind_script` (default `res://scripts/plant.gd`) is any script with
`static func lift(material, flat, stiffness, height_ref) -> Material`; if the file does not exist the models keep their own materials.

## Test

```
godot --headless --path . --script addons/toolbox/tools/own/extra_nodes/scatter/test_scatter.gd
```

Checks the three grounds (a floor under half the arena, a wall), ellipse bounds, leaning, nesting and rebuilding.
