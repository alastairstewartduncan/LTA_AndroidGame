extends RigidBody3D
# Raycast-suspension vehicle. Modes: idle (parked/abandoned), player, ai (traffic), cop.
var kind := "saloon"
var spec: Array
var info: Dictionary
var mesh := MeshInstance3D.new()
var wheels: Array[MeshInstance3D] = []
var mode := "idle"
var paint_i := 0
var paint := Color.WHITE
var up := {"engine": 0, "brakes": 0, "tyres": 0, "armour": 0, "wheel": ""}
var garage_id := -1
var hp := 1000.0
var dead := false
var fire_t := -1.0
var thr := 0.0; var brk := 0.0; var steer := 0.0; var hand := false; var steer_a := 0.0
var fv := 0.0             # forward speed
var gear := 1; var rpm := 0.0
var slip := 0.0
var ground := 0
var comp := [0.0, 0.0, 0.0, 0.0]
var spin := [0.0, 0.0, 0.0, 0.0]
var driver: Node3D
var lights := false
var siren := false
var dmgv := 0.0
var path := PackedVector3Array(); var pi_ := 0; var edge := -1; var to_node := -1
var stuck := 0.0; var rev := 0.0; var cruise := 9.0; var honk := 0.0; var wait := 0.0
var smoke := -1
var aud: AudioStreamPlayer3D
var tick := randi() % 8
var ai_blocked := false
var flee := false
var mission_tag := ""
var air := 0.0
var skid_t := 0.0
var last_hit := 0.0
const RAY := 0.38
const DRIVEN := {"hyper": 2, "volt": 2, "lm": 1, "lorry": 1, "tractor": 1, "coupe": 1, "supercar": 1, "roadster": 1, "muscle": 1, "bus": 1, "campervan": 1, "suv": 2, "fellranger": 2, "pickup": 2, "police": 2} # 0 front, 1 rear, 2 both
const SPORT := {"hyper": 1.0, "lm": 1.5, "volt": .9, "supercar": .8, "coupe": .4}                # how hard the air pushes them down
var nos := 1.0; var nosing := false; var topv := 75.0
const LEAN := {"hyper": .35, "lm": .25, "volt": .4, "lorry": 1.3, "tractor": 1.2, "supercar": .45, "coupe": .65, "hothatch": .8, "bus": 1.3, "van": 1.45, "motorhome": 1.7, "campervan": 1.5, "suv": 1.25, "fellranger": 1.5, "classicmini": 1.1}
var shift_t := 0.0; var lv_ := Vector3.ZERO; var ac := Vector3.ZERO; var dents := [Vector4.ZERO, Vector4.ZERO, Vector4.ZERO]
func dent(at: Vector3, k: float) -> void: # push the bodywork in where it was hit
	var l := to_local(at); l = l.clamp(Vector3(-info.W / 2, .25, -info.L / 2), Vector3(info.W / 2, info.H, info.L / 2)); var b := 0
	for i in 3:
		if dents[i].w > 0 and Vector3(dents[i].x, dents[i].y, dents[i].z).distance_to(l) < .7: b = i; break
		if dents[i].w < dents[b].w: b = i
	var same: bool = dents[b].w > 0 and Vector3(dents[b].x, dents[b].y, dents[b].z).distance_to(l) < .7; dents[b] = Vector4(l.x, l.y, l.z, minf((dents[b].w if same else 0.0) + k, .42)); mesh.set_instance_shader_parameter("dent%d" % b, dents[b])
var tow: RigidBody3D; var boat := false; var flood := 0.0; var drown := 0.0
static func make(k: String, p := -1) -> RigidBody3D:
	var c: RigidBody3D = load("res://scripts/boat.gd" if k in G.BOATS else ("res://scripts/trailer.gd" if k in G.TOWED else "res://scripts/car.gd")).new(); c.kind = k; c.paint_i = p if p >= 0 else randi() % 12; return c
