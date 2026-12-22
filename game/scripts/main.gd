extends Node3D
var offroad := false
var sm_mat: StandardMaterial3D
var flash: OmniLight3D
var tr: Array = []; var tri := 0
var holes: MultiMesh; var hi := 0
var skids: MultiMesh; var si := 0
var fxp: Array = []; var fxi := 0
var cash: Array = []
var started := false
var ftex: ImageTexture
func _ready() -> void:
	G.main = self; process_mode = Node.PROCESS_MODE_PAUSABLE
	var cl := CanvasLayer.new(); add_child(cl); G.hud = preload("res://scripts/hud.gd").new(); cl.add_child(G.hud); G.hud.loading(0.02); await get_tree().process_frame; await get_tree().process_frame
	G.load_data(); G.hud.loading(.1); await get_tree().process_frame
	G.world = preload("res://scripts/world.gd").new(); add_child(G.world); G.world.setup_env(); await G.world.load_world(func(p): G.hud.loading(p))
	G.hour = float(G.data.set.get("hour", 10.5)); fx_setup(); apply_gfx()
	G.garage = preload("res://scripts/garage.gd").new(); add_child(G.garage)
	G.missions = preload("res://scripts/missions.gd").new()
	G.player = preload("res://scripts/player.gd").new(); add_child(G.player); var a = G.garage.door_pos() if G.data.mission > 0 else Vector3(-330, 0, -178); G.player.teleport(a); G.player.yaw = -2.1
	add_child(G.missions); G.traffic = preload("res://scripts/traffic.gd").new(); add_child(G.traffic); apply_gfx()
	await warm_fx(); started = true; G.hud.start(); last_time()
	if "--test" in OS.get_cmdline_user_args(): add_child(load("res://tools/autotest.gd").new())
func apply_gfx() -> void:
	var g := int(G.data.set.gfx); var vp := get_viewport(); vp.scaling_3d_scale = [.6, .75, .9, 1.0][g]; vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR; vp.msaa_3d = Viewport.MSAA_DISABLED if g == 0 else Viewport.MSAA_2X if g < 3 else Viewport.MSAA_4X
	G.world.sun.shadow_enabled = g > 0; G.world.sun.directional_shadow_max_distance = [40, 70, 110, 150][g]; G.world.env.glow_enabled = g > 0; RenderingServer.directional_shadow_atlas_set_size([1024, 1536, 2048, 4096][g], true)
	if G.traffic: G.traffic.max_cars = [8, 11, 14, 18][g]; G.traffic.max_peds = [10, 15, 22, 30][g]
	Engine.max_fps = 60; AudioServer.set_bus_volume_db(0, linear_to_db(maxf(G.data.set.vol, .001)))
func _process(dt: float) -> void:
	if not started: return
	if Engine.get_process_frames() % 15 == 0: var r := G.nearest_road(G.player.global_position, 0); offroad = r.d > (G.edges[r.e].w / 2 + 3 if r.e >= 0 else 0.0)
	flash.light_energy = move_toward(flash.light_energy, 0, dt * 60)
	for t in tr: if t.visible: t.set_meta("t", t.get_meta("t") - dt); if t.get_meta("t") < 0: t.visible = false
	for c in cash.duplicate():
		if not is_instance_valid(c): cash.erase(c); continue
		c.rotation.y += dt * 2; if c.global_position.distance_to(G.player.global_position) < 1.7: G.pay(c.get_meta("n"), ""); G.hud.money_pop(c.get_meta("n")); Sfx.ui("cash"); cash.erase(c); c.queue_free()
