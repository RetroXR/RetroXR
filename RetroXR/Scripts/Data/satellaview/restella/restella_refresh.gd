## ReStellaRefresh -- everything the reStella client does off the main thread, as one function over plain data.
##
## The service (ReStellaService) gathers the paths it needs on the main thread (the data root, the core's system
## folder, the RomM index files), hands them here with a `fetch` Callable and runs this on a worker; the result comes
## back as a dictionary and the service only applies it. Three steps, each asked for separately:
##
##   sync      ReStellaSync.run: the HTTPS refresh of the cache. Only ever asked for while a Satellaview is tuned.
##   status    the cache read back (offline is the normal case), the schedule resolved for `now`, the player's files
##             hashed (with a memo), the RomM index matched by hash, the BIOS checked, and the on-demand downloads due.
##   pamphlet  the programme guide EPUB rewritten from the same schedule.
##
## restella_tests `refresh/` runs it against a fake station and temp folders, so the whole pipeline is tested without
## a network, a scene tree or the player's data.
class_name ReStellaRefresh
extends RefCounted


## `p` keys: dir, now, bias (minutes east of UTC), sync, status, pamphlet (bools), force (bool), tuned (bool),
## armed (bool: on-demand RomM downloads), rom_dirs (PackedStringArray), system_dir, romm_files ([[path, systemid]]),
## memo_path, pamphlet_path, horizon (seconds), shells (PackedStringArray: the BS-X shells in the cartridges of the
## tuned consoles, first wins), setting ("auto" / "world" / "jp"), language (the player's, "ja", "en"...),
## cover_png (the guide's cover, PackedByteArray), game_dirs (the snes ROM folders: games that run by themselves are
## looked for there by name), companion_memo_path (the MSU-1 companions' hash memo, ReStellaCompanions), verify (bool:
## hash the schedule's packs' companions still Unverified, streamed, then check again -- the slow pass the service asks
## for after a status reports some pending; never the console's ROM library), abort (a one-element Array, set on quit).
## on_synced (optional Callable(report), called on this thread as soon as the fetch is over, before the status),
## bios_translation (the English BIOS setting, ReStellaBios.TRANSLATION_SETTINGS), patch_dir / made_dir
## (ReStellaFanPatch's folders: fetched patches, translations made from the player's files), patches (bool: a status
## alone may fetch translation patches too, while tuned: after RomM brought an original).
## The status's `due` / `due_packs` are what airs within `horizon`; `due_now` / `packs_now` (pack ids) only what is on
## air at `now`, what a power-on waits for.
## Returns {"sync": report|{}, "status": {...}|{}, "pamphlet": {"ok", "path"}|{}, "variant": String}.
static func run(p: Dictionary, fetch: Callable) -> Dictionary:
	var out := {"sync": {}, "status": {}, "pamphlet": {}, "variant": ""}
	var dir := str(p.get("dir", ReStellaCache.default_dir()))
	var now := int(p.get("now", 0))
	# Which schedule: decided before the fetch, from the BIOS the tuned BS-X runs (a hash in the station's table).
	var table := ReStellaBios.table(ReStellaCache.load_doc(dir, ReStellaCache.STATION))
	var bios := _bios_in_use(p, table)
	var choice := ReStellaBios.variant_for(str(p.get("setting", "auto")), str(p.get("language", "")),
		ReStellaBios.boot_language(bios, str(p.get("bios_translation", ReStellaBios.TRANSLATION_AUTO))))
	if bool(p.get("sync", false)) and bool(p.get("tuned", false)):
		out["sync"] = ReStellaSync.run(dir, now, fetch, bool(p.get("force", false)), str(choice[0]))
		var synced: Variant = p.get("on_synced")
		if synced is Callable and (synced as Callable).is_valid():
			(synced as Callable).call(out["sync"])
	if not bool(p.get("status", false)) and not bool(p.get("pamphlet", false)):
		return out

	var b := ReStellaCache.bundle(dir, now, str(choice[0]))
	out["variant"] = b["variant"]
	var resolved := ReStellaSchedule.resolve(now, b["weeks"], b["fallback"])
	var entries: Array[Dictionary] = resolved["entries"]
	var sync_rep: Dictionary = out["sync"]
	var info := {"fallback": bool(resolved["fallback"]) and bool(b["has_schedule"]),
		"offline": bool(sync_rep.get("offline", false)) or not bool(p.get("tuned", false)),
		"no_schedule": not bool(b["has_schedule"]), "has_schedule": bool(b["has_schedule"]),
		"tuned": bool(p.get("tuned", false)), "week": ReStellaSchedule.iso_week_id(now),
		"error": str(sync_rep.get("error", "")), "variant": str(b["variant"]), "setting": str(p.get("setting", "auto")),
		"variant_name": ReStellaBios.variant_name(b["index"], str(b["variant"])) if not str(b["variant"]).is_empty() else "",
		"variant_why": ReStellaBios.reason_words(str(choice[1]), str(bios.get("kind", ""))),
		"translations": translations(b["catalog"])}

	if bool(p.get("status", false)):
		# The translation patches come down on a tuned refresh, or after a RomM download brought an original
		# (`patches`, asked by the service only while tuned: the satellite module gates this too).
		var fetching := bool(p.get("sync", false)) or bool(p.get("patches", false))
		var net := fetch if fetching and bool(p.get("tuned", false)) else Callable()
		out["status"] = _status(p, b, entries, info, bios, table, net)
	if bool(p.get("pamphlet", false)):
		var path := str(p.get("pamphlet_path", ReStellaPamphlet.default_path()))
		out["pamphlet"] = {"path": path,
			"ok": ReStellaPamphlet.refresh(b["station"], entries, now, int(p.get("bias", 0)), info, path,
				PackedByteArray(p.get("cover_png", PackedByteArray())))}
	return out


