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
## The RomM save slot of each memory pack is this + the pack's file name.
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
			# An MSU-1 pack's companions are not matched (RomM holds the ROM; the tracks are beside it locally).
			if not f is Dictionary or ReStellaStatus.is_companion(f as Dictionary):
				continue
			var row := row_for_file(idx, f as Dictionary)
			var sha1 := str((f as Dictionary).get("sha1", "")).to_lower()
			if not row.is_empty() and not sha1.is_empty():
				out[sha1] = int(row["id"])
	return out


## What a RomM download must turn out to be: {rom id: {"title", "sha256": [..]}} for each id in `ids`, from the
## catalog manifests whose ROM file is the one that row was matched by (same SHA-1, else CRC32 + size, as
## row_for_file). The server's NAME is never trusted (a RomM entry can carry another title than its file: rom 16465
## "Sutte Hakkun - 98 Fuyu Event Version" holds the plain Event Version), and the file is kept as a programme only if
## its content hash is one of these (download_matches). An id no manifest names gets no entry (nothing to check).
static func expected_files(idx: Dictionary, ids: Array, catalog: Dictionary) -> Dictionary:
	var out := {}
	for v: Variant in ids:
		var rid := int(v)
		var row := row_by_id(idx, rid)
		if row.is_empty():
			continue
		var sha1 := str(row.get("sha1_hash", "")).to_lower()
		var crc := "%s|%d" % [str(row.get("crc_hash", "")).to_lower(), int(row.get("fs_size_bytes", 0))]
		var titles: PackedStringArray = []
		var hashes: PackedStringArray = []
		for m: Variant in catalog.values():
			if not m is Dictionary:
				continue
			for f: Variant in (m as Dictionary).get("files", []):
				if not f is Dictionary or ReStellaStatus.is_companion(f as Dictionary):
					continue
				var fd: Dictionary = f
				var same := (not sha1.is_empty() and str(fd.get("sha1", "")).to_lower() == sha1) or (sha1.is_empty()
					and "%s|%d" % [str(fd.get("crc32", "")).to_lower(), int(fd.get("size", 0))] == crc)
				if same and not str(fd.get("sha256", "")).is_empty():
					hashes.append(str(fd["sha256"]).to_lower())
					titles.append(str((m as Dictionary).get("title", "")))
		if not hashes.is_empty():
			out[rid] = {"title": titles[0], "sha256": hashes}
	return out


## True when the downloaded file (a ROM, or a ZIP holding one) has one of `sha256s` as its content hash
## (ReStellaLocal's identity: copier header stripped, ZIP members read). An empty list accepts anything.
static func download_matches(path: String, sha256s: PackedStringArray) -> bool:
	if sha256s.is_empty():
		return true
	var hits: Dictionary = ReStellaLocal.scan(PackedStringArray(), null, PackedStringArray([path]))["by_hash"]
	for sha: String in sha256s:
		if hits.has(sha.to_lower()):
			return true
	return false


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
## panel's On demand, the default): on demand means a programme is fetched shortly before it airs, never the whole catalogue.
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


