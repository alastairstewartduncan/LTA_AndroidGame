extends SceneTree
# People -> res://data/people/<name>.res (near), <name>_far.res (light, for the crowd) and one compressed texture array.
func _init() -> void: call_deferred("go")
func go() -> void:
	var src: String = OS.get_cmdline_user_args()[0] + "/people/"; var pj: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(src + "people.json"))
	for f in DirAccess.get_files_at("res://data/people"): DirAccess.remove_absolute("res://data/people/" + f)
	var fl := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_HALF << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT); var ff: int = Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	for n in pj.people:
		var nv := int(pj.people[n].nv); var ni := int(pj.people[n].ni); var f := FileAccess.open(src + n + ".bin", FileAccess.READ); var a := []; a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = f.get_buffer(nv * 12).to_vector3_array(); a[Mesh.ARRAY_NORMAL] = f.get_buffer(nv * 12).to_vector3_array(); a[Mesh.ARRAY_TANGENT] = f.get_buffer(nv * 16).to_float32_array(); a[Mesh.ARRAY_TEX_UV] = f.get_buffer(nv * 8).to_vector2_array()
		a[Mesh.ARRAY_CUSTOM0] = f.get_buffer(nv * 16).to_float32_array(); var c1 := f.get_buffer(nv * 16).to_float32_array(); var hf := PackedByteArray(); hf.resize(nv * 8); for i in nv * 4: hf.encode_half(i * 2, c1[i])
		a[Mesh.ARRAY_CUSTOM1] = hf; a[Mesh.ARRAY_BONES] = f.get_buffer(nv * 16).to_int32_array(); a[Mesh.ARRAY_WEIGHTS] = f.get_buffer(nv * 16).to_float32_array(); a[Mesh.ARRAY_INDEX] = f.get_buffer(ni * 12).to_int32_array()
		var lf := FileAccess.open(src + n + ".lod", FileAccess.READ); var cnt := []; for k in 4: cnt.append(lf.get_32())
		var L := []; for k in 4: L.append(lf.get_buffer(cnt[k] * 4).to_int32_array())
		var im := ImporterMesh.new(); im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {.0016: L[0]}, null, "p", fl); ResourceSaver.save(im.get_mesh(), "res://data/people/%s.res" % n, ResourceSaver.FLAG_COMPRESS)
		var got: int = L[1].size() / 3; var mp := {}; var o: Array[int] = []; var re := [PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
		for k in 3: for i in L[k + 1]:
			if not mp.has(i): mp[i] = o.size(); o.append(i)
			re[k].append(mp[i])
		var ni2: PackedInt32Array = re[0]
		var b := []; b.resize(Mesh.ARRAY_MAX); var v := PackedVector3Array(); var no := PackedVector3Array(); var uv := PackedVector2Array(); var c0 := PackedFloat32Array(); var bo := PackedInt32Array(); var we := PackedFloat32Array()
		for i in o:
			v.append(a[Mesh.ARRAY_VERTEX][i]); no.append(a[Mesh.ARRAY_NORMAL][i]); uv.append(a[Mesh.ARRAY_TEX_UV][i])
			for k in 4: c0.append(a[Mesh.ARRAY_CUSTOM0][i * 4 + k]); bo.append(a[Mesh.ARRAY_BONES][i * 4 + k]); we.append(a[Mesh.ARRAY_WEIGHTS][i * 4 + k])
		b[Mesh.ARRAY_VERTEX] = v; b[Mesh.ARRAY_NORMAL] = no; b[Mesh.ARRAY_TEX_UV] = uv; b[Mesh.ARRAY_CUSTOM0] = c0; b[Mesh.ARRAY_BONES] = bo; b[Mesh.ARRAY_WEIGHTS] = we; b[Mesh.ARRAY_INDEX] = ni2
		var i2 := ImporterMesh.new(); i2.add_surface(Mesh.PRIMITIVE_TRIANGLES, b, [], {.005: re[1], .016: re[2]}, null, "p", ff); ResourceSaver.save(i2.get_mesh(), "res://data/people/%s_far.res" % n, ResourceSaver.FLAG_COMPRESS); print(n, " near ", ni, " far ", got, " tris ", o.size(), " verts")
	var ims: Array[Image] = []
	for i in int(pj.layers): var g := Image.load_from_file(src + "atlas/%02d.png" % i); g.convert(Image.FORMAT_RGBA8); g.generate_mipmaps(); g.compress(Image.COMPRESS_ETC2, Image.COMPRESS_SOURCE_GENERIC); ims.append(g)
	var r := Resource.new(); r.set_meta("imgs", ims); ResourceSaver.save(r, "res://data/people/atlas.res", ResourceSaver.FLAG_COMPRESS)
	DirAccess.copy_absolute(src + "people.json", ProjectSettings.globalize_path("res://data/people.json")); quit()
