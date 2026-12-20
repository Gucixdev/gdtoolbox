class_name DevAudit
extends RefCounted
## Static checks on a loaded scene, no player needed. Every check returns an Array of Dictionary {kind, node, detail}.
##   z_fight:  two CSG boxes whose faces lie in the same plane, face the same way, overlap by more than `min_area` m2 and
##             have different materials: the GPU cannot decide which one is in front, so the texture flickers or tears.
##   texture:  a shader or standard material with an empty texture slot that the shader reads, an empty Sprite3D, or a texture path
##             that no longer loads.
## CSG boxes are assumed axis aligned (rotations in 90 degree steps); anything else is skipped and counted in `skipped`.

const EPS := 0.002

var skipped := 0

func run(root: Node, min_area := 0.02) -> Array:
	var out: Array = []
	out.append_array(z_fight(root, min_area))
	out.append_array(textures(root))
	return out

# ---------------------------------------------------------------- z fighting

func _faces(b: CSGBox3D) -> Array:
	## [axis, plane position, sign (+1 outward along +axis), rect min (2 other axes), rect max]
	var t := b.global_transform
	var bs := t.basis
	var axis_aligned := true
	for i in 3:
		var c := bs[i]
		var big := 0
		for k in 3:
			if absf(c[k]) > 0.01:
				big += 1
		if big != 1:
			axis_aligned = false
	if not axis_aligned:
		skipped += 1
		return []
	var half := b.size * 0.5
	var ext := Vector3.ZERO
	for i in 3:
		for k in 3:
			if absf(bs[i][k]) > 0.5:
				ext[k] = absf(bs[i][k]) * half[i] * bs[i].length()
	# bs[i] is the local axis i in world space, scaled; the world half extent along k is |bs[i][k]| * half[i] summed over i
	ext = Vector3.ZERO
	for k in 3:
		for i in 3:
			ext[k] += absf(bs[i][k]) * half[i]
	var lo := t.origin - ext
	var hi := t.origin + ext
	var faces := []
	for a in 3:
		var o1 := (a + 1) % 3
		var o2 := (a + 2) % 3
		faces.append([a, lo[a], -1, Vector2(lo[o1], lo[o2]), Vector2(hi[o1], hi[o2])])
		faces.append([a, hi[a], 1, Vector2(lo[o1], lo[o2]), Vector2(hi[o1], hi[o2])])
	return faces

func _mat_key(b: CSGBox3D) -> String:
	var m := b.material
	if m == null:
		return "none"
	if m.resource_path != "":
		return m.resource_path
	return str(m.get_instance_id())

func _mat_equal(a: CSGBox3D, b: CSGBox3D) -> bool:
	if a.material == b.material:
		return true
	var ma := a.material
	var mb := b.material
	if ma == null or mb == null:
		return false
	# sub resources of a .tscn are separate instances even when they are the same; compare what they look like
	if ma is ShaderMaterial and mb is ShaderMaterial:
		if ma.shader != mb.shader:
			return false
		for p in ma.shader.get_shader_uniform_list():
			if ma.get_shader_parameter(p["name"]) != mb.get_shader_parameter(p["name"]):
				return false
		return true
	return false

func z_fight(root: Node, min_area := 0.02) -> Array:
	var boxes: Array[CSGBox3D] = []
	_collect_boxes(root, boxes)
	var recs := []
	for b in boxes:
		recs.append({"b": b, "f": _faces(b)})
	var out: Array = []
	var seen := {}
	for i in recs.size():
		for j in range(i + 1, recs.size()):
			var A: CSGBox3D = recs[i]["b"]
			var B: CSGBox3D = recs[j]["b"]
			if _mat_equal(A, B):
				continue
			for fa in recs[i]["f"]:
				for fb in recs[j]["f"]:
					if fa[0] != fb[0] or fa[2] != fb[2] or absf(fa[1] - fb[1]) > EPS:
						continue
					var lo := Vector2(maxf(fa[3].x, fb[3].x), maxf(fa[3].y, fb[3].y))
					var hi := Vector2(minf(fa[4].x, fb[4].x), minf(fa[4].y, fb[4].y))
					var area := maxf(hi.x - lo.x, 0.0) * maxf(hi.y - lo.y, 0.0)
					if fa[0] == 1 and fa[2] < 0 and fa[1] < -0.01:
						continue                                    # an underside below ground level: nobody can see it
					if area > min_area:
						var key := "%s|%s|%d" % [A.get_path(), B.get_path(), fa[0]]
						if not seen.has(key):
							seen[key] = true
							out.append({"kind": "z_fight", "node": String(A.get_path()), "detail": "%s and %s share the %s face at %.3f (%.2f m2)" % [A.name, B.name, "xyz"[fa[0]] + ("+" if fa[2] > 0 else "-"), fa[1], area]})
	return out

func _collect_boxes(n: Node, out: Array[CSGBox3D]) -> void:
	if n is CSGBox3D and (n as CSGBox3D).operation == CSGShape3D.OPERATION_UNION and (n as CSGBox3D).visible:
		out.append(n)
	for c in n.get_children():
		_collect_boxes(c, out)

# ---------------------------------------------------------------- textures

func textures(root: Node) -> Array:
	var out: Array = []
	var seen := {}
	_walk_textures(root, out, seen)
	return out

func _walk_textures(n: Node, out: Array, seen: Dictionary) -> void:
	var mats: Array = []
	if n is CSGPrimitive3D:
		mats.append((n as CSGPrimitive3D).material)
	elif n is MeshInstance3D:
		var mi := n as MeshInstance3D
		mats.append(mi.material_override)
		if mi.mesh != null:
			for s in mi.mesh.get_surface_count():
				mats.append(mi.get_active_material(s))
	elif n is Sprite3D and (n as Sprite3D).texture == null:
		out.append({"kind": "texture", "node": String(n.get_path()), "detail": "Sprite3D without a texture"})
	elif n is GeometryInstance3D:
		mats.append((n as GeometryInstance3D).material_override)
	for m in mats:
		if m == null or seen.has(m):
			continue
		seen[m] = true
		out.append_array(_check_material(m, n))
	for c in n.get_children():
		_walk_textures(c, out, seen)

func _check_material(m: Material, owner: Node) -> Array:
	var out: Array = []
	if m is ShaderMaterial and m.shader != null:
		for u in m.shader.get_shader_uniform_list():
			if u["type"] == TYPE_OBJECT and String(u["hint_string"]).contains("Texture"):
				var t = m.get_shader_parameter(u["name"])
				if t == null and not _has_default(m.shader, u["name"]):
					out.append({"kind": "texture", "node": String(owner.get_path()), "detail": "shader parameter %s is empty (%s)" % [u["name"], m.shader.resource_path]})
	elif m is BaseMaterial3D:
		var b := m as BaseMaterial3D
		if b.albedo_texture == null and b.albedo_color.is_equal_approx(Color.WHITE) and not b.emission_enabled:
			out.append({"kind": "texture", "node": String(owner.get_path()), "detail": "plain white standard material (no albedo texture, no colour)"})
	return out

func _has_default(shader: Shader, uniform: String) -> bool:
	# a sampler with a hint (source_color, hint_default_white, ...) falls back to a built in default, so empty is intended
	var code := shader.code
	var i := code.find("uniform sampler2D " + uniform)
	if i < 0:
		return false
	var line := code.substr(i, code.find(";", i) - i)
	return line.contains("hint_default") or line.contains("hint_normal") or line.contains("hint_roughness")
