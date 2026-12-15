## RommDownloader — pulls a ROM from RomM onto local disk, then hands back a path
## the existing spawn/launch pipeline can use unchanged.
##
## Runs on its own Thread with a blocking HTTPClient: these are multi-GB, minutes
## long, and must never touch the main thread. Bytes stream to disk in chunks —
## a 4 GB ISO is never assembled in memory.
##
## Downloads land at roms/<systemid>/<fs_name> under the REAL filename, so
## SramPaths.game_stem, MediaDimensions.load_label_texture, ScenePersistence and
## netplay MD5 resolution all keep working with no changes. RommCacheManifest
## records which files came from the server so eviction knows what it may delete.
class_name RommDownloader
extends Node


## Asked for and waiting its turn behind the one under way.
signal download_queued(rom_id: int, label: String, total_bytes: int)
signal download_started(rom_id: int, label: String, total_bytes: int)
signal download_progress(rom_id: int, received: int, total: int)
## attempt/max are 1-based, for "retry 2/3" in the UI.
signal download_retrying(rom_id: int, attempt: int, max_attempts: int, reason: String)
## ok=false carries a user-facing reason; `path` is the launchable file on success.
signal download_finished(rom_id: int, ok: bool, path: String, error: String)
signal download_cancelled(rom_id: int)
## Eviction made room — surfaced so files never vanish silently.
signal cache_evicted(freed_bytes: int, count: int)

## Transient failures get this many attempts, with 2/4/8 s backoff — matching
## screenscraper_client.gd's retry shape. Because every request carries a Range
## header, a retry RESUMES from the .part instead of restarting a 4 GB pull.
const MAX_RETRIES := 3

var config: RommConfig = null
var manifest: RommCacheManifest = null

var _thread: Thread = null
var _abort := false
var _current_rom_id := 0
## Created on the main thread and used by the worker, so cancellation can wake
## an extraction that is otherwise inside native decompression.
var _active_archive_extractor: RommArchiveExtractor = null
## Queue of pending {entry, systemid} — one download at a time; these are big.
var _queue: Array[Dictionary] = []


func setup(cfg: RommConfig, mf: RommCacheManifest) -> void:
	config = cfg
	manifest = mf


func _exit_tree() -> void:
	cancel_all()


func is_busy() -> bool:
	return _thread != null and _thread.is_alive()


func current_rom_id() -> int:
	return _current_rom_id


func queued_count() -> int:
	return _queue.size()


# ---------------------------------------------------------------------------
# Queueing
# ---------------------------------------------------------------------------

## `entry` is a RommCatalog row: needs id, fs_name, fs_size_bytes, md5_hash,
## name, multi, cover_large.
func enqueue(entry: Dictionary, systemid: String) -> void:
	var rom_id := int(entry.get("id", 0))
	if rom_id == 0:
		return
	if rom_id == _current_rom_id:
		return
	for q: Dictionary in _queue:
		if int((q["entry"] as Dictionary).get("id", 0)) == rom_id:
			return
	_queue.append({"entry": entry, "systemid": systemid})
	_asked[rom_id] = {"entry": entry, "systemid": systemid}
	# Said only when it has to wait: one that starts at once says so itself.
	if is_busy():
		download_queued.emit(rom_id, str(entry.get("name", entry.get("fs_name", ""))),
			int(entry.get("fs_size_bytes", 0)))
	_pump()


## What was asked for under each rom id this session, so a failed or stopped
## download can be asked for again without its catalog row (retry).
var _asked: Dictionary = {}


## Ask again for a download that failed or was stopped. False when this
## downloader was never asked for `rom_id`.
func retry(rom_id: int) -> bool:
	var asked: Dictionary = _asked.get(rom_id, {})
	if asked.is_empty():
		print("[RommDownloader] retry: rom %d was never asked for here" % rom_id)
		return false
	print("[RommDownloader] retry: rom %d asked for again" % rom_id)
	enqueue(asked["entry"], str(asked["systemid"]))
	return true


## Stop ONE download: the one under way (its .part is kept), or one still
## waiting, which is taken out of the queue. cancel_current stops whichever is
## running, which is not what a row for one game means.
func cancel(rom_id: int) -> void:
	if rom_id == _current_rom_id:
		cancel_current()
		return
	for i in _queue.size():
		if int((_queue[i]["entry"] as Dictionary).get("id", 0)) == rom_id:
			_queue.remove_at(i)
			print("[RommDownloader] rom %d taken out of the queue" % rom_id)
			download_cancelled.emit(rom_id)
			return
	print("[RommDownloader] cancel: rom %d is neither running nor waiting" % rom_id)


## Cancel the in-flight download (its .part is kept, so a later tap resumes).
func cancel_current() -> void:
	if is_busy():
		_abort = true
		if _active_archive_extractor != null:
			_active_archive_extractor.request_cancel()


