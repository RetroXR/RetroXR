## Sinclair ZX 16K RAM -- the ZX81's memory, on its expansion edge.
##
## It slides onto the mainboard's edge at the computer's back (row `socket` "zx81_edge":
## RetroSystemModelZx81 places it by its edge connector). WORN ONLY: the 81 core always gives
## the machine 16K, and has no option for the 1K of a bare ZX81, so a tape loads with the pack
## on or off. It names no recipe (BOOT), so a stack with it boots as one without.
extends RefCounted

const ID := "zx81_ram_pack"

const ROW := {
	"label": "ZX 16K RAM",
	"host": "zx81",
	"mount": ExpansionDefs.MOUNT_ABOVE,
	"socket": "zx81_edge",
	# RetroXR-models sinclair/zx81/ram-pack: its GLB's bounds.
	"size": Vector3(0.0764, 0.0788, 0.04915),
	"loader": MediaDimensions.LOADER_NONE,
	"body": "zx81_ram_pack",
}


const BOOT := {}
