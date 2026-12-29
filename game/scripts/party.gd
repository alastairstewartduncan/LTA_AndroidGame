extends Node3D
# Mayhem Lodge, Carbis Avenue: the house party. Walk in, dance, drink, raid the gun room. The house is invented; its shell is baked with the village.
const Ped := preload("res://scripts/ped.gd")
static func parked(q: Array) -> Array: # what the guests came in
	var t := Transform3D(Basis(Vector3.UP, q[3]), Vector3(q[0], q[1], q[2])); var o := []
	for c in [[-10.6, 5.4, 0.0, "hyper"], [-7.4, 5.2, .06, "supercar"], [-4.4, 5.6, -.05, "lm"], [5.2, 5.4, .04, "volt"], [8.0, 5.6, -.04, "muscle"], [10.9, 5.2, .02, "coupe"]]: var p := t * Vector3(c[0], 0, c[1]); o.append([p.x, p.y, p.z, q[3] + PI + c[2], c[3]])
	return o
var X := Transform3D(); var o := Vector3.ZERO; var sts := {}; var mats := {}; var lamps: Array = []; var beams: Array = []; var crowd: Array = []; var mus := AudioStreamPlayer3D.new(); var ball: Node3D; var t := 0.0; var tk := 0.0; var trk := 1; var floor_m: ShaderMaterial; var fire: OmniLight3D; var chairs: Array = []; var stools: Array = []
const DANCE := Vector2(-2.4, -5.6); const FL := .13
func loc(a: float, h: float, b: float) -> Vector3: return X * Vector3(a, h, b)
func _ready() -> void:
	name = "party"; var q: Array = G.world.gwd.marks.party; o = Vector3(q[0], q[1], q[2]); X = Transform3D(Basis(Vector3.UP, q[3]), o); textures(); lounge(); bar(); armoury(); garden(); build(); lights(); add_child(mus); mus.unit_size = 6.5; mus.max_distance = 120; mus.position = loc(-6.4, 1.4, -5.6); mus.attenuation_filter_cutoff_hz = 2600
# ---------------------------------------------------------------- building
func textures() -> void:
	var im: Array = load("res://data/alb.res").get_meta("imgs"); var L := {"wood": 13, "brick": 7, "stone": 1, "plain": -1, "room": -1}
	for k in ["wood", "brick", "stone", "plain", "room", "glow", "out"]:
		var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.roughness = .55 if k == "wood" else .85; m.cull_mode = BaseMaterial3D.CULL_DISABLED
		if L.get(k, -1) >= 0: m.albedo_texture = ImageTexture.create_from_image(im[L[k]]); m.uv1_triplanar = true; m.uv1_scale = Vector3.ONE * (.5 if k != "brick" else .74); m.uv1_world_triplanar = true
		if k != "out": m.disable_ambient_light = true
		else: m.vertex_color_is_srgb = true
		if k == "glow": m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mats[k] = m
