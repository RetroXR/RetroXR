## SramPaths — the single source of truth for where battery saves live.
##
## Layout (append-only; nothing here ever deletes a file):
##   <root>/save/carts/<systemid>/<game_stem>/<save_id>.srm   cartridge saves
##   <root>/save/carts/n64/<game_stem>/<save_id>.{eep,sra,fla} an N64 cartridge, a file per medium
##   <root>/save/carts/n64dd/<game_stem>/<save_id>.ndd        a 64DD disk's writes
##   <root>/save/<core_name>/<game_stem>/<save_id>.srm        on PER_CORE_SYSTEMS
##   <root>/save/memcards/<family>/<card_id>.<ext>            memory cards
##
## <root>/save/<core_name>/ is also the core's own save directory
## (RETRO_ENVIRONMENT_GET_SAVE_DIRECTORY), where cores that write their own files
## keep them.
##
## A cartridge holds its own save, so its path is keyed by game. It carries no core
## name: SAVE_RAM is the cartridge's battery, the same bytes on every core that
## emulates the system, so a save survives switching cores. A memory card
## is the opposite: ONE image that every game on that console writes into, which
## is the whole point of a card and what lets a game read saves another game
## left behind. Splitting a card per game would defeat it.
##
## Card paths deliberately carry no core name — a card is hardware, and its raw
## image is the same for every core that emulates the console, so a card survives
## switching cores the way a real one survives switching consoles.
##
## They are keyed by card FAMILY rather than systemid, because a family is what a
## card physically is: the GameCube's is shared with the Wii, which takes the same
## card when it plays a GameCube disc. See CardFormat.
##
## Used by RetroSystem (composing the path handed to Libretro.SetSramPath at
## power-on) and by the cartridge options panel (listing recoverable saves).
class_name SramPaths
extends RefCounted

## Systems whose SAVE_RAM is not the same bytes on every core that runs them, so
## their cartridge saves stay keyed by core. Arcade is here since mame, fbneo and
## hbmame became one system: a game's NVRAM / EEPROM is the emulator's own layout
## (MAME's and FinalBurn Neo's differ), and keyed by system they would share a file.
##
## The N64 and 64DD are here for their old one-block .srm only (legacy_core_save),
## which a build of the extension without save regions still writes. Their saves
## are MEDIA_SAVE_SYSTEMS now, and shared.
const PER_CORE_SYSTEMS: Array[String] = ["n64", "n64dd", "fds", "arcade"]

## Systems whose saves are one file per save MEDIUM rather than one .srm, each
## bound to the core by its own memory id (Libretro.SetSaveRegionPath, §2p): an
## N64 cartridge's EEPROM, SRAM or FlashRAM (one of them per game; Project64's
## extensions and bytes) and a 64DD disk's image. The same bytes on every N64
## core, so not per core.
const MEDIA_SAVE_SYSTEMS := {
	"n64": ["eep", "sra", "fla"],
	"n64dd": ["ndd"],
}


static func has_media_saves(systemid: String) -> bool:
	return MEDIA_SAVE_SYSTEMS.has(systemid)


## save/carts/<systemid>/<game stem>/<save_id>.<ext>, one medium's file.
static func medium_save_path(systemid: String, rom_path: String, save_id: String,
		ext: String) -> String:
	if rom_path.is_empty() or save_id.is_empty():
		return ""
	return carts_root().path_join(systemid).path_join(game_stem(rom_path)) \
		.path_join("%s.%s" % [save_id, ext])


## The medium file this save has (the newest, should a cartridge somehow have
## two), or "" while the game has written none.
static func existing_medium_save(systemid: String, rom_path: String, save_id: String) -> String:
	var best := ""
	var best_mtime := -1
	for ext: String in MEDIA_SAVE_SYSTEMS.get(systemid, []):
		var path := medium_save_path(systemid, rom_path, save_id, ext)
		if path.is_empty() or not FileAccess.file_exists(path):
			continue
		var mtime := FileAccess.get_modified_time(path)
		if mtime > best_mtime:
			best = path
			best_mtime = mtime
	return best


