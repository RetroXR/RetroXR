## ReStellaBios -- which BS-X BIOS a file is, by hash, and what follows from it: the language its menus speak, the
## BS-X cartridge it makes in the room, and which of the station's two schedules (World / Japan) it follows.
##
## The station publishes a table of known BS-X dumps (`station.json` `bios`, from the RetroBIOS project's hashes):
## the original Japanese shell under two names, the English translation and its DRM-free build. Only a hash says what a
## file is. A file whose hash is in no table says nothing about its language: it is not guessed from its name or its
## header, it is "a BS-X BIOS we do not know" and follows the setting / the player's language like no BIOS at all.
##
## KNOWN is the same table built in, so the very first start (no station.json cached yet, or no network) recognises
## the common dumps; the station's copy wins row by row and may add rows. Hashes only: no BIOS is in this repo.
##
## Each LANGUAGE (plus the DRM-free build) is a BS-X cartridge of its own in the room (a "kind"): the shell is what the
## cartridge runs, so a Japanese and an English cartridge are two objects, each with its own battery
## (`save_key`). The Japanese kind keeps the battery path every BS-X cartridge had before the kinds existed.
class_name ReStellaBios
extends RefCounted

## What every BS-X shell is: 1 MiB, possibly behind a 512-byte copier header.
const SIZE := 0x100000
const EXTENSIONS: PackedStringArray = ["bin", "sfc", "smc"]

## The station's schedules. The launcher, the Go client and this one share one rule (variant_for).
const WORLD := "world"
const JAPAN := "jp"
const SETTINGS: PackedStringArray = ["auto", WORLD, JAPAN]

## The kinds of BS-X cartridge, one per shell language (and the DRM-free English build).
const KIND_JA := "ja"
const KIND_EN := "en"
const KIND_EN_DRM_FREE := "en_drm_free"
## The prefix of the spawn variant a kind's row on the Satellaview card asks for ("bios_en"): not a shell colour.
const VARIANT_PREFIX := "bios_"

const KIND_LABELS := {KIND_JA: "Japanese", KIND_EN: "English", KIND_EN_DRM_FREE: "English, DRM-free"}
## The cartridge's sticker colour on the spawn row's swatch: the Japanese shell grey, the translations in the
## station's blue and gold (website/style.css), so the two are told apart before either is spawned.
const KIND_COLORS := {KIND_JA: Color8(0x9a, 0x9a, 0x9e), KIND_EN: Color8(0x49, 0x79, 0xff),
	KIND_EN_DRM_FREE: Color8(0xff, 0xdf, 0x53)}

## station.yml `bios`, as published on 2026-12-20 (hashes from abdess.github.io/retrobios/api/v1/systems/nintendo.json).
const KNOWN: Array[Dictionary] = [
	{"id": "bsx_jp", "name": "BS-X.bin", "language": "ja", "size": SIZE,
		"sha1": "4891d739a8a8b67923681bad4fb67edab2e90e50",
		"sha256": "a49827b45ff9ac9cf5b4658190e1428e59251bc82d8a63d8e9e0f71e439f008f", "crc32": "e5a91ad4"},
	{"id": "bsx_jp_sfc", "name": "Satellaview_BS-X.sfc", "language": "ja", "size": SIZE,
		"sha1": "604556b2e62860af18db5a77f2956ebc75450020",
		"sha256": "3ce321496edc5d77038de2034eb3fb354d7724afd0bc7fd0319f3eb5d57b984d", "crc32": "f51f07a0"},
	{"id": "bsx_en", "name": "BS-X (En).bin", "language": "en", "size": SIZE,
		"sha1": "f3cdff70de5d0f5c52ca3a8f46588b863d48b8ec",
		"sha256": "24638c100442adf724da690d5eb5e7552dfef9d9ea05c67de869fdc133cb815d", "crc32": "347e1c4e"},
	{"id": "bsx_en_drm_free", "name": "BS-X (En) (DRM-Free).bin", "language": "en", "drm_free": true, "size": SIZE,
		"sha1": "7996bd1c01b99800e0d5d34beff93db283784864",
		"sha256": "35a2a8620c63019bde530c24603431e851185248a93d1b92e23fb5f8c869a88e", "crc32": "8c573c7e"},
]