func cancel_all() -> void:
	_queue.clear()
	_abort = true
	if _active_archive_extractor != null:
		_active_archive_extractor.request_cancel()
	if _thread != null:
		if _thread.is_started():
			_thread.wait_to_finish()
		_thread = null
	_active_archive_extractor = null
	_abort = false
	_current_rom_id = 0


func _pump() -> void:
	if is_busy() or _queue.is_empty():
		return

	# Join a finished thread before starting the next.
	if _thread != null and _thread.is_started():
		_thread.wait_to_finish()
		_thread = null

	var job: Dictionary = _queue.pop_front()
	var entry: Dictionary = job["entry"]
	var systemid: String = job["systemid"]
	var rom_id := int(entry.get("id", 0))
	var fs_name := str(entry.get("fs_name", ""))
	var size := int(entry.get("fs_size_bytes", 0))

	if fs_name.is_empty():
		download_finished.emit(rom_id, false, "", "Server entry has no filename")
		_pump()
		return

	# Make room BEFORE starting. Godot exposes no free-space API, so the budget
	# is the only guard — evicting after the fact means the overflow already
	# happened, and a 4 GB pull that fails at 90% wastes the whole transfer.
	if manifest != null and config != null and size > 0:
		var key := RommCacheManifest.make_key(systemid, fs_name)
		var prot: Array[String] = []
		prot.append(key)
		var res := manifest.evict_to_fit(size, config.cache_budget_bytes(), prot)
		if int(res["count"]) > 0:
			cache_evicted.emit(int(res["freed"]), int(res["count"]))
		if not bool(res["enough"]):
			download_finished.emit(rom_id, false, "",
				"Not enough space for %s (%s)" % [entry.get("name", fs_name), ByteSize.human(size)])
			_pump()
			return

	_abort = false
	_current_rom_id = rom_id
	download_started.emit(rom_id, str(entry.get("name", fs_name)), size)

	_thread = Thread.new()
	_active_archive_extractor = null
	if bool(entry.get("multi", false)) or is_disc_folder(entry, systemid):
		_active_archive_extractor = RommArchiveExtractor.new()
	var args := {
		"entry": entry,
		"systemid": systemid,
		"base_url": config.base_url,
		"headers": config.auth_headers(),
		"archive_extractor": _active_archive_extractor,
		# An arcade game's disc folder: whatever RomM serves for it, it ends up in a folder of its name.
		"folder": is_disc_folder(entry, systemid),
		# A disc's or a floppy's pictures (RommDiscArt), decided here: the kind reads files and caches the main
		# thread owns.
		"art_kind": RommDiscArt.kind_of(systemid, fs_name),
		# Every folder the system's games live under: a slot filled in any of them is filled (RommDiscArt.fetch).
		"art_dirs": RomLibrary.rom_dirs_for_system(systemid),
	}
	if _thread.start(_worker.bind(args)) != OK:
		_thread = null
		_active_archive_extractor = null
		_current_rom_id = 0
		download_finished.emit(rom_id, false, "", "Could not start download thread")
		_pump()


# ---------------------------------------------------------------------------
# Worker thread
# ---------------------------------------------------------------------------