func _ready() -> void:
	spec = G.FLEET[kind]; info = G.cars.cars[kind]; mass = spec[3]; collision_layer = 2; collision_mask = 1 | 2; add_to_group("cars")
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM; center_of_mass = Vector3(0, info.R * .92 + (.15 if kind in ["bus", "van", "motorhome", "campervan", "lorry", "tractor"] else 0.0), .02); angular_damp = .35; linear_damp = .0; linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE; can_sleep = true
	inertia = Vector3(info.L * info.L * .095, info.L * info.L * .10, info.W * info.W * .19) * mass
	var pm := PhysicsMaterial.new(); pm.friction = .25; pm.bounce = .12; physics_material_override = pm
	var hb: float = maxf(info.hood, .7); var gc := .30 if not kind in ["supercar", "hyper", "lm", "volt"] else .20; if kind in ["lorry", "tractor"]: gc = .5
	topv = pow(spec[2] * 745.7 * .83 / .42, 1.0 / 3.0); continuous_cd = SPORT.has(kind)
	var add := func(s: Vector3, o: Vector3, ch: float):
		var cs := CollisionShape3D.new(); var cv := ConvexPolygonShape3D.new(); var pts := PackedVector3Array(); s *= .5
		for x in [-1, 1]:
			for z in [-1, 1]: pts.append_array([Vector3(x * (s.x - ch), -s.y, z * (s.z - ch)), Vector3(x * s.x, -s.y + ch, z * s.z), Vector3(x * s.x, s.y - ch, z * s.z), Vector3(x * (s.x - ch), s.y, z * (s.z - ch))])
		cv.points = pts; cs.shape = cv; cs.position = o; add_child(cs)
	if kind == "tractor": add.call(Vector3(info.W - .06, .62, info.L - .08), Vector3(0, .80, 0), .12); add.call(Vector3(info.W - .06, info.H - 1.7, 2.2), Vector3(0, (info.H + .5) / 2, -info.L / 2 + 1.16), .12)
	else: add.call(Vector3(info.W - .06, hb - gc, info.L - .08), Vector3(0, (hb + gc) / 2, 0), .12)
	if kind != "tractor": add.call(Vector3(info.W * (.74 if kind != "lorry" else .97), info.H - hb + .1, info.L * (.42 if not kind in ["bus", "van", "motorhome", "campervan", "lorry"] else .85)), Vector3(0, (info.H + hb) / 2 - .05, info.L * .06), .1)
	mesh.mesh = G.meshes[kind]; add_child(mesh)
	for s in mesh.mesh.get_surface_count(): mesh.set_surface_override_material(s, G.mats[["paint", "trim", "glass"][s]])
	mesh.visibility_range_end = 330; load("res://scripts/person.gd").blob(self, Vector2(info.W * 1.42, info.L * 1.2), .92)
	set_wheels(up.wheel if up.wheel != "" else info.wheel)
	recolor(G.PAINTS[paint_i % 16] if not kind in ["police", "taxi", "bus", "van", "motorhome"] else {"motorhome": Color(.84, .84, .82), "police": Color(.86, .87, .88), "taxi": Color(.82, .82, .84), "bus": Color(.74, .74, .70), "van": Color(.82, .83, .84)}[kind])
	contact_monitor = true; max_contacts_reported = 4
func set_wheels(st: String) -> void:
	for w in wheels: w.queue_free()
	wheels.clear()
	for i in 4:
		var h := MeshInstance3D.new(); h.mesh = G.meshes["wheel_" + st]; h.material_override = G.mats.wheel; h.visibility_range_end = 160; add_child(h); wheels.append(h); var sc: float = info.R / .33; h.scale = Vector3(info.tw / .22, sc, sc); h.position = wp(i)
func recolor(c: Color, metal := -1.0) -> void:
	paint = c; mesh.set_instance_shader_parameter("paint", c); mesh.set_instance_shader_parameter("metal", metal if metal >= 0 else (.15 if kind in ["van", "bus", "police", "taxi", "motorhome", "campervan"] else .6))
func wp(i: int) -> Vector3: return Vector3((1 if i % 2 == 0 else -1) * info.track, info.R, info.fa if i < 2 else info.ra)
func set_mode(m: String) -> void:
	mode = m; if m == "player": continuous_cd = true; freeze = false; sleeping = false
	if m == "player": collision_mask = 7 & 3
func set_driver(kindp: String, seed_: int) -> void:
	clear_driver(); driver = load("res://scripts/person.gd").new(); driver.kind = kindp; driver.rate = .25; mesh.add_child(driver); driver.dress(seed_, kindp == "cop"); driver.anim = "drive"; driver.position = seat_pos(); driver.mi.visibility_range_end = 70; driver.mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; driver.scale = Vector3.ONE * .96
func seat_pos() -> Vector3: return Vector3(info.seat[0], info.seat[1] - .92 - maxf(0, info.seat[1] + .95 - (info.H - .09)), info.seat[2] + .04)
func clear_driver() -> void:
	if driver: driver.queue_free(); driver = null
func _integrate_forces(st: PhysicsDirectBodyState3D) -> void:
	last_hit -= st.step
	for i in st.get_contact_count():
		var imp := st.get_contact_impulse(i).length() / mass; var o := st.get_contact_collider_object(i)
		if imp > 1.6 and last_hit <= 0: last_hit = .12; call_deferred("impact", imp, st.get_contact_local_position(i), o)
