## Commodore 1541 -- the disk drive on the VIC-20's serial cord.
##
## The C64's 1541 (c1541.gd) on the VIC-20: the same drive family (sold first as the VIC-1541)
## and the same 6-pin DIN into the serial port (connector "cbm_serial"). A unit row has
## one host, so the VIC-20 has its own. Plugged in, it is drive 8: a disk game slides
## into its slot, and a disk changed while the machine runs goes to VICE (xvic)
## through its disk control (swap_live).
##
## The BOOT rows for the VIC-20 with its units: the cartridge in its expansion port if
## there is one, else the disk in the 1541, else the tape in the Datasette, as on the
## C64. No core is pinned: the console's own (vice_xvic). What does not boot is still
## in its unit (`unit_drive`), so a cartridge or BASIC can load from it.
extends RefCounted

const ID := "vic20_1541"

const ROW := {
	"label": "1541 Disk Drive",
	"host": "vic20",
	"media": "vic20",
	"media_kinds": [MediaForm.KIND_FLOPPY_525],
	"mount": ExpansionDefs.MOUNT_LEAD,
	# Commodore's 1541: 200 wide, 97 high, 374 deep (RetroXR-models commodore/c64/disk-drive).
	"size": Vector3(0.200, 0.097, 0.374),
	"loader": MediaDimensions.LOADER_SLOT,
	"lead_connector": "cbm_serial",
	"lead_length": 1.2,
	"media_anchor": "DiskAnchor",
	# The VIC-20's drive is the early one (the VIC-1540 and the first VIC-1541s): no turn
	# lever but a flap over the slot, hung from pins at its top: popped up and swung back
	# open, pulled down flush to latch it shut behind a disk (Service Manual 1540/1541;
	# RetroXR-models commodore/c64/disk-drive, model vic20: 2.7 mm down, -27 degrees about
	# +X). A shell gives its swing; the slide is the flap's 2.7 mm.
	"lever_node": "LeverPivot",
	"lever_axis": Vector3(1, 0, 0),
	"lever_closed_deg": 0.0,
	"lever_closed_move": Vector3(0.0, -0.0027, 0.0),
	"led_node": "ActivityLED",
	# UNVERIFIED: which of vice_xvic's LEDs is drive 8's; 0 is the libretro LED
	# interface's first (as c1541.gd).
	"access_led": 0,
	"swap_live": true,
	"unit_drive": true,
}


const BOOT := {
	"vic20|vic20_1541": {
		"roms": ["host", "expansion_media:vic20_1541"],
	},
	"vic20|vic20_datasette": {
		"roms": ["host", "expansion_media:vic20_datasette"],
	},
	"vic20|vic20_1541|vic20_datasette": {
		"roms": ["host", "expansion_media:vic20_1541", "expansion_media:vic20_datasette"],
	},
}
