## Sony SDC-500 "Bitcorder" -- a data recorder for the MSX, on its lead to TAPE.
##
## The lead's 8-pin DIN goes in the computer; its three phone plugs stay in the recorder's LOAD,
## SAVE and REMOTE. blueMSX takes a tape (.cas) only as its content, so one put in while the
## machine runs is read at the next power-on, and a disk in the drive goes first (MsxMachine).
## The program is started by typing, as on the real one: RUN"CAS:", BLOAD"CAS:",R or CLOAD.
##
## Its keys but STOP/EJECT are drawn. It has no supply here: it ran on four cells as well as on
## its adapter, and the computer reads the tape either way.
extends RefCounted

const ID := "sony_sdc500"

const ROW := {
	"label": "Sony SDC-500 Data Recorder",
	"host": "msx",
	"media": "msx",
	"media_kinds": [MediaForm.KIND_TAPE],
	"mount": ExpansionDefs.MOUNT_LEAD,
	# RetroXR-models sony/msx/recorder: 140 wide, 49 high, 177.45 deep.
	"size": Vector3(0.140, 0.049, 0.17745),
	"loader": MediaDimensions.LOADER_TRAY,
	"lid": true,
	"lead_connector": "msx_tape",
	"lead_length": 1.2,
	"media_anchor": "CassetteAnchor",
	"lid_open_deg": 85.0,
	"swap_live": true,
	"body": "sony_sdc500",
	"eject_axis": Vector3(0.0, -0.9939, -0.1105),
	"eject_travel": 0.004,
}


const BOOT := {
	"msx|sony_sdc500": {"roms": ["host", "expansion_media:sony_sdc500"]},
	"msx|sony_hbd50_interface|sony_sdc500": {"roms": ["host", "expansion_media:sony_sdc500"]},
}
