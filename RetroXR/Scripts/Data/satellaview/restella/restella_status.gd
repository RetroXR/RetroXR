## ReStellaStatus -- what the player has of what the station asks for.
##
## One word per ROM and one for the BIOS, shown in the Satellaview's BIOS section:
##   VERIFIED  a local (or RomM) file whose hash is the one the station published
##   FOUND     a file that looks like it (same name) but whose hash differs: a different dump or revision
##   MISSING   nothing
## Missing files are described (title, region, revision, hashes) and never located.
##
## An MSU-1 pack (a translation with CD-quality music) is one manifest whose files are the ROM (`role: rom`, the
## programme's identity), the `.msu` data and the `.pcm` tracks (`role: data` / `audio`). Only the ROM is matched by
## hash: the companions are gigabytes, so they are looked for BESIDE the found ROM, by exact name and size, as the
## Go reference client does, and a pack missing some still plays, without its music (`audio_missing`). Snes9x finds
## the tracks as `<rom name>-<n>.pcm`, so a ROM renamed from the pack's name, or zipped, is reported (`renamed`,
## `zipped`) and booted from a linked tree under the pack's names (ReStellaLaunch). A companion's
## hash is never computed here: `companion_memo` holds what the background pass hashed (ReStellaCompanions), so each
## one is Unverified, Verified or Bad (`audio_bad`: never handed to the core).
class_name ReStellaStatus
extends RefCounted

enum State { VERIFIED, FOUND, MISSING }
enum Origin { NONE, LOCAL, ROMM }

## The BS-X BIOS is 1 MiB with this title at the LoROM header (0x7FC0).
const BIOS_SIZE := 0x100000
const BIOS_HEADER_AT := 0x7FC0
const BIOS_TITLE := "Satellaview BS-X"
const BIOS_FILE := "BS-X.bin"

## How many on-air titles the power-on note names before "and N more".
const WARNING_NAMES := 3


static func state_name(s: State) -> String:
	return State.keys()[s].capitalize()


## One programme. `local` is ReStellaLocal.scan's result, `romm` an optional {sha1: rom id} of what the RomM
## server holds (hash-matched), `companion_memo` the MSU-1 companions' hashes computed before (ReStellaCompanions;
## looked up, never computed). Interludes and placeholders need no file and are VERIFIED by definition.
static func check_rom(manifest: Dictionary, local: Dictionary, romm: Dictionary = {},
		companion_memo: Dictionary = {}) -> Dictionary:
	var by_hash: Dictionary = local.get("by_hash", {})
	var by_stem: Dictionary = local.get("by_stem", {})
	var files: Array[Dictionary] = []
	var worst := State.VERIFIED
	var origin := Origin.LOCAL
	for f: Variant in manifest.get("files", []):
		if not f is Dictionary or str((f as Dictionary).get("source", "")) != "user_provided":
			continue
		if is_companion(f as Dictionary):
			continue
		var fd: Dictionary = f
		var sha := str(fd.get("sha256", "")).to_lower()
		var sha1 := str(fd.get("sha1", "")).to_lower()
		var entry := {"name": str(fd.get("name", "")), "sha256": sha, "sha1": sha1, "crc32": str(fd.get("crc32", "")),
			"state": State.MISSING, "origin": Origin.NONE, "path": "", "rom_id": 0}
		if by_hash.has(sha) and _selects(fd) and ReStellaTown.selected_program(
				ReStellaTown.hit_bytes(by_hash[sha]), fd).is_empty():
			pass   # a selector that finds no programme in the dump: missing, as Go resolve.Check (a718561)
		elif by_hash.has(sha):
			entry["state"] = State.VERIFIED
			entry["origin"] = Origin.LOCAL
			entry["path"] = str((by_hash[sha] as Dictionary).get("path", ""))
			entry["member"] = str((by_hash[sha] as Dictionary).get("member", ""))
		elif not sha1.is_empty() and romm.has(sha1):
			entry["state"] = State.VERIFIED
			entry["origin"] = Origin.ROMM
			entry["rom_id"] = int(romm[sha1])
		elif by_stem.has(ReStellaLocal.stem(str(fd.get("name", "")))):
			entry["state"] = State.FOUND
			entry["origin"] = Origin.LOCAL
			entry["path"] = str(by_stem[ReStellaLocal.stem(str(fd.get("name", "")))])
		files.append(entry)
		worst = maxi(worst, int(entry["state"])) as State
		if int(entry["origin"]) == Origin.ROMM:
			origin = Origin.ROMM
	if files.is_empty():
		origin = Origin.NONE
	var out := {"id": str(manifest.get("id", "")), "title": str(manifest.get("title", "")),
		"region": str(manifest.get("region", "")), "revision": str(manifest.get("revision", "")),
		"state": worst, "origin": origin, "files": files, "load_mode": str(manifest.get("load_mode", "")),
		"translation_of": str(manifest.get("translation_of", "")), "companions": [], "audio_missing": [],
		"audio_bad": [], "audio_unverified": 0, "renamed": false, "zipped": false}
	_find_companions(manifest, files, out, companion_memo)
	return out


