## A cassette recorder on the ZX81: its earphone lead in the computer's EAR.
##
## Sinclair made none; any household recorder did. A tape (MediaForm: .p, .t81, .tzx, .zip)
## goes under its lid. The 81 core has no disk control, so a tape is read when the computer is
## switched on, and one put in while it runs waits for the next power-on.
extends RefCounted

const ID := "zx81_recorder"

const ROW := {
	"label": "Cassette Recorder",
	"host": "zx81",
	"media": "zx81",
	"media_kinds": [MediaForm.KIND_TAPE],
	"mount": ExpansionDefs.MOUNT_LEAD,
	"size": Vector3(0.145, 0.048, 0.235),
	"loader": MediaDimensions.LOADER_TRAY,
	"lid": true,
	"lead_connector": "zx_ear",
	"lead_length": 0.9,
	"media_anchor": "CassetteAnchor",
	"lid_open_deg": 35.0,
	"body": "cassette_recorder",
	"eject_axis": Vector3(0.0, -1.0, 0.0),
	"eject_travel": 0.006,
}


const BOOT := {
	"zx81|zx81_recorder": {"roms": ["expansion_media:zx81_recorder"]},
}
