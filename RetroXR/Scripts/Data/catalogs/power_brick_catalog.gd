## PowerBrickCatalog — every AC adapter the game ships, as primitives sized from the
## RetroXR-models item that will replace each one (docs/dev/power.md).
##
## A row is one adapter; its `variants` are the models sold in different regions,
## keyed by RetroXR-models' own model names (usa, jpn, eur, ukv, aus, kor, asia).
## A variant is the REGION an adapter was bought in: its prongs, and for some its
## shape (the US NES-002 is a wall wart, the PAL NES-002E an in-line brick). A brick
## keeps its variant for good (it is saved); in another region's wall it goes in
## through a travel adapter, as a real one would.
##
## Row fields:
##   label      the spawn menu's row.
##   fits       systemids / model ids whose card offers it (PowerProfiles names the
##              brick too; this is the reverse lookup for the card).
##   dc_plug    the connector of its DC plug: the plug's STANDARD (Connectors), so it
##              goes into whatever takes that barrel. A variant may override it.
##   plug_mm    the DC plug's size, x y z in mm (the item's `plug` model, size_mm).
##   source     the RetroXR-models item, for the model swap (`model` once imported).
##   cord       the colour of its leads, both of them: the item's own `*_Cord` material
##              (params.py), so the rope runs on from the stub the model draws. Most are
##              black; the Wii's and the 3DS's light gray, the PSone's its blue-gray body.
##   plug_model a GLB scene for the DC plug (a mod's, override_brick), its origin the
##              face that stops against the jack, the barrel along +Z, a `CordExit` node
##              where the lead leaves. A variant may name its own.
##   variants   model name -> {form, size_mm, dc, ac?, ac_in?, dc_plug?}:
##     form       "wall_wart"  the body carries the prongs and plugs into the wall
##                "inline"     a body on the cord, its mains cord fixed
##                "inlet"      a body with a C8 inlet; a figure-eight cord feeds it (`ac_inlet` "c14": a C14, a C13 cord)
##                "dock"       the whole body is the plug (the N64's), mains cord fixed
##                "battery_pack" a charged pack, no mains side at all
##                "battery_case" cells in a bay of its own (`bay`, BatteryBay's spec),
##                             live at its plug only with every seat filled
##                "relay"      the whole body is the plug, and no mains side: live while the
##                             DC OUT of the expansion under the console it is plugged into is
##                             (ExpansionPower, DcOutlet). The Satellaview's SHVC-033.
##     size_mm    the body's x y z in mm (asset_stats.json size_mm).
##     dc / ac / ac_in  anchors in mm in the model's frame (asset_stats anchors_mm):
##                where the DC cord leaves, the mains cord leaves, the C8 inlet is.
##     model      a GLB scene the body wears instead of its box (a mod's,
##                override_brick), in the form's frame below; its `DCCordAnchor`,
##                `ACCordAnchor` and `ACInAnchor` nodes are where the cords and the inlet
##                go. The anchors are points: which way a cord leaves is the face of the
##                model's bounds it is on.
##     shape      a BrickBodyShape the primitive body is drawn as instead of a plain box
##                (the C128's 310416); a model, when one dresses it, still wins.
##     model_offset  a Transform3D the model is put at in the form's frame (the N64's
##                module, whose GLB is framed for its own build), identity if absent.
##
## Frames. A wall wart's is a wall plug's: origin on its mating face, its blades
## along +Z, the body behind (-Z). An in-line or pack body's origin is on its floor
## under its middle, long axis Z. A dock's anchors are given in that same floor frame
## (-Z the face away from the console); PowerBrick moves them onto the module, whose
## origin is the middle of that back face. These match the models' published anchors as far as
## the stats say; the import of each model is where they are checked against it.
class_name PowerBrickCatalog
extends RefCounted

## The spawn token of a brick: this + its id (+ "as:<variant>:" for a variant).
const PREFIX := "power_brick:"

## A model name's wall plug: the prongs that region's adapter has.
const VARIANT_PLUGS := {
	"usa": "nema_1_15_plug",
	"jpn": "nema_1_15_plug",
	"eur": "cee_7_16_plug",
	"kor": "cee_7_16_plug",
	"ukv": "bs_1363_plug",
	"asia": "bs_1363_plug",
	"aus": "as_3112_2pin_plug",
}

## Which model a mains region's shops sold. A region with none of an adapter's falls
## back to the first one the adapter lists.
const REGION_VARIANT := {
	"na": "usa", "jp": "jpn", "uk": "ukv", "au": "aus",
	"eu": "eur", "fr": "eur", "ch": "eur", "it": "eur", "dk": "eur", "za": "eur",
	"in": "eur", "il": "eur", "br": "eur", "cn": "aus",
}

## The region whose outlet glyph stands for a model name in the menu.
const VARIANT_REGION := {
	"usa": "na", "jpn": "jp", "eur": "eu", "kor": "eu", "ukv": "uk", "asia": "uk", "aus": "au",
}

const VARIANT_LABELS := {
	"usa": "North America", "jpn": "Japan", "eur": "Europe", "kor": "Korea",
	"ukv": "United Kingdom", "asia": "Asia", "aus": "Australia",
}


static func _wart(size: Array, dc: Array) -> Dictionary:
	return {"form": "wall_wart", "size_mm": size, "dc": dc}


static func _inline(size: Array, dc: Array, ac: Array) -> Dictionary:
	return {"form": "inline", "size_mm": size, "dc": dc, "ac": ac}


static func _inlet(size: Array, dc: Array, ac_in: Array) -> Dictionary:
	return {"form": "inlet", "size_mm": size, "dc": dc, "ac_in": ac_in}


## A variant drawn as the real part rather than a box (BrickBodyShape) when no model
## dresses it.
static func _shaped(v: Dictionary, shape: String) -> Dictionary:
	v["shape"] = shape
	return v


static var _rows_cache := {}


