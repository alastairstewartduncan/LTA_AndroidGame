extends Node3D
const CH := 200.0
var sun := DirectionalLight3D.new()
var env := Environment.new()
var skym := ShaderMaterial.new()
var we := WorldEnvironment.new()
var chunks := {}
var prog := 0.0
var lamps: Array = []
var lamp_lights: Array[OmniLight3D] = []
var lamp_grid := {}
var parked: Array = []
var wat := 0.0
var rainfx: CPUParticles3D
var cloud := 0.4
var cloud_t := 0.4
var rain_t := 0.0
var wx := 60.0
var lt := 0.0
var sky_t := 0.0
var glowmat: StandardMaterial3D
var headmat: StandardMaterial3D
func setup_env() -> void:
	skym.shader = load("res://shaders/sky.gdshader")
	var sky := Sky.new(); sky.sky_material = skym; sky.radiance_size = Sky.RADIANCE_SIZE_128; sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.background_mode = Environment.BG_SKY; env.sky = sky; env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.ambient_light_sky_contribution = 1.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES; env.tonemap_white = 6.0
	env.glow_enabled = true; env.glow_intensity = 0.5; env.glow_bloom = 0.04; env.glow_hdr_threshold = 1.1; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.fog_enabled = true; env.fog_mode = Environment.FOG_MODE_EXPONENTIAL; env.fog_sky_affect = 0.0; env.fog_aerial_perspective = 0.55; env.fog_density = 0.0006
	env.adjustment_enabled = true; env.adjustment_contrast = 1.09; env.adjustment_saturation = 1.14
	we.environment = env; add_child(we)
	sun.shadow_enabled = true; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS; sun.directional_shadow_max_distance = 110; sun.directional_shadow_split_1 = 0.22; sun.shadow_bias = 0.06; sun.shadow_normal_bias = 1.4; sun.directional_shadow_fade_start = 0.85; sun.light_angular_distance = 0.0
	add_child(sun)
var cl := {}
func edge_walls() -> void: # invisible walls wherever the built country stops, joined into long runs
	for sd in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var al := Vector2i(0, 1) if sd.x != 0 else Vector2i(1, 0)
		for k in cl:
			if cl.has(k + sd) or (cl.has(k - al) and not cl.has(k - al + sd)): continue
			var n := 1; while cl.has(k + al * n) and not cl.has(k + al * n + sd): n += 1
			var b := StaticBody3D.new(); b.collision_layer = 1; b.collision_mask = 0; var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); var L := n * CH
			bs.size = Vector3(20, 1400, L) if sd.x != 0 else Vector3(L, 1400, 20); cs.shape = bs; b.add_child(cs)
			b.position = Vector3(k.x * CH + (CH if sd.x > 0 else 0.0) + sd.x * 6 if sd.x != 0 else k.x * CH + L / 2, 300, k.y * CH + L / 2 if sd.x != 0 else k.y * CH + (CH if sd.y > 0 else 0.0) + sd.y * 6); add_child(b)
