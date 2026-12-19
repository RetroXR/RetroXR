## ReStellaRomm -- the station's programmes and the BS-X saves, matched against the player's own RomM server.
##
## Nothing here talks to RomM. The server's library is already on disk: RommCatalog syncs each platform into a
## JSON-lines index whose slim rows carry `sha1_hash` and `crc_hash`, so a programme is matched by HASH against those
## rows (protocol rule 7: nothing about the player's files is sent anywhere, the reStella station least of all).
## A match is an on-demand download through the existing RommDownloader; this file only decides which ids are wanted,
## and when. restella_tests `romm/` drives it with rows it builds itself.
##
## The same rows answer the save question: a BS-X memory pack the player minted has no RomM entry of its own, so its
## battery save and the pack itself are filed under the RomM entry of the BS-X cartridge (the ROM whose dump is
## BS-X.bin), matched by that file's SHA-1. See docs/dev/restella.md "Saves".
class_name ReStellaRomm
extends RefCounted

## The RomM platforms a Satellaview programme can be filed under: its own, and the Super Famicom's (No-Intro keeps
## some BS titles there, and the BS-X cartridge itself is often in the SNES set).
const SYSTEMIDS: PackedStringArray = ["satellaview", "snes"]
## How far ahead a programme is fetched on demand: what is on air now, and what starts within this window.
const HORIZON := 2 * 3600
## The RomM save slots the BS-X keeps under its cartridge's entry.
const SLOT_SRAM := "BS-X SRAM"
const SLOT_PACK_PREFIX := "BS-X Memory Pack "


## {"sha1": {sha1: row}, "crc": {"crc32|size": row}} over RommCatalog slim rows (each tagged with its systemid by the
## caller as `_systemid`). Lowercase hex; rows with no id are skipped.
static func index_rows(rows: Array) -> Dictionary:
	var by_sha1 := {}
	var by_crc := {}
	for r: Variant in rows:
		if not r is Dictionary or int((r as Dictionary).get("id", 0)) <= 0:
			continue
		var row: Dictionary = r
		var sha1 := str(row.get("sha1_hash", "")).to_lower()
		if not sha1.is_empty() and not by_sha1.has(sha1):
			by_sha1[sha1] = row
		var crc := str(row.get("crc_hash", "")).to_lower()
		if not crc.is_empty():
			var key := "%s|%d" % [crc, int(row.get("fs_size_bytes", 0))]
			if not by_crc.has(key):
				by_crc[key] = row
	return {"sha1": by_sha1, "crc": by_crc}


## The RomM row holding one manifest file, by SHA-1, else by CRC32 and size. {} when the server has none.
static func row_for_file(idx: Dictionary, file: Dictionary) -> Dictionary:
	var sha1 := str(file.get("sha1", "")).to_lower()
	var by_sha1: Dictionary = idx.get("sha1", {})
	if not sha1.is_empty() and by_sha1.has(sha1):
		return by_sha1[sha1]
	var crc := str(file.get("crc32", "")).to_lower()
	var by_crc: Dictionary = idx.get("crc", {})
	var key := "%s|%d" % [crc, int(file.get("size", 0))]
	if not crc.is_empty() and int(file.get("size", 0)) > 0 and by_crc.has(key):
		return by_crc[key]
	return {}


## The {manifest sha1: rom id} map ReStellaStatus.check_rom takes, for the programmes in `ids`.
static func match_map(catalog: Dictionary, ids: PackedStringArray, idx: Dictionary) -> Dictionary:
	var out := {}
	for id: String in ids:
		var m: Dictionary = catalog.get(id, {})
		for f: Variant in m.get("files", []):
			if not f is Dictionary:
				continue
			var row := row_for_file(idx, f as Dictionary)
			var sha1 := str((f as Dictionary).get("sha1", "")).to_lower()
			if not row.is_empty() and not sha1.is_empty():
				out[sha1] = int(row["id"])
	return out


## The RomM row of a rom id, from the index, or {}.
static func row_by_id(idx: Dictionary, rom_id: int) -> Dictionary:
	for row: Dictionary in (idx.get("sha1", {}) as Dictionary).values():
		if int(row.get("id", 0)) == rom_id:
			return row
	for row: Dictionary in (idx.get("crc", {}) as Dictionary).values():
		if int(row.get("id", 0)) == rom_id:
			return row
	return {}