## The one-block .srm a core's SAVE_RAM was kept in before media had files of
## their own: save/<core>/<game stem>/<save_id>.srm. Only a build of the extension
## without save regions still writes it, and the migration reads it.
static func legacy_core_save(core_name: String, rom_path: String, save_id: String) -> String:
	if core_name.is_empty() or rom_path.is_empty() or save_id.is_empty():
		return ""
	return core_save_dir(core_name).path_join(game_stem(rom_path)).path_join(save_id + ".srm")


static func game_stem(rom_path: String) -> String:
	return rom_path.get_file().get_basename()


## save/<core> root for a given core, under the libretro root directory.
static func core_save_dir(core_name: String) -> String:
	return CoreDownloadManager.default_core_root().path_join("save").path_join(core_name)


## save/carts — every system's cartridge saves.
static func carts_root() -> String:
	return CoreDownloadManager.default_core_root().path_join("save").path_join("carts")


## The directory a system's cartridge saves are grouped under: save/carts/<systemid>,
## or save/<core> for PER_CORE_SYSTEMS and a caller that cannot name the system.
## "" when that needs a core and none was given.
static func system_save_dir(systemid: String, core_name: String) -> String:
	if systemid.is_empty() or systemid in PER_CORE_SYSTEMS:
		return "" if core_name.is_empty() else core_save_dir(core_name)
	return carts_root().path_join(systemid)


## The system a medium's save is filed under: its own systemid, else `fallback`.
static func media_systemid(medium: Object, fallback: String) -> String:
	var own := str(medium.get("systemid")) if medium != null and "systemid" in medium else ""
	return own if not own.is_empty() else fallback


static func cart_save_dir(systemid: String, core_name: String, rom_path: String) -> String:
	if has_media_saves(systemid):
		return carts_root().path_join(systemid).path_join(game_stem(rom_path))
	var dir := system_save_dir(systemid, core_name)
	return "" if dir.is_empty() else dir.path_join(game_stem(rom_path))


## The cartridge's save file. On MEDIA_SAVE_SYSTEMS that is the medium the game
## has written, else the first medium's name (nothing is there yet, and the
## menus and RomM key a medium's three names as one save: RommSaveSync.key_for).
static func cart_save_path(systemid: String, core_name: String, rom_path: String,
		save_id: String) -> String:
	if has_media_saves(systemid):
		var found := existing_medium_save(systemid, rom_path, save_id)
		if not found.is_empty():
			return found
		var exts: Array = MEDIA_SAVE_SYSTEMS[systemid]
		return medium_save_path(systemid, rom_path, save_id, str(exts[0]))
	var dir := cart_save_dir(systemid, core_name, rom_path)
	return "" if dir.is_empty() else dir.path_join(save_id + ".srm")


## The file holding this cartridge's battery: cart_save_path when it exists, else
## wherever this save_id already has a file (the per-core layout, or another
## system's folder), else cart_save_path. Moves nothing, so a running core's path
## stays valid.
static func resolve_cart_save(systemid: String, core_name: String, rom_path: String,
		save_id: String) -> String:
	# No fallback through the other layouts: an .srm found there is a whole
	# SAVE_RAM block, and handed on as a medium's file it would be read into the
	# EEPROM. The migration splits those.
	if has_media_saves(systemid):
		return cart_save_path(systemid, core_name, rom_path, save_id)
	return _resolve(cart_save_path(systemid, core_name, rom_path, save_id),
		core_name, game_stem(rom_path), save_id + ".srm")


## save/carts/<systemid>/<expansion_id>/<expansion_id>.srm — the battery inside an
## EXPANSION UNIT rather than in whatever medium is loaded with it. `systemid` is
## the unit's host.
##
## The BS-X cartridge is the case: its 32 KB holds the player's name and town,
## and that belongs to the CART. Keyed off the medium instead, every memory pack
## looked like a different BS-X and the shell asked for a new name each time one
## was swapped in. Deliberately independent of rom_path for the same reason --
## the pack IS the rom_path here.
## The real-time clock kept beside a battery file: <save_id>.<core>.rtc. Keyed by
## core, unlike the battery, because each core lays its clock out its own way.
## "" when there is no battery.
static func rtc_path(sram_path: String, core_name: String) -> String:
	if sram_path.is_empty() or core_name.is_empty():
		return ""
	return "%s.%s.rtc" % [sram_path.get_basename(), core_name]


