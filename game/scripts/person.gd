extends Node3D
# Skinned person with a small pose engine: mocap gaits blended with procedural aim / drive / fall poses.
const BN := 20
const HIPS := 0; const SPINE := 1; const CHEST := 2; const UCH := 3; const NECK := 4; const HEAD := 5
const CL := 6; const AL := 7; const FL := 8; const HL := 9; const CR := 10; const AR := 11; const FR := 12; const HR := 13
const TL := 14; const SL := 15; const FTL := 16; const TR := 17; const SR := 18; const FTR := 19
var kind := "m1"
var sk := Skeleton3D.new()
var mi := MeshInstance3D.new()
var anim := "idle"
var speed := 0.0
var phase := 0.0
var cur: Array[Quaternion] = []
var hy := 0.0
var lean := 0.0
var pitch := 0.0          # aim pitch
var hold := ""            # weapon id
var recoil := 0.0
var pt := 0.0             # one shot timer
var gun: MeshInstance3D
var steer := 0.0
var acc := 0.0
var rate := 0.0           # min interval between pose updates (LOD)
var bl := 12.0
var tt := randf() * 10
var hip0 := 1.0
var cl := Quaternion.IDENTITY; var cr := Quaternion.IDENTITY   # straightens the bent rest elbow
const SKINS := [Color(.80,.58,.47), Color(.86,.65,.54), Color(.62,.42,.31), Color(.36,.23,.16), Color(.74,.52,.40), Color(.50,.33,.23)]
const HAIRS := [Color(.10,.07,.05), Color(.22,.13,.07), Color(.42,.28,.14), Color(.55,.52,.50), Color(.04,.035,.03), Color(.35,.12,.05)]
const TOPS := [Color(.10,.13,.20), Color(.35,.06,.07), Color(.12,.20,.13), Color(.42,.40,.37), Color(.05,.05,.055), Color(.55,.50,.42), Color(.13,.25,.38), Color(.45,.28,.10), Color(.30,.12,.25), Color(.62,.62,.63)]
const LEGS := [Color(.07,.09,.16), Color(.05,.05,.055), Color(.22,.18,.13), Color(.15,.16,.18), Color(.10,.14,.24)]
func _ready() -> void:
	var p: Dictionary = G.people.people[kind]; var skin := Skin.new(); add_child(sk)
	for i in BN:
		sk.add_bone(G.people.bones[i]); var j := Vector3(p.joints[i][0], p.joints[i][1], p.joints[i][2]); var pa := int(G.people.parents[i])
		if pa >= 0: sk.set_bone_parent(i, pa)
		var o := j if pa < 0 else j - Vector3(p.joints[pa][0], p.joints[pa][1], p.joints[pa][2]); sk.set_bone_rest(i, Transform3D(Basis(), o)); sk.set_bone_pose_position(i, o); skin.add_bind(i, Transform3D(Basis(), -j)); cur.append(Quaternion.IDENTITY)
	hip0 = p.joints[0][1]; var jp := func(i: int) -> Vector3: return Vector3(p.joints[i][0], p.joints[i][1], p.joints[i][2])
	cl = Quaternion((jp.call(HL) - jp.call(FL)).normalized(), (jp.call(FL) - jp.call(AL)).normalized()); cr = Quaternion((jp.call(HR) - jp.call(FR)).normalized(), (jp.call(FR) - jp.call(AR)).normalized())
	mi.mesh = G.meshes["p_" + kind]; mi.skin = skin; mi.material_override = G.mats.person; sk.add_child(mi); mi.skeleton = NodePath(".."); mi.custom_aabb = AABB(Vector3(-1.2, -1, -1.2), Vector3(2.4, 3.4, 2.4)); mi.visibility_range_end = 170; mi.set_instance_shader_parameter("face", 1.0 if kind == "f1" else 0.0); blob(self, Vector2(.95, .95), .5)
	acc = randf() * .1
