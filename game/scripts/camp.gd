extends Node3D
# Ridge Top, the holiday park off Higher Road: pitches, a beer tent, towing, and hitchhikers on the roads into town.
const Ped := preload("res://scripts/ped.gd")
const M := Vector2(661, -690)   # middle of the beer tent
# clear, nearly level grass between the real static vans: [x, z, heading, what]
const PIT := [[656, -700, 2.59, "caravan"], [666, -700, -2.98, "hyper"], [650, -692, 4.28, "caravan2"], [666, -680, 2.39, "lm"], [656, -680, 3.60, "caravan"], [646, -700, 2.83, "campervan"], [676, -700, -2.74, "volt"], [652, -708, 2.71, "motorhome"], [683, -701, -2.86, "fire"], [664, -714, -3.37, "supercar"], [638, -696, 4.40, "caravan"], [642, -710, 3.07, "estate"], [656, -718, 2.71, "tent"], [636, -676, 2.89, "motorhome"], [646, -718, 2.59, "hothatch"], [688, -714, -3.13, "caravan2"], [632, -668, 2.84, "suv"], [702, -692, -3.10, "tent"], [700, -720, 4.51, "caravan"], [720, -692, -3.22, "coupe"], [722, -682, -3.08, "campervan"], [728, -698, -2.74, "muscle"], [730, -688, -1.63, "caravan"], [730, -720, 2.38, "fellranger"], [684, -614, 3.27, "motorhome"], [676, -610, 1.94, "saloon"], [694, -616, 2.44, "tent"], [688, -606, 1.82, "caravan"], [748, -714, 2.38, "roadster"], [660, -600, 1.60, "caravan2"], [670, -596, 1.84, "pickup"], [712, -612, 2.51, "motorhome"], [652, -596, 2.86, "campervan"], [758, -676, 3.02, "estate"], [634, -596, 2.74, "tent"], [582, -630, 2.45, "caravan"], [660, -590, 3.22, "suv"], [766, -680, 2.78, "van"], [714, -602, 2.39, "campervan"], [704, -596, 1.96, "classicmini"], [648, -588, 4.55, "motorhome"], [624, -594, 3.22, "hothatch"], [638, -588, 2.86, "tent"]]
static func parked() -> Array:
	var o := []; for q in PIT: if not q[3] in ["tent", "fire"]: o.append([float(q[0]), G.height(q[0], q[1]), float(q[1]), q[2], q[3]])
	return o
var fl := 0.0; var folk: Array = []; var bar: Array = []; var lamps: Array = []; var mus := AudioStreamPlayer3D.new(); var t := 0.0; var tk := 0.0; var fire: OmniLight3D; var bmid := Vector3.ZERO; var ball: Node3D; var cheer := 0.0; var fpit := Vector3.ZERO
const STOOLS := [-2.6, -1.3, 0.0, 1.3, 2.6]; const TABLES := [[-1.6, -3.5], [1.5, -3.5], [4.6, -3.5], [-1.6, 3.5], [1.3, 3.7]]; const DANCE := Vector2(3.4, .9)
func _ready() -> void:
	name = "camp"; fl = -1e9; for i in range(-7, 8): for j in range(-5, 6): fl = maxf(fl, G.height(M.x + i, M.y + j))
	fl += .06; bmid = Vector3(M.x, fl, M.y); decor(); room(); add_child(mus); mus.unit_size = 5.5; mus.max_distance = 90; mus.position = loc(5.9, 1.4, 3.9); mus.attenuation_filter_cutoff_hz = 3500
func loc(a: float, h: float, b: float) -> Vector3: return Vector3(M.x + a, fl + h, M.y + b) # a: towards the drive, b: southwards
var st: SurfaceTool
func tri(a: Vector3, b: Vector3, c: Vector3, col: Color) -> void: for v in [a, b, c]: st.set_color(col); st.add_vertex(v)
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void: tri(a, b, c, col); tri(a, c, d, col)
func box(x: Transform3D, p: Vector3, s: Vector3, col: Color) -> void:
	var v := []; for i in 8: v.append(x * (p + Vector3((i & 1) - .5, ((i >> 1) & 1) - .5, ((i >> 2) & 1) - .5) * s))
	for f in [[0, 1, 3, 2], [5, 4, 6, 7], [4, 0, 2, 6], [1, 5, 7, 3], [2, 3, 7, 6], [4, 5, 1, 0]]: quad(v[f[0]], v[f[1]], v[f[2]], v[f[3]], col)
