@tool
extends EditorDock

# Dock with the tree of every tool toolbox/plugin.gd found under tools/. The tree
# follows the folders: groups hold tools, tools may hold child tools. One checkbox
# per entry; an entry whose parent is off stays listed but greyed out.
# plugin.gd rebuilds the tree through refresh() after every rescan and toggle.
#
# extends EditorDock (nie PanelContainer/add_control_to_dock) celowo — tylko
# prawdziwe EditorDock node'y mają działające .close()/.open(), więc tylko
# one reagują na strzałki collapse z dock_collapse/.

signal tool_toggled(key: String, enabled: bool)
## Empty string = reload everything; a group key reloads everything below it.
signal reload_requested(key: String)

const GREYED := Color(1, 1, 1, 0.4)

var _tree: Tree

## Collapsed state per key, survives the rebuilds.
var _collapsed: Dictionary = {}

func _init() -> void:
	name = "Toolbox"
	title = "Toolbox"
	closable = true
	# Bez tego dock ląduje z default_slot=-1 (DOCK_SLOT_NONE) i nie wpada w żaden
	# z kontenerów DockVSplit* skanowanych przez dock_collapse — strzałki go ignorują.
	default_slot = EditorDock.DOCK_SLOT_LEFT_BR
	custom_minimum_size = Vector2(200, 0)

	var root := VBoxContainer.new()
	add_child(root)

	var reload_btn := Button.new()
	reload_btn.text = "⟳ Reload"
	reload_btn.tooltip_text = "Reload the selected tool or group (nothing selected: all) without restarting the editor"
	reload_btn.pressed.connect(_on_reload_pressed)
	root.add_child(reload_btn)
	root.add_child(HSeparator.new())

	_tree = Tree.new()
	_tree.hide_root = true
	_tree.columns = 1
	_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tree.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tree.item_edited.connect(_on_item_edited)
	_tree.item_collapsed.connect(_on_item_collapsed)
	root.add_child(_tree)

## tools and groups: key -> { title, parent, enabled, effective }, where parent is
## the key of the entry above or "" for the top level.
func refresh(tools: Dictionary, groups: Dictionary = {}) -> void:
	_tree.clear()
	var root := _tree.create_item()
	var items := {"": root}

	# "a" sorts before "a/b", so a parent always exists when its children come.
	var keys: Array = tools.keys() + groups.keys()
	keys.sort()
	for key: String in keys:
		var info: Dictionary = tools[key] if tools.has(key) else groups[key]
		var parent_item: TreeItem = items.get(info.get("parent", ""), root)
		var item := _tree.create_item(parent_item)
		item.set_cell_mode(0, TreeItem.CELL_MODE_CHECK)
		item.set_editable(0, true)
		item.set_text(0, info.get("title", key.get_file()))
		item.set_tooltip_text(0, key)
		item.set_checked(0, info.get("enabled", true))
		item.set_metadata(0, key)
		if not info.get("effective", true):
			item.set_custom_color(0, GREYED)
		items[key] = item

	# Collapse after the children exist, an item without children ignores it.
	for key: String in items:
		if key != "" and _collapsed.get(key, false):
			items[key].collapsed = true

func _on_reload_pressed() -> void:
	var item := _tree.get_selected()
	var meta: Variant = item.get_metadata(0) if item else null
	reload_requested.emit(meta if meta is String else "")

func _on_item_edited() -> void:
	var item := _tree.get_edited()
	if item == null:
		return
	var meta: Variant = item.get_metadata(0)
	if not (meta is String):
		return
	tool_toggled.emit(meta, item.is_checked(0))

func _on_item_collapsed(item: TreeItem) -> void:
	var meta: Variant = item.get_metadata(0)
	if meta is String:
		_collapsed[meta] = item.collapsed
