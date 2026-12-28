extends "res://scripts/car.gd"
# A caravan: one axle, a drawbar, and a ball joint to whatever is pulling it.
var tug: RigidBody3D; var joint: PinJoint3D; var sway := 0.0; var warned := 0.0; var road := false; var jw := 0.0
func ball(c: RigidBody3D) -> Vector3: return Vector3(0, c.info.fwh, c.info.fw) if c.info.has("fw") else Vector3(0, info.hy, c.info.L / 2 + .14)
func eye() -> Vector3: return Vector3(0, info.hy, info.hitch)
func _ready() -> void:
	spec = G.FLEET[kind]; info = G.cars.cars[kind]; mass = spec[3]; collision_layer = 2; collision_mask = 1 | 2; add_to_group("cars"); add_to_group("vans")
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM; center_of_mass = Vector3(0, .72, info.ra - .22); angular_damp = .5; linear_damp = .0; linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE; can_sleep = true
	inertia = Vector3(info.L * info.L * .09, info.L * info.L * .095, info.W * info.W * .20) * mass; var pm := PhysicsMaterial.new(); pm.friction = .3; pm.bounce = .08; physics_material_override = pm
	var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); var y0 := .52 if kind != "semi" else 1.24; bx.size = Vector3(info.W - .08, info.H - y0 - .03, info.L - .1); cs.shape = bx; cs.position = Vector3(0, y0 + bx.size.y / 2, 0); add_child(cs)
	cs = CollisionShape3D.new(); bx = BoxShape3D.new(); bx.size = Vector3(.3, .16, 1.05) if kind != "semi" else Vector3(2.2, .5, 3.4); cs.shape = bx; cs.position = Vector3(0, .46, info.hitch + .62) if kind != "semi" else Vector3(0, .92, info.ra); add_child(cs)
	mesh.mesh = G.meshes[kind]; add_child(mesh); for s in mesh.mesh.get_surface_count(): mesh.set_surface_override_material(s, G.mats[["paint", "trim"][s]])
	mesh.visibility_range_end = 420; load("res://scripts/person.gd").blob(self, Vector2(info.W * 1.35, info.L * 1.15), .92); set_wheels(info.wheel); recolor([Color(.84, .84, .81), Color(.80, .78, .72), Color(.86, .87, .88)][paint_i % 3] if kind != "semi" or paint_i % 3 else Color(.80, .52, .06), .05); contact_monitor = true; max_contacts_reported = 4
func set_wheels(st: String) -> void:
	for w in wheels: w.queue_free()
	wheels.clear()
	for i in 2: var h := MeshInstance3D.new(); h.mesh = G.meshes["wheel_" + st]; h.material_override = G.mats.wheel; h.visibility_range_end = 160; add_child(h); wheels.append(h); var sc: float = info.R / .33; h.scale = Vector3(info.tw / .22, sc, sc); h.position = wp(i)
func can_hitch(c: RigidBody3D) -> bool: return tug == null and not dead and c != null and not c.boat and not c.kind in ["bus", "caravan", "caravan2", "semi"] and c.tow == null and (kind == "semi") == (c.kind == "tractor")
func hitch(c: RigidBody3D) -> void: # swing her round on to the ball
	tug = c; c.tow = self; freeze = false; mode = "tow"; var b := Basis(Vector3.UP, c.global_rotation.y); if c.global_basis.y.y > .5: b = c.global_basis.orthonormalized()
	global_transform = Transform3D(b, c.global_transform * ball(c) - b * eye()); linear_velocity = c.linear_velocity; angular_velocity = Vector3.ZERO; sleeping = false; c.sleeping = false
	joint = PinJoint3D.new(); G.main.add_child(joint); joint.global_position = c.global_transform * ball(c); joint.node_a = c.get_path(); joint.node_b = get_path(); joint.exclude_nodes_from_collision = true
	if has_meta("pk"): G.traffic.pk[get_meta("pk")] = null; remove_meta("pk")
	mission_tag = "van"
func unhitch() -> void:
	if joint and is_instance_valid(joint): joint.queue_free()
	joint = null; if tug and is_instance_valid(tug): tug.tow = null
	tug = null; mode = "idle"; sleeping = false
