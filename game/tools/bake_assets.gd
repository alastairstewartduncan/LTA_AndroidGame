extends SceneTree
func _init() -> void: call_deferred("go")
func lod(a: Array, flags := 0, nob := false) -> ArrayMesh:
	var st := SurfaceTool.new(); st.create_from_arrays(a)
	return st.commit(null, flags)
func im_lods(surfs: Array) -> ArrayMesh:
	var im := ImporterMesh.new()
	for s in surfs: im.add_surface(Mesh.PRIMITIVE_TRIANGLES, s[0], [], {}, null, s[1], s[2])
	im.generate_lods(25.0, 60.0, [])
	return im.get_mesh()
func go() -> void:
	var src: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute("res://data/cars"); DirAccess.make_dir_recursive_absolute("res://data/people"); DirAccess.make_dir_recursive_absolute("res://data/trees")
	var cj: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(src + "/cars/cars.json"))
	var rd := func(fn: String, n: int) -> Array:
		var f := FileAccess.open(src + "/cars/" + fn + ".bin", FileAccess.READ)
		var a := []; a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = f.get_buffer(n * 12).to_vector3_array(); a[Mesh.ARRAY_NORMAL] = f.get_buffer(n * 12).to_vector3_array()
		var c := f.get_buffer(n * 12).to_vector3_array(); var m := f.get_buffer(n * 12).to_vector3_array()
		var cc := PackedColorArray(); cc.resize(n); var u := PackedVector2Array(); u.resize(n); var c0 := PackedVector2Array(); c0.resize(n)
		for i in n: cc[i] = Color(c[i].x, c[i].y, c[i].z); u[i] = Vector2(m[i].x, m[i].y); c0[i] = Vector2(m[i].z, 0)
		a[Mesh.ARRAY_COLOR] = cc; a[Mesh.ARRAY_TEX_UV2] = u; a[Mesh.ARRAY_TEX_UV] = c0
		var st := SurfaceTool.new(); st.create_from_arrays(a); st.index(); st.optimize_indices_for_cache()
		var o := st.commit_to_arrays(); return [o, "", 0]
	for n in cj.cars:
		var s := []
		for k in ["paint", "trim", "glass"]:
			var q: Array = rd.call("%s_%s" % [n, k], int(cj.cars[n].parts[k])); q[1] = k; s.append(q)
		ResourceSaver.save(im_lods(s), "res://data/cars/%s.res" % n, ResourceSaver.FLAG_COMPRESS)
	for n in cj.wheels:
		var q: Array = rd.call("wheel_" + n, int(cj.wheels[n])); q[1] = "trim"
		ResourceSaver.save(im_lods([q]), "res://data/cars/wheel_%s.res" % n, ResourceSaver.FLAG_COMPRESS)
	DirAccess.copy_absolute(src + "/cars/cars.json", ProjectSettings.globalize_path("res://data/cars.json"))
	var pj: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(src + "/people/people.json"))
	for n in pj.people:
		var nv := int(pj.people[n].nv); var ni := int(pj.people[n].ni)
		var f := FileAccess.open(src + "/people/" + n + ".bin", FileAccess.READ)
		var a := []; a.resize(Mesh.ARRAY_MAX)
		var v := f.get_buffer(nv * 12).to_vector3_array(); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = f.get_buffer(nv * 12).to_vector3_array()
		var cr := f.get_buffer(nv * 16).to_float32_array(); var co := PackedColorArray(); co.resize(nv); var cu := PackedFloat32Array(); cu.resize(nv * 4)
		for i in nv: co[i] = Color(cr[i * 4], cr[i * 4 + 1], cr[i * 4 + 2]); cu[i * 4] = v[i].x; cu[i * 4 + 1] = v[i].y; cu[i * 4 + 2] = v[i].z; cu[i * 4 + 3] = cr[i * 4 + 3]
		a[Mesh.ARRAY_COLOR] = co; a[Mesh.ARRAY_CUSTOM0] = cu
		a[Mesh.ARRAY_BONES] = f.get_buffer(nv * 16).to_int32_array(); a[Mesh.ARRAY_WEIGHTS] = f.get_buffer(nv * 16).to_float32_array(); a[Mesh.ARRAY_INDEX] = f.get_buffer(ni * 12).to_int32_array()
		ResourceSaver.save(im_lods([[a, "p", Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT]]), "res://data/people/%s.res" % n, ResourceSaver.FLAG_COMPRESS)
	DirAccess.copy_absolute(src + "/people/people.json", ProjectSettings.globalize_path("res://data/people.json"))
	var tj: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(src + "/trees/trees.json"))
	for n in tj:
		var a1 := int(tj[n][0]); var b1 := int(tj[n][1]); var f := FileAccess.open(src + "/trees/" + n + ".bin", FileAccess.READ)
		var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = f.get_buffer(a1 * 12).to_vector3_array(); a[Mesh.ARRAY_NORMAL] = f.get_buffer(a1 * 12).to_vector3_array(); a[Mesh.ARRAY_TEX_UV] = f.get_buffer(a1 * 8).to_vector2_array()
		var c := f.get_buffer(a1 * 12).to_vector3_array(); var cc := PackedColorArray(); var u := PackedVector2Array()
		for i in a1: cc.append(Color(c[i].x, c[i].y, c[i].z)); u.append(Vector2(1, 0))
		a[Mesh.ARRAY_COLOR] = cc; a[Mesh.ARRAY_TEX_UV2] = u
		var b := []; b.resize(Mesh.ARRAY_MAX); b[Mesh.ARRAY_VERTEX] = f.get_buffer(b1 * 12).to_vector3_array(); b[Mesh.ARRAY_NORMAL] = f.get_buffer(b1 * 12).to_vector3_array(); b[Mesh.ARRAY_TEX_UV] = f.get_buffer(b1 * 8).to_vector2_array()
		var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)
		ResourceSaver.save(m, "res://data/trees/%s.res" % n, ResourceSaver.FLAG_COMPRESS)
	for p in [["/trees/leaf.png", "leaf"]]:
		var g := Image.load_from_file(src + p[0]); g.generate_mipmaps(); ResourceSaver.save(ImageTexture.create_from_image(g), "res://data/%s.res" % p[1], ResourceSaver.FLAG_COMPRESS)
	print("assets done"); quit()