func _worker(args: Dictionary) -> void:
	var entry: Dictionary = args["entry"]
	var systemid: String = args["systemid"]
	var rom_id := int(entry.get("id", 0))
	var fs_name := str(entry.get("fs_name", ""))
	var archive_extractor: RommArchiveExtractor = \
		args.get("archive_extractor") as RommArchiveExtractor

	RomLibrary.ensure_rom_dir(systemid)
	# A disc folder lands under another name: the folder it becomes is `fs_name`, and a file cannot be
	# called what a folder will be.
	var folder := bool(args.get("folder", false))
	var dest := RommCacheManifest.local_path(systemid, fs_name + (".download" if folder else ""))

	# A disc folder that is already on disk, whole, is not fetched again: a board deleted and downloaded
	# afresh, or a disc copied in by hand, finds its disc where MAME looks for it. Asked of the server
	# (its files and their sizes) and compared with what is there; any doubt downloads as before.
	# The server's list of the folder's files, asked ONCE: the on-disk check uses it and so does placing a one-file folder below (a second request that
	# failed threw a finished download away).
	var server_files: Array = []
	if folder:
		server_files = _folder_files(args, rom_id, fs_name)
		var held := disc_folder_on_disk(server_files, systemid, fs_name)
		if bool(held["complete"]):
			print("[RommDownloader] %s is already on disk, %d file(s): not downloading it again"
				% [fs_name, (held["members"] as Array).size()])
			_register_group.call_deferred(systemid, fs_name,
				RommCacheManifest.relative_path(systemid, str(held["launch"])),
				rom_id, held["members"], str(entry.get("md5_hash", "")).to_lower())
			_emit_finished.call_deferred(rom_id, true, str(held["launch"]), "")
			return

	var fetched := _transfer(args, dest, rom_id)
	if str(fetched["state"]) == "cancelled":
		_emit_cancelled.call_deferred(rom_id)
		return
	if str(fetched["state"]) == "failed":
		_emit_finished.call_deferred(rom_id, false, "", str(fetched["error"]))
		return

	# ── Verified and in place ────────────────────────────────────────────────
	var owned := PackedStringArray([fs_name])
	var launch_path := dest
	var members: Array[Dictionary] = []
	# A folder RomM holds ONE file in (`has_nested_single_file`) is served as that file, not as an
	# archive, whatever its flags say; a folder with several is served as a zip.
	if folder:
		_clear_stray_folder_file(systemid, fs_name)
	if folder and not _is_archive(dest):
		var placed := _place_single_file(args, dest, systemid, fs_name, rom_id, server_files)
		if not str(placed.get("error", "")).is_empty():
			_emit_finished.call_deferred(rom_id, false, "", str(placed["error"]))
			return
		launch_path = str(placed["launch"])
		members.append({"path": str(placed["relative"]), "size": ByteSize.on_disk(launch_path)})
	elif bool(entry.get("multi", false)) or folder:
		# An arcade game's disc folder (thisgame, beside thisgame.zip) must unpack INTO a folder of
		# that name, whether or not RomM's archive carries one: MAME looks for the CHD there.
		var folder_prefix := fs_name if folder else ""
		var extracted := _extract_multi(dest, systemid, owned, archive_extractor, folder_prefix)
		if not str(extracted.get("error", "")).is_empty():
			if _abort:
				_emit_cancelled.call_deferred(rom_id)
			else:
				_emit_finished.call_deferred(rom_id, false, "", str(extracted["error"]))
			return
		launch_path = str(extracted["launch"])
		members.append_array(extracted.get("members", []))
	else:
		members.append({"path": fs_name, "size": ByteSize.on_disk(dest)})

	var total_size := 0
	for member: Dictionary in members:
		total_size += int(member.get("size", 0))
	if not _reserve_cache_from_worker(systemid, total_size, owned):
		_remove_downloaded_members(systemid, members)
		if _abort:
			_emit_cancelled.call_deferred(rom_id)
		else:
			_emit_finished.call_deferred(rom_id, false, "", "Not enough cache space")
		return
	var launch_relative := RommCacheManifest.relative_path(systemid, launch_path)
	_register_group.call_deferred(systemid, fs_name, launch_relative,
		rom_id, members, str(entry.get("md5_hash", "")).to_lower())
	# A disc folder is no game of its own: the board's row stands for it.
	if not ArcadeDiscs.applies(systemid) or not fs_name.get_extension().is_empty():
		_merge_gamelist.call_deferred(systemid, entry, launch_relative)

	# Its cover, back, disc or floppy label off the server, before the game is announced: a case spawned from the
	# finished download is dressed already. Best effort; never fails the download (a cancel is honoured).
	_file_art(args, rom_id, systemid, launch_path)
	_emit_finished.call_deferred(rom_id, true, launch_path, "")


## Worker thread. RommDiscArt's pictures for a finished game that is a disc or a floppy, into its empty media slots.
func _file_art(args: Dictionary, rom_id: int, systemid: String, launch_path: String) -> void:
	var kind := str(args.get("art_kind", ""))
	if kind.is_empty() or _abort:
		return
	RommDiscArt.fetch(str(args.get("base_url", "")), args.get("headers", PackedStringArray()), rom_id, kind,
		RommCacheManifest.local_path(systemid, ""), launch_path, func() -> bool: return _abort, systemid,
		args.get("art_dirs", PackedStringArray()))


## Is this entry an arcade game's disc folder (`thisgame`, no extension, on the arcade platform)?
static func is_disc_folder(entry: Dictionary, systemid: String) -> bool:
	return ArcadeDiscs.applies(systemid) and str(entry.get("fs_name", "")).get_extension().is_empty() \
		and not str(entry.get("fs_name", "")).is_empty()


## The files RomM holds in a disc folder, [{name, size, relative}] with `relative` the path inside the
## folder, or [] when the server could not be asked or has none. One small request, on the worker.
func _folder_files(args: Dictionary, rom_id: int, fs_name: String) -> Array:
	var http := RommHttp.new()
	if http.open(str(args.get("base_url", "")), func() -> bool: return _abort) != RommHttp.Result.OK:
		push_warning("[RommDownloader] %s: cannot reach the server to list the disc folder's files" % fs_name)
		return []
	var resp := http.get_json("/api/roms/%d" % rom_id, args.get("headers", PackedStringArray()), func() -> bool: return _abort)
	http.close()
	if int(resp["result"]) != RommHttp.Result.OK or not resp["data"] is Dictionary:
		push_warning("[RommDownloader] %s: the server did not list the disc folder's files (result %d)" % [fs_name, int(resp["result"])])
		return []
	return folder_files_of((resp["data"] as Dictionary).get("files", []), fs_name)


