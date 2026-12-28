extends Node3D
# "The Tunnel": the bricked-up quarry railway tunnel under Longridge, now a 48-bay garage.
const Y := -400.0
const BAYS := 24
const STEP := 4.4
const W := 13.0
const LEN := BAYS * STEP + 14.0
var inside := false
var room := Node3D.new()
var shown: Array = []
var doors := [Vector2(-420, -272), Vector2(-905, 893)]
var turn: Node3D
var preview: Node3D
var came := 0
var tabl: MeshInstance3D
var mk: Array = []
func door_pos(i := 0) -> Vector3: return Vector3(doors[i].x, 0, doors[i].y)
func _ready() -> void:
	for i in 2: var r := G.nearest_road(door_pos(i), 3); var n := Vector3(-r.dir.z, 0, r.dir.x); doors[i] = Vector2(r.pos.x + n.x * 1.0, r.pos.z + n.z * 1.0); mk.append(G.missions_marker(self, door_pos(i), Color(.2, .75, 1), 3.2))
	add_child(room); room.position = Vector3(0, Y, 0); room.visible = false; build()
func arr_mesh(v: PackedVector3Array, n: PackedVector3Array, u: PackedVector2Array, layer: float, col: Color) -> ArrayMesh:
	var a := []; a.resize(Mesh.ARRAY_MAX); var u2 := PackedVector2Array(); var c := PackedColorArray(); for i in v.size(): u2.append(Vector2(layer, 0)); c.append(col)
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_TEX_UV] = u; a[Mesh.ARRAY_TEX_UV2] = u2; a[Mesh.ARRAY_COLOR] = c; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return m
func mi(m: Mesh, mat: Material, p := Vector3.ZERO) -> MeshInstance3D: var o := MeshInstance3D.new(); o.mesh = m; o.material_override = mat; o.position = p; room.add_child(o); return o
func glow(c: Color, e: float) -> StandardMaterial3D: var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = Color(c.r * e, c.g * e, c.b * e); return m
func build() -> void:
	var fl := StandardMaterial3D.new(); fl.albedo_color = Color(.27, .27, .27); fl.roughness = .2; fl.metallic = .1; fl.metallic_specular = .7; var line := glow(Color(.9, .7, .1), .8); var seg := LEN / 14.0
	for s in 14:
		var z0 := -LEN / 2 + s * seg; var pm := PlaneMesh.new(); pm.size = Vector2(W * 2, seg); mi(pm, fl, Vector3(0, 0, z0 + seg / 2))
		var v := PackedVector3Array(); var n := PackedVector3Array(); var u := PackedVector2Array(); var N := 18
		var pt := func(i: int) -> Vector2: var a := PI * i / N; return Vector2(-cos(a) * W, sin(a) * 7.4 + 1.6) if i > 0 and i < N else Vector2(-cos(a) * W, 0.0)
		for i in N:
			var a: Vector2 = pt.call(i); var b: Vector2 = pt.call(i + 1); var no := Vector3(-(a.x + b.x) / W, -(a.y + b.y) / 9.0, 0).normalized(); var l0 := i * 1.7; var l1 := l0 + a.distance_to(b)
			for q in [[a, z0, l0], [b, z0 + seg, l1], [b, z0, l1], [a, z0, l0], [a, z0 + seg, l0], [b, z0 + seg, l1]]: v.append(Vector3(q[0].x, q[0].y, q[1])); n.append(no); u.append(Vector2(q[1] / 3.0, -q[2] / 3.0))
		var m := arr_mesh(v, n, u, 6.0, Color(.62, .6, .58)); var o := mi(m, G.mats.town.duplicate()); o.material_override.set("shader", cull_off())
		# rib + light
		var N2 := 18
		if s > 0:
			for i in N2: var a: Vector2 = pt.call(i); var b: Vector2 = pt.call(i + 1); var bx := BoxMesh.new(); bx.size = Vector3(a.distance_to(b) + .1, .4, .7); var r := mi(bx, steel(), Vector3((a.x + b.x) / 2 * .985, (a.y + b.y) / 2 * .985, z0)); r.rotation.z = (b - a).angle()
		for x in [-3.4, 3.4]: var lb := BoxMesh.new(); lb.size = Vector3(.16, .06, seg * .72); mi(lb, glow(Color(1, .96, .9), 3.2), Vector3(x, 7.1, z0 + seg / 2))
		if s % 2 == 0 or s == 13: var l := OmniLight3D.new(); l.position = Vector3(0, 6.2, z0 + seg / 2); l.omni_range = 19; l.light_energy = 4.2; l.light_specular = .35; l.light_color = Color(1, .94, .86); l.omni_attenuation = .8; room.add_child(l)
	for i in BAYS + 1:
		for sx in [-1, 1]: var b := BoxMesh.new(); b.size = Vector3(5.2, .01, .09); mi(b, line, Vector3(sx * (W - 3.3), .008, -BAYS * STEP / 2 + i * STEP))
	var ends := BoxMesh.new(); ends.size = Vector3(W * 2, 10, .5)
	for z in [-LEN / 2, LEN / 2]: var m2 := StandardMaterial3D.new(); m2.albedo_color = Color(.10, .10, .11); m2.roughness = .5; mi(ends, m2, Vector3(0, 5, z))
	var door := BoxMesh.new(); door.size = Vector3(6.5, 4.6, .3); var dm := StandardMaterial3D.new(); dm.albedo_color = Color(.55, .08, .06); dm.metallic = .4; dm.roughness = .4; mi(door, dm, Vector3(0, 2.3, LEN / 2 - .35))
	var t := Label3D.new(); t.text = "LTA"; t.font_size = 700; t.pixel_size = .008; t.outline_size = 40; t.modulate = Color(2.6, .55, .25); t.outline_modulate = Color(.5, .05, .02); t.position = Vector3(0, 4.6, -LEN / 2 + .3); room.add_child(t)
	t = Label3D.new(); t.text = "THE TUNNEL  ·  LONGRIDGE"; t.font_size = 130; t.pixel_size = .008; t.modulate = Color(.5, 1.6, 2.2); t.position = Vector3(0, 1.6, -LEN / 2 + .3); room.add_child(t)
	t = Label3D.new(); t.text = "EXIT"; t.font_size = 150; t.pixel_size = .006; t.modulate = Color(.3, 2, .5); t.rotation.y = PI; t.position = Vector3(0, 5.2, LEN / 2 - .55); room.add_child(t)
	var tm := CylinderMesh.new(); tm.top_radius = 3.4; tm.bottom_radius = 3.5; tm.height = .12; var tmt := StandardMaterial3D.new(); tmt.albedo_color = Color(.5, .5, .52); tmt.metallic = .9; tmt.roughness = .22; tabl = mi(tm, tmt, Vector3(0, .06, -LEN / 2 + 9))
	var ring := TorusMesh.new(); ring.inner_radius = 3.5; ring.outer_radius = 3.62; mi(ring, glow(Color(.2, .7, 1), 2.5), Vector3(0, .1, -LEN / 2 + 9)); turn = Node3D.new(); turn.position = Vector3(0, .12, -LEN / 2 + 9); room.add_child(turn)
	# tool chests, tyre stacks, lift posts
	for i in 6: var b := BoxMesh.new(); b.size = Vector3(1.3, 1.1, .6); var m3 := StandardMaterial3D.new(); m3.albedo_color = [Color(.6, .05, .04), Color(.05, .12, .3), Color(.08, .08, .09)][i % 3]; m3.metallic = .5; m3.roughness = .3; mi(b, m3, Vector3(-8 + i * 1.45 + (9 if i > 2 else 0), .55, -LEN / 2 + .8))
	for i in 4:
		for j in 4: var c := TorusMesh.new(); c.inner_radius = .19; c.outer_radius = .34; var m4 := StandardMaterial3D.new(); m4.albedo_color = Color(.02, .02, .02); m4.roughness = .9; mi(c, m4, Vector3((-1 if i < 2 else 1) * (10.6 - (i % 2) * .75), .12 + j * .22, -LEN / 2 + 1.2))
	var sb := StaticBody3D.new(); sb.collision_layer = 1; room.add_child(sb)
	for q in [[Vector3(W * 2 + 4, 1, LEN + 4), Vector3(0, -.5, 0)], [Vector3(1, 12, LEN), Vector3(-W - .2, 5, 0)], [Vector3(1, 12, LEN), Vector3(W + .2, 5, 0)], [Vector3(W * 2, 12, 1), Vector3(0, 5, -LEN / 2 - .2)], [Vector3(W * 2, 12, 1), Vector3(0, 5, LEN / 2 + .2)]]: var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = q[0]; cs.shape = bs; cs.position = q[1]; sb.add_child(cs)
