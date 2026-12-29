extends Node
const Ped := preload("res://scripts/ped.gd")
const Car := preload("res://scripts/car.gd")
var t := 0.0; var t2 := 0.0; var pk := {}
var max_cars := 13; var max_peds := 20
var pool := ["supermini", "supermini", "hothatch", "saloon", "saloon", "estate", "estate", "suv", "suv", "fellranger", "van", "van", "pickup", "taxi", "coupe", "classicmini", "roadster", "muscle", "supercar", "supermini", "hothatch", "bus", "campervan", "motorhome", "campervan", "lorry", "lorry", "coupe", "saloon", "estate", "suv", "hyper", "lm", "volt", "van", "supermini"]
var aroad := ["lorry", "lorry", "lorry", "tractor", "tractor", "tractor", "bus", "motorhome", "campervan", "estate", "suv", "van", "estate", "suv", "fellranger", "saloon", "saloon", "hothatch", "supermini", "pickup", "coupe", "taxi"]
var thin := 1.0   # thinned out by itself if the phone is struggling
var pgrid := {}
var on := true
func _ready() -> void:
	for ar in G.spots: # something very quick at the kerb wherever you start
		var r := G.nearest_road(G.spots[ar][0], 3); if r.e < 0: continue
		var E: Dictionary = G.edges[r.e]; var n := Vector3(-r.dir.z, 0, r.dir.x); var ks := ["hyper", "lm", "volt", "supercar"]
		for i in 4:
			var q: Vector3 = r.pos + r.dir * [-15.5, -9.5, 9.5, 15.5][i] + n * (E.w / 2 - .9); var r2 := G.nearest_road(q, 0); if r2.e < 0: continue
			var n2 := Vector3(-r2.dir.z, 0, r2.dir.x); if n2.dot(n) < 0: n2 = -n2
			q = r2.pos + n2 * (G.edges[r2.e].w / 2 - .75); G.world.parked.append([q.x, G.height(q.x, q.z), q.z, atan2(-r2.dir.x, -r2.dir.z), ks[i]])
	for i in G.world.parked.size():
		var p: Array = G.world.parked[i]; var k := Vector2i(floori(p[0] / 50.0), floori(p[2] / 50.0)); if not pgrid.has(k): pgrid[k] = []
		pgrid[k].append(i)
var fresh := 1.5; var last_p := Vector3.INF   # just arrived: fill the streets at once, seen or not
func away(p: Vector3, dmin: float) -> bool:
	if fresh > 0: return p.distance_to(G.player.global_position) > minf(dmin * .4, 22)
	var c := get_viewport().get_camera_3d(); var r := p - c.global_position; if r.length() < dmin: return false
	return r.length() > 95 or (-c.global_basis.z).dot(r.normalized()) < .45
func pick_edge(r0: float, r1: float, urban: bool) -> Array:
	var pp: Vector3 = G.player.global_position; var v: Vector3 = G.player.car.linear_velocity * 2.5 if G.player.car else Vector3.ZERO
	for i in 14:
		var a := randf() * TAU; var q := pp + v + Vector3(cos(a), 0, sin(a)) * randf_range(r0, r1); var r := G.nearest_road(q, 0)
		if r.e >= 0 and (G.edges[r.e].core or (urban and (G.edges[r.e].c != "V" or G.edges[r.e].u == 1))) and G.edges[r.e].l > 20 and (not urban or G.edges[r.e].u == 1): return [r.e, clampf(r.s, 4, G.edges[r.e].l - 6), r.pos]
	return []
