extends Control
var move := Vector2.ZERO; var look := Vector2.ZERO; var steer := 0.0; var gas := 0.0; var brake := 0.0
var hand := false; var nos := false; var fire := false; var aim := false; var sprint := false; var jump := false; var horn := false; var use_hit := false
var pain := 0.0; var hit := 0.0; var from_a := 0.0; var from_t := 0.0
var touches := {}      # id -> {role, start, pos}
var mt := {}
var btns := {}         # id -> [center, radius, label]
var ready_ := false
var load_p := 0.0
var font: Font; var bold: Font
var mm := ColorRect.new(); var mapt: Texture2D
var toasts: Array = []
var bigt := {}; var obj := ""
var menu_: PanelContainer
var pause_: Control
var menu_back: Callable
var fade_ := 0.0; var fade_to := 0.0
var steer_t := 0.0
var street := ""; var street_t := 0.0; var st_tick := 0
var mapv := false; var map_c := Vector2.ZERO; var map_z := .5; var map_moved := 0.0
var pops: Array = []
var S := 1.0
var zoom_ := .05
var ins := 0.0
var th: Theme
const GOLD := Color(1, .80, .28)
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS; set_anchors_preset(PRESET_FULL_RECT); mouse_filter = MOUSE_FILTER_IGNORE
	var f := SystemFont.new(); f.font_names = PackedStringArray(["Roboto Condensed", "sans-serif-condensed", "Roboto", "Inter Display", "Liberation Sans Narrow", "sans-serif"]); f.font_weight = 500; f.font_stretch = 85; font = f
	var b := SystemFont.new(); b.font_names = f.font_names; b.font_weight = 800; b.font_stretch = 80; bold = b
	gmapt = load("res://data/gw/map.png"); mapt = ImageTexture.create_from_image(Image.load_from_file("res://data/map.png")) if not ResourceLoader.exists("res://data/map.png") else load("res://data/map.png")
	mm.color = Color(0, 0, 0, 0); mm.mouse_filter = MOUSE_FILTER_IGNORE; mm.visible = false; mm.show_behind_parent = true; add_child(mm)
	G.toast.connect(func(t, big_): toasts.append([t, 4.5 if big_ else 3.0]); if toasts.size() > 4: toasts.pop_front())
	th = Theme.new(); th.default_font = font; th.default_font_size = 24
	var sb := func(c: Color, bc := Color(0, 0, 0, 0)) -> StyleBoxFlat: var s := StyleBoxFlat.new(); s.bg_color = c; s.set_corner_radius_all(6); s.set_content_margin_all(14); s.border_color = bc; s.border_width_left = 4 if bc.a > 0 else 0; return s
	th.set_stylebox("panel", "PanelContainer", sb.call(Color(.035, .04, .055, .93))); th.set_stylebox("normal", "Button", sb.call(Color(.10, .115, .15, .95))); th.set_stylebox("hover", "Button", sb.call(Color(.14, .16, .20, .97), GOLD)); th.set_stylebox("pressed", "Button", sb.call(Color(.30, .23, .07, 1), GOLD)); th.set_stylebox("focus", "Button", StyleBoxEmpty.new()); th.set_color("font_color", "Button", Color(.95, .95, .95))
func loading(p: float) -> void: set_deferred("size", get_viewport_rect().size); load_p = p; queue_redraw()
var rst := false
signal chosen(at: int)
var choosing := false; var ctex: Array = []; var gmapt: Texture2D
func choose() -> int: # where shall we start?
	var ar := OS.get_cmdline_user_args(); if "--test" in ar and not "ask" in ar: return 1 if "at1" in ar else (2 if "at2" in ar else 0)
	await get_tree().process_frame; set_deferred("size", get_viewport_rect().size); choosing = true
	for f in ["lon", "grim", "party"]: ctex.append(load("res://data/gw/start_%s.jpg" % f) if ResourceLoader.exists("res://data/gw/start_%s.jpg" % f) else null)
	if G.data.set.get("upd", true): Upd.check() # not waited for: pick a place whenever you like
	else: Upd.state = "off"
	queue_redraw(); var r: int = await chosen; ctex.clear(); return r
func card(i: int) -> Rect2: var z := size; var g := 18 * S; var w := minf(z.x * .30, (z.x - ins * 2 - 60 * S - g * 2) / 3); var h := z.y * .58; return Rect2(z.x / 2 + (i - 1) * (w + g) - w / 2, z.y * .25, w, h)
func pick(p: Vector2) -> void:
	for i in 3: if card(i).has_point(p): Sfx.ui("click"); choosing = false; chosen.emit(i); return
func draw_choice() -> void:
	var z := size; var cx := z.x / 2; draw_rect(Rect2(Vector2.ZERO, z), Color(.03, .035, .05)); if mapt: var k := z.x * 1.15; draw_texture_rect(mapt, Rect2(cx - k / 2, z.y / 2 - k * .48, k, k), false, Color(1, 1, 1, .10))
	txt("LTA", Vector2(cx, z.y * .125), 72, GOLD, HORIZONTAL_ALIGNMENT_CENTER); txt("Where do you want to start?", Vector2(cx, z.y * .20), 30, Color(.95, .95, .95), HORIZONTAL_ALIGNMENT_CENTER)
	for i in 3:
		var q := card(i); draw_rect(q.grow(3 * S), GOLD); draw_rect(q, Color(.08, .10, .13)); var t: Texture2D = ctex[i]
		if t: var a := q.size.x / q.size.y; var ts := t.get_size(); var sw := minf(ts.x, ts.y * a); var sh := sw / a; draw_texture_rect_region(t, q, Rect2((ts.x - sw) / 2, (ts.y - sh) * .5, sw, sh))
		draw_rect(Rect2(q.position.x, q.end.y - 78 * S, q.size.x, 78 * S), Color(0, 0, 0, .68)); txt(["LONGRIDGE", "GRIMSARGH", "MAYHEM LODGE"][i], Vector2(q.get_center().x, q.end.y - 41 * S), 31, GOLD, HORIZONTAL_ALIGNMENT_CENTER, null, q.size.x * .93); txt(["Berry Lane, story jobs and shops", "The village green and The Plough", "The party on Carbis Avenue. Bring nothing"][i], Vector2(q.get_center().x, q.end.y - 14 * S), 20, Color(.92, .92, .92), HORIZONTAL_ALIGNMENT_CENTER, font, q.size.x * .95)
	txt(Upd.line(), Vector2(cx, z.y * .965), 20, Color(1, .85, .45) if Upd.state in ["getting", "ready"] else Color(.55, .57, .62), HORIZONTAL_ALIGNMENT_CENTER, font)
	if Upd.state == "getting": var w := z.x * .34; var f := clampf(float(Upd.done()) / maxf(Upd.size, 1), 0, 1); draw_rect(Rect2(cx - w / 2, z.y * .978, w, 6 * S), Color(.15, .16, .19)); draw_rect(Rect2(cx - w / 2, z.y * .978, w * f, 6 * S), GOLD)
	txt("All joined by the real Preston Road. Taxis run between them.", Vector2(cx, z.y * .92), 20, Color(.72, .74, .78), HORIZONTAL_ALIGNMENT_CENTER, font)
