extends Node
const Ped := preload("res://scripts/ped.gd")
const Car := preload("res://scripts/car.gd")
var t := 0.0; var t2 := 0.0; var pk := {}
var max_cars := 13; var max_peds := 20
var pool := ["supermini", "supermini", "hothatch", "saloon", "saloon", "estate", "estate", "suv", "suv", "fellranger", "van", "van", "pickup", "taxi", "coupe", "classicmini", "roadster", "muscle", "supercar", "supermini", "hothatch", "bus"]
var pgrid := {}
var on := true
func _ready() -> void:
	for i in G.world.parked.size():
		var p: Array = G.world.parked[i]; var k := Vector2i(floori(p[0] / 50.0), floori(p[2] / 50.0)); if not pgrid.has(k): pgrid[k] = []
		pgrid[k].append(i)
func away(p: Vector3, dmin: float) -> bool:
	var c := get_viewport().get_camera_3d(); var r := p - c.global_position; if r.length() < dmin: return false
	return r.length() > 95 or (-c.global_basis.z).dot(r.normalized()) < .45
func pick_edge(r0: float, r1: float, urban: bool) -> Array:
	var pp: Vector3 = G.player.global_position; var v: Vector3 = G.player.car.linear_velocity * 2.5 if G.player.car else Vector3.ZERO
	for i in 14:
		var a := randf() * TAU; var q := pp + v + Vector3(cos(a), 0, sin(a)) * randf_range(r0, r1); var r := G.nearest_road(q, 0)
		if r.e >= 0 and (G.edges[r.e].core or (urban and G.edges[r.e].c != "V")) and G.edges[r.e].l > 20 and (not urban or G.edges[r.e].u == 1): return [r.e, clampf(r.s, 4, G.edges[r.e].l - 6), r.pos]
	return []
func _process(dt: float) -> void:
	if not on or G.garage.inside: return
	t -= dt; t2 -= dt; var pp: Vector3 = G.player.global_position
	if t < 0:
		t = .22; var cars := 0; var cops := 0
		for c in get_tree().get_nodes_in_group("cars"):
			var d: float = c.global_position.distance_to(pp); if c == G.player.car or c.mission_tag != "": continue
			if c.mode in ["ai", "cop"]:
				if c.mode == "cop": cops += 1
				else: cars += 1
				if d > (230 if c.mode == "ai" else 330) or (d > 70 and c.stuck > 6 and away(c.global_position, 60)): c.queue_free()
			elif c.has_meta("pk"):
				if d > 125: pk.erase(c.get_meta("pk")) if c.get_meta("pk") in pk else null; c.queue_free()
			elif d > 260 and c.garage_id < 0: c.queue_free()
		var quiet := .45 if G.hour < 6 or G.hour > 22 else 1.0
		if cars < int(max_cars * quiet): spawn_car()
		cops_tick(cops); parked_tick(pp)
	if t2 < 0:
		t2 = .3; var n := 0
		for p in get_tree().get_nodes_in_group("peds"):
			if p.tag != "" or p.state == "shop": continue
			n += 1; if p.global_position.distance_to(pp) > 120: p.queue_free()
		if n < int(max_peds * (.3 if G.hour < 6 or G.hour > 23 else 1.0) * (.6 if G.rain > .4 else 1.0)): spawn_ped()
	# wanted level cooling
	if G.wanted > 0:
		G.seen_t += dt; if G.seen_t > 9: G.wanted = maxf(0, G.wanted - dt * (.10 if G.wanted > 2 else .16))
		if int(t * 100) % 5 == 0:
			for c in get_tree().get_nodes_in_group("cars"): if c.mode == "cop" and c.global_position.distance_to(pp) < 55: G.seen_t = 0; G.last_seen = pp
			for p in get_tree().get_nodes_in_group("peds"): if p.kind == "cop" and p.state == "cop" and p.global_position.distance_to(pp) < 40: G.seen_t = 0; G.last_seen = pp
func spawn_car() -> void:
	var e := pick_edge(75, 170, false); if e.is_empty() or not away(e[2], 55): return
	for c in get_tree().get_nodes_in_group("cars"): if c.global_position.distance_to(e[2]) < 13: return
	var k: String = pool[randi() % pool.size()]; if k == "bus" and not G.edges[e[0]].c in ["A", "S"]: k = "saloon"
	var c := put_car(k, e, 1 if randf() < .5 else -1); c.set_mode("ai"); c.set_driver(["m1", "m2", "m3", "f1", "f2"][randi() % 5], randi()); c.linear_velocity = -c.global_basis.z * 7