## The table to identify against: the station's rows (when it publishes any usable ones) over the built-in ones,
## matched by id; a station row with no SHA-256 or no language is ignored.
static func table(station: Dictionary) -> Array[Dictionary]:
	var by_id := {}
	var order: Array[String] = []
	for row: Dictionary in KNOWN:
		by_id[str(row["id"])] = row
		order.append(str(row["id"]))
	var published: Variant = station.get("bios", [])
	if published is Array:
		for r: Variant in published:
			if not r is Dictionary:
				continue
			var row: Dictionary = r
			var id := str(row.get("id", ""))
			if id.is_empty() or str(row.get("sha256", "")).length() != 64 or str(row.get("language", "")).is_empty():
				continue
			if not by_id.has(id):
				order.append(id)
			by_id[id] = row
	var out: Array[Dictionary] = []
	for id: String in order:
		out.append(by_id[id])
	return out


## The table row whose SHA-256 is this content's (copier header stripped), or {}.
static func identify_sha256(sha256: String, rows: Array[Dictionary]) -> Dictionary:
	var want := sha256.to_lower()
	for row: Dictionary in rows:
		if str(row.get("sha256", "")).to_lower() == want:
			return row
	return {}


static func identify(data: PackedByteArray, rows: Array[Dictionary]) -> Dictionary:
	if data.is_empty():
		return {}
	return identify_sha256(ReStellaLocal.digest(data, HashingContext.HASH_SHA256), rows)


## A row's cartridge kind: KIND_JA, KIND_EN or KIND_EN_DRM_FREE; "" for {} (an unknown dump) and for a language this
## client has no cartridge for.
static func kind_of(row: Dictionary) -> String:
	match str(row.get("language", "")):
		"ja":
			return KIND_JA
		"en":
			return KIND_EN_DRM_FREE if bool(row.get("drm_free", false)) else KIND_EN
	return ""


## The language a kind's menus speak ("" for an unknown shell).
static func language_of_kind(kind: String) -> String:
	if kind == KIND_JA:
		return "ja"
	if kind == KIND_EN or kind == KIND_EN_DRM_FREE:
		return "en"
	return ""


static func label_of_kind(kind: String) -> String:
	return str(KIND_LABELS.get(kind, "unknown BIOS"))


## The cartridge's name in the room and on the spawn row: "BS-X (English)".
static func cart_label(kind: String) -> String:
	return "BS-X (%s)" % label_of_kind(kind)


## The battery a BS-X cartridge of this kind keeps, as the unit key SramPaths files it under. The Japanese kind and an
## unknown shell keep "bsx_cart", the path every BS-X cartridge had before kinds existed, so no save is orphaned;
## each translation has a battery of its own, because its shell is a different program from the one that wrote the
## Japanese battery.
static func save_key(unit_id: String, kind: String) -> String:
	if kind.is_empty() or kind == KIND_JA:
		return unit_id
	return "%s_%s" % [unit_id, kind]


## The BS-X cartridge's expansion id (ExpansionCatalog): its kinds, batteries and labels are worked out here.
const BSX_UNIT := "bsx_cart"

## path -> [size, mtime, kind]: a shell is hashed once a session, not every time a save path is asked for.
static var _kind_memo: Dictionary = {}