## RomM's file records for a folder as [{name, size, relative}]: `relative` is the path under the folder
## (its `file_path` names the folder the file sits in, `<platform>/<folder>[/<sub>]`). Records whose names
## are not safe to write are dropped.
static func folder_files_of(records: Variant, fs_name: String) -> Array:
	var out: Array = []
	if not records is Array:
		return out
	for record: Variant in records:
		if not record is Dictionary:
			continue
		var name := str((record as Dictionary).get("file_name", ""))
		var pieces := str((record as Dictionary).get("file_path", "")).split("/", false)
		var at := pieces.rfind(fs_name)
		var sub := "/".join(pieces.slice(at + 1)) if at >= 0 else ""
		var relative := sub.path_join(name) if not sub.is_empty() else name
		if ArchiveSafety.safe_member(relative).is_empty():
			continue
		out.append({"name": name, "size": int((record as Dictionary).get("file_size_bytes", 0)),
			"relative": relative})
	return out


## Is every file of the server's folder already under `<folder>/` here, at the size the server gives?
## {complete, members, launch}: `members` are the cache group's ({path, size}, paths from the roms root)
## and `launch` the disc to run (a CHD, else the first). Nothing known of the folder is not complete.
## Sizes only: a CHD is a container MAME checks itself when it opens it.
static func disc_folder_on_disk(files: Array, systemid: String, fs_name: String) -> Dictionary:
	var out := {"complete": false, "members": [], "launch": ""}
	if files.is_empty():
		return out
	var members: Array = []
	var launch := ""
	for f: Dictionary in files:
		var relative := fs_name.path_join(str(f["relative"]))
		var path := RommCacheManifest.local_path(systemid, relative)
		if not FileAccess.file_exists(path):
			print("[RommDownloader] %s is not whole on disk: %s is missing" % [fs_name, relative])
			return out
		if ByteSize.on_disk(path) != int(f["size"]):
			print("[RommDownloader] %s is not whole on disk: %s is %d bytes, the server says %d" % [fs_name, relative,
					ByteSize.on_disk(path), int(f["size"])])
			return out
		members.append({"path": relative, "size": int(f["size"])})
		if launch.is_empty() or (ArcadeDiscs.is_disc_path(path) and not ArcadeDiscs.is_disc_path(launch)):
			launch = path
	out["complete"] = true
	out["members"] = members
	out["launch"] = launch
	return out


## A disc folder's name must be a FOLDER. An earlier build saved a one-file folder's disc as a plain file
## called that (`arcade/azumanga`, a CHD with no extension), which would stop the folder being made: it is
## ours (the cache holds it under that name), so it goes.
func _clear_stray_folder_file(systemid: String, fs_name: String) -> void:
	var stray := RommCacheManifest.local_path(systemid, fs_name)
	if FileAccess.file_exists(stray):
		push_warning("RommDownloader: replacing %s, a disc saved as a file by an earlier build" % stray)
		DirAccess.remove_absolute(stray)


## A disc folder that arrived as the one file in it: move it to `<fs_name>/<its own name>`, the name
## RomM keeps it under (asked of the server: the download carries none we read). `known` is the server's list
## of the folder's files when it was asked already; only an empty one is asked again. Returns
## {launch, relative, error}.
func _place_single_file(args: Dictionary, downloaded: String, systemid: String, fs_name: String,
		rom_id: int, known: Array = []) -> Dictionary:
	_clear_stray_folder_file(systemid, fs_name)
	var files := known if not known.is_empty() else _folder_files(args, rom_id, fs_name)
	var inner := str((files[0] as Dictionary)["relative"]) if files.size() == 1 else ""
	if ArchiveSafety.safe_member(inner).is_empty():
		push_warning("[RommDownloader] %s: RomM did not name the disc file (%d file(s) listed, name '%s')" % [fs_name, files.size(), inner])
		DirAccess.remove_absolute(downloaded)
		return {"error": "RomM did not name the disc file"}
	var relative := fs_name.path_join(inner)
	var target := RommCacheManifest.local_path(systemid, relative)
	DirAccess.make_dir_recursive_absolute(target.get_base_dir())
	if FileAccess.file_exists(target):
		DirAccess.remove_absolute(target)
	var moved := DirAccess.rename_absolute(downloaded, target)
	if moved != OK:
		push_warning("[RommDownloader] %s: could not move the disc to %s (error %d %s)" % [fs_name, target, moved, error_string(moved)])
		DirAccess.remove_absolute(downloaded)
		return {"error": "Could not place the disc"}
	return {"launch": target, "relative": relative, "error": ""}


