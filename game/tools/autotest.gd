extends Node
var n := 0
func shot(t: String) -> void:
	if DisplayServer.get_name() == "headless": print("shot ", t); return
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("/tmp/t_%s.jpg" % t, .88); print("SHOT ", t, " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " prims ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
func wait(s: float) -> void: await get_tree().create_timer(s).timeout
func auto(c, goal: Vector3, secs: float, vmax: float) -> void: # autopilot through the real controls
	c.path = preload("res://scripts/car.gd").lane(G.route(c.global_position, goal), 6.8); c.pi_ = 0; var t := 0.0; var top := 0.0; var h = G.hud
	while t < secs and G.player.car == c:
		await get_tree().physics_frame; t += 1 / 60.0; c.ahead(24); var e: float = c.follow(1 / 60.0, 6 + absf(c.fv) * .5); h.set_process(false); h.steer = clampf(-e * 2, -1, 1); h.gas = 1.0 if c.fv < vmax * (1 - clampf(absf(e) * 1.5, 0, .7)) else 0.0; h.brake = 1.0 if c.fv > vmax * (1 - clampf(absf(e) * 1.5, 0, .7)) + 3 else 0.0; top = maxf(top, c.fv); h.touches = {}
	h.gas = 0; h.brake = 0; h.steer = 0; h.set_process(true); print("contacts ", c.get_colliding_bodies(), " comp ", c.comp, " dodge ", c.dodge, " thr ", c.thr, " brk ", c.brk, " hand ", c.hand); print("AUTO end ", c.global_position, " top ", top * 2.237, " mph hp ", c.hp, " up ", c.global_basis.y.y)
func _ready() -> void:
	if get_tree().root.has_meta("noauto"): return
	var a := OS.get_cmdline_user_args(); var P = G.player; seed(5); await wait(1.5); var only := a[a.size() - 1]
	if only == "phys":
		var sp := P.get_world_3d().direct_space_state
		for q in [[-330, -178], [-209, -210.6], [-240, -122], [0, 60], [500, -400], [-600, 200]]:
			var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(q[0], 400, q[1]), Vector3(q[0], 0, q[1]), 1)); print(q, " H ", G.height(q[0], q[1]), " hit ", h.position.y if h else null)
		var r := G.nearest_road(Vector3(-209, 0, -210)); var c := preload("res://scripts/car.gd").make("saloon"); G.main.add_child(c); c.look_at_from_position(r.pos + Vector3.UP * .5, r.pos + Vector3.UP * .5 + r.dir); P.enter_car(c); G.hud.set_process(false); G.hud.gas = 1
		for i in 12: await wait(.25); print("p ", c.global_position, " v ", c.fv, " g ", c.ground, " comp ", c.comp, " thr ", c.thr, " upy ", c.global_basis.y.y, " H ", G.height(c.global_position.x, c.global_position.z), " st ", c.sleeping, c.freeze, c.mode)
	if only == "race" or only == "path":
		var L = G.life; var c = load("res://scripts/car.gd").make("coupe"); G.main.add_child(c); Engine.get_main_loop().set_meta("sim", 1); G.traffic.on = false; c.global_position = P.global_position + Vector3(3, 1, 0); P.enter_car(c); G.data.money = 9999
		for rn in 2:
			c.freeze = false; L.race(rn); await wait(.2); c.linear_velocity = Vector3.ZERO; c.global_position = G.missions.tgt + Vector3.UP * .5; await wait(1.5); var pt: PackedVector3Array = L.rivals[2].path
			for i in range(1, pt.size() - 1): var a_ := pt[i] - pt[i - 1]; var b_ := pt[i + 1] - pt[i]; var an := int(rad_to_deg(Vector2(a_.x, a_.z).angle_to(Vector2(b_.x, b_.z)))); if absi(an) > 50: print(rn, " bend ", an, " at ", Vector3i(pt[i]), " seg ", snappedf(a_.length(), .1), " ", snappedf(b_.length(), .1))
			if only == "path": G.missions.fail("x"); await wait(.5); continue
			await wait(4); c.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC; c.freeze = true; c.global_position += Vector3(0, 60, 0); var tt := 0
			while tt < 150 and L.rivals.size() == 3 and not L.rivals.all(func(o): return o.has_meta("fin")):
				tt += 5; P.hp = 100; await wait(5); if tt % 15 == 0: print(rn, " t", tt, " left ", L.rivals.map(func(o): return int(o.path_left()) if not o.has_meta("fin") else -1), " v ", L.rivals.map(func(o): return int(o.fv)), " ", L.rivals.map(func(o): return Vector3i(o.global_position)), " ", L.rivals.map(func(o): return [o.dead, o.freeze, int(o.hp), snappedf(o.stuck, .1), snappedf(o.rev, .1), o.pi_, snappedf(o.global_basis.y.y, .1), o.sleeping]))
			print("RACE ", rn, " all home in ", tt); G.missions.fail("x"); await wait(.5)
	if only == "town":
		G.traffic.on = false; G.hour = 14.0; G.world.wx = 900; G.world.cloud_t = .3; G.hud.visible = false; P.body.visible = false; P.set_process(false); var M := func(x: float, y: float) -> Vector3: var q := Vector3((x - 1485.75) * .8862837, 0, (y - 1437.49) * .8862837); q.y = G.height(q.x, q.z); return q
		var V := []
		for q in [["Berry Lane", 1440.0, 1435.0, 34.0], ["Fell Brow", 1395.0, 1660.0, 34.0], ["Market Place", 1500.0, 1470.0, 30.0], ["Calfcote Lane", 1700.0, 1560.0, 40.0], ["Derby Road", 890.0, 1150.0, 22.0], ["Higher Road", 1750.0, 1240.0, 40.0]]:
			var ra := G.nearest_road(M.call(q[1], q[2]), 4); var up: Vector3 = ra.dir if G.height(ra.pos.x + ra.dir.x * 30, ra.pos.z + ra.dir.z * 30) > ra.pos.y else -ra.dir; var rb := G.nearest_road(ra.pos + up * q[3], 2); print(q[0], " -> ", G.edges[ra.e].n, " rise ", snappedf(rb.pos.y - ra.pos.y, .1), " over ", q[3]); V.append([ra.pos, 1.9, rb.pos, 1.7])
		V.append([M.call(1150, 1290), 55, M.call(1330, 1180), 0]); V.append([M.call(870, 1580), 90, M.call(1300, 1350), 0])
		for i in V.size(): P.teleport(V[i][0]); await wait(1.2); P.cam.global_position = V[i][0] + Vector3.UP * V[i][1]; P.cam.look_at(V[i][2] + Vector3.UP * V[i][3]); P.cam.fov = 62; P.cam.far = 3500; await wait(.3); await shot("w%d" % i)
		G.hud.visible = true; P.set_process(true); P.body.visible = true
	if only == "face":
		G.traffic.on = false; G.hour = 13.0; G.hud.visible = false; P.teleport(Vector3(-322, 0, -170)); var f := Basis(Vector3.UP, -2.0); P.body.visible = false; var i := 0
		for k in ["m1", "m2", "m3", "f1", "f2", "cop"]:
			var q = load("res://scripts/ped.gd").new(); q.kind = k; G.main.add_child(q); q.dress(i + 2, k == "cop"); q.global_position = P.global_position + f * Vector3(-1.9 + i * .75, 0, -2.6); q.gy = q.floor_y(); q.rotation.y = -2.0 + PI; q.state = "robbed" if i == 5 else "shop"; i += 1
		P.set_process(false); P.cam.global_transform = Transform3D(f, P.global_position + Vector3.UP * 1.25); P.cam.fov = 60; await wait(1.5); await shot("f1")
		P.cam.global_transform = Transform3D(f * Basis(Vector3.RIGHT, 0), P.global_position + Vector3.UP * 1.62 + f * Vector3(.7, 0, -1.4)); P.cam.fov = 45; await wait(.3); await shot("f2")
		G.hud.visible = true; P.set_process(true); P.body.visible = true; for q in get_tree().get_nodes_in_group("peds"): q.queue_free()
		for e in 4000: # stand on a real lawn
			var z := Vector3(randf_range(-500, 100), 0, randf_range(-300, 300)); if G.world.ground(z.x, z.z) == 1 and G.world.ground(z.x + 4, z.z + 4) == 1 and G.world.ground(z.x - 4, z.z - 4) == 1: P.teleport(z); break
		P.yaw = .6; P.pit = -.18; await wait(1.5); await shot("f3")
		P.teleport(Vector3(-900, 0, -500)); await wait(2.0); await shot("f4")
	if only == "pics":
		var L = G.life; var Car = load("res://scripts/car.gd"); var Pd = load("res://scripts/ped.gd"); G.hour = 15.5; G.world.wx = 900; G.world.cloud_t = .3
		P.teleport(Vector3(-322, 0, -170)); P.yaw = -2.0; P.pit = -.06; await wait(2.5); await shot("p1")
		var q = Pd.new(); q.kind = "m2"; G.main.add_child(q); q.dress(3); q.global_position = P.global_position + Basis(Vector3.UP, P.yaw) * Vector3(-.8, 0, -4); q.gy = q.floor_y(); q.state = "shop"; await wait(.2); q.knock(Basis(Vector3.UP, P.yaw) * Vector3(-3, 1, -5), 10, false); await wait(.35); await shot("p2"); await wait(1.6); await shot("p3")
		for s in G.main.get_meta("signs"): if s[0] == "CURL UP & DYE": P.teleport(Vector3(s[1], s[2], s[3])); var r := G.nearest_road(P.global_position); var o: Vector3 = P.global_position - r.pos; P.global_position -= o.normalized() * 1.5; P.yaw = atan2(-o.x, -o.z) + .35; P.pit = .02; break
		G.data.weapons = {"fists": 1, "pistol": 90, "smg": 90, "rifle": 300}; P.weapon = "pistol"; P.body.set_weapon("pistol"); await wait(1); G.hud.aim = true; G.hud.press("ctx"); await wait(1.5); await shot("p4"); G.hud.aim = false; L.rob = {}; for z in get_tree().get_nodes_in_group("peds"): z.queue_free()
		G.wanted = 0; P.teleport(Vector3(-700, 0, 330)); P.yaw = .6; P.pit = -.12; await wait(1.5); await shot("p5")
		G.wanted = 4.5; P.teleport(Vector3(-322, 0, -170)); P.yaw = -2.0; await wait(7); L.heli.a = PI * 1.2; await wait(3); var h: Vector3 = L.heli.global_position - P.global_position; P.yaw = atan2(-h.x, -h.z); P.pit = .55; P.hp = 100; await wait(.2); await shot("p6"); L.heli.park(); G.wanted = 0
		G.hour = 21.6; G.world.sky_t = 0; P.hp = 100; P.teleport(Vector3(-240, 0, -122)); P.yaw = -2.2; P.pit = -.04; await wait(1.5); await shot("p7"); L.phone(); await wait(.3); await shot("p8"); G.hud.close_menu(); G.hud.wheel = true; G.hud.touches[3] = {"r": "weap", "s": Vector2.ZERO, "p": Vector2(90, 0)}; await wait(.1); await shot("p9"); G.hud.touches.clear(); await wait(.1)
	if only == "new":
		var L = G.life; var Car = load("res://scripts/car.gd"); G.traffic.on = false; G.data.weapons = {"fists": 1, "pistol": 90, "rifle": 300}
		# ragdolls
		var q = load("res://scripts/ped.gd").new(); q.kind = "m1"; G.main.add_child(q); q.dress(2); q.global_position = P.global_position + Vector3(4, 0, 0); q.gy = q.floor_y(); q.state = "shop"; await wait(.2); q.knock(Vector3(9, 1, 0), 10, false); await wait(1.0)
		var fin := true; for v in q.rag.p: fin = fin and v.is_finite()
		var worst := 0.0; for l in q.rag.links: worst = maxf(worst, absf(q.rag.p[l[0]].distance_to(q.rag.p[l[1]]) - l[2]))
		print("RAG finite ", fin, " stretch ", snappedf(worst, .01), " hips above floor ", snappedf(q.rag.p[0].y - q.rag.fl, .01), " moved ", snappedf(q.global_position.distance_to(P.global_position), .1)); await wait(4); print("  up again ", q.rag == null, " state ", q.state, " y err ", snappedf(q.position.y - q.floor_y(), .01)); q.queue_free()
		P.knock(Vector3(6, 0, 3), 5); await wait(.5); print("PLAYER rag ", P.body.rag != null); await wait(4); print("  up ", P.body.rag == null, " kn ", snappedf(P.kn, .1), " y ", snappedf(P.global_position.y - G.height(P.global_position.x, P.global_position.z), .01), " floor ", P.is_on_floor())
		# vault over a test wall
		var w := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(4, 1.2, .3); cs.shape = bx; w.add_child(cs); G.main.add_child(w); var f: Vector3 = -P.body.global_basis.z; w.global_transform = Transform3D(P.body.global_basis.orthonormalized(), P.global_position + f * .9 + Vector3.UP * .5); await wait(.1); var a0: Vector3 = P.global_position; print("VAULT ", P.vault()); await wait(1.5); print("  went ", snappedf((P.global_position - a0).dot(f), .1), " floor ", P.is_on_floor()); w.queue_free()
		# bail out
		var c = Car.make("saloon"); G.main.add_child(c); var r := G.nearest_road(P.global_position); c.look_at_from_position(r.pos + Vector3.UP * .5, r.pos + Vector3.UP * .5 + r.dir); await wait(.3); P.enter_car(c); c.linear_velocity = r.dir * 15; await wait(.2); P.use(); print("BAIL car ", P.car, " kn ", P.kn, " rag ", P.body.rag != null); await wait(4.5); print("  hp ", int(P.hp), " up ", P.body.rag == null)
		# clutter
		var nb := 0; for b in L.bins: nb += int(b.get_meta("key", "") != "")
		print("BINS placed ", nb, " keys ", L.bin_key.size(), " null ", L.bin_key.values().count(null)); await wait(.2)
		for b in L.bins: if b.get_meta("key", "") != "": P.enter_car(c); c.global_transform = Transform3D(Basis.looking_at(Vector3(1, 0, 0), Vector3.UP), b.global_position + Vector3(-7, .4, 0)); var rb := G.nearest_road(b.global_position); c.look_at_from_position(b.global_position - rb.dir * 7 + Vector3.UP * .4, b.global_position + Vector3.UP * .4); c.linear_velocity = rb.dir * 14; var b0: Vector3 = b.global_position; await wait(1.0); print("  bin moved ", snappedf(b.global_position.distance_to(b0), .1), " awake ", not b.freeze); break
		P.leave_car(true); P.hp = 100
		# hold-up
		P.weapon = "pistol"; P.body.set_weapon("pistol"); for s in G.main.get_meta("signs"): if s[0] == "THE CODFATHER": P.teleport(Vector3(s[1], s[2], s[3])); break
		await wait(.4); print("ROB ctx food ", G.hud.context()); for s in G.main.get_meta("signs"): if s[0] == "BOWLAND BOOKIES": P.teleport(Vector3(s[1], s[2], s[3])); break
		await wait(.4); var m0: int = G.data.money; print("ROB ctx ", G.hud.context()); G.hud.press("ctx"); await wait(14); print("  took ", G.data.money - m0, " wanted ", snappedf(G.wanted, .1), " done ", L.rob.is_empty())
		for s in G.main.get_meta("signs"): if s[0] == "ANDERTONS BUTCHERS": P.teleport(Vector3(s[1], s[2], s[3])); break
		await wait(.3); print("ANDERTONS ctx ", G.hud.context(), " rob ", L.rob_sign())
		# helicopter
		G.wanted = 4.5; await wait(9); print("HELI on ", L.heli.on, " dist ", int(L.heli.global_position.distance_to(P.global_position)), " hp ", int(P.hp)); P.hp = 100; L.heli.hurt(800, P); await wait(9); print("  down ", not L.heli.on, " ts ", Engine.time_scale); G.wanted = 0; P.hp = 100; P.immune = 3; for z in get_tree().get_nodes_in_group("peds"): z.queue_free()
		# roadblock
		if P.dead: await wait(7)
		c = Car.make("coupe"); G.main.add_child(c); r = G.nearest_road(Vector3(-260, 0, -170), 4); c.look_at_from_position(r.pos + Vector3.UP * .5, r.pos + Vector3.UP * .5 + r.dir); P.enter_car(c); await wait(.3); G.wanted = 3.5; c.linear_velocity = r.dir * 20; var n0 := get_tree().get_nodes_in_group("cars").size(); L.roadblock(); print("RB road ", G.edges[r.e].n, " v ", c.linear_velocity, " near ", G.nearest_road(c.global_position, 0)); print("ROADBLOCK cars +", get_tree().get_nodes_in_group("cars").size() - n0); G.wanted = 0
		for z in get_tree().get_nodes_in_group("peds"): z.queue_free()
		# taxi
		P.hp = 100; L.phone(); print("PHONE menu ", G.hud.menu_ != null); L.taxi(); await wait(.2); print("TAXI ", G.missions.ob.txt); c.linear_velocity = Vector3.ZERO; c.global_position = G.missions.tgt + Vector3.UP * .5; await wait(1.2); print("  -> ", G.missions.ob.get("txt")); m0 = G.data.money; c.linear_velocity = Vector3.ZERO; c.global_position = G.missions.tgt + Vector3.UP * .5; await wait(1.2); print("  paid ", G.data.money - m0, " act ", G.missions.act)
		# race
		Engine.get_main_loop().set_meta("sim", 1); L.race(0); await wait(.2); c.linear_velocity = Vector3.ZERO; c.global_position = G.missions.tgt + Vector3.UP * .5; await wait(1); var st: Array = []; for o in L.rivals: st.append(o.global_position)
		await wait(12); for i in L.rivals.size(): print("  rival ", i, " moved ", int(L.rivals[i].global_position.distance_to(st[i])), " stuck ", snappedf(L.rivals[i].stuck, .1), " left ", int(L.rivals[i].path_left()))
		print("RACE rank ", L.rank(), " rivals ", L.rivals.size()); 
		print("  pts ", G.missions.ob.pts)
		for u in 12:
			await wait(8); for o in L.rivals: if is_instance_valid(o): print("   ", u, " ", o.kind, " ", Vector3i(o.global_position), " v ", int(o.fv), " st ", snappedf(o.stuck, .1), " left ", int(o.path_left()), " hp ", int(o.hp), " off ", snappedf(G.nearest_road(o.global_position).d, .1), " upy ", snappedf(o.global_basis.y.y, .1), " touch ", o.get_colliding_bodies())
		for o in L.rivals: if is_instance_valid(o): print("   left ", int(o.path_left()), " hp ", int(o.hp))
		var gd := 0
		while G.missions.ob.get("t") == "race" and gd < 40: gd += 1; c.linear_velocity = Vector3.ZERO; c.global_position = G.missions.tgt + Vector3.UP * .5; await wait(.4)
		print("  finished act ", G.missions.act, " rivals ", L.rivals.size())
		# export
		if P.car == null: P.enter_car(c)
		print("pre-export car ", is_instance_valid(c), " in ", P.car, " tag ", c.mission_tag, " dead ", P.dead, " kn ", P.kn); c.linear_velocity = Vector3.ZERO; c.global_position = Vector3(L.yard.x, G.height(L.yard.x, L.yard.z) + .5, L.yard.z); await wait(.4); m0 = G.data.money; print("EXPORT ctx ", G.hud.context(), " list ", G.data.export); G.hud.press("ctx"); await wait(.3); print("  got ", G.data.money - m0, " in car ", P.car)
		# mechanic and swap
		G.data.owned.append({"k": "roadster", "c": [.5, .1, .1, .6], "up": {"engine": 0, "brakes": 0, "tyres": 0, "armour": 0, "wheel": ""}}); L.bring(0); await wait(1); var near := 1e9; for z in get_tree().get_nodes_in_group("cars"): if z.garage_id == 0: near = z.global_position.distance_to(P.global_position)
		print("MECH car at ", snappedf(near, .1), " m"); var h0: Vector3 = P.global_position; G.wanted = 0; L.swap(1); await wait(5); print("SWAP who ", G.data.who, " kind ", P.body.kind, " moved ", int(P.global_position.distance_to(h0)), " ui ", G.hud.hide_ui, " pos2 ", G.data.pos2); L.swap(0); await wait(5); print("  back ", G.data.who, " ", int(P.global_position.distance_to(h0)))
		L.feed(); print("POSTS ", L.posts.size()); G.hud.close_menu()
		# weapon wheel
		var tch := func(pos: Vector2, dn: bool): var e := InputEventScreenTouch.new(); e.index = 3; e.position = pos; e.pressed = dn; G.hud._input(e)
		await wait(.2); var bw: Vector2 = G.hud.btns.weap[0]; tch.call(bw, true); print("  touches ", G.hud.touches, " menu ", G.hud.menu_, " hit ", G.hud.hit_btn(bw)); var tw0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - tw0 < 400: await get_tree().process_frame
		print("WHEEL open ", G.hud.wheel, " ts ", Engine.time_scale); G.hud.touches[3].p = bw + Vector2(90, 0); await wait(.1); print("  pick ", G.hud.ws); tch.call(bw, false); await wait(.1); print("  weapon ", P.weapon, " ts ", Engine.time_scale); print("NEW DONE")
	if only == "look":
		await wait(1); P.teleport(Vector3(-322, 0, -170)); P.yaw = -2.0; await wait(1.5); await shot("l1"); P.teleport(Vector3(-512, 0, -262)); P.yaw = 1.2; P.pit = .02; await wait(.8); await shot("l2")
		P.teleport(Vector3(900, 0, 20)); P.yaw = .8; P.pit = -.05; await wait(.8); await shot("l3"); G.hour = 21.3; P.teleport(Vector3(-240, 0, -122)); P.yaw = -2.2; await wait(1); await shot("l4")
	if only == "glow":
		G.hour = 22.0; G.world.cloud_t = .4; P.teleport(Vector3(-322, 0, -170)); P.yaw = -2.0; P.pit = -.25; G.world.sky_t = 0; await wait(1.5); await shot("g1"); print(G.world.glowmat.albedo_color, " ", G.world.night())
		G.world.glowmat.blend_mode = 0; G.world.glowmat.albedo_color = Color.RED; G.world.glowmat.albedo_texture = null; G.world.glowmat.transparency = 0; G.world.set_process(false); await wait(.2); await shot("g2")
	if only == "story":
		var M = G.missions
		for k in 9:
			if M.cur().is_empty(): break
			var c: Dictionary = M.cur(); P.teleport(M.starts.position); await wait(.3); var cx: String = G.hud.context(); M.interact(); await wait(.1); G.hud.close_menu(); M.begin(c); var gd := 0
			while not M.act.is_empty() and gd < 60:
				gd += 1; await wait(.5); P.hp = 100
				if M.act.is_empty(): break
				var o: Dictionary = M.ob; var t: String = o.t
				if gd % 12 == 1: print("  ", c.n, " / ", t, " step ", M.step)
				match t:
					"goto":
						if o.has("car") and P.car == null: var q = preload("res://scripts/car.gd").make("saloon"); G.main.add_child(q); q.global_position = P.global_position + Vector3(3, .5, 0); await wait(.2); P.enter_car(q)
						if P.car: P.car.global_position = M.tgt + Vector3.UP * .5
						else: P.teleport(M.tgt)
					"steal": if P.car: P.leave_car()
					"garage": G.wanted = 0; P.car.global_position = Vector3(M.tgt.x, M.tgt.y + .5, M.tgt.z); await wait(.3); await G.garage.enter(0); await wait(.4); await G.garage.leave(); await wait(.5)
					"kill": for f in get_tree().get_nodes_in_group("foes"): f.hurt(300, true)
					"lose": G.wanted = 0
					"race":
						if P.car == null: P.teleport(M.tgt)
						else: P.car.global_position = M.tgt + Vector3.UP * .5; P.car.linear_velocity = Vector3.ZERO
					"destroy": if is_instance_valid(M.tcar): M.tcar.explode()
				if t == "steal" and is_instance_valid(M.tcar): P.teleport(M.tcar.global_position + Vector3(2, 0, 2)); await wait(.2); P.enter_car(M.tcar)
			print("MISSION ", k + 1, " ctx ", cx, " -> ", G.data.mission, " money ", G.data.money, " owned ", G.data.owned.size(), " tries ", gd); 
			if P.car: P.leave_car(true)
	if only == "touch":
		G.traffic.on = false; for z in get_tree().get_nodes_in_group("cars"): if z.mode == "ai": z.queue_free() # nobody to run us over at the kerb
		var H = G.hud; var ev := func(i: int, p: Vector2, dn: bool): var e := InputEventScreenTouch.new(); e.index = i; e.position = get_viewport().get_screen_transform() * p; e.pressed = dn; Input.parse_input_event(e)
		var dr := func(i: int, p: Vector2, rel: Vector2): var e := InputEventScreenDrag.new(); e.index = i; e.position = get_viewport().get_screen_transform() * p; e.relative = rel; Input.parse_input_event(e)
		print("size ", H.size, " S ", H.S); var p0: Vector3 = P.global_position; var c0 := Vector2(200, H.size.y - 200); ev.call(0, c0, true); await wait(.1); dr.call(0, c0 + Vector2(0, -90), Vector2(0, -90)); await wait(2); print("walked ", P.global_position.distance_to(p0), " move ", H.move); var y0: float = P.yaw; ev.call(1, Vector2(H.size.x * .6, H.size.y * .4), true); await wait(.1); dr.call(1, Vector2(H.size.x * .6 + 100, H.size.y * .4), Vector2(100, 0)); await wait(.2); print("turned ", P.yaw - y0); ev.call(1, Vector2(H.size.x * .6, H.size.y * .4), false); ev.call(0, c0, false); await wait(.3); print("stopped ", H.move, H.touches)
		var c := preload("res://scripts/car.gd").make("hothatch"); G.main.add_child(c); var r := G.nearest_road(Vector3(-430, 0, -250)); c.look_at_from_position(r.pos + Vector3.UP * .5, r.pos + Vector3.UP * .5 + r.dir); P.teleport(r.pos + c.global_basis.x * 1.9); await wait(.6); print("btns ", H.btns.keys()); print("use at ", H.btns.use, " sz ", H.size, " hit ", H.hit_btn(H.btns.use[0])); ev.call(0, H.btns.use[0], true); await wait(.1); ev.call(0, H.btns.use[0] if H.btns.has("use") else Vector2.ZERO, false); await wait(1.6); print("in car ", P.car != null, " near ", P.near_car(), )
		ev.call(0, H.btns.gas[0], true); await wait(1.5); print("speed ", P.car.fv); ev.call(0, H.btns.gas[0], false); ev.call(0, H.btns.pause[0], true); await wait(.1); ev.call(0, H.btns.pause[0], false); await wait(.1); print("paused ", get_tree().paused, " menu ", H.menu_ != null); H.toggle_pause(); await wait(.1); print("resumed ", not get_tree().paused, " ", H.menu_)
		H.open_map(); await get_tree().process_frame; ev.call(0, Vector2(H.size.x * .5, H.size.y * .3), true); await get_tree().process_frame; ev.call(0, Vector2(H.size.x * .5, H.size.y * .3), false); await get_tree().process_frame; await get_tree().process_frame; print("way ", G.missions.has_way, " route ", G.missions.route.size()); ev.call(0, Vector2(H.size.x - 40, 40), true); await get_tree().process_frame; ev.call(0, Vector2(H.size.x - 40, 40), false); await get_tree().process_frame; await get_tree().process_frame; print("map closed ", not H.mapv, " paused ", get_tree().paused)
	if only == "final":
		await wait(4.0); P.teleport(Vector3(-322, 0, -170)); P.yaw = -2.0; G.data.weapons = {"fists": 1, "rifle": 200, "pistol": 50}; P.weapon = "rifle"; P.body.set_weapon("rifle"); var ps := []
		for i in 3: var q = load("res://scripts/ped.gd").new(); q.kind = ["f1", "m2", "m1"][i]; G.main.add_child(q); q.dress(i + 4); q.global_position = P.global_position + Basis(Vector3.UP, P.yaw) * Vector3(-2.5 + i * 1.3, 0, -6 - i); q.gy = q.position.y; q.state = "cower" if i == 1 else "shop"
		G.hud.aim = true; P.aim_t = 9; await wait(.7); G.hud.fire = true; await wait(.13); await shot("f1"); G.hud.fire = false; G.hud.aim = false; await wait(1.0); P.yaw += PI; await wait(.3); P.yaw -= .9; await wait(.2); await shot("f2")
		G.wanted = 0; G.hour = 21.9; G.world.rain_t = .7; G.rain = .5; G.world.wat = .8; G.world.cloud = 1; G.world.cloud_t = 1; G.world.wx = 900; G.world.sky_t = 0; var c := preload("res://scripts/car.gd").make("supercar", 9); G.main.add_child(c); var r := G.nearest_road(Vector3(-200, 0, -80)); var dd: Vector3 = r.dir; c.look_at_from_position(r.pos + Vector3.UP * .4 + Vector3(dd.z, 0, -dd.x) * 1.6, r.pos + Vector3.UP * .4 + Vector3(dd.z, 0, -dd.x) * 1.6 + dd); await wait(.5); P.enter_car(c); await wait(1.2); await shot("f3")
	if only == "smash":
		var Car := preload("res://scripts/car.gd"); var ks: Array = G.FLEET.keys(); G.traffic.t = 0
		for i in 60:
			if P.car: P.leave_car(true)
			P.hp = 100; P.dead = false; G.wanted = 0
			var c := Car.make(ks[i % ks.size()]); G.main.add_child(c); var e: Dictionary = G.edges[(i * 37) % G.edges.size()]; var sa: Vector3 = e.p[0]; var d: Vector3 = (e.p[1] - e.p[0]); d.y = 0; d = d.normalized().rotated(Vector3.UP, [0.0, .7, 1.57, 2.4][i % 4])
			c.look_at_from_position(sa + Vector3.UP * .5, sa + Vector3.UP * .5 + d); P.enter_car(c); G.hud.gas = 1
			if i % 3 == 0:
				var o := Car.make("saloon"); G.main.add_child(o); o.global_transform = Transform3D(c.global_basis, c.global_position - c.global_basis.z * 14); o.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC; o.freeze = i % 2 == 0
			c.linear_velocity = d * (18 + i % 5 * 9); await wait(1.6)
			if is_instance_valid(c):
				print(i, " ", c.kind, " hp ", int(c.hp), " v ", snappedf(c.linear_velocity.length(), .1), " fin ", c.global_position.is_finite(), " y ", snappedf(c.global_position.y - G.height(c.global_position.x, c.global_position.z), .1))
				if i % 4 == 1: c.hurt(c.hp - 80, null); await wait(6.0); print("   exploded ", not is_instance_valid(c) or c.dead, " player dead ", P.dead, " ts ", Engine.time_scale); await wait(5.0); print("   back ", not P.dead, " ts ", Engine.time_scale)
	if only == "soak":
		var cc = preload("res://scripts/car.gd").make("hothatch"); G.main.add_child(cc); var rr := G.nearest_road(P.global_position); cc.look_at_from_position(rr.pos + Vector3.UP * .5, rr.pos + Vector3.UP * .5 + rr.dir); P.enter_car(cc)
		for i in 20:
			if P.car == null or not is_instance_valid(cc) or cc.dead: break
			P.hp = 100; cc.hp = 1000; G.wanted = 0; await auto(cc, G.nodes[(i * 53) % G.nodes.size()], 14, 16)
			var M := func(m) -> int: return int(Performance.get_monitor(m))
			print("SOAK ", i, " objs ", M.call(Performance.OBJECT_COUNT), " res ", M.call(Performance.OBJECT_RESOURCE_COUNT), " nodes ", M.call(Performance.OBJECT_NODE_COUNT), " orph ", M.call(Performance.OBJECT_ORPHAN_NODE_COUNT), " memMB ", M.call(Performance.MEMORY_STATIC) / 1048576, " vidMB ", M.call(Performance.RENDER_VIDEO_MEM_USED) / 1048576, " texMB ", M.call(Performance.RENDER_TEXTURE_MEM_USED) / 1048576, " bufMB ", M.call(Performance.RENDER_BUFFER_MEM_USED) / 1048576, " cars ", get_tree().get_nodes_in_group("cars").size(), " peds ", get_tree().get_nodes_in_group("peds").size(), " wx ", int(G.world.wx), " rain ", G.rain)
	if only == "churn":
		for i in 80:
			var np: Vector3 = G.nodes[(i * 53) % G.nodes.size()]; P.teleport(np); P.hp = 100; await wait(3.0)
			if i % 8 == 7: print("CHURN ", i, " objs ", int(Performance.get_monitor(Performance.OBJECT_COUNT)), " nodes ", int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), " orph ", int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)), " memMB ", int(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576), " cars ", get_tree().get_nodes_in_group("cars").size(), " peds ", get_tree().get_nodes_in_group("peds").size())
	if only == "traffic":
		P.teleport(Vector3(-296, 0, -159) + Vector3(9, 0, 3)); var hits := {}
		for i in 45:
			await wait(2); if i % 5: continue
			var ai := get_tree().get_nodes_in_group("cars").filter(func(q): return q.mode == "ai"); var v := 0.0; var bad := 0; var off := 0; var low := 0
			for c in ai:
				v += absf(c.fv); if c.stuck > 3: bad += 1; print("  stuck ", c.kind, " ", c.global_position, " edge ", G.edges[c.edge].n, " left ", int(c.path_left()), " ahead ", c.ahead(12), " st ", c.stuck)
				var r := G.nearest_road(c.global_position, 0); if r.d > 5: off += 1; print("  off ", c.kind, " ", c.global_position, " d ", r.d, " on ", G.edges[c.edge].n, " fv ", c.fv, " up ", c.global_basis.y.y)
				if c.hp < 950: low += 1
			print(i * 2, "s ai ", ai.size(), " avg ", v / maxi(ai.size(), 1), " stuck ", bad, " off ", off, " dmg ", low, " peds ", get_tree().get_nodes_in_group("peds").size(), " wanted ", G.wanted, " hp ", P.hp)
	if only == "all" or only == "walk":
		await shot("spawn"); print("peds ", get_tree().get_nodes_in_group("peds").size(), " cars ", get_tree().get_nodes_in_group("cars").size(), " pos ", P.global_position, " floor ", P.is_on_floor())
		P.teleport(G.missions.starts.position + Vector3(1, 0, 0)); await wait(.5); print("ctx ", G.hud.context()); G.hud.press("ctx"); await wait(.3); await shot("talk"); G.missions.begin(G.missions.cur()); G.hud.close_menu(); await wait(1); print("ob ", G.missions.ob.t, " tcar ", G.missions.tcar.global_position)
		var c = G.missions.tcar; P.teleport(c.global_position + c.global_basis.x * 2.2); await wait(.8); P.yaw = c.global_rotation.y + .6; await wait(.4); await shot("car"); P.enter_car(c); await wait(.5); print("in car ", P.car != null, " ob ", G.missions.ob.t); await auto(c, G.garage.door_pos(), 16, 17); await shot("drive"); await auto(c, G.garage.door_pos(), 14, 12); print("dist to garage ", c.global_position.distance_to(G.garage.door_pos()), " ctx ", G.hud.context())
		G.wanted = 0; await G.garage.enter(0); await wait(1.0); print("money ", G.data.money, " mission ", G.data.mission, " owned ", G.data.owned.size())
	if only == "all" or only == "garage":
		if not G.garage.inside:
			for k in G.FLEET: for z in 2: var pc: Color = G.PAINTS[(z * 7 + hash(k)) % 16]; G.data.owned.append({"k": k, "c": [pc.r, pc.g, pc.b, .6], "up": {"engine": 0, "brakes": 0, "tyres": 0, "armour": 0, "wheel": ""}})
			await G.garage.enter(0)
		await wait(1.); P.global_position.z = 34; P.yaw = .15; await wait(.4); await shot("garage"); P.global_position.z = -20; P.yaw = .5; await wait(.3); await shot("garage2"); G.garage.show_car("supercar"); await wait(.6); await shot("showroom"); G.hud.close_menu()
		var c = G.garage.shown[0]; await G.garage.leave(c); await wait(1); print("left garage, in car ", P.car != null, " ", P.global_position)
	if only == "all" or only == "fight":
		if P.car: P.leave_car()
		P.teleport(Vector3(-240, 0, -122)); G.data.weapons = {"fists": 1, "pistol": 60, "smg": 200, "shotgun": 30, "rifle": 200}; P.weapon = "rifle"; P.body.set_weapon("rifle"); await wait(3.0); var t = P.find_target(80, 3.0); print("target ", t)
		if t: P.yaw = atan2(-(t.global_position.x - P.global_position.x), -(t.global_position.z - P.global_position.z)); P.pit = -.03
		G.hud.fire = true; await wait(.5); await shot("shoot"); await wait(1.2); G.hud.fire = false; print("wanted ", G.wanted, " kills ", G.data.stats.kills, " ammo ", P.ammo()); G.wanted = 3.0; G.seen_t = 0
		for i in 30: await wait(1.0); G.seen_t = 0; P.hp = 100; var cp := get_tree().get_nodes_in_group("cars").filter(func(q): return q.mode == "cop"); if i % 3 == 0: print(i, " cops cars ", cp.size(), " nearest ", cp.map(func(q): return [int(q.global_position.distance_to(P.global_position)), int(q.fv), snappedf(q.stuck, .1), int(q.hp), q.pi_, q.path.size(), G.nearest_road(q.global_position).d]), " phs ", P.hp, " foot ", get_tree().get_nodes_in_group("peds").filter(func(q): return q.state == "cop").size())
		await shot("cops")
	if only == "all" or only == "night":
		G.wanted = 0; G.hour = 21.6; G.world.cloud = .9; G.world.cloud_t = 1; G.world.rain_t = .8; G.world.wx = 500; G.rain = .7; G.world.wat = 1; P.teleport(Vector3(-470, 0, -330)); await wait(.5); var c := preload("res://scripts/car.gd").make("coupe", 3); G.main.add_child(c); var r := G.nearest_road(Vector3(-480, 0, -300)); c.look_at_from_position(r.pos + Vector3.UP * .4, r.pos + Vector3.UP * .4 + r.dir); await wait(.6); P.enter_car(c); await auto(c, Vector3(-27, 0, 53), 9, 15); await shot("night"); c.hurt(960, null); await wait(2); await shot("fire"); await wait(5.5); await shot("boom"); print("dead ", P.dead)
	if only == "all" or only == "map": G.hud.open_map(); await get_tree().process_frame; await get_tree().process_frame; await shot("map"); G.hud.mapv = false; get_tree().paused = false; G.hud.toggle_pause(); await get_tree().process_frame; await get_tree().process_frame; await shot("pause")
	print("TEST DONE"); get_tree().quit()
