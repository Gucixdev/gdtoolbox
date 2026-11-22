@tool
extends EditorPlugin

# Groups every class that comes from an addon under one "External" entry of the
# Create New Node (and Create Resource) dialog, instead of leaving it scattered
# under Node2D, Node3D, Control and so on.
#
# The dialog is an editor-internal class with no API. This finds it, and after it
# opens and after every edit of its search box it moves the TreeItems of the addon
# classes under a new "External" item. Items are moved, never copied or freed: the
# dialog keeps its own pointers to them. Whatever is not found, the dialog stays
# as the editor built it.

## A class is external when its script lives under one of these.
const EXTERNAL_PATHS := ["res://addons/"]
const GROUP_NAME := "External"
const POLL_SECONDS := 0.25
const FIND_EVERY := 2.0

var _timer: Timer
var _dialogs: Array = []
var _was_visible: Dictionary = {}
var _since_find := FIND_EVERY

func _enter_tree() -> void:
	_timer = Timer.new()
	_timer.wait_time = POLL_SECONDS
	_timer.autostart = true
	_timer.timeout.connect(_poll)
	add_child(_timer)

func _exit_tree() -> void:
	if _timer:
		_timer.queue_free()
		_timer = null

func _poll() -> void:
	_since_find += POLL_SECONDS
	if _since_find >= FIND_EVERY:
		_since_find = 0.0
		_find_dialogs()
	for d in _dialogs:
		if not is_instance_valid(d):
			continue
		var id: int = d.get_instance_id()
		var shown: bool = d.visible
		if shown and not _was_visible.get(id, false):
			_hook_search(d)
			_regroup.call_deferred(d)
		_was_visible[id] = shown

## Dialogs appear lazily (every resource picker owns one), so look again now and then.
func _find_dialogs() -> void:
	_dialogs.clear()
	var base := EditorInterface.get_base_control()
	if base == null:
		return
	for d in base.find_children("*", "ConfirmationDialog", true, false):
		if d.get_class() == "CreateDialog":
			_dialogs.append(d)

func _hook_search(dialog: Window) -> void:
	for edit: Node in dialog.find_children("*", "LineEdit", true, false):
		var again := _on_search.bind(dialog)
		if not edit.text_changed.is_connected(again):
			edit.text_changed.connect(again)
		return # the first one is the search box

func _on_search(_text: String, dialog: Window) -> void:
	_regroup.call_deferred(dialog)

func _regroup(dialog: Window) -> void:
	if not is_instance_valid(dialog):
		return
	var tree := _main_tree(dialog)
	if tree == null or tree.get_root() == null:
		return
	var root := tree.get_root()
	var external := _external_classes()
	if external.is_empty():
		return

	var group: TreeItem = null
	for child in root.get_children():
		if child.get_text(0) == GROUP_NAME:
			group = child
	var movers: Array[TreeItem] = []
	_collect(root, group, external, movers)
	if movers.is_empty():
		return
	movers.sort_custom(func(a: TreeItem, b: TreeItem) -> bool: return a.get_text(0) < b.get_text(0))

	if group == null:
		group = tree.create_item(root) # appended after the other children
		group.set_text(0, GROUP_NAME)
		group.set_icon(0, root.get_icon(0))
		group.set_selectable(0, false)
		group.collapsed = true
	# a move needs a sibling to land before, so an empty group gets a throwaway one
	var anchor := tree.create_item(group)
	for item in movers:
		item.move_before(anchor)
	group.remove_child(anchor)
	anchor.free()

## The tree of all classes is the biggest one; the dialog also holds favorites and recents.
func _main_tree(dialog: Window) -> Tree:
	var best: Tree = null
	var best_size := 0
	for t: Tree in dialog.find_children("*", "Tree", true, false):
		if t.get_root() == null:
			continue
		var n := _count(t.get_root())
		if n > best_size:
			best = t
			best_size = n
	return best

func _count(item: TreeItem) -> int:
	var n := 1
	for c in item.get_children():
		n += _count(c)
	return n

## Items to move: the topmost external ones; their subclasses ride along inside them.
func _collect(item: TreeItem, group: TreeItem, external: Dictionary, out: Array[TreeItem]) -> void:
	for child in item.get_children():
		if child == group:
			continue
		if external.has(child.get_text(0)):
			out.append(child)
		else:
			_collect(child, group, external, out)

func _external_classes() -> Dictionary:
	var out := {}
	for entry: Dictionary in ProjectSettings.get_global_class_list():
		var path: String = entry.get("path", "")
		for prefix: String in EXTERNAL_PATHS:
			if path.begins_with(prefix):
				out[entry.get("class", "")] = true
	return out