## Download one file, retrying what is worth retrying.
## Returns {state: "ok" | "cancelled" | "failed", error: String} -- the same
## vocabulary FirmwareInstaller._transfer and ModDownloader._transfer return.
func _transfer(args: Dictionary, dest: String, rom_id: int) -> Dictionary:
	var part := dest + ".part"
	var attempt := 0
	var last_error := ""

	while attempt < MAX_RETRIES:
		if _abort:
			return {"state": "cancelled", "error": ""}

		if attempt > 0:
			print("[RommDownloader] Retry %d/%d of rom %d after: %s" % [attempt + 1,
				MAX_RETRIES, rom_id, last_error])
			# 2 s, 4 s, 8 s — same backoff shape as the scraper client.
			var delay := int(pow(2.0, float(attempt)))
			_emit_retrying.call_deferred(rom_id, attempt + 1, MAX_RETRIES, last_error)
			for i in delay * 10:
				if _abort:
					return {"state": "cancelled", "error": ""}
				OS.delay_msec(100)

		var outcome := _attempt_download(args, dest, part, rom_id)
		var status := str(outcome["status"])
		if status != "ok" and status != "cancelled" and status != "unranged":
			print("[RommDownloader] Attempt %d/%d of rom %d: %s, %s" % [attempt + 1,
				MAX_RETRIES, rom_id, status, str(outcome.get("error", ""))])

		match status:
			"ok":
				return {"state": "ok", "error": ""}
			"cancelled":
				return {"state": "cancelled", "error": ""}
			"terminal":
				return {"state": "failed", "error": str(outcome.get("error", ""))}
			"unranged":
				# Not a failure: go again at once, from zero, without a Range.
				if FileAccess.file_exists(part):
					DirAccess.remove_absolute(part)
			"restart":
				# Known-bad bytes (416 / size / hash / bad zip): drop the .part so
				# the next attempt starts clean rather than resuming garbage.
				if FileAccess.file_exists(part):
					DirAccess.remove_absolute(part)
				last_error = str(outcome["error"])
				attempt += 1
			_:  # "transient" — keep the .part and resume from where we stopped
				last_error = str(outcome["error"])
				attempt += 1

	return {"state": "failed", "error": last_error}


## One transfer attempt. Returns {status, error} where status is one of
## ok / transient / restart / unranged / terminal / cancelled.
func _attempt_download(args: Dictionary, dest: String, part: String, rom_id: int) -> Dictionary:
	var entry: Dictionary = args["entry"]
	var headers: PackedStringArray = args["headers"]
	var fs_name := str(entry.get("fs_name", ""))
	var expected_size := int(entry.get("fs_size_bytes", 0))
	var expected_md5 := str(entry.get("md5_hash", "")).to_lower()

	var http := RommHttp.new()
	if http.open(args["base_url"], func() -> bool: return _abort) != RommHttp.Result.OK:
		return {"status": "transient", "error": "Could not reach the server"}

	# Resume when a .part is already on disk.
	var have := ByteSize.on_disk(part)
	var file: FileAccess
	if have > 0:
		file = FileAccess.open(part, FileAccess.READ_WRITE)
		if file != null:
			file.seek_end()
	else:
		file = FileAccess.open(part, FileAccess.WRITE)

	if file == null:
		http.close()
		return {"status": "terminal", "error": "Cannot write to %s" % part.get_base_dir()}

	var req_headers := PackedStringArray(headers)
	if not bool(args.get("unranged", false)):
		req_headers.append("Range: bytes=%d-" % have)

	var path := "/api/roms/%d/content/%s" % [int(entry.get("id", 0)), fs_name.uri_encode()]
	var resp := http.download_to_file(path, req_headers, file,
		func(received: int, _total: int) -> void:
			_emit_progress.call_deferred(rom_id, have + received, expected_size),
		func() -> bool: return _abort)

	file.close()
	http.close()

	var result := int(resp["result"])
	var code := int(resp["code"])

	match result:
		RommHttp.Result.ABORTED:
			return {"status": "cancelled", "error": ""}
		RommHttp.Result.WRITE_FAILED:
			return {"status": "terminal", "error": "Not enough space, or disk unwritable"}
		RommHttp.Result.CONNECT_FAILED, RommHttp.Result.REQUEST_FAILED:
			return {"status": "transient", "error": "Connection lost"}
		RommHttp.Result.TIMED_OUT:
			return {"status": "transient", "error": "The server took too long to answer"}
		RommHttp.Result.HTTP_ERROR:
			# RomM answers a ranged request for a multi-file ROM from a zip it caches
			# as root with mode 0600, which its own nginx workers cannot read: 403.
			# Without a Range the same URL streams the archive instead.
			if code == 403 and bool(entry.get("multi", false)) \
					and not bool(args.get("unranged", false)):
				args["unranged"] = true
				return {"status": "unranged", "error": ""}
			# 401/403 and 404 are terminal and need distinct messages — a revoked
			# token looks identical to a network error at the transport layer.
			if code == 401 or code == 403:
				return {"status": "terminal", "error": "Sign in to RomM again"}
			if code == 404:
				if FileAccess.file_exists(part):
					DirAccess.remove_absolute(part)
				return {"status": "terminal", "error": RommHttp.ERR_GONE}
			if code == 416:
				# Our .part is longer than the server's file — it changed under us.
				return {"status": "restart", "error": "File changed on the server"}
			if code >= 500:
				return {"status": "transient", "error": "Server error (%d)" % code}
			return {"status": "terminal", "error": "Server refused the download (%d)" % code}

	# ── Verify before promoting the .part ────────────────────────────────────
	var got := ByteSize.on_disk(part)
	var archive := _is_archive(part)

	var verdict := verify_transfer(have, code, int(resp.get("total", 0)), got,
		expected_size, archive)
	if not verdict.is_empty():
		return {"status": "restart", "error": verdict}

	# RomM's md5_hash describes the ROM *content*, while fs_size_bytes describes
	# the file as stored. For a ROM kept as a .zip those are different things —
	# verified against the live server: a 17,086,996-byte zip whose md5_hash is
	# actually the hash of the 134 MB .3ds inside it. Hashing the container would
	# therefore never match, and every archived ROM would fail three retries and
	# go terminal.
	#
	# The response's own Content-Length is the authoritative check on what was
	# transferred, so archives are verified on length in verify_transfer. Multi-file
	# archives get their members' CRCs checked by the streaming extractor; an
	# ordinary archive may be content in its own right for the selected core and
	# must remain unopened.
	# A folder's hash is RomM's for the folder, not for the one file it serves.
	if not expected_md5.is_empty() and not archive and not bool(args.get("folder", false)):
		var sums := RomHasher.compute_checksums(part)
		var md5 := str(sums.get("md5", "")).to_lower()
		if not md5.is_empty() and md5 != expected_md5:
			return {"status": "restart", "error": "Downloaded file was corrupt"}

	# Atomic promote. A partial file must never be visible to RomLibrary.scan_roms
	# — it would spawn as a real cartridge and fail deep inside StartContent.
	if FileAccess.file_exists(dest):
		DirAccess.remove_absolute(dest)
	if DirAccess.rename_absolute(part, dest) != OK:
		return {"status": "terminal", "error": "Could not finalise the download"}

	return {"status": "ok", "error": ""}