## The kind of the BS-X shell in this file (KIND_JA / KIND_EN / KIND_EN_DRM_FREE), "" for no file or a dump in no
## table. Hashed once per size+mtime and remembered (main-thread callers: a save path, a label).
static func kind_of_file(path: String, rows: Array[Dictionary] = KNOWN) -> String:
	if path.is_empty() or not FileAccess.file_exists(path):
		return ""
	var size := FileAccess.get_size(path)
	var mtime := FileAccess.get_modified_time(path)
	var key := "%s|%d" % [path, rows.size()]
	var kept: Variant = _kind_memo.get(key)
	if kept is Array and int(kept[0]) == size and int(kept[1]) == mtime:
		return str(kept[2])
	var kind := ""
	var sha := ""
	if size == SIZE or size == SIZE + 512:
		sha = ReStellaLocal.digest(FileAccess.get_file_as_bytes(path), HashingContext.HASH_SHA256)
		kind = kind_of(identify_sha256(sha, rows))
	_kind_memo[key] = [size, mtime, kind, sha]
	return kind


## Whether the shell in this file is a Japanese dump a fan translation is known for (ReStellaFanPatch): it can boot
## in English. Read from kind_of_file's memo (hashed once per size+mtime).
static func translatable_file(path: String, rows: Array[Dictionary] = KNOWN) -> bool:
	if kind_of_file(path, rows) != KIND_JA:
		return false
	var kept: Variant = _kind_memo.get("%s|%d" % [path, rows.size()])
	return kept is Array and not ReStellaFanPatch.bios_translation_for(str(kept[3])).is_empty()


## The battery key of a BS-X cartridge whose shell is `shell_path` (the unit's own `rom_path`): save_key over the
## shell's kind. A cartridge with no shell of its own (rom_path empty: snes9x runs BS-X.bin) keeps the key every BS-X
## cartridge had, whatever that BS-X.bin is, so a battery written before the kinds existed is never orphaned.
static func unit_save_key(unit_id: String, shell_path: String, rows: Array[Dictionary] = KNOWN) -> String:
	if unit_id != BSX_UNIT or shell_path.is_empty():
		return unit_id
	return save_key(unit_id, kind_of_file(shell_path, rows))


## The cartridge's name in the room: "BS-X (English)" for a known translated or original shell, "" when the unit
## keeps its catalog label (not a BS-X cartridge, no shell of its own, an unknown dump).
static func unit_label(unit_id: String, shell_path: String, rows: Array[Dictionary] = KNOWN) -> String:
	if unit_id != BSX_UNIT or shell_path.is_empty():
		return ""
	var kind := kind_of_file(shell_path, rows)
	return cart_label(kind) if not kind.is_empty() else ""


