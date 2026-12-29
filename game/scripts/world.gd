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
var gl := false; var sky_t := 0.0; var sky_a := -1
var glowmat: StandardMaterial3D
var headmat: StandardMaterial3D
func setup_env() -> void:
	skym.shader = load("res://shaders/sky.gdshader"); skym.set_shader_parameter("ts", load("res://sky/sunset.png"))
	var sky := Sky.new(); sky.sky_material = skym; sky.radiance_size = Sky.RADIANCE_SIZE_128; sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.background_mode = Environment.BG_SKY; env.sky = sky; env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.ambient_light_sky_contribution = 1.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX; env.tonemap_exposure = 1.32
	env.glow_enabled = true; env.glow_intensity = 0.5; env.glow_bloom = 0.04; env.glow_hdr_threshold = 1.1; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.fog_enabled = true; env.fog_mode = Environment.FOG_MODE_EXPONENTIAL; env.fog_sky_affect = 0.0; env.fog_aerial_perspective = 0.55; env.fog_density = 0.0006
	env.adjustment_enabled = true; env.adjustment_contrast = 1.14; env.adjustment_saturation = 1.12
	gl = RenderingServer.get_current_rendering_method() == "gl_compatibility"
	if gl: env.adjustment_enabled = false; env.tonemap_exposure = 1.45
	we.environment = env; add_child(we)
	sun.shadow_enabled = true; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS; sun.directional_shadow_max_distance = 110; sun.directional_shadow_split_1 = 0.22; sun.shadow_bias = 0.06; sun.shadow_normal_bias = 1.4; sun.directional_shadow_fade_start = 0.85; sun.light_angular_distance = 0.0
	add_child(sun)
var cl := {}            # Vector2i -> path of every 200 m square, town and lake
var pend := {}; var town_n := 0; var town_have := 0; var str_t := 0.0; var todo_: Array = []; var bt := {}; var town_far: MeshInstance3D
const NEAR := 1000.0
static func is_town(k: Vector2i) -> bool: return k.x >= -9 and k.y >= -9 and k.x < 9 and k.y < 9 and not G.xi.has(k)
static func town_gap(p: Vector3) -> float: return Vector2(maxf(absf(p.x) - 1800, 0), maxf(absf(p.z) - 1800, 0)).length()
func wants(k: Vector2i, p: Vector3, slack: float) -> bool: return town_gap(p) < 1000 + slack if is_town(k) else Vector2(k.x * CH + 100 - p.x, k.y * CH + 100 - p.z).length() < NEAR + slack
func add_chunk(c: Vector2i, r: Resource) -> void:
	if r == null or chunks.has(c): return
	var o := Node3D.new(); o.position = Vector3(c.x * CH + CH / 2, 0, c.y * CH + CH / 2); add_child(o); var tn := is_town(c)
	for k in ["ground", "shell", "detail", "fine"]:
		if r.has_meta(k):
			var m := MeshInstance3D.new(); m.mesh = r.get_meta(k); m.material_override = G.mats.town; m.name = k
			if k == "detail": m.visibility_range_end = 260; m.visibility_range_end_margin = 20
			if k == "fine": m.visibility_range_end = [170, 195, 230, 270][int(G.data.set.gfx)]; m.visibility_range_end_margin = 12; m.add_to_group("fine")
			if k != "shell": m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if k == "shell": m.visibility_range_end = 1000
			o.add_child(m)
	var sh: ConcavePolygonShape3D = r.get_meta("shape"); sh.backface_collision = true
	if sh.get_faces().size() > 0:
		var b := StaticBody3D.new(); b.collision_layer = 1; b.collision_mask = 0; var cs := CollisionShape3D.new(); cs.shape = sh; b.add_child(cs); o.add_child(b)
	if not tn and bt.has("%d_%d" % [c.x, c.y]):
		var g := [[], [], [], [], [], [], [], []]; for t in bt["%d_%d" % [c.x, c.y]]: g[variety(t)].append(Transform3D(Basis(Vector3.UP, t[0] * 1.7 + t[2]).scaled(Vector3.ONE * float(t[3]) * Vector3(1, .92 + fmod(absf(t[0]), .2), 1)), Vector3(t[0], t[1], t[2]) - o.position))
		for i in 8:
			if g[i].is_empty(): continue
			for q in 2:
				var tn_: float = [150, 172, 215, 240][int(G.data.set.gfx)]; var m := mm((tmesh if q == 0 else tfar)[i], null, g[i], Vector3.ZERO, tn_ if q == 0 else 1100.0, q == 0); remove_child(m); o.add_child(m); m.visibility_range_begin = 0.0 if q == 0 else tn_; m.add_to_group("tnear" if q == 0 else "tfar")
	chunks[c] = o; if tn: town_have += 1
