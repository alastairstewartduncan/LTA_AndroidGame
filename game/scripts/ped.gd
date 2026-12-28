extends "res://scripts/person.gd"
# Townsfolk and police on foot
var state := "walk"      # walk idle flee cower down fight cop
var hp := 100.0
var edge := -1; var dirn := 1; var side := 1.0; var pts := PackedVector3Array(); var pi_ := 0
var vel := Vector3.ZERO
var st_t := 0.0
var body := AnimatableBody3D.new()
var ws := 1.35
var tick := randi() % 10
var fire := 0.0
var cash := randi_range(5, 60)
var hostile := false
var tag := ""; var pose := ""
var by_car := true
var wpn := ""
var gy := 0.0
var bump := 0.0
func _ready() -> void:
	super(); add_to_group("peds"); var c := CollisionShape3D.new(); var s := CapsuleShape3D.new(); s.radius = .3; s.height = 1.75; c.shape = s; c.position.y = .88; body.collision_layer = 4; body.collision_mask = 0; body.sync_to_physics = false; body.add_child(c); add_child(body); body.set_meta("ped", self); ws = randf_range(1.15, 1.6)
var lane_o := randf_range(.5, 1.7) if randf() < .75 else randf_range(5.6, 6.6)
var off := 0.0
func put(e: int, d: int, s: float, sd: float) -> void:
	edge = e; dirn = d; side = sd; var E: Dictionary = G.edges[e]; var p: PackedVector3Array = E.p.duplicate(); if d < 0: p.reverse()
	pts = PackedVector3Array(); var n := p.size()
	for i in n:
		var v := p[mini(i + 1, n - 1)] - p[maxi(i - 1, 0)]; v.y = 0; v = v.normalized(); pts.append(p[i] + Vector3(-v.z, 0, v.x) * (E.w / 2 + 1.0 if E.c != "V" else lane_o) * sd)
	pi_ = 0; var a := 0.0
	while pi_ < n - 2 and a + pts[pi_].distance_to(pts[pi_ + 1]) < s: a += pts[pi_].distance_to(pts[pi_ + 1]); pi_ += 1
	position = pts[pi_].move_toward(pts[pi_ + 1], s - a) if s > 0 else position; gy = position.y + .1; pi_ += 1
func knock(v: Vector3, dmg: float, mine: bool) -> void:
	if state == "down": return
	vel = v * .75 + Vector3.UP * clampf(v.length() * .28, 1, 5); hurt(dmg, mine, true)
	Sfx.play3d("thud", global_position, 0)
	if hp > 0: state = "down"; ragdoll(vel, 2.5); st_t = 3.4
func hurt(d: float, mine: bool, car := false) -> void:
	if state == "down" and hp <= 0: return
	hp -= d; G.main.puff(global_position + Vector3.UP * 1.2, Color(.35, .02, .02))
	if mine: G.crime(.45 if kind == "cop" else .22, global_position)
	if hp <= 0:
		state = "down"; ragdoll(vel if car else (global_position - G.player.global_position).normalized() * 2.6 + Vector3.UP * .6, 1.2); st_t = 18.0; body.collision_layer = 0; if wpn != "" and hold != "": G.main.drop_gun(global_position, wpn)
		set_weapon("")
		if mine:
			G.data.stats.kills += 1; if kind == "cop": G.crime(.7, global_position)
			else: G.crime(.35, global_position)
			G.main.drop_cash(global_position, cash)
		if tag != "": G.missions.on_kill(self)
	elif state != "down":
		if state == "cop" or hostile: pass
		elif randf() < .22 and not car: hostile = true; state = "fight"
		else: scare(global_position - G.player.global_position)
func scare(dv: Vector3) -> void:
	if state in ["down", "cop", "fight", "shop", "robbed"]: return
	dv.y = 0; state = "flee" if randf() < .8 else "cower"; st_t = randf_range(5, 11); vel = dv.normalized() * randf_range(3.4, 4.4)
	if randf() < .4: Sfx.play3d("scream" if kind[0] == "f" else "shout", global_position, -3)
