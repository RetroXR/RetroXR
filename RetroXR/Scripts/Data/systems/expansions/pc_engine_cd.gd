## CD-ROM² — the Interface Unit the PC Engine docks into.
##
## One of the eleven expansion units; see ExpansionCatalog for how a unit file
## is assembled into the catalog, and expansion_defs.gd for the MOUNT_* values.
extends RefCounted

const ID := "pc_engine_cd"

# The Interface Unit the console docks into sideways. Drawn as a base here
# for the same reason everything else is: one relation, one direction.
const ROW := {
	"label": "CD-ROM²",
	"host": "tg16",
	"media": "tg-cd",
	"mount": ExpansionDefs.MOUNT_BELOW,
	"size": Vector3(0.26, 0.09, 0.22),
	"loader": MediaDimensions.LOADER_TRAY,
	# The PC Engine's EXT BUS, which the AV Booster takes too: a console docked here
	# takes no booster, and one with a booster in does not dock (ExpansionCatalog `bus`).
	"bus": "pce_ext_bus",
	# With the console docked, the set is cabled to the unit (ExpansionDockAv): the
	# Interface Unit IFU-30's VIDEO and AUDIO L / R phono jacks on its back, which carry
	# the console's picture and the stereo sound of both, and the console's own RF OUT
	# carries nothing. The plain box wears them on its back. A mod's shell gives each
	# market's own: the TurboGrafx-CD base has the same three jacks, the SUPER CD-ROM² the
	# PC Engine's 5-pin DIN AV OUT ("pce_av_plug").
	"dock_av": {
		"VideoOut": {"connector": "composite_plug", "channel": "video"},
		"AudioLOut": {"connector": "composite_plug", "channel": "audio_l"},
		"AudioROut": {"connector": "composite_plug", "channel": "audio_r"},
	},
}


const BOOT := {
	# UNVERIFIED. The System Card goes in the console's own slot and the game is
	# on the CD.
	"tg16|pc_engine_cd": {
		"core": "mednafen_pce",
		"roms": ["expansion:pc_engine_cd"],
	},
}
