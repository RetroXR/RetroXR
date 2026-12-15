## Commodore A520 -- the Amiga 500's TV modulator, on the computer's RGB port.
##
## A box that goes straight onto the A500's RGB port (row `socket` "amiga_rgb":
## RetroSystemModelAmiga500 places it with its RGBAnchor on the computer's) and stands behind
## the computer. Its VIDEO OUT phono is one more output of the computer (`dock_av`,
## `dock_av_adds`): composite video to a set, while the A500's own VIDEO and AUDIO jacks
## keep working. Its AUDIO IN and RF OUT are drawn and carry nothing (the game's dock has
## no RF socket; a set takes the A500's sound from its own audio jacks), and the L/H channel
## switch is drawn at L. Seating it changes nothing in the core.
extends RefCounted

const ID := "amiga_a520"

const ROW := {
	"label": "A520 TV Modulator",
	"host": "amiga",
	"mount": ExpansionDefs.MOUNT_ABOVE,
	"socket": "amiga_rgb",
	# RetroXR-models commodore/amiga500/a520: its GLB's bounds, 58 x 30.25 x 142.47.
	"size": Vector3(0.058, 0.03025, 0.14247),
	"loader": MediaDimensions.LOADER_NONE,
	"body": "amiga_a520",
	"dock_av": {
		"VideoOut": {"connector": "composite_plug", "channel": "video", "at": Vector3(0.03025, 0.0197, -0.0459)},
	},
	"dock_av_adds": true,
}


const BOOT := {}