static func unit_save_path(systemid: String, core_name: String, expansion_id: String) -> String:
	var dir := system_save_dir(systemid, core_name)
	return "" if dir.is_empty() else dir.path_join(expansion_id).path_join(expansion_id + ".srm")


static func resolve_unit_save(systemid: String, core_name: String, expansion_id: String) -> String:
	return _resolve(unit_save_path(systemid, core_name, expansion_id),
		core_name, expansion_id, expansion_id + ".srm")


static func _resolve(canonical: String, core_name: String, dir_name: String,
		file_name: String) -> String:
	if canonical.is_empty() or FileAccess.file_exists(canonical):
		return canonical
	if not core_name.is_empty():
		var legacy := core_save_dir(core_name).path_join(dir_name).path_join(file_name)
		if FileAccess.file_exists(legacy):
			return legacy
	var root := carts_root()
	if DirAccess.dir_exists_absolute(root):
		for sys: String in DirAccess.get_directories_at(root):
			var elsewhere := root.path_join(sys).path_join(dir_name).path_join(file_name)
			if FileAccess.file_exists(elsewhere):
				return elsewhere
	return canonical


## save/memcards/<family> — every card belonging to one console family.
static func cards_dir(family: String) -> String:
	return CoreDownloadManager.default_core_root().path_join("save") \
		.path_join("memcards").path_join(family)


## The one image this card is. No core, no game — see the header.
static func card_save_path(family: String, card_id: String) -> String:
	var fmt := CardFormats.for_family(family)
	if fmt == null:
		return ""
	return cards_dir(family).path_join("%s.%s" % [card_id, fmt.extension()])


## A card's NAME IS ITS FILENAME, so the folder reads as a shelf of cards and can
## be managed from outside RetroXR — these are ordinary card images that any tool
## for that console opens. That makes the name the identity: renaming a card moves
## its file, and `card_id` is just the sanitised name.
##
## Strips what Windows forbids in a filename, plus the trailing dots and spaces
## it silently drops, and caps the length so a pasted essay can't produce a path
## no one can delete. Never returns "" — an all-punctuation name would otherwise
## produce a bare ".mcr".
static func sanitize_card_name(text: String) -> String:
	var out := ""
	for c in text.strip_edges():
		if c in "<>:\"/\\|?*" or c.unicode_at(0) < 32:
			continue
		out += c
	while out.ends_with(".") or out.ends_with(" "):
		out = out.substr(0, out.length() - 1)
	out = out.substr(0, 48).strip_edges()
	return out if not out.is_empty() else "MEMORY CARD"


## `base`, or `base 2`, `base 3`… until no console already has a card by that
## name. Two cards sharing a filename would share their saves.
##
## Unique across EVERY family, not just its own. Two folders genuinely cannot
## collide, but a card is matched by card_id alone across the whole room — that
## is how CardSaveOps.holder_of finds the console holding one — so two cards of
## different families sharing a name would have the "power the console off first"
## guard protecting the wrong machine.
##
## `taken` holds ids already answered to by something with no image yet (a card in
## the room that has never been seated): the disk alone cannot know those, and two
## cards spawned, the first deleted and a third spawned came out with one name.
static func unique_card_id(base: String, taken: Dictionary = {}) -> String:
	var name := sanitize_card_name(base)
	if find_card(name).is_empty() and not taken.has(name):
		return name
	var n := 2
	while not find_card("%s %d" % [name, n]).is_empty() or taken.has("%s %d" % [name, n]):
		n += 1
	return "%s %d" % [name, n]


## The card_id of every card in the room but `except` (the "memory_card" group:
## cards, VMUs, Memory Units, Controller Paks), for unique_card_id's `taken`.
static func room_card_ids(tree: SceneTree, except: Node = null) -> Dictionary:
	var out := {}
	if tree == null:
		return out
	for n: Node in tree.get_nodes_in_group("memory_card"):
		if n == except:
			continue
		var id := str(n.get("card_id")) if "card_id" in n else ""
		if not id.is_empty():
			out[id] = true
	return out


