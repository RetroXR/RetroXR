## PowerProfiles — what each machine runs on: the inlet or jack on its back, the
## cells in its bays, or a battery built in. Read by RetroSystem when it builds its
## PowerInput (docs/dev/power.md).
##
## Keyed by model id first (a handheld's shell decides, and two models of a platform
## can differ), then by systemid. A machine with no row takes no modelled supply and
## is always powered, which is the right answer for hardware nobody has looked up yet.
##
## Facts are RetroXR-models' `remaining-models.md` power lines (each adapter's plug,
## each console's inlet), never guessed: a row names the standard of the PLUG the
## machine takes, so two machines that take the same barrel take each other's adapter
## as they do on the hardware (Connectors). Voltage is not modelled.
##
## Row fields:
##   inlet     "c8" (a figure-eight C7 cord, internal PSU), "c8p" (the polarized one),
##             "c14" (a C13 kettle lead), "c18" (a two-pin C17 lead, a C13 fits too:
##             the Philips CD-i), "dc" (an AC adapter's DC plug), "dock" (the
##             N64's NUS-002, which docks into the back), "cord" (a supply inside on a
##             mains cord wired in, the PC-FX's: SystemPower.CORD_INLET, the decks'
##             CaptiveMainsCord from the model's exit). Omitted: no inlet (cells only,
##             or a built-in battery).
##   plug      for "dc": the connector of the adapter plug the jack takes.
##   takes     the same in RetroXR-models' words: a powerkit BARREL key ("EIAJ-03",
##             "3.5x1.35") or a keyed plug's connector, what a console model's params.py
##             says its jack takes. Wins over `plug` (Connectors.of_takes; plug_of).
##   brick     the PowerBrickCatalog row of the machine's own AC adapter.
##   remedy    what the "No power" card adds for a machine whose supply is neither an adapter
##             nor a cord (the CPC 464's 5 V comes out of its monitor).
##   internal  a rechargeable pack built in; its DC jack only charges it.
##   charges_only  its jack charges the battery in its bay and does not run it: no supply
##             of its own (the N-Gages).
##   cells     a note for the menu and the docs only: the bays are the model's
##             BatteryAA<n> markers (CellSlots), which is what is counted.
##   bay       for a primitive with no bay of its own: the one BatteryBay builds.
##   shell_bay  an expansion whose shell draws its own bay: {door: its cover's mesh, cover: the cover socket's
##             id, out: the way the cover faces}; the cells go at the shell's BatteryAA<n> (ExpansionPower).
##   lamp      an expansion's own power lamp: the mesh of its shell lit while it has power (ExpansionPower).
##   dc_jack   the DC IN socket scene the stand-in authors, built by SystemPower for a
##             mod's shell that has none (it goes in the model's own inlet).
##   (A mod's model row can carry its own as `"power": {...}`, these same fields.)
##   through   "controller": the supply comes up a controller's cord from the pack or
##             tap on it (the Virtual Boy; VbController, VbPowerUnit). "rf_lead": up the
##             console's fixed RF lead from the switch box its phono end is in, whose
##             POWER jack takes the adapter (the 4-port 5200's CX522; RfGameSwitch).
class_name PowerProfiles
extends RefCounted

