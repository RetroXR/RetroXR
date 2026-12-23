## ReStellaFanPatch -- third-party English translation patches, fetched, verified by hash and applied to the player's
## OWN files: the BS-X BIOS (LuigiBlood's English BPS) and the Japanese originals of the programmes the station airs as
## translations (manifest `patches`).
##
## Port of reStella View's fanpatch / biospatch.Translate / resolve.patched (f1cb277, a738e66, a028537). The Go
## client embeds the patch files; their authors state no licence (each LICENSE-NOTICE.md in the station's
## station/translation-patches says "No licence found"), so RetroXR does not carry them: like the station's other
## files they are fetched (only while a Satellaview is tuned) from the station's own repository, where they are kept
## beside their licence notices -- the manifest's `url` for a programme, PATCH_BASE for the BIOS, the author's own
## archive as the BIOS's fallback -- and cached in user://restella/patches/<sha256>.<format>. A patch is kept only
## if it hashes to the published SHA-256, a result only if it hashes to the published result. No ROM and no BIOS is
## ever fetched: the patch is applied to what the player has, which is never written.
class_name ReStellaFanPatch
extends RefCounted

## Where fetched patches are kept, by their SHA-256.
const PATCH_DIR := "user://restella/patches"
## Where translations made from the player's own files are kept: <result sha256>/<the manifest's ROM name> for a
## programme (the folder is scanned like a ROM folder), bios/<sha256>.bin for the English BIOS.
const MADE_DIR := "user://restella/translated"
## station/translation-patches in the station's repository, as raw files.
const PATCH_BASE := "https://raw.githubusercontent.com/XargonWan/reStella-View/main/station/translation-patches/"
## The largest patch accepted (the biggest the station keeps is ~350 KB).
const MAX_PATCH_BYTES := 4 * 1024 * 1024

## The fan translations of the BS-X BIOS (Go biospatch/patches/fan-translations.json, a738e66): applied only to a
## BIOS whose SHA-256 is source_sha256, kept only if the result is output_sha256, then the SNES header checksum is set
## (our own computation) and the result kept only if it is checksum_fixed_sha256 -- the "BS-X (En) (DRM-Free)" dump
## ReStellaBiosPatch's text fixes target.
const BIOS_TRANSLATIONS: Array[Dictionary] = [
	{
		"id": "luigiblood-bsx-en-2016-v1.3",
		"name": "BS-X BIOS English Patch 2016 v1.3 (English + Anti-DRM)",
		"credit": "English translation and Anti-DRM patch by LuigiBlood (BS-X Project)",
		"homepage": "https://project.satellaview.org/downloads.htm",
		"licence": "No licence found (romhacking.net entry 1791: 'License N/A'); kept by reStella View in "
			+ "station/translation-patches/luigiblood_bsx_bios_en with a notice to the author.",
		"path": "luigiblood_bsx_bios_en/BS-X BIOS English Patch 2016 v1.3.bps",
		"url": "https://project.satellaview.org/download/BSXBIOSEnglish2016v13.zip",
		"archive_sha256": "25400281436fcd9b1c712b18f6508f0851cb6b1b12cdbc78583b73a6193cbca7",
		"member": "BS-X BIOS English Patch 2016 v1.3.bps",
		"patch_sha256": "4da66e97ad6bebaef8cc19c94c717b727971c145ac46788254f4d5ef99c45b04",
		"source_name": "BS-X - Sore wa Namae o Nusumareta Machi no Monogatari (Japan) (Rev 1)",
		"source_sha256": "3ce321496edc5d77038de2034eb3fb354d7724afd0bc7fd0319f3eb5d57b984d",
		"output_sha256": "a49827b45ff9ac9cf5b4658190e1428e59251bc82d8a63d8e9e0f71e439f008f",
		"checksum_fixed_sha256": "35a2a8620c63019bde530c24603431e851185248a93d1b92e23fb5f8c869a88e",
	},
]