func drop_chunk(c: Vector2i) -> void: if chunks.has(c): chunks[c].queue_free(); chunks.erase(c); if is_town(c): town_have -= 1
func cell(p: Vector3) -> Vector2i: return Vector2i(floori(p.x / CH), floori(p.z / CH))
func ensure(p: Vector3, r := 1) -> void: # ground must be there before anything stands on it
	var k := cell(p)
	for i in range(-r, r + 1):
		for j in range(-r, r + 1): var q := k + Vector2i(i, j); if cl.has(q) and not chunks.has(q): add_chunk(q, ResourceLoader.load(cl[q]))
var town_cells: Array[Vector2i] = []
func stream(dt: float) -> void:
	if G.player == null or G.garage == null or G.garage.inside: return
	var p: Vector3 = G.player.global_position; var k := cell(p); if cl.has(k) and not chunks.has(k): ensure(p, 0)
	var vel: Vector3 = G.player.car.linear_velocity if G.player.car else Vector3.ZERO; var quick := vel.length() > 45
	if G.player.car:
		for s in ([.35, .8, 1.25] if quick else [1.2]): var ah := cell(p + vel * s); if cl.has(ah) and not chunks.has(ah): ensure(p + vel * s, 0); break
	if quick: vel.y = 0; p += vel * 1.6; k = cell(p) # at 200 mph the country has to be laid well in front
	for q in pend.keys():
		var st := ResourceLoader.load_threaded_get_status(cl[q])
		if st == ResourceLoader.THREAD_LOAD_LOADED: add_chunk(q, ResourceLoader.load_threaded_get(cl[q])); pend.erase(q); if not quick: break
		elif st != ResourceLoader.THREAD_LOAD_IN_PROGRESS: pend.erase(q)
	str_t -= dt
	if str_t < 0:
		str_t = .4; var n := 0
		for q in chunks.keys(): if not wants(q, p, 280): drop_chunk(q); n += 1; if n > 8: break
		todo_.clear(); var f := Vector2(p.x, p.z) - Vector2(100, 100)
		if town_cells.is_empty(): for q in cl: if is_town(q): town_cells.append(q)
		var rn := ceili(NEAR / CH) + 1; var look := [] # only the squares round about, not all 2,900 of them
		if town_gap(p) < 1000: look.append_array(town_cells)
		for i in range(k.x - rn, k.x + rn + 1): for j in range(k.y - rn, k.y + rn + 1): var q2 := Vector2i(i, j); if cl.has(q2) and not is_town(q2): look.append(q2)
		for q in look: if not chunks.has(q) and not pend.has(q) and wants(q, p, 0): todo_.append([Vector2(q.x * CH, q.y * CH).distance_squared_to(f), q])
		todo_.sort_custom(func(x, y): return x[0] > y[0])
	while pend.size() < (3 if not quick else 6) and not todo_.is_empty(): var q: Vector2i = todo_.pop_back()[1]; if not chunks.has(q) and ResourceLoader.load_threaded_request(cl[q]) == OK: pend[q] = 1
	if town_far: town_far.visible = town_have < town_n
func near_missing(p: Vector3, r: float) -> int:
	var n := 0
	for q in cl: if not chunks.has(q) and Vector2(q.x * CH + 100 - p.x, q.y * CH + 100 - p.z).length() < r: n += 1
	return n
func edge_walls() -> void: # invisible walls wherever the built country stops, joined into long runs
	for sd in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var al := Vector2i(0, 1) if sd.x != 0 else Vector2i(1, 0)
		for k in cl:
			if cl.has(k + sd) or (cl.has(k - al) and not cl.has(k - al + sd)): continue
			var n := 1; while cl.has(k + al * n) and not cl.has(k + al * n + sd): n += 1
			var b := StaticBody3D.new(); b.collision_layer = 1; b.collision_mask = 0; var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); var L := n * CH
			bs.size = Vector3(20, 1400, L) if sd.x != 0 else Vector3(L, 1400, 20); cs.shape = bs; b.add_child(cs)
			b.position = Vector3(k.x * CH + (CH if sd.x > 0 else 0.0) + sd.x * 6 if sd.x != 0 else k.x * CH + L / 2, 300, k.y * CH + L / 2 if sd.x != 0 else k.y * CH + (CH if sd.y > 0 else 0.0) + sd.y * 6); add_child(b)
