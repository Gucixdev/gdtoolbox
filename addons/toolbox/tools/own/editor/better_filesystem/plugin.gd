@tool
extends EditorPlugin
## Better FileSystem: sits in the bottom panel next to Output and Debugger and takes the place of the built-in
## FileSystem dock (which is closed while this tool is on and opened again when it is switched off). See panel.gd.

const PanelScript := preload("panel.gd")
var _panel: Control
var _dock: EditorDock
var _closed_builtin := false

func _enter_tree() -> void:
	_panel = PanelScript.new()
	_panel.name = "Files"
	_panel.plugin = self
	_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_dock = EditorDock.new()
	_dock.title = "Files"
	_dock.name = "Files"
	_dock.layout_key = "better_filesystem"
	_dock.default_slot = EditorDock.DOCK_SLOT_BOTTOM
	# the bottom slot needs the horizontal layout: without ALL he could move it to the side and never back down
	_dock.available_layouts = EditorDock.DOCK_LAYOUT_ALL
	_dock.dock_icon = EditorInterface.get_editor_theme().get_icon("Folder", "EditorIcons")
	_dock.add_child(_panel)
	add_dock(_dock)
	scene_changed.connect(_on_scene_changed)
	var se := EditorInterface.get_script_editor()
	if se:
		se.editor_script_changed.connect(_on_script_changed)
	_replace_builtin.call_deferred()

## The editor restores its dock layout after plugins start and opens FileSystem again, so keep closing it for a few
## seconds; after that it is left alone (he can still open it from the Docks menu).
var _timer: Timer
var _ticks := 0
var _selected := false

func _replace_builtin() -> void:
	_timer = Timer.new()
	_timer.wait_time = 0.4
	_timer.timeout.connect(_on_tick)
	add_child(_timer)
	_timer.start()

func _is_open(d: Node) -> bool:
	var n := d.get_parent()
	while n:
		if n.get_class() == "EditorBottomPanel" or str(n.name).begins_with("DockSlot"):
			return true
		n = n.get_parent()
	return false

func _on_tick() -> void:
	_ticks += 1
	var fs := EditorInterface.get_file_system_dock()
	if fs and is_instance_valid(fs):
		if _is_open(fs):
			fs.close()
		_closed_builtin = true
	if not _selected and is_instance_valid(_dock) and _dock.is_inside_tree() and _ticks >= 3:
		_dock.make_visible()
		_selected = true
	if _ticks >= 30:
		_timer.stop()

func _exit_tree() -> void:
	if _timer:
		_timer.stop()
	var se := EditorInterface.get_script_editor()
	if se and se.editor_script_changed.is_connected(_on_script_changed):
		se.editor_script_changed.disconnect(_on_script_changed)
	if _closed_builtin:
		var fs := EditorInterface.get_file_system_dock()
		if fs and is_instance_valid(fs):
			fs.open()
		_closed_builtin = false
	if _dock:
		remove_dock(_dock)
		_dock.queue_free()
		_dock = null
		_panel = null

func _on_scene_changed(root: Node) -> void:
	if _panel and root and root.scene_file_path != "":
		_panel.note_opened(root.scene_file_path)

func _on_script_changed(script: Script) -> void:
	if _panel and script and script.resource_path.begins_with("res://"):
		_panel.note_opened(script.resource_path)
