extends Node
# Story, side jobs and shops.
var act := {}            # running mission
var step := -1
var ob := {}
var tgt := Vector3.ZERO
var has_tgt := false
var marker: Node3D
var tcar: RigidBody3D
var left := -1.0
var foes := 0
var route: PackedVector3Array = []
var rt := 0.0
var waypoint := Vector3.ZERO; var has_way := false
var shops: Array = []
var starts: Node3D
var busy := 0.0
var wantk := ""; var npc: Node3D
static func m(x: float, y: float) -> Vector3: return Vector3((x - 1485.75) * .8862837, 0, (y - 1437.49) * .8862837)
var story := [
	{"n": "FRESH OFF THE NUMBER 1 BUS", "at": m(1075, 1210), "who": "Our Kev", "say": "Alreet cock. Back in Longridge with nowt but a carrier bag? There's a Calder RS-T round on Humber Street. Fetch it to the Tunnel in Station Yard, and don't scratch it.", "steps": [
		{"t": "steal", "k": "hothatch", "at": m(1250, 1200), "txt": "Pinch the Calder RS-T on Humber Street"}, {"t": "garage", "txt": "Take the RS-T to the Tunnel, Station Yard"}], "pay": 1200},
	{"n": "ANDERTONS EXPRESS", "at": m(897, 1140), "who": "Andertons Butchers", "say": "Delivery lad's rung in sick and there's four orders going cold. Take the van, get them pies round town before the timer goes. Honest work, this.", "steps": [
		{"t": "steal", "k": "van", "at": m(894, 1170), "txt": "Get in the Andertons delivery van", "legal": true}, {"t": "race", "pts": [m(560, 700), m(1190, 747), m(1910, 1010), m(2120, 1305)], "time": 270, "txt": "Deliver the pies", "drop": true}], "pay": 1500},
	{"n": "TOOLS OF THE TRADE", "at": m(1000, 1150), "who": "Our Kev", "say": "Some lads from Preston have set up on Shay Lane. They want a word. Here's a pistol. Use your words after.", "give": ["pistol", 48], "steps": [
		{"t": "goto", "at": m(480, 2405), "txt": "Get down to Shay Lane Industrial Estate"}, {"t": "kill", "n": 4, "w": ["", "pistol", "", "pistol"], "at": m(400, 2430), "txt": "Sort out the Preston lads"}, {"t": "lose", "txt": "Lose the law"}], "pay": 2800},
	{"n": "SIXTY-FOUR VINTAGE", "at": m(1300, 1370), "who": "Mrs Entwistle", "say": "My late husband's Hodder E-Series is being kept from me up at the holiday village. Bring it home, love. Mind the gentlemen with it.", "steps": [
		{"t": "goto", "at": m(2100, 850), "txt": "Head up Higher Road to the holiday village"}, {"t": "kill", "n": 4, "w": ["pistol", "", "pistol", "smg"], "at": m(2190, 760), "txt": "Deal with the gentlemen"}, {"t": "steal", "k": "roadster", "at": m(2240, 718), "txt": "Take the Hodder E-Series"}, {"t": "garage", "txt": "Bring the Hodder back to the Tunnel", "heat": 2.2}], "pay": 6500},
	{"n": "DILWORTH DASH", "at": m(1500, 1455), "who": "Boy Racer Baz", "say": "Market Place, Dilworth Lane, down Lower Lane, up Chapel Hill and round again. Under the time and there's four grand in it. Bring something quick.", "steps": [
		{"t": "goto", "at": m(1500, 1455), "txt": "Get to the start line in a car", "car": true}, {"t": "race", "pts": [m(1760, 1398), m(2050, 1450), m(2240, 1500), m(1840, 1717), m(1500, 1907), m(1306, 2000), m(1325, 1720), m(1420, 1535), m(1270, 1345), m(1000, 1150), m(890, 1230), m(846, 1590), m(1130, 1604), m(1500, 1455)], "time": 185, "txt": "Dilworth Dash"}], "pay": 4000},
	{"n": "CHAPEL HILL CLEARANCE", "at": m(1390, 1438), "who": "Our Kev", "say": "Preston sent more. A lot more. They're in the works on Chapel Hill. Take the shotgun, it's a small yard.", "give": ["shotgun", 36], "steps": [
		{"t": "goto", "at": m(1165, 2100), "txt": "Go to the works on Chapel Hill"}, {"t": "kill", "n": 5, "w": ["pistol", "smg", "", "pistol", "pistol"], "at": m(1150, 2050), "txt": "Clear the yard"}, {"t": "kill", "n": 5, "w": ["smg", "shotgun", "pistol", "smg", "pistol"], "at": m(1152, 1980), "txt": "More of them! Clear the back"}, {"t": "lose", "txt": "Lose the law"}], "pay": 11000},
	{"n": "FORTY ACRE HEAT", "at": m(1590, 1390), "who": "Mrs Entwistle", "say": "There's a V10 at Spade Mill that belongs to a very naughty man. Every bobby in Lancashire is sat on it. Fetch.", "steps": [
		{"t": "steal", "k": "supercar", "at": m(2690, 1420), "txt": "Steal the Parlick V10 by Spade Mill Reservoir"}, {"t": "goto", "at": m(2530, 215), "txt": "Leg it to Forty Acre Lane", "car": true, "heat": 4.2}, {"t": "lose", "txt": "Lose the law"}, {"t": "garage", "txt": "Hide the V10 in the Tunnel"}], "pay": 22000},
	{"n": "KING OF THE RIDGE", "at": m(1152, 1240), "who": "Our Kev", "say": "The Preston gaffer's in town in a blacked-out Jeffrey Hill 427, doing laps like he owns the place. End it, and Longridge is yours.", "give": ["rifle", 180], "steps": [
		{"t": "destroy", "k": "muscle", "at": m(1700, 1255), "txt": "Wreck the gaffer's Jeffrey Hill 427"}, {"t": "kill", "n": 7, "w": ["smg", "rifle", "pistol", "smg", "shotgun", "rifle", "smg"], "at": m(1330, 1410), "txt": "Finish his crew on Berry Lane"}, {"t": "lose", "txt": "Lose the law"}], "pay": 60000}]