## The RomM ids to download NOW: files only RomM has (state VERIFIED, origin ROMM) of the programmes on air at `now`
## or starting within `horizon`, in air order, each once. Nothing at all unless `armed` (the player pressed the
## panel's Download all): on demand means a programme is fetched shortly before it airs, never the whole catalogue.
static func due_downloads(results: Array[Dictionary], entries: Array[Dictionary], now: int, horizon: int,
		armed: bool) -> Array[int]:
	var out: Array[int] = []
	if not armed:
		return out
	var by_id := {}
	for r: Dictionary in results:
		by_id[str(r.get("id", ""))] = r
	for e: Dictionary in entries:
		if int(e["e"]) <= now or int(e["s"]) > now + horizon:
			continue
		var r: Dictionary = by_id.get(str(e.get("content_id", "")), {})
		for f: Dictionary in r.get("files", []):
			if int(f.get("state", -1)) == ReStellaStatus.State.VERIFIED \
					and int(f.get("origin", -1)) == ReStellaStatus.Origin.ROMM:
				var rid := int(f.get("rom_id", 0))
				if rid > 0 and not out.has(rid):
					out.append(rid)
	return out


## How many of the schedule's programmes RomM can supply (for the panel's Download all row).
static func romm_count(results: Array[Dictionary]) -> int:
	var n := 0
	for r: Dictionary in results:
		if int(r.get("origin", -1)) == ReStellaStatus.Origin.ROMM:
			n += 1
	return n


## The RomM id of the BS-X cartridge: the row whose SHA-1 is the BIOS file's. 0 when the server has none.
static func bsx_rom_id(idx: Dictionary, bios_sha1: String) -> int:
	if bios_sha1.is_empty():
		return 0
	var row: Dictionary = (idx.get("sha1", {}) as Dictionary).get(bios_sha1.to_lower(), {})
	return int(row.get("id", 0))


## Who owns a save on RomM. A medium with an id of its own (a programme RomM served, a BS game in the library) keeps
## it; a memory pack with none -- one the player minted, or a programme dump RomM does not hold -- is filed under
## the BS-X cartridge's entry. 0 means it is not synced.
static func save_owner(own_rom_id: int, media_path: String, bsx_id: int) -> int:
	if own_rom_id > 0:
		return own_rom_id
	if BsxPack.is_pack_path(media_path) and bsx_id > 0:
		return bsx_id
	return 0


## The RomM save slot of a memory pack: one per pack, named by its file, so several packs never share a slot.
static func pack_slot(pack_path: String) -> String:
	return SLOT_PACK_PREFIX + pack_path.get_file().get_basename()


## The BS-X saves a finished run leaves to back up under the cartridge's entry: its battery (the BS-X SRAM, one per
## unit) and the pack that was in it, which the shell writes downloads into. [{path, slot, ext, rom_id}]
static func bsx_save_jobs(sram_path: String, pack_path: String, bsx_id: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if bsx_id <= 0:
		return out
	if not sram_path.is_empty():
		out.append({"path": sram_path, "slot": SLOT_SRAM, "ext": "srm", "rom_id": bsx_id})
	if BsxPack.is_pack_path(pack_path):
		out.append({"path": pack_path, "slot": pack_slot(pack_path), "ext": "bs", "rom_id": bsx_id})
	return out


## Slim rows read straight from a RommCatalog index file (`index.jsonl`, one JSON object per line), for a worker
## thread: RommCatalog's own reader resolves the path through the data root, which is the main thread's to ask.
static func read_index_file(path: String, systemid: String) -> Array:
	var out: Array = []
	if not FileAccess.file_exists(path):
		return out
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return out
	while not f.eof_reached():
		var line := f.get_line().strip_edges()
		if line.is_empty():
			continue
		var row: Variant = JSON.parse_string(line)
		if row is Dictionary:
			(row as Dictionary)["_systemid"] = systemid
			out.append(row)
	f.close()
	return out
