## SystemModelRegistry — every hardware model RetroXR can wear, in one flat table.
##
## A model is a first-class thing with an id, not a "variant" of another model. Two
## models for the same platform are two rows that know nothing about each other, so
## either can be added or deleted without touching the other. Deleting a model is
## deleting its row and its files.
##
## "Primitive" here is only a NAME for a kind of model. It is not a mode, a flag, or
## a branch: nothing anywhere asks "am I primitive?" to decide what to load.
##
## `requires` and the availability check below have no row to act on today — every
## model ships with the app. They stay because they are the contract a model with
## external assets plugs into, and because `resolve()` leans on them to keep a save
## naming a model this build does not have from ever landing on nothing.
##
## This replaced four dictionaries in system.gd with precedence rules between them
## (`_MODEL_SCENES`, `_MODEL_SCENE_VARIANTS`, `_MODEL_VARIANTS`, `_MODEL_SCRIPTS`),
## keyed by concatenated "systemid:variant" strings, plus two special-case branches
## on a magic "primitive" variant. Notes from unpicking that:
##
##   * `_MODEL_VARIANTS` was entirely dead — all three of its keys were shadowed by
##     `_MODEL_SCENE_VARIANTS`, which was tested first.
##   * `_MODEL_SCRIPTS` contributed exactly one reachable row ("dos"); its "nes" and
##     "nintendo_64" entries were shadowed by `_MODEL_SCENES`.
##
## Lives in Data/systems beside system_icons.gd and system_asset_catalog.gd, which
## are the same species: a static table, an availability check, a graceful fallback.
## Keeping it out of Objects/ also stops SpawnCatalog (Data) reaching up into
## RetroSystem (Objects) to ask which models exist.
class_name SystemModelRegistry
extends RefCounted


## The procedural box, labelled "Primitive System" in the menu. It is the stand-in
## for hardware with no primitive model of its own. Unlike the authored primitives,
## which are ordinary rows under their platform, this box fits any console and so
## belongs to no platform — which is why it is not in _ROWS.
const PLACEHOLDER_ID := "placeholder"
const PLACEHOLDER_SCRIPT := "res://Scripts/Objects/system_models/default_model.gd"

const _SCENES := "res://Scenes/Objects/system_models/"

## Every platform the PC tower is the hardware for — the systems SystemInfo marks
## `computer = true`. They are listed rather than derived because _ROWS is a const
## table and SystemInfo is a loaded resource; a new computer system therefore has to
## be added HERE as well as given its .tres, or it falls back to the procedural box.
##
## Not all of these were towers — an Amstrad PCW is a monitor with the machine inside —
## so this is a stand-in for them in the same sense the
## procedural box was, just a far better one: it has the sockets their keyboard,
## mouse, monitor and speakers actually plug into.
##
## Not the C64, the VIC-20, the C128, the Apple II, the Amiga, the two Sinclairs, the two Ataris, the MSX, the Amstrad CPC, the PC-9801, the Sharp X68000 and the FM TOWNS: each has its own body (c64_wedge,
## vic20_wedge, c128_flat, apple2e_primitive, amiga500_wedge, amiga1000_desktop,
## zx81_primitive, zxspectrum_primitive, atari800xl_primitive, atari520st_primitive,
## sony_hb75p_primitive, amstrad_cpc464_primitive,
## pc9801rx2_desktop, sharp_x68000_primitive and fmtowns20f_primitive), and the tower is not offered for them. A room saved with a tower for one becomes its own (RETIRED_ON).
const _SHARED_TOWER_PLATFORMS: Array[String] = [
	"pc88", "x1", "spectravideo",
	"amstrad_pcw", "commander_x16", "rp6502",
]