func pmat(col: Color, add := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.vertex_color_use_as_albedo = true; m.albedo_texture = ftex; m.albedo_color = col; if add: m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return m
var pres := {}
# Particle materials, curves and meshes are made once and shared. Creating and freeing them during a crash is what phone graphics drivers cope with worst.
func pproc(size: float, col: Color, vmin: float, vmax: float, spread: float, grav: float, add: bool, grow: float) -> Array:
	var key := [size, col, vmin, vmax, spread, grav, add, grow]
	if pres.has(key): return pres[key]
	var m := ParticleProcessMaterial.new(); m.direction = Vector3.UP; m.spread = spread; m.initial_velocity_min = vmin; m.initial_velocity_max = vmax; m.gravity = Vector3(0, grav, 0); m.scale_min = .6; m.scale_max = 1.3; m.angle_max = 360; m.color = col
	var c := CurveTexture.new(); var cv := Curve.new(); cv.max_value = 8; cv.add_point(Vector2(0, 1)); cv.add_point(Vector2(1, grow)); c.curve = cv; m.scale_curve = c; var g := GradientTexture1D.new(); var gr := Gradient.new(); gr.set_color(0, Color(1, 1, 1, 1)); gr.set_color(1, Color(1, 1, 1, 0)); g.gradient = gr; m.color_ramp = g
	if not pres.has(add): pres[add] = pmat(Color.WHITE, add)
	var q := QuadMesh.new(); q.size = Vector2(size, size); q.material = pres[add]; pres[key] = [m, q]; return pres[key]
func parts(n: int, life: float, size: float, col: Color, vmin: float, vmax: float, spread: float, grav: float, one: bool, add := false, grow := 1.0) -> GPUParticles3D:
	var r := pproc(size, col, vmin, vmax, spread, grav, add, grow); var p := GPUParticles3D.new(); p.amount = n; p.lifetime = life; p.one_shot = one; p.explosiveness = .95 if one else 0.0; p.emitting = false; p.process_material = r[0]; p.draw_pass_1 = r[1]; p.visibility_aabb = AABB(Vector3(-15, -15, -15), Vector3(30, 30, 30)); return p
func fx_setup() -> void:
	var fn := FastNoiseLite.new(); fn.frequency = .035; fn.fractal_octaves = 4; var im := Image.create(96, 96, true, Image.FORMAT_RGBA8)
	for y in 96:
		for x in 96: var r := Vector2(x - 47.5, y - 47.5).length() / 47.5; var a := clampf((1.0 - r) * 1.7, 0, 1) * clampf(.62 + fn.get_noise_2d(x, y) * 1.5 - r * .35, 0, 1); var l := clampf(.72 + fn.get_noise_2d(x + 200, y) * .7, 0, 1); im.set_pixel(x, y, Color(l, l, l, a))
	im.generate_mipmaps(); ftex = ImageTexture.create_from_image(im)
	flash = OmniLight3D.new(); flash.light_color = Color(1, .75, .4); flash.omni_range = 9; flash.light_energy = 0; add_child(flash)
	for i in 14:
		var t := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(.008, .008, 1); var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = Color(2.4, 1.8, .9, .55); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; b.material = m; t.mesh = b; t.visible = false; t.set_meta("t", 0.0); t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(t); tr.append(t)
	var mk := func(n: int, sz: Vector2, col: Color) -> MultiMesh:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; var q := QuadMesh.new(); q.size = sz; q.orientation = PlaneMesh.FACE_Y; var m := StandardMaterial3D.new(); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.albedo_color = col; m.roughness = 1; q.material = m; mm.mesh = q; mm.instance_count = n
		for i in n: mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * .001), Vector3(0, -900, 0)))
		var o := MultiMeshInstance3D.new(); o.multimesh = mm; o.custom_aabb = AABB(Vector3(-2500, -100, -2500), Vector3(5000, 600, 5000)); o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(o); return mm
	holes = mk.call(80, Vector2(.09, .09), Color(.02, .02, .02, .9)); skids = mk.call(500, Vector2(.20, .62), Color(.01, .01, .01, .5))
	for i in 10: var p := parts(10, .5, .06, Color(1, .75, .3), 2, 6, 70, -12, true, true, .3); add_child(p); fxp.append(p)
	for i in 5: var p := parts(7, .6, .22, Color(.3, .02, .02), .5, 1.6, 90, -5, true, false, 2.0); add_child(p); fxp.append(p)
	for i in 8: var p := parts(26, 2.4, .7, Color(.12, .12, .12, .6), 1.0, 2.2, 14, 1.2, false, false, 4.0); add_child(p); smk.append(p); smk_o.append(null)
	for i in 8: var p := parts(5, 1.3, .8, Color(.8, .8, .82, .22), .4, 1.2, 60, .6, true, false, 3.5); add_child(p); tyre.append(p)
	for i in 3:
		var set_ := []
		for q in [[22, .9, 2.6, Color(1, .55, .15), 3, 9, 80, 1, true, 2.2], [18, 3.2, 2.4, Color(.06, .06, .06, .8), 2, 6, 60, 1.5, false, 3.5], [30, 1.3, .16, Color(1, .7, .3), 8, 18, 85, -14, true, .3]]:
			var p := parts(q[0], q[1], q[2], q[3], q[4], q[5], q[6], q[7], true, q[8], q[9]); add_child(p); set_.append(p)
		booms.append(set_)
	smoke_fire = pproc(.7, Color(1, .45, .1), 1.0, 2.2, 14, 1.2, false, 4.0)[0]; smoke_grey = smk[0].process_material
