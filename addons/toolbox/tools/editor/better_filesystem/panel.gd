@tool
extends VBoxContainer
## The Better FileSystem dock. Index of res:// from the editor's own file system, other folders browsed live (never
## walked deeply: a network share would freeze the editor). Everything the user marks lives in bfs_store.gd.

const Q := preload("bfs_query.gd")
const Store := preload("bfs_store.gd")

var plugin: EditorPlugin

var _store := Store.new()
var _root := "res://"
var _folder := "res://"
var _res_folder := "res://"        # the last folder seen inside the project: where "Copy into project" puts files
var _mode := "files"               # files, favorites, recent, views, refs
var _index: Array = []
var _shown: Array = []             # entries in the list, parallel to its items
var _path_item := {}               # path -> item index, for thumbnails that arrive late
var _refs: Array = []
var _refs_title := ""
var _rev := {}                     # path -> paths that use it
var _rev_ready := false
var _rev_busy := false

var _root_opt: OptionButton
var _menu: MenuButton
var _search: LineEdit
var _view_buttons := {}
var _tree: Tree
var _expanded := {}                # folders open in the tree view (path -> true)
var _tree_sel := ""                # the selected path, kept across rebuilds
var _building := false             # item_collapsed also fires for our own changes
const PLACEHOLDER := "__bfs_not_loaded__"
var _chips := {}
var _dirs: Tree                    # left pane: the folder tree of the current root
var _dirs_open := {}               # folders open in it
var _folder_color := Color.WHITE   # what Godot tints folders with in its own FileSystem dock
var _type_btn: Button
var _type_pop: PopupPanel
var _crumbs: HBoxContainer
var _list: ItemList
var _status: Label
var _star: Button
var _ctx: PopupMenu
var _debounce: Timer
var _reindex_timer: Timer
var _mode_buttons := {}
var _name_dialog: ConfirmationDialog
var _name_edit: LineEdit
var _folder_dialog: FileDialog
var _mount_dialog: ConfirmationDialog
var _mount_edit: LineEdit
var _mount_timer: Timer
var _ctx_entry := {}
var previews_arrived := 0          # only for the tests

const MODES := {"files": "Files", "favorites": "Favorites", "recent": "Recent", "views": "Views"}
const CHIP_LABELS := {"scene": "Scenes", "script": "Scripts", "shader": "Shaders", "texture": "Textures", "model": "Models",
		"material": "Materials", "audio": "Audio", "font": "Fonts", "animation": "Anim", "resource": "Resources", "data": "Data"}
const NET_FS := ["nfs", "nfs4", "cifs", "smb3", "smbfs", "fuse.sshfs", "fuse.rclone", "fuse.davfs", "davfs", "9p", "ceph", "glusterfs", "fuse.gvfsd-fuse"]

func _ready() -> void:
	custom_minimum_size = Vector2(320, 0)
	_folder_color = EditorInterface.get_editor_theme().get_color("folder_icon_color", "FileDialog")
	_store.load_from(EditorInterface.get_editor_paths().get_project_settings_dir().path_join("better_filesystem.cfg"))
	_build_ui()
	_reindex()
	EditorInterface.get_resource_filesystem().filesystem_changed.connect(_on_fs_changed)
	_refresh()

func _exit_tree() -> void:
	var fs := EditorInterface.get_resource_filesystem()
	if fs and fs.filesystem_changed.is_connected(_on_fs_changed):
		fs.filesystem_changed.disconnect(_on_fs_changed)

# ---- UI -------------------------------------------------------------------------------------------------------------