static func default_patch_dir() -> String:
	return ProjectSettings.globalize_path(PATCH_DIR)


static func default_made_dir() -> String:
	return ProjectSettings.globalize_path(MADE_DIR)


## The fan translation whose source is a BIOS with this SHA-256 (Go TranslationFor), {} when none.
static func bios_translation_for(sha256: String, table: Array[Dictionary] = BIOS_TRANSLATIONS) -> Dictionary:
	for t: Dictionary in table:
		if str(t["source_sha256"]) == sha256.to_lower():
			return t
	return {}


## A github.com "blob" link (the manifests' `url`) as the raw file it shows; any other URL unchanged.
static func raw_url(url: String) -> String:
	var gh := "https://github.com/"
	if url.begins_with(gh) and url.contains("/blob/"):
		return "https://raw.githubusercontent.com/" + url.substr(gh.length()).replace("/blob/", "/")
	return url


## The cached patch whose SHA-256 is `sha` (checked again on read), empty when it is not there.
static func cached(dir: String, sha: String) -> PackedByteArray:
	for ext: String in ["bps", "ips"]:
		var path := dir.path_join("%s.%s" % [sha.to_lower(), ext])
		if FileAccess.file_exists(path):
			var b := FileAccess.get_file_as_bytes(path)
			if ReStellaBiosPatch.sha256(b) == sha.to_lower():
				return b
	return PackedByteArray()


## Whether the patch is cached (cheap: a file test; `cached` verifies the bytes when they are used).
static func has(dir: String, sha: String) -> bool:
	for ext: String in ["bps", "ips"]:
		if FileAccess.file_exists(dir.path_join("%s.%s" % [sha.to_lower(), ext])):
			return true
	return false


## Keeps `bytes` as the patch `sha` when they hash to it (atomically). False otherwise.
static func store(dir: String, sha: String, format: String, bytes: PackedByteArray) -> bool:
	if bytes.is_empty() or ReStellaBiosPatch.sha256(bytes) != sha.to_lower() or not ["bps", "ips"].has(format):
		return false
	DirAccess.make_dir_recursive_absolute(dir)
	return AtomicFile.write_bytes(dir.path_join("%s.%s" % [sha.to_lower(), format]), bytes)


## Fetches the patch `sha` into `dir` unless it is cached: each of `urls` in turn, kept only when it hashes to `sha`;
## then, when `archive` is given ({"url", "archive_sha256", "member"}), the author's ZIP, kept only when the archive
## and its member hash as published (Go patchFile). `fetch(url)` is ReStellaSync's fetch (absolute https URLs).
## Returns "" when the patch is cached afterwards, else why not.
static func fetch_patch(dir: String, sha: String, format: String, urls: PackedStringArray, fetch: Callable,
		archive: Dictionary = {}) -> String:
	if not cached(dir, sha).is_empty():
		return ""
	var why := "no URL for the patch"
	for url: String in urls:
		var got: Variant = fetch.call(url)
		var res: Dictionary = got if got is Dictionary else {}
		if not bool(res.get("ok", false)):
			why = "download failed: %s" % str(res.get("error", ""))
			continue
		var b: PackedByteArray = res.get("bytes", PackedByteArray())
		if b.size() <= MAX_PATCH_BYTES and store(dir, sha, format, b):
			return ""
		why = "the downloaded patch has an unexpected hash"
	if archive.is_empty():
		return why
	var got: Variant = fetch.call(str(archive["url"]))
	var res: Dictionary = got if got is Dictionary else {}
	if not bool(res.get("ok", false)):
		return "download failed: %s" % str(res.get("error", ""))
	var zb: PackedByteArray = res.get("bytes", PackedByteArray())
	if ReStellaBiosPatch.sha256(zb) != str(archive["archive_sha256"]):
		return "the downloaded patch archive has an unexpected hash"
	var scratch := OS.get_cache_dir().path_join("restella_patch_%d.zip" % Time.get_ticks_usec())
	if not AtomicFile.write_bytes(scratch, zb):
		return "cannot write a scratch file"
	var zip := ZIPReader.new()
	var member := PackedByteArray()
	var listed := false
	if zip.open(scratch) == OK:
		listed = zip.get_files().has(str(archive["member"]))
		if listed:
			member = zip.read_file(str(archive["member"]))
		zip.close()
	DirAccess.remove_absolute(scratch)
	if not listed:
		return "%s not found in the archive" % str(archive["member"])
	if not store(dir, sha, format, member):
		return "the patch inside the archive has an unexpected hash"
	return ""


