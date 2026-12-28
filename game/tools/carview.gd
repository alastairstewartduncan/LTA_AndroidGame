extends SceneTree
# Quick studio for looking at the cars: godot --path . -s tools/carview.gd -- <src> <out.png> kind,kind [view]
func _init() -> void: call_deferred("go")
func go() -> void:
	var a := OS.get_cmdline_user_args(); var src: String = a[0]; var ks := a[2].split(","); var vw := a[3] if a.size() > 3 else "f"
	var root3 := Node3D.new(); root.add_child(root3); root.size = Vector2i(1600, 900); root.msaa_3d = Viewport.MSAA_4X
	var cj: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(src + "/cars/cars.json"))
	var env := Environment.new(); var sky := Sky.new(); var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/sky.gdshader"); sky.sky_material = sm; env.background_mode = Environment.BG_SKY; env.sky = sky; env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.ambient_light_sky_contribution = .38; env.ambient_light_color = Color(.6, .585, .56); env.ambient_light_energy = .95; env.tonemap_mode = Environment.TONE_MAPPER_ACES; env.tonemap_white = 6.0; env.adjustment_enabled = true; env.adjustment_contrast = 1.09; env.adjustment_saturation = 1.14
	var we := WorldEnvironment.new(); we.environment = env; root3.add_child(we); var sun := DirectionalLight3D.new(); sun.light_energy = 2.0; sun.light_color = Color(1, .95, .87); sun.shadow_enabled = true; root3.add_child(sun); sun.look_at_from_position(Vector3(-6, 9, -8), Vector3.ZERO); sm.set_shader_parameter("sun_dir", Vector3(-6, 9, -8).normalized())
	RenderingServer.global_shader_parameter_set("wet", 0.0); RenderingServer.global_shader_parameter_set("night", 0.0)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(120, 120); g.mesh = pm; var gm := StandardMaterial3D.new(); gm.albedo_color = Color(.16, .16, .165); gm.roughness = .9; g.material_override = gm; root3.add_child(g)
	var bk := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(60, 7, .3); bk.mesh = bm; var bmt := StandardMaterial3D.new(); bmt.albedo_color = Color(.55, .52, .46); bk.material_override = bmt; bk.position = Vector3(0, 3.5, 14); root3.add_child(bk)
	var mats := {}; for n in ["paint", "trim", "glass"]: var m := ShaderMaterial.new(); m.shader = load("res://shaders/%s.gdshader" % n); mats[n] = m
	var cols := [Color(.02, .05, .20), Color(.80, .80, .80), Color(.55, .03, .03), Color(.35, .37, .40), Color(.02, .16, .08), Color(.03, .03, .035), Color(.75, .35, .02), Color(.05, .25, .42)]
	for i in ks.size():
		var k: String = ks[i]; var inf: Dictionary = cj.cars[k]; var n := Node3D.new(); root3.add_child(n)
		for s in ["paint", "trim", "glass"]:
			if inf.parts.has(s): var o := MeshInstance3D.new(); o.mesh = rd(src + "/cars/%s_%s.bin" % [k, s], int(inf.parts[s])); o.material_override = mats[s]; n.add_child(o); if s == "paint": o.set_instance_shader_parameter("paint", cols[i % 8] if not k in ["campervan", "motorhome", "caravan", "van"] else Color(.8, .8, .78)); o.set_instance_shader_parameter("metal", .6 if not k in ["campervan", "motorhome", "caravan", "van"] else .1)
		for w in 4:
			var z: float = inf.fa if w < 2 else inf.ra; var o := MeshInstance3D.new(); o.mesh = rd(src + "/cars/wheel_%s.bin" % inf.wheel, int(cj.wheels[inf.wheel])); o.material_override = mats.trim; n.add_child(o); var sc: float = inf.R / .33; o.scale = Vector3(inf.tw / .22, sc, sc); o.position = Vector3((1 if w % 2 == 0 else -1) * inf.track, inf.R, z); if w % 2 == 1: o.rotation.y = PI
		var cx := i % 4; n.position = Vector3((cx - (mini(ks.size(), 4) - 1) / 2.0) * 3.5, 0, (i / 4) * 7.0); n.rotation.y = {"f": .55, "r": PI + .55, "s": PI / 2, "c": .5}[vw]
	var cam := Camera3D.new(); cam.fov = 30; root3.add_child(cam); cam.current = true
	if vw == "c": cam.look_at_from_position(Vector3(-1.2, 1.15, -5.2), Vector3(0, .62, -.6))
	else: cam.look_at_from_position(Vector3(0, 2.6, -10.5 if ks.size() < 4 else -14.0), Vector3(0, .5 if ks.size() < 5 else 1.0, 0))
	for i in 8: await process_frame
	await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png(a[1]); quit()
func rd(fn: String, n: int) -> ArrayMesh:
	var f := FileAccess.open(fn, FileAccess.READ); var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = f.get_buffer(n * 12).to_vector3_array(); a[Mesh.ARRAY_NORMAL] = f.get_buffer(n * 12).to_vector3_array()
	var c := f.get_buffer(n * 12).to_vector3_array(); var m := f.get_buffer(n * 12).to_vector3_array(); var cc := PackedColorArray(); cc.resize(n); var u := PackedVector2Array(); u.resize(n); var c0 := PackedVector2Array(); c0.resize(n)
	for i in n: cc[i] = Color(c[i].x, c[i].y, c[i].z); u[i] = Vector2(m[i].x, m[i].y); c0[i] = Vector2(m[i].z, 0)
	a[Mesh.ARRAY_COLOR] = cc; a[Mesh.ARRAY_TEX_UV2] = u; a[Mesh.ARRAY_TEX_UV] = c0; var o := ArrayMesh.new(); o.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return o
