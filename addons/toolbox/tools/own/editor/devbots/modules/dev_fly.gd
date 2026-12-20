class_name DevFly
extends DevModule
## Flies a camera along a list of stops, takes a picture at each and measures what the frame costs there: milliseconds, draw calls,
## primitives, video memory. The level is reviewed and its heaviest views found without walking it. The body is left where it is; the
## camera is the bot's own and the previous one is current again at the end. Needs a window (the dummy renderer of --headless draws
## nothing: the stops are visited and the numbers are zero). The ms include vsync: compare views by draws and primitives, and use ms to
## spot the outliers.
##   var fly := DevFly.new()
##   fly.add_stop("entrance", Vector3(0, 1.7, 5), Vector3(0, 1.7, -20))
##   fly.add_scan(AABB(Vector3(-50, 0, -50), Vector3(100, 0, 100)), 30.0, 25.0)    # a lawnmower pass looking straight down
##   fly.add_walk_stops(map_bot.passes[0].values(), 60)                          # or 60 places the player can really stand

@export var out_dir := ""
## Frames to let the scene settle after a move (streaming, shaders, particles) before measuring.
@export var settle_frames := 10
## Frames averaged for the cost of a stop.
@export var perf_frames := 20
@export var report_top := 8
## A budget per view; 0 means none. Every stop over a budget is a problem and is marked in the report.
@export var max_draws := 0
@export var max_prims := 0
@export var max_ms := 0.0

var stops: Array[Dictionary] = []
var rows: Array[Dictionary] = []    # {name, pos, ms, fps, draws, prims, vram_mb, file}

func label() -> String:
	return "fly"

func add_stop(stop_name: String, at: Vector3, look_at_point: Vector3) -> void:
	stops.append({"name": stop_name, "pos": at, "look": look_at_point})

## A lawnmower over the XZ extent of `area` at `altitude`, a stop every `step` metres, looking straight down.
func add_scan(area: AABB, altitude: float, step: float) -> void:
	var x := area.position.x
	var row := 0
	var z0 := area.position.z
	var z1 := area.position.z + area.size.z
	while x <= area.position.x + area.size.x + 0.001:
		var z := z0
		while z <= z1 + 0.001:
			var zz := z if row % 2 == 0 else z1 - (z - z0)
			add_stop("scan_%d_%d" % [roundi(x), roundi(zz)], Vector3(x, altitude, zz), Vector3(x, 0.0, zz - 0.001))
			z += step
		x += step
		row += 1

## `count` stops spread over standing points (MapBot's walk pass), the camera at eye height looking towards the next one.
func add_walk_stops(points: Array, count: int, eye := 1.7) -> void:
	if points.is_empty() or count <= 0:
		return
	var n := mini(count, points.size())
	var picked: Array[Vector3] = []
	for i in n:
		picked.append(points[int(float(i) * points.size() / n)])
	for i in n:
		var look: Vector3 = picked[(i + 1) % n]
		look.y = picked[i].y + eye
		if Vector2(look.x - picked[i].x, look.z - picked[i].z).length() < 0.5:
			look = picked[i] + Vector3(0.0, eye, -1.0)
		add_stop("walk_%03d" % i, picked[i] + Vector3(0.0, eye, 0.0), look)

func run(bot: DevBot) -> Dictionary:
	rows.clear()
	var tree := bot.get_tree()
	var two_d := bot.is_2d
	var previous: Node = bot.get_viewport().get_camera_2d() if two_d else bot.get_viewport().get_camera_3d()
	var cam: Node = Camera2D.new() if two_d else Camera3D.new()
	bot.add_child(cam)
	cam.call("make_current")
	var save := out_dir != "" and DisplayServer.get_name() != "headless"
	if save:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	for s in stops:
		if bot.stopping:
			break
		if two_d:    # a 2D camera has no direction: it is put over the stop
			cam.global_position = bot._to_px(s["pos"])
		else:
			cam.global_position = s["pos"]
			var up := Vector3.UP if absf((s["look"] - s["pos"]).normalized().y) < 0.99 else Vector3.FORWARD
			cam.look_at(s["look"], up)
		for i in settle_frames:
			await tree.process_frame
		var t0 := Time.get_ticks_usec()
		for i in perf_frames:
			await tree.process_frame
		var ms := (Time.get_ticks_usec() - t0) / 1000.0 / perf_frames
		var row := {"name": s["name"], "pos": s["pos"], "ms": ms, "fps": 1000.0 / maxf(ms, 0.001),
			"draws": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
			"prims": int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
			"vram_mb": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0}
		if save:
			await RenderingServer.frame_post_draw
			var img := bot.get_viewport().get_texture().get_image()
			if img != null:
				row["file"] = "%s/%s.png" % [out_dir, s["name"]]
				img.save_png(ProjectSettings.globalize_path(row["file"]))
		rows.append(row)
	cam.queue_free()
	if previous != null and is_instance_valid(previous):
		previous.call("make_current")
	return {"stops": rows.size()}

func deterministic() -> bool:
	return false

func _over(r: Dictionary) -> bool:
	return (max_draws > 0 and r["draws"] > max_draws) or (max_prims > 0 and r["prims"] > max_prims) or (max_ms > 0.0 and r["ms"] > max_ms)

func problems() -> int:
	return rows.filter(_over).size()

## A table, the heaviest stops first.
func report() -> PackedStringArray:
	var sorted := rows.duplicate()
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["ms"] > b["ms"])
	var out := PackedStringArray()
	out.append("fly: %d stops, heaviest first" % rows.size())
	for i in mini(report_top, sorted.size()):
		var r: Dictionary = sorted[i]
		out.append("fly %-18s %6.2f ms %5.0f fps %5d draws %9d prims %6.0f MB%s" % [r["name"], r["ms"], r["fps"], r["draws"], r["prims"], r["vram_mb"], "  OVER BUDGET" if _over(r) else ""])
	return out
