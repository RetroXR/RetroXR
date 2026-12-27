## Pc98Machine -- what the game tells Neko Project II kai (np2kai) about a PC-9801's drive.
##
## The core gives the disk control interface no working eject: its eject call sets a flag alone, and
## its replace call only notes a path. A disk goes in when an image is SELECTED: the core then copies
## the image's path to the drive its `np2kai_drive` option names and opens it. So a disk is put in by
## adding its path as an image and selecting it (AttachUnitImage), and taken out by selecting a path
## where nothing is, as on blueMSX (MsxMachine). Read from the core's source, libretro/libretro.c;
## not yet run on the core.
##
## The machine starts with nothing in it too: the core declares that it needs no game.
class_name Pc98Machine
extends RefCounted

const SYSTEM := "pc98"
const CORE := "np2kai"
## The name the core's drive goes by among AttachUnitImage's units.
const DRIVE := "pc98_drive"
const NO_DISK_NAME := "pc98_no_disk.d88"
## What the core opens in a floppy drive while it runs. A hard disk or a CD image on the same platform
## is read at a power-on alone.
const FLOPPIES := ["d88", "88d", "d98", "98d", "fdi", "xdf", "hdm", "dup", "2hd", "tfd", "nfd", "fdd", "hd4", "hd5", "hd9",
	"h01", "hdb", "ddb", "dd6", "dd9", "dcp", "dcu", "flp", "bin", "fim", "img", "ima"]


static func is_floppy(path: String) -> bool:
	return FLOPPIES.has(path.get_extension().to_lower())


## The path an empty drive is given. Nothing is ever there, and nothing may be.
static func no_disk_path() -> String:
	return CoreDownloadManager.default_core_root().path_join("temp").path_join(NO_DISK_NAME)


## The one disk image to put in for `path` while running: a list's first (the core swaps images, not
## lists), "" for a list with none.
static func disk_to_insert(path: String) -> String:
	return no_disk_path() if path.is_empty() else MsxMachine.disk_to_insert(path)