## Row fields:
##   platform  systemid this model is hardware for, or an ARRAY of them where one
##             model serves several machines. Does NOT replace RetroSystem.systemid
##             — core lookup, MediaDimensions, SystemInfo, SystemIcons and ROM
##             filtering all key off that. The row sits UNDER the platform.
##   label     spawn-menu row text.
##   scene     XOR script. Neither would mean the placeholder.
##   handheld  played in the hand; the menu labels those differently.
##   requires  assets that must be present for this row to be usable. Empty means
##             always available. Declared now, enforced in a later phase.
##   yields    a shipped stand-in that gives way to a mod's own model of its
##             platform: while a mod row serves the platform, it is not offered
##             (rows_for). The C64's primitive wedge, which xenu.c64's breadbin
##             replaces. A room saved with it keeps it (resolve by id).
##   replaces  on a MOD's row: the one shipped stand-in it gives way to, for a platform
##             with several (the Amiga's A500 and A1000: xenu.amiga500's row names
##             "amiga500_wedge", so the A1000's stand-in is still offered beside it). A
##             mod row without it replaces every yielding row of its platform, as before.
##
## Order matters: the FIRST row for a platform is that platform's default, which is
## what an empty model_id resolves to.
const _ROWS: Dictionary = {
	# --- consoles -------------------------------------------------------------
	# `requires` names each detailed model's GLB, so a build without the asset lists
	# the platform's stand-in instead of a row that cannot spawn.
	"atari_2600":           {"platform": "atari2600", "label": "Atari 2600",
		"script": "res://Scripts/Objects/system_models/atari_2600_model.gd",
		"requires": ["res://imported-assets/consoles/atari_2600/atari_2600_console.glb"]},
	"nes":                  {"platform": "nes", "label": "Nintendo Entertainment System",
		"scene": _SCENES + "nes.tscn",
		"requires": ["res://imported-assets/consoles/nes/nes_console.glb"]},
	# Primitive geometry, no GLB, so no `requires`. A separate platform from the
	# NES rather than a second shell for it, because Controller II carries a
	# microphone and an NES pad has none.
	"famicom":              {"platform": "famicom", "label": "Family Computer",
		"scene": _SCENES + "famicom_primitive.tscn"},
	"playstation":          {"platform": "psx", "label": "PlayStation",
		"script": "res://Scripts/Objects/system_models/playstation_model.gd",
		"requires": ["res://imported-assets/consoles/playstation/ps1_console.glb"]},
	"dreamcast":            {"platform": "dreamcast", "label": "Dreamcast",
		"script": "res://Scripts/Objects/system_models/dreamcast_model.gd",
		"requires": ["res://imported-assets/consoles/dreamcast/dreamcast_console.glb"]},
	# A scene row with the model script on its root: primitive geometry, no GLB, so
	# there is no `requires` to declare. It also still carries the core options the
	# Wii cannot run correctly without.
	"wii":                  {"platform": "wii", "label": "Wii", "sockets": ["wii_av_plug"],
		"scene": _SCENES + "wii_primitive.tscn"},
	# Built in code in RetroXR-models' frame (RetroSystemModelWiiU), so the detailed
	# model can take its place later with the same marker names.
	"wiiu":                 {"platform": "wiiu", "label": "Wii U", "sockets": ["wii_av_plug"],
		"scene": _SCENES + "wiiu_primitive.tscn"},
	"nintendo_64":          {"platform": "n64", "label": "Nintendo 64", "sockets": ["n64_av_plug"],
		"scene": _SCENES + "nintendo_64_primitive.tscn"},
	# The Model 2, not the Model 1: it is the shell there is a licensed model of.
	"genesis":              {"platform": "genesis", "label": "Genesis (Model 2)", "sockets": ["genesis_av_plug"],
		"script": "res://Scripts/Objects/system_models/genesis_model.gd",
		"requires": ["res://imported-assets/consoles/genesis/genesis_console.glb"]},
	# Primitive geometry at the sizes of RetroXR-models' sega/pico/console: pad, keys, pages and a pen on a cord.
	"sega_pico":            {"platform": "sega_pico", "label": "Sega Pico", "sockets": ["genesis_av_plug"],
		"scene": _SCENES + "sega_pico_primitive.tscn"},
	# --- computers ------------------------------------------------------------
	# One row across every computer platform rather than eighteen near-identical
	# ones. The tower is a single model that happens to fit them all; copies would
	# only be eighteen places for it to rot.
	# Other computers keep the shared shell. Saved IBM PCs migrate via RETIRED_ON.
	"pc_tower":             {"platform": _SHARED_TOWER_PLATFORMS, "label": "PC Tower",
		"scene": _SCENES + "pc_tower.tscn"},
	# The PC's tower: the case opened, its board, drives and disks parts the player seats (docs/dev/pc.md). A machine spawned
	# bare comes with a prebuilt PC in it (SpawnMenuController); the card's own row is the empty case (`card_label`), the
	# prebuilt PCs beside it, and none of this needs the closed tower.
	"pc_modular":           {"platform": SystemIds.PC_MEDIA, "label": "PC Tower", "card_label": "Empty PC Tower",
		"scene": _SCENES + "pc_modular.tscn"},
	# The Commodore 64's own body, the breadbin wedge, in primitives at the sizes of
	# RetroXR-models' commodore/c64/console: the keyboard, the expansion port, the
	# joystick ports, the 7-pin DIN and the Datasette's and 1541's sockets. The 64's
	# only shipped model, and a mod's C64 replaces it.
	"c64_wedge":            {"platform": "c64", "label": "Commodore 64", "yields": true,
		"scene": _SCENES + "c64_wedge.tscn", "sockets": ["c64_av_plug"]},
	# The VIC-20 CR on the same wedge (RetroSystemModelVic20Wedge) at the sizes of
	# RetroXR-models' commodore/vic20/console: one control port, the expansion port for
	# its wide cartridges, the 64's 7-pin supply. Its only shipped model; xenu.vic20's
	# breadbin replaces it.
	"vic20_wedge":          {"platform": "vic20", "label": "Commodore VIC-20", "yields": true,
		"scene": _SCENES + "vic20_wedge.tscn", "sockets": ["vic20_av_plug"]},
	# The flat Commodore 128 (RetroSystemModelC128Flat) at the sizes of RetroXR-models'
	# commodore/c128/console: its 92 keys, the expansion port, two control ports, the
	# square 5-pin supply, the serial, cassette, video and RGBI sockets, RESET. Its only
	# shipped model; xenu.c128's replaces it.
	"c128_flat":            {"platform": "commodore_c128", "label": "Commodore 128", "yields": true,
		"scene": _SCENES + "c128_flat.tscn", "sockets": ["c128_av_plug"]},
	# The Apple IIe (RetroSystemModelApple2e) at the sizes of RetroXR-models'
	# apple/apple2/console: its 63 keys, the composite VIDEO phono, the game port, a C14
	# inlet, its own speaker, and the openings the Disk II drives' ribbons go in. Its only
	# shipped model; a mod's own replaces it.
	"apple2e_primitive":    {"platform": "apple2", "label": "Apple IIe", "yields": true,
		"scene": _SCENES + "apple2e_primitive.tscn"},
	# Sinclair's two (RetroSystemModelZx81, RetroSystemModelZxSpectrum) at the sizes of
	# RetroXR-models' sinclair/zx81/console and sinclair/zx-spectrum/console: their keys, the
	# sockets and the board's expansion edge at the back (the ZX81's phonos in its left side),
	# their name badge for POWER, which neither machine had a switch for.
	"zx81_primitive":       {"platform": "zx81", "label": "Sinclair ZX81", "yields": true,
		"scene": _SCENES + "zx81_primitive.tscn"},
	"zxspectrum_primitive": {"platform": "zxspectrum", "label": "ZX Spectrum", "yields": true,
		"scene": _SCENES + "zxspectrum_primitive.tscn"},
	# Atari's two (RetroSystemModelAtari800XL, RetroSystemModelAtari520ST) at the sizes of
	# RetroXR-models' atari/800xl/console and atari/520st/console: the 800XL's keys and console
	# keys, its cartridge slot under two doors and its SIO socket; the ST's keys, its mouse and
	# joystick ports, and the sockets its drive and its monitors' cable go in.
	"atari800xl_primitive": {"platform": "atari800", "label": "Atari 800XL", "yields": true,
		"scene": _SCENES + "atari800xl_primitive.tscn", "sockets": ["vic20_av_plug"]},
	"atari520st_primitive": {"platform": "atarist", "label": "Atari 520ST", "yields": true,
		"scene": _SCENES + "atari520st_primitive.tscn", "sockets": ["atari_st_monitor_plug"]},
	# The Sony Hit Bit HB-75P (RetroSystemModelSonyHb75p) at RetroXR-models' sony/msx/console
	# sizes: its 74 keys and RESET, slot 1 under its lid, slot 2 in the hood at the back, two
	# joystick ports in its right side, and its back panel. The MSX's only body.
	"sony_hb75p_primitive": {"platform": "msx", "label": "Sony Hit Bit HB-75P", "yields": true,
		"scene": _SCENES + "sony_hb75p_primitive.tscn", "sockets": ["msx_av_plug", "scart_plug"]},
	# The Amstrad CPC 464 (RetroSystemModelAmstradCpc464) at the sizes of RetroXR-models'
	# amstrad/cpc/console: its 74 keys, the cassette deck under its lid, and the sockets of its
	# back. Its 5 V comes from its monitor. The CPC's only body.
	"amstrad_cpc464_primitive": {"platform": "amstradcpc", "label": "Amstrad CPC 464", "yields": true,
		"scene": _SCENES + "amstrad_cpc464_primitive.tscn", "sockets": ["amstrad_monitor_plug"]},
	# The NEC PC-9801RX2 (RetroSystemModelPc9801Rx2) at the sizes of RetroXR-models' nec/pc98/console:
	# two 5.25-inch drives (FDD1 works), the keyboard's and the mouse's jacks in front, ANALOG RGB on
	# the back. Its keyboard is a unit of its own (pc98_keyboard). The PC-98's only body.
	"pc9801rx2_desktop":    {"platform": "pc98", "label": "NEC PC-9801RX2", "yields": true,
		"scene": _SCENES + "pc9801rx2_desktop.tscn", "sockets": ["pc98_rgb_plug"]},
	# Fujitsu's FM TOWNS 20F (RetroSystemModelFmTowns20F) at the sizes of RetroXR-models'
	# fujitsu/fmtowns/console: a CD upright behind the front's door, a 3.5-inch drive, two pad ports.
	# Its keyboard is a unit of its own (fmtowns_keyboard). The FM TOWNS' only body.
	"fmtowns20f_primitive": {"platform": "fmtowns", "label": "Fujitsu FM TOWNS 20F", "yields": true,
		"script": "res://Scripts/Objects/system_models/fmtowns20f_model.gd", "sockets": ["fmtowns_rgb_plug"]},
	# The PlayStation 4s (RetroSystemModelPs4 and its two). HDMI OUT is their picture and sound; no captive lead.
	"ps4_primitive":        {"platform": "ps4", "label": "PlayStation 4 (CUH-1000)", "yields": true,
		"script": "res://Scripts/Objects/system_models/ps4_model.gd", "sockets": ["hdmi_plug", "toslink_plug"]},
	"ps4slim_primitive":    {"platform": "ps4", "label": "PlayStation 4 Slim (CUH-2000)", "yields": true,
		"script": "res://Scripts/Objects/system_models/ps4_slim_model.gd", "sockets": ["hdmi_plug"]},
	"ps4pro_primitive":     {"platform": "ps4", "label": "PlayStation 4 Pro (CUH-7000)", "yields": true,
		"script": "res://Scripts/Objects/system_models/ps4_pro_model.gd", "sockets": ["hdmi_plug", "toslink_plug"]},
	# Mattel's HyperScan (RetroSystemModelHyperscan): a disc console whose right half is a card plate
	# that folds over it. No sockets: its composite lead is wired on.
	"hyperscan_primitive":  {"platform": "hyperscan", "label": "Mattel HyperScan", "yields": true,
		"script": "res://Scripts/Objects/system_models/hyperscan_model.gd", "sockets": []},
	# VTech's V.Flash (RetroSystemModelVFlash), its A/V cord wired on.
	"vflash_primitive":     {"platform": "vflash", "label": "VTech V.Flash", "yields": true,
		"script": "res://Scripts/Objects/system_models/vflash_model.gd", "sockets": []},
	# Emerson's Arcadia 2001 (RetroSystemModelArcadia2001): two keypads and a TV cord, all wired on.
	"arcadia2001_primitive": {"platform": "arcadia", "label": "Emerson Arcadia 2001", "yields": true,
		"script": "res://Scripts/Objects/system_models/arcadia2001_model.gd", "sockets": []},
	# The Vectrex (RetroSystemModelVectrex) at RetroXR-models' gce/vectrex/console sizes: its own
	# upright screen and speaker, its knob, RESET, two ports in the bay its control panel folds into.
	# No sockets: it has no video output.
	"vectrex_primitive":    {"platform": "vectrex", "label": "Vectrex", "yields": true,
		"scene": _SCENES + "vectrex_primitive.tscn", "sockets": []},
	# The Sharp X68000 EXPERT (RetroSystemModelSharpX68000) at the sizes of RetroXR-models'
	# sharp/x68000/console: its two towers, two 5.25-inch drives read at once (SecondDrive), and the
	# sockets of its front and back; its keyboard and its mouse are objects of their own. The
	# X68000's only body.
	"sharp_x68000_primitive": {"platform": "x68000", "label": "Sharp X68000 EXPERT", "yields": true,
		"scene": _SCENES + "sharp_x68000_primitive.tscn", "sockets": ["x68000_rgb_plug"]},
	# The Amiga 500 wedge (RetroSystemModelAmiga500) at the sizes of RetroXR-models'
	# commodore/amiga500/console: its 94 keys, the internal drive in its right end with
	# EJECT, the trapdoor bay the A501 goes in, the side expansion cover, and every socket
	# of its back panel. The Amiga's default; xenu.amiga500's replaces it.
	"amiga500_wedge":       {"platform": "amiga", "label": "Amiga 500", "yields": true,
		"scene": _SCENES + "amiga500_wedge.tscn"},
	# The Amiga 1200 (RetroSystemModelAmiga1200) at the sizes of commodore/amiga1200/console:
	# the tilted slab with its 96 keys, the drive along the slope in its right end, the
	# A500's sockets in its own order. Its supply plugs in as the A500's does.
	"amiga1200_wedge":      {"platform": "amiga", "label": "Amiga 1200", "yields": true,
		"scene": _SCENES + "amiga1200_wedge.tscn"},
	# The Amiga 1000 (RetroSystemModelAmiga1000) at the sizes of commodore/amiga1000/
	# console: the desktop unit with its drive, its keyboard garage and its keyboard's
	# 4P4C socket in front (the keyboard is a unit of its own on its coiled lead,
	# amiga1000_keyboard), the ports on its back and right side, a C14 inlet. xenu.amiga1000
	# replaces it.
	"amiga1000_desktop":    {"platform": "amiga", "label": "Amiga 1000", "yields": true,
		"scene": _SCENES + "amiga1000_desktop.tscn"},

	# --- handhelds ------------------------------------------------------------
	# The "(primitive)" suffix is now redundant — these are the only models their
	# platforms have — but the ids are what saves and peers name, so they stay.
	"game_boy_primitive":   {"platform": "gb", "label": "Game Boy", "handheld": true,
		"scene": _SCENES + "game_boy_primitive.tscn"},
	# The Game Boy stood in for this one until it had a shell of its own, and the
	# Game Boy's panel is the DMG's four greens — which is what a Color game was
	# drawn in. Without a row a gbc tile would be offered a console box, a pad and
	# an AV lead.
	"game_boy_color_primitive": {"platform": "gbc", "label": "Game Boy Color", "handheld": true,
		"scene": _SCENES + "game_boy_color_primitive.tscn"},
	# The Game Boy Advance's ONE model, as the Game Boy has one: a mod (xenu.gba)
	# replaces it in place. Own work: the debranded mobile LOD0 of
	# RetroXR-models/nintendo/gba/console, fitted to a laser scan. The id is the one
	# the unbundled model it replaces had, so a save from before that model was
	# removed spawns this one; the block stand-in it shared the card with is RETIRED
	# onto it (below).
	"game_boy_advance":     {"platform": "gba", "label": "Game Boy Advance", "handheld": true,
		"scene": _SCENES + "game_boy_advance.tscn",
		"requires": ["res://imported-assets/consoles/game_boy_advance/gba_console.glb"]},
	"game_boy_advance_sp_primitive": {"platform": "gba", "label": "Game Boy Advance SP", "handheld": true,
		"scene": _SCENES + "game_boy_advance_sp_primitive.tscn"},
	"nds_primitive":        {"platform": "nds", "label": "DS", "handheld": true,
		"scene": _SCENES + "nds_primitive.tscn"},
	# The DSi and the DSi XL (RetroSystemModelDSi) at the sizes of nintendo/ds/console-dsi and console-dsi-xl: no SLOT-2,
	# POWER under the pad, the WAP-002's socket. xenu.dsi and xenu.dsixl replace them.
	"dsi_primitive":        {"platform": "nds", "label": "DSi", "handheld": true, "yields": true,
		"scene": _SCENES + "dsi_primitive.tscn"},
	"dsi_xl_primitive":     {"platform": "nds", "label": "DSi XL", "handheld": true, "yields": true,
		"scene": _SCENES + "dsi_xl_primitive.tscn"},
	"n3ds_primitive":       {"platform": "n3ds", "label": "3DS", "handheld": true,
		"scene": _SCENES + "n3ds_primitive.tscn"},
	"psp_primitive":        {"platform": "psp", "label": "PSP", "handheld": true,
		"scene": _SCENES + "psp_primitive.tscn"},
	"psvita_primitive":     {"platform": "psvita", "label": "PS Vita", "handheld": true,
		"scene": _SCENES + "psvita_primitive.tscn"},
	# Nokia's two N-Gages on the Symbian card, the 2003 phone first.
	"ngage_primitive":      {"platform": "symbian", "label": "N-Gage", "handheld": true,
		"scene": _SCENES + "ngage_primitive.tscn"},
	"ngage_qd_primitive":   {"platform": "symbian", "label": "N-Gage QD", "handheld": true,
		"scene": _SCENES + "ngage_qd_primitive.tscn"},
	# Texas Instruments' calculator, the Wenquxing dictionary and the Coolbar phone.
	"ti83_primitive":       {"platform": "ti_83", "label": "TI-83", "handheld": true, "yields": true,
		"scene": _SCENES + "ti83_primitive.tscn"},
	"nc1020_primitive":     {"platform": "wenquxing", "label": "NC1020", "handheld": true, "yields": true,
		"scene": _SCENES + "nc1020_primitive.tscn"},
	"nicai_i9_primitive":   {"platform": "coolbar", "label": "MORAL i9", "handheld": true, "yields": true,
		"scene": _SCENES + "nicai_i9_primitive.tscn"},
	"virtual_boy_primitive": {"platform": "virtualboy", "label": "Virtual Boy",
		"scene": _SCENES + "virtual_boy_primitive.tscn"},
	"atari_lynx":           {"platform": "atarilynx", "label": "Atari Lynx", "handheld": true,
		"scene": _SCENES + "atari_lynx.tscn"},
	"wonderswan":           {"platform": "wonderswan", "label": "WonderSwan", "handheld": true,
		"scene": _SCENES + "wonderswan.tscn"},
	# The model is drawn for both, so the Color's tile offers it under its name.
	"wonderswan_color":     {"platform": "wonderswancolor", "label": "WonderSwan Color", "handheld": true,
		"scene": _SCENES + "wonderswan.tscn"},
	"game_gear":            {"platform": "gamegear", "label": "Game Gear", "handheld": true,
		"scene": _SCENES + "game_gear.tscn"},
	"neo_geo_pocket":       {"platform": "ngp", "label": "Neo Geo Pocket", "handheld": true,
		"scene": _SCENES + "neo_geo_pocket.tscn"},
	"neo_geo_pocket_color": {"platform": "ngpc", "label": "Neo Geo Pocket Color", "handheld": true,
		"scene": _SCENES + "neo_geo_pocket.tscn"},
	"pokemon_mini":         {"platform": "pokemini", "label": "Pokemon Mini", "handheld": true,
		"scene": _SCENES + "pokemon_mini.tscn"},
	# Two moldings of one machine: the 9205 on its bending neck and the flat GB-2000. Rooms are saved with the first one's id.
	"supervision":          {"platform": "supervision", "label": "Supervision", "handheld": true, "yields": true,
		"scene": _SCENES + "supervision.tscn"},
	"supervision_flat":     {"platform": "supervision", "label": "Supervision (GB-2000)", "handheld": true, "yields": true,
		"scene": _SCENES + "supervision_flat.tscn"},
	"megaduck_primitive":   {"platform": "megaduck", "label": "Mega Duck", "handheld": true, "yields": true,
		"script": "res://Scripts/Objects/system_models/mega_duck_model.gd"},
	"gamecom_primitive":    {"platform": "gamecom", "label": "Tiger game.com", "handheld": true, "yields": true,
		"script": "res://Scripts/Objects/system_models/gamecom_model.gd"},
	# The sixteen Nintendo Game & Watches the gw core plays (RetroSystemModelGameAndWatch): each IS its game (OwnGame).
	# Their table and scenes are made (Tools/gen/gen_game_and_watch.py). xenu.gameandwatch replaces each in place.
	"game_and_watch_pr21": {"platform": "gameandwatch", "label": "Parachute (PR-21)", "handheld": true,
		"scene": _SCENES + "game_and_watch/pr21.tscn", "games": ["Parachute (Nintendo, Wide Screen)"]},
	"game_and_watch_mc25": {"platform": "gameandwatch", "label": "Mickey Mouse (MC-25)", "handheld": true,
		"scene": _SCENES + "game_and_watch/mc25.tscn", "games": ["Mickey Mouse (Nintendo, Wide Screen)"]},
	"game_and_watch_eg26": {"platform": "gameandwatch", "label": "Egg (EG-26)", "handheld": true,
		"scene": _SCENES + "game_and_watch/eg26.tscn", "games": ["Egg (Nintendo, Wide Screen)"]},
	"game_and_watch_tl28": {"platform": "gameandwatch", "label": "Turtle Bridge (TL-28)", "handheld": true,
		"scene": _SCENES + "game_and_watch/tl28.tscn", "games": ["Turtle Bridge (Nintendo, Wide Screen)"]},
	"game_and_watch_sp30": {"platform": "gameandwatch", "label": "Snoopy Tennis (SP-30)", "handheld": true,
		"scene": _SCENES + "game_and_watch/sp30.tscn", "games": ["Snoopy Tennis (Nintendo, Wide Screen)"]},
	"game_and_watch_dk52": {"platform": "gameandwatch", "label": "Donkey Kong (DK-52)", "handheld": true,
		"scene": _SCENES + "game_and_watch/dk52.tscn", "games": ["Donkey Kong (Nintendo, Multi Screen)"]},
	"game_and_watch_jr55": {"platform": "gameandwatch", "label": "Donkey Kong II (JR-55)", "handheld": true,
		"scene": _SCENES + "game_and_watch/jr55.tscn", "games": ["Donkey Kong II (Nintendo, Multi Screen)"]},
	"game_and_watch_mw56": {"platform": "gameandwatch", "label": "Mario Bros. (MW-56)", "handheld": true,
		"scene": _SCENES + "game_and_watch/mw56.tscn", "games": ["Mario Bros. (Nintendo, Multi Screen)"]},
	"game_and_watch_tc58": {"platform": "gameandwatch", "label": "Lifeboat (TC-58)", "handheld": true,
		"scene": _SCENES + "game_and_watch/tc58.tscn", "games": ["Lifeboat (Nintendo, Multi Screen)"]},
	"game_and_watch_sm91": {"platform": "gameandwatch", "label": "Snoopy (SM-91)", "handheld": true,
		"scene": _SCENES + "game_and_watch/sm91.tscn", "games": ["Snoopy (Nintendo, Panorama Screen)"]},
	"game_and_watch_cj93": {"platform": "gameandwatch", "label": "Donkey Kong Jr. (CJ-93)", "handheld": true,
		"scene": _SCENES + "game_and_watch/cj93.tscn", "games": ["Donkey Kong Jr. (Nintendo, Panorama Screen)"]},
	"game_and_watch_tb94": {"platform": "gameandwatch", "label": "Mario's Bombs Away (TB-94)", "handheld": true,
		"scene": _SCENES + "game_and_watch/tb94.tscn", "games": ["Mario's Bombs Away (Nintendo, Panorama Screen)"]},
	"game_and_watch_dc95": {"platform": "gameandwatch", "label": "Mickey Mouse (DC-95)", "handheld": true,
		"scene": _SCENES + "game_and_watch/dc95.tscn", "games": ["Mickey Mouse (Nintendo, Panorama Screen)"]},
	"game_and_watch_mk96": {"platform": "gameandwatch", "label": "Donkey Kong Circus (MK-96)", "handheld": true,
		"scene": _SCENES + "game_and_watch/mk96.tscn", "games": ["Donkey Kong Circus (Nintendo, Panorama Screen)"]},
	"game_and_watch_cj71": {"platform": "gameandwatch", "label": "Donkey Kong Jr. Table Top (CJ-71)", "handheld": true,
		"scene": _SCENES + "game_and_watch/cj71.tscn", "games": ["Donkey Kong Jr. (Nintendo, Table Top)"]},
	"game_and_watch_sm73": {"platform": "gameandwatch", "label": "Snoopy Table Top (SM-73)", "handheld": true,
		"scene": _SCENES + "game_and_watch/sm73.tscn", "games": ["Snoopy (Nintendo, Table Top)"]},
	# Three small consoles (RetroSystemModelAnchored): xenu.supracan, xenu.gametank and xenu.uzebox
	# replace each in place.
	"supracan_primitive":   {"platform": "supracan", "label": "Super A'Can", "yields": true,
		"scene": _SCENES + "supracan_primitive.tscn"},
	"gametank_primitive":   {"platform": "gametank", "label": "GameTank", "yields": true,
		"scene": _SCENES + "gametank_primitive.tscn"},
	"uzebox_primitive":     {"platform": "uzebox", "label": "Uzebox", "yields": true,
		"scene": _SCENES + "uzebox_primitive.tscn", "sockets": ["composite_plug", "svideo_plug"]},
	# Casio's Loopy (docs/dev/loopy.md), the same way: xenu.loopy.
	"loopy_primitive":      {"platform": "loopy", "label": "Casio Loopy", "yields": true,
		"scene": _SCENES + "loopy_primitive.tscn"},
	# The CD-i players (docs/dev/cdi.md) at the sizes of RetroXR-models' philips/cd-i and sony/cd-i:
	# RetroSystemModelCdiPlayer, and RetroSystemModelCdiPortable for the 350 and the Discman, which are
	# not flagged handheld -- the flag is the whole platform's.
	"cdi910_primitive": {"platform": "cdi", "label": "Philips CD-i 910", "yields": true,
		"scene": _SCENES + "cdi910_primitive.tscn", "sockets": ["composite_plug", "svideo_plug", "coax_plug"]},
	"cdi220mk1_primitive": {"platform": "cdi", "label": "Philips CD-i 220 (first generation)", "yields": true,
		"scene": _SCENES + "cdi220mk1_primitive.tscn", "sockets": ["composite_plug", "svideo_plug", "scart_plug"]},
	"cdi220_primitive": {"platform": "cdi", "label": "Philips CD-i 220", "yields": true,
		"scene": _SCENES + "cdi220_primitive.tscn", "sockets": ["composite_plug", "svideo_plug", "coax_plug"]},
	"cdi210_primitive": {"platform": "cdi", "label": "Philips CD-i 210", "yields": true,
		"scene": _SCENES + "cdi210_primitive.tscn", "sockets": ["composite_plug", "scart_plug"]},
	"cdi450_primitive": {"platform": "cdi", "label": "Philips CD-i 450", "yields": true,
		"scene": _SCENES + "cdi450_primitive.tscn", "sockets": ["composite_plug"]},
	"cdi550_primitive": {"platform": "cdi", "label": "Philips CD-i 550", "yields": true,
		"scene": _SCENES + "cdi550_primitive.tscn", "sockets": ["composite_plug"]},
	"cdi470_primitive": {"platform": "cdi", "label": "Philips CD-i 470", "yields": true,
		"scene": _SCENES + "cdi470_primitive.tscn", "sockets": ["composite_plug"]},
	"cdi490_primitive": {"platform": "cdi", "label": "Philips CD-i 490", "yields": true,
		"scene": _SCENES + "cdi490_primitive.tscn", "sockets": ["composite_plug"]},
	"cdi605_primitive": {"platform": "cdi", "label": "Philips CD-i 605T", "yields": true,
		"scene": _SCENES + "cdi605_primitive.tscn", "sockets": ["composite_plug", "svideo_plug"]},
	"cdi660_primitive": {"platform": "cdi", "label": "Philips CD-i 660", "yields": true,
		"scene": _SCENES + "cdi660_primitive.tscn", "sockets": ["composite_plug", "scart_plug"]},
	"cdi350_primitive": {"platform": "cdi", "label": "Philips CD-i 350", "yields": true,
		"scene": _SCENES + "cdi350_primitive.tscn", "sockets": []},
	"cdi_discman_primitive": {"platform": "cdi", "label": "Sony Intelligent Discman", "yields": true,
		"scene": _SCENES + "cdi_discman_primitive.tscn", "sockets": ["composite_plug"]},
	# --- arcade ---------------------------------------------------------------
	# The one cabinet both arcade tiles play in: screen, coin doors, panels and a JAMMA
	# bay in one piece (docs/dev/arcade.md). THE ID IS PERSISTED in saved rooms and on
	# the netplay wire, so it is final: ArcadeProfiles.CABINET_MODEL_ID says the same.
	"arcade_cabinet_generic": {"platform": ["arcade"], "label": "Morphing Arcade Cabinet",
		"scene": _SCENES + "arcade_cabinet.tscn",
		# The cabinets it can be spawned as and keep (held on the card), the first the one that follows its game.
		"variants_heading": "Cabinet Shape", "variants": ArcadeCabinetShapes.ROWS},
	# The same upright with other controls (DevTools/gen/gen_arcade_cabinet.gd VARIANTS). THESE IDS
	# ARE PERSISTED TOO. Generic stays first, so it is the arcade tile's default. There is no shooting
	# cabinet row: the generic one becomes it when a gun game is in the bay (ArcadeCabinetSpecs.for_game), or is
	# spawned as it (its variants).
	# The Neo Geo MVS: a stick and four buttons.
	# `sockets: []` says it has no phono jacks: the console beside it on the card does, and the card
	# offers the composite lead for it.
	"arcade_cabinet_neogeo": {"platform": "neogeo", "label": "Primitive Neo Geo MVS", "sockets": [],
		"scene": _SCENES + "arcade_cabinet_neogeo.tscn"},
	# The MVS consolized: a console that takes the MVS cassettes (the community builds them; no SNK
	# product), with controller ports on the front and phono AV out on the back like a SNES.
	"neogeo_mvs_console": {"platform": "neogeo", "label": "Primitive Neo Geo AES",
		"scene": _SCENES + "neogeo_console.tscn"},
	# Laserdisc (Daphne): the stick and the sword button; and the one with guns.
	"arcade_cabinet_daphne": {"platform": "daphne", "label": "Primitive Laserdisc Cabinet",
		"scene": _SCENES + "arcade_cabinet_daphne.tscn"},
	"arcade_cabinet_daphne_gun": {"platform": "daphne", "label": "Primitive Laserdisc Gun Cabinet",
		"scene": _SCENES + "arcade_cabinet_daphne_gun.tscn"},
	# Discrete logic (DICE): a paddle dial each.
	"arcade_cabinet_dice": {"platform": "dice", "label": "Primitive DICE Cabinet",
		"scene": _SCENES + "arcade_cabinet_dice.tscn"},
}