var _st: StandardMaterial3D
func steel() -> StandardMaterial3D:
	if not _st: _st = StandardMaterial3D.new(); _st.albedo_color = Color(.09, .095, .10); _st.metallic = .7; _st.roughness = .45
	return _st
var _co: Shader
func cull_off() -> Shader:
	if not _co: _co = Shader.new(); _co.code = G.mats.town.shader.code.replace("cull_back", "cull_disabled")
	return _co
func bay(i: int) -> Transform3D: var sx := -1.0 if i % 2 == 0 else 1.0; return Transform3D(Basis(Vector3.UP, PI / 2 * sx), Vector3(sx * (W - 3.6), Y + .02, LEN / 2 - 10 - (i / 2) * STEP))
func spawn(i: int) -> RigidBody3D:
	var d: Dictionary = G.data.owned[i]; var c = preload("res://scripts/car.gd").make(d.k); c.up = d.up; c.garage_id = i; G.main.add_child(c); c.recolor(Color(d.c[0], d.c[1], d.c[2]), d.c[3]); c.mesh.set_instance_shader_parameter("dirt", 0.0); c.set_meta("mine", true); return c
func nearest_door() -> int:
	for i in 2: var p: Vector3 = G.player.global_position; if Vector2(p.x - doors[i].x, p.z - doors[i].y).length() < 8.0: return i
	return -1
