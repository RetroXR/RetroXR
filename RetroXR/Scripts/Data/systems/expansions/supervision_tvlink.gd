## The TV-Link (Watara 9307) -- the cradle that puts the Supervision's picture on a television.
##
## Its connection cartridge (supervision_tvlink_adaptor.gd) goes in the handheld's slot and its cable in CONNECT SUPERVISION on
## the back of this; the game card goes in here, label down, under the front. VIDEO and AUDIO on the back then carry the game
## (`dock_av`) while this has power: four AA cells of its own or an adapter in DC 9V (PowerProfiles).
##
## RF OUTPUT and COMM are drawn and carry nothing, and the OFF/ON slide does not move.
extends RefCounted

const ID := "supervision_tvlink"

const ROW := {
	"label": "Supervision TV-Link",
	"host": "supervision",
	"media": "supervision",
	"mount": ExpansionDefs.MOUNT_LEAD,
	# RetroXR-models watara/supervision/tv-link: its GLB's bounds.
	"size": Vector3(0.1686, 0.0819, 0.2498),
	"loader": MediaDimensions.LOADER_SLOT,
	"slot_pull_out": true,
	"joined_by": "supervision_tvlink_adaptor",
	"lead_socket": "supervision_tvlink",
	"lead_socket_anchor": "ConnectPort",
	"media_anchor": "CardMiddle",
	"eject_axis": Vector3(0.0, 0.0, -1.0),
	"eject_travel": 0.0,
	"dock_av": {
		"Video": {"connector": "composite_plug", "channel": "video"},
		"Audio": {"connector": "composite_plug", "channel": "audio_l"},
	},
	# The cradle is hollow, the card's slot and the battery bay are open: a box for each solid part, in the shell's frame (m).
	"boxes": [
		AABB(Vector3(-0.084, 0.020, -0.132), Vector3(0.168, 0.0091, 0.2497)),
		AABB(Vector3(-0.084, 0.0026, -0.132), Vector3(0.0535, 0.0174, 0.1899)),
		AABB(Vector3(0.0305, 0.0026, -0.132), Vector3(0.0535, 0.0174, 0.1899)),
		AABB(Vector3(-0.0305, 0.0026, -0.132), Vector3(0.061, 0.0174, 0.0385)),
		AABB(Vector3(-0.0305, 0.0026, -0.0335), Vector3(0.061, 0.0174, 0.0914)),
		AABB(Vector3(-0.084, 0.009, 0.0579), Vector3(0.054, 0.011, 0.042)),
		AABB(Vector3(0.030, 0.009, 0.0579), Vector3(0.054, 0.011, 0.042)),
		AABB(Vector3(-0.084, 0.029, -0.006), Vector3(0.028, 0.022, 0.104)),
		AABB(Vector3(0.056, 0.029, -0.006), Vector3(0.028, 0.022, 0.104)),
		AABB(Vector3(-0.056, 0.029, 0.093), Vector3(0.112, 0.016, 0.0245)),
		AABB(Vector3(-0.084, 0.029, -0.132), Vector3(0.168, 0.018, 0.085)),
		AABB(Vector3(-0.084, 0.047, -0.132), Vector3(0.168, 0.018, 0.050)),
		AABB(Vector3(-0.050, 0.0, -0.100), Vector3(0.014, 0.0026, 0.014)),
		AABB(Vector3(0.036, 0.0, -0.100), Vector3(0.014, 0.0026, 0.014)),
		AABB(Vector3(-0.050, 0.0, 0.028), Vector3(0.014, 0.0026, 0.014)),
		AABB(Vector3(0.036, 0.0, 0.028), Vector3(0.014, 0.0026, 0.014)),
	],
	"body": "supervision_tvlink",
}


const BOOT := {
	"supervision|supervision_tvlink_adaptor|supervision_tvlink": {"roms": ["expansion_media:supervision_tvlink", "host"]},
}
