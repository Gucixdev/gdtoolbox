extends Node

var _plugin: EditorPlugin

func setup(plugin: EditorPlugin) -> void:
	_plugin = plugin

## Export presets live in res://export_presets.cfg (Godot 4 has no EditorInterface API for them), so read that file.
func _read_presets() -> Array:
	var cfg := ConfigFile.new()
	if cfg.load("res://export_presets.cfg") != OK:
		return []
	var out: Array = []
	for section in cfg.get_sections():
		if not section.begins_with("preset.") or section.ends_with(".options"):
			continue
		var preset := {
			"name": str(cfg.get_value(section, "name", section)),
			"platform": str(cfg.get_value(section, "platform", "unknown")),
			"runnable": bool(cfg.get_value(section, "runnable", false)),
			"export_path": str(cfg.get_value(section, "export_path", "")),
			"export_filter": str(cfg.get_value(section, "export_filter", "all_resources")),
		}
		var options := {}
		var osec: String = section + ".options"
		if cfg.has_section(osec):
			for key in cfg.get_section_keys(osec):
				options[key] = "***" if _is_sensitive_key(key) else cfg.get_value(osec, key)
		preset["options"] = options
		out.append(preset)
	return out

func handle_export_list_presets(params: Dictionary) -> Dictionary:
	var presets := _read_presets()
	var result: Array = []
	for p in presets:
		result.append({"name": p.name, "platform": p.platform, "runnable": p.runnable, "export_path": p.export_path})
	return {"result": {"presets": result, "count": result.size()}}

func handle_export_get_preset(params: Dictionary) -> Dictionary:
	var preset_name: String = params.get("name", "")
	if preset_name == "":
		return {"error": {"code": -32004, "message": "Preset name required"}}
	for p in _read_presets():
		if p.name == preset_name:
			return {"result": p}
	return {"error": {"code": -32002, "message": "Export preset not found: " + preset_name}}

## Starts a real export by launching this same Godot binary headless against the project (--export-debug / --export-release).
## NON-BLOCKING on purpose: the editor's main thread must never wait on a child process (a blocked editor looks frozen, and the
## child can also be waiting on this very editor). Returns a pid and a log file immediately; poll with export_status.
## Needs the export templates for the target platform; without them the log says so within seconds.
func handle_export_build(params: Dictionary) -> Dictionary:
	var preset_name: String = params.get("preset", "")
	if preset_name == "":
		return {"error": {"code": -32004, "message": "Preset name required"}}
	var chosen: Dictionary = {}
	for p in _read_presets():
		if p.name == preset_name:
			chosen = p
	if chosen.is_empty():
		return {"error": {"code": -32002, "message": "Export preset not found: " + preset_name}}
	var output_path: String = str(params.get("output", chosen.export_path))
	if output_path == "":
		return {"error": {"code": -32004, "message": "Preset has no export_path; pass `output`"}}
	var project_dir := ProjectSettings.globalize_path("res://")
	var abs_out := output_path if output_path.is_absolute_path() else project_dir.path_join(output_path).simplify_path()
	DirAccess.make_dir_recursive_absolute(abs_out.get_base_dir())
	var flag := "--export-debug" if bool(params.get("debug", true)) else "--export-release"
	var log_path := OS.get_user_data_dir().path_join("export_%s.log" % preset_name.validate_filename().replace(" ", "_"))
	DirAccess.make_dir_recursive_absolute(log_path.get_base_dir())
	var exe := OS.get_executable_path()
	var pid := -1
	if OS.get_name() == "Windows":
		var cmd := '"%s" --headless --path "%s" %s "%s" "%s" > "%s" 2>&1' % [exe, project_dir, flag, preset_name, abs_out, log_path]
		pid = OS.create_process("cmd.exe", ["/c", cmd])
	else:
		var cmd2 := "exec '%s' --headless --path '%s' %s '%s' '%s' > '%s' 2>&1" % [exe, project_dir, flag, preset_name, abs_out, log_path]
		pid = OS.create_process("/bin/sh", ["-c", cmd2])
	if pid <= 0:
		return {"error": {"code": -32000, "message": "Could not start the export process"}}
	return {"result": {"started": true, "pid": pid, "preset": preset_name, "output": abs_out, "log": log_path,
		"hint": "poll export_status {pid, log, output}"}}

func handle_export_status(params: Dictionary) -> Dictionary:
	var pid: int = int(params.get("pid", -1))
	var log_path: String = str(params.get("log", ""))
	var output: String = str(params.get("output", ""))
	var running := pid > 0 and OS.is_process_running(pid)
	var tail := ""
	if log_path != "" and FileAccess.file_exists(log_path):
		var text := _strip_control(FileAccess.get_file_as_string(log_path))
		tail = text.substr(maxi(0, text.length() - 2000))
	var built := output != "" and FileAccess.file_exists(output)
	var failed := (not running) and (tail.contains("ERROR") or not built)
	return {"result": {"running": running, "finished": not running, "ok": (not running) and built and not tail.contains("export failed") and not tail.contains("failed."),
		"failed": failed, "output_exists": built, "size_kb": snappedf(FileAccess.get_file_as_bytes(output).size() / 1024.0, 0.1) if built else 0,
		"log_tail": tail}}

## Godot's own log output carries ANSI colour escapes (ESC [ ... m); JSON must not contain raw control characters.
func _strip_control(text: String) -> String:
	var rx := RegEx.new()
	rx.compile("\\x1b\\[[0-9;]*[A-Za-z]")
	var out := rx.sub(text, "", true)
	var clean := ""
	for i in out.length():
		var c := out.unicode_at(i)
		if c >= 32 or c == 10 or c == 9:
			clean += out[i]
	return clean

func _is_sensitive_key(key: String) -> bool:
	var sensitive_patterns = ["keystore", "certificate", "codesign", "identity", "provisioning", "password", "secret", "token", "api_key"]
	var k = key.to_lower()
	for pattern in sensitive_patterns:
		if k.contains(pattern):
			return true
	return false
