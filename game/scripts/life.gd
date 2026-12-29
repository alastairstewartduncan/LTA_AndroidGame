extends Node3D
# The living town: helicopter, roadblocks, hold-ups, street clutter, phone jobs, races, exports, gossip, character swap.
const Car := preload("res://scripts/car.gd")
const Ped := preload("res://scripts/ped.gd")
var yard := Vector3.ZERO      # export yard, Shay Lane
var yard_m: Node3D
var posts: Array = []; var post_t := 20.0; var seen := {}; var unread := 0
var robbed := {}; var rob := {}
var heli: Heli; var heli_cd := 0.0; var block_cd := 6.0
var bins: Array = []; var bin_key := {}; var bin_t := 0.0
var rivals: Array = []; var race_n := 0
var cabt: Node3D
func _ready() -> void:
	name = "life"; var r := G.nearest_road(Vector3((560 - 1485.75) * .886, 0, (2405 - 1437.49) * .886), 4); var n := Vector3(-r.dir.z, 0, r.dir.x); yard = r.pos + n * (G.edges[r.e].w / 2 - 1.0); yard_m = G.missions_marker(self, yard, Color(.2, 1, .75), 3.2)
	heli = Heli.new(); add_child(heli); heli.park(); clutter_setup()
	if G.data.export.is_empty(): new_list()
# ---------------------------------------------------------------- street clutter: real bodies that fly when you hit them
const KIND := ["bin", "bin", "bin", "cone", "aboard", "bin2", "cone", "bag"]
func clutter_setup() -> void:
	for i in 26:
		var k: String = KIND[i % 8]; var b := RigidBody3D.new(); b.mass = {"bin": 14.0, "bin2": 14.0, "cone": 3.0, "aboard": 8.0, "bag": 5.0}[k]; b.collision_layer = 16; b.collision_mask = 1 | 2 | 16; b.can_sleep = true; b.freeze = true; b.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
		var s := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = {"bin": Vector3(.56, 1.04, .62), "bin2": Vector3(.56, 1.04, .62), "cone": Vector3(.34, .62, .34), "aboard": Vector3(.6, .95, .4), "bag": Vector3(.5, .45, .5)}[k]; s.shape = bx; s.position.y = bx.size.y / 2; b.add_child(s)
		var box := func(sz: Vector3, at: Vector3, col: Color, ro := .6, rx := 0.0): var m := MeshInstance3D.new(); var q := BoxMesh.new(); q.size = sz; q.material = mt(col, ro); m.mesh = q; m.position = at; m.rotation.x = rx; m.visibility_range_end = 90; b.add_child(m)
		var cyl := func(r0: float, r1: float, h: float, at: Vector3, col: Color, side := false): var m := MeshInstance3D.new(); var q := CylinderMesh.new(); q.top_radius = r0; q.bottom_radius = r1; q.height = h; q.radial_segments = 14; q.rings = 1; q.material = mt(col, .5); m.mesh = q; m.position = at; m.rotation.z = PI / 2 if side else 0.0; m.visibility_range_end = 90; b.add_child(m)
		match k:
			"bin", "bin2":
				var c := Color(.045, .05, .055) if k == "bin" else Color(.03, .07, .20); box.call(Vector3(.50, .86, .54), Vector3(0, .50, 0), c); box.call(Vector3(.56, .06, .64), Vector3(0, .96, -.02), c * 1.25, .5, .04); box.call(Vector3(.46, .04, .05), Vector3(0, .93, .34), c); cyl.call(.11, .11, .58, Vector3(0, .11, .24), Color(.01, .01, .01), true); box.call(Vector3(.22, .16, .012), Vector3(0, .62, -.276), Color(.7, .7, .7))
			"cone": cyl.call(.03, .13, .56, Vector3(0, .32, 0), Color(.85, .14, .02)); cyl.call(.068, .093, .12, Vector3(0, .37, 0), Color(.85, .85, .85)); box.call(Vector3(.34, .04, .34), Vector3(0, .02, 0), Color(.85, .14, .02))
			"aboard":
				for z in [-1, 1]: box.call(Vector3(.56, .92, .03), Vector3(0, .46, z * .13), Color(.02, .022, .025), .8, z * .24); box.call(Vector3(.62, .05, .05), Vector3(0, .90, z * .03), Color(.32, .18, .08))
				var t := Label3D.new(); t.text = ["HOT PIES\nTODAY", "BREWS\n£2", "BUTTIES"][i % 3]; t.font_size = 52; t.pixel_size = .0035; t.outline_size = 0; t.modulate = Color(.9, .88, .8); t.position = Vector3(0, .52, .18); t.rotation.x = -.24; t.visibility_range_end = 30; b.add_child(t)
			"bag": for q in 3: var m := MeshInstance3D.new(); var sp := SphereMesh.new(); sp.radius = .22; sp.height = .40; sp.radial_segments = 10; sp.rings = 6; sp.material = mt(Color(.012, .012, .014), .3); m.mesh = sp; m.position = Vector3(cos(q * 2.1) * .16, .19 + (q % 2) * .06, sin(q * 2.1) * .16); m.visibility_range_end = 60; b.add_child(m)
		b.set_meta("k", k); b.contact_monitor = true; b.max_contacts_reported = 1; b.body_entered.connect(func(_o): if b.linear_velocity.length() > 3: Sfx.play3d("thud" if k != "cone" else "step", b.global_position, -8))
		add_child(b); b.global_position = Vector3(0, -900, 0); bins.append(b)
var mats := {}
func mt(c: Color, ro: float) -> StandardMaterial3D:
	var k := c.to_html() + str(ro); if not mats.has(k): var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = ro; mats[k] = m
	return mats[k]
