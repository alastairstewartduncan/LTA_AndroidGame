extends Node
# Shared state, map queries, saving.
signal toast(t: String, big: bool)
const HM := 2200.0
const HS := 5.0
var hf: PackedFloat32Array
var hn := 881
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
var camp: Node3D; var party: Node3D; var life: Node3D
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
	"money": 750, "hp": 100.0, "armor": 0.0, "weapons": {"fists": 1, "pistol": 72, "smg": 180, "shotgun": 24}, "mission": 0, "owned": [], "stats": {"stolen": 0, "km": 0.0, "kills": 0, "nicked": 0, "floored": 0}, "best": {}, "who": 0, "outfit": 0, "pos2": [-512.0, -262.0], "export": [],
	"set": {"steer": 0, "gfx": 1, "sens": 1.0, "vol": 1.0, "music": 0.6, "invert": false, "hour": 10.5}
}
const FLEET := {
	"supermini": ["Pendle Pixie 1.0", 1800, 95, 1020, 1.0], "hothatch": ["Calder RS-T", 16500, 340, 1350, 1.22], "saloon": ["Bowland Executive", 9200, 210, 1480, 1.05],
	"estate": ["Trough Tourer", 7400, 200, 1540, 1.02], "suv": ["Beacon Crossover", 21000, 240, 1780, 1.02], "fellranger": ["Fellranger 110", 28500, 215, 1950, 1.05],
	"coupe": ["Ribble GT", 46000, 580, 1520, 1.32], "supercar": ["Parlick V10", 185000, 930, 1380, 1.55], "classicmini": ["Goosnargh Mini", 12500, 112, 690, 1.18],
	"roadster": ["Hodder E-Series '64", 72000, 340, 1180, 1.10], "muscle": ["Jeffrey Hill 427", 54000, 680, 1680, 1.08], "van": ["Shay Lane Transporter", 6800, 155, 2050, .95],
	"pickup": ["Alston Hauler", 18500, 235, 2020, 1.0], "police": ["Constabulary Interceptor", 60000, 520, 1650, 1.28], "taxi": ["Longridge Cabs Saloon", 5200, 185, 1500, 1.02], "bus": ["The Number 1 Bus", 32000, 250, 7800, .92],
	"hyper": ["Pendle W16", 1450000, 1750, 1720, 1.72], "lm": ["Bleasdale LM24", 980000, 1280, 1040, 1.95], "volt": ["Jeffrey Hill E2", 1200000, 2100, 1980, 1.70],
	"lorry": ["Ribble Box Lorry", 34000, 300, 7400, .95], "tractor": ["Whitewell Tractor Unit", 62000, 540, 7600, .98], "semi": ["Curtainside Trailer", 18000, 1, 5400, 1.0],
	"campervan": ["Hodder Surfer", 24000, 155, 2180, .98], "motorhome": ["Bowland Roamer", 46000, 185, 3300, .95], "caravan": ["Fell Wanderer Caravan", 14000, 1, 1250, 1.0], "caravan2": ["Chipping 2 Caravan", 6500, 1, 880, 1.0]
}
const PAINTS := [Color(.55,.03,.03), Color(.02,.05,.20), Color(.03,.03,.035), Color(.80,.80,.80), Color(.35,.37,.40), Color(.02,.16,.08), Color(.75,.35,.02), Color(.05,.25,.42), Color(.85,.70,.08), Color(.22,.02,.12), Color(.62,.60,.52), Color(.10,.10,.12), Color(.18,.45,.50), Color(.75,.05,.30), Color(.30,.55,.08), Color(.25,.13,.45)]
const TOWED := ["caravan", "caravan2", "semi"]
const HGV := ["lorry", "tractor", "bus", "semi"]
const PUSH := {"hyper": 13.5, "lm": 13.0, "volt": 15.5, "supercar": 11.0, "coupe": 9.6, "muscle": 9.6, "police": 9.0, "hothatch": 8.6, "roadster": 8.4}   # hardest shove off the line, m/s2
const BOATS := []
const SAILS := []
var spots := {}                # where you start, and the holiday park
var xi := {}; var xh: PackedFloat32Array; var xg: PackedByteArray; var xf: PackedFloat32Array   # Grimsargh and the road to it: ground kept square by square, and a coarse survey of the country round about
var town_nodes := 0
const GRIM := Rect2(-4200, 1200, 4200, 3400)
func town(x: float, z: float) -> bool: return x >= -1800 and x < 1800 and z >= -1800 and z < 1800
func area(p: Vector3) -> String: return "grim" if p.z > 2050 or (p.z > 1500 and p.x < -900) else "lon"
func water_y(_x: float, _z: float) -> float: return -999.0 # the reservoirs are fenced off
const WHO := [["DANNY", "m1"], ["SHAZ", "f1"]]
const WEAPONS := {
	"fists": {"n": "Fists", "dmg": 22.0, "rate": .55, "rng": 1.7, "mag": 0, "spread": 0.0, "pel": 1, "price": 0},
	"pistol": {"n": "Pistol", "dmg": 26.0, "rate": .24, "rng": 90.0, "mag": 12, "spread": .012, "pel": 1, "price": 400, "ammo": 60},
	"revolver": {"n": "Heavy Revolver", "dmg": 78.0, "rate": .52, "rng": 110.0, "mag": 6, "spread": .008, "pel": 1, "price": 1200, "ammo": 80, "kick": .08},
	"mpistol": {"n": "Machine Pistol", "dmg": 15.0, "rate": .055, "rng": 55.0, "mag": 32, "spread": .05, "pel": 1, "price": 1300, "ammo": 60, "snd": "smg"},
	"smg": {"n": "SMG", "dmg": 17.0, "rate": .085, "rng": 75.0, "mag": 30, "spread": .035, "pel": 1, "price": 1500, "ammo": 60},
	"shotgun": {"n": "Shotgun", "dmg": 15.0, "rate": .85, "rng": 32.0, "mag": 6, "spread": .075, "pel": 9, "price": 1100, "ammo": 100, "kick": .09},
	"autoshot": {"n": "Auto Shotgun", "dmg": 12.0, "rate": .26, "rng": 34.0, "mag": 20, "spread": .085, "pel": 8, "price": 5200, "ammo": 180, "kick": .07, "snd": "shotgun"},
	"rifle": {"n": "Assault Rifle", "dmg": 34.0, "rate": .11, "rng": 160.0, "mag": 30, "spread": .016, "pel": 1, "price": 3800, "ammo": 120},
	"lmg": {"n": "Light Machine Gun", "dmg": 38.0, "rate": .085, "rng": 170.0, "mag": 100, "spread": .024, "pel": 1, "price": 8500, "ammo": 300},
	"minigun": {"n": "Minigun", "dmg": 30.0, "rate": .034, "rng": 170.0, "mag": 400, "spread": .030, "pel": 1, "price": 24000, "ammo": 900, "kick": .028},
	"sniper": {"n": "Sniper Rifle", "dmg": 210.0, "rate": 1.15, "rng": 480.0, "mag": 5, "spread": .0004, "pel": 1, "price": 7500, "ammo": 200, "kick": .10},
	"grenade": {"n": "Grenades", "dmg": 0.0, "rate": .9, "rng": 60.0, "mag": 1, "spread": 0.0, "pel": 0, "price": 600, "ammo": 300, "pack": 6, "proj": 1, "reload": .9},
	"rpg": {"n": "Rocket Launcher", "dmg": 0.0, "rate": 1.4, "rng": 300.0, "mag": 1, "spread": 0.0, "pel": 0, "price": 16000, "ammo": 1500, "pack": 4, "proj": 2, "kick": .12, "reload": 1.6}
}
const ONEHAND := ["pistol", "revolver", "mpistol", "grenade"]
const CRATE := {"pistol": 120, "revolver": 60, "mpistol": 320, "smg": 300, "shotgun": 60, "autoshot": 120, "rifle": 300, "lmg": 400, "minigun": 1200, "sniper": 40, "grenade": 12, "rpg": 8}
var cars_f := -1; var cars_l: Array = []; var peds_f := -1; var peds_l: Array = []   # the traffic looks round itself hundreds of times a second: one list a frame, not hundreds
func all_cars() -> Array:
	var f := Engine.get_physics_frames() * 100003 + Engine.get_process_frames(); if f != cars_f: cars_f = f; cars_l = get_tree().get_nodes_in_group("cars")
	return cars_l