func at(x: float, z: float, ry: float) -> Transform3D: return Transform3D(Basis(Vector3.UP, ry), Vector3(x, G.height(x, z), z))
func awning(x: Transform3D, w: float, c: Color) -> void: # a porch awning on the door side: x points out from the van
	var h0 := 2.35; var h1 := 1.95; var d := 2.5; var p := func(a: float, y: float, b: float) -> Vector3: return x * Vector3(b, y, a)
	quad(p.call(-w, h0, 0), p.call(w, h0, 0), p.call(w, h1, d), p.call(-w, h1, d), c)
	for s in [-1, 1]: tri(p.call(s * w, h0, 0), p.call(s * w, h1, d), p.call(s * w, 0, 0), c.darkened(.12)); tri(p.call(s * w, h1, d), p.call(s * w, 0, d), p.call(s * w, 0, 0), c.darkened(.12)); quad(p.call(s * w * .99, .9, .35), p.call(s * w * .99, 1.75, .35), p.call(s * w * .99, 1.65, d - .35), p.call(s * w * .99, .9, d - .35), Color(.30, .36, .40)); quad(p.call(s * w, 0, d), p.call(s * w, h1, d), p.call(s * w * .42, h1, d), p.call(s * w * .42, 0, d), c); box(x, Vector3(d, h1 / 2, s * w), Vector3(.04, h1, .04), Color(.6, .6, .6))
	box(x, Vector3(d * .5, .01, 0), Vector3(d, .02, w * 2), Color(.16, .24, .20))
func tent(x: Transform3D, L: float, W: float, H: float, c: Color) -> void:
	var n := 7; var m := 10; var g := []
	for i in n:
		var row := []; var f := i / float(n - 1); var k := sin(PI * clampf(f * .86 + .07, 0, 1)) ** .45
		for j in m: var a := PI * j / (m - 1); row.append(x * Vector3(-cos(a) * W / 2 * (.72 + .28 * k), sin(a) ** .8 * H * k, (f - .5) * L))
		g.append(row)
	for i in n - 1: for j in m - 1: quad(g[i][j], g[i + 1][j], g[i + 1][j + 1], g[i][j + 1], c if i % 3 else c.lightened(.18))
	for e in [0, n - 1]: for j in range(1, m - 1): tri(g[e][0], g[e][j], g[e][j + 1], c.darkened(.2) if e else Color(.10, .10, .11))
	for s in [-1, 1]: for f in [-.5, .5]: var a: Vector3 = x * Vector3(s * W * .42, H * .5, f * L * .8); var b: Vector3 = x * Vector3(s * W * .85, .02, f * L * 1.15); quad(a, a + Vector3(0, .012, 0), b + Vector3(0, .012, 0), b, Color(.8, .8, .75))
func seat(x: Transform3D, c: Color) -> void: box(x, Vector3(0, .43, 0), Vector3(.50, .03, .46), c); box(x, Vector3(0, .72, .25), Vector3(.50, .55, .03), c); for s in [-1, 1]: box(x, Vector3(s * .26, .62, 0), Vector3(.04, .03, .46), Color(.1, .1, .1)); for f in [-.2, .22]: box(x, Vector3(s * .25, .31, f), Vector3(.025, .62, .025), Color(.35, .36, .37))
func table(x: Transform3D) -> void: box(x, Vector3(0, .70, 0), Vector3(1.0, .03, .6), Color(.72, .70, .64)); for q in [[-.44, -.24], [.44, -.24], [-.44, .24], [.44, .24]]: box(x, Vector3(q[0], .35, q[1]), Vector3(.03, .7, .03), Color(.4, .4, .4)); box(x, Vector3(-.2, .77, .05), Vector3(.07, .12, .07), Color(.8, .15, .1)); box(x, Vector3(.15, .78, -.1), Vector3(.08, .14, .08), Color(.15, .3, .6)); box(x, Vector3(.33, .74, .12), Vector3(.22, .05, .22), Color(.9, .9, .88))
var chairs: Array = []; var seats: Array = []
func clear_at(p: Vector3, me: int) -> bool:
	for i in PIT.size(): if i != me and Vector2(PIT[i][0] - p.x, PIT[i][1] - p.z).length() < 4.4: return false
	return absf(p.x - M.x) > 10.5 or absf(p.z - M.y) > 7.5