func _ready() -> void:
	marker = G.missions_marker(G.main, Vector3.ZERO, Color(1, .8, .1), 3.0); marker.visible = false; starts = G.missions_marker(G.main, Vector3.ZERO, Color(1, .35, .1), 1.6)
	var types := {"GRITSTONE GUNS": "guns", "SPRAY IT AGAIN SAM": "spray", "ANDERTONS BUTCHERS": "pies", "NOWT TO WEAR": "clothes", "THE CODFATHER": "food", "BUTTY CALL": "food", "PIE EYED": "food", "THE GRILL SERGEANT": "food", "COD ALMIGHTY": "food", "CHIPPING FORECAST": "food", "OLD STATION TEAS": "food", "PRESTON'S LAST PIE": "food", "BREW WITH A VIEW": "food"}
	var seen := {}
	for s in G.main.get_meta("signs"): var ky: String = s[0] + G.area(Vector3(s[1], 0, s[3])); if types.has(s[0]) and not seen.has(ky): seen[ky] = 1; var p := Vector3(s[1], s[2], s[3]); shops.append({"n": s[0], "t": types[s[0]], "p": p}); G.missions_marker(G.main, p, {"guns": Color(1, .15, .1), "spray": Color(.6, .2, 1), "clothes": Color(1, .3, .7)}.get(types[s[0]], Color(.2, 1, .4)), 1.1 if types[s[0]] != "spray" else 2.4)
	for ar in G.spots: if ar != "party": crate(ar)
	place()
