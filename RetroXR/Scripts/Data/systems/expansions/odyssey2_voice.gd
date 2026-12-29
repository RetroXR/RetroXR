## The Voice of Odyssey 2 — a speech module in the cartridge slot, with a cartridge slot of its own on top.
##
## One of the expansion units; see ExpansionCatalog for how a unit file is
## assembled into the catalog, and expansion_defs.gd for the MOUNT_* values.
extends RefCounted

const ID := "odyssey2_voice"

# o2em always emulates it, playing recorded speech from the WAV files in its system
# folder's `voice`; without them it is silent, which launch_notices says at power-on.
# What the unit decides is o2em_voice_volume: its own slider while it is there, 0
# without it (ForcedCoreOptions.odyssey2_voice), read while a game runs.
const ROW := {
	"label": "The Voice",
	"host": "odyssey2",
	"media": "odyssey2",
	"mount": ExpansionDefs.MOUNT_CARTRIDGE,
	# The stand-in's: clear of the console's POWER key, which the real one (348 mm wide) has a funnel over.
	"size": Vector3(0.150, 0.1125, 0.163),
	"loader": MediaDimensions.LOADER_NONE,
	"label_front": true,
	"slide_travel": 0.046,
}


const BOOT := {
	"odyssey2|odyssey2_voice": {
		"core": "o2em",
		"roms": ["expansion:odyssey2_voice"],
	},
}
