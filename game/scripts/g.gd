extends Node
# Shared state, map queries, saving.
signal toast(t: String, big: bool)
const HM := 2200.0
const HS := 10.0
var hf: PackedFloat32Array
var hn := 441
var nodes: Array[Vector3] = []
var edges: Array = []          # {n,c,w,u,a,b,p:PackedVector3Array,l}
var adj: Array = []            # node -> [edge idx]
var egrid := {}
var astar := AStar3D.new()
var main: Node3D
var world: Node3D
var player: Node3D
var hud: Control
var traffic: Node
var missions: Node
var garage: Node3D
var life: Node3D
var cars: Dictionary = {}
var people: Dictionary = {}
var clips := {}
var mats := {}
var meshes := {}
var hour := 10.5
var rain := 0.0
var wanted := 0.0              # 0..5
var last_seen := Vector3.ZERO
var seen_t := 0.0
var shots := 0
var data := {
	"money": 750, "hp": 100.0, "armor": 0.0, "weapons": {"fists": 1}, "mission": 0, "owned": [], "stats": {"stolen": 0, "km": 0.0, "kills": 0, "nicked": 0, "floored": 0}, "best": {}, "who": 0, "outfit": 0, "pos2": [-512.0, -262.0], "export": [],
	"set": {"steer": 0, "gfx": 1, "sens": 1.0, "vol": 1.0, "music": 0.6, "invert": false, "hour": 10.5}
}
const FLEET := {
	"supermini": ["Pendle Pixie 1.0", 1800, 62, 1020, 1.0], "hothatch": ["Calder RS-T", 16500, 205, 1350, 1.22], "saloon": ["Bowland Executive", 9200, 135, 1480, 1.05],
	"estate": ["Trough Tourer", 7400, 125, 1540, 1.02], "suv": ["Beacon Crossover", 21000, 150, 1780, 1.02], "fellranger": ["Fellranger 110", 28500, 130, 1950, 1.05],
	"coupe": ["Ribble GT", 46000, 330, 1520, 1.32], "supercar": ["Parlick V10", 185000, 470, 1380, 1.55], "classicmini": ["Goosnargh Mini", 12500, 58, 690, 1.18],
	"roadster": ["Hodder E-Series '64", 72000, 200, 1180, 1.10], "muscle": ["Jeffrey Hill 427", 54000, 345, 1680, 1.08], "van": ["Shay Lane Transporter", 6800, 105, 2050, .95],
	"pickup": ["Alston Hauler", 18500, 140, 2020, 1.0], "police": ["Constabulary Interceptor", 60000, 235, 1650, 1.28], "taxi": ["Longridge Cabs Saloon", 5200, 118, 1500, 1.02], "bus": ["The Number 1 Bus", 32000, 190, 7800, .92]
}
const PAINTS := [Color(.55,.03,.03), Color(.02,.05,.20), Color(.03,.03,.035), Color(.80,.80,.80), Color(.35,.37,.40), Color(.02,.16,.08), Color(.75,.35,.02), Color(.05,.25,.42), Color(.85,.70,.08), Color(.22,.02,.12), Color(.62,.60,.52), Color(.10,.10,.12), Color(.18,.45,.50), Color(.75,.05,.30), Color(.30,.55,.08), Color(.25,.13,.45)]
const WHO := [["DANNY", "m1"], ["SHAZ", "f1"]]
const WEAPONS := {
	"fists": {"n": "Fists", "dmg": 22.0, "rate": .55, "rng": 1.7, "mag": 0, "spread": 0.0, "pel": 1, "price": 0},
	"pistol": {"n": "Pistol", "dmg": 26.0, "rate": .24, "rng": 90.0, "mag": 12, "spread": .012, "pel": 1, "price": 400, "ammo": 60},
	"smg": {"n": "SMG", "dmg": 17.0, "rate": .085, "rng": 75.0, "mag": 30, "spread": .035, "pel": 1, "price": 1500, "ammo": 60},
	"shotgun": {"n": "Shotgun", "dmg": 15.0, "rate": .85, "rng": 32.0, "mag": 6, "spread": .075, "pel": 9, "price": 1100, "ammo": 100},
	"rifle": {"n": "Rifle", "dmg": 34.0, "rate": .11, "rng": 160.0, "mag": 30, "spread": .016, "pel": 1, "price": 3800, "ammo": 120}
}
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_game()
	if not data.set.has("v"): data.set.v = 2; data.set.gfx = mini(int(data.set.gfx), 1)
	if FileAccess.file_exists("user://crumb.txt"): last_run = FileAccess.get_file_as_string("user://crumb.txt")
	crumb("loading")