## The shipped rows. A function, not a const: the variants are built with helpers.
static func _shipped() -> Dictionary:
	if not _rows_cache.is_empty():
		return _rows_cache
	var nes_pal := _inline([57.0, 50.6, 114.0], [0.0, 25.0, 57.0], [0.0, 25.0, -57.0])
	var gc := _inline([67.0, 40.0, 153.0], [0.0, 20.0, 76.5], [0.0, 20.0, -76.5])
	var wii := _inline([55.0, 45.6, 171.0], [0.0, 14.0, 85.5], [0.0, 14.0, -85.5])
	var wiiu := _inline([70.0, 46.2, 185.0], [0.0, 11.0, 92.5], [0.0, 11.0, -92.5])
	# WUP-011: a small grey brick, its cord captive both ends (ESTIMATED size).
	var wiiu_pad := _inline([46.0, 28.0, 66.0], [0.0, 14.0, 33.0], [0.0, 14.0, -33.0])
	var mk2103_us := _wart([57.0, 85.0, 69.65], [-10.0, -46.5, -34.0])
	var mk2103_eu := _wart([57.0, 93.5, 74.0], [-8.0, -53.5, -38.0])
	var wap := _wart([46.0, 77.5, 39.7], [0.0, -44.5, -11.5])
	var mgb := _wart([44.0, 71.5, 57.12], [0.0, -42.0, -20.0])
	var psone := _wart([50.0, 94.5, 43.5], [0.0, -55.5, -13.5])
	_rows_cache = {
		"nes_ac_adapter": {"label": "NES AC Adapter (NES-002)", "cord": Color8(24, 24, 26), "fits": ["nes"],
			"dc_plug": "barrel_5_5x2_5", "plug_mm": [9.6, 9.6, 38.0], "source": "nintendo/nes/psu",
			"variants": {"usa": _wart([57.0, 100.5, 81.3], [0.0, -57.0, -32.0]),
				"eur": nes_pal, "ukv": nes_pal, "aus": nes_pal}},
		# The Famicom's and the Super Famicom's: one adapter, 5.5 x 2.1.
		"hvc_ac_adapter": {"label": "Famicom AC Adapter (HVC-002)", "cord": Color8(24, 24, 26), "fits": ["famicom", "sfc", "virtualboy"],
			"dc_plug": "barrel_5_5x2_1", "plug_mm": [9.6, 9.6, 38.0], "source": "nintendo/snes/psu",
			"variants": {"jpn": _wart([57.0, 96.5, 81.6], [0.0, -55.0, -32.0])}},
		# HVC-025: the Disk System drive's own, because an HVC-002 cannot run both
		# the drive and the Famicom (gametechwiki "Famicom Disk system"; maru-chang's
		# HVC parts list). The plug's 5.5 x 2.1 is UNVERIFIED.
		"hvc025_ac_adapter": {"label": "Disk Drive AC Adapter (HVC-025)", "cord": Color8(24, 24, 26),
			"fits": ["famicom", "nes"], "dc_plug": "barrel_5_5x2_1", "plug_mm": [9.6, 9.6, 38.0],
			"source": "nintendo/nes/psu-fds",
			"variants": {"jpn": _wart([57.0, 99.5, 65.12], [-10.0, -56.5, -28.0])}},
		"snes_ac_adapter": {"label": "Super NES AC Adapter (SNS-002)", "cord": Color8(24, 24, 26), "fits": ["snes", "virtualboy"],
			"dc_plug": "snes_dc_plug", "plug_mm": [10.4, 10.4, 39.0], "source": "nintendo/snes/psu",
			"variants": {"usa": _wart([57.0, 96.5, 81.3], [0.0, -55.0, -32.0])}},
		# SHVC-032: the Satellaview set's desk brick, DC 8 V 2500 mA on the Super NES's own fat plug
		# (RetroXR-models nintendo/snes/satellaview-psu). Its plug goes into the AV selector's DC IN
		# (SHVC-030), which passes it on to the Satellaview; it fits the Satellaview's DC IN as it is.
		"shvc032_ac_adapter": {"label": "Satellaview AC Adapter (SHVC-032)", "cord": Color8(24, 24, 26),
			"fits": ["sfc", "satellaview"], "dc_plug": "snes_dc_plug", "plug_mm": [11.3, 11.3, 45.7],
			"source": "nintendo/snes/satellaview-psu",
			"variants": {"jpn": _inline([66.0, 39.95, 137.0], [0.0, 14.6, 67.5], [0.0, 14.0, -69.5])}},
		# SHVC-033: the bracket that carries the Satellaview's DC OUT up into the Super Famicom's DC IN
		# (nintendo/snes/satellaview-relay). Its 5.5 x 2.1 plug is the one that seats; the body hangs
		# behind and below it, its middle at `body_at` from that plug's tip (the plug's frame, mm).
		"shvc033_relay": {"label": "Satellaview Power Relay (SHVC-033)", "fits": ["sfc", "satellaview"],
			"dc_plug": "barrel_5_5x2_1", "plug_mm": [55.1, 58.2, 44.9],
			"source": "nintendo/snes/satellaview-relay",
			"variants": {"jpn": {"form": "relay", "size_mm": [55.1, 58.2, 44.9], "body_at": [22.05, -23.8, -22.45]}}},
		# NUS-002: the whole module docks into the console's back; its mains cord is fixed.
		"n64_psu": {"label": "Nintendo 64 Power Supply (NUS-002)", "fits": ["n64"],
			"dc_plug": "n64_psu_dock", "source": "nintendo/n64/psu",
			"variants": {"usa": {"form": "dock", "size_mm": [113.64, 42.65, 73.41],
				"ac": [0.0, 21.0, -36.7]},
				"jpn": {"form": "dock", "size_mm": [113.64, 42.65, 73.41], "ac": [0.0, 21.0, -36.7]},
				"eur": {"form": "dock", "size_mm": [113.64, 42.65, 73.41], "ac": [0.0, 21.0, -36.7]},
				"ukv": {"form": "dock", "size_mm": [113.64, 42.65, 73.41], "ac": [0.0, 21.0, -36.7]}}},
		"gamecube_ac_adapter": {"label": "GameCube AC Adapter (DOL-002)", "cord": Color8(24, 24, 26), "fits": ["gc"],
			"dc_plug": "gc_dc_plug", "plug_mm": [17.8, 14.0, 56.5], "source": "nintendo/gamecube/psu",
			"variants": {"usa": gc, "jpn": gc, "eur": gc, "ukv": gc, "aus": gc}},
		"wii_ac_adapter": {"label": "Wii AC Adapter (RVL-002)", "cord": Color8(200, 200, 198), "fits": ["wii"],
			"dc_plug": "wii_dc_plug", "plug_mm": [13.1, 17.5, 53.0], "source": "nintendo/wii/psu",
			"variants": {"usa": wii, "jpn": wii, "eur": wii, "ukv": wii, "aus": wii, "kor": wii}},
		# WUP-002: case 70 x 45 x 148 (an unsourced fan page, checked against a photo),
		# the cord stubs taking it to 185 (RetroXR-models nintendo/wiiu/psu).
		# Gray cords and a gray molded mains plug (RetroXR-models nintendo/wiiu/psu research/notes.md; its model's WUPAC_Cord).
		"wiiu_ac_adapter": {"label": "Wii U AC Adapter (WUP-002)", "cord": Color8(186, 187, 184), "mains": Color8(186, 187, 184),
			"fits": ["wiiu"],
			"dc_plug": "wiiu_dc_plug", "plug_mm": [13.6, 10.2, 55.1], "source": "nintendo/wiiu/psu",
			"variants": {"usa": wiiu, "jpn": wiiu, "eur": wiiu, "ukv": wiiu, "aus": wiiu}},
		# The GamePad's own (WUP-011), 5 V: into the cradle's back or the GamePad's
		# top (RetroXR-models nintendo/wiiu/psu-gamepad): gray cords and a gray mains plug, as the WUP-002's.
		"wiiu_gamepad_ac_adapter": {"label": "Wii U GamePad AC Adapter (WUP-011)", "cord": Color8(190, 190, 188),
			"mains": Color8(190, 190, 188),
			"fits": ["wiiu"], "dc_plug": "wiiu_gamepad_dc_plug", "plug_mm": [8.0, 5.0, 40.0],
			"variants": {"usa": wiiu_pad, "jpn": wiiu_pad, "eur": wiiu_pad, "ukv": wiiu_pad, "aus": wiiu_pad}},
		# Sega's MK-1602: the Genesis Model 1's and the Sega CD's (Model 1 and 2), 9 V
		# 1.2 A, 5.5 x 2.1 centre negative (retroregister.com Barrel Power Supplies;
		# segaretro "AC adaptor"; segakore's MK-1602 page).
		"sega_mk1602_adapter": {"label": "Sega AC Adapter (MK-1602)", "cord": Color8(26, 26, 28),
			"fits": ["genesis", "segacd"], "dc_plug": "barrel_5_5x2_1", "plug_mm": [10.0, 10.0, 42.0],
			"source": "sega/genesis/psu",
			"variants": {"usa": _wart([57.0, 97.5, 71.7], [-13.5, -55.5, -38.0])}},
		# MK-3025: the Master System's and the Master System II's, 9 V 1.0 A, 5.5 x 2.1.
		"sms_ac_adapter": {"label": "Master System AC Adapter (MK-3025)", "cord": Color8(26, 26, 28),
			"fits": ["mastersystem"], "dc_plug": "barrel_5_5x2_1", "plug_mm": [10.0, 10.0, 42.0],
			"source": "sega/master-system/psu",
			"variants": {"usa": _wart([57.0, 77.0, 66.7], [0.0, -44.75, -28.0])}},
		# Sega's MK-2103: the Genesis Model 2's, the 32X's, the Nomad's and the US Game Gear's.
		"sega_mk2103_adapter": {"label": "Sega AC Adapter (MK-2103)", "cord": Color8(26, 26, 28), "fits": ["genesis", "sega32x", "gamegear", "sega_pico"],
			"dc_plug": "eiaj_03", "plug_mm": [9.8, 9.8, 44.0], "source": "sega/32x/psu",
			"variants": {"usa": mk2103_us, "jpn": mk2103_us, "eur": mk2103_eu, "ukv": mk2103_eu,
				"aus": mk2103_eu}},
		# NEC's: the PC Engine's PAD-105 (Japan, 9 V 650 mA) and the TurboGrafx-16's
		# HES-ACA-01 (a desk brick on a fixed cord, 10.5 V 730 mA), both 5.5 x 2.1, so
		# either runs either.
		"pce_ac_adapter": {"label": "PC Engine AC Adapter (PAD-105)", "cord": Color8(26, 26, 28),
			"fits": ["pcengine", "tg16"], "dc_plug": "barrel_5_5x2_1", "plug_mm": [10.7, 10.7, 46.0],
			"source": "nec/pc-engine/psu",
			"variants": {"jpn": _wart([57.0, 99.5, 56.25], [12.0, -57.5, -14.0])}},
		"tg16_ac_adapter": {"label": "TurboGrafx-16 AC Adapter (HES-ACA-01)", "cord": Color8(24, 24, 26),
			"fits": ["tg16", "pcengine"], "dc_plug": "barrel_5_5x2_1", "plug_mm": [9.7, 9.7, 43.5],
			"source": "nec/pc-engine/psu-tg16",
			"variants": {"usa": _inline([55.0, 45.0, 99.0], [0.0, 17.0, 49.5], [0.0, 17.0, -49.5])}},
		"supracan_ac_adapter": {"label": "Super A'Can AC Adaptor", "cord": Color8(24, 24, 26), "fits": ["supracan"],
			"dc_plug": "barrel_5_5x2_1", "plug_mm": [8.8, 8.8, 37.7], "source": "funtech/super-acan/psu",
			"variants": {"usa": _wart([54.4, 98.2, 63.1], [0.0, -58.05, -14.0])}},
		# No maker's adapter is modeled for these two: a plain wart each, 6 V and 9 V.
		"gametank_ac_adapter": {"label": "6 V AC Adapter", "cord": Color8(24, 24, 26), "fits": ["gametank"],
			"dc_plug": "barrel_5_5x2_1", "plug_mm": [8.8, 8.8, 37.7], "source": "",
			"variants": {"usa": _wart([44.0, 68.0, 56.0], [0.0, -34.0, -14.0])}},
		"uzebox_ac_adapter": {"label": "9 V AC Adapter", "cord": Color8(24, 24, 26), "fits": ["uzebox"],
			"dc_plug": "barrel_5_5x2_1", "plug_mm": [8.8, 8.8, 37.7], "source": "",
			"variants": {"usa": _wart([44.0, 68.0, 56.0], [0.0, -34.0, -14.0])}},
		# Casio's for the Loopy was never measured: a plain one, 24 V as the jack says.
		"loopy_ac_adapter": {"label": "Loopy AC Adapter (24 V)", "cord": Color8(24, 24, 26), "fits": ["loopy"],
			"dc_plug": "barrel_5_5x2_1", "plug_mm": [8.8, 8.8, 37.7], "source": "",
			"variants": {"usa": _wart([54.0, 78.0, 66.0], [0.0, -39.0, -16.0])}},
		# Mattel's 7.5 V 500 mA wart. Emerson's 12 V adapter was never measured: its size is a guess.
		"hyperscan_ac_adapter": {"label": "HyperScan AC Adapter", "cord": Color8(24, 24, 26), "fits": ["hyperscan"],
			"dc_plug": "eiaj_02", "plug_mm": [8.8, 8.8, 38.2], "source": "mattel/hyperscan/psu",
			"variants": {"usa": _wart([45.2, 84.4, 55.2], [-11.2, -52.7, -11.9])}},
		# VTech's 9 V 1200 mA wart for the V.Flash: no size was found, a plain one.
		"vflash_ac_adapter": {"label": "V.Flash AC Adapter (9 V)", "cord": Color8(24, 24, 26), "fits": ["vflash"],
			"dc_plug": "barrel_5_5x2_1", "plug_mm": [8.8, 8.8, 37.7], "source": "",
			"variants": {"usa": _wart([50.0, 74.0, 58.0], [0.0, -37.0, -14.0])}},
		"arcadia2001_ac_adapter": {"label": "Arcadia 2001 AC Adapter (12 V)", "cord": Color8(24, 24, 26), "fits": ["arcadia"],
			"dc_plug": "barrel_5_5x2_1", "plug_mm": [8.8, 8.8, 37.7], "source": "",
			"variants": {"usa": _wart([54.0, 78.0, 66.0], [0.0, -39.0, -16.0])}},
		# Nor for the Supervision, its TV-Link and the Mega Duck, sold without one.
		"supervision_ac_adapter": {"label": "Supervision AC Adapter (6 V)", "cord": Color8(24, 24, 26), "fits": ["supervision"],
			"dc_plug": "barrel_5_5x2_1", "plug_mm": [8.8, 8.8, 37.7], "source": "",
			"variants": {"usa": _wart([44.0, 68.0, 56.0], [0.0, -34.0, -14.0])}},
		"supervision_tvlink_ac_adapter": {"label": "Supervision TV-Link AC Adapter (9 V)", "cord": Color8(24, 24, 26), "fits": ["supervision"],
			"dc_plug": "barrel_5_5x2_1", "plug_mm": [8.8, 8.8, 37.7], "source": "",
			"variants": {"usa": _wart([44.0, 68.0, 56.0], [0.0, -34.0, -14.0])}},
		"megaduck_ac_adapter": {"label": "Mega Duck AC Adapter (6 V)", "cord": Color8(24, 24, 26), "fits": ["megaduck"],
			"dc_plug": "barrel_3_5x1_35", "plug_mm": [7.9, 7.9, 33.5], "source": "",
			"variants": {"usa": _wart([44.0, 68.0, 56.0], [0.0, -34.0, -14.0])}},
		"gamecom_ac_adapter": {"label": "game.com AC Adapter (9 V)", "cord": Color8(24, 24, 26), "fits": ["gamecom"],
			"dc_plug": "barrel_3_5x1_35", "plug_mm": [7.9, 7.9, 33.5], "source": "",
			"variants": {"usa": _wart([44.0, 68.0, 56.0], [0.0, -34.0, -14.0])}},
		"jaguar_ac_adapter": {"label": "Jaguar AC Adapter (PP-912)", "cord": Color8(24, 24, 26), "fits": ["atarijaguar"],
			"dc_plug": "barrel_5_5x2_1", "plug_mm": [9.7, 9.7, 40.0], "source": "atari/jaguar/psu",
			"variants": {"usa": _wart([60.0, 81.5, 72.7], [-8.0, -46.5, -28.0])}},
		"psone_ac_adapter": {"label": "PSone AC Adapter (SCPH-113)", "cord": Color8(98, 102, 112), "fits": ["psone", "psx"],
			"dc_plug": "eiaj_03", "plug_mm": [9.5, 25.5, 22.5], "source": "sony/ps1/psu-psone",
			"variants": {"usa": psone, "jpn": psone, "eur": psone, "ukv": psone}},
		# The slim PS2's brick has a C8 inlet: a figure-eight cord feeds it.
		"ps2_slim_ac_adapter": {"label": "PS2 Slim AC Adapter (SCPH-70100)", "cord": Color8(24, 24, 26), "fits": ["ps2_slim", "ps2"],
			"dc_plug": "eiaj_03", "plug_mm": [10.6, 10.6, 45.0], "source": "sony/ps2/psu-slim",
			"variants": {"usa": _inlet([60.0, 28.8, 145.5], [0.0, 12.0, 83.5], [0.0, 12.0, -60.8])}},
		# ── the handhelds' ─────────────────────────────────────────────────────
		# DMG-03: a rechargeable pack on a cord into the Game Boy's DC IN. Its lead leaves
		# the +Z end face (half the 118.5 mm length); at 66 it started 7 mm out in the air.
		"dmg_battery_pack": {"label": "Game Boy Battery Pack (DMG-03)", "cord": Color8(24, 24, 26), "fits": ["gb"],
			"dc_plug": "barrel_3_5x1_35", "plug_mm": [7.6, 21.1, 20.0], "source": "nintendo/gb/psu",
			"variants": {"usa": {"form": "battery_pack", "size_mm": [60.0, 33.04, 118.5],
				"dc": [0.0, 15.0, 59.25]}}},
		# DMG-05: Nintendo's Battery Case, sold in Japan only -- four C cells in a box on a
		# cord into the Game Boy's DC IN, the same plug as the DMG-03's (about 40 hours a
		# set, per consolevariations.com). No measured model: the size is an ESTIMATE, the
		# four C cells (26.2 x 50 mm, side by side in one row) in a bay cut into its
		# underside plus the walls round it, so the case is the cells' box and no more.
		"dmg_battery_case": {"label": "Game Boy Battery Case (DMG-05)", "cord": Color8(24, 24, 26), "fits": ["gb"],
			"dc_plug": "barrel_3_5x1_35", "plug_mm": [7.6, 21.1, 20.0], "source": "",
			"variants": {"jpn": {"form": "battery_case", "size_mm": [64.0, 36.0, 120.0],
				"dc": [0.0, 18.0, 60.0],
				"bay": {"size": "C", "count": 4, "along": "x", "at": [0.0, 0.0]}}}},
		"gbc_ac_adapter": {"label": "Game Boy Color AC Adapter (MGB-005)", "cord": Color8(24, 24, 26), "fits": ["gbc"],
			"dc_plug": "eiaj_01", "plug_mm": [6.8, 6.8, 33.0], "source": "nintendo/gbc/psu",
			"variants": {"usa": mgb, "jpn": mgb, "eur": mgb, "aus": mgb}},
		"ags_ac_adapter": {"label": "GBA SP / DS AC Adapter (AGS-002)", "cord": Color8(24, 24, 26), "fits": ["nds"],
			"dc_plug": "ext2_plug", "plug_mm": [15.8, 10.0, 37.0], "source": "nintendo/gba/psu-sp",
			"variants": {"usa": _wart([53.0, 75.3, 41.9], [0.0, -43.4, -11.8])}},
		"wap_ac_adapter": {"label": "3DS AC Adapter (WAP-002)", "cord": Color8(206, 206, 204), "fits": ["n3ds", "nds"],
			"dc_plug": "dsi_dc_plug", "plug_mm": [10.6, 8.6, 35.5], "source": "nintendo/3ds/psu",
			"variants": {"usa": wap, "jpn": wap, "eur": wap, "ukv": wap, "aus": wap}},
		# The DualShock 4 Charging Station's own, a C8 inlet in it; an L plug.
		"ps4_charger_adaptor": {"label": "DualShock 4 Charging Station AC Adaptor", "cord": Color8(24, 24, 26), "fits": ["ps4"],
			"dc_plug": "eiaj_02", "plug_mm": [8.0, 23.5, 21.5], "source": "sony/ps4/charging-station",
			"variants": {"usa": _inlet([46.0, 15.2, 88.2], [16.7, 7.0, 49.85], [-4.9, 6.1, -38.03])}},
		"psp_ac_adapter": {"label": "PSP AC Adapter (PSP-380)", "cord": Color8(24, 24, 26), "fits": ["psp"],
			"dc_plug": "eiaj_02", "plug_mm": [8.0, 23.5, 21.5], "source": "sony/psp/psu",
			"variants": {"usa": _inlet([46.0, 22.12, 74.5], [0.0, 8.0, 44.0], [0.0, 11.0, -29.7])}},
		# Japan's, Europe's and Asia's Game Gear adapters: a 5.5 x 2.1 plug, for those
		# markets' jack (the Mega Drive 1 style). The game's Game Gear is the US build,
		# whose EIAJ-03 jack takes the MK-2103 instead, so this card fits none of the
		# game's machines but those that take a 5.5 x 2.1 (the Famicom, a Jaguar...); it
		# stays on the Power tab (sega/game-gear/psu research/notes.md).
		"gamegear_ac_adapter": {"label": "Game Gear AC Adapter (Japan / Europe)", "cord": Color8(26, 26, 28), "fits": [],
			"dc_plug": "barrel_5_5x2_1", "plug_mm": [10.0, 10.0, 42.0], "source": "sega/game-gear/psu",
			"variants": {"jpn": mk2103_eu, "eur": mk2103_eu, "ukv": mk2103_eu, "asia": mk2103_eu}},
		"lynx_ac_adapter": {"label": "Lynx AC Adapter (PAG-1200)", "cord": Color8(24, 24, 26), "fits": ["atarilynx"],
			"dc_plug": "barrel_3_5x1_35", "plug_mm": [7.9, 7.9, 33.5], "source": "atari/lynx/psu",
			"variants": {"usa": _wart([57.0, 78.5, 66.8], [-6.0, -44.5, -25.0])}},
		# Nokia's ACP-12U travel charger, on the phones' 3.5 x 1.35 mm barrel (nokia/n-gage/psu):
		# the cord leaves one end of a block lying along the wall.
		"nokia_ac_adapter": {"label": "Nokia Charger (ACP-12U)", "cord": Color8(34, 34, 34),
			"fits": ["symbian"], "dc_plug": "barrel_3_5x1_35", "plug_mm": [9.5, 9.5, 37.6],
			"source": "nokia/n-gage/psu",
			"variants": {"usa": _wart([94.9, 26.4, 53.2], [-70.4, 0.0, -12.6])}},
		# The Wenquxing NC1020's (HON-KWANG, 220 V, 3 V 400 mA): two flat blades, which a mainland outlet takes
		# (wenquxing/nc1020/psu).
		"nc1020_ac_adapter": {"label": "NC1020 AC Adapter", "cord": Color8(24, 24, 26),
			"fits": ["wenquxing"], "dc_plug": "eiaj_01", "plug_mm": [8.2, 8.2, 35.5],
			"source": "wenquxing/nc1020/psu",
			"variants": {"usa": _wart([45.0, 87.0, 57.08], [0.0, -54.5, -18.0])}},
		# SNK's NEOP11020 for the Neo Geo Pocket and the Pocket Color, sold in Japan only:
		# a small desk brick (SN-9094P, 3.15 V 150 mA) fed by a figure-eight cord in its
		# C8 inlet, its lead fixed, on an EIAJ-01 plug, center positive, in a flat
		# right-angle head (snk/neo-geo-pocket/psu).
		"ngp_ac_adapter": {"label": "Neo Geo Pocket AC Adapter (NEOP11020)", "cord": Color8(26, 26, 28),
			"fits": ["ngp", "ngpc"], "dc_plug": "eiaj_01", "plug_mm": [7.0, 29.3, 19.5],
			"source": "snk/neo-geo-pocket/psu",
			"variants": {"jpn": _inlet([45.0, 28.5, 71.5], [-10.4, 13.5, 49.75], [1.5, 15.9, -35.35])}},
		# The Commodore 64's in-line brick, its mains cord fixed, its DC lead ending in the
		# 7-pin DIN (DIN 45329) that goes into the computer's right side (commodore/c64/psu).
		# Fits the game's primitive wedges only (the VIC-20 CR takes the same plug and
		# voltages): xenu.c64 brings its own model of it for its breadbin, and its card
		# would offer the two side by side.
		"c64_power_supply": {"label": "Commodore 64 Power Supply", "cord": Color8(28, 26, 24),
			"fits": ["c64_wedge", "vic20_wedge"], "dc_plug": "c64_power_plug", "plug_mm": [17.0, 17.0, 34.0],
			"source": "commodore/c64/psu",
			"variants": {"usa": _inline([92.0, 77.2, 161.6], [0.0, 33.1, 80.8], [0.0, 33.1, -80.8])}},
		# The Commodore 128's brick, its mains cord fixed, its DC lead ending in the square
		# 5-pin DIN that goes into the computer's right side (commodore/c128/psu: the body
		# 104.8 x 83.0 x 190.4, the DC lead leaving its front right, the mains cord its back).
		# Fits the game's primitive C128 only: xenu.c128 brings its own model of it.
		"c128_power_supply": {"label": "Commodore 128 Power Supply", "cord": Color8(168, 162, 150),
			"fits": ["c128_flat"], "dc_plug": "c128_power_plug", "plug_mm": [15.0, 15.0, 36.0],
			"source": "commodore/c128/psu",
			# The 310416's plug: commodore/c128/psu `plug`, its clean chain (a mod's plug_model wins).
			"plug_model": "res://imported-assets/connectors/cbm_power_plug/c128_power_plug.glb",
			"variants": {"usa": _shaped(_inline([104.8, 83.0, 190.4], [29.5, 35.6, 94.6], [0.0, 35.1, -94.6]), "c128_310416")}},
		# The Amiga 500's 312503-01 (DSP-A500, commodore/amiga500/psu): a light warm gray box
		# 105 x 80.4 on its feet, 189.4 long with its two cords' strain reliefs (the case 155),
		# the DC cord 25 toward +X at the DC end and ending in the square 5-pin plug
		# (amiga500_power_plug, the C128's shape with round pins), the mains cord 23.5 toward
		# -X at the far end; both 42.3 over the feet's soles. Fits the game's primitive A500
		# (and the A600/A1200 take the same plug); xenu.amiga500 brings its own model of it.
		"amiga500_power_supply": {"label": "Amiga 500 Power Supply", "cord": Color8(160, 158, 150),
			"fits": ["amiga500_wedge"], "dc_plug": "amiga500_power_plug", "plug_mm": [16.5, 15.0, 52.5],
			"source": "commodore/amiga500/psu",
			# The 312503's plug: commodore/amiga500/psu `plug`, its clean chain (a mod's plug_model wins).
			"plug_model": "res://imported-assets/connectors/cbm_power_plug/amiga500_power_plug.glb",
			"variants": {"usa": _shaped(_inline([105.0, 80.4, 189.4], [25.0, 42.3, 94.7], [-23.5, 42.3, -94.7]), "a500_312503")}},
		# The Amiga 1200's 391029-02 (commodore/amiga1200/psu): the slim off-white case 89 x 70 x
		# 165 with a rocker switch at its mains end; the A500's square plug. The box holds the two
		# cords' boots; the cords are 25.7 over the feet, both toward +X.
		"amiga1200_power_supply": {"label": "Amiga 1200 Power Supply", "cord": Color8(204, 200, 189),
			"fits": ["amiga1200_wedge"], "dc_plug": "amiga500_power_plug", "plug_mm": [16.5, 15.0, 52.5],
			"source": "commodore/amiga1200/psu",
			"plug_model": "res://imported-assets/connectors/cbm_power_plug/amiga500_power_plug.glb",
			"variants": {"usa": _shaped(_inline([89.0, 70.4, 222.0], [25.0, 25.7, 111.0], [24.8, 25.7, -111.0]), "a1200_391029")}},
		# Sinclair's two UK supplies (the ZX81's UK 700, sinclair/zx81/psu; the Spectrum's
		# UK1400, sinclair/zx-spectrum/psu): one case, 82.5 x 64.3 x 121 with its cords'
		# strain reliefs, on two leads.
		"zx81_power_supply": {"label": "ZX81 Power Supply", "cord": Color8(24, 24, 26),
			"fits": ["zx81_primitive"], "dc_plug": "ts_3_5_plug", "plug_mm": [8.3, 8.3, 40.8],
			"source": "sinclair/zx81/psu",
			"variants": {"ukv": _inline([82.5, 64.3, 121.0], [40.65, 23.0, 46.8], [-11.25, 29.0, -59.9])}},
		"zxspectrum_power_supply": {"label": "ZX Spectrum Power Supply", "cord": Color8(24, 24, 26),
			"fits": ["zxspectrum_primitive"], "dc_plug": "barrel_5_5x2_1", "plug_mm": [8.3, 8.3, 38.1],
			"source": "sinclair/zx-spectrum/psu",
			"variants": {"ukv": _inline([82.5, 64.3, 121.0], [40.65, 23.0, 46.8], [-11.25, 29.0, -59.9])}},
		# Atari's four US bricks, both cords of each captive: the 800XL's C061982, the 1050's
		# CO17945 (both cords out of its front), the 520ST's and the SF354's (theirs out of
		# the ends, so those two are given turned a quarter: the DC end +Z).
		"atari800xl_power_supply": {"label": "Atari 800XL Power Supply", "cord": Color8(33, 34, 37),
			"fits": ["atari800xl_primitive"], "dc_plug": "atari800xl_power_plug", "plug_mm": [15.4, 15.4, 42.5],
			"source": "atari/800xl/psu",
			"variants": {"usa": _inline([87.6, 60.3, 176.0], [0.0, 4.6, 87.4], [0.0, 4.6, -87.4])}},
		"atari1050_power_supply": {"label": "Atari 1050 Power Supply (CO17945)", "cord": Color8(29, 29, 31),
			"fits": ["atari800"], "dc_plug": "barrel_5_5x2_5", "plug_mm": [11.8, 11.8, 42.5],
			"source": "atari/800xl/disk-drive-psu",
			"variants": {"usa": _inline([66.96, 64.19, 90.95], [11.18, 11.99, 46.43], [-8.84, 11.99, 46.43])}},
		"atari520st_power_supply": {"label": "Atari 520ST Power Supply", "cord": Color8(44, 46, 49),
			"fits": ["atari520st_primitive"], "dc_plug": "atari520st_power_plug", "plug_mm": [17.4, 17.4, 49.5],
			"source": "atari/520st/psu",
			"variants": {"usa": _inline([90.0, 75.3, 260.0], [20.0, 11.8, 129.4], [-20.0, 11.0, -129.4])}},
		"atari_sf354_power_supply": {"label": "Atari ST Disk Drive Power Supply", "cord": Color8(196, 189, 174),
			"fits": ["atarist"], "dc_plug": "atari_sf354_power_plug", "plug_mm": [17.4, 17.4, 49.5],
			"source": "atari/520st/disk-drive-psu",
			"variants": {"usa": _inline([77.2, 65.1, 175.0], [0.0, 14.0, 86.9], [0.0, 14.0, -86.9])}},
	}
	return _rows_cache


