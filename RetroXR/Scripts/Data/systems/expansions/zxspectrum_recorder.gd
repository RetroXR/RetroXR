## A cassette recorder on the ZX Spectrum: its earphone lead in the computer's EAR.
##
## The ZX81's (zx81_recorder.gd) on the Spectrum: a unit row has one host. Fuse has disk
## control, so a tape changed while the computer runs goes in at once, and LOAD "" finds it.
extends RefCounted

const ID := "zxspectrum_recorder"

const ROW := {
	"label": "Cassette Recorder",
	"host": "zxspectrum",
	"media": "zxspectrum",
	"media_kinds": [MediaForm.KIND_TAPE],
	"mount": ExpansionDefs.MOUNT_LEAD,
	"size": Vector3(0.145, 0.048, 0.235),
	"loader": MediaDimensions.LOADER_TRAY,
	"lid": true,
	"lead_connector": "zx_ear",
	"lead_length": 0.9,
	"media_anchor": "CassetteAnchor",
	"lid_open_deg": 35.0,
	"swap_live": true,
	"body": "cassette_recorder",
	"eject_axis": Vector3(0.0, -1.0, 0.0),
	"eject_travel": 0.006,
}


const BOOT := {
	"zxspectrum|zxspectrum_recorder": {"roms": ["expansion_media:zxspectrum_recorder"]},
}
