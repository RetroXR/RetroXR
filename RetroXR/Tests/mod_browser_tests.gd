## mod_browser_tests — installing, updating and removing a mod from inside the
## app, headless, with no network and without touching the player's mods folder.
##
##   godot --headless --path RetroXR res://Tests/mod_browser_tests.tscn
##   godot --headless --path RetroXR res://Tests/mod_browser_tests.tscn -- --only=install
##
## Groups:
##   install/   a vetted file lands in the mods root, disabled; a bad one never does
##   enableall/ the Installed page's "Enable all": every mod that is off, at once
##   update/    one container per id, whatever the old one was called
##   mounted/   A MOUNTED PACK IS NOT TOUCHED UNTIL THE NEXT LAUNCH
##   remove/    removal, and the state it leaves behind
##   pending/   the moves carried over a restart, and what the list may not reach
##   apply/     what the Installed page's button would do, a pack mounted after
##              boot, and a pack that arrived after boot (rescan)
##   depends/   a mod that needs another: never mounted without it, mounted
##              after it, switched on and off with it, and says what is missing
##   packs/     one container carrying several mods: one switch, each mod as
##              itself, a mod also installed alone superseded, one in two packs
##              loaded once (packsmount/ mounts one for real)
##   catalogue/ what a mod.io reply becomes, and the request that asks for it
##   scan/      a file mod.io has not scanned clean is not offered
##   sweep/     a download nobody answered for is deleted at the next launch;
##              one is never refused for its files' extensions
##   collection/ packs: what installing and removing one comes to
##   packqueue/ packs queue behind each other, and are asked about in turn
##   packreturn/ a pack's question answered goes back to where the player was
##   keeper/    a page remakes only the tiles that changed, fills them as they come
##              near, and is not drawn at all while nobody can see it
##   consent/   NOTHING BUT THE TERMS IS ASKED OF MOD.IO BEFORE THE PLAYER AGREES
##   bundle/    one upload holding a build per platform, or a wrapped .pck
##   review/    a download waits for the player's answer, and for nothing else
##   autoinstall/ with the browser's switch on, a download installs and switches
##              on by itself (an update keeps its switch); off, it waits as before
##   space/     a file that will not fit is refused before it is fetched
##   thumbnail/ the preview image the packer insists on
##   download/  a fetch from a local server: redirect, checksum, install, refusal
##
## Every case runs against its OWN ModManager, built here and never added to the
## tree, pointed at a scratch root and a scratch state file through the two
## override seams. The `Mods` autoload and <data root>/mods are never touched,
## and almost nothing is mounted: `mounted` and `loaded` are set by hand, which
## is all the code under test reads. The one exception is apply/, which mounts a
## pack of its own under its own namespace to prove a late mount registers.
##
## Exits 0 when everything passes, 1 otherwise.
extends "res://Tests/test_suite.gd"

const MANAGER := preload("res://Scripts/Mods/mod_manager.gd")

var _only := ""
var _dir := ""
var _root := ""
var _state := ""


func _ready() -> void:
	get_tree().create_timer(120.0).timeout.connect(func():
		print("[test] TIMEOUT"); get_tree().quit(1))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.substr(7)
	_dir = OS.get_user_data_dir().replace("\\", "/") + "/mod_browser_tests"
	_root = _dir.path_join("mods")
	_state = _dir.path_join("mods.json")

	if _want("install"):   _group_install()
	if _want("batch"):     _group_batch()
	if _want("enableall"): _group_enable_all()
	if _want("update"):    _group_update()
	if _want("mounted"):   _group_mounted()
	if _want("remove"):    _group_remove()
	if _want("pending"):   _group_pending()
	if _want("catalogue"): _group_catalogue()
	if _want("scan"):      _group_scan()
	if _want("sweep"):     _group_sweep()
	if _want("collection"): _group_collection()
	if _want("packqueue"): _group_pack_queue()
	if _want("packreturn"): _group_pack_return()
	if _want("tiles"):     _group_tiles()
	if _want("filters"):   _group_filters()
	if _want("look"):      _group_look()
	if _want("installall"): _group_install_all()
	if _want("holes"):     _group_holes()
	if _want("holes2"):    await _group_holes2()
	if _want("scroll"):    await _group_scroll()
	if _want("keeper"):    await _group_keeper()
	if _want("consent"):   await _group_consent()
	if _want("bundle"):    _group_bundle()
	if _want("review"):    _group_review()
	if _want("autoinstall"): _group_auto_install()
	if _want("space"):     await _group_space()
	if _want("offthread"): await _group_offthread()
	if _want("thumbnail"): await _group_thumbnail()
	if _want("depends"):   _group_depends()
	if _want("packs"):     _group_packs()
	if _want("download"):  await _group_download()
	if _want("packsmount"): _group_packs_mount()
	# Last: it mounts a pack, and a mounted file cannot be deleted until exit.
	if _want("apply"):     _group_apply()

	_remove_tree(_dir)
	# Goes on Linux; on Windows the mounted zip is held open, and the next run's
	# _group_apply_live clears it.
	_remove_tree(_dir + "_live")
	_remove_tree(_dir + "_packs")
	_finish()


func _want(group: String) -> bool:
	return _only.is_empty() or _only == group


# ── install/ ──────────────────────────────────────────────────────────────────

func _group_install() -> void:
	var m := _fresh()
	var changed := [0]
	m.mods_changed.connect(func() -> void: changed[0] += 1)

	var staged := _stage(m, "dl-1.zip", _pack("t.one", "1.0.0"))
	var out: Dictionary = m.install(staged, {"modio_id": 7, "file_id": 70})
	_ok(bool(out["ok"]), "install/a good pack is accepted", str(out["error"]))
	_eq(str(out["id"]), "t.one", "install/reports the id it read")
	_ok(FileAccess.file_exists(_root.path_join("t.one.zip")), "install/lands as <id>.zip")
	_ok(not FileAccess.file_exists(staged), "install/staging file is gone")
	_eq(changed[0], 1, "install/announces the change once")

	var rec: ModRecord = m.mod("t.one")
	_ok(rec != null, "install/has a record without a restart")
	if rec != null:
		_eq(rec.status, ModRecord.Status.DISABLED, "install/lands disabled")
		_eq(rec.path, _root.path_join("t.one.zip"), "install/record names the installed file")
	_ok(not m.is_enabled("t.one"), "install/is not enabled for the player")
	_ok(not bool(out["restart"]), "install/a disabled mod needs no restart")
	_ok(not m.changes_waiting(), "install/nothing is pending")
	_eq(int(m.source("t.one").get("modio_id", 0)), 7, "install/keeps where it came from")
	_ok(m.find_by_source("modio_id", 7) == rec, "install/found again by its source")
	_ok(m.find_by_source("modio_id", 8) == null, "install/another source finds nothing")

	# The state has to survive the process, or a tile forgets it is installed.
	var again := _fresh(false)
	again._load_state()
	again._discover()
	_ok(again.mod("t.one") != null, "install/discovered at the next launch")
	_eq(int(again.source("t.one").get("file_id", 0)), 70, "install/source survives a restart")

	# Refusals. Each must leave the mods root exactly as it was.
	var before := _listing(_root)
	var escaped := _pack("t.two", "1.0.0")
	escaped["Scripts/evil.gd"] = "extends Node"
	out = m.install(_stage(m, "dl-2.zip", escaped))
	_ok(not bool(out["ok"]), "install/a namespace escape is refused")
	_ok(not str(out["error"]).is_empty(), "install/says why", str(out["error"]))
	_ok(not FileAccess.file_exists(m.incoming_dir().path_join("dl-2.zip")),
		"install/a refused download is deleted")

	out = m.install(_stage(m, "dl-3.zip", {"readme.txt": "not a mod"}))
	_ok(not bool(out["ok"]), "install/no manifest is refused")

	var elsewhere := _pack("t.three", "1.0.0", ["Nintendo64"])
	out = m.install(_stage(m, "dl-4.zip", elsewhere))
	_ok(not bool(out["ok"]), "install/another platform's mod is refused")
	_ok(str(out["error"]).contains(OS.get_name()), "install/names this platform", str(out["error"]))

	var junk: String = m.incoming_dir().path_join("dl-5.zip")
	var f := FileAccess.open(junk, FileAccess.WRITE)
	f.store_string("this is not a zip archive")
	f.close()
	out = m.install(junk)
	_ok(not bool(out["ok"]), "install/a corrupt archive is refused")

	_eq(_listing(_root), before, "install/refusals leave the mods root untouched")
	_ok(m.mod("t.two") == null and m.mod("t.three") == null,
		"install/a refused mod gets no record")
	m.free()
	again.free()


# ── update/ ───────────────────────────────────────────────────────────────────

func _group_update() -> void:
	# A hand-installed pack under a name of the author's choosing, then the same
	# mod from the browser. Two files with one id refuse BOTH at the next boot,
	# so the old one has to go whatever it is called.
	var m := _fresh()
	_write_zip(_root.path_join("My Cool Mod v1.zip"), _pack("t.one", "1.0.0"))
	m._discover()
	_eq(m.mod("t.one").manifest.version, "1.0.0", "update/starts on the old version")
	m.set_enabled("t.one", true)

	var out: Dictionary = m.install(_stage(m, "dl-1.zip", _pack("t.one", "2.0.0")),
		{"modio_id": 7})
	_ok(bool(out["ok"]), "update/accepted", str(out["error"]))
	_eq(_listing(_root), PackedStringArray(["t.one.zip"]), "update/one container remains")
	_eq(m.mod("t.one").manifest.version, "2.0.0", "update/record is the new version")
	_ok(m.is_enabled("t.one"), "update/the player's switch is kept")
	_eq(m.mod("t.one").status, ModRecord.Status.PENDING, "update/an enabled mod waits for a restart")
	_ok(bool(out["restart"]), "update/says a restart is needed")

	var boot := _fresh(false)
	boot._load_state()
	boot._discover()
	_eq(boot.mod("t.one").status, ModRecord.Status.DISABLED,
		"update/no duplicate refusal at the next launch")
	_ok(boot.unreadable().is_empty(), "update/nothing unreadable left behind")
	boot.free()

	# The same when the player really had two copies. Both go.
	var d := _fresh()
	_write_zip(_root.path_join("a.zip"), _pack("t.dup", "1.0.0"))
	_write_zip(_root.path_join("b.zip"), _pack("t.dup", "1.0.0"))
	d._discover()
	_eq(d.mod("t.dup").status, ModRecord.Status.REFUSED, "update/a double install is refused")
	out = d.install(_stage(d, "dl-9.zip", _pack("t.dup", "1.1.0")))
	_ok(bool(out["ok"]), "update/installing over a double install works", str(out["error"]))
	_eq(_listing(_root), PackedStringArray(["t.dup.zip"]), "update/both old copies are gone")
	_eq(d.mod("t.dup").status, ModRecord.Status.DISABLED, "update/and it is no longer refused")
	m.free()
	d.free()

	# Update all queues every mod at once and the downloader runs one: those
	# waiting behind it are on the Activity page as queued, not missing from it.
	var view := SpawnMenuModsView.create(null)
	var dl := ModDownloader.new()
	view.downloader = dl
	dl.job_queued.connect(view._on_job_queued)
	dl.job_cancelled.connect(view._on_job_cancelled)
	dl._current_key = "modio-500"   # one downloading; nothing is fetched
	dl.enqueue("modio-501", "Second", "http://127.0.0.1:1/x", 0, "", {"modio_id": 501})
	var queued := Activity.job(SpawnMenuModsView._toast_key("modio-501"))
	_ok(not queued.is_empty(), "update/a download waiting its turn is on the Activity page")
	_eq(int(queued.get("state", -1)), ActivityLog.State.QUEUED, "update/and it says it is queued")
	_ok((queued.get("cancel", Callable()) as Callable).is_valid(), "update/and it can be cancelled from there")
	dl.cancel("modio-501")
	_ok(not ActivityLog.is_live(Activity.job(SpawnMenuModsView._toast_key("modio-501"))),
		"update/cancelled from the queue, it is no longer live")
	Activity.dismiss(SpawnMenuModsView._toast_key("modio-501"))
	dl._current_key = ""
	dl.free()
	view.free()


# ── mounted/ ──────────────────────────────────────────────────────────────────

func _group_mounted() -> void:
	var m := _fresh()
	_write_zip(_root.path_join("t.one.zip"), _pack("t.one", "1.0.0"))
	m._discover()
	m.set_enabled("t.one", true)
	var rec: ModRecord = m.mod("t.one")
	rec.status = ModRecord.Status.LOADED
	rec.mounted = true
	rec.loaded = true
	var old_bytes := FileAccess.get_file_as_bytes(_root.path_join("t.one.zip"))

	var out: Dictionary = m.install(_stage(m, "dl-1.zip", _pack("t.one", "2.0.0")))
	_ok(bool(out["ok"]) and bool(out["restart"]), "mounted/an update is accepted for later")
	_eq(FileAccess.get_file_as_bytes(_root.path_join("t.one.zip")), old_bytes,
		"mounted/the mounted file is byte-for-byte untouched")
	_ok(m.mod("t.one") == rec, "mounted/the record still describes what is mounted")
	_eq(rec.manifest.version, "1.0.0", "mounted/version shown is the one running")
	_eq(rec.update_staged, "2.0.0", "mounted/the waiting version is recorded")
	_eq(rec.update_size, ByteSize.on_disk(m.incoming_dir().path_join("t.one.zip")),
		"mounted/with the waiting pack's own size")
	_eq(rec.update_files, 2, "mounted/and its file count")
	_ok(rec.size != rec.update_size or rec.files == rec.update_files,
		"mounted/while size and files go on describing the running pack")
	_eq(SpawnMenuModsView.installed_status_text(rec), "Updates to 2.0.0 at next restart",
		"mounted/the page says which version is coming")
	_eq(m.fingerprint(), PackedStringArray(["t.one@1.0.0"]),
		"mounted/the netplay fingerprint is still this session's")
	_ok(m.changes_waiting(), "mounted/a restart is pending")
	_ok(FileAccess.file_exists(m.incoming_dir().path_join("t.one.zip")),
		"mounted/the update waits in incoming")

	# A second update before the restart replaces the first; it does not queue behind it.
	out = m.install(_stage(m, "dl-2.zip", _pack("t.one", "3.0.0")))
	_eq(rec.update_staged, "3.0.0", "mounted/a newer update supersedes the waiting one")
	# The picture: the waiting pack's when it has one, else the running pack's.
	var here := ImageTexture.create_from_image(Image.create(16, 9, false, Image.FORMAT_RGB8))
	var coming := ImageTexture.create_from_image(Image.create(16, 9, false, Image.FORMAT_RGB8))
	rec.thumbnail = here
	_ok(SpawnMenuModsView.picture_of(rec) == here, "mounted/a waiting pack with no picture leaves the running one's")
	rec.update_thumbnail = coming
	_ok(SpawnMenuModsView.picture_of(rec) == coming, "mounted/a waiting pack's own picture is the one shown")
	# The same number again is a new copy, and is not called an update to itself.
	m.install(_stage(m, "dl-3.zip", _pack("t.one", "1.0.0")))
	_eq(SpawnMenuModsView.installed_status_text(rec), "A new copy of 1.0.0 installs at next restart",
		"mounted/a re-download of the running version is not called an update")
	_ok(rec.update_thumbnail == null, "mounted/and a newer download replaces the waiting picture with its own")
	# Back to the update the cases below expect to find after the restart.
	m.install(_stage(m, "dl-4.zip", _pack("t.one", "3.0.0")))
	_eq(m._pending.size(), 1, "mounted/one pending move per mod")

	var boot := _fresh(false)
	boot._load_state()
	boot._apply_pending()
	boot._discover()
	_eq(boot.mod("t.one").manifest.version, "3.0.0", "mounted/the update is in place after a restart")
	_ok(boot.is_enabled("t.one"), "mounted/still enabled after the update")
	_eq(boot._pending.size(), 0, "mounted/the pending list is cleared")
	_eq(_listing(boot.incoming_dir()), PackedStringArray(), "mounted/incoming is empty again")
	boot.free()

	# Removing a mounted mod: same rule.
	var r := _fresh()
	_write_zip(_root.path_join("t.gone.zip"), _pack("t.gone", "1.0.0"))
	r._discover()
	r.set_enabled("t.gone", true)
	var grec: ModRecord = r.mod("t.gone")
	grec.status = ModRecord.Status.LOADED
	grec.mounted = true
	grec.loaded = true
	out = r.remove("t.gone")
	_ok(bool(out["ok"]) and bool(out["restart"]), "mounted/removal is accepted for later")
	_ok(FileAccess.file_exists(_root.path_join("t.gone.zip")), "mounted/the file is still there")
	_ok(grec.removal_staged, "mounted/the record says it is going")
	_ok(not r.is_enabled("t.gone"), "mounted/it will not load again")
	_eq(r.fingerprint(), PackedStringArray(["t.gone@1.0.0"]),
		"mounted/a mod being removed is still in this session's fingerprint")
	r.set_enabled("t.gone", true)
	_ok(not r.is_enabled("t.gone"), "mounted/a mod on its way out cannot be re-enabled")

	var boot2 := _fresh(false)
	boot2._load_state()
	boot2._apply_pending()
	boot2._discover()
	_ok(boot2.mod("t.gone") == null, "mounted/the mod is gone after a restart")
	_ok(not FileAccess.file_exists(_root.path_join("t.gone.zip")), "mounted/and so is its file")
	boot2.free()
	m.free()
	r.free()


# ── batch/ ─────────────────────────────────────────────

## Several changes to the loader as one, and an install that does not vet twice.
func _group_batch() -> void:
	var m := _fresh()
	var changed := [0]
	m.mods_changed.connect(func() -> void: changed[0] += 1)
	var out: Dictionary = {}

	# A pack of several is ONE change: held, the loader installs, enables and
	# tags each but writes its state and says so once, when it is let go. Each
	# used to rebuild every list in the menu, in the frame Install was pressed.
	changed[0] = 0
	var state_file: String = m.state_path_override
	var stamp_before := FileAccess.get_file_as_string(state_file)
	m.hold_changes()
	m.hold_changes()
	for i in 3:
		var held: Dictionary = m.install(_stage(m, "held-%d.zip" % i, _pack("t.held%d" % i, "1.0.0")), {"modio_id": 20 + i})
		_ok(bool(held["ok"]), "batch/held, member %d still installs" % i, str(held["error"]))
		m.set_enabled("t.held%d" % i, true)
		m.set_source("t.held%d" % i, {"modio_id": 20 + i, "file_id": 5})
	_eq(changed[0], 0, "batch/held, nothing is announced while the batch runs")
	_eq(FileAccess.get_file_as_string(state_file), stamp_before, "batch/and the state file is not rewritten")
	m.release_changes()
	_eq(changed[0], 0, "batch/an inner release says nothing either")
	m.release_changes()
	_eq(changed[0], 1, "batch/let go, the whole batch is announced once")
	_ok(FileAccess.get_file_as_string(state_file).contains("t.held2"), "batch/and written once, with all of it")
	_ok(m.is_enabled("t.held0") and int(m.source("t.held2").get("file_id", 0)) == 5, "batch/nothing done while held was lost")
	m.release_changes()
	m.set_enabled("t.held0", false)
	_ok(FileAccess.get_file_as_string(state_file).contains("\"t.held0\": false"), "batch/a release too many leaves it working")

	# An install handed the vetting its caller already did does not repeat it;
	# one handed vetting for some other file, or a failed one, vets for itself.
	var good := _stage(m, "pre-1.zip", _pack("t.pre", "1.0.0"))
	var info: Dictionary = m.vet(good)
	var lie := info.duplicate()
	lie["manifest"] = ModManifest.parse({"id": "t.lie", "api_version": 1, "entry": "res://mods/t.lie/m.gd",
		"name": "Lie", "version": "9.9.9"})
	out = m.install(good, {}, lie)
	_eq(str(out.get("id", "")), "t.lie", "batch/vetting handed in for this file is used as given")
	var other := _stage(m, "pre-2.zip", _pack("t.other", "1.0.0"))
	out = m.install(other, {}, info)
	_eq(str(out.get("id", "")), "t.other", "batch/vetting for another file is not believed")
	var broken := _stage(m, "pre-3.zip", {"readme.txt": "not a mod"})
	var bad_info := {"manifest": lie["manifest"], "path": broken, "error": "", "files": PackedStringArray(), "thumbnail": null}
	DirAccess.remove_absolute(broken)
	out = m.install(broken, {}, bad_info)
	_ok(not bool(out["ok"]), "batch/nor is vetting for a file that is no longer there")


# ── enableall/ ────────────────────────────────────────────────────────────────

## The Installed page's "Enable all": every mod that is off switched on at once,
## saved, and nothing offered once none is off.
func _group_enable_all() -> void:
	var m := _fresh()
	for i in 3:
		var out: Dictionary = m.install(_stage(m, "all-%d.zip" % i, _pack("t.all%d" % i, "1.0.0")), {})
		_ok(bool(out["ok"]), "enableall/member %d installs" % i, str(out["error"]))
	m.set_enabled("t.all1", true)
	_eq(m.switchable_off().size(), 2, "enableall/two of the three are off")
	_eq(m.enable_all(), 2, "enableall/it switches on the two that were off")
	_ok(m.is_enabled("t.all0") and m.is_enabled("t.all1") and m.is_enabled("t.all2"),
		"enableall/and all three are on")
	_ok(FileAccess.get_file_as_string(m.state_path_override).contains("\"t.all2\": true"),
		"enableall/and that is saved")
	_eq(m.enable_all(), 0, "enableall/with none off it does nothing")
	_ok(m.switchable_off().is_empty(), "enableall/and offers nothing")


# ── remove/ ───────────────────────────────────────────────────────────────────

func _group_remove() -> void:
	var m := _fresh()
	m.install(_stage(m, "dl-1.zip", _pack("t.one", "1.0.0")), {"modio_id": 7})
	m.set_enabled("t.one", true)
	var out: Dictionary = m.remove("t.one")
	_ok(bool(out["ok"]) and not bool(out["restart"]), "remove/an unmounted mod goes at once")
	_eq(_listing(_root), PackedStringArray(), "remove/its file is deleted")
	_ok(m.mod("t.one") == null, "remove/its record is dropped")
	_ok(not m.is_enabled("t.one"), "remove/its switch is cleared")
	_ok(m.source("t.one").is_empty(), "remove/its source is forgotten")
	_ok(not m.changes_waiting(), "remove/nothing waits on a restart")
	_ok(not bool(m.remove("t.one")["ok"]), "remove/twice is an error, not a crash")

	# Reinstalling must not come back enabled on the strength of the old switch.
	m.install(_stage(m, "dl-2.zip", _pack("t.one", "1.0.0")))
	_eq(m.mod("t.one").status, ModRecord.Status.DISABLED, "remove/a reinstall lands disabled")

	var junk := _root.path_join("broken.zip")
	var f := FileAccess.open(junk, FileAccess.WRITE)
	f.store_string("nope")
	f.close()
	var u := _fresh(false)
	u._discover()
	_eq(u.unreadable().size(), 1, "remove/a corrupt pack is listed")
	_ok(not u.remove_unreadable(_root.path_join("t.one.zip")),
		"remove/remove_unreadable will not delete a readable mod")
	_ok(FileAccess.file_exists(_root.path_join("t.one.zip")), "remove/and the mod is still there")
	_ok(u.remove_unreadable(junk), "remove/a corrupt pack can be deleted")
	_ok(not FileAccess.file_exists(junk), "remove/and its file goes")
	m.free()
	u.free()


# ── pending/ ──────────────────────────────────────────────────────────────────

func _group_pending() -> void:
	# The pending list is a JSON file on disk. Nothing in it may reach a file
	# outside the mods root, or one that is not a mod container.
	var m := _fresh()
	var outside := _dir.path_join("precious.zip")
	_write_zip(outside, {"a.txt": "keep me"})
	var note := _root.path_join("notes.txt")
	var f := FileAccess.open(note, FileAccess.WRITE)
	f.store_string("keep me too")
	f.close()
	_write_zip(_root.path_join("victim.zip"), _pack("t.v", "1.0.0"))

	JsonStore.write_dict(_state, {"enabled": {}, "pending": [
		{"op": "remove", "id": "x", "files": ["../precious.zip", "notes.txt", outside]},
		{"op": "install", "id": "y", "from": "../precious.zip", "to": "y.zip", "replaces": []},
		{"op": "install", "id": "z", "from": "missing.zip", "to": "z.zip",
			"replaces": ["victim.zip"]},
		{"op": "format-the-disk"},
		"not even a dictionary",
	]}, "")
	var boot := _fresh(false)
	boot._load_state()
	boot._apply_pending()
	_ok(FileAccess.file_exists(outside), "pending/a path cannot climb out of the mods root")
	_ok(FileAccess.file_exists(note), "pending/a non-container is never deleted")
	_ok(not FileAccess.file_exists(_root.path_join("y.zip")),
		"pending/an install cannot pull a file in from outside incoming")
	_ok(FileAccess.file_exists(_root.path_join("victim.zip")),
		"pending/an install whose file is missing replaces nothing")
	_eq(boot._pending.size(), 0, "pending/the list is cleared even when ops were skipped")
	_ok(not boot.changes_waiting(), "pending/and no restart is asked for again")
	DirAccess.remove_absolute(outside)
	m.free()
	boot.free()