func crate(ar: String) -> void: # a crate of guns by every start
	var h: Vector3 = G.spots[ar][0]; var a: float = G.spots[ar][1]; var f := Vector3(-sin(a), 0, -cos(a)); var p := h + f * 5.0 + Vector3(-f.z, 0, f.x) * 2.2; p.y = G.height(p.x, p.z); shops.append({"n": "GUN CRATE", "t": "crate", "p": p}); var lb := Label3D.new(); lb.text = "GUNS"; lb.font_size = 96; lb.pixel_size = .0021; lb.outline_size = 22; lb.modulate = Color(1, .32, .2); lb.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y; lb.visibility_range_end = 90; G.main.add_child(lb); lb.position = p + Vector3.UP * 1.75
	var o := Node3D.new(); G.main.add_child(o); o.position = p; o.rotation.y = a + PI + .5; var w := StandardMaterial3D.new(); w.albedo_color = Color(.16, .19, .10); w.roughness = .85; var k := StandardMaterial3D.new(); k.albedo_color = Color(.05, .05, .05); k.roughness = .6
	for q in [[Vector3(0, .26, 0), Vector3(1.5, .5, .75), w], [Vector3(0, .82, .52), Vector3(1.5, .72, .06), w], [Vector3(0, .515, 0), Vector3(1.38, .02, .63), k], [Vector3(-.5, .26, 0), Vector3(.07, .54, .79), k], [Vector3(.5, .26, 0), Vector3(.07, .54, .79), k]]: var m := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = q[1]; m.mesh = b; m.material_override = q[2]; m.position = q[0]; m.visibility_range_end = 120; o.add_child(m)
	var i := 0; for g in ["rifle", "sniper", "lmg", "rpg"]: var m := MeshInstance3D.new(); m.mesh = load("res://scripts/person.gd").gun_mesh(g); m.position = Vector3(.18, .60 + .01 * i, -.22 + i * .15); m.rotation = Vector3(0, PI / 2 + .08 * i, PI / 2); m.scale = Vector3.ONE * .86; m.visibility_range_end = 60; o.add_child(m); i += 1
func arm() -> void:
	for w in G.CRATE: G.data.weapons[w] = maxi(int(G.data.weapons.get(w, 0)), G.CRATE[w])
	if G.player.weapon == "fists": G.player.weapon = "rifle"
	G.player.body.set_weapon(G.player.weapon); Sfx.ui("reload"); G.data.armor = 100.0; G.save_game(); G.hud.big("TOOLED UP", Color(1, .3, .2), 2.0, "Every gun, full ammo, body armour. Hold the gun button for the wheel")
func cur() -> Dictionary: return story[int(G.data.mission)] if G.data.mission < story.size() else {}
func place() -> void:
	var c := cur(); starts.visible = not c.is_empty() and act.is_empty(); if c.is_empty(): return
	var r := G.nearest_road(c.at, 1); var p: Vector3 = c.at; if r.e >= 0: var n := Vector3(-r.dir.z, 0, r.dir.x); var sd := signf(n.dot(c.at - r.pos)); p = r.pos + n * (1.0 if sd >= 0 else -1.0) * (G.edges[r.e].w / 2 + .9)
	starts.position = Vector3(p.x, G.height(p.x, p.z), p.z)
	if npc: npc.queue_free()
	npc = load("res://scripts/person.gd").new(); npc.kind = {"Mrs Entwistle": "f2", "Boy Racer Baz": "m3", "Andertons Butchers": "m2"}.get(c.who, "m1"); G.main.add_child(npc); npc.dress(hash(c.who)); npc.position = starts.position; if r.e >= 0: npc.rotation.y = atan2(p.x - r.pos.x, p.z - r.pos.z)
func context() -> String:
	if G.player.car:
		for s in shops: if s.t == "spray" and near(s.p, 8): return "RESPRAY"
		return ""
	if starts.visible and near(starts.position, 3): return "TALK"
	for s in shops: if near(s.p, 3.2) and s.t != "spray": return {"crate": "TAKE GUNS", "guns": "BUY GUNS", "pies": "ANDERTONS", "clothes": "CLOTHES", "food": "EAT"}[s.t]
	return ""