func _build_ui() -> void:
	var scale := EditorInterface.get_editor_scale()
	var split := HSplitContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(split)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 150 * scale
	split.add_child(left)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.custom_minimum_size.x = 160 * scale
	split.add_child(right)
	var top := HBoxContainer.new()
	right.add_child(top)
	_root_opt = OptionButton.new()
	_root_opt.item_selected.connect(_on_root_selected)
	left.add_child(_root_opt)
	_search = LineEdit.new()
	_search.placeholder_text = "filter   t:scene  dir:levels  ext:png  -old"
	_search.clear_button_enabled = true
	_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search.text_changed.connect(func(_t): _debounce.start())
	_search.text_submitted.connect(func(_t): _activate_first())
	top.add_child(_search)
	_type_btn = Button.new()
	_type_btn.text = "Type"
	_type_btn.flat = true
	_type_btn.tooltip_text = "Only show scenes, scripts, textures ..."
	_type_btn.pressed.connect(func(): _type_pop.popup(Rect2i(Vector2i(_type_btn.get_screen_position()) + Vector2i(0, int(_type_btn.size.y)), Vector2i(260 * scale, 10))))
	top.add_child(_type_btn)
	var vgroup := ButtonGroup.new()
	for v: Array in [["tiles", "FileThumbnail", "Tiles with thumbnails (ctrl + wheel changes the size)"], ["list", "FileList", "List"],
			["tree", "Tree", "Tree: folders expand in place"]]:
		var vb := Button.new()
		vb.toggle_mode = true
		vb.flat = true
		vb.button_group = vgroup
		vb.icon = _icon(v[1])
		vb.tooltip_text = v[2]
		vb.button_pressed = _store.view == v[0]
		var key: String = v[0]
		vb.pressed.connect(func(): _set_view(key))
		top.add_child(vb)
		_view_buttons[key] = vb
	_menu = MenuButton.new()
	_menu.text = "+"
	_menu.tooltip_text = "Save this search as a view, add folders and network shares, refresh"
	var pm := _menu.get_popup()
	pm.add_item("Save search as view...", 0)
	pm.add_separator()
	pm.add_item("Add folder...", 1)
	pm.add_item("Mount network share...", 2)
	pm.add_item("Forget this location", 3)
	pm.add_separator()
	pm.add_item("Refresh", 4)
	pm.id_pressed.connect(_on_menu)
	top.add_child(_menu)
	var modes := HBoxContainer.new()
	left.add_child(modes)
	var group := ButtonGroup.new()
	var mode_icons := {"files": "Folder", "favorites": "Favorites", "recent": "History", "views": "Search"}
	for m: String in MODES:
		var b := Button.new()
		b.icon = _icon(mode_icons[m])
		b.tooltip_text = MODES[m]
		b.toggle_mode = true
		b.flat = true
		b.button_group = group
		b.button_pressed = m == _mode
		b.pressed.connect(func(): _set_mode(m))
		modes.add_child(b)
		_mode_buttons[m] = b
	_dirs = Tree.new()
	_dirs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_dirs.custom_minimum_size.y = 90 * scale
	_dirs.hide_root = true
	_dirs.item_selected.connect(func(): _on_dirs_selected.call_deferred())
	_dirs.item_collapsed.connect(func(it: TreeItem): _branch_toggled(_dirs, it, _dirs_open, true))
	left.add_child(_dirs)
	_type_pop = PopupPanel.new()
	var flow := HFlowContainer.new()
	flow.custom_minimum_size.x = 250 * scale
	_type_pop.add_child(flow)
	add_child(_type_pop)
	for c: String in CHIP_LABELS:
		var b := Button.new()
		b.text = CHIP_LABELS[c]
		b.toggle_mode = true
		b.toggled.connect(func(_on): _refresh())
		flow.add_child(b)
		_chips[c] = b
	var crumb_scroll := ScrollContainer.new()
	crumb_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	crumb_scroll.custom_minimum_size.y = 30 * EditorInterface.get_editor_scale()
	right.add_child(crumb_scroll)
	_crumbs = HBoxContainer.new()
	crumb_scroll.add_child(_crumbs)
	_list = ItemList.new()
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.custom_minimum_size.y = 90 * EditorInterface.get_editor_scale()
	_list.allow_rmb_select = true
	_list.item_selected.connect(_on_selected)
	_list.item_activated.connect(_on_activated)
	_list.item_clicked.connect(_on_clicked)
	_list.gui_input.connect(_on_list_input)
	_list.set_drag_forwarding(_drag_data, Callable(), Callable())
	right.add_child(_list)
	_tree = Tree.new()
	_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tree.custom_minimum_size.y = 90 * EditorInterface.get_editor_scale()
	_tree.hide_root = true
	_tree.allow_rmb_select = true
	_tree.visible = false
	_tree.item_selected.connect(_on_tree_selected)
	_tree.item_activated.connect(_on_tree_activated)
	_tree.item_mouse_selected.connect(_on_tree_mouse)
	_tree.item_collapsed.connect(_on_tree_collapsed)
	_tree.set_drag_forwarding(_tree_drag, Callable(), Callable())
	right.add_child(_tree)
	var bottom := HBoxContainer.new()
	add_child(bottom)
	_status = Label.new()
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.clip_text = true
	_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	bottom.add_child(_status)
	_star = Button.new()
	_star.text = "☆"
	_star.flat = true
	_star.tooltip_text = "Favorite the selected file or folder"
	_star.pressed.connect(func(): _toggle_favorite(_selected_entry()))
	bottom.add_child(_star)
	_ctx = PopupMenu.new()
	_ctx.id_pressed.connect(_on_ctx)
	add_child(_ctx)
	_debounce = Timer.new()
	_debounce.wait_time = 0.12
	_debounce.one_shot = true
	_debounce.timeout.connect(_refresh)
	add_child(_debounce)
	_reindex_timer = Timer.new()
	_reindex_timer.wait_time = 0.4
	_reindex_timer.one_shot = true
	_reindex_timer.timeout.connect(_reindex)
	add_child(_reindex_timer)
	_name_dialog = ConfirmationDialog.new()
	_name_dialog.title = "Save view"
	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "name of the view"
	_name_dialog.add_child(_name_edit)
	_name_dialog.register_text_enter(_name_edit)
	_name_dialog.confirmed.connect(_save_view)
	add_child(_name_dialog)
	_folder_dialog = FileDialog.new()
	_folder_dialog.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	_folder_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_folder_dialog.title = "Add a folder (a mounted network share works too)"
	_folder_dialog.dir_selected.connect(_add_location)
	add_child(_folder_dialog)
	_mount_dialog = ConfirmationDialog.new()
	_mount_dialog.title = "Mount a network share (gio mount)"
	_mount_edit = LineEdit.new()
	_mount_edit.placeholder_text = "smb://server/share   sftp://user@host/path   davs://host/path"
	_mount_dialog.add_child(_mount_edit)
	_mount_dialog.register_text_enter(_mount_edit)
	_mount_dialog.confirmed.connect(_mount_share)
	add_child(_mount_dialog)
	_mount_timer = Timer.new()
	_mount_timer.wait_time = 0.5
	_mount_timer.timeout.connect(_poll_mount)
	add_child(_mount_timer)
	_fill_roots()