func load_world(cb: Callable) -> void:
	var w: Dictionary = G.jload("res://data/world.json")
	var res := []; res.resize(w.chunks.size())
	var tid := WorkerThreadPool.add_group_task(func(i): res[i] = ResourceLoader.load("res://data/w/%d_%d.res" % [w.chunks[i][0], w.chunks[i][1]]), w.chunks.size(), 4)
	while not WorkerThreadPool.is_group_task_completed(tid):
		cb.call(0.10 + 0.5 * WorkerThreadPool.get_group_processed_element_count(tid) / w.chunks.size()); await get_tree().process_frame
	WorkerThreadPool.wait_for_group_task_completion(tid)
	var n := 0
	for c in w.chunks:
		var r: Resource = res[n]; var o := Node3D.new(); o.position = Vector3(c[0] * CH + CH / 2, 0, c[1] * CH + CH / 2); add_child(o)
		for k in ["ground", "shell", "detail"]:
			if r.has_meta(k):
				var m := MeshInstance3D.new(); m.mesh = r.get_meta(k); m.material_override = G.mats.town; m.name = k
				if k == "detail": m.visibility_range_end = 260; m.visibility_range_end_margin = 20
				if k != "shell": m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if k == "shell": m.visibility_range_end = 1000
				o.add_child(m)
		var sh: ConcavePolygonShape3D = r.get_meta("shape"); sh.backface_collision = true
		if sh.get_faces().size() > 0:
			var b := StaticBody3D.new(); b.collision_layer = 1; b.collision_mask = 0; var cs := CollisionShape3D.new(); cs.shape = sh; b.add_child(cs); o.add_child(b)
		chunks[Vector2i(c[0], c[1])] = o; n += 1
		if n % 12 == 0: cb.call(0.6 + 0.25 * n / w.chunks.size()); await get_tree().process_frame
	for k in chunks: cl[k] = 1
	res.clear(); edge_walls()
	# water
	for q in w.water:
		var a := []; a.resize(Mesh.ARRAY_MAX); var v := PackedVector3Array(); var ix := PackedInt32Array()
		for i in range(0, q.v.size(), 2): v.append(Vector3(q.v[i], q.y, q.v[i + 1]))
		for i in q.t: ix.append(int(i))
		a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_INDEX] = ix; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		var mi := MeshInstance3D.new(); mi.mesh = m; mi.material_override = G.mats.water; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)
	props(w.props); parked = w.props.park + load("res://scripts/camp.gd").parked(); G.main.set_meta("signs", w.props.signs)
	cb.call(0.92); await get_tree().process_frame
	hills()
	rainfx = CPUParticles3D.new(); rainfx.emitting = false; rainfx.amount = 900; rainfx.lifetime = .6; rainfx.local_coords = false; rainfx.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; rainfx.emission_box_extents = Vector3(11, 1, 11); rainfx.direction = Vector3(.06, -1, .03); rainfx.spread = 1; rainfx.initial_velocity_min = 20; rainfx.initial_velocity_max = 25; rainfx.gravity = Vector3.ZERO; rainfx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rm := QuadMesh.new(); rm.size = Vector2(.008, .38); var rmt := StandardMaterial3D.new(); rmt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; rmt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; rmt.albedo_color = Color(.75, .8, .88, .28); rmt.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y; rm.material = rmt; rainfx.mesh = rm; add_child(rainfx)
	for i in 7:
		var l := OmniLight3D.new(); l.light_color = Color(1, .74, .42); l.omni_range = 21; l.omni_attenuation = 1.0; l.light_specular = .6; l.light_energy = 0; l.shadow_enabled = false; add_child(l); lamp_lights.append(l)
	grass_setup()
	cb.call(1.0)
func mm(mesh: Mesh, mat: Material, xf: Array, pos: Vector3, vis: float, shadow: bool, cols = null) -> MultiMeshInstance3D:
	var m := MultiMesh.new(); m.transform_format = MultiMesh.TRANSFORM_3D; m.mesh = mesh; m.instance_count = xf.size()
	for i in xf.size(): m.set_instance_transform(i, xf[i])
	var o := MultiMeshInstance3D.new(); o.multimesh = m; o.position = pos
	if mat: o.material_override = mat
	o.visibility_range_end = vis; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(o); return o