# ── apply/ ────────────────────────────────────────────────────────────────────

## The button on the Installed page: what is waiting, whether it can be loaded
## into the room now or needs a restart, and what a late mount does.
func _group_apply() -> void:
	# Switching a new mod on is a change that can be applied now.
	var m := _fresh()
	_write_zip(_root.path_join("t.new.zip"), _pack("t.new", "1.0.0"))
	m._discover()
	_ok(not m.changes_waiting(), "apply/nothing waits after a boot")
	m.set_enabled("t.new", true)
	var plan: Dictionary = m.apply_plan()
	_eq(_ids(plan["live"]), ["t.new"], "apply/a new mod switched on can be loaded now")
	_ok(not bool(plan["restart"]), "apply/and needs no restart")
	_eq(str(plan["blocked"]), "", "apply/and nothing blocks it outside netplay")
	# Switched off again it is not a change at all. This used to stay PENDING, so
	# the page asked for a restart that would have changed nothing.
	m.set_enabled("t.new", false)
	_eq(m.mod("t.new").status, ModRecord.Status.DISABLED, "apply/on then off again is back to disabled")
	_ok(not m.changes_waiting(), "apply/and nothing waits")

	# Load order among the mods applied together is a boot's: priority, then id.
	_write_zip(_root.path_join("t.b.zip"), _pack_with("t.b", {"priority": 0}))
	_write_zip(_root.path_join("t.a.zip"), _pack_with("t.a", {"priority": 5}))
	_write_zip(_root.path_join("t.c.zip"), _pack_with("t.c", {"priority": 0}))
	m.rescan()
	for id: String in ["t.a", "t.b", "t.c"]:
		m.set_enabled(id, true)
	_eq(_ids(m.apply_plan()["live"]), ["t.b", "t.c", "t.a"],
		"apply/in a boot's order: priority, then id")

	# One that replaces a shipped RESOURCE loads live: the cached copy is updated
	# in place (ModManager._refresh_cached). One that replaces a shipped SCRIPT
	# takes a restart -- a script cannot be swapped under the objects running it.
	var scened := _pack_with("t.shadowres", {"claims": ["res://Scenes/Objects/tv.tscn"]})
	scened["Scenes/Objects/tv.tscn"] = "[gd_scene format=3]"
	_write_zip(_root.path_join("t.shadowres.zip"), scened)
	m.rescan()
	m.set_enabled("t.shadowres", true)
	plan = m.apply_plan()
	_ok(_ids(plan["live"]).has("t.shadowres") and not bool(plan["restart"]),
		"apply/a mod replacing a shipped resource loads live")
	m.set_enabled("t.shadowres", false)
	var claimed := _pack_with("t.shadow", {"claims": ["res://Scripts/UI/spawn_menu/menu_icons.gd"]})
	claimed["Scripts/UI/spawn_menu/menu_icons.gd"] = "extends RefCounted"
	_write_zip(_root.path_join("t.shadow.zip"), claimed)
	m.rescan()
	m.set_enabled("t.shadow", true)
	plan = m.apply_plan()
	_ok(bool(plan["restart"]), "apply/a mod replacing a shipped script needs a restart")
	_ok(not _ids(plan["live"]).has("t.shadow"), "apply/and is not loaded live")
	m.free()

	# A running mod switched off keeps running until the restart, so it stays in
	# the netplay fingerprint; switched on again it is no change.
	var r := _fresh()
	_write_zip(_root.path_join("t.run.zip"), _pack("t.run", "1.0.0"))
	r._discover()
	r.set_enabled("t.run", true)
	var run: ModRecord = r.mod("t.run")
	run.status = ModRecord.Status.LOADED
	run.mounted = true
	run.loaded = true
	r.set_enabled("t.run", false)
	_eq(run.status, ModRecord.Status.PENDING, "apply/a running mod switched off waits")
	var off_plan: Dictionary = r.apply_plan()
	_ok(_ids(off_plan["unload"]) == ["t.run"] and not bool(off_plan["restart"]),
		"apply/to be unloaded live, not for a restart")
	_eq(r.fingerprint(), PackedStringArray(["t.run@1.0.0"]),
		"apply/and is still in this session's fingerprint until it is")
	r.set_enabled("t.run", true)
	_eq(run.status, ModRecord.Status.LOADED, "apply/switched back on it is simply loaded")
	_ok(not r.changes_waiting(), "apply/and nothing waits")
	# Mounted and failed: neither position of the switch changes this session.
	run.loaded = false
	run.fail("entry script did not compile")
	r.set_enabled("t.run", false)
	r.set_enabled("t.run", true)
	_eq(run.status, ModRecord.Status.FAILED, "apply/a failed mount stays failed either way")
	_ok(not r.changes_waiting(), "apply/and asks for nothing")
	# A removal parked for the next launch is unloaded live; an update parked
	# without `live_ok` (one copy replaces a shipped file) still needs a restart.
	run.status = ModRecord.Status.LOADED
	run.loaded = true
	r._pending.append({"op": "remove", "id": "t.run", "files": ["t.run.zip"]})
	_ok(_ids(r.apply_plan()["unload"]) == ["t.run"] and not bool(r.apply_plan()["restart"]),
		"apply/a running mod removed is unloaded live")
	r._pending.clear()
	r._pending.append({"op": "install", "id": "t.run", "from": "t.run.zip", "to": "t.run.zip",
		"live_ok": false})
	_ok(bool(r.apply_plan()["restart"]), "apply/an update that cannot go live needs a restart")
	r.free()

	_group_apply_rescan()
	_group_apply_live()
	_group_apply_unload_update()


## Packs that arrive after boot -- by hand, over adb, through the LAN server.
func _group_apply_rescan() -> void:
	var m := _fresh()
	m._discover()
	var changed := [0]
	m.mods_changed.connect(func() -> void: changed[0] += 1)
	_write_zip(_root.path_join("t.late.zip"), _pack("t.late", "1.0.0"))
	_eq(m.rescan(), 1, "apply/rescan finds a pack added since boot")
	_eq(m.mod("t.late").status, ModRecord.Status.DISABLED, "apply/and it lands disabled")
	_eq(changed[0], 1, "apply/and says so")
	_eq(m.rescan(), 0, "apply/a second rescan finds nothing new")
	_eq(changed[0], 1, "apply/and says nothing")
	# Switched on in an earlier session, then deleted and copied back in.
	m._enabled["t.back"] = true
	_write_zip(_root.path_join("t.back.zip"), _pack("t.back", "1.0.0"))
	m.rescan()
	_eq(m.mod("t.back").status, ModRecord.Status.PENDING,
		"apply/an id already switched on arrives waiting to apply")
	# Half-copied, then finished.
	var half := _root.path_join("t.half.zip")
	var f := FileAccess.open(half, FileAccess.WRITE)
	f.store_string("PK half a zip")
	f.close()
	m.rescan()
	_eq(m.unreadable().size(), 1, "apply/a half-copied pack is listed as unreadable")
	_write_zip(half, _pack("t.half", "1.0.0"))
	m.rescan()
	_ok(m.mod("t.half") != null, "apply/and is read again once it is whole")
	_ok(m.unreadable().is_empty(), "apply/and is no longer listed as unreadable")
	# A second copy of a mod already here is the next boot's to judge.
	var before: ModRecord = m.mod("t.late")
	_write_zip(_root.path_join("t.late copy.zip"), _pack("t.late", "2.0.0"))
	_eq(m.rescan(), 0, "apply/a second copy of a known id adds nothing")
	_ok(m.mod("t.late") == before and before.manifest.version == "1.0.0",
		"apply/and leaves the record alone")
	m.free()


## A real mount after boot. The pack lives in its own folder, away from _dir: a
## mounted container stays open until the process exits, and on Windows that
## means it cannot be deleted (the next run clears it).
func _group_apply_live() -> void:
	var live_dir := _dir + "_live"
	_remove_tree(live_dir)
	var root := live_dir.path_join("mods")
	DirAccess.make_dir_recursive_absolute(root)
	var m: Node = MANAGER.new()
	m.mods_root_override = root
	m.state_path_override = live_dir.path_join("mods.json")
	# _ready never runs on a manager outside the tree, and a refused registration
	# withdraws through the hooks.
	m._hooks = ModHooks.new(get_tree())
	var good := _pack("t.live", "1.0.0")
	good["mods/t.live/m.gd"] = "extends RetroMod\n\nfunc register(api: ModApi) -> void:\n" \
		+ "\tapi.register_tv_shell(\"t.live:crt\", \"res://mods/t.live/crt.tscn\", \"Live fixture\")\n"
	good["mods/t.live/crt.tscn"] = "[gd_scene format=3]\n\n[node name=\"Crt\" type=\"Node3D\"]\n"
	_write_zip(root.path_join("t.live.zip"), good)
	var bad := _pack("t.livebad", "1.0.0")
	bad["mods/t.livebad/m.gd"] = "extends RetroMod\n\nfunc register(api: ModApi) -> void:\n" \
		+ "\tapi.register_tv_shell(\"t.livebad:crt\", \"res://mods/t.livebad/none.tscn\", \"Bad\")\n"
	_write_zip(root.path_join("t.livebad.zip"), bad)
	# One that needs the good one, ahead of it by priority; one that needs the bad.
	_write_zip(root.path_join("t.liveneeds.zip"),
		_pack_with("t.liveneeds", {"priority": -5, "dependencies": ["t.live"]}))
	_write_zip(root.path_join("t.liveneedsbad.zip"),
		_pack_with("t.liveneedsbad", {"dependencies": ["t.livebad"]}))
	m._discover()
	m.set_enabled("t.live", true)
	m.set_enabled("t.livebad", true)
	m.set_enabled("t.liveneeds", true)
	m.set_enabled("t.liveneedsbad", true)
	var applied := [0]
	m.mods_applied.connect(func() -> void: applied[0] += 1)

	var mounted: Array = m.apply_live()
	# t.liveneeds is first by priority, so what it needs is mounted ahead of it.
	_eq(_ids(mounted), ["t.live", "t.liveneeds", "t.livebad", "t.liveneedsbad"],
		"apply/each waiting mod is tried, a dependency just ahead of what needs it")
	var needs: ModRecord = m.mod("t.liveneeds")
	_ok(needs.loaded, "depends/a mod mounted after the dependency it needs loads")
	var needsbad: ModRecord = m.mod("t.liveneedsbad")
	_ok(not needsbad.mounted and needsbad.status == ModRecord.Status.FAILED,
		"depends/one whose dependency failed to register is never mounted")
	_ok(needsbad.reason.contains("did not load"), "depends/and says so", needsbad.reason)
	var rec: ModRecord = m.mod("t.live")
	_eq(rec.status, ModRecord.Status.LOADED, "apply/a late mount registers")
	_ok(rec.mounted and rec.loaded, "apply/and is running")
	_ok(_has_tv_shell("t.live:crt"), "apply/what it registered is there to be read")
	_eq(applied[0], 1, "apply/mods_applied says so once")
	_eq(m.fingerprint(), PackedStringArray(["t.live@1.0.0", "t.liveneeds@1.0.0"]),
		"apply/and netplay is told about what loaded, and only that")
	var badrec: ModRecord = m.mod("t.livebad")
	_eq(badrec.status, ModRecord.Status.FAILED, "apply/a refused registration fails")
	_ok(badrec.reason.contains("refused"), "apply/and says why", badrec.reason)
	_ok(not m.changes_waiting(), "apply/nothing waits once applied")
	_eq((m.apply_live() as Array).size(), 0, "apply/a second apply mounts nothing")
	_eq(applied[0], 1, "apply/and says nothing")
	rec.api.withdraw()
	needs.api.withdraw()
	_ok(not _has_tv_shell("t.live:crt"), "apply/withdrawn, the registry is clean for what runs next")
	m.free()


## Off, removed, updated and replacing a shipped resource -- all without a
## restart. REAL mounts, like apply/'s, each pack in a folder of its own outside
## _dir (Windows holds a mounted zip open until the process exits). The shipped
## material it replaces stays replaced for the rest of this run, which is why
## apply/ is the suite's last group.
func _group_apply_unload_update() -> void:
	var live_dir := _dir + "_live2"
	_remove_tree(live_dir)
	var root := live_dir.path_join("mods")
	DirAccess.make_dir_recursive_absolute(root)
	var m: Node = MANAGER.new()
	m.mods_root_override = root
	m.state_path_override = live_dir.path_join("mods.json")
	m._hooks = ModHooks.new(get_tree())
	DirAccess.make_dir_recursive_absolute(m.incoming_dir())
	var entry := func(mod_id: String, shell: String, extra: String = "") -> String:
		return "extends RetroMod\n\nfunc register(api: ModApi) -> void:\n" \
			+ "\tapi.register_tv_shell(\"%s\", \"res://mods/%s/crt.tscn\", \"%s\")\n" % [shell, mod_id, shell] \
			+ extra
	var pack := func(mod_id: String, version: String, shell: String, extra: String = "") -> Dictionary:
		var d := _pack(mod_id, version)
		d["mods/%s/m.gd" % mod_id] = entry.call(mod_id, shell, extra)
		d["mods/%s/crt.tscn" % mod_id] = "[gd_scene format=3]\n\n[node name=\"Crt\" type=\"Node3D\"]\n"
		return d

	# ── switched off while running: unloaded live, and back on again live ──
	var on_room := "\tapi.on_scene_content_ready(_room)\n\nstatic func _room(_id: String) -> void:\n\tpass\n"
	_write_zip(root.path_join("t.off.zip"), pack.call("t.off", "1.0.0", "t.off:crt", on_room))
	m._discover()
	var rooms_before := SceneManager.scene_content_ready.get_connections().size()
	m.set_enabled("t.off", true)
	m.apply_live()
	var off: ModRecord = m.mod("t.off")
	_ok(off.loaded and _has_tv_shell("t.off:crt"), "live/a mod is running")
	_eq(SceneManager.scene_content_ready.get_connections().size(), rooms_before + 1,
		"live/and waits for rooms")
	m.set_enabled("t.off", false)
	var plan: Dictionary = m.apply_plan()
	_ok(_ids(plan["unload"]) == ["t.off"] and not bool(plan["restart"]),
		"live/switched off, it can be unloaded without a restart")
	m.apply_live()
	_ok(not off.loaded and off.unloaded and not _has_tv_shell("t.off:crt"),
		"live/unloaded, nothing it registered is left")
	_eq(SceneManager.scene_content_ready.get_connections().size(), rooms_before,
		"live/and it no longer hears about rooms")
	_eq(off.status, ModRecord.Status.DISABLED, "live/it reads as off")
	_ok(not m.fingerprint().has("t.off@1.0.0"), "live/and netplay is no longer told it runs")
	_ok(not m.changes_waiting(), "live/nothing waits")
	m.set_enabled("t.off", true)
	_ok(_ids(m.apply_plan()["live"]) == ["t.off"], "live/switched on again it loads live")
	m.apply_live()
	_ok(off.loaded and _has_tv_shell("t.off:crt"), "live/from the pack still mounted")

	# ── removed while running: unloaded now, the file goes next launch ──
	m.remove("t.off")
	_ok(_ids(m.apply_plan()["unload"]) == ["t.off"] and not bool(m.apply_plan()["restart"]),
		"live/removed, it is unloaded without a restart")
	m.apply_live()
	_ok(not _has_tv_shell("t.off:crt") and not m.changes_waiting(),
		"live/gone now, and nothing waits")
	_ok(bool(m._pending_op("t.off", "remove").get("live", false)),
		"live/its file is still deleted at the next launch")
	_eq(SpawnMenuModsView.installed_status_text(off), "Removed — its file goes at the next launch",
		"live/and its page says so")

	# ── updated while running: the new copy registers, no restart ──
	# With a model's files held for the next spawn (ModelWarmer), as a player who has spawned it has.
	var with_files := func(d: Dictionary, version: String, size: float, connector: String) -> Dictionary:
		d["mods/t.up/helper.gd"] = "extends RefCounted\n\nconst VERSION := \"%s\"\n" % version
		d["mods/t.up/box.tres"] = "[gd_resource type=\"BoxMesh\" format=3]\n\n[resource]\nsize = Vector3(%s, 1, 1)\n" % size
		d["mods/t.up/body.tscn"] = "[gd_scene format=3]\n\n[node name=\"Body%s\" type=\"Node3D\"]\n" % version[0]
		d["mods/t.up/lead.tscn"] = """[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://Scripts/Objects/cables/rca_plug.gd" id="1"]

[node name="Lead" type="RigidBody3D"]
script = ExtResource("1")
connector = "%s"
""" % connector
		return d
	_write_zip(root.path_join("t.up.zip"), with_files.call(pack.call("t.up", "1.0.0", "t.up:v1"), "1.0.0", 1.0, "t.up:old"))
	m.rescan()
	m.set_enabled("t.up", true)
	m.apply_live()
	var up: ModRecord = m.mod("t.up")
	_ok(up.loaded and _has_tv_shell("t.up:v1"), "live/version 1 runs")
	for file: String in ["helper.gd", "box.tres", "body.tscn"]:
		ModelWarmer.hold("res://mods/t.up/" + file, load("res://mods/t.up/" + file))
	SpawnAssets._tv_levels["res://mods/t.up/crt.tscn"] = PackedStringArray(["res://mods/t.up/gone.glb"])
	var box := ModelWarmer.held("res://mods/t.up/box.tres") as Mesh
	_eq([MeshArraysCache.bounds(box, Transform3D.IDENTITY).size.x, MeshArraysCache.hull_shape(box, false).points.size(),
		ConnectorScan.of_scene("res://mods/t.up/lead.tscn")["plugs"]], [1.0, 8, PackedStringArray(["t.up:old"])],
		"live/what is asked of its files is version 1's")
	var v2 := _write_zip(m.incoming_dir().path_join("dl-up.zip"),
		with_files.call(pack.call("t.up", "2.0.0", "t.up:v2"), "2.0.0", 3.0, "t.up:new"))
	m.install(v2, {"modio_id": 77})
	plan = m.apply_plan()
	_ok(_ids(plan["update"]) == ["t.up"] and not bool(plan["restart"]),
		"live/its update can be applied without a restart")
	m.apply_live()
	_ok(not _has_tv_shell("t.up:v1") and _has_tv_shell("t.up:v2"),
		"live/version 2's registrations replace version 1's (its cached entry script reloaded)")
	_eq(up.manifest.version, "2.0.0", "live/the record is the new version")
	_ok(SpawnAssets._tv_levels.is_empty(), "live/a cabinet's levels are asked for again")
	_eq(up.reason, "", "live/held files do not leave parts of it at the old version")
	_eq(ModelWarmer.held("res://mods/t.up/helper.gd").get("VERSION"), "2.0.0", "live/a held script is version 2's")
	var body := (ModelWarmer.held("res://mods/t.up/body.tscn") as PackedScene).instantiate()
	_eq(str(body.name), "Body2", "live/a held scene is version 2's")
	body.free()
	box = ModelWarmer.held("res://mods/t.up/box.tres") as Mesh
	_eq([(box as BoxMesh).size.x, MeshArraysCache.bounds(box, Transform3D.IDENTITY).size.x], [3.0, 3.0],
		"live/a held mesh is version 2's, and so is what is worked out from it")
	var reach := 0.0
	for p: Vector3 in MeshArraysCache.hull_shape(box, false).points:
		reach = maxf(reach, p.x)
	_eq(reach, 1.5, "live/and its shared shape")
	_eq(ConnectorScan.of_scene("res://mods/t.up/lead.tscn")["plugs"], PackedStringArray(["t.up:new"]),
		"live/and what its lead plugs into")
	_eq(m.fingerprint().has("t.up@2.0.0"), true, "live/and netplay is told the new version")
	_ok(not m.changes_waiting() and up.update_staged.is_empty(), "live/nothing waits")

	# ── a pack updated while running: swapped member by member, no restart ──
	# v1 carries a, b (needs a) and c; v2 carries a and b at 2.0.0, drops c and
	# adds d. A member's helper script is held by an object for the last part.
	var pack_v := func(version: String, ids: Array) -> Dictionary:
		var members := {}
		for id: String in ids:
			members[id] = {"version": version}
			if id == "t.upb":
				members[id]["dependencies"] = ["t.upa"]
		var d := _pack_of("t.upk", members, {"version": version})
		for id: String in ids:
			d["mods/%s/m.gd" % id] = entry.call(id, "%s:%s" % [id, version])
			d["mods/%s/crt.tscn" % id] = "[gd_scene format=3]\n\n[node name=\"Crt\" type=\"Node3D\"]\n"
			d["mods/%s/helper.gd" % id] = "extends RefCounted\n\nconst VERSION := \"%s\"\n" % version
		return d
	_write_zip(root.path_join("t.upk.zip"), pack_v.call("1.0.0", ["t.upa", "t.upb", "t.upc"]))
	m.rescan()
	m.set_enabled("t.upk", true)
	m.apply_live()
	var upa: ModRecord = m.mod("t.upa")
	_ok(upa.loaded and _has_tv_shell("t.upa:1.0.0") and _has_tv_shell("t.upc:1.0.0"),
		"live/a pack runs, every member")
	_eq(load("res://mods/t.upa/helper.gd").get("VERSION"), "1.0.0", "live/its v1 helper is cached")
	m.install(_write_zip(m.incoming_dir().path_join("dl-upk.zip"),
		pack_v.call("2.0.0", ["t.upa", "t.upb", "t.upd"])), {"modio_id": 78})
	plan = m.apply_plan()
	_ok(_ids(plan["update"]) == ["t.upk"] and not bool(plan["restart"]),
		"live/a pack's update can be applied without a restart")
	m.apply_live()
	for id: String in ["t.upa", "t.upb"]:
		_ok(not _has_tv_shell(id + ":1.0.0") and _has_tv_shell(id + ":2.0.0"),
			"live/%s registers its 2.0.0 copy, not 1.0.0" % id)
	_ok(m.mod("t.upa") == upa and upa.manifest.version == "2.0.0" and upa.loaded,
		"live/a member still carried keeps its record, at the new version")
	_eq(load("res://mods/t.upa/helper.gd").get("VERSION"), "2.0.0",
		"live/and its cached helper script is the new one")
	_ok(m.mod("t.upc") == null and not _has_tv_shell("t.upc:1.0.0"),
		"live/a member the pack dropped is gone, with what it registered")
	_ok(m.mod("t.upd") != null and m.mod("t.upd").loaded and _has_tv_shell("t.upd:2.0.0"),
		"live/a member new to the pack loads")
	_eq(m.mod("t.upk").manifest.version, "2.0.0", "live/the pack is the new version")
	_eq(Array(m.fingerprint()).filter(func(s: String) -> bool: return s.begins_with("t.up") and not s.begins_with("t.up@")),
		["t.upa@2.0.0", "t.upb@2.0.0", "t.upd@2.0.0", "t.upk@2.0.0"], "live/netplay is told the new versions")
	_ok(not m.changes_waiting(), "live/nothing waits after a pack's update")
	# A script of the pack held by an object cannot be recompiled under it: the
	# update applies what it can and asks for a restart for the rest.
	var held_helper: RefCounted = (load("res://mods/t.upa/helper.gd") as GDScript).new()
	m.install(_write_zip(m.incoming_dir().path_join("dl-upk3.zip"),
		pack_v.call("3.0.0", ["t.upa", "t.upb", "t.upd"])), {"modio_id": 78})
	_ok(_ids(m.apply_plan()["update"]) == ["t.upk"], "live/a third version is offered live too")
	m.apply_live()
	_ok(bool(m.apply_plan()["restart"]) and m.mod("t.upk").reason.contains("helper.gd"),
		"live/a script still in use leaves it waiting for a restart, and says which", m.mod("t.upk").reason)
	held_helper = null
	# A member another pack also carries: which copy runs is settled at a launch.
	var sharer := _pack_of("t.upq", {"t.upd": {"version": "1.0.0"}})
	_write_zip(root.path_join("t.upq.zip"), sharer)
	m.rescan()
	var shared_op := {"op": "install", "id": "t.upk", "members": ["t.upa", "t.upb", "t.upd"], "live_ok": true}
	_ok(not m._pack_swaps_live(m.mod("t.upk"), shared_op),
		"live/a pack sharing a member with another pack updates at a restart")
	_ok(not m._pack_swaps_live(m.mod("t.upk"), {"op": "install", "id": "t.upk", "live_ok": true}),
		"live/as does a pack's update recorded before members were")
	# The third version's restart is not this run's to take: the checks below
	# start from nothing waiting.
	m._drop_pending_for("t.upk")
	m.mod("t.upk").update_staged = ""

	# ── a new mod replacing a shipped resource: loaded live, the cache updated in place ──
	var path := "res://addons/godot-xr-tools/materials/capsule.tres"
	var held := load(path) as StandardMaterial3D
	var before := held.albedo_color
	var shadow := _pack_with("t.tint", {"claims": [path]})
	shadow["addons/godot-xr-tools/materials/capsule.tres"] = "[gd_resource type=\"StandardMaterial3D\" format=3]\n\n" \
		+ "[resource]\nalbedo_color = Color(1, 0, 0, 1)\n"
	_write_zip(root.path_join("t.tint.zip"), shadow)
	m.rescan()
	m.set_enabled("t.tint", true)
	_ok(_ids(m.apply_plan()["live"]) == ["t.tint"] and not bool(m.apply_plan()["restart"]),
		"live/a mod replacing a shipped resource loads without a restart")
	m.apply_live()
	_ok(m.mod("t.tint").loaded, "live/it loads")
	_ok(held.albedo_color.is_equal_approx(Color(1, 0, 0, 1)) and not before.is_equal_approx(held.albedo_color),
		"live/and the copy the game already held is the mod's now (updated in place)", str(held.albedo_color))

	for id: String in ["t.off", "t.up", "t.tint", "t.upa", "t.upb", "t.upd", "t.upk"]:
		var rec: ModRecord = m.mod(id)
		if rec != null and rec.api != null:
			rec.api.withdraw()
	m.free()


