@tool
extends EditorPlugin

# UWAGA / WARNING: sub-pluginy które wołają add_control_to_dock() razem z sub-pluginami
# wołającymi add_node_3d_gizmo_plugin() pod tym samym meta-loaderem powodują SIGSEGV.
# Zanim włączysz nowy tool, sprawdź czy nie łączy obu API naraz z czymś już włączonym.
# Znane bezpieczne (tylko add_inspector_plugin): inspector_tabs, mesh_inspector.
#
# Layout of tools/: a folder with a plugin.cfg is a tool, a folder without one is a
# group that only holds tools. Both nest to any depth, a tool may hold child tools.
# Tools are addressed by their path below tools/ ("editor/dock_collapse").
# A tool runs only while it and every group/tool above it is enabled.

const TOOLS_DIR := "res://addons/toolbox/tools/"
const CONFIG_PATH := "res://addons/toolbox/tools_config.cfg"
const RESCAN_INTERVAL := 3.0
const ManagerPanelScript := preload("res://addons/toolbox/manager/toolbox_manager_panel.gd")

# key -> { cfg_path, display_name, instance, files, parent }
var _tools: Dictionary = {}
# key -> { parent }; folders without a plugin.cfg that hold at least one tool
var _groups: Dictionary = {}
var _config := ConfigFile.new()
var _rescan_timer: Timer
var _manager_panel: Control

func _enter_tree() -> void:
	_config.load(CONFIG_PATH) # brak pliku = OK, po prostu wszystko domyślnie enabled
	_setup_manager_panel()
	_rescan_tools()

	_rescan_timer = Timer.new()
	_rescan_timer.wait_time = RESCAN_INTERVAL
	_rescan_timer.autostart = true
	add_child(_rescan_timer)
	_rescan_timer.timeout.connect(_rescan_tools)

func _setup_manager_panel() -> void:
	_manager_panel = ManagerPanelScript.new()
	_manager_panel.tool_toggled.connect(set_tool_enabled)
	_manager_panel.reload_requested.connect(reload_tool)
	add_dock(_manager_panel)

# --- enabled state ---------------------------------------------------------

## The flag of this one entry, ignoring what is above it.
func is_tool_enabled(key: String) -> bool:
	if _groups.has(key):
		return _config.get_value("groups", key, true)
	# a config from before the folders keyed tools by bare folder name
	var legacy: bool = _config.get_value("tools", key.get_file(), true)
	return _config.get_value("tools", key, legacy)

## True when the entry and everything above it is enabled.
func is_effectively_enabled(key: String) -> bool:
	var k := key
	while k != "":
		if not is_tool_enabled(k):
			return false
		k = _parent_of_key(k)
	return true

func _parent_of_key(key: String) -> String:
	var info: Dictionary = _tools.get(key, _groups.get(key, {}))
	return info.get("parent", "")

func set_tool_enabled(key: String, enabled: bool) -> void:
	if _groups.has(key):
		_config.set_value("groups", key, enabled)
	elif _tools.has(key):
		_config.set_value("tools", key, enabled)
	else:
		return
	_config.save(CONFIG_PATH)
	_apply_enabled()
	_refresh_panel()

## Loads and unloads tools until the running set matches the enabled flags.
func _apply_enabled() -> void:
	for key in _tools.keys():
		var running: bool = _tools[key].instance != null
		var want := is_effectively_enabled(key)
		if want and not running:
			_load_tool_instance(key)
		elif running and not want:
			_unload_tool_instance(key)

func _refresh_panel() -> void:
	if _manager_panel == null:
		return
	var tools := {}
	for key in _tools:
		var info: Dictionary = _tools[key]
		tools[key] = {
			"title": info.display_name,
			"parent": info.parent,
			"enabled": is_tool_enabled(key),
			"effective": is_effectively_enabled(key),
		}
	var groups := {}
	for key in _groups:
		groups[key] = {
			"title": key.get_file(),
			"parent": _groups[key].parent,
			"enabled": is_tool_enabled(key),
			"effective": is_effectively_enabled(key),
		}
	# deferred: a toggle arrives from inside the tree's own item_edited signal
	_manager_panel.refresh.call_deferred(tools, groups)

# --- scanning --------------------------------------------------------------

