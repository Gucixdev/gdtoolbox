# ezsave

Saves like Skyrim or The Witcher: manual slots, quicksave, rotating autosave, a
*Continue* button, a thumbnail per save. The plugin registers one autoload, `Saves`
(class `SaveSystem`); no setup in your scenes.

## Use

Enable **toolbox** and leave `own/extra_nodes/ezsave` on. The autoload `Saves` appears in
Project Settings → Globals → Autoload.

### 1. Say what is saved

- In the editor: add the node to the group `save` and set its metadata `save_props`
  (a `PackedStringArray`, for example `position`, `hp`).
- From code: `Saves.track($Player, ["position", "hp"])`.
- Data without a node (quest flags, inventory): `Saves.globals["quest_wolf"] = 2`.
  `globals` is saved whole.
- Something that is not a plain property: `Saves.register_provider(key, getter, setter)`.

### 2. Save and load

```gdscript
Saves.save_game()              # a new manual slot: manual_1, manual_2, ...
Saves.save_game(&"manual_3")   # a given slot
Saves.quicksave()              # also the action "quicksave" (F5)
Saves.quickload()              # also the action "quickload" (F9)
Saves.autosave()               # rotates auto_1 .. auto_N, the oldest is overwritten
Saves.load_game(&"manual_3")
Saves.load_latest()            # for a Continue button
```

The actions `quicksave` and `quickload` are created with F5 and F9 if your project has no
action of that name. Rebind them in the Input Map and yours are used.

For a load menu: `Saves.list_saves()` returns one dictionary per save (slot, label, time,
playtime, scene, thumbnail). Also `has_any_save()`, `has_save(slot)`, `delete_save(slot)`.

Block saving during a cutscene or a fight with `Saves.save_blocked = true`.

Signals: `saved(slot)`, `autosaved(slot)`, `loaded(slot)`, `load_failed(slot)`.

## Settings

Properties of the autoload (set them in code, or on the node in the running tree):

| Property | Default | Meaning |
|---|---|---|
| `autosave_every_minutes` | 5 | `0` turns the timer off. |
| `autosave_on_scene_change` | true | |
| `autosave_on_exit` | true | |
| `max_autosaves` | 3 | How many `auto_N` slots rotate. |
| `quicksave_action`, `quickload_action` | `quicksave`, `quickload` | Input action names. |
| `load_latest_on_start` | false | Loads the newest save at start. |
| `thumbnail_width` | 256 | |
| `game_version` | `"1.0"` | Stored in the metadata, useful when you migrate saves. |

## Files on disk

`user://saves/<slot>.sav`, the previous version as `.bak`, a thumbnail as `.jpg`. A save is
written on a thread, so an autosave does not stall the game. It is written atomically and the
last good file is kept as `.bak`, so a broken write does not destroy the last good state.
Playtime is counted and restored for you.

## Files

`save_system.gd` (the autoload) and `plugin.gd` (registers it).
