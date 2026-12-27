## Amstrad DDI-1's interface -- the half of the disc drive that goes on the CPC 464.
##
## It slides from behind onto the FLOPPY DISC edge of the computer's board (row `socket`
## "cpc_floppy_edge": the computer's model places it). AMSDOS and the disc controller are in here;
## the drive (amstrad_ddi1.gd) is only a mechanism on the end of its flat ribbon, and is on the
## computer while this is and the ribbon is in its back (`joined_by` on the drive's row).
##
## Alone it gives the computer disc commands and nothing to use them on, so a tape boots as before.
extends RefCounted

const ID := "amstrad_ddi1_interface"

const ROW := {
	"label": "Amstrad DDI-1 Interface",
	"host": "amstradcpc",
	"mount": ExpansionDefs.MOUNT_ABOVE,
	"socket": "cpc_floppy_edge",
	# RetroXR-models amstrad/cpc/disk-interface: its GLB's bounds, the ribbon's first 4 mm in them.
	"size": Vector3(0.169, 0.0712, 0.0287),
	"loader": MediaDimensions.LOADER_NONE,
	"lead_to": "amstrad_ddi1",
	"lead_connector": "amstrad_ddi1_ribbon",
	"lead_length": 0.7,
	"lead_color": Color8(132, 128, 132),
	"lead_ribbon": 8,
	"lead_anchor": "CordExit",
	"body": "amstrad_ddi1_interface",
	"read_at_load": true,
}


const BOOT := {
	"amstradcpc|amstrad_ddi1_interface": {"roms": ["host"]},
}
