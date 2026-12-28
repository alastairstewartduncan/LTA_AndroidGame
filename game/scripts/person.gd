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
const SKINS := [Color(1, 1, 1), Color(1, .95, .92), Color(.93, .88, .84), Color(.97, .93, .88), Color(1, .90, .86)]
const HAIRS := [Color(1, 1, 1), Color(.62, .55, .50), Color(1.2, 1.08, .95), Color(1.5, 1.3, 1.02), Color(.7, .62, .56), Color(1.05, .82, .68)]
const TOPS := [Color(.055, .075, .13), Color(.30, .03, .035), Color(.05, .13, .075), Color(.40, .39, .36), Color(.035, .035, .04), Color(.50, .43, .30), Color(.07, .20, .34), Color(.42, .20, .05), Color(.20, .05, .16), Color(.62, .62, .62), Color(.10, .28, .27), Color(.50, .20, .22)]
const LEGS := [Color(1, 1, 1), Color(.42, .42, .46), Color(.65, .68, .75), Color(.85, .72, .58), Color(1.2, 1.2, 1.2), Color(.5, .55, .7)]
var vn := ""; var near_ := true; var lk_t := randi() % 12; var look_to := Vector3.INF; var posture := randf_range(-.05, .05); var swing := randf_range(.8, 1.15); var sway := 0.0; var sit_y := 0.0
static var fam := {}
static func variant(k: String) -> String: # one of the people who fit the part
	if fam.is_empty(): for n in G.people.people: for q in [n, n.substr(0, 2) if n != "cop" else ""]: if q != "": if not fam.has(q): fam[q] = []
	if (fam.get("m1", [0]) as Array).is_empty(): for n in G.people.people: fam[n].append(n); if n != "cop": fam[n.substr(0, 2)].append(n)
	var a: Array = fam.get(k, fam["m1"]); return a[randi() % a.size()]
func _ready() -> void:
	vn = variant(kind); var p: Dictionary = G.people.people[vn]; var skin := Skin.new(); add_child(sk)
	for i in BN:
		sk.add_bone(G.people.bones[i]); var j := Vector3(p.joints[i][0], p.joints[i][1], p.joints[i][2]); var pa := int(G.people.parents[i])
		if pa >= 0: sk.set_bone_parent(i, pa)
		var o := j if pa < 0 else j - Vector3(p.joints[pa][0], p.joints[pa][1], p.joints[pa][2]); sk.set_bone_rest(i, Transform3D(Basis(), o)); sk.set_bone_pose_position(i, o); skin.add_bind(i, Transform3D(Basis(), -j)); cur.append(Quaternion.IDENTITY)
	hip0 = p.joints[0][1]; var jp := func(i: int) -> Vector3: return Vector3(p.joints[i][0], p.joints[i][1], p.joints[i][2])
	cl = Quaternion((jp.call(HL) - jp.call(FL)).normalized(), (jp.call(FL) - jp.call(AL)).normalized()); cr = Quaternion((jp.call(HR) - jp.call(FR)).normalized(), (jp.call(FR) - jp.call(AR)).normalized())
	mi.mesh = G.meshes["q_" + vn]; near_ = false; mi.skin = skin; mi.material_override = G.mats.person; sk.add_child(mi); mi.skeleton = NodePath(".."); mi.custom_aabb = AABB(Vector3(-1.2, -1, -1.2), Vector3(2.4, 3.4, 2.4)); mi.visibility_range_end = 170; mi.set_instance_shader_parameter("seed", randf()); blob(self, Vector2(.95, .95), .5)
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
	s.call("skin", SKINS[r.randi() % 5]); s.call("hair", HAIRS[r.randi() % 6] if vn[1] != "2" else Color(1.5, 1.45, 1.4)); s.call("shirt", TOPS[r.randi() % 12]); s.call("trou", LEGS[r.randi() % 6]); s.call("shoe", [Color(.35, .35, .38), Color(1, 1, 1), Color(.75, .7, .65)][r.randi() % 3]); s.call("style", float([0, 0, 1, 3, 0, 4, 0][r.randi() % 7])); s.call("seed", r.randf())
	if cop or kind == "cop": s.call("style", 2.0); s.call("trou", Color(.10, .11, .16)); s.call("shoe", Color(.4, .4, .4)); s.call("skin", SKINS[r.randi() % 3])