func marquee() -> void:
	var x := Transform3D(Basis(), Vector3(M.x, fl, M.y)); var cv := Color(.86, .85, .80); var cr := Color(.52, .06, .06); var wd := Color(.30, .19, .10)
	box(x, Vector3(0, -.65, 0), Vector3(14, 1.3, 10), wd); for i in 28: box(x, Vector3(-6.75 + i * .5, .004, 0), Vector3(.47, .012, 9.9), wd.lightened(.06 + .05 * (i % 3)))
	var g1 := minf(G.height(M.x + 12.2, M.y - 2.4), G.height(M.x + 12.2, M.y + 2.4)) - fl - .25; quad(loc(6.98, 0, -2.4), loc(6.98, 0, 2.4), loc(12.2, g1, 2.4), loc(12.2, g1, -2.4), wd.lightened(.1)); for s in [-2.4, 2.4]: tri(loc(6.98, 0, s), loc(12.2, g1, s), loc(6.98, -1.0, s), wd)
	var e := 2.55; var r := 4.3; var n := 7 # striped roof, scalloped edge
	for i in n * 2:
		var a0 := -7.2 + i * 14.4 / (n * 2); var a1 := a0 + 14.4 / (n * 2); var col: Color = cv if i % 2 else cr
		for s in [-1, 1]:
			quad(loc(a0, e, s * 5.2), loc(a1, e, s * 5.2), loc(a1, r, 0), loc(a0, r, 0), col); quad(loc(a0, e, s * 5.2), loc(a1, e, s * 5.2), loc(a1, e - .26, s * 5.2), loc(a0, e - .26, s * 5.2), col); tri(loc(a0, e - .26, s * 5.2), loc(a1, e - .26, s * 5.2), loc((a0 + a1) / 2, e - .42, s * 5.2), col)
		if i < n * 2: quad(loc(a0, 0, -4.98), loc(a1, 0, -4.98), loc(a1, e, -5.0), loc(a0, e, -5.0), cv.darkened(.04 if i % 2 else .12)); quad(loc(a0, 0, 4.98), loc(a1, 0, 4.98), loc(a1, .95, 4.98), loc(a0, .95, 4.98), cv.darkened(.08 if i % 2 else .14))
	quad(loc(-6.98, 0, -5), loc(-6.98, 0, 5), loc(-6.98, e, 5), loc(-6.98, e, -5), cv.darkened(.1))
	for a in [-7.0, 7.0]: tri(loc(a, e, -5.1), loc(a, e, 5.1), loc(a, r, 0), cr if a > 0 else cv)
	for s in [-1, 1]: quad(loc(7.0, 0, s * 5.0), loc(7.0, 0, s * 2.7), loc(7.0, e, s * 2.7), loc(7.0, e, s * 5.0), cv.darkened(.08))
	for i in 5: for s in [-1, 1]: box(x, Vector3(-6.9 + i * 3.45, e / 2, s * 4.95), Vector3(.10, e, .10), Color(.75, .75, .72))
	for i in 3: box(x, Vector3(-4.0 + i * 4.0, r / 2 if i != 1 else r - .5, 0), Vector3(.10, r if i != 1 else 1.0, .10), Color(.75, .75, .72)) if i == 1 else box(x, Vector3(-4.0 + i * 4.0, e, 0), Vector3(.06, .06, 10), Color(.7, .7, .68))
	# the bar, shelves of bottles, taps, stools
	box(x, Vector3(-4.6, .54, 0), Vector3(.62, 1.08, 6.6), Color(.20, .10, .05)); box(x, Vector3(-4.55, 1.10, 0), Vector3(.80, .06, 6.8), Color(.36, .20, .10)); box(x, Vector3(-6.55, .5, 0), Vector3(.55, 1.0, 7.4), Color(.16, .09, .05)); for h in [1.35, 1.75]: box(x, Vector3(-6.72, h, 0), Vector3(.28, .03, 6.6), Color(.28, .16, .08))
	var bc := [Color(.10, .25, .08), Color(.45, .22, .05), Color(.65, .62, .55), Color(.30, .04, .05), Color(.08, .14, .32)]
	for h in [1.0, 1.36, 1.76]: for i in 26: box(x, Vector3(-6.70, h + .13, -3.15 + i * .25), Vector3(.075, .24 + .03 * (i % 3), .075), bc[(i * 3 + int(h * 7)) % 5])
	for b in [-1.8, -1.5, -1.2, 1.2, 1.5]: box(x, Vector3(-4.72, 1.30, b), Vector3(.05, .34, .05), Color(.72, .60, .22)); box(x, Vector3(-4.60, 1.42, b), Vector3(.16, .05, .05), Color(.72, .60, .22))
	for b in STOOLS: box(x, Vector3(-3.75, .74, b), Vector3(.36, .06, .36), cr); box(x, Vector3(-3.75, .36, b), Vector3(.06, .72, .06), Color(.4, .4, .4)); box(x, Vector3(-3.75, .02, b), Vector3(.38, .03, .38), Color(.3, .3, .3))
	for q in TABLES:
		box(x, Vector3(q[0], .74, q[1]), Vector3(1.5, .05, .75), Color(.42, .25, .12)); for s in [-.6, .6]: box(x, Vector3(q[0] + s, .37, q[1]), Vector3(.07, .74, .6), Color(.30, .18, .09))
		for s in [-1, 1]:
			box(x, Vector3(q[0], .43, q[1] + s * .72), Vector3(1.5, .05, .28), Color(.38, .22, .11)); for d in [-.38, .38]: seats.append([loc(q[0] + d, 0, q[1] + s * .74), 0.0 if s > 0 else PI]); box(x, Vector3(q[0] + d, .83, q[1] + s * .22), Vector3(.075, .14, .075), Color(.72, .42, .06))
			for d in [-.6, .6]: box(x, Vector3(q[0] + d, .21, q[1] + s * .72), Vector3(.06, .42, .24), Color(.30, .18, .09))
	box(x, Vector3(DANCE.x, .012, DANCE.y), Vector3(4.2, .02, 3.6), Color(.12, .10, .10)); for i in 6: for j in 5: if (i + j) % 2: box(x, Vector3(DANCE.x - 1.75 + i * .7, .024, DANCE.y - 1.44 + j * .72), Vector3(.68, .008, .70), Color(.55, .52, .46))
	box(x, Vector3(5.9, .5, 3.6), Vector3(1.6, 1.0, .6), Color(.06, .06, .07)); for s in [-1, 1]: box(x, Vector3(5.9 + s * .5, 1.04, 3.6), Vector3(.42, .05, .40), Color(.25, .25, .27)); box(x, Vector3(5.9 + s * 1.0 - .1, .75, 4.5), Vector3(.5, 1.5, .5), Color(.03, .03, .035))
	for q in [[-7.1, 0], [7.1, 0]]: pass
	for i in 5: for s in [-1, 1]: var a := loc(-6.9 + i * 3.45, e - .1, s * 5.0); var gy := G.height(a.x, a.z + s * 1.9); var b := Vector3(a.x, gy, a.z + s * 1.9); quad(a, a + Vector3(.02, 0, 0), b + Vector3(.02, 0, 0), b, Color(.8, .8, .75))