# ── depends/ ──────────────────────────────────────────────────────────────────

## A mod that needs another. Nothing is mounted here (apply/ mounts the real
## pair); what is checked is what the loader would mount, in which order, what
## each switch takes with it, and the sentence the page shows.
func _group_depends() -> void:
	# The manifest.
	_eq(ModManifest.parse_dependency("xenu.usba"), {"id": "xenu.usba", "min": ""},
		"depends/an id is a dependency on any version")
	_eq(ModManifest.parse_dependency(" xenu.usba >= 0.2.0 "), {"id": "xenu.usba", "min": "0.2.0"},
		"depends/id>=version is a dependency on at least that version")
	for bad: String in ["Xenu.USB", "xenu.usba>=", "xenu.usba>=1.x", ">=1.0", ""]:
		_eq(ModManifest.parse_dependency(bad), {}, "depends/'%s' is not a dependency" % bad)
	var mf := ModManifest.parse({"id": "t.gun", "api_version": 1, "entry": "res://mods/t.gun/m.gd",
		"dependencies": ["t.plug>=1.0.0"]})
	_eq(mf.dependencies, [{"id": "t.plug", "min": "1.0.0"}] as Array[Dictionary],
		"depends/a manifest lists them")
	mf = ModManifest.parse({"id": "t.gun", "api_version": 1, "entry": "res://mods/t.gun/m.gd",
		"dependencies": ["t.plug", "not an id"]})
	_ok(mf.error.contains("not an id"), "depends/a bad entry refuses the manifest", mf.error)
	mf = ModManifest.parse({"id": "t.gun", "api_version": 1, "entry": "res://mods/t.gun/m.gd",
		"dependencies": ["t.gun"]})
	_ok(mf.error.contains("itself"), "depends/as does needing itself", mf.error)
	_ok(ModManifest.version_at_least("0.10.0", "0.9.2"), "depends/0.10.0 is newer than 0.9.2")
	_ok(not ModManifest.version_at_least("0.9.2", "0.10.0"), "depends/and not the other way")
	_ok(ModManifest.version_at_least("1.0", "1.0.0") and ModManifest.version_at_least("3.1.4", ""),
		"depends/a missing part is 0, and no minimum is any version")

	# Switched on with it, mounted ahead of it whatever the priorities say.
	var m := _fresh()
	_write_zip(_root.path_join("t.plug.zip"), _pack_with("t.plug", {"priority": 5}))
	_write_zip(_root.path_join("t.gun.zip"),
		_pack_with("t.gun", {"priority": 0, "dependencies": ["t.plug>=1.0.0"]}))
	_write_zip(_root.path_join("t.other.zip"), _pack_with("t.other", {"priority": 1}))
	m._discover()
	_eq(m.switched_on_with("t.gun"), ["t.plug"] as Array[String],
		"depends/the page can say what switching it on switches on")
	m.set_enabled("t.gun", true)
	m.set_enabled("t.other", true)
	_ok(m.is_enabled("t.plug"), "depends/switching a mod on switches on what it needs")
	_eq(_ids(m.apply_plan()["live"]), ["t.plug", "t.gun", "t.other"],
		"depends/a dependency is mounted just ahead of what needs it, whatever its priority")
	_eq(m.needed_by("t.plug"), ["t.gun"] as Array[String], "depends/the dependency knows what needs it")
	_eq(m.switched_off_with("t.plug"), ["t.gun"] as Array[String],
		"depends/the page can say what switching it off switches off")
	m.set_enabled("t.plug", false)
	_ok(not m.is_enabled("t.gun"), "depends/switching a dependency off switches off what needs it")
	_ok(m.is_enabled("t.other"), "depends/and nothing else")
	_eq(m.mod("t.gun").status, ModRecord.Status.DISABLED, "depends/which is simply disabled")

	# Missing: never mounted, and the page says what is missing.
	m.remove("t.plug")
	m.set_enabled("t.gun", true)
	var gun: ModRecord = m.mod("t.gun")
	_eq(gun.status, ModRecord.Status.FAILED, "depends/a mod whose dependency is missing cannot run")
	_ok(gun.reason.contains("t.plug 1.0.0 or newer, which is not installed"),
		"depends/and says what to install", gun.reason)
	_ok(not _ids(m.apply_plan()["live"]).has("t.gun"), "depends/it is not mounted by Apply")
	_ok(not m.changes_waiting() or _ids(m.apply_plan()["live"]) == ["t.other"],
		"depends/and does not wait for a restart that would not help")
	# The next launch does not mount it either.
	var boot := _fresh(false)
	boot._load_state()
	boot._discover()
	boot._enabled["t.other"] = false
	boot._load_enabled()
	var at_boot: ModRecord = boot.mod("t.gun")
	_ok(not at_boot.mounted and at_boot.status == ModRecord.Status.FAILED,
		"depends/nor does a boot", ModRecord.Status.keys()[at_boot.status])
	boot.free()

	# Installed now: the mark comes off and both go together.
	_write_zip(_root.path_join("t.plug.zip"), _pack_with("t.plug", {"version": "0.9.0"}))
	m.rescan()
	m.set_enabled("t.plug", true)
	_ok(gun.reason.contains("1.0.0 or newer, and 0.9.0 is installed"), "depends/too old says so", gun.reason)
	m.remove("t.plug")
	_write_zip(_root.path_join("t.plug.zip"), _pack_with("t.plug", {"version": "1.2.0"}))
	m.rescan()
	m.set_enabled("t.plug", true)
	_eq(gun.status, ModRecord.Status.PENDING, "depends/with it installed and on, it waits to apply")
	_eq(gun.reason, "", "depends/and has nothing to explain")
	_eq(_ids(m.apply_plan()["live"]), ["t.plug", "t.gun", "t.other"], "depends/and both apply now")

	# A dependency that needs a restart holds back what needs it.
	# A shipped SCRIPT replaced: a resource can be updated in place now, a script cannot.
	var shadow := _pack_with("t.plug2", {"claims": ["res://Scripts/UI/spawn_menu/menu_icons.gd"]})
	shadow["Scripts/UI/spawn_menu/menu_icons.gd"] = "extends RefCounted"
	_write_zip(_root.path_join("t.plug2.zip"), shadow)
	_write_zip(_root.path_join("t.gun2.zip"), _pack_with("t.gun2", {"dependencies": ["t.plug2"]}))
	m.rescan()
	m.set_enabled("t.gun2", true)
	var plan: Dictionary = m.apply_plan()
	_ok(not _ids(plan["live"]).has("t.gun2") and bool(plan["restart"]),
		"depends/a mod whose dependency waits for a restart waits with it")

	# Two that need each other: neither runs.
	_write_zip(_root.path_join("t.x.zip"), _pack_with("t.x", {"dependencies": ["t.y"]}))
	_write_zip(_root.path_join("t.y.zip"), _pack_with("t.y", {"dependencies": ["t.x"]}))
	m.rescan()
	m.set_enabled("t.x", true)
	_ok(m.is_enabled("t.y"), "depends/a cycle is switched on together")
	_ok(m.mod("t.x").status == ModRecord.Status.FAILED and m.mod("t.y").status == ModRecord.Status.FAILED,
		"depends/and neither runs")
	_ok(m.mod("t.y").reason.contains("in turn"), "depends/and the page says why", m.mod("t.y").reason)
	m.free()


func _has_tv_shell(shell_id: String) -> bool:
	for shell: Dictionary in RetroTV.mod_shells():
		if str(shell["id"]) == shell_id:
			return true
	return false


func _ids(records: Variant) -> Array:
	return (records as Array).map(func(r: ModRecord) -> String: return r.id)


## A pack whose manifest carries more than _pack writes.
func _pack_with(id: String, extra: Dictionary) -> Dictionary:
	var manifest := {"id": id, "api_version": 1, "version": "1.0.0", "name": id,
		"entry": "res://mods/%s/m.gd" % id}
	manifest.merge(extra, true)
	return {
		"mods/%s/mod.json" % id: JSON.stringify(manifest),
		"mods/%s/m.gd" % id: "extends RetroMod",
	}


# ── packs/ ────────────────────────────────────────────────────────────────────

## A pack container: `pack` (no entry unless `entry` is given) carrying each of
## `members` {id: extra manifest fields} under its own folder.
func _pack_of(pack: String, members: Dictionary, extra: Dictionary = {}) -> Dictionary:
	var manifest := {"id": pack, "api_version": 1, "version": "1.0.0", "name": pack,
		"members": members.keys()}
	manifest.merge(extra, true)
	var out := {"mods/%s/mod.json" % pack: JSON.stringify(manifest)}
	if manifest.has("entry"):
		out["mods/%s/m.gd" % pack] = "extends RetroMod"
	for id: String in members:
		out.merge(_pack_with(id, members[id]))
	return out


func _group_packs() -> void:
	# The manifest.
	var mf := ModManifest.parse({"id": "t.p", "api_version": 1, "members": ["t.a", "t.b"]})
	_eq(mf.error, "", "packs/a pack needs no entry of its own")
	_ok(mf.is_pack() and mf.roots().size() == 3, "packs/and may write its members' folders")
	mf = ModManifest.parse({"id": "t.p", "api_version": 1, "members": ["t.p"]})
	_ok(mf.error.contains("itself"), "packs/one listing itself is refused", mf.error)
	mf = ModManifest.parse({"id": "t.p", "api_version": 1, "members": ["t.a", "t.a"]})
	_ok(mf.error.contains("twice"), "packs/as is one listing a member twice", mf.error)
	mf = ModManifest.parse({"id": "t.p", "api_version": 1})
	_ok(mf.error.contains("entry"), "packs/a mod with neither entry nor members is refused", mf.error)

	# Read from a container: one record per mod, one switch.
	var m := _fresh()
	_write_zip(_root.path_join("t.p.zip"), _pack_of("t.p", {"t.a": {}, "t.b": {"dependencies": ["t.a"]}}))
	m._discover()
	_eq(_ids(m.all_mods()), ["t.p"], "packs/the Installed page lists the pack, not what it carries")
	_eq(_ids(m.members_of("t.p")), ["t.a", "t.b"], "packs/which it lists as its members")
	var a: ModRecord = m.mod("t.a")
	_ok(a != null and a.pack == "t.p" and a.path == m.mod("t.p").path,
		"packs/each member is a mod of its own, in the pack's file")
	_eq(m.switch_of("t.b"), "t.p", "packs/a member has its pack's switch")
	m.set_enabled("t.b", true)
	_ok(m.is_enabled("t.p") and m.is_enabled("t.a") and m.is_enabled("t.b"),
		"packs/switching a member switches its pack and everything in it")
	_eq(m.switched_on_with("t.p"), [] as Array[String], "packs/what a member needs from its own pack is no dependency")
	_eq(_ids(m.apply_plan()["live"]), ["t.a", "t.b", "t.p"], "packs/the pack and its members load, a member after what it needs")
	_eq(m.installed_detail().map(func(d: Dictionary) -> String: return str(d["id"])), ["t.p"],
		"packs/netplay is told of the pack, which is what mod.io has")
	_ok(not bool(m.remove("t.a")["ok"]), "packs/a member cannot be removed on its own")
	m.set_enabled("t.p", false)
	_ok(not m.is_enabled("t.a"), "packs/and goes off with its pack")
	_ok(bool(m.remove("t.p")["ok"]) and m.mod("t.a") == null and m.mod("t.b") == null,
		"packs/removing the pack removes what it carries")
	m.free()

	# Refused: a folder it does not list, a member it lists and does not carry.
	m = _fresh()
	var stray := _pack_of("t.p", {"t.a": {}})
	stray.merge(_pack_with("t.c", {}))
	_write_zip(_root.path_join("t.p.zip"), stray)
	var missing := _pack_of("t.q", {"t.d": {}})
	missing.erase("mods/t.d/mod.json")
	_write_zip(_root.path_join("t.q.zip"), missing)
	m._discover()
	_ok(m.unreadable().any(func(u: Dictionary) -> bool: return str(u["reason"]).contains("does not list")),
		"packs/a pack carrying a mod it does not list is refused")
	_ok(m.unreadable().any(func(u: Dictionary) -> bool: return str(u["reason"]).contains("t.d has no mod.json")),
		"packs/as is one listing a member it does not carry")
	_ok(m.mod("t.a") == null and m.mod("t.d") == null, "packs/and neither carries anything")
	m.free()

	# The same mod installed on its own: the pack supersedes it. One from mod.io is
	# deleted; one copied in by hand is listed for the player to delete.
	m = _fresh()
	_write_zip(_root.path_join("t.a.zip"), _pack_with("t.a", {"version": "0.5.0"}))
	_write_zip(_root.path_join("t.b.zip"), _pack_with("t.b", {"version": "0.5.0"}))
	_write_zip(_root.path_join("t.p.zip"), _pack_of("t.p", {"t.a": {}, "t.b": {}}))
	m._sources["t.a"] = {"modio_id": 11, "file_id": 1}
	m._enabled["t.b"] = true
	m._discover()
	_eq(m.mod("t.a").pack, "t.p", "packs/a mod a pack carries comes from the pack")
	_ok(not FileAccess.file_exists(_root.path_join("t.a.zip")), "packs/its own copy from mod.io is deleted")
	_ok(m.source("t.a").is_empty(), "packs/and forgotten")
	_ok(FileAccess.file_exists(_root.path_join("t.b.zip")), "packs/a copy put there by hand is kept")
	var listed: Array = m.unreadable().filter(func(u: Dictionary) -> bool:
		return str(u.get("superseded_by", "")) == "t.p")
	_eq(listed.size(), 1, "packs/and listed as not loaded, part of the pack now")
	_ok(m.is_enabled("t.p"), "packs/a pack seen first is on when a mod it carries was")
	var boot := _fresh(false)
	boot._load_state()
	_ok(boot.is_enabled("t.p"), "packs/and stays so")
	boot._enabled["t.p"] = false
	boot._discover()
	_ok(not boot.is_enabled("t.p"), "packs/but once switched off, it is off")
	boot.free()
	m.free()

	# One mod in two packs: one copy loads.
	m = _fresh()
	_write_zip(_root.path_join("t.p.zip"), _pack_of("t.p", {"t.s": {"version": "1.0.0"}, "t.a": {}}))
	_write_zip(_root.path_join("t.r.zip"), _pack_of("t.r", {"t.s": {"version": "1.2.0"}, "t.e": {"dependencies": ["t.s"]}}))
	m._discover()
	_eq(m.mod("t.s").pack, "t.r", "packs/the newer copy of a mod two packs carry is the one used")
	_eq(_ids(m.all_mods()), ["t.p", "t.r"], "packs/and both packs are listed")
	m.set_enabled("t.p", true)
	_eq(m.mod("t.s").pack, "t.p", "packs/a copy in a pack switched on beats one switched off")
	_ok(m.is_enabled("t.s"), "packs/and is on")
	m.set_enabled("t.r", true)
	_eq(m.mod("t.s").pack, "t.r", "packs/both on, the newer again")
	_eq(m.switched_off_with("t.p"), [] as Array[String],
		"packs/a pack whose mod another pack also carries takes nothing off with it")
	_eq(m.needed_by("t.s"), [] as Array[String], "packs/what needs a mod its own pack carries is not counted")
	_eq(_ids(m.apply_plan()["live"]).filter(func(id: String) -> bool: return id == "t.s").size(), 1,
		"packs/and it loads once")
	m.set_enabled("t.r", false)
	_eq(m.mod("t.s").pack, "t.p", "packs/its pack switched off, the other copy takes over")
	m.remove("t.p")
	_eq(m.mod("t.s").pack, "t.r", "packs/its pack removed, likewise")
	_ok(m.mod("t.a") == null, "packs/and what only it carried is gone")
	m.free()

	# A member that needs a mod outside its pack: the pack needs it.
	m = _fresh()
	_write_zip(_root.path_join("t.x.zip"), _pack_with("t.x", {}))
	_write_zip(_root.path_join("t.p.zip"), _pack_of("t.p", {"t.a": {"dependencies": ["t.x"]}}))
	m._discover()
	_eq(m.switched_on_with("t.p"), ["t.x"] as Array[String], "packs/a member's dependency outside the pack is the pack's")
	_eq(m.needed_by("t.x"), ["t.p"] as Array[String], "packs/and what needs it is named by the pack")
	m.set_enabled("t.p", true)
	_ok(m.is_enabled("t.x"), "packs/so switching the pack on switches it on")
	m.set_enabled("t.x", false)
	_ok(not m.is_enabled("t.p"), "packs/and switching it off switches the pack off")
	m.free()

	# Installed from a download, over a mod it carries.
	m = _fresh()
	_write_zip(_root.path_join("t.a.zip"), _pack_with("t.a", {"version": "0.5.0"}))
	m._discover()
	m._sources["t.a"] = {"modio_id": 11, "file_id": 1}
	m.set_enabled("t.a", true)
	var out: Dictionary = m.install(_stage(m, "dl.zip", _pack_of("t.p", {"t.a": {}, "t.b": {}})),
		{"modio_id": 20, "file_id": 2})
	_ok(bool(out["ok"]) and out["id"] == "t.p", "packs/a pack installs as one mod", str(out))
	_eq(m.mod("t.a").pack, "t.p", "packs/and what it carries is its now")
	_ok(not FileAccess.file_exists(_root.path_join("t.a.zip")), "packs/the old copy gone")
	_ok(m.is_enabled("t.p"), "packs/and on, as that mod was")
	_eq(_listing(_root), PackedStringArray(["t.p.zip"]), "packs/one file in the folder")
	m.free()


## A pack MOUNTED: each member registers as itself, from the one container.
## Outside _dir, like apply/'s (Windows holds a mounted zip open).
func _group_packs_mount() -> void:
	var live_dir := _dir + "_packs"
	_remove_tree(live_dir)
	var root := live_dir.path_join("mods")
	DirAccess.make_dir_recursive_absolute(root)
	var m: Node = MANAGER.new()
	m.mods_root_override = root
	m.state_path_override = live_dir.path_join("mods.json")
	m._hooks = ModHooks.new(get_tree())
	var pk := _pack_of("t.pkp", {"t.pka": {}, "t.pkb": {"dependencies": ["t.pka"]}})
	pk["mods/t.pka/m.gd"] = "extends RetroMod\n\nfunc register(api: ModApi) -> void:\n" \
		+ "\tapi.register_tv_shell(\"t.pka:crt\", \"res://mods/t.pka/crt.tscn\", \"Pack fixture\")\n"
	pk["mods/t.pka/crt.tscn"] = "[gd_scene format=3]\n\n[node name=\"Crt\" type=\"Node3D\"]\n"
	_write_zip(root.path_join("t.pkp.zip"), pk)
	m._discover()
	m.set_enabled("t.pkp", true)
	var mounted: Array = m.apply_live()
	_eq(_ids(mounted), ["t.pka", "t.pkb", "t.pkp"], "packs/a pack applied loads all it carries")
	for id: String in ["t.pkp", "t.pka", "t.pkb"]:
		var rec: ModRecord = m.mod(id)
		_ok(rec.mounted and rec.loaded and rec.status == ModRecord.Status.LOADED,
			"packs/%s runs" % id, ModRecord.Status.keys()[rec.status] + " " + rec.reason)
	_ok(_has_tv_shell("t.pka:crt"), "packs/a member registers under its own id")
	_eq(m.fingerprint(), PackedStringArray(["t.pka@1.0.0", "t.pkb@1.0.0", "t.pkp@1.0.0"]),
		"packs/netplay compares the pack and each mod in it")
	# Two packs carrying one mod, both on: the newer copy's files are the ones read,
	# whichever pack is mounted first by id.
	var older := _pack_of("t.pkq", {"t.pkc": {}, "t.pks": {"version": "1.0.0"}})
	older["mods/t.pks/which.txt"] = "old"
	var newer := _pack_of("t.pkr", {"t.pks": {"version": "2.0.0"}})
	newer["mods/t.pks/which.txt"] = "new"
	_write_zip(root.path_join("t.pkq.zip"), older)
	_write_zip(root.path_join("t.pkr.zip"), newer)
	m.rescan()
	m.set_enabled("t.pkq", true)
	m.set_enabled("t.pkr", true)
	m.apply_live()
	_eq(m.mod("t.pks").pack, "t.pkr", "packs/the newer copy is the one in use")
	_eq(FileAccess.get_file_as_string("res://mods/t.pks/which.txt"), "new",
		"packs/and its files are the ones mounted, though the other pack came first")
	_ok(m.mod("t.pkc").loaded, "packs/the other pack's own mods still load")
	var later := _pack_of("t.pkz", {"t.pkd": {}, "t.pks": {"version": "0.5.0"}})
	later["mods/t.pks/which.txt"] = "older"
	_write_zip(root.path_join("t.pkz.zip"), later)
	m.rescan()
	m.set_enabled("t.pkz", true)
	m.apply_live()
	_ok(m.mod("t.pkd").loaded, "packs/a pack mounted after the copy in use loads")
	_eq(FileAccess.get_file_as_string("res://mods/t.pks/which.txt"), "new",
		"packs/and does not take the copy in use's files over")
	# At a boot, the newer pack first by id and the older mounted over it.
	var first := _pack_of("t.pkn", {"t.pkt": {"version": "3.0.0"}})
	first["mods/t.pkt/which.txt"] = "new"
	var second := _pack_of("t.pko", {"t.pkt": {"version": "1.0.0"}, "t.pkd": {}})
	second["mods/t.pkt/which.txt"] = "old"
	_write_zip(root.path_join("t.pkn.zip"), first)
	_write_zip(root.path_join("t.pko.zip"), second)
	var boot: Node = MANAGER.new()
	boot.mods_root_override = root
	boot.state_path_override = live_dir.path_join("boot.json")
	boot._hooks = ModHooks.new(get_tree())
	boot._enabled = {"t.pkn": true, "t.pko": true}
	boot._discover()
	boot._load_enabled()
	_eq(boot.mod("t.pkt").pack, "t.pkn", "packs/at a boot, the newer copy is in use")
	_eq(FileAccess.get_file_as_string("res://mods/t.pkt/which.txt"), "new",
		"packs/and its files are read, though the older pack was mounted after it")
	_ok(boot.mod("t.pkd").loaded, "packs/and the older pack's own mods load")
	for r: ModRecord in boot._mods.values():
		if r.api != null:
			r.api.withdraw()
	boot.free()
	m.set_enabled("t.pkp", false)
	var plan: Dictionary = m.apply_plan()
	_eq(_ids(plan["unload"]).size(), 3, "packs/switched off, all of it comes out live")
	m.apply_live()
	_ok(not _has_tv_shell("t.pka:crt"), "packs/and its registrations are withdrawn")
	m.free()


# ── catalogue/ ────────────────────────────────────────────────────────────────

## One Mod object in the shape mod.io documents, trimmed to what is read.
func _modio_mod(id: int, name: String, file_id: int) -> Dictionary:
	var d := {
		"id": id, "name": name, "summary": "A console for the room.",
		"profile_url": "https://mod.io/g/retroxr/m/%d" % id,
		"date_updated": 1790000000,
		"submitted_by": {"username": "xenu"},
		"logo": {"thumb_320x180": "https://thumb.modcdn.io/a/%d_320.png" % id,
			"thumb_640x360": "https://thumb.modcdn.io/a/%d_640.png" % id},
		"tags": [{"name": "Console"}, {"name": ""}, "junk"],
		"stats": {"downloads_total": 42, "ratings_display_text": "Very Positive"},
	}
	if file_id > 0:
		d["modfile"] = {"id": file_id, "filename": "pack.zip", "filesize": 1234,
			"version": "1.2.0", "filehash": {"md5": "ABCDEF0123456789ABCDEF0123456789"},
			"virus_status": 1, "virus_positive": 0,
			"download": {"binary_url": "https://g-14432.modapi.io/v1/dl/%d" % file_id}}
	return d