## The MSU-1 packs to fetch NOW from RomM as packs (ReStellaPack, Go's FetchPack): a programme on air at `now` or
## starting within `horizon` whose manifest has companions, some of them missing beside the ROM (or the ROM itself only
## on RomM), and whose ROM the RomM index holds (`romm_map`, ReStellaRomm.match_map). [{"id", "rom_id", "manifest"}]
## in air order, each once; nothing unless `armed`, as due_downloads. A pack's ROM is fetched with its pack, so its id
## is never ALSO a plain download (ReStellaRefresh drops it from `due`).
static func due_packs(results: Array[Dictionary], entries: Array[Dictionary], now: int, horizon: int, armed: bool,
		catalog: Dictionary, romm_map: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not armed:
		return out
	var by_id := {}
	for r: Dictionary in results:
		by_id[str(r.get("id", ""))] = r
	var seen := {}
	for e: Dictionary in entries:
		if int(e["e"]) <= now or int(e["s"]) > now + horizon:
			continue
		var id := str(e.get("content_id", ""))
		var r: Dictionary = by_id.get(id, {})
		if r.is_empty() or seen.has(id) or (r.get("audio_missing", []) as Array).is_empty():
			continue
		var files: Array = r.get("files", [])
		if files.is_empty() or int((files[0] as Dictionary).get("state", -1)) == ReStellaStatus.State.MISSING:
			continue
		var rid := int(romm_map.get(str((files[0] as Dictionary).get("sha1", "")).to_lower(), 0))
		if rid <= 0:
			continue
		seen[id] = true
		out.append({"id": id, "rom_id": rid, "manifest": catalog.get(id, {})})
	return out


## The RomM ids of the originals a translation on air at `now` or starting within `horizon` is made from
## (ReStellaFanPatch.prepare_programmes): the translation is MISSING, a patch of its manifest applies to a file of the
## programme it is a translation of (`translation_of`) that is not among the player's files (`local`, ReStellaLocal
## scan, after prepare_programmes), and the RomM index (`idx`, index_rows) holds that file. RomM never holds the
## English ROM itself (it is made on this machine), so this is how a translation is fetched on demand: its original
## comes down like any ROM, and the next status makes the translation from it. In air order, each once; nothing
## unless `armed`.
static func due_originals(results: Array[Dictionary], entries: Array[Dictionary], now: int, horizon: int, armed: bool,
		catalog: Dictionary, local: Dictionary, idx: Dictionary) -> Array[int]:
	var out: Array[int] = []
	if not armed:
		return out
	var by_id := {}
	for r: Dictionary in results:
		by_id[str(r.get("id", ""))] = r
	var by_hash: Dictionary = local.get("by_hash", {})
	for e: Dictionary in entries:
		if int(e["e"]) <= now or int(e["s"]) > now + horizon:
			continue
		var id := str(e.get("content_id", ""))
		var r: Dictionary = by_id.get(id, {})
		if r.is_empty() or int(r.get("state", -1)) != ReStellaStatus.State.MISSING:
			continue
		var m: Dictionary = catalog.get(id, {})
		var orig: Variant = catalog.get(str(m.get("translation_of", "")), {})
		var patches: Variant = m.get("patches", [])
		if not orig is Dictionary or not patches is Array:
			continue
		for pv: Variant in patches:
			var src := str((pv as Dictionary).get("applies_to_sha256", "")).to_lower() if pv is Dictionary else ""
			if src.is_empty() or by_hash.has(src):
				continue
			for f: Variant in (orig as Dictionary).get("files", []):
				if not f is Dictionary or ReStellaStatus.is_companion(f as Dictionary) \
						or str((f as Dictionary).get("sha256", "")).to_lower() != src:
					continue
				var rid := int(row_for_file(idx, f as Dictionary).get("id", 0))
				if rid > 0 and not out.has(rid):
					out.append(rid)
	return out


## How many of the schedule's programmes RomM can supply (for the panel's RomM row).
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


## Where one flushed file of a run goes on RomM: {"rom_id": int (0 = not synced), "slot": String, "ext": String}.
##
## The bridge flushes two kinds of file through the one `sram_flushed` signal on a BS-X run: the cartridge's battery
## (save/carts/snes/bsx_cart/bsx_cart.srm, the slot MemoryCardController names `unit:bsx_cart`) and the memory pack
## the shell writes downloads into (the .bs itself, SetPackPath). They must not share a slot, or each upload replaces
## the other on the server:
##   - a pack: its own RomM id when it has one, else the BS-X cartridge's (save_owner), in a slot per pack, as .bs;
##   - the BS-X battery: always the BS-X cartridge's entry, whatever pack is in the bay (the battery is the cart's);
##   - anything else: the game's own id and slot, as before.
## `own_rom_id` is the RomM id of the flushed file's game (of the pack itself, for a pack).
static func route_flush(path: String, bsx_battery: bool, own_rom_id: int, bsx_id: int, sram_slot: String) -> Dictionary:
	if BsxPack.is_pack_path(path):
		return {"rom_id": save_owner(own_rom_id, path, bsx_id), "slot": pack_slot(path), "ext": "bs"}
	if bsx_battery:
		return {"rom_id": bsx_id, "slot": sram_slot, "ext": "srm"}
	return {"rom_id": own_rom_id, "slot": sram_slot, "ext": "srm"}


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