## Set by tests to prove a stripped build still resolves every platform to
## something spawnable. Never set at runtime.
static var simulate_missing_assets: bool = false


## Rows contributed by mods, and shipped rows a mod has replaced.
##
## The shipped table above stays a const: a mod cannot edit it, only layer over
## it. Mod rows are merged AFTER the shipped ones so insertion order -- and with
## it the rule that a platform's FIRST row is its default -- keeps a shipped
## model as the default even when a mod adds another for the same platform.
## Overriding that default is a deliberate act (override_mod_row), not a
## side effect of load order.
static var _overlay := ModOverlayTable.new(_ROWS)


## Every row this build can resolve: shipped, with mod overrides applied, plus
## mod rows. Cached because the lookups below call it inside loops.
static func _table() -> Dictionary:
	return _overlay.table()


## Is `row` a usable row? Returns "" when ok, else the reason.
##
## Extracted from DevTools/models/model_registry_probe.gd so the probe and the mod
## loader cannot disagree about what a well-formed row is. The probe checks the
## shipped table at build time; this rejects a bad mod row at REGISTRATION, which
## is the only moment the mod can still be named in the complaint. Getting it
## wrong later means a spawn failing somewhere with no clue who caused it.
static func validate_row(model_id: String, row: Dictionary) -> String:
	if model_id.is_empty():
		return "no id"
	if str(row.get("platform", "")).is_empty() and not (row.get("platform") is Array):
		return "no platform"
	var has_scene: bool = not str(row.get("scene", "")).is_empty()
	var has_script: bool = not str(row.get("script", "")).is_empty()
	if has_scene == has_script:
		return "must have exactly one of scene/script"
	for k: String in ["scene", "script"]:
		var path: String = str(row.get(k, ""))
		# ResourceLoader, not FileAccess: a res:// path inside a mounted pack is
		# remapped, and FileAccess.file_exists reports false for every one.
		if not path.is_empty() and not ResourceLoader.exists(path):
			return "%s does not exist: %s" % [k, path]
	var req: Variant = row.get("requires", [])
	if not (req is Array):
		return "requires must be an array"
	var replaced: Variant = row.get("replaces", "")
	if not (replaced is String):
		return "replaces must be a model id"
	if not (replaced as String).is_empty() and not _ROWS.has(replaced):
		return "replaces names no shipped model: %s" % replaced
	var sets: Variant = row.get("romsets", [])
	if not (sets is Array):
		return "romsets must be an array of romset names"
	for r: Variant in sets:
		if not (r is String) or (r as String).is_empty():
			return "romsets must be an array of romset names"
	var but: Variant = row.get("except_romsets", [])
	if not (but is Array):
		return "except_romsets must be an array of romset names"
	for r: Variant in but:
		if not (r is String) or (r as String).is_empty():
			return "except_romsets must be an array of romset names"
	var games: Variant = row.get("games", [])
	if not (games is Array):
		return "games must be an array of game names"
	for g: Variant in games:
		if not (g is String) or game_key(g as String).is_empty():
			return "games must be an array of game names"
	return _variants_error(row.get("variants", []))


