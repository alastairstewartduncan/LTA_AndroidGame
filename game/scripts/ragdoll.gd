extends RefCounted
# Verlet ragdoll: 15 joints, stiff torso, floppy limbs. Works on phones where full physical bones would be too heavy.
const PB := [0, 3, 5, 8, 9, 12, 13, 15, 16, 18, 19, 7, 11, 14, 17] # joint bone for each point: hips upchest head elbL handL elbR handR kneeL footL kneeR footR shL shR hipL hipR
const TORSO := [0, 1, 11, 12, 13, 14]
const LINKS := [[1, 2], [11, 2], [12, 2], [11, 3], [3, 4], [12, 5], [5, 6], [13, 7], [7, 8], [14, 9], [9, 10]]
var p: PackedVector3Array = []; var o: PackedVector3Array = []; var links: Array = []; var rest: Array = []; var t := 0.0; var acc := 0.0; var fl := 0.0; var fn := Vector3.UP; var tick := 0; var calm := 0.0
var space: PhysicsDirectSpaceState3D; var who; var rb: Basis; var kick := 0.0
func start(pr, vel: Vector3, spin := 1.0) -> void:
	who = pr; space = pr.get_world_3d().direct_space_state; var sk: Skeleton3D = pr.sk; var J: Array = G.people.people[pr.kind].joints; var j := func(i: int) -> Vector3: return Vector3(J[i][0], J[i][1], J[i][2])
	for i in PB.size():
		var w := sk.global_transform * sk.get_bone_global_pose(PB[i]).origin; if i == 2: w += Vector3.UP * .1
		p.append(w); var r := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * spin; o.append(w - (vel * (1.0 + (w.y - pr.global_position.y - .9) * .25) + r) / 60.0); rest.append(j.call(PB[i]) + (Vector3.UP * .1 if i == 2 else Vector3.ZERO))
	for a in TORSO.size(): for b in range(a + 1, TORSO.size()): links.append([TORSO[a], TORSO[b], rest[TORSO[a]].distance_to(rest[TORSO[b]]), 1.0])
	for l in LINKS: links.append([l[0], l[1], rest[l[0]].distance_to(rest[l[1]]), 1.0])
	rb = basis_of(rest[12] - rest[11], rest[1] - rest[0]); floor_scan()
static func basis_of(r: Vector3, u: Vector3) -> Basis:
	var y := u.normalized(); var x := (r - y * r.dot(y)).normalized(); return Basis(x, y, x.cross(y))
func floor_scan() -> void:
	var q := PhysicsRayQueryParameters3D.create(p[0] + Vector3.UP * .9, p[0] + Vector3.DOWN * 12, 1); var h := space.intersect_ray(q)
	if h: fl = h.position.y; fn = h.normal if h.normal.y > .5 else Vector3.UP
	else: fl = G.height(p[0].x, p[0].z)
func step(dt: float) -> void:
	acc = minf(acc + dt, .05); t += dt
	while acc >= 1 / 60.0: acc -= 1 / 60.0; tick += 1; sim()
	pose()
func sim() -> void:
	if tick % 5 == 0: floor_scan()
	var h0 := p[0]; var mv := 0.0
	for i in p.size():
		var v := (p[i] - o[i]) * .992; mv = maxf(mv, v.length()); o[i] = p[i]; p[i] += v.limit_length(.7) + Vector3(0, -9.8 * 1.25 / 3600.0, 0)
	for k in 5:
		for l in links:
			var d := p[l[1]] - p[l[0]]; var n := d.length(); if n < .0001: continue
			var c = d * ((n - l[2]) / n * .5); p[l[0]] += c; p[l[1]] -= c
		for q in [[7, 9, .16], [8, 10, .14], [4, 0, .18], [6, 0, .18], [2, 0, .5], [8, 13, .35], [10, 14, .35]]:
			# keep limbs out of each other
			var d := p[q[1]] - p[q[0]]; var n := d.length(); if n < q[2] and n > .001: var c = d * ((n - q[2]) / n * .5); p[q[0]] += c; p[q[1]] -= c
		for i in p.size():
			var f := fl - (p[i].x - h0.x) * fn.x / fn.y - (p[i].z - h0.z) * fn.z / fn.y + (.12 if i in [0, 1, 2] else .06)
			if p[i].y < f: p[i].y = f; o[i].x = lerpf(o[i].x, p[i].x, .22); o[i].z = lerpf(o[i].z, p[i].z, .22); if o[i].y > p[i].y: o[i].y = p[i].y - (o[i].y - p[i].y) * .18
	var m := p[0] - h0
	if m.length() > .02:
		var r := PhysicsRayQueryParameters3D.create(h0, p[0] + m.normalized() * .25, 1); var h := space.intersect_ray(r)
		if h and h.normal.y < .6:
			var push: Vector3 = h.normal * maxf(0, .28 - (p[0] - h.position).dot(h.normal)); for i in p.size(): p[i] += push; var v := p[i] - o[i]; o[i] = p[i] - (v - h.normal * v.dot(h.normal) * 1.3) * .8
	calm = calm + 1 / 60.0 if mv < .006 else 0.0
func pose() -> void:
	var sk: Skeleton3D = who.sk; var node: Node3D = who.rag_node(); node.global_position = Vector3(p[0].x, minf(p[0].y - .1, maxf(fl, p[0].y - 1.0)), p[0].z)
	var inv := sk.global_transform.affine_inverse(); var L: Array[Vector3] = []; for q in p: L.append(inv * q)
	var tb := (basis_of(L[12] - L[11], L[1] - L[0]) * rb.inverse()).orthonormalized(); var tq := tb.get_rotation_quaternion(); sk.set_bone_pose_position(0, L[0]); var g := {}
	for b in 20: g[b] = tq
	var lim := func(b: int, a: int, e: int, par: Quaternion): var d0: Vector3 = par * (rest[e] - rest[a]).normalized(); var d1 := (L[e] - L[a]).normalized(); g[b] = (Quaternion(d0, d1) if d0.dot(d1) > -.999 else Quaternion(Vector3.RIGHT, PI)) * par
	lim.call(4, 1, 2, tq); g[5] = g[4]; lim.call(7, 11, 3, tq); lim.call(8, 3, 4, g[7]); g[9] = g[8]; lim.call(11, 12, 5, tq); lim.call(12, 5, 6, g[11]); g[13] = g[12]; lim.call(14, 13, 7, tq); lim.call(15, 7, 8, g[14]); g[16] = g[15]; lim.call(17, 14, 9, tq); lim.call(18, 9, 10, g[17]); g[19] = g[18]
	for b in 20: var pa := int(G.people.parents[b]); var q: Quaternion = (g[b] if pa < 0 else g[pa].inverse() * g[b]).normalized(); who.cur[b] = q; sk.set_bone_pose_rotation(b, q)
	who.hy = L[0].y - who.hip0
