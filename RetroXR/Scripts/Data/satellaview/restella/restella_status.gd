## ReStellaStatus -- what the player has of what the station asks for.
##
## One word per ROM and one for the BIOS, shown in the Satellaview's BIOS section:
##   VERIFIED  a local (or RomM) file whose hash is the one the station published
##   FOUND     a file that looks like it (same name) but whose hash differs: a different dump or revision
##   MISSING   nothing
## Missing files are described (title, region, revision, hashes) and never located.
class_name ReStellaStatus
extends RefCounted

enum State { VERIFIED, FOUND, MISSING }
enum Origin { NONE, LOCAL, ROMM }

## The BS-X BIOS is 1 MiB with this title at the LoROM header (0x7FC0).
const BIOS_SIZE := 0x100000
const BIOS_HEADER_AT := 0x7FC0
const BIOS_TITLE := "Satellaview BS-X"
const BIOS_FILE := "BS-X.bin"

const WARNING_TEXT := "Some ROMs required for this schedule are missing. The program will still start, but some content may be unavailable."


static func state_name(s: State) -> String:
	return State.keys()[s].capitalize()


## One programme. `local` is ReStellaLocal.scan's result, `romm` an optional {sha1: rom id} of what the RomM
## server holds (hash-matched). Interludes and placeholders need no file and are VERIFIED by definition.
static func check_rom(manifest: Dictionary, local: Dictionary, romm: Dictionary = {}) -> Dictionary:
	var by_hash: Dictionary = local.get("by_hash", {})
	var by_stem: Dictionary = local.get("by_stem", {})
	var files: Array[Dictionary] = []
	var worst := State.VERIFIED
	var origin := Origin.LOCAL
	for f: Variant in manifest.get("files", []):
		if not f is Dictionary or str((f as Dictionary).get("source", "")) != "user_provided":
			continue
		var fd: Dictionary = f
		var sha := str(fd.get("sha256", "")).to_lower()
		var sha1 := str(fd.get("sha1", "")).to_lower()
		var entry := {"name": str(fd.get("name", "")), "sha256": sha, "sha1": sha1, "crc32": str(fd.get("crc32", "")),
			"state": State.MISSING, "origin": Origin.NONE, "path": "", "rom_id": 0}
		if by_hash.has(sha):
			entry["state"] = State.VERIFIED
			entry["origin"] = Origin.LOCAL
			entry["path"] = str((by_hash[sha] as Dictionary).get("path", ""))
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
	return {"id": str(manifest.get("id", "")), "title": str(manifest.get("title", "")),
		"region": str(manifest.get("region", "")), "revision": str(manifest.get("revision", "")),
		"state": worst, "origin": origin, "files": files}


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
## "id", "kind", "label"}
static func check_bios_file(path: String, rows: Array[Dictionary]) -> Dictionary:
	var name := path.get_file() if not path.is_empty() else BIOS_FILE
	if path.is_empty() or not FileAccess.file_exists(path):
		return {"name": name, "state": State.MISSING, "path": "", "why": "not in the system folder", "id": "",
			"kind": "", "label": "BS-X"}
	var data := FileAccess.get_file_as_bytes(path)
	var row := ReStellaBios.identify(data, rows)
	if not row.is_empty():
		var kind := ReStellaBios.kind_of(row)
		return {"name": name, "state": State.VERIFIED, "path": path, "why": "", "id": str(row.get("id", "")),
			"kind": kind, "label": ReStellaBios.cart_label(kind)}
	var legacy := check_bios(path.get_base_dir()) if name == BIOS_FILE else {}
	var why := "not a dump the station knows"
	if not legacy.is_empty() and int(legacy["state"]) == State.FOUND:
		why = str(legacy["why"])
	elif ReStellaLocal.normalize(data).size() != BIOS_SIZE:
		why = "a BS-X BIOS is 1 MiB, this is %d bytes" % ReStellaLocal.normalize(data).size()
	return {"name": name, "state": State.FOUND, "path": path, "why": why, "id": "", "kind": "", "label": "BS-X"}


## Every programme the schedule asks for. `catalog` is {id: manifest}; ids without a manifest are skipped.
static func check_schedule(content_ids: PackedStringArray, catalog: Dictionary, local: Dictionary,
		romm: Dictionary = {}) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: String in content_ids:
		if not catalog.has(id):
			continue
		var r := check_rom(catalog[id] as Dictionary, local, romm)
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


## The one line the boot shows when programmes are missing, with no list. Empty when nothing is. A FOUND file
## counts as present: the program starts and plays it.
static func boot_warning(results: Array[Dictionary]) -> String:
	for r: Dictionary in results:
		if int(r["state"]) == State.MISSING and int(r["origin"]) != Origin.ROMM:
			return WARNING_TEXT
	return ""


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
	rows.append(["ROMs for this schedule", "%d: %d verified, %d found but not verified, %d missing" % [
		s["total"], s["verified"], s["found"], s["missing"]]])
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
		elif st == State.MISSING:
			var bits := PackedStringArray()
			for k: String in ["region", "revision"]:
				if not str(r.get(k, "")).is_empty():
					bits.append(("rev " if k == "revision" else "") + str(r[k]))
			if not bits.is_empty():
				text += " (%s)" % ", ".join(bits)
		rows.append([str(r["title"]), text])
	if sorted.size() > PANEL_LISTED:
		var rest := summary(sorted.slice(PANEL_LISTED))
		rows.append(["…and %d more" % (sorted.size() - PANEL_LISTED), "%d verified, %d found but not verified, %d missing" % [
			rest["verified"], rest["found"], rest["missing"]]])
	return rows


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
