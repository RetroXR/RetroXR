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
