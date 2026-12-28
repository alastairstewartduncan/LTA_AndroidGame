extends Node
# Keswick picture and lake tests
func shot(t: String) -> void:
	if DisplayServer.get_name() == "headless": print("shot ", t); return
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("/tmp/k_%s.jpg" % t, .9); print("SHOT ", t, " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " prims ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
func wait(s: float) -> void: await get_tree().create_timer(s).timeout
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var P = G.player; var only: String = a[a.size() - 1]; seed(5); G.traffic.on = false; G.world.wx = 9000; G.world.cloud_t = .3; G.world.cloud = .3; G.hour = 13.5; await wait(1.0)
	if only == "tow": # hitch up, tow, turn, let go
		G.traffic.on = false
		for k in [["suv", "caravan"], ["classicmini", "caravan2"], ["pickup", "caravan"]]:
			var r := G.nearest_road(Vector3(-1100, 0, 56), 3); P.teleport(r.pos); await wait(1); var c = load("res://scripts/car.gd").make(k[0]); G.main.add_child(c); var rr: PackedVector3Array = load("res://scripts/car.gd").lane(G.route(r.pos, Vector3(-420, 0, 154)), 6.8); c.look_at_from_position(rr[1] + Vector3.UP * .5, rr[2] + Vector3.UP * .5); P.enter_car(c); await wait(.8)
			var v = load("res://scripts/car.gd").make(k[1]); G.main.add_child(v); v.look_at_from_position(c.global_position + c.global_basis.z * 7.5 + Vector3.UP * .2, c.global_position + Vector3.UP * .2); await wait(1); print("CTX ", G.camp.ctx(), " van up ", snappedf(v.global_basis.y.y, .001), " y ", snappedf(v.global_position.y - G.height(v.global_position.x, v.global_position.z), .02)); v.hitch(c); await wait(1)
			var gap := 0.0; var mxs := 0.0; var jk := 0.0; var up := 1.0; var A = load("res://tools/autotest.gd").new(); get_tree().root.set_meta("noauto", 1); if not has_node("x"): A.name = "x"; add_child(A)
			else: A.free(); A = get_node("x")
			var t := 0.0; var done_ := [false]; pull_(A, c, Vector3(-420, 0, 154), done_)
			while not done_[0] and t < 60: await get_tree().physics_frame; t += 1 / 60.0; if v.tug: gap = maxf(gap, (c.global_transform * v.ball(c)).distance_to(v.global_transform * v.eye())); mxs = maxf(mxs, c.linear_velocity.length()); jk = maxf(jk, absf(wrapf(v.global_rotation.y - c.global_rotation.y, -PI, PI))); up = minf(up, v.global_basis.y.y)
			print("TOW ", k, " joint gap ", snappedf(gap, .01), " top ", snappedf(mxs, .1), " angle ", snappedf(rad_to_deg(jk), 1), " upright ", snappedf(up, .01), " still on ", v.tug != null, " hp ", int(c.hp), " moved ", int(c.global_position.distance_to(r.pos)))
			G.hud.gas = 0.0; G.hud.brake = 0.0; G.hud.hand = true; c.linear_velocity = Vector3.ZERO; v.linear_velocity = Vector3.ZERO; await wait(2); print("  v ", c.linear_velocity.length(), " ctx ", G.camp.ctx()); if c.tow: G.camp.interact(); await wait(1.5); print("  off ", v.tug == null, " tilt ", snappedf(v.global_basis.y.y, .001)); P.leave_car(true); c.queue_free(); v.queue_free(); await wait(.5)
	if only == "guns":
		G.traffic.on = false; await wait(2); var h: Vector3 = P.global_position
		for q in G.missions.shops: if q.t == "crate" and q.p.distance_to(h) < 9: P.teleport(q.p + Vector3(.9, 0, 0)); print("CRATE at ", q.p - h)
		await wait(.5); print("ctx ", G.missions.context()); G.missions.interact(); print("owned ", G.data.weapons.size(), " of ", G.WEAPONS.size()); P.teleport(Vector3(-900, 0, 260)); await wait(1)
		for w in G.WEAPONS: if w != "fists":
			G.wanted = 0; for z in get_tree().get_nodes_in_group("peds"): z.queue_free()
			await wait(.1); var f := Vector3(-sin(P.yaw), 0, -cos(P.yaw)); var d := 14.0; var T = load("res://scripts/ped.gd").new(); T.kind = "m1"; T.tag = "t"; G.main.add_child(T); T.dress(3); T.global_position = P.global_position + f * d; T.gy = G.height(T.position.x, T.position.z); T.position.y = T.gy; T.state = "shop"; T.hp = 400
			var cr = load("res://scripts/car.gd").make("saloon"); G.main.add_child(cr); cr.global_position = P.global_position + f * d + Vector3(-f.z, 0, f.x) * 3.0 + Vector3.UP
			P.weapon = w; P.body.set_weapon(w); P.pit = -.03; P.cd = 0; P.hp = 100; P.immune = 9; var a0: int = P.ammo(); await wait(.6); var shots := 0; G.hud.aim = true; for z in 180: P.cd = minf(P.cd, 1.0); P.shoot(); await get_tree().physics_frame
			G.hud.aim = false; await wait(2.2); var alive: bool = is_instance_valid(T); print("GUN ", w, " fired ", a0 - P.ammo(), " in 3 s, target hp ", T.hp if alive else "gone", " state ", T.state if alive else "-", " car hp ", int(cr.hp) if is_instance_valid(cr) else "gone", " me ", P.dead); if alive: T.queue_free()
			if is_instance_valid(cr): cr.queue_free()
			if P.dead or P.kn > 0: await wait(5)
	if only == "busy":
		G.traffic.on = true
		for sp in [["berry", G.spots.lon[0]], ["market", Vector3(12, 0, 16)], ["park", G.spots.park[0]], ["Awhit", Vector3(-900, 0, 130)], ["Aprest", Vector3(-600, 0, 640)], ["Ablack", Vector3(766, 0, 34)]]:
			P.teleport(sp[1]); if sp[0].begins_with("A"): var r := G.nearest_road(sp[1], 3); P.teleport(r.pos + Vector3(-r.dir.z, 0, r.dir.x) * 5.5)
			await wait(16); var kc := {}; var mv := 0; var n := 0; var st := 0; var up := 0; var t0 := Time.get_ticks_usec(); for z in 60: await get_tree().physics_frame
			var ms := (Time.get_ticks_usec() - t0) / 60000.0
			for c in get_tree().get_nodes_in_group("cars"):
				if c.mode in ["ai", "tow"]: n += 1; kc[c.kind] = kc.get(c.kind, 0) + 1; mv += int(c.linear_velocity.length() > 1.5); up += int(c.global_basis.y.y > .8); st += int(c.stuck > 5)
			print("BUSY ", sp[0], " moving ", mv, "/", n, " upright ", up, " stuck ", st, " walkers ", G.traffic.walkers(), " folk ", get_tree().get_nodes_in_group("peds").size(), " parked ", get_tree().get_nodes_in_group("cars").size() - n, " ms ", snappedf(ms, .1), " ", kc)
	if only == "hgv":
		G.traffic.on = false; var r := G.nearest_road(Vector3(-1000, 0, 100), 3); P.teleport(r.pos + Vector3(-r.dir.z, 0, r.dir.x) * 6); await wait(2); var L := []
		for i in 3: var e := [r.e, clampf(r.s + i * 40.0, 4, G.edges[r.e].l - 6), r.pos]; var c = G.traffic.put_car(["tractor", "lorry", "tractor"][i], e, 1); c.set_mode("ai"); c.set_driver("m1", i); if c.kind == "tractor": G.traffic.pull(c)
		for c in get_tree().get_nodes_in_group("cars"): if c.mode == "ai": L.append([c, c.global_position])
		for z in 8:
			await wait(5); var o := []; for q in L: if is_instance_valid(q[0]): o.append([q[0].kind, snappedf(q[0].fv, .1), "up", snappedf(q[0].global_basis.y.y, .01), "gone", int(q[0].global_position.distance_to(q[1])), "van up " + str(snappedf(q[0].tow.global_basis.y.y, .01)) + " ang " + str(int(rad_to_deg(wrapf(q[0].tow.global_rotation.y - q[0].global_rotation.y, -PI, PI)))) if is_instance_valid(q[0].tow) else ("TRAILER LOST" if q[0].kind == "tractor" else "")])
			print("HGV ", o); if is_instance_valid(L[0][0]): P.teleport(L[0][0].global_position + Vector3(7, 0, 0))
	if only == "folk":
		G.traffic.on = true
		for ar in G.spots:
			P.teleport(G.spots[ar][0]); P.yaw = G.spots[ar][1]; await wait(8); var h: Vector3 = P.global_position; var nm := {}; var ds := []; var st := {}; var fv := 0; var f := Vector3(-sin(P.yaw), 0, -cos(P.yaw))
			for q in get_tree().get_nodes_in_group("peds"): var d: float = q.global_position.distance_to(h); ds.append(int(d)); st[q.state] = st.get(q.state, 0) + 1; fv += int(d < 70 and f.dot((q.global_position - h).normalized()) > .7); if q.edge >= 0: nm[G.edges[q.edge].n + G.edges[q.edge].c] = nm.get(G.edges[q.edge].n + G.edges[q.edge].c, 0) + 1
			ds.sort(); print("FOLK ", ar, " n ", ds.size(), " in view ", fv, " ", ds, " ", nm, " ", st)
			var cs := []; for q in get_tree().get_nodes_in_group("cars"): cs.append(int(q.global_position.distance_to(h)))
			cs.sort(); print("CARS ", ar, " ", cs)
	if only == "lift":
		var c = load("res://scripts/car.gd").make("suv"); var r := G.nearest_road(Vector3(-1089, 0, 56), 3); P.teleport(r.pos + r.dir * 60); await wait(3); print("HIKERS ", G.camp.hk.keys()); G.main.add_child(c); P.teleport(r.pos); c.look_at_from_position(r.pos + Vector3.UP * .5, r.pos + Vector3.UP * .5 + r.dir); P.enter_car(c); G.hud.hand = true; for z in 12: await wait(.25); print("t ", z, " v ", c.linear_velocity, " p ", c.global_position, " up ", snappedf(c.global_basis.y.y, .001), " fwd ", c.global_basis.z, " hand ", G.hud.hand, " g ", G.hud.gas)
		print("speed ", c.linear_velocity.length(), " act ", G.missions.act.get("n")); c.linear_velocity = Vector3.ZERO; print("LIFT ctx ", G.camp.ctx(), " car ", c.global_position, " in ", P.car == c, " hk ", G.camp.hk.values().map(func(h): return [h.state, h.global_position] if is_instance_valid(h) else "gone")); G.camp.interact(); await wait(1); print("  rider ", G.camp.rider != null, " ", G.missions.act.get("n"), " £", G.missions.act.get("pay")); var tg: Vector3 = G.missions.tgt; P.teleport(tg); c.global_position = tg + Vector3.UP; c.linear_velocity = Vector3.ZERO; await wait(4); print("  dropped ", G.camp.rider == null, " act ", G.missions.act.is_empty())
	if only == "bar":
		G.traffic.on = false; G.hour = 18.0; P.teleport(G.camp.loc(20, 0, 0)); await wait(2); print("PARK vans ", get_tree().get_nodes_in_group("vans").size(), " cars ", get_tree().get_nodes_in_group("cars").size(), " parked ", G.world.parked.size(), " folk ", G.camp.folk.size(), " bar ", G.camp.bar.size())
		for w in [G.camp.loc(13, 0, 0), G.camp.loc(5, 0, 0), G.camp.loc(-3.2, 0, .6), G.camp.loc(3.4, 0, .9), G.camp.loc(13, 0, 0)]:
			var t := 0.0; while t < 12 and Vector2(P.global_position.x - w.x, P.global_position.z - w.z).length() > .7: var d: Vector3 = w - P.global_position; P.yaw = atan2(-d.x, -d.z); G.hud.set_process(false); G.hud.move = Vector2(0, -1); await get_tree().physics_frame; t += 1 / 60.0
			G.hud.move = Vector2.ZERO; G.hud.set_process(true); await wait(.4); for ci in P.get_slide_collision_count(): var cc: KinematicCollision3D = P.get_slide_collision(ci); print("  hit ", cc.get_collider().name, " ", cc.get_position() - G.camp.bmid, " n ", cc.get_normal())
			print("WALK took ", snappedf(t, .1), " left ", snappedf(Vector2(P.global_position.x - w.x, P.global_position.z - w.z).length(), .1), " floor ", snappedf(P.global_position.y - G.camp.fl, .02), " inside ", G.camp.inside(P.global_position), " ctx ", G.hud.context())
		P.teleport(G.camp.loc(-3.2, 0, .6)); P.global_position.y = G.camp.fl + .1; await wait(.5); G.camp.interact(); await wait(.3); print("MENU ", G.hud.items.map(func(i): return i.t) if "items" in G.hud else "?"); G.hud.close_menu(); G.camp.drink(4); print("drunk ", P.drunk)
	if only == "pix" or only == "pix2" or only == "pix3":
		G.data.set.gfx = 2; G.main.apply_gfx(); G.traffic.on = true; G.hour = 13.0; G.world.wx = 900; G.hud.visible = false; var V: Array = {"pix": [["park", 692, -676, 700, 3.2, -672, 664, 1.6, -690, 60], ["pitch", 676, -686, 690, 5.0, -704, 672, .8, -690, 62], ["bar", 667, -690, 666.6, 2.0, -690.2, 657, 1.4, -690.4, 72], ["dance", 667, -690, 656.8, 1.95, -687.4, 666, 1.2, -690, 74], ["air", 676, -686, 700, 26, -650, 664, 0, -694, 60]], "pix2": [["berry", -330, -178, -318, 2.8, -170, -370, 1.2, -205, 64], ["berry2", -330, -178, -338, 2.4, -188, -290, 1.4, -160, 62], ["market", 12, 16, 28, 3.0, 4, -20, 1.6, 40, 66], ["whit", -900, 130, -890, 3.2, 137, -960, 1.2, 118, 58]], "pix3": []}[only]
		for v in V:
			get_viewport().disable_3d = true; P.set_process(true); P.teleport(Vector3(v[1], 0, v[2])); await wait(6); P.set_process(false); P.body.visible = false; P.cam.fov = v[9]; P.cam.global_position = Vector3(v[3], G.height(v[3], v[5]) + v[4], v[5]); P.cam.look_at(Vector3(v[6], G.height(v[6], v[8]) + v[7], v[8])); get_viewport().disable_3d = false; await wait(.3); await shot("l_" + v[0])
		if only == "pix3":
			G.hud.visible = true; P.set_process(true); await wait(5); await shot("l_start")
			var r := G.nearest_road(Vector3(-1000, 0, 100), 3); get_viewport().disable_3d = true; P.teleport(r.pos + Vector3(-r.dir.z, 0, r.dir.x) * 6.5); await wait(3); G.hud.visible = false; var tc = G.traffic.put_car("tractor", [r.e, clampf(r.s - 30, 4, G.edges[r.e].l - 6), r.pos], 1); tc.set_mode("ai"); tc.set_driver("m2", 4); G.traffic.pull(tc); await wait(5); P.set_process(false); get_viewport().disable_3d = false; var fd: Vector3 = -tc.global_basis.z; P.cam.fov = 55; P.cam.global_position = tc.global_position + fd * 13 + tc.global_basis.x * 6.5 + Vector3.UP * 3.2; P.cam.look_at(tc.global_position + Vector3.UP * 1.2 - fd * 8); await wait(.04); await shot("l_artic")
	print("KTEST DONE"); get_tree().quit()
func pull_(A, c, goal: Vector3, d: Array) -> void:
	for z in 5: await A.auto(c, goal, 9, 22)
	d[0] = true
