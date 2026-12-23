## ReStellaPack -- an MSU-1 pack (the ROM and its `.msu` / `.pcm` companions) fetched from the player's OWN RomM
## server, the port of the Go client's `romm.FetchPack`.
##
## RomM serves a game whose entry holds several files as one big zip unless each is asked for by id, so the pack is
## fetched one file at a time from the one RomM entry that holds the ROM (`/api/roms/<id>`, its `files` list), each
## under the name the manifest gives it -- the name Snes9x looks for -- into `<dest>/<programme id>/`. Every file is
## checked before it is kept: the ROM by its content SHA-256 (copier header ignored, ReStellaLocal), a companion by its
## exact size and SHA-256, streamed (ReStellaCompanions). A file that does not match is deleted and reported, never
## kept; a companion RomM does not hold is reported missing and the game plays without that music. A file already
## there and right is not fetched again.
##
## Nothing here knows a server. `fetch` takes an `api` of two Callables, so restella_tests drives it with injected
## responses; `romm_api` builds the real one over RommHttp from the player's RommConfig (base URL + auth headers) and
## nothing else: no request goes anywhere but the player's own RomM. Blocking: run it on a worker (ReStellaService).
class_name ReStellaPack
extends RefCounted

## One companion at most (the largest known track is about 570 MB), as in Go.
const MAX_FILE := 2 << 30
## A Satellaview / Super Famicom ROM at most, with a copier header.
const MAX_ROM := ReStellaLocal.MAX_ROM_BYTES + 512


## The RomM file record that IS the manifest file: same name (any case) and, for a companion, the same size (0 in
## the manifest = any). The ROM may differ in size by a copier header, so it also matches by SHA-1. {} when none;
## records RomM marks `missing_from_fs` are skipped.
static func find(files: Array, f: Dictionary, is_rom: bool) -> Dictionary:
	var want := safe_name(str(f.get("name", ""))).to_lower()
	var sha1 := str(f.get("sha1", "")).to_lower()
	var size := int(f.get("size", 0))
	for rf: Variant in files:
		if not rf is Dictionary or bool((rf as Dictionary).get("missing_from_fs", false)):
			continue
		var rd: Dictionary = rf
		var same_name := safe_name(str(rd.get("file_name", ""))).to_lower() == want
		if is_rom:
			if same_name or (not sha1.is_empty() and str(rd.get("sha1_hash", "")).to_lower() == sha1):
				return rd
		elif same_name and (size == 0 or int(rd.get("file_size_bytes", -1)) == size):
			return rd
	return {}


## A file name with no folder in it (a manifest or a server could name `../x`), "rom" when nothing is left.
static func safe_name(n: String) -> String:
	var b := n.replace("\\", "/").get_file()
	return "rom" if b.is_empty() or b == "." or b == ".." else b


## The folder a pack is kept in: `<dest_dir>/<the ROM's name without extension>/`, one game a folder, the layout RomM
## uses for a multi-file game and RomLibrary lists for the satellaview shelf (SystemInfo folder_content: the folder is
## the row, the ROM inside the content), with the `.msu` / `.pcm` beside the ROM where Snes9x looks for them.
## The manifest id when it names no ROM.
static func pack_dir(dest_dir: String, manifest: Dictionary) -> String:
	for f: Variant in manifest.get("files", []):
		if f is Dictionary and not ReStellaStatus.is_companion(f as Dictionary):
			return dest_dir.path_join(safe_name(str((f as Dictionary).get("name", ""))).get_basename())
	return dest_dir.path_join(safe_name(str(manifest.get("id", ""))))


## Fetch the pack of `manifest` from RomM entry `rom_id` into pack_dir(dest_dir, manifest).
## `api`: {"get_json": func(path) -> {"ok": bool, "data": Variant, "error": String},
##         "download": func(path, dest_file, limit) -> {"ok": bool, "error": String}} (paths are RomM API paths).
## Returns {"ok": bool, "dir", "rom": the ROM's path or "", "fetched": n, "have": n, "missing": [companion names],
## "error": String}. `ok` false with "plain" true: RomM lists no file of its own for the ROM (a single, maybe zipped,
## ROM): the caller fetches it as a plain ROM, and every companion is missing.
static func fetch(manifest: Dictionary, rom_id: int, dest_dir: String, api: Dictionary) -> Dictionary:
	var rom_file := {}
	var comps: Array[Dictionary] = []
	for f: Variant in manifest.get("files", []):
		if not f is Dictionary:
			continue
		if ReStellaStatus.is_companion(f as Dictionary):
			comps.append(f as Dictionary)
		elif rom_file.is_empty():
			rom_file = f as Dictionary
	var res := {"ok": false, "dir": pack_dir(dest_dir, manifest), "rom": "", "fetched": 0,
		"have": 0, "missing": [], "error": "", "plain": false}
	if rom_file.is_empty():
		res["error"] = "the manifest has no ROM"
		return res
	if rom_id <= 0:
		res["error"] = "RomM does not have it"
		return res
	var got: Dictionary = (api["get_json"] as Callable).call("/api/roms/%d" % rom_id)
	if not bool(got.get("ok", false)) or not got.get("data") is Dictionary:
		res["error"] = "RomM did not describe entry %d: %s" % [rom_id, str(got.get("error", ""))]
		return res
	var files: Array = (got["data"] as Dictionary).get("files", [])
	var rom_remote := find(files, rom_file, true)
	if rom_remote.is_empty():
		res["plain"] = true
		res["error"] = "RomM lists no file of its own for the ROM"
		for c: Dictionary in comps:
			(res["missing"] as Array).append(str(c.get("name", "")))
		return res
	if DirAccess.make_dir_recursive_absolute(str(res["dir"])) != OK and not DirAccess.dir_exists_absolute(str(res["dir"])):
		res["error"] = "cannot make %s" % res["dir"]
		return res
	var err := _pack_file(api, rom_id, rom_remote, rom_file, res, true)
	if not err.is_empty():
		res["error"] = "the ROM: %s" % err
		return res
	res["rom"] = str(res["dir"]).path_join(safe_name(str(rom_file.get("name", ""))))
	for c: Dictionary in comps:
		var rf := find(files, c, false)
		if rf.is_empty() or not _pack_file(api, rom_id, rf, c, res, false).is_empty():
			(res["missing"] as Array).append(str(c.get("name", "")))
	res["ok"] = true
	return res


