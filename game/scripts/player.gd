extends CharacterBody3D
var body: Node3D
var cam := Camera3D.new()
var yaw := 0.0; var pit := -.12
var car: RigidBody3D
var dead := false
var hp := 100.0
var sprint := false
var stam := 1.0
var brandish := 0.0
var aim_t := 0.0
var cd := 0.0
var clip := {}
var weapon := "fists"
var target: Node3D
var aiming_at: Object
var shk := 0.0
var enter_t := 0.0
var cam_pos := Vector3.ZERO
var idle_look := 0.0
var cam_mode := 0
var step := 0.0
var fall := 0.0
var spot := SpotLight3D.new()
var kn := 0.0
var regen := 0.0
var last_safe := Vector3.ZERO
var immune := 0.0
var swim := 0.0
func _ready() -> void:
	collision_layer = 8; collision_mask = 3 | 16; floor_max_angle = .95; floor_snap_length = .4; var c := CollisionShape3D.new(); var s := CapsuleShape3D.new(); s.radius = .32; s.height = 1.78; c.shape = s; c.position.y = .9; add_child(c); c.name = "cs"
	body = preload("res://scripts/person.gd").new(); body.kind = G.WHO[int(G.data.get("who", 0))][1]; body.rag_owner = self; add_child(body); skin()
	cam.top_level = true; cam.far = 9000; cam.near = .12; cam.fov = 68; add_child(cam); cam.current = true; hp = G.data.hp if G.data.hp > 10 else 100.0
	spot.light_color = Color(1, .95, .85); spot.light_energy = 0; spot.spot_range = 60; spot.spot_angle = 34; spot.spot_attenuation = .9; spot.shadow_enabled = false; add_child(spot); spot.top_level = true
	if G.data.weapons.size() > 1: weapon = G.data.weapons.keys()[-1]; body.set_weapon(weapon)
func set_who(i: int) -> void:
	G.data.who = i; body.queue_free(); body = load("res://scripts/person.gd").new(); body.kind = G.WHO[i][1]; body.rag_owner = self; add_child(body); skin(); body.set_weapon(weapon)
func skin() -> void:
	var o: int = int(G.data.get("outfit", 0)); body.mi.set_instance_shader_parameter("shirt", [Color(.30, .21, .12) if int(G.data.get("who", 0)) == 0 else Color(.38, .08, .14), Color(.42, .07, .08), Color(.15, .24, .15), Color(.50, .48, .42), Color(.07, .16, .34)][o % 5]); body.mi.set_instance_shader_parameter("trou", [Color(.09, .125, .22), Color(.05, .05, .055), Color(.2, .17, .12)][o % 3]); body.mi.set_instance_shader_parameter("shoe", Color(.30, .29, .28)); body.mi.set_instance_shader_parameter("hair", Color(.12, .075, .045)); body.mi.set_instance_shader_parameter("style", [0., 1., 3., 0., 0.][o % 5])