func put_car(k: String, e: Array, d: int) -> RigidBody3D:
	var c := Car.make(k); G.main.add_child(c); c.set_edge(e[0], d, e[1] if d > 0 else G.edges[e[0]].l - e[1]); var a: Vector3 = c.path[c.pi_]; var b: Vector3 = c.path[mini(c.pi_ + 1, c.path.size() - 1)]; if a == b: b = a + Vector3.FORWARD
	c.look_at_from_position(a + Vector3.UP * .25, b + Vector3.UP * .25); return c
func spawn_ped() -> void:
	var e := pick_edge(30, 85, true); if e.is_empty(): return
	var p := Ped.new(); p.kind = ["m1", "m2", "m3", "f1", "f2", "m1", "f1"][randi() % 7] if randf() > .03 else "cop"; G.main.add_child(p); p.dress(randi(), p.kind == "cop"); p.put(e[0], 1 if randf() < .5 else -1, e[1], 1.0 if randf() < .5 else -1.0)
	if p.kind == "cop": p.wpn = "pistol"
	if not away(p.position, 28): p.queue_free()
func parked_tick(pp: Vector3) -> void:
	var k := Vector2i(floori(pp.x / 50.0), floori(pp.z / 50.0)); var n := 0
	for i in range(-2, 3):
		for j in range(-2, 3):
			for q in pgrid.get(k + Vector2i(i, j), []):
				if pk.has(q): continue
				var p: Array = G.world.parked[q]; var pos := Vector3(p[0], p[1], p[2]); var d := pos.distance_to(pp); if d > 95 or (d < 30 and pk.size() > 6 and not away(pos, 22)): continue
				if hash(q * 31) % 100 > (62 if G.data.set.gfx > 0 else 35): pk[q] = null; continue
				var c := Car.make(["supermini", "hothatch", "saloon", "estate", "suv", "supermini", "estate", "hothatch", "fellranger", "van", "pickup", "classicmini", "coupe", "saloon"][hash(q) % 14] if hash(q * 7) % 60 != 0 else ["supercar", "muscle", "roadster"][q % 3], hash(q * 3) % 12); G.main.add_child(c)
				var n3 := Vector3(G.height(pos.x - 1.5, pos.z) - G.height(pos.x + 1.5, pos.z), 3, G.height(pos.x, pos.z - 1.5) - G.height(pos.x, pos.z + 1.5)).normalized(); c.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, n3)) * Basis(Vector3.UP, p[3]), pos + Vector3.UP * .04); c.set_meta("pk", q); c.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC; c.freeze = true; pk[q] = c; n += 1; if n > 1: return
	if pk.size() > 200:
		for q in pk.keys(): var p: Array = G.world.parked[q]; if Vector3(p[0], p[1], p[2]).distance_to(pp) > 170: pk.erase(q)
func cops_tick(n: int) -> void:
	var w := int(ceilf(G.wanted - .001)); if G.wanted < 1: return
	if n < [0, 1, 2, 3, 5, 7][w] and randf() < .25:
		var e := pick_edge(110, 200, false); if e.is_empty() or not away(e[2], 80): return
		var to: Vector3 = G.player.global_position - e[2]; var r := G.nearest_road(e[2], 0); var c := put_car("police" if w < 4 or randf() < .6 else "fellranger", e, 1 if r.dir.dot(to) > 0 else -1); c.set_mode("cop"); c.set_driver("cop", randi()); c.lights = true; c.linear_velocity = -c.global_basis.z * 14
	if w >= 2 and randf() < .02 * w: Sfx.radio()
func cop_out(c: RigidBody3D) -> void:
	c.mode = "idle"; c.siren = true; c.clear_driver(); var n := 2 if G.wanted >= 2 else 1
	for i in n:
		var p := Ped.new(); p.kind = "cop"; G.main.add_child(p); p.dress(randi(), true); p.global_position = c.global_position + c.global_basis.x * (1.7 if i == 0 else -1.7) + Vector3.UP * .1; p.gy = p.position.y; p.state = "cop"; p.wpn = "pistol" if G.wanted < 3 else ("smg" if G.wanted < 4.2 else "rifle"); p.hp = 100 + 25 * G.wanted
	get_tree().create_timer(60).timeout.connect(func(): if is_instance_valid(c) and G.player.car != c and c.garage_id < 0: c.siren = false)
