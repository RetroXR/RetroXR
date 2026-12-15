## Commodore Amiga 1010 -- the Amiga's external 3.5-inch floppy drive, on its DB-23 lead.
##
## The C128 drives' arrangement (c128_1581.gd) for the Amiga: a disk (an .adf, the game's
## 3.5-inch kind) slides into its slot and comes back out by its EJECT button (the body's
## EjectButton under EjectPivot, pressed 1.5 mm straight in). Its cord ends in the DB-23
## for the computer's DISK DRIVE port (connector "amiga_disk_plug", on the A500's back and
## the A1000's), and it is DF1: the computer's own drive stays DF0, where the game boots.
##
## PUAE takes its drives from a playlist: with the 1010 plugged in and a disk in each drive
## the core is handed an M3U of the two (ExpansionLaunch.write_drive_list, `drive_list`),
## whose "(MD)" name puts each disk in its own drive (DF0, DF1), and puae_floppy_multidrive
## is pinned on (ForcedCoreOptions.puae_machine). Without the 1010 it is pinned off, so a
## bare Amiga has one drive, as it does. A disk put into or taken out of the 1010 while the
## computer runs reaches the game live on RetroXR's PUAE build (CoreSources "puae"): its
## `puae_floppy_multidrive_dc` "drive per index" makes the list's entry 1 DF1:, and the
## row's `drive_index` 1 sends ReplaceDiskImage(1, path) alone ("" takes it out;
## RetroSystem._swap_drive_unit_live), scheduled for every peer in a session. On the stock
## PUAE, whose disk control is DF0's only, it waits for the next power-on. Its BUSY lamp is
## the core's LED 4 (PUAE's DF1, libretro-uae core.c retro_led_interface).
##
## The DB-23 pass-through on its back is drawn (PassThroughAnchor): no second drive chains
## on it. It runs off the computer (no supply of its own), as the real one does.
extends RefCounted

const ID := "amiga_1010"

const ROW := {
	"label": "Amiga 1010 Disk Drive",
	"host": "amiga",
	"media": "amiga",
	"media_kinds": [MediaForm.KIND_FLOPPY],
	"mount": ExpansionDefs.MOUNT_LEAD,
	# RetroXR-models commodore/amiga/floppy-drive: its GLB's bounds, 155.6 x 69.8 x 225.4.
	"size": Vector3(0.1556, 0.0698, 0.2254),
	"loader": MediaDimensions.LOADER_SLOT,
	"lead_connector": "amiga_disk_plug",
	"lead_length": 1.0,
	"lead_anchor": "CordExit",
	"media_anchor": "DiskAnchor",
	"led_node": "BusyLED",
	"access_led": 4,
	# DF1: the drive list's entry 1 (BOOT below), swapped live on a per-drive core.
	"drive_index": 1,
	"eject_travel": 0.0015,
	"body": "amiga_1010",
}


const BOOT := {
	# DF0 the computer's disk, DF1 the 1010's; with both, one playlist puts each in its own
	# drive. Only one disk (either drive): that disk, plainly.
	"amiga|amiga_1010": {"roms": ["host", "expansion_media:amiga_1010"], "drive_list": true},
}
