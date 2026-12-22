## Apple Disk II -- the Apple IIe's 5.25-inch floppy drive, on its ribbon cable.
##
## The second drive on the Disk II card (apple2_disk2.gd): the same unit, its ribbon in the other
## opening (connector "apple2_disk_2"). Its disk is read at power-on;
## with none in drive 1 it is booted there.
extends RefCounted

const ID := "apple2_disk2_second"

const ROW := {
	"label": "Disk II (Drive 2)",
	"host": "apple2",
	"media": "apple2",
	"media_kinds": [MediaForm.KIND_FLOPPY_525],
	"mount": ExpansionDefs.MOUNT_LEAD,
	# A2M0003: 155.6 wide, 95.6 high on its feet, 219 deep (RetroXR-models apple/apple2/disk-drive).
	"size": Vector3(0.1556, 0.0956, 0.219),
	"loader": MediaDimensions.LOADER_SLOT,
	"lead_connector": "apple2_disk_2",
	"lead_length": 0.9,
	"lead_anchor": "CordExit",
	"media_anchor": "DiskAnchor",
	# The door hangs over the slot when shut: from its open pose a quarter turn down about
	# its pins while they slide 14.2 mm forward.
	"lever_node": "DoorPivot",
	"lever_axis": Vector3(1, 0, 0),
	"lever_closed_deg": 90.0,
	"lever_closed_move": Vector3(0.0, 0.0, 0.0142),
	"led_node": "ActivityLED",
	"body": "disk_ii",
}

const BOOT := {}
