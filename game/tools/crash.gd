# Rams, burns and blows up cars for a few minutes. Used by ci/ to look for crashes on a phone; left out of the game build.
extends Node
const Car := preload("res://scripts/car.gd")
func wait(s: float) -> void: await get_tree().create_timer(s).timeout
func _ready() -> void:
	var bad := []; for k in Sfx.s: if Sfx.s[k].loop_mode != 0 and Sfx.s[k].loop_end >= Sfx.s[k].data.size() / 2: bad.append(k)
	print("LOOPS PAST END ", bad)
	var P = G.player; G.data.set.gfx = 0; G.main.apply_gfx(); var a := OS.get_cmdline_user_args(); seed(int(a[-1]) if a.size() else 7); await wait(2.0); var spots := [[-330, -178], [-209, -210], [-240, -122], [0, 60], [-300, -160], [-420, -200]]
	var kinds: Array = G.FLEET.keys(); var n := 0
	for round_ in 40:
		if P.car: P.leave_car(true); await wait(.3)
		P.hp = 100; var q: Array = spots[round_ % spots.size()]; var r := G.nearest_road(Vector3(q[0], 0, q[1])); P.teleport(r.pos + Vector3.UP); var c = Car.make(kinds[randi() % kinds.size()]); G.main.add_child(c)
		var d: Vector3 = r.dir.rotated(Vector3.UP, randf_range(-.8, .8)); c.look_at_from_position(r.pos + Vector3.UP * .5, r.pos + Vector3.UP * .5 + d); P.teleport(r.pos + Vector3.UP); await wait(.2); P.enter_car(c); if round_ % 3 == 1: G.wanted = 4.0
		var target = null; var best := 90.0
		for o in get_tree().get_nodes_in_group("cars"): if o != c and o.global_position.distance_to(c.global_position) < best: best = o.global_position.distance_to(c.global_position); target = o
		print("R", round_, " ", c.kind, " target ", target.kind if target else "wall", " ", target.mode if target else ""); n += 1
		for k in 6:
			if not is_instance_valid(c) or P.car != c: break
			var v := randf_range(12, 45); var dd: Vector3 = -c.global_basis.z
			if target and is_instance_valid(target) and k % 2 == 0: dd = (target.global_position - c.global_position).normalized()
			c.linear_velocity = Vector3(dd.x, .02, dd.z).normalized() * v; await wait(randf_range(.3, .9))
			if k == 4: G.main.sparks(c.global_position, 9); c.hurt(randf_range(100, 900), null)
		await wait(7.0 if round_ % 4 == 0 else 1.5)
	print("ALL DONE hp ", P.hp); await wait(25); print("SURVIVED"); if DisplayServer.get_name() == "headless": get_tree().quit()