func far_tree(src: ArrayMesh, cone: bool) -> Mesh: # a lumpy low-poly crown stands in for the leafy tree beyond ~200 m
	var bb := src.get_aabb(); var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var H := bb.end.y; var R := minf(bb.size.x, bb.size.z) * .42; var rg := RandomNumberGenerator.new(); rg.seed = 9; var rows := 5; var cols := 8; var P := []
	for i in rows + 1:
		var f := float(i) / rows; P.append([])
		for j in cols:
			var a := TAU * j / cols; var r := (1.0 - f) * R if cone else sin(PI * (.08 + f * .9)) * R; r *= rg.randf_range(.82, 1.14) if i < rows else 1.0; P[i].append(Vector3(cos(a) * r, lerpf(H * (.08 if cone else .26), H * .97, f), sin(a) * r))
	var c0 := Color(.028, .066, .032) if cone else Color(.105, .165, .045); var mid := Vector3(0, H * .5, 0)
	for i in rows:
		for j in cols:
			var q := [P[i][j], P[i + 1][j], P[i + 1][(j + 1) % cols], P[i][(j + 1) % cols]]; var sh := rg.randf_range(.75, 1.25)
			for t in [0, 1, 2, 0, 2, 3]: st.set_color(c0 * sh * lerpf(.55, 1.35, q[t].y / H)); st.set_normal((q[t] - mid).normalized()); st.add_vertex(q[t])
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.roughness = 1; m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED; st.set_material(m); return st.commit()
func props(p: Dictionary) -> void:
	var bark := StandardMaterial3D.new(); bark.albedo_color = Color(.20, .16, .12); bark.roughness = 1
	var tm := []
	for t in ["oak", "birch", "con"]:
		var m: ArrayMesh = load("res://data/trees/%s.res" % t); m.surface_set_material(0, G.mats.leaf); m.surface_set_material(1, bark); tm.append(m)
	var g := {}
	for t in p.trees:
		var k := Vector3i(floori(t[0] / 200.0), floori(t[2] / 200.0), int(t[4])); var pos := Vector3(k.x * 200 + 100, 0, k.y * 200 + 100)
		if not g.has(k): g[k] = [pos, []]
		var b := Basis(Vector3.UP, t[0] * 1.7 + t[2]).scaled(Vector3.ONE * float(t[3]) * Vector3(1, .92 + fmod(absf(t[0]), .2), 1)); g[k][1].append(Transform3D(b, Vector3(t[0], t[1], t[2]) - pos))
	var far: Array[Mesh] = [far_tree(tm[0], false), far_tree(tm[1], false), far_tree(tm[2], true)]
	for k in g:
		mm(tm[k.z], null, g[k][1], g[k][0], 215, true)
		var o := mm(far[k.z], null, g[k][1], g[k][0], 1300, false); o.visibility_range_begin = 215
	# lamps
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cy := CylinderMesh.new(); cy.top_radius = .05; cy.bottom_radius = .075; cy.height = 6.2; cy.radial_segments = 7; cy.rings = 0; st.append_from(cy, 0, Transform3D(Basis(), Vector3(0, 3.1, 0)))
	cy = CylinderMesh.new(); cy.top_radius = .11; cy.bottom_radius = .13; cy.height = 1.1; cy.radial_segments = 7; cy.rings = 0; st.append_from(cy, 0, Transform3D(Basis(), Vector3(0, .55, 0)))
	var bx := BoxMesh.new(); bx.size = Vector3(.05, .05, 1.1); st.append_from(bx, 0, Transform3D(Basis(Vector3.RIGHT, .12), Vector3(0, 6.2, .5)))
	bx = BoxMesh.new(); bx.size = Vector3(.22, .09, .62); st.append_from(bx, 0, Transform3D(Basis(), Vector3(0, 6.13, 1.15)))
	var pole := StandardMaterial3D.new(); pole.albedo_color = Color(.33, .36, .35); pole.roughness = .55; pole.metallic = .4; st.set_material(pole); var lm := st.commit()
	var hd := BoxMesh.new(); hd.size = Vector3(.16, .02, .5); headmat = StandardMaterial3D.new(); headmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; headmat.albedo_color = Color(.8, .8, .8)
	var dq := QuadMesh.new(); dq.size = Vector2(15, 15); dq.orientation = PlaneMesh.FACE_Y
	glowmat = StandardMaterial3D.new(); glowmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; glowmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; glowmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; glowmat.albedo_color = Color(1, .72, .4, 0)
	var gt := GradientTexture2D.new(); gt.fill = GradientTexture2D.FILL_RADIAL; gt.fill_from = Vector2(.5, .5); gt.fill_to = Vector2(1, .5); gt.width = 64; gt.height = 64; var gr := Gradient.new(); gr.set_color(0, Color(1, 1, 1, .85)); gr.set_color(1, Color(0, 0, 0, 0)); gr.add_point(.4, Color(.8, .8, .8, .3)); gt.gradient = gr; glowmat.albedo_texture = gt; glowmat.disable_fog = true; glowmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	g = {}
	for l in p.lamps:
		var k := Vector2i(floori(l[0] / 200.0), floori(l[2] / 200.0)); var pos := Vector3(k.x * 200 + 100, 0, k.y * 200 + 100)
		if not g.has(k): g[k] = [pos, [], [], []]
		var b := Basis(Vector3.UP, l[3]); var q := Vector3(l[0], l[1], l[2]); g[k][1].append(Transform3D(b, q - pos)); var hp := q + b * Vector3(0, 6.07, 1.15); g[k][2].append(Transform3D(b, hp - pos))
		var gp := q + b * Vector3(0, 0, 2.2); var e := 2.0; var nn := Vector3(G.height(gp.x - e, gp.z) - G.height(gp.x + e, gp.z), 2 * e, G.height(gp.x, gp.z - e) - G.height(gp.x, gp.z + e)).normalized(); gp.y = G.height(gp.x, gp.z) + .30
		g[k][3].append(Transform3D(Basis(Quaternion(Vector3.UP, nn)), gp - pos)); lamps.append(hp)
		var lk := Vector2i(floori(hp.x / 40.0), floori(hp.z / 40.0))
		if not lamp_grid.has(lk): lamp_grid[lk] = []
		lamp_grid[lk].append(hp)
	for k in g: mm(lm, null, g[k][1], g[k][0], 330, true); mm(hd, headmat, g[k][2], g[k][0], 700, false); mm(dq, glowmat, g[k][3], g[k][0], 420, false)