func start() -> void:
	ready_ = true; mm.visible = true; queue_redraw()
	if G.main.start_at == 1: big("GRIMSARGH", GOLD, 3.5, "The village green"); G.toast.emit("Follow Preston Road for Longridge. The party is on Carbis Avenue", true)
	elif G.main.start_at == 2: big("MAYHEM LODGE", GOLD, 3.5, "Carbis Avenue, Grimsargh"); G.toast.emit("Front door's open. Guns are in the back room", true)
	elif int(G.data.mission) == 0:
		big("LTA", GOLD, 3.5, "Longridge, Lancashire"); G.toast.emit("Walk to the orange ring and talk to Our Kev", true)
	if G.crashed_last():
		G.crumb("reading report")
		menu("LTA STOPPED LAST TIME", "Screenshot this and send it to Claude:\n\n" + G.last_run + "\n\n" + ("" if G.last_run.ends_with("reading report") else G.exit_info()) + "\n\n" + OS.get_model_name() + "  ·  " + RenderingServer.get_video_adapter_name() + "  ·  " + Upd.ver() + " " + RenderingServer.get_current_rendering_method(), [])
		G.crumb("playing")
func on_vehicle(_v: bool) -> void: touches.clear(); fire = false; move = Vector2.ZERO; steer = 0; gas = 0; brake = 0; hand = false; nos = false; aim = false
var subt := ""; var sub_t := 0.0; var hide_ui := false; var wheel := false; var wt := 0; var ws := ""; var vig: GradientTexture2D
func sub(t: String) -> void: subt = t; sub_t = 2.0 + t.length() * .045
func big(t: String, c: Color, d := 3.0, sub := "") -> void: bigt = {"t": t, "c": c, "d": d, "m": d, "s": sub}
func objective(t: String) -> void: obj = t
func money_pop(n: int) -> void: pops.append([n, 1.5])
func hurt_from(p: Vector3) -> void: var d: Vector3 = p - G.player.global_position; from_a = atan2(d.x, -d.z) + G.player.yaw; from_t = 1.0
func fade(to: float) -> void:
	fade_to = to
	while absf(fade_ - fade_to) > .02: await get_tree().process_frame
func layout() -> void:
	var z := size; S = z.y / 720.0; var sa := DisplayServer.get_display_safe_area(); var win := DisplayServer.window_get_size(); ins = 0.0
	if OS.has_feature("mobile") and win.x > 0: ins = maxf(sa.position.x, win.x - sa.end.x) * z.x / win.x * .6
	var r := z.x - ins; var b := z.y; btns.clear(); var car: bool = G.player.car != null; var ctx: String = context()
	if car:
		if int(G.data.set.steer) == 1: btns["left"] = [Vector2(ins + 120 * S, b - 130 * S), 82 * S, "◀"]; btns["right"] = [Vector2(ins + 310 * S, b - 130 * S), 82 * S, "▶"]
		btns["gas"] = [Vector2(r - 110 * S, b - 150 * S), 84 * S, "GAS"]; btns["brake"] = [Vector2(r - 290 * S, b - 105 * S), 70 * S, "BRAKE"]; btns["hand"] = [Vector2(r - 270 * S, b - 265 * S), 50 * S, "DRIFT"]; btns["use"] = [Vector2(r - 80 * S, b - 330 * S), 50 * S, "EXIT"]
		btns["fire"] = [Vector2(r - 390 * S, b - 225 * S), 46 * S, "FIRE" if G.player.weapon != "fists" else "HORN"]; btns["nos"] = [Vector2(r - 170 * S, b - 268 * S), 40 * S, "NOS"]; btns["cam"] = [Vector2(r - 190 * S, b - 370 * S), 34 * S, "CAM"]; btns["radio"] = [Vector2(r - 280 * S, b - 385 * S), 34 * S, "♫"]
		if ctx != "": btns["ctx"] = [Vector2(z.x / 2, b - 170 * S), 62 * S, ctx]
	else:
		btns["fire"] = [Vector2(r - 120 * S, b - 175 * S), 80 * S, "FIRE" if G.player.weapon != "fists" else "PUNCH"]; btns["aim"] = [Vector2(r - 285 * S, b - 235 * S), 48 * S, "AIM"]; btns["jump"] = [Vector2(r - 255 * S, b - 95 * S), 54 * S, "JUMP"]; btns["sprint"] = [Vector2(r - 385 * S, b - 95 * S), 48 * S, "RUN"]
		if ctx != "": btns["ctx"] = [Vector2(r - 110 * S, b - 345 * S), 60 * S, ctx]
		elif G.player.near_car() and not G.garage.inside: btns["use"] = [Vector2(r - 110 * S, b - 345 * S), 60 * S, "DRIVE"]
	btns["weap"] = [Vector2(r - 90 * S, 150 * S), 48 * S, ""]; btns["pause"] = [Vector2(z.x / 2, 34 * S), 26 * S, "II"]
	if not G.garage.inside: btns["phone"] = [Vector2(r - 195 * S, 140 * S), 34 * S, ""]
func context() -> String:
	var g: String = G.garage.context(); return g if g != "" else (G.missions.context() if not G.garage.inside else "") if g != "" or G.garage.inside or G.missions.context() != "" else G.life.context()
func hit_btn(p: Vector2) -> String:
	for k in btns: if p.distance_to(btns[k][0]) < btns[k][1] * 1.18: return k
	return ""
func _input(e: InputEvent) -> void:
	if choosing:
		if e is InputEventScreenTouch and e.pressed: pick(e.position)
		return
	if not ready_ or mapv: return
	if menu_ or pause_: return
	if hide_ui: return
	if e is InputEventScreenTouch:
		if e.pressed:
			var b := hit_btn(e.position); var role := b
			if b == "": role = "stick" if e.position.x < size.x * .42 and not (G.player.car and int(G.data.set.steer) != 0) else ("map" if e.position.distance_to(mm.position + mm.size / 2) < mm.size.x / 2 else "look")
			if b == "" and e.position.distance_to(mm.position + mm.size / 2) < mm.size.x / 2: open_map(); return
			for q in touches.values(): if q.r == "stick" and role == "stick": role = "look"
			touches[e.index] = {"r": role, "s": e.position, "p": e.position}; press(role)
		else:
			if touches.has(e.index): release(touches[e.index].r); touches.erase(e.index)
	elif e is InputEventScreenDrag and touches.has(e.index):
		var t: Dictionary = touches[e.index]; t.p = e.position
		if t.r in ["look", "fire", "aim"]: look += e.relative / S * (1.0 if not aim else .6)
	elif e is InputEventKey and not e.echo: keys(e)
func press(r: String) -> void:
	match r:
		"fire": fire = true; if G.player.car and G.player.weapon == "fists": horn = true
		"aim": aim = not aim; if G.player.weapon == "fists": aim = false
		"jump": jump = true
		"sprint": sprint = true
		"use": G.player.use()
		"ctx":
			if G.player.car and G.missions.context() == "RESPRAY": G.missions.respray()
			elif G.player.car and G.garage.context() == "GARAGE": G.garage.enter(G.garage.nearest_door())
			elif G.player.car and G.garage.inside: G.garage.leave(G.player.car)
			elif G.player.car and G.life.can_sell(): G.life.interact()
			elif G.player.car and G.camp.ctx() != "": G.camp.interact()
			else: G.player.use()
		"phone": G.life.phone()
		"cam": G.player.cam_mode = (G.player.cam_mode + 1) % 3
		"radio": Sfx.next_station()
		"weap": wt = Time.get_ticks_msec(); ws = ""
		"pause": toggle_pause()
