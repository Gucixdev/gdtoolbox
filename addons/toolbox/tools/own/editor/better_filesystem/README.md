# Better FileSystem

A file browser in the bottom panel (tab **Files**, next to Output and Debugger) that replaces the built-in FileSystem
dock: while the tool is on, the built-in dock is closed (for the first ~12 s after start, because the editor restores its
layout late), and switching the tool off opens it again. It borrows what is good in Unreal's Content Browser and Unity's
Project window. Editor actions that call "show in FileSystem" may still open the built-in dock.

| Feature | How |
|---|---|
| Fuzzy filter | `plyr ctl` finds `player_controller.gd`; ranks name hits above path hits, shorter and word-start matches first |
| Filter syntax | `t:scene` `t:tex` `t:mesh` (type or alias, several = any), `dir:levels`, `ext:png`, `-old` |
| Type chips | Scenes, Scripts, Shaders, Textures, Models, Materials, Audio, Fonts, Anim, Resources, Data; combine with the text |
| Favorites | right click, or the star at the bottom; tab **Favorites** |
| Recent | every scene and script you open; tab **Recent** |
| Saved views | `+` > Save search as view: root, folder, text and chips; tab **Views** |
| Views | three buttons like Explorer: **tiles** (thumbnails, ctrl + wheel changes the size), **list**, **tree** (folders expand in place, what is open is remembered; a filter or chip switches to a flat list of matches) |
| Uses / Used by | right click a scene or resource; "Used by" builds a reverse index on first use |
| Drag and drop | drag a file into the scene tree or the inspector |
| Other locations | `+` > Add folder; a drive or share that is already mounted shows up by itself (nfs, cifs, sshfs, gvfs, /run/media) |
| Network share | `+` > Mount network share runs `gio mount smb://...`; passworded shares are better mounted outside Godot |
| Copy into project | right click a file from another location |

Outside `res://` the dock lists one folder at a time and never walks a tree, so a slow share cannot freeze the editor.
The filter there only sees the folder you are in.

Per-project state lives in `.godot/editor/better_filesystem.cfg` (not versioned).

## Layout

Two panes with a draggable splitter. Left: the root selector, four icon buttons (Files, Favorites, Recent, Views) and the
folder tree of the root (blue folders, the tint Godot's own FileSystem dock uses; click a folder to show it, arrows
expand). Right: filter, a **Type** button (scene, script, texture ... filters), the tiles / list / tree buttons,
breadcrumbs and the content. File icons are the editor's class icons.

## Tests

```
godot --headless --path . --script addons/toolbox/tools/own/editor/better_filesystem/test_bfs.gd
```

Checks the query parser, ranking and the store. The dock itself was exercised in a headless and a windowed editor on a
scratch copy.

## Not verified

`gio mount` against a real share (none was available); "Show in file manager" and "Copy UID" by hand.