func hill_h(x: float, z: float) -> float:
	var r := Vector2(x, z).length(); var ed := G.height(clampf(x, -1790, 1790), clampf(z, -1790, 1790)); var k := smoothstep(1700, 3200, r)
	var h := 75.0 + 25 * sin(x * .0011 + 1.0) * cos(z * .0013) + 12 * sin(x * .004) * sin(z * .0037)
	var rot := Vector2(x, z).rotated(.42); h += 250 * exp(-pow((rot.y + 2500) / 900.0, 2)) * smoothstep(200, 2600, rot.x + 1200) # Longridge Fell, NE
	h += 170 * exp(-(pow(x + 3000, 2) + pow(z + 5200, 2)) / 2.6e6); h += 400 * exp(-(pow(x - 300, 2) + pow(z + 8400, 2)) / 3.5e6); h += 430 * exp(-(pow(x + 2800, 2) + pow(z + 9200, 2)) / 5e6); h += 330 * exp(-(pow(x - 4200, 2) + pow(z + 8300, 2)) / 5e6)
	h += 26 * sin(x * .0021 + z * .0013) * smoothstep(120, 300, h); h -= 40 * smoothstep(1500, 6000, z)
	return lerpf(ed, h, k)
func hills() -> void:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var ix := PackedInt32Array(); var A := 160; var R := 34
	for i in R:
		var r := 1480.0 * pow(7.4, float(i) / (R - 1))
		for j in A + 1:
			var a := TAU * j / A; var c := Vector2(cos(a), sin(a)); 
			if i == 0: c /= maxf(absf(c.x), absf(c.y)); r = 1760
			elif i < 8: c = c.lerp(c / maxf(absf(c.x), absf(c.y)), 1.0 - i / 8.0); r = maxf(1480.0 * pow(7.4, float(i) / (R - 1)), 1760.0 + i * 70)
			var x := c.x * r; var z := c.y * r; var e := 30.0; v.append(Vector3(x, hill_h(x, z) - (1.5 if i == 0 else 0.0), z)); n.append(Vector3(hill_h(x - e, z) - hill_h(x + e, z), 2 * e, hill_h(x, z - e) - hill_h(x, z + e)).normalized())
	for i in R - 1:
		for j in A:
			var a := i * (A + 1) + j; ix.append_array([a, a + A + 1, a + 1, a + 1, a + A + 1, a + A + 2])
	var ar := []; ar.resize(Mesh.ARRAY_MAX); ar[Mesh.ARRAY_VERTEX] = v; ar[Mesh.ARRAY_NORMAL] = n; ar[Mesh.ARRAY_INDEX] = ix; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)
	var mi := MeshInstance3D.new(); mi.mesh = m; G.mats.hills.set("render_priority", 0); mi.material_override = G.mats.hills; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)