func decor() -> void:
	st = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); marquee(); var cs := [Color(.30, .36, .42), Color(.42, .42, .38), Color(.16, .28, .34), Color(.36, .30, .24)]; var tc := [Color(.10, .30, .16), Color(.62, .22, .05), Color(.12, .22, .36), Color(.60, .50, .10), Color(.40, .10, .10), Color(.10, .34, .38)]; var i := 0; var ti := 0
	for n in PIT.size():
		var q: Array = PIT[n]
		if q[3] == "tent": tent(at(q[0], q[1], q[2]), [4.4, 3.0, 5.0, 3.0, 4.2, 2.6][ti % 6], [2.6, 2.2, 3.0, 2.1, 2.6, 1.9][ti % 6], [1.7, 1.35, 1.95, 1.3, 1.7, 1.2][ti % 6], tc[ti % 6]); ti += 1
		if q[3] == "fire": fpit = at(q[0], q[1], 0).origin
		if q[3] in ["caravan", "motorhome", "caravan2"]:
			var fw := Vector3(0, 0, .1).rotated(Vector3.UP, q[2]); var w: float = {"caravan": 1.12, "motorhome": 1.14, "caravan2": 1.02}[q[3]]
			var side := Vector3(-1, 0, 0).rotated(Vector3.UP, q[2]); var c: Vector3 = Vector3(q[0], 0, q[1]) + side * (w + .02) + fw; var o: Vector3 = c + side * 3.3; if not clear_at(o, n): continue
			var ry := atan2(-side.z, side.x); if i % 3 != 2: awning(at(c.x, c.z, ry), 1.7, cs[i % 4])
			table(at(o.x, o.z, ry + .2)); for s in [-1, 1]: var p: Vector3 = o + fw.normalized() * s * 1.0 + side * .1; var sx := at(p.x, p.z, (atan2((p - o).x, (p - o).z))); seat(sx, cs[(i + s + 4) % 4].lightened(.1)); chairs.append(sx)
			i += 1
	var fp := Transform3D(Basis(), fpit); for k in 9: var a := TAU * k / 9; box(fp * Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a) * .55, .12, sin(a) * .55)), Vector3.ZERO, Vector3(.26, .24, .34), Color(.30, .29, .27))
	for k in 5: var a := TAU * k / 5 + .3; var lx := fp * Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a) * 2.1, .2, sin(a) * 2.1)); box(lx, Vector3.ZERO, Vector3(.38, .40, 1.3), Color(.26, .17, .10)); chairs.append(Transform3D(Basis(Vector3.UP, atan2(cos(a), sin(a))), fp * Vector3(cos(a) * 2.05, 0, sin(a) * 2.05)))
	for k in 3: box(fp * Transform3D(Basis(Vector3.UP, k * 1.05) * Basis(Vector3.RIGHT, .5), Vector3(0, .22, 0)), Vector3.ZERO, Vector3(.10, .10, .8), Color(.10, .06, .04))
	var cols := [Color(.7, .06, .05), Color(.9, .75, .08), Color(.06, .2, .5), Color(.9, .9, .88), Color(.06, .4, .2)]
	for ln in [[loc(7.2, 3.3, -3.0), at(M.x + 24, M.y - 5, 0).origin + Vector3.UP * 3.0], [loc(7.2, 3.3, 3.0), at(M.x + 24, M.y + 7, 0).origin + Vector3.UP * 3.0]]:
		var a1: Vector3 = ln[1]; box(Transform3D(Basis(), a1 - Vector3.UP * 1.5), Vector3.ZERO, Vector3(.08, 3.1, .08), Color(.85, .85, .82))
		for k in 30: var f := k / 30.0; var p: Vector3 = ln[0].lerp(a1, f) - Vector3.UP * sin(f * PI) * .7; tri(p, p + Vector3(.45, 0, 0), p + Vector3(.22, -.38, .03), cols[k % 5])
	st.generate_normals(); var m := MeshInstance3D.new(); m.mesh = st.commit(); var mt := StandardMaterial3D.new(); mt.vertex_color_use_as_albedo = true; mt.vertex_color_is_srgb = false; mt.roughness = .85; mt.cull_mode = BaseMaterial3D.CULL_DISABLED; m.material_override = mt; m.visibility_range_end = 520; add_child(m)
	var body := StaticBody3D.new(); add_child(body); var sh := CollisionShape3D.new(); var cp := ConcavePolygonShape3D.new(); cp.backface_collision = true; cp.set_faces(m.mesh.get_faces()); sh.shape = cp; body.add_child(sh)
	label("RIDGE TOP HOLIDAY PARK", loc(7.06, 3.05, 0), PI / 2, .0045, Color(.95, .90, .75)); label("BEER TENT", loc(7.06, 2.62, 0), PI / 2, .0042, Color(.95, .90, .75))
	fire = OmniLight3D.new(); fire.light_color = Color(1, .55, .2); fire.omni_range = 9; fire.light_energy = 0; add_child(fire); fire.position = fp.origin + Vector3.UP * .8
	var g := GPUParticles3D.new(); g.amount = 22; g.lifetime = .8; var pm := ParticleProcessMaterial.new(); pm.direction = Vector3.UP; pm.initial_velocity_min = .7; pm.initial_velocity_max = 1.4; pm.gravity = Vector3(0, .8, 0); pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE; pm.emission_sphere_radius = .22; pm.scale_min = .5; pm.scale_max = 1.1; var cr := Curve.new(); cr.add_point(Vector2(0, 1)); cr.add_point(Vector2(1, .05)); var ct := CurveTexture.new(); ct.curve = cr; pm.scale_curve = ct; g.process_material = pm
	var qm := QuadMesh.new(); qm.size = Vector2(.42, .55); var fm := StandardMaterial3D.new(); fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; fm.albedo_color = Color(2.4, .9, .18, .8); fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; fm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; fm.albedo_texture = soft(); qm.material = fm; g.draw_pass_1 = qm; g.position = fp.origin + Vector3.UP * .25; g.visibility_range_end = 120; add_child(g)