func clutter(p: Vector3) -> void: # hand the pool out to fixed spots along the pavements nearest you
	if G.garage.inside: return
	var want := {}
	for k in G.edges_near(p, 1):
		var e: Dictionary = G.edges[k]; if e.u != 1 or e.c == "V" or e.l < 30: continue
		var s := 14.0; var i := 0
		while s < e.l - 14:
			i += 1; var h := hash(k * 991 + i); s += 13 + h % 17; if h % 3 == 0 or s > e.l - 14: continue
			var a := 0.0
			for j in e.p.size() - 1:
				var l: float = e.p[j].distance_to(e.p[j + 1]); if a + l < s: a += l; continue
				var d: Vector3 = e.p[j + 1] - e.p[j]; d.y = 0; d = d.normalized(); var sd := 1.0 if h % 2 == 0 else -1.0; var q: Vector3 = e.p[j].lerp(e.p[j + 1], (s - a) / l) + Vector3(-d.z, 0, d.x) * (e.w / 2 + 2.05) * sd
				if q.distance_squared_to(p) < 3600: want["%d_%d" % [k, i]] = [q, atan2(-d.z * sd, d.x * sd) + PI / 2 + (h % 7 - 3) * .06, h]
				break
	var free: Array = []
	for b in bins:
		var k: String = b.get_meta("key", ""); if k == "" or b.global_position.distance_to(p) > 85: if k != "": bin_key.erase(k); b.set_meta("key", ""); b.freeze = true; b.global_position = Vector3(0, -900, 0)
		if b.get_meta("key", "") == "": free.append(b)
	for k in want:
		if bin_key.has(k): continue
		if free.is_empty(): return
		var w: Array = want[k]; if w[0].distance_to(p) < 24 and not G.traffic.away(w[0], 5): continue
		var q := PhysicsRayQueryParameters3D.create(w[0] + Vector3.UP * 1.6, w[0] + Vector3.DOWN * 2.5, 3); var h := get_world_3d().direct_space_state.intersect_ray(q); if h.is_empty() or h.normal.y < .9 or not h.collider is StaticBody3D: bin_key[k] = null; continue
		var b: RigidBody3D = free.pop_at(int(w[2]) % free.size()); b.global_transform = Transform3D(Basis(Vector3.UP, w[1]), h.position + Vector3.UP * .02); b.linear_velocity = Vector3.ZERO; b.angular_velocity = Vector3.ZERO; b.set_meta("key", k); bin_key[k] = b
	if bin_key.size() > 260: for k in bin_key.keys(): if bin_key[k] == null: bin_key.erase(k)
func clutter_wake(dt: float) -> void: # frozen until something is about to touch it
	var mv: Array = []; if G.player.car: mv.append(G.player.car)
	for c in get_tree().get_nodes_in_group("cars"): if c != G.player.car and c.linear_velocity.length_squared() > 16 and c.global_position.distance_squared_to(G.player.global_position) < 3600: mv.append(c)
	for b in bins:
		if b.get_meta("key", "") == "": continue
		if b.freeze:
			for c in mv:
				var l: Vector3 = c.to_local(b.global_position); var v: float = c.linear_velocity.length() * dt * 3 + .35; if absf(l.x) < c.info.W / 2 + v and absf(l.z) < c.info.L / 2 + v and absf(l.y) < 2: b.freeze = false; b.sleeping = false; b.apply_central_impulse((c.linear_velocity * .35 + Vector3.UP * (1.0 + c.linear_velocity.length() * .12)) * b.mass); b.apply_torque_impulse(Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * b.mass * .5); break
			if G.player.car == null: var d: Vector3 = b.global_position - G.player.global_position; if d.length() < .85: b.freeze = false; b.sleeping = false; b.apply_impulse(Vector3(d.x, .3, d.z).normalized() * b.mass * (.6 + G.player.velocity.length() * .35), Vector3.UP * .9)
		elif b.global_position.y < G.height(b.global_position.x, b.global_position.z) - 8: b.set_meta("key", ""); b.freeze = true
# ---------------------------------------------------------------- hold-ups
func rob_sign() -> Array:
	if G.player.car or G.player.weapon == "fists" or not rob.is_empty() or G.garage.inside or not G.missions.act.is_empty(): return []
	for s in G.main.get_meta("signs"):
		if s[0] == "ANDERTONS BUTCHERS" or s[0] == "GRITSTONE GUNS" or s[0] == "SPRAY IT AGAIN SAM": continue # the butchers is off limits
		if G.missions.near(Vector3(s[1], s[2], s[3]), 3.4) and float(robbed.get(str(s[1]), -999.0)) < Time.get_ticks_msec() / 1000.0 - 420: return s
	return []
func start_rob(s: Array) -> void:
	robbed[str(s[1])] = Time.get_ticks_msec() / 1000.0; var P = Ped.new(); P.kind = ["f1", "m2", "f2", "m1"][randi() % 4]; G.main.add_child(P); P.dress(randi()); var r := G.nearest_road(Vector3(s[1], s[2], s[3]), 1); var o: Vector3 = r.pos - Vector3(s[1], s[2], s[3]); o.y = 0
	P.global_position = Vector3(s[1], s[2], s[3]) + o.normalized() * .7; P.gy = P.floor_y(); P.position.y = P.gy; P.state = "robbed"; P.face(G.player.global_position - P.global_position, 1); P.tag = "till"; rob = {"p": P, "n": s[0], "t": 0.0, "got": 0, "end": randf_range(8, 12), "tick": 0.0, "at": P.global_position}
	G.player.brandish = 20; G.hud.sub(["Alreet, alreet! Take it!", "Don't shoot, it's only a Tuesday!", "You're barred, you are!"][randi() % 3]); Sfx.play3d("scream" if P.kind[0] == "f" else "shout", P.global_position, -2); G.main.gunfire(P.global_position); G.crime(.4, P.global_position); post("%s being held up RIGHT NOW. In broad daylight!" % s[0].capitalize())
