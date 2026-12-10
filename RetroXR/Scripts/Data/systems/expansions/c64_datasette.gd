## Commodore Datasette (C2N / 1530) -- the C64's cassette recorder, on its own cord.
##
## One of the units on a lead (ExpansionDefs.MOUNT_LEAD): it stands free beside the
## computer, and its cord ends in the edge plug that goes onto the C64's cassette
## port (connector "cbm_cassette", the 12-way edge at the back). Plugged in, it is
## the machine's tape drive: a tape game (MediaForm.KIND_TAPE, a .tap or .t64) goes
## under its lid, and the machine boots it when no cartridge and no disk comes first
## (the BOOT rows in c1541.gd). When something else boots, the tape is still in the
## Datasette for the program to load. PLAY and the other keys are a mod's shell's
## to draw; VICE presses PLAY itself when a tape goes in.
extends RefCounted

const ID := "c64_datasette"

const ROW := {
	"label": "Datasette",
	"host": "c64",
	"media": "c64",
	"media_kinds": [MediaForm.KIND_TAPE],
	"mount": ExpansionDefs.MOUNT_LEAD,
	# Commodore's 1530: 195 wide, 49 high, 151 deep (RetroXR-models commodore/c64/datasette).
	"size": Vector3(0.195, 0.049, 0.151),
	"loader": MediaDimensions.LOADER_TRAY,
	"lid": true,
	"lead_connector": "cbm_cassette",
	"lead_length": 0.8,
	# The cassette lies in its door side A up, its head edge toward the keys (+Z).
	"media_anchor": "CassetteAnchor",
	"lid_open_deg": 35.0,
	# A tape changed while the machine runs goes to VICE's Datasette, and the tape
	# stays in it whatever the machine booted (RetroSystem._attach_unit_drives).
	"swap_live": true,
	# Its own built body (UnitBody), the cassette's place and the door on it; EJECT is its
	# key, pressed 8 down.
	"body": "c1530",
	"eject_axis": Vector3(0.0, -1.0, 0.0),
	"eject_travel": 0.008,
	"unit_drive": true,
}


const BOOT := {}