var smk := []; var smk_o := []; var smki := 0; var tyre := []; var tyi := 0; var booms := []; var bmi := 0; var smoke_fire: Material; var smoke_grey: Material
# Draw every effect once behind the loading screen, so nothing has to be prepared at the moment of impact.
func warm_fx() -> void:
	var cam := get_viewport().get_camera_3d(); if cam == null: return
	var at := cam.global_position - cam.global_basis.z * 7.0; var all := fxp + smk + tyre
	for b in booms: all += b
	for p in all: p.global_position = at; p.restart(); p.emitting = true
	smk[0].process_material = smoke_fire
	for i in 12: await get_tree().process_frame
	smk[0].process_material = smoke_grey
	for p in all: p.emitting = false; p.global_position = Vector3(0, -500, 0)
func take_smoke(c) -> GPUParticles3D:
	var k := smk_o.find(null)
	if k < 0: smki = (smki + 1) % smk.size(); k = smki; if is_instance_valid(smk_o[k]): smk_o[k].smoke = null
	smk_o[k] = c; smk[k].process_material = smoke_grey; smk[k].emitting = true; return smk[k]
func free_smoke(p) -> void:
	var k := smk.find(p); if k >= 0: smk_o[k] = null; smk[k].emitting = false
func sparks(at: Vector3, _n: int) -> void: fxi = (fxi + 1) % 10; fxp[fxi].global_position = at; fxp[fxi].restart()
func puff(at: Vector3, _c: Color) -> void: var p: GPUParticles3D = fxp[10 + randi() % 5]; p.global_position = at; p.restart()
func skid(c) -> void:
	for i in [2, 3]:
		var p: Vector3 = c.to_global(c.wp(i)); var y := G.height(p.x, p.z) - .085; if G.garage.inside: y = G.garage.Y + .02
		var v: Vector3 = c.linear_velocity; si = (si + 1) % 500; var e := 1.0; var n := Vector3(G.height(p.x - e, p.z) - G.height(p.x + e, p.z), 2 * e, G.height(p.x, p.z - e) - G.height(p.x, p.z + e)).normalized() if not G.garage.inside else Vector3.UP
		skids.set_instance_transform(si, Transform3D(Basis(Quaternion(Vector3.UP, n)) * Basis(Vector3.UP, atan2(v.x, v.z)).scaled(Vector3(1, 1, clampf(v.length() / 9, .8, 2.6))), Vector3(p.x, y, p.z)))
	if randf() < .35: tyi = (tyi + 1) % tyre.size(); tyre[tyi].global_position = c.to_global(c.wp(2 + randi() % 2)) - Vector3.UP * .2; tyre[tyi].restart()
	Sfx.skid(c)
func bullet_hole(p: Vector3, n: Vector3) -> void:
	hi = (hi + 1) % 80; holes.set_instance_transform(hi, Transform3D(Basis(Quaternion(Vector3.UP, n)) if n.y > -.99 else Basis(), p + n * .015)); sparks(p, 2)