func rob_tick(dt: float) -> void:
	if rob.is_empty(): return
	var P = rob.p; var ok = is_instance_valid(P) and P.state == "robbed" and not G.player.dead and G.player.car == null and G.player.global_position.distance_to(rob.at) < 6.5 and G.player.weapon != "fists"
	rob.t += dt; rob.tick -= dt
	if ok and rob.tick <= 0: rob.tick = .8; var n := randi_range(35, 110); rob.got += n; G.pay(n); G.hud.money_pop(n); Sfx.ui("cash")
	if rob.t > 4 and not rob.has("bell"): rob["bell"] = 1; Sfx.play3d("alarm", rob.at, 0); G.crime(1.6, rob.at)
	if not ok or rob.t > rob.end:
		if is_instance_valid(P): P.tag = ""; if P.state == "robbed": P.state = "walk"; P.rejoin(); P.scare(P.global_position - G.player.global_position)
		if rob.got > 0: G.hud.big("TILL'S EMPTY" if rob.t > rob.end else "LEGGED IT", Color(.62, .9, .6), 2.0, "£%d from %s" % [rob.got, rob.n.capitalize()])
		rob = {}
# ---------------------------------------------------------------- police: helicopter and roadblocks
class Heli extends AnimatableBody3D:
	var kind := "heli"; var hp := 700.0; var on := false; var rot: MeshInstance3D; var tail: MeshInstance3D; var spot := SpotLight3D.new(); var snd := AudioStreamPlayer3D.new(); var v := Vector3.ZERO; var fire := 2.0; var falling := -1.0; var a := 0.0; var beam := .0
	func mi(m: Mesh, p: Vector3, mat: Material, r := Vector3.ZERO) -> MeshInstance3D: var o := MeshInstance3D.new(); o.mesh = m; o.position = p; o.rotation = r; o.material_override = mat; add_child(o); return o
	func _ready() -> void:
		sync_to_physics = false; collision_layer = 2; collision_mask = 0; var cs := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = Vector3(2.0, 2.0, 5.5); cs.shape = b; add_child(cs)
		var M := func(c: Color, ro := .35, me := .2) -> StandardMaterial3D: var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = ro; m.metallic = me; return m
		var navy: StandardMaterial3D = M.call(Color(.012, .025, .08)); var yel: StandardMaterial3D = M.call(Color(.8, .62, .02)); var gl: StandardMaterial3D = M.call(Color(.01, .012, .015), .05, .6); var dk: StandardMaterial3D = M.call(Color(.02, .02, .02), .6)
		var s := func(r: float, h: float) -> SphereMesh: var q := SphereMesh.new(); q.radius = r; q.height = h; q.radial_segments = 24; q.rings = 12; return q
		var c := func(r0: float, r1: float, h: float) -> CylinderMesh: var q := CylinderMesh.new(); q.top_radius = r0; q.bottom_radius = r1; q.height = h; q.radial_segments = 16; return q
		var bx := func(z: Vector3) -> BoxMesh: var q := BoxMesh.new(); q.size = z; return q
		mi(s.call(1.0, 2.0), Vector3(0, 0, 0), navy).scale = Vector3(.98, .98, 1.9); mi(s.call(.93, 1.86), Vector3(0, .10, -.62), gl).scale = Vector3(.98, .96, 1.42); mi(c.call(.98, .98, .5), Vector3(0, 0, .45), yel, Vector3(PI / 2, 0, 0)).scale = Vector3(.975, 1, .975); mi(c.call(.14, .46, 4.6), Vector3(0, .32, 3.6), navy, Vector3(PI / 2 , 0, 0)); mi(bx.call(Vector3(.10, 1.5, .8)), Vector3(0, .85, 5.9), yel, Vector3(-.35, 0, 0)); mi(bx.call(Vector3(1.9, .06, .45)), Vector3(0, .4, 5.2), navy); mi(bx.call(Vector3(.75, .55, 1.7)), Vector3(0, 1.02, .4), navy); mi(c.call(.07, .09, .6), Vector3(0, 1.45, .2), dk)
		for x in [-1, 1]:
			mi(c.call(.05, .05, 3.4), Vector3(x * .95, -1.35, -.1), dk, Vector3(PI / 2, 0, 0)); for z in [-.8, .8]: mi(c.call(.04, .04, .75), Vector3(x * .8, -1.05, z), dk, Vector3(0, 0, x * .45))
			var t := Label3D.new(); t.text = "POLICE"; t.font_size = 120; t.pixel_size = .0045; t.modulate = Color(1, 1, 1); t.outline_size = 0; t.position = Vector3(x * .99, -.15, .55); t.rotation.y = PI / 2 * x; add_child(t)
		var rm := StandardMaterial3D.new(); rm.albedo_color = Color(.05, .05, .05, .22); rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; rm.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi(c.call(5.0, 5.0, .01), Vector3(0, 1.76, .2), rm).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; rot = mi(bx.call(Vector3(10, .03, .26)), Vector3(0, 1.78, .2), dk); tail = mi(bx.call(Vector3(.03, 1.5, .12)), Vector3(.14, .95, 6.1), dk)
		spot.light_color = Color(.85, .92, 1); spot.spot_range = 75; spot.spot_angle = 9; spot.light_energy = 0; spot.spot_attenuation = .4; spot.position = Vector3(0, -1.2, -1); add_child(spot); spot.top_level = true
		snd.stream = Sfx.s.get("heli"); snd.unit_size = 22; snd.max_distance = 340; add_child(snd)
	func park() -> void: on = false; falling = -1; visible = false; collision_layer = 0; global_position = Vector3(0, -800, 0); snd.stop(); spot.light_energy = 0
	func launch() -> void: on = true; hp = 700; visible = true; collision_layer = 2; var p: Vector3 = G.player.global_position; var q := randf() * TAU; global_position = p + Vector3(cos(q) * 260, 75, sin(q) * 260); v = Vector3.ZERO; snd.play()
	func hurt(d: float, _by) -> void:
		if not on or falling >= 0: return
		hp -= d; G.main.sparks(global_position, 3); if hp <= 0: falling = 0; G.main.take_smoke_at(self); G.crime(1.0, global_position); G.life.post("Helicopter's just come down over town. You couldn't make it up.")
	func _process(dt: float) -> void:
		if not on: return
		rot.rotation.y += dt * 38; tail.rotation.x += dt * 50; var p: Vector3 = G.player.global_position
		if falling >= 0:
			falling += dt; v.y -= 7 * dt; global_position += v * dt; rotation.y += dt * 4.5; rotation.z = sin(falling * 3) * .3; if randf() < .5: G.main.puff(global_position + Vector3.UP, Color.BLACK)
			if global_position.y < G.height(global_position.x, global_position.z) + 1.2: var at := global_position; G.main.boom(at); G.main.blast(at, 9, 120, self); park(); G.life.heli_cd = 75
			return
		if G.wanted < 3 or G.garage.inside: v += Vector3(6, 8, 0) * dt; global_position += v * dt; if global_position.distance_to(p) > 420: park()
		if G.wanted >= 3 and not G.garage.inside:
			a += dt * .22; var g := p + Vector3(cos(a) * 26, 0, sin(a) * 26); if G.player.car: g += G.player.car.linear_velocity * 1.1
			g.y = maxf(G.height(g.x, g.z), p.y) + 30; var w := (g - global_position); v = v.lerp((w * .8).limit_length(48), dt * 1.3); global_position += v * dt; if global_position.distance_to(p) < 95: G.seen_t = minf(G.seen_t, 2.0); G.last_seen = p
			var h := p - global_position; rotation.y = lerp_angle(rotation.y, atan2(-h.x, -h.z), dt * 1.6); var lv := global_basis.inverse() * v; rotation.x = lerpf(rotation.x, clampf(lv.z * .012, -.35, .35), dt * 2); rotation.z = lerpf(rotation.z, clampf(-lv.x * .012, -.35, .35), dt * 2); fire -= dt
			if fire < 0 and G.wanted > 3.6 and h.length() < 70 and not G.player.dead:
				fire = .14 if randf() < .82 else randf_range(1.6, 3.4); var e := p + Vector3(randf_range(-1.6, 1.6), .8, randf_range(-1.6, 1.6)); var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.DOWN * 2, e, 1); var c := get_world_3d().direct_space_state.intersect_ray(q)
				G.main.shot_fx(global_position + Vector3.DOWN * 1.4, c.position if c else e, "rifle")
				if c.is_empty() and randf() < .16:
					if G.player.car: G.player.car.hurt(26, self)
					else: G.player.hurt(5, self)
		var ni: float = G.world.night(); spot.light_energy = 26 * clampf(ni * 1.5, 0, 1) if G.wanted >= 3 else 0.0; spot.global_position = global_position + Vector3.DOWN * 1.2; if spot.global_position.distance_to(p) > 2: spot.look_at(spot.global_position.lerp(p + Vector3.UP * .5, 1.0), Vector3.FORWARD)
