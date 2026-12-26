## MsxMachine — which MSX blueMSX is to be at this power-on, and what goes in where.
##
## blueMSX is one core with a folder of machine profiles, `<system>/Machines/<name>/config.ini`,
## and its option `bluemsx_msxtype` is taken as such a folder's name unchecked. Three facts
## decide everything here (measured on the core at 75de53a, 2026-12-24):
##
##   * A profile whose ROM files are missing loads "successfully" and then its first frame NEVER
##     RETURNS. So every ROM of a profile is looked for, by size, before its name is given.
##   * "Auto" picks an MSX2+ for any content and a Sega SC-3000 for none, and with a disk and no
##     ROMs it hangs too. An MSX machine is never left on it.
##   * The core takes one file as content. A second cartridge goes in through the option
##     `bluemsx_additional_cart` (an absolute path, read at load), and disks can be changed while
##     running only when the content was a disk. An empty drive is a .dsk that is not there: a run
##     that starts with one is given a list naming it, as the extension hands over no missing file.
##
## So the game writes profiles of its own (text alone, no ROM in them: write_profile), in the
## Sony HB-75P's slot layout, and `plan` says for the media at hand which one, with what content.
## Pure but for reading the files it asks about: the suites call it with a folder of their own.
##
## BIOS order for an MSX1: the HB-75P's own pair, a generic MSX.rom in the HB-75P's layout,
## C-BIOS. C-BIOS has no BASIC, no disk ROM and no cassette routines: cartridges only.
class_name MsxMachine
extends RefCounted

const CORE := "bluemsx"
const SYSTEM := "msx"

## The generation a machine is told to be (RetroSystem.msx_generation), and what a file says.
const GEN_AUTO := 0
const GEN_MSX1 := 1
const GEN_MSX2 := 2

## The core's own limit on `bluemsx_additional_cart` (a 256-byte buffer, copied unchecked).
const MAX_CART_PATH := 255

## Under the libretro root's temp folder, and never made: what an empty drive holds
## (BiosBoot.is_empty_media knows it by its name).
const NO_DISK_NAME := "no_disc_in_drive.dsk"
## The list that names it, which is made (write_no_disk_list).
const NO_DISK_LIST := "no_disc_in_drive.m3u"

const _K16 := 16384
const _K32 := 32768

## Where each ROM may be, best first, under the core's system folder. Found without regard to
## case, as a player's copy may be named either way.
const _HB75P_BIOS := ["Machines/MSX - Sony HB-75P/75pbios.rom"]
const _HB75P_NOTE := ["Machines/MSX - Sony HB-75P/75pnote.rom"]
const _MSX1_BIOS := ["Machines/Shared Roms/MSX.rom"]
const _MSX2_BIOS := ["Machines/Shared Roms/MSX2.rom"]
const _MSX2_EXT := ["Machines/Shared Roms/MSX2EXT.rom"]
const _CBIOS1_MAIN := ["Machines/MSX - C-BIOS/cbios_main_msx1.rom"]
const _CBIOS1_LOGO := ["Machines/MSX - C-BIOS/cbios_logo_msx1.rom"]
const _CBIOS2_MAIN := ["Machines/MSX2 - C-BIOS/cbios_main_msx2.rom"]
const _CBIOS2_LOGO := ["Machines/MSX2 - C-BIOS/cbios_logo_msx2.rom"]
const _CBIOS2_SUB := ["Machines/MSX2 - C-BIOS/cbios_sub.rom"]
## The HBD-50's own, or Philips's: both are for a WD2793 wired the Philips way (ROM type 65).
const _DISK_ROM := ["Machines/MSX - Sony HB-75P/hbd-50.rom", "Machines/Shared Roms/hbd-50.rom",
	"Machines/Shared Roms/PHILIPSDISK.rom"]

const _DATABASE := "Databases/msxromdb.xml"


# ── What a file is ────────────────────────────────────────────────────────────

