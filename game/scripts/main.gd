extends Node3D
var offroad := false
var sm_mat: StandardMaterial3D
var flash: OmniLight3D
var tr: Array = []; var tri := 0
var holes: MultiMesh; var hi := 0
var skids: MultiMesh; var si := 0
var fxp: Array = []; var fxi := 0
var cash: Array = []
var started := false; var start_at := 0   # 0 Longridge, 1 Grimsargh green, 2 the party house
var ftex: ImageTexture
func _ready() -> void:
	G.main = self; process_mode = Node.PROCESS_MODE_PAUSABLE
	var cl := CanvasLayer.new(); add_child(cl); G.hud = preload("res://scripts/hud.gd").new(); cl.add_child(G.hud); G.hud.loading(0.02); await get_tree().process_frame; await get_tree().process_frame
	start_at = await G.hud.choose(); G.hud.loading(.04); await get_tree().process_frame; await get_tree().process_frame
	G.load_data(); G.hud.loading(.1); await get_tree().process_frame
	var mk: Dictionary = G.jload("res://data/gw/world.json").marks; var pa: Array = mk.party; var pn := Vector3(sin(pa[3]), 0, cos(pa[3])); var pr := Vector3(pn.z, 0, -pn.x)
	G.spots = {"lon": [Vector3(-330, 0, -178), -2.1], "park": [Vector3(692, 0, -676), PI / 2], "grim": [Vector3(-2303, 0, 2811), 1.95], "party": [Vector3(pa[0], 0, pa[2]) + pn * 9.6 + pr * 1.2, pa[3]]}
	G.world = preload("res://scripts/world.gd").new(); add_child(G.world); G.world.setup_env(); var hs: Array = G.spots[["lon", "grim", "party"][start_at]]; await G.world.load_world(func(p): G.hud.loading(p), hs[0])
	G.hour = float(G.data.set.get("hour", 10.5)); fx_setup(); apply_gfx()
	G.garage = preload("res://scripts/garage.gd").new(); add_child(G.garage)
	G.missions = preload("res://scripts/missions.gd").new()
	G.player = preload("res://scripts/player.gd").new(); add_child(G.player); G.player.teleport(hs[0] + (Vector3(-1.5, 0, 2.6) if start_at == 0 else Vector3.ZERO)); G.player.yaw = hs[1]
	add_child(G.missions); G.traffic = preload("res://scripts/traffic.gd").new(); add_child(G.traffic); G.life = preload("res://scripts/life.gd").new(); add_child(G.life); G.camp = preload("res://scripts/camp.gd").new(); add_child(G.camp); G.party = preload("res://scripts/party.gd").new(); add_child(G.party); apply_gfx()
	started = true; G.hud.start(); G.crumb("playing"); Upd.good()
	if "--test" in OS.get_cmdline_user_args(): add_child(load("res://tools/autotest.gd" if not OS.get_cmdline_user_args()[-1] in ["handling", "tow", "guns", "busy", "hgv", "ghost", "folk", "lift", "bar", "pix", "pix2", "pix3", "gfx", "rec", "grim", "gpix", "party", "gdrive", "gui"] else "res://tools/ltest.gd").new())
func apply_gfx() -> void:
	sc3 = 0; var g := int(G.data.set.gfx); var vp := get_viewport(); vp.scaling_3d_scale = [.6, .75, .9, 1.0][g]; vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR; vp.msaa_3d = Viewport.MSAA_DISABLED if g == 0 else Viewport.MSAA_2X if g < 3 else Viewport.MSAA_4X
	G.world.sun.shadow_enabled = g > 0; G.world.sun.directional_shadow_max_distance = [40, 70, 110, 150][g]; G.world.env.glow_enabled = g > 0; RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM][g]); RenderingServer.directional_shadow_atlas_set_size([1024, 1536, 2048, 4096][g], true)
	var tr: float = [150, 172, 215, 240][g]; for q in get_tree().get_nodes_in_group("tnear"): q.visibility_range_end = tr
	for q in get_tree().get_nodes_in_group("tfar"): q.visibility_range_begin = tr
	for q in get_tree().get_nodes_in_group("fine"): q.visibility_range_end = [170, 195, 230, 270][g]
	if G.traffic: G.traffic.max_cars = [16, 26, 32, 40][g]; G.traffic.max_peds = [24, 40, 54, 70][g]
	Engine.max_fps = 60; AudioServer.set_bus_volume_db(0, linear_to_db(maxf(G.data.set.vol, .001)))