var gwd := {}
func load_world(cb: Callable, at: Vector3) -> void:
	var w: Dictionary = G.jload("res://data/world.json"); gwd = G.jload("res://data/gw/world.json"); bt = gwd.trees
	for c in w.chunks: cl[Vector2i(int(c[0]), int(c[1]))] = "res://data/w/%d_%d.res" % [c[0], c[1]]
	for c in gwd.chunks: cl[Vector2i(int(c[0]), int(c[1]))] = "res://data/gw/%d_%d.res" % [c[0], c[1]]
	for c in cl: if is_town(c): town_n += 1
	for q in ["trees", "park", "lamps"]: w.props[q] = w.props[q].filter(func(p): return not G.xi.has(Vector2i(floori(p[0] / CH), floori(p[2] / CH))))
	w.props.lamps.append_array(gwd.lamps); w.props.signs.append_array(gwd.signs); w.props.park.append_array(gwd.park); w.water.append_array(gwd.water)
	tree_meshes(); var todo: Array = cl.keys().filter(func(k): return wants(k, at, 0)); var res := []; res.resize(todo.size())
	var tid := WorkerThreadPool.add_group_task(func(i): res[i] = ResourceLoader.load(cl[todo[i]]), todo.size(), 4)
	while not WorkerThreadPool.is_group_task_completed(tid):
		cb.call(0.10 + 0.5 * WorkerThreadPool.get_group_processed_element_count(tid) / todo.size()); await get_tree().process_frame
	WorkerThreadPool.wait_for_group_task_completion(tid)
	for n in todo.size():
		add_chunk(todo[n], res[n]); res[n] = null
		if n % 12 == 0: cb.call(0.6 + 0.25 * n / todo.size()); await get_tree().process_frame
	res.clear(); edge_walls(); labels(); midland()
	# water
	for q in w.water:
		var a := []; a.resize(Mesh.ARRAY_MAX); var v := PackedVector3Array(); var ix := PackedInt32Array()
		for i in range(0, q.v.size(), 2): v.append(Vector3(q.v[i], q.y, q.v[i + 1]))
		for i in q.t: ix.append(int(i))
		a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_INDEX] = ix; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		var mi := MeshInstance3D.new(); mi.mesh = m; mi.material_override = G.mats.water; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)
	props(w.props); parked = w.props.park + load("res://scripts/camp.gd").parked() + load("res://scripts/party.gd").parked(gwd.marks.party); G.main.set_meta("signs", w.props.signs)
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
var tmesh: Array = []; var tfar: Array = []
const KINDS := [["oak", "syc", "beech"], ["birch", "birch2"], ["fir", "pine", "fir"]]
func tree_meshes() -> void: # near trees as grown meshes, far ones as pictures of the same trees
	var bark := StandardMaterial3D.new(); bark.albedo_texture = load("res://data/trees/bark.res"); bark.albedo_color = Color(.68, .68, .66); bark.normal_enabled = true; bark.normal_texture = load("res://data/trees/bark_n.res"); bark.roughness = .95; var im := ShaderMaterial.new(); im.shader = load("res://shaders/imp.gdshader"); im.set_shader_parameter("tex", load("res://data/trees/veg.res"))
	var fj: Dictionary = G.jload("res://data/trees/far.json")
	for g in KINDS:
		for t in g:
			var m: ArrayMesh = load("res://data/trees/%s.res" % t); m.surface_set_material(0, G.mats.leaf); m.surface_set_material(1, bark); tmesh.append(m)
			var h: float = fj[t][0]; var w: float = fj[t][1] / 2.0; var u: float = fj[t][2]; var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for v in [[-w, 0, 0, 1], [w, 0, 1, 1], [w, 1, 1, 0], [-w, 0, 0, 1], [w, 1, 1, 0], [-w, 1, 0, 0]]: st.set_uv(Vector2(u + v[2] * .1245 + .0002, .5005 + v[3] * .499)); st.set_uv2(Vector2(v[2], v[1])); st.set_normal(Vector3.UP); st.add_vertex(Vector3(v[0], v[1] * h - .12, 0))
			st.set_material(im); var f := st.commit(); f.custom_aabb = AABB(Vector3(-w, -1, -w), Vector3(2 * w, h + 1, 2 * w)); tfar.append(f)