static var bm: StandardMaterial3D
static func blob(par: Node3D, sz: Vector2, a: float) -> void: # soft contact shadow
	if bm == null:
		bm = StandardMaterial3D.new(); bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; bm.render_priority = -1; bm.albedo_color = Color(0, 0, 0, .8); var im := Image.create(64, 64, true, Image.FORMAT_RGBA8)
		for y in 64: for x in 64: var d := Vector2((x - 31.5) / 31.5, (y - 31.5) / 31.5); var e := maxf(absf(d.x), absf(d.y)) * .45 + d.length() * .55; im.set_pixel(x, y, Color(0, 0, 0, pow(clampf(1.0 - e, 0, 1), .75) * .95))
		im.generate_mipmaps(); bm.albedo_texture = ImageTexture.create_from_image(im)
	var q := QuadMesh.new(); q.size = sz; q.orientation = PlaneMesh.FACE_Y; q.material = bm; var m := MeshInstance3D.new(); m.mesh = q; m.position.y = .045; m.transparency = 1.0 - a; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.visibility_range_end = 75; m.name = "blob"; par.add_child(m)
func dress(i: int, cop := false) -> void:
	var r := RandomNumberGenerator.new(); r.seed = hash(i * 7 + 13); var s := func(n: String, v: Variant): mi.set_instance_shader_parameter(n, v)
	s.call("skin", SKINS[r.randi() % 2 if kind != "m3" else 3]); s.call("hair", HAIRS[r.randi() % 6 if kind != "m2" else 3]); s.call("shirt", TOPS[r.randi() % 10].lerp(Color(.8, .8, .8), .13)); s.call("trou", LEGS[r.randi() % 5].lerp(Color(.7, .75, .85), .10)); s.call("shoe", [Color(.05,.05,.05), Color(.6,.6,.6), Color(.16,.09,.05)][r.randi() % 3]); s.call("style", float([0, 0, 1, 3, 0][r.randi() % 5]))
	if cop or kind == "cop": s.call("style", 2.0); s.call("trou", Color(.02,.022,.035)); s.call("shoe", Color(.02,.02,.02))
func set_weapon(w: String) -> void:
	hold = w
	if gun: gun.queue_free(); gun = null
	if w == "" or w == "fists": return
	gun = MeshInstance3D.new(); gun.mesh = gun_mesh(w); var at := BoneAttachment3D.new(); at.bone_name = "handR"; sk.add_child(at); at.add_child(gun); gun.set_meta("at", at); var ap := (q(1.45, .12, -.42) * q(.05) * cr) if w == "pistol" else (q(.73, -.10, -.55) * q(.78, -.2, 0) * cr)
	gun.quaternion = ap.inverse(); var hd := cr.inverse() * Vector3(.66, -.75, 0); gun.position = hd.normalized() * .085
	gun.tree_exited.connect(func(): if is_instance_valid(at): at.queue_free())
static var gm := {}
static func gun_mesh(w: String) -> Mesh:
	if gm.has(w): return gm[w]
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var mt := StandardMaterial3D.new(); mt.albedo_color = Color(.045, .045, .05); mt.metallic = .7; mt.roughness = .38
	var b := func(p: Vector3, s: Vector3, rx := 0.0): var m := BoxMesh.new(); m.size = s; st.append_from(m, 0, Transform3D(Basis(Vector3.RIGHT, rx), p))
	var c := func(p: Vector3, r: float, l: float): var m := CylinderMesh.new(); m.top_radius = r; m.bottom_radius = r; m.height = l; m.radial_segments = 10; m.rings = 0; st.append_from(m, 0, Transform3D(Basis(Vector3.RIGHT, PI / 2), p))
	match w:
		"pistol": b.call(Vector3(0, .045, -.05), Vector3(.026, .036, .19)); b.call(Vector3(0, .02, -.045), Vector3(.022, .02, .15)); b.call(Vector3(0, -.03, .02), Vector3(.026, .11, .045), .2); c.call(Vector3(0, .047, -.15), .008, .02)
		"smg": b.call(Vector3(0, .05, -.08), Vector3(.045, .06, .30)); b.call(Vector3(0, -.03, .02), Vector3(.03, .11, .045), .2); b.call(Vector3(0, -.06, -.12), Vector3(.026, .20, .036), -.1); c.call(Vector3(0, .055, -.28), .014, .14); b.call(Vector3(0, .05, .16), Vector3(.02, .03, .20)); b.call(Vector3(0, .02, .26), Vector3(.026, .10, .02))
		"shotgun": c.call(Vector3(-.014, .055, -.38), .014, .62); c.call(Vector3(.014, .055, -.38), .014, .62); b.call(Vector3(0, .045, -.03), Vector3(.045, .06, .16)); b.call(Vector3(0, .02, -.26), Vector3(.05, .035, .2)); b.call(Vector3(0, .0, .20), Vector3(.036, .08, .32), .16)
		"rifle": b.call(Vector3(0, .05, -.06), Vector3(.045, .075, .34)); c.call(Vector3(0, .06, -.42), .011, .42); b.call(Vector3(0, .055, -.32), Vector3(.045, .05, .2)); b.call(Vector3(0, -.03, .03), Vector3(.03, .11, .045), .25); b.call(Vector3(0, -.06, -.11), Vector3(.028, .19, .055), .22); b.call(Vector3(0, .02, .22), Vector3(.034, .10, .24)); c.call(Vector3(0, .115, -.05), .018, .14)
	st.set_material(mt); gm[w] = st.commit(); return gm[w]