## Multi-file ROMs arrive as a zip (RomM injects a generated .m3u). Inspect the
## uncompressed total before writing, then return the launch path plus every
## exact member the cache group owns.
func _extract_multi(zip_path: String, systemid: String,
		keep: PackedStringArray, extractor: RommArchiveExtractor, prefix := "") -> Dictionary:
	var reader := ZIPReader.new()
	if reader.open(zip_path) != OK:
		DirAccess.remove_absolute(zip_path)
		return {"launch": "", "members": [], "error": "Could not open multi-file ROM"}

	var dest_dir := RomLibrary.rom_dir_for_system(systemid)
	var plan := _archive_plan(reader, dest_dir, prefix)
	reader.close()
	if plan.is_empty():
		DirAccess.remove_absolute(zip_path)
		return {"launch": "", "members": [], "error": "Archive contains unsafe files"}

	var inspected: Dictionary = extractor.inspect(zip_path, plan)
	if not bool(inspected.get("ok", false)):
		DirAccess.remove_absolute(zip_path)
		return {"launch": "", "members": [], "error": str(inspected.get("error", ""))}
	var launch_entry := ""
	var discs: Array[String] = []
	for item: Dictionary in inspected.get("files", []):
		var entry_name := str(item.get("entry", ""))
		var ext := entry_name.get_extension().to_lower()
		if ext == "m3u":
			launch_entry = entry_name
		elif ext in ["cue", "ccd", "mds", "iso", "chd", "gdi"]:
			discs.append(entry_name)
	# RomM adds an .m3u to every multi-file download. For one disc it names only
	# that disc, and not every disc core reads a playlist: virtualjaguar does not.
	if discs.size() == 1 or (launch_entry.is_empty() and not discs.is_empty()):
		launch_entry = discs[0]
	if launch_entry.is_empty():
		DirAccess.remove_absolute(zip_path)
		return {"launch": "", "members": [], "error": "Archive has no launchable disc file"}
	if not _reserve_cache_from_worker(systemid, int(inspected.get("total_size", 0)), keep):
		DirAccess.remove_absolute(zip_path)
		return {"launch": "", "members": [], "error": "Not enough cache space"}

	var extracted: Dictionary = extractor.extract(zip_path, plan)
	if not bool(extracted.get("ok", false)):
		DirAccess.remove_absolute(zip_path)
		push_warning("[RommDownloader] %s"
			% str(extracted.get("error", "Could not unpack archive")))
		return {"launch": "", "members": [], "error": str(extracted.get("error", ""))}
	var launch := ""
	var members: Array[Dictionary] = []

	for item: Dictionary in extracted.get("files", []):
		var relative := str(item.get("relative", ""))
		members.append({"path": relative, "size": int(item.get("size", 0))})
		if str(item.get("entry", "")) == launch_entry:
			launch = str(item.get("path", ""))
	if launch.is_empty():
		_remove_downloaded_members(systemid, members)
		DirAccess.remove_absolute(zip_path)
		return {"launch": "", "members": [], "error": "Launch file was not extracted"}
	DirAccess.remove_absolute(zip_path)

	return {"launch": launch, "members": members, "error": ""}