## The generation `path` says it is for: its extension (.mx1, .mx2), a tag or folder that says
## so ("(MSX2)", .../msx2/), or the core's own cartridge database; else GEN_AUTO, not known.
static func generation_of(path: String, sys_dir := "") -> int:
	if path.is_empty():
		return GEN_AUTO
	match path.get_extension().to_lower():
		"mx1":
			return GEN_MSX1
		"mx2":
			return GEN_MSX2
	var name := path.get_file().to_lower()
	for tag: String in ["(msx2", "[msx2", "(msx turbo", "(msxturbo"]:
		if name.contains(tag):
			return GEN_MSX2
	for tag: String in ["(msx1)", "[msx1]", "(msx)", "[msx]"]:
		if name.contains(tag):
			return GEN_MSX1
	var folder := path.get_base_dir().get_file().to_lower()
	if folder in ["msx2", "msx2+", "msxturbor"]:
		return GEN_MSX2
	if folder == "msx1":
		return GEN_MSX1
	if not sys_dir.is_empty() and path.get_extension().to_lower() in ["rom", "ri"]:
		return _database_generation(path, sys_dir)
	return GEN_AUTO


## The database's text and file time, kept: 2 MB read once, not at every question.
static var _db_text := ""
static var _db_key := ""
static var _db_seen: Dictionary = {}

## Which of the database's sections lists this dump. Every row says <system>MSX</system>; the
## generation is the comment a section opens with.
static func _database_generation(path: String, sys_dir: String) -> int:
	var db := sys_dir.path_join(_DATABASE)
	if not FileAccess.file_exists(db) or not FileAccess.file_exists(path):
		return GEN_AUTO
	var key := "%s|%d" % [db, FileAccess.get_modified_time(db)]
	if key != _db_key:
		_db_key = key
		_db_text = FileAccess.get_file_as_string(db)
		_db_seen.clear()
	var seen_key := "%s|%d" % [path, FileAccess.get_modified_time(path)]
	if _db_seen.has(seen_key):
		return int(_db_seen[seen_key])
	var gen := GEN_AUTO
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA1)
	ctx.update(FileAccess.get_file_as_bytes(path))
	var at := _db_text.findn(ctx.finish().hex_encode())
	if at >= 0:
		var msx2 := _db_text.findn("<!-- MSX2 roms")
		gen = GEN_MSX2 if msx2 >= 0 and at > msx2 else GEN_MSX1
	_db_seen[seen_key] = gen
	return gen


# ── What is installed ─────────────────────────────────────────────────────────

## The path under `sys_dir` of the first of `candidates` that is there with `size` bytes, in the
## case it has on the disk, or "".
static func find_rom(sys_dir: String, candidates: Array, size: int) -> String:
	for rel: String in candidates:
		var found := _match_case(sys_dir, rel)
		if found.is_empty():
			continue
		var f := FileAccess.open(sys_dir.path_join(found), FileAccess.READ)
		if f == null:
			continue
		if f.get_length() == size:
			return found
		push_warning("[MSX] %s is %d bytes, not %d: not used" % [found, f.get_length(), size])
	return ""


## `rel` as it is written on the disk, or "". Always read from the folders: on Windows a file is
## there under any case, which says nothing of its own. An exact name goes before another case's.
static func _match_case(root: String, rel: String) -> String:
	var built := ""
	var parts := rel.split("/")
	for i in parts.size():
		var here := root.path_join(built) if not built.is_empty() else root
		var dir := DirAccess.open(here)
		if dir == null:
			return ""
		var names := dir.get_files() if i == parts.size() - 1 else dir.get_directories()
		var hit := parts[i] if names.has(parts[i]) else ""
		for n in names:
			if hit.is_empty() and n.to_lower() == parts[i].to_lower():
				hit = n
				break
		if hit.is_empty():
			return ""
		built = hit if built.is_empty() else built.path_join(hit)
	return built