func _icon(n: String) -> Texture2D:
	var th := EditorInterface.get_editor_theme()
	return th.get_icon(n, "EditorIcons") if th.has_icon(n, "EditorIcons") else th.get_icon("File", "EditorIcons")

func _cat_icon(cat: String) -> Texture2D:
	var names := {"folder": "Folder", "scene": "PackedScene", "script": "Script", "shader": "Shader", "texture": "ImageTexture",
			"model": "MeshInstance3D", "material": "StandardMaterial3D", "audio": "AudioStreamPlayer", "font": "Font",
			"animation": "Animation", "resource": "Object", "data": "TextFile", "view": "Search", "other": "File"}
	return _icon(names.get(cat, "File"))

func _tint(e: Dictionary) -> Color:
	return _folder_color if e.cat == "folder" else Color.WHITE

## The icon the built-in FileSystem dock would show: the editor icon of the file's class (GDScript, PackedScene,
## ShaderMaterial, AudioStreamWAV ...), found through the editor filesystem; the category icon when that has none.
func _entry_icon(e: Dictionary) -> Texture2D:
	var path: String = e.path
	if e.cat == "folder" or not path.begins_with("res://"):
		return _cat_icon(e.cat)
	var th := EditorInterface.get_editor_theme()
	var cls := EditorInterface.get_resource_filesystem().get_file_type(path)
	if cls != "" and th.has_icon(cls, "EditorIcons"):
		return th.get_icon(cls, "EditorIcons")
	return _cat_icon(e.cat)

# ---- roots and locations ---------------------------------------------------------------------------------------------

func _network_mounts() -> Array:
	var out: Array = []
	var f := FileAccess.open("/proc/mounts", FileAccess.READ)
	if f:
		while not f.eof_reached():
			var parts := f.get_line().split(" ")
			if parts.size() >= 3 and parts[2] in NET_FS and not parts[1].contains("/gvfs"):
				out.append(parts[1].replace("\\040", " "))
	var run := OS.get_environment("XDG_RUNTIME_DIR")
	var user := OS.get_environment("USER")
	for base in [run.path_join("gvfs"), "/run/media/" + user, "/media/" + user]:
		if base != "gvfs" and DirAccess.dir_exists_absolute(base):
			for d in DirAccess.get_directories_at(base):
				out.append(base.path_join(d))
	return out

func _fill_roots() -> void:
	_root_opt.clear()
	var seen := {}
	var add := func(path: String, label: String) -> void:
		if seen.has(path):
			return
		seen[path] = true
		_root_opt.add_item(label)
		_root_opt.set_item_metadata(_root_opt.item_count - 1, path)
	add.call("res://", "res://  (project)")
	add.call("user://", "user://")
	for p: String in _store.locations:
		add.call(p, p.get_file() if p.get_file() != "" else p)
	for p: String in _network_mounts():
		add.call(p, "drive: " + p.get_file())
	for i in _root_opt.item_count:
		if _root_opt.get_item_metadata(i) == _root:
			_root_opt.select(i)