func explode() -> void: unhitch(); super()
func _exit_tree() -> void: if joint and is_instance_valid(joint): joint.queue_free()
func _physics_process(dt: float) -> void:
	tick += 1
	if fire_t >= 0: fire_t -= dt; if fire_t < 0: explode()
	if tug and (not is_instance_valid(tug) or tug.dead): tug = null; unhitch(); if road: queue_free(); return
	if freeze: return
	if global_position.y < -60 and global_position.y > -250: queue_free(); return
	if tick % 40 == 0 and tug == null and global_position.distance_to(G.player.global_position) > 420: queue_free(); return
	if tug: # shaken off the ball?
		jw = jw + dt if (tug.global_transform * ball(tug)).distance_to(global_transform * eye()) > 1.1 else 0.0
		if jw > .4: jw = 0; unhitch(); G.toast.emit("The trailer's come off!", false); return
	if sleeping and tug == null: return
	var b := global_basis; var fwd := -b.z; fv = linear_velocity.dot(fwd); var space := get_world_3d().direct_space_state; var fz := mass * 9.8 * .47; var k := fz / .09; var cd := .7 * sqrt(k * mass / 2.0); ground = 0; slip = 0
	brk = 1.0 if tug == null else clampf(tug.brk * .8 + (.5 if tug.hand and absf(tug.fv) < 3 else 0.0), 0, 1)
	var pts := [wp(0), wp(1)]; if tug == null: pts.append(Vector3(0, info.R, info.hitch + .4))
	for i in pts.size():
		var o := to_global(pts[i] + Vector3(0, RAY, 0)); var rq := PhysicsRayQueryParameters3D.create(o, o - b.y * (RAY + info.R + .16), 1); rq.exclude = [get_rid()]; var h := space.intersect_ray(rq); var cpr := -.14
		if h:
			ground += 1; cpr = RAY + info.R - o.distance_to(h.position); var n: Vector3 = h.normal; var rel: Vector3 = h.position - global_position; var v := linear_velocity + angular_velocity.cross(rel - b * center_of_mass); var share := 1.0 if i < 2 else .16
			var load_ := clampf((k * cpr + fz - cd * v.dot(b.y)) * share, 0, fz * 3.4); var side := fwd.cross(n).normalized(); var wf := n.cross(side).normalized(); var vl := v.dot(side); var vf := v.dot(wf); var lim := .92 * load_
			var fl := clampf(-vl * mass / 2 * 10.0, -lim, lim); var ff := clampf(-vf * mass / 2 * 8, -lim * brk, lim * brk) - signf(vf) * minf(absf(vf) * 30, 90); slip = maxf(slip, clampf((absf(vl) - 2.5) / 5, 0, 1)); apply_force(b.y * load_ + side * fl + wf * ff, rel); if i < 2: spin[i] = fmod(spin[i] + vf * dt / info.R, TAU)
		if i < 2: comp[i] = lerpf(comp[i], clampf(cpr, -.14, .16), .5)
	var sp := linear_velocity.length(); apply_central_force(-linear_velocity * sp * .9) # a wall being pushed through the air
	if tug:
		var a := wrapf(global_rotation.y - tug.global_rotation.y, -PI, PI); if absf(a) > 1.15: apply_torque(Vector3.UP * -(a - signf(a) * 1.15) * inertia.y * 26)
		sway = move_toward(sway, clampf((sp - 29.0) / 12.0, 0, 1), dt * .35); if sway > .02 and tug.mode == "player": # snaking: too fast with a van on the back
			apply_torque(Vector3.UP * sin(Time.get_ticks_msec() * .0042) * sway * inertia.y * 2.6); warned -= dt; if sway > .3 and warned < 0: warned = 14; G.toast.emit("She's snaking! Ease off!", false)
	if tick % 6 == 0 and sp > 2.5 and tug and tug.mode == "player": hit_people()
func _process(_dt: float) -> void:
	var cam := get_viewport().get_camera_3d(); if not cam: return
	if cam.global_position.distance_to(global_position) < 90 and not freeze:
		for i in 2: var w := wheels[i]; w.position.y = info.R + comp[i]; w.basis = (Basis(Vector3.RIGHT, -spin[i]) if i == 0 else Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, spin[i])) * Basis.from_scale(Vector3(info.tw / .22, info.R / .33, info.R / .33))
	if tick % 10 == 0: var on: bool = tug != null and (G.world.night() > .3 or G.rain > .3) and not dead; mesh.set_instance_shader_parameter("lights", 1.0 if on else 0.0); mesh.set_instance_shader_parameter("brake", 1.0 if tug and tug.brk > .1 and tug.mode != "idle" else 0.0)