func soft() -> Texture2D: var gr := GradientTexture2D.new(); gr.width = 32; gr.height = 32; gr.fill = GradientTexture2D.FILL_RADIAL; gr.fill_from = Vector2(.5, .5); gr.fill_to = Vector2(1, .5); var gg := Gradient.new(); gg.set_color(0, Color(1, 1, 1, 1)); gg.set_color(1, Color(1, 1, 1, 0)); gr.gradient = gg; return gr
# ---------------------------------------------------------------- the beer tent
func label(tx: String, p: Vector3, ry: float, px: float, c: Color, fs := 64) -> void: var l := Label3D.new(); l.text = tx; l.font_size = fs; l.pixel_size = px; l.modulate = c; l.outline_size = 0; l.position = p; l.rotation.y = ry; l.double_sided = false; l.visibility_range_end = 30; add_child(l)
func room() -> void:
	for q in [[-4.5, 2.35, -2.2, Color(1, .84, .62)], [-4.5, 2.35, 2.2, Color(1, .84, .62)], [1.2, 2.4, -3.0, Color(1, .86, .66)]]: lamp(q, 7.0, 1.6)
	lamp([4.6, 2.6, .2, Color(1, .2, .5)], 6.5, 2.2); lamp([2.2, 2.6, 2.0, Color(.2, .5, 1)], 6.5, 2.2)
	ball = Node3D.new(); add_child(ball); ball.position = loc(DANCE.x, 3.2, DANCE.y); var sm := SphereMesh.new(); sm.radius = .24; sm.height = .48; sm.radial_segments = 14; sm.rings = 9; var bm := StandardMaterial3D.new(); bm.albedo_color = Color(.8, .82, .86); bm.metallic = 1.0; bm.roughness = .12; sm.material = bm; var mi := MeshInstance3D.new(); mi.mesh = sm; mi.visibility_range_end = 60; ball.add_child(mi)
	label("Bitter  4.20    Lager  4.60    Cider  4.40    Pie & peas  6.00", loc(-6.90, 2.22, 0), PI / 2, .0030, Color(.18, .10, .05))
func lamp(q: Array, r: float, e: float) -> void: var l := OmniLight3D.new(); l.light_color = q[3]; l.omni_range = r; l.light_energy = e; l.light_specular = .3; l.omni_attenuation = 1.1; l.visible = false; l.set_meta("e", e); add_child(l); l.position = loc(q[0], q[1], q[2]); lamps.append(l)
func inside(p: Vector3) -> bool: return absf(p.x - M.x) < 7.1 and absf(p.z - M.y) < 5.1 and p.y > fl - .6 and p.y < fl + 2.6
func person(k: String, p: Vector3, ry: float, pose: String, seed_: int, dy := 0.0) -> Node3D:
	var P := Ped.new(); P.kind = k; G.main.add_child(P); P.dress(seed_); P.global_position = p; P.gy = p.y; P.state = "shop"; P.tag = "camp"; P.pose = pose; P.sit_y = dy; P.rotation.y = ry; return P