func police_tick(dt: float) -> void:
	heli_cd -= dt; block_cd -= dt; if G.garage.inside or G.player.dead: return
	if G.wanted > 3 and not heli.on and heli_cd <= 0: heli.launch(); Sfx.radio(); G.toast.emit("Police helicopter overhead", false)
	if G.wanted > 2 and block_cd <= 0 and G.player.car and G.player.car.linear_velocity.length() > 9: block_cd = randf_range(24, 38) - G.wanted * 2; roadblock()
func roadblock() -> void: # two cars across the road, some way ahead on the way you are heading
	var c = G.player.car; var v: Vector3 = c.linear_velocity; v.y = 0; var s := G.nearest_road(c.global_position, 0); if s.e < 0 or s.d > 9: return
	var e: Dictionary = G.edges[s.e]; var fw: bool = s.dir.dot(v) > 0; var n: int = e.b if fw else e.a; var left: float = e.l - s.s if fw else s.s; var eg: int = s.e; var hd: Vector3 = v.normalized(); var g := 0
	while left < 120 and g < 8: # walk on along the straightest road
		g += 1; var bk := -1; var bd := -2.0; var bdr := Vector3.ZERO
		for k in G.adj[n]:
			if k == eg or G.edges[k].c == "V": continue
			var E: Dictionary = G.edges[k]; var a: bool = E.a == n; var d: Vector3 = (E.p[1] - E.p[0]) if a else (E.p[-2] - E.p[-1]); d.y = 0; d = d.normalized(); if d.dot(hd) > bd: bd = d.dot(hd); bk = k; bdr = d
		if bk < 0: return
		eg = bk; var E2: Dictionary = G.edges[bk]; var a2: bool = E2.a == n; n = E2.b if a2 else E2.a; var q: Vector3 = (E2.p[-1] - E2.p[-2]) if a2 else (E2.p[0] - E2.p[1]); hd = Vector3(q.x, 0, q.z).normalized(); left += E2.l
	var F: Dictionary = G.edges[eg]; var back := clampf(left - 120, 12, maxf(F.l - 12, 12)); var fl := G.nodes[n] ; var at := along(F, F.l - back if F.b == n else back); if at.p.distance_to(c.global_position) < 60 or at.p.distance_to(c.global_position) > 230: return
	for q in get_tree().get_nodes_in_group("cars"): if q != c and q.mode != "player" and q.global_position.distance_to(at.p) < 9 and q.mission_tag == "": q.queue_free()
	var sd := Vector3(-at.d.z, 0, at.d.x); var toward: Vector3 = (c.global_position - at.p).normalized()
	for i in 2:
		var o = Car.make("police"); G.main.add_child(o); var p: Vector3 = at.p + sd * (1.9 if i == 0 else -1.9) * clampf(F.w / 6.8, .8, 1.3) + at.d * (i * 1.6 - .8); o.look_at_from_position(Vector3(p.x, p.y + .4, p.z), p + Vector3.UP * .4 + sd * (1 if i == 0 else -1) + at.d * .35); o.siren = true; o.lights = true
		var P := Ped.new(); P.kind = "cop"; G.main.add_child(P); P.dress(randi(), true); P.global_position = at.p - toward * 3.0 + sd * (2 if i == 0 else -2); P.gy = P.position.y; P.state = "cop"; P.wpn = "pistol" if G.wanted < 4 else "smg"; P.hp = 130
	if fl: Sfx.radio()
	G.toast.emit("Roadblock ahead", false)