func _process(dt: float) -> void:
	if not rainfx: return
	var ins: bool = G.garage != null and G.garage.inside
	G.hour = fmod(G.hour + dt / 75.0, 24.0)
	wx -= dt
	if wx < 0:
		wx = randf_range(90, 220); var r := randf(); cloud_t = [.25, .5, .75, .95][randi() % 4]; rain_t = randf_range(.5, 1.) if r < .38 else 0.0
		if rain_t > 0: cloud_t = 1.0
	cloud = move_toward(cloud, cloud_t, dt * .025); G.rain = move_toward(G.rain, rain_t if cloud > .8 else 0.0, dt * .06); wat = move_toward(wat, 1.0 if G.rain > .1 else 0.0, dt * (.05 if G.rain > .1 else .012))
	apply_sky(dt, ins)
	var cam := get_viewport().get_camera_3d()
	if G.player and not ins and int(G.data.set.gfx) > 0: grass_tick(G.player.global_position)
	if cam:
		rainfx.emitting = G.rain > .08 and not ins; rainfx.global_position = cam.global_position + Vector3(0, 9, 0) - cam.global_basis.z * 7
		lt -= dt
		if lt < 0: lt = .35; assign_lamps(cam.global_position - cam.global_basis.z * 12)
var gmask: PackedByteArray; var gw := 0; var gmm: MultiMesh; var gat := Vector3(1e9, 0, 0); var gjob := -1; const GN := 72
func ground(x: float, z: float) -> int: # 0 hard, 1 lawn, 2 rough
	var i := int(x + 1400); var j := int(z + 1400); return gmask[j * gw + i] if i >= 0 and j >= 0 and i < gw and j < gw else 2
func grass_setup() -> void:
	gmask = FileAccess.get_file_as_bytes("res://data/ground.bin"); gw = 2800; var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var r := RandomNumberGenerator.new(); r.seed = 4
	for b in 9:
		var a := r.randf() * TAU; var o := Vector3(r.randf_range(-.22, .22), 0, r.randf_range(-.22, .22)); var w := Vector3(cos(a), 0, sin(a)) * .014; var ln := Vector3(r.randf_range(-.07, .07), r.randf_range(.12, .27), r.randf_range(-.07, .07))
		for v in [[o - w, 0.0], [o + w, 0.0], [o + ln, 1.0]]: st.set_uv(Vector2(0, v[1])); st.set_normal(Vector3.UP); st.add_vertex(v[0])
	gmm = MultiMesh.new(); gmm.transform_format = MultiMesh.TRANSFORM_3D; gmm.use_custom_data = true; gmm.mesh = st.commit(); gmm.instance_count = GN * GN; gmm.visible_instance_count = 0; var m := ShaderMaterial.new(); m.shader = load("res://shaders/grass.gdshader")
	var o2 := MultiMeshInstance3D.new(); o2.multimesh = gmm; o2.material_override = m; o2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; o2.custom_aabb = AABB(Vector3(-2000, -50, -2000), Vector3(4000, 500, 4000)); add_child(o2)
func grass_tick(p: Vector3) -> void: # lay tufts on real lawns and fields round the player
	if p.distance_squared_to(gat) < 25: return
	gat = p; var n := 0; var s := .62; var ox := floorf(p.x / s); var oz := floorf(p.z / s); var H := GN / 2; var buf := PackedFloat32Array(); buf.resize(GN * GN * 16)
	for i in range(-H, H):
		for j in range(-H, H):
			var gx := ox + i; var gz := oz + j; var h := fposmod(sin(gx * 12.9898 + gz * 78.233) * 43758.5, 1.0); var h2 := fposmod(h * 57.31, 1.0); var x := (gx + h) * s; var z := (gz + h2) * s; var d := (x - p.x) * (x - p.x) + (z - p.z) * (z - p.z)
			if d > 460: continue
			var k := ground(x, z); if k == 0: continue
			var sc := (.62 if k == 1 else 1.35) * (.7 + h2 * .7) * clampf((460 - d) / 160.0, 0, 1); var a := h * TAU; var c := cos(a) * sc; var q := sin(a) * sc; var o := n * 16
			buf[o] = c; buf[o + 2] = q; buf[o + 3] = x; buf[o + 5] = sc; buf[o + 7] = G.height(x, z) - .02; buf[o + 8] = -q; buf[o + 10] = c; buf[o + 11] = z; buf[o + 12] = h2; n += 1
	gmm.buffer = buf; gmm.visible_instance_count = n