func shake(v: float) -> void: shk = maxf(shk, v)
func _physics_process(dt: float) -> void:
	immune -= dt
	if dead or kn > 0:
		kn -= dt; velocity = Vector3.ZERO
		if not dead and (kn <= 0 or (body.rag and body.rag.calm > .5 and kn < 2.0)): kn = 0; body.unrag(); body.play("idle"); fall = 0
		return
	if tw_t < 1.0: glide(dt); return
	if car: drive(dt); return
	var h = G.hud; var mv: Vector2 = h.move; var dir := Vector3(mv.x, 0, mv.y).rotated(Vector3.UP, yaw); var m := minf(mv.length(), 1.0)
	aim_t -= dt; brandish = maxf(0, brandish - dt); var aim: bool = aim_t > 0 or h.aim; sprint = h.sprint and stam > .05 and m > .5 and not aim; stam = clampf(stam + (dt * .16 if not sprint else -dt * .075), 0, 1)
	var sp := (6.4 if sprint else (3.9 if m > .62 else 1.75)) * (m if m > .62 else (1.0 if m > .12 else 0.0)); if aim: sp = minf(sp, 2.2)
	var hv := Vector3(velocity.x, 0, velocity.z); hv = hv.move_toward(dir.normalized() * sp, dt * (26 if is_on_floor() else 6)); velocity.x = hv.x; velocity.z = hv.z
	if is_on_floor():
		if fall > 9: hurt((fall - 9) * 7, null); shake(.2)
		fall = 0
		if h.jump: h.jump = false; if not vault(): velocity.y = 5.6; body.play("jump")
	else: velocity.y -= 17 * dt; fall = maxf(fall, -velocity.y)
	h.jump = false; move_and_slide()
	# reservoirs
	var gy := G.height(position.x, position.z); if not G.garage.inside and position.y < gy - 6: position.y = gy + 1.5; velocity = Vector3.ZERO
	if aim: body.rotation.y = lerp_angle(body.rotation.y, yaw, dt * 14)
	elif hv.length() > .3: body.rotation.y = lerp_angle(body.rotation.y, atan2(-hv.x, -hv.z), dt * 11)
	var v := hv.length(); body.speed = v
	if not (body.anim == "punch" and body.pt < .4):
		if not is_on_floor() and velocity.y > 1 or fall > 4: body.anim = "jump"
		elif v > 3.4: body.anim = "run"
		elif v > .3: body.anim = "walk"
		else: body.anim = "idle"
	body.aiming = move_toward(body.aiming, 1.0 if aim and weapon != "fists" else 0.0, dt * 7); body.pitch = pit * .9 + .05
	step += v * dt; if step > (1.5 if v < 3 else 2.3) and is_on_floor(): step = 0; Sfx.play3d("step", position, -16)
	cd -= dt; if h.fire: shoot()
	regen += dt; if regen > 6 and hp < 50: hp += dt * 4
	if randf() < .02 and is_on_floor(): last_safe = position
var tw_t := 1.0; var tw_d := 1.0; var tw: Array = []; var tw_end := Callable()
func glide_to(pts: Array, secs: float, done := Callable()) -> void: tw = [global_position] + pts; tw_t = 0.0; tw_d = secs; tw_end = done; velocity = Vector3.ZERO; $cs.disabled = true
func glide(dt: float) -> void:
	tw_t = minf(tw_t + dt / tw_d, 1.0); var f := smoothstep(0, 1, tw_t) * (tw.size() - 1); var i := mini(int(f), tw.size() - 2); global_position = tw[i].lerp(tw[i + 1], f - i)
	if tw_t >= 1.0: $cs.disabled = car != null; fall = 0; if tw_end.is_valid(): tw_end.call()
func vault() -> bool: # climb walls and hedges up to about head height
	var sp := get_world_3d().direct_space_state; var f: Vector3 = -body.global_basis.z; var ray := func(a: Vector3, b: Vector3) -> Dictionary: var q := PhysicsRayQueryParameters3D.create(a, b, 3); q.exclude = [get_rid()]; return sp.intersect_ray(q)
	var lo: Dictionary = ray.call(global_position + Vector3.UP * .45, global_position + Vector3.UP * .45 + f * 1.25); if lo.is_empty(): return false
	var top: Vector3 = lo.position + f * .22; var up: Dictionary = ray.call(Vector3(top.x, global_position.y + 2.5, top.z), Vector3(top.x, global_position.y + .3, top.z)); if up.is_empty(): return false
	var h: float = up.position.y - global_position.y; if h < .35 or h > 2.15: return false
	if not ray.call(global_position + Vector3.UP * (h + .5), up.position + f * .3 + Vector3.UP * .5).is_empty(): return false
	var over: Vector3 = up.position + f * .95; var dn: Dictionary = ray.call(over + Vector3.UP * .6, over + Vector3.DOWN * 3.0); var land: Vector3 = dn.position if dn else over
	body.play("climb"); body.bl = 18; Sfx.play3d("whoosh", global_position, -8); glide_to([up.position - f * .35 + Vector3.UP * -.25, up.position + Vector3.UP * .05, land + Vector3.UP * .05], .42 + h * .22, func(): body.bl = 12; body.play("idle")); return true