# Skanuje TOOLS_DIR na bieżąco (wołane od razu i co RESCAN_INTERVAL sekund) —
# nowy folder z plugin.cfg wskoczy do configu i (jeśli enabled) załaduje się
# bez restartu edytora; usunięty folder odładowuje się i znika z configu.
func _rescan_tools() -> void:
	var scan := _scan_tool_folders()
	var found: Dictionary = scan.tools
	var found_groups: Dictionary = scan.groups
	var changed := false
	var fs_dirty := false

	# Groups first: a tool asks them whether it may run.
	for key: String in found_groups.keys():
		var parent := _parent_in(key, found, found_groups)
		if not _groups.has(key):
			_groups[key] = {"parent": parent}
			_config.set_value("groups", key, is_tool_enabled(key))
			changed = true
		elif _groups[key].parent != parent:
			_groups[key].parent = parent
			changed = true
	for key: String in _groups.keys().duplicate():
		if not found_groups.has(key):
			_groups.erase(key)
			if _config.has_section_key("groups", key):
				_config.erase_section_key("groups", key)
			changed = true

	var names := found.keys()
	names.sort() # a parent sorts before its children
	for key: String in names:
		var parent := _parent_in(key, found, found_groups)
		if _tools.has(key):
			if _tools[key].parent != parent:
				_tools[key].parent = parent
				changed = true
			continue
		var cfg_path: String = found[key]
		var cfg := ConfigFile.new()
		var display_name: String = key.get_file()
		if cfg.load(cfg_path) == OK:
			display_name = cfg.get_value("plugin", "name", display_name)
		_tools[key] = {
			"cfg_path": cfg_path,
			"display_name": display_name,
			"instance": null,
			"files": _snapshot_files(cfg_path.get_base_dir()),
			"parent": parent,
		}
		fs_dirty = true
		changed = true
		print("[toolbox] wykryto nowy tool: %s" % key)
		# Zapisz aktualny stan od razu, żeby plik odzwierciedlał realną listę w tools/.
		_config.set_value("tools", key, is_tool_enabled(key))
		if is_effectively_enabled(key):
			_load_tool_instance(key)

	for key: String in _tools.keys().duplicate():
		if not found.has(key):
			print("[toolbox] tool zniknął z dysku: %s" % key)
			_unload_tool_instance(key)
			_tools.erase(key)
			if _config.has_section_key("tools", key):
				_config.erase_section_key("tools", key)
			changed = true
			fs_dirty = true

	# Keys of tools that no longer exist, e.g. the flat names from before the folders.
	if _config.has_section("tools"):
		for key: String in _config.get_section_keys("tools"):
			if not _tools.has(key):
				_config.erase_section_key("tools", key)
				changed = true

	# Hot-reload: tool, którego pliki zmieniły się na dysku od ostatniego
	# skanu, jest przeładowywany w miejscu (skrypty + instancja pluginu).
	for key in _tools.keys():
		var info: Dictionary = _tools[key]
		var now := _snapshot_files(String(info.cfg_path).get_base_dir())
		if now != info.files:
			_reload_tool(key, now)
			changed = true
			fs_dirty = true

	if fs_dirty:
		_refresh_filesystem()

	if changed:
		_config.save(CONFIG_PATH)
		_refresh_panel()

## { "tools": key -> plugin.cfg path, "groups": key -> true }
func _scan_tool_folders() -> Dictionary:
	var out := {"tools": {}, "groups": {}}
	if DirAccess.open(TOOLS_DIR) == null:
		push_warning("toolbox: nie można otworzyć " + TOOLS_DIR)
		return out
	_scan_dir("", out)
	return out

## Returns true when a tool lives at or below this folder.
func _scan_dir(rel: String, out: Dictionary) -> bool:
	var dir := DirAccess.open(TOOLS_DIR + rel)
	if dir == null:
		return false
	var holds_tool := false
	var subs := dir.get_directories()
	subs.sort()
	for f in subs:
		var sub: String = f if rel == "" else rel + "/" + f
		var cfg_path := TOOLS_DIR + sub + "/plugin.cfg"
		var is_tool := FileAccess.file_exists(cfg_path)
		if is_tool:
			out.tools[sub] = cfg_path
		var below := _scan_dir(sub, out)
		if is_tool:
			holds_tool = true
		elif below:
			out.groups[sub] = true
			holds_tool = true
	return holds_tool

## Nearest folder above key that is a tool or a group; "" for the top level.
func _parent_in(key: String, tools: Dictionary, groups: Dictionary) -> String:
	var p := key.get_base_dir()
	while p != "":
		if tools.has(p) or groups.has(p):
			return p
		p = p.get_base_dir()
	return ""

const _WATCHED_EXT := ["gd", "tscn", "tres", "gdshader", "gdshaderinc", "cfg", "json", "gdextension"]