var last_run := ""
var crumbs: Array = []
func crumb(t: String) -> void: # tiny black box: survives a hard crash, shown on the next start
	crumbs.append("%.1fs %s" % [Time.get_ticks_msec() / 1000.0, t]); if crumbs.size() > 7: crumbs.pop_front()
	var f := FileAccess.open("user://crumb.txt", FileAccess.WRITE)
	if f: f.store_string("\n".join(crumbs)); f.close()
func crashed_last() -> bool: return last_run != "" and not last_run.ends_with("clean")
func exit_info() -> String: # ask Android why the previous run ended
	if not Engine.has_singleton("AndroidRuntime"): return ""
	var act = Engine.get_singleton("AndroidRuntime").getActivity()
	if act == null: return ""
	var am = act.getSystemService("activity")
	if am == null: return ""
	var li = am.getHistoricalProcessExitReasons(act.getPackageName(), 0, 1)
	if li == null or int(li.size()) == 0: return "Android has no exit record"
	var x = li.get(0); var r := int(x.getReason()); var o := "Android: %s, status %s, memory %d MB" % [{1: "closed itself", 2: "killed by signal", 3: "LOW MEMORY", 4: "app crash (Java)", 5: "NATIVE CRASH", 6: "NOT RESPONDING", 9: "too much resource use", 10: "closed by user", 11: "stopped by user"}.get(r, "reason %d" % r), str(x.getStatus()), int(x.getRss()) / 1024]
	var d = x.getDescription(); if d != null: o += "\n" + str(d).left(160)
	if r == 5 or r == 6:
		var st = x.getTraceInputStream()
		if st != null:
			var by = st.readAllBytes()
			if by is PackedByteArray: o += "\n" + trace_words(by)
	return o
func trace_words(by: PackedByteArray) -> String: # readable names out of the crash dump
	var seen := {}; var out: Array = []; var w := PackedByteArray(); var n := mini(by.size(), 400000)
	for i in n:
		var b := by[i]
		if b >= 32 and b < 127: w.append(b); continue
		if w.size() > 7:
			var t := w.get_string_from_ascii()
			if not seen.has(t) and (t.contains("vulkan") or t.contains("mali") or t.contains("abort") or t.contains("SIG") or t.contains("Jolt") or t.contains("Rendering") or t.contains("std::") or t.contains("libgodot")): seen[t] = 1; out.append(t.left(90))
		w.clear()
		if out.size() >= 14: break
	return "\n".join(out)