func along(e: Dictionary, s: float) -> Dictionary:
	for i in e.p.size() - 1:
		var l: float = e.p[i].distance_to(e.p[i + 1]); if s <= l or i == e.p.size() - 2: var d: Vector3 = e.p[i + 1] - e.p[i]; d.y = 0; return {"p": e.p[i].lerp(e.p[i + 1], clampf(s / l, 0, 1)), "d": d.normalized()}
		s -= l
	return {"p": e.p[0], "d": Vector3.FORWARD}
# ---------------------------------------------------------------- phone
func phone() -> void:
	if G.garage.inside or G.player.dead or G.player.kn > 0: return
	unread = 0; if G.player.car == null: G.player.body.play("phone")
	var busy: bool = not G.missions.act.is_empty(); var it := []
	if busy and G.missions.act.get("side", false): it.append({"t": "GIVE UP THIS JOB", "s": "", "f": func(): G.hud.close_menu(); G.missions.fail("You packed it in")})
	if not busy:
		it.append({"t": "LONGRIDGE CABS", "s": "Taxi fares", "f": func(): taxi()}); it.append({"t": "STREET RACE", "s": "3 rivals, up to £2,500", "f": func(): race_menu()})
	if not busy: it.append({"t": "CATCH A TAXI", "s": "Longridge, Grimsargh, the party", "f": func(): travel()})
	it.append({"t": "EXPORT LIST", "s": "%d left to find" % G.data.export.size(), "f": func(): exports()}); it.append({"t": "SPOTTED IN LONGRIDGE", "s": "Local gossip", "f": func(): feed()})
	if G.data.owned.size() > 0: it.append({"t": "MECHANIC", "s": "Bring me a car  £100", "f": func(): mech()})
	var o: int = 1 - int(G.data.who); it.append({"t": "SWITCH TO " + G.WHO[o][0], "s": "", "f": func(): swap(o)})
	G.hud.menu("PHONE", "%02d:%02d   ·   %s" % [int(G.hour), int(fmod(G.hour, 1) * 60), "Danny Dobson" if int(G.data.who) == 0 else "Shaz Eccles"], it)
func travel() -> void:
	if G.player.car or G.wanted > 0: G.hud.close_menu(); G.toast.emit("Get out of the car first" if G.player.car else "No taxi will stop with the law about", false); return
	var it := []; for q in [["LONGRIDGE", "Berry Lane", "lon", 12], ["GRIMSARGH", "The village green", "grim", 12], ["MAYHEM LODGE", "The party on Carbis Avenue", "party", 14], ["RIDGE TOP", "Holiday park and beer tent", "park", 15]]:
		if G.player.global_position.distance_to(G.spots[q[2]][0]) > 260: it.append({"t": q[0], "s": "%s   £%d" % [q[1], q[3]], "f": func(): go_to(q[2], q[3])})
	G.hud.menu("CATCH A TAXI", "Or drive it yourself: Preston Road runs all the way.", it, phone)
func go_to(k: String, c: int) -> void:
	if not G.garage.buy(c): return
	G.hud.close_menu(); await G.hud.fade(1); G.hour = fmod(G.hour + .25, 24.0); G.player.teleport(G.spots[k][0]); G.player.yaw = G.spots[k][1]; var t := 0.0
	while t < 9.0 and G.world.near_missing(G.player.global_position, 420) > 0: await get_tree().create_timer(.1).timeout; t += .1
	G.hud.fade(0)
func swap(o: int) -> void:
	if not G.missions.act.is_empty(): G.toast.emit("Finish the job first", false); return
	if G.wanted > 0: G.toast.emit("Lose the law first", false); return
	G.hud.close_menu()
	if G.player.car:
		if G.player.car.linear_velocity.length() > 5: G.toast.emit("Stop the car first", false); return
		G.player.leave_car(true)
	var h: Vector3 = G.player.global_position; var q: Array = G.data.pos2; G.data.pos2 = [h.x, h.z]; G.player.swap_to(o, Vector3(q[0], G.height(q[0], q[1]), q[1])); G.save_game()