static func variety(t: Array) -> int: # which of the kinds of oak, birch or conifer stands here
	var k := int(t[4]); var h := int(absf(t[0] * 7.3 + t[2] * 3.1)); return [h % 3, 3 + h % 2, 5 + h % 3][k]
func props(p: Dictionary) -> void:
	var tm := tmesh
	var g := {}
	for t in p.trees:
		var k := Vector3i(floori(t[0] / 200.0), floori(t[2] / 200.0), variety(t)); var pos := Vector3(k.x * 200 + 100, 0, k.y * 200 + 100)
		if not g.has(k): g[k] = [pos, []]
		var b := Basis(Vector3.UP, t[0] * 1.7 + t[2]).scaled(Vector3.ONE * float(t[3]) * Vector3(1, .92 + fmod(absf(t[0]), .2), 1)); g[k][1].append(Transform3D(b, Vector3(t[0], t[1], t[2]) - pos))
	var far := tfar
	for k in g:
		mm(tm[k.z], null, g[k][1], g[k][0], 215, true).add_to_group("tnear")
		var o := mm(far[k.z], null, g[k][1], g[k][0], 1300, false); o.visibility_range_begin = 215; o.add_to_group("tfar")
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
func labels() -> void: # street plates, the church, the green, the pub and the signs into the village
	for q in gwd.marks.labels:
		var l := Label3D.new(); l.text = q[0]; l.font_size = 64; l.pixel_size = float(q[5]) / 64.0; l.outline_size = 0; l.modulate = Color(q[6], q[7], q[8]); l.double_sided = false; l.visibility_range_end = q[9]; add_child(l); l.position = Vector3(q[1], q[2], q[3]); l.rotation.y = q[4]
func midland() -> void: # measured country round Grimsargh, and a plain copy of the ground for squares too far off to be loaded
	for a0 in [[-5200, 1000, 113, 101], [-1800, -1800, 73, 73]]:
		var nx: int = a0[2]; var nz: int = a0[3]; var v := PackedVector3Array(); var n := PackedVector3Array(); var ix := PackedInt32Array(); var gr: bool = a0[0] == -5200
		for j in nz:
			for i in nx:
				var x: float = a0[0] + i * 50.0; var z: float = a0[1] + j * 50.0; var h := G.height(x, z); var in_ := true
				for d in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]: if not cl.has(Vector2i(floori((x + d.x) / 200.0), floori((z + d.y) / 200.0))): in_ = false; break
				if gr and not in_: # run into the hills at the edge of the survey
					var ed := minf(x + 5200.0, 6000.0 - z); if x > -1800: ed = minf(ed, 400.0 - x)
					else: ed = minf(ed, z - 1000.0)
					h = lerpf(hill_h(x, z) - 1.0, h, smoothstep(0, 600, ed) if ed < 600 else 1.0)
				v.append(Vector3(x, h - (5.0 if in_ else .5), z))
		for j in nz:
			for i in nx: var q := j * nx + i; var i0 := maxi(i - 1, 0); var i1 := mini(i + 1, nx - 1); var j0 := maxi(j - 1, 0); var j1 := mini(j + 1, nz - 1); n.append(Vector3(v[j * nx + i0].y - v[j * nx + i1].y, 100.0, v[j0 * nx + i].y - v[j1 * nx + i].y).normalized())
		for j in nz - 1:
			for i in nx - 1:
				if gr and G.town(a0[0] + i * 50.0 + 25, a0[1] + j * 50.0 + 25): continue
				var q := j * nx + i; ix.append_array([q, q + 1, q + nx, q + 1, q + nx + 1, q + nx])
		var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_INDEX] = ix; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		var o := MeshInstance3D.new(); o.mesh = m; o.material_override = G.mats.hills; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(o)