## The English BIOS made from `bios` (Go biospatch.Translate): the fan translation's BPS, then the header checksum fix,
## each step kept only when its output hash is the published one. The result is cached in `made_dir`/bios by its hash,
## so the BPS is applied once, not at every power-on. `bios` is never changed. Returns {"data" (bios itself on any
## failure), "translation" ({} when none is known), "error" ("" when translated)}.
static func translate_bios(bios: PackedByteArray, patch_dir: String, made_dir: String,
		table: Array[Dictionary] = BIOS_TRANSLATIONS) -> Dictionary:
	var t := bios_translation_for(ReStellaBiosPatch.sha256(bios), table)
	if t.is_empty():
		return {"data": bios, "translation": {}, "error": "no fan translation is known for this BIOS"}
	var final_sha := str(t["checksum_fixed_sha256"]) if not str(t.get("checksum_fixed_sha256", "")).is_empty() \
		else str(t["output_sha256"])
	var made := made_dir.path_join("bios").path_join(final_sha + ".bin")
	if FileAccess.file_exists(made):
		var kept := FileAccess.get_file_as_bytes(made)
		if ReStellaBiosPatch.sha256(kept) == final_sha:
			return {"data": kept, "translation": t, "error": ""}
	var p := cached(patch_dir, str(t["patch_sha256"]))
	if p.is_empty():
		return {"data": bios, "translation": t,
			"error": "its patch has not been downloaded yet (it is fetched while a Satellaview is tuned in)"}
	var r := ReStellaBiosPatch.apply_bps(bios, p)
	if not str(r["error"]).is_empty():
		return {"data": bios, "translation": t, "error": str(r["error"])}
	var out: PackedByteArray = r["data"]
	if ReStellaBiosPatch.sha256(out) != str(t["output_sha256"]):
		return {"data": bios, "translation": t, "error": "the translated BIOS has an unexpected hash"}
	if not str(t.get("checksum_fixed_sha256", "")).is_empty():
		out = ReStellaBiosPatch.fix_checksum(out)
		if ReStellaBiosPatch.sha256(out) != str(t["checksum_fixed_sha256"]):
			return {"data": bios, "translation": t,
				"error": "the translated BIOS has an unexpected hash after the checksum fix"}
	DirAccess.make_dir_recursive_absolute(made.get_base_dir())
	AtomicFile.write_bytes(made, out)
	return {"data": out, "translation": t, "error": ""}


## The URLs the BIOS translation's patch is fetched from: the station's copy (beside its licence notice).
static func bios_patch_urls(t: Dictionary) -> PackedStringArray:
	return PackedStringArray([PATCH_BASE + str(t["path"]).uri_encode().replace("%2F", "/")])