func release(r: String) -> void:
	match r:
		"fire": fire = false
		"weap":
			if wheel:
				wheel = false; if Engine.time_scale == .22: Engine.time_scale = 1.0
				if ws != "" and G.data.weapons.has(ws): G.player.weapon = ws; G.player.body.set_weapon(ws); Sfx.ui("click"); if G.player.car and G.player.body.gun: G.player.body.gun.visible = false
			else: G.player.next_weapon()
			aim = false
		"sprint": sprint = false
func keys(e: InputEventKey) -> void:
	if e.pressed:
		match e.keycode:
			KEY_F: press("ctx" if btns.has("ctx") else "use")
			KEY_SPACE:
				if G.player.car: hand = true
				else: jump = true
			KEY_G: if not G.player.car: aim = not aim
			KEY_Q: G.player.next_weapon()
			KEY_P: G.life.phone()
			KEY_ESCAPE: toggle_pause()
			KEY_M: open_map()
			KEY_C: press("cam")
			KEY_CTRL: fire = true
	elif e.keycode == KEY_CTRL: fire = false
func _process(dt: float) -> void:
	size = get_viewport_rect().size; position = Vector2.ZERO; fade_ = move_toward(fade_, fade_to, dt * 3.2)
	if not ready_:
		queue_redraw()
		if choosing and Upd.state == "ready" and not rst: rst = true; await get_tree().create_timer(1.2).timeout; if choosing: Upd.restart()
		return
	if Upd.state == "ready" and not rst: rst = true; G.toast.emit("Version %s is ready. It starts next time you open LTA" % Upd.next_.get("name", ""), true)
	if mapv: mm.visible = false; queue_redraw(); return
	layout(); var sz := 200 * S; mm.size = Vector2(sz, sz); mm.position = Vector2(ins + 22 * S, 22 * S); mm.visible = not G.garage.inside and not mapv
	var p: Vector3 = G.player.global_position; var car = G.player.car; var ang: float = G.player.yaw; zoom_ = (.045 if not car else .055 + clampf(car.linear_velocity.length() / 40, 0, 1) * .045)
	sub_t -= dt / maxf(Engine.time_scale, .1)
	var hw = touches.values().filter(func(t): return t.r == "weap")
	if hw.size() > 0 and not G.player.dead:
		if not wheel and Time.get_ticks_msec() - wt > 230: wheel = true; if Engine.time_scale == 1.0: Engine.time_scale = .22
		var dv: Vector2 = hw[0].p - hw[0].s; if wheel and dv.length() > 26 * S: var ks: Array = G.WEAPONS.keys(); ws = ks[posmod(roundi((dv.angle() + PI / 2) / TAU * ks.size()), ks.size())]
	elif wheel: wheel = false; if Engine.time_scale == .22: Engine.time_scale = 1.0
	# analogue inputs
	var kb := Vector2(Input.get_axis("ui_left", "ui_right") + float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)), float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W))); move = kb.limit_length(1); var st := kb.x; gas = maxf(-kb.y, 0); brake = maxf(kb.y, 0); var hb := Input.is_key_pressed(KEY_SPACE); var nb := Input.is_key_pressed(KEY_N)
	if Input.is_key_pressed(KEY_SHIFT): sprint = true
	elif not touches.values().any(func(t): return t.r == "sprint"): sprint = false
	for t in touches.values():
		match t.r:
			"stick":
				var d: Vector2 = (t.p - t.s) / (86 * S); if d.length() > 1.25: t.s = t.p - d.normalized() * 1.25 * 86 * S
				move = d.limit_length(1); st = clampf(d.x * 1.15, -1, 1); if d.length() > 1.18 and d.y < -.8: sprint = true
			"left": st -= 1
			"right": st += 1
			"gas": gas = 1
			"brake": brake = 1
			"hand": hb = true
			"nos": nb = true; gas = 1
	if car and int(G.data.set.steer) == 2: var a := Input.get_accelerometer(); if a.length() > 1: st = clampf(a.x / 4.2, -1, 1) if absf(a.x) > .35 else 0.0
	steer = move_toward(steer, clampf(st, -1, 1), dt * (5.5 if absf(st) > absf(steer) else 9.0)); hand = hb; nos = nb; hit = maxf(0, hit - dt); pain = maxf(0, pain - dt * .45); from_t = maxf(0, from_t - dt)
	for t in toasts: t[1] -= dt
	toasts = toasts.filter(func(t): return t[1] > 0)
	for q in pops: q[1] -= dt
	pops = pops.filter(func(q): return q[1] > 0)
	if not bigt.is_empty(): bigt.d -= dt / maxf(Engine.time_scale, .1); if bigt.d <= 0: bigt = {}
	st_tick += 1
	if st_tick % 20 == 0:
		var r := G.nearest_road(p, 0); var n: String = G.edges[r.e].n if r.e >= 0 and r.d < 25 else street; if n != street: street = n; street_t = 5.0
	street_t -= dt; queue_redraw()
func txt(t: String, p: Vector2, s: float, c := Color.WHITE, al := HORIZONTAL_ALIGNMENT_LEFT, f: Font = null, w := -1.0) -> void:
	if f == null: f = bold
	var fs := maxi(int(s * S), 1)
	if t == "": return
	var tw := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if w > 0 and tw > w: fs = int(fs * w / tw); tw = w
	var q := p - Vector2(tw * (.5 if al == HORIZONTAL_ALIGNMENT_CENTER else (1.0 if al == HORIZONTAL_ALIGNMENT_RIGHT else 0.0)), 0); draw_string_outline(f, q, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(5 * S), Color(0, 0, 0, .7 * c.a)); draw_string(f, q, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)
func star(c: Vector2, r: float, col: Color) -> void:
	var p := PackedVector2Array(); for i in 10: p.append(c + Vector2.UP.rotated(i * PI / 5) * (r if i % 2 == 0 else r * .43))
	draw_colored_polygon(p, col)