static func mid_in(p: Vector3) -> bool: return p.x > -5150 and p.x < 350 and p.z < 5950 and p.z > (1700 if p.x > -1800 else 1050)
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
			var a := i * (A + 1) + j
			for t in [[a, a + A + 1, a + 1], [a + 1, a + A + 1, a + A + 2]]: if not (mid_in(v[t[0]]) and mid_in(v[t[1]]) and mid_in(v[t[2]])): ix.append_array(t)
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
	stream(dt); apply_sky(dt, ins); light_tick()
	var cam := get_viewport().get_camera_3d()
	if G.player and not ins and int(G.data.set.gfx) > 0: grass_tick(G.player.global_position)
	if cam:
		rainfx.emitting = G.rain > .08 and not ins; rainfx.global_position = cam.global_position + Vector3(0, 9, 0) - cam.global_basis.z * 7
		lt -= dt
		if lt < 0: lt = .35; assign_lamps(cam.global_position - cam.global_basis.z * 12)
var gmask: PackedByteArray; var gw := 0; var gmm: MultiMesh; var gat := Vector3(1e9, 0, 0); var gjob := -1; const GN := 104
func ground(x: float, z: float) -> int: # 0 hard, 1 lawn, 2 rough
	if z >= 1200.0: var ck := Vector2i(floori(x / 200.0), floori(z / 200.0)); var xk: int = G.xi.get(ck, -1); if xk >= 0: return G.xg[xk * 2500 + mini(int((z - ck.y * 200.0) / 4.0), 49) * 50 + mini(int((x - ck.x * 200.0) / 4.0), 49)]
	var i := int(x + 1400); var j := int(z + 1400); return gmask[j * gw + i] if i >= 0 and j >= 0 and i < gw and j < gw else 2
func grass_setup() -> void:
	gmask = FileAccess.get_file_as_bytes("res://data/ground.bin"); gw = 2800; var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in 3: # three upright cards crossed, each leaning a little
		var a := PI * b / 3.0 + .3; var u := Vector3(cos(a), 0, sin(a)) * .27; var n := Vector3(-sin(a), 0, cos(a)); var ln: Vector3 = n * [.05, -.06, .04][b] + Vector3.UP * .34; var o: Vector3 = n * [.05, -.07, .03][b]
		for v in [[-1, 0], [1, 0], [1, 1], [-1, 0], [1, 1], [-1, 1]]: st.set_uv(Vector2(v[0] * .5 + .5, 1.0 - v[1])); st.set_normal(n); st.add_vertex(o + u * v[0] + ln * v[1])
	gmm = MultiMesh.new(); gmm.transform_format = MultiMesh.TRANSFORM_3D; gmm.use_custom_data = true; gmm.mesh = st.commit(); gmm.instance_count = GN * GN; gmm.visible_instance_count = 0; var m := ShaderMaterial.new(); m.shader = load("res://shaders/grass.gdshader"); m.set_shader_parameter("tex", load("res://data/trees/tuft.res"))
	var o2 := MultiMeshInstance3D.new(); o2.multimesh = gmm; o2.material_override = m; o2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; o2.custom_aabb = AABB(Vector3(-19000, -50, -31000), Vector3(32000, 1200, 34000)); add_child(o2)
var gbuf: PackedFloat32Array; var gcnt := 0; var gfast := false
func grass_tick(p: Vector3) -> void: # plant real lawns, fields and verges round the player, worked out on another core
	if gjob >= 0:
		if not WorkerThreadPool.is_task_completed(gjob): return
		WorkerThreadPool.wait_for_task_completion(gjob); gjob = -1; gmm.buffer = gbuf; gmm.visible_instance_count = gcnt
	if G.player.car and G.player.car.linear_velocity.length() > 12.0: p += G.player.car.linear_velocity * .5
	if p.distance_squared_to(gat) < 16: return
	gat = p; gjob = WorkerThreadPool.add_task(grass_lay)
static func gn(x: float, z: float) -> float: # smooth patchiness
	var i := floorf(x); var j := floorf(z); var f := x - i; var g := z - j; f = f * f * (3 - 2 * f); g = g * g * (3 - 2 * g); var h := func(a: float, b: float) -> float: return fposmod(sin(a * 127.1 + b * 311.7) * 4375.85, 1.0)
	return lerpf(lerpf(h.call(i, j), h.call(i + 1, j), f), lerpf(h.call(i, j + 1), h.call(i + 1, j + 1), f), g)
