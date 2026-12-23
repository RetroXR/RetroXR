## SatellaviewMedia -- what a file in the satellaview ROM folder IS, told from its content.
##
## The folder mirrors RomM's `satellaview` platform, and that platform holds three different things: the BS-X shell
## cartridge (the BIOS the Memory Pack goes into), Memory Pack images / BS programme dumps, and standalone games that
## came out of the Satellaview but run as ordinary Super Famicom cartridges (fan translations such as Radical Dreamers,
## MSU-1 packs). Each is spawned differently: the shell as the `bsx_cart` expansion, a pack as an 8M Memory Pack, a
## standalone game as a plain Super Famicom cartridge booted by the snes core (retro_load_game).
##
## The rule, in order, for a .sfc / .smc:
##   SHELL       a dump in the BS-X BIOS hash table (ReStellaBios.kind_of_file), or the BS-X header title
##               ("Satellaview BS-X" at 0x7FC0, copier header ignored) on an unknown 1 MiB dump.
##   PACK        a BS header Snes9x accepts (BsxPack.is_pack_image: the core would load it as BS content).
##   STANDALONE  anything else.
## Any other extension is a pack (BsxPack.is_pack_path: `.bs`, and the folder's other files, as before).
##
## Fast enough for a shelf: a pack by extension costs nothing; a .sfc is hashed only when it is BIOS-sized (ReStellaBios
## memo), otherwise only its header bytes are read; the verdict is remembered per path + size + mtime.
class_name SatellaviewMedia
extends RefCounted

const SHELL := "shell"
const PACK := "pack"
const STANDALONE := "standalone"

## The RomM platform slug, and the RetroXR systemid of its folder.
const SYSTEMID := "satellaview"
## What a standalone game boots as.
const GAME_SYSTEMID := "snes"
const CART_EXTENSIONS: PackedStringArray = ["sfc", "smc"]
const COPIER_HEADER := 512
## Bytes read for the header checks: both BS header offsets (BsxPack.HEADER_OFFSETS) and the BS-X title.
const HEAD_BYTES := 0x10000

## path -> [size, mtime, kind].
static var _memo: Dictionary = {}


## SHELL / PACK / STANDALONE for the file at `path` (an absent .sfc is STANDALONE, an absent .bs a PACK).
static func kind_of(path: String) -> String:
	if not CART_EXTENSIONS.has(path.get_extension().to_lower()):
		return PACK
	if not FileAccess.file_exists(path):
		return STANDALONE
	var size := FileAccess.get_size(path)
	var mtime := FileAccess.get_modified_time(path)
	var kept: Variant = _memo.get(path)
	if kept is Array and int(kept[0]) == size and int(kept[1]) == mtime:
		return str(kept[2])
	var kind := _classify(path, size)
	_memo[path] = [size, mtime, kind]
	return kind


## True for a Memory Pack / BS programme image under the satellaview systemid (callers check the systemid).
static func is_pack(path: String) -> bool:
	return kind_of(path) == PACK


## The systemid a file of `systemid` spawns and boots as: a standalone Satellaview game is a Super Famicom game.
static func spawn_systemid(systemid: String, path: String) -> String:
	if systemid == SYSTEMID and not path.is_empty() and kind_of(path) == STANDALONE:
		return GAME_SYSTEMID
	return systemid


## Tests: forget every verdict.
static func forget() -> void:
	_memo.clear()


## The satellaview shelf's two groups, in the order the ROMs page lists them.
const GROUP_BSX := "BS-X and Memory Packs"
const GROUP_GAMES := "Satellaview games"


## The satellaview ROMs page in its order (pure but for `kind_for`): the BS-X cartridges first, then the Memory
## Packs, then the standalone games, each kept in the order it came (stable). `kind_for` is func(row) -> SHELL / PACK
## / STANDALONE. Each row gets `group` (GROUP_BSX or GROUP_GAMES) and `kind`.
static func grouped_rows(rows: Array, kind_for: Callable) -> Array:
	var by_kind := {SHELL: [], PACK: [], STANDALONE: []}
	for r: Variant in rows:
		if not r is Dictionary:
			continue
		var row: Dictionary = r
		var kind := str(kind_for.call(row))
		if not by_kind.has(kind):
			kind = STANDALONE
		row["kind"] = kind
		row["group"] = GROUP_GAMES if kind == STANDALONE else GROUP_BSX
		(by_kind[kind] as Array).append(row)
	return (by_kind[SHELL] as Array) + (by_kind[PACK] as Array) + (by_kind[STANDALONE] as Array)


static func _classify(path: String, size: int) -> String:
	if not ReStellaBios.kind_of_file(path).is_empty():
		return SHELL
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return STANDALONE
	var skip := COPIER_HEADER if size % 1024 == COPIER_HEADER else 0
	f.seek(skip)
	var head := f.get_buffer(mini(HEAD_BYTES, maxi(size - skip, 0)))
	f.close()
	return kind_of_head(head)


## The verdict from the first bytes of a dump (copier header already stripped), without the hash table.
static func kind_of_head(head: PackedByteArray) -> String:
	var at := ReStellaStatus.BIOS_HEADER_AT
	var title := ReStellaStatus.BIOS_TITLE
	if head.size() >= at + title.length() and head.slice(at, at + title.length()).get_string_from_ascii() == title:
		return SHELL
	if BsxPack.is_pack_image(head):
		return PACK
	return STANDALONE