func chat(on: bool) -> void: mi.set_instance_shader_parameter("talk", 1.0 if on else 0.0)
func set_weapon(w: String) -> void:
	hold = w
	if gun: gun.queue_free(); gun = null
	if w == "" or w == "fists": return
	gun = MeshInstance3D.new(); gun.mesh = gun_mesh(w); var at := BoneAttachment3D.new(); at.bone_name = "handR"; sk.add_child(at); at.add_child(gun); gun.set_meta("at", at); var ap := (q(1.45, .12, -.42) * q(.05) * cr) if w in G.ONEHAND else (q(.73, -.10, -.55) * q(.78, -.2, 0) * cr)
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
		"revolver": b.call(Vector3(0, .045, -.03), Vector3(.030, .045, .10)); c.call(Vector3(0, .055, -.17), .012, .20); b.call(Vector3(0, .034, -.15), Vector3(.018, .016, .16)); c.call(Vector3(0, .040, -.035), .024, .055); b.call(Vector3(0, -.035, .025), Vector3(.030, .12, .045), .32); b.call(Vector3(0, .078, .012), Vector3(.012, .02, .02))
		"mpistol": b.call(Vector3(0, .05, -.06), Vector3(.04, .06, .24)); b.call(Vector3(0, -.03, -.01), Vector3(.032, .12, .05)); b.call(Vector3(0, -.13, -.01), Vector3(.026, .14, .036)); c.call(Vector3(0, .055, -.21), .011, .07); b.call(Vector3(0, .05, .12), Vector3(.012, .012, .14))
		"autoshot": b.call(Vector3(0, .05, -.06), Vector3(.055, .085, .36)); c.call(Vector3(0, .065, -.44), .017, .44); c.call(Vector3(0, .032, -.38), .015, .30); b.call(Vector3(0, .05, -.33), Vector3(.055, .06, .16)); b.call(Vector3(0, -.03, .03), Vector3(.032, .11, .045), .25); c.call(Vector3(0, -.055, -.12), .072, .06); b.call(Vector3(0, .02, .22), Vector3(.036, .10, .24))
		"lmg": b.call(Vector3(0, .05, -.06), Vector3(.06, .10, .42)); c.call(Vector3(0, .065, -.52), .013, .56); c.call(Vector3(0, .065, -.34), .024, .22); b.call(Vector3(0, -.03, .05), Vector3(.03, .11, .045), .25); b.call(Vector3(-.02, -.055, -.10), Vector3(.12, .12, .14)); b.call(Vector3(0, .02, .26), Vector3(.036, .11, .26)); b.call(Vector3(-.05, -.03, -.62), Vector3(.012, .20, .012), .3); b.call(Vector3(.05, -.03, -.62), Vector3(.012, .20, .012), .3); b.call(Vector3(0, .13, -.10), Vector3(.018, .02, .16))
		"minigun":
			for i in 6: c.call(Vector3(cos(i * TAU / 6) * .034, .02 + sin(i * TAU / 6) * .034, -.50), .010, .62)
			c.call(Vector3(0, .02, -.24), .052, .05); c.call(Vector3(0, .02, -.76), .050, .03); c.call(Vector3(0, .02, -.08), .062, .26); b.call(Vector3(0, .02, .10), Vector3(.10, .12, .16)); b.call(Vector3(0, .12, -.02), Vector3(.025, .025, .20)); b.call(Vector3(.09, -.06, .02), Vector3(.12, .16, .18)); b.call(Vector3(0, -.05, .05), Vector3(.03, .10, .04), .2)
		"sniper": b.call(Vector3(0, .045, -.04), Vector3(.042, .065, .36)); c.call(Vector3(0, .06, -.56), .011, .72); c.call(Vector3(0, .06, -.93), .018, .07); b.call(Vector3(0, .02, -.26), Vector3(.045, .035, .24)); b.call(Vector3(0, -.03, .06), Vector3(.03, .11, .045), .3); b.call(Vector3(0, .01, .26), Vector3(.036, .11, .30)); c.call(Vector3(0, .125, -.04), .021, .26); c.call(Vector3(0, .125, -.18), .029, .06); b.call(Vector3(0, -.03, -.10), Vector3(.026, .08, .06))
		"grenade": c.call(Vector3(0, .02, -.02), .036, .075); c.call(Vector3(0, .02, -.065), .016, .03); b.call(Vector3(.0, .048, -.045), Vector3(.012, .012, .07))
		"rpg": c.call(Vector3(0, .13, -.10), .040, 1.05); c.call(Vector3(0, .13, .46), .062, .12); c.call(Vector3(0, .13, -.70), .058, .20); c.call(Vector3(0, .13, -.84), .030, .10); b.call(Vector3(0, .02, .02), Vector3(.03, .15, .045), .2); b.call(Vector3(0, .03, -.20), Vector3(.03, .13, .04), .1); b.call(Vector3(.05, .20, -.10), Vector3(.03, .07, .05)); mt.albedo_color = Color(.09, .11, .06)
		"rocket": c.call(Vector3(0, 0, -.12), .055, .22); c.call(Vector3(0, 0, -.27), .028, .09); c.call(Vector3(0, 0, .14), .026, .32); b.call(Vector3(0, 0, .26), Vector3(.20, .008, .10)); b.call(Vector3(0, 0, .26), Vector3(.008, .20, .10)); mt.albedo_color = Color(.09, .11, .06)
	st.set_material(mt); gm[w] = st.commit(); return gm[w]