func near(p: Vector3, d: float) -> bool: return Vector2(p.x - G.player.global_position.x, p.z - G.player.global_position.z).length() < d and absf(G.player.global_position.y - p.y) < 6
func interact() -> bool:
	if G.garage.inside: return false
	if starts.visible and near(starts.position, 3): talk(); return true
	for s in shops: if near(s.p, 3.2) and s.t == "crate": arm(); return true
	for s in shops: if near(s.p, 3.2) and s.t != "spray": shop(s); return true
	return false
func respray() -> bool:
	for s in shops: if s.t == "spray" and near(s.p, 8) and G.player.car:
		if G.data.money < 200: G.toast.emit("£200 for a respray", false); return true
		G.pay(-200, "Resprayed. The law have lost you"); var c: RigidBody3D = G.player.car; c.recolor(G.PAINTS[randi() % 16], .6); c.hp = 1000; c.hurt(0, null); c.fire_t = -1; G.main.drop_smoke(c); c.smoke = -1
		G.wanted = 0; for q in get_tree().get_nodes_in_group("cars"): if q.mode == "cop": q.repath = 0
		return true
	return false
func shop(s: Dictionary) -> void:
	var it := []
	match s.t:
		"guns":
			for w in G.WEAPONS: if w != "fists":
				var d: Dictionary = G.WEAPONS[w]; var own: bool = G.data.weapons.has(w); var pr: int = d.ammo if own else d.price; var am: int = d.get("pack", d.mag * (3 if own else 4))
				it.append({"t": d.n.to_upper(), "s": ("%d rounds  £%d" if own else "%d rounds incl.  £%d") % [am, pr], "f": func(): if G.garage.buy(pr): G.data.weapons[w] = int(G.data.weapons.get(w, 0)) + am; G.player.weapon = w; G.player.body.set_weapon(w); shop(s)})
			it.append({"t": "BODY ARMOUR", "s": "£600", "f": func(): if G.data.armor < 100 and G.garage.buy(600): G.data.armor = 100.0})
		"pies":
			it.append({"t": "STEAK PIE", "s": "£3   +40 health", "f": func(): eat(3, 40)}); it.append({"t": "SAUSAGE BUTTY", "s": "£2   +25 health", "f": func(): eat(2, 25)})
			if act.is_empty() and G.data.mission > 1: it.append({"t": "DELIVERY RUN", "s": "Earn £600", "f": func(): G.hud.close_menu(); pies()})
		"food": it.append({"t": "EAT", "s": "£5   +50 health", "f": func(): eat(5, 50)})
		"clothes": for i in 5: it.append({"t": "OUTFIT %d" % (i + 1), "s": "£80", "f": func(): if G.garage.buy(80): G.data.outfit = i; G.player.skin()})
	G.hud.menu(s.n, {"guns": "Field sports and that", "pies": "Quality family butchers, Derby Road", "food": "Get it down you", "clothes": "Smarten yourself up"}[s.t], it)
func eat(c: int, h: float) -> void: if G.player.hp < 100 and G.garage.buy(c): G.player.hp = minf(100, G.player.hp + h)
func talk() -> void:
	var c := cur(); G.hud.menu(c.n, c.who + ":  \"" + c.say + "\"", [{"t": "GO ON THEN", "s": "£%d" % c.pay, "f": func(): G.hud.close_menu(); begin(c)}])
func begin(c: Dictionary) -> void:
	act = c; step = -1; starts.visible = false; G.hud.big(c.n, Color(1, .82, .3), 2.4)
	if c.has("give"): G.data.weapons[c.give[0]] = int(G.data.weapons.get(c.give[0], 0)) + c.give[1]; G.player.weapon = c.give[0]; G.player.body.set_weapon(c.give[0])
	next()