func context() -> String:
	if inside:
		if G.player.car: return "DRIVE OUT"
		if G.player.global_position.z > LEN / 2 - 5: return "LEAVE"
		if G.player.global_position.z < -LEN / 2 + 15: return "SHOWROOM"
		return "TUNE" if near_owned() else ""
	return "GARAGE" if nearest_door() >= 0 else ""
func near_owned() -> RigidBody3D: return G.player.near_car() if inside else null
func interact() -> bool:
	if inside:
		if G.player.global_position.z > LEN / 2 - 5: leave(); return true
		if G.player.global_position.z < -LEN / 2 + 15: showroom(); return true
		var c := near_owned(); if c: tune(c); return true
		return false
	var d := nearest_door(); if d >= 0: enter(d); return true
	return false
func enter(d: int) -> void:
	if G.wanted >= 1: G.toast.emit("Lose the law first", false); return
	came = d; await G.hud.fade(1); var c: RigidBody3D = G.player.car; if c: c.drop_tow()
	var idx := -1
	if c:
		if c.mission_tag != "" and G.missions.on_garage(c): pass
		if c.garage_id >= 0: idx = c.garage_id
		elif G.data.owned.size() < BAYS * 2: G.data.owned.append({"k": c.kind, "c": [c.paint.r, c.paint.g, c.paint.b, .6], "up": c.up}); idx = G.data.owned.size() - 1; G.toast.emit("%s stored. Bay %d" % [c.spec[0], idx + 1], false)
		else: G.toast.emit("All 48 bays are full. Sell something", false)
		G.player.leave_car(true); c.queue_free()
	inside = true; room.visible = true
	for q in get_tree().get_nodes_in_group("cars"): if q != c: q.queue_free()
	for q in get_tree().get_nodes_in_group("peds"): q.queue_free()
	G.traffic.pk.clear(); fill(); G.player.global_position = Vector3(0, Y + .2, LEN / 2 - 7); G.player.velocity = Vector3.ZERO; G.player.fall = 0; G.player.yaw = 0; G.player.pit = -.1; G.save_game(); await get_tree().create_timer(.15).timeout; G.hud.fade(0)
	if G.data.owned.size() == 0: G.toast.emit("Empty bays. Walk to the turntable to buy, or drive something in", false)
func fill() -> void:
	for c in shown: if is_instance_valid(c): c.queue_free()
	shown.clear()
	for i in G.data.owned.size(): var c := spawn(i); c.global_transform = bay(i); c.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC; c.freeze = true; shown.append(c)
	if preview: preview.queue_free(); preview = null
func leave(c: RigidBody3D = null) -> void:
	await G.hud.fade(1); inside = false; room.visible = false; var p := door_pos(came); var r := G.nearest_road(p, 2)
	for q in shown: if is_instance_valid(q) and q != c: q.queue_free()
	shown.clear(); if preview: preview.queue_free(); preview = null
	if c: c.freeze = false; c.global_transform = Transform3D(Basis.looking_at(r.dir, Vector3.UP), Vector3(p.x, G.height(p.x, p.z) + .4, p.z)); c.linear_velocity = Vector3.ZERO; c.angular_velocity = Vector3.ZERO; G.player.enter_car(c)
	else: G.player.teleport(p + Vector3(3, 0, 0))
	G.player.yaw = atan2(-r.dir.x, -r.dir.z); G.save_game(); await get_tree().create_timer(.25).timeout; G.hud.fade(0)