func impact(imp: float, at: Vector3, o) -> void:
	if not is_instance_valid(o): o = null
	var near: bool = G.player and global_position.distance_to(G.player.global_position) < 60
	if o is RigidBody3D and o.is_in_group("cars"):
		if o.mode == "idle" and o.freeze: o.freeze = false; o.apply_impulse(linear_velocity * mass * .25, at - o.global_position)
		if mode == "player" and imp > 3.0:
			G.crime(.28 if o.kind == "police" else .10, global_position)
			if o.mode == "ai": o.annoyed()
	if imp > 2.5 and near: dent(at, clampf((imp - 2.0) * .024, 0, .30))
	if mode == "player": G.crumb("impact %.1f in %s" % [imp, kind])
	hurt((minf(maxf(imp - 2.2, 0) * 13.0, 400.0) if mode == "player" else minf(maxf(imp - 1.8, 0) * 22.0, 640.0)) * (1.0 - .2 * up.armour) * (.3 if mode in ["cop", "ai"] else 1.0), null)
	if near: Sfx.play3d("crash" if imp > 4 else "thud", at, linear_to_db(clampf(imp / 9.0, .15, 1.0))); if imp > 3: G.main.sparks(at, int(clampf(imp * 2, 4, 18)))
	if mode == "player" and imp > 3: G.player.shake(minf(imp * .03, .35)); if G.data.set.get("vib", false): G.crumb("vibrate"); Input.vibrate_handheld(int(minf(imp * 8, 90)))
func drop_tow() -> void: if tow and is_instance_valid(tow): tow.unhitch()
func annoyed() -> void: honk = 1.0; wait = 1.2; if randf() < .35: flee = true; cruise = 22
func hurt(d: float, by) -> void:
	if dead: return
	hp -= d; dmgv = clampf(1.0 - hp / 1000.0, 0, 1); mesh.set_instance_shader_parameter("dmg", dmgv); mesh.set_instance_shader_parameter("broken", .75 if dmgv > .5 else 0.0)
	if hp >= 999 and dents[0].w + dents[1].w + dents[2].w > 0: for i in 3: dents[i] = Vector4.ZERO; mesh.set_instance_shader_parameter("dent%d" % i, dents[i])
	if hp < 380 and smoke < 0: G.crumb("car smoking"); smoke = G.main.take_smoke(self)
	if hp <= 90 and fire_t < 0: fire_t = 5.0; if smoke >= 0: G.main.smokes[smoke].color = Color(1, .45, .1)
	if hp <= 90 and fire_t > 4.99 and mode == "player": G.toast.emit("She's going up! Get out!", false)
	if hp <= -200: explode()
	if by == G.player and mode in ["ai", "cop"]: flee = mode == "ai"
func explode() -> void:
	if dead: return
	dead = true; fire_t = -1; hp = -999; G.main.boom(global_position + Vector3.UP); mesh.set_instance_shader_parameter("burnt", 1.0); mesh.set_instance_shader_parameter("dmg", 1.0); mesh.set_instance_shader_parameter("broken", 1.0); recolor(Color(.02, .02, .02), 0.0); mesh.set_instance_shader_parameter("dirt", 1.0)
	var was := mode; mode = "idle"; freeze = false; apply_impulse(Vector3(randf_range(-1, 1), 5.5, randf_range(-1, 1)) * mass, Vector3(randf_range(-.6, .6), 0, randf_range(-1, 1))); clear_driver()
	if garage_id >= 0: G.toast.emit("Insured. It'll be back in the garage.", false)
	if G.player.car == self: G.player.leave_car(true); G.player.hurt(200, null)
	G.main.blast(global_position, 8.5, 160, self)
	if was in ["ai", "cop"]: G.crime(.9, global_position)
	get_tree().create_timer(22).timeout.connect(func(): if is_instance_valid(self) and G.player.car != self: queue_free())