func start_side(a: Dictionary) -> void: act = a; step = -1; starts.visible = false; G.hud.big(a.n, Color(1, .82, .3), 1.8); next()
func pies() -> void:
	var pts := []
	for i in 4: pts.append(G.nodes[randi() % G.town_nodes])
	act = {"n": "PIE RUN", "steps": [{"t": "steal", "k": "van", "at": m(894, 1170), "txt": "Get in the Andertons van", "legal": true}, {"t": "race", "pts": pts, "time": 330, "txt": "Deliver the pies", "drop": true}], "pay": 600, "side": true}; step = -1; next()
func road_at(p: Vector3) -> Vector3: var r := G.nearest_road(p, 4); return Vector3(r.pos.x, G.height(r.pos.x, r.pos.z), r.pos.z)
func tow_ok() -> bool: # is what we came for still on the back?
	if not ob.get("tow"): return true
	var c = G.player.car; if c == null or c.tow == null or not is_instance_valid(c.tow): return false
	var v = c.tow; v.unhitch(); v.queue_free(); return true
func set_t(p: Vector3, on := true) -> void: has_tgt = on; tgt = Vector3(p.x, G.height(p.x, p.z), p.z); marker.position = tgt; marker.visible = on; rt = 0
func next() -> void:
	step += 1
	if step >= act.steps.size(): done(); return
	ob = act.steps[step].duplicate(true); left = -1; set_t(Vector3.ZERO, false); if ob.has("heat"): G.crime(ob.heat, G.player.global_position)
	match ob.t:
		"tow": set_t(ob.at)
		"goto": set_t(road_at(ob.at))
		"steal":
			var r := G.nearest_road(ob.at, 3); var n := Vector3(-r.dir.z, 0, r.dir.x); var p: Vector3 = r.pos + n * (G.edges[r.e].w / 2 - 1.0); tcar = load("res://scripts/car.gd").make(ob.k, {"hothatch": 1, "roadster": 0, "supercar": 6}.get(ob.k, 3)); tcar.mission_tag = "t"; G.main.add_child(tcar); tcar.global_transform = Transform3D(Basis.looking_at(-r.dir, Vector3.UP), Vector3(p.x, G.height(p.x, p.z) + .15, p.z))
			for c in get_tree().get_nodes_in_group("cars"): if c != tcar and c.global_position.distance_to(p) < 6: c.queue_free()
			if ob.k == "van": tcar.recolor(Color(.55, .02, .03), .1)
			set_t(p)
		"garage": set_t(G.garage.door_pos())
		"kill":
			var c := road_at(ob.at); foes = ob.n; set_t(c); marker.visible = false
			for i in ob.n: var P = load("res://scripts/ped.gd").new(); P.kind = ["m1", "m3", "m2"][i % 3]; G.main.add_child(P); P.dress(i * 5 + 3); P.tag = "foe"; var a = TAU * i / ob.n; P.global_position = c + Vector3(cos(a), 0, sin(a)) * randf_range(2.5, 6); P.gy = P.floor_y(); P.state = "shop"; P.wpn = ob.w[i]; P.hostile = true; P.hp = 90; P.add_to_group("foes")
		"race": left = ob.time; ob.i = 0; set_t(road_at(ob.pts[0]))
		"destroy":
			var r := G.nearest_road(ob.at, 2); tcar = G.traffic.put_car(ob.k, [r.e, clampf(r.s, 3, G.edges[r.e].l - 5), r.pos], 1); tcar.mission_tag = "boss"; tcar.set_mode("ai"); tcar.set_driver("m3", 4); tcar.recolor(Color(.01, .01, .012), .3); tcar.hp = 2600; tcar.flee = true; tcar.cruise = 17; has_tgt = true
	G.hud.objective(ob.txt); G.life.on_step(ob)
func on_enter(c: RigidBody3D) -> void:
	if not act.is_empty() and ob.get("t") == "steal" and c == tcar: if ob.get("legal"): G.wanted = 0
	if not act.is_empty() and ob.get("t") == "steal" and c == tcar: next()