func q(x: float, y := 0.0, z := 0.0) -> Quaternion: return Quaternion.from_euler(Vector3(x, y, z))
func play(a: String) -> void: anim = a; pt = 0.0
func muzzle() -> Vector3: return gun.global_transform * Vector3(0, .05, -.35) if gun else sk.global_transform * Vector3(.2, 1.4, -.5)
func _process(dt: float) -> void:
	if rag: rag.step(dt); return
	acc += dt
	if acc < rate: return
	var d := minf(acc, .1); acc = 0.0; tt += d; pt += d; recoil = move_toward(recoil, 0, d * 6)
	var tg: Array = []; var ty := 0.0; var a := anim
	if a in ["walk", "walk2", "jog", "run"]:
		var c: Dictionary = G.clips[a]; phase = fmod(phase + d / float(c.dur) * clampf(speed / float(c.speed), .5, 1.9), 1.0); var nf: int = c.f.size(); var f: float = phase * nf; var i: int = int(f) % nf; var j: int = (i + 1) % nf; var t: float = f - floorf(f)
		for b in BN: tg.append(c.f[i][b].slerp(c.f[j][b], t))
		ty = lerpf(c.hy[i], c.hy[j], t)
	else:
		for b in BN: tg.append(Quaternion.IDENTITY)
		# relaxed stand (rest is an A pose)
		var br := sin(tt * 1.6) * .015
		tg[SPINE] = q(.02 + br, sin(tt * .4) * .05); tg[UCH] = q(br); tg[HEAD] = q(-.02, sin(tt * .55) * .22 + sin(tt * .23) * .15)
		tg[AL] = q(-.04, 0, .60); tg[AR] = q(-.04, 0, -.60); tg[FL] = q(.22, 0, .06); tg[FR] = q(.22, 0, -.06); tg[TL] = q(0, .08, -.02); tg[TR] = q(0, -.08, .02)
		match a:
			"drive":
				ty = 0; tg[TL] = q(1.42, 0, .10); tg[TR] = q(1.42, 0, -.10); tg[SL] = q(-1.0); tg[SR] = q(-1.0); tg[SPINE] = q(-.16); tg[HEAD] = q(.10, -steer * .3); tg[AL] = q(1.05 + steer * .18, -.15, .52); tg[AR] = q(1.05 - steer * .18, .15, -.52); tg[FL] = q(.55, .3, 0); tg[FR] = q(.55, -.3, 0)
			"down":
				ty = -hip0 + .16; var k := clampf(pt * 3.2, 0, 1); tg[HIPS] = q(lerpf(0, 1.50, k)); ty *= k; tg[AL] = q(-.6, .3, .1); tg[AR] = q(1.5, 0, -.2); tg[TL] = q(.35, .2); tg[SL] = q(-.7); tg[TR] = q(-.05, -.2); tg[HEAD] = q(0, .6); tg[SPINE] = q(.05, .15)
			"cower":
				ty = -.42; tg[SPINE] = q(-.55); tg[TL] = q(1.5); tg[TR] = q(1.3); tg[SL] = q(-2.0); tg[SR] = q(-1.9); tg[AL] = q(2.3, 0, .5); tg[AR] = q(2.3, 0, -.5); tg[FL] = q(1.6, .6); tg[FR] = q(1.6, -.6); tg[HEAD] = q(-.4)
			"surrender": tg[AL] = q(.3, 0, -1.5); tg[AR] = q(.3, 0, 1.5); tg[FL] = q(.2, 0, -.9); tg[FR] = q(.2, 0, .9)
			"punch":
				var k := sin(clampf(pt / .38, 0, 1) * PI); var s := 1.0 if int(steer) % 2 == 0 else -1.0; tg[SPINE] = q(-.1, .5 * k * s); tg[AL] = q(1.1, 0, .5); tg[AR] = q(1.1, 0, -.5); tg[FL] = q(1.7, 0, 0); tg[FR] = q(1.7, 0, 0); ty = -.06
				if s > 0: tg[AR] = q(1.1 + .45 * k, .1, -.5 * (1 - k)); tg[FR] = q(1.7 * (1 - k))
				else: tg[AL] = q(1.1 + .45 * k, -.1, .5 * (1 - k)); tg[FL] = q(1.7 * (1 - k))
				tg[TL] = q(.3); tg[SL] = q(-.4); tg[TR] = q(-.25); tg[SR] = q(-.2)
			"climb": var k := clampf(pt * 2.4, 0, 1); tg[AL] = q(lerpf(2.7, .3, k), 0, .5); tg[AR] = q(lerpf(2.7, .3, k), 0, -.5); tg[FL] = q(.4); tg[FR] = q(.4); tg[TL] = q(1.5 * sin(k * PI)); tg[SL] = q(-1.7 * sin(k * PI)); tg[TR] = q(.5 * k); tg[SR] = q(-.9 * k); tg[SPINE] = q(-.3)
			"enter": tg[AR] = q(1.2, 0, -.4); tg[FR] = q(.5); tg[SPINE] = q(-.35); tg[TL] = q(.7); tg[SL] = q(-.7); ty = -.10
			"phone": tg[AR] = q(.75, -.25, -.45); tg[FR] = q(1.35, -.35, 0); tg[HEAD] = q(-.38)
			"handsup": tg[AL] = q(2.45, 0, .15); tg[AR] = q(2.45, 0, -.15); tg[FL] = q(.45); tg[FR] = q(.45); tg[SPINE] = q(.06)
			"jump": tg[TL] = q(.8); tg[SL] = q(-1.1); tg[TR] = q(.1); tg[SR] = q(-.6); tg[AL] = q(.4, 0, .1); tg[AR] = q(.4, 0, -.1)
		tg[FL] = tg[FL] * cl; tg[FR] = tg[FR] * cr
	if hold != "" and hold != "fists" and a != "drive" and a != "down" and a != "jump":
		if aiming > .01:
			var up := 1.45 + pitch + recoil * .10
			if hold == "pistol": tg[AR] = q(up, .12, -.42).slerp(tg[AR], 1 - aiming); tg[FR] = (q(.05 + recoil * .2, 0, 0) * cr).slerp(tg[FR], 1 - aiming); tg[AL] = q(up - .12, -.55, .42).slerp(tg[AL], 1 - aiming); tg[FL] = (q(.45, .35, 0) * cl).slerp(tg[FL], 1 - aiming)
			else: tg[AR] = q(up - .72, -.10, -.55).slerp(tg[AR], 1 - aiming); tg[FR] = (q(.78 + recoil * .1, -.2, 0) * cr).slerp(tg[FR], 1 - aiming); tg[AL] = q(up - .22, -.62, .42).slerp(tg[AL], 1 - aiming); tg[FL] = (q(.42, .3, 0) * cl).slerp(tg[FL], 1 - aiming)
			tg[HEAD] = q(pitch * .4).slerp(tg[HEAD], 1 - aiming)
		elif hold != "pistol": tg[AR] = q(.45, -.2, -.5); tg[FR] = (q(.9, -.35, 0) * cr); tg[AL] = q(.75, -.45, .45); tg[FL] = (q(1.0, .5, 0) * cl)
	var k2 := 1.0 - exp(-bl * d)
	for b in BN: cur[b] = cur[b].slerp(tg[b], k2); sk.set_bone_pose_rotation(b, cur[b])
	hy = lerpf(hy, ty, k2); sk.set_bone_pose_position(0, Vector3(0, hip0 + hy, 0))
var aiming := 0.0
var rag: RefCounted
var rag_owner: Node3D     # the node a ragdoll carries along (the player body moves its parent)
func rag_node() -> Node3D: return rag_owner if rag_owner else self
func ragdoll(v: Vector3, spin := 1.0) -> void:
	if rag == null: rag = preload("res://scripts/ragdoll.gd").new(); rag.start(self, v, spin)
func unrag() -> void: # stand up again: poses blend back from wherever the body fell
	if rag == null: return
	var n := rag_node(); n.global_position.y = rag.fl; rag = null; bl = 5.0; get_tree().create_timer(.9).timeout.connect(func(): if bl == 5.0: bl = 12.0)