## Makes sure the English BIOS can be built for each of `shells` ({sha256: path}: BS-X dumps the player has): for a
## dump a translation is known for, the patch is fetched when `fetch` is valid (a tuned refresh), then the translation
## is built and cached (on this worker, so a power-on reads it instead of running the BPS). Returns {source sha256:
## "" | why it cannot be made}, only for the dumps a translation is known for.
static func prepare_bios(shells: Dictionary, patch_dir: String, made_dir: String, fetch: Callable,
		table: Array[Dictionary] = BIOS_TRANSLATIONS) -> Dictionary:
	var out := {}
	for sha: String in shells.keys():
		var t := bios_translation_for(sha, table)
		if t.is_empty():
			continue
		var why := ""
		if fetch.is_valid():
			why = fetch_patch(patch_dir, str(t["patch_sha256"]), "bps", bios_patch_urls(t), fetch,
				{"url": t["url"], "archive_sha256": t["archive_sha256"], "member": t["member"]})
		var bios := ReStellaLocal.normalize(FileAccess.get_file_as_bytes(str(shells[sha])))
		var r := translate_bios(bios, patch_dir, made_dir, table)
		out[sha] = str(r["error"]) if str(r["error"]).is_empty() or why.is_empty() else why
	return out


## Where the translation `result_sha256` made from the player's original is kept, under the manifest's ROM name.
static func made_path(made_dir: String, result_sha256: String, rom_name: String) -> String:
	return made_dir.path_join(result_sha256.to_lower()).path_join(ReStellaPack.safe_name(rom_name.get_file()))


## Translations made from the player's own dumps (Go resolve.patchSource / materializePatched, a028537): for each
## programme of `ids` whose manifest carries `patches` and whose ROM (`result_sha256`) is not among the player's files
## (`local`, ReStellaLocal.scan, updated in place) while the Japanese original (`applies_to_sha256`) is, the patch is
## fetched when `fetch` is valid (a tuned refresh; the manifest's `url`, read raw), applied to a copy of the original,
## and the result kept in made_path only when it hashes to the published ROM hash; it is then added to `local`, so the
## status, the town and a later scan (the folder is one of the ROM folders) find it like any ROM. A result already
## made is recognised by its folder. The original is never written. Returns {programme id: {"patch": id, "error": ""
## | why it was not made}} for every programme that has, or could have, a translation made.
static func prepare_programmes(ids: PackedStringArray, catalog: Dictionary, local: Dictionary, patch_dir: String,
		made_dir: String, fetch: Callable) -> Dictionary:
	var out := {}
	var by_hash: Dictionary = local.get("by_hash", {})
	var root := made_dir.simplify_path().trim_suffix("/") + "/"
	for id: String in ids:
		var m: Dictionary = catalog.get(id, {})
		var patches: Variant = m.get("patches", [])
		if not patches is Array or (patches as Array).is_empty():
			continue
		for f: Variant in m.get("files", []):
			if not f is Dictionary or ReStellaStatus.is_companion(f as Dictionary):
				continue
			var fd: Dictionary = f
			var sha := str(fd.get("sha256", "")).to_lower()
			for pv: Variant in patches:
				if not pv is Dictionary or str((pv as Dictionary).get("result_sha256", "")).to_lower() != sha:
					continue
				var pt: Dictionary = pv
				if by_hash.has(sha):
					if str((by_hash[sha] as Dictionary).get("path", "")).simplify_path().begins_with(root):
						out[id] = {"patch": str(pt.get("id", "")), "error": ""}
					break
				var src_sha := str(pt.get("applies_to_sha256", "")).to_lower()
				var format := str(pt.get("format", ""))
				if not by_hash.has(src_sha) or not ["bps", "ips"].has(format):
					continue
				var why := _make(pt, fd, by_hash[src_sha], patch_dir, made_dir, fetch)
				out[id] = {"patch": str(pt.get("id", "")), "error": why}
				if why.is_empty():
					by_hash[sha] = {"path": made_path(made_dir, sha, str(fd.get("name", ""))), "member": "",
						"sha1": str(fd.get("sha1", ""))}
					break
	return out


## The ledger of the standalone copies placed in the console's ROM folder ({path: result sha256}): only a file listed
## here is ever removed, so a file of the player's own is never touched.
const PLACED_FILE := "placed.json"