func grass_lay() -> void:
	var p := gat; var n := 0; var s := .5; var ox := floorf(p.x / s); var oz := floorf(p.z / s); var H := GN / 2; var R := (H * s) * (H * s) * (1.0 if int(G.data.set.gfx) > 1 else .42); var buf := PackedFloat32Array(); buf.resize(GN * GN * 16)
	for i in range(-H, H):
		for j in range(-H, H):
			var gx := ox + i; var gz := oz + j; var h := fposmod(sin(gx * 12.9898 + gz * 78.233) * 43758.5, 1.0); var h2 := fposmod(h * 57.31, 1.0); var x := (gx + h) * s; var z := (gz + h2) * s; var d := (x - p.x) * (x - p.x) + (z - p.z) * (z - p.z)
			if d > R: continue
			var k := ground(x, z); if k == 0 or k > 2: continue
			var h3 := fposmod(h * 911.7, 1.0); var y := G.height(x, z); var cl := 0; var w := .8 + h2 * .5; var t := .30 + h3 * .20
			if k == 1: cl = 7 if h3 > .996 else (1 if h3 > .5 else 0); t = .42 if cl == 7 else t * .72; w = .42 if cl == 7 else .34 + h2 * .2
			else:
				var q := gn(x * .11, z * .11); t = .75 + h3 * .75 * (.5 + q); cl = 0 if h3 < .38 else (1 if h3 < .62 else (2 if h3 < .84 else 3)); if h3 > .992: cl = 7; t = .55; w = .5
				if q > .70 and h3 > .55: cl = (5 if h2 > .5 else 4) if y > 150.0 else 6; w = 1.9 + h2 * 1.2; t = 1.7 + h2 * 1.1
			var fd := clampf((R - d) / (R * .35), 0, 1); w *= .5 + .5 * fd; t *= fd; var a := h * TAU; var c := cos(a) * w; var q2 := sin(a) * w; var o := n * 16
			buf[o] = c; buf[o + 2] = q2; buf[o + 3] = x; buf[o + 5] = t; buf[o + 7] = y - .02; buf[o + 8] = -q2; buf[o + 10] = c; buf[o + 11] = z; buf[o + 12] = h2; buf[o + 13] = cl / 8.0; n += 1
	gbuf = buf; gcnt = n
# ---- baked sky light: a kilometre of it, kept centred on the player and built off the main thread
const LW := 5
var li := {}; var lc := {}; var lat := Vector2i(99999, 0); var ltask := -1; var limg: Image; var lhi: Image; var lbase := 0.0; var lto := Vector2i.ZERO; var ltex: ImageTexture; var lhx: ImageTexture
func light_tick() -> void:
	var cam := get_viewport().get_camera_3d(); if cam == null: return
	if li.is_empty(): for e in G.jload("res://data/light.json"): li[Vector2i(int(e[0]), int(e[1]))] = e
	if ltask >= 0:
		if not WorkerThreadPool.is_task_completed(ltask): return
		WorkerThreadPool.wait_for_task_completion(ltask); ltask = -1; lat = lto
		if ltex == null: ltex = ImageTexture.create_from_image(limg); lhx = ImageTexture.create_from_image(lhi); RenderingServer.global_shader_parameter_set("lv", ltex); RenderingServer.global_shader_parameter_set("lh", lhx)
		else: ltex.update(limg); lhx.update(lhi)
		var c := (Vector2(lat) - Vector2.ONE * (LW / 2)) * CH; RenderingServer.global_shader_parameter_set("lo", Vector4(c.x, c.y, 1.0 / (LW * CH), lbase))
	var k := cell(cam.global_position); if k == lat: return
	if lat.x != 99999 and absi(k.x - lat.x) <= 1 and absi(k.y - lat.y) <= 1: # don't flip to and fro on a boundary
		var m := (Vector2(lat) + Vector2(.5, .5)) * CH; if maxf(absf(cam.global_position.x - m.x), absf(cam.global_position.z - m.y)) < 130: return
	lto = k; ltask = WorkerThreadPool.add_task(light_build)