const _ROWS := {
	# ── consoles with an internal power supply: a C8 inlet on the back ────────────
	"psx":        {"inlet": "c8p"},   # PS1: polarized C7 cord (US)
	"ps2":        {"inlet": "c8p"},   # the fat PS2, as the PS1
	"saturn":     {"inlet": "c8p"},
	"dreamcast":  {"inlet": "c8p"},
	"cdimono1":   {"inlet": "c8p"},
	"xbox":       {"inlet": "c8"},    # non-polarized C7
	"3do":        {"inlet": "c8"},    # FZ-10's
	# ── consoles on an AC adapter: a DC jack ─────────────────────────────────────
	"nes":        {"inlet": "dc", "plug": "barrel_5_5x2_5", "brick": "nes_ac_adapter"},   # NES-002: 5.5 x 2.5
	"famicom":    {"inlet": "dc", "plug": "barrel_5_5x2_1", "brick": "hvc_ac_adapter"},
	"snes":       {"inlet": "dc", "plug": "snes_dc_plug", "brick": "snes_ac_adapter"},
	"sfc":        {"inlet": "dc", "plug": "barrel_5_5x2_1", "brick": "hvc_ac_adapter"},
	"n64":        {"inlet": "dock", "plug": "n64_psu_dock", "brick": "n64_psu"},
	"gc":         {"inlet": "dc", "plug": "gc_dc_plug", "brick": "gamecube_ac_adapter"},
	"wii":        {"inlet": "dc", "plug": "wii_dc_plug", "brick": "wii_ac_adapter"},
	"wiiu":       {"inlet": "dc", "plug": "wiiu_dc_plug", "brick": "wiiu_ac_adapter"},
	# The Genesis model is the Model 2: Sega's MK-2103, the 32X's adapter too.
	"genesis":    {"inlet": "dc", "plug": "eiaj_03", "brick": "sega_mk2103_adapter"},
	# The Pico takes the Mega Drive 2's MK-2103 at its DC IN.
	"sega_pico":  {"inlet": "dc", "plug": "eiaj_03", "brick": "sega_mk2103_adapter"},
	"mastersystem": {"inlet": "dc", "plug": "barrel_5_5x2_1", "brick": "sms_ac_adapter"},
	"atarijaguar": {"inlet": "dc", "plug": "barrel_5_5x2_1", "brick": "jaguar_ac_adapter"},
	# The AES's PRO-POW comes with the Neo Geo mod, which registers it.
	"neogeo_mvs_console": {"inlet": "dc", "plug": "barrel_5_5x2_1"},
	"pcengine":   {"inlet": "dc", "plug": "barrel_5_5x2_1", "brick": "pce_ac_adapter"},
	"tg16":       {"inlet": "dc", "plug": "barrel_5_5x2_1", "brick": "tg16_ac_adapter"},
	# Funtech's own 8.5 V adaptor; the GameTank's 6 V and the Uzebox's 9 V come from a plain one.
	"supracan":   {"inlet": "dc", "plug": "barrel_5_5x2_1", "brick": "supracan_ac_adapter"},
	"gametank":   {"inlet": "dc", "plug": "barrel_5_5x2_1", "brick": "gametank_ac_adapter"},
	"uzebox":     {"inlet": "dc", "plug": "barrel_5_5x2_1", "brick": "uzebox_ac_adapter"},
	"loopy":      {"inlet": "dc", "plug": "barrel_5_5x2_1", "brick": "loopy_ac_adapter"},
	# The PC tower's model authors its own C14 inlet; the row only says so.
	"pc_tower":   {"inlet": "c14"},
	"pc_modular": {"inlet": "c14"},
	# The Commodore 64's wedge: an external brick's 7-pin DIN in the right side, the
	# jack in the model's DCInPort. A mod's C64 inherits this (_base_for) under its own.
	"c64_wedge":  {"inlet": "dc", "plug": "c64_power_plug", "brick": "c64_power_supply"},
	# The VIC-20 CR's wedge: the same 7-pin DIN and the same supply.
	"vic20_wedge": {"inlet": "dc", "plug": "c64_power_plug", "brick": "c64_power_supply"},
	# The Apple IIe's supply is inside it: a C14 inlet on its back.
	"apple2e_primitive": {"inlet": "c14"},
	# The Sinclairs' 9V DC: the ZX81's on a 3.5 mm phone plug, the Spectrum's on a barrel.
	"zx81_primitive":       {"inlet": "dc", "plug": "ts_3_5_plug", "brick": "zx81_power_supply"},
	"zxspectrum_primitive": {"inlet": "dc", "plug": "barrel_5_5x2_1", "brick": "zxspectrum_power_supply"},
	# Atari's: two bricks on 7-pin DINs of their own pinouts.
	"atari800xl_primitive": {"inlet": "dc", "plug": "atari800xl_power_plug", "brick": "atari800xl_power_supply"},
	"atari520st_primitive": {"inlet": "dc", "plug": "atari520st_power_plug", "brick": "atari520st_power_supply"},
	# Sony's HB-75P: its supply is inside, on a mains cord that does not come off.
	"sony_hb75p_primitive": {"inlet": "cord"},
	# The Sharp X68000's likewise, the cord out of its back.
	"sharp_x68000_primitive": {"inlet": "cord"},
	# And the FM TOWNS 20F's.
	"fmtowns20f_primitive": {"inlet": "cord"},
	# The Amstrad CPC 464: 5 V out of its monitor (AmstradMonitorOutlet), up the monitor's lead.
	"amstrad_cpc464_primitive": {"inlet": "dc", "plug": "barrel_5_5x2_1",
		"remedy": "Its 5 V comes from the monitor, by the monitor's lead, while the monitor is on."},
	# The PC-9801RX2's supply is inside it: a C14 inlet on its back.
	"pc9801rx2_desktop":    {"inlet": "c14"},
	# The PlayStation 4s' supplies are inside: a figure-eight cord, the Pro a two-pin C17.
	"ps4_primitive":         {"inlet": "c8"},
	"ps4slim_primitive":     {"inlet": "c8"},
	"ps4pro_primitive":      {"inlet": "c18"},
	# The HyperScan's 7.5 V on an EIAJ-02, the Arcadia 2001's 12 V on a 5.5 x 2.1 barrel.
	"hyperscan_primitive":   {"inlet": "dc", "plug": "eiaj_02", "brick": "hyperscan_ac_adapter"},
	"vflash_primitive":      {"inlet": "dc", "plug": "barrel_5_5x2_1", "brick": "vflash_ac_adapter"},
	"arcadia2001_primitive": {"inlet": "dc", "plug": "barrel_5_5x2_1", "brick": "arcadia2001_ac_adapter"},
	# The Vectrex: a mains cord out of its back that does not come off.
	"vectrex_primitive":    {"inlet": "cord"},
	# The CD-i players with their supply inside. The 450, the 550, the 350 and the Discman run from
	# adapters the room has none of: a row that says nothing, so none falls to the 910's.
	"cdi910_primitive":     {"inlet": "c18"},
	"cdi220mk1_primitive":  {"inlet": "c18"},
	"cdi210_primitive":     {"inlet": "c8p"},
	"cdi220_primitive":     {"inlet": "c8p"},
	"cdi470_primitive":     {"inlet": "c8"},
	"cdi490_primitive":     {"inlet": "c8"},
	"cdi605_primitive":     {"inlet": "c14"},
	"cdi660_primitive":     {"inlet": "c14"},
	"cdi450_primitive":     {},
	"cdi550_primitive":     {},
	"cdi350_primitive":     {},
	"cdi_discman_primitive": {},
	# The flat C128: its own brick's square 5-pin DIN in the right side's port band.
	"c128_flat":  {"inlet": "dc", "plug": "c128_power_plug", "brick": "c128_power_supply"},
	# The Amiga 500's external 312503 and its square 5-pin plug (the C128's connector, the
	# Amiga's pinout: amiga500_power_plug, so neither supply fits the other machine); the
	# Amiga 1000's supply is inside, its mains on a C14 inlet at the back.
	"amiga500_wedge":    {"inlet": "dc", "plug": "amiga500_power_plug", "brick": "amiga500_power_supply"},
	"amiga1200_wedge":   {"inlet": "dc", "plug": "amiga500_power_plug", "brick": "amiga1200_power_supply"},
	"amiga1000_desktop": {"inlet": "c14"},
	# An arcade cabinet: a C14 inlet on its back, the kettle lead apart (SystemPower).
	"arcade":     {"inlet": "c14"},
	"daphne":     {"inlet": "c14"},
	"dice":       {"inlet": "c14"},
	"arcade_cabinet_generic": {"inlet": "c14"},
	"arcade_cabinet_neogeo":  {"inlet": "c14"},
	"arcade_cabinet_daphne":  {"inlet": "c14"},
	"arcade_cabinet_daphne_gun": {"inlet": "c14"},
	"arcade_cabinet_dice":    {"inlet": "c14"},
	# ── handhelds: cells in their bays, and a DC jack where the hardware has one ─
	# A pack built in (GBA SP, DS, 3DS, PSP) is always charged: the machine is always
	# powered, and its jack only charges it.
	# `bay` builds a primitive's compartment (BatteryBay): which cells, which way they
	# lie, where on the back ([u, v] of the body, +v toward +Z, the end away from a
	# portrait machine's screen), split into two grips' compartments or not.
	"game_boy_primitive":       {"cells": "4 x AA", "brick": "dmg_battery_pack",
		"dc_jack": "res://Scenes/Objects/cables/dmg_dc_port.tscn",
		"bay": {"size": "AA", "count": 4, "along": "x", "at": [0.0, 0.2]}},
	"game_boy_color_primitive": {"cells": "2 x AA", "brick": "gbc_ac_adapter",
		"dc_jack": "res://Scenes/Objects/cables/gbc_dc_port.tscn",
		"bay": {"size": "AA", "count": 2, "along": "x", "at": [0.0, 0.28]}},
	# No DC jack on a GBA: the AGB-008 module goes in the bay instead of the cells.
	"game_boy_advance":         {"cells": "2 x AA", "brick": "agb_power_module"},
	"game_boy_advance_sp_primitive": {"internal": true, "brick": "ags_ac_adapter"},
	"nds_primitive":            {"internal": true, "brick": "ags_ac_adapter"},
	"dsi_primitive":            {"internal": true, "brick": "wap_ac_adapter"},
	"dsi_xl_primitive":         {"internal": true, "brick": "wap_ac_adapter"},
	"n3ds_primitive":           {"internal": true, "brick": "wap_ac_adapter"},
	"psp_primitive":            {"internal": true, "brick": "psp_ac_adapter"},
	# Its battery is built in. No brick yet: the PCH-ZAC1's plug is the Vita's
	# own multi-use connector, which no PowerBrickCatalog row draws (psvita.md).
	"psvita_primitive":         {"internal": true},
	# One lithium-ion pack each, under the back cover: the charger's jack only charges it, and
	# neither runs without it. The bays are the model's own (ngage_model.gd).
	"ngage_primitive":          {"cells": "1 x BL-5C", "brick": "nokia_ac_adapter", "charges_only": true},
	"ngage_qd_primitive":       {"cells": "1 x BL-6C", "brick": "nokia_ac_adapter", "charges_only": true},
	# The TI-83's four AAA stand behind its back's door (ti83_model.gd); the other two have a pack nothing takes out.
	"ti83_primitive":           {"cells": "4 x AAA"},
	"nc1020_primitive":         {"internal": true, "brick": "nc1020_ac_adapter", "plug": "eiaj_01"},
	"nicai_i9_primitive":       {"internal": true},
	# The Game & Watches: two cells behind the back's door, the bay the model's own (game_and_watch_model.gd).
	"game_and_watch_pr21":     {"cells": "2 x LR43"},
	"game_and_watch_mc25":     {"cells": "2 x LR43"},
	"game_and_watch_eg26":     {"cells": "2 x LR43"},
	"game_and_watch_tl28":     {"cells": "2 x LR43"},
	"game_and_watch_sp30":     {"cells": "2 x LR43"},
	"game_and_watch_dk52":     {"cells": "2 x LR44"},
	"game_and_watch_jr55":     {"cells": "2 x LR44"},
	"game_and_watch_mw56":     {"cells": "2 x LR44"},
	"game_and_watch_tc58":     {"cells": "2 x LR44"},
	"game_and_watch_sm91":     {"cells": "2 x LR44"},
	"game_and_watch_cj93":     {"cells": "2 x LR44"},
	"game_and_watch_tb94":     {"cells": "2 x LR44"},
	"game_and_watch_dc95":     {"cells": "2 x LR44"},
	"game_and_watch_mk96":     {"cells": "2 x LR44"},
	"game_and_watch_cj71":     {"cells": "2 x C"},
	"game_and_watch_sm73":     {"cells": "2 x C"},
	# Three cells in each grip, standing the long way.
	# The US Game Gear (the model's build) takes EIAJ-03, the MK-2103 it shipped with;
	# Japan's and Europe's took a 5.5 x 2.1 in another jack (gamegear_ac_adapter).
	"game_gear":                {"cells": "6 x AA", "brick": "sega_mk2103_adapter", "plug": "eiaj_03",
		"dc_jack": "res://Scenes/Objects/cables/gg_dc_port.tscn",
		"bay": {"size": "AA", "count": 3, "along": "z", "at": [0.36, 0.0], "split": true}},
	# The PAG-1200's plug is the Game Boy's 3.5 mm one (PowerBrickCatalog), so the jack too.
	"atari_lynx":               {"cells": "6 x AA", "brick": "lynx_ac_adapter",
		"dc_jack": "res://Scenes/Objects/cables/dmg_dc_port.tscn",
		"bay": {"size": "AA", "count": 3, "along": "z", "at": [0.36, 0.0], "split": true}},
	"wonderswan":               {"cells": "1 x AA",
		"bay": {"size": "AA", "count": 1, "along": "x", "at": [0.0, 0.3]}},
	"wonderswan_color":         {"cells": "1 x AA",
		"bay": {"size": "AA", "count": 1, "along": "x", "at": [0.0, 0.3]}},
	"neo_geo_pocket":           {"cells": "2 x AA", "brick": "ngp_ac_adapter", "plug": "eiaj_01",
		"dc_jack": "res://Scenes/Objects/cables/gbc_dc_port.tscn",
		"bay": {"size": "AA", "count": 2, "along": "x", "at": [0.0, 0.0]}},
	"neo_geo_pocket_color":     {"cells": "2 x AA", "brick": "ngp_ac_adapter", "plug": "eiaj_01",
		"dc_jack": "res://Scenes/Objects/cables/gbc_dc_port.tscn",
		"bay": {"size": "AA", "count": 2, "along": "x", "at": [0.0, 0.0]}},
	"pokemon_mini":             {"cells": "1 x AAA",
		"bay": {"size": "AAA", "count": 1, "along": "x", "at": [0.0, 0.1]}},
	# The bays are the shells' own (shell_handheld_model.gd). The Supervision's jack: a 5.5 x 2.1 read off photographs, 6 V.
	"supervision":              {"inlet": "dc", "takes": "5.5x2.1", "brick": "supervision_ac_adapter", "cells": "4 x AA"},
	"supervision_flat":         {"inlet": "dc", "takes": "5.5x2.1", "brick": "supervision_ac_adapter", "cells": "4 x AA"},
	"megaduck_primitive":       {"cells": "4 x AA", "plug": "barrel_3_5x1_35", "brick": "megaduck_ac_adapter",
		"dc_jack": "res://Scenes/Objects/cables/dmg_dc_port.tscn"},
	# ADAPTOR: 9V DC 300mA on its back. The plug's size is not known: the small barrel its recess has room for.
	"gamecom_primitive":        {"cells": "4 x AA", "plug": "barrel_3_5x1_35", "brick": "gamecom_ac_adapter",
		"dc_jack": "res://Scenes/Objects/cables/dmg_dc_port.tscn"},
	# ── expansions with a supply of their own (ExpansionPower), by expansion id ───
	# The 32X's ADAPTOR jack: the MK-2103's EIAJ-03, a second adapter beside the
	# Genesis's (RetroXR-models sega/32x/console build_32x.py, its DCInPort).
	"sega_32x":                 {"inlet": "dc", "takes": "EIAJ-03", "brick": "sega_mk2103_adapter"},
	# The 1541's own supply is inside it: an IEC C14 inlet on its back, the room's
	# Power Cord going in. Off, the 64 runs without it (ExpansionPower.dead_unit).
	"c1541":                    {"inlet": "c14"},
	"vic20_1541":               {"inlet": "c14"},
	# The C128's drives: the 1571's supply is inside it (a C14 inlet on its back), and the
	# 1541 on a 128 is the 64's. The 1581's brick is not drawn: it runs without one.
	"c128_1571":                {"inlet": "c14"},
	"c128_1541":                {"inlet": "c14"},
	# The 1050's and the 1010's 9 V AC, on the same barrel plug (the 1010's own adapter is not
	# drawn: the 1050's runs it, as on the hardware), and the SF354's own supply.
	"atari_1050":               {"inlet": "dc", "plug": "barrel_5_5x2_5", "brick": "atari1050_power_supply"},
	"atari_1010":               {"inlet": "dc", "plug": "barrel_5_5x2_5", "brick": "atari1050_power_supply"},
	"atari_sf354":              {"inlet": "dc", "plug": "atari_sf354_power_plug", "brick": "atari_sf354_power_supply"},
	# The HBD-50's supply is inside it, on a mains cord of its own that does not come off. The
	# SDC-500's DC IN 6V has no row: the recorder also runs on batteries.
	"sony_hbd50":               {"inlet": "cord"},
	# The DDI-1 drive's too, beside a computer that takes its 5 V from the monitor.
	"amstrad_ddi1":             {"inlet": "cord"},
	# The Supervision TV-Link's own supply: DC 9V on its back or four AA cells, in the bay its shell draws.
	"supervision_tvlink":       {"inlet": "dc", "lamp": "PowerLamp", "takes": "5.5x2.1", "brick": "supervision_tvlink_ac_adapter", "cells": "4 x AA",
		"shell_bay": {"door": "BatteryDoor", "cover": "supervision_tvlink_battery_cover", "out": Vector3.DOWN}},
	# The Amiga 1010 runs off the computer's DISK DRIVE port (its +5 and +12 V are on the
	# DB-23): no row, always powered, as on the hardware.
	# The Sega CD's own (Model 1 and 2): the MK-1602's 5.5 x 2.1, beside the Genesis's.
	"sega_cd":                  {"inlet": "dc", "takes": "5.5x2.1", "brick": "sega_mk1602_adapter"},
	# The Disk System's drive: its HVC-025 (plug UNVERIFIED) or six C cells, in a bay
	# underneath (where on the real drive is not verified).
	"fds":                      {"inlet": "dc", "takes": "5.5x2.1", "brick": "hvc025_ac_adapter",
		"cells": "6 x C", "bay": {"size": "C", "count": 6, "along": "x", "at": [0.0, 0.0]}},
	# The Satellaview's DC IN takes the Super NES's fat plug: the AV selector's lead (SHVC-030),
	# or the SHVC-032 itself. Its DC OUT (`dc_out`) has power while its DC IN does, and the
	# SHVC-033 relay carries it up into the Super Famicom's DC IN (ExpansionPower, DcOutlet).
	"satellaview":              {"inlet": "dc", "plug": "snes_dc_plug", "brick": "shvc032_ac_adapter",
		"dc_out": "snes_dc_plug"},
	# Nothing on the console: the VUE-007 pack (6 x AA) or the VUE-011 tap clips onto
	# the controller, and the supply comes up its cord.
	"virtualboy":               {"cells": "6 x AA, in the controller's pack", "through": "controller"},
}