func jload(p: String) -> Variant: return JSON.parse_string(FileAccess.get_file_as_string(p))
func load_data() -> void:
	hf = FileAccess.get_file_as_bytes("res://data/height.bin").to_float32_array()
	var r: Dictionary = jload("res://data/roads.json")
	for i in r.nodes.size():
		var v = r.nodes[i]; nodes.append(Vector3(v[0], v[1], v[2])); adj.append([]); astar.add_point(i, nodes[i])
	for e in r.edges:
		var p := PackedVector3Array()
		for i in range(0, e.p.size(), 3): p.append(Vector3(e.p[i], e.p[i + 1], e.p[i + 2]))
		var l := 0.0
		for i in p.size() - 1: l += p[i].distance_to(p[i + 1])
		var k := edges.size(); edges.append({"n": e.n, "c": e.c, "w": e.w, "u": e.u, "a": int(e.a), "b": int(e.b), "p": p, "l": l})
		adj[int(e.a)].append(k); adj[int(e.b)].append(k); astar.connect_points(int(e.a), int(e.b))
		for i in p.size() - 1:
			var n := int(p[i].distance_to(p[i + 1]) / 20.0) + 1
			for j in n + 1:
				var q := p[i].lerp(p[i + 1], float(j) / n); var key := Vector2i(floori(q.x / 50.0), floori(q.z / 50.0))
				if not egrid.has(key): egrid[key] = {}
				egrid[key][k] = true
	# streets that lead somewhere (prune cul-de-sacs, keep the through roads that leave town)
	var deg := {}; for i in nodes.size(): deg[i] = adj[i].size()
	for e in edges: e["core"] = e.c != "V"
	var ch := true
	while ch:
		ch = false
		for e in edges:
			if e.core and e.c != "A" and not (e.c == "S" and e.u == 0) and (deg[e.a] <= 1 or deg[e.b] <= 1): e.core = false; deg[e.a] -= 1; deg[e.b] -= 1; ch = true
	cars = jload("res://data/cars.json"); people = jload("res://data/people.json")
	for c in people.clips:
		var d: Dictionary = people.clips[c]; var fr := []
		for f in d.q:
			var a: Array[Quaternion] = []
			for b in 20: a.append(Quaternion(f[b * 4], f[b * 4 + 1], f[b * 4 + 2], f[b * 4 + 3]))
			# to local
			var lo: Array[Quaternion] = []
			for b in 20:
				var pa := int(people.parents[b]); lo.append((a[b] if pa < 0 else a[pa].inverse() * a[b]).normalized())
			fr.append(lo)
		clips[c] = {"f": fr, "hy": d.hy, "dur": d.dur, "speed": d.speed, "loop": d.loop}
	var sm := func(n: String) -> ShaderMaterial:
		var m := ShaderMaterial.new(); m.shader = load("res://shaders/%s.gdshader" % n); return m
	for n in ["town", "water", "leaf", "paint", "trim", "glass", "person", "hills"]: mats[n] = sm.call(n)
	for t in [["alb", "alb"], ["nra", "nra"]]:
		var im: Array[Image] = []; im.assign(load("res://data/%s.res" % t[0]).get_meta("imgs"))
		var ta := Texture2DArray.new(); ta.create_from_images(im); mats.town.set_shader_parameter(t[1], ta)
	mats.leaf.set_shader_parameter("tex", load("res://data/leaf.res"))
	for n in cars.cars: meshes[n] = load("res://data/cars/%s.res" % n)
	for n in cars.wheels: meshes["wheel_" + n] = load("res://data/cars/wheel_%s.res" % n)
	for n in people.people: meshes["p_" + n] = load("res://data/people/%s.res" % n)
func height(x: float, z: float) -> float:
	var fx := clampf((x + HM) / HS, 0, hn - 1.001); var fz := clampf((z + HM) / HS, 0, hn - 1.001); var i := int(fx); var j := int(fz); fx -= i; fz -= j
	return lerpf(lerpf(hf[j * hn + i], hf[j * hn + i + 1], fx), lerpf(hf[(j + 1) * hn + i], hf[(j + 1) * hn + i + 1], fx), fz)
func edges_near(p: Vector3, r := 1) -> Dictionary:
	var o := {}; var k := Vector2i(floori(p.x / 50.0), floori(p.z / 50.0))
	for i in range(-r, r + 1):
		for j in range(-r, r + 1):
			var q := k + Vector2i(i, j)
			if egrid.has(q): o.merge(egrid[q])
	return o
