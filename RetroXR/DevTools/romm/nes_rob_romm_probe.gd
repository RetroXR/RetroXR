## Fetches R.O.B.'s two games (Gyromite, Stack-Up) from the owner's RomM server
## through the game's own path: the NES platform synced into the index, each game
## found by name and downloaded by RommDownloader. Prints where each landed, as
## `[robromm] PATH <name> <path>`, for the R.O.B. probes to use.
##   godot --headless --path RetroXR res://DevTools/romm/nes_rob_romm_probe.tscn [-- --pick=Gyromite --pick=Stack-Up]
extends Node

const SID := "nes"
var _picks: Array[String] = []
var _done := {}
var _fails := 0


func _ok(c: bool, m: String) -> void:
	print("[robromm] %s  %s" % ["PASS" if c else "FAIL", m])
	if not c:
		_fails += 1


func _ready() -> void:
	get_tree().create_timer(900.0).timeout.connect(func() -> void:
		print("[robromm] TIMEOUT")
		get_tree().quit(1))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pick="):
			_picks.append(a.substr(7))
	if _picks.is_empty():
		_picks = ["Gyromite", "Stack-Up"]
	for i in 5:
		await get_tree().process_frame
	Library.ensure()
	var cfg: RommConfig = Library.romm_config
	_ok(cfg != null and cfg.is_configured(), "RomM is set up")
	if cfg == null or not cfg.is_configured():
		get_tree().quit(1)
		return
	var rows: Array = RommCatalog.read_rows(SID)
	if not _has_all(rows):
		var pv: Variant = cfg.cached_platforms.get(SID)
		var pid := int((pv as Dictionary).get("id", 0)) if pv is Dictionary else 0
		print("[robromm] %d rows; syncing the NES platform (RomM id %d)" % [rows.size(), pid])
		var synced := [false]
		Library.romm_catalog.sync_finished.connect(func(_s: String, ok: bool, added: int, _r: int, err: String) -> void:
			print("[robromm] sync finished ok=%s added=%d %s" % [ok, added, err])
			synced[0] = true)
		_ok(Library.romm_catalog.sync_platform(SID, pid, true), "the NES platform sync starts")
		var ts := Time.get_ticks_msec()
		while not synced[0] and Time.get_ticks_msec() - ts < 300000:
			await get_tree().process_frame
		rows = RommCatalog.read_rows(SID)
	print("[robromm] %d NES rows in the RomM index" % rows.size())
	var dl: RommDownloader = Library.romm_downloader
	dl.download_finished.connect(func(id: int, ok: bool, path: String, err: String) -> void:
		_done[id] = [ok, path, err])
	for pick in _picks:
		var row := _find(rows, pick)
		_ok(not row.is_empty(), "%s is in the RomM index (%s)" % [pick, row.get("fs_name", "-")])
		if row.is_empty():
			continue
		var id := int(row.get("id", 0))
		var path: String = Library.romm_cache.cached_path_for_rom(SID, id)
		if path.is_empty() or not FileAccess.file_exists(path):
			dl.enqueue(row, SID)
			var t0 := Time.get_ticks_msec()
			while not _done.has(id) and Time.get_ticks_msec() - t0 < 120000:
				await get_tree().process_frame
			var res: Array = _done.get(id, [false, "", "timed out"])
			_ok(bool(res[0]), "%s downloads (%s)" % [pick, res[2] if not res[0] else res[1]])
			path = str(res[1])
		print("[robromm] PATH %s %s" % [pick, ProjectSettings.globalize_path(path)])
	get_tree().quit(1 if _fails > 0 else 0)


func _has_all(rows: Array) -> bool:
	for p in _picks:
		if _find(rows, p).is_empty():
			return false
	return not rows.is_empty()


## The USA release when there is one, else the first name containing the pick.
func _find(rows: Array, pick: String) -> Dictionary:
	var best: Dictionary = {}
	for r: Dictionary in rows:
		var fs := str(r.get("fs_name", ""))
		if not fs.to_lower().contains(pick.to_lower()):
			continue
		if best.is_empty() or ("(USA" in fs and not "(USA" in str(best.get("fs_name", ""))):
			best = r
	return best