func mech() -> void:
	var it := []; for i in G.data.owned.size(): var d: Dictionary = G.data.owned[i]; it.append({"t": G.FLEET[d.k][0], "s": "Bay %d" % (i + 1), "c": Color(d.c[0], d.c[1], d.c[2]), "f": func(): bring(i)})
	G.hud.menu("MECHANIC", "\"Which one d'you want, boss?\"", it, phone)
func bring(i: int) -> void:
	if not G.garage.buy(100): return
	G.hud.close_menu(); var c: RigidBody3D; for q in get_tree().get_nodes_in_group("cars"): if q.garage_id == i: c = q
	if c == G.player.car and c: return
	if c == null: c = G.garage.spawn(i)
	var r := G.nearest_road(G.player.global_position + Basis(Vector3.UP, G.player.yaw) * Vector3(0, 0, 9), 3); var n := Vector3(-r.dir.z, 0, r.dir.x); var p: Vector3 = r.pos + n * (G.edges[r.e].w / 2 - 1.1) * (-1.0 if r.dir.dot(Vector3.FORWARD) > 0 else 1.0)
	for q in get_tree().get_nodes_in_group("cars"): if q != c and q != G.player.car and q.global_position.distance_to(p) < 5: q.queue_free()
	c.freeze = false; c.hp = 1000; c.set_mode("idle"); c.global_transform = Transform3D(Basis.looking_at(r.dir, Vector3.UP), Vector3(p.x, G.height(p.x, p.z) + .4, p.z)); c.linear_velocity = Vector3.ZERO; G.toast.emit("Your %s is just behind you" % c.spec[0], false)
func taxi() -> void:
	if G.player.car == null: G.toast.emit("Get in a car first, love", false); return
	G.hud.close_menu(); var a := far_node(G.player.global_position, 90, 420); var b := far_node(a, 450, 1500); var pay := 60 + int(a.distance_to(b) * .35); var r := G.nearest_road(a, 2); var n := Vector3(-r.dir.z, 0, r.dir.x); drop_cab()
	cabt = Ped.new(); cabt.kind = ["f2", "m2", "f1", "m1"][randi() % 4]; G.main.add_child(cabt); cabt.dress(randi()); cabt.global_position = r.pos + n * (G.edges[r.e].w / 2 + 1.0); cabt.gy = cabt.position.y; cabt.position.y = G.height(cabt.position.x, cabt.position.z) + .05; cabt.state = "shop"; cabt.tag = "fare"; cabt.rotation.y = atan2(n.x, n.z)
	G.missions.start_side({"n": "LONGRIDGE CABS", "side": true, "pay": pay, "steps": [{"t": "goto", "at": a, "car": true, "slow": true, "txt": "Pick up the fare"}, {"t": "race", "pts": [b], "time": 25 + a.distance_to(b) / 7.5, "slow": true, "fare": true, "txt": "Take them to " + str(G.edges[G.nearest_road(b, 2).e].n)}]})
func drop_cab() -> void: if cabt and is_instance_valid(cabt): cabt.queue_free()
func on_step(ob: Dictionary) -> void:
	if ob.get("fare"): drop_cab(); Sfx.play3d("door", G.player.global_position, -2); G.hud.sub(["Step on it, I'm late for bingo.", "Not the bypass, love, it's murder.", "You been busy tonight?", "I'm not paying if you hit owt."][randi() % 4])
	if ob.get("rivals"): grid(ob)
func far_node(p: Vector3, a: float, b: float) -> Vector3:
	var best := G.nodes[0]; for i in 60: var n: Vector3 = G.nodes[randi() % G.nodes.size()]; var d := n.distance_to(p); var r := G.nearest_road(n, 0); best = n if i == 0 else best; if d > a and d < b and r.e >= 0 and G.edges[r.e].c != "V" and G.edges[r.e].core: return n
	return best
const RACES := [["BERRY LANE SPRINT", [[1420, 1535], [1270, 1345], [1000, 1150], [890, 1230], [846, 1590], [1130, 1604], [1500, 1455]]], ["DILWORTH LOOP", [[1760, 1398], [2050, 1450], [2240, 1500], [1840, 1717], [1500, 1907], [1306, 2000], [1325, 1720], [1500, 1455]]]]
func race_menu() -> void:
	if G.player.car == null: G.toast.emit("You need a car for that", false); return
	var it := []; for i in 2: it.append({"t": RACES[i][0], "s": "Entry £100", "f": func(): race(i)})
	G.hud.menu("STREET RACE", "Meet at Market Place. 1st £%d, 2nd £800, 3rd £250." % 2500, it, phone)
func race(i: int) -> void:
	if not G.garage.buy(100): return
	G.hud.close_menu(); var pts := []; for q in RACES[i][1]: pts.append(G.missions.m(q[0], q[1]))
	G.missions.start_side({"n": RACES[i][0], "side": true, "pay": 0, "steps": [{"t": "goto", "at": G.missions.m(1500, 1455), "car": true, "slow": true, "txt": "Get to the start line"}, {"t": "race", "pts": pts, "time": 420, "rivals": true, "txt": RACES[i][0]}]})