func light_build() -> void:
	var f := FileAccess.open("res://data/light.bin", FileAccess.READ); var o := lto - Vector2i.ONE * (LW / 2); var im := Image.create_empty(LW * 200, LW * 200, false, Image.FORMAT_RGBA8); im.fill(Color(1, 1, 1, 1))
	for q in lc.keys(): if absi(q.x - lto.x) > LW or absi(q.y - lto.y) > LW: lc.erase(q)
	for i in LW:
		for j in LW:
			var q := o + Vector2i(i, j); if not li.has(q): continue
			if not lc.has(q):
				var e: Array = li[q]; f.seek(int(e[2])); var a := Image.new(); a.load_webp_from_buffer(f.get_buffer(int(e[3]))); a.convert(Image.FORMAT_RGBA8); var b := Image.new(); b.load_webp_from_buffer(f.get_buffer(int(e[4]))); b.convert(Image.FORMAT_L8)
				var d := a.get_data(); var s := b.get_data(); for n in s.size(): d[n * 4 + 3] = s[n]
				lc[q] = Image.create_from_data(200, 200, false, Image.FORMAT_RGBA8, d)
			im.blit_rect(lc[q], Rect2i(0, 0, 200, 200), Vector2i(i * 200, j * 200))
	var N := LW * 40; var h := PackedFloat32Array(); h.resize(N * N); var base := G.height(lto.x * CH + 100, lto.y * CH + 100)
	for j in N: for i in N: h[j * N + i] = G.height(o.x * CH + (i + .5) * 5.0, o.y * CH + (j + .5) * 5.0) - base
	var hi := Image.create_from_data(N, N, false, Image.FORMAT_RF, h.to_byte_array()); hi.convert(Image.FORMAT_RH); limg = im; lhi = hi; lbase = base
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
	env.ambient_light_sky_contribution = lerpf(.70, .25, ni); env.ambient_light_color = Color(.60, .585, .56).lerp(Color(.22, .26, .42), ni); env.ambient_light_energy = lerpf(1.12, 1.7, ni) * (1.75 if gl else 1.0); if gl: sun.light_energy *= .72
	env.fog_density = lerpf(.00016, .0020, G.rain) + cloud * .00012 + dusk * .00012
	var fc := Color(.68, .75, .82).lerp(Color(.85, .58, .42), dusk * .7).lerp(Color(.02, .025, .04), ni); env.fog_light_color = fc.lerp(Color(.5, .53, .57) * lerpf(1, .06, ni), cloud * .5); env.fog_sun_scatter = .16; var mist := smoothstep(4.6, 5.6, G.hour) * (1.0 - smoothstep(7.4, 9.6, G.hour)) * (1.0 - G.rain); env.fog_height = 104.0; env.fog_height_density = maxf(mist * .030, G.rain * .002)
	sky_t -= dt
	if sky_t < 0:
		sky_t = 2.5; skym.set_shader_parameter("sund", d); skym.set_shader_parameter("dusk", dusk); skym.set_shader_parameter("dark", ni); skym.set_shader_parameter("cloud", cloud); skym.set_shader_parameter("off", fmod(G.hour * .012, 1.0)); skym.set_shader_parameter("haze", Vector3(env.fog_light_color.r, env.fog_light_color.g, env.fog_light_color.b))
		var sk := ["few", "fair", "broken", "grey", "storm"]; var q := clampf(remap(cloud, .25, .95, 0, 3), 0, 3) + smoothstep(.1, .5, G.rain); var a0 := mini(int(q), 3); if a0 != sky_a: sky_a = a0; skym.set_shader_parameter("ta", load("res://sky/%s.png" % sk[a0])); skym.set_shader_parameter("tb", load("res://sky/%s.png" % sk[a0 + 1]))
		RenderingServer.global_shader_parameter_set("skyt", load("res://sky/%s.png" % (sk[a0 + 1] if q - a0 > .5 else sk[a0]))); RenderingServer.global_shader_parameter_set("skyp", Vector4(.5 + fmod(G.hour * .012, 1.0) - atan2(d.z, d.x) / TAU, lerpf(1.0, .75, cloud) * lerpf(1.0, .04, ni), dusk, 0))
		skym.set_shader_parameter("mixab", smoothstep(.15, .85, q - a0))
	RenderingServer.global_shader_parameter_set("night", ni); RenderingServer.global_shader_parameter_set("wet", wat); RenderingServer.global_shader_parameter_set("raining", G.rain); var sc := sun.light_color * sun.light_energy * maxf(sd.y, 0.0) * .30; RenderingServer.global_shader_parameter_set("sunc", Vector3(sc.r, sc.g, sc.b)); RenderingServer.global_shader_parameter_set("wind", 1.0 + cloud + G.rain * 1.5)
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
