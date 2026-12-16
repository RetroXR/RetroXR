## Commodore 1541 -- the C64's 5.25-inch disk drive, on its own serial cord.
##
## One of the units on a lead (ExpansionDefs.MOUNT_LEAD): it stands free, and its
## cord ends in the 6-pin DIN that goes into the C64's serial port (connector
## "cbm_serial"). Plugged in, it is drive 8: a disk game (MediaForm.KIND_FLOPPY_525:
## a .d64, .g64, .prg ...) slides into its slot and the door lever turns shut
## behind it. A disk changed while the machine runs goes to VICE through its disk
## control (swap_live), as a real drive's door does.
##
## The BOOT rows for the C64 with its units are here: what the machine runs is the
## cartridge in its own port if there is one, else the disk in the 1541, else the
## tape in the Datasette -- a real C64 starts a cartridge before anything else,
## and VICE autostarts whichever file it is handed. No core is pinned: the
## console's own (vice_x64sc). What does not boot is still in its unit, as on the
## real machine: once the core is up the tape goes into the Datasette and the disk
## into drive 8 (`unit_drive`), so the cartridge or BASIC can load from them.
extends RefCounted

const ID := "c1541"

const ROW := {
	"label": "1541 Disk Drive",
	"host": "c64",
	"media": "c64",
	"media_kinds": [MediaForm.KIND_FLOPPY_525],
	"mount": ExpansionDefs.MOUNT_LEAD,
	# Commodore's 1541: 200 wide, 97 high, 374 deep (RetroXR-models commodore/c64/disk-drive).
	"size": Vector3(0.200, 0.097, 0.374),
	"loader": MediaDimensions.LOADER_SLOT,
	"lead_connector": "cbm_serial",
	"lead_length": 1.2,
	"media_anchor": "DiskAnchor",
	"lever_node": "LeverPivot",
	"lever_axis": Vector3(0, 0, 1),
	"lever_closed_deg": -90.0,
	"led_node": "ActivityLED",
	# UNVERIFIED: which of vice_x64sc's LEDs is drive 8's; 0 is the libretro LED
	# interface's first.
	"access_led": 0,
	"swap_live": true,
	# Its disk stays in drive 8 whatever the machine booted: a cartridge in the 64
	# can load from it, as on the real machine (RetroSystem._attach_unit_drives).
	# Its own built body (UnitBody); a new drive's cable comes in its first SERIAL socket.
	"body": "c1541",
	"lead_anchor": "Serial1Anchor",
	# A separate serial cable, a 6-pin DIN at both ends: either of its two SERIAL sockets
	# takes one end (UnitLead, the drive end), the computer's SERIAL the other.
	"lead_sockets": ["Serial1Anchor", "Serial2Anchor"],
	"unit_drive": true,
}


const BOOT := {
	"c64|c1541": {
		"roms": ["host", "expansion_media:c1541"],
	},
	"c64|c64_datasette": {
		"roms": ["host", "expansion_media:c64_datasette"],
	},
	"c64|c1541|c64_datasette": {
		"roms": ["host", "expansion_media:c1541", "expansion_media:c64_datasette"],
	},
}