## The machines this installation can be, best first for a file of generation `gen`, each
## {name, gen, basic, rows}: `name` the profile's folder, `basic` whether it has a real BIOS
## (BASIC, tapes, disks), `rows` its ROM and RAM lines. Every ROM a row names was found.
static func _firmware_sets(sys_dir: String, gen: int) -> Array[Dictionary]:
	var one: Array[Dictionary] = []
	var two: Array[Dictionary] = []
	var bios := find_rom(sys_dir, _HB75P_BIOS, _K32)
	if not bios.is_empty():
		var rows := ['0 0 0 4 66 "%s" ""' % bios]
		var note := find_rom(sys_dir, _HB75P_NOTE, _K16)
		if not note.is_empty():
			rows.append('0 0 4 2 39 "%s" ""' % note)
		one.append({"name": "RetroXR HB-75P", "gen": GEN_MSX1, "basic": true, "rows": rows})
	bios = find_rom(sys_dir, _MSX1_BIOS, _K32)
	if not bios.is_empty():
		one.append({"name": "RetroXR MSX", "gen": GEN_MSX1, "basic": true,
			"rows": ['0 0 0 4 66 "%s" ""' % bios]})
	bios = find_rom(sys_dir, _MSX2_BIOS, _K32)
	var ext := find_rom(sys_dir, _MSX2_EXT, _K16)
	if not bios.is_empty() and not ext.is_empty():
		two.append({"name": "RetroXR MSX2", "gen": GEN_MSX2, "basic": true,
			"rows": ['0 0 0 4 66 "%s" ""' % bios, '3 1 0 2 20 "%s" ""' % ext]})
	bios = find_rom(sys_dir, _CBIOS1_MAIN, _K32)
	var logo := find_rom(sys_dir, _CBIOS1_LOGO, _K16)
	if not bios.is_empty() and not logo.is_empty():
		one.append({"name": "RetroXR C-BIOS", "gen": GEN_MSX1, "basic": false,
			"rows": ['0 0 0 4 20 "%s" ""' % bios, '0 0 4 2 20 "%s" ""' % logo]})
	bios = find_rom(sys_dir, _CBIOS2_MAIN, _K32)
	logo = find_rom(sys_dir, _CBIOS2_LOGO, _K16)
	ext = find_rom(sys_dir, _CBIOS2_SUB, _K16)
	if not bios.is_empty() and not logo.is_empty() and not ext.is_empty():
		two.append({"name": "RetroXR MSX2 C-BIOS", "gen": GEN_MSX2, "basic": false,
			"rows": ['0 0 0 4 20 "%s" ""' % bios, '0 0 4 2 20 "%s" ""' % logo,
				'3 0 0 2 20 "%s" ""' % ext]})
	if gen == GEN_MSX2:
		two.append_array(one)
		return two
	one.append_array(two)
	return one


## Whether any machine at all can be started from what is installed.
static func has_firmware(sys_dir: String) -> bool:
	return not _firmware_sets(sys_dir, GEN_MSX1).is_empty()


# ── The plan ──────────────────────────────────────────────────────────────────

