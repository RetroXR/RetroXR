## Modem Adapter — the Dreamcast's dial-up modem, in the bay at the console's
## right rear. Every console came with one in.
##
## One of the expansion units; see ExpansionCatalog for how a unit file is
## assembled into the catalog, and expansion_defs.gd for the MOUNT_* values.
extends RefCounted

const ID := "dreamcast_modem"

# The unit that fills the bay: its outer face is part of the console's right side,
# its underside part of the floor, its rear end part of the back, where LINE is.
# The bay is its own socket ("dreamcast_bay"), shared with the Broadband Adapter --
# a MOUNT_ABOVE socket holds one object, so the two swap as the Jumper Pak and the
# Expansion Pak do. Every Dreamcast grows the socket: a shell with the real bay
# places it there (the xenu.dreamcast mod), the game's own takes the unit's box into
# its right rear corner with the rear end left out (RetroSystemModelDreamcast).
#
# `size` is the real unit's bounds, the clip's tongue and the raised LINE included,
# 28.94 across x 44.85 tall x 111.85 long (RetroXR-models' sega/dreamcast/
# network-adapter, measured on a laser scan of the modem's housing), in the console's
# frame: seated by its -Y face, the underside.
#
# It comes in a fresh console (default_occupant), never on a restore, and not in the
# game's own Dreamcast, whose case has the modem molded on (seeds_unit_occupant). What it does
# is nothing the game routes: seated or not, flycast's own emulation is the modem
# (ForcedCoreOptions.ethernet_adapter turns the Broadband Adapter's off).
const ROW := {
	"label": "Modem Adapter",
	"host": "dreamcast",
	"media": "",
	"mount": ExpansionDefs.MOUNT_ABOVE,
	"socket": "dreamcast_bay",
	"size": Vector3(0.02894, 0.04485, 0.11185),
	"loader": MediaDimensions.LOADER_NONE,
	"default_occupant": true,
}


const BOOT := {}