func all_peds() -> Array:
	var f := Engine.get_physics_frames() * 100003 + Engine.get_process_frames(); if f != peds_f: peds_f = f; peds_l = get_tree().get_nodes_in_group("peds")
	return peds_l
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
	note()
var beat_s := "not started playing"
func note() -> void:
	var f := FileAccess.open("user://crumb.txt", FileAccess.WRITE)
	if f: f.store_string(beat_s + "\n" + "\n".join(crumbs)); f.close()
func beat() -> void: # every five seconds in play: how long, where, how fast and how full
	if not crumbs.is_empty() and crumbs[-1].ends_with("clean"): return
	beat_s = "Last seen at %ds, %d fps, %d MB + %d MB video, %s, %s" % [Time.get_ticks_msec() / 1000, Engine.get_frames_per_second(), OS.get_static_memory_usage() / 1048576, int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)) / 1048576, "driving " + player.car.kind if player and player.car else "on foot", str(Vector3i(player.global_position)) if player else ""]; note()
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
func add_edge(e: Dictionary, a: int, b: int, p: PackedVector3Array, l: float) -> void:
	var k := edges.size(); edges.append({"n": e.n, "c": e.c, "w": e.w, "u": e.u, "a": a, "b": b, "p": p, "l": l})
	adj[a].append(k); adj[b].append(k); astar.connect_points(a, b)
	for i in p.size() - 1:
		var n := int(p[i].distance_to(p[i + 1]) / 20.0) + 1
		for j in n + 1:
			var q := p[i].lerp(p[i + 1], float(j) / n); var key := Vector2i(floori(q.x / 50.0), floori(q.z / 50.0))
			if not egrid.has(key): egrid[key] = {}
			egrid[key][k] = true