func on_leave(_c) -> void: pass
func on_garage(c) -> bool:
	if not act.is_empty() and ob.get("t") == "garage" and c == tcar: c.mission_tag = ""; next.call_deferred(); return true
	return false
func on_kill(p) -> void: if p.tag == "foe" and not act.is_empty(): p.remove_from_group("foes"); foes -= 1; if foes <= 0 and ob.get("t") == "kill": next()
func fail(why: String) -> void:
	if act.is_empty(): return
	cleanup(); G.toast.emit("MISSION FAILED:  " + why, true); place()
func cleanup() -> void:
	act = {}; ob = {}; left = -1; set_t(Vector3.ZERO, false); G.hud.objective(""); for p in get_tree().get_nodes_in_group("foes"): p.queue_free()
	if tcar and is_instance_valid(tcar): tcar.mission_tag = ""
	tcar = null
func done() -> void:
	var a := act; cleanup(); G.pay(a.pay); G.hud.big("SORTED", Color(.95, .8, .3), 3.0, a.n + "   +£%d" % a.pay); Sfx.ui("pass")
	if not a.get("side", false): G.data.mission = int(G.data.mission) + 1; if G.data.mission >= story.size(): G.toast.emit("Longridge is yours. Free roam, deliveries at Andertons, and 48 bays to fill.", true)
	place(); G.save_game()
func _process(dt: float) -> void:
	if G.garage.inside: return
	if G.player.car and G.player.car.linear_velocity.length() < 4 and context() == "RESPRAY" and G.hud.use_hit: G.hud.use_hit = false; respray()
	if starts.visible: starts.rotation.y += dt
	if npc: npc.visible = starts.visible
	marker.rotation.y += dt; rt -= dt
	if not act.is_empty() and ob.has("t"):
		var p: Vector3 = G.player.global_position; var d := Vector2(p.x - tgt.x, p.z - tgt.z).length()
		match ob.t:
			"goto": if d < 9 and (not ob.has("car") or G.player.car) and (not ob.get("slow") or G.player.velocity.length() < 3.5) and tow_ok(): next()
			"tow": if G.player.car and G.player.car.tow: next()
			"race":
				left -= dt; if d < (11 if G.player.car else 4) and (not ob.get("slow") or G.player.velocity.length() < 3):
					ob.i += 1; Sfx.ui("cash"); if ob.get("drop"): G.toast.emit(["Ta, love!", "Still warm! Smashing.", "Ooh, steak and kidney.", "You've saved us tea."][ob.i % 4], false)
					if ob.i >= ob.pts.size():
						if ob.get("rivals"): act.pay = G.life.finish_race()
						elif ob.get("fare"): var tip := int(clampf(left, 0, 60)); act.pay += tip; G.hud.sub("Ta, love. Keep the change.")
						next()
					else: set_t(road_at(ob.pts[ob.i]))
				if left <= 0 and ob.get("t") == "race" and not act.is_empty() and left > -900: fail("Out of time")
			"lose": if G.wanted <= 0: next()
			"kill": for f in get_tree().get_nodes_in_group("foes"): if f.state == "shop" and (f.global_position.distance_to(p) < 24 or f.hp < 90): for q in get_tree().get_nodes_in_group("foes"): if q.state != "down": q.state = "fight"
			"destroy":
				if not is_instance_valid(tcar) or tcar.dead: next()
				else: tgt = tcar.global_position; tcar.flee = true; tcar.stuck = minf(tcar.stuck, 5)
			"garage", "steal": if not is_instance_valid(tcar) or tcar.dead: fail("The motor's wrecked")
	if rt < 0:
		rt = 1.4; var goal := tgt if has_tgt else (waypoint if has_way else (starts.position if starts.visible and G.data.mission == 0 else Vector3.ZERO)); route = G.route(G.player.global_position, goal) if goal != Vector3.ZERO else PackedVector3Array(); if has_way and near(Vector3(waypoint.x, G.player.global_position.y, waypoint.z), 14): has_way = false
