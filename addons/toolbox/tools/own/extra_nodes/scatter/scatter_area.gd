@tool
class_name ScatterArea
extends Node3D
## A scatter arena: fills its rectangle (or ellipse) with `density` items per square metre, drawn from `models`, and draws all of them with
## MultiMeshInstance3D, one per model part per 16 m cell, so thousands of tufts cost a handful of draw calls and are culled by distance and by cell.
##
## Where the items stand (`ground`):
##   FLOOR    a ray from above finds the floor; a spot with no up-facing floor (a wall, a gap, a void) is dropped. Needs collision under the arena.
##   SURFACE  a ray along the arena's own down direction; any surface counts and the items lean along its normal, so turn the arena to cover
##            a wall, a ceiling, a cave roof or a slope (`align_to_normal` sets how much they lean). Needs collision.
##   PLANE    no ray, nothing needed underneath: items stand on the arena's own plane (move the node in height to place it). For floating
##            gardens, sky islands, a ceiling you do not want to collide, ground that is not built yet, or a mesh that has no collision.
##
## Arenas nest: a ScatterArea child is an arena inside an arena - tufts of grass in a lawn, a thicket in a meadow. A child without `models` draws
## from its parent's. With `replace_parent` the parent leaves the child's footprint empty, so the child is the whole look of that patch;
## without it the child adds on top (density adds up).
##
## Wind is optional: if `wind_script` points at a script with `static func lift(material, flat, stiffness, height_ref) -> Material`
## (the project's scripts/plant.gd), every material goes through it. Without the file the models keep their own materials.

enum Ground { FLOOR, SURFACE, PLANE }

@export_enum("Rect", "Ellipse") var shape := 0

@export var size := Vector2(10, 10)                 # x and z extent in metres

@export var ground: Ground = Ground.FLOOR

@export var density := 1.0                          # items per square metre (clumped items count too)
@export var models: PackedStringArray = []   # res:// paths
@export var scale_range := Vector2(0.8, 1.2)
@export var tilt := 0.0                             # random lean in degrees, on top of the surface lean
@export var clump_size := 0                         # >0: items come in groups of up to this many round a centre
@export var clump_radius := 0.8
@export var seed := 1
@export var replace_parent := false
@export var wind := true
@export var wind_script := "res://scripts/plant.gd"
@export var flat := false                           # untextured models: flat colour and glow (passed to the wind script)
@export var stiffness := 1.0
@export var cast_shadows := false
@export var cull := 70.0                            # metres; a cell farther than this is not drawn
@export_group("Ground rays")
@export var reach_up := 1.0                         # the ray starts this far above (against the ground direction) the arena plane
@export var reach_down := 2.5                       # and goes this far below it
@export_range(0.0, 1.0) var min_up := 0.7           # FLOOR: the least normal.y that counts as floor (0.7 is about 45 degrees)
@export_range(0.0, 1.0) var align_to_normal := 1.0  # SURFACE: 0 stands upright in the arena's up, 1 follows the surface
@export_flags_3d_physics var collision_mask := 0xFFFFFFFF
@export_group("")
@export var height_jitter := 0.0                    # PLANE: items are lifted by a random 0..this
@export var keep_transforms := false
@export var max_items := 6000                       # a safety cap per arena
@export var build_in_editor := false                # draw the arena in the editor too (rays need the physics to be running; PLANE always works)

## Items drawn by the last build (this arena only, not its children).
var items := 0
## With `keep_transforms`: where each item stands, in arena space (for gameplay, and for tests: the headless renderer keeps no MultiMesh data).
var transforms: Array[Transform3D] = []

const CELL := 16.0
static var _parts := {}                             # path -> [{mesh, xf}]

func _ready() -> void:
	if Engine.is_editor_hint() and not build_in_editor:
		return
	if ground != Ground.PLANE:
		for _i in 3:
			await get_tree().physics_frame
	build()

## Draws (again) the arena's items. Call after changing a property from code; the old items are freed first.
func build() -> void:
	for c in get_children():
		if c is MultiMeshInstance3D:
			c.free()
	items = 0
	transforms.clear()
	_build()

func contains(gp: Vector3) -> bool:
	return _inside_local(global_transform.affine_inverse() * gp)

func _models() -> PackedStringArray:
	var n: Node = self
	while n is ScatterArea:
		if not (n as ScatterArea).models.is_empty():
			return (n as ScatterArea).models
		n = n.get_parent()
	return PackedStringArray()

func _holes() -> Array:
	var out := []
	for c in find_children("*", "Node3D", true, false):
		if c is ScatterArea and c.replace_parent:
			out.append(c)
	return out

func _lift_script() -> Object:
	if wind and wind_script != "" and ResourceLoader.exists(wind_script):
		return load(wind_script)
	return null