func nearest_road(p: Vector3, r := 1) -> Dictionary: # {e, d, pos, dir, s}
	var best := {"d": 1e9, "e": -1, "pos": p, "dir": Vector3.FORWARD, "s": 0.0}
	for k in edges_near(p, r):
		var e: Dictionary = edges[k]; var s := 0.0
		for i in e.p.size() - 1:
			var a: Vector3 = e.p[i]; var b: Vector3 = e.p[i + 1]; var ab := b - a; ab.y = 0; var l2 := ab.length_squared()
			var t := clampf(((p.x - a.x) * ab.x + (p.z - a.z) * ab.z) / maxf(l2, .001), 0, 1); var q := a.lerp(b, t); var d := Vector2(p.x - q.x, p.z - q.z).length()
			if d < best.d: best = {"d": d, "e": k, "pos": q, "dir": ab.normalized(), "s": s + sqrt(l2) * t}
			s += sqrt(l2)
	return best
func route(a: Vector3, b: Vector3) -> PackedVector3Array:
	var ra := nearest_road(a, 3); var rb := nearest_road(b, 3); var o := PackedVector3Array()
	if ra.e < 0 or rb.e < 0: return o
	var best: PackedInt64Array; var bl := 1e12
	for na in [edges[ra.e].a, edges[ra.e].b]:
		for nb in [edges[rb.e].a, edges[rb.e].b]:
			var ids := astar.get_id_path(na, nb); var l := a.distance_to(nodes[na]) + b.distance_to(nodes[nb])
			for i in ids.size() - 1: l += edge_between(ids[i], ids[i + 1]).l
			if ids.size() > 0 and l < bl: bl = l; best = ids
	o.append(ra.pos)
	if ra.e != rb.e:
		for i in best.size():
			if i < best.size() - 1:
				var e := edge_between(best[i], best[i + 1]); var p: PackedVector3Array = e.p.duplicate()
				if e.a != best[i]: p.reverse()
				o.append_array(p)
			elif best.size() == 1: o.append(nodes[best[0]])
	o.append(rb.pos)
	return o
func edge_between(a: int, b: int) -> Dictionary:
	var r := {"l": 0.0, "p": PackedVector3Array(), "a": a}; var bl := 1e9
	for k in adj[a]:
		var e: Dictionary = edges[k]
		if (e.a == b or e.b == b) and e.l < bl: bl = e.l; r = e
	return r
func edges_name(p: Vector3) -> String: var r := nearest_road(p, 0); return str(edges[r.e].n) if r.e >= 0 else "the tops"
func save_game() -> void:
	var f := FileAccess.open("user://save.json", FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(data))
func load_game() -> void:
	if FileAccess.file_exists("user://save.json"):
		var d = jload("user://save.json")
		if d is Dictionary:
			for k in d:
				if k in ["set", "stats"] and d[k] is Dictionary: data[k].merge(d[k], true)
				elif data.has(k): data[k] = d[k]
func pay(n: int, why := "") -> void:
	data.money = maxi(0, int(data.money) + n)
	if why != "": toast.emit("%s£%d  %s" % ["+" if n >= 0 else "-", absi(n), why], false)
func crime(v: float, at: Vector3) -> void:
	if garage and garage.inside: return
	wanted = clampf(wanted + v, 0, 5); last_seen = at; seen_t = 0.0
func missions_marker(par: Node, at: Vector3, col: Color, r: float) -> Node3D:
	var o := Node3D.new(); par.add_child(o); o.position = Vector3(at.x, height(at.x, at.z), at.z); var c := CylinderMesh.new(); c.top_radius = r; c.bottom_radius = r; c.height = 2.2; c.cap_top = false; c.cap_bottom = false; c.radial_segments = 28; c.rings = 1
	var g := GradientTexture2D.new(); g.fill_from = Vector2(0, 0); g.fill_to = Vector2(0, 1); var gr := Gradient.new(); gr.set_color(0, Color(1, 1, 1, 0)); gr.set_color(1, Color(1, 1, 1, .75)); g.gradient = gr; g.width = 8; g.height = 64
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.albedo_color = Color(col.r * 1.6, col.g * 1.6, col.b * 1.6, .42); m.albedo_texture = g; m.uv1_scale = Vector3(1, 2, 1); var i := MeshInstance3D.new(); i.mesh = c; i.material_override = m; i.position.y = 1.0; i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; i.visibility_range_end = 220; o.add_child(i); return o