## True when a manifest file selects one programme of a Memory Pack dump (files[].program_header / program_blocks).
static func _selects(file: Dictionary) -> bool:
	return int(file.get("program_header", 0)) > 0 or int(file.get("program_blocks", 0)) > 0


## An MSU-1 pack's companion (the .msu data, a .pcm track): looked for beside the ROM, never hashed.
static func is_companion(file: Dictionary) -> bool:
	var role := str(file.get("role", ""))
	return role == "data" or role == "audio"


## The pack's companions beside the found ROM, by exact name and size (a size of 0 in the manifest matches any), as
## {"name", "path", "size", "sha256", "state"} (state: ReStellaCompanions.State from `memo`). A Bad one is listed in
## `audio_bad`, not in `companions`. A ROM inside a ZIP has its companions looked for beside the archive (`zipped`:
## ReStellaLaunch boots it from a linked tree under the pack's names); one on the RomM server only, or not found, has
## no folder of its own: every companion is missing.
static func _find_companions(manifest: Dictionary, files: Array[Dictionary], out: Dictionary, memo: Dictionary) -> void:
	var wanted: Array[Dictionary] = []
	var rom_name := ""
	for f: Variant in manifest.get("files", []):
		if not f is Dictionary or str((f as Dictionary).get("source", "")) != "user_provided":
			continue
		var fd: Dictionary = f
		if is_companion(fd):
			wanted.append(fd)
		elif rom_name.is_empty() and (str(fd.get("role", "")) == "rom" or str(fd.get("role", "")).is_empty()):
			rom_name = str(fd.get("name", "")).get_file()
	if wanted.is_empty():
		return
	var dir := ""
	var rom_path := ""
	var member := ""
	if not files.is_empty() and int(files[0]["origin"]) == Origin.LOCAL and int(files[0]["state"]) != State.MISSING:
		rom_path = str(files[0]["path"])
		member = str(files[0].get("member", ""))
		dir = rom_path.get_base_dir()
	var found: Array = out["companions"]
	var missing: Array = out["audio_missing"]
	var bad: Array = out["audio_bad"]
	for fd: Dictionary in wanted:
		var name := str(fd.get("name", "")).get_file()
		var p := dir.path_join(name) if not dir.is_empty() else ""
		var size := int(fd.get("size", 0))
		if p.is_empty() or not FileAccess.file_exists(p) or (size != 0 and FileAccess.get_size(p) != size):
			missing.append(name)
			continue
		var sha := str(fd.get("sha256", "")).to_lower()
		var st := ReStellaCompanions.state_of(memo, p, sha)
		if st == ReStellaCompanions.State.BAD:
			bad.append(name)
			continue
		if st == ReStellaCompanions.State.UNVERIFIED and not sha.is_empty():
			out["audio_unverified"] = int(out["audio_unverified"]) + 1
		found.append({"name": name, "path": p, "size": FileAccess.get_size(p), "sha256": sha, "state": st})
	var good := not found.is_empty() or not bad.is_empty()
	out["zipped"] = good and not member.is_empty()
	out["renamed"] = good and not rom_name.is_empty() and member.is_empty() and rom_path.get_file() != rom_name
	out["rom_name"] = rom_name