func _draw() -> void:
	var z := size; S = z.y / 720.0; var cx := z.x / 2
	if choosing: draw_choice(); return
	if not ready_:
		draw_rect(Rect2(Vector2.ZERO, z), Color(.03, .035, .05)); if mapt: var k := z.x * 1.15; draw_texture_rect(mapt, Rect2(cx - k / 2, z.y / 2 - k * .48, k, k), false, Color(1, 1, 1, .16))
		txt("LTA", Vector2(cx, z.y * .47), 210, GOLD, HORIZONTAL_ALIGNMENT_CENTER); txt("LONGRIDGE THEFT AUTO", Vector2(cx, z.y * .55), 34, Color(.9, .9, .92), HORIZONTAL_ALIGNMENT_CENTER); var w := 520 * S; draw_rect(Rect2(cx - w / 2, z.y * .8, w, 5 * S), Color(1, 1, 1, .14)); draw_rect(Rect2(cx - w / 2, z.y * .8, w * load_p, 5 * S), GOLD)
		txt(["Laying the setts on Berry Lane", "Putting the kettle on", "Filling Alston Reservoir", "Parking badly outside the shops", "Stacking pies at Andertons"][int(load_p * 4.9)], Vector2(cx, z.y * .86), 22, Color(.7, .72, .75), HORIZONTAL_ALIGNMENT_CENTER, font); txt("Street map data © OpenStreetMap contributors", Vector2(cx, z.y - 16 * S), 15, Color(.5, .52, .55), HORIZONTAL_ALIGNMENT_CENTER, font); return
	if mapv: draw_map(); draw_fade(); return
	if vig == null: vig = GradientTexture2D.new(); vig.fill = GradientTexture2D.FILL_RADIAL; vig.fill_from = Vector2(.5, .5); vig.fill_to = Vector2(1.02, .92); vig.width = 128; vig.height = 128; var gv := Gradient.new(); gv.set_color(0, Color(0, 0, 0, 0)); gv.set_color(1, Color(0, 0, .02, .42)); gv.add_point(.55, Color(0, 0, 0, 0)); vig.gradient = gv
	draw_texture_rect(vig, Rect2(Vector2.ZERO, z), false)
	if hide_ui: mm.visible = false; draw_fade(); return
	if pain > .02: for i in 6: draw_rect(Rect2(Vector2.ONE * i * 9 * S, z - Vector2.ONE * i * 18 * S), Color(.6, .02, .02, pain * .42 * (1 - i / 6.0)), false, 10 * S)
	var P = G.player; var car = P.car
	if from_t > 0: var c := z / 2; draw_arc(c, 150 * S, from_a - PI / 2 - .28, from_a - PI / 2 + .28, 14, Color(.9, .1, .05, from_t * .8), 9 * S)
	if not G.garage.inside: draw_mini(ang_())
	# health / armour under map
	var bx := mm.position.x; var by := mm.position.y + mm.size.y + 10 * S; var bw := mm.size.x
	if G.garage.inside: by = 34 * S
	draw_rect(Rect2(bx, by, bw * .68, 9 * S), Color(0, 0, 0, .5)); draw_rect(Rect2(bx, by, bw * .68 * clampf(P.hp / 100, 0, 1), 9 * S), Color(.36, .76, .38) if P.hp > 30 else Color(.9, .2, .12)); draw_rect(Rect2(bx + bw * .71, by, bw * .29, 9 * S), Color(0, 0, 0, .5)); draw_rect(Rect2(bx + bw * .71, by, bw * .29 * G.data.armor / 100.0, 9 * S), Color(.3, .62, .95))
	var r := z.x - ins - 24 * S; txt("£" + comma(int(G.data.money)), Vector2(r, 44 * S), 38, Color(.62, .9, .6), HORIZONTAL_ALIGNMENT_RIGHT); var w5 := int(ceilf(G.wanted - .001))
	for i in 5: star(Vector2(r - (13 + i * 33) * S, 74 * S), 14 * S, (Color(1, 1, 1, 1) if G.seen_t < 9 or fmod(Time.get_ticks_msec() / 250.0, 2) < 1 else Color(1, 1, 1, .35)) if i < w5 else Color(0, 0, 0, .35))
	var hh := int(G.hour); txt("%02d:%02d" % [hh, int((G.hour - hh) * 60)], Vector2(r - 190 * S, 82 * S), 24, Color(.9, .9, .9, .85), HORIZONTAL_ALIGNMENT_RIGHT, font)
	for q in pops: txt("+£%d" % q[0], Vector2(r - 200 * S, (44 - (1.5 - q[1]) * 18) * S), 28, Color(.7, 1, .7, q[1]), HORIZONTAL_ALIGNMENT_RIGHT)
	draw_btns()
	if car:
		var mph := int(car.linear_velocity.length() * 2.237); txt(str(mph), Vector2(cx + 30 * S, z.y - 34 * S), 62, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT); txt("MPH", Vector2(cx + 38 * S, z.y - 36 * S), 20, Color(.8, .8, .8), HORIZONTAL_ALIGNMENT_LEFT, font); draw_rect(Rect2(cx - 80 * S, z.y - 22 * S, 170 * S, 5 * S), Color(0, 0, 0, .45)); draw_rect(Rect2(cx - 80 * S, z.y - 22 * S, 170 * S * car.rpm, 5 * S), GOLD if car.rpm < .88 else Color(1, .25, .15)); draw_rect(Rect2(cx - 80 * S, z.y - 14 * S, 170 * S, 4 * S), Color(0, 0, 0, .45)); draw_rect(Rect2(cx - 80 * S, z.y - 14 * S, 170 * S * car.nos, 4 * S), Color(.25, .65, 1)); txt("R" if car.fv < -.5 else str(car.gear), Vector2(cx - 98 * S, z.y - 34 * S), 34, Color(.85, .85, .85), HORIZONTAL_ALIGNMENT_CENTER)
		if car.hp < 600: txt("DAMAGE %d%%" % int(clampf(100 - car.hp / 10, 0, 100)), Vector2(cx, z.y - 100 * S), 18, Color(1, .4, .25), HORIZONTAL_ALIGNMENT_CENTER)
	elif P.scoped(): # down the scope
		var c := z / 2; var rr := z.y * .47; draw_rect(Rect2(0, 0, c.x - rr, z.y), Color.BLACK); draw_rect(Rect2(c.x + rr, 0, c.x - rr, z.y), Color.BLACK); draw_arc(c, rr * 1.21, 0, TAU, 72, Color.BLACK, rr * .42); draw_arc(c, rr, 0, TAU, 72, Color(.05, .05, .05), 5 * S, true)
		var col := Color(1, .15, .1) if P.find_target(P.wp().rng, .012) else Color(.02, .02, .02); draw_line(c - Vector2(rr, 0), c - Vector2(14 * S, 0), col, 2 * S); draw_line(c + Vector2(14 * S, 0), c + Vector2(rr, 0), col, 2 * S); draw_line(c + Vector2(0, 14 * S), c + Vector2(0, rr), col, 2 * S); draw_circle(c, 2.4 * S, col); for i in 4: draw_line(c + Vector2(-7, 40 * (i + 1)) * S, c + Vector2(7, 40 * (i + 1)) * S, col, 2 * S)
	elif P.weapon != "fists" and not G.garage.inside:
		var c := z / 2; var sp = (9 + P.cd * 40) * S; var col := Color(1, .25, .2) if P.find_target(P.wp().rng, .16) else Color(1, 1, 1, .8)
		if P.aim_t > 0 or aim: for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]: draw_line(c + d * sp, c + d * (sp + 9 * S), col, 2.4 * S)
		draw_circle(c, 2 * S, col); if hit > 0: for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]: draw_line(c + d * 8 * S, c + d * 17 * S, Color.WHITE, 3 * S)
	if street_t > 0 and not G.garage.inside: var al := clampf(street_t, 0, 1); txt(street, Vector2(mm.position.x + mm.size.x + 22 * S, 52 * S), 32, Color(1, 1, 1, al)); txt(("Grimsargh" if G.area(G.player.global_position) == "grim" else "Longridge"), Vector2(mm.position.x + mm.size.x + 22 * S, 76 * S), 20, Color(.8, .82, .86, al), HORIZONTAL_ALIGNMENT_LEFT, font)
	if obj != "": 
		var t := obj; var ob: Dictionary = G.missions.ob; if ob.get("t") == "race": t += "   %d / %d" % [ob.get("i", 0) + 1, ob.pts.size()]
		if ob.get("t") == "kill": t += "   (%d left)" % G.missions.foes
		var w := bold.get_string_size(t, 0, -1, int(26 * S)).x + 40 * S; draw_rect(Rect2(cx - w / 2, 70 * S, w, 40 * S), Color(0, 0, 0, .42)); txt(t, Vector2(cx, 99 * S), 26, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
		if G.missions.left > 0: txt("%d:%02d" % [int(G.missions.left) / 60, int(G.missions.left) % 60], Vector2(cx, 146 * S), 40, Color.WHITE if G.missions.left > 20 else Color(1, .3, .2), HORIZONTAL_ALIGNMENT_CENTER)
	var y := 190 * S; for t in toasts: txt(t[0], Vector2(cx, y), 24, Color(1, 1, 1, clampf(t[1], 0, 1)), HORIZONTAL_ALIGNMENT_CENTER, font, z.x * .62); y += 32 * S
	if not bigt.is_empty(): var a := clampf(minf((bigt.m - bigt.d) * 4, bigt.d * 2), 0, 1); draw_rect(Rect2(0, z.y * .37, z.x, z.y * .23), Color(0, 0, 0, .5 * a)); txt(bigt.t, Vector2(cx, z.y * (.525 if bigt.s == "" else .50)), 92, Color(bigt.c, a), HORIZONTAL_ALIGNMENT_CENTER, null, z.x * .85); txt(bigt.s, Vector2(cx, z.y * .565), 28, Color(1, 1, 1, a), HORIZONTAL_ALIGNMENT_CENTER, font)
	if sub_t > 0 and bigt.is_empty(): txt("\"" + subt + "\"", Vector2(cx, z.y - 128 * S), 26, Color(1, 1, 1, clampf(sub_t, 0, 1)), HORIZONTAL_ALIGNMENT_CENTER, font, z.x * .6)
	if not G.life.rob.is_empty(): var pr: float = clampf(G.life.rob.t / G.life.rob.end, 0, 1); draw_rect(Rect2(cx - 160 * S, 84 * S, 320 * S, 10 * S), Color(0, 0, 0, .5)); draw_rect(Rect2(cx - 160 * S, 84 * S, 320 * S * pr, 10 * S), Color(.5, .9, .5)); txt("EMPTYING THE TILL   £%d" % G.life.rob.got, Vector2(cx, 74 * S), 22, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	if G.missions.ob.get("rivals"): var rk: int = G.life.rank(); txt(["1st", "2nd", "3rd", "4th"][rk - 1], Vector2(z.x - ins - 60 * S, z.y * .44), 60, GOLD if rk == 1 else Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
	if wheel: draw_wheel()
	draw_fade()
func draw_wheel() -> void:
	var c := size / 2; var ks: Array = G.WEAPONS.keys(); draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, .38)); var R := 218 * S; var k0: String = ws if ws != "" else G.player.weapon
	for i in ks.size():
		var a0 := TAU * (i - .5) / ks.size() - PI / 2 + .02; var a1 := a0 + TAU / ks.size() - .04; var pg := PackedVector2Array(); for j in 13: pg.append(c + Vector2.RIGHT.rotated(lerpf(a0, a1, j / 12.0)) * R * 1.35)
		for j in 13: pg.append(c + Vector2.RIGHT.rotated(lerpf(a1, a0, j / 12.0)) * R * .52)
		var own: bool = G.data.weapons.has(ks[i]); draw_colored_polygon(pg, Color(1, .75, .2, .55) if ks[i] == k0 else Color(.05, .06, .08, .72)); var q := c + Vector2.RIGHT.rotated((a0 + a1) / 2) * R * .94
		var ow: String = G.player.weapon; draw_set_transform(Vector2.ZERO); wicon(q, ks[i], Color(1, 1, 1, .95 if own else .22)); if ow: pass
	txt(G.WEAPONS[k0].n.to_upper(), c + Vector2(0, 2 * S), 30, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER); txt(("%d rounds" % int(G.data.weapons.get(k0, 0)) if G.data.weapons.has(k0) else "Not owned") if k0 != "fists" else "Free of charge", c + Vector2(0, 28 * S), 20, Color(.8, .8, .8), HORIZONTAL_ALIGNMENT_CENTER, font)
func draw_fade() -> void: if fade_ > .005: draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, fade_))
func ang_() -> float: return G.player.yaw
func comma(n: int) -> String:
	var s := str(n); var o := ""
	while s.length() > 3: o = "," + s.right(3) + o; s = s.left(-3)
	return s + o