func fill_bar() -> void:
	var ks := ["f1", "m1", "f2", "m2", "f1", "m3", "m1", "f1"]; var busy := 1.0 if G.hour > 16 or G.hour < 2 else .7; var i := 0
	for s in 2: bar.append(person(["f1", "m1"][s], loc(-5.6, 0, [-1.6, 1.4][s]), -PI / 2, "serve", 40 + s)); bar[-1].chat(s == 0)
	for b in STOOLS: i += 1; if i % 2 == 1 or busy > .9: bar.append(person(ks[i % 8], loc(-3.72, 0, b), PI / 2, "sit", 60 + i, .33))
	i = 0
	for q in seats: i += 1; if i % 3 != 0: bar.append(person(ks[(i * 3) % 8], q[0], q[1], "sit", 80 + i)); bar[-1].chat(i % 2 == 0)
	for k in (6 if busy > .9 else 4): var a := TAU * k / 6.0; bar.append(person(ks[(k * 5 + 1) % 8], loc(DANCE.x + cos(a) * 1.4, 0, DANCE.y + sin(a) * 1.15), -a + PI, "dance", 100 + k)); bar[-1].posture = -.05 + k * .0171
	bar.append(person("m3", loc(5.9, 0, 4.2), 0, "dance", 7)); bar.append(person("f2", loc(-.4, 0, -.7), .6, "drink", 21)); bar.append(person("m2", loc(-.9, 0, -1.4), .6 + PI, "chat", 22)); bar[-1].chat(true)
func fill_field() -> void:
	var ks := ["m2", "f2", "f1", "m1", "m3"]
	for i in chairs.size(): if i % 5 != 3: var x: Transform3D = chairs[i]; folk.append(person(ks[i % 5], x.origin, x.basis.get_euler().y, "sit", 200 + i)); folk[-1].chat(i % 3 == 0)
	for q in [[676, -682.6, "chat", 1.2], [675, -683.4, "drink", -1.9], [673.6, -697.5, "chat", .4], [674.6, -698.3, "phone", 2.9], [690, -686, "drink", 2.0], [690.8, -687, "chat", -1.0]]: folk.append(person(ks[folk.size() % 5], Vector3(q[0], G.height(q[0], q[1]), q[1]), q[3], q[2], 300 + folk.size()))
func empty(a: Array) -> void: for p in a: if is_instance_valid(p) and p.state != "down": p.queue_free()
func _process(dt: float) -> void:
	if G.player == null or G.life == null: return
	t += dt; tk -= dt; cheer -= dt; var p: Vector3 = G.player.global_position; var d := Vector2(p.x - bmid.x, p.z - bmid.z).length(); var near_ = d < 48 and not G.garage.inside
	if near_: # lights to the beat, everything else steady
		ball.rotation.y += dt * .8; var beat := pow(maxf(sin(t * 6.07 * .5), 0), 3.0); for i in lamps.size(): lamps[i].visible = d < 40; if i > 2: var h := fmod(t * .07 + i * .37, 1.0); lamps[i].light_color = Color.from_hsv(h, .85, 1); lamps[i].light_energy = lamps[i].get_meta("e") * (.35 + beat)
		mus.volume_db = linear_to_db(maxf(G.data.set.music, .001)) + (-3.0 if inside(p) else -13.0); mus.attenuation_filter_db = 0.0 if inside(p) else -24.0; if not mus.playing and Sfx.made: mus.stream = Sfx.tracks[3]; mus.play()
	elif mus.playing: mus.stop(); for l in lamps: l.visible = false
	if fire: var on := 1.0 if G.world.night() > .2 else .25; fire.visible = Vector2(p.x - fire.position.x, p.z - fire.position.z).length() < 90; fire.light_energy = on * (2.2 + .7 * sin(t * 17.0) * sin(t * 7.3))
	if tk < 0:
		tk = .5
		if d < 42 and bar.is_empty() and not G.garage.inside: fill_bar()
		elif d > 70 and not bar.is_empty(): empty(bar); bar.clear()
		var f := Vector2(p.x - M.x - 10, p.z - M.y).length(); if f < 95 and folk.is_empty() and not G.garage.inside: fill_field()
		elif f > 140 and not folk.is_empty(): empty(folk); folk.clear()
		hikers(p)
	ride(dt)
# ---------------------------------------------------------------- hitching up
func van_near() -> Node3D:
	var c: RigidBody3D = G.player.car; if c == null or c.linear_velocity.length() > 2.5: return null
	var b: Node3D; var bd := 7.5; var bp: Vector3 = c.global_transform * Vector3(0, .4, c.info.L / 2)
	for v in get_tree().get_nodes_in_group("vans"): if v.can_hitch(c): var d := bp.distance_to(v.global_position); if d < bd + 1.0: bd = d - 1.0; b = v
	return b
