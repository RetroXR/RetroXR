## Can retroXR download a core we publish? Asks the way CoreDownloadManager
## does, without touching the player's core folder (the manager installs into
## DataPaths.libretro_root(), which this must not overwrite):
##
##   - api_url: the newest release's tag, which the manager offers updates by,
##     must be the row's known_tag (or the app offers a different build)
##   - base_url + every platform's asset name from the row ({arch} filled in for
##     both Macs) must answer 200 at /releases/latest/download/
##   - this platform's asset is downloaded and unzipped into --out, and the
##     library inside it named, so it can be loaded from there
##
##   "$godot" --headless --path RetroXR res://DevTools/cores/core_release_probe.tscn \
##       -- --core=flycast --out=C:/scratch/release
##
## A probe: it needs the network. Exits 0 when every check passes.
extends Node

var core := "flycast"
var out_dir := ""
var failures := 0


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--core="):
			core = arg.trim_prefix("--core=")
		elif arg.begins_with("--out="):
			out_dir = arg.trim_prefix("--out=")
	get_tree().create_timer(300.0).timeout.connect(func() -> void:
		print("[release] timed out")
		get_tree().quit(3))
	if not CoreSources.has(core):
		print("[release] %s is not one of our cores" % core)
		get_tree().quit(2)
		return
	await _check_latest_tag()
	await _check_assets()
	if not out_dir.is_empty():
		await _download_here()
	print("[release] %s: %s" % [core, "PASS" if failures == 0 else "FAIL (%d)" % failures])
	get_tree().quit(0 if failures == 0 else 1)


func _check(ok: bool, what: String) -> void:
	print("[release] %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		failures += 1


func _fetch(url: String, headers: PackedStringArray, method := HTTPClient.METHOD_GET,
		to_file := "") -> Array:
	var http := HTTPRequest.new()
	http.use_threads = true
	http.max_redirects = 8
	if not to_file.is_empty():
		http.download_file = to_file
	add_child(http)
	var err := http.request(url, headers, method)
	if err != OK:
		http.queue_free()
		return [ERR_CANT_CONNECT, 0, PackedByteArray()]
	var r: Array = await http.request_completed
	http.queue_free()
	return [r[0], r[1], r[3]]


func _check_latest_tag() -> void:
	var r := await _fetch(CoreSources.api_url(core),
		PackedStringArray(["User-Agent: retroXR", "Accept: application/vnd.github+json"]))
	var tag := ""
	if int(r[0]) == HTTPRequest.RESULT_SUCCESS and int(r[1]) == 200:
		var parsed: Variant = JSON.parse_string((r[2] as PackedByteArray).get_string_from_utf8())
		if parsed is Dictionary:
			tag = str((parsed as Dictionary).get("tag_name", ""))
	_check(tag == CoreSources.version_of(core),
		"newest release %s, known_tag %s" % [tag, CoreSources.version_of(core)])


func _check_assets() -> void:
	var assets: Dictionary = CoreSources.SOURCES[core].get("assets", {})
	for platform: String in assets:
		var names: Array[String] = []
		var name := str(assets[platform])
		if name.contains("{arch}"):
			names.append(name.replace("{arch}", "arm64"))
			names.append(name.replace("{arch}", "x86_64"))
		else:
			names.append(name)
		for n: String in names:
			var r := await _fetch(CoreSources.base_url(core) + n,
				PackedStringArray(["User-Agent: retroXR"]), HTTPClient.METHOD_HEAD)
			_check(int(r[0]) == HTTPRequest.RESULT_SUCCESS and int(r[1]) == 200,
				"%s %s -> HTTP %d" % [platform, n, int(r[1])])


func _download_here() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	var asset := CoreSources.asset_for(core)
	var zip_path := out_dir.path_join(asset)
	var r := await _fetch(CoreSources.base_url(core) + asset,
		PackedStringArray(["User-Agent: retroXR"]), HTTPClient.METHOD_GET, zip_path)
	_check(int(r[0]) == HTTPRequest.RESULT_SUCCESS and int(r[1]) == 200,
		"downloaded %s (%d bytes)" % [asset, FileAccess.get_file_as_bytes(zip_path).size()])
	var zip := ZIPReader.new()
	if zip.open(zip_path) != OK:
		_check(false, "open %s" % asset)
		return
	var lib := ""
	for entry: String in zip.get_files():
		var data := zip.read_file(entry)
		var f := FileAccess.open(out_dir.path_join(entry.get_file()), FileAccess.WRITE)
		if f != null:
			f.store_buffer(data)
			f.close()
		if CoreDownloadManager.core_name_from_lib_filename(entry.get_file()) == core:
			lib = out_dir.path_join(entry.get_file())
		print("[release] unzipped %s (%d bytes)" % [entry, data.size()])
	zip.close()
	_check(not lib.is_empty(), "the zip holds %s's library: %s" % [core, lib])