func wp() -> Dictionary: return G.WEAPONS[weapon]
func ammo() -> int: return int(G.data.weapons.get(weapon, 0))
func find_target(rng: float, cone := .35) -> Node3D:
	var best: Node3D; var bs := 1e9; var f := -cam.global_basis.z; var o := cam.global_position
	for p in get_tree().get_nodes_in_group("peds"):
		if p.state == "down": continue
		var r: Vector3 = p.global_position + Vector3.UP * 1.2 - o; var d := r.length(); if d > rng: continue
		var a := f.angle_to(r); if a > cone: continue
		var s := a * 30 + d * .12 - (4.0 if p.state in ["cop", "fight"] or p.tag != "" else 0.0); if s < bs: bs = s; best = p
	return best
func shoot() -> void:
	if cd > 0: return
	var w := wp(); cd = w.rate; aim_t = 1.6; var o := cam.global_position; var f := -cam.global_basis.z
	if weapon == "fists":
		if car: return
		body.steer += 1; body.play("punch"); var t := find_target(5.5, 1.2); aim_t = 0
		if t and t.global_position.distance_to(global_position) < 2.0: body.rotation.y = atan2(-(t.position.x - position.x), -(t.position.z - position.z)); t.hurt(w.dmg, true); t.position += (t.position - position).normalized() * .25; Sfx.play3d("punch", t.position, 0); shake(.05)
		else: Sfx.play3d("whoosh", position, -10)
		return
	if ammo() <= 0: Sfx.ui("click"); cd = .35; G.toast.emit("Out of ammo", false); return
	G.data.weapons[weapon] = ammo() - 1; clip[weapon] = int(clip.get(weapon, w.mag)) - 1; brandish = 4
	if clip[weapon] <= 0: clip[weapon] = w.mag; cd = 1.5; Sfx.ui("reload")
	body.recoil = 1; shake(.035 if weapon != "shotgun" else .09); var mz: Vector3 = body.muzzle(); if car: mz = car.global_position + car.global_basis.x * (car.info.W / 2 + .2) + Vector3.UP * 1.0
	target = find_target(w.rng, .16 if not car else .5); var aimp = o + f * w.rng
	if target: aimp = target.global_position + Vector3.UP * (1.15 if target.state != "cower" else .7)
	else:
		var r := PhysicsRayQueryParameters3D.create(o + f * 2.6, o + f * w.rng, 7); r.exclude = [get_rid()] + ([car.get_rid()] if car else []); var h := get_world_3d().direct_space_state.intersect_ray(r); if h: aimp = h.position
	Sfx.gun(weapon, mz)
	for i in w.pel:
		var d = (aimp - mz).normalized(); d = (d + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * w.spread * (1.6 if car else 1.0)).normalized(); var r := PhysicsRayQueryParameters3D.create(mz, mz + d * w.rng, 7); r.exclude = [get_rid()] + ([car.get_rid()] if car else []); var h := get_world_3d().direct_space_state.intersect_ray(r); var e: Vector3 = h.position if h else mz + d * w.rng
		G.main.shot_fx(mz, e, weapon, i == 0)
		if h:
			if h.collider.has_meta("ped"): var hs: float = 2.2 if h.position.y > h.collider.global_position.y + 1.5 else 1.0; h.collider.get_meta("ped").hurt(w.dmg * hs, true); G.hud.hit = .15
			elif h.collider.has_method("hurt"): h.collider.hurt(w.dmg * 2.0, self); G.main.sparks(h.position, 3); Sfx.play3d("clank", h.position, -8); if h.collider.kind == "police": G.crime(.12, position)
			else: G.main.bullet_hole(h.position, h.normal)
	G.main.gunfire(mz)
func use() -> void: # context button
	if dead or kn > 0: return
	if car:
		if car.linear_velocity.length() > 7: bail(); return
		leave_car(); return
	if G.missions.interact(): return
	if G.garage.interact(): return
	if G.life.interact(): return
	var c := near_car(); if c: enter_car(c)
func bail() -> void: # roll out of a moving car
	var c := car; var v := c.linear_velocity; var out := c.global_basis.x; leave_car(true); global_position = c.global_position + out * (c.info.W / 2 + 1.0) + Vector3.UP * .5; immune = 0; knock(v * .95 + out * 3.0, maxf(0, v.length() - 9) * 1.5); Sfx.play3d("whoosh", global_position)
