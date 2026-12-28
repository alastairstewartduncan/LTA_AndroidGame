extends Node
# Plays the synthesised sound bank (tools/7_sound.py -> data/sfx.res).
const SR := 22050
var s := {}
var pool: Array[AudioStreamPlayer3D] = []; var pi_ := 0
var uip: Array[AudioStreamPlayer] = []; var ui_i := 0
var eng := AudioStreamPlayer.new(); var eng2 := AudioStreamPlayer.new(); var sk := AudioStreamPlayer.new(); var amb := AudioStreamPlayer.new(); var rainp := AudioStreamPlayer.new(); var sir := AudioStreamPlayer3D.new(); var mus := AudioStreamPlayer.new()
var skt := 0.0
var stations := ["Off", "Fell FM", "Radio Ribble", "Beacon Beats"]
var station := 1
var tracks := {}
var made := false
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 14: var p := AudioStreamPlayer3D.new(); p.unit_size = 7; p.max_distance = 140; p.attenuation_filter_cutoff_hz = 9000; add_child(p); pool.append(p)
	for i in 5: var p := AudioStreamPlayer.new(); add_child(p); uip.append(p)
	for p in [eng, eng2, sk, amb, rainp, mus]: add_child(p)
	add_child(sir); sir.unit_size = 16; sir.max_distance = 260
	s = load("res://data/sfx.res").get_meta("s")
	# Godot plays the sample AT loop_end, so it must be inside the data. One past the end reads memory that is not ours and can kill the game (the siren did).
	for w: AudioStreamWAV in s.values(): if w.loop_mode != AudioStreamWAV.LOOP_DISABLED: w.loop_end = mini(w.loop_end, w.data.size() / 2 - 1)
	tracks = {1: s.song1, 2: s.song2, 3: s.song3}; made = true; ready2()
func ready2() -> void: eng.stream = s.eng; eng2.stream = s.eng2; sk.stream = s.skid; amb.stream = s.amb; rainp.stream = s.rain; sir.stream = s.siren; amb.volume_db = -26; amb.play()
func play3d(n: String, at: Vector3, db := 0.0) -> void:
	if not made or not s.has(n): return
	pi_ = (pi_ + 1) % pool.size(); var p := pool[pi_]; p.stream = s[n]; p.volume_db = db; p.pitch_scale = randf_range(.93, 1.07); p.global_position = at; p.play()
func ui(n: String) -> void:
	if not made or not s.has(n): return
	ui_i = (ui_i + 1) % 5; uip[ui_i].stream = s[n]; uip[ui_i].volume_db = -6; uip[ui_i].play()
func gun(w: String, at: Vector3) -> void: play3d(G.WEAPONS.get(w, {}).get("snd", w), at, 2)
func radio() -> void: ui("radio")
func skid(_c) -> void: skt = .15
func start_radio() -> void: if made and station > 0: mus.stream = tracks[station]; mus.volume_db = linear_to_db(maxf(G.data.set.music, .001)) - 9; mus.play()
func stop_radio() -> void: mus.stop()
func next_station() -> void: station = (station + 1) % 4; mus.stop(); start_radio(); G.toast.emit("Radio: " + stations[station], false)
func _process(dt: float) -> void:
	if not made or G.player == null: return
	var c = G.player.car; var pz := get_tree().paused
	if c and is_instance_valid(c) and not pz:
		if not eng.playing: eng.play(); eng2.play()
		var r: float = c.rpm; var big: float = clampf(c.spec[2] / 400.0, .1, 1.1); eng.pitch_scale = clampf(.55 + r * 1.9, .4, 3) * (1.15 - big * .3); eng2.pitch_scale = eng.pitch_scale; eng.volume_db = -15 + r * 5; eng2.volume_db = -30 + r * 13 * (.6 + big * .5) + absf(c.thr) * 4
	elif eng.playing: eng.stop(); eng2.stop()
	skt -= dt; if skt > 0 and not pz: if not sk.playing: sk.play(); sk.volume_db = -13
	if skt <= 0 and sk.playing: sk.stop()
	if G.rain > .08 and not G.garage.inside: if not rainp.playing: rainp.play()
	if rainp.playing: rainp.volume_db = -30 + G.rain * 16; if G.rain <= .08 or G.garage.inside: rainp.stop()
	if Engine.get_process_frames() % 20 == 0:
		var b = null; var bd := 260.0
		for q in get_tree().get_nodes_in_group("cars"): if q.siren and not q.dead: var d: float = q.global_position.distance_to(G.player.global_position); if d < bd: bd = d; b = q
		if b: sir.global_position = b.global_position; if not sir.playing: sir.play()
		elif sir.playing: sir.stop()
	if G.hud.horn: G.hud.horn = false; if c: play3d("horn", c.global_position, 2)
