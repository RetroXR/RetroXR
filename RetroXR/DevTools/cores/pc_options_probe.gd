## Is every option value the modular PC can pin one the REAL dosbox_pure offers?
##
## pc_build_tests holds PcPartCatalog to the vocabulary read out of the core's binary; this asks the core's own option table
## (peeked, a dlopen and no emulation) instead, for every part in the catalog and every memory size PcBuild can produce, so
## a core update that drops a value shows up here and not as a core that quietly keeps its default.
##
##     "$godot" --headless --path RetroXR res://DevTools/cores/pc_options_probe.tscn [-- --root=<core root>]
extends Node


func _ready() -> void:
	var root := CoreDownloadManager.default_core_root()
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("--root="):
			root = String(a).trim_prefix("--root=")
	var peeked: Dictionary = CoreOptionsStore.peek(root, "dosbox_pure")
	var defs: Dictionary = peeked.get("definitions", {})
	if defs.is_empty():
		print("[pcopt] FAIL no dosbox_pure option table under %s" % root)
		get_tree().quit(1)
		return
	var offered := {}
	for k: String in defs:
		var vals := PackedStringArray()
		for v: Variant in (defs[k] as Object).GetValues():
			vals.append(str((v as Object).GetValue()))
		offered[k] = vals
	var wanted := {}   # key -> {value: [who, ...]}
	for id: String in PcPartCatalog.ids():
		var b := PcBuild.make("board_p6", "", [], [], [])
		match PcPartCatalog.kind_of(id):
			"cpu":
				b["cpu"] = id
			"video", "voodoo", "sound":
				b["cards"] = [id]
			_:
				continue
		b["board"] = "board_p6"
		b["ram"] = ["ram_dimm_32"]
		# Needs a video card and a CPU to produce options at all; fill what the part does not bring.
		if str(b["cpu"]).is_empty():
			b["cpu"] = "cpu_piii_500"
		if not (b["cards"] as Array).has("video_s3_trio64") and PcPartCatalog.kind_of(id) != "video":
			(b["cards"] as Array).append("video_s3_trio64")
		_collect(wanted, PcBuild.options(b), id)
	for mb: int in [4, 8, 16, 32, 48, 64, 96, 128, 224, 256, 512]:
		_collect(wanted, {"dosbox_pure_memory_size": PcBuild.memory_option(mb)}, "%d MB" % mb)
	var bad := 0
	var keys := wanted.keys()
	keys.sort()
	for k: String in keys:
		if not offered.has(k):
			print("[pcopt] FAIL the core has no option '%s' (%s)" % [k, wanted[k]])
			bad += 1
			continue
		var values: Array = (wanted[k] as Dictionary).keys()
		values.sort()
		for v: String in values:
			var ok := (offered[k] as PackedStringArray).has(v)
			print("[pcopt] %s %s = %s  (%s)" % ["ok  " if ok else "FAIL", k, v, ", ".join(PackedStringArray((wanted[k] as Dictionary)[v]))])
			if not ok:
				bad += 1
	print("[pcopt] RESULT %d bad" % bad)
	get_tree().quit(1 if bad > 0 else 0)


func _collect(wanted: Dictionary, options: Dictionary, who: String) -> void:
	for k: String in options:
		var per: Dictionary = wanted.get(k, {})
		var v := str(options[k])
		var list: Array = per.get(v, [])
		list.append(who)
		per[v] = list
		wanted[k] = per