func ctx() -> String:
	var c: RigidBody3D = G.player.car
	if c:
		if c.tow and is_instance_valid(c.tow) and c.linear_velocity.length() < 1.2: return "UNHITCH"
		if hiker_near(): return "GIVE LIFT"
		return "HITCH UP" if c.tow == null and van_near() else ""
	var p: Vector3 = G.player.global_position; if not inside(p): return ""
	var a := p.x - M.x; var b := p.z - M.y; if a > -4.4 and a < -2.7 and absf(b) < 3.5: return "BAR"
	if Vector2(a - DANCE.x, b - DANCE.y).length() < 2.4 and G.player.emote == "": return "DANCE"
	return ""
func interact() -> void:
	match ctx():
		"UNHITCH": G.player.car.tow.unhitch(); G.toast.emit("Unhitched. Brake on, legs down.", false); Sfx.play3d("clank", G.player.global_position, -4)
		"HITCH UP":
			var v := van_near(); var c: RigidBody3D = G.player.car; c.linear_velocity = Vector3.ZERO; await G.hud.fade(1); if is_instance_valid(v) and is_instance_valid(c): v.hitch(c); if not v.has_meta("mine"): v.set_meta("mine", true); G.data.stats.stolen += 1; G.crime(.3 if randf() < .5 else 0.0, c.global_position)
			Sfx.play3d("clank", G.player.global_position, -2); await get_tree().create_timer(.35).timeout; G.hud.fade(0); G.toast.emit("Hitched up. Wide turns, long braking, and nothing over 60.", false)
		"GIVE LIFT": pick_up()
		"BAR": menu()
		"DANCE": G.player.emote = "dance"; G.hud.sub(["Get in!", "Look at them moves!", "Eee, he's keen."][randi() % 3])
func menu() -> void:
	var it := [{"t": "PINT OF BITTER", "s": "£4   +20 health, wobbly", "f": func(): drink(4)}, {"t": "MUG OF TEA", "s": "£1   +20 health", "f": func(): G.missions.eat(1, 20)}, {"t": "PIE AND PEAS", "s": "£6   +80 health", "f": func(): G.missions.eat(6, 80)}, {"t": "ROUND FOR THE HOUSE", "s": "£60", "f": func(): round_()}]
	if G.missions.act.is_empty(): it.append({"t": "CARAVAN CLUB", "s": "Tow one to Shay Lane, £2,600", "f": func(): G.hud.close_menu(); delivery()})
	G.hud.menu("BEER TENT", "Campers, locals and strays. Shoes optional, trousers not.", it)
func drink(n: int) -> void:
	if G.garage.buy(n): G.player.hp = minf(100, G.player.hp + 20); G.player.drunk = minf(G.player.drunk + 35.0, 120.0); Sfx.ui("cash"); G.hud.sub(["Cheers!", "That's a proper pint.", "Same again?", "You're not driving, are you?"][mini(int(G.player.drunk / 36.0), 3)])
func round_() -> void:
	if not G.garage.buy(60): return
	G.hud.close_menu(); G.toast.emit("The whole bar cheers", true); for p in bar: if is_instance_valid(p) and p.state == "shop": var old: String = p.pose; p.pose = "handsup"; get_tree().create_timer(randf_range(1.8, 3.0)).timeout.connect(func(): if is_instance_valid(p): p.pose = old)
	for i in 4: Sfx.play3d(["shout", "scream"][i % 2], bmid + Vector3(randf_range(-3, 3), 1, randf_range(-3, 3)), -9)
func delivery() -> void:
	G.missions.start_side({"n": "CARAVAN CLUB", "side": true, "pay": 2600, "steps": [{"t": "tow", "at": Vector3(676, 0, -686), "txt": "Hitch a car to any caravan on the park"}, {"t": "goto", "at": G.missions.m(480, 2405), "car": true, "slow": true, "tow": true, "txt": "Tow it through town to Shay Lane"}]})