## The BIOS in a system folder. `expected_sha256` is optional (the station may pin one); without it the file is
## recognised by what a BS-X BIOS is (1 MiB, the title at 0x7FC0).
static func check_bios(system_dir: String, expected_sha256: String = "") -> Dictionary:
	var path := system_dir.path_join(BIOS_FILE)
	if not FileAccess.file_exists(path):
		return {"name": BIOS_FILE, "state": State.MISSING, "path": "", "why": "not in the system folder"}
	var data := FileAccess.get_file_as_bytes(path)
	var data_n := ReStellaLocal.normalize(data)
	if not expected_sha256.is_empty():
		var ok := ReStellaLocal.digest(data, HashingContext.HASH_SHA256) == expected_sha256.to_lower()
		return {"name": BIOS_FILE, "state": State.VERIFIED if ok else State.FOUND, "path": path,
			"why": "" if ok else "the hash is not the expected one"}
	if data_n.size() != BIOS_SIZE:
		return {"name": BIOS_FILE, "state": State.FOUND, "path": path, "why": "a BS-X BIOS is 1 MiB, this is %d bytes" % data_n.size()}
	var title := data_n.slice(BIOS_HEADER_AT, BIOS_HEADER_AT + BIOS_TITLE.length()).get_string_from_ascii()
	if title != BIOS_TITLE:
		return {"name": BIOS_FILE, "state": State.FOUND, "path": path, "why": "no Satellaview BS-X header"}
	return {"name": BIOS_FILE, "state": State.VERIFIED, "path": path, "why": ""}


## One BS-X shell file against the station's BIOS table (ReStellaBios.table): VERIFIED when its hash is a known dump
## (with its kind and language), FOUND when it is a BS-X but no dump the station knows (a hack, another revision:
## it boots, and says nothing about its language), MISSING when there is no file. {"name", "state", "path", "why",
## "id", "kind", "label", "sha256" (a known dump's)}
static func check_bios_file(path: String, rows: Array[Dictionary]) -> Dictionary:
	var name := path.get_file() if not path.is_empty() else BIOS_FILE
	if path.is_empty() or not FileAccess.file_exists(path):
		return {"name": name, "state": State.MISSING, "path": "", "why": "not in the system folder", "id": "",
			"kind": "", "label": "BS-X"}
	var data := FileAccess.get_file_as_bytes(path)
	var sha := ReStellaLocal.digest(data, HashingContext.HASH_SHA256)
	var row := ReStellaBios.identify_sha256(sha, rows)
	if not row.is_empty():
		var kind := ReStellaBios.kind_of(row)
		return {"name": name, "state": State.VERIFIED, "path": path, "why": "", "id": str(row.get("id", "")),
			"kind": kind, "label": ReStellaBios.cart_label(kind), "sha256": sha}
	var legacy := check_bios(path.get_base_dir()) if name == BIOS_FILE else {}
	var why := "not a dump the station knows"
	if not legacy.is_empty() and int(legacy["state"]) == State.FOUND:
		why = str(legacy["why"])
	elif ReStellaLocal.normalize(data).size() != BIOS_SIZE:
		why = "a BS-X BIOS is 1 MiB, this is %d bytes" % ReStellaLocal.normalize(data).size()
	return {"name": name, "state": State.FOUND, "path": path, "why": why, "id": "", "kind": "", "label": "BS-X"}


## Every programme the schedule asks for. `catalog` is {id: manifest}; ids without a manifest are skipped.
static func check_schedule(content_ids: PackedStringArray, catalog: Dictionary, local: Dictionary,
		romm: Dictionary = {}, companion_memo: Dictionary = {}) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: String in content_ids:
		if not catalog.has(id):
			continue
		var r := check_rom(catalog[id] as Dictionary, local, romm, companion_memo)
		if not (r["files"] as Array).is_empty():
			out.append(r)
	return out