# ── A cabinet for a game: what the Morphing Arcade Cabinet turns into ────────
#
# A cabinet row may list the romsets it was built for (`"romsets": ["tmnt"]`, the parent
# sets: a clone is found through ArcadeGameProfile.parent_of). When a board of one goes
# into the Morphing Arcade Cabinet, the cabinet becomes that row's cabinet
# (RetroSystemModelArcadeCabinet._swap_target, ScenePersistence.rebuild_system), and it
# turns back when a game no cabinet claims goes in.
#
# `"except_romsets": ["tmnt2pj", ...]` names clones of a listed parent the row does not
# claim (a set that never came in this cabinet: TMNT's 2-player sets were boards for
# other cabinets); they fall to the next row that claims them, or to no cabinet.

## The game's own cabinet that takes the shape of the game in its bay.
const MORPHING_CABINET := "arcade_cabinet_generic"


## The model id of the cabinet built for `romset` (or for its parent set), or "" when no
## row claims it. The first row registered wins.
static func cabinet_for_romset(romset: String) -> String:
	var key := romset.get_file().get_basename().to_lower()
	if key.is_empty():
		return ""
	var parent := ArcadeGameProfile.parent_of(key)
	var table := _table()
	for model_id: String in table:
		var sets: Variant = (table[model_id] as Dictionary).get("romsets", [])
		if not (sets is Array):
			continue
		var but: Variant = (table[model_id] as Dictionary).get("except_romsets", [])
		if but is Array and (but as Array).any(func(r: Variant) -> bool: return str(r).to_lower() == key):
			continue
		for r: Variant in sets:
			var name := str(r).to_lower()
			if name == key or (not parent.is_empty() and name == parent):
				return model_id
	return ""