func _process(dt: float) -> void:
	if not on or G.garage.inside: return
	t -= dt; t2 -= dt; var pp: Vector3 = G.player.global_position; fresh -= dt; if last_p == Vector3.INF or last_p.distance_to(pp) > 60: fresh = 1.5
	last_p = pp
	if fresh > 0: t = minf(t, .03); t2 = minf(t2, .03)
	if t < 0:
		t = .22; var cars := 0; var cops := 0
		for c in get_tree().get_nodes_in_group("cars"):
			var d: float = c.global_position.distance_to(pp); if c == G.player.car or c.mission_tag != "" or c.boat: continue
			if c.mode in ["ai", "cop"]:
				if c.mode == "cop": cops += 1
				else: cars += 1
				if d > (270 if c.mode == "ai" else 330) or (d > 70 and c.stuck > 6 and away(c.global_position, 60)): c.queue_free()
			elif c.has_meta("pk"):
				if d > 125: pk.erase(c.get_meta("pk")) if c.get_meta("pk") in pk else null; c.queue_free()
			elif d > 260 and c.garage_id < 0: c.queue_free()
		var quiet := .45 if G.hour < 6 or G.hour > 22 else 1.0
		var mc := int(max_cars * quiet * thin * dens()); if cars < mc: spawn_car()
		if cars < mc * .7: spawn_car()
		cops_tick(cops); parked_tick(pp)
	if t2 < 0:
		t2 = .22; var n := 0
		for p in get_tree().get_nodes_in_group("peds"):
			if p.tag != "" or p.state == "shop": continue
			n += 1; if p.global_position.distance_to(pp) > 120: p.queue_free()
		var mp := int(max_peds * thin * dens() * (1.4 if square() else 1.0) * (.35 if G.hour < 6 or G.hour > 23 else 1.0) * (.7 if G.rain > .4 else 1.0)); if n < mp: spawn_ped()
		if n < mp * .6: spawn_ped(); spawn_ped()
	# wanted level cooling
	if G.wanted > 0:
		G.seen_t += dt; if G.seen_t > 9: G.wanted = maxf(0, G.wanted - dt * (.10 if G.wanted > 2 else .16))
		if int(t * 100) % 5 == 0:
			for c in get_tree().get_nodes_in_group("cars"): if c.mode == "cop" and c.global_position.distance_to(pp) < 55: G.seen_t = 0; G.last_seen = pp
			for p in get_tree().get_nodes_in_group("peds"): if p.kind == "cop" and p.state == "cop" and p.global_position.distance_to(pp) < 40: G.seen_t = 0; G.last_seen = pp
func dens() -> float: return [.55, 1.0, 1.5][int(G.data.set.get("busy", 1))]
func spawn_car() -> void:
	var e := pick_edge(75 if fresh < 0 else 22, 200, false); if e.is_empty() or not away(e[2], 55): return
	for c in get_tree().get_nodes_in_group("cars"): if c.global_position.distance_to(e[2]) < (13.0 + (8.0 if c.info.L > 7 else 0.0)): return
	var cl: String = G.edges[e[0]].c; var k: String = aroad[randi() % aroad.size()] if cl == "A" and randf() < .7 else pool[randi() % pool.size()]; if k in ["bus", "lorry"] and not cl in ["A", "S"]: k = "saloon"
	if k == "tractor" and (cl != "A" or G.edges[e[0]].l < 45): k = "lorry" if cl == "A" else "van"
	if k in ["lorry", "tractor", "bus"]: for c in get_tree().get_nodes_in_group("cars"): if c.global_position.distance_to(e[2]) < 24: return
	var c := put_car(k, e, 1 if randf() < .5 else -1); c.set_mode("ai"); c.set_driver(["m1", "m2", "m3", "f1", "f2"][randi() % 5], randi()); c.linear_velocity = -c.global_basis.z * 7; if k in ["suv", "estate", "fellranger", "saloon"] and G.edges[e[0]].c == "A" and G.edges[e[0]].l > 60 and randf() < .38: pull(c)
	if k == "tractor": pull(c)
func pull(c: RigidBody3D) -> void: # holiday traffic
	var v = Car.make("semi" if c.kind == "tractor" else ["caravan", "caravan2"][randi() % 2]); v.road = true; G.main.add_child(v); v.hitch(c); c.cruise *= .8
func put_car(k: String, e: Array, d: int) -> RigidBody3D:
	var c = Car.make(k); G.main.add_child(c); c.set_edge(e[0], d, e[1] if d > 0 else G.edges[e[0]].l - e[1]); var a: Vector3 = c.path[c.pi_]; var b: Vector3 = c.path[mini(c.pi_ + 1, c.path.size() - 1)]; if a == b: b = a + Vector3.FORWARD
	c.look_at_from_position(a + Vector3.UP * .25, b + Vector3.UP * .25); return c
