## restella_live_probe -- the reStella client's off-thread pipeline against the REAL station, over HTTPS.
##
##   "$godot" --headless --path RetroXR res://DevTools/net/restella_live_probe.tscn -- [--roms=<dir>] [--bios=<dir>]
##
## A probe, not a suite: it needs the network. It runs ReStellaRefresh with ReStellaHttps on a worker, exactly as
## ReStellaService does, into a scratch cache (never user://restella), then a second time with the network refused
## (the cache must answer), and prints [probe] lines: what was fetched, the week, the counts, the pamphlet's size.
## `--roms` points it at a folder of the player's own dumps to see the hash matching on real files; nothing is
## uploaded (no request carries anything but the public file's path).
extends Node

var _p: Dictionary = {}


func _ready() -> void:
	get_tree().create_timer(240.0).timeout.connect(func() -> void:
		print("[probe] TIMEOUT")
		get_tree().quit(2))
	var roms := ""
	var bios := ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--roms="):
			roms = a.trim_prefix("--roms=")
		elif a.begins_with("--bios="):
			bios = a.trim_prefix("--bios=")
	var scratch := OS.get_cache_dir().path_join("restella_live_probe_%d" % Time.get_ticks_usec())
	_p = {"dir": scratch.path_join("cache"), "now": int(Time.get_unix_time_from_system()),
		"bias": int(Time.get_time_zone_from_system().get("bias", 0)), "sync": true, "status": true, "pamphlet": true,
		"tuned": true, "armed": false, "rom_dirs": PackedStringArray([roms]) if not roms.is_empty() else PackedStringArray(),
		"system_dir": bios, "romm_files": [], "memo_path": scratch.path_join("hashes.json"),
		"pamphlet_path": scratch.path_join("restella/guide.epub")}
	var began := Time.get_ticks_msec()
	var https := ReStellaHttps.new(ReStellaSchedule.BASE_URL)
	var task := WorkerThreadPool.add_task(func() -> void:
		var r := ReStellaRefresh.run(_p, https.fetch)
		https.close()
		_done.call_deferred(r, began, "online"))
	_wait(task)


func _wait(task: int) -> void:
	while not WorkerThreadPool.is_task_completed(task):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(task)


func _done(r: Dictionary, began: int, leg: String) -> void:
	var sync: Dictionary = r["sync"]
	var status: Dictionary = r["status"]
	print("[probe] %s leg in %d ms (worker; the main thread kept drawing frames)" % [leg, Time.get_ticks_msec() - began])
	print("[probe] sync ok=%s offline=%s fetched=%s failed=%s error=%s" % [sync.get("ok"), sync.get("offline"),
		sync.get("fetched"), sync.get("failed"), sync.get("error")])
	print("[probe] week %s, has_schedule=%s, fallback=%s" % [status["info"]["week"], status["info"]["has_schedule"],
		status["info"]["fallback"]])
	print("[probe] programmes %s, bios %s" % [status["summary"], ReStellaStatus.state_word(int(status["bios"]["state"]))])
	print("[probe] warning: '%s'" % status["warning"])
	for row: Array in (status["rows"] as Array).slice(0, 6):
		print("[probe] panel  %s: %s" % [row[0], row[1]])
	var pam: Dictionary = r["pamphlet"]
	print("[probe] pamphlet ok=%s bytes=%d" % [pam.get("ok"), FileAccess.get_size(str(pam.get("path", "")))])
	if leg == "online":
		# The same again with every request refused: the cache alone must answer.
		var offline_began := Time.get_ticks_msec()
		_p["force"] = true
		var task := WorkerThreadPool.add_task(func() -> void:
			var r2 := ReStellaRefresh.run(_p, func(_rel: String) -> Dictionary:
				return {"ok": false, "error": "network refused by the probe"})
			_done.call_deferred(r2, offline_began, "offline"))
		_wait(task)
		return
	print("[probe] DONE")
	get_tree().quit(0)