func _process(dt: float) -> void:
	tick += 1; var d := global_position.distance_to(G.player.global_position); rate = 0.0 if d < 25 else (.05 if d < 60 else .12)
	if tick % 10 == 0: look_to = G.player.global_position + Vector3.UP * 1.5 if d < 4.5 and state in ["walk", "idle", "shop", "cop", "fight"] else Vector3.INF
	st_t -= dt; bump -= dt; super(dt) # the pose engine lives in person.gd
	match state:
		"walk":
			anim = "walk" if ws < 1.42 else "walk2"; speed = ws; var t := pts[pi_] - position; t.y = 0; if off > 0 and pi_ > 0: var sv := pts[pi_] - pts[pi_ - 1]; t += Vector3(-sv.z, 0, sv.x).normalized() * off
			if t.length() < .5:
				pi_ += 1
				if pi_ >= pts.size(): turn()
			else:
				var v := t.normalized(); var av := Vector3.ZERO
				if d < .75 and G.player.car == null and bump < 0: bump = 6.0; G.hud.sub(["Watch where you're going!", "Ey, steady on.", "D'you mind?", "Alreet, cock?", "Mind me shopping!"][randi() % 5])
				if d < 1.1 and G.player.car == null: av = (position - G.player.global_position).normalized() * .8
				move(v * ws + av, dt)
			if tick % 90 == 0 and randf() < .06: state = "idle"; st_t = randf_range(2, 7)
			if tick % 12 == 0: danger()
		"idle": anim = "phone" if hash(get_instance_id()) % 2 == 0 else "idle"; speed = 0; if st_t < 0 and pts.size() > 1: state = "walk"
		"shop": anim = pose if pose != "" else "idle"
		"robbed": anim = "handsup"
		"flee":
			anim = "run" if vel.length() > 3.5 else "jog"; speed = vel.length(); move(vel, dt)
			if tick % 20 == 0 and hits_wall(): vel = vel.rotated(Vector3.UP, randf_range(.7, 2.2) * (1 if randf() < .5 else -1))
			if st_t < 0: rejoin()
		"cower": anim = "cower"; if st_t < 0: rejoin()
		"down":
			if st_t < 0:
				if hp <= 0: queue_free()
				else: unrag(); gy = position.y; state = "walk"; scare(global_position - G.player.global_position)
		"fight": combat(dt, d)
		"cop":
			if G.wanted < 1 and not hostile: state = "walk"; set_weapon(""); rejoin()
			else: combat(dt, d)
func combat(dt: float, d: float) -> void:
	var tp: Vector3 = G.player.global_position; var to := tp - global_position; to.y = 0; fire -= dt
	if G.player.dead: anim = "idle"; aiming = 0; return
	var armed := wpn != "" ; var rng := 26.0 if armed else 1.5
	if armed and hold != wpn: set_weapon(wpn)
	if d > rng or (armed and tick % 30 < 1 and not sees()):
		aiming = move_toward(aiming, 0, dt * 4); anim = "run"; speed = 4.1; var v := to.normalized() * 4.1; if hits_wall(): v = v.rotated(Vector3.UP, 1.2 if tick % 200 < 100 else -1.2)
		move(v, dt); if d > 75 and state == "fight": rejoin(); hostile = false
	else:
		face(to, dt * 9); speed = 0
		if armed:
			anim = "idle"; aiming = move_toward(aiming, 1, dt * 4); pitch = atan2(tp.y + (.4 if G.player.car else 1.1) - global_position.y - 1.4, d)
			if fire <= 0 and aiming > .9 and sees():
				fire = randf_range(.5, 1.1) if wpn == "pistol" else randf_range(.12, .4); recoil = 1; G.main.shot_fx(muzzle(), tp + Vector3(randf_range(-.5, .5), 1.1 + randf_range(-.4, .4), randf_range(-.5, .5)), wpn)
				if randf() < clampf(.62 - d * .012 - (G.player.velocity.length() * .03) - (.18 if G.player.car else 0.0), .08, .6):
					if G.player.car: G.player.car.hurt(22, self); if randf() < .3: G.player.hurt(4, self)
					else: G.player.hurt(7 if wpn == "pistol" else 5, self)
			if kind == "cop" and d < 2.0 and G.wanted < 2.5: arrest(dt)
		else:
			if fire <= 0: fire = .9; steer += 1; play("punch"); if d < 1.7: G.player.hurt(7, self); Sfx.play3d("punch", global_position, -2)
			elif pt > .45: anim = "punch"
		if kind == "cop" and d < 1.9 and G.player.car and G.player.car.linear_velocity.length() < 1: arrest(dt)