## Rows a mod adds or replaces (ModApi), over the shipped ones.
static var extra := {}

## A mod's models over a shipped adapter (ModApi.override_power_brick): id ->
## {"row": the changes, "owner": the mod's id}. Merged per variant, so a mod
## naming a model for "usa" leaves the other regions' primitives as they are.
static var _overrides := {}

## The fields a mod may change on a shipped adapter: its look, never its shape or
## what it fits (those are the hardware's, and saves and the other players rely on
## them).
const OVERRIDE_ROW_FIELDS := ["plug_model"]
const OVERRIDE_VARIANT_FIELDS := ["model", "plug_model", "model_offset"]


static func _table() -> Dictionary:
	if extra.is_empty():
		return _shipped()
	return _shipped().merged(extra, true)


static func ids() -> Array:
	return _table().keys()


static func has(id: String) -> bool:
	return _table().has(id)


static func row(id: String) -> Dictionary:
	var r: Dictionary = _table().get(id, {})
	if not _overrides.has(id) or r.is_empty():
		return r
	var changes: Dictionary = _overrides[id]["row"]
	var out := r.duplicate(true)
	for field: String in OVERRIDE_ROW_FIELDS:
		if changes.has(field):
			out[field] = changes[field]
	var variants: Dictionary = out.get("variants", {})
	for name: String in (changes.get("variants", {}) as Dictionary):
		if variants.has(name):
			variants[name] = (variants[name] as Dictionary).merged(changes["variants"][name], true)
	return out


