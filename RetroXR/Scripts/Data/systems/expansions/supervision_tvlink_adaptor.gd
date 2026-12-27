## The TV-Link's connection cartridge -- the half of the TV-Link that goes in the Supervision's slot.
##
## It takes the game card's place, and its cable carries the handheld to the TV-Link's base (supervision_tvlink.gd), where the
## game card goes instead. On its own it is an empty slot: the core starts with nothing.
extends RefCounted

const ID := "supervision_tvlink_adaptor"

# RetroXR-models watara/supervision/tv-link-adaptor: 56.84 wide, 65 with the board's edge, 10.6 thick. A game's middle is 3.3
# below this one's.
const ROW := {
	"label": "Supervision TV-Link Cartridge",
	"host": "supervision",
	"mount": ExpansionDefs.MOUNT_CARTRIDGE,
	"size": Vector3(0.05684, 0.065, 0.0106),
	"connector": Vector3(0.0, -0.0033, 0.0),
	"loader": MediaDimensions.LOADER_NONE,
	"lead_to": "supervision_tvlink",
	"lead_connector": "supervision_tvlink",
	"lead_anchor": "LeadExit",
	"lead_length": 0.3,
	"lead_color": Color(0.16, 0.16, 0.17),
	"body": "supervision_tvlink_adaptor",
	"read_at_load": true,
}


const BOOT := {
	"supervision|supervision_tvlink_adaptor": {"roms": ["host"]},
}