## [{mesh: Mesh, xf: Transform3D (part in the model)}] for one model. Meshes are duplicated once so a material can be set per surface.
func _load_parts(path: String) -> Array:
	var key := path + "|" + str(wind) + str(flat) + str(stiffness)
	if _parts.has(key):
		return _parts[key]
	var res := load(path)
	var out := []
	if res is PackedScene:
		var root: Node = (res as PackedScene).instantiate()
		var ext := Vector3.ZERO
		var found := []
		var meshes: Array = root.find_children("*", "MeshInstance3D", true, false)
		if root is MeshInstance3D:
			meshes.push_front(root)           # a model that is a single mesh: the root itself
		for mi in meshes:
			var m := mi as MeshInstance3D
			if m.mesh == null:
				continue
			var xf := Transform3D.IDENTITY
			var n: Node = m
			while n != null and n != root:
				if n is Node3D:
					xf = (n as Node3D).transform * xf
				n = n.get_parent()
			var bb: AABB = xf * m.mesh.get_aabb()
			ext = ext.max(bb.size)
			found.append([m, xf])
		var href := clampf(maxf(ext.y, ext.x * 0.6), 0.15, 1.5)
		var lifter := _lift_script()
		for f in found:
			var m: MeshInstance3D = f[0]
			var mesh := m.mesh.duplicate() as Mesh
			for s in mesh.get_surface_count():
				var mat: Material = m.get_surface_override_material(s)
				if mat == null:
					mat = mesh.surface_get_material(s)
				if lifter != null:
					mat = lifter.lift(mat, flat, stiffness, href)
				mesh.surface_set_material(s, mat)
			out.append({"mesh": mesh, "xf": f[1]})
		root.free()
	_parts[key] = out
	return out

## Where an item at arena-local `lp` stands: {ok, pos (arena local), up (arena local unit vector)}.
func _place(lp: Vector3, rng: RandomNumberGenerator, space: PhysicsDirectSpaceState3D) -> Dictionary:
	if ground == Ground.PLANE:
		return {"ok": true, "pos": lp + Vector3(0, rng.randf() * height_jitter, 0), "up": Vector3.UP}
	var gp := global_transform * lp
	var down := Vector3.DOWN if ground == Ground.FLOOR else (-global_transform.basis.y).normalized()
	var from := gp - down * reach_up
	var q := PhysicsRayQueryParameters3D.create(from, from + down * (reach_up + reach_down), collision_mask)
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return {"ok": false}
	var n: Vector3 = hit.normal
	if ground == Ground.FLOOR:
		if n.y < min_up:
			return {"ok": false}
		return {"ok": true, "pos": global_transform.affine_inverse() * (hit.position - n * 0.02), "up": Vector3.UP}
	var up_local: Vector3 = (global_transform.basis.inverse() * n).normalized()
	up_local = Vector3.UP.slerp(up_local, align_to_normal).normalized()
	return {"ok": true, "pos": global_transform.affine_inverse() * (hit.position - n * 0.02), "up": up_local}

func _build() -> void:
	var mods := _models()
	if mods.is_empty() or density <= 0.0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var space := get_world_3d().direct_space_state if ground != Ground.PLANE else null
	var mine := _holes()
	var area := size.x * size.y * (1.0 if shape == 0 else PI * 0.25)
	var want := mini(int(area * density), max_items)
	var per := {}                                       # Vector3i(model index, cell x, cell z) -> Array[Transform3D]
	var made := 0
	var guard := want * 8
	var centre := Vector3.ZERO
	var left := 0
	while made < want and guard > 0:
		guard -= 1
		var lp: Vector3
		if clump_size > 0 and left <= 0:
			centre = _draw(rng)
			left = rng.randi_range(max(1, clump_size / 2), clump_size)
		if clump_size > 0:
			lp = centre + Vector3(rng.randfn(0.0, clump_radius * 0.5), 0, rng.randfn(0.0, clump_radius * 0.5))
			left -= 1
		else:
			lp = _draw(rng)
		if not _inside_local(lp):
			continue
		var gp := global_transform * lp
		var skip := false
		for h in mine:
			if h.contains(gp):
				skip = true
				break
		if skip:
			continue
		var p := _place(lp, rng, space)
		if not p["ok"]:
			continue
		var mi := rng.randi() % mods.size()
		var s := rng.randf_range(scale_range.x, scale_range.y)
		var up: Vector3 = p["up"]
		var b := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, rng.randf() * TAU)
		if tilt > 0.0:
			b = Basis(Vector3(rng.randf() - 0.5, 0, rng.randf() - 0.5).normalized(), deg_to_rad(rng.randf() * tilt)) * b
		b = b.scaled(Vector3.ONE * s)
		var pos: Vector3 = p["pos"]
		var key := Vector3i(mi, int(floor(pos.x / CELL)), int(floor(pos.z / CELL)))
		if not per.has(key):
			per[key] = []
		per[key].append(Transform3D(b, pos))
		if keep_transforms:
			transforms.append(Transform3D(b, pos))
		made += 1
	items = made
	for key in per:
		var xs: Array = per[key]
		for part in _load_parts(mods[key.x]):
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = part["mesh"]
			mm.instance_count = xs.size()
			for i in xs.size():
				mm.set_instance_transform(i, xs[i] * part["xf"])
			var inst := MultiMeshInstance3D.new()
			inst.multimesh = mm
			inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			inst.visibility_range_end = cull
			inst.visibility_range_end_margin = 6.0
			inst.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			add_child(inst)

func _draw(rng: RandomNumberGenerator) -> Vector3:
	if shape == 0:
		return Vector3(rng.randf_range(-size.x * 0.5, size.x * 0.5), 0, rng.randf_range(-size.y * 0.5, size.y * 0.5))
	var a := rng.randf() * TAU
	var r := sqrt(rng.randf())
	return Vector3(cos(a) * r * size.x * 0.5, 0, sin(a) * r * size.y * 0.5)

func _inside_local(l: Vector3) -> bool:
	if shape == 0:
		return absf(l.x) <= size.x * 0.5 and absf(l.z) <= size.y * 0.5
	return (l.x * l.x) / (size.x * size.x * 0.25) + (l.z * l.z) / (size.y * size.y * 0.25) <= 1.0