func draw_btns() -> void:
	for k in btns:
		var b: Array = btns[k]; var on = touches.values().any(func(t): return t.r == k) or (k == "aim" and aim); var c := Color(1, 1, 1, .34 if on else .13); if k == "ctx": c = Color(1, .75, .2, .45)
		if k == "pause": for d in [-6, 6]: draw_rect(Rect2(b[0] + Vector2(d - 3, -11) * S, Vector2(6, 22) * S), Color(1, 1, 1, .6)); continue
		draw_circle(b[0], b[1], Color(0, 0, 0, .22)); draw_circle(b[0], b[1], c); draw_arc(b[0], b[1], 0, TAU, 40, Color(1, 1, 1, .42), 2.2 * S, true)
		if k == "weap": weapon_icon(b[0]); continue
		if k == "phone": draw_rect(Rect2(b[0] - Vector2(10, 17) * S, Vector2(20, 34) * S), Color(1, 1, 1, .9)); draw_rect(Rect2(b[0] - Vector2(7.5, 13) * S, Vector2(15, 23) * S), Color(.08, .1, .14)); if G.life.unread > 0: draw_circle(b[0] + Vector2(22, -22) * S, 11 * S, Color(.9, .15, .1)); txt(str(mini(G.life.unread, 9)), b[0] + Vector2(22, -16) * S, 16, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
		if k == "phone": continue
		txt(b[2], b[0] + Vector2(0, 8 * S), 22 if b[2].length() > 1 else 34, Color(1, 1, 1, .92), HORIZONTAL_ALIGNMENT_CENTER, null, b[1] * 1.7)
	for t in touches.values(): if t.r == "stick": draw_circle(t.s, 86 * S, Color(1, 1, 1, .08)); draw_arc(t.s, 86 * S, 0, TAU, 40, Color(1, 1, 1, .3), 2 * S, true); draw_circle(t.s + (t.p - t.s).limit_length(86 * S), 36 * S, Color(1, 1, 1, .32))
	if not touches.values().any(func(t): return t.r == "stick") and not (G.player.car and int(G.data.set.steer) != 0): var c := Vector2(ins + 170 * S, size.y - 160 * S); draw_arc(c, 80 * S, 0, TAU, 40, Color(1, 1, 1, .16), 2 * S, true); draw_circle(c, 32 * S, Color(1, 1, 1, .10))
func weapon_icon(c: Vector2) -> void:
	var w: String = G.player.weapon; wicon(c, w, Color(1, 1, 1, .95))
	if w != "fists": var cl: int = G.player.clip.get(w, G.WEAPONS[w].mag); var am: int = G.player.ammo(); txt("%d / %d" % [mini(cl, am), maxi(am - cl, 0)], c + Vector2(0, 74) * S, 20, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
func wicon(c: Vector2, w: String, l: Color) -> void:
	var R := func(x: float, y: float, a: float, b: float): draw_rect(Rect2(c + Vector2(x, y) * S, Vector2(a, b) * S), l)
	match w:
		"fists":
			for i in 4: R.call(-19 + i * 10, -14, 8, 17)
			R.call(-19, 4, 38, 11)
		"pistol": R.call(-20, -14, 38, 10); R.call(8, -5, 10, 19)
		"smg": R.call(-22, -14, 42, 12); R.call(6, -3, 9, 15); R.call(-10, -3, 7, 21)
		"shotgun": R.call(-32, -10, 46, 5); R.call(-32, -4, 30, 4); R.call(12, -10, 20, 11)
		"revolver": R.call(-26, -13, 30, 7); R.call(-2, -15, 14, 15); R.call(10, -6, 10, 21)
		"mpistol": R.call(-20, -14, 36, 11); R.call(-2, -3, 9, 25); R.call(16, -12, 12, 4)
		"autoshot": R.call(-34, -12, 28, 6); R.call(-12, -14, 28, 12); draw_circle(c + Vector2(-2, 6) * S, 10 * S, l); R.call(16, -11, 18, 13)
		"lmg": R.call(-36, -11, 26, 5); R.call(-14, -14, 32, 13); R.call(-9, -1, 17, 15); R.call(18, -11, 17, 14); R.call(-30, -6, 4, 16)
		"minigun": R.call(-36, -14, 34, 4); R.call(-36, -8, 34, 4); R.call(-36, -2, 34, 4); R.call(-4, -17, 24, 23); R.call(4, 6, 16, 12)
		"sniper": R.call(-38, -5, 34, 4); R.call(-8, -7, 24, 8); R.call(-8, -16, 22, 6); R.call(16, -6, 20, 13)
		"grenade": draw_circle(c + Vector2(0, 4) * S, 14 * S, l); R.call(-5, -18, 10, 9); R.call(4, -17, 12, 4)
		"rpg": R.call(-26, -9, 56, 9); R.call(-38, -12, 14, 15); R.call(24, -12, 10, 15); R.call(0, 0, 7, 15)
		"rifle": R.call(-34, -9, 24, 4); R.call(-12, -13, 28, 11); R.call(-4, -3, 8, 17); R.call(14, -10, 18, 13)
func draw_mini(a: float) -> void:
	var c := mm.position + mm.size / 2; var R := mm.size.x / 2 * .95; var zoom: float = zoom_; var k := mm.size.x / (2800.0 * zoom * 2); var p: Vector3 = G.player.global_position
	var pg := PackedVector2Array(); var uv := PackedVector2Array(); var c0 := Vector2((p.x + 1400) / 2800, (p.z + 1400) / 2800)
	for i in 40: var v := Vector2.RIGHT.rotated(TAU * i / 40); pg.append(c + v * R); uv.append(c0 + v.rotated(-a) * zoom_ * .95)
	draw_circle(c, mm.size.x / 2, Color(.02, .02, .02, .92)); 
	if absf(p.x) < 1330 and p.z > -1330 and p.z < 1200: draw_colored_polygon(pg, Color.WHITE, uv, mapt)
	else:
		uv.clear(); var rc: Rect2 = G.GRIM; var tx := gmapt; if p.z < 1200: rc = Rect2(-1400, -1400, 2800, 2800); tx = mapt
		for i in 40: var v := Vector2.RIGHT.rotated(TAU * i / 40).rotated(-a) * zoom_ * .95 * 2800.0; uv.append(Vector2((p.x + v.x - rc.position.x) / rc.size.x, (p.z + v.y - rc.position.y) / rc.size.y).clamp(Vector2(.001, .001), Vector2(.999, .999)))
		draw_colored_polygon(pg, Color.WHITE, uv, tx)
	var f := func(q: Vector3) -> Vector2: return Vector2(q.x - p.x, q.z - p.z).rotated(a) * k
	var rt: PackedVector3Array = G.missions.route; var pr := Vector2.INF
	for i in rt.size():
		var q: Vector2 = f.call(rt[i])
		if pr != Vector2.INF:
			var s := clampi(int(pr.distance_to(q) / 7), 1, 60); if minf(pr.length(), q.length()) < R * 3: for j in s: var u := pr.lerp(q, float(j) / s); var v := pr.lerp(q, float(j + 1) / s); if u.length() < R and v.length() < R: draw_line(c + u, c + v, Color(.75, .3, 1, .95), 5 * S)
		pr = q
	var blip := func(w: Vector3, col: Color, r: float, edge: bool, lab := ""):
		var q: Vector2 = f.call(w); if q.length() > R - 6 * S: if not edge: return
		q = q.limit_length(R - 6 * S); draw_circle(c + q, (r + 1.5) * S, Color(0, 0, 0, .8)); draw_circle(c + q, r * S, col); if lab != "": txt(lab, c + q + Vector2(0, 6 * S), 15, Color(0, 0, 0), HORIZONTAL_ALIGNMENT_CENTER)
	for i in 2: blip.call(G.garage.door_pos(i), Color(.3, .75, 1), 8, false, "G")
	blip.call(G.party.o, Color(1, .35, .8), 7.5, false, "P")
	blip.call(G.life.yard, Color(.2, 1, .75), 7, false, "£")
	if G.life.heli.on: blip.call(G.life.heli.global_position, Color(.3, .55, 1), 8, true, "H")
	for o in G.life.rivals: if is_instance_valid(o): blip.call(o.global_position, Color(1, .35, .7), 6, true)
	for s in G.missions.shops: blip.call(s.p, {"guns": Color(1, .3, .25), "crate": Color(1, .3, .25), "spray": Color(.75, .45, 1), "pies": Color(1, .55, .5)}.get(s.t, Color(.5, .95, .55)), 6.5, false, {"guns": "!", "crate": "!", "spray": "S", "pies": "A"}.get(s.t, ""))
	if G.missions.starts.visible: blip.call(G.missions.starts.position, Color(1, .5, .15), 9, true, "K")
	if G.missions.has_tgt: blip.call(G.missions.tgt, GOLD, 8, true)
	if G.missions.has_way: blip.call(G.missions.waypoint, Color(.8, .4, 1), 8, true)
	for q in get_tree().get_nodes_in_group("foes"): blip.call(q.global_position, Color(1, .15, .1), 5, false)
	var fl := fmod(Time.get_ticks_msec() / 180.0, 2) < 1
	for q in get_tree().get_nodes_in_group("cars"): if q.mode == "cop": blip.call(q.global_position, Color(.25, .45, 1) if fl else Color(1, .2, .15), 6, true)
	for q in get_tree().get_nodes_in_group("peds"): if q.kind == "cop" and q.state == "cop": blip.call(q.global_position, Color(.35, .6, 1), 4.5, false)
	var ha: float = a - (G.player.car.global_rotation.y if G.player.car else G.player.body.rotation.y); var t := PackedVector2Array(); for v in [Vector2(0, -12), Vector2(8, 9), Vector2(0, 4), Vector2(-8, 9)]: t.append(c + v.rotated(ha) * S)
	draw_colored_polygon(t, Color.WHITE); txt("N", c + Vector2(0, -R + 2 * S).rotated(a) + Vector2(0, 7 * S), 18, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
# ---- full map
func open_map() -> void:
	if G.garage.inside: return
	touches.clear(); mt.clear(); mapv = true; mm.visible = false; get_tree().paused = true; map_c = Vector2(G.player.global_position.x, G.player.global_position.z); map_z = size.y / 1300.0
	if pause_: pause_.queue_free(); pause_ = null
func m2s(p: Vector2) -> Vector2: return (p - map_c) * map_z + size / 2
func _unhandled_input(e: InputEvent) -> void:
	if not mapv: return
	if e is InputEventScreenDrag:
		mt[e.index] = e.position
		if mt.size() >= 2:
			var k: Array = mt.keys(); var o: Vector2 = mt[k[0] if k[1] == e.index else k[1]]; var d0: float = o.distance_to(e.position - e.relative); var d1: float = o.distance_to(e.position); map_z = clampf(map_z * d1 / maxf(d0, 1), size.y / 6400.0, size.y / 260.0)
		else: map_c -= e.relative / map_z
		map_moved += e.relative.length()
	elif e is InputEventScreenTouch:
		if e.pressed:
			mt[e.index] = e.position
			if mt.size() == 1: map_moved = 0
		else:
			mt.erase(e.index)
			if map_moved < 14 * S:
				if e.position.x > size.x - 130 * S - ins and e.position.y < 110 * S: mapv = false; mt.clear(); get_tree().paused = false; return
				if e.position.x > size.x - 130 * S - ins and e.position.y > size.y - 220 * S: map_z = clampf(map_z * (1.4 if e.position.y < size.y - 110 * S else .71), size.y / 6400.0, size.y / 260.0); return
				var w = (e.position - size / 2) / map_z + map_c; var r := G.nearest_road(Vector3(w.x, 0, w.y), 2)
				if G.missions.has_way and m2s(Vector2(G.missions.waypoint.x, G.missions.waypoint.z)).distance_to(e.position) < 26 * S: G.missions.has_way = false
				elif r.e >= 0: G.missions.waypoint = r.pos; G.missions.has_way = true; Sfx.ui("click")
				G.missions.route = G.route(G.player.global_position, G.missions.tgt if G.missions.has_tgt else G.missions.waypoint) if G.missions.has_tgt or G.missions.has_way else PackedVector3Array()
	elif e is InputEventKey and e.pressed and e.keycode in [KEY_M, KEY_ESCAPE]: mapv = false; get_tree().paused = false
func draw_map() -> void:
	var z := size; draw_rect(Rect2(Vector2.ZERO, z), Color(.19, .225, .18)); draw_texture_rect(gmapt, Rect2(m2s(G.GRIM.position), G.GRIM.size * map_z), false); var o := m2s(Vector2(-1400, -1400)); draw_texture_rect_region(mapt, Rect2(o, Vector2(2800, 2606) * map_z), Rect2(0, 0, mapt.get_width(), mapt.get_height() * 2606.0 / 2800.0)); if false: draw_texture_rect(mapt, Rect2(o, Vector2.ONE * 2800 * map_z), false); var rt: PackedVector3Array = G.missions.route; for i in rt.size() - 1: draw_line(m2s(Vector2(rt[i].x, rt[i].z)), m2s(Vector2(rt[i + 1].x, rt[i + 1].z)), Color(.75, .3, 1), 6 * S, true)
	if map_z > .42 * S:
		var used: Array = []
		for e in G.edges:
			if e.l * map_z < 70 * S or e.c == "V": continue
			var i: int = e.p.size() / 2; var a := m2s(Vector2(e.p[maxi(i - 1, 0)].x, e.p[maxi(i - 1, 0)].z)); var b := m2s(Vector2(e.p[i].x, e.p[i].z)); var c := (a + b) / 2; if not Rect2(Vector2.ZERO, z).has_point(c): continue
			var ok := true; for u in used: if u.distance_to(c) < 85 * S: ok = false; break
			if not ok: continue
			used.append(c); var an := (b - a).angle(); if absf(an) > PI / 2: an += PI
			draw_set_transform(c, an); txt(e.n, Vector2(0, 6 * S), 17, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER, font); draw_set_transform(Vector2.ZERO)
	var bl := func(p: Vector3, col: Color, t: String): var q := m2s(Vector2(p.x, p.z)); draw_circle(q, 13 * S, Color(0, 0, 0, .85)); draw_circle(q, 11 * S, col); txt(t, q + Vector2(0, 7 * S), 18, Color.BLACK, HORIZONTAL_ALIGNMENT_CENTER)
	for i in 2: bl.call(G.garage.door_pos(i), Color(.3, .75, 1), "G")
	bl.call(G.party.o, Color(1, .35, .8), "P")
	bl.call(G.life.yard, Color(.2, 1, .75), "£")
	for s in G.missions.shops: bl.call(s.p, {"guns": Color(1, .3, .25), "crate": Color(1, .3, .25), "spray": Color(.75, .45, 1), "pies": Color(1, .55, .5)}.get(s.t, Color(.5, .95, .55)), {"guns": "!", "crate": "!", "spray": "S", "pies": "A", "clothes": "C"}.get(s.t, "F"))
	if G.missions.starts.visible: bl.call(G.missions.starts.position, Color(1, .5, .15), "K")
	if G.missions.has_tgt: bl.call(G.missions.tgt, GOLD, "X")
	if G.missions.has_way: bl.call(G.missions.waypoint, Color(.8, .4, 1), "")
	var pq := m2s(Vector2(G.player.global_position.x, G.player.global_position.z)); var t := PackedVector2Array(); for v in [Vector2(0, -18), Vector2(12, 13), Vector2(0, 6), Vector2(-12, 13)]: t.append(pq + v.rotated(-G.player.yaw) * S)
	draw_colored_polygon(t, Color.WHITE); draw_rect(Rect2(0, 0, z.x, 58 * S), Color(0, 0, 0, .55)); txt("GRIMSARGH" if G.area(G.player.global_position) == "grim" else "LONGRIDGE", Vector2(ins + 26 * S, 42 * S), 34, GOLD); txt("G  Tunnel garage     £  Export yard     K  Job     A  Andertons     !  Guns     S  Respray     C  Clothes     F  Food     P  Party     Tap a road to set a route", Vector2(ins + 230 * S, 38 * S), 19, Color(.9, .9, .9), HORIZONTAL_ALIGNMENT_LEFT, font, z.x - 420 * S - ins)
	txt("✕", Vector2(z.x - ins - 50 * S, 44 * S), 40, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER); for q in [["+", 165], ["−", 65]]: var c := Vector2(z.x - ins - 60 * S, z.y - q[1] * S); draw_circle(c, 36 * S, Color(0, 0, 0, .6)); txt(q[0], c + Vector2(0, 14 * S), 44, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	txt("© OpenStreetMap contributors · Contains OS data © Crown copyright and database right 2020 · © Environment Agency 2022 (OGL) · People: MakeHuman (CC0)", Vector2(ins + 14 * S, z.y - 10 * S), 14, Color(1, 1, 1, .7), HORIZONTAL_ALIGNMENT_LEFT, font)
# ---- menus
func close_menu() -> void: if menu_: menu_.queue_free(); menu_ = null
func menu(title: String, sub: String, items: Array, back := Callable()) -> void:
	close_menu(); touches.clear(); fire = false; move = Vector2.ZERO; gas = 0; brake = 0; menu_ = PanelContainer.new(); menu_.theme = th; add_child(menu_); var W := minf(520 * S, size.x * .42); menu_.position = Vector2(size.x - W - ins - 24 * S, 24 * S); menu_.size = Vector2(W, size.y - 48 * S); menu_.custom_minimum_size = menu_.size
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", int(8 * S)); menu_.add_child(v); var l := Label.new(); l.text = title; l.add_theme_font_override("font", bold); l.add_theme_font_size_override("font_size", int(34 * S)); l.add_theme_color_override("font_color", GOLD); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(l)
	if sub != "": var s := Label.new(); s.text = sub; s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; s.add_theme_font_size_override("font_size", int(21 * S)); s.add_theme_color_override("font_color", Color(.78, .8, .84)); v.add_child(s)
	var sc := ScrollContainer.new(); sc.size_flags_vertical = SIZE_EXPAND_FILL; sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; v.add_child(sc); var li := VBoxContainer.new(); li.size_flags_horizontal = SIZE_EXPAND_FILL; li.add_theme_constant_override("separation", int(6 * S)); sc.add_child(li)
	for i in items:
		var b := Button.new(); b.custom_minimum_size.y = 62 * S; b.mouse_filter = MOUSE_FILTER_PASS; b.focus_mode = FOCUS_NONE; b.pressed.connect(func(): Sfx.ui("click"); i.f.call()); li.add_child(b); var h := HBoxContainer.new(); h.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, int(16 * S)); h.mouse_filter = MOUSE_FILTER_IGNORE; b.add_child(h)
		if i.has("c"): var cr := ColorRect.new(); cr.color = i.c.linear_to_srgb(); cr.custom_minimum_size = Vector2(70, 10) * S; cr.mouse_filter = MOUSE_FILTER_IGNORE; h.add_child(cr)
		var a := Label.new(); a.text = "  " + i.t if i.has("c") else i.t; a.add_theme_font_override("font", bold); a.add_theme_font_size_override("font_size", int(23 * S)); a.size_flags_horizontal = SIZE_EXPAND_FILL; h.add_child(a); var c := Label.new(); c.text = i.s; c.add_theme_font_size_override("font_size", int(20 * S)); c.add_theme_color_override("font_color", Color(.65, .88, .62)); h.add_child(c)
		if i.has("b"): a.add_theme_font_size_override("font_size", int(17 * S)); a.add_theme_color_override("font_color", GOLD); a.size_flags_vertical = SIZE_SHRINK_BEGIN; var bl := Label.new(); bl.text = i.b; bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; bl.add_theme_font_size_override("font_size", int(20 * S)); bl.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, int(16 * S)); bl.offset_top = 38 * S; bl.mouse_filter = MOUSE_FILTER_IGNORE; b.add_child(bl); b.custom_minimum_size.y = 104 * S
	var x := Button.new(); x.text = "BACK" if back.is_valid() else "CLOSE"; x.add_theme_font_override("font", bold); x.custom_minimum_size.y = 58 * S; x.focus_mode = FOCUS_NONE; x.pressed.connect(close_or_back.bind(back)); v.add_child(x)
func close_or_back(back: Callable) -> void:
	var was: bool = pause_ != null
	close_menu()
	if back.is_valid(): back.call()
	elif was: toggle_pause()
	elif G.garage.preview: G.garage.preview.queue_free(); G.garage.preview = null
func toggle_pause() -> void:
	if mapv: mapv = false; get_tree().paused = false; return
	if menu_:
		close_menu()
		if not pause_: return
	if pause_: pause_.queue_free(); pause_ = null; get_tree().paused = false; G.save_game(); return
	get_tree().paused = true; pause_ = Control.new(); add_child(pause_); show_settings()
func show_settings() -> void:
	var s: Dictionary = G.data.set; var cyc := func(k: String, n: int): s[k] = (int(s[k]) + 1) % n; G.main.apply_gfx(); show_settings()
	var st: Dictionary = G.data.stats
	menu("PAUSED", "%d cars nicked   ·   %.1f km driven   ·   mission %d of 8" % [st.stolen, st.km, mini(int(G.data.mission) + 1, 8)], [
		{"t": "RESUME", "s": "", "f": func(): toggle_pause()}, {"t": "MAP", "s": "", "f": func(): close_menu(); pause_.queue_free(); pause_ = null; get_tree().paused = false; open_map()},
		{"t": "GRAPHICS", "s": ["LOW", "MEDIUM", "HIGH", "ULTRA"][int(s.gfx)], "f": func(): cyc.call("gfx", 4)}, {"t": "TRAFFIC AND PEOPLE", "s": ["QUIET", "BUSY", "PACKED"][int(s.get("busy", 1))], "f": func(): s.busy = (int(s.get("busy", 1)) + 1) % 3; show_settings()}, {"t": "STEERING", "s": ["STICK", "BUTTONS", "TILT"][int(s.steer)], "f": func(): cyc.call("steer", 3)},
		{"t": "UPDATE ITSELF", "s": "ON" if s.get("upd", true) else "OFF", "f": func(): s.upd = not s.get("upd", true); show_settings()}, {"t": "LOOK SPEED", "s": "%.1f" % s.sens, "f": func(): s.sens = fmod(s.sens + .25 - .5, 2.0) + .5; show_settings()}, {"t": "SOUND", "s": "%d%%" % int(s.vol * 100), "f": func(): s.vol = 0.0 if s.vol >= 1 else s.vol + .25; G.main.apply_gfx(); show_settings()}, {"t": "RADIO VOLUME", "s": "%d%%" % int(s.music * 100), "f": func(): s.music = 0.0 if s.music >= 1 else s.music + .2; show_settings()},
		{"t": "VIBRATION", "s": "ON" if s.get("vib", false) else "OFF", "f": func(): s.vib = not s.get("vib", false); show_settings()}, {"t": "SKIP TIME", "s": "+3 hours", "f": func(): G.hour = fmod(G.hour + 3, 24); G.world.sky_t = 0}, {"t": "CHANGE WEATHER", "s": "", "f": func(): G.world.wx = -1}, {"t": "ABANDON MISSION", "s": "", "f": func(): G.missions.fail("Couldn't be bothered"); toggle_pause()}, {"t": "START AGAIN", "s": "Wipes your save", "f": func(): wipe()}])
func wipe() -> void: menu("START AGAIN?", "Every car, every pound, gone.", [{"t": "YES, WIPE IT", "s": "", "f": func(): DirAccess.remove_absolute("user://save.json"); G.data.money = 750; G.data.owned = []; G.data.mission = 0; G.data.weapons = {"fists": 1, "pistol": 72, "smg": 180, "shotgun": 24}; G.save_game(); get_tree().paused = false; get_tree().quit()}], show_settings)