func quad(k: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	if not sts.has(k): sts[k] = SurfaceTool.new(); sts[k].begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := (c - a).cross(b - a).normalized(); for v in [a, b, c, a, c, d]: sts[k].set_color(col); sts[k].set_normal(n); sts[k].add_vertex(X * v)
func box(k: String, p: Vector3, s: Vector3, col: Color, ry := 0.0, rx := 0.0) -> void:
	var B := Basis(Vector3.UP, ry) * Basis(Vector3.RIGHT, rx); var v := []; for i in 8: v.append(p + B * (Vector3((i & 1) - .5, ((i >> 1) & 1) - .5, ((i >> 2) & 1) - .5) * s))
	for f in [[0, 1, 3, 2], [5, 4, 6, 7], [4, 0, 2, 6], [1, 5, 7, 3], [2, 3, 7, 6], [4, 5, 1, 0]]: quad(k, v[f[0]], v[f[1]], v[f[2]], v[f[3]], col)
func cyl(k: String, p: Vector3, r: float, h: float, col: Color, n := 12) -> void:
	for i in n:
		var a := TAU * i / n; var b := TAU * (i + 1) / n; var A := p + Vector3(cos(a) * r, 0, sin(a) * r); var C := p + Vector3(cos(b) * r, 0, sin(b) * r); var U := Vector3(0, h, 0); quad(k, A, C, C + U, A + U, col); quad(k, A + U, C + U, p + U, p + U, col.lightened(.06))
func build() -> void:
	var body := StaticBody3D.new(); add_child(body)
	for k in sts:
		var st: SurfaceTool = sts[k]; var base: String = k.get_slice("_", 0); st.generate_normals() if base == "x" else null; var m := MeshInstance3D.new(); m.mesh = st.commit(); m.material_override = mats[base]; m.visibility_range_end = 220 if base == "out" else 75; add_child(m)
		if not k.ends_with("_soft") and base != "glow": var sh := CollisionShape3D.new(); var cp := ConcavePolygonShape3D.new(); cp.backface_collision = true; cp.set_faces(m.mesh.get_faces()); sh.shape = cp; body.add_child(sh)
	sts.clear()
func label(tx: String, p: Vector3, ry: float, px: float, c: Color, far := 30.0) -> void: var l := Label3D.new(); l.text = tx; l.font_size = 72; l.pixel_size = px / 72.0; l.modulate = c; l.outline_size = 0; l.double_sided = false; l.visibility_range_end = far; l.transform = X * Transform3D(Basis(Vector3.UP, ry), p); add_child(l)
func lounge() -> void:
	var dk := Color(.10, .10, .13); var pk := Color(.30, .07, .20); var W := 7.27; var D := 10.77; var H := 2.70
	box("wood", Vector3(0, FL - .20, -D / 2 - .12), Vector3(W * 2, .40, D - .1), Color(.62, .46, .34)); quad("plain_soft", Vector3(-W, H, -D), Vector3(W, H, -D), Vector3(W, H, -.23), Vector3(-W, H, -.23), Color(.16, .16, .19))
	# walls inside the brick, with the front door and the garden doors left open
	for q in [[-W, -1.0, -.23, dk], [1.0, W, -.23, dk], [-W, -6.2, -D, dk], [-1.2, W, -D, dk]]: box("room", Vector3((q[0] + q[1]) / 2, H / 2, q[2]), Vector3(q[1] - q[0], H, .06), q[3])
	box("room", Vector3(0, 2.55, -.23), Vector3(2, .32, .06), dk); box("room", Vector3(-3.7, 2.58, -D), Vector3(5, .26, .06), dk); for s in [-1, 1]: box("room", Vector3(s * W, H / 2, -D / 2), Vector3(.06, H, D - .3), pk if s < 0 else Color(.20, .22, .26))
	for q in [[-1.0, -.11, 2.4], [1.0, -.11, 2.4], [-6.2, -10.89, 2.45], [-1.2, -10.89, 2.45]]: box("plain", Vector3(q[0], q[2] / 2, q[1]), Vector3(.08, q[2], .30), Color(.86, .86, .84))
	box("plain", Vector3(0, 2.42, -.11), Vector3(2.1, .06, .3), Color(.86, .86, .84)); box("plain", Vector3(-3.7, 2.47, -10.89), Vector3(5.1, .06, .3), Color(.86, .86, .84)); box("wood", Vector3(-1.45, 1.24, .42), Vector3(.05, 2.2, .92), Color(.10, .22, .34), .25)
	for i in 3: box("plain", Vector3(-6.6 - i * .10, 1.27, -11.15), Vector3(.05, 2.3, .8), Color(.12, .12, .13)) # folded-back garden doors
	# the dance floor, lit from underneath
	var pm := PlaneMesh.new(); pm.size = Vector2(5.0, 4.2); floor_m = ShaderMaterial.new(); var sh := Shader.new(); sh.code = "shader_type spatial; render_mode unshaded; uniform float t; float h(vec2 p){ return fract(sin(dot(p, vec2(12.7, 31.1))) * 4375.5); } void fragment(){ vec2 g = UV * vec2(10.0, 8.4); vec2 i = floor(g), f = fract(g); float k = floor(t * 1.93); float a = h(i + k * 7.3); vec3 c = 0.55 + 0.45 * cos(6.283 * (a + vec3(0.0, 0.33, 0.67))); float on = step(0.45, h(i * 1.7 + k * 3.1)); float e = smoothstep(0.0, 0.06, f.x) * smoothstep(1.0, 0.94, f.x) * smoothstep(0.0, 0.06, f.y) * smoothstep(1.0, 0.94, f.y); ALBEDO = c * c * mix(0.10, 0.95, on * (1.0 - 0.5 * fract(t * 1.93))) * e + vec3(0.01); }"; floor_m.shader = sh
	var fm := MeshInstance3D.new(); fm.mesh = pm; fm.material_override = floor_m; fm.transform = X * Transform3D(Basis(), Vector3(DANCE.x, FL + .018, DANCE.y)); fm.visibility_range_end = 60; add_child(fm)
	# decks and speaker stacks against the left-hand wall
	box("room", Vector3(-6.15, .55 + FL, -5.6), Vector3(.62, 1.05, 2.4), Color(.03, .03, .035)); for s in [-1, 1]: cyl("plain", Vector3(-6.15, 1.08 + FL, -5.6 + s * .72), .22, .05, Color(.06, .06, .07), 18); cyl("plain", Vector3(-6.15, 1.13 + FL, -5.6 + s * .72), .06, .015, Color(.75, .10, .12))
	box("plain", Vector3(-6.15, 1.12 + FL, -5.6), Vector3(.40, .10, .46), Color(.10, .10, .11)); for i in 8: box("glow", Vector3(-5.83, .30 + FL + (i * 5 % 7) * .03, -6.6 + i * .285), Vector3(.012, .16 + .09 * (i * 3 % 5), .17), Color.from_hsv(i / 8.0, .85, 1.6))
	for s in [-1, 1]:
		var z: float = -5.6 + s * 2.35; box("room", Vector3(-6.55, .98, z), Vector3(.85, 1.7, .9), Color(.025, .025, .028)); for j in 2: disc(Vector3(-6.11, .60 + j * .78, z), .33 - j * .06, Color(.09, .09, .10)); disc(Vector3(-6.10, .60 + j * .78, z), .13, Color(.02, .02, .02))
	# sofas in the front corner, a low table and pizza
	for q in [[-5.4, -.75, 0.0, 3.2], [-6.75, -2.15, PI / 2, 2.0]]:
		var B := Basis(Vector3.UP, q[2]); var c := Vector3(q[0], 0, q[1]); box("room", c + Vector3(0, .32, 0), Vector3(q[3], .40, .86), Color(.36, .05, .09), q[2]); box("room", c + B * Vector3(0, .70, .34) if q[2] == 0.0 else c + Vector3(-.34, .70, 0), Vector3(q[3], .62, .20), Color(.32, .04, .08), q[2])
		for i in 3 if q[2] == 0.0 else 2: chairs.append([c + B * Vector3((i - (1.0 if q[2] == 0.0 else .5)) * .95, 0, -.06), PI if q[2] == 0.0 else PI / 2])
	box("wood", Vector3(-5.0, .42, -2.3), Vector3(1.3, .06, .7), Color(.30, .20, .14)); for s in [-.55, .55]: box("wood", Vector3(-5.0 + s, .27, -2.3), Vector3(.06, .30, .6), Color(.2, .14, .1))
	for i in 5: cyl("plain_soft", Vector3(-5.45 + i * .22, .45, -2.15 - (i % 2) * .22), .035, .12, [Color(.75, .1, .08), Color(.1, .3, .6), Color(.8, .6, .1)][i % 3], 8)
	box("plain_soft", Vector3(-4.7, .47, -2.35), Vector3(.40, .04, .40), Color(.62, .48, .32), .3)
	# balloons on the ceiling, neon and flags
	var bm := SphereMesh.new(); bm.radius = .16; bm.height = .38; bm.radial_segments = 12; bm.rings = 7
	for i in 26: var m := MeshInstance3D.new(); m.mesh = bm; var c := StandardMaterial3D.new(); c.albedo_color = Color.from_hsv(fmod(i * .381, 1.0), .75, .8); c.roughness = .25; m.material_override = c; m.position = loc(-6.6 + fmod(i * 2.63, 9.0), 2.50 - .05 * (i % 3), -10.2 + fmod(i * 3.77, 9.6)); m.visibility_range_end = 45; add_child(m)
	label("MAYHEM", Vector3(-7.20, 2.05, -5.6), PI / 2, .62, Color(2.2, .35, 1.6), 45); label("GUNS THIS WAY  >", Vector3(2.66, 2.38, -5.5), -PI / 2, .22, Color(2.0, .5, .2))
func disc(p: Vector3, r: float, c: Color) -> void: for i in 16: var a := TAU * i / 16; var b := TAU * (i + 1) / 16; quad("plain_soft", p, p + Vector3(0, sin(a) * r, cos(a) * r), p + Vector3(0, sin(b) * r, cos(b) * r), p, c)
func bar() -> void:
	box("room", Vector3(4.95, 1.35, -4.42), Vector3(4.6, 2.7, .12), Color(.15, .16, .19)) # wall between bar and gun room
	box("wood", Vector3(3.15, .60, -2.2), Vector3(.60, 1.0, 3.2), Color(.26, .17, .12)); box("plain", Vector3(3.10, 1.13, -2.2), Vector3(.80, .06, 3.4), Color(.72, .72, .74)); box("wood", Vector3(6.90, .60, -2.3), Vector3(.60, 1.0, 3.9), Color(.24, .16, .12)); box("plain", Vector3(6.90, 1.12, -2.3), Vector3(.66, .05, 3.9), Color(.70, .70, .72))
	for h in [1.55, 1.98]: box("wood", Vector3(7.08, h, -2.3), Vector3(.28, .035, 3.6), Color(.34, .22, .15))
	var bc := [Color(.10, .34, .12), Color(.55, .28, .06), Color(.75, .74, .68), Color(.42, .05, .07), Color(.10, .20, .45), Color(.70, .52, .10)]
	for h in [1.57, 2.0]: for i in 17: cyl("plain_soft", Vector3(7.06, h, -3.95 + i * .205), .036, .19 + .03 * (i % 3), bc[(i * 5 + int(h * 3)) % 6], 7); cyl("plain_soft", Vector3(7.06, h + .19 + .03 * (i % 3), -3.95 + i * .205), .013, .07, bc[(i * 5 + int(h * 3)) % 6].darkened(.3), 6)
	for i in 14: cyl("plain_soft", Vector3(3.0 + (i % 3) * .10, 1.16, -3.6 + i * .21), .036, .13, [Color(.78, .08, .07), Color(.85, .85, .83), Color(.78, .08, .07)][i % 3], 8)
	box("glow", Vector3(2.83, .16, -2.2), Vector3(.02, .03, 3.2), Color(.3, 1.4, 1.8)); for i in 4: var z := -3.5 + i * .86; cyl("plain", Vector3(2.35, .80, z), .19, .05, Color(.60, .06, .08)); cyl("plain", Vector3(2.35, FL, z), .03, .68, Color(.5, .5, .52), 8); cyl("plain", Vector3(2.35, FL, z), .20, .02, Color(.4, .4, .42)); stools.append(z)
func gun(w: String, a: float, h: float, b: float, ry: float, tilt := 0.0) -> void:
	var m := MeshInstance3D.new(); m.mesh = load("res://scripts/person.gd").gun_mesh(w); m.transform = X * Transform3D(Basis(Vector3.UP, ry) * Basis(Vector3.RIGHT, tilt), Vector3(a, h, b)); m.scale = Vector3.ONE * 1.12; m.visibility_range_end = 40; add_child(m)
func armoury() -> void:
	var st := Color(.30, .33, .36); box("room", Vector3(2.76, 1.35, -5.62), Vector3(.14, 2.7, 2.36), Color(.13, .13, .16)); box("room", Vector3(2.76, 1.35, -9.44), Vector3(.14, 2.7, 2.68), Color(.13, .13, .16)); box("room", Vector3(2.76, 2.45, -7.45), Vector3(.14, .5, 1.4), Color(.13, .13, .16)) # doorway
	for q in [[Vector3(5.0, 1.45, -10.70), Vector3(4.3, 2.1, .05)], [Vector3(7.21, 1.45, -7.6), Vector3(.05, 2.1, 5.9)]]: box("plain", q[0], q[1], st)
	for i in 9: box("plain_soft", Vector3(5.0, .55 + i * .235, -10.665), Vector3(4.3, .012, .012), st.darkened(.5))
	for i in 9: box("plain_soft", Vector3(7.175, .55 + i * .235, -7.6), Vector3(.012, .012, 5.9), st.darkened(.5))
	var big := ["rifle", "lmg", "sniper", "autoshot", "shotgun", "rpg", "minigun", "smg"]; var i := 0 # long guns on the right-hand wall, two of everything
	for h in [2.12, 1.68, 1.24]: for j in 4: gun(big[i % 8], 7.10, h, -9.6 + j * 1.35, 0); i += 1
	i = 0; for h in [2.12, 1.74, 1.36, .98]: for j in 4: gun(["pistol", "revolver", "mpistol", "smg", "shotgun", "rifle", "autoshot", "sniper"][(i + int(i / 4.0)) % 8], 3.6 + j * .95, h, -10.60, PI / 2); i += 1
	# the table in the middle, crates and ammunition boxes
	box("wood", Vector3(4.9, .88, -7.5), Vector3(1.1, .06, 2.4), Color(.34, .24, .17)); for s in [-1, 1]: for z in [-1.05, 1.05]: box("wood", Vector3(4.9 + s * .45, .50, -7.5 + z), Vector3(.08, .74, .08), Color(.24, .17, .12))
	for j in 5: var m := MeshInstance3D.new(); m.mesh = load("res://scripts/person.gd").gun_mesh(["minigun", "rpg", "lmg", "sniper", "rifle"][j]); m.transform = X * Transform3D(Basis(Vector3.UP, PI / 2 + .1 * (j % 2)) * Basis(Vector3.BACK, PI / 2), Vector3(5.1, .95, -8.45 + j * .48)); m.visibility_range_end = 40; add_child(m)
	for q in [[3.4, -9.9, .0], [3.4, -9.2, .1], [6.5, -5.0, .0], [5.7, -4.95, -.1]]: box("wood", Vector3(q[0], .36, q[1]), Vector3(.62, .46, .58), Color(.28, .32, .18), q[2]); box("plain_soft", Vector3(q[0], .36, q[1]), Vector3(.64, .06, .60), Color(.08, .08, .08), q[2])
	for j in 6: box("plain_soft", Vector3(4.55 + (j % 2) * .16, .96, -8.4 + j * .36), Vector3(.12, .10, .22), Color(.20, .24, .12) if j % 3 else Color(.55, .42, .10), j * .4)
	label("HELP YOURSELF", Vector3(5.0, 2.52, -10.66), 0, .22, Color(2.0, .9, .3)); box("glow", Vector3(5.0, 2.66, -7.6), Vector3(.16, .03, 3.6), Color(1.6, 1.65, 1.7))
func garden() -> void:
	# raised pool, decking, loungers, tub, barbecue, strings of bulbs
	var P := Vector3(3.6, 0, -23.0); box("wood", P + Vector3(0, .24, 0), Vector3(12.4, .46, 7.0), Color(.55, .42, .32)) if false else null
	for q in [[0.0, 3.15, 11.0, .7], [0.0, -3.15, 11.0, .7], [5.15, 0.0, .7, 5.6], [-5.15, 0.0, .7, 5.6]]: box("out", P + Vector3(q[0], .22, q[1]), Vector3(q[2], .50, q[3]), Color(.62, .60, .56))
	box("out", P + Vector3(0, .02, 0), Vector3(9.6, .06, 5.6), Color(.05, .38, .48)); var wm := StandardMaterial3D.new(); wm.albedo_color = Color(.08, .55, .68, .72); wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; wm.roughness = .04; wm.metallic = .2; wm.emission_enabled = true; wm.emission = Color(.02, .20, .26); var w := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(9.6, 5.6); w.mesh = pm; w.material_override = wm; w.transform = X * Transform3D(Basis(), P + Vector3(0, .36, 0)); w.visibility_range_end = 160; add_child(w)
	for i in 4: var c := Vector3(-.6 + i * 2.5, 0, -18.4); box("out", c + Vector3(0, .30, 0), Vector3(.66, .08, 1.3), Color(.82, .80, .74)); box("out", c + Vector3(0, .56, -.86), Vector3(.66, .08, .72), Color(.82, .80, .74), 0, .85); for s in [-.26, .26]: box("out", c + Vector3(s, .13, .4), Vector3(.05, .28, .05), Color(.5, .4, .3)); box("out", c + Vector3(s, .13, -.4), Vector3(.05, .28, .05), Color(.5, .4, .3))
	cyl("out", Vector3(-8.4, 0, -17.6), 1.25, .85, Color(.36, .24, .16), 20); cyl("glow", Vector3(-8.4, .80, -17.6), 1.08, .06, Color(.10, .75, .95), 20)
	box("out", Vector3(8.8, .48, -13.0), Vector3(1.3, .9, .62), Color(.07, .07, .075)); box("out", Vector3(8.8, .96, -13.0), Vector3(1.2, .05, .52), Color(.16, .15, .15)); for i in 6: box("out_soft", Vector3(8.35 + i * .18, 1.0, -13.0 + .08 * (i % 2)), Vector3(.13, .035, .07), Color(.34, .13, .06))
	for q in [[-6.0, -13.9], [-1.6, -15.2]]: cyl("out", Vector3(q[0], .68, q[1]), .55, .05, Color(.80, .80, .78), 18); cyl("out", Vector3(q[0], 0, q[1]), .05, .68, Color(.4, .4, .42), 8); for i in 5: cyl("out_soft", Vector3(q[0] + cos(i * 1.3) * .3, .73, q[1] + sin(i * 1.3) * .3), .035, .13, Color(.78, .08, .07) if i % 2 else Color(.88, .88, .85), 7)
	var pit := Vector3(-8.2, 0, -24.5); for i in 10: var a := TAU * i / 10; box("out", pit + Vector3(cos(a) * .75, .16, sin(a) * .75), Vector3(.32, .32, .44), Color(.36, .35, .33), -a)
	for i in 4: var a := TAU * i / 4 + .5; box("out", pit + Vector3(cos(a) * 2.2, .23, sin(a) * 2.2), Vector3(.40, .46, 1.5), Color(.32, .21, .13), -a); chairs.append([pit + Vector3(cos(a) * 2.15, -FL, sin(a) * 2.15), atan2(cos(a), sin(a))])
	for i in 4: box("out_soft", pit + Vector3(0, .18, 0), Vector3(.12, .12, 1.0), Color(.12, .07, .04), i * .8)
	for q in [[-12.6, -20.5], [0.0, -20.6], [12.6, -20.5]]: box("out", Vector3(q[0], 1.55, q[1]), Vector3(.10, 3.1, .10), Color(.25, .17, .11))
	for q in [[Vector3(-7.4, 4.9, -11.3), Vector3(-12.6, 3.05, -20.5)], [Vector3(0, 4.9, -11.3), Vector3(0, 3.05, -20.6)], [Vector3(7.4, 4.9, -11.3), Vector3(12.6, 3.05, -20.5)], [Vector3(-12.6, 3.05, -20.5), Vector3(0, 3.05, -20.6)], [Vector3(0, 3.05, -20.6), Vector3(12.6, 3.05, -20.5)]]:
		var pr: Vector3 = q[0]; for i in range(1, 19): var f := i / 18.0; var p: Vector3 = q[0].lerp(q[1], f) - Vector3.UP * sin(f * PI) * .75; quad("out_soft", pr, p, p + Vector3(0, .015, 0), pr + Vector3(0, .015, 0), Color(.05, .05, .05)); box("glow_far", p - Vector3(0, .06, 0), Vector3(.075, .10, .075), [Color(2.2, 1.5, .6), Color(2.0, .5, .4), Color(.5, 1.6, .7), Color(.5, .9, 2.2)][i % 4]); pr = p
	for s in [-1, 1]: box("out", Vector3(s * 7.0, .62, -11.5), Vector3(.62, 1.2, .55), Color(.03, .03, .035))
func lights() -> void:
	for q in [[-5.2, 2.3, -3.0, Color(1, .15, .55), 6.0, 3.4], [-.4, 2.3, -3.0, Color(.15, .45, 1), 6.0, 3.4], [-5.0, 2.3, -8.6, Color(.55, .2, 1), 6.0, 3.2], [.6, 2.3, -8.4, Color(.1, 1, .6), 6.0, 2.8], [5.0, 2.35, -2.2, Color(1, .74, .46), 5.0, 2.0], [5.0, 2.45, -7.6, Color(.92, .96, 1), 6.0, 2.8], [0.0, 2.9, 2.6, Color(1, .5, .75), 7.0, 1.6], [-3.0, 3.2, -14.5, Color(1, .72, .42), 10.0, 1.8], [4.0, 2.6, -21.0, Color(.3, .85, 1), 10.0, 1.5]]:
		var l := OmniLight3D.new(); l.light_color = q[3]; l.omni_range = q[4]; l.light_energy = q[5]; l.set_meta("e", q[5]); l.light_specular = .35; l.omni_attenuation = 1.0; l.visible = false; add_child(l); l.position = loc(q[0], q[1], q[2]); lamps.append(l)
	fire = OmniLight3D.new(); fire.light_color = Color(1, .55, .2); fire.omni_range = 8; fire.visible = false; add_child(fire); fire.position = loc(-8.2, .8, -24.5); lamps.append(fire); fire.set_meta("e", 2.4)
	ball = Node3D.new(); add_child(ball); ball.position = loc(DANCE.x, 2.42, DANCE.y); var sm := SphereMesh.new(); sm.radius = .20; sm.height = .40; sm.radial_segments = 14; sm.rings = 9; var bm := StandardMaterial3D.new(); bm.albedo_color = Color(.8, .82, .86); bm.metallic = 1.0; bm.roughness = .12; sm.material = bm; var mi := MeshInstance3D.new(); mi.mesh = sm; mi.visibility_range_end = 50; ball.add_child(mi)
	var sh := Shader.new(); sh.code = "shader_type spatial; render_mode unshaded, blend_add, cull_disabled, depth_draw_never; uniform vec3 c; void fragment(){ ALBEDO = c; ALPHA = 0.16 * pow(1.0 - UV.y * 1.02, 1.5); }"
	for i in 8:
		var m := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = .02; cm.bottom_radius = .34; cm.height = 3.1; cm.radial_segments = 10; cm.rings = 1; cm.cap_top = false; cm.cap_bottom = false; m.mesh = cm; var mt := ShaderMaterial.new(); mt.shader = sh; var c := Color.from_hsv(i / 8.0, .85, 1); mt.set_shader_parameter("c", Vector3(c.r, c.g, c.b)); m.material_override = mt; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.visibility_range_end = 40; add_child(m); beams.append(m)
# ---------------------------------------------------------------- the guests
func inside(p: Vector3) -> bool: var q := X.affine_inverse() * p; return absf(q.x) < 7.4 and q.z < -.1 and q.z > -10.9 and q.y > -.5 and q.y < 2.7
func person(k: String, p: Vector3, ry: float, pose: String, sd: int, dy := 0.0) -> Node3D:
	var P := Ped.new(); P.kind = k; G.main.add_child(P); P.dress(sd); P.global_position = X * p; P.gy = P.global_position.y; P.state = "shop"; P.tag = "party"; P.pose = pose; P.sit_y = dy; P.rotation.y = ry + X.basis.get_euler().y; crowd.append(P); return P
func fill() -> void:
	var ks := ["f1", "m1", "f1", "m3", "m1", "f2", "f1", "m2"]; var i := 0
	for q in [[-3.9, -4.4], [-2.6, -4.2], [-1.2, -4.5], [-4.2, -5.6], [-2.9, -5.5], [-1.5, -5.7], [-.5, -5.2], [-3.7, -6.8], [-2.2, -6.9], [-.8, -7.0]]: person(ks[i % 8], Vector3(q[0], FL, q[1]), i * 2.4, "dance", 500 + i * 7).posture = -.05 + i * .0123; i += 1
	person("m3", Vector3(-6.68, FL, -5.6), -PI / 2, "dance", 611).posture = .002; person("f1", Vector3(4.6, FL, -2.4), PI / 2, "serve", 612); person("m1", Vector3(5.8, FL, -3.3), PI, "drink", 613)
	for z in stools.size(): if z != 1: person(ks[(z * 3 + 1) % 8], Vector3(2.35, FL, stools[z]), -PI / 2, "sit", 620 + z, .30)
	for c in chairs: i += 1; if i % 4 != 0: person(ks[i % 8], c[0] + Vector3(0, FL, 0), c[1], "sit", 640 + i).chat(i % 3 == 0)
	for q in [[1.4, -2.0, .8, "chat"], [2.0, -1.4, .8 + PI, "drink"], [1.2, -9.6, 2.2, "chat"], [.5, -10.0, -1.0, "drink"], [3.7, -6.3, -2.2, "chat"], [6.2, -6.2, 2.0, "drink"], [-5.2, -13.2, .4, "drink"], [-6.4, -14.9, 3.0, "chat"], [-1.0, -14.5, 1.0, "chat"], [-2.4, -15.8, -1.6, "drink"], [8.6, -12.2, PI, "serve"], [7.4, -13.4, 1.6, "chat"], [1.9, -.0 + 3.0, .4, "phone"], [-1.7, 3.2, -.6, "chat"], [-2.6, 2.6, 2.2, "drink"], [2.8, -17.2, 0.0, "drink"]]: i += 1; person(ks[(i * 5) % 8], Vector3(q[0], FL if q[1] > -10.9 and q[1] < 0 else .06, q[1]), q[2], q[3], 700 + i)
	for k in 7: var a := TAU * k / 7.0; person(ks[(k * 3) % 8], Vector3(-4.2 + cos(a) * 1.9, .06, -18.0 + sin(a) * 1.4), -a + PI, "dance", 760 + k * 5).posture = -.05 + k * .0161
func empty() -> void:
	for p in crowd: if is_instance_valid(p) and p.state != "down": p.queue_free()
	crowd.clear()
func _process(dt: float) -> void:
	if G.player == null or G.life == null: return
	t += dt; tk -= dt; var p: Vector3 = G.player.global_position; var d := Vector2(p.x - o.x, p.z - o.z).length(); var near_: bool = d < 60 and not G.garage.inside
	if near_:
		var beat := pow(maxf(sin(t * 6.07 * .5), 0), 3.0); ball.rotation.y += dt; floor_m.set_shader_parameter("t", t); var ni: float = G.world.night(); var sec := int(t * .97)
		for i in lamps.size():
			var l: OmniLight3D = lamps[i]; l.visible = d < 55; var e: float = l.get_meta("e")
			if i < 4: l.light_color = Color.from_hsv(fmod(sec * .19 + i * .27, 1.0), .82, 1); l.light_energy = e * (.45 + .9 * beat)
			elif i in [6, 7, 8]: l.light_energy = e * maxf(ni, .12)
			elif l == fire: l.light_energy = e * maxf(ni, .2) * (1.0 + .3 * sin(t * 17.0) * sin(t * 7.3))
		for i in beams.size(): var B := Basis(Vector3.UP, t * (.5 if i % 2 else -.4) + i * .8) * Basis(Vector3.RIGHT, .55 + .35 * sin(t * 1.3 + i)); beams[i].transform = X * Transform3D(B, Vector3(DANCE.x, 2.42, DANCE.y) + B * Vector3(0, -1.55, 0)); beams[i].visible = d < 38
		var ins := inside(p); mus.volume_db = linear_to_db(maxf(G.data.set.music, .001)) + (-1.0 if ins else -9.0); mus.attenuation_filter_db = 0.0 if ins else -24.0
		if not mus.playing and Sfx.made: mus.stream = Sfx.tracks[trk]; mus.play()
	elif mus.playing: mus.stop(); for l in lamps: l.visible = false
	if tk < 0:
		tk = .5
		if d < 55 and crowd.is_empty() and not G.garage.inside: fill()
		elif d > 90 and not crowd.is_empty(): empty()
# ---------------------------------------------------------------- what you can do there
func ctx() -> String:
	if G.player.car: return ""
	var p: Vector3 = G.player.global_position; if p.distance_squared_to(o) > 900 or not inside(p): return ""
	var q := X.affine_inverse() * p
	if q.x > 2.85 and q.z < -4.5: return "TAKE GUNS"
	if q.x > 1.4 and q.x < 2.9 and q.z > -4.2: return "BAR"
	if Vector2(q.x + 5.2, q.z + 5.6).length() < 1.1: return "DJ"
	if absf(q.x - DANCE.x) < 2.5 and absf(q.z - DANCE.y) < 2.1 and G.player.emote == "": return "DANCE"
	return ""
func interact() -> void:
	match ctx():
		"TAKE GUNS": G.missions.arm()
		"DJ": trk = trk % 3 + 1; mus.stream = Sfx.tracks[trk]; mus.play(); G.hud.sub(["Tune!", "This one's for Longridge!", "Go on then, one request."][randi() % 3])
		"DANCE": G.player.emote = "dance"; G.hud.sub(["Get in!", "Look at them moves!", "Make some room!"][randi() % 3])
		"BAR": menu()
func menu() -> void:
	var it := [{"t": "CAN OF LAGER", "s": "Free   +20 health, wobbly", "f": func(): drink()}, {"t": "PIZZA SLICE", "s": "Free   +60 health", "f": func(): G.player.hp = minf(100, G.player.hp + 60); G.hud.close_menu()}, {"t": "CHEERS EVERYONE", "s": "", "f": func(): cheer()}]
	if G.missions.act.is_empty(): it.append({"t": "GATECRASHERS", "s": "Preston lads outside, £4,000", "f": func(): G.hud.close_menu(); crash()}); it.append({"t": "BEER RUN", "s": "Longridge and back, £2,200", "f": func(): G.hud.close_menu(); beer()})
	G.hud.menu("MAYHEM LODGE", "\"It's not my house either, love. Help yourself.\"", it)
func drink() -> void: G.player.hp = minf(100, G.player.hp + 20); G.player.drunk = minf(G.player.drunk + 35.0, 120.0); G.hud.sub(["Cheers!", "Down in one!", "Same again?", "You're not driving, are you?"][mini(int(G.player.drunk / 36.0), 3)])
func cheer() -> void:
	G.hud.close_menu(); G.toast.emit("The whole house cheers", true); for p in crowd: if is_instance_valid(p) and p.state == "shop" and p.pose != "sit": var old: String = p.pose; p.pose = "handsup"; get_tree().create_timer(randf_range(1.8, 3.0)).timeout.connect(func(): if is_instance_valid(p): p.pose = old)
	for i in 4: Sfx.play3d(["shout", "scream"][i % 2], loc(randf_range(-5, 1), 1, randf_range(-8, -3)), -9)
func crash() -> void: G.missions.start_side({"n": "GATECRASHERS", "side": true, "pay": 4000, "steps": [{"t": "kill", "n": 8, "w": ["pistol", "", "smg", "pistol", "shotgun", "", "smg", "rifle"], "at": loc(0, 0, 14), "txt": "See off the lads outside on Carbis Avenue"}, {"t": "lose", "txt": "Lose the law"}]})
func beer() -> void: G.missions.start_side({"n": "BEER RUN", "side": true, "pay": 2200, "steps": [{"t": "goto", "at": Vector3(-330, 0, -178), "car": true, "slow": true, "txt": "Drive to Berry Lane in Longridge for more beer"}, {"t": "race", "pts": [Vector3(-560, 0, 1950), loc(0, 0, 14)], "time": 300, "txt": "Get it back to Carbis Avenue while it's cold", "drop": true}]})