## {"verified": n, "found": n, "missing": n, "total": n}
static func summary(results: Array[Dictionary]) -> Dictionary:
	var out := {"verified": 0, "found": 0, "missing": 0, "total": results.size()}
	for r: Dictionary in results:
		match int(r["state"]):
			State.VERIFIED:
				out["verified"] += 1
			State.FOUND:
				out["found"] += 1
			_:
				out["missing"] += 1
	return out


## The note the power-on shows, about the programmes ON AIR at `now` only (never the whole week: upcoming ones come
## down on demand and have their own Activity rows). Empty when every one on air is here. A FOUND file counts as
## present (the program plays it). A programme only on the player's RomM is silent while `armed` (its download row
## says it); with downloads off it is named too, with the hint to switch them on. `entries` are resolved schedule
## entries (keys `content_id`, `s`, `e`). `romm_configured`: a RomM server is set up (the card has its row).
static func boot_warning(results: Array[Dictionary], entries: Array[Dictionary], now: int, armed: bool,
		romm_configured: bool) -> String:
	var on_air := {}
	for e: Dictionary in entries:
		if int(e.get("s", 0)) <= now and now < int(e.get("e", 0)):
			on_air[str(e.get("content_id", ""))] = true
	var names: PackedStringArray = []
	var on_romm := false
	for r: Dictionary in results:
		if not on_air.has(str(r["id"])) or (int(r["state"]) != State.MISSING and int(r["origin"]) != Origin.ROMM):
			continue
		var only_romm := int(r["origin"]) == Origin.ROMM
		if only_romm and armed:
			continue
		on_romm = on_romm or only_romm
		if not names.has(str(r["title"])):
			names.append(str(r["title"]))
	if names.is_empty():
		return ""
	var shown := names.slice(0, WARNING_NAMES)
	var list := ", ".join(shown)
	if names.size() > shown.size():
		list += " and %d more" % (names.size() - shown.size())
	var text := "Not in your ROMs, so it can't be received now: %s." % list
	if not romm_configured:
		text += " Connect RomM to fetch it from your own server."
	elif on_romm:
		text += " Set RomM to On demand on the Satellaview card to fetch it."
	return text


## The word the BIOS section shows for a state.
static func state_word(s: int) -> String:
	match s:
		State.VERIFIED:
			return "Verified"
		State.FOUND:
			return "Found, not verified"
	return "Missing"


## Programmes listed one by one on the panel before the rest are counted in one line: a 3D page of 190 rows is not
## readable, and the worst states are listed first, so what is cut is the verified tail.
const PANEL_LISTED := 40