# ── A machine that is its game (OwnGame): a Game & Watch ─────────────────────
#
# `"games": ["Donkey Kong II (Nintendo, Multi Screen)"]` names the one game a machine is, by its
# ROM file's name without its extension (more than one when the game goes by several). Case, punctuation and spaces
# do not count. The game spawns as that machine, with the game sealed in it, and the
# machine takes no other. It is not on its platform's Systems page: the game's tile is where it comes from. A
# platform with only such rows has its Primitive System there, for the games that have no machine of their own.

## A game's name as it is compared: its letters and digits.
static func game_key(game_name: String) -> String:
	var out := ""
	for c in game_name.to_lower():
		if c.is_valid_int() or c.to_upper() != c:
			out += c
	return out


## The games `model_id` is, [] for a machine that takes any.
static func games_of(model_id: String) -> Array:
	return (_table().get(model_id, {}) as Dictionary).get("games", [])


static func is_game_of(model_id: String, rom_path: String) -> bool:
	var key := game_key(rom_path.get_file().get_basename())
	return not key.is_empty() and games_of(model_id).any(func(g: Variant) -> bool: return game_key(str(g)) == key)


## The spawn tokens of every machine that is one game and can be built.
static func one_game_tokens() -> Array[String]:
	var out: Array[String] = []
	for model_id: String in _table():
		var row: Dictionary = _table()[model_id]
		if row.has("games") and is_available(model_id):
			var platform: Variant = row.get("platform", "")
			var sid := str((platform as Array)[0] if platform is Array else platform)
			out.append(SpawnCatalog.spawn_token(sid, {"kind": "system", "model_id": model_id}))
	return out