# ---------------------------------------------------------------- hitchhikers
const STOPS := [[-1089, 56], [-454, 1179], [1091, -18], [409, -408], [187, 314], [-1003, -762], [-558, 795], [-313, 148], [282, -27], [-222, 594]]
const TO := [["Market Place", 12, 16], ["the holiday park", 607, -684], ["Shay Lane", -891, 857], ["Spade Mill Reservoir", 1067, -15], ["Berry Lane", -330, -178], ["Forty Acre Lane", 925, -1083]]
const NAMES := {"m1": ["Danny", "Lewis", "Tom"], "f1": ["Jess", "Megan", "Abi"], "m2": ["Big Ron", "Alan"], "f2": ["Maureen", "Pat"], "m3": ["Marcus", "Femi"]}
const CHAT := ["Ta for stopping. It's nithering out there.", "I've been stood there since the last Number 1.", "Is this your motor? ...No? Right.", "My mate fell in Alston Reservoir. Twice.", "You drive like my nan. That's not a compliment.", "Mind that sheep!", "You can see Blackpool Tower from up here. If it's not raining. It's raining.", "I once walked up Parlick by accident.", "Radio's better on the other side, like.", "You can drop us anywhere. Preferably alive.", "Best pie in Lancashire? Andertons. Don't argue.", "That's Beacon Fell. Can't normally see it."]
var hk := {}; var rider: Node3D; var rc: RigidBody3D; var rn := ""; var say := 0.0; var used := []
func hikers(p: Vector3) -> void:
	for i in STOPS.size():
		var s := Vector3(STOPS[i][0], p.y, STOPS[i][1]); var d := Vector2(s.x - p.x, s.z - p.z).length()
		if hk.has(i):
			var h = hk[i]; if not is_instance_valid(h): hk.erase(i); continue
			if d > 360 or h.state != "shop": hk.erase(i)
			if d > 360: h.queue_free()
		elif d < 300 and d > 45 and rider == null and not i in used and G.missions.act.is_empty():
			var r := G.nearest_road(s, 3); if r.e < 0: continue
			var n := Vector3(-r.dir.z, 0, r.dir.x); var q: Vector3 = r.pos + n * (G.edges[r.e].w / 2 + 1.0); q.y = G.height(q.x, q.z); var k: String = ["m1", "f1", "m2", "f2", "m3"][randi() % 5]; hk[i] = person(k, q, atan2(n.x, n.z) + .35, "thumb", randi()); hk[i].tag = "hike"
func hiker_near() -> Node3D:
	var c: RigidBody3D = G.player.car; if c == null or rider or c.boat or c.kind in ["bus"] or c.linear_velocity.length() > 2 or not G.missions.act.is_empty(): return null
	for i in hk: if is_instance_valid(hk[i]) and hk[i].state == "shop" and hk[i].global_position.distance_to(c.global_position) < 8: return hk[i]
	return null
func pick_up() -> void:
	var h := hiker_near(); var c: RigidBody3D = G.player.car; if h == null: return
	for i in hk: if hk[i] == h: used.append(i); if used.size() > 6: used.pop_front()
	rider = load("res://scripts/person.gd").new(); rider.kind = h.vn; rider.rate = .05; c.mesh.add_child(rider); rider.dress(hash(h.vn)); for k in ["skin", "shirt", "trou", "shoe", "hair", "style", "seed"]: rider.mi.set_instance_shader_parameter(k, h.mi.get_instance_shader_parameter(k))
	rider.anim = "ride"; var s: Vector3 = c.seat_pos(); rider.position = Vector3(-s.x, s.y, s.z); rider.scale = Vector3.ONE * .96; rider.mi.visibility_range_end = 70; rc = c; rn = NAMES[h.kind][randi() % NAMES[h.kind].size()]; h.queue_free(); Sfx.play3d("door", c.global_position, -4)
	var ks := TO.duplicate(); ks.shuffle(); var to: Array = TO[0]; for k in ks: if Vector2(k[1] - c.global_position.x, k[2] - c.global_position.z).length() > 600: to = k; break
	var g := Vector3(to[1], 0, to[2]); var km: float = Vector2(g.x - c.global_position.x, g.z - c.global_position.z).length() / 1000.0; say = 4.0; G.missions.start_side({"n": "LIFT FOR " + rn.to_upper(), "side": true, "pay": int(70 + km * 110), "steps": [{"t": "goto", "at": g, "car": true, "slow": true, "lift": true, "txt": "Run %s to %s" % [rn, to[0]]}]}); G.hud.sub(CHAT[randi() % 3])
func ride(dt: float) -> void:
	if rider == null: return
	if not is_instance_valid(rider) or not is_instance_valid(rc) or rc.dead: rider = null; G.missions.fail("%s didn't enjoy that" % rn); return
	if not G.missions.ob.get("lift"): # there, or the job's off: out they get
		var P := person(rider.vn, rc.global_position - rc.global_basis.x * (rc.info.W / 2 + .8), rc.global_rotation.y, "", 1); P.dress(hash(rider.vn)); for k in ["skin", "shirt", "trou", "shoe", "hair", "style", "seed"]: P.mi.set_instance_shader_parameter(k, rider.mi.get_instance_shader_parameter(k))
		P.gy = P.floor_y(); P.position.y = P.gy; P.tag = ""; P.rejoin(); rider.queue_free(); rider = null; Sfx.play3d("door", rc.global_position, -4); return
	if G.player.car != rc and rc.global_position.distance_to(G.player.global_position) > 60: G.missions.fail("You left %s in the car" % rn); return
	say -= dt; rider.chat(say > 13.0); if say < 0: say = randf_range(16, 26); G.hud.sub(CHAT[randi() % CHAT.size()])
