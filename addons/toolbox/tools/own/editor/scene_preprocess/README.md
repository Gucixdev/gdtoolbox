# scene_preprocess

Checks and prepares the project right before it runs, so a missing file, an empty scatter
arena or a z-fighting wall is caught before the game window opens, not after.

It runs in two places:

- **Project-wide**, when you press F5, F6 or *Run Scene* in the editor.
- **Per scene**, through a `ScenePreprocessor` node that holds steps for its own scene.

A step is a small resource. A step that finds a problem can stop the run (`blocking`).

## Use

1. Enable **toolbox** and leave `own/editor/scene_preprocess` on. With no setup, the
   defaults run on every F5/F6.
2. To choose the steps, create a `ScenePreprocess` resource, add steps to its `steps`
   array and save it as `res://scene_preprocess.tres`. It replaces the defaults.
3. To run steps for one scene only, add a `ScenePreprocessor` node to it and fill its `steps`.
   - `when = BEFORE_RUN`: the editor runs them on F5/F6 with this scene open. A step that
     edits the scene gets it saved afterwards.
   - `when = GAME_START`: they run in the game, in the node's first `_ready`, with the
     parent as the scene root. Problems are only logged there.
   - `run_now()` runs them from code.

The steps run on the editor thread, so keep them quick. The total time is printed, and a
step slower than 1.5 s is called out.

## Steps

| Step | What it does |
|---|---|
| `PreprocessRefs` | Every file the scenes depend on still exists, followed through nested scenes, materials and scripts. |
| `PreprocessScatter` | `ScatterArea` arenas have models, the models load, and an arena does not ask for more items than its cap allows. Needs `scatter`. |
| `PreprocessAudit` | DevAudit on the open scene: z-fighting faces, empty or broken textures. Needs `devbots`. |
| `PreprocessNavBake` | Bakes the navigation mesh of every `NavigationRegion3D`. The result is stored in the scene. |
| `PreprocessCall` | Calls any method on a node (`node_path`, `method`, `args`), for a bake or a build of your own. `changes_scene` says whether the editor saves afterwards. |

Defaults: `PreprocessRefs`, `PreprocessScatter`, and `PreprocessAudit` as a warning only.

Every step has `enabled` and `blocking`. `blocking = false` turns what it finds into a warning.

## Your own step

```gdscript
class_name PreprocessNoTodo
extends PreprocessStep

func label() -> String:
	return "no TODO nodes"

func run(ctx: PreprocessContext) -> void:
	# look at ctx, then report with: found(ctx, "text")
	pass
```

Add an instance to a `steps` array. A step reads and reports, it should not change files.

## From a shell, for CI

```sh
godot --headless --path . --script addons/toolbox/tools/own/editor/scene_preprocess/run.gd -- res://scenes/levels/a.tscn
```

Each scene is loaded, the steps run on it and the report is printed. The exit code is 1 when
a step found a problem. With no scene it checks the files of the main scene.

## Test

```sh
godot --headless --path . --script addons/toolbox/tools/own/editor/scene_preprocess/test_preprocess.gd
```

Ends with `scene_preprocess check: ok`. It also prints one `ERROR` line about a missing node
named `Nobody`; that is the failing case it checks on purpose.

## Files

`plugin.gd` hooks the editor run. `scene_preprocess.gd` is the project list and the runner,
`scene_preprocessor.gd` the per-scene node, `preprocess_step.gd` and `preprocess_context.gd`
the base classes, `steps/` the steps above, `run.gd` the CI entry point.