## The machine that is this game, or "". The first available row that names it wins.
static func machine_for_game(systemid: String, rom_path: String) -> String:
	if rom_path.is_empty():
		return ""
	var sid := SystemIds.canonical(systemid)
	for model_id: String in _table():
		var row: Dictionary = _table()[model_id]
		if row.has("games") and _serves(row, sid) and is_game_of(model_id, rom_path) and is_available(model_id):
			return model_id
	return ""


# ── Variants: the colors one model comes in ──────────────────────────────────
#
# Not the "variant of another model" this table did away with (see the top of
# the file): a variant here is the SAME shell in another plastic. A row lists
# them as
#
#     "variants": [{"id": "charcoal", "label": "Charcoal Gray", "color": Color(...)}, ...]
#
# and the first is the row as it comes. The menu offers them when the row is
# held (SpawnView._show_model_spawn_options), the console keeps the one picked
# (RetroSystem.model_variant) and its model is told which (RetroSystemModel.
# apply_variant). What an id means is the model's own business.


## What a thing in the room keeps its color under: a property of this name on
## a console (RetroSystem) and on a bay lid (ExpansionCover), and metadata of
## this name on anything else, so that a controller, a remote or a mod's own
## object can be one of several colors without its class knowing.
const VARIANT_KEY := &"model_variant"


## Which of its colors a thing in the room is, by the id its row lists it
## under; "" for one that is as it comes.
static func variant_of(node: Object) -> String:
	if node == null:
		return ""
	if VARIANT_KEY in node:
		return str(node.get(VARIANT_KEY))
	return str(node.get_meta(VARIANT_KEY, ""))


## Give a thing its color. Before it enters the room: that is when a model is
## built and when a mod's hook dresses what it dresses.
##
## A thing with a `model_variant` of its own (a LightGun, a pad's RETRO XR colorways)
## is given it there AND as the meta: a mod dressing that class reads the meta
## (docs/modding.md), and with the property alone the GunCon, GunCon 2, both Saturn
## pads and the SNES multitap never learned the color they were asked for -- an
## "orange" GunCon came out gray, in the room and on its menu tile.
static func set_variant_of(node: Object, variant: String) -> void:
	if node == null:
		return
	if VARIANT_KEY in node:
		node.set(VARIANT_KEY, variant)
	if variant.is_empty():
		node.remove_meta(VARIANT_KEY)
	else:
		node.set_meta(VARIANT_KEY, variant)


## "" for a well-formed `variants`, else what is wrong with it.
static func variants_error(variants: Variant) -> String:
	return _variants_error(variants)


static func _variants_error(variants: Variant) -> String:
	if not (variants is Array):
		return "variants must be an array"
	var seen := {}
	for entry: Variant in variants as Array:
		if not (entry is Dictionary):
			return "a variant must be a dictionary"
		var id: Variant = (entry as Dictionary).get("id", "")
		# No colon: the id rides a spawn token, whose fields colons divide.
		if not (id is String) or (id as String).is_empty() or ":" in (id as String):
			return "a variant needs an id, with no colon in it"
		if seen.has(id):
			return "variant '%s' is listed twice" % id
		seen[id] = true
		var color: Variant = (entry as Dictionary).get("color", Color.WHITE)
		if not (color is Color) and not (color is String and Color.html_is_valid(color as String)):
			return "variant '%s' has a color that is neither a Color nor '#rrggbb'" % id
	return ""


## The colors a row comes in, as it lists them; empty for a model with one.
static func variants_of(model_id: String) -> Array:
	return (row_for(model_id).get("variants", []) as Array).duplicate(true)


## A variant's swatch: its `color`, given as a Color or as "#rrggbb".
static func variant_color(variant: Dictionary) -> Color:
	var color: Variant = variant.get("color", Color(0.18, 0.18, 0.35))
	if color is Color:
		return color as Color
	return Color.html(str(color)) if Color.html_is_valid(str(color)) else Color(0.18, 0.18, 0.35)


## Add a mod's row. Returns "" on success.
static func register_mod_row(model_id: String, row: Dictionary, owner_id: String) -> String:
	if _ROWS.has(model_id):
		return "'%s' is a shipped model; use override_model to replace it" % model_id
	if _overlay.is_mod(model_id):
		return "'%s' is already registered by mod '%s'" % [model_id, _overlay.owner_of(model_id)]
	var checked := row.duplicate(true)
	checked["id"] = model_id
	var err := validate_row(model_id, checked)
	if not err.is_empty():
		return err
	_overlay.add(model_id, checked, owner_id)
	return ""