func _group_catalogue() -> void:
	var mod := ModioClient.parse_mod(_modio_mod(7, "PlayStation 2", 70))
	_eq(int(mod["id"]), 7, "catalogue/id")
	_eq(str(mod["name"]), "PlayStation 2", "catalogue/name")
	_eq(str(mod["author"]), "xenu", "catalogue/author is the uploader")
	_eq(str(mod["logo_small"]), "https://thumb.modcdn.io/a/7_320.png", "catalogue/tile image is the 320 thumb")
	_eq(str(mod["logo_large"]), "https://thumb.modcdn.io/a/7_640.png", "catalogue/detail image is the 640 thumb")
	_eq(mod["tags"], PackedStringArray(["Console"]), "catalogue/tags keep only named ones")
	_eq(int(mod["file_id"]), 70, "catalogue/file id")
	_eq(int(mod["file_size"]), 1234, "catalogue/file size")
	_eq(str(mod["file_md5"]), "abcdef0123456789abcdef0123456789", "catalogue/md5 is lowered for comparing")
	_eq(str(mod["download_url"]), "https://g-14432.modapi.io/v1/dl/70", "catalogue/download address")
	_eq(int(mod["downloads"]), 42, "catalogue/download count")
	_ok(not str(mod).contains("Very Positive"), "catalogue/the rating mod.io sends is not kept, so no page can show it")

	# A page somebody made and has not uploaded to. Must not look downloadable.
	var empty := ModioClient.parse_mod(_modio_mod(8, "Coming soon", 0))
	_eq(int(empty["file_id"]), 0, "catalogue/no file is file id 0")
	_eq(str(empty["download_url"]), "", "catalogue/no file has no address")
	# And a reply with nothing in it at all: every key present, nothing thrown.
	var blank := ModioClient.parse_mod({})
	_eq(int(blank["id"]), 0, "catalogue/an empty object parses to id 0")
	_eq(blank.size(), mod.size(), "catalogue/every field is present whatever was sent")
	var hostile := ModioClient.parse_mod({"id": 9, "logo": "nope", "modfile": [], "tags": 5,
		"stats": null, "submitted_by": 3})
	_eq(int(hostile["id"]), 9, "catalogue/wrong-typed fields do not break the rest")

	var path := ModioClient.list_path("mario & luigi", "-downloads_total", 48, 24, "KEY")
	_ok(path.begins_with("/games/14432/mods?api_key=KEY"), "catalogue/asks this game with the key", path)
	_ok(path.contains("_offset=48") and path.contains("_limit=24"), "catalogue/pages by offset", path)
	_ok(path.contains("_sort=-downloads_total"), "catalogue/sort is passed through", path)
	_ok(path.contains("_q=mario%20%26%20luigi"), "catalogue/the search is escaped", path)
	_ok(not ModioClient.list_path("   ", "", 0, 24).contains("_q="), "catalogue/a blank search sends none")
	_ok(not ModioClient.list_path("", "", 0, 24).contains("_sort="), "catalogue/no sort sends none")
	_ok(ModioClient.list_path("", "", -5, 24).contains("_offset=0"), "catalogue/offset never goes negative")

	_ok(ModioClient.describe(HTTPRequest.RESULT_SUCCESS, 429, "17").contains("17 s"),
		"catalogue/a rate limit says how long")
	_ok(ModioClient.describe(HTTPRequest.RESULT_SUCCESS, 429, "0").contains("60 s"),
		"catalogue/a rolling limit means the minute")
	_ok(ModioClient.describe(HTTPRequest.RESULT_CANT_CONNECT, 0).contains("reach"),
		"catalogue/no connection is said as that")
	_eq(ModioClient.report_url(7), "https://mod.io/report/mods/7/widget", "catalogue/report address")

	_eq(SpawnMenuModsView.state_text(""), "", "catalogue/a mod not here has no badge")
	_ok(not SpawnMenuModsView.state_text("update").is_empty(), "catalogue/an update has a badge")
	_ok(not SpawnMenuModsView.state_text("nofile").is_empty(), "catalogue/no file has a badge")

	# What a mod needs: whether it says so, where to ask, and what a download comes to.
	_ok(not bool(mod["dependencies"]), "catalogue/a mod needs nothing unless mod.io says so")
	var needy := _modio_mod(9, "GunCon 2", 90)
	needy["dependencies"] = true
	_ok(bool(ModioClient.parse_mod(needy)["dependencies"]), "catalogue/and one that needs others says so")
	var deps_path := ModioClient.dependencies_path(9, "KEY")
	_ok(deps_path.begins_with("/games/14432/mods/9/dependencies?api_key=KEY")
		and deps_path.contains("recursive=true"), "catalogue/asks for what it needs all the way down", deps_path)
	var with_needs := ModCollectionPlan.with_needs(
		[{"id": 1, "name": "gun"}, {"id": 2, "name": "plug"}],
		[{"id": 2, "name": "plug"}, {"id": 3, "name": "cable"}, {"id": 1, "name": "gun"}, {"id": 0}])
	_eq(with_needs.map(func(m: Dictionary) -> int: return int(m["id"])), [1, 2, 3],
		"catalogue/what is needed joins the download once, after what was asked for")


# ── scan/ ─────────────────────────────────────────────────────────────────────

func _group_scan() -> void:
	var clean := ModioClient.parse_mod(_modio_mod(7, "A", 70))
	_eq(int(clean["virus_status"]), 1, "scan/the scan state is read")
	_eq(ModioClient.scan_problem(clean), "", "scan/a finished clean scan is fine")
	var raw := _modio_mod(7, "A", 70)
	(raw["modfile"] as Dictionary)["virus_status"] = 0
	_ok(not ModioClient.scan_problem(ModioClient.parse_mod(raw)).is_empty(),
		"scan/a file not scanned yet is refused")
	(raw["modfile"] as Dictionary)["virus_status"] = 2
	_ok(not ModioClient.scan_problem(ModioClient.parse_mod(raw)).is_empty(),
		"scan/a scan still running is refused")
	(raw["modfile"] as Dictionary)["virus_status"] = 1
	(raw["modfile"] as Dictionary)["virus_positive"] = 1
	_ok(ModioClient.scan_problem(ModioClient.parse_mod(raw)).contains("flagged"),
		"scan/a flagged file is refused, and said to be flagged")
	_ok(not ModioClient.scan_problem({}).is_empty(), "scan/no scan fields at all is refused")

	# The tile and the page offer no download for one. 9001 is installed nowhere.
	var unscanned := ModioClient.parse_mod(_modio_mod(9001, "A", 70))
	unscanned["virus_status"] = 0
	_eq(SpawnMenuModsView.browse_state(unscanned), "unscanned", "scan/the tile says it is being scanned")
	_eq(SpawnMenuModsView.browse_state(ModioClient.parse_mod(_modio_mod(9001, "A", 70))), "",
		"scan/a clean one is offered")
	_eq(SpawnMenuModsView.browse_state(unscanned, false, true), "review",
		"scan/a download waiting for an answer says so")
	_ok(not SpawnMenuModsView.state_text("unscanned").is_empty()
		and not SpawnMenuModsView.state_text("review").is_empty(), "scan/both have a badge")

	_eq(ModioClient.platform_header("Android"), "oculus", "scan/a Quest names its platform")
	_eq(ModioClient.platform_header("Windows"), "windows", "scan/so does a desktop")
	_eq(ModioClient.platform_header("Haiku"), "", "scan/an unknown one sends none")
	_eq(ModioClient.loggable("/games/1/mods?api_key=abc123&_limit=24"),
		"/games/1/mods?api_key=…&_limit=24", "scan/a logged request leaves the key out")
	_eq(ModioClient.loggable("/authenticate/terms?api_key=abc123"),
		"/authenticate/terms?api_key=…", "scan/so does one where it is last")
	_eq(ModDownloader._loggable("https://binary.modcdn.io/mods/a/b.zip?verify=sig"),
		"https://binary.modcdn.io/mods/a/b.zip?…", "scan/a logged download leaves its signature out")


# ── sweep/ ────────────────────────────────────────────────────────────────────

func _group_sweep() -> void:
	# What a pack may carry is mod.io's to police: a file sharing an extension
	# with some core's content (a data .bin, a README.md) is not a game.
	var d := _fresh()
	var data := _pack("t.data", "1.0.0")
	data["mods/t.data/sounds.bin"] = "data"
	data["mods/t.data/README.md"] = "notes"
	var got: Dictionary = d.install(_stage(d, "dl-2.zip", data), {"modio_id": 9})
	_ok(bool(got["ok"]), "sweep/a download is not refused for its files' extensions", str(got.get("error", "")))
	d.free()
	# A download nobody answered for does not outlive the session; a partial does.
	var m := _fresh()
	_stage(m, "modio-7.zip", _pack("t.left", "1.0.0"))
	var part := FileAccess.open(m.incoming_dir().path_join("modio-8.zip.part"), FileAccess.WRITE)
	part.store_string("half")
	part.close()
	m._apply_pending()
	_eq(_listing(m.incoming_dir()), PackedStringArray(["modio-8.zip.part"]),
		"sweep/an unanswered download is swept at the next launch, a partial kept")
	m.free()


# ── collection/ ───────────────────────────────────────────────────────────────

# ── packqueue/ ────────────────────────────────────────────────────────────────

## A downloader that runs nothing: it remembers what it was given, and the first
## job handed to it while idle is the one "downloading".
class QueueStub extends ModDownloader:
	var queued: Array[String] = []
	var running := ""

	func enqueue(key: String, _label: String, _url: String, _size: int, _md5: String,
			_source: Dictionary) -> void:
		if queued.has(key):
			return
		queued.append(key)
		if running.is_empty():
			running = key

	func is_queued(key: String) -> bool:
		return queued.has(key)

	func current_key() -> String:
		return running

	func cancel(key: String) -> void:
		if queued.has(key):
			queued.erase(key)
			job_cancelled.emit(key)


func _group_pack_queue() -> void:
	var m := _fresh()
	var view := SpawnMenuModsView.create(null)
	view.auto_install_override = false
	var stub := QueueStub.new()
	view.downloader = stub
	view.reviews.manager = m
	stub.job_cancelled.connect(view._on_job_cancelled)
	var page: SpawnMenuModsPacksPage = view._packs_page
	var member := func(id: int) -> Dictionary:
		return ModioClient.parse_mod(_modio_mod(id, "M%d" % id, id * 10))
	var park := func(id: int, mod_id: String) -> void:
		view.reviews.stage(_stage(m, "modio-%d.zip" % id, _pack(mod_id, "1.0.0")), {"modio_id": id})

	var pack_a := {"id": 3, "name": "Shelf A"}
	var pack_b := {"id": 4, "name": "Shelf B"}
	page._install_mods(pack_a, [member.call(101), member.call(102)])
	_eq(page.queued_packs(), [3], "packqueue/the first pack is taken")
	# A second pack while the first is still coming down: it QUEUES, where it
	# used to be refused with "Another pack is being installed."
	page._install_mods(pack_b, [member.call(201), member.call(102)])
	_eq(page.queued_packs(), [3, 4], "packqueue/a second pack queues behind it")
	_eq(stub.queued, ["modio-101", "modio-102", "modio-201"] as Array[String],
		"packqueue/its downloads go in behind the first's, and a shared member only once")
	_ok(not page._started(page._batch_of(4)), "packqueue/and it has not started")
	_ok(str((page._batch_of(4)["skip"] as Array)[0]["why"]).contains("Shelf A"),
		"packqueue/the shared member is said to come with the pack ahead")
	page._install_mods(pack_b, [member.call(201)])
	_eq(page.queued_packs(), [3, 4], "packqueue/a second press on a queued pack adds nothing")

	# The first pack's downloads land: its question is asked.
	park.call(101, "t.qa1")
	page.on_job_done("modio-101", true, "")
	_eq(page.reviewing_pack(), 0, "packqueue/no question while a pack is still downloading")
	park.call(102, "t.qa2")
	page.on_job_done("modio-102", true, "")
	_eq(page.reviewing_pack(), 3, "packqueue/the first pack's question once it is all in")

	# The second lands while the first's question is on screen: it waits its turn.
	stub.running = "modio-201"
	park.call(201, "t.qb1")
	page.on_job_done("modio-201", true, "")
	_eq(page.reviewing_pack(), 3, "packqueue/a pack ready behind it does not take the screen")
	_ok(bool(page._batch_of(4)["ready"]), "packqueue/it waits, ready")

	page._discard()
	_ok(not view.has_review("modio-101") and not view.has_review("modio-102"),
		"packqueue/discarding the first throws its downloads away")
	_eq(page.reviewing_pack(), 4, "packqueue/and the next pack's question follows")
	page._confirm(false)
	_ok(m.mod("t.qb1") != null, "packqueue/answering it installs that pack")
	_eq(page.queued_packs(), [] as Array[int], "packqueue/and the queue is empty")
	_eq(page.reviewing_pack(), 0, "packqueue/with no question left")

	# Taken off the queue before it began: nothing of it stays.
	stub.queued.clear()
	stub.running = "modio-999"
	page._install_mods({"id": 5, "name": "Shelf C"}, [member.call(301), member.call(302)])
	_ok(not page._started(page._batch_of(5)), "packqueue/a pack behind another download waits")
	page._cancel_batch(page._batch_of(5))
	_eq(page.queued_packs(), [] as Array[int], "packqueue/removed from the queue, it is gone")
	_eq(stub.queued, [] as Array[String], "packqueue/with every download it had queued")
	_eq(page.reviewing_pack(), 0, "packqueue/and nothing to answer for")

	stub.free()
	view.free()
	m.free()


## mod.io answering fetch_mod from a table, with no network. A missing id fails.
class ClientStub extends ModioClient:
	var replies: Dictionary = {}
	var asked: Array[int] = []
	## Each fetch_mods call's ids, so a case can count the requests.
	var batches: Array = []

	## With `hold` on, fetch_mod answers only when release() is called.
	var hold := false
	var held: Array[Callable] = []

	func release() -> void:
		var waiting := held.duplicate()
		held.clear()
		for answer: Callable in waiting:
			answer.call()

	func fetch_mod(mod_id: int, callback: Callable) -> void:
		asked.append(mod_id)
		if hold:
			held.append(func() -> void: callback.call(true, replies.get(mod_id, {}), ""))
			return
		if replies.has(mod_id):
			callback.call(true, replies[mod_id], "")
		else:
			callback.call(false, {}, "Not found")

	## Each list_mods_where query, the page it answers with, and (when set) the
	## error it answers with instead.
	var queries: Array[Dictionary] = []
	var page: Array[Dictionary] = []
	var fail := ""

	func list_mods_where(query: Dictionary, callback: Callable) -> void:
		queries.append(query.duplicate(true))
		if not fail.is_empty():
			var none: Array[Dictionary] = []
			callback.call(false, none, 0, fail)
			return
		callback.call(true, page, page.size(), "")

	func fetch_mods(ids: Array[int], callback: Callable) -> void:
		batches.append(ids.duplicate())
		var mods: Array[Dictionary] = []
		for id: int in ids:
			if replies.has(id):
				mods.append(replies[id])
		callback.call(true, mods, "")


# ── tiles/ ────────────────────────────────────────────────────────────────────

## A Browse tile is a fixed size and carries its own Download / Update button, and
## Update all fetches every installed mod.io mod whose file mod.io has changed.
func _group_tiles() -> void:
	var m := _fresh()
	var view := SpawnMenuModsView.create(null)
	view.auto_install_override = false
	var stub := QueueStub.new()
	view.downloader = stub
	view.reviews.manager = m
	stub.job_cancelled.connect(view._on_job_cancelled)
	var client := ClientStub.new()
	# Agreed in the test's own folder: the player's answer in user:// is theirs,
	# and a fresh device (CI) has none, so every download would be dropped.
	client.consent.state_path = _dir.path_join("consent.json")
	client.consent.grant("terms")
	view.client = client
	var mod_of := func(id: int, file_id: int) -> Dictionary:
		return ModioClient.parse_mod(_modio_mod(id, "M%d" % id, file_id))
	var show := func(mods: Array) -> Button:
		view._mods.assign(mods)
		view._rebuild_grid()
		return view._grid.get_child(0) as Button
	var action_of := func(tile: Button) -> Button:
		return tile.find_child("TileAction", true, false) as Button

	var tile: Button = show.call([mod_of.call(501, 10)])
	_ok(view._grid is HFlowContainer, "tiles/the grid flows: a wider menu fits more tiles")
	_eq(tile.custom_minimum_size, Vector2(SpawnMenuModsView.TILE_W, SpawnMenuModsView.TILE_H),
		"tiles/a tile is one fixed size")
	_ok((tile.size_flags_horizontal & Control.SIZE_EXPAND) == 0, "tiles/and is not stretched")
	var action: Button = action_of.call(tile)
	_ok(action != null and action.text == "%s  Download" % String.chr(MenuIcons.DOWNLOAD),
		"tiles/a mod not here has a Download button with its icon", action.text if action != null else "none")

	m.install(_stage(m, "dl-501.zip", _pack("t.tile", "1.0.0")), {"modio_id": 501, "file_id": 10})
	tile = show.call([mod_of.call(501, 10)])
	_ok(action_of.call(tile) == null, "tiles/installed at mod.io's file: no button")
	tile = show.call([mod_of.call(501, 11)])
	action = action_of.call(tile)
	_ok(action != null and action.text == "%s  Update" % String.chr(MenuIcons.UPDATE),
		"tiles/mod.io has a new file: an Update button with its icon", action.text if action != null else "none")

	client.replies[501] = mod_of.call(501, 11)
	action.pressed.emit()
	_eq(stub.queued, ["modio-501"] as Array[String], "tiles/pressing it downloads that mod")
	_eq(view._grid.get_child_count(), 1, "tiles/the tile is redrawn in place")
	action = action_of.call(view._grid.get_child(0) as Button)
	_ok(action != null and action.text.ends_with("Cancel"), "tiles/while it comes down the button cancels",
		action.text if action != null else "none")
	action.pressed.emit()
	_eq(stub.queued, [] as Array[String], "tiles/cancelled")
	action = action_of.call(view._grid.get_child(0) as Button)
	_ok(action != null and action.text.ends_with("Update"), "tiles/and the tile offers the update again")

	# Update all: 501 has a new file on mod.io, 502 does not, 503 cannot be asked
	# about, and a hand-installed mod has no mod.io source to ask with.
	m.install(_stage(m, "dl-502.zip", _pack("t.same", "1.0.0")), {"modio_id": 502, "file_id": 20})
	m.install(_stage(m, "dl-503.zip", _pack("t.gone", "1.0.0")), {"modio_id": 503, "file_id": 30})
	m.install(_stage(m, "hand.zip", _pack("t.hand", "1.0.0")))
	client.replies[502] = mod_of.call(502, 20)
	client.asked.clear()
	view.update_all()
	_eq(client.batches.size(), 1, "updateall/mod.io is asked ONCE, not once per mod")
	var asked: Array = (client.batches[0] as Array).duplicate()
	asked.sort()
	_eq(asked, [501, 502, 503], "updateall/about every installed mod.io mod")
	_eq(client.asked, [] as Array[int], "updateall/with no fetch_mod per mod")
	_eq(stub.queued, ["modio-501"] as Array[String], "updateall/only the one mod.io has changed is downloaded")
	_ok(not view._checking_updates and not view._update_all_btn.disabled,
		"updateall/the button is back once mod.io has answered")
	client.batches.clear()
	view.update_all()
	_ok(not (client.batches[0] as Array).has(501), "updateall/a mod already coming down is not asked about again")
	_eq(stub.queued, ["modio-501"] as Array[String], "updateall/nor downloaded twice")
	var path := ModioClient.mods_by_id_path([501, 502], "k")
	_ok(path.contains("id-in=501,502") and path.contains("_limit=%d" % ModioClient.MEMBER_PAGE),
		"updateall/the request filters by id, a whole page of them", path)

	client.free()
	stub.free()
	view.free()
	m.free()


# ── filters/ ──────────────────────────────────────────────────────────────────

## Browse narrows the catalogue by what is here (not installed, installed, with
## an update) and by tags, and mod.io does the narrowing, so a page stays full.
## Installed narrows the folder the same way, and its tiles carry the switch.
func _group_filters() -> void:
	# The request, as mod.io reads it (each form was checked against the live API).
	var q := ModioClient.query_path({"search": "pad", "sort": "-date_live", "offset": 24,
		"tags": PackedStringArray(["TV"]), "not_ids": [5, 9]}, 24, "KEY")
	_ok(q.contains("_q=pad") and q.contains("_offset=24") and q.contains("_sort=-date_live"),
		"filters/a narrowed page keeps its search, sort and offset", q)
	_ok(q.contains("&tags=TV") and not q.contains("tags-in"), "filters/one tag is asked as a tag", q)
	_ok(q.ends_with("&id-not-in=5,9"), "filters/Not installed tells mod.io which ids to leave out", q)
	q = ModioClient.query_path({"tags": PackedStringArray(["Knick Knack", "TV"]), "only_ids": [7]}, 24, "KEY")
	_ok(q.contains("&tags-in=Knick%20Knack,TV"), "filters/several tags ask for a mod under ANY of them", q)
	_ok(q.ends_with("&id-in=7") and not q.contains("id-not-in"), "filters/Installed asks for those ids only", q)
	_eq(ModioClient.query_path({}, 24, "KEY"), ModioClient.list_path("", "", 0, 24, "KEY"),
		"filters/no filter is the plain listing")
	_ok(not ModioClient.query_path({"not_ids": [0, -3]}, 24, "KEY").contains("id-not-in"),
		"filters/a number that is no mod.io id is not sent")

	var m := _fresh()
	var view := SpawnMenuModsView.create(null)
	view.auto_install_override = false
	var stub := QueueStub.new()
	view.downloader = stub
	view.reviews.manager = m
	var client := ClientStub.new()
	client.consent.state_path = _dir.path_join("consent.json")
	client.consent.grant("terms")
	view.client = client
	var mod_of := func(id: int, file_id: int) -> Dictionary:
		return ModioClient.parse_mod(_modio_mod(id, "M%d" % id, file_id))

	# Nothing of mod.io's is installed: two of the filters are answered unasked.
	_ok(not view.browse_query(0).has("not_ids") and not view.browse_query(0).has("only_ids"),
		"filters/All sends no ids")
	view.set_show("installed")
	_eq(client.queries.size(), 0, "filters/Installed with no mod.io mod here asks mod.io nothing")
	_eq(view._status_lbl.text, "No mods from mod.io are installed.", "filters/and says so")
	view.set_show("updates")
	_eq(client.queries.size() + client.batches.size(), 0, "filters/nor does Updates")

	m.install(_stage(m, "dl-701.zip", _pack("f.one", "1.0.0")), {"modio_id": 701, "file_id": 10})
	m.install(_stage(m, "dl-702.zip", _pack("f.two", "1.0.0")), {"modio_id": 702, "file_id": 20})
	m.install(_stage(m, "hand.zip", _pack("f.hand", "1.0.0")))
	var ids: Array = Array(view.installed_modio_ids())
	ids.sort()
	_eq(ids, [701, 702], "filters/the installed mod.io ids leave out a mod copied in by hand")

	client.page.assign([mod_of.call(800, 80)])
	view.set_show("new")
	_eq(client.queries.size(), 1, "filters/Not installed is one request")
	var sent: Array = ((client.queries[0] as Dictionary).get("not_ids", []) as Array).duplicate()
	sent.sort()
	_eq(sent, [701, 702], "filters/that leaves the installed mods to mod.io to drop")
	_ok((view._show_chips["new"] as Button).button_pressed and not (view._show_chips["all"] as Button).button_pressed,
		"filters/the chip chosen is the one held down")
	_eq(view._status_lbl.text, "1 mod, not installed", "filters/the status line names the filter")

	view.set_show("installed")
	sent = ((client.queries[1] as Dictionary).get("only_ids", []) as Array).duplicate()
	sent.sort()
	_eq(sent, [701, 702], "filters/Installed asks for the installed mods by id")

	# Updates: every installed mod in one request, and only a changed file is listed.
	client.replies[701] = mod_of.call(701, 11)
	client.replies[702] = mod_of.call(702, 20)
	client.batches.clear()
	view.set_show("updates")
	_eq(client.batches.size(), 1, "filters/Updates asks about the installed mods once")
	_eq(view._mods.size(), 1, "filters/and lists only the mod mod.io holds a new file of")
	_eq(int(view._mods[0]["id"]) if not view._mods.is_empty() else 0, 701, "filters/the one that changed")
	_eq((view._show_chips["updates"] as Button).text, "Updates (1)", "filters/the chip counts them")
	_eq(view._status_lbl.text, "1 mod, with an update", "filters/and the status line says what is shown")
	_eq(view.updates_known().size(), 1, "filters/the count is kept for the Installed page")

	# Tags: any number, any of them.
	view.set_show("all")
	view.toggle_tag("TV")
	view.toggle_tag("Scene")
	_eq(Array((client.queries.back() as Dictionary)["tags"]), ["TV", "Scene"], "filters/two tags are both sent")
	_eq(view.filter_summary(), "tagged TV or Scene", "filters/and named on the status line")
	view.toggle_tag("TV")
	_eq(Array((client.queries.back() as Dictionary)["tags"]), ["Scene"], "filters/a second press drops a tag")
	view.show_tag("Console")
	_eq(Array(view._tags), ["Console"], "filters/a tag on a mod's page narrows the catalogue to it")
	view._tags.clear()

	# Mods that need others, hidden from the page mod.io sent, and said so.
	var needy: Dictionary = mod_of.call(801, 81)
	needy["dependencies"] = true
	view._standalone = true
	view._take_page([mod_of.call(800, 80), needy] as Array[Dictionary], 2, 0)
	_eq(view._mods.size(), 1, "filters/No other mods needed leaves out a mod with needs")
	_ok(view._status_lbl.text.contains("1 on this page needs other mods and is hidden"),
		"filters/and the page says how many it hid", view._status_lbl.text)
	view._standalone = false

	# mod.io unreachable: the page stays, with the reason and a way to ask again.
	view._take_page([mod_of.call(800, 80)] as Array[Dictionary], 1, 0)
	client.fail = "Could not connect"
	view._fetch(0)
	_ok(view._retry_btn.visible, "filters/a failed fetch offers Try again")
	_ok(view._status_lbl.text.contains("Could not connect"), "filters/with the reason", view._status_lbl.text)
	_eq(view._grid.get_child_count(), 1, "filters/and keeps the tiles that were there")
	client.fail = ""
	view._retry_btn.pressed.emit()
	_ok(not view._retry_btn.visible, "filters/asking again that works takes the button away")

	# Installed: the same question, asked of the folder.
	var one: ModRecord = m.mod("f.one")
	var two: ModRecord = m.mod("f.two")
	_ok(not view.update_for(one).is_empty() and view.update_for(two).is_empty(),
		"filters/an installed mod knows mod.io holds a newer file of it")
	_ok(view.installed_matches(one, "updates", "") and not view.installed_matches(two, "updates", ""),
		"filters/Installed's Updates shows it and not the one that is current")
	m.set_enabled("f.two", true)
	_ok(view.installed_matches(two, "on", "") and not view.installed_matches(one, "on", ""),
		"filters/On is the mods switched on")
	_ok(view.installed_matches(one, "off", "") and not view.installed_matches(two, "off", ""),
		"filters/Off the ones that are not")
	_ok(view.installed_matches(one, "all", "ONE") and not view.installed_matches(one, "all", "two"),
		"filters/the search matches a mod's name or id, whatever the case")
	_ok(not view.installed_matches(one, "problems", ""), "filters/a mod with nothing wrong is no problem")
	var tile := view._tile_shell()
	view._fill_installed_tile(tile, one)
	var pill := tile.find_child("State", true, false) as Label
	_ok(pill != null and pill.text == "Update available" and (tile.find_child("Badge", true, false) as Control).visible,
		"filters/its tile is marked Update available")
	var sw := tile.find_child("TileSwitch", true, false) as VRToggle
	_ok(sw != null and not sw.button_pressed, "filters/an installed tile carries the mod's switch")
	tile.free()
	tile = view._tile_shell()
	view._fill_installed_tile(tile, two)
	_ok(not (tile.find_child("Badge", true, false) as Control).visible, "filters/a current mod has no mark")
	sw = tile.find_child("TileSwitch", true, false) as VRToggle
	_ok(sw != null and sw.button_pressed, "filters/and its switch shows it is on")
	sw.button_pressed = false
	_ok(not m.is_enabled("f.two"), "filters/the tile's switch switches the mod")
	tile.free()

	# Grouped by pack: a pack is one row, its mods under it, found by their names.
	m.install(_stage(m, "grp.zip", _pack_of("f.pack", {"f.part": {"name": "Lead Part"}, "f.other": {"name": "Other Part"}})))
	var pack_rec: ModRecord = m.mod("f.pack")
	_ok(pack_rec != null and pack_rec.manifest.is_pack(), "filters/group: a pack with two mods is installed")
	_eq(Array(view.member_hits(pack_rec, "lead")), ["f.part"], "filters/group: a search names the mod a pack carries")
	_ok(view.installed_shows(pack_rec, "all", "lead") and not view.installed_matches(pack_rec, "all", "lead"),
		"filters/group: which brings its pack up though the pack's own name does not match")
	_ok(not view.installed_shows(pack_rec, "all", "nothing-like-it"), "filters/group: and no other search does")
	_ok(not view.installed_shows(one, "all", "lead"), "filters/group: nor a mod that is no pack")
	var grp := view._pack_group(pack_rec, "")
	_ok(grp.find_child("PackRow", true, false) != null and grp.find_child("Members", true, false) == null,
		"filters/group: a pack is one row, closed")
	_ok((grp.find_child("FoldButton", true, false) as Button).text.begins_with("2 mods"),
		"filters/group: that says how many mods it carries")
	_ok(grp.find_child("TileSwitch", true, false) != null, "filters/group: and has the pack's switch")
	grp.free()
	view._open_groups["f.pack"] = true
	grp = view._pack_group(pack_rec, "")
	_eq(grp.find_child("Members", true, false).get_child_count(), 2, "filters/group: opened, it lists them")
	grp.free()
	view._open_groups.clear()
	grp = view._pack_group(pack_rec, "lead")
	var listed := grp.find_child("Members", true, false)
	_ok(listed != null and listed.get_child_count() == 1 and (listed.get_child(0) as Button).text == "Lead Part",
		"filters/group: a search opens it on the mods it named")
	grp.free()
	view.set_group_packs(true, false)
	view._installed_search.text = ""
	view._fill_installed_body()
	_ok(view._installed_body.find_child("PackRow", true, false) != null,
		"filters/group: the Installed page groups by pack to begin with")
	view.set_group_packs(false, false)
	_ok(view._installed_body.find_child("PackRow", true, false) == null,
		"filters/group: and is one grid with the chip off")
	view.set_group_packs(true, false)

	# The apply bar names a pack once, not mod by mod, and counts a long list.
	var live: Array = [pack_rec] + m.members_of("f.pack") + [one, two]
	var plan := {"live": live, "unload": [], "update": [], "restart": false, "blocked": ""}
	_eq(view.live_summary(plan), "Load f.pack, f.one, f.two", "filters/bar: a pack's mods are the pack")
	_eq(view.live_summary(plan, 2), "Load 3 mods (f.pack, f.one and 1 more)", "filters/bar: a long list is counted")
	_eq(view.plan_count(plan), 3, "filters/bar: Show all says how many there are")
	plan["live"] = m.members_of("f.pack")
	_eq(view.live_summary(plan), "Load f.pack", "filters/bar: also when only its mods are in the plan")

	# Withdrawing consent forgets what mod.io said.
	view._withdraw()
	_eq(view.updates_known().size(), 0, "filters/withdrawn consent forgets mod.io's answers")

	client.free()
	stub.free()
	view.free()
	m.free()


