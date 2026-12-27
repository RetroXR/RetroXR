## Philips Digital Video Cartridge (22ER9956) -- the MPEG board that let a CD-i play Video CDs and the
## later games, in the bay behind the plate on the back of the 210, the 220 and the 470 and under the
## 450's cover (RetroSystemModelCdiPlayer places its socket, "cdi_dvc"). The plate goes back over it.
##
## Shown only: neither CD-i core has a cartridge to add, so a disc runs, or does not, the same with it
## in or out.
extends RefCounted

const ID := "philips_dvc"

const ROW := {
	"label": "Digital Video Cartridge",
	"host": "cdi",
	"mount": ExpansionDefs.MOUNT_ABOVE,
	"socket": "cdi_dvc",
	# RetroXR-models philips/cd-i/dvc: its GLB's bounds.
	"size": Vector3(0.1292, 0.0258, 0.101),
	"loader": MediaDimensions.LOADER_NONE,
	"body": "cdi_dvc",
	"under_cover": true,
}


const BOOT := {}