## The Satellaview's BIOS section, as [caption, text] rows for ObjectOptionsPanel (options_info). `info`:
## {"tuned": bool, "has_schedule": bool, "offline": bool, "fallback": bool, "week": String, "romm": bool,
##  "error": String}. Pure, so the words are tested (restella_tests `panel/`).
static func panel_rows(bios: Dictionary, results: Array[Dictionary], info: Dictionary) -> Array:
	var rows: Array = []
	var b := int(bios.get("state", State.MISSING))
	var btext := "%s: %s" % [str(bios.get("name", BIOS_FILE)), state_word(b)]
	if b == State.VERIFIED and not str(bios.get("kind", "")).is_empty():
		btext += ", %s" % ReStellaBios.label_of_kind(str(bios["kind"]))
	if b == State.FOUND and not str(bios.get("why", "")).is_empty():
		btext += " (%s)" % str(bios["why"])
	elif b == State.MISSING:
		btext += ". Put your own dump in the core's system folder (OPTIONS > BIOS / Extras)."
	rows.append(["BIOS (required)", btext])
	var english := english_bios_text(bios, info)
	if not english.is_empty():
		rows.append(["English BIOS", english])
	# The BS-X cartridges the player can spawn: one per BIOS language found (ReStellaBios.kinds).
	var carts: Dictionary = info.get("carts", {})
	if not carts.is_empty():
		var names := PackedStringArray()
		for k: String in [ReStellaBios.KIND_JA, ReStellaBios.KIND_EN, ReStellaBios.KIND_EN_DRM_FREE]:
			if carts.has(k):
				names.append("%s (%s)" % [ReStellaBios.label_of_kind(k), str(carts[k]).get_file()])
		rows.append(["BS-X cartridges", ", ".join(names) + ". Each is a cartridge of its own on the Satellaview card."])
	if not str(info.get("variant_name", "")).is_empty():
		rows.append(["Schedule", "%s (%s)" % [str(info["variant_name"]), str(info.get("variant_why", ""))]])

	var sched := ""
	if not bool(info.get("tuned", false)):
		sched = "Not connected: bolt the Satellaview under a Super Famicom to tune in. BS ROMs still play offline."
	elif not bool(info.get("has_schedule", false)):
		sched = "No schedule received yet." if str(info.get("error", "")).is_empty() \
			else "No schedule received yet: %s." % str(info["error"])
	else:
		sched = "Week %s" % str(info.get("week", ""))
		if bool(info.get("fallback", false)):
			sched += ", fallback loop"
		if bool(info.get("offline", false)):
			sched += " (offline: the last schedule received)"
	rows.append(["reStella View", sched])
	if results.is_empty():
		return rows

	var s := summary(results)
	var made := results.filter(func(r: Dictionary) -> bool:
		return not (r.get("patched", {}) as Dictionary).is_empty() and str(r["patched"].get("error", "")).is_empty()).size()
	rows.append(["ROMs for this schedule", "%d: %d verified, %d found but not verified, %d missing%s" % [
		s["total"], s["verified"], s["found"], s["missing"],
		", %d of them made from your Japanese originals with translation patches" % made if made > 0 else ""]])
	var sorted: Array[Dictionary] = results.duplicate()
	sorted.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
		if int(x["state"]) != int(y["state"]):
			return int(x["state"]) > int(y["state"])
		return str(x["title"]).naturalnocasecmp_to(str(y["title"])) < 0)
	for i in mini(sorted.size(), PANEL_LISTED):
		var r: Dictionary = sorted[i]
		var st := int(r["state"])
		var text := state_word(st)
		if st == State.VERIFIED:
			text += ", on your RomM server" if int(r["origin"]) == Origin.ROMM else ", local"
		if st != State.MISSING:
			text += pack_note(r)
		if st == State.MISSING:
			var bits := PackedStringArray()
			for k: String in ["region", "revision"]:
				if not str(r.get(k, "")).is_empty():
					bits.append(("rev " if k == "revision" else "") + str(r[k]))
			if not bits.is_empty():
				text += " (%s)" % ", ".join(bits)
			var pending: Dictionary = r.get("patched", {})
			if not str(pending.get("error", "")).is_empty():
				text += "; can be made from your Japanese original: %s" % str(pending["error"])
		rows.append([str(r["title"]), text])
	if sorted.size() > PANEL_LISTED:
		var rest := summary(sorted.slice(PANEL_LISTED))
		rows.append(["…and %d more" % (sorted.size() - PANEL_LISTED), "%d verified, %d found but not verified, %d missing" % [
			rest["verified"], rest["found"], rest["missing"]]])
	return rows


## The English BIOS row (Go d3d4851 / a738e66): for a Japanese BIOS a fan translation is known for (`info`
## "bios_translation": {sha256: "" | why it cannot be made}, ReStellaFanPatch.prepare_bios), whether the town boots it
## in English (ReStellaBios.translation_on with "bios_translation_setting" and the schedule "variant"), could, or why
## not. "" for any other BIOS, or with the setting off.
static func english_bios_text(bios: Dictionary, info: Dictionary) -> String:
	var known: Dictionary = info.get("bios_translation", {})
	var sha := str(bios.get("sha256", ""))
	if sha.is_empty() or not known.has(sha):
		return ""
	var credit := "LuigiBlood's fan translation"
	if not str(known[sha]).is_empty():
		return "Not ready (%s): your Japanese BS-X boots as it is." % str(known[sha])
	if ReStellaBios.translation_on(str(info.get("bios_translation_setting", ReStellaBios.TRANSLATION_AUTO)),
			str(info.get("variant", ""))):
		return "Your Japanese BS-X boots in English (%s, made on this device from your own BIOS)." % credit
	return "Ready (%s): set English BIOS to On, or follow the World schedule, to boot it in English." % credit