# ── look/ ─────────────────────────────────────────────────────────────────────

## What a tile and a mod's page are made of, and that the tab draws from the
## menu's theme rather than from colors and boxes of its own.
func _group_look() -> void:
	# A wider row holds more tiles, and what is left over is shared, to a limit.
	_eq(ModTileGrid.fit(1072.0, 304.0), Vector2(3, 349), "look/three tiles share a 1072 px row")
	_eq(ModTileGrid.fit(1300.0, 304.0), Vector2(4, 316), "look/a wider row fits a fourth, it does not stretch three")
	_eq(ModTileGrid.fit(250.0, 304.0), Vector2(1, 304), "look/a tile is never narrower than its own width")
	_eq(ModTileGrid.fit(600.0, 304.0), Vector2(1, 395), "look/nor stretched past the limit to fill a row")
	var grid := SpawnMenuModsView.tile_grid()
	var cell := Button.new()
	var art := Control.new()
	cell.add_child(art)
	cell.set_meta("picture", art)
	grid.add_child(cell)
	grid.size = Vector2(1072, 400)
	grid._fit()
	_eq(cell.custom_minimum_size.x, 349.0, "look/a tile in the grid takes its share of the row")
	_ok(is_equal_approx(art.custom_minimum_size.y, roundf(SpawnMenuModsView.ART_H * 349.0 / SpawnMenuModsView.TILE_W)),
		"look/and its picture keeps its shape")
	var bare := Button.new()
	grid.add_child(bare)
	_eq(bare.custom_minimum_size.x, 349.0, "look/a tile with no picture is sized without one")
	grid.free()

	_eq(SpawnMenuModsView.short_count(950), "950", "look/a small count is written out")
	_eq(SpawnMenuModsView.short_count(1234), "1.2k", "look/thousands are shortened")
	_eq(SpawnMenuModsView.short_count(48200), "48k", "look/tens of thousands lose the decimal")
	_eq(SpawnMenuModsView.short_count(2500000), "2.5M", "look/and millions")
	_eq(SpawnMenuModsView.date_text(1796000000), "30 Nov 2026", "look/a mod's update date is a date")

	# What the listing's reply already carries of a mod's page.
	var raw := _modio_mod(601, "Shots", 10)
	raw["description_plaintext"] = "  Long text.  "
	raw["media"] = {"images": [{"thumb_320x180": "t1", "thumb_1280x720": "f1", "original": "o1"},
		{"original": "o2"}, {"thumb_320x180": "t3", "original": "o3"}, "junk"]}
	(raw["modfile"] as Dictionary)["changelog"] = "Fixed the tray.\n"
	var parsed := ModioClient.parse_mod(raw)
	_eq(str(parsed["description"]), "Long text.", "look/the author's page text is kept")
	_eq(str(parsed["changelog"]), "Fixed the tray.", "look/and the note on the file")
	var images: Array = parsed["images"]
	_eq(images.size(), 2, "look/a picture with no thumbnail is left out")
	_ok(images.size() == 2 and str(images[0]["full"]) == "f1" and str(images[1]["full"]) == "o3",
		"look/a picture is shown large from its 1280 copy, else the original")
	var plain := ModioClient.parse_mod(_modio_mod(602, "Bare", 10))
	_ok((plain["images"] as Array).is_empty() and str(plain["description"]).is_empty()
		and str(plain["changelog"]).is_empty(), "look/a mod with none of them still parses")

	# A tile: the state in a pill on the picture, a bar while it comes down.
	var view := SpawnMenuModsView.create(null)
	var tile := view._make_tile("Name", "by somebody", "", MenuStyle.COLOR_DESC, null, "12 downloads")
	_eq(tile.theme_type_variation, &"Tile", "look/a tile is the theme's Tile")
	var pill := tile.find_child("Badge", true, false) as PanelContainer
	_ok(pill != null and not pill.visible and pill.theme_type_variation == &"Badge",
		"look/a tile with nothing to say has no pill")
	SpawnMenuModsView.set_tile_badge(tile, "Downloading 40%")
	_ok(pill.visible and (tile.find_child("State", true, false) as Label).text == "Downloading 40%",
		"look/the pill says where the mod stands")
	var bar := tile.find_child("Progress", true, false) as ProgressBar
	_ok(bar != null and not bar.visible, "look/the progress bar is hidden at rest")
	SpawnMenuModsView.set_tile_progress(tile, 40.0)
	_ok(bar.visible and is_equal_approx(bar.value, 40.0), "look/and shows how far a download has got")
	SpawnMenuModsView.set_tile_progress(tile, -1.0)
	_ok(not bar.visible, "look/and goes when it is over")
	_eq((tile.find_child("Foot", true, false) as Label).text, "12 downloads", "look/the foot carries the tile's own line")
	_ok(SpawnMenuModsView.TILE_BTN_H >= 48, "look/a tile's button is tall enough for a fingertip")
	tile.free()
	_eq(SpawnMenuModsView.tile_stats({"downloads": 48200}), "48k downloads", "look/a Browse tile says how many have it")
	_eq(SpawnMenuModsView.tile_stats({"downloads": 0}), "", "look/and nothing for a mod nobody has")

	# A mod's page: what the author wrote, folded when long; its tags are chips.
	var mod := ModioClient.parse_mod(raw)
	mod["description"] = "line\n".repeat(20).strip_edges()
	view._open_mod = mod
	view._fill_browse_detail()
	var body := view._browse_detail.find_child("Description", true, false) as Label
	_ok(body != null and body.max_lines_visible == SpawnMenuModsView.DESCRIPTION_LINES,
		"look/a long description is folded")
	var more := view._browse_detail.find_child("ShowMore", true, false) as Button
	_ok(more != null, "look/behind a Show more button")
	if more != null:
		more.pressed.emit()
		_ok(body.max_lines_visible == -1 and more.text == "Show less", "look/which unfolds it")
	_ok(view._browse_detail.find_child("Changelog", true, false) != null, "look/the page shows what changed")
	_ok(view._browse_detail.find_child("Pictures", true, false) != null, "look/and the mod's pictures")
	var tags := view._browse_detail.find_child("Tags", true, false)
	_ok(tags != null and tags.get_child_count() == 1 and (tags.get_child(0) as Button).text == "Console",
		"look/its tags are chips")
	mod["description"] = "Short."
	mod["images"] = [] as Array[Dictionary]
	mod["changelog"] = ""
	view._fill_browse_detail()
	_ok(view._browse_detail.find_child("ShowMore", true, false) == null
		and view._browse_detail.find_child("Pictures", true, false) == null
		and view._browse_detail.find_child("Changelog", true, false) == null,
		"look/a mod with little to show has no empty sections")
	# The compact view: the same tile as one row, its parts under the same names.
	view.set_compact(true, false)
	var row := view._make_tile("Name", "by somebody", "Installed", MenuStyle.COLOR_DESC, null, "12 downloads")
	_eq(row.custom_minimum_size, Vector2(SpawnMenuModsView.ROW_W, SpawnMenuModsView.ROW_H),
		"look/compact: a tile is one row")
	_ok(row.find_child("Badge", true, false) != null and row.find_child("Progress", true, false) != null
		and (row.find_child("Foot", true, false) as Label).text == "12 downloads"
		and (row.find_child("State", true, false) as Label).text == "Installed",
		"look/compact: with every part a picture tile has")
	# A pill and a button side by side were wider than the row (the button hung
	# out of the tile): the pill is in the small print, and nothing but the
	# control stands at the row's right.
	var wide := Button.new()
	wide.custom_minimum_size = Vector2(150, 48)
	var upd := view._make_tile("A mod with quite a long name", "somebody  ·  34 MB  ·  Very Positive",
		"Update available", MenuStyle.COLOR_WARN, wide, "48k downloads")
	_ok(upd.find_child("Badge", true, false).get_parent() == upd.find_child("Foot", true, false).get_parent(),
		"look/compact: the pill is on the small print line")
	_ok(not (upd.find_child("Foot", true, false) as Control).visible, "look/compact: where it stands in for the foot")
	var inner := upd.get_child(0) as Control
	_ok(inner.get_combined_minimum_size().x <= SpawnMenuModsView.ROW_W,
		"look/compact: a row with a pill and a button fits its own width",
		str(inner.get_combined_minimum_size().x))
	SpawnMenuModsView.set_tile_badge(upd, "")
	_ok((upd.find_child("Foot", true, false) as Control).visible, "look/compact: the foot is back when the pill goes")
	upd.free()
	SpawnMenuModsView.set_tile_progress(row, 10.0)
	_ok((row.find_child("Progress", true, false) as Control).visible, "look/compact: a download shows on a row too")
	row.free()
	var rows := view.make_grid()
	_eq(Vector2(rows.tile_w, rows.tile_h), Vector2(SpawnMenuModsView.ROW_W, SpawnMenuModsView.ROW_H),
		"look/compact: a grid made now holds rows")
	_eq(ModTileGrid.fit(1072.0, SpawnMenuModsView.ROW_W, ModTileGrid.GAP, SpawnMenuModsView.ROW_GROW),
		Vector2(2, 530), "look/compact: two rows share a 1072 px panel")
	rows.free()
	_ok(view._grid.tile_h == SpawnMenuModsView.ROW_H, "look/compact: the page's own grid is reshaped")
	view.set_compact(false, false)
	_ok(view._grid.tile_h == SpawnMenuModsView.TILE_H and view._grid.art_h == SpawnMenuModsView.ART_H,
		"look/compact: and goes back to picture tiles")

	# The apply bar's sentence: a long list is counted, not recited.
	_eq(SpawnMenuModsView.name_list(["A", "B"], 3), "A, B", "look/a short list of names is spelled out")
	_eq(SpawnMenuModsView.name_list(["A", "B", "C", "D", "E"], 3), "A, B, C and 2 more",
		"look/a long one stops at three and counts the rest")
	_eq(SpawnMenuModsView.name_list(["A", "B", "C", "D"], 0), "A, B, C, D", "look/unless all of it is asked for")
	view.free()

	# The theme: a variation or a token, never a box or a color of the tab's own
	# (docs/dev/spawn-menu.md). Both were all over these two files once, which is
	# why the tab did not change with the menu's theme.
	for path: String in ["res://Scripts/UI/spawn_menu/views/mods_view.gd",
			"res://Scripts/UI/spawn_menu/views/mods_packs_page.gd",
			"res://Scripts/UI/spawn_menu/mod_tile_grid.gd"]:
		var source := FileAccess.get_file_as_string(path)
		_ok(not source.is_empty(), "look/%s is read" % path.get_file())
		_ok(not source.contains("add_theme_stylebox_override"),
			"look/%s draws no box of its own" % path.get_file())
		_ok(not source.contains("Color("), "look/%s names no color of its own" % path.get_file())
	var built := MenuTheme.theme()
	for variation: StringName in [&"Badge", &"ArtFrame"]:
		_eq(built.get_type_variation_base(variation), &"PanelContainer",
			"look/the theme draws %s" % variation)


# ── installall/ ───────────────────────────────────────────────────────────────

## Downloads park for their review one at a time; Install all installs every one
## that is ready and nobody else answers for, each switched off as a download is.
func _group_install_all() -> void:
	var m := _fresh()
	var view := SpawnMenuModsView.create(null)
	view.auto_install_override = false
	var stub := QueueStub.new()
	view.downloader = stub
	view.reviews.manager = m
	var park := func(id: int, mod_id: String) -> void:
		view.reviews.stage(_stage(m, "modio-%d.zip" % id, _pack(mod_id, "1.0.0")),
			{"modio_id": id, "file_id": id * 10, "profile_url": ""})

	view._sync_install_all_btn()
	_ok(not view._install_all_btn.visible, "installall/nothing waiting: no button")
	park.call(601, "t.ia1")
	park.call(602, "t.ia2")
	park.call(603, "t.ia3")
	# 603 came down as something 601 needs: it goes in with 601's own review.
	view._needed_for["modio-603"] = "modio-601"
	view._sync_install_all_btn()
	_eq(view.installable_reviews(), ["modio-601", "modio-602"] as Array[String],
		"installall/the downloads that wait, not what another mod needs")
	_ok(view._install_all_btn.visible and view._install_all_btn.text.ends_with("Install all (2)"),
		"installall/the button counts them", view._install_all_btn.text)

	view._install_all_btn.pressed.emit()
	_ok(m.mod("t.ia1") != null and m.mod("t.ia2") != null, "installall/both are installed")
	_ok(not m.is_enabled("t.ia1") and not m.is_enabled("t.ia2"),
		"installall/switched off, as a download lands: the switch is still the player's")
	_eq(int(m.source("t.ia1").get("modio_id", 0)), 601, "installall/with where it came from")
	_ok(not view.has_review("modio-601") and not view.has_review("modio-602"),
		"installall/and nothing of them waits any more")
	_ok(view.has_review("modio-603") and m.mod("t.ia3") == null,
		"installall/a mod's need is left for that mod's review")
	_ok(not view._install_all_btn.visible, "installall/the button goes once nothing it can install waits")

	view._needed_for.clear()
	view.discard_review("modio-603")
	stub.free()
	view.free()
	m.free()


# ── holes/ ────────────────────────────────────────────────────────────────────

## The install flow's missed branches (2026-10-22 review): nothing to apply after
## an install, a pack's install dying on a member answered elsewhere, a shared
## dependency crediting one mod, answers landing after consent was withdrawn, and
## an update making a pack's mod the player's own.
func _group_holes() -> void:
	var m := _fresh()
	var view := SpawnMenuModsView.create(null)
	view.auto_install_override = false
	var stub := QueueStub.new()
	view.downloader = stub
	view.reviews.manager = m
	stub.job_cancelled.connect(view._on_job_cancelled)
	var mod_of := func(id: int, file_id: int) -> Dictionary:
		return ModioClient.parse_mod(_modio_mod(id, "M%d" % id, file_id))
	var park := func(id: int, mod_id: String) -> void:
		view.reviews.stage(_stage(m, "modio-%d.zip" % id, _pack(mod_id, "1.0.0")),
			{"modio_id": id, "file_id": id * 10, "profile_url": ""})
	var button_in := func(box: Node, button_name: String) -> Button:
		return box.find_child(button_name, true, false) as Button

	# ── an install offers to load it, right where it happened ──
	park.call(801, "t.ap1")
	view.finish_review("modio-801", {"modio_id": 801, "file_id": 8010}, false)
	_eq(view.switched_off_new(), ["t.ap1"] as Array[String], "holes/a new mod that landed off is remembered")
	_ok(view._browse_banner.visible and button_in.call(view._browse_banner, "EnableApplyButton") != null,
		"holes/Browse offers Enable and apply now, not only Installed")
	_ok(button_in.call(view._packs_banner, "EnableApplyButton") != null
		and button_in.call(view._installed_banner, "EnableApplyButton") != null,
		"holes/and so do Packs and Installed")
	_ok(view.next_step().begins_with("enable and apply"), "holes/the install toast says the same", view.next_step())
	(button_in.call(view._browse_banner, "EnableApplyButton") as Button).pressed.emit()
	_ok(m.is_enabled("t.ap1"), "holes/pressing it switches the mod on")
	_ok(button_in.call(view._browse_banner, "ApplyButton") != null,
		"holes/and the bar moves on to applying it (held here: the room is not ready)")
	_ok(view.switched_off_new().is_empty(), "holes/a mod switched on is no longer offered")

	# ── a pack's member answered on its own does not break the pack's install ──
	var page: SpawnMenuModsPacksPage = view._packs_page
	page._install_mods({"id": 3, "name": "Shelf"}, [mod_of.call(101, 1010), mod_of.call(102, 1020)])
	park.call(101, "t.pk1")
	page.on_job_done("modio-101", true, "")
	park.call(102, "t.pk2")
	page.on_job_done("modio-102", true, "")
	view._review_from_tile("modio-101")
	# The tab switch itself needs the view in a tree (a TabContainer outside one
	# ignores current_tab); what can be seen here is which review is open.
	_ok(view._open_review.is_empty() and page._review.visible and page.reviewing_pack() == 3,
		"holes/a member's Review opens the pack's review, not its own")
	view.discard_review("modio-101")
	page._confirm(false)
	_ok(m.mod("t.pk2") != null, "holes/a member whose review is gone is skipped, the rest install")
	_eq(int(m._hold), 0, "holes/and the loader's changes are released (they were held for the session)")

	# ── one dependency, two mods that need it ──
	var dep: Dictionary = mod_of.call(903, 9030)
	view._fetch_with_needs("modio-901", mod_of.call(901, 9010), [dep])
	view._fetch_with_needs("modio-902", mod_of.call(902, 9020), [dep])
	_eq(view._needed_for.get("modio-903", []), ["modio-901", "modio-902"],
		"holes/a dependency remembers every mod that needs it")
	view._drop_needs("modio-901", true)
	_ok(stub.queued.has("modio-903"), "holes/dropping one leaves it coming down for the other")
	park.call(903, "t.dep")
	view._on_job_finished("modio-903", true, "", {"review": true})
	_eq(view._needs_waiting("modio-902"), 0, "holes/its arrival is credited to the mod still waiting")
	view._fetch_with_needs("modio-904", mod_of.call(904, 9040), [mod_of.call(905, 9050)])
	view._fetch_with_needs("modio-906", mod_of.call(906, 9060), [mod_of.call(905, 9050)])
	park.call(905, "t.dep2")
	view._on_job_finished("modio-905", true, "", {"review": true})
	_ok(view._needs_waiting("modio-904") == 0 and view._needs_waiting("modio-906") == 0,
		"holes/both mods that need it are told it arrived (the first used to wait for ever)")

	# ── an answer that lands after consent was withdrawn queues nothing ──
	var client := ClientStub.new()
	client.consent.state_path = _dir.path_join("consent.json")
	client.consent.grant("terms")
	view.client = client
	client.hold = true
	client.replies[950] = mod_of.call(950, 9500)
	stub.queued.clear()
	view._download(mod_of.call(950, 9500))
	view._withdraw()
	# Agreed to again before the old answer lands: consent is granted when it
	# does, so only the press's own serial can tell it belongs to the old one.
	client.consent.grant("terms")
	client.release()
	_eq(stub.queued, [] as Array[String],
		"holes/a press from before consent was withdrawn downloads nothing, even once agreed again")
	_ok(view._with_needs.is_empty() and view._needed_for.is_empty(),
		"holes/withdrawing forgets what downloads were bringing with them")
	_ok(not view._install_all_btn.visible, "holes/and the Install all count is redrawn")
	view.client = null

	# ── an update keeps who wanted the mod ──
	var pack_src := ModCollectionPlan.source_after_install({}, 1, 10, "u", 3)
	var updated := ModCollectionPlan.source_after_update(pack_src, 1, 11, "u")
	_ok(not ModCollectionPlan.is_individual(updated) and ModCollectionPlan.collections_of(updated) == [3]
		and int(updated["file_id"]) == 11, "holes/an update keeps a pack's mod the pack's")
	_ok(ModCollectionPlan.is_individual(ModCollectionPlan.source_after_update({}, 1, 11, "u")),
		"holes/a hand-installed mod updated from mod.io is the player's own")

	# ── a member a pack skipped as already coming down is still the pack's ──
	stub.queued.clear()
	stub.running = ""
	stub.enqueue("modio-151", "M151", "", 0, "", {})
	page._install_mods({"id": 7, "name": "Shelf B"}, [mod_of.call(150, 1500), mod_of.call(151, 1510)])
	park.call(150, "t.p150")
	page.on_job_done("modio-150", true, "")
	page._confirm(false)
	park.call(151, "t.p151")
	view.finish_review("modio-151", ModCollectionPlan.source_after_single({}, 151, 1510, ""), false)
	_ok(ModCollectionPlan.collections_of(m.source("t.p151")).has(7),
		"holes/a member skipped because it was already downloading is recorded as the pack's too")

	client.free()
	stub.free()
	view.free()
	m.free()


