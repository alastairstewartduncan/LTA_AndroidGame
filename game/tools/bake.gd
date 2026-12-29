extends SceneTree
# Converts the Python bake into compressed Godot resources. Run: godot --path game -s tools/bake.gd -- <dl dir>
func _init() -> void:
	call_deferred("go")
func go() -> void:
	var src: String = OS.get_cmdline_user_args()[0]
	var what: String = OS.get_cmdline_user_args()[1] if OS.get_cmdline_user_args().size() > 1 else "all"
	DirAccess.make_dir_recursive_absolute("res://data/w")
	if what in ["all", "tex"]:
		var lay: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://../tools/layers.json"))
		for pre in ["a", "n"]:
			var im: Array[Image] = []
			for i in lay.layers.size():
				var g := Image.load_from_file("%s/tex/%s%02d.png" % [src, pre, i])
				g.convert(Image.FORMAT_RGB8 if pre == "a" else Image.FORMAT_RGBA8)
				g.generate_mipmaps()
				g.compress(Image.COMPRESS_ETC2, Image.COMPRESS_SOURCE_GENERIC)
				im.append(g)
			var r := Resource.new(); r.set_meta("imgs", im)
			ResourceSaver.save(r, "res://data/%s.res" % ("alb" if pre == "a" else "nra"), ResourceSaver.FLAG_COMPRESS)
			print("tex ", pre, " ", im[0].get_format())
	for set_ in ["world", "gw"]:
		if not what in ["all", set_]: continue
		var gr: bool = set_ == "gw"; var into: String = "res://data/gw" if gr else "res://data/w"; DirAccess.make_dir_recursive_absolute(into)
		var w: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(src + "/" + set_ + "/world.json"))
		for c in w.chunks:
			var f := FileAccess.open("%s/%s/c_%d_%d.bin" % [src, set_, c.x, c.z], FileAccess.READ)
			var ms := {}; var uvm := {}
			for s in c.s:
				var n := int(s[1])
				var p := f.get_buffer(n * 12).to_vector3_array()
				var no := f.get_buffer(n * 12).to_vector3_array()
				var uv := f.get_buffer(n * 8).to_vector2_array()
				var u2 := f.get_buffer(n * 8).to_vector2_array()
				var co := f.get_buffer(n * 16).to_color_array()
				var st := SurfaceTool.new()
				var a := []; a.resize(Mesh.ARRAY_MAX)
				a[Mesh.ARRAY_VERTEX] = p; a[Mesh.ARRAY_NORMAL] = no; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_TEX_UV2] = u2; a[Mesh.ARRAY_COLOR] = co
				st.create_from_arrays(a)
				ms[s[0]] = st; uvm[s[0]] = uv
			var out := {}
			if ms.has("ground2"):
				var tmp: ArrayMesh = ms.ground2.commit()
				ms.ground.append_from(tmp, 0, Transform3D())
			if ms.has("shell"):
				pass
			for k in ["ground", "shell", "detail", "fine"]:
				if ms.has(k):
					ms[k].index(); ms[k].optimize_indices_for_cache()
					var mu := 0.0; for q in uvm.get(k, []): mu = maxf(mu, maxf(absf(q.x), absf(q.y)))
					out[k] = ms[k].commit(null, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES if k != "ground" and mu < 64.0 else 0)
			var sh := ConcavePolygonShape3D.new()
			sh.set_faces(f.get_buffer(int(c.col) * 12).to_vector3_array())
			var r := Resource.new()
			for k in out: r.set_meta(k, out[k])
			r.set_meta("shape", sh)
			ResourceSaver.save(r, "%s/%d_%d.res" % [into, c.x, c.z], ResourceSaver.FLAG_COMPRESS)
		if gr:
			var fg := FileAccess.open("res://data/gw/world.json", FileAccess.WRITE); w.chunks = w.chunks.map(func(c): return [c.x, c.z]); fg.store_string(JSON.stringify(w))
			for q in ["roads.json", "height.bin", "ground.bin", "far.bin", "cells.json", "map.png"]: DirAccess.copy_absolute(src + "/gw/" + q, ProjectSettings.globalize_path("res://data/gw/" + q))
			print("grimsargh done"); continue
		var fo := FileAccess.open("res://data/world.json", FileAccess.WRITE)
		fo.store_string(JSON.stringify({"chunk": w.chunk, "chunks": w.chunks.map(func(c): return [c.x, c.z]), "props": w.props, "water": w.water}))
		DirAccess.copy_absolute(src + "/world/roads.json", ProjectSettings.globalize_path("res://data/roads.json"))
		DirAccess.copy_absolute(src + "/world/height.bin", ProjectSettings.globalize_path("res://data/height.bin"))
		DirAccess.copy_absolute(src + "/world/ground.bin", ProjectSettings.globalize_path("res://data/ground.bin"))
		DirAccess.copy_absolute(src + "/world/map.png", ProjectSettings.globalize_path("res://data/map.png"))
		print("world done")
	quit()
