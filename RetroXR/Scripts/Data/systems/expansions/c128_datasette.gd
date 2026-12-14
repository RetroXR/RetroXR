## Commodore Datasette (1530) on the C128 -- the 64's tape unit (c64_datasette.gd) and the same
## edge plug onto the CASSETTE port at the back (connector "cbm_cassette"). A unit row has
## one host, so the 128 has its own: a tape (.tap, .t64) goes under its lid and boots when no
## cartridge and no disk comes first (the BOOT rows in c128_1571.gd).
extends RefCounted

const ID := "c128_datasette"

const ROW := {
	"label": "Datasette",
	"host": "commodore_c128",
	"media": "commodore_c128",
	# The 64's disks and tapes as well: the 128 runs them in its C64 mode (vice_go64).
	"also_media": ["c64"],
	"media_kinds": [MediaForm.KIND_TAPE],
	"mount": ExpansionDefs.MOUNT_LEAD,
	# Commodore's 1530: 195 wide, 49 high, 151 deep (RetroXR-models commodore/c64/datasette).
	"size": Vector3(0.195, 0.049, 0.151),
	"loader": MediaDimensions.LOADER_TRAY,
	"lid": true,
	"lead_connector": "cbm_cassette",
	"lead_length": 0.8,
	"media_anchor": "CassetteAnchor",
	"lid_open_deg": 35.0,
	"swap_live": true,
	"body": "c1530",
	"eject_axis": Vector3(0.0, -1.0, 0.0),
	"eject_travel": 0.008,
	"unit_drive": true,
}


const BOOT := {}