## Hears what a view says on the Activity record (its notes, and how its jobs
## end), so a case can read what the player was told.
class ToastStub extends Node:
	var said: Array[String] = []

	func _init() -> void:
		Activity.noted.connect(_noted)
		Activity.job_changed.connect(_job_changed)

	func _noted(note: Dictionary) -> void:
		said.append(str(note["text"]))

	func _job_changed(key: String) -> void:
		var job := Activity.job(key)
		said.append("%s: %s" % [job.get("title", ""), job.get("detail", "")])

	func heard(part: String) -> bool:
		return said.any(func(m: String) -> bool: return m.contains(part))


# ── autoinstall/ ──────────────────────────────────────────────────────────────

func _group_auto_install() -> void:
	var m := _fresh()
	var view := SpawnMenuModsView.create(null)
	view.auto_install_override = true
	var stub := QueueStub.new()
	view.downloader = stub
	view.reviews.manager = m
	var toasts := ToastStub.new()
	view._menu = toasts
	view.room_ready_override = true
	var mod_of := func(id: int, file_id: int) -> Dictionary:
		return ModioClient.parse_mod(_modio_mod(id, "M%d" % id, file_id))
	var park := func(id: int, mod_id: String, version: String = "1.0.0") -> void:
		view.reviews.stage(_stage(m, "modio-%d.zip" % id, _pack(mod_id, version)),
			{"modio_id": id, "file_id": id * 10, "profile_url": ""})

	# ── a new mod goes straight in, switched on ──
	park.call(1101, "t.auto")
	view._on_job_finished("modio-1101", true, "", {"review": true})
	_ok(m.mod("t.auto") != null and not view.has_review("modio-1101"),
		"autoinstall/a finished download is installed without its review")
	_ok(m.is_enabled("t.auto"), "autoinstall/and switched on")
	_eq(int(m.source("t.auto").get("modio_id", 0)), 1101, "autoinstall/with where it came from")
	_ok(toasts.heard("Installed"), "autoinstall/and the player is told", str(toasts.said))
	_ok(view.switched_off_new().is_empty(), "autoinstall/the bar does not offer to enable it again")

	# ── an update keeps the switch the player left it at ──
	m.set_enabled("t.auto", false)
	park.call(1101, "t.auto", "1.1.0")
	view._on_job_finished("modio-1101", true, "", {"review": true})
	_ok(not view.has_review("modio-1101") and not m.is_enabled("t.auto"),
		"autoinstall/an update of a mod switched off installs and stays off")

	# ── a mod that needs another waits for it, then both go in ──
	view._fetch_with_needs("modio-1111", mod_of.call(1111, 11110), [mod_of.call(1112, 11120)])
	park.call(1111, "t.owner")
	toasts.said.clear()
	view._on_job_finished("modio-1111", true, "", {"review": true})
	_ok(view.has_review("modio-1111") and m.mod("t.owner") == null,
		"autoinstall/a mod whose needs are still coming down waits for them")
	_ok(toasts.heard("once what it needs"), "autoinstall/and says so", str(toasts.said))
	park.call(1112, "t.need")
	view._on_job_finished("modio-1112", true, "", {"review": true})
	_ok(m.mod("t.owner") != null and m.mod("t.need") != null,
		"autoinstall/the last of what it needs landing installs both")
	_ok(m.is_enabled("t.owner") and not view.has_review("modio-1111") and not view.has_review("modio-1112"),
		"autoinstall/switched on, and nothing of them waits")
	_ok(view._with_needs.is_empty() and view._needed_for.is_empty(),
		"autoinstall/and nothing is left remembering them")

	# ── a pack installs its members, switched on ──
	var page: SpawnMenuModsPacksPage = view._packs_page
	page._install_mods({"id": 41, "name": "Shelf A"}, [mod_of.call(1131, 11310)])
	park.call(1131, "t.packed")
	page.on_job_done("modio-1131", true, "")
	_ok(m.mod("t.packed") != null and m.is_enabled("t.packed"),
		"autoinstall/a pack's members install and switch on when the last lands")
	_ok(page._batch_of(41).is_empty() and page._reviewing.is_empty(),
		"autoinstall/and the pack asks no question")

	# ── switched off, a download waits for its review as it always did ──
	view.auto_install_override = false
	park.call(1121, "t.manual")
	toasts.said.clear()
	view._on_job_finished("modio-1121", true, "", {"review": true})
	_ok(view.has_review("modio-1121") and m.mod("t.manual") == null,
		"autoinstall/off, a download waits for its review")
	_ok(toasts.heard("review it to install"), "autoinstall/and says so", str(toasts.said))
	view.discard_review("modio-1121")

	# ── the switches: every page's agrees, and a suite leaves the player's pref be ──
	var pref := AppPrefs.mods_auto_install
	_eq(view._auto_switches.size(), 2, "autoinstall/Browse and Packs each have the switch")
	# Built before the override was set, so showing the player's pref.
	view._auto_switches[0].set_pressed_no_signal(false)
	view._auto_switches[0].button_pressed = true
	_ok(view.auto_installs() and view._auto_switches[1].button_pressed,
		"autoinstall/flipping one turns it on and moves the other")
	_eq(AppPrefs.mods_auto_install, pref, "autoinstall/the override keeps the player's pref untouched")

	stub.free()
	view.free()
	toasts.free()
	m.free()


# ── holes2/ ───────────────────────────────────────────────────────────────────

## The second review's findings (2026-10-22).
func _group_holes2() -> void:
	var m := _fresh()
	var view := SpawnMenuModsView.create(null)
	view.auto_install_override = false
	var stub := QueueStub.new()
	view.downloader = stub
	view.reviews.manager = m
	stub.job_cancelled.connect(view._on_job_cancelled)
	var toasts := ToastStub.new()
	view._menu = toasts
	var applied: Array = []
	view.apply_requested.connect(func(restart: bool) -> void: applied.append(restart))
	view.room_ready_override = true
	var mod_of := func(id: int, file_id: int) -> Dictionary:
		return ModioClient.parse_mod(_modio_mod(id, "M%d" % id, file_id))
	var park := func(id: int, mod_id: String) -> void:
		view.reviews.stage(_stage(m, "modio-%d.zip" % id, _pack(mod_id, "1.0.0")),
			{"modio_id": id, "file_id": id * 10, "profile_url": ""})

	# ── 1. downloaded again while it waits: the file it parks is still there ──
	park.call(1001, "t.again")
	park.call(1001, "t.again")
	var parked: Dictionary = view.review("modio-1001")
	_ok(not parked.is_empty() and FileAccess.file_exists(str(parked["staged"])),
		"holes2/a second download of a waiting mod keeps the file it just checked")
	_ok(bool(view.finish_review("modio-1001", {"modio_id": 1001, "file_id": 10010}, false).get("ok", false)),
		"holes2/and it installs")
	park.call(1002, "t.wait")
	stub.queued.clear()
	view._download_fresh("modio-1002", mod_of.call(1002, 10020))
	_eq(stub.queued, [] as Array[String], "holes2/a mod waiting for its review is not fetched again")

	# ── 2. Enable and apply never restarts the app without saying so ──
	view.switched_off_new()
	view._just_installed.assign(["t.again"])
	view._enable_and_apply(view.switched_off_new())
	_eq(applied, [false], "holes2/Enable and apply loads into the room when nothing needs a restart")
	applied.clear()
	park.call(1003, "t.restart")
	view.finish_review("modio-1003", {"modio_id": 1003, "file_id": 10030}, false)
	# A move only a restart can make: an update of a mod replacing shipped files.
	m._pending.append({"op": "install", "id": "t.elsewhere", "from": "x.zip", "to": "x.zip"})
	view._enable_and_apply(view.switched_off_new())
	_ok(applied.is_empty() and toasts.heard("Restart now"),
		"holes2/when a restart is needed it stops at Restart now instead of quitting", str(toasts.said))
	m._pending.clear()

	# ── 5. a mod that cannot run says why ──
	var needy := _pack("t.needy", "1.0.0")
	needy["mods/t.needy/mod.json"] = JSON.stringify({"id": "t.needy", "api_version": 1, "version": "1.0.0",
		"name": "t.needy", "entry": "res://mods/t.needy/m.gd", "dependencies": ["t.nowhere"]})
	view.reviews.stage(_stage(m, "modio-1004.zip", needy), {"modio_id": 1004, "file_id": 10040})
	view.finish_review("modio-1004", {"modio_id": 1004, "file_id": 10040}, false)
	# Only it: the mods switched on above would (rightly) still be applied.
	m.set_enabled("t.again", false)
	m.set_enabled("t.restart", false)
	applied.clear()
	toasts.said.clear()
	view._enable_and_apply(["t.needy"] as Array[String])
	_ok(applied.is_empty() and toasts.heard("cannot load"),
		"holes2/Enable and apply on a mod missing what it needs says so, not nothing", str(toasts.said))

	# ── 3. a mod being removed is not updated back ──
	m.install(_stage(m, "dl-1005.zip", _pack("t.gone", "1.0.0")), {"modio_id": 1005, "file_id": 10050})
	m.mod("t.gone").removal_staged = true
	_ok(not view.modio_installed().has(1005), "holes2/Update all leaves a mod being removed alone")
	_eq(SpawnMenuModsView.browse_state(mod_of.call(1005, 10051), false, false, m), "",
		"holes2/and its tile does not offer it an update")

	# ── 4. a dependency that fails lets go of what it was bringing ──
	var dep_a: Dictionary = mod_of.call(1011, 10110)
	var dep_d: Dictionary = mod_of.call(1012, 10120)
	stub.queued.clear()
	view._fetch_with_needs("modio-1011", dep_a, [dep_d])
	view._fetch_with_needs("modio-1013", mod_of.call(1013, 10130), [dep_a, dep_d])
	park.call(1012, "t.dd")
	view._on_job_finished("modio-1012", true, "", {"review": true})
	view._on_job_finished("modio-1011", false, "not built for this machine", {})
	view._drop_needs("modio-1013", true)
	_ok(not view._needed_for.has("modio-1012"), "holes2/a dependency whose mods are all gone is nobody's")
	_ok(view.installable_reviews().has("modio-1012"),
		"holes2/so it can be installed on its own, not stranded holding off a restart")
	view._review_from_tile("modio-1012")
	_eq(view._open_review, "modio-1012", "holes2/and its Review opens its own question")
	view._close_single_review()
	view.discard_review("modio-1012")

	# ── 6. a quiet cancel that arrived too late is spent ──
	park.call(1021, "t.late")
	view._quiet_cancel["modio-1021"] = true
	view._on_job_finished("modio-1021", true, "", {"review": true})
	_ok(not view._quiet_cancel.has("modio-1021") and not view.has_review("modio-1021"),
		"holes2/a cancelled dependency that landed anyway is dropped, and the cancel is spent")
	view._quiet_cancel["modio-1022"] = true
	view._on_job_started("modio-1022", "x", 0)
	_ok(not view._quiet_cancel.has("modio-1022"), "holes2/a new run of a key clears its old quiet cancel")

	# ── 7 + 8. a pack's member: no stale page, and no stale claim ──
	var page: SpawnMenuModsPacksPage = view._packs_page
	page._install_mods({"id": 31, "name": "Shelf"}, [mod_of.call(1031, 10310)])
	park.call(1031, "t.member")
	page.on_job_done("modio-1031", true, "")
	view._open_mod = {}
	view._review_from_tile("modio-1031", mod_of.call(1031, 10310))
	_ok(view._open_mod.is_empty(), "holes2/a pack member's Review leaves the Browse page as it was")
	page._discard()
	stub.queued.clear()
	stub.running = ""
	stub.enqueue("modio-1041", "M1041", "", 0, "", {})
	page._install_mods({"id": 32, "name": "Shelf C"}, [mod_of.call(1041, 10410)])
	_eq(page._pending_tags.size(), 1, "holes2/a member already downloading is noted for the pack")
	view.discard_review("modio-1041")
	_ok(page._pending_tags.is_empty(), "holes2/and forgotten when its own download is thrown away")

	# ── 10. a file move never loses the mod ──
	var root := _dir.path_join("swap")
	DirAccess.make_dir_recursive_absolute(root)
	_write_zip(root.path_join("t.swap.zip"), {"old": "1"})
	var fresh_zip := _write_zip(_dir.path_join("swap_new.zip"), {"new": "2"})
	_ok(MANAGER._swap_in(fresh_zip, root, "t.swap.zip", []) and FileAccess.get_file_as_bytes(
		root.path_join("t.swap.zip")).size() > 0 and not FileAccess.file_exists(root.path_join("t.swap.zip.old")),
		"holes2/a move puts the new file in and leaves nothing aside")
	var before := FileAccess.get_file_as_bytes(root.path_join("t.swap.zip"))
	_ok(not MANAGER._swap_in(_dir.path_join("not_there.zip"), root, "t.swap.zip", []),
		"holes2/a move that cannot be made says so")
	_eq(FileAccess.get_file_as_bytes(root.path_join("t.swap.zip")), before,
		"holes2/and the file it would have replaced is back where it was")
	DirAccess.rename_absolute(root.path_join("t.swap.zip"), root.path_join("t.swap.zip.old"))
	MANAGER._recover_aside(root)
	_ok(FileAccess.file_exists(root.path_join("t.swap.zip")), "holes2/a file left aside by a crash is put back")

	await get_tree().process_frame
	toasts.free()
	stub.free()
	view.free()
	m.free()


# ── scroll/ ───────────────────────────────────────────────────────────────────

## An install (any mods_changed) redraws the Browse grid; the player stays where
## they had scrolled to. Laid out for real: the view is in the tree at a menu's
## size, which headless lays out though it draws nothing.
func _group_scroll() -> void:
	var view := SpawnMenuModsView.create(null)
	view.auto_install_override = false
	view.size = Vector2(1100, 840)
	add_child(view)
	view._browse_gate.visible = false
	view._show_browse(view._browse_list)
	var mods: Array[Dictionary] = []
	for i in 24:
		mods.append(ModioClient.parse_mod(_modio_mod(2000 + i, "M%d" % i, 20000 + i)))
	view._mods = mods
	view._total = mods.size()
	view._fetched = true
	view._rebuild_grid()
	for i in 3:
		await get_tree().process_frame
	var scroll: ScrollContainer = view._pages[0]
	scroll.scroll_vertical = 900
	await get_tree().process_frame
	var was := scroll.scroll_vertical
	_ok(was > 0, "scroll/the page is long enough to scroll", str(was))
	view._on_mods_changed()
	for i in 3:
		await get_tree().process_frame
	_eq(scroll.scroll_vertical, was, "scroll/an install keeps the Browse grid where the player had scrolled")
	view._rebuild_grid()
	for i in 2:
		await get_tree().process_frame
	_eq(scroll.scroll_vertical, 0, "scroll/a new page of results still starts at the top")
	view.queue_free()
	await get_tree().process_frame


# ── keeper/ ───────────────────────────────────────────────────────────────────

func _group_keeper() -> void:
	await _group_keeper_tiles()
	await _group_keeper_pages()


## The keeper by itself: forty tiles in a page that shows about five.
func _group_keeper_tiles() -> void:
	var scroll := ScrollContainer.new()
	scroll.size = Vector2(400, 500)
	add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	var keeper := ModTileKeeper.new(box, scroll)
	var shell := func() -> Control:
		var c := Control.new()
		c.custom_minimum_size = Vector2(0, 96)
		return c
	var fill := func(tile: Control, words: String) -> void:
		tile.set_meta("said", words)
	var page := func(says: Dictionary, keys: Array) -> Array[Dictionary]:
		var out: Array[Dictionary] = []
		for k: int in keys:
			var words := str(says.get(k, "as it was"))
			out.append(ModTileKeeper.want(str(k), [k, words], shell, fill.bind(words)))
		return out
	box.add_child(Label.new())
	_eq(keeper.lay(page.call({}, range(40))), 40, "keeper/a first page is made whole")
	for i in 3:
		await get_tree().process_frame
	_eq(box.get_child_count(), 40, "keeper/...in place of whatever stood there while it was awaited")
	_ok(keeper.filled >= 5 and keeper.filled < 12 and keeper.tile("0").has_meta("said") and not keeper.tile("39").has_meta("said"),
		"keeper/only the tiles in view, or near it, have an inside", "%d filled" % keeper.filled)
	scroll.scroll_vertical = 4000
	await get_tree().process_frame
	await get_tree().process_frame
	_ok(keeper.tile("39").has_meta("said") and not keeper.tile("20").has_meta("said"), "keeper/one gets it as it is scrolled to")
	var stood: Array = range(40).map(func(k: int) -> Control: return keeper.tile(str(k)))
	_eq(keeper.lay(page.call({}, range(40))), 0, "keeper/the same page again makes nothing")
	_eq(keeper.lay(page.call({38: "changed"}, range(40))), 1, "keeper/one tile that changed is one tile made")
	for i in 2:
		await get_tree().process_frame
	_ok(keeper.tile("38") != stood[38] and keeper.tile("38").get_meta("said", "") == "changed" and keeper.tile("38").get_index() == 38
		and keeper.tile("37") == stood[37], "keeper/...that one, where it stood")
	var turned := range(1, 40)
	turned.reverse()
	_eq(keeper.lay(page.call({38: "changed"}, turned)), 0, "keeper/another order, and one fewer: nothing made")
	var in_order := box.get_child_count() == 39 and not keeper.has("0")
	for i in turned.size():
		in_order = in_order and box.get_child(i) == keeper.tile(str(turned[i]))
	_ok(in_order, "keeper/...the same tiles, in the order asked for")
	scroll.queue_free()
	await get_tree().process_frame


## The MODS tab: what a mod landing redraws, by the page the player has open.
func _group_keeper_pages() -> void:
	var m := _fresh()
	var ids: Array[String] = []
	for i in 6:
		ids.append("k.m%d" % i)
		m.install(_stage(m, "dl-%d.zip" % i, _pack(ids[i], "1.0.0")), {"modio_id": 3000 + i, "file_id": 30000 + i})
	var view := SpawnMenuModsView.create(null)
	view.auto_install_override = false
	view.downloader = QueueStub.new()
	view.reviews.manager = m
	view.size = Vector2(1100, 4000)
	add_child(view)
	view._browse_gate.visible = false
	view._show_browse(view._browse_list)
	var mods: Array[Dictionary] = []
	for i in 6:
		mods.append(ModioClient.parse_mod(_modio_mod(3000 + i, "K%d" % i, 30000 + i)))
	view._mods = mods
	view._total = mods.size()
	view._fetched = true
	view._tabs.current_tab = SpawnMenuModsView.INSTALLED_TAB
	view.refresh_installed()
	for i in 3:
		await get_tree().process_frame
	_ok(view.page_showing(SpawnMenuModsView.INSTALLED_TAB) and not view.page_showing(SpawnMenuModsView.BROWSE_TAB),
		"keeper/the open page is the one showing")
	_eq(view._singles_grid.get_child_count(), 6, "keeper/Installed lists the mods")
	var singles := view._single_tiles
	var browse := view._browse_tiles
	var made := singles.made
	var browse_made := browse.made
	m.set_enabled(ids[2], true)
	view._on_mods_changed()
	_eq(singles.made - made, 1, "keeper/one mod switched on is one row of Installed made again")
	_eq(browse.made - browse_made, 0, "keeper/...and nothing of Browse, which nobody can see")
	made = singles.made
	view._tabs.current_tab = SpawnMenuModsView.BROWSE_TAB
	await get_tree().process_frame
	_eq(browse.made - browse_made, 6, "keeper/Browse is drawn as it is opened")
	browse_made = browse.made
	# A seventh lands, and one that Browse lists goes, with the menu put away.
	view.on_menu_hidden()
	m.install(_stage(m, "dl-7.zip", _pack("k.m7", "1.0.0")), {"modio_id": 3007, "file_id": 30007})
	m.set_enabled(ids[3], true)
	m.remove(ids[5])
	view._on_mods_changed()
	await get_tree().process_frame
	_ok(singles.made == made and browse.made == browse_made, "keeper/with the menu put away nothing is drawn",
		"%d and %d made" % [singles.made - made, browse.made - browse_made])
	view.on_menu_shown()
	_eq(browse.made - browse_made, 1, "keeper/out again, Browse makes the tile of the mod that went")
	_ok(singles.made == made, "keeper/...and Installed still waits")
	view._tabs.current_tab = SpawnMenuModsView.INSTALLED_TAB
	await get_tree().process_frame
	_eq(singles.made - made, 2, "keeper/opened, it makes the new mod's row and the changed one's")
	_eq(view._singles_grid.get_child_count(), 6, "keeper/...and lists the six there are")
	view.queue_free()
	await get_tree().process_frame


# ── packreturn/ ───────────────────────────────────────────────────────────────

## Install on a pack, back to the list to browse while it comes down, and its
## question takes the page. Answering it used to leave an empty pack page (no
## pack open, so nothing drawn, and no way back) until the game was restarted.
func _group_pack_return() -> void:
	var m := _fresh()
	var view := SpawnMenuModsView.create(null)
	view.auto_install_override = false
	var stub := QueueStub.new()
	view.downloader = stub
	view.reviews.manager = m
	var page: SpawnMenuModsPacksPage = view._packs_page
	var member := func(id: int) -> Dictionary:
		return ModioClient.parse_mod(_modio_mod(id, "M%d" % id, id * 10))
	# One member, installed and landed: its question is on screen.
	var land := func(pack: Dictionary, id: int, mod_id: String) -> void:
		stub.queued.clear()
		stub.running = ""
		page._install_mods(pack, [member.call(id)])
		view.reviews.stage(_stage(m, "modio-%d.zip" % id, _pack(mod_id, "1.0.0")), {"modio_id": id})
		page.on_job_done("modio-%d" % id, true, "")
	# What the "←  All packs" button does.
	var back := func() -> void:
		page._open_pack = {}
		page._show(page._list)

	var pack_a := ModioClient.parse_collection({"id": 3, "name": "Shelf A"})
	page._open_pack = pack_a
	page._show(page._detail)
	back.call()
	land.call(pack_a, 101, "t.ra1")
	_ok(page._review.visible, "packreturn/the question takes the page")
	page._confirm(false)
	_ok(m.mod("t.ra1") != null, "packreturn/answering it installs the pack")
	_ok(page._list.visible and not page._detail.visible,
		"packreturn/and the list is back, where the player was")

	back.call()
	land.call({"id": 4, "name": "Shelf B"}, 201, "t.rb1")
	page._discard()
	_ok(page._list.visible and not page._detail.visible,
		"packreturn/discarding goes back to the list too")

	# A pack the player still had open is where they go back to.
	page._open_pack = pack_a
	page._show(page._detail)
	land.call({"id": 5, "name": "Shelf C"}, 301, "t.rc1")
	page._discard()
	_ok(page._detail.visible and page._detail.get_child_count() > 0,
		"packreturn/with a pack open, back to that pack")

	stub.free()
	view.free()
	m.free()