func _on_root_selected(i: int) -> void:
	_root = _root_opt.get_item_metadata(i)
	_folder = _root
	_mode = "files"
	_mode_buttons.files.button_pressed = true
	_refresh()

func _add_location(p: String) -> void:
	_store.add_location(p)
	_root = p
	_folder = p
	_mode = "files"
	_mode_buttons.files.button_pressed = true
	_search.text = ""
	_fill_roots()
	_refresh()

func _on_menu(id: int) -> void:
	match id:
		0:
			_name_edit.text = ""
			_name_dialog.popup_centered(Vector2i(360, 90))
			_name_edit.grab_focus()
		1:
			_folder_dialog.popup_centered_ratio(0.5)
		2:
			_mount_dialog.popup_centered(Vector2i(480, 90))
			_mount_edit.grab_focus()
		3:
			if _root in _store.locations:
				_store.remove_location(_root)
				_root = "res://"
				_folder = "res://"
				_fill_roots()
				_refresh()
		4:
			_fill_roots()
			_reindex()

func _mount_share() -> void:
	var uri := _mount_edit.text.strip_edges()
	if uri.is_empty():
		return
	var tmp := OS.get_cache_dir().path_join("bfs_mount.log")
	var done := OS.get_cache_dir().path_join("bfs_mount.done")
	DirAccess.remove_absolute(done)
	OS.create_process("sh", ["-c", "gio mount '%s' > '%s' 2>&1; echo $? > '%s'" % [uri.replace("'", ""), tmp, done]])
	_status.text = "mounting %s ..." % uri
	_mount_timer.start()

func _poll_mount() -> void:
	var done := OS.get_cache_dir().path_join("bfs_mount.done")
	if not FileAccess.file_exists(done):
		return
	_mount_timer.stop()
	var code := FileAccess.get_file_as_string(done).strip_edges()
	var log_text := FileAccess.get_file_as_string(OS.get_cache_dir().path_join("bfs_mount.log")).strip_edges()
	_status.text = ("mounted, see the drive: entries" if code == "0" else "gio mount failed (%s): %s" % [code, log_text.get_slice("\n", 0)])
	_fill_roots()

# ---- index (res://) --------------------------------------------------------------------------------------------------

func _on_fs_changed() -> void:
	_reindex_timer.start()

func _reindex() -> void:
	_index.clear()
	var fs := EditorInterface.get_resource_filesystem().get_filesystem()
	if fs:
		_walk(fs)
	_rev_ready = false
	_rev.clear()
	if is_inside_tree():
		_refresh()

func _walk(d: EditorFileSystemDirectory) -> void:
	for i in d.get_file_count():
		var p := d.get_file_path(i)
		_index.append({"path": p, "name": p.get_file(), "dir": p.get_base_dir(), "cat": Q.category(p, d.get_file_type(i))})
	for i in d.get_subdir_count():
		_walk(d.get_subdir(i))

func _list_folder(folder: String) -> Array:
	var dirs: Array = []
	var files: Array = []
	if folder.begins_with("res://"):
		_res_folder = folder
		var d := EditorInterface.get_resource_filesystem().get_filesystem_path(folder)
		if d == null:
			return []
		for i in d.get_subdir_count():
			dirs.append(Q.entry(folder.path_join(d.get_subdir(i).get_name()), "folder"))
		for i in d.get_file_count():
			var p := d.get_file_path(i)
			files.append(Q.entry(p, Q.category(p, d.get_file_type(i))))
	else:
		var da := DirAccess.open(folder)
		if da == null:
			return []
		for n in da.get_directories():
			if not n.begins_with("."):
				dirs.append(Q.entry(folder.path_join(n), "folder"))
		for n in da.get_files():
			files.append(Q.entry(folder.path_join(n), Q.category(n)))
	var by_name := func(a, b): return String(a.name).naturalnocasecmp_to(b.name) < 0
	dirs.sort_custom(by_name)
	files.sort_custom(by_name)
	return dirs + files

# ---- showing ---------------------------------------------------------------------------------------------------------

func _set_mode(m: String) -> void:
	_mode = m
	_refresh()

func _active_chips() -> Array:
	var out: Array = []
	for c: String in _chips:
		if _chips[c].button_pressed:
			out.append(c)
	return out

func _entry_for(p: String) -> Dictionary:
	if DirAccess.dir_exists_absolute(p) or (p.begins_with("res://") and DirAccess.dir_exists_absolute(p)):
		return Q.entry(p, "folder")
	return Q.entry(p, Q.category(p))

