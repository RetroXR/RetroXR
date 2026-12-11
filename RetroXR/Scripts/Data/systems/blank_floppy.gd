## BlankFloppy — a formatted, empty floppy disk image the player can put in a PC's drive and save to (docs/dev/pc.md).
##
## A raw FAT12 image, the layout DOS formats a disk with, so dosbox_pure mounts it as a floppy by its size (.img). The two
## sizes are the two drives the modular PC has: the 3.5 inch 1.44 MB and the 5.25 inch 1.2 MB disk. The image is the
## standard geometry for each, byte for byte what `format a:` makes except for the volume serial and the OEM name.
##
## Pure functions over bytes and a folder: nothing in the tree.
class_name BlankFloppy
extends RefCounted

const PREFIX := "pc_blank_floppy:"

## kind -> geometry. `sectors` is the disk's whole size, `fat` the sectors of one FAT, `root` the root directory's entries.
const KINDS := {
	"floppy35": {"label": "Blank floppy, 3.5 inch (1.44 MB)", "sectors": 2880, "spt": 18, "heads": 2, "fat": 9, "root": 224,
		"media": 0xF0, "cluster": 1},
	"floppy525": {"label": "Blank floppy, 5.25 inch (1.2 MB)", "sectors": 2400, "spt": 15, "heads": 2, "fat": 7, "root": 224,
		"media": 0xF9, "cluster": 1},
}
const SECTOR := 512
const EXTENSION := "img"
## Where a picture-only disk lives, and what it is called (the cartridge shows its file name).
const PICTURE_DIR := "user://menu_pictures"
const PICTURE_NAMES := {"floppy35": "Blank floppy", "floppy525": "Blank 5.25 floppy"}


static func kinds() -> Array[String]:
	var out: Array[String] = []
	for k: String in KINDS:
		out.append(k)
	return out


static func label_of(kind: String) -> String:
	return str((KINDS.get(kind, {}) as Dictionary).get("label", kind))


static func size_of(kind: String) -> int:
	return int((KINDS.get(kind, {}) as Dictionary).get("sectors", 0)) * SECTOR


## The image: boot sector with its BIOS parameter block, two FATs holding only the media bytes, an empty root directory and
## zeroed data. Empty for an unknown kind.
static func image(kind: String, serial: int = 0x52585244) -> PackedByteArray:
	var g: Dictionary = KINDS.get(kind, {})
	if g.is_empty():
		return PackedByteArray()
	var img := PackedByteArray()
	img.resize(int(g["sectors"]) * SECTOR)
	img.fill(0)
	img.encode_u8(0, 0xEB)
	img.encode_u8(1, 0x3C)
	img.encode_u8(2, 0x90)
	for i in 8:
		img.encode_u8(3 + i, "RETROXR ".unicode_at(i))
	img.encode_u16(11, SECTOR)                      # bytes per sector
	img.encode_u8(13, int(g["cluster"]))            # sectors per cluster
	img.encode_u16(14, 1)                           # reserved sectors (the boot sector)
	img.encode_u8(16, 2)                            # FATs
	img.encode_u16(17, int(g["root"]))              # root directory entries
	img.encode_u16(19, int(g["sectors"]))           # total sectors
	img.encode_u8(21, int(g["media"]))              # media descriptor
	img.encode_u16(22, int(g["fat"]))               # sectors per FAT
	img.encode_u16(24, int(g["spt"]))               # sectors per track
	img.encode_u16(26, int(g["heads"]))             # heads
	img.encode_u32(28, 0)                           # hidden sectors
	img.encode_u32(32, 0)                           # total sectors (32 bit), unused below 65536
	img.encode_u8(36, 0)                            # drive number
	img.encode_u8(38, 0x29)                         # extended boot signature
	img.encode_u32(39, serial)                      # volume serial
	for i in 11:
		img.encode_u8(43 + i, "NO NAME    ".unicode_at(i))
	for i in 8:
		img.encode_u8(54 + i, "FAT12   ".unicode_at(i))
	img.encode_u8(510, 0x55)
	img.encode_u8(511, 0xAA)
	# Both FATs open with the media byte and two 0xFF, entries 0 and 1.
	for copy in 2:
		var at := (1 + copy * int(g["fat"])) * SECTOR
		img.encode_u8(at, int(g["media"]))
		img.encode_u8(at + 1, 0xFF)
		img.encode_u8(at + 2, 0xFF)
	return img


## The first "<base> N.img" in `dir` that does not exist, N from 1. Nothing is overwritten.
static func next_path(dir: String, base: String) -> String:
	var n := 1
	while true:
		var path := "%s/%s %d.%s" % [dir, base, n, EXTENSION]
		if not FileAccess.file_exists(path):
			return path
		n += 1
	return ""


## Write a fresh blank disk into `dir`, made if missing; "" when it cannot be written (logged).
static func create_in(dir: String, kind: String) -> String:
	var bytes := image(kind)
	if bytes.is_empty():
		push_warning("[BlankFloppy] no such disk kind '%s'" % kind)
		return ""
	var err := DirAccess.make_dir_recursive_absolute(dir)
	if err != OK:
		push_warning("[BlankFloppy] cannot make %s (error %d)" % [dir, err])
		return ""
	var path := next_path(dir, "Blank floppy" if kind == "floppy35" else "Blank 5.25 floppy")
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_warning("[BlankFloppy] cannot write %s (error %d)" % [path, FileAccess.get_open_error()])
		return ""
	f.store_buffer(bytes)
	f.close()
	print("[BlankFloppy] wrote %s (%d bytes)" % [path, bytes.size()])
	return path


## A disk of `kind` made only to be PICTURED (a menu tile's picture or its standing model, MenuThumbBaker): written once into the game's own
## scratch folder, never the player's ROM folder, so looking at the menu makes no disk. "" for an unknown kind or when it cannot be written.
static func picture_file(kind: String) -> String:
	var bytes := image(kind)
	if bytes.is_empty():
		return ""
	var dir := ProjectSettings.globalize_path(PICTURE_DIR)
	if DirAccess.make_dir_recursive_absolute(dir) != OK:
		push_warning("[BlankFloppy] cannot make %s for the menu's pictures" % dir)
		return ""
	var path := dir.path_join("%s.%s" % [PICTURE_NAMES.get(kind, kind), EXTENSION])
	if not FileAccess.file_exists(path):
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f == null:
			push_warning("[BlankFloppy] cannot write %s (error %d)" % [path, FileAccess.get_open_error()])
			return ""
		f.store_buffer(bytes)
		f.close()
	return path


## The folder a systemid's disks live in: its ROM folder under the data root.
static func folder_for(systemid: String) -> String:
	return DataPaths.media_root("roms/%s" % systemid)


static func token(kind: String, systemid: String) -> String:
	return "%s%s:%s" % [PREFIX, kind, systemid]
