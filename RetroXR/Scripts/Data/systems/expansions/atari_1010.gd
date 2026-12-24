## Atari 1010 -- the 800XL's program recorder, on a cable of the SIO bus.
##
## Two I/O sockets, as the 1050's, so it goes anywhere on the chain (atari_1050.gd, which has
## the BOOT rows for both). A cassette (.cas) goes under its lid, which EJECT lifts. The core
## starts a tape by itself at power-on (it holds START for the machine); one put in while the
## computer runs goes into the core's one drive (`one_drive`) and is loaded from BASIC with
## CLOAD, or by the next start. A tape loads at its real speed, minutes long
## (ForcedCoreOptions.atari800_sio: the core's fast loading does not load one). Its transport keys are drawn: the core has no PLAY to press.
extends RefCounted

const ID := "atari_1010"

const ROW := {
	"label": "Atari 1010 Program Recorder",
	"host": "atari800",
	"media": "atari800",
	"media_kinds": [MediaForm.KIND_TAPE],
	"mount": ExpansionDefs.MOUNT_LEAD,
	# RetroXR-models atari/800xl/recorder: 186.4 wide, 78.3 high, 148.1 deep.
	"size": Vector3(0.1864, 0.0783, 0.1481),
	"loader": MediaDimensions.LOADER_TRAY,
	"lid": true,
	"lead_connector": "atari_sio",
	"lead_length": 1.2,
	"media_anchor": "CassetteAnchor",
	"lid_open_deg": 26.6,
	"swap_live": true,
	"one_drive": true,
	"body": "atari_1010",
	"eject_axis": Vector3(0.0, -1.0, 0.0),
	"eject_travel": 0.006,
	"lead_anchor": "Sio1Anchor",
	"lead_sockets": ["Sio1Anchor", "Sio2Anchor"],
	"lead_chain": true,
}


const BOOT := {}
