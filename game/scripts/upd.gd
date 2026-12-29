extends Node
# Keeps the game up to date. Loaded before anything else: puts the last downloaded update over the built-in files, then asks GitHub
# whether there is a newer one. Updates carry only the files that changed, are checked against their SHA-256, and are taken off again by
# themselves if the game fails to start with them three times running. Never needed to play: no signal, no update, same game.
const FEED := "https://raw.githubusercontent.com/alastairstewartduncan/LTA_AndroidGame/main/"
const LIST := "update/latest.json"
const DIR := "user://upd/"
var base := {"code": 0, "name": "?"}; var now := {"code": 0, "name": "?"}   # as installed, and as running
var st := {}                                                              # {file, code, name, base, sha, tries, skip}
var state := "idle"      # idle, checking, getting, ready, current, offline, full, off
var got := 0; var size := 0; var next_ := {}; var undone := ""; var http: HTTPRequest; var feed := FEED
func _init() -> void:
	var a := OS.get_cmdline_user_args(); for i in a.size(): if a[i].begins_with("feed="): feed = a[i].trim_prefix("feed=")
	base = read("res://data/version.json", base); now = base.duplicate(); st = read(DIR + "state.json", {})
	if st.get("file", "") == "": return
	var f: String = DIR + str(st.file)
	if int(st.get("code", 0)) <= int(base.code) or int(st.get("base", -1)) != int(base.code) or not FileAccess.file_exists(f): forget(); return # a newer full game has been installed over it
	if int(st.get("tries", 0)) >= 3: undone = str(st.get("name", "")); st.skip = int(st.code); forget(); return
	st.tries = int(st.get("tries", 0)) + 1; save()
	if ProjectSettings.load_resource_pack(f, true): now = read("res://data/version.json", {"code": st.code, "name": st.name})
	else: st.skip = int(st.code); forget()
func read(p: String, d: Dictionary) -> Dictionary: var v = JSON.parse_string(FileAccess.get_file_as_string(p)) if FileAccess.file_exists(p) else null; return v if v is Dictionary else d
func save() -> void: DirAccess.make_dir_recursive_absolute(DIR); var f := FileAccess.open(DIR + "state.json", FileAccess.WRITE); if f: f.store_string(JSON.stringify(st)); f.close()
func forget() -> void: if st.get("file", "") != "": DirAccess.remove_absolute(DIR + str(st.file)); st.erase("file"); st.erase("tries"); save()
func good() -> void: if st.get("file", "") != "" and int(st.get("tries", 0)) > 0: st.tries = 0; save() # the game got going, so this update is sound
func ver() -> String: return str(now.name)
func check() -> void: # runs beside the start screen, never in its way
	if state != "idle": return
	state = "checking"; http = HTTPRequest.new(); http.timeout = 12; http.use_threads = true; add_child(http); var b := await fetch(feed + LIST + "?t=%d" % int(Time.get_unix_time_from_system() / 60)); var v = JSON.parse_string(b.get_string_from_utf8()) if not b.is_empty() else null
	if not v is Dictionary: state = "offline"; return
	if int(v.get("code", 0)) <= int(now.code) or int(v.get("code", 0)) == int(st.get("skip", -1)): state = "current"; return
	next_ = v; var q = v.get("packs", {}).get(str(int(base.code)))
	if not q is Dictionary: state = "full"; return # built on a newer engine: needs the whole app
	await grab(q, v)
func fetch(u: String, to := "") -> PackedByteArray:
	http.download_file = to; if http.request(u) != OK: return PackedByteArray()
	var r: Array = await http.request_completed; if r[0] != HTTPRequest.RESULT_SUCCESS or r[1] != 200: return PackedByteArray()
	return r[3] if to == "" else PackedByteArray([1])
func grab(q: Dictionary, v: Dictionary) -> void:
	state = "getting"; size = int(q.size); got = 0; http.timeout = 0; DirAccess.make_dir_recursive_absolute(DIR); var name_ := "u%d.pck" % int(v.code); var out := FileAccess.open(DIR + "new.tmp", FileAccess.WRITE); if out == null: state = "offline"; return
	for p in q.files:
		var ok := false
		for go in 3:
			if not (await fetch(feed + str(p), DIR + "part.tmp")).is_empty(): ok = true; break
			await get_tree().create_timer(1.5).timeout
		if not ok: out.close(); clean(); state = "offline"; return
		var f := FileAccess.open(DIR + "part.tmp", FileAccess.READ); while f.get_position() < f.get_length(): out.store_buffer(f.get_buffer(1 << 20))
		got += f.get_length(); f.close()
	out.close()
	if FileAccess.get_sha256(DIR + "new.tmp") != str(q.sha256): clean(); state = "offline"; return
	if st.get("file", "") != "" and str(st.file) != name_: st.old = st.file
	DirAccess.rename_absolute(DIR + "new.tmp", DIR + name_); st.merge({"file": name_, "code": int(v.code), "name": str(v.name), "base": int(base.code), "tries": 0}, true); save(); clean(); state = "ready"
func clean() -> void:
	for f in ["part.tmp", "new.tmp"]: if FileAccess.file_exists(DIR + f): DirAccess.remove_absolute(DIR + f)
func done() -> int: return got + (http.get_downloaded_bytes() if http and state == "getting" else 0)
func line() -> String: # one line for the start screen
	match state:
		"checking": return "Version %s   ·   checking for updates..." % ver()
		"getting": return "Updating to %s   ·   %.0f of %.0f MB" % [next_.get("name", ""), done() / 1048576.0, maxf(size / 1048576.0, 1)]
		"ready": return "Updated to %s. Starting it now..." % next_.get("name", "")
		"current": return "Version %s   ·   up to date" % ver()
		"full": return "Version %s   ·   version %s needs the full app installing again" % [ver(), next_.get("name", "")]
		"off": return "Version %s   ·   updates are switched off" % ver()
	return "Version %s" % ver() + ("   ·   update %s would not start, so it was taken off" % undone if undone != "" else "")
func restart() -> void:
	if st.has("old"): DirAccess.remove_absolute(DIR + str(st.old)); st.erase("old"); save()
	G.crumb("clean"); OS.set_restart_on_exit(true, OS.get_cmdline_args() if not OS.has_feature("mobile") else PackedStringArray()); get_tree().quit()
