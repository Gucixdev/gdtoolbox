extends SceneTree
## godot --headless --path . --script addons/toolbox/tools/own/editor/better_filesystem/test_bfs.gd
const Q := preload("bfs_query.gd")
const Store := preload("bfs_store.gd")

var _bad := 0

func _ok(cond: bool, what: String) -> void:
	if not cond:
		_bad += 1
		print("FAIL: ", what)

func _e(p: String, cat := "") -> Dictionary:
	return Q.entry(p, cat if cat != "" else Q.category(p))

func _initialize() -> void:
	_ok(Q.category("res://a/b.tscn") == "scene" and Q.category("res://x.gd") == "script" and Q.category("res://x.PNG") == "texture", "categories by extension")
	_ok(Q.category("res://x.tres", "StandardMaterial3D") == "material" and Q.category("res://x.tres", "Curve") == "resource", "categories by class")
	var q := Q.parse("Plyr t:scr dir:Levels ext:.gd -old  t: ")
	_ok(q.words == ["plyr"] and q.types == ["scr"] and q.dirs == ["levels"] and q.exts == ["gd"] and q.not == ["old"], "parse " + str(q))
	_ok(Q.parse("t:img").types == ["texture"], "alias")
	_ok(Q.fuzzy("plyr", "player.gd") > 0 and Q.fuzzy("xyz", "player.gd") == -1, "fuzzy subsequence")
	_ok(Q.fuzzy("pc", "PlayerController.gd") > Q.fuzzy("pc", "apple_cart.gd"), "camel humps beat the middle of words")
	_ok(Q.fuzzy("player", "player.gd") > Q.fuzzy("player", "a_long_name_with_player_inside.gd"), "short exact beats long")
	var idx := [_e("res://scripts/player.gd"), _e("res://scripts/old/player_old.gd"), _e("res://scenes/levels/hall.tscn"),
		_e("res://art/player.png"), _e("res://scripts/enemy.gd"), _e("res://addons/x/PlayerController.gd")]
	var names := func(r: Array) -> Array: return r.map(func(e): return e.path)
	_ok(names.call(Q.search(idx, Q.parse("player"), []))[0] == "res://scripts/player.gd" or names.call(Q.search(idx, Q.parse("player"), []))[0] == "res://art/player.png", "best match first")
	_ok(Q.search(idx, Q.parse("player -old"), []).size() == 3, "negative word")
	_ok(names.call(Q.search(idx, Q.parse("t:script player -old"), [])) == ["res://scripts/player.gd", "res://addons/x/PlayerController.gd"], "type + word + negative: " + str(names.call(Q.search(idx, Q.parse("t:script player -old"), []))))
	_ok(names.call(Q.search(idx, Q.parse("t:tex"), [])) == ["res://art/player.png"], "type prefix")
	_ok(names.call(Q.search(idx, Q.parse("dir:levels"), [])) == ["res://scenes/levels/hall.tscn"], "dir")
	_ok(Q.search(idx, Q.parse(""), ["script"]).size() == 4, "chip alone lists the type: %d" % Q.search(idx, Q.parse(""), ["script"]).size())
	_ok(Q.search(idx, Q.parse("t:scene"), ["script"]).is_empty(), "chip AND t:")
	_ok(Q.search(idx, Q.parse("ext:png"), []).size() == 1, "ext")
	_ok(names.call(Q.search(idx, Q.parse("hall"), [])) == ["res://scenes/levels/hall.tscn"], "word that only the name has")
	_ok(names.call(Q.search(idx, Q.parse("levels hall"), [])) == ["res://scenes/levels/hall.tscn"], "word that only the path has")
	_ok(Q.search(idx, Q.parse("player"), [], 2).size() == 2, "limit")
	_ok(Q.dep_path("uid://abc::PackedScene::res://x/y.tscn") == "res://x/y.tscn" and Q.dep_path("res://z.gd") == "res://z.gd", "dependency strings")
	_ok(Q.human(512) == "512 B" and Q.human(2048) == "2.0 KB", "human")
	# the store
	var p := OS.get_cache_dir().path_join("bfs_test_%d.cfg" % Time.get_ticks_usec())
	var s := Store.new()
	s.load_from(p)
	s.toggle_favorite("res://a.gd")
	s.push_recent("res://b.gd")
	s.push_recent("res://c.gd")
	s.push_recent("res://b.gd")
	s.add_location("/mnt/share")
	s.save_view("scripts", {"query": "t:script", "chips": ["script"]})
	s.view = "tree"
	s.save()
	var t := Store.new()
	t.load_from(p)
	_ok(t.favorites == ["res://a.gd"] and t.recent == ["res://b.gd", "res://c.gd"] and t.locations == ["/mnt/share"], "store round trip")
	_ok(t.views.scripts.query == "t:script" and t.view == "tree", "views and settings round trip")
	_ok(not t.toggle_favorite("res://a.gd") and t.favorites.is_empty(), "unfavorite")
	DirAccess.rename_absolute(p, p + ".used")      # nothing is deleted; it sits in the cache dir
	print("better_filesystem check: ", "ok" if _bad == 0 else "%d FAILED" % _bad)
	quit(1 if _bad else 0)