var blend_t := 1.0; var blend_from := Transform3D()
func cam_blend() -> void: blend_from = cam.global_transform; blend_t = 0.0
func near_car() -> RigidBody3D:
	var b: RigidBody3D; var bd := 4.2
	for c in get_tree().get_nodes_in_group("cars"):
		if c.dead: continue
		var l: Vector3 = c.global_basis.inverse() * (global_position - c.global_position); var d := Vector2(maxf(absf(l.x) - c.info.W / 2, 0), maxf(absf(l.z) - c.info.L / 2, 0)).length() + absf(l.y) * .4; if d < 2.4 and d < bd: bd = d; b = c
	return b
func enter_car(c: RigidBody3D) -> void:
	cam_blend()
	if c.mode in ["ai", "cop"]:
		var d: Node3D = c.driver; if d:
			var P = load("res://scripts/ped.gd").new(); P.kind = d.kind; G.main.add_child(P); P.dress(randi()); P.global_position = c.global_position + c.global_basis.x * 2.1; P.gy = P.position.y
			if d.kind == "cop": P.state = "cop"; P.wpn = "pistol"
			elif randf() < .3: P.state = "fight"; P.hostile = true; G.toast.emit(["Oi! That's me motor!", "Gerroff me car!", "You what?!"][randi() % 3], false)
			else: P.scare(P.global_position - global_position); G.toast.emit(["Me shopping's in there!", "I'll ring our Darren!", "Not again..."][randi() % 3], false)
		G.crime(1.1 if c.kind == "police" else .55, global_position); G.data.stats.stolen += 1
	elif c.garage_id < 0 and not c.has_meta("mine"): G.data.stats.stolen += 1; G.crime(1.0 if c.kind == "police" else (.35 if randf() < .3 else .0), global_position); if randf() < .3: Sfx.play3d("alarm", c.global_position, -6)
	c.set_meta("mine", true); c.clear_driver(); c.siren = false; car = c; c.set_mode("player"); c.flee = false; $cs.disabled = true; body.play("drive"); body.aiming = 0; if body.gun: body.gun.visible = false
	yaw = c.global_rotation.y; Sfx.play3d("door", c.global_position, -4); body.bl = 40; G.hud.on_vehicle(true); G.missions.on_enter(c); if not G.garage.inside: Sfx.start_radio()
func leave_car(force := false) -> void:
	cam_blend(); var c := car; car = null; var off = c.global_basis.x * (c.info.W / 2 + .75); var p = c.global_position + off; var r := PhysicsRayQueryParameters3D.create(c.global_position + Vector3.UP * .9, p + Vector3.UP * .9, 1)
	if get_world_3d().direct_space_state.intersect_ray(r): p = c.global_position - off
	c.thr = 0; c.brk = 1; c.mode = "idle"; global_position = p + Vector3.UP * .25; velocity = c.linear_velocity * .3; $cs.disabled = false; body.play("idle"); body.bl = 12; body.position = Vector3.ZERO; body.rotation = Vector3(0, c.global_rotation.y, 0); if body.gun: body.gun.visible = true
	Sfx.play3d("door", p, -4); G.hud.on_vehicle(false); Sfx.stop_radio(); G.missions.on_leave(c)
func drive(dt: float) -> void:
	if not is_instance_valid(car): car = null; return
	var h = G.hud; global_position = car.global_position; velocity = car.linear_velocity; car.steer = -h.steer; car.hand = h.hand
	if h.gas > 0: car.thr = h.gas; car.brk = 0 if car.fv > -1 else 1.0
	elif h.brake > 0:
		if car.fv > 1.2: car.brk = h.brake; car.thr = 0
		else: car.brk = 0; car.thr = -h.brake
	else: car.thr = 0; car.brk = .06
	body.steer = car.steer; body.global_transform = car.global_transform * Transform3D(Basis(), car.seat_pos()); G.data.stats.km += car.linear_velocity.length() * dt / 1000.0
	cd -= dt; brandish = maxf(0, brandish - dt); if h.fire and weapon != "fists": shoot()
	if h.fire and weapon == "fists": h.horn = true
	regen += dt
	var wl := -999.0; if car.global_position.y < G.height(car.global_position.x, car.global_position.z) - 8 and not G.garage.inside: car.global_position.y = G.height(car.global_position.x, car.global_position.z) + 1; car.linear_velocity = Vector3.ZERO