func night() -> float: return 1.0 - smoothstep(-.09, .10, sun_el())
func sun_el() -> float: return sin((G.hour - 6.0) / 12.0 * PI) * .86 + .02
func apply_sky(dt: float, ins: bool) -> void:
	var a := (G.hour - 6.0) / 12.0 * PI; var d := Vector3(cos(a), sin(a) * .86 + .02, .5 * maxf(sin(a), .15) + .12).normalized(); var ni := night(); var el := d.y
	var dusk := clampf(1.0 - absf(el - .06) / .26, 0, 1) * (1.0 - cloud * .6)
	if ins: sun.light_energy = 0; env.fog_density = 0; env.background_energy_multiplier = .5; env.ambient_light_sky_contribution = 0.0; env.ambient_light_color = Color(.95, .92, .88); env.ambient_light_energy = .42; RenderingServer.global_shader_parameter_set("night", 0.0); RenderingServer.global_shader_parameter_set("wet", 0.35); return
	env.background_energy_multiplier = lerpf(1.0, .75, cloud) 
	var sd := d if el > -.02 else Vector3(-d.x, maxf(-d.y, .35), d.z).normalized()
	sun.look_at_from_position(sd * 50, Vector3.ZERO, Vector3.UP if absf(sd.y) < .98 else Vector3.RIGHT)
	var day := smoothstep(-.02, .16, el); sun.light_energy = lerpf(.10, 2.25 * (1.0 - cloud * .55) * (1.0 - G.rain * .4), day) if el > -.02 else .28
	sun.light_color = Color(1, .95, .87).lerp(Color(1, .55, .28), dusk * .85) if el > -.02 else Color(.55, .65, 1.0)
	env.ambient_light_sky_contribution = lerpf(.38, .25, ni); env.ambient_light_color = Color(.60, .585, .56).lerp(Color(.22, .26, .42), ni); env.ambient_light_energy = lerpf(.95, 1.7, ni); env.fog_density = lerpf(.00028, .0026, G.rain) + cloud * .0002 + dusk * .0002
	var fc := Color(.68, .75, .82).lerp(Color(.85, .58, .42), dusk * .7).lerp(Color(.02, .025, .04), ni); env.fog_light_color = fc.lerp(Color(.5, .53, .57) * lerpf(1, .06, ni), cloud * .5); env.fog_sun_scatter = .1
	sky_t -= dt
	if sky_t < 0:
		sky_t = 2.5; skym.set_shader_parameter("sund", d); skym.set_shader_parameter("dusk", dusk); skym.set_shader_parameter("dark", ni); skym.set_shader_parameter("cloud", cloud); skym.set_shader_parameter("off", G.hour * .9)
	RenderingServer.global_shader_parameter_set("night", ni); RenderingServer.global_shader_parameter_set("wet", wat); RenderingServer.global_shader_parameter_set("wind", 1.0 + cloud + G.rain * 1.5)
	var on := ni > .35; headmat.albedo_color = Color(3.2, 2.3, 1.3) if on else Color(.75, .75, .75); glowmat.albedo_color = Color(1, .7, .38, .9 * smoothstep(.3, .8, ni))
	for l in lamp_lights: l.visible = on
func assign_lamps(p: Vector3) -> void:
	if night() < .3: return
	var c := []; var k := Vector2i(floori(p.x / 40.0), floori(p.z / 40.0))
	for i in range(-1, 2):
		for j in range(-1, 2):
			if lamp_grid.has(k + Vector2i(i, j)): c.append_array(lamp_grid[k + Vector2i(i, j)])
	c.sort_custom(func(a, b): return a.distance_squared_to(p) < b.distance_squared_to(p))
	for i in lamp_lights.size():
		if i < c.size(): lamp_lights[i].global_position = c[i] - Vector3(0, .25, 0); lamp_lights[i].light_energy = 15.0
		else: lamp_lights[i].light_energy = 0
