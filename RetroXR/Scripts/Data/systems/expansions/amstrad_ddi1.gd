## Amstrad DDI-1 -- the CPC 464's 3-inch disc drive, on its interface's ribbon.
##
## Its own box and its own mains cord (PowerProfiles "amstrad_ddi1"); the 34-way plug of the
## interface's ribbon goes in its back, and joins it to the computer that interface is on
## (`joined_by`). A 3-inch disc (MediaForm.KIND_FLOPPY_3: .dsk, .m3u, .sna) goes in label up under
## the flap, and the button beside the slot puts it out. A disc comes before the tape in the
## computer's own deck.
##
## The red disc lamp stays dark: cap32 reports no LED. The power switch is drawn.
extends RefCounted

const ID := "amstrad_ddi1"

const ROW := {
	"label": "Amstrad DDI-1 Disc Drive",
	"host": "amstradcpc",
	"media": "amstradcpc",
	"media_kinds": [MediaForm.KIND_FLOPPY_3],
	"mount": ExpansionDefs.MOUNT_LEAD,
	# RetroXR-models amstrad/cpc/disk-drive: 105 wide, 75 high, and from the back wall to the
	# button's face; the mains cord's relief stands out behind.
	"size": Vector3(0.105, 0.075, 0.2848),
	"loader": MediaDimensions.LOADER_SLOT,
	"joined_by": "amstrad_ddi1_interface",
	"lead_socket": "amstrad_ddi1_ribbon",
	"lead_socket_anchor": "DriveAnchor",
	"media_anchor": "DiscSeatAnchor",
	# The flap swings in and up over a disc, and the button stands 3 mm further out.
	"lever_node": "FlapPivot",
	"lever_axis": Vector3(1, 0, 0),
	"lever_closed_deg": 86.0,
	"lever_parts": [{"node": "EjectButtonPivot", "closed_move": Vector3(0.0, 0.0, 0.003)}],
	"led_node": "LampDisc",
	# No core LED: the lamp has no source.
	"access_led": -1,
	"eject_axis": Vector3(0.0, 0.0, -1.0),
	"eject_travel": 0.003,
	"swap_live": true,
	"body": "amstrad_ddi1",
}


const BOOT := {
	"amstradcpc|amstrad_ddi1_interface|amstrad_ddi1": {"roms": ["expansion_media:amstrad_ddi1", "host"]},
}
