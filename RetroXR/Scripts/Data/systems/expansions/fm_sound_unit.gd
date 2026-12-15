## FM Sound Unit (FM-70) — Sega's YM2413 add-on for the Mark III (Japan, 1987).
##
## The real unit sits on the left of the Mark III's top, its two hooks down in the
## console's air vents, and joins the console by its FLAT CABLE into the Mark III's
## front expansion slot (a 50-way card edge under a cover). A short pigtail out of
## its side takes the console's own A/V OUT (a 5-pin DIN into the Mark III's AV
## jack), and the picture with the FM sound mixed in comes out of the unit's own
## 5-pin DIN socket, VIDEO OUT, on its back (Sega's SD-80 cord, or the Telecon
## Pack); the console's RF out still carries the picture and the PSG sound, without
## the FM. No switch, no lamp, no supply of its own. (Sega's leaflet; Sega Retro;
## RetroXR-models sega/master-system/fm-sound-unit/research/notes.md.)
##
## The game has no Mark III: its Master System is the US console, whose expansion
## port is underneath. So the unit stands on its own and joins the console by its
## flat cable (MOUNT_LEAD, `lead_connector` "sms_expansion"): the plug seats in the
## console's expansion socket (SystemExpansions.build_lead_sockets; the default
## model puts it on the back panel) and that binds the unit, which is what makes
## the console a Mark III with FM. It used to be a MOUNT_CARTRIDGE unit with a
## cartridge slot of its own, which the hardware never had (2026-12-15).
##
## VIDEO OUT is one more output of the console while the unit is joined to it
## (`dock_av`, `dock_av_adds`): the 5-pin DIN takes the game's 5-pin DIN A/V lead
## ("pce_av_plug": a DIN 5 at 180 degrees, as the SD-80 is), and the console's own
## outputs keep carrying, as the Mark III's RF does. The pigtail into the console's
## A/V OUT is not drawn, so that socket stays free. The core's one stream carries
## the FM on every output, where the real RF had none.
##
## The FM chip is a core option, not a core or a ROM: ForcedCoreOptions.fm_sound_unit
## pins genesis_plus_gx_ym2413 "enabled" with the unit joined and "disabled" without
## it. genesis_plus_gx reads it at load, so a unit plugged in or pulled out while the
## console runs counts at the next power-on, and the console says so (`read_at_load`,
## SystemExpansions._notice_adapter_change).
##
## One of the expansion units; see ExpansionCatalog for how a unit file is
## assembled into the catalog, and expansion_defs.gd for the MOUNT_* values.
extends RefCounted

const ID := "fm_sound_unit"

const ROW := {
	"label": "FM Sound Unit",
	"host": "mastersystem",
	"mount": ExpansionDefs.MOUNT_LEAD,
	# RetroXR-models sega/master-system/fm-sound-unit: its GLB's bounds, 119.9 x 39.0 x
	# 98.5 mm with the wing, the hooks and the pigtail's collar (every size an estimate from
	# photographs: the box 110 wide, scaled by its flat cable's 50 conductors).
	"size": Vector3(0.1199, 0.039, 0.0985),
	"loader": MediaDimensions.LOADER_NONE,
	"lead_connector": "sms_expansion",
	# The flat cable is short on the hardware (it folds over the Mark III's front edge);
	# here it has to reach the console's socket from wherever the unit stands.
	"lead_length": 0.35,
	"lead_anchor": "CableAnchor",
	"dock_av": {
		"VideoOut": {"connector": "pce_av_plug"},
	},
	"dock_av_adds": true,
	"read_at_load": true,
}


const BOOT := {
	# VERIFIED shape: the unit carries no medium. The game is the console's own
	# cartridge; the FM chip is ForcedCoreOptions.fm_sound_unit's pinned option.
	"mastersystem|fm_sound_unit": {
		"core": "genesis_plus_gx",
		"roms": ["host"],
	},
}