func _refresh() -> void:
	if _list == null:
		return
	var q := Q.parse(_search.text)
	var chips := _active_chips()
	var searching := not _search.text.strip_edges().is_empty() or not chips.is_empty()
	var list: Array = []
	var browsing := false
	var use_tree := _tree_active()
	match _mode:
		"files":
			if searching:
				var pool: Array = _index if _root == "res://" or _root.begins_with("res://") else _list_folder(_folder).filter(func(e): return e.cat != "folder")
				list = Q.search(pool, q, chips)
			elif use_tree:
				pass
			else:
				browsing = true
				list = _list_folder(_folder)
				if _folder != _root:
					list.push_front({"path": _folder.get_base_dir(), "name": "..", "dir": "", "cat": "folder", "up": true})
		"favorites":
			list = _favorite_entries(_store.favorites, q, chips, searching)
		"recent":
			list = _favorite_entries(_store.recent, q, chips, searching)
		"views":
			for n: String in _store.views:
				list.append({"path": "", "name": n, "dir": str(_store.views[n].get("query", "")), "cat": "view", "view": n})
		"refs":
			list = _refs
	_chips_parent_visible(_mode != "views")
	_type_btn.text = "Type (%d)" % chips.size() if not chips.is_empty() else "Type"
	if _mode == "files":
		_build_dirs()
	else:
		_dirs.deselect_all()
	_crumbs.get_parent().visible = browsing
	if browsing:
		_fill_crumbs()
	_tree.visible = use_tree
	_list.visible = not use_tree
	if use_tree:
		_build_tree()
		return
	_populate(list, browsing)
	if _mode == "refs":
		_status.text = "%s  (%d)" % [_refs_title, list.size()]
	elif _mode == "views":
		_status.text = "%d saved views, click one to apply it" % list.size()
	else:
		_status.text = "%d shown%s" % [list.size(), "  (this folder only)" if searching and not _root.begins_with("res://") else ""]

func _chips_parent_visible(v: bool) -> void:
	_type_btn.visible = v

func _favorite_entries(paths: Array, q: Dictionary, chips: Array, searching: bool) -> Array:
	var all: Array = []
	for p: String in paths:
		if FileAccess.file_exists(p) or DirAccess.dir_exists_absolute(p):
			all.append(_entry_for(p))
	return Q.search(all, q, chips, 400) if searching else all

func _fill_crumbs() -> void:
	for c in _crumbs.get_children():
		c.queue_free()
	var rel := _folder.trim_prefix(_root).trim_prefix("/")
	var steps: Array = [[_root.get_file() if not _root.ends_with("://") and _root.get_file() != "" else _root, _root]]
	var acc := _root
	for part in rel.split("/", false):
		acc = acc.path_join(part)
		steps.append([part, acc])
	for s: Array in steps:
		var b := Button.new()
		b.text = s[0]
		b.flat = true
		var target: String = s[1]
		b.pressed.connect(func(): _go_folder(target))
		_crumbs.add_child(b)

func _go_folder(p: String) -> void:
	_folder = p
	_mode = "files"
	_mode_buttons.files.button_pressed = true
	_search.text = ""
	_refresh()

func _populate(list: Array, browsing: bool) -> void:
	_list.clear()
	_shown = list
	_path_item.clear()
	var grid := _tiles()
	var scale := EditorInterface.get_editor_scale()
	var px := int(_store.thumb) if grid else int(16 * scale)
	_list.icon_mode = ItemList.ICON_MODE_TOP if grid else ItemList.ICON_MODE_LEFT
	_list.fixed_icon_size = Vector2i(px, px)
	_list.max_columns = 0 if grid else 1
	_list.same_column_width = grid
	_list.fixed_column_width = (px + int(24 * scale)) if grid else 0
	_list.max_text_lines = 2 if grid else 1
	_list.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var want_preview: Array = []
	for i in list.size():
		var e: Dictionary = list[i]
		var text: String = e.name
		if _store.is_favorite(e.path):
			text = "★ " + text
		if not grid and not browsing and e.dir != "":
			text += "    " + String(e.dir).trim_prefix("res://")
		var idx := _list.add_item(text, _entry_icon(e))
		_list.set_item_tooltip(idx, String(e.path) if e.path != "" else text)
		_list.set_item_icon_modulate(idx, _tint(e))
		if e.path != "":
			_path_item[e.path] = idx
		if grid and e.path.begins_with("res://") and e.cat in ["texture", "scene", "material", "model", "resource"]:
			want_preview.append(e.path)
	if want_preview.size() > 0:
		var pv := EditorInterface.get_resource_previewer()
		for p: String in want_preview.slice(0, 150):
			pv.queue_resource_preview(p, self, "_on_preview", null)