## Rows a mod adds or replaces (ModApi), over the shipped ones.
static var extra := {}


## The row for a machine: its model's, else its platform's, else {}. A mod's model
## row's own `"power"` is laid OVER what it would otherwise get (its platform's, or
## its stand-in's), so a Game Boy shell that says what its jack takes (`takes`) keeps
## the stand-in's cells and bay, and a PSone's {inlet: "dc", ...} replaces the fat
## PlayStation's C8 field by field.
static func for_machine(model_id: String, systemid: String) -> Dictionary:
	var own: Variant = SystemModelRegistry.row_for(model_id).get("power") if not model_id.is_empty() else null
	var base := _base_for(model_id, systemid)
	if own is Dictionary and not (own as Dictionary).is_empty():
		return base.merged(own as Dictionary, true)
	return base


## Whether `id` has a row of its own (a mod's or the game's), not one fallen back to.
static func has_row(id: String) -> bool:
	return extra.has(id) or _ROWS.has(id)


static func _base_for(model_id: String, systemid: String) -> Dictionary:
	for key: String in [model_id, systemid]:
		if key.is_empty():
			continue
		if extra.has(key):
			return extra[key]
		if _ROWS.has(key):
			return _ROWS[key]
	# A mod's model of a machine the game has a stand-in for (xenu.gb's colours, a 3DS
	# XL): the stand-in's row, which the facts are about. Rows are keyed by model id, so
	# without this a Game Boy in another shell had no supply at all. A row that names the
	# stand-in it `replaces` takes THAT one's: a platform with two (the Amiga's A500 and
	# A1000) has one supply each, and the first was every mod's.
	var replaces := str(SystemModelRegistry.row_for(model_id).get("replaces", "")) if not model_id.is_empty() else ""
	if not replaces.is_empty() and replaces != model_id:
		if extra.has(replaces):
			return extra[replaces]
		if _ROWS.has(replaces):
			return _ROWS[replaces]
	for stand_in: Variant in SystemModelRegistry.stand_in_ids():
		var stand_in_id := str(stand_in)
		# One that is its own game (a Game & Watch) stands in for no other machine of its platform.
		if stand_in_id != model_id and SystemModelRegistry.platform_of(stand_in_id) == systemid \
				and SystemModelRegistry.games_of(stand_in_id).is_empty():
			if extra.has(stand_in_id):
				return extra[stand_in_id]
			if _ROWS.has(stand_in_id):
				return _ROWS[stand_in_id]
	return {}


## The connector a profile's inlet takes, or "" for one with none.
static func inlet_connector(profile: Dictionary) -> String:
	match str(profile.get("inlet", "")):
		"c8":
			return "iec_c7_plug"
		"c8p":
			return "iec_c7_polarized_plug"
		"c14":
			return "iec_c13_plug"
		"c18":
			return "iec_c17_plug"
		"dc", "dock":
			return plug_of(profile)
	return ""


## The connector of the plug a profile's DC jack takes: its `takes` in the models'
## words, else its `plug`, else "".
static func plug_of(profile: Dictionary) -> String:
	var takes := str(profile.get("takes", ""))
	return Connectors.of_takes(takes) if not takes.is_empty() else str(profile.get("plug", ""))