func grid(ob: Dictionary) -> void:
	end_race(); race_n = 0; var c = G.player.car; if c == null: return
	var full := PackedVector3Array(); var a: Vector3 = c.global_position
	for q in ob.pts:
		var b: Vector3 = G.missions.road_at(q); var s := G.route(a, b); if full.size() > 0 and s.size() > 1: s = s.slice(1)
		full.append_array(s); a = b
	var clean := PackedVector3Array(); for p in full: if clean.is_empty() or clean[clean.size() - 1].distance_to(p) > .6: clean.append(p)
	var z := 1
	while z < clean.size() - 1: # checkpoints can sit just off the through route: cancel any there-and-back
		if clean[z - 1].distance_to(clean[z]) < .6: clean.remove_at(z); z = maxi(z - 1, 1)
		elif clean[z - 1].distance_to(clean[z + 1]) < 2.0 or (clean[z] - clean[z - 1]).normalized().dot((clean[z + 1] - clean[z]).normalized()) < -.92: clean.remove_at(z); z = maxi(z - 1, 1)
		else: z += 1
	for i in ob.pts.size():
		var w: Vector3 = G.missions.road_at(ob.pts[i]); var bp := clean[0]
		for p in clean: if p.distance_squared_to(w) < bp.distance_squared_to(w): bp = p
		ob.pts[i] = bp
	G.missions.set_t(G.missions.road_at(ob.pts[0]))
	var d := clean[1] - clean[0]; d.y = 0; d = d.normalized(); var sd := Vector3(-d.z, 0, d.x)
	for q in get_tree().get_nodes_in_group("cars"): if q != c and q.global_position.distance_to(c.global_position) < 40 and q.mission_tag == "": q.queue_free()
	c.global_transform = Transform3D(Basis.looking_at(d, Vector3.UP), Vector3(clean[0].x, 0, clean[0].z) + sd * 1.6 + Vector3.UP * (G.height(clean[0].x, clean[0].z) + .4)); c.linear_velocity = Vector3.ZERO; c.angular_velocity = Vector3.ZERO; G.player.yaw = atan2(-d.x, -d.z)
	for i in 3:
		var o = Car.make(["hothatch", "coupe", "muscle"][i], [6, 8, 13][i]); G.main.add_child(o); o.mission_tag = "rival"; var p: Vector3 = clean[0] + sd * (-1.6 if i != 1 else 1.6) - d * [0.0, 7.0, 7.0][i]; o.global_transform = Transform3D(Basis.looking_at(d, Vector3.UP), Vector3(p.x, G.height(p.x, p.z) + .4, p.z)); o.set_driver(["m3", "f1", "m1"][i], i + 3); o.path = PackedVector3Array(); for u in clean.size(): var a1 := clean[mini(u + 1, clean.size() - 1)] - clean[maxi(u - 1, 0)]; a1.y = 0; a1 = a1.normalized(); o.path.append(clean[u] + Vector3(-a1.z, 0, a1.x) * [-1.3, 1.3, 0.0][i])
		o.pi_ = 0; o.cruise = [21.0, 23.5, 25.5][i]; o.mode = "idle"; o.hp = 3500; rivals.append(o)
	for k in 3: G.hud.big(str(3 - k), Color(1, .8, .28), .9); Sfx.ui("click"); for q in 10: await get_tree().create_timer(.1).timeout; if c and is_instance_valid(c) and not rivals.is_empty(): c.linear_velocity = Vector3(0, c.linear_velocity.y, 0)
	if rivals.is_empty(): return
	G.hud.big("GO!", Color(.4, 1, .4), .9); Sfx.play3d("horn", c.global_position); for o in rivals: if is_instance_valid(o): o.mode = "rival"
func rank() -> int:
	var c = G.player.car; if c == null: return 4
	var mine := 0.0; var pts: Array = G.missions.ob.get("pts", []); var i: int = G.missions.ob.get("i", 0); if i < pts.size(): var r: PackedVector3Array = G.missions.route; mine = c.global_position.distance_to(G.missions.tgt); for k in range(i, pts.size() - 1): mine += pts[k].distance_to(pts[k + 1])
	var n := 1; for o in rivals:
		if not is_instance_valid(o) or o.dead: continue
		if o.has_meta("fin"): n += 1; continue
		var l := 0.0; if o.path.size() > 1: l = o.path_left() * .9
		if l < mine: n += 1
	return n
func race_tick() -> void:
	for o in rivals: if is_instance_valid(o) and not o.has_meta("fin") and o.mode == "rival" and o.path_left() < 9: o.set_meta("fin", 1); o.mode = "idle"
	for o in rivals: # anyone hung up out of sight for a while is put back on the road
		if not is_instance_valid(o) or o.mode != "rival" or o.dead: continue
		var l: float = o.path_left(); var now := Time.get_ticks_msec() / 1000.0 if not Engine.get_main_loop().has_meta("sim") else Engine.get_physics_frames() / 60.0
		if l < float(o.get_meta("bl", 1e9)) - 12: o.set_meta("bl", l); o.set_meta("bt", now)
		elif now - float(o.get_meta("bt", now)) > 5 and (G.traffic.away(o.global_position, 18) or now - float(o.get_meta("bt")) > 9):
			var i: int = mini(o.pi_ + 1, o.path.size() - 2); o.pi_ = i; var b: Vector3 = o.path[i + 1]; var a: Vector3 = o.path[i].move_toward(b, 2); var clear := true
			for q in get_tree().get_nodes_in_group("cars"): if q != o and q.global_position.distance_to(a) < 5: clear = false
			if not clear: a = a.move_toward(b, 6)
			o.look_at_from_position(a + Vector3.UP * .45, b + Vector3.UP * .45 + (b - a)); o.linear_velocity = (b - a).normalized() * 6; o.angular_velocity = Vector3.ZERO; o.rev = 0; o.stuck = 0; o.set_meta("bt", now)
	if not rivals.is_empty() and G.missions.act.is_empty(): end_race()
