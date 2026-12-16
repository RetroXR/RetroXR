## Commodore 1571 -- the C128's double-sided 5.25-inch disk drive, on its serial cord.
##
## One of the units on a lead (ExpansionDefs.MOUNT_LEAD), as the 64's 1541 (c1541.gd): it
## stands free, and its cord ends in the 6-pin DIN that goes into the C128's SERIAL port
## (connector "cbm_serial"). Plugged in, it is drive 8: a disk (a .d64 or a .d71, the
## 5.25-inch kind) slides into its slot and the turn lever turns shut behind it; a disk
## changed while the machine runs goes to VICE (x128) through its disk control (swap_live).
##
## Which drive VICE emulates: x128 has no drive-type option. It sets Drive8Type itself
## from each image it attaches (libretro-core.c autodetect_drivetype): a .d71 is a 1571,
## a .d81 a 1581, a .g64 a 1541-II, and a .d64 the machine's default drive, which on x128
## is the 1571. So this drive is a 1571 to VICE for every 5.25-inch image.
##
## The BOOT rows for the C128 with its units: the cartridge in its expansion port if there
## is one, else the disk in the drive on the serial cord (the 1571, the 1581 or the 1541),
## else the tape in the Datasette, as on the C64. No core is pinned: the console's own
## (vice_x128). What does not boot is still in its unit (`unit_drive`).
extends RefCounted

const ID := "c128_1571"

const ROW := {
	"label": "1571 Disk Drive",
	"host": "commodore_c128",
	"media": "commodore_c128",
	# The 64's disks and tapes as well: the 128 runs them in its C64 mode (vice_go64).
	"also_media": ["c64"],
	"media_kinds": [MediaForm.KIND_FLOPPY_525],
	"mount": ExpansionDefs.MOUNT_LEAD,
	# Commodore's 1571 (RetroXR-models commodore/c128/disk-drive-1571): its GLB's bounds,
	# 216 x 76 x 353.75 (the lever's grip and the inlet standing off the case's 346).
	"size": Vector3(0.216, 0.076, 0.35375),
	"loader": MediaDimensions.LOADER_SLOT,
	"lead_connector": "cbm_serial",
	"lead_length": 1.2,
	"media_anchor": "DiskAnchor",
	# The turn lever: open along the top of the slot, a quarter turn clockwise (seen from
	# the front) about +Z to hang down across it.
	"lever_node": "LeverPivot",
	"lever_axis": Vector3(0, 0, 1),
	"lever_closed_deg": -90.0,
	"led_node": "DriveLED",
	# UNVERIFIED: which of vice_x128's LEDs is drive 8's; 0 is the libretro LED
	# interface's first (as c1541.gd).
	"access_led": 0,
	"swap_live": true,
	# Its own built body (UnitBody); a new drive's cable comes in its first SERIAL socket.
	"body": "c1571",
	"lead_anchor": "Serial1Anchor",
	# A separate serial cable, a 6-pin DIN at both ends: either of its two SERIAL sockets
	# takes one end (UnitLead, the drive end), the computer's SERIAL the other.
	"lead_sockets": ["Serial1Anchor", "Serial2Anchor"],
	"unit_drive": true,
}


## Every combination of the C128's units: the disk in whichever drive is on the cord
## (the first named wins when there are two), then the tape.
const BOOT := {
	"commodore_c128|c128_1571": {"roms": ["host", "expansion_media:c128_1571"]},
	"commodore_c128|c128_1581": {"roms": ["host", "expansion_media:c128_1581"]},
	"commodore_c128|c128_1541": {"roms": ["host", "expansion_media:c128_1541"]},
	"commodore_c128|c128_datasette": {"roms": ["host", "expansion_media:c128_datasette"]},
	"commodore_c128|c128_1571|c128_datasette": {
		"roms": ["host", "expansion_media:c128_1571", "expansion_media:c128_datasette"]},
	"commodore_c128|c128_1581|c128_datasette": {
		"roms": ["host", "expansion_media:c128_1581", "expansion_media:c128_datasette"]},
	"commodore_c128|c128_1541|c128_datasette": {
		"roms": ["host", "expansion_media:c128_1541", "expansion_media:c128_datasette"]},
}