func _physics_process(dt: float) -> void:
	tick += 1
	if fire_t >= 0: fire_t -= dt; if fire_t < 0: explode()
	if freeze: return
	if global_position.y < -60 and global_position.y > -250: queue_free(); return
	var b := global_basis; var fwd := -b.z; fv = linear_velocity.dot(fwd)
	match mode:
		"ai": drive_ai(dt)
		"cop": drive_cop(dt)
		"rival": drive_rival(dt)
		"idle": thr = 0; brk = .35; steer = 0; hand = true
	if tick % 5 == 0 and global_position.y > -200: flood = clampf(G.water_y(global_position.x, global_position.z) - global_position.y - .30, 0, 1.4)
	if flood > 0: # into the lake or the river
		if drown < .1 and linear_velocity.length() > 5: G.main.splash(global_position); Sfx.play3d("splash", global_position, 0)
		sleeping = false; apply_central_force(-linear_velocity * mass * flood * 1.5 + Vector3.UP * mass * 9.8 * minf(flood, 1.0) * .72); apply_torque(-angular_velocity * inertia * flood * 2.0); drown += dt if flood > .5 else 0.0
		if drown > 1.3: thr = 0; if mode == "player" and not has_meta("sunk"): set_meta("sunk", 1); G.toast.emit("Engine's flooded. Get out and swim!", false)
		if drown > 16 and mode != "player" and garage_id < 0: queue_free(); return
	if sleeping and mode == "idle": return
	var sp := absf(fv); var smax := lerpf(.62, .10, clampf(sp / 42.0, 0, 1) ** .55) * lerpf(1.0, .34, clampf((sp - 42.0) / 70.0, 0, 1)); steer_a = move_toward(steer_a, steer * smax, dt * lerpf(3.4, 1.5, clampf(sp / 30, 0, 1)))
	var space := get_world_3d().direct_space_state; var fz := mass * 9.8 / 4.0; var k := fz / .105; var cdamp := 0.62 * sqrt(k * mass / 4.0); ground = 0; slip = 0.0
	var power: float = spec[2] * 745.7 * (1.0 + .16 * up.engine) * .92; var fmax: float = mass * (G.PUSH.get(kind, 7.4 + 3.2 * (spec[4] - 1.0)) + .5 * up.engine); var mu: float = 1.05 * spec[4] * (1.0 + .07 * up.tyres) * lerpf(1.0, .80, G.world.wat)
	var drive := 0.0; var pl := mode == "player"; var dk: int = DRIVEN.get(kind, 0); shift_t -= dt
	ac = ac.lerp((linear_velocity - lv_) / maxf(dt, .001) * b, 1.0 - exp(-dt * 7.0)); lv_ = linear_velocity
	if thr > 0: drive = minf(fmax, power / maxf(sp, 4.0)) * thr * (((.12 if shift_t > 0 else 1.0) * (.80 + .22 * sin(rpm * 2.6))) if pl else 1.0)
	elif pl and thr == 0 and sp > 3: drive = -signf(fv) * mass * .55 # engine braking
	elif thr < 0: drive = -minf(fmax * .55, power / maxf(sp, 4.0)) * -thr if fv > -11 else 0.0
	drive -= signf(fv) * (0.42 * fv * fv + 14 * sp * .6 )
	nosing = pl and nosing and nos > 0 and thr > 0 and ground_ > 1; nos = clampf(nos + (-dt / 3.2 if nosing else dt / 9.0), 0, 1)
	if nosing: apply_central_force(fwd * mass * (9.5 if fv < topv * 1.18 else 0.0)); if tick % 4 == 0: G.main.sparks(to_global(Vector3(0, .32, info.L / 2 + .15)), 1)
	for i in 4:
		var o := to_global(wp(i) + Vector3(0, RAY, 0)); var rq := PhysicsRayQueryParameters3D.create(o, o - b.y * (RAY + info.R + .16), 1); rq.exclude = [get_rid()]; var h := space.intersect_ray(rq); var cpr := -.14
		if h:
			ground += 1; var dist: float = o.distance_to(h.position); if pl and G.main.offroad and sp > 2: dist += (sin(h.position.x * 2.7 + h.position.z * 1.1) + sin(h.position.z * 3.9 - h.position.x * .7)) * .017 * minf(sp / 9.0, 1.0)
			cpr = RAY + info.R - dist; var n: Vector3 = h.normal; var rel: Vector3 = h.position - global_position; var v := linear_velocity + angular_velocity.cross(rel - b * center_of_mass)
			var load := clampf(k * cpr + fz - cdamp * v.dot(b.y), 0, fz * 3.6)
			var wf := fwd; if i < 2: wf = fwd.rotated(b.y, steer_a)
			var side := wf.cross(n).normalized(); wf = n.cross(side).normalized(); var vl := v.dot(side); var vf := v.dot(wf); var m2 := mu * (1.0 if n.y > .5 else .4)
			if h.collider is StaticBody3D and G.main.offroad and mode == "player": m2 *= .78
			var lim := m2 * load; if hand and i >= 2: lim *= .42 if sp > 4 else 1.0
			var fl := clampf(-vl * mass / 4 * 13.0, -lim, lim); var ff := drive / 4.0 * (1.2 if i >= 2 else .8)
			if pl: # a proper tyre: grip builds with slip angle, peaks near ten degrees, then lets go
				lim *= 1.07 - .07 * clampf(load / fz, 0, 2.6); fl = clampf(-lim * 1.06 * sin(1.5 * atan(10.0 * atan2(vl, absf(vf) + 1.2))), -absf(vl) * mass / 4 * 26, absf(vl) * mass / 4 * 26)
				var sh: float = [.5 if i < 2 else 0.0, .5 if i >= 2 else 0.0, .22 if i < 2 else .28][dk] if thr != 0 else .25; ff = drive * sh; if absf(ff) > lim * .96: slip = maxf(slip, clampf(absf(ff) / lim - .9, 0, .8)); ff = signf(ff) * lim * .90; fl *= .62
			if brk > 0 or (hand and i >= 2): ff += clampf(-vf * mass / 4 * 10, -1, 1) * minf(absf(vf) * mass / 4 * 10, lim * (brk * (.85 + .07 * up.brakes) if not (hand and i >= 2) else .9))
			var tot := sqrt(fl * fl + ff * ff); if tot > lim: fl *= lim / tot; ff *= lim / tot; slip = maxf(slip, clampf((tot - lim) / lim, 0, 1) * clampf(absf(vl) / 3, 0, 1))
			if absf(vl) > 2.2: slip = maxf(slip, clampf((absf(vl) - 2.2) / 5, 0, 1))
			apply_force(b.y * load + side * fl + wf * ff, rel)
			if pl and brk > .5 and not hand: slip = minf(slip, .3)
			spin[i] = fmod(spin[i] + vf * dt / info.R + (thr * dt * 14 if slip > .3 and i >= 2 else 0.0), TAU)
		comp[i] = lerpf(comp[i], clampf(cpr, -.14, .16), .5)
	ground_ = ground; air = air + dt if ground == 0 else 0.0
	if ground > 0: # stability help
		var yaw := angular_velocity.dot(b.y); var want = fv * tan(steer_a) / (info.ra - info.fa); if pl: want = clampf(want, -mu * 9.2 / maxf(sp, 4.0), mu * 9.2 / maxf(sp, 4.0))
		apply_torque(b.y * (want - yaw) * inertia.y * (((.35 if dk == 1 else .6) if hand else (1.5 if dk == 1 else 1.9)) if pl else (1.1 if hand else 3.2))); apply_central_force(-b.y * minf(fv * fv * (.35 + SPORT.get(kind, 0.0) * (.55 if pl else 0.0)), mass * 11.0))
	else:
		apply_torque((-b.y.cross(Vector3.UP) * -3.0 - angular_velocity * 1.2) * inertia.x)
	if mode == "player" and b.y.y < .25 and linear_velocity.length() < 2 and ground < 2: stuck += dt; if stuck > 1.6: stuck = 0; drop_tow(); global_transform = Transform3D(Basis(Vector3.UP, global_rotation.y), global_position + Vector3.UP * 1.2); linear_velocity = Vector3.ZERO; angular_velocity = Vector3.ZERO
	# engine note
	var gk := maxf(topv / 72.0, .62); var gs := [0.0, 11.0 * gk, 19.0 * gk, 28.0 * gk, 39.0 * gk, 54.0 * gk, 75.0 * gk]
	if sp > gs[mini(gear, 6)] * .92 and gear < 6: gear += 1; shift_t = .20 if spec[2] < 180 else .11
	elif gear > 1 and sp < gs[gear - 1] * .72: gear -= 1
	var tr := clampf((sp - gs[gear - 1] * .55) / (gs[gear] - gs[gear - 1] * .55), 0, 1); rpm = lerpf(rpm, clampf(.18 + tr * .75 + absf(thr) * .08 + slip * .15, 0, 1), dt * 9)
	if tick % 6 == 0 and mode != "idle": hit_people()