func add_grimsargh() -> void: # the village's own ground and roads, joined to Preston Road where the town stops
	var xc: Array = jload("res://data/gw/cells.json"); for i in xc.size(): xi[Vector2i(int(xc[i][0]), int(xc[i][1]))] = i
	xh = FileAccess.get_file_as_bytes("res://data/gw/height.bin").to_float32_array(); xg = FileAccess.get_file_as_bytes("res://data/gw/ground.bin"); xf = FileAccess.get_file_as_bytes("res://data/gw/far.bin").to_float32_array()
	var r: Dictionary = jload("res://data/gw/roads.json"); var at := []
	for i in r.nodes.size():
		if r.join.has(str(i)): at.append(int(r.join[str(i)])); continue
		var v = r.nodes[i]; at.append(nodes.size()); astar.add_point(nodes.size(), Vector3(v[0], v[1], v[2])); nodes.append(Vector3(v[0], v[1], v[2])); adj.append([])
	for e in r.edges:
		var p := PackedVector3Array(); for i in range(0, e.p.size(), 3): p.append(Vector3(e.p[i], e.p[i + 1], e.p[i + 2]))
		var l := 0.0; for i in p.size() - 1: l += p[i].distance_to(p[i + 1])
		add_edge(e, at[int(e.a)], at[int(e.b)], p, l)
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
		add_edge(e, int(e.a), int(e.b), p, l)
	town_nodes = nodes.size(); add_grimsargh()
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
	for n in ["town", "water", "leaf", "paint", "trim", "wheel", "glass", "person", "hills"]: mats[n] = sm.call(n)
	for t in [["alb", "alb"], ["nra", "nra"]]:
		var im: Array[Image] = []; im.assign(load("res://data/%s.res" % t[0]).get_meta("imgs"))
		var ta := Texture2DArray.new(); ta.create_from_images(im); mats.town.set_shader_parameter(t[1], ta); if t[0] == "alb": mats.hills.set_shader_parameter("alb", ta)
	mats.leaf.set_shader_parameter("tex", load("res://data/trees/veg.res"))
	for n in cars.cars: meshes[n] = load("res://data/cars/%s.res" % n)
	for n in cars.wheels: meshes["wheel_" + n] = load("res://data/cars/wheel_%s.res" % n)
	for n in people.people: meshes["p_" + n] = load("res://data/people/%s.res" % n); meshes["q_" + n] = load("res://data/people/%s_far.res" % n)
	var pa: Array[Image] = []; pa.assign(load("res://data/people/atlas.res").get_meta("imgs")); var pt := Texture2DArray.new(); pt.create_from_images(pa); mats.person.set_shader_parameter("atlas", pt)