var ft := 0.0; var fc := 0; var sc3 := 0.0
func auto_res(dt: float) -> void: # hold a smooth frame rate by nudging the 3D resolution
	ft += dt; fc += 1
	if ft < 1.5: return
	var fps := fc / ft; ft = 0; fc = 0; var top: float = [.6, .75, .9, 1.0][int(G.data.set.gfx)]
	if sc3 <= 0: sc3 = top
	if G.traffic: G.traffic.thin = clampf(G.traffic.thin - .12 if fps < 27 else (G.traffic.thin + .04 if fps > 46 else G.traffic.thin), .4, 1.0)
	sc3 = clampf(sc3 - .06 if fps < 42 else (sc3 + .03 if fps > 56 else sc3), .45, top); get_viewport().scaling_3d_scale = sc3
var beat_t := 0.0
func _process(dt: float) -> void:
	if not started: return
	beat_t -= dt; if beat_t < 0: beat_t = 5.0; G.beat()
	if OS.has_feature("mobile"): auto_res(dt)
	if Engine.get_process_frames() % 15 == 0: var r := G.nearest_road(G.player.global_position, 0); offroad = r.d > (G.edges[r.e].w / 2 + 3 if r.e >= 0 else 0.0)
	smoke_tick(); flash.light_energy = move_toward(flash.light_energy, 0, dt * 60)
	for t in tr: if t.visible: t.set_meta("t", t.get_meta("t") - dt); if t.get_meta("t") < 0: t.visible = false
	for c in guns.duplicate():
		if not is_instance_valid(c): guns.erase(c); continue
		c.rotation.y += dt * 2; if c.global_position.distance_to(G.player.global_position) < 1.8: var w: String = c.get_meta("w"); var n: int = G.WEAPONS[w].mag * 2; G.data.weapons[w] = int(G.data.weapons.get(w, 0)) + n; G.toast.emit("%s  +%d" % [G.WEAPONS[w].n, n], false); Sfx.ui("reload"); guns.erase(c); c.queue_free()
	for c in cash.duplicate():
		if not is_instance_valid(c): cash.erase(c); continue
		c.rotation.y += dt * 2; if c.global_position.distance_to(G.player.global_position) < 1.7: G.pay(c.get_meta("n"), ""); G.hud.money_pop(c.get_meta("n")); Sfx.ui("cash"); cash.erase(c); c.queue_free()