func _process(dt: float) -> void:
	var cam := get_viewport().get_camera_3d(); if not cam: return
	var d := cam.global_position.distance_to(global_position)
	if d < 90 and not freeze:
		for i in 4:
			var w := wheels[i]; w.position.y = info.R + comp[i]; var bb := Basis(Vector3.UP, (steer_a if i < 2 else 0.0)) * Basis(Vector3.RIGHT, -spin[i]); if i % 2 == 1: bb = bb * Basis(Vector3.UP, PI)
			if i % 2 == 1: bb = Basis(Vector3.UP, (steer_a if i < 2 else 0.0)) * Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, spin[i])
			w.basis = bb * Basis.from_scale(Vector3(info.tw / .22, info.R / .33, info.R / .33))
	if d < 70 and not freeze and not boat: # the body leans, dives and squats on its springs
		var lk: float = LEAN.get(kind, 1.0); mesh.rotation.z = lerpf(mesh.rotation.z, clampf(ac.x * .0062 * lk, -.075, .075), 1.0 - exp(-_dt2(dt) * 6.0)); mesh.rotation.x = lerpf(mesh.rotation.x, clampf(-ac.z * .0048 * lk, -.05, .045), 1.0 - exp(-_dt2(dt) * 6.0))
	if tick % 10 == 0:
		mesh.set_instance_shader_parameter("running", 1.0 if mode != "idle" and not dead else 0.0)
		var on: bool = (mode != "idle") and (G.world.night() > .3 or G.rain > .3 or lights) and not dead
		mesh.set_instance_shader_parameter("lights", 1.0 if on else 0.0); mesh.set_instance_shader_parameter("brake", 1.0 if mode != "idle" and (brk > .1 or (thr < 0 and fv > 1)) else 0.0); mesh.set_instance_shader_parameter("siren", 1.0 if siren and not dead else 0.0)
	if driver: driver.steer = steer
	if slip > .35 and ground > 1 and d < 60 and absf(fv) + linear_velocity.length() > 4:
		skid_t -= dt; if skid_t < 0: skid_t = .06; G.main.skid(self)
	honk = maxf(0, honk - dt)