func height(x: float, z: float) -> float:
	if z >= 1200.0 and x < 400.0:
		var ck := Vector2i(floori(x / 200.0), floori(z / 200.0)); var xk: int = xi.get(ck, -1)
		if xk >= 0:
			var gx := (x - ck.x * 200.0) / 5.0; var gz := (z - ck.y * 200.0) / 5.0; var a := mini(int(gx), 39); var b := mini(int(gz), 39); gx -= a; gz -= b; var o := xk * 1681 + b * 41 + a
			return lerpf(lerpf(xh[o], xh[o + 1], gx), lerpf(xh[o + 41], xh[o + 42], gx), gz)
		if not town(x, z) and x > -5200.0 and z < 6000.0 and xf.size() > 0:
			var fx2 := (x + 5200.0) / 50.0; var fz2 := (z - 1000.0) / 50.0; var a2 := mini(int(fx2), 111); var b2 := mini(int(fz2), 99); fx2 -= a2; fz2 -= b2; var o2 := b2 * 113 + a2
			return lerpf(lerpf(xf[o2], xf[o2 + 1], fx2), lerpf(xf[o2 + 113], xf[o2 + 114], fx2), fz2)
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
	if ra.e < 0: ra = nearest_road(a, 30)
	if rb.e < 0: rb = nearest_road(b, 30)
	if ra.e < 0 or rb.e < 0: return o
	if ra.e == rb.e: # along the one road
		o = part(ra, edges[ra.e].b) if ra.s < rb.s else part(ra, edges[ra.e].a); var q := PackedVector3Array(); var far := absf(ra.s - rb.s); var run := 0.0
		for i in o.size():
			if i > 0: run += Vector2(o[i].x - o[i - 1].x, o[i].z - o[i - 1].z).length()
			if run >= far: break
			q.append(o[i])
		q.append(rb.pos); return q
	var best: PackedInt64Array; var bl := 1e12
	for na in [edges[ra.e].a, edges[ra.e].b]:
		for nb in [edges[rb.e].a, edges[rb.e].b]:
			var ids := astar.get_id_path(na, nb); var l: float = (ra.s if na == edges[ra.e].a else edges[ra.e].l - ra.s) + (rb.s if nb == edges[rb.e].a else edges[rb.e].l - rb.s)
			for i in ids.size() - 1: l += edge_between(ids[i], ids[i + 1]).l
			if ids.size() > 0 and l < bl: bl = l; best = ids
	if best.is_empty(): o.append(ra.pos); o.append(rb.pos); return o
	o = part(ra, best[0])
	for i in best.size() - 1:
		var e := edge_between(best[i], best[i + 1]); var p: PackedVector3Array = e.p.duplicate()
		if e.a != best[i]: p.reverse()
		o.append_array(p)
	var tail := part(rb, best[best.size() - 1]); tail.reverse(); o.append_array(tail)
	return o
func part(r: Dictionary, node: int) -> PackedVector3Array: # from a spot on a road to one of that road's ends, keeping to the road
	var e: Dictionary = edges[r.e]; var o := PackedVector3Array([r.pos]); var s := 0.0; var keep := PackedVector3Array()
	for i in e.p.size():
		if i > 0: s += Vector2(e.p[i].x - e.p[i - 1].x, e.p[i].z - e.p[i - 1].z).length()
		if (s > r.s + .3) if node == e.b else (s < r.s - .3): keep.append(e.p[i])
	if node != e.b: keep.reverse()
	o.append_array(keep); return o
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
	if data.weapons.size() < 2: data.weapons = {"fists": 1, "pistol": 72, "smg": 180, "shotgun": 24} # nobody starts with bare fists any more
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