func finish_race() -> int: var n := rank(); end_race(); G.toast.emit("You came %s" % ["first!", "second", "third", "last"][n - 1], true); return [2500, 800, 250, 0][n - 1]
func end_race() -> void:
	for o in rivals: if is_instance_valid(o): o.mission_tag = ""; if o.mode == "rival": o.mode = "idle"
	rivals.clear()
# ---------------------------------------------------------------- car exports
func new_list() -> void:
	var k := ["supermini", "hothatch", "saloon", "estate", "suv", "fellranger", "coupe", "classicmini", "roadster", "muscle", "van", "pickup", "taxi"]; k.shuffle(); G.data.export = k.slice(0, 5)
func exports() -> void:
	var it := []; for k in G.data.export: it.append({"t": G.FLEET[k][0], "s": "£%d" % price(k, true), "f": func(): point()})
	G.hud.menu("EXPORT LIST", "Bring these to the yard on Shay Lane. Finish the list for a £10,000 bonus. Anything else gets scrap money. Tap one for directions.", it, phone)
func price(k: String, listed: bool) -> int: return int(150 + G.FLEET[k][1] * (.22 if listed else .06))
func point() -> void: G.missions.waypoint = yard; G.missions.has_way = true; G.missions.rt = 0; G.hud.close_menu()
func can_sell() -> bool: var c = G.player.car; return c != null and c.mission_tag == "" and c.garage_id < 0 and G.missions.near(yard, 8) and G.missions.act.is_empty()
func sell() -> void:
	var c = G.player.car; if G.wanted >= 1: G.toast.emit("Lose the law first", false); return
	if c.tow and is_instance_valid(c.tow): var v = c.tow; var vn_ := int(v.spec[1] * .14 * clampf(v.hp / 1000.0, .3, 1)); v.unhitch(); v.queue_free(); G.pay(vn_, "Sold on: " + v.spec[0]); Sfx.ui("cash"); G.hud.money_pop(vn_); G.save_game(); return
	var on: bool = G.data.export.has(c.kind); var n := int(price(c.kind, on) * clampf(c.hp / 1000.0, .3, 1)); G.player.leave_car(true); c.queue_free(); G.pay(n, ("Exported: " if on else "Scrapped: ") + c.spec[0]); Sfx.ui("cash"); G.hud.money_pop(n)
	if on: G.data.export.erase(c.kind); if G.data.export.is_empty(): G.pay(10000); G.hud.big("LIST COMPLETE", Color(1, .82, .3), 3, "+£10,000"); new_list()
	G.save_game()
# ---------------------------------------------------------------- gossip
func post(t: String) -> void:
	posts.push_front([["Brenda K", "Our Darren", "Longridge Lass", "Big Kev 72", "Margaret, Derby Rd", "Ridge Walker", "Sandra's Nails", "Anon"][randi() % 8], t, "%02d:%02d" % [int(G.hour), int(fmod(G.hour, 1) * 60)]]); if posts.size() > 14: posts.pop_back()
	unread += 1
func feed() -> void:
	var it := []; for p in posts: it.append({"t": p[0] + "   " + p[2], "s": "", "b": p[1], "f": func(): pass})
	G.hud.menu("SPOTTED IN LONGRIDGE", "Nothing gets past this lot." if posts.size() else "Quiet day. For now.", it, phone)
func feed_tick(dt: float) -> void:
	post_t -= dt; var s: Dictionary = G.data.stats; var st := G.edges_name(G.player.global_position)
	for k in ["stolen", "nicked", "floored", "kills"]:
		if not seen.has(k): seen[k] = s[k]
		elif s[k] > seen[k]: seen[k] = s[k]; if randf() < .55 or k == "nicked": post({"stolen": "Somebody's had a car away on %s. Again!!" % st, "nicked": "Police have got that one who's been causing bother. About time.", "floored": "Ambulance on %s, anyone know what's gone on?" % st, "kills": "Screaming on %s. Stay in, folks." % st}[k])
	if G.player.car and G.player.car.linear_velocity.length() > 40 and post_t < 40: post_t = 60; post("Some idiot doing about %d down %s. There are SPEED BUMPS." % [int(G.player.car.linear_velocity.length() * 2.237), st])
	if G.wanted > 2 and not seen.has("w"): seen["w"] = 1; post("Why are there police EVERYWHERE on %s?" % st)
	if G.wanted <= 0: seen.erase("w")
	if post_t < 0: post_t = randf_range(70, 150); post(["Has anyone seen a black and white cat, answers to Gravy", "Whose turn is it to moan about the parking on Berry Lane", "Lovely sunset over the reservoirs tonight", "Bins are out a day early again on %s" % st, "Free to collector: one sofa, slightly haunted", "Queue out the door at Andertons. Worth it.", "Is that rain or is it just Longridge", "Anyone else's lights flickering?"][randi() % 8])
# ----------------------------------------------------------------
func context() -> String:
	if G.garage.inside: return ""
	if can_sell(): return "EXPORT"
	var tc: String = G.camp.ctx(); if tc == "": tc = G.party.ctx()
	if tc != "": return tc
	return "ROB IT" if not rob_sign().is_empty() else ""
func interact() -> bool:
	if can_sell(): sell(); return true
	if G.camp.ctx() != "": G.camp.interact(); return true
	if G.party.ctx() != "": G.party.interact(); return true
	var s := rob_sign(); if not s.is_empty(): start_rob(s); return true
	return false
func _process(dt: float) -> void:
	bin_t -= dt; if bin_t < 0: bin_t = .5; clutter(G.player.global_position)
	clutter_wake(dt); rob_tick(dt); police_tick(dt); race_tick(); feed_tick(dt); yard_m.rotation.y += dt; yard_m.visible = not G.garage.inside
	if G.missions.act.is_empty(): drop_cab()