## Give a shipped adapter a mod's models. "" when it took, else why not.
static func override_brick(id: String, changes: Dictionary, owner_id: String) -> String:
	if not _shipped().has(id):
		return "'%s' is not a shipped power brick" % id
	if changes.is_empty():
		return "no changes given for '%s'" % id
	if _overrides.has(id):
		return "'%s' is already dressed by mod '%s'" % [id, _overrides[id]["owner"]]
	for field: String in changes:
		if field != "variants" and not OVERRIDE_ROW_FIELDS.has(field):
			return "'%s' cannot be changed on a power brick (only %s and variants)" \
				% [field, ", ".join(OVERRIDE_ROW_FIELDS)]
	var shipped_variants: Dictionary = (_shipped()[id] as Dictionary).get("variants", {})
	var given: Variant = changes.get("variants", {})
	if not given is Dictionary:
		return "variants is not a dictionary"
	for name: Variant in (given as Dictionary):
		if not shipped_variants.has(str(name)):
			return "'%s' has no %s model (it has %s)" % [id, name, ", ".join(shipped_variants.keys())]
		var v: Variant = (given as Dictionary)[name]
		if not v is Dictionary:
			return "variant %s is not a dictionary" % name
		for field: String in (v as Dictionary):
			if not OVERRIDE_VARIANT_FIELDS.has(field):
				return "'%s' cannot be changed on a variant (only %s)" \
					% [field, ", ".join(OVERRIDE_VARIANT_FIELDS)]
		for field: String in ["model", "plug_model"]:
			var path := str((v as Dictionary).get(field, ""))
			if not path.is_empty() and not ResourceLoader.exists(path):
				return "%s %s: no such scene %s" % [name, field, path]
	var plug := str(changes.get("plug_model", ""))
	if not plug.is_empty() and not ResourceLoader.exists(plug):
		return "plug_model: no such scene %s" % plug
	_overrides[id] = {"row": changes.duplicate(true), "owner": owner_id}
	print("[Power] brick %s dressed by mod %s" % [id, owner_id])
	return ""


