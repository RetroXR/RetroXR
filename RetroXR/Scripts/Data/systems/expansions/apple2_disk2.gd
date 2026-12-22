## Apple Disk II -- the Apple IIe's 5.25-inch floppy drive, on its ribbon cable.
##
## It is drive 1 on the IIe's Disk II card: its ribbon goes through the first of the two
## openings in the computer's back (connector "apple2_disk_1") and it runs off the computer,
## with no supply of its own. A disk (MediaForm.KIND_FLOPPY_525: .dsk, .do, .po, .nib, .woz)
## changed while the machine runs goes to AppleWin through its disk control (swap_live).
##
## The second drive (apple2_disk2_second.gd) is a unit of its own on the card's other header. With a
## disk in each, AppleWin is handed an M3U of the two whose "(MD)" name puts the second in its
## DRIVE_2 (ExpansionLaunch.write_drive_list, `drive_list`). Its disk control moves one drive,
## drive 1, so a disk changed in the second waits for the next power-on.
extends RefCounted

const ID := "apple2_disk2"

const ROW := {
	"label": "Disk II (Drive 1)",
	"host": "apple2",
	"media": "apple2",
	"media_kinds": [MediaForm.KIND_FLOPPY_525],
	"mount": ExpansionDefs.MOUNT_LEAD,
	# A2M0003: 155.6 wide, 95.6 high on its feet, 219 deep (RetroXR-models apple/apple2/disk-drive).
	"size": Vector3(0.1556, 0.0956, 0.219),
	"loader": MediaDimensions.LOADER_SLOT,
	"lead_connector": "apple2_disk_1",
	"lead_length": 0.9,
	"lead_anchor": "CordExit",
	"media_anchor": "DiskAnchor",
	# The door hangs over the slot when shut: from its open pose a quarter turn down about
	# its pins while they slide 10.8 mm forward.
	"lever_node": "DoorPivot",
	"lever_axis": Vector3(1, 0, 0),
	"lever_closed_deg": 90.0,
	"lever_closed_move": Vector3(0.0, 0.0, 0.0108),
	"led_node": "ActivityLED",
	"swap_live": true,
	"body": "disk_ii",
}


const BOOT := {
	"apple2|apple2_disk2": {
		"roms": ["expansion_media:apple2_disk2"],
	},
	"apple2|apple2_disk2_second": {
		"roms": ["expansion_media:apple2_disk2_second"],
	},
	"apple2|apple2_disk2|apple2_disk2_second": {
		"roms": ["expansion_media:apple2_disk2", "expansion_media:apple2_disk2_second"],
		"drive_list": true,
	},
}
