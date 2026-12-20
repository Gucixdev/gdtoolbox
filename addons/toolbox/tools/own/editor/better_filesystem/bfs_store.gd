extends RefCounted
## What Better FileSystem remembers, per project, in .godot/editor/better_filesystem.cfg (not versioned).

var path := ""
var favorites: Array = []     # paths (files or folders)
var recent: Array = []        # newest first
var views: Dictionary = {}    # name -> {root, folder, query, chips}
var locations: Array = []     # absolute folders: network shares, other disks, asset libraries
var view := "list"          # tiles, list or tree
var thumb := 96

const RECENT_MAX := 40

func load_from(p: String) -> void:
	path = p
	var c := ConfigFile.new()
	if c.load(p) != OK:
		return
	favorites = c.get_value("b", "favorites", [])
	recent = c.get_value("b", "recent", [])
	views = c.get_value("b", "views", {})
	locations = c.get_value("b", "locations", [])
	view = c.get_value("b", "view", "tiles" if c.get_value("b", "grid", false) else "list")
	thumb = c.get_value("b", "thumb", 96)

func save() -> void:
	if path.is_empty():
		return
	var c := ConfigFile.new()
	c.set_value("b", "favorites", favorites)
	c.set_value("b", "recent", recent)
	c.set_value("b", "views", views)
	c.set_value("b", "locations", locations)
	c.set_value("b", "view", view)
	c.set_value("b", "thumb", thumb)
	c.save(path)

func is_favorite(p: String) -> bool:
	return p in favorites

func toggle_favorite(p: String) -> bool:
	if p in favorites:
		favorites.erase(p)
	else:
		favorites.append(p)
	save()
	return p in favorites

func push_recent(p: String) -> void:
	recent.erase(p)
	recent.push_front(p)
	if recent.size() > RECENT_MAX:
		recent.resize(RECENT_MAX)
	save()

func add_location(p: String) -> void:
	if p != "" and not p in locations:
		locations.append(p)
		save()

func remove_location(p: String) -> void:
	locations.erase(p)
	save()

func save_view(view_name: String, data: Dictionary) -> void:
	views[view_name] = data
	save()

func remove_view(view_name: String) -> void:
	views.erase(view_name)
	save()
