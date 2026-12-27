## CpcMachine — which CPC cap32 is to be at this power-on, and what goes into its recorder and drive.
##
## cap32 has its firmware inside and starts with nothing at all in it. What the machine in the room
## is, a CPC 464, takes some care (measured on the core at 53ad3c3, 2026-12-26):
##
##   * Its option offers "464DDI", a 464 with the disc interface, and does not know it: it falls to a
##     6128. A plain "464" with a disc as content has no AMSDOS either: the ROM is chosen before the
##     core has looked at the content. But a 6128 loaded with a disc keeps AMSDOS when it is turned
##     into a 464 while it runs, which starts it again. So a machine with the interface starts as
##     `start_model` and is made `model` as soon as the core is up (ExpansionLaunch.settle_cpc).
##   * So AMSDOS needs a disc at the start. With the drive empty that is a blank one of ours
##     (blank_disc), taken out again at once: the drive then says "disc missing", as it should.
##   * The recorder and the drive are two devices behind one disk-control list. Each keeps its medium
##     while the other's changes, as long as only the list's LAST image is ever replaced (replacing
##     another reads a null name and crashes) and each opens and shuts on its own image. That is what
##     Libretro.AttachUnitImage does. The list holds MAX_IMAGES and does not check.
##   * A tape going in is typed for: |TAPE, RUN" and a key, whatever `cap32_autorun` says. A disc is
##     typed for at the start alone, and only with that on.
##
## `plan` is pure: the suites call it.
class_name CpcMachine
extends RefCounted

const CORE := "cap32"
const SYSTEM := "amstradcpc"

const MODEL_464 := "464"
const MODEL_6128 := "6128"
const MODEL_PLUS := "6128+"

## The names the two go by among AttachUnitImage's units.
const DRIVE := "cpc_drive"
const RECORDER := "cpc_recorder"

## The core's list is 20 long and it writes past the end; the blank disc has one.
const MAX_IMAGES := 18

## Under the libretro root's temp folder (BiosBoot.is_empty_media knows it by its name).
const BLANK_NAME := "no_disc_in_drive_cpc.dsk"

const _TRACKS := 40
const _SECTORS := 9
const _SECTOR_SIZE := 512


## What a machine with these media starts as. `facts`:
##   interface   whether the disc interface is on, with a drive on its cable or without
##   disc        what the drive reads ("" for nothing)
##   drive_dark  whether a disc is in a drive with no power
##   tape        the cassette in the recorder
##   other       a file that is neither (a snapshot, a GX4000 cartridge)
##   blank       the disc a machine with an empty drive starts on
## Returns:
##   start_model/model  what the core is started as, and turned into once it is up
##   content     the file the core is handed, "" for none
##   disc/tape   what is in the drive and the recorder once it is up
##   drive       whether discs can be changed while it runs
##   autorun     whether a disc's program is started by itself
##   notices     [{title, description}], said once it has started
static func plan(facts: Dictionary) -> Dictionary:
	var notices: Array[Dictionary] = []
	var out := {"start_model": MODEL_464, "model": MODEL_464, "content": "", "disc": "", "tape": "",
		"drive": bool(facts.get("interface", false)), "autorun": true, "notices": notices}
	var disc := str(facts.get("disc", ""))
	var tape := str(facts.get("tape", ""))
	var other := str(facts.get("other", ""))
	if bool(facts.get("drive_dark", false)):
		notices.append({"title": "The disc drive has no power",
			"description": "Its disc is not read until its own cord is in an outlet."})
	if not other.is_empty():
		out["content"] = other
		out["drive"] = false
		if other.get_extension().to_lower() == "cpr":
			out["start_model"] = MODEL_PLUS
			out["model"] = MODEL_PLUS
		return out
	if out["drive"]:
		out["start_model"] = MODEL_6128
		out["disc"] = disc
		out["content"] = disc if not disc.is_empty() else str(facts.get("blank", ""))
		out["autorun"] = not disc.is_empty()
	if tape.is_empty():
		return out
	# A tape put in is typed for, over whatever the disc is doing.
	if not disc.is_empty() and out["drive"]:
		notices.append({"title": "The disc goes first",
			"description": "To load %s instead, take it out of the recorder and put it back." % tape.get_file()})
	else:
		out["tape"] = tape
		if not out["drive"]:
			out["content"] = tape
	return out


## The one image to put in for `path` while running: a list's first, as the core swaps images and
## not lists. "" for a list with none.
static func image_of(path: String) -> String:
	return path if path.is_empty() else MsxMachine.disk_to_insert(path)


static func blank_path() -> String:
	return CoreDownloadManager.default_core_root().path_join("temp").path_join(BLANK_NAME)


## The blank disc, made if it is not there. "" when it could not be.
static func write_blank() -> String:
	var path := blank_path()
	var image := blank_disc()
	if FileAccess.file_exists(path) and FileAccess.get_file_as_bytes(path) == image:
		return path
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("[CPC] cannot write %s (%s)" % [path, error_string(FileAccess.get_open_error())])
		return ""
	f.store_buffer(image)
	f.close()
	return path


## A freshly formatted data disc: 40 tracks of 9 sectors, numbered from &C1, all &E5.
static func blank_disc() -> PackedByteArray:
	var track_size := 256 + _SECTORS * _SECTOR_SIZE
	var out := PackedByteArray()
	out.resize(256 + _TRACKS * track_size)
	_put(out, 0, "MV - CPCEMU Disk-File\r\nDisk-Info\r\n")
	_put(out, 34, "RetroXR blank")
	out[48] = _TRACKS
	out[49] = 1
	out.encode_u16(50, track_size)
	for t in _TRACKS:
		var at := 256 + t * track_size
		_put(out, at, "Track-Info\r\n")
		out[at + 16] = t
		out[at + 20] = 2
		out[at + 21] = _SECTORS
		out[at + 22] = 0x4E
		out[at + 23] = 0xE5
		for s in _SECTORS:
			var info := at + 24 + s * 8
			out[info] = t
			out[info + 2] = 0xC1 + s
			out[info + 3] = 2
			out.encode_u16(info + 6, _SECTOR_SIZE)
		for i in _SECTORS * _SECTOR_SIZE:
			out[at + 256 + i] = 0xE5
	return out


static func _put(into: PackedByteArray, at: int, text: String) -> void:
	var bytes := text.to_ascii_buffer()
	for i in bytes.size():
		into[at + i] = bytes[i]
