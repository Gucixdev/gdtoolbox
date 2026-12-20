extends RefCounted
## The search side of Better FileSystem, no editor needed (so it is testable headless).
## An entry is {path, name, dir, cat}. Query syntax (Unity's `t:` and Unreal's filters in one box):
##   words            every word must fuzzy-match the file name (or, worse, the path): `plyr ctl` finds player_controller.gd
##   t:scene t:tex    only these types (prefix of a type, or an alias: img, mesh, snd ...); several = any of them
##   dir:levels       the path must contain this
##   ext:png          the extension
##   -old             the name or path must NOT contain this

const CATEGORIES := ["scene", "script", "shader", "texture", "model", "material", "audio", "font", "animation", "resource", "data", "other"]
const EXT := {
	"scene": ["tscn", "scn"], "script": ["gd", "cs"], "shader": ["gdshader", "gdshaderinc", "shader"],
	"texture": ["png", "jpg", "jpeg", "webp", "svg", "exr", "hdr", "bmp", "tga", "ktx", "dds"],
	"model": ["glb", "gltf", "fbx", "obj", "blend", "dae"], "material": ["material"],
	"audio": ["wav", "ogg", "mp3", "opus"], "font": ["ttf", "otf", "woff", "woff2"], "animation": ["anim"],
	"data": ["json", "csv", "cfg", "txt", "md", "ini", "xml", "yaml", "yml", "toml"],
}
const ALIAS := {"img": "texture", "image": "texture", "png": "texture", "mesh": "model", "snd": "audio", "sound": "audio",
	"mat": "material", "gd": "script", "code": "script", "anim": "animation", "res": "resource", "level": "scene", "prefab": "scene"}

static func category(path: String, cls := "") -> String:
	var ext := path.get_extension().to_lower()
	for cat: String in EXT:
		if ext in EXT[cat]:
			return cat
	if cls != "" and ClassDB.class_exists(cls):
		for pair: Array in [["Script", "script"], ["Material", "material"], ["Texture2D", "texture"], ["Image", "texture"], ["Mesh", "model"],
				["PackedScene", "scene"], ["AudioStream", "audio"], ["Font", "font"], ["Shader", "shader"], ["Animation", "animation"],
				["AnimationLibrary", "animation"]]:
			if ClassDB.is_parent_class(cls, pair[0]):
				return pair[1]
		return "resource"
	return "resource" if ext in ["tres", "res"] else "other"

static func parse(text: String) -> Dictionary:
	var q := {"words": [], "types": [], "dirs": [], "exts": [], "not": []}
	for tok in text.strip_edges().split(" ", false):
		var low := tok.to_lower()
		if low.begins_with("t:") and low.length() > 2:
			var t := low.substr(2)
			q.types.append(ALIAS.get(t, t))
		elif low.begins_with("dir:") and low.length() > 4:
			q.dirs.append(low.substr(4))
		elif low.begins_with("ext:") and low.length() > 4:
			q.exts.append(low.substr(4).trim_prefix("."))
		elif low.begins_with("-") and low.length() > 1:
			q.not.append(low.substr(1))
		elif low.ends_with(":"):
			continue            # a half-typed `t:` must not turn into a word
		else:
			q.words.append(low)
	return q

## Case-insensitive subsequence score, -1 when the letters are not all there in order. Word starts, camelCase humps and
## consecutive letters score more; a plain substring and a short name score more still.
static func fuzzy(needle: String, hay: String) -> int:
	if needle.is_empty():
		return 0
	var n := needle.to_lower()
	var h := hay.to_lower()
	var score := 0
	var from := 0
	var prev := -2
	for i in n.length():
		var at := h.find(n[i], from)
		if at < 0:
			return -1
		score += 1
		if at == prev + 1:
			score += 5
		if at == 0 or h[at - 1] in "/_-. ":
			score += 8
		elif hay[at] != h[at] and hay[at - 1] == h[at - 1]:
			score += 6
		score -= mini(at - from, 4)
		prev = at
		from = at + 1
	if h.contains(n):
		score += 20
	if h.begins_with(n):
		score += 15
	return score - h.length() / 8

static func type_ok(cat: String, types: Array) -> bool:
	for t: String in types:
		if cat.begins_with(t):
			return true
	return false

## entries: Array of entries. chips: categories ticked in the UI (any of them, AND the `t:` ones). Best first.
static func search(entries: Array, q: Dictionary, chips: Array, limit := 400) -> Array:
	var scored: Array = []
	for e: Dictionary in entries:
		var cat: String = e.cat
		if not chips.is_empty() and not cat in chips:
			continue
		if not q.types.is_empty() and not type_ok(cat, q.types):
			continue
		var path_l: String = String(e.path).to_lower()
		if not q.exts.is_empty() and not path_l.get_extension() in q.exts:
			continue
		var skip := false
		for d: String in q.dirs:
			if not path_l.get_base_dir().contains(d):
				skip = true
		for x: String in q.not:
			if path_l.contains(x):
				skip = true
		if skip:
			continue
		var total := 0
		for w: String in q.words:
			var s := fuzzy(w, e.name)
			if s < 0:
				s = fuzzy(w, e.path) - 15
				if s < -14:
					total = -1
					break
			total += s * 2 if s > 0 else s
		if total < 0 and not q.words.is_empty():
			continue
		scored.append([total, e])
	scored.sort_custom(func(a, b): return a[0] > b[0] or (a[0] == b[0] and String(a[1].name).naturalnocasecmp_to(b[1].name) < 0))
	var out: Array = []
	for pair in scored.slice(0, limit):
		out.append(pair[1])
	return out

static func entry(path: String, cat: String) -> Dictionary:
	return {"path": path, "name": path.get_file() if cat != "folder" or path.get_file() != "" else path, "dir": path.get_base_dir(), "cat": cat}

## The path inside one "get_dependencies" string ("uid://..::Class::res://x.tres", the path part may be empty).
static func dep_path(dep: String) -> String:
	var parts := dep.split("::")
	var last := parts[parts.size() - 1]
	if last.begins_with("res://"):
		return last
	if parts[0].begins_with("uid://"):
		var id := ResourceUID.text_to_id(parts[0])
		if ResourceUID.has_id(id):
			return ResourceUID.get_id_path(id)
	return ""

static func human(bytes: int) -> String:
	if bytes < 1024:
		return "%d B" % bytes
	if bytes < 1048576:
		return "%.1f KB" % (bytes / 1024.0)
	return "%.1f MB" % (bytes / 1048576.0)