func _on_preview(path: String, preview: Texture2D, _thumb: Texture2D, _ud: Variant) -> void:
	if preview != null and _tiles() and _path_item.has(path):
		_list.set_item_icon(_path_item[path], preview)
		previews_arrived += 1

func _on_list_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.ctrl_pressed and _tiles():
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP or ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_store.thumb = clampi(_store.thumb + (16 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else -16), 48, 256)
			_store.save()
			_refresh()
			_list.accept_event()

# ---- tree view -------------------------------------------------------------------------------------------------------

func _build_tree() -> void:
	_building = true
	_tree.clear()
	_shown = []
	_path_item.clear()
	var root := _tree.create_item()
	_fill_tree_item(root, _root)
	var again := _find_tree_item(root, _tree_sel)
	if again:
		again.select(0)
		_tree.scroll_to_item(again)
	_building = false
	_status.text = "%d items, folders expand in place" % _shown.size()

func _find_tree_item(it: TreeItem, path: String) -> TreeItem:
	if path.is_empty():
		return null
	var c := it.get_first_child()
	while c:
		var e = c.get_metadata(0)
		if e is Dictionary and e.path == path:
			return c
		var r := _find_tree_item(c, path)
		if r:
			return r
		c = c.get_next()
	return null

func _fill_tree_item(parent: TreeItem, folder: String) -> void:
	_fill_branch(_tree, parent, folder, _expanded, false)

## One level of a Tree: folders (and files unless `dirs_only`), closed folders get a placeholder child so the arrow shows.
func _fill_branch(tree: Tree, parent: TreeItem, folder: String, open: Dictionary, dirs_only: bool) -> void:
	for e: Dictionary in _list_folder(folder):
		if dirs_only and e.cat != "folder":
			continue
		var it := tree.create_item(parent)
		it.set_text(0, e.name)
		it.set_icon(0, _entry_icon(e))
		it.set_icon_modulate(0, _tint(e))
		it.set_metadata(0, e)
		it.set_tooltip_text(0, String(e.path))
		if not dirs_only:
			if _store.is_favorite(e.path):
				it.set_text(0, "★ " + String(e.name))
			_shown.append(e)
		if e.cat == "folder":
			if open.has(e.path):
				_fill_branch(tree, it, e.path, open, dirs_only)
			else:
				var ph := tree.create_item(it)
				ph.set_metadata(0, PLACEHOLDER)
				it.collapsed = true

func _on_tree_collapsed(item: TreeItem) -> void:
	_branch_toggled(_tree, item, _expanded, false)

func _branch_toggled(tree: Tree, item: TreeItem, open: Dictionary, dirs_only: bool) -> void:
	if _building:
		return
	var e = item.get_metadata(0)
	if not e is Dictionary or e.cat != "folder":
		return
	if item.collapsed:
		open.erase(e.path)
		return
	open[e.path] = true
	# Godot refuses to create tree items inside a mouse event, so the folder is filled right after it
	_load_branch.call_deferred(tree, item, e.path, open, dirs_only)

func _load_branch(tree: Tree, item: TreeItem, path: String, open: Dictionary, dirs_only: bool) -> void:
	if not is_instance_valid(item) or item.collapsed:
		return
	var first := item.get_first_child()
	if first and first.get_metadata(0) is String and first.get_metadata(0) == PLACEHOLDER:
		item.remove_child(first)
		first.free()
		_building = true
		var saved := _shown
		_fill_branch(tree, item, path, open, dirs_only)
		if dirs_only:
			_shown = saved
		_building = false

## The left pane: folders of the current root, the open path to the shown folder expanded and selected.
func _build_dirs() -> void:
	_building = true
	_dirs.clear()
	var root := _dirs.create_item()
	var top := _dirs.create_item(root)
	var label := _root if _root.ends_with("://") or _root.get_file() == "" else _root.get_file()
	top.set_text(0, label)
	top.set_icon(0, _icon("Folder"))
	top.set_icon_modulate(0, _folder_color)
	top.set_metadata(0, {"path": _root, "name": label, "cat": "folder", "dir": ""})
	_dirs_open[_root] = true
	var acc := _root
	for part in _folder.trim_prefix(_root).trim_prefix("/").split("/", false):
		acc = acc.path_join(part)
		_dirs_open[acc] = true
	var saved := _shown
	_fill_branch(_dirs, top, _root, _dirs_open, true)
	_shown = saved
	var cur := _find_tree_item(root, _folder)
	if cur == null and _folder == _root:
		cur = top
	if cur:
		cur.select(0)
		_dirs.scroll_to_item(cur)
	_building = false