func pmat(col: Color, add := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.vertex_color_use_as_albedo = true; m.albedo_texture = ftex; m.albedo_color = col; if add: m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return m
func parts(n: int, life: float, size: float, col: Color, vmin: float, vmax: float, spread: float, grav: float, one: bool, add := false, grow := 1.0) -> CPUParticles3D:
	# CPU particles, all created at load: making GPU emitters mid-game is a crash risk on Mali phones
	var p := CPUParticles3D.new(); p.emitting = false; p.amount = n; p.lifetime = life; p.one_shot = one; p.explosiveness = .95 if one else 0.0; p.local_coords = false; p.direction = Vector3.UP; p.spread = spread; p.initial_velocity_min = vmin; p.initial_velocity_max = vmax; p.gravity = Vector3(0, grav, 0); p.scale_amount_min = .6; p.scale_amount_max = 1.3; p.angle_max = 360; p.color = col
	var cv := Curve.new(); cv.max_value = 8; cv.add_point(Vector2(0, 1)); cv.add_point(Vector2(1, grow)); p.scale_amount_curve = cv; var gr := Gradient.new(); gr.set_color(0, Color(1, 1, 1, 1)); gr.set_color(1, Color(1, 1, 1, 0)); p.color_ramp = gr
	var q := QuadMesh.new(); q.size = Vector2(size, size); q.material = pmat(Color.WHITE, add); p.mesh = q; p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(p); return p
var smokes: Array = []; var smoke_car: Array = []; var tyres: Array = []; var tyi := 0; var booms: Array = []; var bmi := 0
func take_smoke(c: Node3D) -> int:
	for i in smokes.size():
		if not is_instance_valid(smoke_car[i]): smoke_car[i] = c; smokes[i].color = Color(.12, .12, .12, .6); smokes[i].emitting = true; return i
	return -1
func take_smoke_at(_n: Node3D) -> void: pass
func drop_smoke(c: Node3D) -> void:
	for i in smokes.size(): if is_instance_valid(smoke_car[i]) and smoke_car[i] == c: smoke_car[i] = null; smokes[i].emitting = false
func smoke_tick() -> void:
	for i in smokes.size():
		if is_instance_valid(smoke_car[i]): smokes[i].global_position = smoke_car[i].to_global(Vector3(0, smoke_car[i].info.hood, -smoke_car[i].info.L * .36))
		elif smokes[i].emitting: smokes[i].emitting = false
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
		var o := MultiMeshInstance3D.new(); o.multimesh = mm; o.custom_aabb = AABB(Vector3(-4500, -100, -2500), Vector3(7000, 600, 7500)); o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(o); return mm
	holes = mk.call(80, Vector2(.09, .09), Color(.02, .02, .02, .9)); skids = mk.call(500, Vector2(.20, .62), Color(.01, .01, .01, .5))
	for i in 10: var p := parts(10, .5, .06, Color(1, .75, .3), 2, 6, 70, -12, true, true, .3); fxp.append(p)
	for i in 5: var p := parts(7, .6, .22, Color(.3, .02, .02), .5, 1.6, 90, -5, true, false, 2.0); fxp.append(p)
	for i in 5: smokes.append(parts(26, 2.4, .7, Color(.12, .12, .12, .6), 1.0, 2.2, 14, 1.2, false, false, 4.0)); smoke_car.append(null)
	for i in 8: tyres.append(parts(5, 1.3, .8, Color(.8, .8, .82, .22), .4, 1.2, 60, .6, true, false, 3.5))
	for i in 3: booms.append([parts(22, .9, 2.6, Color(1, .55, .15), 3, 9, 80, 1, true, true, 2.2), parts(18, 3.2, 2.4, Color(.06, .06, .06, .8), 2, 6, 60, 1.5, true, false, 3.5), parts(30, 1.3, .16, Color(1, .7, .3), 8, 18, 85, -14, true, true, .3)])
func sparks(at: Vector3, _n: int) -> void: fxi = (fxi + 1) % 10; fxp[fxi].global_position = at; fxp[fxi].restart()
func puff(at: Vector3, _c: Color) -> void: var p: CPUParticles3D = fxp[10 + randi() % 5]; p.global_position = at; p.restart()
func skid(c) -> void:
	for i in [2, 3]:
		var p: Vector3 = c.to_global(c.wp(i)); var y := G.height(p.x, p.z) - .085; if G.garage.inside: y = G.garage.Y + .02
		var v: Vector3 = c.linear_velocity; si = (si + 1) % 500; var e := 1.0; var n := Vector3(G.height(p.x - e, p.z) - G.height(p.x + e, p.z), 2 * e, G.height(p.x, p.z - e) - G.height(p.x, p.z + e)).normalized() if not G.garage.inside else Vector3.UP
		skids.set_instance_transform(si, Transform3D(Basis(Quaternion(Vector3.UP, n)) * Basis(Vector3.UP, atan2(v.x, v.z)).scaled(Vector3(1, 1, clampf(v.length() / 9, .8, 2.6))), Vector3(p.x, y, p.z)))
	if randf() < .35: tyi = (tyi + 1) % 8; tyres[tyi].global_position = c.to_global(c.wp(2 + randi() % 2)) - Vector3.UP * .2; tyres[tyi].restart()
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
	G.crumb("explosion"); bmi = (bmi + 1) % 3
	for p in booms[bmi]: p.global_position = at; p.restart()
	flash.global_position = at + Vector3.UP; flash.light_energy = 40; flash.omni_range = 26; get_tree().create_timer(.8).timeout.connect(func(): flash.omni_range = 9); Sfx.play3d("boom", at, 8); G.player.shake(clampf(9.0 / maxf(at.distance_to(G.player.global_position), 1), 0, .7))
func blast(at: Vector3, r: float, d: float, src) -> void:
	for p in get_tree().get_nodes_in_group("peds"): var q: Vector3 = p.global_position - at; if q.length() < r: p.knock(q.normalized() * 11 + Vector3.UP * 5, d * (1 - q.length() / r), true)
	for c in get_tree().get_nodes_in_group("cars"): var q: Vector3 = c.global_position - at; if c != src and q.length() < r: c.freeze = false; c.apply_central_impulse((q.normalized() + Vector3.UP * .6) * c.mass * 6 * (1 - q.length() / r)); c.hurt(d * 5 * (1 - q.length() / r), null)
	var q: Vector3 = G.player.global_position - at; if q.length() < r and G.player.car == null: G.player.knock(q.normalized() * 9, d * .7 * (1 - q.length() / r))
var guns: Array = []
func drop_gun(at: Vector3, w: String) -> void:
	var m := MeshInstance3D.new(); m.mesh = load("res://scripts/person.gd").gun_mesh(w); m.scale = Vector3.ONE * 1.25; m.set_meta("w", w); add_child(m); m.global_position = at + Vector3.UP * .4; m.rotation.z = .5; guns.append(m); if guns.size() > 12: guns[0].queue_free(); guns.pop_front()
func wash(at: Vector3, big: bool) -> void: tyi = (tyi + 1) % 8; var p: CPUParticles3D = tyres[tyi]; p.global_position = at; p.scale_amount_max = 2.0 if big else 1.0; p.restart()
func splash(at: Vector3) -> void:
	for i in 3: fxi = (fxi + 1) % 10; wash(at + Vector3(randf_range(-1, 1), .3, randf_range(-1, 1)), true)
func drop_cash(at: Vector3, n: int) -> void:
	var m := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(.24, .06, .13); var mt := StandardMaterial3D.new(); mt.albedo_color = Color(.55, .35, .6); mt.emission_enabled = true; mt.emission = Color(.3, .15, .35); b.material = mt; m.mesh = b; m.set_meta("n", n); add_child(m); m.global_position = at + Vector3.UP * .35; cash.append(m); if cash.size() > 12: cash[0].queue_free(); cash.pop_front()
func _notification(w: int) -> void:
	# losing focus comes first and always arrives; a swipe from the recent-apps list can end the game before the pause message does
	if w == NOTIFICATION_APPLICATION_FOCUS_OUT or w == NOTIFICATION_APPLICATION_PAUSED or w == NOTIFICATION_WM_CLOSE_REQUEST: G.crumb("clean")
	if (w == NOTIFICATION_APPLICATION_FOCUS_OUT or w == NOTIFICATION_APPLICATION_PAUSED) and G.hud and G.hud.choosing: Upd.good() # put away at the start screen: nothing wrong with it
	if (w == NOTIFICATION_APPLICATION_FOCUS_IN or w == NOTIFICATION_APPLICATION_RESUMED) and not G.crumbs.is_empty() and G.crumbs[-1].ends_with("clean"): G.crumb("resumed")
	if w == NOTIFICATION_APPLICATION_FOCUS_OUT or w == NOTIFICATION_APPLICATION_PAUSED or w == NOTIFICATION_WM_CLOSE_REQUEST:
		if G.player: G.data.hp = G.player.hp; G.data.set.hour = G.hour; G.save_game()
	if w == NOTIFICATION_WM_GO_BACK_REQUEST and started: G.hud.toggle_pause()