## Replace a SHIPPED row in place, keeping its id so existing saves still resolve
## to it. Returns "" on success.
static func override_mod_row(model_id: String, row: Dictionary, owner_id: String) -> String:
	if not _ROWS.has(model_id):
		return "'%s' is not a shipped model" % model_id
	if _overlay.has_override(model_id):
		return "'%s' is already overridden by mod '%s'" % [model_id, _overlay.owner_of(model_id)]
	var checked := row.duplicate(true)
	checked["id"] = model_id
	# The sockets are the console's, not the shell's: an override that names none keeps
	# the shipped row's, or the card read it as wearing phono jacks. xenu.wii's Wii lost
	# its card's S-Video, component and SCART leads and gained a Composite Cable that
	# fits nothing on it (2026-12-14).
	if not checked.has("sockets") and (_ROWS[model_id] as Dictionary).has("sockets"):
		checked["sockets"] = (_ROWS[model_id]["sockets"] as Array).duplicate()
		print("[ModelRegistry] %s: override names no sockets; keeps %s" % [model_id, checked["sockets"]])
	var err := validate_row(model_id, checked)
	if not err.is_empty():
		return err
	_overlay.override(model_id, checked, owner_id)
	return ""


## Which mod contributed a model, or "" for a shipped one.
static func owner_of(model_id: String) -> String:
	return _overlay.owner_of(model_id)


## The rows `owner_id` brought or overrode.
static func rows_of_mod(owner_id: String) -> Array:
	var out: Array = []
	var table := _overlay.table()
	for key: String in table:
		if _overlay.owner_of(key) == owner_id:
			out.append(table[key])
	return out


## True for a row a mod brought. Used to keep mod models out of the boot warm.
static func is_mod_row(model_id: String) -> bool:
	return _overlay.is_mod(model_id) or _overlay.has_override(model_id)


## Drop everything a mod registered. Only used when a mod fails part-way through
## register(), so a half-registered mod leaves nothing standing.
static func drop_mod(owner_id: String) -> void:
	_overlay.drop_owner(owner_id)


## Model ids that are gone, each with the row that took its place. A save or a
## peer naming one gets that row, and the machine ADOPTS the new id (current_id),
## so its power profile and next save are the new model's. Without this the
## unknown-id fallback picks the platform's first row, which is right, but the
## stale id stays on the machine: PowerProfiles then found no row for it and
## took the gba platform's other stand-in, the SP, with its built-in battery.
const RETIRED := {
	# 2026-11-28: the block GBA stand-in, which sat on the card beside the detailed
	# shell and which no mod replaced, so a modded room still had a primitive GBA.
	"game_boy_advance_primitive": "game_boy_advance",
}


## Model ids that no longer serve some platforms: id -> the systemids it was taken
## from. A save or a peer naming one for such a platform gets that platform's
## default (its first row, a mod's own model if one is installed), and the machine
## adopts that id, as for RETIRED.
const RETIRED_ON := {
	# 2026-12-10: the tower is no longer offered for the C64 and the VIC-20; each has
	# its own wedge. 2026-12-12: nor for the C128, which has its flat case (c128_flat).
	# 2026-12-14: nor for the Amiga (amiga500_wedge, amiga1000_desktop).
	# 2026-12-22: nor for the Apple II (apple2e_primitive).
	# 2026-12-23: nor for the ZX81 and the ZX Spectrum.
	# 2026-12-24: nor for the Atari 8-bits and the ST.
	# 2026-12-25: nor for the MSX (sony_hb75p_primitive).
	# 2026-12-26: nor for the Amstrad CPC (amstrad_cpc464_primitive).
	# 2026-12-27: nor for the PC-98 (pc9801rx2_desktop) and the Sharp X68000 (sharp_x68000_primitive),
	# nor for the FM TOWNS (fmtowns20f_primitive).
	"pc_tower": ["c64", "vic20", "commodore_c128", "amiga", "apple2", "zx81", "zxspectrum",
		"atari800", "atarist", "msx", "amstradcpc", "pc98", "x68000", "fmtowns"] + SystemIds.PC_MEDIA,
}


## The id this build knows `model_id` as: itself, or what a retired id became. Given
## the platform, a model retired from it (RETIRED_ON) becomes the platform's default.
static func current_id(model_id: String, platform := "") -> String:
	var id := str(RETIRED.get(model_id, model_id))
	if not platform.is_empty() and (RETIRED_ON.get(id, []) as Array).has(platform):
		var rows := rows_for(platform)
		if not rows.is_empty():
			return str((rows[0] as Dictionary).get("id", id))
	return id


## The row for `model_id`, or the best available stand-in. Never returns empty.
##
## Four rules, none of them special cases:
##   1. known and available            -> that row
##   2. known but unavailable          -> platform's best available row
##   3. unknown (a deleted model named by an old save or a peer)  -> same
##   4. empty                          -> platform's first available row
## Rules 2 and 3 are what make deleting a model safe across old saves and peers on
## a different build.
static func resolve(model_id: String, platform: String) -> Dictionary:
	# An explicit placeholder request is an ANSWER, not a miss. Falling through to
	# the platform's first row here meant asking for the procedural box handed back
	# a platform model instead — which is what the test hallway and the menu's
	# "Primitive System" row were both doing.
	if model_id == PLACEHOLDER_ID:
		return placeholder_row()
	model_id = current_id(model_id, platform)
	if not model_id.is_empty():
		if _table().has(model_id):
			if is_available(model_id):
				return _row(model_id)
			push_warning("[models] '%s' is not available in this build; falling back" % model_id)
		else:
			push_warning("[models] unknown model '%s' (deleted?); falling back" % model_id)
	var avail := rows_for(platform)
	if not avail.is_empty():
		return avail[0]
	return placeholder_row()


## Every model scene we have loaded, kept referenced.
##
## Godot's resource cache holds a WEAK reference, so freeing the last instance of
## a model drops its PackedScene and the next spawn re-reads and re-parses the
## whole thing. Measured on desktop 2026-08-01: loading the baked NES cost 442 ms
## cold and 395 ms again after its instance was freed, against 0.0 ms with a
## reference held. Quest storage is far slower than that, and this is paid on
## EVERY spawn.
##
## The cost of holding them is the scenes themselves — meshes and textures for
## models the player has already spawned once. If that becomes a problem on
## device, bound this rather than removing it.
static var _packed_scenes: Dictionary = {}


static func packed_scene(scene_path: String) -> PackedScene:
	var cached: PackedScene = _packed_scenes.get(scene_path)
	if cached != null:
		return cached
	var packed := load(scene_path) as PackedScene
	if packed != null:
		_packed_scenes[scene_path] = packed
	return packed


static func instantiate(row: Dictionary) -> RetroSystemModel:
	var scene_path: String = row.get("scene", "")
	if not scene_path.is_empty():
		var packed := packed_scene(scene_path)
		if packed == null:
			push_warning("[models] failed to load scene: " + scene_path)
			return null
		return packed.instantiate() as RetroSystemModel
	var script_path: String = row.get("script", PLACEHOLDER_SCRIPT)
	var script := load(script_path) as GDScript
	if script == null:
		push_warning("[models] failed to load script: " + script_path)
		return null
	return script.new() as RetroSystemModel


static func placeholder_row() -> Dictionary:
	return {"id": PLACEHOLDER_ID, "platform": "", "label": "Primitive System",
		"script": PLACEHOLDER_SCRIPT, "requires": []}


## Does this row provide hardware for `platform`? The field is a systemid or an
## array of them, and every lookup below goes through here so the two spellings can
## never diverge.
static func _serves(row: Dictionary, platform: String) -> bool:
	var field: Variant = row.get("platform", "")
	if field is Array:
		return (field as Array).has(platform)
	return str(field) == platform