## Validate every member before the first mkdir/write. ZIP names are untrusted:
## RomM may index user-supplied archives, and path_join() alone accepts ../,
## absolute paths and Windows separators that can escape the ROM directory.
##
## `prefix` puts every member under that folder unless the archive already names it first.
static func _archive_plan(reader: ZIPReader, dest_dir: String, prefix := "") -> Array[Dictionary]:
	var plan: Array[Dictionary] = []
	var claimed: Dictionary = {}
	var root := dest_dir.replace("\\", "/").simplify_path().trim_suffix("/")

	for raw_name: String in reader.get_files():
		var directory := raw_name.replace("\\", "/").ends_with("/")
		var member_name := raw_name.trim_suffix("/") if directory else raw_name
		var relative := ArchiveSafety.safe_member(member_name)
		if relative.is_empty():
			push_warning("[RommDownloader] refusing unsafe archive member '%s'" % raw_name)
			return []
		if not prefix.is_empty() and not relative.to_lower().begins_with(prefix.to_lower() + "/"):
			relative = prefix.path_join(relative)

		var folded := relative.to_lower()
		if claimed.has(folded):
			push_warning("[RommDownloader] refusing colliding archive member '%s'" % raw_name)
			return []
		claimed[folded] = true

		var out_path := root.path_join(relative).simplify_path()
		if not out_path.to_lower().begins_with(root.to_lower() + "/"):
			push_warning("[RommDownloader] archive member escaped destination '%s'" % raw_name)
			return []
		if ArchiveSafety.parent_is_link(root, relative):
			push_warning("[RommDownloader] archive member crosses a symbolic link '%s'" % raw_name)
			return []
		if directory:
			continue
		# Never overwrite a hand-copied ROM. Until extraction has been registered,
		# an existing file is user-owned from the cache's point of view.
		if FileAccess.file_exists(out_path) or DirAccess.dir_exists_absolute(out_path):
			push_warning("[RommDownloader] archive member already exists '%s'" % out_path)
			return []
		plan.append({"entry": raw_name, "relative": relative, "path": out_path})

	return plan


# ---------------------------------------------------------------------------
# Main-thread marshalling
# ---------------------------------------------------------------------------

func _emit_progress(rom_id: int, received: int, total: int) -> void:
	download_progress.emit(rom_id, received, total)


func _emit_retrying(rom_id: int, attempt: int, max_attempts: int, reason: String) -> void:
	download_retrying.emit(rom_id, attempt, max_attempts, reason)


func _emit_cancelled(rom_id: int) -> void:
	_current_rom_id = 0
	_active_archive_extractor = null
	download_cancelled.emit(rom_id)
	_pump()


func _emit_finished(rom_id: int, ok: bool, path: String, error: String) -> void:
	_current_rom_id = 0
	_active_archive_extractor = null
	if not ok:
		push_warning("[RommDownloader] rom %d failed: %s" % [rom_id, error])
	download_finished.emit(rom_id, ok, path, error)
	_pump()


func _register_group(systemid: String, source_fs_name: String, launch: String,
		rom_id: int, members: Array, md5: String) -> void:
	if manifest != null:
		manifest.add_group(systemid, source_fs_name, launch, rom_id, members, md5)


## Ask the main thread to run eviction, but never make cancel_all deadlock while
## it joins this worker: abort breaks the polling loop even if the deferred call
## cannot run until after the join returns.
func _reserve_cache_from_worker(systemid: String, bytes: int,
		keep: PackedStringArray) -> bool:
	if manifest == null or config == null or bytes <= 0:
		return true
	var completed := Semaphore.new()
	var result_guard := Mutex.new()
	var result: Dictionary = {}
	_reserve_cache_on_main.call_deferred(
		systemid, bytes, keep, result, result_guard, completed)
	while not completed.try_wait():
		if _abort:
			result_guard.lock()
			result["cancelled"] = true
			result_guard.unlock()
			return false
		OS.delay_msec(10)
	result_guard.lock()
	var enough := bool(result.get("enough", false))
	result_guard.unlock()
	return not _abort and enough


func _reserve_cache_on_main(systemid: String, bytes: int, keep: PackedStringArray,
		result: Dictionary, result_guard: Mutex, completed: Semaphore) -> void:
	result_guard.lock()
	var cancelled := bool(result.get("cancelled", false))
	result_guard.unlock()
	if cancelled:
		completed.post()
		return
	var prot: Array[String] = []
	for fs_name: String in keep:
		prot.append(RommCacheManifest.make_key(systemid, fs_name))
	var eviction := manifest.evict_to_fit(bytes, config.cache_budget_bytes(), prot)
	if int(eviction["count"]) > 0:
		cache_evicted.emit(int(eviction["freed"]), int(eviction["count"]))
	result_guard.lock()
	result["enough"] = bool(eviction["enough"])
	result_guard.unlock()
	completed.post()