## path -> mtime dla plików tool-a (rekurencyjnie). Child tools are skipped: they
## are tools of their own and reload on their own.
func _snapshot_files(folder: String) -> Dictionary:
	var out := {}
	_walk(folder, out)
	return out

func _walk(dir_path: String, out: Dictionary) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var f := dir.get_next()
	while f != "":
		if not f.begins_with("."):
			var full := dir_path.path_join(f)
			if dir.current_is_dir():
				if not FileAccess.file_exists(full.path_join("plugin.cfg")):
					_walk(full, out)
			elif f.get_extension() in _WATCHED_EXT:
				out[full] = FileAccess.get_modified_time(full)
		f = dir.get_next()
	dir.list_dir_end()

# --- reload ----------------------------------------------------------------

## Przeładowuje jeden tool bez restartu edytora: wyładowuje instancję pluginu,
## przeładowuje zmienione skrypty z dysku (CACHE_MODE_REPLACE — istniejące
## instancje w otwartych scenach dostają nowy kod) i odtwarza instancję.
func _reload_tool(key: String, now: Dictionary = {}) -> void:
	if not _tools.has(key):
		return
	var info: Dictionary = _tools[key]
	if now.is_empty():
		now = _snapshot_files(String(info.cfg_path).get_base_dir())
	var old: Dictionary = info.files
	var was_loaded: bool = info.instance != null
	if was_loaded:
		_unload_tool_instance(key)

	var cfg := ConfigFile.new()
	if cfg.load(info.cfg_path) == OK:
		info.display_name = cfg.get_value("plugin", "name", key.get_file())

	var reloaded := 0
	for path: String in now:
		if old.get(path, -1) != now[path] and path.get_extension() == "gd":
			ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE)
			reloaded += 1
	info.files = now
	print("[toolbox] hot-reload: %s (%d skryptów)" % [key, reloaded])

	if is_effectively_enabled(key):
		_load_tool_instance(key)
	_refresh_panel()

## Publiczne: przeładuj jeden tool, grupę (wszystko pod nią) albo (pusty string) wszystkie.
func reload_tool(key: String = "") -> void:
	for k: String in _tools.keys():
		if key.is_empty() or k == key or k.begins_with(key + "/"):
			_reload_tool(k)
	_refresh_filesystem()

## Prosi edytor o przeskanowanie plików, żeby nowe/zmienione class_name
## pojawiły się w Add Node i autouzupełnianiu bez restartu.
func _refresh_filesystem() -> void:
	var fs := EditorInterface.get_resource_filesystem()
	if fs != null and not fs.is_scanning():
		fs.scan()

func _load_tool_instance(key: String) -> void:
	var info: Dictionary = _tools[key]
	if info.instance != null:
		return
	var cfg := ConfigFile.new()
	if cfg.load(info.cfg_path) != OK:
		push_warning("toolbox: nie udało się wczytać " + info.cfg_path)
		return
	var script_rel: String = cfg.get_value("plugin", "script", "")
	if script_rel == "":
		push_warning("toolbox: brak [plugin] script= w " + info.cfg_path)
		return
	var folder_path: String = String(info.cfg_path).get_base_dir() + "/"
	var script := load(folder_path + script_rel)
	if script == null:
		push_warning("toolbox: nie udało się załadować skryptu dla " + info.cfg_path)
		return
	if not script.can_instantiate():
		push_warning("toolbox: %s nie kompiluje się — popraw błąd, hot-reload spróbuje ponownie po zapisie" % key)
		return
	var instance = script.new()
	add_child(instance)
	info.instance = instance
	print("[toolbox] auto-loaded: %s (%s)" % [info.display_name, info.cfg_path])

func _unload_tool_instance(key: String) -> void:
	var info: Dictionary = _tools[key]
	if info.instance == null:
		return
	if info.instance.is_inside_tree():
		remove_child(info.instance)
	info.instance.free()
	info.instance = null

func _enable_plugin() -> void:
	for key in _tools:
		var instance = _tools[key].instance
		if instance and instance.has_method("_enable_plugin"):
			instance._enable_plugin()

func _disable_plugin() -> void:
	for key in _tools:
		var instance = _tools[key].instance
		if instance and instance.has_method("_disable_plugin"):
			instance._disable_plugin()

func _exit_tree() -> void:
	if _rescan_timer:
		_rescan_timer.queue_free()
		_rescan_timer = null
	if _manager_panel:
		remove_dock(_manager_panel)
		_manager_panel.queue_free()
		_manager_panel = null
	for key in _tools.keys().duplicate():
		_unload_tool_instance(key)
	_tools.clear()
	_groups.clear()