func shot_fx(a: Vector3, b: Vector3, w: String, snd := true) -> void:
	flash.global_position = a; flash.light_energy = 5; tri = (tri + 1) % 14; var t: MeshInstance3D = tr[tri]; var d := b - a; var l := d.length(); if l > .5: var sl := minf(l, 9.0); var so := randf_range(0, maxf(l - sl, 0)); t.global_transform = Transform3D(Basis.looking_at(d / l, Vector3.UP if absf(d.y / l) < .99 else Vector3.RIGHT).scaled_local(Vector3(1, 1, sl)), a + d / l * (so + sl / 2)); t.visible = true; t.set_meta("t", .03)
	if snd and a.distance_to(G.player.global_position) > 3: Sfx.gun(w, a)
func gunfire(at: Vector3) -> void:
	for p in get_tree().get_nodes_in_group("peds"): if p.global_position.distance_to(at) < 38: p.scare(p.global_position - at)
	for c in get_tree().get_nodes_in_group("cars"): if c.mode == "ai" and c.global_position.distance_to(at) < 22: c.flee = true; c.cruise = 24
	G.crime(.05, at)
func boom(at: Vector3) -> void:
	bmi = (bmi + 1) % booms.size()
	for p in booms[bmi]: p.global_position = at; p.restart()
	flash.global_position = at + Vector3.UP; flash.light_energy = 40; flash.omni_range = 26; get_tree().create_timer(.8).timeout.connect(func(): flash.omni_range = 9); Sfx.play3d("boom", at, 8); G.player.shake(clampf(9.0 / maxf(at.distance_to(G.player.global_position), 1), 0, .7))
func blast(at: Vector3, r: float, d: float, src) -> void:
	for p in get_tree().get_nodes_in_group("peds"): var q: Vector3 = p.global_position - at; if q.length() < r: p.knock(q.normalized() * 11 + Vector3.UP * 5, d * (1 - q.length() / r), true)
	for c in get_tree().get_nodes_in_group("cars"): var q: Vector3 = c.global_position - at; if c != src and q.length() < r: c.freeze = false; c.apply_central_impulse((q.normalized() + Vector3.UP * .6) * c.mass * 6 * (1 - q.length() / r)); c.hurt(d * 5 * (1 - q.length() / r), null)
	var q: Vector3 = G.player.global_position - at; if q.length() < r and G.player.car == null: G.player.knock(q.normalized() * 9, d * .7 * (1 - q.length() / r))
func drop_cash(at: Vector3, n: int) -> void:
	var m := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(.24, .06, .13); var mt := StandardMaterial3D.new(); mt.albedo_color = Color(.55, .35, .6); mt.emission_enabled = true; mt.emission = Color(.3, .15, .35); b.material = mt; m.mesh = b; m.set_meta("n", n); add_child(m); m.global_position = at + Vector3.UP * .35; cash.append(m); if cash.size() > 12: cash[0].queue_free(); cash.pop_front()
func _notification(w: int) -> void:
	if w == NOTIFICATION_APPLICATION_PAUSED or w == NOTIFICATION_WM_CLOSE_REQUEST:
		if G.player: G.data.hp = G.player.hp; G.data.set.hour = G.hour; G.save_game()
		if w == NOTIFICATION_APPLICATION_PAUSED or w == NOTIFICATION_WM_CLOSE_REQUEST: note("")
	if w == NOTIFICATION_WM_GO_BACK_REQUEST and started: G.hud.toggle_pause()
# A one-line diary of the last big event, wiped on a normal exit. If the game dies, the next start says what was happening.
func note(t: String) -> void:
	var f := FileAccess.open("user://last_event.txt", FileAccess.WRITE); if f: f.store_string(t); f.close()
func last_time() -> void:
	var t := FileAccess.get_file_as_string("user://last_event.txt") if FileAccess.file_exists("user://last_event.txt") else ""
	note(""); if t != "": await get_tree().create_timer(3).timeout; G.toast.emit("The game stopped last time: " + t, true)
