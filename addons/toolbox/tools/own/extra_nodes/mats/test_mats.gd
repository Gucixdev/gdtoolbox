extends SceneTree
## godot --headless --path . --script addons/toolbox/tools/own/extra_nodes/mats/test_mats.gd
## Checks what needs no renderer: the VAT bake (layout, offsets, loop closes, normals unit length) and the spring driven parameters.

var fails := 0

func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL ", what)

func _init() -> void:
	var pm := PlaneMesh.new()
	pm.subdivide_width = 15
	pm.subdivide_depth = 15
	var arrays := pm.surface_get_arrays(0)
	var verts: int = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var r := VatBaker.bake_function(pm, 0, 24, func(p: Vector3, _n: Vector3, t: float, _i: int) -> Vector3:
		return Vector3(0, 0.2 * sin(p.x * 4.0 + t * TAU), 0))
	check(not r.is_empty(), "bake returned data")
	check(r["frames"] == 24 and r["vertex_count"] == verts, "frames and vertex count")
	var img: Image = r["position_image"]
	check(img.get_width() == verts and img.get_height() == 24, "texture is vertices x frames")
	# a texel is the offset of that vertex in that frame
	var p0: Vector3 = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)[5]
	var want := 0.2 * sin(p0.x * 4.0 + (3.0 / 24.0) * TAU)
	check(absf(img.get_pixel(5, 3).g - want) < 1e-4, "offset of vertex 5 in frame 3")
	# the loop closes: frame 0 follows the last frame with a step as small as any other
	var step_last := absf(img.get_pixel(5, 23).g - img.get_pixel(5, 0).g)
	var step_mid := absf(img.get_pixel(5, 11).g - img.get_pixel(5, 12).g)
	check(step_last < 0.2 * 0.6 and absf(step_last - step_mid) < 0.2 * 0.5, "the loop has no jump")
	var nor: Image = r["normal_image"]
	var worst := 0.0
	for i in verts:
		var c := nor.get_pixel(i, 7)
		var n := Vector3(c.r, c.g, c.b) * 2.0 - Vector3.ONE
		worst = maxf(worst, absf(n.length() - 1.0))
	check(worst < 1e-3, "baked normals are unit length (worst %f)" % worst)
	var flat := VatBaker.bake_function(pm, 0, 2, func(_p, _n, _t, _i): return Vector3.ZERO)
	check((flat["position_image"] as Image).get_pixel(3, 1) == Color(0, 0, 0), "no motion bakes to zeros")
	check(VatBaker.bake_function(_big_mesh(), 0, 1, func(_p, _n, _t, _i): return Vector3.ZERO).is_empty(), "a mesh wider than a texture row is refused")

	# springs on shader parameters
	var host := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = SphereMesh.new()
	host.add_child(mi)
	var m := Mat.new()
	host.add_child(m)
	root.add_child(host)
	m._ready()
	m.targets = [m.get_path_to(mi)]
	var sm := m.get_material()
	sm.set_shader_parameter(&"emission_strength", 0.0)
	m.pulse(&"emission_strength", 8.0, 0.0)
	check(is_equal_approx(float(m._springs[&"emission_strength"].value), 8.0), "pulse starts at the peak")
	var peak := 0.0
	for i in 600:
		m._process(1.0 / 60.0)
		peak = maxf(peak, float(sm.get_shader_parameter(&"emission_strength")))
	check(peak > 4.0, "the pulse is seen in the parameter")
	check(m._springs.is_empty() and is_equal_approx(float(sm.get_shader_parameter(&"emission_strength")), 0.0), "the pulse settles at rest and the spring is dropped")
	m.spring_to(&"albedo_color", Color(1, 0, 0), 8.0, 1.0)
	for i in 300:
		m._process(1.0 / 60.0)
	check((sm.get_shader_parameter(&"albedo_color") as Color).is_equal_approx(Color(1, 0, 0)), "colour spring reaches its target")
	# blue noise: every rank once, and evenly spread (windows of a half-threshold hold a steadier count than random ones would)
	var t0 := Time.get_ticks_msec()
	var bn := BlueNoiseBaker.bake(32, 1)
	var bn_ms := Time.get_ticks_msec() - t0
	var seen := {}   # 8-bit texture: the 1024 ranks land on 256 levels, four pixels each
	for y in 32:
		for x in 32:
			var lv := roundi(bn.get_pixel(x, y).r * 255.0)
			seen[lv] = seen.get(lv, 0) + 1
	var even := seen.size() == 256
	for lv in seen:
		even = even and (lv == 0 or lv == 255 or (seen[lv] >= 3 and seen[lv] <= 5))   # the end levels are half as wide
	var lo := 99; var hi := 0
	for lv in seen:
		lo = mini(lo, seen[lv]); hi = maxi(hi, seen[lv])
	check(even, "blue noise: every one of 256 levels used 3-5 times (%d levels, %d..%d)" % [seen.size(), lo, hi])
	var counts: Array[float] = []
	for wy in 8:
		for wx in 8:
			var c := 0.0
			for y in 4:
				for x in 4:
					c += 1.0 if bn.get_pixel(wx * 4 + x, wy * 4 + y).r < 0.5 else 0.0
			counts.append(c)
	var mean := 0.0
	for c in counts: mean += c
	mean /= counts.size()
	var variance := 0.0
	for c in counts: variance += (c - mean) * (c - mean)
	variance /= counts.size()
	check(variance < 2.0, "blue noise: 4x4 window count variance %.2f is under the random 4.0 (bake %d ms)" % [variance, bn_ms])
	# noise layers and the light layer reach the shader as uniforms
	var nm := Mat.new()
	var nhost := MeshInstance3D.new()
	nhost.mesh = BoxMesh.new()
	nhost.add_child(nm)
	root.add_child(nhost)
	nm._ready()
	var n1 := NoiseLayer.new(); n1.kind = NoiseLayer.Kind.VORONOI_EDGE; n1.scale = 3.0; n1.octaves = 1
	var n2 := NoiseLayer.new(); n2.target = NoiseLayer.Target.BUMP; n2.strength = 0.5
	var n3 := NoiseLayer.new(); n3.enabled = false
	var ll := LightLayer.new(); ll.model = LightLayer.Model.PHONG; ll.shininess = 90.0
	var pl := PBRLayer.new(); pl.mapping_mode = PBRLayer.MappingMode.PLANAR_WORLD; pl.planar_tile_m = 2.5
	nm.layers = [n1, n2, n3, ll, pl]
	var nsm := nm.get_material()
	check(int(nsm.get_shader_parameter(&"noise_count")) == 2, "noise: disabled layers are skipped")
	var na: PackedVector4Array = nsm.get_shader_parameter(&"noise_a")
	check(na.size() == NoiseLayer.MAX_LAYERS and int(na[0].x) == NoiseLayer.Kind.VORONOI_EDGE and is_equal_approx(na[0].y, 3.0), "noise: layer 0 packed")
	var nc: PackedVector4Array = nsm.get_shader_parameter(&"noise_c")
	check(int(nc[1].x) == NoiseLayer.Target.BUMP and is_equal_approx(nc[1].y, 0.5), "noise: layer 1 packed")
	check(int(nsm.get_shader_parameter(&"ls_model")) == 2 and is_equal_approx(float(nsm.get_shader_parameter(&"ls_shininess")), 90.0), "light layer reaches ls_*")
	check(int(nsm.get_shader_parameter(&"mapping_mode")) == 3 and is_equal_approx(float(nsm.get_shader_parameter(&"planar_tile_m")), 2.5), "planar mapping reaches the shader")
	nm.layers = []
	check(int(nsm.get_shader_parameter(&"ls_model")) == 0, "removing the light layer turns it off")
	print("mats check: ", "ok" if fails == 0 else "%d failed" % fails)
	quit(1 if fails else 0)

func _big_mesh() -> ArrayMesh:
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	var v := PackedVector3Array()
	v.resize(VatBaker.MAX_WIDTH + 3)
	arr[Mesh.ARRAY_VERTEX] = v
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_POINTS, arr)
	return m