func _process(dt: float) -> void:
	var h = G.hud; var lk: Vector2 = h.look; h.look = Vector2.ZERO; var s: float = .0042 * G.data.set.sens; yaw -= lk.x * s; pit = clampf(pit - lk.y * s * (-1 if G.data.set.invert else 1), -1.1, .75); idle_look = 0.0 if lk.length() > .5 else idle_look + dt
	if body.bl > 12 and body.anim == "drive" and body.pt > .6: body.bl = 14
	shk = maxf(0, shk - dt * .7); var sh := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shk
	if car and is_instance_valid(car):
		var sp := car.linear_velocity.length()
		if idle_look > 1.1 and sp > 2: var dir := car.linear_velocity if sp > 5 and car.fv > 0 else (-car.global_basis.z); yaw = lerp_angle(yaw, atan2(-dir.x, -dir.z), dt * clampf(sp * .22, .6, 3.6)); pit = lerpf(pit, -.13, dt * 1.6)
		if cam_mode == 2:
			cam.global_transform = Transform3D(car.global_basis.orthonormalized() * Basis(Vector3.UP, wrapf(yaw - car.global_rotation.y, -PI, PI) if idle_look < 1.1 else 0.0), car.to_global(Vector3(car.info.seat[0], minf(car.info.seat[1] + .60, car.info.H - .24), car.info.seat[2] - .12))); cam.fov = 76; body.visible = false
		else:
			body.visible = true; var D: float = car.info.L * (1.02 if cam_mode == 0 else .74) + 1.3 + sp * .022; place_cam(car.global_position + Vector3.UP * (car.info.H * .78 + .25), D, dt, 14.0, 1); cam.fov = lerpf(cam.fov, 66 + clampf(sp * .42, 0, 20), dt * 3)
	else:
		body.visible = true; var aim: bool = aim_t > 0 or h.aim; var piv := global_position + Vector3.UP * (1.58 if not dead else .6) + Basis(Vector3.UP, yaw) * Vector3(.42 if aim else .28, 0, 0); place_cam(piv, 1.75 if aim else 3.1, dt, 26, 1); cam.fov = lerpf(cam.fov, 54 if aim else 67, dt * 8)
	if blend_t < 1.0: blend_t = minf(blend_t + dt / .55, 1); cam.global_transform = blend_from.interpolate_with(cam.global_transform, smoothstep(0, 1, blend_t))
	if fly_t < 1.0: fly(dt)
	cam.global_position += cam.global_basis * sh
	var ni: float = G.world.night(); spot.visible = car != null and (ni > .3 or G.rain > .4) and not G.garage.inside
	if spot.visible: spot.light_energy = 34.0; spot.global_transform = car.global_transform * Transform3D(Basis(Vector3.RIGHT, -.045), Vector3(0, .75, -car.info.L / 2 - .1))
	aiming_at = null
	if brandish > 0 and not car:
		var f := -cam.global_basis.z
		for c in get_tree().get_nodes_in_group("cars"): var r: Vector3 = c.global_position - cam.global_position; if r.length() < 16 and f.angle_to(r) < .12: aiming_at = c
var cam_d := 2.0; var fly_t := 1.0; var fly_a := Vector3.ZERO; var fly_b := Vector3.ZERO; var fly_done := false; var fly_who := 0
func swap_to(i: int, to: Vector3) -> void: fly_a = global_position; fly_b = to; fly_t = 0.0; fly_done = false; fly_who = i; G.hud.hide_ui = true; Sfx.ui("whoosh")
func fly(dt: float) -> void: # satellite-style zoom out, across and back in
	fly_t = minf(fly_t + dt / 4.2, 1.0); var u := smoothstep(0, .33, fly_t); var d := smoothstep(.67, 1.0, fly_t); var m := smoothstep(.28, .72, fly_t)
	if fly_t > .5 and not fly_done: fly_done = true; set_who(fly_who); teleport(fly_b)
	var alt := 330.0; var p := fly_a.lerp(fly_b, m); p.y = lerpf(p.y + 2, p.y + alt, u) if fly_t < .5 else lerpf(p.y + alt, p.y + 2, d); var top := Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -PI / 2 + .02), p); var k := u * (1.0 - d); cam.global_transform = cam.global_transform.interpolate_with(top, clampf(k * 1.6, 0, 1)); cam.fov = lerpf(cam.fov, 50, k)
	if fly_t >= 1.0: G.hud.hide_ui = false; G.hud.big(G.WHO[fly_who][0], Color(1, .82, .3), 1.8)
