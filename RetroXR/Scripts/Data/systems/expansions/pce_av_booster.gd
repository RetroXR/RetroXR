## AV Booster — NEC's PI-AD2, the original PC Engine's composite A/V jacks.
##
## One of the expansion units; see ExpansionCatalog for how a unit file is assembled
## into the catalog, and expansion_defs.gd for the MOUNT_* values.
extends RefCounted

const ID := "pce_av_booster"

# The original PC Engine (PI-TG001) has RF OUT and nothing else; the AV Booster plugs
# into its EXT BUS at the back and puts its picture and sound out of three phono jacks:
# VIDEO, AUDIO L (marked MONO) and AUDIO R. The EXT BUS carries the composite video and
# the CPU's stereo sound (pce.nesdev.org's EXT BUS pinout: CompV, Audio-L and Audio-R;
# Audio-C is only mixed into the console's own mono RF output), so the booster is the
# original PC Engine heard in stereo. With it in, the
# set is cabled to the booster (ExpansionDockAv) and the console's RF OUT carries
# nothing here. It takes no media and runs off the console.
#
# It goes into the console's own socket "pce_ext_bus" (RetroSystem builds it, the
# model places it: configure_unit_socket; a model whose console has no EXT BUS -- the
# TurboGrafx-16, whose rear expansion port is another connector -- says
# has_unit_socket("pce_ext_bus") false and grows none). The CD-ROM²'s Interface Unit
# takes the same EXT BUS, so the two share `bus`: a console docked in one takes no
# other (SystemExpansions.bus_taken).
#
# The plain box: a card's frame (RetroSystem seats it through the back, its +Y out of
# the console), its three jacks on the face that stands out. A mod dresses it
# (override_expansion_shell: shell, size, `dock_av` with each jack's `at` or a
# "<name>Port" empty), as xenu.pcecd dresses pc_engine_cd.
const ROW := {
	"label": "AV Booster",
	"host": "tg16",
	"mount": ExpansionDefs.MOUNT_ABOVE,
	"socket": "pce_ext_bus",
	"bus": "pce_ext_bus",
	"size": Vector3(0.110, 0.030, 0.025),
	"loader": MediaDimensions.LOADER_NONE,
	"dock_av": {
		"VideoOut": {"connector": "composite_plug", "channel": "video"},
		# The white jack is marked L (MONO): on the hardware, a lead in it alone carries
		# both channels. The game does not model that for a stereo source's jacks (AvSource
		# plays a lone L cord on its one speaker), so here, as on any stereo console, the
		# white cord alone is the left channel.
		"AudioLOut": {"connector": "composite_plug", "channel": "audio_l"},
		"AudioROut": {"connector": "composite_plug", "channel": "audio_r"},
	},
}


const BOOT := {}