## The BS-X shell the schedule is chosen by: the first of the tuned cartridges' shells that is a file, else the
## core's BS-X.bin (what snes9x runs for a cartridge with no shell of its own).
static func _bios_in_use(p: Dictionary, table: Array[Dictionary]) -> Dictionary:
	for path: String in PackedStringArray(p.get("shells", PackedStringArray())):
		if not path.is_empty() and FileAccess.file_exists(path):
			return ReStellaStatus.check_bios_file(path, table)
	var system_dir := str(p.get("system_dir", ""))
	return ReStellaStatus.check_bios_file(system_dir.path_join(ReStellaStatus.BIOS_FILE) if not system_dir.is_empty() else "",
		table)


## The games that run by themselves (`load_mode` rom / rom_patched: a translation, an MSU-1 pack) the schedule names,
## as the paths their ROM would have in the console's own ROM folders (`game_dirs`, the snes folder): looked up by
## the name the pack gives, never by hashing the folder. Also `<dir>/<programme id>/<name>`, where a pack fetched from
## RomM is kept (ReStellaPack, its companions beside it).
static func named_files(catalog: Dictionary, ids: PackedStringArray, game_dirs: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	for id: String in ids:
		var m: Dictionary = catalog.get(id, {})
		if not ["rom", "rom_patched"].has(str(m.get("load_mode", ""))):
			continue
		for f: Variant in m.get("files", []):
			if f is Dictionary and str((f as Dictionary).get("role", "")) == "rom":
				var name := ReStellaPack.safe_name(str((f as Dictionary).get("name", "")))
				for d: String in game_dirs:
					for path: String in [d.path_join(name), d.path_join(ReStellaPack.safe_name(id)).path_join(name)]:
						if not out.has(path):
							out.append(path)
	return out


## The programmes that are a translation of another ({id: true}): the guide marks them.
static func translations(catalog: Dictionary) -> Dictionary:
	var out := {}
	for id: Variant in catalog.keys():
		var m: Variant = catalog[id]
		if m is Dictionary and not str((m as Dictionary).get("translation_of", "")).is_empty():
			out[str(id)] = true
	return out


## `net` is the fetch of a tuned refresh (patches are downloaded only then), an invalid Callable otherwise.
static func _status(p: Dictionary, b: Dictionary, entries: Array[Dictionary], info: Dictionary, bios: Dictionary,
		table: Array[Dictionary], net: Callable = Callable()) -> Dictionary:
	var now := int(p.get("now", 0))
	var ids := ReStellaSchedule.content_ids(entries)
	var memo_path := str(p.get("memo_path", ""))
	var memo: Dictionary = {}
	if not memo_path.is_empty() and FileAccess.file_exists(memo_path):
		var m: Variant = JSON.parse_string(FileAccess.get_file_as_string(memo_path))
		memo = m if m is Dictionary else {}
	var rom_dirs := PackedStringArray(p.get("rom_dirs", PackedStringArray()))
	var patch_dir := str(p.get("patch_dir", ReStellaFanPatch.default_patch_dir()))
	var made_dir := str(p.get("made_dir", ReStellaFanPatch.default_made_dir()))
	# The translations made from the player's own dumps are scanned like a ROM folder of theirs.
	var local := ReStellaLocal.scan(rom_dirs + PackedStringArray([made_dir]), memo,
		named_files(b["catalog"], ids, PackedStringArray(p.get("game_dirs", PackedStringArray()))))
	if not memo_path.is_empty():
		AtomicFile.write_text(memo_path, JSON.stringify(memo), "")
	var made := ReStellaFanPatch.prepare_programmes(ids, b["catalog"], local, patch_dir, made_dir, net)
	# A standalone translation goes to the satellaview folder, where RomM files it (place_dir; the snes folder before).
	ReStellaFanPatch.place_standalone(ids, b["catalog"], local, made_dir,
		PackedStringArray([str(p.get("place_dir", ""))]))

	var rows: Array = []
	for pair: Variant in p.get("romm_files", []):
		if pair is Array and (pair as Array).size() == 2:
			rows.append_array(ReStellaRomm.read_index_file(str(pair[0]), str(pair[1])))
	var idx := ReStellaRomm.index_rows(rows)
	var romm_map := ReStellaRomm.match_map(b["catalog"], ids, idx)
	var cmemo_path := str(p.get("companion_memo_path", ""))
	var cmemo := ReStellaCompanions.load_memo(cmemo_path)
	var results := ReStellaStatus.check_schedule(ids, b["catalog"], local, romm_map, cmemo)
	# Go's VerifyCompanions, on this worker: hash what is pending, then check again for the new states.
	if bool(p.get("verify", false)) and ReStellaCompanions.verify(results, cmemo, p.get("abort", [])) > 0:
		if not cmemo_path.is_empty():
			DirAccess.make_dir_recursive_absolute(cmemo_path.get_base_dir())
			AtomicFile.write_text(cmemo_path, JSON.stringify(cmemo), "")
		results = ReStellaStatus.check_schedule(ids, b["catalog"], local, romm_map, cmemo)
	for r: Dictionary in results:
		if made.has(str(r["id"])):
			r["patched"] = made[str(r["id"])]

	# Every BS-X shell the player has, in the core's system folder and the satellaview folder: one cartridge per kind.
	var shell_dirs := PackedStringArray()
	var system_dir := str(p.get("system_dir", ""))
	if not system_dir.is_empty():
		shell_dirs.append(system_dir)
	shell_dirs.append_array(rom_dirs)
	var found := ReStellaBios.scan(shell_dirs, table)
	var carts := ReStellaBios.kinds(found)
	info["carts"] = carts
	# What a BS-X cartridge with no shell of its own runs: the core's BS-X.bin.
	var cart_default := ""
	for f: Dictionary in found:
		if str(f["path"]).get_file() == ReStellaStatus.BIOS_FILE and str(f["path"]).get_base_dir() == system_dir:
			cart_default = str(f["kind"])
	# The English BIOS (Go biospatch.Translate): for every Japanese dump a fan translation is known for, the patch is
	# fetched (tuned) and the translation built and cached here, so a power-on only reads it. Not when it is off.
	var sources := {}
	if str(p.get("bios_translation", ReStellaBios.TRANSLATION_AUTO)) != "off":
		for f: Dictionary in found:
			sources[str(f["sha256"])] = str(f["path"])
		if not str(bios.get("sha256", "")).is_empty():
			sources[str(bios["sha256"])] = str(bios["path"])
	info["bios_translation"] = ReStellaFanPatch.prepare_bios(sources, patch_dir, made_dir, net)
	info["bios_translation_setting"] = str(p.get("bios_translation", ReStellaBios.TRANSLATION_AUTO))
	var bios_sha1 := ""
	if int(bios["state"]) != ReStellaStatus.State.MISSING:
		bios_sha1 = ReStellaLocal.digest(FileAccess.get_file_as_bytes(str(bios["path"])), HashingContext.HASH_SHA1)

	var horizon := int(p.get("horizon", ReStellaRomm.HORIZON))
	var armed := bool(p.get("armed", false))
	var due := ReStellaRomm.due_downloads(results, entries, now, horizon, armed)
	var due_now := ReStellaRomm.due_downloads(results, entries, now, 0, armed)
	# A translation missing whose original RomM holds: the original comes down, the next status makes it.
	for rid: int in ReStellaRomm.due_originals(results, entries, now, horizon, armed, b["catalog"], local, idx):
		if not due.has(rid):
			due.append(rid)
	for rid: int in ReStellaRomm.due_originals(results, entries, now, 0, armed, b["catalog"], local, idx):
		if not due_now.has(rid):
			due_now.append(rid)
	var packs := ReStellaRomm.due_packs(results, entries, now, horizon, armed, b["catalog"], romm_map)
	var packs_now: Array = ReStellaRomm.due_packs(results, entries, now, 0, armed, b["catalog"], romm_map).map(
		func(pk: Dictionary) -> String: return str(pk["id"]))
	for pk: Dictionary in packs:
		due.erase(int(pk["rom_id"]))
		due_now.erase(int(pk["rom_id"]))
	var due_rows := {}
	# A pack RomM lists no files for is fetched as a plain ROM after all: its catalog row, ready for the downloader.
	var pack_rows := {}
	for pk: Dictionary in packs:
		pack_rows[int(pk["rom_id"])] = ReStellaRomm.row_by_id(idx, int(pk["rom_id"]))
	for rid: int in due:
		due_rows[rid] = ReStellaRomm.row_by_id(idx, rid)
	var expect_ids: Array = due.duplicate()
	expect_ids.append_array(pack_rows.keys())
	var due_expect := ReStellaRomm.expected_files(idx, expect_ids, b["catalog"])
	return {"bios": bios, "results": results, "summary": ReStellaStatus.summary(results),
		"warning": ReStellaStatus.boot_warning(results, entries, now, armed, bool(p.get("romm_configured", false))),
		"info": info,
		"rows": ReStellaStatus.panel_rows(bios, results, info), "romm_count": ReStellaRomm.romm_count(results),
		"bsx_rom_id": ReStellaRomm.bsx_rom_id(idx, bios_sha1), "due": due, "due_now": due_now, "due_rows": due_rows,
		"due_expect": due_expect,
		"due_packs": packs, "packs_now": packs_now, "pack_rows": pack_rows,
		"shells": found, "carts": carts, "cart_default": cart_default,
		"companions_pending": ReStellaCompanions.pending(results), "verified_pass": bool(p.get("verify", false))}