func _dt2(dt: float) -> float: return minf(dt, .05)
func hit_people() -> void:
	var v := linear_velocity.length(); if v < 2.5: return
	for p in G.all_peds():
		if not is_instance_valid(p): continue
		var r: Vector3 = p.global_position - global_position
		if r.length_squared() > 40 or p.state == "down": continue
		var l := global_basis.inverse() * r
		if absf(l.x) < info.W / 2 + .28 and absf(l.z) < info.L / 2 + .3 and absf(l.y) < 2: p.knock(linear_velocity, v * 11, mode == "player"); if mode == "player" and v > 6: apply_central_impulse(-linear_velocity * 60)
	var pl = G.player
	if mode != "player" and pl.car == null:
		var l = global_basis.inverse() * (pl.global_position - global_position); if absf(l.x) < info.W / 2 + .25 and absf(l.z) < info.L / 2 + .3 and absf(l.y) < 1.5 and v > 4: pl.knock(linear_velocity, v * 3.2)
# ------------------------------------------------ traffic brain
func set_edge(e: int, dirn: int, s: float) -> void:
	edge = e; var E: Dictionary = G.edges[e]; to_node = E.b if dirn > 0 else E.a; var p: PackedVector3Array = E.p.duplicate(); if dirn < 0: p.reverse()
	path = lane(p, E.w); pi_ = 0; var acc := 0.0
	while pi_ < path.size() - 2 and acc + path[pi_].distance_to(path[pi_ + 1]) < s: acc += path[pi_].distance_to(path[pi_ + 1]); pi_ += 1
	cruise = {"A": 13.0, "S": 11.5, "R": 7.5, "V": 5.0}[E.c] * randf_range(.88, 1.15) * (1.35 if E.u == 0 else 1.0)
static func lane(p0: PackedVector3Array, w: float) -> PackedVector3Array:
	var p := PackedVector3Array()
	for q in p0:
		if p.is_empty() or p[p.size() - 1].distance_to(q) > .6: p.append(q)
	if p.size() < 2: return p0
	var o := PackedVector3Array(); var n := p.size()
	for i in n:
		var d := (p[mini(i + 1, n - 1)] - p[maxi(i - 1, 0)]); d.y = 0; d = d.normalized(); o.append(p[i] + Vector3(d.z, 0, -d.x) * w * .245)
	return o
func next_edge() -> void:
	var c := []; var ein: Dictionary = G.edges[edge]; var n := path.size(); var din := path[n - 1] - path[maxi(n - 2, 0)]; din.y = 0; din = din.normalized()
	for k in G.adj[to_node]:
		if k == edge: continue
		var E: Dictionary = G.edges[k]
		if not E.core or E.l < 5: continue
		var d: Vector3 = (E.p[1] - E.p[0]) if E.a == to_node else (E.p[E.p.size() - 2] - E.p[E.p.size() - 1])
		if din.dot(d.normalized()) < -.6: continue
		c.append([k, {"A": 5.0, "S": 4.0, "R": 1.0}[E.c] * (1.6 if E.n == ein.n else 1.0) * (1.0 if not (kind in G.HGV or tow) else {"A": 40.0, "S": 3.0, "R": .05}[E.c])])
	if c.is_empty():
		if global_position.distance_to(G.player.global_position) > 70: queue_free()
		set_edge(edge, 1 if G.edges[edge].b == to_node and false else (-1 if G.edges[edge].b == to_node else 1), 0.0); return
	var tot := 0.0; for q in c: tot += q[1]
	var r := randf() * tot; var pick: int = c[0][0]
	for q in c:
		r -= q[1]
		if r <= 0: pick = q[0]; break
	var a := global_position; var from := to_node; set_edge(pick, 1 if G.edges[pick].a == from else -1, 0.0)
	# curve through the junction
	var skip := 7.0; while path.size() > 2 and path[0].distance_to(path[1]) < skip: skip -= path[0].distance_to(path[1]); path.remove_at(0)
	path[0] = path[0].move_toward(path[1], minf(skip, path[0].distance_to(path[1]) * .8)); var b := path[0]; var dn := (path[1] - path[0]); dn.y = 0; dn = dn.normalized(); var den := din.x * dn.z - din.z * dn.x; var m := (a + b) / 2
	if absf(den) > .25:
		var t := ((b.x - a.x) * dn.z - (b.z - a.z) * dn.x) / den
		if t > 0 and t < 25: m = a + din * t
	for i in [.75, .5, .25, 0.0]: path.insert(0, a.lerp(m, i).lerp(m.lerp(b, i), i))
	pi_ = 0