static func _remove_downloaded_members(systemid: String, members: Array) -> void:
	for member: Dictionary in members:
		var relative := str(member.get("path", ""))
		if ArchiveSafety.safe_member(relative).is_empty():
			continue
		var path := RommCacheManifest.local_path(systemid, relative)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


## Merge RomM metadata into gamelist.json so the detail panel, wheel lookup and
## variant grouping all light up for server-sourced ROMs too. "romm:<id>" as the
## game_id keeps these from colliding with ScreenScraper entries.
func _merge_gamelist(systemid: String, entry: Dictionary, fs_name: String) -> void:
	var gl := GamelistManager.new()
	var companies: Array = entry.get("companies", []) if entry.get("companies") is Array else []
	var genres: Array = entry.get("genres", []) if entry.get("genres") is Array else []
	var regions: Array = entry.get("regions", []) if entry.get("regions") is Array else []

	var release := ""
	var epoch := int(entry.get("first_release_date", 0))
	if epoch > 0:
		release = Time.get_date_string_from_unix_time(epoch)

	gl.add_or_merge_rom(systemid, {
		"game_id": "romm:%d" % int(entry.get("id", 0)),
		"name": str(entry.get("name", fs_name.get_basename())),
		"desc": "",
		"developer": str(companies[0]) if not companies.is_empty() else "",
		"publisher": "",
		"genre": ", ".join(PackedStringArray(genres.map(func(g: Variant) -> String: return str(g)))),
	}, {
		"path": "./" + fs_name,
		"romname": fs_name,
		"releasedate": release,
		"region": str(regions[0]) if not regions.is_empty() else "",
	})
	gl.save_gamelist(systemid)


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

## Detect an archive by magic bytes rather than extension — RomM serves whatever
## is on disk, and the requested filename is chosen by the caller.
static func _is_archive(path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 4:
		return false
	var magic := f.get_buffer(4)
	f.close()
	if magic.size() < 4:
		return false
	# PK\x03\x04 (zip), also matches the empty/spanned variants PK\x05\x06 / PK\x07\x08
	if magic[0] == 0x50 and magic[1] == 0x4B:
		return true
	# 7z: 37 7A BC AF 27 1C
	if magic[0] == 0x37 and magic[1] == 0x7A and magic[2] == 0xBC and magic[3] == 0xAF:
		return true
	return false


## Did the bytes on disk arrive whole? Returns "" when they did, and the reason
## they did not otherwise — the caller treats any reason as `restart`.
##
##   have          bytes already in the .part before this attempt
##   code          HTTP status of this response
##   served        this response's Content-Length, 0 when it sent none
##   got           bytes in the .part now
##   expected_size the catalog's fs_size_bytes for the ROM
##   is_archive    the .part starts with zip/7z magic
##
## Two rules, in order.
##
## 1. The resume is a REQUEST, not a guarantee. Every attempt sends a Range
##    header; a server that ignores it answers 200 with the WHOLE body, which
##    lands appended onto the partial. `have + served` then equals the corrupt
##    length, so no later check can tell. RomM streams a generated archive for a
##    multi-file ROM and cannot serve a range of one, which makes this ordinary
##    rather than an edge case: without the rule, one hiccup poisons every
##    remaining attempt of only three.
##
## 2. What THIS response promised is the only authority on whether the body
##    arrived whole — HTTPClient leaves STATUS_BODY both when a body ends and
##    when the socket dies mid-stream, so a truncation looks like a clean finish.
##    `fs_size_bytes` is NOT that authority: it describes the ROM as the server
##    FILES it, and for a multi-file entry that is the sum of the members while
##    the body is a zip wrapped around them, necessarily larger by its own
##    headers. Comparing the two failed every such ROM at 100%, three times over,
##    deleting the whole transfer each time. It is used only as a fallback, and
##    only for a body that is the stored file: a streamed archive is left
##    unchecked HERE, not unchecked — a truncated zip fails to open in
##    _extract_multi, whose members are size- and CRC-verified by the extractor.
static func verify_transfer(have: int, code: int, served: int, got: int,
							expected_size: int, is_archive: bool) -> String:
	if have > 0 and code == 200:
		return "The server did not resume the download"

	if served > 0:
		var whole := have + served
		if got != whole:
			return "Incomplete download (%s)" % _size_pair(got, whole)
		return ""

	if expected_size > 0 and not is_archive and got != expected_size:
		return "Incomplete download (%s)" % _size_pair(got, expected_size)
	return ""


## "3.1 GB of 3.3 GB", or exact bytes when rounding would print the same number
## twice. A size check that fails by a few hundred bytes otherwise reports
## "204 MB of 204 MB", which reads as a bug in the message rather than a real
## mismatch — and that is precisely the size of a zip's own headers.
static func _size_pair(got: int, want: int) -> String:
	var a := ByteSize.human(got)
	var b := ByteSize.human(want)
	if a == b:
		return "%d of %d bytes" % [got, want]
	return "%s of %s" % [a, b]