## Every available row for a platform, in author order. The first is its default.
##
## Except that a row shared across several platforms (the PC tower, every computer's
## stand-in) goes after the rows that are this platform's own: a mod that gives the
## Commodore 64 its breadbin makes that the 64's default, where load order alone
## would have left the tower first. A platform with only the shared row keeps it.
##
## And a shipped row that `yields` (the C64's and the VIC-20's primitive wedges) is the
## platform's own only while no mod gives the platform one: with xenu.c64 installed its
## breadbin replaces the wedge, which is not offered.
static func rows_for(platform: String) -> Array:
	var own: Array = []
	var yielding: Array = []
	var shared: Array = []
	for id: String in _table():
		var row: Dictionary = _table()[id]
		if not _serves(row, platform) or not is_available(id):
			continue
		var field: Variant = row.get("platform", "")
		if field is Array and (field as Array).size() > 1:
			shared.append(_row(id))
		elif bool(row.get("yields", false)) and not _overlay.is_mod(id):
			yielding.append(_row(id))
		else:
			own.append(_row(id))
	# Each mod row of the platform takes the place of the stand-in it `replaces`, or of
	# every one when it names none. It takes its PLACE in the order too: with a mod for
	# the A1000 alone, the A500 stand-in is still the Amiga's default (the first row).
	var by_stand_in := {}
	var kept: Array = []
	for r: Dictionary in own:
		if _overlay.is_mod(str(r.get("id", ""))):
			var named := str(r.get("replaces", ""))
			if named.is_empty():
				return own + shared
			if not by_stand_in.has(named):
				by_stand_in[named] = []
			(by_stand_in[named] as Array).append(r)
		else:
			kept.append(r)
	if by_stand_in.is_empty():
		return own + yielding + shared
	var in_place: Array = []
	for r: Dictionary in yielding:
		var id := str(r.get("id", ""))
		if by_stand_in.has(id):
			in_place.append_array(by_stand_in[id])
			by_stand_in.erase(id)
		else:
			in_place.append(r)
	# A row whose stand-in is not offered here (unavailable, or another platform's) leads.
	var loose: Array = []
	for rows: Array in by_stand_in.values():
		loose.append_array(rows)
	return kept + loose + in_place + shared


## Whether the row `model_id` is hardware for `platform` (false for an unknown id).
static func serves(model_id: String, platform: String) -> bool:
	return _table().has(model_id) and _serves(_table()[model_id], platform)


static func is_available(model_id: String) -> bool:
	if not _table().has(model_id):
		return false
	var req: Array = _table()[model_id].get("requires", [])
	if req.is_empty():
		return true
	if simulate_missing_assets:
		return false
	for path: String in req:
		if not ResourceLoader.exists(path):
			return false
	return true


## The single platform a model belongs to, or "" when it does not belong to exactly
## one.
##
## The spawn menu uses this to let the ROW override the systemid carried in a token,
## so a model and the core it loads cannot disagree. A model serving several
## machines has no single answer, and "" hands that decision back to the token —
## which is the only thing that knows WHICH computer was asked for. Same path the
## placeholder already took, and for the same reason.
static func platform_of(model_id: String) -> String:
	if not _table().has(model_id):
		return ""
	var field: Variant = _table()[model_id].get("platform", "")
	return "" if field is Array else str(field)


static func platform_is_handheld(platform: String) -> bool:
	for id: String in _table():
		var row: Dictionary = _table()[id]
		if _serves(row, platform) and bool(row.get("handheld", false)):
			return true
	return false


static func has_any_model(platform: String) -> bool:
	for id: String in _table():
		if _serves(_table()[id], platform):
			return true
	return false


## True when this platform offers a plain model ALONGSIDE an asset-backed one, i.e.
## there is something to fall back to if the asset-backed one is unavailable.
##
## A platform whose only model happens to be plain (atari_lynx, wonderswan, …)
## returns false: nothing is being offered as an alternative to anything.
##
## No row carries external assets today, so this is false everywhere. Dormant by
## design rather than dead: it wakes the moment any model_registry row gains a
## non-empty `requires` — the way a model built on a downloaded or mod-supplied
## asset declares its dependency — and it is then what tells the spawn menu the
## plain model is still there behind the one that cannot be built.
static func has_plain_alternative(platform: String) -> bool:
	var total := 0
	var plain := 0
	for id: String in _table():
		if not _serves(_table()[id], platform):
			continue
		total += 1
		if (_table()[id].get("requires", []) as Array).is_empty():
			plain += 1
	return total > 1 and plain > 0


## A row by id, with "id" filled in. Empty for an unknown id.
static func row_for(model_id: String) -> Dictionary:
	return _row(model_id) if _table().has(model_id) else {}


# NOTE the three functions below read _ROWS directly rather than _table(): they
# are the BOOT WARM set, and mod models are deliberately excluded from it.
# Warming the shipped thirteen stand-ins costs ~1.1 s on a Quest 3, plus ~266 ms
# of first-draw pipeline compile per bespoke shell; letting an arbitrary number
# of mod consoles join that would make boot time a function of how many mods the
# player has installed. A mod model is warmed lazily instead, on first spawn --
# which is safe because the spawn path already awaits ModelWarmer.acquire() for
# every path in a row's `requires` (spawn_menu_controller.gd), and so does a
# save restore (scene_persistence.gd). The cost moves to the first spawn of that
# console rather than to every boot.

## The models that carry no external assets — the stand-ins. Every row, now.
##
## Worth naming because they were the cheap half by a wide margin, which is why
## they are the half ModelWarmer warms. Measured on a Quest 3: warming all thirteen
## costs ~1.1 s and almost no texture memory. Warming is the whole registry, and
## it is cheap because untextured primitives are cheap.
static func stand_in_ids() -> Array:
	var out: Array = []
	for id: String in _ROWS:
		if (_ROWS[id].get("requires", []) as Array).is_empty():
			out.append(id)
	return out


## The rows whose models carry external assets — the bespoke shells, the other
## half of stand_in_ids(). Only rows whose assets are present: ModelWarmer builds
## each of these once at boot, after their GLBs arrive, to compile what it is
## drawn with (266 ms of the Atari's first draw on a Quest 3).
##
## Not a shipped row a mod has replaced in place (_warms_shipped): that would
## build the MOD's model, which the boot warm leaves to its first spawn.
static func bespoke_ids() -> Array:
	var out: Array = []
	for id: String in _ROWS:
		if not (_ROWS[id].get("requires", []) as Array).is_empty() and _warms_shipped(id):
			out.append(id)
	return out


## The external assets the bespoke shells load — the GLB each one names in
## `requires`, deduplicated, and only for rows whose assets are actually present.
##
## These are the other half of stand_in_ids(), and the expensive half: a shell's
## model loads its GLB synchronously in _ready(), which measured 6.9 s on a Quest 3
## for the NES with the main thread blocked and not one frame drawn. ModelWarmer
## pulls them in ahead of time so a spawn finds them in the resource cache.
static func shell_assets() -> Array:
	var out: Array = []
	for id: String in _ROWS:
		if not _warms_shipped(id):
			continue
		for path: String in _ROWS[id].get("requires", []):
			if not out.has(path):
				out.append(path)
	return out


## Whether the boot warm takes a shipped row: its assets are present and no mod
## has replaced it in place. A replaced row's shipped GLB is never drawn (every
## spawn and save of that id gets the mod's model), yet it used to be loaded and
## held for the life of the process: with the player's xenu.* console mods, all
## six bespoke shells, 45-70 MiB of texture for nothing (performance.md, "Memory
## census"). The mod's own model is loaded on its first spawn, as every mod
## model is (mods.md).
static func _warms_shipped(model_id: String) -> bool:
	if _overlay.has_override(model_id):
		return false
	return is_available(model_id)


static func all_ids() -> Array:
	return _table().keys()


static func _row(model_id: String) -> Dictionary:
	var row: Dictionary = (_table()[model_id] as Dictionary).duplicate()
	row["id"] = model_id
	return row
