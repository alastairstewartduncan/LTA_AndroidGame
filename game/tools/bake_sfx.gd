extends SceneTree
func _init() -> void:
	var src: String = OS.get_cmdline_user_args()[0] + "/snd/"; var ix: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(src + "snd.json")); var s := {}
	for n in ix:
		var w := AudioStreamWAV.new(); w.format = AudioStreamWAV.FORMAT_16_BITS; w.mix_rate = 22050; w.data = FileAccess.get_file_as_bytes(src + n + ".pcm")
		if int(ix[n][1]) == 1: w.loop_mode = AudioStreamWAV.LOOP_FORWARD; w.loop_end = int(ix[n][0]) - 1
		s[n] = w
	var r := Resource.new(); r.set_meta("s", s); print("saved ", ResourceSaver.save(r, "res://data/sfx.res", ResourceSaver.FLAG_COMPRESS), " ", s.size()); quit()
