@tool
class_name VatBaker
extends RefCounted
## Bakes vertex animation textures for the Mat VatLayer. No Blender needed: describe the motion as a function, or sample the
## blend shapes (morph targets) a glTF came with.
##
##   var r := VatBaker.bake_function(mesh, 0, 48, func(p, n, t, i): return Vector3(0, sin(p.x * 3.0 + t * TAU) * 0.1, 0))
##   layer.position_texture = r.position; layer.normal_texture = r.normal; layer.frames = r.frames
##   VatBaker.save(r, "res://assets/vat/flag")      # flag_pos.exr and flag_nor.exr, so a build does not bake again
##
## Texture layout: X is the vertex index of the surface's vertex array, Y is the frame. The shader reads it with VERTEX_ID, so
## the mesh must be used as the Godot mesh the bake saw (the same surface, nothing re-indexed in between).

const MAX_WIDTH := 16384

## fn(position: Vector3, normal: Vector3, t: float, index: int) -> Vector3, the offset from the rest pose at t in [0, 1).
## t = frame / frames, so the last frame blends back into the first and the loop has no jump.
static func bake_function(mesh: Mesh, surface: int, frames: int, fn: Callable, with_normals := true) -> Dictionary:
	var arrays := mesh.surface_get_arrays(surface)
	var rest: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var nrm: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
	var offsets: Array[PackedVector3Array] = []
	for f in frames:
		var t := float(f) / float(frames)
		var o := PackedVector3Array()
		o.resize(rest.size())
		for i in rest.size():
			o[i] = fn.call(rest[i], nrm[i] if i < nrm.size() else Vector3.UP, t, i)
		offsets.append(o)
	return _pack(arrays, offsets, with_normals)

## weights[f] is the weight of every blend shape in frame f (same order as the mesh's blend shapes).
## Needs Mesh.BLEND_SHAPE_MODE_NORMALIZED or RELATIVE; the shapes are read as offsets from the base either way.
static func bake_blend_shapes(mesh: ArrayMesh, surface: int, weights: Array, with_normals := true) -> Dictionary:
	var arrays := mesh.surface_get_arrays(surface)
	var rest: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var shapes := mesh.surface_get_blend_shape_arrays(surface)
	var relative := mesh.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_RELATIVE
	var offsets: Array[PackedVector3Array] = []
	for f in weights.size():
		var w: PackedFloat32Array = weights[f]
		var o := PackedVector3Array()
		o.resize(rest.size())
		for s in mini(shapes.size(), w.size()):
			var sv: PackedVector3Array = shapes[s][Mesh.ARRAY_VERTEX]
			for i in rest.size():
				o[i] += (sv[i] if relative else sv[i] - rest[i]) * w[s]
		offsets.append(o)
	return _pack(arrays, offsets, with_normals)

static func _pack(arrays: Array, offsets: Array[PackedVector3Array], with_normals: bool) -> Dictionary:
	var rest: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var n := rest.size()
	if n > MAX_WIDTH:
		push_error("VatBaker: %d vertices, a texture row holds %d. Split the mesh." % [n, MAX_WIDTH])
		return {}
	var frames := offsets.size()
	var pos := Image.create(n, frames, false, Image.FORMAT_RGBF)
	var nor: Image = Image.create(n, frames, false, Image.FORMAT_RGBF) if with_normals else null
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	for f in frames:
		var o := offsets[f]
		for i in n:
			pos.set_pixel(i, f, Color(o[i].x, o[i].y, o[i].z))
		if with_normals:
			var moved := PackedVector3Array()
			moved.resize(n)
			for i in n:
				moved[i] = rest[i] + o[i]
			var nn := _normals(moved, indices)
			for i in n:
				var v := nn[i] * 0.5 + Vector3(0.5, 0.5, 0.5)
				nor.set_pixel(i, f, Color(v.x, v.y, v.z))
	return {
		"position": ImageTexture.create_from_image(pos),
		"normal": ImageTexture.create_from_image(nor) if with_normals else null,
		"position_image": pos, "normal_image": nor,
		"frames": frames, "vertex_count": n,
	}

## Smooth normals of the displaced mesh: area weighted face normals summed per vertex.
static func _normals(v: PackedVector3Array, idx: PackedInt32Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(v.size())
	var tri := idx.size() / 3 if idx.size() > 0 else v.size() / 3
	for t in tri:
		var a := idx[t * 3] if idx.size() > 0 else t * 3
		var b := idx[t * 3 + 1] if idx.size() > 0 else t * 3 + 1
		var c := idx[t * 3 + 2] if idx.size() > 0 else t * 3 + 2
		var fn := (v[b] - v[a]).cross(v[c] - v[a])   # length = 2 x area, so a bigger face weighs more
		out[a] += fn
		out[b] += fn
		out[c] += fn
	for i in out.size():
		out[i] = out[i].normalized() if out[i].length_squared() > 1e-12 else Vector3.UP
	return out

## Writes <prefix>_pos.exr and <prefix>_nor.exr (32-bit float EXR, imported lossless by Godot).
static func save(result: Dictionary, prefix: String) -> Error:
	if result.is_empty():
		return ERR_INVALID_DATA
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(prefix).get_base_dir())
	var e: Error = (result["position_image"] as Image).save_exr(prefix + "_pos.exr")
	if e == OK and result["normal_image"] != null:
		e = (result["normal_image"] as Image).save_exr(prefix + "_nor.exr")
	return e