func square() -> bool: var p: Vector3 = G.player.global_position; return Vector2(p.x + 330, p.z + 178).length() < 200 or Vector2(p.x - 12, p.z - 16).length() < 170 # Berry Lane and Market Place
func spawn_ped() -> void:
	var sq := square(); var e := pick_edge((18 if sq else 30) if fresh < 0 else 6, 55 if sq else 74, true); if e.is_empty() and walkers() > 9 * dens(): return
	if e.is_empty(): e = pick_edge(35, 100, false)
	if e.is_empty(): return # out in the country: walkers on the verge
	if sq and G.edges[e[0]].c == "R" and randf() < .6: return # most of them on the main street
	var p := Ped.new(); p.kind = ["m1", "m2", "m3", "f1", "f2", "m1", "f1"][randi() % 7] if randf() > .03 else "cop"; G.main.add_child(p); p.dress(randi(), p.kind == "cop"); p.put(e[0], 1 if randf() < .5 else -1, e[1], 1.0 if randf() < .5 else -1.0)
	if p.kind == "cop": p.wpn = "pistol"
	if not away(p.position, 28): p.queue_free(); return
	if randf() < .35 and p.kind != "cop": # out in twos
		var q := Ped.new(); q.kind = ["f1", "m1", "f2", "m2", "m3"][randi() % 5]; G.main.add_child(q); q.dress(randi()); q.ws = p.ws; q.lane_o = p.lane_o + .7; q.put(e[0], p.dirn, e[1] + .3, p.side); q.off = .75
func walkers() -> int:
	var n := 0; for p in get_tree().get_nodes_in_group("peds"): if p.tag == "" and p.state != "shop": n += 1
	return n
func free_spot(p: Vector3, ry: float) -> Vector3: # nobody parks in a market stall or half through a wall: shuffle along until there is room
	var bs := BoxShape3D.new(); bs.size = Vector3(2.1, .7, 4.9); var qp := PhysicsShapeQueryParameters3D.new(); qp.shape = bs; qp.collision_mask = 1; var f := Vector3(sin(ry), 0, cos(ry)); var r := Vector3(f.z, 0, -f.x); var sp := get_viewport().world_3d.direct_space_state
	for o in [Vector2.ZERO, Vector2(6, 0), Vector2(-6, 0), Vector2(0, 5), Vector2(0, -5), Vector2(6, 5), Vector2(-6, 5), Vector2(6, -5), Vector2(-6, -5), Vector2(0, 8.5), Vector2(0, -8.5), Vector2(13, 0), Vector2(-13, 0)]:
		var q: Vector3 = p + f * o.x + r * o.y; q.y = G.height(q.x, q.z); qp.transform = Transform3D(Basis(Vector3.UP, ry), q + Vector3.UP * .97)
		if sp.intersect_shape(qp, 1).is_empty(): return q
	return Vector3.INF
func parked_tick(pp: Vector3) -> void:
	var k := Vector2i(floori(pp.x / 50.0), floori(pp.z / 50.0)); var n := 0
	for i in range(-2, 3):
		for j in range(-2, 3):
			for q in pgrid.get(k + Vector2i(i, j), []):
				if pk.has(q): continue
				var p: Array = G.world.parked[q]; var pos := Vector3(p[0], p[1], p[2]); var d := pos.distance_to(pp); if d > 95 or (d < 30 and pk.size() > 6 and not away(pos, 22)): continue
				var kd: String = p[4] if p.size() > 4 else ""; if kd == "" and hash(q * 31) % 100 > (62 if G.data.set.gfx > 0 else 35): pk[q] = null; continue
				var fr := free_spot(pos, p[3]); if fr == Vector3.INF: pk[q] = null; continue
				pos = fr; var c = Car.make(["supermini", "hothatch", "saloon", "estate", "suv", "supermini", "estate", "hothatch", "fellranger", "van", "pickup", "classicmini", "coupe", "saloon"][hash(q) % 14] if hash(q * 7) % 34 != 0 else ["supercar", "muscle", "roadster", "hyper", "lm", "volt"][q % 6], hash(q * 3) % 12) if kd == "" else Car.make(kd, hash(q * 3) % 12); G.main.add_child(c)
				var n3 := Vector3(G.height(pos.x - 1.5, pos.z) - G.height(pos.x + 1.5, pos.z), 3, G.height(pos.x, pos.z - 1.5) - G.height(pos.x, pos.z + 1.5)).normalized(); c.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, n3)) * Basis(Vector3.UP, p[3]), pos + Vector3.UP * .04); c.set_meta("pk", q); c.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC; c.freeze = true; pk[q] = c; n += 1; if n > (1 if fresh < 0 else 5): return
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