func _on_dirs_selected() -> void:
	var it := _dirs.get_selected()
	if it == null or _building:
		return
	var e = it.get_metadata(0)
	if e is Dictionary and (e.path != _folder or _mode != "files"):
		_go_folder(e.path)

func _on_tree_selected() -> void:
	var e := _selected_entry()
	if e.is_empty() or _building:
		return
	_tree_sel = e.path
	_select_entry(e)
	# switching to the list or tiles view lands in the folder you were working in
	if String(e.path).begins_with(_root):
		_folder = e.path if e.cat == "folder" else e.dir

func _on_tree_activated() -> void:
	var it := _tree.get_selected()
	var e := _selected_entry()
	if e.is_empty():
		return
	if e.cat == "folder":
		it.collapsed = not it.collapsed
	else:
		_open_entry(e)

func _on_tree_mouse(_pos: Vector2, button: int) -> void:
	if button == MOUSE_BUTTON_RIGHT:
		var e := _selected_entry()
		if not e.is_empty():
			_show_ctx(e)

func _tree_drag(at: Vector2) -> Variant:
	var it := _tree.get_item_at_position(at)
	if it == null or not it.get_metadata(0) is Dictionary:
		return null
	var payload: Variant = _drag_payload(it.get_metadata(0))
	if payload != null:
		payload["from"] = _tree
	return payload

# ---- selecting, opening ----------------------------------------------------------------------------------------------

## The tree only shows the folder structure; a filter or a chip switches to a flat list of matches.
func _tree_active() -> bool:
	return _store.view == "tree" and _mode == "files" and _search.text.strip_edges().is_empty() and _active_chips().is_empty()

func _tiles() -> bool:
	return _store.view == "tiles"

func _set_view(v: String) -> void:
	_store.view = v
	_store.save()
	_refresh()

func _selected_entry() -> Dictionary:
	if _tree.visible:
		var it := _tree.get_selected()
		return it.get_metadata(0) if it and it.get_metadata(0) is Dictionary else {}
	var sel := _list.get_selected_items()
	return _shown[sel[0]] if sel.size() > 0 and sel[0] < _shown.size() else {}

func _on_selected(i: int) -> void:
	_select_entry(_shown[i])

func _select_entry(e: Dictionary) -> void:
	_star.text = "★" if _store.is_favorite(e.path) else "☆"
	if e.path == "" or e.get("up", false):
		return
	var info := String(e.path)
	if e.cat != "folder" and FileAccess.file_exists(e.path):
		var f := FileAccess.open(e.path, FileAccess.READ)
		if f:
			info += "   %s   %s" % [e.cat, Q.human(f.get_length())]
	_status.text = info
	if e.path.begins_with("res://"):
		EditorInterface.select_file(e.path)

func _on_activated(i: int) -> void:
	_open_entry(_shown[i])

func _activate_first() -> void:
	if _shown.size() > 0:
		var i := 0
		if _shown[0].get("up", false) and _shown.size() > 1:
			i = 1
		_open_entry(_shown[i])

func _open_entry(e: Dictionary) -> void:
	if e.get("view") != null:
		_apply_view(e.view)
		return
	var p: String = e.path
	if e.cat == "folder" and _tree_active():
		_expanded[p] = true
		_refresh()
		return
	if e.cat == "folder":
		if _mode != "files" and not p.begins_with("res://"):
			_root = p
		_go_folder(p)
		return
	if not p.begins_with("res://"):
		OS.shell_open(p)
		return
	note_opened(p)
	match e.cat:
		"scene", "model":
			EditorInterface.open_scene_from_path(p)
		"script":
			EditorInterface.edit_script(load(p))
		_:
			var r := load(p)
			if r:
				EditorInterface.edit_resource(r)

func note_opened(p: String) -> void:
	if _store:
		_store.push_recent(p)

func _drag_data(at: Vector2) -> Variant:
	var i := _list.get_item_at_position(at, true)
	if i < 0 or i >= _shown.size():
		return null
	return _drag_payload(_shown[i])

func _drag_payload(e: Dictionary) -> Variant:
	if e.cat == "folder" or not String(e.path).begins_with("res://"):
		return null
	var l := Label.new()
	l.text = e.name
	set_drag_preview(l)
	return {"type": "files", "files": PackedStringArray([e.path]), "from": _list}

# ---- favorites, views ------------------------------------------------------------------------------------------------

func _toggle_favorite(e: Dictionary) -> void:
	if e.is_empty() or e.path == "":
		return
	var on := _store.toggle_favorite(e.path)
	_star.text = "★" if on else "☆"
	_refresh()