var arr := 0.0
func arrest(dt: float) -> void:
	arr += dt; if arr > 1.6: arr = 0; G.player.nicked()
func sees() -> bool:
	var a := global_position + Vector3.UP * 1.5; var r := PhysicsRayQueryParameters3D.create(a, G.player.global_position + Vector3.UP * 1.2, 1); return get_world_3d().direct_space_state.intersect_ray(r).is_empty()
func hits_wall() -> bool:
	var a := global_position + Vector3.UP * .8; var r := PhysicsRayQueryParameters3D.create(a, a - global_basis.z * 1.3, 1); return not get_world_3d().direct_space_state.intersect_ray(r).is_empty()
func rejoin() -> void:
	var r := G.nearest_road(global_position, 2)
	if r.e >= 0 and (G.edges[r.e].c != "V" or G.edges[r.e].u == 1): var p := position; put(r.e, 1 if randf() < .5 else -1, 0, side); var b := 1e9; for i in pts.size(): var q := pts[i].distance_squared_to(p); if q < b: b = q; pi_ = i
	state = "walk" if r.e >= 0 and pts.size() > 1 else "idle"; st_t = 9; pi_ = clampi(pi_, 0, maxi(pts.size() - 1, 0))
func turn() -> void:
	var E: Dictionary = G.edges[edge]; var n: int = E.b if dirn > 0 else E.a; var c := []
	for k in G.adj[n]: if k != edge and G.edges[k].u == 1: c.append(k)
	if c.is_empty(): put(edge, -dirn, 0, -side); return
	var k: int = c[randi() % c.size()]; put(k, 1 if G.edges[k].a == n else -1, 0, side); 
	while pi_ < pts.size() - 1 and pts[pi_].distance_to(G.nodes[n]) < 6: pi_ += 1
func danger() -> void:
	for c in get_tree().get_nodes_in_group("cars"):
		var v: Vector3 = c.linear_velocity; if v.length_squared() < 40: continue
		var r: Vector3 = global_position - c.global_position; var t := r.dot(v) / v.length_squared(); if t > 0 and t < 1.3 and (r - v * t).length() < 1.7: vel = v.cross(Vector3.UP).normalized() * 4.2 * (1 if r.dot(v.cross(Vector3.UP)) > 0 else -1); state = "flee"; st_t = 1.4; return
	if G.player.brandish > 0 and global_position.distance_to(G.player.global_position) < 14 and randf() < .3: scare(global_position - G.player.global_position)
func floor_y() -> float:
	var r := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.1, global_position + Vector3.DOWN * 4, 1); var h := get_world_3d().direct_space_state.intersect_ray(r); return h.position.y if h else G.height(position.x, position.z)
func face(v: Vector3, k: float) -> void:
	if v.length_squared() > .001: rotation.y = lerp_angle(rotation.y, atan2(-v.x, -v.z), clampf(k, 0, 1))
func move(v: Vector3, dt: float) -> void:
	face(v, dt * 7); if hold != "" or state != "walk": pass
	if state in ["flee", "fight", "cop"] and hits_wall() and tick % 2 == 0: return
	position += v * dt; if tick % 7 == 0: gy = floor_y(); 
	position.y = lerpf(position.y, gy, clampf(dt * 10, 0, 1)); aiming = move_toward(aiming, 0, dt * 4)
