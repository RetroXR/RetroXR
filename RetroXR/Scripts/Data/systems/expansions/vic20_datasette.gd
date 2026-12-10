## Commodore Datasette (VIC-1530 C2N) -- the VIC-20's cassette recorder, on its own cord.
##
## The C64's Datasette (c64_datasette.gd) on the VIC-20: the same unit and the same
## edge plug onto the cassette port at the back (connector "cbm_cassette"). A unit
## row has one host, so the VIC-20 has its own: a tape game (a .tap or .t64) goes
## under its lid and boots when no cartridge and no disk comes first (the BOOT rows in
## vic20_1541.gd). VICE (xvic) presses PLAY itself when a tape goes in.
extends RefCounted

const ID := "vic20_datasette"

const ROW := {
	"label": "Datasette",
	"host": "vic20",
	"media": "vic20",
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
	# Its own built body (UnitBody), the cassette's place and the door on it; EJECT is its
	# key, pressed 8 down.
	"body": "c1530_vic20",
	"eject_axis": Vector3(0.0, -1.0, 0.0),
	"eject_travel": 0.008,
	"unit_drive": true,
}


const BOOT := {}