func follow(dt: float, look: float) -> float: # returns heading error
	while pi_ < path.size() - 1:
		var a := path[pi_]; var t := path[pi_ + 1] - a; t.y = 0; var r := global_position - a; r.y = 0
		if r.dot(t) > t.length_squared() or (pi_ == path.size() - 2 and r.length() > t.length() - 2 and r.dot(t) > 0): pi_ += 1
		else: break
	var tgt := path[path.size() - 1]; var L := look; var i := pi_; var p := global_position
	if i < path.size() - 1:
		var a := path[i]; var t := path[i + 1] - a; var s := clampf((p - a).dot(t) / maxf(t.length_squared(), .01), 0, 1); p = a + t * s
	while i < path.size() - 1:
		var l := p.distance_to(path[i + 1]); if l > L: tgt = p.move_toward(path[i + 1], L); break
		L -= l; i += 1; p = path[i]; tgt = p
	dodge = move_toward(dodge, dodge_t, dt * 2.6); tgt += global_basis.x * dodge
	var lo := global_basis.inverse() * (tgt - global_position); return atan2(-lo.x, -lo.z)
var dodge := 0.0; var dodge_t := 0.0
func ahead(dist: float) -> float: # distance to obstacle; also plans a swerve round parked cars
	var best := dist; var f := -global_basis.z; var me := global_position; var hw: float = info.W / 2; dodge_t = 0.0
	for c in G.all_cars():
		if c == self or not is_instance_valid(c) or c == tow: continue
		var r: Vector3 = c.global_position - me
		if absf(r.y) > 4 or r.length_squared() > (dist + 9) * (dist + 9): continue
		var z := r.dot(f); if z < -1: continue
		var lat := r.dot(global_basis.x); var facing := absf(f.dot(-c.global_basis.z)); var ow: float = lerpf(c.info.L, c.info.W, facing) / 2; var gap: float = z - info.L / 2 - lerpf(c.info.W, c.info.L, facing) / 2
		if c.mode == "idle" and c.linear_velocity.length_squared() < .5:
			var need := hw + ow + .4; var rel := lat + dodge
			if absf(rel) < need: dodge_t = clampf(rel + need, 0, 3.0) if rel < .9 else clampf(rel - need, -2.5, 0)
			if absf(lat) < hw + ow - .05 and gap < 5: best = minf(best, maxf(gap, 0) + 3.4)
		elif z > 0 and absf(lat) < hw + ow + .1: best = minf(best, gap)
	for p in G.all_peds() + ([G.player] if G.player.car == null else []):
		if not is_instance_valid(p): continue
		var r: Vector3 = p.global_position - me; var z := r.dot(f)
		if z > 0 and z < dist + 3 and absf(r.dot(global_basis.x)) < hw + .4 and absf(r.y) < 3: best = minf(best, z - info.L / 2 - .8)
	return best
func drive_ai(dt: float) -> void:
	if path.size() < 2: return
	var err := follow(dt, 5.0 + absf(fv) * .45); steer = clampf(err * 2.0, -1, 1)
	if path_left() < 6.0: next_edge()
	if tick % 4 == 0:
		var want := cruise; var bend := 0.0; var i := pi_; var l := 0.0; var pd := -global_basis.z
		while i < path.size() - 1 and l < 8 + fv * 1.4: var d := (path[i + 1] - path[i]); l += d.length(); bend = maxf(bend, 1.0 - pd.dot(d.normalized())); i += 1
		want = minf(want, lerpf(want, 4.2, clampf(bend * 2.2, 0, 1)))
		var left := path_left(); if left < 14 and G.adj[to_node].size() > 2:
			want = minf(want, 5.5)
			if G.edges[edge].c == "R" and left < 8 and left > 3 and not flee and crossing(): want = 0
		var gap := ahead(12 + absf(fv) * 1.6); if gap < 4 + absf(fv) * 1.1 and not flee: want = minf(want, maxf(0, (gap - 2.6) * .8))
		if wait > 0: wait -= dt * 4; want = 0
		if G.player.aiming_at == self and not flee: flee = true; cruise = 24
		thr = clampf((want - fv) * .5, 0, .75); brk = clampf((fv - want - .4) * .4, 0, 1); hand = false
		stuck = stuck + dt * 4 if absf(fv) < .4 else 0.0
		if stuck > 5 and honk <= 0 and randf() < .05: honk = .7; Sfx.play3d("horn", global_position, -4)
	if stuck > 9 or rev > 0:
		if rev <= 0: rev = 1.6; stuck = 0
		rev -= dt; thr = -.6; brk = 0; steer = -steer
func crossing() -> bool:
	var n: Vector3 = G.nodes[to_node]
	for c in G.all_cars():
		if is_instance_valid(c) and c != self and c.linear_velocity.length_squared() > 9:
			var r: Vector3 = n - c.global_position; if r.length_squared() < 400 and r.dot(c.linear_velocity) > 0 and absf(c.linear_velocity.normalized().dot(-global_basis.z)) < .75: return true
	return false
func path_left() -> float:
	var l := 0.0; for i in range(pi_, path.size() - 1): l += path[i].distance_to(path[i + 1])
	return l - (global_position.distance_to(path[pi_]) if pi_ < path.size() else 0.0)