func _group_collection() -> void:
	var pack := ModioClient.parse_collection({"id": 3, "name": "Sony shelf",
		"summary": "Every PlayStation.", "submitted_by": {"username": "xenu"},
		"profile_url": "https://mod.io/g/retroxr/c/sony-shelf", "filesize": 5000,
		"logo": {"thumb_320x180": "https://t/3_320.png", "thumb_640x360": "https://t/3_640.png"},
		"stats": {"downloads_total": 9}, "incomplete": 1})
	_eq(int(pack["id"]), 3, "collection/id")
	_eq(str(pack["author"]), "xenu", "collection/curator")
	_eq(str(pack["logo_small"]), "https://t/3_320.png", "collection/tile image")
	_eq(int(pack["file_size"]), 5000, "collection/total size")
	_ok(bool(pack["incomplete"]), "collection/mod.io's incomplete flag is kept")
	_eq(ModioClient.parse_collection({}).size(), pack.size(), "collection/every field is present whatever was sent")
	var cpath := ModioClient.collections_path("sony & co", "-date_live", 24, 24, "KEY")
	_ok(cpath.begins_with("/games/14432/collections?api_key=KEY") and cpath.contains("_offset=24")
		and cpath.contains("_q=sony%20%26%20co"), "collection/the list request", cpath)
	_eq(ModioClient.members_path(3, 100, 100, "KEY"),
		"/games/14432/collections/3/mods?api_key=KEY&_limit=100&_offset=100", "collection/the members request")
	_ok(ModioClient.list_path("", "", 0, 24, "KEY", "Knick Knack").ends_with("&tags=Knick%20Knack"),
		"collection/a tag filter is escaped onto a mod list")
	_ok(not ModioClient.list_path("", "", 0, 24, "KEY").contains("tags="), "collection/and absent when none is chosen")
	_eq(ModioClient.parse_tags([{"tags": ["Console", "Controller"]}, {"tags": ["Console", ""], "hidden": false},
		{"tags": ["Secret"], "hidden": true}, "junk"]), PackedStringArray(["Console", "Controller"]),
		"collection/tags are flattened, once each, hidden groups left out")

	# What installing a pack comes to.
	var a := ModioClient.parse_mod(_modio_mod(1, "A", 10))
	var b := ModioClient.parse_mod(_modio_mod(2, "B", 20))
	var c := ModioClient.parse_mod(_modio_mod(3, "C", 0))
	var d := ModioClient.parse_mod(_modio_mod(4, "D", 40))
	d["virus_status"] = 0
	var e := ModioClient.parse_mod(_modio_mod(5, "E", 50))
	var members: Array = [a, b, c, d, e, a]
	var plan := ModCollectionPlan.plan_install(members, {2: 20, 5: 49})
	_eq(_names(plan["fetch"]), ["A", "E"], "collection/fetches what is missing and what is out of date")
	_eq(_names(plan["have"]), ["B"], "collection/leaves alone what is already at mod.io's file")
	_eq(_names(plan["skip"]), ["C", "D"], "collection/skips a member with no file and one not scanned")
	_ok(str((plan["skip"] as Array)[1]["why"]).contains("scan"), "collection/and says why")
	_eq((plan["fetch"] as Array).size() + (plan["have"] as Array).size() + (plan["skip"] as Array).size(), 5,
		"collection/a member listed twice is counted once")

	_eq(ModCollectionPlan.pack_state(members, {}), "", "collection/none here is no state")
	_eq(ModCollectionPlan.pack_state(members, {2: 20}), "partial", "collection/some here is partial")
	_eq(ModCollectionPlan.pack_state(members, {1: 10, 2: 20, 5: 49}), "update",
		"collection/all here with one out of date is an update")
	_eq(ModCollectionPlan.pack_state(members, {1: 10, 2: 20, 5: 50}), "installed",
		"collection/all that can be installed are: installed, despite the two that cannot")

	# Two members after one file, and a member after a file an installed mod has.
	var clash := ModCollectionPlan.conflicts({
		"A": ["res://Textures/logo.png", "res://Shaders/x.gdshader"],
		"B": ["res://Textures/logo.png"], "Old": ["res://Shaders/x.gdshader"], "Quiet": []})
	_eq(clash, PackedStringArray(["Old and A both replace res://Shaders/x.gdshader".replace("Old and A", "A and Old"),
		"A and B both replace res://Textures/logo.png"]), "collection/each contested file is named once")
	_eq(ModCollectionPlan.conflicts({"A": ["res://a"], "B": ["res://b"]}), PackedStringArray(),
		"collection/no shared file is no conflict")

	# Bookkeeping: which packs want a mod, and whether the player does.
	var fresh_src := ModCollectionPlan.source_after_install({}, 1, 10, "u", 3)
	_eq(ModCollectionPlan.collections_of(fresh_src), [3], "collection/a new member belongs to its pack")
	_ok(not ModCollectionPlan.is_individual(fresh_src), "collection/and was not asked for on its own")
	var owned := ModCollectionPlan.source_after_install({"modio_id": 2, "file_id": 20}, 2, 21, "u", 3)
	_ok(ModCollectionPlan.is_individual(owned), "collection/a mod that was here first stays the player's own")
	_eq(int(owned["file_id"]), 21, "collection/and takes the new file")
	var twice := ModCollectionPlan.source_after_install(fresh_src, 1, 10, "u", 4)
	_eq(ModCollectionPlan.collections_of(twice), [3, 4], "collection/a second pack is added, not swapped in")
	_eq(ModCollectionPlan.collections_of(ModCollectionPlan.source_after_install(twice, 1, 10, "u", 4)), [3, 4],
		"collection/the same pack twice is recorded once")
	_ok(ModCollectionPlan.is_individual(ModCollectionPlan.source_after_single(fresh_src, 1, 10, "u"))
		and ModCollectionPlan.collections_of(ModCollectionPlan.source_after_single(fresh_src, 1, 10, "u")) == [3],
		"collection/installing a member on its own keeps its pack too")
	_eq(ModCollectionPlan.collections_of({"collections": [3.0, 4.0, "x", 3.0]}), [3, 4],
		"collection/ids read back from JSON as floats are the same ids")

	# Removing a pack takes only what it alone brought.
	var removal := ModCollectionPlan.plan_remove(3, {
		"t.only": fresh_src, "t.owned": owned, "t.shared": twice,
		"t.other": ModCollectionPlan.source_after_install({}, 9, 90, "u", 4),
		"t.hand": {"modio_id": 8, "file_id": 80}})
	_eq(removal["remove"], ["t.only"] as Array[String], "collection/removes the member only this pack wanted")
	var kept: Dictionary = removal["keep"]
	_eq(kept.keys(), ["t.owned", "t.shared"], "collection/keeps the player's own and another pack's")
	_eq(ModCollectionPlan.collections_of(kept["t.shared"]), [4], "collection/and forgets this pack on them")
	_eq(ModCollectionPlan.collections_of(kept["t.owned"]), [], "collection/leaving the player's own with none")
	_eq((ModCollectionPlan.plan_remove(4, {"t.owned": kept["t.owned"]})["remove"] as Array).size(), 0,
		"collection/a pack that never held a mod removes nothing")

	# And the loader keeps the record it is handed.
	var m := _fresh()
	m.install(_stage(m, "dl-1.zip", _pack("t.one", "1.0.0")), fresh_src)
	m.set_source("t.one", twice)
	var again := _fresh(false)
	again._load_state()
	again._discover()
	_eq(ModCollectionPlan.collections_of(again.source("t.one")), [3, 4],
		"collection/a mod's packs survive a restart")
	m.set_source("ghost", twice)
	_ok(m.source("ghost").is_empty(), "collection/nothing is recorded for a mod that is not installed")
	m.free()
	again.free()


func _names(rows: Variant) -> Array:
	var out: Array = []
	for row: Variant in (rows as Array):
		out.append(str((row as Dictionary)["name"]))
	return out


# ── consent/ ──────────────────────────────────────────────────────────────────

## A client whose player has agreed, with the answer kept in the scratch folder.
func _agree(client: ModioClient) -> void:
	DirAccess.make_dir_recursive_absolute(_dir)
	client.consent.state_path = _dir.path_join("consent.json")
	client.consent.grant("the terms")


func _group_consent() -> void:
	_remove_tree(_dir)
	DirAccess.make_dir_recursive_absolute(_dir)
	var terms_reply := {"plaintext": " This game uses mod.io. ",
		"buttons": {"agree": {"text": "I Agree"}, "disagree": {"text": "No, Thanks"}},
		"links": {"website": {"text": "mod.io", "url": "https://mod.io", "required": false},
			"terms": {"text": "Terms of Use", "url": "https://mod.io/terms", "required": true},
			"privacy": {"text": "Privacy Policy", "url": "https://mod.io/privacy", "required": true},
			"odd": {"text": "Script", "url": "javascript:alert(1)", "required": true}}}
	var terms := ModioClient.parse_terms(terms_reply)
	_eq(str(terms["text"]), "This game uses mod.io.", "consent/the text is mod.io's, trimmed")
	_eq(str(terms["agree"]), "I Agree", "consent/the agree button is mod.io's wording")
	_eq(_link_texts(terms["links"]), ["Terms of Use", "Privacy Policy", "mod.io"],
		"consent/the required links come first, and only https ones are kept")
	_eq(str(ModioClient.parse_terms({})["agree"]), "I Agree", "consent/a reply with no buttons still has two")

	var web := ModServer.new()
	var empty := JSON.stringify({"data": [], "result_total": 0}).to_utf8_buffer()
	web.routes = {
		"/authenticate/terms": {"code": 200, "body": JSON.stringify(terms_reply).to_utf8_buffer()},
		"/games/14432/mods": {"code": 200, "body": JSON.stringify({"data": [_modio_mod(7, "A", 70)],
			"result_total": 1}).to_utf8_buffer()},
		"/games/14432/mods/7": {"code": 200, "body": JSON.stringify(_modio_mod(7, "A", 70)).to_utf8_buffer()},
		"/games/14432/tags": {"code": 200, "body": JSON.stringify({"data": [{"tags": ["Console"]}]}).to_utf8_buffer()},
		"/games/14432/collections": {"code": 200, "body": JSON.stringify({"data": [{"id": 3, "name": "Shelf"}],
			"result_total": 1}).to_utf8_buffer()},
		"/games/14432/collections/3/mods": {"code": 200, "body": JSON.stringify({"data": [
			_modio_mod(7, "A", 70), _modio_mod(8, "B", 80)], "result_total": 2}).to_utf8_buffer()},
		"/games/14432/collections/4/mods": {"code": 200, "body": empty},
	}
	if not web.start():
		_ok(false, "consent/a local server can listen")
		return
	var client := ModioClient.new()
	client.base_url = "http://127.0.0.1:%d" % web.port
	client.consent.state_path = _dir.path_join("consent.json")
	add_child(client)
	_ok(not client.consent.granted(), "consent/nobody has agreed on a fresh device")

	# Every request a page can make, before the player has agreed.
	var refused := {}
	var note := func(what: String, error: String) -> void: refused[what] = error
	client.list_mods("", "", 0, func(_ok_: bool, _m: Array[Dictionary], _t: int, error: String) -> void:
		note.call("mods", error))
	client.fetch_mod(7, func(_ok_: bool, _m: Dictionary, error: String) -> void: note.call("mod", error))
	client.list_tags(func(_ok_: bool, _t: PackedStringArray, error: String) -> void: note.call("tags", error))
	client.list_collections("", "", 0, func(_ok_: bool, _p: Array[Dictionary], _t: int, error: String) -> void:
		note.call("packs", error))
	client.list_collection_mods(3, func(_ok_: bool, _m: Array[Dictionary], _t: int, error: String) -> void:
		note.call("members", error))
	for what: String in ["mods", "mod", "tags", "packs", "members"]:
		_eq(str(refused.get(what, "never answered")), ModioClient.NEEDS_CONSENT,
			"consent/%s is refused before agreement" % what)
	for i in 10:
		await get_tree().process_frame
	_eq(web.log_text(), "", "consent/and none of them reached mod.io")

	# The terms are the one thing that may be asked.
	var got := {}
	client.fetch_terms(func(ok: bool, t: Dictionary, error: String) -> void:
		got.merge({"ok": ok, "terms": t, "error": error}))
	await _until(func() -> bool: return not got.is_empty())
	_ok(bool(got.get("ok", false)), "consent/the terms are fetched without agreement", str(got.get("error", "")))
	_eq(str((got.get("terms", {}) as Dictionary).get("text", "")), "This game uses mod.io.",
		"consent/and arrive as mod.io wrote them")
	_ok(web.log_text().contains("GET /authenticate/terms") and not web.log_text().contains("/games/"),
		"consent/the terms request is the only one sent", web.log_text())

	# Agreement opens the catalogue, and is to THAT text.
	client.consent.grant("This game uses mod.io.")
	got.clear()
	client.list_mods("", "", 0, func(ok: bool, mods: Array[Dictionary], total: int, error: String) -> void:
		got.merge({"ok": ok, "mods": mods, "total": total, "error": error}))
	await _until(func() -> bool: return not got.is_empty())
	_ok(bool(got.get("ok", false)) and (got.get("mods", []) as Array).size() == 1,
		"consent/after agreeing the catalogue is read", str(got.get("error", "")))
	got.clear()
	client.list_collections("", "", 0, func(ok: bool, packs: Array[Dictionary], total: int, error: String) -> void:
		got.merge({"ok": ok, "packs": packs, "total": total, "error": error}))
	await _until(func() -> bool: return not got.is_empty())
	_eq(_names(got.get("packs", [])), ["Shelf"], "consent/and the packs")
	got.clear()
	client.list_collection_mods(3, func(ok: bool, mods: Array[Dictionary], total: int, error: String) -> void:
		got.merge({"ok": ok, "mods": mods, "total": total, "error": error}))
	await _until(func() -> bool: return not got.is_empty())
	_eq(_names(got.get("mods", [])), ["A", "B"], "consent/and a pack's members, in order")
	_eq(int(got.get("total", 0)), 2, "consent/with mod.io's count of them")
	got.clear()
	client.list_collection_mods(4, func(ok: bool, mods: Array[Dictionary], total: int, error: String) -> void:
		got.merge({"ok": ok, "mods": mods, "total": total, "error": error}))
	await _until(func() -> bool: return not got.is_empty())
	_ok(bool(got.get("ok", false)) and (got.get("mods", [1]) as Array).is_empty(), "consent/an empty pack is an empty list")
	got.clear()
	client.list_tags(func(ok: bool, tags: PackedStringArray, error: String) -> void:
		got.merge({"ok": ok, "tags": tags, "error": error}))
	await _until(func() -> bool: return not got.is_empty())
	_eq(got.get("tags"), PackedStringArray(["Console"]), "consent/and the tags")

	var remembered := ModioConsent.new()
	remembered.state_path = client.consent.state_path
	_ok(remembered.granted(), "consent/the answer survives a restart")
	_ok(not remembered.terms_changed("This game uses mod.io."), "consent/the same text is not a change")
	_ok(remembered.terms_changed("This game uses mod.io, and more."), "consent/new wording is")
	_ok(not remembered.terms_changed(""), "consent/a failed fetch is not")

	# Withdrawn, it is as if they had never agreed.
	client.consent.withdraw()
	_ok(not FileAccess.file_exists(client.consent.state_path), "consent/withdrawing deletes the answer")
	got.clear()
	client.list_mods("", "", 0, func(ok: bool, _m: Array[Dictionary], _t: int, error: String) -> void:
		got.merge({"ok": ok, "error": error}))
	_eq(str(got.get("error", "")), ModioClient.NEEDS_CONSENT, "consent/and the catalogue is refused again")
	var after := ModioConsent.new()
	after.state_path = client.consent.state_path
	_ok(not after.granted(), "consent/for the next launch too")
	client.queue_free()
	web.stop()


func _link_texts(links: Variant) -> Array:
	var out: Array = []
	for link: Variant in (links as Array):
		out.append(str((link as Dictionary)["text"]))
	return out


# ── bundle/ ───────────────────────────────────────────────────────────────────

## A .pck of `entries`, as bytes.
func _pck_bytes(entries: Dictionary) -> PackedByteArray:
	DirAccess.make_dir_recursive_absolute(_dir)
	var tmp := _dir.path_join("fixture.pck")
	var sources := PackedStringArray()
	var pck := PCKPacker.new()
	pck.pck_start(tmp)
	var n := 0
	for member: String in entries:
		var src := _dir.path_join("pck_src_%d" % n)
		n += 1
		var f := FileAccess.open(src, FileAccess.WRITE)
		f.store_string(str(entries[member]))
		f.close()
		sources.append(src)
		pck.add_file("res://" + member, src)
	pck.flush()
	var bytes := FileAccess.get_file_as_bytes(tmp)
	DirAccess.remove_absolute(tmp)
	for src: String in sources:
		DirAccess.remove_absolute(src)
	return bytes


func _group_bundle() -> void:
	var here := OS.get_name()
	var ours := _zip_bytes(_pack("t.multi", "2.0.0", [here]))
	var theirs := _zip_bytes(_pack("t.multi", "2.0.0", ["Nowhere"]))

	# A plain pack is not a bundle, and is not rewritten on its way in.
	var m := _fresh()
	var plain := _stage(m, "dl-0.zip", _pack("t.plain", "1.0.0"))
	var info: Dictionary = m.vet(plain)
	_eq(str(info["path"]), plain, "bundle/a pack that is the download is left as it is")
	_eq(str(info["error"]), "", "bundle/and is accepted")
	DirAccess.remove_absolute(plain)

	# One upload, a build per platform: the one for this device is installed.
	var out: Dictionary = m.install(_stage(m, "dl-1.zip",
		{"quest.zip": theirs, "desktop.zip": ours, "README.txt": "pick one"}), {"modio_id": 7})
	_ok(bool(out["ok"]), "bundle/a build for this platform is installed out of a bundle", str(out["error"]))
	_eq(str(out["id"]), "t.multi", "bundle/under the id its own manifest gives")
	_ok(FileAccess.file_exists(_root.path_join("t.multi.zip")), "bundle/as <id>.zip")
	_eq(_md5(FileAccess.get_file_as_bytes(_root.path_join("t.multi.zip"))), _md5(ours),
		"bundle/and it is the inner pack byte for byte, not the bundle")
	_eq(_listing(m.incoming_dir()), PackedStringArray(), "bundle/the bundle and the other build are gone")
	_eq(int(m.source("t.multi").get("modio_id", 0)), 7, "bundle/its source is kept")

	# A .pck cannot be uploaded bare, so it travels inside a zip.
	out = m.install(_stage(m, "dl-2.zip", {"wrapped.pck": _pck_bytes(_pack("t.pck", "1.0.0"))}))
	_ok(bool(out["ok"]), "bundle/a wrapped .pck is installed", str(out["error"]))
	_ok(FileAccess.file_exists(_root.path_join("t.pck.pck")), "bundle/as a .pck")
	_eq(_listing(m.incoming_dir()), PackedStringArray(), "bundle/with nothing left behind")
	m.free()

	# Nothing in it runs here: refused, with each build's reason.
	m = _fresh()
	out = m.install(_stage(m, "dl-3.zip", {"quest.zip": theirs}))
	_ok(not bool(out["ok"]) and str(out["error"]).contains("quest.zip")
		and str(out["error"]).contains("no pack that runs here"),
		"bundle/a bundle with no build for this platform is refused, and says which it held", str(out["error"]))
	_eq(_listing(_root), PackedStringArray(), "bundle/nothing reaches the mods root")
	_eq(_listing(m.incoming_dir()), PackedStringArray(), "bundle/and nothing is left in incoming")

	# Two that both run here: no rule the author could see would pick one.
	out = m.install(_stage(m, "dl-4.zip", {"a.zip": ours,
		"b.zip": _zip_bytes(_pack("t.other", "1.0.0"))}))
	_ok(not bool(out["ok"]) and str(out["error"]).contains("2 packs"),
		"bundle/two builds for one platform is refused rather than guessed", str(out["error"]))
	_eq(_listing(_root) + _listing(m.incoming_dir()), PackedStringArray(), "bundle/leaving nothing anywhere")

	# The pack inside is held to everything a bare one is.
	var escaped := _pack("t.esc", "1.0.0")
	escaped["Scripts/evil.gd"] = "extends Node"
	out = m.install(_stage(m, "dl-6.zip", {"desktop.zip": _zip_bytes(escaped)}))
	_ok(not bool(out["ok"]), "bundle/a namespace escape inside one is still refused")

	# A zip with neither a manifest nor a pack is just a bad pack.
	out = m.install(_stage(m, "dl-7.zip", {"notes.txt": "hello", "sub/inner.zip": ours}))
	_ok(not bool(out["ok"]) and str(out["error"]).contains("mod.json"),
		"bundle/a pack deeper than the top level is not gone looking for", str(out["error"]))
	m.free()


# ── review/ ───────────────────────────────────────────────────────────────────

func _group_review() -> void:
	var m := _fresh()
	var reviews := ModReviews.new()
	reviews.manager = m
	var changes := [0]
	reviews.changed.connect(func() -> void: changes[0] += 1)
	var key := ModReviews.job_key(7)
	_eq(key, "modio-7", "review/the key is the downloader's")

	# Fetched and vetted is NOT installed.
	var staged := _stage(m, "modio-7.zip", _pack("t.rev", "1.0.0"))
	var out: Dictionary = reviews.stage(staged, {"modio_id": 7, "file_id": 70})
	_ok(bool(out["ok"]) and bool(out.get("review", false)), "review/a good download is parked", str(out["error"]))
	_eq(str(out["id"]), "t.rev", "review/and says which mod it is")
	_ok(reviews.has(key), "review/it is waiting under its key")
	_eq(_listing(_root), PackedStringArray(), "review/nothing is in the mods root yet")
	_ok(m.mod("t.rev") == null, "review/and the loader knows nothing of it")
	_eq((reviews.parked(key)["manifest"] as ModManifest).version, "1.0.0", "review/its manifest is there to show")
	_eq(changes[0], 1, "review/parking is announced")

	# Yes: installed, and still disabled.
	out = reviews.finish(key, {"modio_id": 7, "file_id": 70, "individual": true}, false)
	_ok(bool(out["ok"]), "review/yes installs it", str(out["error"]))
	_ok(FileAccess.file_exists(_root.path_join("t.rev.zip")), "review/into the mods root")
	_eq(m.mod("t.rev").status, ModRecord.Status.DISABLED, "review/disabled")
	_ok(not m.is_enabled("t.rev"), "review/because the switch was left off")
	_ok(not bool(out["restart"]), "review/so no restart is asked for")
	_ok(not reviews.has(key), "review/and it is no longer waiting")
	_ok(not bool(reviews.finish(key, {}, false)["ok"]), "review/a second yes has nothing to install")

	# Yes, with the switch on.
	reviews.stage(_stage(m, "modio-8.zip", _pack("t.on", "1.0.0")), {"modio_id": 8})
	out = reviews.finish(ModReviews.job_key(8), {"modio_id": 8}, true)
	_ok(bool(out["ok"]) and m.is_enabled("t.on"), "review/the switch enables it for the next launch")
	_ok(bool(out["restart"]), "review/and that needs a restart")

	# No: the file goes.
	staged = _stage(m, "modio-9.zip", _pack("t.no", "1.0.0"))
	reviews.stage(staged, {"modio_id": 9})
	reviews.discard(ModReviews.job_key(9))
	_ok(not FileAccess.file_exists(staged) and not reviews.has(ModReviews.job_key(9)),
		"review/no deletes the download")
	_ok(m.mod("t.no") == null, "review/and installs nothing")

	# A file the loader refuses never waits.
	var bad := _pack("t.bad", "1.0.0")
	bad["Scripts/evil.gd"] = "extends Node"
	staged = _stage(m, "modio-10.zip", bad)
	out = reviews.stage(staged, {"modio_id": 10})
	_ok(not bool(out["ok"]) and not str(out["error"]).is_empty(), "review/a refused pack is not parked", str(out["error"]))
	_ok(not reviews.has(ModReviews.job_key(10)) and not FileAccess.file_exists(staged),
		"review/and is deleted")

	# A bundle is parked as the build that was picked out of it.
	staged = _stage(m, "modio-11.zip", {"desktop.zip": _zip_bytes(_pack("t.bun", "3.0.0", [OS.get_name()])),
		"quest.zip": _zip_bytes(_pack("t.bun", "3.0.0", ["Nowhere"]))})
	out = reviews.stage(staged, {"modio_id": 11})
	_ok(bool(out["ok"]), "review/a bundle is parked", str(out["error"]))
	var inner := str(reviews.parked(ModReviews.job_key(11)).get("staged", ""))
	_ok(inner != staged and FileAccess.file_exists(inner) and not FileAccess.file_exists(staged),
		"review/as its inner build, with the bundle gone")
	_ok(bool(reviews.finish(ModReviews.job_key(11), {"modio_id": 11}, false)["ok"])
		and FileAccess.file_exists(_root.path_join("t.bun.zip")), "review/which is what yes installs")

	# The same mod fetched twice waits once.
	var first := _stage(m, "first.zip", _pack("t.twice", "1.0.0"))
	reviews.stage(first, {"modio_id": 12})
	reviews.stage(_stage(m, "second.zip", _pack("t.twice", "1.1.0")), {"modio_id": 12})
	_ok(not FileAccess.file_exists(first), "review/a second download of a mod replaces the first's file")
	_eq((reviews.parked(ModReviews.job_key(12))["manifest"] as ModManifest).version, "1.1.0",
		"review/and it is the newer one that waits")
	reviews.discard_all()
	_eq(reviews.keys().size(), 0, "review/everything waiting can be thrown away at once")
	_eq(_listing(m.incoming_dir()), PackedStringArray(), "review/leaving incoming empty")
	m.free()

	# The game's own: an autoload, so the hook outlives the menu.
	_ok(Modio.client != null and Modio.client.get_parent() == Modio, "review/the catalogue client belongs to the Modio autoload")
	_ok(Modio.downloader != null and Modio.downloader.get_parent() == Modio, "review/so does the downloader")
	_ok(Modio.downloader.install_hook.is_valid()
		and Modio.downloader.install_hook.get_object() == Modio.reviews
		and Modio.downloader.install_hook.get_method() == &"stage",
		"review/a finished download goes to the review, not straight to the loader")


# ── space/ ────────────────────────────────────────────────────────────────────