func sync(c: RigidBody3D, d: Dictionary) -> void: d.c = [c.paint.r, c.paint.g, c.paint.b, d.c[3]]; d.up = c.up; G.save_game()
func tune(c: RigidBody3D) -> void:
	var d: Dictionary = G.data.owned[c.garage_id]; var again := func(): tune(c)
	var it := [{"t": "DRIVE", "s": "Take it out", "f": func(): G.hud.close_menu(); leave(c)}]
	it.append({"t": "RESPRAY", "s": "£150", "f": func(): colours(c, d)}); it.append({"t": "WHEELS", "s": "£400", "f": func(): wheels(c, d)})
	for q in [["engine", "ENGINE", 1800], ["brakes", "BRAKES", 700], ["tyres", "TYRES", 900], ["armour", "ARMOUR", 1500]]:
		var lv: int = int(c.up[q[0]]); var pr: int = q[2] * (lv + 1)
		it.append({"t": q[1], "s": "Level %d / 4" % lv + ("   £%d" % pr if lv < 4 else "   MAX"), "f": func(): if lv < 4 and buy(pr): c.up[q[0]] = lv + 1; sync(c, d); Sfx.ui("reload"); again.call()})
	it.append({"t": "SELL", "s": "£%d" % int(c.spec[1] * .45), "f": func(): G.pay(int(c.spec[1] * .45), "Sold " + c.spec[0]); G.data.owned.remove_at(c.garage_id); G.hud.close_menu(); fill(); G.save_game()})
	G.hud.menu(c.spec[0], "%d bhp   ·   %d kg   ·   grip %.2f" % [int(c.spec[2] * (1 + .16 * c.up.engine)), c.spec[3], c.spec[4] * (1 + .07 * c.up.tyres)], it)
func buy(n: int) -> bool:
	if G.data.money < n: Sfx.ui("click"); G.toast.emit("You can't afford that", false); return false
	G.data.money -= n; Sfx.ui("cash"); return true
func colours(c: RigidBody3D, d: Dictionary) -> void:
	var it := []
	for i in 16:
		var col: Color = G.PAINTS[i]; for m in [[.65, "Metallic"], [.0, "Gloss"]]: if i < 10 or m[0] > 0: it.append({"t": m[1], "s": "", "c": col, "f": func(): if buy(150): c.recolor(col, m[0]); d.c = [col.r, col.g, col.b, m[0]]; c.hp = 1000; c.hurt(0, null); sync(c, d)})
	G.hud.menu("RESPRAY", "£150 a go", it, func(): tune(c))
func wheels(c: RigidBody3D, d: Dictionary) -> void:
	var it := []; for w in G.cars.wheels: it.append({"t": {"alloy5": "FIVE SPOKE", "alloy10": "TEN SPOKE", "black": "STEALTH", "steel": "STEELIES", "classic": "WIRES", "gold": "RALLY GOLD"}[w], "s": "£400", "f": func(): if buy(400): c.up.wheel = w; c.set_wheels(w); sync(c, d)})
	G.hud.menu("WHEELS", "", it, func(): tune(c))
func showroom() -> void:
	var it := []
	for k in G.FLEET:
		if k in G.BOATS or k in G.TOWED: continue
		var f: Array = G.FLEET[k]; it.append({"t": f[0], "s": "£%s   %d bhp" % [comma(f[1]), f[2]], "f": func(): show_car(k)})
	G.hud.menu("SHOWROOM", "Every motor in Longridge, delivered to your bay", it)
func comma(n: int) -> String: var s := str(n); return s if n < 1000 else s.substr(0, s.length() - 3) + "," + s.substr(s.length() - 3)
func show_car(k: String) -> void:
	if preview: preview.queue_free()
	var c = preload("res://scripts/car.gd").make(k, randi() % 16); preview = c; G.main.add_child(c); c.remove_from_group("cars"); c.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC; c.freeze = true; c.collision_layer = 0; c.mesh.set_instance_shader_parameter("dirt", 0.0); c.global_position = turn.global_position; var f: Array = G.FLEET[k]
	G.player.global_position = Vector3(4.6, Y + .1, -LEN / 2 + 14.5); G.player.yaw = .68; G.player.pit = -.12
	G.hud.menu(f[0], "%d bhp   ·   %d kg   ·   grip %.2f" % [f[2], f[3], f[4]], [{"t": "BUY", "s": "£" + comma(f[1]), "f": func():
		if G.data.owned.size() >= BAYS * 2: G.toast.emit("No free bays", false); return
		if buy(f[1]): G.data.owned.append({"k": k, "c": [c.paint.r, c.paint.g, c.paint.b, .6], "up": {"engine": 0, "brakes": 0, "tyres": 0, "armour": 0, "wheel": ""}}); G.hud.close_menu(); fill(); G.save_game(); G.toast.emit("%s is in bay %d" % [f[0], G.data.owned.size()], false)}, {"t": "NEXT COLOUR", "s": "", "f": func(): c.recolor(G.PAINTS[randi() % 16], .6)}], showroom)
func _process(dt: float) -> void:
	if inside and preview and is_instance_valid(preview): preview.global_rotation.y += dt * .5
	for i in mk.size(): mk[i].visible = not inside