func corner_limit(top: float) -> float: # fastest speed that still leaves room to brake for every corner ahead
	var i := pi_; var out := top; var n := path.size(); if n < 2: return top
	var l := global_position.distance_to(path[mini(i + 1, n - 1)]); var f := -global_basis.z; f.y = 0; i += 1
	while i < n - 1 and l < 12 + fv * fv / 11.0:
		var a := path[i] - path[i - 1]; a.y = 0; var k := i; var m := 0.0
		while k < n - 1 and m < 9: m += path[k].distance_to(path[k + 1]); k += 1
		var b := path[k] - path[i]; b.y = 0
		if a.length_squared() > .01 and b.length_squared() > .01:
			var th := absf(a.signed_angle_to(b, Vector3.UP)); if th > .12: var vc := sqrt(7.5 * 2.8 / maxf(1.0 / cos(minf(th, 2.6) / 2) - 1.0, .004)); out = minf(out, sqrt(vc * vc + 2 * 5.5 * maxf(l - 3, 0)))
		l += path[i].distance_to(path[i + 1]); i += 1
	return out
var gap_ := 99.0
func drive_rival(dt: float) -> void:
	if path.size() < 2: return
	var err := follow(dt, 4.5 + absf(fv) * .36); if tick % 5 == 0: gap_ = ahead(24)
	var pd: float = global_position.distance_to(G.player.global_position); var rk: int = G.life.rank() if tick % 30 == 0 else get_meta("rk", 2); set_meta("rk", rk)
	var want := corner_limit(cruise * (1.18 if rk == 1 and pd > 45 else (.82 if rk == 4 and pd > 60 else 1.0)))
	if gap_ < 3 + absf(fv) * .5: want = minf(want, maxf(absf(fv) - 4, 4))
	if absf(err) > .8: want = minf(want, 4.5)
	steer = clampf(err * 2.2, -1, 1); thr = clampf((want - fv) * .4, 0, 1) * (1.0 if absf(err) < .6 or fv < 5 else .3); brk = clampf((fv - want - .5) * .35, 0, 1); hand = false; stuck = stuck + dt if absf(fv) < .9 else 0.0
	if stuck > 1.1 or rev > 0:
		if rev <= 0: rev = 1.9; stuck = 0
		rev -= dt; thr = -1.0; brk = 0; steer = -signf(err) if absf(err) > .25 else 0.0
var repath := 0.0; var ground_ := 0
func drive_cop(dt: float) -> void:
	siren = G.wanted >= 1; var tp: Vector3 = G.player.global_position; var d := global_position.distance_to(tp); var tv: Vector3 = G.player.car.linear_velocity if G.player.car else Vector3.ZERO
	if G.wanted < 1: # stand down -> become traffic
		var r := G.nearest_road(global_position, 1); mode = "ai"; siren = false
		if r.e >= 0: set_edge(r.e, 1 if r.dir.dot(-global_basis.z) > 0 else -1, r.s)
		return
	repath -= dt; var err := 0.0; var want := 44.0
	if d > 32:
		if repath <= 0 or path.size() < 2: repath = 1.6; path = G.route(global_position, tp + tv * 1.2 if G.seen_t < 6 else G.last_seen); pi_ = 0
		if tick % 5 == 0: ahead(26)
		if path.size() > 1: err = follow(dt, 7 + absf(fv) * .5)
		var i := pi_; var l := 0.0; var bend := 0.0
		while i < path.size() - 1 and l < 10 + fv * 1.1: var q := (path[i + 1] - path[i]); l += q.length(); bend = maxf(bend, 1.0 - (-global_basis.z).dot(q.normalized())); i += 1
		want = minf(lerpf(44, 8.5, clampf(bend * 1.8, 0, 1)), corner_limit(44))
	else:
		var lo := global_basis.inverse() * (tp + tv * .4 - global_position); err = atan2(-lo.x, -lo.z); want = 8 + tv.length() * 1.25 if G.player.car else (0.0 if d < 13 else 9.0)
	steer = clampf(err * 1.9, -1, 1); thr = clampf((want - fv) * .4, 0, 1); brk = clampf((fv - want - 1) * .3, 0, 1); hand = absf(err) > 1.1 and fv > 9
	stuck = stuck + dt if absf(fv) < .7 and want > 1 else 0.0
	if stuck > 1.8 or rev > 0:
		if rev <= 0: rev = 1.3; stuck = 0
		rev -= dt; thr = -.9; brk = 0; steer = -steer
	if G.player.car == null and d < 38 and stuck > 1.0: G.traffic.cop_out(self); return
	if G.player.car == null and d < 17 and absf(fv) < 2.5 or (G.player.car and d < 11 and tv.length() < 1.5 and absf(fv) < 2.5): G.traffic.cop_out(self)
