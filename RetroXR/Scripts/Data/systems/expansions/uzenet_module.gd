## Uzenet module V2.0 -- the Uzebox's Wi-Fi and memory board, standing on the EXT header.
##
## Shown only: the core (uzem) has no network and no extra memory for it, so a game runs the
## same with the module on or off. RetroSystemModelUzebox places its socket ("uzebox_ext").
extends RefCounted

const ID := "uzenet_module"

const ROW := {
	"label": "Uzenet Module",
	"host": "uzebox",
	"mount": ExpansionDefs.MOUNT_ABOVE,
	"socket": "uzebox_ext",
	# RetroXR-models uzebox/uzebox/uzenet-module: its GLB's bounds.
	"size": Vector3(0.01802, 0.0165, 0.0405),
	"loader": MediaDimensions.LOADER_NONE,
	"body": "uzenet_module",
}


const BOOT := {}