## Every BS-X shell among `dirs` (not recursive: the core's system folder holds every BIOS of every system),
## identified: [{"path", "id", "name", "language", "kind", "sha256"}], one per file, unknown dumps with kind "".
## Only 1 MiB files (with or without a copier header) with a BIOS extension are read, so a system folder of other
## machines' firmware costs a directory listing.
static func scan(dirs: PackedStringArray, rows: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var seen := {}
	for dir: String in dirs:
		for f: String in DirAccess.get_files_at(dir):
			if not EXTENSIONS.has(f.get_extension().to_lower()):
				continue
			var path := dir.path_join(f)
			if seen.has(path):
				continue
			seen[path] = true
			var size := FileAccess.get_size(path)
			if size != SIZE and size != SIZE + 512:
				continue
			var data := FileAccess.get_file_as_bytes(path)
			var sha := ReStellaLocal.digest(data, HashingContext.HASH_SHA256)
			var row := identify_sha256(sha, rows)
			if row.is_empty() and not _looks_like_bsx(data):
				continue
			out.append({"path": path, "id": str(row.get("id", "")), "name": f,
				"language": str(row.get("language", "")), "kind": kind_of(row), "sha256": sha})
	return out


## An unknown 1 MiB file is listed only when it carries the BS-X header, so another system's 1 MiB BIOS is not
## shown as "an unknown BS-X".
static func _looks_like_bsx(data: PackedByteArray) -> bool:
	var d := ReStellaLocal.normalize(data)
	if d.size() != SIZE:
		return false
	var at := ReStellaStatus.BIOS_HEADER_AT
	return d.slice(at, at + ReStellaStatus.BIOS_TITLE.length()).get_string_from_ascii() == ReStellaStatus.BIOS_TITLE


## One file per kind, for the BS-X row's picker: the first found of each, Japanese first. Unknown dumps make no kind.
static func kinds(found: Array[Dictionary]) -> Dictionary:
	var out := {}
	for k: String in [KIND_JA, KIND_EN, KIND_EN_DRM_FREE]:
		for f: Dictionary in found:
			if str(f.get("kind", "")) == k:
				out[k] = str(f["path"])
				break
	return out


## The file a kind's shell is published as (the station's table): what a card row says is missing.
const KIND_FILES := {KIND_JA: "BS-X.bin", KIND_EN: "BS-X (En).bin", KIND_EN_DRM_FREE: "BS-X (En) (DRM-Free).bin"}
const KINDS: Array[String] = [KIND_JA, KIND_EN, KIND_EN_DRM_FREE]


## One shell per kind among `dirs` (not recursive), on the main thread: each 1 MiB file is hashed once per size+mtime
## (kind_of_file's memo), so the Satellaview card can be built while nothing has been scanned in the background yet.
## The first file of each kind wins, folders in order, files by name.
static func kinds_in(dirs: PackedStringArray, rows: Array[Dictionary] = KNOWN) -> Dictionary:
	var out := {}
	for dir: String in dirs:
		if dir.is_empty() or not DirAccess.dir_exists_absolute(dir):
			continue
		var files := DirAccess.get_files_at(dir)
		files.sort()
		for f: String in files:
			if not EXTENSIONS.has(f.get_extension().to_lower()):
				continue
			var kind := kind_of_file(dir.path_join(f), rows)
			if not kind.is_empty() and not out.has(kind):
				out[kind] = dir.path_join(f)
	return out


## The BS-X cartridge's rows on the Satellaview card, one per kind, every kind listed whether its shell is there or
## not, so the player sees that an English cartridge exists and what it needs: [{label, variant, missing?}].
##   - The first row is the cartridge with no shell of its own (it runs the core's BS-X.bin, variant ""): named for
##     the kind BS-X.bin is (`default_kind`), or `base_label` when BS-X.bin is unknown or absent.
##   - Then every other kind, variant "bios_<kind>", with `missing` naming the file to add when none was found
##     (`where`: the folders it is looked for in). `translatable`: the Japanese shell found can boot in English (a
##     known fan translation, the English BIOS setting not off), so a missing English shell says it is not needed.
static func cart_rows(found: Dictionary, default_kind: String, base_label: String, where: String,
		translatable: bool = false) -> Array:
	var out: Array = [{"label": cart_label(default_kind) if not default_kind.is_empty() else base_label, "variant": ""}]
	for k: String in KINDS:
		if k == default_kind:
			continue
		var row := {"label": cart_label(k), "variant": VARIANT_PREFIX + k}
		if not found.has(k):
			row["missing"] = "BIOS missing: %s (%s)" % [str(KIND_FILES[k]), where]
			if translatable:
				row["missing"] += ". Not needed for English: your Japanese BS-X boots in English with the fan " \
					+ "translation (English BIOS setting)"
		out.append(row)
	return out


## The Satellaview's own BIOS section (Cores > BIOS, its own tile, apart from the Super Famicom's): one row per BS-X
## shell, shaped as FirmwareState.evaluate's rows so FirmwareRow draws them. RomM keeps a Satellaview's BIOS under
## its own platform (`bios/satellaview`), so that is where a shell is offered from (`romm_entries`, RommFirmware
## find_for_system("satellaview"), matched by file name, any case) and `dir` (system/satellaview) where it goes.
##   status: PRESENT when a shell of that kind is anywhere it is looked for (`found`, kinds_in), MISMATCH when the
##   file of that name in `dir` is not that shell, else MISSING (the Japanese one required, the translations not).
static func firmware_rows(found: Dictionary, dir: String, romm_entries: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for k: String in KINDS:
		var file := str(KIND_FILES[k])
		var dest := dir.path_join(file)
		var status := FirmwareState.Status.MISSING_REQUIRED if k == KIND_JA else FirmwareState.Status.MISSING_OPTIONAL
		if found.has(k):
			status = FirmwareState.Status.PRESENT
		elif FileAccess.file_exists(dest):
			status = FirmwareState.Status.MISMATCH
		var row := {"path": file, "desc": "%s: the BS-X shell in %s" % [cart_label(k), label_of_kind(k)],
			"optional": k != KIND_JA, "status": status, "dest": dest, "kind": k,
			"where": str(found.get(k, "")), "romm": {}}
		for e: Variant in romm_entries:
			if e is Dictionary and str((e as Dictionary).get("file_name", "")).to_lower() == file.to_lower():
				row["romm"] = e
				break
		out.append(row)
	return out


## The kind a spawn variant names ("bios_en" -> "en"), or "" for any other variant.
static func kind_of_variant(variant: String) -> String:
	if not variant.begins_with(VARIANT_PREFIX):
		return ""
	var k := variant.substr(VARIANT_PREFIX.length())
	return k if KIND_LABELS.has(k) else ""


## The English BIOS setting (Go config bios_translation, d3d4851): auto = a Japanese BIOS with a known fan translation
## boots in English when the schedule is World; on = always; off = never.
const TRANSLATION_AUTO := "auto"
const TRANSLATION_SETTINGS: PackedStringArray = [TRANSLATION_AUTO, "on", "off"]


## Whether the fan translation is applied for this setting and schedule variant (Go station.TranslationOn).
static func translation_on(setting: String, variant: String) -> bool:
	match setting:
		"on":
			return true
		"off":
			return false
	return variant == WORLD


## The language a BIOS (ReStellaStatus.check_bios_file's result) will speak when booted (Go station.BiosLanguage): a
## Japanese dump with a known fan translation counts as English unless the translation setting is "off", because the
## client boots it translated. "" for an unknown dump or none.
static func boot_language(bios: Dictionary, translation: String) -> String:
	var lang := language_of_kind(str(bios.get("kind", "")))
	if lang == "ja" and translation != "off" \
			and not ReStellaFanPatch.bios_translation_for(str(bios.get("sha256", ""))).is_empty():
		return "en"
	return lang


## Which schedule to follow, and why ("forced", "language", "bios", "default"). The same rule in every reStella client
## (launcher/variant.py): an explicit setting wins; otherwise Japan when the player's language is Japanese OR the BS-X
## BIOS in use is a known Japanese one; World in every other case, an unknown BIOS included.
static func variant_for(setting: String, language: String, bios_language: String) -> Array:
	if setting == WORLD or setting == JAPAN:
		return [setting, "forced"]
	if language.to_lower().begins_with("ja"):
		return [JAPAN, "language"]
	if bios_language == "ja":
		return [JAPAN, "bios"]
	return [WORLD, "default"]


## The variant's name as the station gives it ("World", "Japan").
static func variant_name(index: Dictionary, variant: String) -> String:
	var v: Variant = (index.get("variants", {}) as Dictionary).get(variant, {}) if index.get("variants") is Dictionary else {}
	if v is Dictionary and not str((v as Dictionary).get("name", "")).is_empty():
		return str((v as Dictionary)["name"])
	return "Japan" if variant == JAPAN else "World"


## Why the variant was chosen, in the panel's words.
static func reason_words(reason: String, bios_kind: String) -> String:
	match reason:
		"forced":
			return "chosen in this menu"
		"language":
			return "your system language is Japanese"
		"bios":
			return "the BS-X in use is the %s one" % label_of_kind(bios_kind)
	if bios_kind == KIND_EN or bios_kind == KIND_EN_DRM_FREE:
		return "the BS-X in use is the English one"
	return "the default"