func q(x: float, y := 0.0, z := 0.0) -> Quaternion: return Quaternion.from_euler(Vector3(x, y, z))
func play(a: String) -> void: anim = a; pt = 0.0
func muzzle() -> Vector3: return gun.global_transform * Vector3(0, .05, {"sniper": -.95, "lmg": -.80, "minigun": -.82, "rpg": -.9, "rifle": -.62, "autoshot": -.66}.get(hold, -.35)) if gun else sk.global_transform * Vector3(.2, 1.4, -.5)
func _process(dt: float) -> void:
	lk_t += 1
	if lk_t % 12 == 0: var c := get_viewport().get_camera_3d(); if c: var nn = c.global_position.distance_to(global_position) * (c.fov / 70.0) < (13.0 if near_ else 11.0) and G.data.set.gfx > 0; if nn != near_: near_ = nn; mi.mesh = G.meshes[("p_" if nn else "q_") + vn]
	if rag: rag.step(dt); return
	acc += dt
	if acc < rate: return
	var d := minf(acc, .1); acc = 0.0; tt += d; pt += d; recoil = move_toward(recoil, 0, d * 6)
	var tg: Array = []; var ty := 0.0; var a := anim
	if a in ["walk", "walk2", "jog", "run"]:
		var c: Dictionary = G.clips[a]; phase = fmod(phase + d / float(c.dur) * clampf(speed / float(c.speed), .5, 1.9), 1.0); var nf: int = c.f.size(); var f: float = phase * nf; var i: int = int(f) % nf; var j: int = (i + 1) % nf; var t: float = f - floorf(f)
		for b in BN: tg.append(c.f[i][b].slerp(c.f[j][b], t))
		ty = lerpf(c.hy[i], c.hy[j], t); var w := sin(phase * TAU); tg[SPINE] = tg[SPINE] * q(posture - lean * .5, 0, sway * .35); tg[HEAD] = tg[HEAD] * q(-posture * .6, sin(tt * .5 + posture * 60) * .14, -sway * .25)
		for b in [AL, AR]: tg[b] = Quaternion.IDENTITY.slerp(tg[b], swing) if swing < 1.0 else tg[b]
	else:
		for b in BN: tg.append(Quaternion.IDENTITY)
		# relaxed stand (rest is an A pose)
		var br := sin(tt * 1.6) * .015
		tg[SPINE] = q(.02 + br, sin(tt * .4) * .05); tg[UCH] = q(br); tg[HEAD] = q(-.02, sin(tt * .55) * .22 + sin(tt * .23) * .15)
		tg[AL] = q(-.04, 0, .60); tg[AR] = q(-.04, 0, -.60); tg[FL] = q(.22, 0, .06); tg[FR] = q(.22, 0, -.06); var ws2 := .035 * sin(tt * .37 + posture * 70); tg[TL] = q(.02, .10, .085 + ws2); tg[TR] = q(.02, -.12, -.085 + ws2); tg[SL] = q(-.05); tg[SR] = q(-.05 - .10 * maxf(ws2 * 25, 0)); tg[FTL] = q(.03, 0, -.085 - ws2); tg[FTR] = q(.03, 0, .085 - ws2); tg[HIPS] = q(0, 0, -ws2 * .6)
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
			"sit": # on a bar stool or a bench
				ty = -.44 + sit_y; tg[TL] = q(1.45, 0, .12); tg[TR] = q(1.38, 0, -.14); tg[SL] = q(-1.45); tg[SR] = q(-1.36); tg[SPINE] = q(-.10 + br, sin(tt * .3) * .10); tg[AL] = q(.55, 0, .45); tg[FL] = q(1.05, .5, 0); tg[AR] = q(.50, 0, -.45); tg[FR] = q(1.1, -.5, 0)
				var k := smoothstep(.55, .75, sin(tt * .42 + posture * 80)); tg[AR] = tg[AR].slerp(q(1.05, -.1, -.35), k); tg[FR] = tg[FR].slerp(q(1.95, -.35, 0), k); tg[HEAD] = tg[HEAD] * q(.14 * k)
			"drink": # standing with a glass
				var k := smoothstep(.5, .75, sin(tt * .5 + posture * 90)); tg[AR] = q(.35, 0, -.52).slerp(q(1.0, -.1, -.35), k); tg[FR] = q(1.35, -.35, 0).slerp(q(2.0, -.35, 0), k); tg[HEAD] = tg[HEAD] * q(.16 * k); tg[TL] = q(.03, .12, -.03 + .03 * sin(tt * .35)); tg[SPINE] = q(.03 + br, sin(tt * .45) * .12)
			"chat": # talking with the hands
				var g := sin(tt * 2.3) * sin(tt * .71 + 1.0); tg[AL] = q(.25 + .2 * maxf(g, 0), 0, .5); tg[FL] = q(1.0 + .45 * g, .35, 0); tg[AR] = q(.22 + .25 * maxf(-g, 0), 0, -.5); tg[FR] = q(.95 - .5 * g, -.35, 0); tg[HEAD] = q(.05 * sin(tt * 3.1), sin(tt * .8) * .16); tg[SPINE] = q(-.03 + br, sin(tt * .6) * .10)
			"lean": tg[SPINE] = q(-.42 + br); tg[UCH] = q(-.1); tg[HEAD] = q(.34, sin(tt * .5) * .3); tg[AL] = q(.95, 0, .35); tg[FL] = q(1.15, .55, 0); tg[AR] = q(.95, 0, -.35); tg[FR] = q(1.15, -.55, 0); tg[TL] = q(.12); tg[SL] = q(-.22)
			"serve": var g := sin(tt * 1.7); tg[SPINE] = q(-.14 + br, .16 * g); tg[AL] = q(.62, 0, .42); tg[FL] = q(1.0, .4, 0); tg[AR] = q(.62 + .18 * g, 0, -.42); tg[FR] = q(1.0 + .3 * g, -.4, 0); tg[HEAD] = q(-.16 + .1 * sin(tt * .6), .2 * sin(tt * .8))
			"dance": # to the beat, 116 to the minute, each in their own way
				var b := tt * 6.07; var m := fmod(absf(posture) * 1000.0, 3.0); var d1 := sin(b); var d2 := sin(b * .5); ty = -.045 + .035 * absf(d1); tg[HIPS] = q(0, .16 * d2, .07 * d2); tg[SPINE] = q(-.05 + .04 * d1, -.18 * d2, -.10 * d2); tg[UCH] = q(.05 * d1, .10 * d2); tg[HEAD] = q(.08 * d1, .22 * d2, .06 * d2)
				tg[TL] = q(.16 + .16 * maxf(d2, 0), .1, .07); tg[SL] = q(-.32 - .28 * maxf(d2, 0)); tg[TR] = q(.16 + .16 * maxf(-d2, 0), -.1, -.07); tg[SR] = q(-.32 - .28 * maxf(-d2, 0))
				if m < 1.0: tg[AL] = q(.45 + .2 * d1, 0, .42); tg[FL] = q(1.5 + .25 * d1, .3, 0); tg[AR] = q(.45 - .2 * d1, 0, -.42); tg[FR] = q(1.5 - .25 * d1, -.3, 0)
				elif m < 2.0: tg[AL] = q(2.3 + .15 * d1, 0, .25 + .12 * d2); tg[FL] = q(.6 + .2 * d1); tg[AR] = q(2.3 + .15 * d1, 0, -.25 + .12 * d2); tg[FR] = q(.6 + .2 * d1)
				else: tg[AL] = q(.3, 0, .35 - .2 * d2); tg[FL] = q(1.2 + .3 * d2, .5, 0); tg[AR] = q(1.9 + .25 * d1, 0, -.35); tg[FR] = q(.9 + .3 * d1, -.2, 0)
			"ride": # in the passenger seat
				ty = 0; tg[TL] = q(1.42, 0, .10); tg[TR] = q(1.42, 0, -.10); tg[SL] = q(-1.0); tg[SR] = q(-1.0); tg[SPINE] = q(-.14 + br); tg[HEAD] = q(.06, -.35 * smoothstep(.3, .6, sin(tt * .5)) + .4 * smoothstep(.5, .8, sin(tt * .31))); tg[AL] = q(.55, 0, .45); tg[FL] = q(.75, .4, 0); tg[AR] = q(.55, 0, -.45); tg[FR] = q(.75, -.4, 0)
			"thumb": tg[AR] = q(.70, 0, .30 + .06 * sin(tt * 1.4)); tg[FR] = q(.45, -.1, 0); tg[HEAD] = q(0, .3 + .2 * sin(tt * .6)); tg[TL] = q(.03, .12, -.03)
			"enter": tg[AR] = q(1.2, 0, -.4); tg[FR] = q(.5); tg[SPINE] = q(-.35); tg[TL] = q(.7); tg[SL] = q(-.7); ty = -.10
			"phone": tg[AR] = q(.75, -.25, -.45); tg[FR] = q(1.35, -.35, 0); tg[HEAD] = q(-.38)
			"handsup": tg[AL] = q(2.45, 0, .15); tg[AR] = q(2.45, 0, -.15); tg[FL] = q(.45); tg[FR] = q(.45); tg[SPINE] = q(.06)
			"jump": tg[TL] = q(.8); tg[SL] = q(-1.1); tg[TR] = q(.1); tg[SR] = q(-.6); tg[AL] = q(.4, 0, .1); tg[AR] = q(.4, 0, -.1)
		tg[FL] = tg[FL] * cl; tg[FR] = tg[FR] * cr
	if look_to != Vector3.INF and a != "down" and a != "cower": # turn the head, and a little of the shoulders, towards what matters
		var lv := global_basis.inverse() * (look_to - global_position - Vector3.UP * 1.55); var ya := atan2(-lv.x, -lv.z); if absf(ya) < 1.9: ya = clampf(ya, -1.1, 1.1); var pi_t := clampf(atan2(lv.y, Vector2(lv.x, lv.z).length()), -.5, .5); tg[HEAD] = q(pi_t, ya * .62); tg[UCH] = tg[UCH] * q(0, ya * .18)
	if hold != "" and hold != "fists" and a != "drive" and a != "down" and a != "jump":
		if aiming > .01:
			var up := 1.45 + pitch + recoil * .10
			if hold in G.ONEHAND: tg[AR] = q(up, .12, -.42).slerp(tg[AR], 1 - aiming); tg[FR] = (q(.05 + recoil * .2, 0, 0) * cr).slerp(tg[FR], 1 - aiming); tg[AL] = q(up - .12, -.55, .42).slerp(tg[AL], 1 - aiming); tg[FL] = (q(.45, .35, 0) * cl).slerp(tg[FL], 1 - aiming)
			else: tg[AR] = q(up - .72, -.10, -.55).slerp(tg[AR], 1 - aiming); tg[FR] = (q(.78 + recoil * .1, -.2, 0) * cr).slerp(tg[FR], 1 - aiming); tg[AL] = q(up - .22, -.62, .42).slerp(tg[AL], 1 - aiming); tg[FL] = (q(.42, .3, 0) * cl).slerp(tg[FL], 1 - aiming)
			tg[HEAD] = q(pitch * .4).slerp(tg[HEAD], 1 - aiming)
		elif not hold in G.ONEHAND: tg[AR] = q(.45, -.2, -.5); tg[FR] = (q(.9, -.35, 0) * cr); tg[AL] = q(.75, -.45, .45); tg[FL] = (q(1.0, .5, 0) * cl)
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