## One file of the pack into res.dir under its manifest name: kept when it is already there and right, else downloaded
## beside it as `.part`, checked, and renamed into place. "" on success, else why.
static func _pack_file(api: Dictionary, rom_id: int, rf: Dictionary, f: Dictionary, res: Dictionary, is_rom: bool) -> String:
	var dst := str(res["dir"]).path_join(safe_name(str(f.get("name", ""))))
	if FileAccess.file_exists(dst) and matches(dst, f, is_rom):
		res["have"] = int(res["have"]) + 1
		return ""
	var part := dst + ".part"
	var path := "/api/roms/%d/content/%s?file_ids=%d" % [rom_id, str(rf.get("file_name", "")).uri_encode(), int(rf.get("id", 0))]
	var r: Dictionary = (api["download"] as Callable).call(path, part, MAX_ROM if is_rom else MAX_FILE)
	if not bool(r.get("ok", false)):
		DirAccess.remove_absolute(part)
		return str(r.get("error", "download failed"))
	if not matches(part, f, is_rom):
		DirAccess.remove_absolute(part)
		return "its content is not the published one"
	if FileAccess.file_exists(dst):
		DirAccess.remove_absolute(dst)
	if DirAccess.rename_absolute(part, dst) != OK:
		DirAccess.remove_absolute(part)
		return "cannot move it into place"
	res["fetched"] = int(res["fetched"]) + 1
	return ""


## Whether the file at `path` is the manifest file `f`: the ROM by its content SHA-256 (a copier header ignored), a
## companion by exact size (0 = any) and SHA-256, streamed. A companion nobody can check (no published hash) is not kept.
static func matches(path: String, f: Dictionary, is_rom: bool) -> bool:
	var want := str(f.get("sha256", "")).to_lower()
	if want.is_empty() or not FileAccess.file_exists(path):
		return false
	if is_rom:
		if FileAccess.get_size(path) > MAX_ROM:
			return false
		return ReStellaLocal.digest(FileAccess.get_file_as_bytes(path), HashingContext.HASH_SHA256) == want
	var size := int(f.get("size", 0))
	if size != 0 and FileAccess.get_size(path) != size:
		return false
	return ReStellaCompanions.hash_file(path, {}) == want


## The real `api` over RommHttp, for a worker: `base_url` and `headers` are the player's own RomM (RommConfig
## base_url / auth_headers), `abort` a one-element Array read between chunks. One connection, reused; `close` it.
static func romm_api(base_url: String, headers: PackedStringArray, abort: Array = [false]) -> Dictionary:
	var box := {"http": null}
	var stop := func() -> bool: return not abort.is_empty() and bool(abort[0])
	var conn := func() -> RommHttp:
		var h: RommHttp = box["http"]
		if h == null or not h.is_open():
			h = RommHttp.new()
			if h.open(base_url, stop) != RommHttp.Result.OK:
				return null
			box["http"] = h
		return h
	var get_json := func(path: String) -> Dictionary:
		var h: RommHttp = conn.call()
		if h == null:
			return {"ok": false, "error": "cannot reach the RomM server"}
		var r := h.get_json(path, headers, stop)
		if int(r["result"]) != RommHttp.Result.OK:
			box["http"] = null
			return {"ok": false, "error": RommHttp.describe_error(int(r["result"]), int(r["code"]))}
		return {"ok": true, "data": r["data"], "error": ""}
	var download := func(path: String, dest: String, limit: int) -> Dictionary:
		var h: RommHttp = conn.call()
		if h == null:
			return {"ok": false, "error": "cannot reach the RomM server"}
		var f := FileAccess.open(dest, FileAccess.WRITE)
		if f == null:
			return {"ok": false, "error": "cannot write %s" % dest}
		var too_big := [false]
		var on_progress := func(received: int, _total: int) -> void:
			if received > limit:
				too_big[0] = true
		var cut := func() -> bool: return bool(too_big[0]) or bool(stop.call())
		var r := h.download_to_file(path, headers, f, on_progress, cut)
		f.close()
		if bool(too_big[0]):
			box["http"] = null
			return {"ok": false, "error": "the file is larger than any MSU-1 pack file"}
		if int(r["result"]) != RommHttp.Result.OK:
			box["http"] = null
			return {"ok": false, "error": RommHttp.describe_error(int(r["result"]), int(r["code"]))}
		return {"ok": true, "error": ""}
	var close := func() -> void:
		var h: RommHttp = box["http"]
		if h != null:
			h.close()
		box["http"] = null
	return {"get_json": get_json, "download": download, "close": close}