func _save_view() -> void:
	var n := _name_edit.text.strip_edges()
	if n.is_empty():
		return
	_store.save_view(n, {"root": _root, "folder": _folder, "query": _search.text, "chips": _active_chips()})
	_status.text = "saved view '%s'" % n

func _apply_view(n: String) -> void:
	var v: Dictionary = _store.views.get(n, {})
	if v.is_empty():
		return
	_root = v.get("root", "res://")
	_folder = v.get("folder", _root)
	_search.text = v.get("query", "")
	for c: String in _chips:
		_chips[c].set_pressed_no_signal(c in v.get("chips", []))
	_mode = "files"
	_mode_buttons.files.button_pressed = true
	_fill_roots()
	_refresh()

# ---- context menu ----------------------------------------------------------------------------------------------------

func _on_clicked(i: int, _pos: Vector2, button: int) -> void:
	if button == MOUSE_BUTTON_RIGHT:
		_show_ctx(_shown[i])

func _show_ctx(e: Dictionary) -> void:
	_ctx_entry = e
	_ctx.clear()
	if e.get("view") != null:
		_ctx.add_item("Apply", 0)
		_ctx.add_item("Delete this view", 9)
	elif not e.get("up", false):
		_ctx.add_item("Open", 0)
		_ctx.add_item("Remove from favorites" if _store.is_favorite(e.path) else "Add to favorites", 1)
		if String(e.path).begins_with("res://"):
			_ctx.add_item("Copy UID", 4)
			if e.cat != "folder":
				_ctx.add_separator()
				_ctx.add_item("Uses...", 6)
				_ctx.add_item("Used by...", 7)
		else:
			if e.cat != "folder":
				_ctx.add_item("Copy into project (%s)" % _res_folder, 8)
		_ctx.add_separator()
		_ctx.add_item("Copy path", 3)
		_ctx.add_item("Show in file manager", 5)
	else:
		return
	_ctx.position = Vector2i(DisplayServer.mouse_get_position())
	_ctx.popup()

func _on_ctx(id: int) -> void:
	var e := _ctx_entry
	var p: String = e.get("path", "")
	match id:
		0: _open_entry(e)
		1: _toggle_favorite(e)
		2: EditorInterface.get_file_system_dock().navigate_to_path(p)
		3: DisplayServer.clipboard_set(p)
		4: DisplayServer.clipboard_set(ResourceUID.path_to_uid(p))
		5: OS.shell_show_in_file_manager(ProjectSettings.globalize_path(p) if p.begins_with("res://") else p, true)
		6: _show_uses(p)
		7: _show_used_by(p)
		8: _copy_into_project(p)
		9:
			_store.remove_view(e.view)
			_refresh()

func _copy_into_project(src: String) -> void:
	var dest := _res_folder.path_join(src.get_file())
	var n := 1
	while FileAccess.file_exists(dest):
		dest = _res_folder.path_join("%s_%d.%s" % [src.get_basename().get_file(), n, src.get_extension()])
		n += 1
	var err := DirAccess.copy_absolute(src, ProjectSettings.globalize_path(dest))
	_status.text = ("copied to " + dest) if err == OK else "copy failed (error %d)" % err
	if err == OK:
		EditorInterface.get_resource_filesystem().scan()

# ---- Uses / Used by --------------------------------------------------------------------------------------------------

func _deps_of(p: String) -> Array:
	var out: Array = []
	for d in ResourceLoader.get_dependencies(p):
		var dp := Q.dep_path(d)
		if dp != "" and not dp in out:
			out.append(dp)
	return out

func _show_refs(title: String, paths: Array) -> void:
	_refs.clear()
	for p: String in paths:
		_refs.append(Q.entry(p, Q.category(p)))
	_refs_title = title
	_mode = "refs"
	for b: Button in _mode_buttons.values():
		b.set_pressed_no_signal(false)
	_refresh()

func _show_uses(p: String) -> void:
	_show_refs("%s uses" % p.get_file(), _deps_of(p))

func _show_used_by(p: String) -> void:
	if not _rev_ready:
		if _rev_busy:
			return
		await _build_reverse()
	_show_refs("%s is used by" % p.get_file(), _rev.get(p, []))

func _build_reverse() -> void:
	_rev_busy = true
	_rev.clear()
	var n := 0
	for e: Dictionary in _index:
		if String(e.path).get_extension() in ["tscn", "scn", "tres", "res", "material"]:
			for dp: String in _deps_of(e.path):
				if not _rev.has(dp):
					_rev[dp] = []
				_rev[dp].append(e.path)
			n += 1
			if n % 100 == 0:
				_status.text = "indexing who uses what... %d" % n
				await get_tree().process_frame
	_rev_ready = true
	_rev_busy = false
