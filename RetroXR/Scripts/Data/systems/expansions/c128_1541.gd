## Commodore 1541 on the C128's serial cord -- the 64's drive (c1541.gd), which worked on the
## 128 in its C64 and its C128 modes alike. A unit row has one host, so the 128 has its own.
## It wears the 64's built body; xenu.c1541 dresses it as the 1541C.
##
## VICE takes the drive type from the image (c128_1571.gd): a .g64 is a 1541-II, but a .d64
## attached to x128 becomes the machine's default drive, the 1571, which reads every 1541
## disk. No option forces a 1541 (the core has none).
extends RefCounted

const ID := "c128_1541"

const ROW := {
	"label": "1541 Disk Drive",
	"host": "commodore_c128",
	"media": "commodore_c128",
	# The 64's disks and tapes as well: the 128 runs them in its C64 mode (vice_go64).
	"also_media": ["c64"],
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
	"access_led": 0,
	"swap_live": true,
	"body": "c1541",
	"lead_anchor": "Serial1Anchor",
	# A separate serial cable, a 6-pin DIN at both ends: either of its two SERIAL sockets
	# takes one end (UnitLead, the drive end), the computer's SERIAL the other.
	"lead_sockets": ["Serial1Anchor", "Serial2Anchor"],
	"unit_drive": true,
}


const BOOT := {}