## The forms an adapter can take (PowerBrick builds each), and the anchors each
## needs in its variants: where its cords leave, where its inlet is.
const FORMS := {"wall_wart": ["dc"], "inline": ["dc", "ac"], "inlet": ["dc", "ac_in"],
	"dock": ["ac"], "battery_pack": ["dc"], "battery_case": ["dc"], "relay": []}
## The row fields a mod's own adapter may carry (register_mod_brick).
const MOD_ROW_FIELDS := ["label", "fits", "dc_plug", "takes", "plug_mm", "cord", "plug_model", "variants",
	"source"]
const MOD_VARIANT_FIELDS := ["form", "size_mm", "dc", "ac", "ac_in", "ac_inlet", "dc_plug", "model", "plug_model",
	"model_offset"]


## Add a mod's own adapter (ModApi.register_power_brick): a row in this table's
## format, checked here so a mistake is the mod's error line, not a broken brick in
## the room. Its plug is `dc_plug` (a connector) or `takes` (a RetroXR-models BARREL
## key, Connectors.of_takes); its variants are keyed by the model names the game
## knows (VARIANT_PLUGS: the region decides the wall plug). "" when it took.
static func register_mod_brick(id: String, given: Dictionary, owner_id: String) -> String:
	if _shipped().has(id):
		return "'%s' is one of the game's own adapters (use override_power_brick)" % id
	if extra.has(id):
		return "'%s' is already added by mod '%s'" % [id, (extra[id] as Dictionary).get("owner", "?")]
	for field: String in given:
		if not MOD_ROW_FIELDS.has(field):
			return "'%s' is not an adapter field (%s)" % [field, ", ".join(MOD_ROW_FIELDS)]
	if str(given.get("label", "")).strip_edges().is_empty():
		return "no label"
	var fits: Variant = given.get("fits", [])
	if not fits is Array:
		return "fits is not an array of systemids / model ids"
	var plug := Connectors.of_takes(str(given.get("takes", ""))) if given.has("takes") 		else str(given.get("dc_plug", ""))
	if not Connectors.LABELS.has(plug):
		return "its plug '%s' is not a connector the game knows (a BARREL key in `takes`: %s)" 			% [plug, ", ".join(Connectors.BARRELS.keys())]
	if given.has("cord") and not given["cord"] is Color:
		return "cord is not a Color"
	var mm: Variant = given.get("plug_mm", [9.0, 9.0, 35.0])
	if not _is_vec3(mm):
		return "plug_mm is not [x, y, z] in mm"
	var plug_model := str(given.get("plug_model", ""))
	if not plug_model.is_empty() and not ResourceLoader.exists(plug_model):
		return "plug_model: no such scene %s" % plug_model
	var variants: Variant = given.get("variants", {})
	if not variants is Dictionary or (variants as Dictionary).is_empty():
		return "no variants (one per model it comes in: %s)" % ", ".join(VARIANT_PLUGS.keys())
	for name: Variant in (variants as Dictionary):
		var v: Variant = (variants as Dictionary)[name]
		if not VARIANT_PLUGS.has(str(name)):
			return "variant '%s' is not a model name the game knows (%s)" % [name, ", ".join(VARIANT_PLUGS.keys())]
		if not v is Dictionary:
			return "variant %s is not a dictionary" % name
		for field: String in (v as Dictionary):
			if not MOD_VARIANT_FIELDS.has(field):
				return "variant %s: '%s' is not a variant field (%s)" % [name, field, ", ".join(MOD_VARIANT_FIELDS)]
		var form := str((v as Dictionary).get("form", ""))
		if not FORMS.has(form):
			return "variant %s: form '%s' is not one of %s" % [name, form, ", ".join(FORMS.keys())]
		if not _is_vec3((v as Dictionary).get("size_mm")):
			return "variant %s: size_mm is not [x, y, z] in mm" % name
		for anchor: String in FORMS[form]:
			if not _is_vec3((v as Dictionary).get(anchor)):
				return "variant %s: a %s needs `%s` ([x, y, z] in mm)" % [name, form, anchor]
		if (v as Dictionary).has("dc_plug") and not Connectors.LABELS.has(str(v["dc_plug"])):
			return "variant %s: dc_plug '%s' is not a connector the game knows" % [name, v["dc_plug"]]
		for field: String in ["model", "plug_model"]:
			var path := str((v as Dictionary).get(field, ""))
			if not path.is_empty() and not ResourceLoader.exists(path):
				return "variant %s %s: no such scene %s" % [name, field, path]
		if (v as Dictionary).has("model_offset") and not v["model_offset"] is Transform3D:
			return "variant %s: model_offset is not a Transform3D" % name
	var row := given.duplicate(true)
	row.erase("takes")
	row["dc_plug"] = plug
	row["owner"] = owner_id
	extra[id] = row
	print("[Power] brick %s (%s) added by mod %s: plug %s, %d model(s), fits [%s]" % [id, row["label"],
		owner_id, plug, (variants as Dictionary).size(), ", ".join(fits)])
	return ""


