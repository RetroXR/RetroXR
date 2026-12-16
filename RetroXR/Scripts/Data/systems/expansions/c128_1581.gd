## Commodore 1581 -- the C128's 3.5-inch disk drive, on its serial cord.
##
## The 1541's way of working (c1541.gd) for the 3.5-inch disk: a .d81 (MediaForm.KIND_FLOPPY,
## the game's 3.5-inch kind) slides into its slot, swallowed whole, and comes back out by the
## EJECT button under the slot (the shell's EjectButton under EjectPivot, pressed 2 mm
## straight in); there is no lever. Its cord ends in the 6-pin DIN for the C128's SERIAL
## port; it is drive 8, and a disk changed while the machine runs goes to VICE (swap_live).
## VICE makes drive 8 a 1581 itself when a .d81 is attached (c128_1571.gd says how).
##
## Its own brick (commodore/c128/drive-psu) is not drawn: the game's 1581 runs without power
## (no PowerProfiles row). The BOOT rows are in c128_1571.gd.
extends RefCounted

const ID := "c128_1581"

const ROW := {
	"label": "1581 Disk Drive",
	"host": "commodore_c128",
	"media": "commodore_c128",
	# The 64's disks and tapes as well: the 128 runs them in its C64 mode (vice_go64).
	"also_media": ["c64"],
	"media_kinds": [MediaForm.KIND_FLOPPY],
	"mount": ExpansionDefs.MOUNT_LEAD,
	# Commodore's 1581 (RetroXR-models commodore/c128/disk-drive-1581): its GLB's bounds,
	# 140 x 63 x 232.8 (the eject button standing off the case's 230).
	"size": Vector3(0.140, 0.063, 0.2328),
	"loader": MediaDimensions.LOADER_SLOT,
	"lead_connector": "cbm_serial",
	"lead_length": 1.2,
	"media_anchor": "DiskAnchor",
	"led_node": "DriveLED",
	# UNVERIFIED, as the 1571's.
	"access_led": 0,
	# EJECT, pressed 2 mm into the front.
	"eject_travel": 0.002,
	"swap_live": true,
	"body": "c1581",
	"lead_anchor": "SerialAnchor",
	# A separate serial cable, a 6-pin DIN at both ends: its SERIAL and INTERFACE sockets (both
	# serial-bus DINs, the second for the chain) take one end, the computer's SERIAL the other.
	"lead_sockets": ["SerialAnchor", "InterfaceAnchor"],
	"unit_drive": true,
}


const BOOT := {}