## Rename a card's image to match its new name. Returns the new card_id, or ""
## when the name is already taken — refused rather than merged, because two
## cards pointing at one file would silently share saves.
##
## A card with no image yet (never seated) has nothing to move; the new id is
## still returned so the object can adopt it.
##
## The extension is carried over from the file being moved rather than looked up,
## so this needs no family and cannot rename a card into another family's format.
static func rename_card(old_id: String, new_label: String, family := "") -> String:
	var new_id := sanitize_card_name(new_label)
	if new_id == old_id:
		return old_id
	if not find_card(new_id).is_empty():
		return ""
	var old_path := find_card(old_id, family)
	if old_path.is_empty():
		return new_id
	var new_path := old_path.get_base_dir().path_join(
		"%s.%s" % [new_id, old_path.get_extension()])
	var err := DirAccess.rename_absolute(old_path, new_path)
	if err != OK:
		push_error("[SramPaths] cannot rename card %s -> %s (%d)" % [old_path, new_path, err])
		return ""
	return new_id


## Every card that exists on disk, newest first. Entries:
##   card_id, path, label, mtime, saves (int), free (int)
##
## A card only appears once it has been seated in a powered console — that is
## when its image is written — so a freshly spawned card that has never been
## used is deliberately absent.
static func list_cards(family: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var fmt := CardFormats.for_family(family)
	var dir := cards_dir(family)
	if fmt == null or not DirAccess.dir_exists_absolute(dir):
		return out
	for fname: String in DirAccess.get_files_at(dir):
		if fname.get_extension().to_lower() != fmt.extension():
			continue
		var path := dir.path_join(fname)
		var card_id := fname.get_basename()
		var saves := 0
		var free := 0
		var f := FileAccess.open(path, FileAccess.READ)
		if f != null:
			var data := f.get_buffer(f.get_length())
			f.close()
			# Without icons: this is a shelf listing, and decoding every save's
			# animation frames to count them is the expensive half by far.
			saves = fmt.list_saves(data, false).size()
			free = fmt.free_blocks(data)
		out.append({
			"card_id": card_id,
			"path": path,
			"label": card_id,
			"mtime": FileAccess.get_modified_time(path),
			"saves": saves,
			"free": free,
		})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["mtime"]) > int(b["mtime"]))
	return out


## The existing image for a card id, or "" when it has never been seated in a
## powered console.
##
## With a family this is one exact lookup. Without one it sweeps every family's
## folder, which is what a caller holding only a card_id has to do — and is safe
## precisely because unique_card_id keeps ids unique across families.
static func find_card(card_id: String, family := "") -> String:
	if card_id.is_empty():
		return ""
	if not family.is_empty():
		var exact := card_save_path(family, card_id)
		return exact if not exact.is_empty() and FileAccess.file_exists(exact) else ""
	var root := CoreDownloadManager.default_core_root().path_join("save") \
		.path_join("memcards")
	if not DirAccess.dir_exists_absolute(root):
		return ""
	for fam: String in DirAccess.get_directories_at(root):
		var fmt := CardFormats.for_family(fam)
		if fmt == null:
			continue
		var p := root.path_join(fam).path_join("%s.%s" % [card_id, fmt.extension()])
		if FileAccess.file_exists(p):
			return p
	return ""


## The card's path, creating a formatted blank first if it has none yet. A card
## has to arrive formatted because RetroXR never boots a console's own BIOS, so
## the player has no way to format one. Never touches an image that exists.
static func ensure_card(family: String, card_id: String) -> String:
	var path := card_save_path(family, card_id)
	if path.is_empty() or FileAccess.file_exists(path):
		return path
	var fmt := CardFormats.for_family(family)
	if fmt == null:
		push_warning("[SramPaths] no card format for family '%s'; %s not created" % [family, path])
		return ""
	DirAccess.make_dir_recursive_absolute(cards_dir(family))
	if not AtomicFile.write_bytes(path, fmt.blank_image(), "SramPaths"):
		# "" and not the path: a caller that is handed a path treats the card as
		# present and formatted, and this one does not exist. Both callers
		# already read "" as "no card", which is what this is.
		push_error("[SramPaths] cannot create memory card %s" % path)
		return ""
	return path