static func _is_vec3(v: Variant) -> bool:
	if not v is Array or (v as Array).size() != 3:
		return false
	for n: Variant in (v as Array):
		if not (n is float or n is int):
			return false
	return true


## Take back what mod `owner_id` gave (ModApi.withdraw).
static func drop_mod(owner_id: String) -> void:
	for id: String in _overrides.keys():
		if _overrides[id]["owner"] == owner_id:
			_overrides.erase(id)
	for id: String in extra.keys():
		if (extra[id] as Dictionary).get("owner", "") == owner_id:
			extra.erase(id)


## The variants an adapter comes in, in the order its row lists them.
static func variants_of(id: String) -> Array:
	return (row(id).get("variants", {}) as Dictionary).keys()


## One variant of an adapter, its row's own fields under it (dc_plug, plug_mm).
## An unknown variant is the first.
static func variant(id: String, name: String) -> Dictionary:
	var r := row(id)
	var all: Dictionary = r.get("variants", {})
	if all.is_empty():
		return {}
	var v: Dictionary = all.get(name, all[all.keys()[0]])
	var out := v.duplicate(true)
	if not out.has("dc_plug"):
		out["dc_plug"] = str(r.get("dc_plug", ""))
	out["plug_mm"] = r.get("plug_mm", [9.0, 9.0, 35.0])
	if not out.has("plug_model") and r.has("plug_model"):
		out["plug_model"] = r["plug_model"]
	if not out.has("cord") and r.has("cord"):
		out["cord"] = r["cord"]
	if not out.has("mains") and r.has("mains"):
		out["mains"] = r["mains"]
	return out


## The variant a player in mains region `region` gets by default: the one sold
## there, else the adapter's first.
static func variant_for_region(id: String, region: String) -> String:
	var all := variants_of(id)
	if all.is_empty():
		return ""
	var want := str(REGION_VARIANT.get(MainsRegions.resolve(region), "usa"))
	return want if all.has(want) else str(all[0])


## The wall plug a variant's prongs are.
static func wall_plug_of(name: String) -> String:
	return str(VARIANT_PLUGS.get(name, "nema_1_15_plug"))


## The bricks whose row fits a machine (its model id or systemid).
static func for_machine(model_id: String, systemid: String) -> Array:
	var out := []
	for id: String in ids():
		var fits: Array = row(id).get("fits", [])
		if fits.has(model_id) or fits.has(systemid):
			out.append(id)
	return out