## What a machine with these media starts as. `facts`:
##   sys_dir     the core's system folder
##   slot1/slot2 the game in each cartridge slot ("" for none)
##   drive       whether a disk drive's interface is there; disk, what the drive reads
##   drive_dark  whether a disk is in a drive with no power
##   tape        the cassette in the recorder
##   generation  the player's say (GEN_*)
##   no_disk     the content of a run whose drive is empty (no_disk_list_path)
## Returns:
##   machine     the profile's name, "" when nothing may be started (`refusal` says why)
##   profile     its config.ini
##   content     the file the core is handed, "" for none
##   additional  the second cartridge's path, or ""
##   disks_live  whether disks can be changed while it runs
##   refusal     {} or {title, description, log}
##   notices     [{title, description}], said once it has started
static func plan(facts: Dictionary) -> Dictionary:
	var sys_dir := str(facts.get("sys_dir", ""))
	var drive := bool(facts.get("drive", false))
	var disk := str(facts.get("disk", "")) if drive else ""
	var tape := str(facts.get("tape", ""))
	var games: Array[String] = []
	for key: String in ["slot1", "slot2"]:
		var game := str(facts.get(key, ""))
		if not game.is_empty():
			games.append(game)
	var notices: Array[Dictionary] = []
	var out := {"machine": "", "profile": "", "content": "", "additional": "",
		"disks_live": false, "refusal": {}, "notices": notices}

	if bool(facts.get("drive_dark", false)):
		notices.append({"title": "The disk drive has no power",
			"description": "Its disk is not read until its own cord is in an outlet."})
	# One file is the core's content, and a second cartridge the option's: what does not fit is
	# left out, and said.
	if not tape.is_empty() and not disk.is_empty():
		notices.append({"title": "The disk goes first",
			"description": "With a disk in the drive, %s stays in the recorder unread." % tape.get_file()})
		tape = ""
	if not tape.is_empty() and games.size() > 1:
		notices.append({"title": "Two cartridges and a tape",
			"description": "%s stays in the recorder unread. Take a cartridge out to load it." % tape.get_file()})
		tape = ""

	var gen := int(facts.get("generation", GEN_AUTO))
	var sure := gen != GEN_AUTO
	if not sure:
		var media := games.duplicate()
		media.append_array([disk, tape])
		var said: Array[int] = []
		for path: String in media:
			said.append(generation_of(path, sys_dir))
		sure = said.has(GEN_MSX1) or said.has(GEN_MSX2)
		if said.has(GEN_MSX2):
			gen = GEN_MSX2
		elif said.has(GEN_MSX1) or (games.is_empty() and disk.is_empty() and tape.is_empty()):
			gen = GEN_MSX1
		else:
			gen = GEN_MSX2

	var sets := _firmware_sets(sys_dir, gen)
	if sets.is_empty():
		out["refusal"] = _refusal("BIOS required",
			"No MSX BIOS is installed. Get \"blueMSX machines\" in OPTIONS > Cores > BIOS / Extras.",
			"no MSX BIOS, not even C-BIOS, under %s" % sys_dir)
		return out
	var needs_basic := not disk.is_empty() or not tape.is_empty()
	var chosen: Dictionary = {}
	for candidate: Dictionary in sets:
		if needs_basic and not bool(candidate["basic"]):
			continue
		# An MSX2 file does not run on an MSX1; one nobody could place may.
		if gen == GEN_MSX2 and sure and int(candidate["gen"]) == GEN_MSX1:
			continue
		chosen = candidate
		break
	if chosen.is_empty():
		var what := "disk" if not disk.is_empty() else ("tape" if not tape.is_empty() else "game")
		var medium: String = disk if not disk.is_empty() else (tape if not tape.is_empty() else games[0])
		if gen == GEN_MSX2 and sure:
			out["refusal"] = _refusal("MSX2 BIOS required",
				"%s is for an MSX2. Add MSX2.rom and MSX2EXT.rom to blueMSX's Machines/Shared Roms." % medium.get_file(),
				"%s %s is for an MSX2 and no MSX2 BIOS is installed" % [what, medium.get_file()])
		else:
			out["refusal"] = _refusal("MSX BIOS required",
				"The free C-BIOS runs cartridges only. A %s needs a real BIOS: add MSX.rom to blueMSX's Machines/Shared Roms." % what,
				"%s %s with only C-BIOS installed: it has no BASIC, disk ROM or cassette routines" % [what, medium.get_file()])
		return out

	var disk_rom := ""
	if drive:
		disk_rom = find_rom(sys_dir, _DISK_ROM, _K16) if bool(chosen["basic"]) else ""
		if disk_rom.is_empty():
			if not disk.is_empty():
				out["refusal"] = _refusal("Disk ROM required",
					"The drive needs its ROM: add hbd-50.rom or PHILIPSDISK.rom to blueMSX's Machines/Shared Roms.",
					"disk %s and no disk ROM (hbd-50.rom, PHILIPSDISK.rom)" % disk.get_file())
				return out
			notices.append({"title": "The disk drive is not there",
				"description": "Its ROM is not installed." if bool(chosen["basic"])
					else "The free C-BIOS runs cartridges only."})
			drive = false

	var name := str(chosen["name"])
	if drive:
		name += " HBD-50"
	out["machine"] = name
	out["profile"] = _config(chosen, disk_rom)
	if not tape.is_empty():
		out["content"] = tape
		notices.append({"title": "A cassette is in the recorder",
			"description": "Type RUN\"CAS:\" and RETURN, or BLOAD\"CAS:\",R or CLOAD: its label says which."})
		if drive:
			notices.append({"title": "The drive is empty",
				"description": "A disk put in now is read at the next power-on."})
	elif drive:
		out["content"] = disk if not disk.is_empty() else str(facts.get("no_disk", ""))
		out["disks_live"] = true
	elif not games.is_empty():
		out["content"] = games.pop_front()
	if not games.is_empty():
		if games[0].to_utf8_buffer().size() > MAX_CART_PATH:
			notices.append({"title": "A cartridge is left out",
				"description": "%s: its folder and name are too long for the core." % games[0].get_file()})
			push_warning("[MSX] second cartridge left out, its path is over %d bytes: %s" % [MAX_CART_PATH, games[0]])
		else:
			out["additional"] = games[0]
	return out