## Move each of `sources` into `legacy_dir`, never over a file already there: a
## taken name gets " 2", " 3", ... before its extension. Returns where each one
## went; a move that fails is logged under `owner` and the file left in place.
##
## The backup-memory storages (SaturnStorage, SegaCdStorage, ThreeDoStorage) each
## set the core's files no manifest claims aside like this, and had each written
## the loop out. Only the move is shared: what each one reads back out of legacy/
## (its adopt_legacy) differs on purpose.
static func move_to_legacy(sources: Array[String], legacy_dir: String,
		owner: String) -> Array[String]:
	var moved: Array[String] = []
	for src: String in sources:
		DirAccess.make_dir_recursive_absolute(legacy_dir)
		var file_name := src.get_file()
		var dst := legacy_dir.path_join(file_name)
		var n := 2
		while FileAccess.file_exists(dst):
			dst = legacy_dir.path_join("%s %d.%s"
				% [file_name.get_basename(), n, file_name.get_extension()])
			n += 1
		var err := DirAccess.rename_absolute(src, dst)
		if err == OK:
			moved.append(dst)
		else:
			push_warning("%s cannot set %s aside as %s (error %d)"
				% [AtomicFile.tag(owner), src, dst, err])
	return moved


## Resolve the default core for a cartridge's systemid ("" when unknown).
static func core_for_systemid(systemid: String) -> String:
	if systemid.is_empty():
		return ""
	var defaults := CoreDefaults.new()
	defaults.setup(CoreDefaults.default_path())
	return defaults.get_default_core(systemid)


## Erase one .srm. Nothing keeps a copy, so both menus that offer this ask twice
## first, and neither offers it while the console holding the game is on — the
## core would write the file straight back on its next flush.
static func delete_save(systemid: String, core_name: String, rom_path: String,
		save_id: String) -> bool:
	if save_id.is_empty():
		return false
	if has_media_saves(systemid):
		# Every medium of it: a cartridge has one, but nothing must be left behind
		# for the menu to list again.
		var removed := false
		for ext: String in MEDIA_SAVE_SYSTEMS[systemid]:
			var medium := medium_save_path(systemid, rom_path, save_id, ext)
			if not medium.is_empty() and FileAccess.file_exists(medium):
				removed = DirAccess.remove_absolute(medium) == OK or removed
		return removed
	var path := resolve_cart_save(systemid, core_name, rom_path, save_id)
	if path.is_empty() or not FileAccess.file_exists(path):
		return false
	if DirAccess.remove_absolute(path) != OK:
		return false
	# Its clocks go with it: <save_id>.<core>.rtc, one per core that ran it.
	var dir := path.get_base_dir()
	var prefix := path.get_file().get_basename() + "."
	for fname: String in DirAccess.get_files_at(dir):
		if fname.get_extension() == "rtc" and fname.begins_with(prefix) \
				and not fname.trim_prefix(prefix).get_basename().contains("."):
			DirAccess.remove_absolute(dir.path_join(fname))
	return true


## Every existing .srm for this game (save recovery list). Entries:
## {save_id, path, mtime, size}, newest first.
static func list_saves(systemid: String, core_name: String, rom_path: String) -> Array:
	var out: Array = []
	var dir := cart_save_dir(systemid, core_name, rom_path)
	if dir.is_empty() or not DirAccess.dir_exists_absolute(dir):
		return out
	var exts: Array = MEDIA_SAVE_SYSTEMS.get(systemid, ["srm"])
	var seen := {}
	for fname: String in DirAccess.get_files_at(dir):
		if not exts.has(fname.get_extension().to_lower()):
			continue
		# One row per save: a medium's file is named <save_id>.<ext>, and a copy
		# set aside beside it (<save_id>.<core>.<ext>) is a save of its own.
		var save_id := fname.get_basename()
		if seen.has(save_id):
			continue
		seen[save_id] = true
		var path := dir.path_join(fname)
		out.append({
			"save_id": save_id,
			"path": path,
			"mtime": FileAccess.get_modified_time(path),
			"size": NetFileTransfer.size_of(path),
		})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["mtime"]) > int(b["mtime"]))
	return out