## Where a standalone translation is placed for the library: `<game dir>/<the manifest's ROM name>`, loose in the
## satellaview ROM folder, as RomM files such games under its satellaview platform (RomLibrary lists it; SatellaviewMedia
## tells it from the BS-X shell and the packs and spawns it as a Super Famicom cartridge).
static func placed_path(game_dir: String, rom_name: String) -> String:
	return game_dir.path_join(ReStellaPack.safe_name(rom_name))


static func _load_placed(made_dir: String) -> Dictionary:
	var path := made_dir.path_join(PLACED_FILE)
	if not FileAccess.file_exists(path):
		return {}
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return v if v is Dictionary else {}


static func _save_placed(made_dir: String, placed: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(made_dir)
	AtomicFile.write_text(made_dir.path_join(PLACED_FILE), JSON.stringify(placed), "")


## Makes the standalone translations reachable like the player's other Super Famicom games (Go launches its cache
## copy itself; RetroXR plays what the library lists): for each programme of `ids` that runs by itself (`load_mode`
## rom / rom_patched) and whose ROM was made here (in `made_dir`, see prepare_programmes), a copy is placed at
## placed_path in the first of `game_dirs` (the satellaview folder; copies an older build left elsewhere are moved
## there first, migrate_placed). Idempotent: a copy already there is kept; a file of another hash at that
## path is the player's and is never overwritten (the made copy is then left where it is). Each copy is recorded in the
## ledger, and `local` (updated in place) then points at the placed copy, so it is the one played and its MSU-1
## companions are looked for beside it. Then withdraw. Returns {programme id: placed path} for the copies in place.
static func place_standalone(ids: PackedStringArray, catalog: Dictionary, local: Dictionary, made_dir: String,
		game_dirs: PackedStringArray) -> Dictionary:
	var out := {}
	var placed := _load_placed(made_dir)
	var before := placed.duplicate()
	var by_hash: Dictionary = local.get("by_hash", {})
	var root := made_dir.simplify_path().trim_suffix("/") + "/"
	if not game_dirs.is_empty() and not game_dirs[0].is_empty():
		migrate_placed(placed, game_dirs[0])
		# Withdrawn first: a translation the station republished (a newer patch, another result under the same ROM
		# name, Go d5c98c1) finds its path free of our old copy and is placed in this same pass.
		withdraw_placed(catalog, placed)
		for id: String in ids:
			var m: Dictionary = catalog.get(id, {})
			if not ["rom", "rom_patched"].has(str(m.get("load_mode", ""))) or not m.get("patches", []) is Array:
				continue
			for f: Variant in m.get("files", []):
				if not f is Dictionary or str((f as Dictionary).get("role", "")) != "rom":
					continue
				var sha := str((f as Dictionary).get("sha256", "")).to_lower()
				var hit: Variant = by_hash.get(sha)
				if not hit is Dictionary:
					continue
				var src := str((hit as Dictionary).get("path", ""))
				var dest := placed_path(game_dirs[0], str((f as Dictionary).get("name", "")))
				if src.simplify_path() == dest.simplify_path():
					out[id] = dest
					continue
				if FileAccess.file_exists(dest):
					if ReStellaBiosPatch.sha256(FileAccess.get_file_as_bytes(dest)) != sha:
						placed.erase(dest)
						continue
				elif not src.simplify_path().begins_with(root) or not str((hit as Dictionary).get("member", "")).is_empty():
					continue
				else:
					var bytes := FileAccess.get_file_as_bytes(src)
					if ReStellaBiosPatch.sha256(bytes) != sha:
						continue
					DirAccess.make_dir_recursive_absolute(dest.get_base_dir())
					if not AtomicFile.write_bytes(dest, bytes):
						continue
					placed[dest] = sha
				var moved: Dictionary = (hit as Dictionary).duplicate()
				moved["path"] = dest
				by_hash[sha] = moved
				out[id] = dest
	withdraw_placed(catalog, placed)
	if placed != before:
		_save_placed(made_dir, placed)
	return out


## Moves the copies the ledger `placed` (updated in place) lists outside `home` -- where an older RetroXR placed them,
## the snes ROM folder -- to `home` under the same name, so the satellaview folder holds them like RomM's platform does.
## Only a file that still hashes to what we placed moves (anything else is the player's now and is forgotten, never
## touched). A file already at the new path is never overwritten: with our hash our old copy is just removed, with
## another the old copy stays where it is. Returns the new paths.
static func migrate_placed(placed: Dictionary, home: String) -> PackedStringArray:
	var out := PackedStringArray()
	var here := home.simplify_path()
	for old: String in placed.keys():
		if old.get_base_dir().simplify_path() == here:
			continue
		var sha := str(placed[old])
		if not FileAccess.file_exists(old) or ReStellaBiosPatch.sha256(FileAccess.get_file_as_bytes(old)) != sha:
			placed.erase(old)
			continue
		var dest := placed_path(here, old.get_file())
		if FileAccess.file_exists(dest):
			if ReStellaBiosPatch.sha256(FileAccess.get_file_as_bytes(dest)) != sha:
				continue
			DirAccess.remove_absolute(old)
		else:
			DirAccess.make_dir_recursive_absolute(here)
			if DirAccess.rename_absolute(old, dest) != OK:
				continue
			placed[dest] = sha
			out.append(dest)
		placed.erase(old)
	return out


## Removes the placed copies (ledger `placed`, updated in place) whose translation the station no longer publishes
## (no manifest of `catalog` has a patch with that result): only when the file still hashes to what was placed, so a
## file the player put there afterwards stays. An empty catalog (never synced)
## withdraws nothing. Returns the paths removed.
static func withdraw_placed(catalog: Dictionary, placed: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	if catalog.is_empty():
		return out
	var published := {}
	for m: Variant in catalog.values():
		if m is Dictionary and (m as Dictionary).get("patches", []) is Array:
			for pt: Variant in (m as Dictionary).get("patches", []):
				if pt is Dictionary:
					published[str((pt as Dictionary).get("result_sha256", "")).to_lower()] = true
	for path: String in placed.keys():
		var sha := str(placed[path])
		if published.has(sha):
			continue
		if FileAccess.file_exists(path) and ReStellaBiosPatch.sha256(FileAccess.get_file_as_bytes(path)) == sha:
			DirAccess.remove_absolute(path)
			out.append(path)
		placed.erase(path)
	return out


## One translation made (prepare_programmes): "" when made_path now holds the verified result, else why not.
static func _make(pt: Dictionary, fd: Dictionary, hit: Dictionary, patch_dir: String, made_dir: String,
		fetch: Callable) -> String:
	var sha := str(fd.get("sha256", "")).to_lower()
	var psha := str(pt.get("sha256", "")).to_lower()
	var format := str(pt.get("format", ""))
	if fetch.is_valid() and not str(pt.get("url", "")).is_empty():
		fetch_patch(patch_dir, psha, format, PackedStringArray([raw_url(str(pt["url"]))]), fetch)
	var patch := cached(patch_dir, psha)
	if patch.is_empty():
		return "its patch has not been downloaded yet (it is fetched while a Satellaview is tuned in)"
	var data := ReStellaLocal.normalize(ReStellaTown.hit_bytes(hit))
	if ReStellaBiosPatch.sha256(data) != str(pt.get("applies_to_sha256", "")).to_lower():
		return "the original ROM changed since it was scanned"
	var r := ReStellaBiosPatch.apply_ips(data, patch) if format == "ips" else ReStellaBiosPatch.apply_bps(data, patch)
	if not str(r["error"]).is_empty():
		return str(r["error"])
	if ReStellaBiosPatch.sha256(r["data"]) != sha:
		return "the translated ROM has an unexpected hash"
	var path := made_path(made_dir, sha, str(fd.get("name", "")))
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if not AtomicFile.write_bytes(path, r["data"]):
		return "cannot write %s" % path
	return ""
