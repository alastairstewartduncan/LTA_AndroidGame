extends Node3D
# Things that fly and then go bang: grenades and rockets.
var v := Vector3.ZERO; var rocket := false; var fuse := 2.1; var from: Array[RID] = []; var life := 0.0; var pt := 0.0; var pwr := 170.0; var done := false
static func launch(at: Vector3, dir: Vector3, rk: bool, ex: Array[RID], carry := Vector3.ZERO) -> void:
	var p = load("res://scripts/proj.gd").new(); p.rocket = rk; p.from = ex; p.v = dir * 78.0 if rk else dir * 17.0 + Vector3.UP * 4.2 + carry; p.pwr = 290.0 if rk else 190.0; G.main.add_child(p); p.global_position = at
func _ready() -> void:
	var m := MeshInstance3D.new(); m.mesh = load("res://scripts/person.gd").gun_mesh("rocket" if rocket else "grenade"); add_child(m)
	if rocket: var l := OmniLight3D.new(); l.light_color = Color(1, .6, .25); l.light_energy = 5; l.omni_range = 9; l.position.z = .5; add_child(l)
func _physics_process(dt: float) -> void:
	if done: return
	life += dt; pt -= dt
	if not rocket: v.y -= 13.0 * dt; fuse -= dt; rotate_object_local(Vector3.RIGHT, dt * 9.0 * minf(v.length() * .2, 1.0))
	elif v.length() > 1: look_at(global_position + v, Vector3.UP if absf(v.normalized().y) < .98 else Vector3.RIGHT)
	var to := global_position + v * dt; var q := PhysicsRayQueryParameters3D.create(global_position, to, 7); q.exclude = from; var h := get_world_3d().direct_space_state.intersect_ray(q)
	if h:
		if rocket: if h.collider.has_method("hurt"): h.collider.hurt(700, G.player)
		if rocket: go(h.position + h.normal * .2); return
		global_position = h.position + h.normal * .06; v = v.bounce(h.normal) * Vector3(.45, .38, .45); if v.length() > 1.2: Sfx.play3d("clank", global_position, -16)
	else: global_position = to
	if rocket and pt < 0: pt = .045; G.main.puff(global_position, Color.WHITE)
	if fuse < 0 or life > 5.0 or global_position.y < -80: go(global_position)
func go(at: Vector3) -> void:
	done = true; G.main.boom(at + Vector3.UP * .4); G.main.blast(at, 9.5 if rocket else 8.0, pwr, null); G.main.gunfire(at); G.crime(.35, at); queue_free()