static func _refusal(title: String, description: String, reason: String) -> Dictionary:
	return {"title": title, "description": description, "log": reason}


## A profile's text. An MSX1 is the HB-75P's machine: its PAL picture chip, 64 KB in slot 2, its
## cartridge slots MSX slots 1 and 3, the drive's ROM in the second. The BIOS is ROM type 66 where
## it is a real one: the core patches only that type to read a cassette.
static func _config(firmware: Dictionary, disk_rom: String) -> String:
	var msx2 := int(firmware["gen"]) == GEN_MSX2
	var rows: Array = ['0 0 0 0 84 "" ""']
	if msx2:
		rows.append('0 0 0 0 32 "" ""')
	rows.append_array(firmware["rows"])
	rows.append('3 2 0 64 22 "" ""' if msx2 else '2 0 0 8 23 "" ""')
	if not disk_rom.is_empty():
		rows.append(('3 1 2 4 65 "%s" ""' if msx2 else '3 0 2 4 65 "%s" ""') % disk_rom)
	return "\n".join([
		"[Video]", "version=%s" % ("V9938" if msx2 else "TMS9929A"),
		"vram size=%s" % ("128kB" if msx2 else "16kB"), "",
		"[CMOS]", "Enable CMOS=%d" % int(msx2), "Battery Backed=%d" % int(msx2), "",
		"[Subslotted Slots]", "slot 0=0", "slot 1=0", "slot 2=0", "slot 3=%d" % int(msx2), "",
		"[External Slots]", "slot A=1 0", "slot B=%s" % ("2 0" if msx2 else "3 0"), "",
		"[FDC]", "Count=1", "",
		"[CPU]", "Z80 Frequency=3579545Hz", "",
		"[Board]", "type=%s" % ("MSX-S1985" if msx2 else "MSX"), "",
		"[Slots]", "\n".join(rows), ""])


## Put a plan's profile where the core looks for it. False when it could not be written: the core
## must then not be started, as a machine it does not know (or half knows) hangs it.
static func write_profile(sys_dir: String, planned: Dictionary) -> bool:
	var dir := sys_dir.path_join("Machines").path_join(str(planned["machine"]))
	var path := dir.path_join("config.ini")
	var text := str(planned["profile"])
	if FileAccess.file_exists(path) and FileAccess.get_file_as_string(path) == text:
		return true
	if DirAccess.make_dir_recursive_absolute(dir) != OK:
		push_error("[MSX] cannot make %s" % dir)
		return false
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("[MSX] cannot write %s (%s)" % [path, error_string(FileAccess.get_open_error())])
		return false
	f.store_string(text)
	f.close()
	print("[MSX] machine profile written: %s" % path)
	return true


## The path an empty drive is given. Nothing is ever there, and nothing may be: a file would be
## a blank disk.
static func no_disk_path() -> String:
	return CoreDownloadManager.default_core_root().path_join("temp").path_join(NO_DISK_NAME)


static func no_disk_list_path() -> String:
	return no_disk_path().get_base_dir().path_join(NO_DISK_LIST)


## The list an empty drive starts on. False when it could not be written.
static func write_no_disk_list() -> bool:
	var path := no_disk_list_path()
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("[MSX] cannot write %s (%s)" % [path, error_string(FileAccess.get_open_error())])
		return false
	f.store_string(no_disk_path() + "\n")
	f.close()
	return true


## The one disk image to put in for `path` while running: a list's first (the core swaps images,
## not lists), "" for a list with none.
static func disk_to_insert(path: String) -> String:
	if path.is_empty():
		return no_disk_path()
	if path.get_extension().to_lower() != "m3u":
		return path
	for line in FileAccess.get_file_as_string(path).split("\n"):
		var entry := line.strip_edges()
		if entry.is_empty() or entry.begins_with("#"):
			continue
		return entry if entry.is_absolute_path() else path.get_base_dir().path_join(entry)
	return ""