## The panel rows with the Schedule row saying "updating…" while the loaded status was made for another schedule
## setting than the one now chosen (the choice was made while a refresh was under way, or a moment ago): the row never
## names a schedule the card no longer follows. Rows of no Schedule row, or of the same setting, come back unchanged.
static func rows_for_setting(rows: Array, loaded_setting: String, setting: String) -> Array:
	if loaded_setting == setting:
		return rows
	var out: Array = []
	for r: Variant in rows:
		if r is Array and (r as Array).size() >= 2 and str(r[0]) == "Schedule":
			out.append(["Schedule", "updating… (%s)" % ("automatic" if setting == "auto" else ReStellaBios.variant_name({}, setting))])
		else:
			out.append(r)
	return out


## What the panel adds about how a programme plays: a game that runs by itself is a Super Famicom cartridge, standalone
## only, never in the town's directory; any other ready programme is BS data whose files the BS-X town receives
## (the Go client's "Standalone only" / "BS-X files ready"); and an MSU-1 pack's music, when some of it is not beside the ROM or the ROM was
## renamed. "" when there is nothing to say.
static func pack_note(r: Dictionary) -> String:
	var bits := PackedStringArray()
	# Go a028537: a translation made here from the player's Japanese original says so.
	var patched: Dictionary = r.get("patched", {})
	if not patched.is_empty() and str(patched.get("error", "")).is_empty():
		bits.append("made from your Japanese original with the %s patch" % str(patched.get("patch", "")))
	# Go f8189a0: a ready programme says whether the BS-X town receives it or it only plays standalone.
	if str(r.get("load_mode", "")) == "rom":
		bits.append("standalone only: plays as a Super Famicom cartridge, not offered to the BS-X")
	else:
		bits.append("BS-X files ready")
	var missing: Array = r.get("audio_missing", [])
	var bad: Array = r.get("audio_bad", [])
	if not missing.is_empty():
		bits.append("MSU-1 music incomplete: %d file(s) missing next to the ROM (it plays without them)" % missing.size())
	if not bad.is_empty():
		bits.append("MSU-1 music: %d file(s) are not the published ones and are left out" % bad.size())
	if int(r.get("audio_unverified", 0)) > 0:
		bits.append("MSU-1 music being verified")
	if missing.is_empty() and (bool(r.get("renamed", false)) or bool(r.get("zipped", false))):
		bits.append("its MSU-1 music plays from a linked copy named %s" % str(r.get("rom_name", "")))
	return "" if bits.is_empty() else "; " + "; ".join(bits)


## What the player still has to fetch: missing files that RomM can serve are DOWNLOADS (on demand), the rest are
## described for the player to provide. {"romm": [rom ids], "describe": [file dicts + the programme's title/region/revision]}
static func plan(results: Array[Dictionary]) -> Dictionary:
	var romm: Array[int] = []
	var describe: Array[Dictionary] = []
	for r: Dictionary in results:
		for f: Dictionary in r["files"]:
			if int(f["state"]) == State.VERIFIED and int(f["origin"]) == Origin.ROMM:
				if not romm.has(int(f["rom_id"])):
					romm.append(int(f["rom_id"]))
			elif int(f["state"]) == State.MISSING:
				var d: Dictionary = (f as Dictionary).duplicate()
				d["title"] = r["title"]
				d["region"] = r["region"]
				d["revision"] = r["revision"]
				describe.append(d)
	return {"romm": romm, "describe": describe}
