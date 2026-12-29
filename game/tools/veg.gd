extends SceneTree
# Bakes the scanned trees. Run: godot --headless --path game -s tools/veg.gd -- <veg dir>
func _init() -> void:
	var d: String = OS.get_cmdline_user_args()[0] + "/"; var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(d + "veg.json"))
	for k in j:
		var a := int(j[k].n[0]); var b := int(j[k].n[1]); var f := FileAccess.open(d + k + ".bin", FileAccess.READ); var m := ArrayMesh.new(); var x := []; x.resize(Mesh.ARRAY_MAX)
		x[Mesh.ARRAY_VERTEX] = f.get_buffer(a * 12).to_vector3_array(); x[Mesh.ARRAY_NORMAL] = f.get_buffer(a * 12).to_vector3_array(); x[Mesh.ARRAY_TEX_UV] = f.get_buffer(a * 8).to_vector2_array()
		var c3 := f.get_buffer(a * 12).to_vector3_array(); var co := PackedColorArray(); for q in c3: co.append(Color(q.x, q.y, q.z))
		x[Mesh.ARRAY_COLOR] = co; idx(m, x)
		x = []; x.resize(Mesh.ARRAY_MAX); x[Mesh.ARRAY_VERTEX] = f.get_buffer(b * 12).to_vector3_array(); x[Mesh.ARRAY_NORMAL] = f.get_buffer(b * 12).to_vector3_array(); x[Mesh.ARRAY_TEX_UV] = f.get_buffer(b * 8).to_vector2_array(); idx(m, x)
		ResourceSaver.save(m, "res://data/trees/%s.res" % k, ResourceSaver.FLAG_COMPRESS)
	for t in [["veg", true], ["bark", false], ["bark_n", false]] + ([["tuft", true]] if FileAccess.file_exists(d + "tuft.png") else []):
		var g := Image.load_from_file(d + t[0] + ".png"); g.convert(Image.FORMAT_RGBA8 if t[1] else Image.FORMAT_RGB8); g.generate_mipmaps(); g.compress(Image.COMPRESS_ETC2, Image.COMPRESS_SOURCE_GENERIC); ResourceSaver.save(ImageTexture.create_from_image(g), "res://data/trees/%s.res" % t[0], ResourceSaver.FLAG_COMPRESS)
	var o := {}; for k in j: o[k] = [j[k].H, j[k].w, j[k].u]
	var w := FileAccess.open("res://data/trees/far.json", FileAccess.WRITE); w.store_string(JSON.stringify(o)); w.close(); print("veg done"); quit()
func idx(m: ArrayMesh, x: Array) -> void: var s := SurfaceTool.new(); s.create_from_arrays(x); s.index(); s.optimize_indices_for_cache(); s.commit(m)