func place_cam(piv: Vector3, d: float, dt: float, k: float, mask: int) -> void:
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pit); var to := piv + b.z * d; var q := PhysicsRayQueryParameters3D.create(piv, to, mask); var h := get_world_3d().direct_space_state.intersect_ray(q); if h: to = h.position + h.normal * .18
	var gy := G.height(to.x, to.z) + .22; if not G.garage.inside and to.y < gy: to.y = gy
	cam_d = minf(cam_d + dt * 7.0, piv.distance_to(to)); to = piv + (to - piv).normalized() * cam_d; cam_pos = to; cam.global_position = to; cam.global_basis = b
func hurt(d: float, by) -> void:
	if dead or immune > 0: return
	regen = 0; if G.data.armor > 0: var a := minf(G.data.armor, d * .7); G.data.armor -= a; d -= a
	hp -= d; G.hud.pain = clampf(G.hud.pain + d * .03, 0, 1); if d > 5: shake(.06)
	if by is Node3D: G.hud.hurt_from(by.global_position)
	if hp <= 0: die()
func knock(v: Vector3, d: float) -> void:
	if kn > 0 or immune > 0 or dead: return
	kn = 3.6; $cs.disabled = false; tw_t = 1.0; body.ragdoll(v * .75 + Vector3.UP * 2.6, 2.0); hurt(d, null)
func die() -> void:
	dead = true; G.data.stats.floored += 1; if car: leave_car(true)
	body.ragdoll(velocity + Vector3.UP, 1.2); G.hud.big("FLOORED", Color(.75, .1, .08)); Sfx.ui("sting"); Engine.time_scale = .35; G.missions.fail("You were floored"); await get_tree().create_timer(3.4, true, false, true).timeout; respawn(Vector3(-660, 0, -175), "Patched up at the hospital", 100)
func nicked() -> void:
	if dead: return
	dead = true; G.data.stats.nicked += 1; body.play("surrender"); if car: leave_car(true); body.play("surrender")
	G.hud.big("NICKED", Color(.2, .4, .85)); Sfx.ui("sting"); Engine.time_scale = .5; G.missions.fail("You were nicked"); await get_tree().create_timer(3.2, true, false, true).timeout
	for w in G.data.weapons: if w != "fists": G.data.weapons[w] = int(G.data.weapons[w] * .5)
	respawn(Vector3(-420, 0, 60), "Released on bail", 150)
func respawn(p: Vector3, msg: String, fee: int) -> void:
	await G.hud.fade(1); Engine.time_scale = 1; G.wanted = 0; dead = false; kn = 0; hp = 100; body.unrag(); for c in get_tree().get_nodes_in_group("peds") : c.queue_free()
	for c in get_tree().get_nodes_in_group("cars"): if c.mode == "cop": c.queue_free()
	var r := G.nearest_road(p, 3); var side: Vector3 = Vector3(-r.dir.z, 0, r.dir.x) * ((G.edges[r.e].w / 2 if r.e >= 0 else 0.0) + 1.0); teleport(r.pos + side); body.play("idle"); G.pay(-mini(fee, int(G.data.money)), msg); G.hour = fmod(G.hour + 3, 24); immune = 3; G.save_game(); await get_tree().create_timer(.4).timeout; G.hud.fade(0)
func teleport(p: Vector3) -> void: tw_t = 1.0; $cs.disabled = car != null; global_position = Vector3(p.x, G.height(p.x, p.z) + .3, p.z); velocity = Vector3.ZERO; fall = 0
func next_weapon(d := 1) -> void:
	var k: Array = G.data.weapons.keys(); weapon = k[posmod(k.find(weapon) + d, k.size())]; body.set_weapon(weapon); if car and body.gun: body.gun.visible = false
	Sfx.ui("click")