func _group_space() -> void:
	var mb := 1024 * 1024
	_eq(ModDownloader.space_problem(40 * mb, 200 * mb), "", "space/a file that fits is fine")
	_ok(ModDownloader.space_problem(40 * mb, 50 * mb).contains("Not enough space"),
		"space/twice the file plus a margin is what is asked for")
	_eq(ModDownloader.space_problem(40 * mb, 80 * mb + ModDownloader.SPACE_MARGIN), "",
		"space/exactly enough is enough")
	_ok(not ModDownloader.space_problem(40 * mb, 80 * mb + ModDownloader.SPACE_MARGIN - 1).is_empty(),
		"space/one byte short is not")
	_eq(ModDownloader.space_problem(40 * mb, 50 * mb + ModDownloader.SPACE_MARGIN, 30 * mb), "",
		"space/what is already downloaded is not asked for again")
	_eq(ModDownloader.space_problem(0, 1), "", "space/an unstated size is not refused")
	_eq(ModDownloader.space_problem(40 * mb, 0), "", "space/a volume that reports nothing is unknown, not full")
	var said := ModDownloader.space_problem(40 * mb, 50 * mb)
	_ok(said.contains("96") and said.contains("50"), "space/the sentence gives both figures", said)

	# Wired in: refused before a single request is made.
	var m := _fresh()
	var good := _zip_bytes(_pack("t.big", "1.0.0"))
	var server := ModServer.new()
	server.routes = {"/dl": {"code": 200, "body": good}}
	if not server.start():
		_ok(false, "space/a local server can listen")
		return
	var dl := ModDownloader.new()
	dl.staging_dir_override = m.incoming_dir()
	dl.install_hook = Callable(m, "install")
	dl.free_space_override = 50 * mb
	add_child(dl)
	var seen := {}
	dl.job_finished.connect(func(_k: String, ok: bool, error: String, _r: Dictionary) -> void:
		seen.merge({"ok": ok, "error": error}))
	dl.enqueue("modio-7", "Big", "http://127.0.0.1:%d/dl" % server.port, 40 * mb, "", {"modio_id": 7})
	await _until(func() -> bool: return not seen.is_empty())
	_ok(not bool(seen.get("ok", true)) and str(seen.get("error", "")).contains("Not enough space"),
		"space/a download that will not fit fails, and says so", str(seen.get("error", "")))
	_eq(server.log_text(), "", "space/without asking the server for a byte")
	_eq(_listing(_root), PackedStringArray(), "space/and nothing is installed")

	# With room, the same download goes through.
	seen.clear()
	dl.free_space_override = 500 * mb
	dl.enqueue("modio-7", "Big", "http://127.0.0.1:%d/dl" % server.port, good.size(), _md5(good), {"modio_id": 7})
	await _until(func() -> bool: return not seen.is_empty())
	_ok(bool(seen.get("ok", false)), "space/with room it is fetched and installed", str(seen.get("error", "")))
	dl.queue_free()
	await get_tree().process_frame
	server.stop()
	m.free()


# ── offthread/ ────────────────────────────────────────────────────────────────

## A finished download is vetted on the downloader's thread: opened, listed,
## unwrapped and its picture decoded there, so the main thread is handed the
## answer. Done on the main thread it was a hitch per mod (a pack of four, four).
func _group_offthread() -> void:
	var m := _fresh()
	var inner := _pack("t.off", "1.0.0", [OS.get_name()])
	inner["mods/t.off/thumbnail.png"] = _png(512, 288)
	var bundle := _zip_bytes({"desktop.zip": _zip_bytes(inner),
		"quest.zip": _zip_bytes(_pack("t.off", "1.0.0", ["Nowhere"]))})
	var server := ModServer.new()
	server.routes = {"/dl": {"code": 200, "body": bundle}}
	if not server.start():
		_ok(false, "offthread/a local server can listen")
		return
	var dl := ModDownloader.new()
	dl.staging_dir_override = m.incoming_dir()
	var got := {}
	dl.install_hook = func(staged: String, source: Dictionary, vetted: Dictionary = {}) -> Dictionary:
		got.merge({"staged": staged, "vetted": vetted.duplicate()})
		return m.install(staged, source, vetted)
	add_child(dl)
	var seen := {}
	dl.job_finished.connect(func(_k: String, ok: bool, error: String, _r: Dictionary) -> void:
		seen.merge({"ok": ok, "error": error}))
	dl.enqueue("modio-9", "Off", "http://127.0.0.1:%d/dl" % server.port, bundle.size(),
		_md5(bundle), {"modio_id": 9})
	await _until(func() -> bool: return not seen.is_empty())

	var vetted: Dictionary = got.get("vetted", {})
	_ok(not vetted.is_empty(), "offthread/the hook is handed an answer worked out on the worker")
	_ok(vetted.get("manifest") is ModManifest and str(vetted.get("error", "?")).is_empty(),
		"offthread/a whole one: manifest read and the file passed", str(vetted.get("error", "")))
	_eq(str(vetted.get("staged", "")), str(got.get("staged", "")),
		"offthread/naming the download it was asked of")
	_ok(str(vetted.get("path", "")) != str(got.get("staged", "")),
		"offthread/with the bundle already unwrapped to its build")
	_ok(vetted.get("thumbnail_image") is Image or vetted.get("thumbnail") is Texture2D,
		"offthread/and the picture already decoded")
	_ok(bool(seen.get("ok", false)), "offthread/the bundle installs from that answer",
		str(seen.get("error", "")))
	_ok(m.mod("t.off") != null and m.mod("t.off").thumbnail is Texture2D,
		"offthread/with its picture made into a texture on the main thread")

	# A two-argument hook is still called as one, and vets for itself.
	var legacy := {}
	dl.install_hook = func(staged: String, source: Dictionary) -> Dictionary:
		legacy["called"] = true
		return m.install(staged, source)
	seen.clear()
	dl.enqueue("modio-9", "Off", "http://127.0.0.1:%d/dl" % server.port, bundle.size(),
		_md5(bundle), {"modio_id": 9})
	await _until(func() -> bool: return not seen.is_empty())
	_ok(bool(legacy.get("called", false)) and bool(seen.get("ok", false)),
		"offthread/a hook that takes no answer still installs", str(seen.get("error", "")))
	dl.queue_free()
	await get_tree().process_frame
	server.stop()
	m.free()


# ── thumbnail/ ────────────────────────────────────────────────────────────────

func _png(w: int, h: int) -> PackedByteArray:
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	img.fill(Color(0.2, 0.3, 0.5))
	return img.save_png_to_buffer()


func _group_thumbnail() -> void:
	_eq(ModManifest.thumbnail_error(_png(1280, 720)), "", "thumbnail/1280x720 is accepted")
	_eq(ModManifest.thumbnail_error(_png(512, 288)), "", "thumbnail/mod.io's minimum is accepted")
	_ok(not ModManifest.thumbnail_error(PackedByteArray()).is_empty(), "thumbnail/none at all is refused")
	_ok(ModManifest.thumbnail_error(_png(320, 180)).contains("at least"),
		"thumbnail/too small is refused, and says the floor")
	_ok(ModManifest.thumbnail_error(_png(720, 720)).contains("16:9"),
		"thumbnail/a square is refused, and says the shape")
	_ok(ModManifest.thumbnail_error(_png(1024, 768)).contains("16:9"), "thumbnail/4:3 is refused")
	_ok(not ModManifest.thumbnail_error("not a png at all".to_utf8_buffer()).is_empty(),
		"thumbnail/junk bytes are refused")

	# The loader is NOT the packer: a pack with no picture still installs, and one
	# with a picture has it read without mounting.
	var m := _fresh()
	var bare: Dictionary = m.install(_stage(m, "dl-1.zip", _pack("t.bare", "1.0.0")))
	_ok(bool(bare["ok"]), "thumbnail/a pack without one still installs")
	_ok(m.mod("t.bare").thumbnail == null, "thumbnail/and simply has no picture")
	var path: String = m.incoming_dir().path_join("dl-2.zip")
	var z := ZIPPacker.new()
	z.open(path)
	var entries := _pack("t.pic", "1.0.0")
	for member: String in entries:
		z.start_file(member)
		# Bytes as they are, so a bundle can carry packs; anything else as text.
		var value: Variant = entries[member]
		z.write_file(value if value is PackedByteArray else str(value).to_utf8_buffer())
		z.close_file()
	z.start_file("mods/t.pic/thumbnail.png")
	z.write_file(_png(640, 360))
	z.close_file()
	z.close()
	var pic: Dictionary = m.install(path)
	_ok(bool(pic["ok"]), "thumbnail/a pack with one installs", str(pic["error"]))
	var tex: Texture2D = m.mod("t.pic").thumbnail
	_ok(tex != null and tex.get_width() == 640, "thumbnail/its picture is read at install, unmounted")
	m.free()

	# Found at boot, a pack's picture is read only when the Mods page asks for it,
	# on a worker, and let go with the page: every installed mod's held from boot
	# was 679 MB of video memory for the xenu packs (2026-11-29).
	var booted := _fresh(false)
	booted._discover()
	var rec: ModRecord = booted.mod("t.pic")
	_ok(rec != null and rec.thumbnail == null, "thumbnail/found at boot, no picture is made yet")
	var got := {}
	var now: Texture2D = booted.thumbnail_of(rec, func(t: Texture2D) -> void: got["tex"] = t)
	_ok(now == null, "thumbnail/asked for, it is read off this thread: nothing at once")
	await _until(func() -> bool: return got.has("tex"))
	var shown: Texture2D = got.get("tex")
	_ok(shown != null and shown.get_width() == 640 and rec.thumbnail == shown,
		"thumbnail/and handed over once read", str(shown))
	_ok(booted.thumbnail_of(rec, func(_t: Texture2D) -> void: pass) == shown, "thumbnail/asked again, it is there at once")
	booted.release_thumbnails()
	_ok(rec.thumbnail == null, "thumbnail/the page put away, the picture is let go")
	booted.free()


# ── download/ ─────────────────────────────────────────────────────────────────
#
# A real socket on loopback, the real downloader and the real loader vetting
# what arrives. Nothing here knows mod.io: the server is told what to answer.

func _group_download() -> void:
	var good := _zip_bytes(_pack("t.net", "1.0.0"))
	var md5 := _md5(good)

	# The catalogue over HTTP, through the client's own request path.
	var web := ModServer.new()
	var listing := JSON.stringify({"data": [_modio_mod(7, "A", 70), _modio_mod(8, "B", 0)],
		"result_total": 31})
	web.routes = {"/games/14432/mods": {"code": 200, "body": listing.to_utf8_buffer()},
		"/games/14432/mods/7": {"code": 200, "body": JSON.stringify(_modio_mod(7, "A", 71)).to_utf8_buffer()},
		"/games/14432/mods/9": {"code": 429, "body": PackedByteArray(), "headers": ["Retry-After: 12"]}}
	if not web.start():
		_ok(false, "download/a local server can listen")
		return
	var client := ModioClient.new()
	client.base_url = "http://127.0.0.1:%d" % web.port
	_agree(client)
	add_child(client)
	# A Dictionary, mutated: a lambda captures a local by value, so assigning to
	# one inside it changes nothing out here.
	var got := {}
	client.list_mods("", "-date_live", 0, func(ok: bool, mods: Array[Dictionary], total: int, error: String) -> void:
		got.merge({"ok": ok, "mods": mods, "total": total, "error": error}))
	await _until(func() -> bool: return not got.is_empty())
	_ok(bool(got.get("ok", false)), "download/the catalogue is read over http", str(got.get("error", "")))
	_eq((got.get("mods", []) as Array).size(), 2, "download/every mod on the page arrives")
	_eq(int(got.get("total", 0)), 31, "download/the total is the server's, not the page's")
	got.clear()
	client.fetch_mod(7, func(ok: bool, mod: Dictionary, error: String) -> void:
		got.merge({"ok": ok, "mod": mod, "error": error}))
	await _until(func() -> bool: return not got.is_empty())
	_eq(int((got.get("mod", {}) as Dictionary).get("file_id", 0)), 71, "download/one mod is re-read by id")
	got.clear()
	client.fetch_mod(9, func(ok: bool, mod: Dictionary, error: String) -> void:
		got.merge({"ok": ok, "mod": mod, "error": error}))
	await _until(func() -> bool: return not got.is_empty())
	_ok(not bool(got.get("ok", true)) and str(got.get("error", "")).contains("12 s"),
		"download/a rate limit reaches the player with its wait", str(got.get("error", "")))
	# What a mod needs, over HTTP: every one, not the mod itself.
	var plug := _modio_mod(20, "USB-A Plug", 200)
	web.routes["/games/14432/mods/7/dependencies"] = {"code": 200, "body": JSON.stringify(
		{"data": [plug, _modio_mod(7, "A", 71), _modio_mod(21, "Deep", 210)], "result_total": 3}).to_utf8_buffer()}
	web.routes["/games/14432/mods/8/dependencies"] = {"code": 500, "body": PackedByteArray()}
	got.clear()
	client.list_dependencies(7, func(ok: bool, mods: Array[Dictionary], error: String) -> void:
		got.merge({"ok": ok, "mods": mods, "error": error}))
	await _until(func() -> bool: return not got.is_empty())
	_ok(bool(got.get("ok", false)), "download/what a mod needs is read over http", str(got.get("error", "")))
	_eq((got.get("mods", []) as Array).map(func(m: Dictionary) -> int: return int(m["id"])), [20, 21],
		"download/every mod it needs arrives, and never the mod itself")
	_ok(web.log_text().contains("/games/14432/mods/7/dependencies?") and web.log_text().contains("recursive=true"),
		"download/asked for all the way down", web.log_text())
	got.clear()
	client.list_dependencies(8, func(ok: bool, mods: Array[Dictionary], error: String) -> void:
		got.merge({"ok": ok, "mods": mods, "error": error}))
	await _until(func() -> bool: return not got.is_empty())
	_ok(not bool(got.get("ok", true)) and not str(got.get("error", "")).is_empty(),
		"download/and a refusal says so rather than reading as needing nothing")
	client.queue_free()
	web.stop()

	# 1. A redirect to another address, the checksum, and the loader's vetting.
	var m := _fresh()
	var out := await _run_download(m, {
		"/v1/dl/70": {"code": 302, "body": PackedByteArray(), "headers": ["Location: /cdn/signed/pack.zip?sig=abc"]},
		"/cdn/signed/pack.zip": {"code": 200, "body": good},
	}, "/v1/dl/70", good.size(), md5)
	_ok(bool(out["ok"]), "download/a redirected download installs", str(out["error"]))
	_ok(FileAccess.file_exists(_root.path_join("t.net.zip")), "download/the pack is in the mods root")
	_eq(_md5(FileAccess.get_file_as_bytes(_root.path_join("t.net.zip"))), md5,
		"download/and is byte-for-byte what was served")
	_eq(int(m.source("t.net").get("modio_id", 0)), 7, "download/its mod.io id is kept")
	_eq(m.mod("t.net").status, ModRecord.Status.DISABLED, "download/it lands disabled")
	_eq(_listing(m.incoming_dir()), PackedStringArray(), "download/nothing is left in incoming")
	_ok((out["requests"] as String).contains("GET /cdn/signed/pack.zip?sig=abc"),
		"download/the redirect's query string is kept", str(out["requests"]))
	_ok(int(out["progress"]) > 0, "download/progress was reported")
	m.free()

	# 2. A pack the loader refuses. Fetched whole, checksum right, still not installed.
	m = _fresh()
	var escaped := _pack("t.bad", "1.0.0")
	escaped["Scripts/evil.gd"] = "extends Node"
	var bad := _zip_bytes(escaped)
	out = await _run_download(m, {"/dl": {"code": 200, "body": bad}}, "/dl", bad.size(), _md5(bad))
	_ok(not bool(out["ok"]), "download/a pack the loader refuses is not installed")
	_ok(not str(out["error"]).is_empty(), "download/the loader's reason is reported", str(out["error"]))
	_eq(_listing(_root), PackedStringArray(), "download/the mods root is untouched")
	_eq(_listing(m.incoming_dir()), PackedStringArray(), "download/the refused file is deleted")
	m.free()

	# 3. The wrong bytes for the checksum mod.io stated. Three attempts, then no.
	m = _fresh()
	out = await _run_download(m, {"/dl": {"code": 200, "body": good}}, "/dl", good.size(),
		"00000000000000000000000000000000")
	_ok(not bool(out["ok"]), "download/a checksum mismatch is not installed")
	_eq(int(out["retries"]), ModDownloader.MAX_RETRIES - 1, "download/it is retried before giving up")
	_eq(_listing(_root), PackedStringArray(), "download/nothing reaches the mods root")
	m.free()

	# 4. Gone from the server: no retry, and said as that.
	m = _fresh()
	out = await _run_download(m, {}, "/missing", 0, "")
	_ok(not bool(out["ok"]), "download/a 404 fails")
	_eq(int(out["retries"]), 0, "download/a 404 is not retried")
	_ok(str(out["error"]).contains("no longer"), "download/a 404 says the file is gone", str(out["error"]))
	m.free()

	# 5. A partial file from an earlier attempt, and a server that resumes.
	m = _fresh()
	var half := good.size() / 2
	_write_bytes(m.incoming_dir().path_join("modio-7.zip.part"), good.slice(0, half))
	out = await _run_download(m, {"/dl": {"code": 200, "body": good, "ranged": true}},
		"/dl", good.size(), md5)
	_ok(bool(out["ok"]), "download/a partial download is resumed", str(out["error"]))
	_ok((out["requests"] as String).contains("Range: bytes=%d-" % half),
		"download/the resume asks only for the rest", str(out["requests"]))
	_eq(int(out["retries"]), 0, "download/a clean resume is one attempt")
	m.free()

	# 6. The same partial, and a server that ignores Range and sends it all. The
	#    whole body appended to the half is a corrupt file of a plausible length.
	m = _fresh()
	_write_bytes(m.incoming_dir().path_join("modio-7.zip.part"), good.slice(0, half))
	#    No checksum on this leg, so only the status check can catch it.
	out = await _run_download(m, {"/dl": {"code": 200, "body": good}}, "/dl", good.size(), "")
	_ok(bool(out["ok"]), "download/a server that ignores Range still ends in a good file",
		str(out["error"]))
	_eq(int(out["retries"]), 1, "download/by starting again, once")
	_eq(_md5(FileAccess.get_file_as_bytes(_root.path_join("t.net.zip"))), md5,
		"download/the installed file is the whole pack, not half plus all of it")
	m.free()


## Serve `routes`, download `path` through a real ModDownloader into manager
## `m`, and report what happened: {ok, error, retries, progress, requests}.
func _run_download(m: Node, routes: Dictionary, path: String, size: int, md5: String) -> Dictionary:
	var server := ModServer.new()
	server.routes = routes
	if not server.start():
		return {"ok": false, "error": "could not listen", "retries": 0, "progress": 0, "requests": ""}
	var dl := ModDownloader.new()
	dl.staging_dir_override = m.incoming_dir()
	dl.install_hook = Callable(m, "install")
	dl.backoff_ms = 5
	add_child(dl)
	var seen := {"done": false, "ok": false, "error": "", "retries": 0, "progress": 0}
	dl.job_retrying.connect(func(_k: String, _a: int, _n: int, _why: String) -> void:
		seen["retries"] = int(seen["retries"]) + 1)
	dl.job_progress.connect(func(_k: String, received: int, _t: int) -> void:
		seen["progress"] = received)
	dl.job_finished.connect(func(_k: String, ok: bool, error: String, _r: Dictionary) -> void:
		seen["done"] = true
		seen["ok"] = ok
		seen["error"] = error)
	dl.enqueue("modio-7", "Test", "http://127.0.0.1:%d%s" % [server.port, path], size, md5,
		{"modio_id": 7, "file_id": 70})
	await _until(func() -> bool: return bool(seen["done"]), 30.0)
	if not bool(seen["done"]):
		seen["error"] = "the download never finished"
	dl.queue_free()
	await get_tree().process_frame
	server.stop()
	seen["requests"] = server.log_text()
	return seen


## Wait, a frame at a time, for `done` to come true.
func _until(done: Callable, cap_sec: float = 15.0) -> void:
	var deadline := Time.get_ticks_msec() + int(cap_sec * 1000.0)
	while not done.call() and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame


func _zip_bytes(entries: Dictionary) -> PackedByteArray:
	DirAccess.make_dir_recursive_absolute(_dir)
	var tmp := _dir.path_join("fixture.zip")
	_write_zip(tmp, entries)
	var bytes := FileAccess.get_file_as_bytes(tmp)
	DirAccess.remove_absolute(tmp)
	return bytes


func _write_bytes(path: String, bytes: PackedByteArray) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()


func _md5(bytes: PackedByteArray) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	ctx.update(bytes)
	return ctx.finish().hex_encode()


## A loopback HTTP server that answers by path, one request per connection, for
## as many connections as arrive -- a redirect is two, a retry is another.
##
## routes: path (without its query) -> {code, body, headers?, ranged?}. A route
## marked `ranged` honours `Range: bytes=N-` with a 206 of the remainder; one
## that is not sends the whole body whatever was asked, which is the server the
## downloader has to survive. Anything unrouted is a 404.
class ModServer extends RefCounted:

	var port := 0
	var routes: Dictionary = {}
	var _log := PackedStringArray()
	var _server := TCPServer.new()
	var _thread := Thread.new()
	var _stop := false
	var _mutex := Mutex.new()

	func start() -> bool:
		# A random place in a wide range, as kavita_tests' MultiServer: a port counted up to from one start is
		# shared with every suite running beside this one.
		var from := 20000 + randi() % 40000
		for p in range(from, from + 200):
			if _server.listen(p, "127.0.0.1") == OK:
				port = p
				break
		if port == 0:
			return false
		_thread.start(_serve)
		return true

	func stop() -> void:
		_stop = true
		if _thread.is_started():
			_thread.wait_to_finish()
		_server.stop()

	## Every request line and Range header received, in order.
	func log_text() -> String:
		_mutex.lock()
		var text := "\n".join(_log)
		_mutex.unlock()
		return text

	func _serve() -> void:
		while not _stop:
			if not _server.is_connection_available():
				OS.delay_msec(2)
				continue
			_answer(_server.take_connection())

	func _answer(peer: StreamPeerTCP) -> void:
		var raw := PackedByteArray()
		var give_up := Time.get_ticks_msec() + 3000
		while Time.get_ticks_msec() < give_up and not _stop:
			peer.poll()
			if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
				if peer.get_status() != StreamPeerTCP.STATUS_CONNECTING:
					return
				OS.delay_msec(2)
				continue
			var n := peer.get_available_bytes()
			if n > 0:
				raw.append_array(peer.get_data(n)[1])
				if raw.get_string_from_utf8().contains("\r\n\r\n"):
					break
			else:
				OS.delay_msec(2)
		var lines := raw.get_string_from_utf8().split("\r\n")
		if lines.is_empty() or lines[0].is_empty():
			peer.disconnect_from_host()
			return
		var target := lines[0].get_slice(" ", 1)
		var start := 0
		_mutex.lock()
		_log.append(lines[0].get_slice(" HTTP", 0))
		for line: String in lines:
			if line.to_lower().begins_with("range:"):
				_log.append(line)
				start = int(line.get_slice("=", 1).get_slice("-", 0))
		_mutex.unlock()

		var route: Dictionary = routes.get(target.get_slice("?", 0), {})
		var code := int(route.get("code", 404))
		var body: PackedByteArray = route.get("body", PackedByteArray())
		if bool(route.get("ranged", false)) and start > 0:
			code = 206
			body = body.slice(start)
		var head := "HTTP/1.1 %d X\r\nContent-Length: %d\r\nConnection: close\r\n" % [code, body.size()]
		for extra: String in (route.get("headers", []) as Array):
			head += extra + "\r\n"
		peer.put_data((head + "\r\n").to_utf8_buffer())
		if body.size() > 0:
			peer.put_data(body)
		# Held a moment so the client reads the body before the socket closes.
		var linger := Time.get_ticks_msec() + 150
		while Time.get_ticks_msec() < linger and not _stop:
			peer.poll()
			OS.delay_msec(5)
		peer.disconnect_from_host()


# ── fixtures ──────────────────────────────────────────────────────────────────

## A manager over the scratch root. `wipe` starts from an empty root and no
## state; false stands in for the next launch.
func _fresh(wipe: bool = true) -> Node:
	if wipe:
		_remove_tree(_dir)
	DirAccess.make_dir_recursive_absolute(_root)
	var m: Node = MANAGER.new()
	m.mods_root_override = _root
	m.state_path_override = _state
	DirAccess.make_dir_recursive_absolute(m.incoming_dir())
	return m


func _pack(id: String, version: String, platforms: Array = []) -> Dictionary:
	var manifest := {"id": id, "api_version": 1, "version": version, "name": id,
		"entry": "res://mods/%s/m.gd" % id}
	if not platforms.is_empty():
		manifest["platforms"] = platforms
	return {
		"mods/%s/mod.json" % id: JSON.stringify(manifest),
		"mods/%s/m.gd" % id: "extends RetroMod",
	}


func _stage(m: Node, file_name: String, entries: Dictionary) -> String:
	return _write_zip(m.incoming_dir().path_join(file_name), entries)


func _write_zip(path: String, entries: Dictionary) -> String:
	var z := ZIPPacker.new()
	if z.open(path) != OK:
		return path
	for member: String in entries:
		z.start_file(member)
		# Bytes as they are, so a bundle can carry packs; anything else as text.
		var value: Variant = entries[member]
		z.write_file(value if value is PackedByteArray else str(value).to_utf8_buffer())
		z.close_file()
	z.close()
	return path


## File names directly in `path`, sorted.
func _listing(path: String) -> PackedStringArray:
	var out := PackedStringArray()
	var dir := DirAccess.open(path)
	if dir != null:
		out = dir.get_files()
		out.sort()
	return out


func _remove_tree(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	dir.include_hidden = true
	for file_name: String in dir.get_files():
		DirAccess.remove_absolute(path.path_join(file_name))
	for sub: String in dir.get_directories():
		_remove_tree(path.path_join(sub))
	DirAccess.remove_absolute(path)


# ── assertions ────────────────────────────────────────────────────────────────

