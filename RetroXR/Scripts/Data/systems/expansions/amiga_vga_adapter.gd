## Commodore 390682-01 -- the Amiga's video adapter: a DB-23 for the computer's video port, a VGA
## HD-15 for a monitor (the 1942's lead).
##
## It goes straight onto the RGB port (row `socket` "amiga_rgb", the A520's) and its HD-15 is one
## more output of the computer (`dock_av`, `dock_av_adds`): the picture alone, on a VGA lead. The
## sound stays on the computer's own phonos. Seating it changes nothing in the core.
extends RefCounted

const ID := "amiga_vga_adapter"

const ROW := {
	"label": "390682-01 Video Adapter",
	"host": "amiga",
	"mount": ExpansionDefs.MOUNT_ABOVE,
	"socket": "amiga_rgb",
	# RetroXR-models commodore/amiga/vga-adapter: its GLB's bounds, 54.04 x 21.89 x 63.04.
	"size": Vector3(0.05404, 0.02189, 0.06304),
	# The socket is laid out for the A520's foot (RetroSystemModelAmiga500.A520_FOOT, 14 under its
	# DB-23 and 65.635 behind it): this one's is the same way from its own.
	"foot_at": Vector3(0.00125, -0.011675, -0.039715),
	"loader": MediaDimensions.LOADER_NONE,
	"body": "amiga_vga_adapter",
	"dock_av": {
		"VgaOut": {"connector": "vga_plug", "channel": "video", "at": Vector3(0.0, 0.0, -0.05744)},
	},
	"dock_av_adds": true,
}


const BOOT := {}
