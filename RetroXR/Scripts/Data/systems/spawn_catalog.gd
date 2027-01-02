## SpawnCatalog — the per-system list of things the spawn menu can spawn.
##
## The Systems tab shows a title card per system; opening a card lists that
## system's spawnable ITEMS — its hardware model(s) plus the peripherals that go
## with it (e.g. PlayStation → Primitive System + Memory Card + Primitive
## Controller + Composite Cable).
##
## Hardware rows are NOT authored here. Every model is a row in
## SystemModelRegistry that already knows its own label and which platform it sits
## under, so this file asks for them and only hand-authors the peripherals. That is
## what makes adding or deleting a model a one-row edit: the menu follows.
##
## Each item is a Dictionary:
##   kind     : "system"     → a RetroSystem console (system.tscn)
##              "peripheral" → an existing pickable scene spawned by name
##   label    : row text — the HARDWARE's name, not a category ("DS Lite",
##              "PSP-1000"), so the row says what it actually spawns
##   model_id : (kind=="system")     the SystemModelRegistry row to spawn
##   variants : (kind=="system")     the colors that row comes in, when it lists
##                                   any: [{id, label, color}], the first its own
##   spawn    : (kind=="peripheral") an EXISTING spawn string that
##                                   SpawnMenuController._on_spawn_requested already
##                                   handles ("retro_controller", "memory_card", …)
class_name SpawnCatalog
extends RefCounted

## The stand-in pad — also the "Primitive Controller" row's spawn token.
const PRIMITIVE_CONTROLLER := "retro_controller"
## The RETRO XR pad's and light gun's colourways, held on their rows
## (RetroPadController.COLOURWAYS, LightGun.COLOURWAYS paint them; the swatch is
## each one's top).
const RETROPAD_VARIANTS: Array = [
	{"id": "charcoal", "label": "Charcoal", "color": Color8(44, 44, 47)},
	{"id": "cream", "label": "Cream", "color": Color8(226, 218, 200)},
	{"id": "red", "label": "Red", "color": Color8(150, 50, 44)},
]


## The arcade bays and their JAMMA lead, on every cabinet's card (see _PERIPHERALS).
const _ARCADE_BAY_ROWS: Array = [
	{"kind": "peripheral", "label": "JAMMA Arcade Bay", "spawn": "arcade_bay_jamma"},
	{"kind": "peripheral", "label": "Neo Geo MVS Arcade Bay", "spawn": "arcade_bay_mvs"},
	{"kind": "peripheral", "label": "Laserdisc Arcade Bay", "spawn": "arcade_bay_laserdisc"},
	{"kind": "peripheral", "label": "DICE Arcade Bay", "spawn": "arcade_bay_discrete"},
	{"kind": "peripheral", "label": "Sega NAOMI", "spawn": "arcade_bay_naomi"},
	{"kind": "peripheral", "label": "Sega NAOMI 2", "spawn": "arcade_bay_naomi2"},
	{"kind": "peripheral", "label": "Sammy Atomiswave", "spawn": "arcade_bay_atomiswave"},
	{"kind": "peripheral", "label": "JAMMA Cable", "spawn": "jamma_cable"},
	# A NAOMI's cords to the cabinet (NaomiHookup): power, JVS, VGA and the two phono leads.
	{"kind": "peripheral", "label": "NAOMI Power Harness", "spawn": "naomi_power_cable"},
	{"kind": "peripheral", "label": "Stereo RCA Cable", "spawn": "stereo_rca_cable"},
	{"kind": "peripheral", "label": "JVS-to-JAMMA Converter", "spawn": "jvs_jamma_converter"},
	# The NAOMI's GD-ROM system (a game's disc and key chip come with the game).
	{"kind": "peripheral", "label": "NAOMI DIMM Board", "spawn": "naomi_dimm_board"},
	{"kind": "peripheral", "label": "NAOMI GD-ROM Drive", "spawn": "naomi_gd_drive"},
	{"kind": "peripheral", "label": "GD-ROM Cable", "spawn": "gd_cable"},
	{"kind": "peripheral", "label": "JVS Cable", "spawn": "jvs_cable"},
	# The coins a cabinet's slots take (ArcadeCoins; the owner, 2026-12-08), on the arcade, NAOMI and Atomiswave cards.
	{"kind": "peripheral", "label": "RETRO XR Arcade Token", "spawn": "arcade_token"},
	{"kind": "peripheral", "label": "US Quarter (25 cents)", "spawn": "coin_us_quarter",
		"variants": ArcadeCoins.QUARTER_VARIANTS},
	{"kind": "peripheral", "label": "100 Yen Coin", "spawn": "coin_jp_100yen",
		"variants": ArcadeCoins.YEN_VARIANTS},
	# Something to carry them in (ArcadeCoinBucket; the owner, 2026-12-08): an arcade's token cup and an operator's pail, full of
	# a coin or empty by the row's variant.
	{"kind": "peripheral", "label": "Token Cup", "spawn": "coin_bucket:cup", "variants": ArcadeCoinBucket.FILLS},
	{"kind": "peripheral", "label": "Coin Pail", "spawn": "coin_bucket:pail", "variants": ArcadeCoinBucket.FILLS},
	# The coin entry units a coin door's slots stand behind, one per currency (ArcadeCoinEntry; the owner, 2026-12-08): opened, a
	# door's unit lifts off and another goes in. A mod's coin adds its own row (ModApi.add_coin).
	{"kind": "peripheral", "label": "Coin Entry: US Quarter", "spawn": "coin_entry:us_quarter"},
	{"kind": "peripheral", "label": "Coin Entry: 100 Yen", "spawn": "coin_entry:jp_100yen"},
	{"kind": "peripheral", "label": "Coin Entry: RETRO XR Token", "spawn": "coin_entry:token"},
]

## A NAOMI card's: the NAOMI's own boards and parts and the leads above that a NAOMI takes (the JAMMA cable and the
## JVS-to-JAMMA converter for a JAMMA cabinet among them), and the VGA and phono leads its board's outputs take to a
## cabinet's monitor and amplifier (NaomiHookup; a cabinet's own card has no video lead: its monitor is part of it).
## Not the other bays (JAMMA, MVS, Laserdisc, DICE, Atomiswave): they are other machines, offered on the arcade card
## (the owner, 2026-11-17: "the naomi tile cards also seem to list the morphing cabinet, arcade bays, and sammy
## atomiswave ... they should still be in arcade there").
const _NAOMI_ROWS: Array = [
	{"kind": "peripheral", "label": "Sega NAOMI", "spawn": "arcade_bay_naomi"},
	{"kind": "peripheral", "label": "Sega NAOMI 2", "spawn": "arcade_bay_naomi2"},
	{"kind": "peripheral", "label": "JAMMA Cable", "spawn": "jamma_cable"},
	{"kind": "peripheral", "label": "NAOMI Power Harness", "spawn": "naomi_power_cable"},
	{"kind": "peripheral", "label": "Stereo RCA Cable", "spawn": "stereo_rca_cable"},
	{"kind": "peripheral", "label": "JVS-to-JAMMA Converter", "spawn": "jvs_jamma_converter"},
	{"kind": "peripheral", "label": "NAOMI DIMM Board", "spawn": "naomi_dimm_board"},
	{"kind": "peripheral", "label": "NAOMI GD-ROM Drive", "spawn": "naomi_gd_drive"},
	{"kind": "peripheral", "label": "GD-ROM Cable", "spawn": "gd_cable"},
	{"kind": "peripheral", "label": "JVS Cable", "spawn": "jvs_cable"},
	{"kind": "peripheral", "label": "VGA Cable", "spawn": "vga_cable"},
	{"kind": "peripheral", "label": "Composite Cable", "spawn": "composite_cable"},
	# The coins a cabinet's slots take (ArcadeCoins; the owner, 2026-12-08), on the arcade, NAOMI and Atomiswave cards.
	{"kind": "peripheral", "label": "RETRO XR Arcade Token", "spawn": "arcade_token"},
	{"kind": "peripheral", "label": "US Quarter (25 cents)", "spawn": "coin_us_quarter",
		"variants": ArcadeCoins.QUARTER_VARIANTS},
	{"kind": "peripheral", "label": "100 Yen Coin", "spawn": "coin_jp_100yen",
		"variants": ArcadeCoins.YEN_VARIANTS},
	# Something to carry them in (ArcadeCoinBucket; the owner, 2026-12-08): an arcade's token cup and an operator's pail, full of
	# a coin or empty by the row's variant.
	{"kind": "peripheral", "label": "Token Cup", "spawn": "coin_bucket:cup", "variants": ArcadeCoinBucket.FILLS},
	{"kind": "peripheral", "label": "Coin Pail", "spawn": "coin_bucket:pail", "variants": ArcadeCoinBucket.FILLS},
	# The coin entry units a coin door's slots stand behind, one per currency (ArcadeCoinEntry; the owner, 2026-12-08): opened, a
	# door's unit lifts off and another goes in. A mod's coin adds its own row (ModApi.add_coin).
	{"kind": "peripheral", "label": "Coin Entry: US Quarter", "spawn": "coin_entry:us_quarter"},
	{"kind": "peripheral", "label": "Coin Entry: 100 Yen", "spawn": "coin_entry:jp_100yen"},
	{"kind": "peripheral", "label": "Coin Entry: RETRO XR Token", "spawn": "coin_entry:token"},
]

## Cards whose machine is a board that goes into a cabinet: the card offers no stand-in console (the "Primitive
## System"), since the cabinet that plays it comes from the arcade card (its Morphing Arcade Cabinet) or a cabinet mod.
const _BOARD_CARDS: Array[String] = ["naomi", "naomi2"]

## systemid → the peripherals that belong to that hardware. Systems with no entry
## just have none; their hardware rows still come from the registry.
##
## What is listed is the hardware RetroXR models itself: the memory card, and the
## Virtual Boy pad — that one is here rather than dropped to the generic row
## because it carries the console's POWER switch, so the platform is unplayable
## without it.
##
## Every non-handheld gets the "Primitive Controller" row appended by items_for
## below, so a platform losing its entry here loses a name, not a way to play.
const _PERIPHERALS: Dictionary = {
	# The makers' own mice (ConsoleMouse); the other platforms' are among their rows below.
	"saturn": [
		{"kind": "peripheral", "label": "Shuttle Mouse (HSS-0102)", "spawn": "console_mouse:saturn"},
		{"kind": "peripheral", "label": "Shuttle Mouse (HSS-0139, white)", "spawn": "console_mouse:saturn_white"},
		{"kind": "peripheral", "label": "Net Link Keyboard (with MK-80120)", "spawn": "console_keyboard:saturn_us"},
		{"kind": "peripheral", "label": "Saturn Keyboard (HSS-0129)", "spawn": "console_keyboard:saturn_jp"},
		{"kind": "peripheral", "label": "Mission Stick (MK-80104)", "spawn": "console_controller:saturn_mission_us"},
		{"kind": "peripheral", "label": "Mission Stick (HSS-0114, Japan)", "spawn": "console_controller:saturn_mission_jp"},
		{"kind": "peripheral", "label": "Arcade Racer (80107)", "spawn": "console_controller:saturn_racer_us"},
		{"kind": "peripheral", "label": "Arcade Racer (HSS-0115, Japan)", "spawn": "console_controller:saturn_racer_hss0115"},
		{"kind": "peripheral", "label": "Arcade Racer (HSS-0141, Japan)", "spawn": "console_controller:saturn_racer_hss0141"},
		{"kind": "peripheral", "label": "6Player (MK-80102)", "spawn": "console_tap:saturn_6player_us"},
		{"kind": "peripheral", "label": "Multi Terminal 6 (HSS-0103, Japan)", "spawn": "console_tap:saturn_6player_jp"},
	],
	"tg16": [
		{"kind": "peripheral", "label": "PC Engine Mouse (PI-PD10)", "spawn": "console_mouse:pcengine"},
		{"kind": "peripheral", "label": "Avenue Pad 6", "spawn": "console_controller:pce_avenue6"},
		{"kind": "peripheral", "label": "Arcade Pad 6 (PCE-TP1)", "spawn": "console_controller:pce_arcade6"},
		{"kind": "peripheral", "label": "Multitap", "spawn": "console_tap:pce_multitap"},
	],
	"supergrafx": [
		{"kind": "peripheral", "label": "PC Engine Mouse (PI-PD10)", "spawn": "console_mouse:pcengine"},
		{"kind": "peripheral", "label": "Avenue Pad 6", "spawn": "console_controller:pce_avenue6"},
		{"kind": "peripheral", "label": "Arcade Pad 6 (PCE-TP1)", "spawn": "console_controller:pce_arcade6"},
		{"kind": "peripheral", "label": "Multitap", "spawn": "console_tap:pce_multitap"},
	],
	"mastersystem": [
		{"kind": "peripheral", "label": "Paddle Control (HPD-200)", "spawn": "console_controller:sms_paddle"},
		{"kind": "peripheral", "label": "Sports Pad (3040)", "spawn": "console_controller:sms_sports_us"},
		{"kind": "peripheral", "label": "Sports Pad (SP-500, Japan)", "spawn": "console_controller:sms_sports_jp"},
	],
	"atarijaguar": [
		{"kind": "peripheral", "label": "ProController", "spawn": "console_controller:jaguar_pro"},
		{"kind": "peripheral", "label": "Team Tap", "spawn": "console_tap:jaguar_teamtap"},
	],
	"pcfx": [
		{"kind": "peripheral", "label": "PC-FX Mouse (FX-MOU)", "spawn": "console_mouse:pcfx"},
	],
	"3do": [
		{"kind": "peripheral", "label": "3DO Mouse (FZ-JM1)", "spawn": "console_mouse:3do"},
	],
	# Both pads are named here rather than left to the generic Controllers row
	# because the console moulds its own sockets and each pad wears the matching
	# connector (plug_mesh_path), so they only look right together. The digital
	# pad shipped with the console; the DualShock is the later one you bought.
	"psx": [
		{"kind": "peripheral", "label": "Controller", "spawn": "ps1_controller"},
		{"kind": "peripheral", "label": "DualShock", "spawn": "ps1_dualshock"},
		{"kind": "peripheral", "label": "Memory Card", "spawn": "memory_card"},
		# A memory card that is also a handheld (PocketStation): it seats in a card slot
		# as one, and out of it runs the pokket core on its own card, the VMU's way.
		{"kind": "peripheral", "label": "PocketStation", "spawn": "pocketstation"},
		# Four more players: its one connector fills a controller port and the card
		# slot above it (PsMultitap).
		{"kind": "peripheral", "label": "Multitap (SCPH-1070)", "spawn": "ps_multitap"},
		{"kind": "peripheral", "label": "PlayStation Mouse", "spawn": "console_mouse:psx"},
	],
	"ps2": [
		{"kind": "peripheral", "label": "Memory Card", "spawn": "memory_card"},
		# Four pads on one controller port, a card slot over each, for pcee2 and
		# RetroXR's LRPS2 build (Ps2Multitap); its connector fills the console's
		# card slot as well, as the PlayStation's does.
		{"kind": "peripheral", "label": "Multitap (SCPH-10090)", "spawn": "ps2_multitap"},
		# Sony's USB camera (EyeToy): its lead goes in a front USB socket, and the
		# room in front of its lens is what the game sees.
		{"kind": "peripheral", "label": "EyeToy USB Camera", "spawn": "eye_toy"},
		{"kind": "peripheral", "label": "USB Mouse (SCPH-10230)", "spawn": "console_mouse:ps2"},
		{"kind": "peripheral", "label": "USB Keyboard (SCPH-10240, English)", "spawn": "console_keyboard:ps2_en"},
		{"kind": "peripheral", "label": "USB Keyboard (SCPH-10240, Japan)", "spawn": "console_keyboard:ps2_jp"},
	],
	"gc": [
		{"kind": "peripheral", "label": "Memory Card", "spawn": "memory_card"},
		{"kind": "peripheral", "label": "Microphone", "spawn": "gc_microphone"},
		# Donkey Konga's drums. Not in _PAD_SPAWNS: the card still needs a pad.
		{"kind": "peripheral", "label": "DK Bongos", "spawn": "dk_bongos"},
	],
	# Listed here rather than left to the console's own card row, for the same
	# reason the N64's paks are: a VMU goes into a CONTROLLER, and none of the
	# console-slot machinery that offers a memory card reaches it. A Dreamcast pad
	# takes two, and only the one in the front slot has its screen showing.
	"dreamcast": [
		{"kind": "peripheral", "label": "Visual Memory Unit", "spawn": "vmu"},
		# The other thing those two sockets take. A pad with a card in slot 1
		# and a pack in slot 2 is the arrangement most players ran, and is
		# flycast's own default for slot 2.
		{"kind": "peripheral", "label": "Jump Pack", "spawn": "jump_pack"},
		# Seaman wants the card in slot 1 and this in slot 2, which is why the
		# core offers it in either.
		{"kind": "peripheral", "label": "Microphone", "spawn": "dc_microphone"},
		# Sega's own AV OUT at the machine and three phonos at the set, the way the
		# console shipped. Nothing else's AV lead fits that socket.
		{"kind": "peripheral", "label": "Stereo AV Cable", "spawn": "dc_av_cable"},
		{"kind": "peripheral", "label": "VGA Box (HKT-8100)", "spawn": "dc_vga_box"},
		{"kind": "peripheral", "label": "Dreamcast Mouse", "spawn": "console_mouse:dreamcast"},
		{"kind": "peripheral", "label": "Dreamcast Keyboard (HKT-7620)", "spawn": "console_keyboard:dc_us"},
		{"kind": "peripheral", "label": "Dreamcast Keyboard (HKT-7630, UK)", "spawn": "console_keyboard:dc_uk"},
		{"kind": "peripheral", "label": "Dreamcast Keyboard (HKT-7632, German)", "spawn": "console_keyboard:dc_de"},
		{"kind": "peripheral", "label": "Dreamcast Keyboard (HKT-7600, Japan)", "spawn": "console_keyboard:dc_jp"},
		{"kind": "peripheral", "label": "Dreamcast Keyboard (HKT-4000, clear)", "spawn": "console_keyboard:dc_clear"},
		{"kind": "peripheral", "label": "Arcade Stick (HKT-7300)", "spawn": "console_controller:dc_arcade_stick"},
		{"kind": "peripheral", "label": "Twin Stick (HKT-7500)", "spawn": "console_controller:dc_twin_stick"},
		{"kind": "peripheral", "label": "Fishing Controller (HKT-8700)", "spawn": "console_controller:dc_fishing"},
		{"kind": "peripheral", "label": "Race Controller (HKT-7400)", "spawn": "console_controller:dc_race"},
		{"kind": "peripheral", "label": "Maracas (HKT-9700)", "spawn": "dreamcast_maracas"},
	],
	# The Xbox's, which goes into a CONTROLLER too, two to a pad. Not where its
	# games save — that is the hard disk in the console — but where a save is
	# copied to be carried, and where one backed up to RomM comes home through.
	"xbox": [
		{"kind": "peripheral", "label": "Memory Unit", "spawn": "xbox_mu"},
	],
	# The printer is the far end of a Game Boy link lead, so it is offered where
	# the lead is. It runs a core of its own (gbprinter), fetched from the Game
	# Boy's BIOS / Extras page. `needs_core` names it, so the row says so under
	# its name while it is not installed (_note_missing_cores), as a unit's row
	# says its missing BIOS.
	"gb": [
		{"kind": "peripheral", "label": "Game Boy Printer", "spawn": "gb_printer",
			"needs_core": "gbprinter"},
		# Four Game Boys on one link: player 1's lead is captive, players 2-4 plug a
		# DMG-04 into its sides (Dmg07Adapter). A core of its own, as the printer's.
		{"kind": "peripheral", "label": "4 Player Adapter (DMG-07)", "spawn": "dmg07_adapter",
			"needs_core": "dmg07"},
	],
	"gbc": [
		{"kind": "peripheral", "label": "Game Boy Printer", "spawn": "gb_printer",
			"needs_core": "gbprinter"},
		{"kind": "peripheral", "label": "4 Player Adapter (DMG-07)", "spawn": "dmg07_adapter",
			"needs_core": "dmg07"},
	],
	# The pad is named here because it is the only one with an expansion port, and
	# all three paks are useless without it. The paks themselves are listed rather
	# than left to the console's own card row: they go into a CONTROLLER, so none
	# of the console-slot machinery that offers a memory card reaches them.
	"n64": [
		{"kind": "peripheral", "label": "Controller", "spawn": "n64_controller"},
		{"kind": "peripheral", "label": "Rumble Pak", "spawn": "rumble_pak"},
		{"kind": "peripheral", "label": "Controller Pak", "spawn": "controller_pak"},
		{"kind": "peripheral", "label": "Transfer Pak", "spawn": "transfer_pak"},
		# NUS-017, for any controller port (N64Mouse).
		{"kind": "peripheral", "label": "N64 Mouse", "spawn": "n64_mouse"},
		{"kind": "peripheral", "label": "Voice Recognition Unit", "spawn": "n64_vru"},
		# The two holders the VRU's microphone was sold with: one over a controller's
		# middle grip, one worn round the neck (N64VruMicHolder).
		{"kind": "peripheral", "label": "VRU Mic Holder (NUS-025)", "spawn": "n64_vru_mic_holder"},
		{"kind": "peripheral", "label": "VRU Neck Holder (NUS-022)", "spawn": "n64_vru_neck_holder"},
		# An AV MULTI OUT at the machine and three phonos at the set, so a plain
		# composite lead fits the television and nothing at this end. Nintendo's
		# SNS-008, shared by the Super Nintendo, the N64 and the GameCube.
		{"kind": "peripheral", "label": "Stereo AV Cable", "spawn": "n64_av_cable"},
		# How an N64 reached a set with only an aerial socket: the block goes on the
		# MULTI OUT (RfModulator), and the RF switch's lead into its RF OUT.
		{"kind": "peripheral", "label": "RF Modulator (NUS-003)", "spawn": "n64_rf_modulator"},
		{"kind": "peripheral", "label": "RF Switch (RXR-003)", "spawn": "rf_switch"},
		# The PAL one: no TV lead, the box goes straight onto the aerial socket
		# (PalRfSwitch).
		{"kind": "peripheral", "label": "RF Switch (SNSP-003, PAL)", "spawn": "rf_switch_pal"},
	],
	# The remote is named here even though it fits no socket: it is the Wii's
	# controller, and a player who spawns a Wii should be offered one without
	# having to know it lives under Controllers. The Nunchuk comes with it because
	# half the library needs one.
	"wii": [
		{"kind": "peripheral", "label": "Wiimote", "spawn": "wiimote"},
		{"kind": "peripheral", "label": "Nunchuk", "spawn": "nunchuk"},
		# A Wii playing a GameCube disc writes to a GameCube card, and its two
		# slots are real — under the memory flap beside the controller ports.
		{"kind": "peripheral", "label": "Memory Card", "spawn": "memory_card"},
		# Offered here too, because the games that need it need it absolutely:
		# without the dongle a remote reports no rotation and Wii Sports Resort
		# will not start.
		{"kind": "peripheral", "label": "Wii MotionPlus", "spawn": "motion_plus"},
		# The two shells a remote lies in; the Zapper takes the Nunchuk as well.
		{"kind": "peripheral", "label": "Wii Wheel", "spawn": "wii_wheel"},
		{"kind": "peripheral", "label": "Wii Zapper", "spawn": "wii_zapper"},
		{"kind": "peripheral", "label": "Wii Remote Wrist Strap", "spawn": "wii_wrist_strap",
			"variants": WiiWristStrap.VARIANTS, "own_variants": true},
		{"kind": "peripheral", "label": "Wii Remote Jacket", "spawn": "wii_remote_jacket",
			"variants": WiiRemoteJacket.VARIANTS, "own_variants": true},
		# A GameCube controller, and the Wii has those sockets.
		{"kind": "peripheral", "label": "DK Bongos", "spawn": "dk_bongos"},
		# Listed first among equals in spirit: without it the remote has nothing to
		# look at, and no amount of pressing SYNC produces a pointer.
		{"kind": "peripheral", "label": "Sensor Bar", "spawn": "sensor_bar"},
		# An AV Multi Out at the machine and three phonos at the set, so a plain
		# composite lead fits the television and nothing at this end.
		#
		# Still the one lead that fits NOTHING else, even now the N64 wears the same
		# shell: Nintendo kept the connector from the Super Nintendo to the Wii and
		# moved the signals on the last of them, so the SNS-008 serves three consoles
		# and the RVL-009 serves one. The two ports declare different plug groups for
		# exactly that reason.
		{"kind": "peripheral", "label": "Wii Composite Cable",
			"spawn": "wii_av_cable"},
	],
	# Every Wii U pad is wireless and pairs over SYNC (WiiLink): the GamePad on
	# port 0, a Pro Controller or a Wii Remote on 1-3. The Wii's sensor bar and AV
	# lead fit it: the Wii U kept both connectors.
	"wiiu": [
		{"kind": "peripheral", "label": "Wii U GamePad", "spawn": "wiiu_gamepad"},
		{"kind": "peripheral", "label": "Wii U Pro Controller", "spawn": "wiiu_pro_controller"},
		# Its adapter (WUP-011) is on the Power tab, as every brick is.
		{"kind": "peripheral", "label": "Wii U GamePad Cradle", "spawn": "wiiu_gamepad_cradle"},
		# The toys-to-life bases, each on a USB lead (ToyBase); their figures are on
		# the shelves of the same names.
		{"kind": "peripheral", "label": "Skylanders Portal of Power", "spawn": "skylanders_portal"},
		{"kind": "peripheral", "label": "Disney Infinity Base", "spawn": "infinity_base"},
		{"kind": "peripheral", "label": "Lego Dimensions Toy Pad", "spawn": "dimensions_toypad"},
		{"kind": "peripheral", "label": "Wiimote", "spawn": "wiimote"},
		{"kind": "peripheral", "label": "Nunchuk", "spawn": "nunchuk"},
		{"kind": "peripheral", "label": "Wii MotionPlus", "spawn": "motion_plus"},
		{"kind": "peripheral", "label": "Wii Wheel", "spawn": "wii_wheel"},
		{"kind": "peripheral", "label": "Wii Zapper", "spawn": "wii_zapper"},
		{"kind": "peripheral", "label": "Wii Remote Wrist Strap", "spawn": "wii_wrist_strap",
			"variants": WiiWristStrap.VARIANTS, "own_variants": true},
		{"kind": "peripheral", "label": "Wii Remote Jacket", "spawn": "wii_remote_jacket",
			"variants": WiiRemoteJacket.VARIANTS, "own_variants": true},
		{"kind": "peripheral", "label": "Sensor Bar", "spawn": "sensor_bar"},
		{"kind": "peripheral", "label": "Wii Composite Cable", "spawn": "wii_av_cable"},
		# The WUP-008: HDMI OUT to a set's HDMI IN, picture and sound on one plug.
		{"kind": "peripheral", "label": "HDMI Cable", "spawn": "hdmi_cable"},
	],
	# The DualShock 4 goes to the console on its USB lead, then pairs. The charging station's adaptor is on the Power tab.
	"ps4": [
		{"kind": "peripheral", "label": "DualShock 4", "spawn": "dualshock4"},
		{"kind": "peripheral", "label": "DualShock 4 Back Button Attachment", "spawn": "ps4_back_button"},
		{"kind": "peripheral", "label": "DualShock 4 Charging Station", "spawn": "ps4_charging_station"},
		{"kind": "peripheral", "label": "USB-A to Micro-B Cable", "spawn": "usb_micro_b_cable"},
		{"kind": "peripheral", "label": "HDMI Cable", "spawn": "hdmi_cable"},
	],
	"virtualboy": [
		{"kind": "peripheral", "label": "Controller", "spawn": "vb_controller"},
		# What clips onto the controller's back and powers the console up its cord
		# (VbPowerUnit). The controller comes with a pack; these are a second one and
		# the tap, which takes the Super NES adapter's plug (the Famicom's in Japan).
		{"kind": "peripheral", "label": "Battery Pack (VUE-007)", "spawn": "vb_battery_pack"},
		{"kind": "peripheral", "label": "AC Adapter Tap (VUE-011)", "spawn": "vb_ac_tap"},
	],
	# The NES pad is named here rather than left to the generic row because the
	# console moulds its own connector and the pad wears it (plug_mesh_path), so
	# the two only look right together. No cartridge row: a cart comes from the
	# Games tab, which already spawns one per ROM keyed on systemid.
	"nes": [
		{"kind": "peripheral", "label": "Controller", "spawn": "nes_controller"},
		# The console wears sockets rather than a captive lead, so the lead it
		# shipped with is listed on its own card: video and ONE audio channel,
		# which is all an NES puts out.
		{"kind": "peripheral", "label": "Mono Composite Cable",
			"spawn": "mono_composite_cable"},
		# How this console actually reached a set in 1985, and the reason its rear
		# panel wears an RF SWITCH socket and a CH3/CH4 slide beside it.
		{"kind": "peripheral", "label": "RF Switch (RXR-003)", "spawn": "rf_switch"},
		# Four players: its one lead ends in a block of two plugs that fills both
		# ports (NesFourScore).
		{"kind": "peripheral", "label": "Four Score (NES-034)", "spawn": "nes_four_score"},
		# The wireless one: the transmitter takes the pads (and six C cells under its
		# bottom), the receiver goes in the console's two ports (NesSatellite).
		{"kind": "peripheral", "label": "Satellite (NES-032)", "spawn": "nes_satellite"},
		{"kind": "peripheral", "label": "Satellite Receiver (NES-033)", "spawn": "nes_satellite_receiver"},
		{"kind": "peripheral", "label": "C Battery", "spawn": "battery_c"},
		# R.O.B. watches the set and works its pieces (NesRob, docs/dev/rob.md). A set
		# spawns whole, keyed into the nearest robot's slots (RobSets).
		{"kind": "peripheral", "label": "R.O.B. (NES-012)", "spawn": "nes_rob"},
		# Held, each set offers its pieces one at a time (RobSets.*_PIECES).
		{"kind": "peripheral", "label": "Gyro Set (Gyromite)", "spawn": "rob_gyro_set", "variants_heading": "Piece", "variants": RobSets.GYRO_SET_PIECES},
		{"kind": "peripheral", "label": "Block Set (Stack-Up)", "spawn": "rob_block_set", "variants_heading": "Piece", "variants": RobSets.BLOCK_SET_PIECES},
		{"kind": "peripheral", "label": "AA Battery", "spawn": "battery_aa"},
		{"kind": "peripheral", "label": "D Battery", "spawn": "battery_d"},
	],
	# No pads: both are moulded onto cords that come out of the back of the
	# machine and arrive with it, so there is no such thing as a spare. What IS
	# offered is the way a Famicom reached a television, since its only output is
	# the RF socket beside the channel switch.
	"famicom": [
		# Its own switch, the HVC-003 (FamicomRfSwitch): the aerial on a screw
		# terminal on top. The NES card keeps the RXR-003.
		{"kind": "peripheral", "label": "RF Switch (HVC-003)", "spawn": "rf_switch_famicom"},
		# Players 3 and 4, through the 15-pin expansion port on the front
		# (FamicomFourPlayersAdaptor). Its sockets take expansion-port pads; the
		# game ships none, so the Controllers tab's generic pad and a real pad's
		# receiver are what go in them.
		{"kind": "peripheral", "label": "4 Players Adaptor (HJ-17)",
			"spawn": "famicom_four_players_adaptor"},
		# The Family Computer Robot (HVC-012): R.O.B. in cream and maroon, and its
		# two sets (HVC-GYS, HVC-BLS).
		{"kind": "peripheral", "label": "Family Computer Robot (HVC-012)", "spawn": "famicom_robot"},
		{"kind": "peripheral", "label": "Gyro Set (HVC-GYS)", "spawn": "rob_gyro_set_hvc", "variants_heading": "Piece", "variants": RobSets.GYRO_SET_PIECES_HVC},
		{"kind": "peripheral", "label": "Block Set (HVC-BLS)", "spawn": "rob_block_set_hvc", "variants_heading": "Piece", "variants": RobSets.BLOCK_SET_PIECES_HVC},
	],
	# Same reasoning as the NES: the console moulds its own DE-9 sockets and the
	# stick wears the matching plug, so the two only look right together. Named
	# by model because the 2600 shipped two quite different controllers.
	"colecovision": [
		{"kind": "peripheral", "label": "Super Action Controller (2491)", "spawn": "console_controller:coleco_super_action"},
		{"kind": "peripheral", "label": "Steering Wheel (Expansion Module #2)", "spawn": "console_controller:coleco_wheel"},
		{"kind": "peripheral", "label": "Roller Controller (2492)", "spawn": "console_controller:coleco_roller"},
	],
	"atari2600": [
		{"kind": "peripheral", "label": "CX40 Joystick", "spawn": "atari_2600_cx40"},
		{"kind": "peripheral", "label": "CX30 Paddles", "spawn": "atari_2600_cx30"},
		{"kind": "peripheral", "label": "Driving Controller (CX20)", "spawn": "console_controller:a2600_driving"},
		{"kind": "peripheral", "label": "Trak-Ball (CX22)", "spawn": "console_controller:a2600_trakball"},
		{"kind": "peripheral", "label": "Keyboard Controller (CX50)", "spawn": "console_controller:a2600_keypad"},
		{"kind": "peripheral", "label": "Kid's Controller (CX23)", "spawn": "console_controller:a2600_kids"},
	],
	# The SNES Mouse is here rather than left to the generic Controllers-tab mouse
	# because it wears its own connector and only fits a Super NES; the generic one
	# stays universal. The primitives are NOT dropped from this card — there is no
	# SNES console model or pad yet, so they are still the way to play it.
	# The Satellaview set's AV selector (SHVC-030): the Super Famicom's phono AV in, the set's out, and the lead
	# that powers the unit (SatellaviewSelector). The SHVC-032 adapter and SHVC-033 relay come by their `fits`.
	"satellaview": [
		{"kind": "peripheral", "label": "AV Selector (SHVC-030)", "spawn": "satellaview_av_selector"},
	],
	# Commodore's 1351 mouse (C1351Mouse), for a CONTROL PORT: it worked on the 64 and the 128.
	"c64": [
		{"kind": "peripheral", "label": "1351 Mouse", "spawn": "c1351_mouse"},
		# The 1084 came with the 64's LCA cable (its user's guide): the Monitor Cable's luma
		# in CVBS, chroma in CHROMA, the rear slide at LCA (2026-12-16).
		{"kind": "peripheral", "label": "Commodore 1084S Monitor", "spawn": "tv:cbm_1084s", "input": TV_LUMA_CHROMA},
	],
	"commodore_c128": [
		{"kind": "peripheral", "label": "1351 Mouse", "spawn": "c1351_mouse"},
		# The 1084S took the 128's composite on its CVBS and AUDIO jacks (the A/V Cable), or
		# its luma and chroma on CVBS and CHROMA with the rear slide at LCA (the Monitor Cable).
		{"kind": "peripheral", "label": "Commodore 1084S Monitor", "spawn": "tv:cbm_1084s", "input": TV_LUMA_CHROMA},
	],
	# The Amiga's tank mice (AmigaMouse), one per machine's edition, for a CONTROL PORT;
	# its 1010 drive, A501 RAM card and A520 modulator (ExpansionCatalog rows) and the A500's
	# power supply (PowerBrickCatalog) come by their `fits`.
	"amiga": [
		{"kind": "peripheral", "label": "Amiga 500 Mouse", "spawn": "amiga500_mouse"},
		{"kind": "peripheral", "label": "Amiga 1000 Mouse", "spawn": "amiga1000_mouse"},
		# Commodore's monitors for it (CommodoreMonitorShell), each with the cable from the
		# computer's RGB port to its analog RGB input, and the phono lead the sound takes
		# from AUDIO L / R (2026-12-15).
		{"kind": "peripheral", "label": "Commodore 1084S Monitor", "spawn": "tv:cbm_1084s"},
		{"kind": "peripheral", "label": "CABLE 1084 (6 TO 23)", "spawn": "amiga_1084_cable"},
		{"kind": "peripheral", "label": "Amiga 1080 Monitor", "spawn": "tv:cbm_1080"},
		{"kind": "peripheral", "label": "Amiga 1080 Cable", "spawn": "amiga_1080_cable"},
		# The 1942 (2026-12-27) by a VGA cable on the 390682-01 adapter (an expansion row).
		{"kind": "peripheral", "label": "Commodore 1942 Monitor", "spawn": "tv:cbm_1942"},
		_VGA_CABLE,
		{"kind": "peripheral", "label": "Stereo RCA Cable", "spawn": "stereo_rca_cable"},
	],
	# The 800XL's CONTROLLER JACKS take the 2600's own stick and paddles; its 1050 drive and 1010
	# recorder (ExpansionCatalog rows) and its power supplies come by their `fits`.
	"atari800": [
		{"kind": "peripheral", "label": "CX40 Joystick", "spawn": "atari_2600_cx40"},
		{"kind": "peripheral", "label": "CX30 Paddles", "spawn": "atari_2600_cx30"},
	],
	# The 520ST's STM1 mouse (AtariStMouse) for its port 0, and Atari's two monitors
	# (AtariStMonitorShell) with the cable from its Monitor socket; the RGB SCART lead is
	# Connectors.GAME_LEADS', and the SF354 drive and the power supplies come by their `fits`.
	"atarist": [
		{"kind": "peripheral", "label": "STM1 Mouse", "spawn": "atari_st_mouse"},
		{"kind": "peripheral", "label": "CX40 Joystick", "spawn": "atari_2600_cx40"},
		{"kind": "peripheral", "label": "SM124 Monitor (monochrome)", "spawn": "tv:atari_sm124"},
		{"kind": "peripheral", "label": "SC1224 Monitor (color)", "spawn": "tv:atari_sc1224"},
		{"kind": "peripheral", "label": "ST Monitor Cable", "spawn": "atari_st_monitor_cable"},
	],
	# The Hit Bit's own: Sony's joystick (SonyJs55) and mouse (MsxMouse), and its monitor
	# (SonyKx14cp1Shell). Its two leads are Connectors'; the HBD-50 with its interface and the
	# SDC-500 come by their `fits`.
	"msx": [
		{"kind": "peripheral", "label": "JS-55 Joystick", "spawn": "sony_js55"},
		{"kind": "peripheral", "label": "CX40 Joystick", "spawn": "atari_2600_cx40"},
		{"kind": "peripheral", "label": "MOS-1 Mouse", "spawn": "sony_mos1"},
		{"kind": "peripheral", "label": "KX-14CP1 Monitor", "spawn": "tv:sony_kx14cp1"},
	],
	# The CPC's monitors (AmstradMonitorShell), which are its power supply too, and their lead; the
	# RGB SCART lead is Connectors.GAME_LEADS'.
	# Amsoft's joystick (AmsoftJy2), which carries the second player's in its base; an Atari stick
	# fits the same port. The DDI-1 and its interface come by their `fits`.
	"amstradcpc": [
		{"kind": "peripheral", "label": "JY-2 Joystick", "spawn": "amsoft_jy2"},
		{"kind": "peripheral", "label": "CX40 Joystick", "spawn": "atari_2600_cx40"},
		{"kind": "peripheral", "label": "GT65 Monitor (green)", "spawn": "tv:amstrad_gt65"},
		{"kind": "peripheral", "label": "CTM644 Monitor (color)", "spawn": "tv:amstrad_ctm644"},
		{"kind": "peripheral", "label": "CPC Monitor Lead (picture and 5 V)", "spawn": "amstrad_monitor_cable"},
	],
	# The PC-9801's bus mouse (Pc98Mouse), its monitor (NecKd854nShell) and that monitor's lead; the VGA
	# lead is Connectors.GAME_LEADS', and the keyboard comes by its host.
	"pc98": [
		{"kind": "peripheral", "label": "PC-9871 Bus Mouse", "spawn": "pc98_mouse"},
		{"kind": "peripheral", "label": "PC-KD854n Monitor", "spawn": "tv:nec_kd854n"},
		{"kind": "peripheral", "label": "PC-98 Monitor Cable (analog RGB)", "spawn": "pc98_rgb_cable"},
	],
	# The FM TOWNS' pad and mouse (FmTownsPad, FmTownsMouse), its monitor (FmTownsMonitorShell) and that
	# monitor's lead; the VGA lead is Connectors.GAME_LEADS', and the keyboard comes by its host.
	"fmtowns": [
		{"kind": "peripheral", "label": "FMT-PD102 Control Pad", "spawn": "fmtowns_pad"},
		{"kind": "peripheral", "label": "FMT-MO103 Mouse", "spawn": "fmtowns_mouse"},
		{"kind": "peripheral", "label": "FM TOWNS 14-inch Monitor", "spawn": "tv:fmtowns_monitor"},
		{"kind": "peripheral", "label": "FM TOWNS Monitor Cable (analog RGB)", "spawn": "fmtowns_rgb_cable"},
	],
	# The CD-i's controllers (CdiPad, CdiRemote) and its mice, trackball and roller (CdiMouse, CdiBall).
	"cdi": [
		{"kind": "peripheral", "label": "Touchpad", "spawn": "cdi_touchpad"},
		{"kind": "peripheral", "label": "Paddle", "spawn": "cdi_paddle"},
		{"kind": "peripheral", "label": "Gamepad", "spawn": "cdi_gamepad"},
		{"kind": "peripheral", "label": "Commander Remote", "spawn": "cdi_commander"},
		{"kind": "peripheral", "label": "Thumbstick Remote", "spawn": "cdi_thumbstick"},
		{"kind": "peripheral", "label": "Mouse", "spawn": "cdi_mouse"},
		{"kind": "peripheral", "label": "Sony Mouse", "spawn": "cdi_sony_mouse"},
		{"kind": "peripheral", "label": "Trackball", "spawn": "cdi_trackball"},
		{"kind": "peripheral", "label": "Roller Controller", "spawn": "cdi_roller"},
	],
	# Its card is for show: the core has no way to be handed one.
	"hyperscan": [
		{"kind": "peripheral", "label": "HyperScan Controller", "spawn": "hyperscan_controller"},
		{"kind": "peripheral", "label": "HyperScan Card", "spawn": "hyperscan_card"},
	],
	"vflash": [
		{"kind": "peripheral", "label": "V.Flash Controller", "spawn": "vflash_controller"},
	],
	# Its keypads are wired on. Its TV cord ends in a pin plug: a switch box takes it to the set's aerial screws or socket.
	"arcadia": [
		{"kind": "peripheral", "label": "Keypad Overlay", "spawn": "arcadia_overlay"},
		{"kind": "peripheral", "label": "TV/Game Switch Box (CA014120)", "spawn": "atari_switch_box"},
		{"kind": "peripheral", "label": "300-75 Ohm Transformer", "spawn": "transformer_300_75"},
		{"kind": "peripheral", "label": "Coax Cable", "spawn": "coax_cable"},
	],
	# The console carries its own screen, so no lead and no set. The carrying case comes by its `fits`.
	"vectrex": [
		{"kind": "peripheral", "label": "Control Panel", "spawn": "vectrex_control_panel"},
		{"kind": "peripheral", "label": "Screen Overlay", "spawn": "vectrex_overlay"},
		{"kind": "peripheral", "label": "Light Pen", "spawn": "vectrex_light_pen"},
		{"kind": "peripheral", "label": "3-D Imager", "spawn": "vectrex_imager"},
		{"kind": "peripheral", "label": "3-D Imager Color Wheel", "spawn": "vectrex_imager_wheel"},
	],
	# Each its own pad; the Uzebox has none, its sockets being the Super NES's.
	"supracan": [
		{"kind": "peripheral", "label": "Super A'Can Controller", "spawn": "supracan_controller"},
	],
	"gametank": [
		{"kind": "peripheral", "label": "GameTank Controller", "spawn": "gametank_controller"},
		# Its jacks are one yellow and one red, so its lead is the pair.
		{"kind": "peripheral", "label": "Mono Composite Cable", "spawn": "mono_composite_cable"},
	],
	"loopy": [
		{"kind": "peripheral", "label": "Loopy Controller", "spawn": "loopy_controller"},
		{"kind": "peripheral", "label": "Loopy Mouse", "spawn": "console_mouse:loopy"},
	],
	# The TV-Link's VIDEO and AUDIO, one jack each.
	"supervision": [
		{"kind": "peripheral", "label": "Mono Composite Cable", "spawn": "mono_composite_cable"},
	],
	"uzebox": [
		# Its jacks are one yellow and one red, so its lead is the pair.
		{"kind": "peripheral", "label": "Mono Composite Cable", "spawn": "mono_composite_cable"},
	],
	# The X68000's own mouse, and its monitor with the lead between
	# them; the RGB SCART lead is Connectors.GAME_LEADS', and the keyboard comes by its `fits`. An
	# Atari stick fits its two JOYSTICK ports.
	"x68000": [
		{"kind": "peripheral", "label": "X68000 Mouse", "spawn": "x68000_mouse"},
		{"kind": "peripheral", "label": "CX40 Joystick", "spawn": "atari_2600_cx40"},
		{"kind": "peripheral", "label": "CZ-600DE Monitor", "spawn": "tv:sharp_cz600de"},
		{"kind": "peripheral", "label": "X68000 Monitor Cable", "spawn": "x68000_monitor_cable"},
	],
	"snes": [
		{"kind": "peripheral", "label": "SNES Mouse", "spawn": "snes_mouse"},
		# The N64's lead: Nintendo's SNS-008 shipped with the Super Nintendo first.
		# The primitive box on this card wears a Multi Out to take it rather than
		# phono jacks (RetroSystemModelDefault), as every Super NES model does.
		{"kind": "peripheral", "label": "Stereo AV Cable", "spawn": "n64_av_cable"},
		# The PAL RF switch, whose box plugs straight onto the aerial socket
		# (PalRfSwitch). Its lead takes a console RF OUT; the stock box wears none,
		# so it is a model mod's (xenu.snes) RF OUT that it fits here.
		{"kind": "peripheral", "label": "RF Switch (SNSP-003, PAL)", "spawn": "rf_switch_pal"},
		# Nintendo's own gun: the cordless scope (six AA cells in its stock) and its
		# infrared receiver, which goes in controller port 2 (SuperScope).
		{"kind": "peripheral", "label": "Super Scope (SNS-013)", "spawn": "super_scope"},
		{"kind": "peripheral", "label": "Super Scope Receiver (SNS-014)", "spawn": "super_scope_receiver"},
		{"kind": "peripheral", "label": "AA Battery", "spawn": "battery_aa"},
	],
	# The Model 2's A/V OUT is a 9-pin mini-DIN, so the generic composite lead fits
	# the television and nothing at this end. Sega's own lead: the round plug at the
	# console, three phonos at the set.
	"genesis": [
		{"kind": "peripheral", "label": "A/V Cable", "spawn": "genesis_av_cable"},
		# Sega's own gun: the cordless Menacer (six AAA cells in its rear block; its
		# stock and sight come off: the variants) and its infrared receiver, which
		# goes in control port 2 (Menacer, docs/dev/menacer.md).
		{"kind": "peripheral", "label": "Menacer (MK-1658)", "spawn": "menacer", "variants": Menacer.VARIANT_ROWS},
		{"kind": "peripheral", "label": "Menacer Receiver", "spawn": "menacer_receiver"},
		{"kind": "peripheral", "label": "Mega Mouse (MK-1645)", "spawn": "console_mouse:megamouse"},
		{"kind": "peripheral", "label": "Sega Mouse (HAA-2651)", "spawn": "console_mouse:segamouse"},
		{"kind": "peripheral", "label": "Activator", "spawn": "sega_activator"},
		{"kind": "peripheral", "label": "Team Player (MK-1654)", "spawn": "console_tap:genesis_tap_mk1654"},
		{"kind": "peripheral", "label": "Team Player, Two Leads (MK-1647)", "spawn": "console_tap:genesis_tap_mk1647"},
		{"kind": "peripheral", "label": "Team Player (Europe)", "spawn": "console_tap:genesis_tap_eu"},
		{"kind": "peripheral", "label": "Sega Tap (HAA-2652, Japan)", "spawn": "console_tap:genesis_tap_jp"},
		{"kind": "peripheral", "label": "AAA Battery", "spawn": "battery_aaa"},
	],
	# The riser Sega packed with the 32X for the Model 2, whose slot leaves the
	# unit standing on its plug. On the 32X's card, beside the unit it clips under
	# (items_for appends a unit card's own rows after its units).
	"sega32x": [
		{"kind": "peripheral", "label": "Model 2 Spacer", "spawn": "sega32x_spacer"},
		# Sega's Video Link Cable, packed with every 32X: the Genesis's A/V OUT into the
		# 32X's A/V IN, mini-DIN at both ends (ExpansionAv). The set then takes the
		# console's own A/V Cable from the 32X's A/V OUT.
		{"kind": "peripheral", "label": "Video Link Cable", "spawn": "sega32x_video_link_cable"},
		# And for an ORIGINAL Genesis (Model 1), whose A/V OUT is the larger 8-pin DIN:
		# Sega's Conversion Cable (600-6412), its DIN plug in the Model 1, the Video Link
		# Cable in the mini-DIN socket at its other end (AvAdapter).
		{"kind": "peripheral", "label": "Conversion Cable (Model 1)", "spawn": "sega32x_conversion_cable"},
	],
	# What Sega packed with the Sega CD Model 2 for an ORIGINAL Genesis (Model 1): the
	# extension spacer that clips on the platform's left end under the wider console,
	# and the sound mixing cable from its PHONES to the drive's MIXING (ExpansionAudio).
	# A Model 2 Genesis needs neither. On the Sega CD's card, after the unit.
	"segacd": [
		{"kind": "peripheral", "label": "Extension Spacer (Model 1)", "spawn": "sega_cd2_spacer"},
		{"kind": "peripheral", "label": "Sound Mixing Cable", "spawn": "sega_cd_mixing_cable"},
	],
	# With a PC Engine docked, the set is cabled to the CD-ROM² (ExpansionDockAv): the
	# Interface Unit's phono jacks take the Composite Cable, and the SUPER CD-ROM²'s 5-pin
	# DIN AV OUT (a mod's shell) NEC's AV cable. On the CD-ROM²'s card, after the unit.
	"tg-cd": [
		{"kind": "peripheral", "label": "PC Engine AV Cable", "spawn": "pce_av_cable"},
	],
	# A cabinet's bay is its own object now (ArcadeBayUnit), and the harness lead joins one standing
	# elsewhere to a cabinet. Every cabinet's card offers every kind: a bay clipped into another kind's
	# cabinet is what makes the cabinet play that system.
	"arcade": _ARCADE_BAY_ROWS,
	"neogeo": _ARCADE_BAY_ROWS,
	"daphne": _ARCADE_BAY_ROWS,
	"dice": _ARCADE_BAY_ROWS,
	"atomiswave": _ARCADE_BAY_ROWS,
	"naomi": _NAOMI_ROWS,
	"naomi2": _NAOMI_ROWS,
}


## Platforms that model their own console AND their own pad, so the generic
## stand-ins are only clutter on their card. Everything else keeps them: for a
## platform with no hardware of its own they are the whole way to play it.
##
## The N64 is here for its pad more than its box: the generic pad has no expansion
## port, so on that card it was a controller that takes none of the three paks.
const _NO_STANDINS: Array[String] = ["nes", "famicom", "atari2600", "psx", "n64"]


## Platforms that model their own CONSOLE but not their own pad. The Primitive System
## box is a second, worse console on their card, so it goes; the Primitive Controller
## stays, because it is the only pad they have.
##
## Only while that model is available. rows_for lists a GLB-backed row only when its
## asset is present, so a build without the Dreamcast's or the Genesis's shell gets
## the box back rather than a card with no console on it at all.
const _NO_STANDIN_CONSOLE: Array[String] = ["dreamcast", "genesis"]


## Platforms that name their own A/V lead above, so the generic one would be a
## second cable doing the same job. The NES puts out one audio channel and lists the
## mono lead its console shipped with; the Wii and the N64 have no phono sockets at
## all, so the generic lead would fit their television and nothing on the console.
## The Famicom is here for a stronger reason than the other three: it has no
## composite socket at all, so the generic lead would fit its television and
## nothing on the console. Its card lists the RF switch instead. The Genesis, for
## the Wii's and N64's reason: its one socket is a 9-pin mini-DIN, on its primitive box
## too. The Super NES for the N64's: even its primitive box wears a Multi Out.
## The arcade cabinet is here for the opposite of a missing socket: its monitor is part
## of it, so there is no lead to run anywhere. The NAOMI's card lists its leads itself (_NAOMI_ROWS: VGA and composite),
## and the generic one beside them was the same lead twice. The Dreamcast's one socket is
## Sega's AV OUT (dc_av_plug), and its card lists Sega's Stereo AV Cable (_PERIPHERALS).
## The connector of the Multi Out the primitive box wears for these platforms, by
## systemid: RetroSystemModelDefault._MULTI_OUT_SCENES's sockets, which have to be
## changed together.
const _BOX_MULTI_OUT := {"snes": "n64_av_plug", "genesis": "genesis_av_plug"}

const _OWN_AV_LEAD: Array[String] = ["nes", "famicom", "wii", "wiiu", "n64", "genesis", "snes", "arcade",
	"daphne", "dice", "naomi", "naomi2", "dreamcast", "gametank", "uzebox"]

## Hardware whose picture leaves on a captive pigtail rather than through sockets
## (av_port_channels() is empty), so a spawned lead has nothing to enter at that
## end. Every handheld is one — items_for reads the registry's flag for those —
## and so is the Virtual Boy, which stands on a table and is not flagged handheld
## but wears no A/V sockets either.
##
## A platform with no model of its own is NOT one of these: it spawns the
## primitive box, which does wear the three sockets, and the lead is how its
## picture reaches the set.
const _NO_AV_SOCKETS: Array[String] = ["virtualboy", "vectrex"]

## The lead every other platform reaches the TV with. Consoles spawn wearing a
## captive one, so this row is a spare — for a lead thrown in the trash, or a
## second TV.
const _AV_CABLE: Dictionary = {"kind": "peripheral", "label": "Composite Cable",
	"spawn": "composite_cable"}

## How a home computer is actually played. SystemInfo.computer marks the systems
## whose core reads the mouse on port 0 and takes keys globally — for those the
## pad is the odd peripheral and these two are the hardware, so they are listed
## on the card rather than left to the Controllers tab.
const _COMPUTER_INPUT: Array = [
	{"kind": "peripheral", "label": "Keyboard", "spawn": "retro_keyboard"},
	{"kind": "peripheral", "label": "Mouse", "spawn": "retro_mouse"},
]

## Computers whose case IS the keyboard (the C64's and the VIC-20's wedges, the C128), or that have
## one of their own on a lead (the PC-9801, the FM TOWNS), and that take no PC mouse: _COMPUTER_INPUT is not on their cards.
const _OWN_KEYBOARD: Array[String] = ["c64", "vic20", "commodore_c128", "amiga", "apple2",
	"zx81", "zxspectrum", "atari800", "atarist", "msx", "amstradcpc", "pc98", "x68000", "fmtowns"]

## How a computer's picture reaches its monitor. Listed for computers only: the
## sockets it fits are the PC tower's and the CRT monitor's, and a console has
## neither. It does not replace the composite lead on those cards — VGA carries no
## sound, so a tower wired this way still needs the phono pair for audio, which is
## what the real machine needed too.
const _VGA_CABLE: Dictionary = {"kind": "peripheral", "label": "VGA Cable",
	"spawn": "vga_cable"}
## The computer monitor beside a PC (the TVs tab's Plain Monitor, `tv:crt_plain`): offered on the PC cards only.
const _PC_MONITOR: Dictionary = {"kind": "peripheral", "label": "Monitor", "spawn": "tv:crt_plain"}
## A computer's graphics card has DVI-D and DisplayPort OUTs too (the tower's).
const _DIGITAL_VIDEO_CABLES: Array = [
	{"kind": "peripheral", "label": "DVI Cable", "spawn": "dvi_cable"},
	{"kind": "peripheral", "label": "DisplayPort Cable", "spawn": "displayport_cable"},
	{"kind": "peripheral", "label": "DVI-D Single Link Cable", "spawn": "dvi_sl_cable"},
	# The card's VGA OUT to a set's DVI-I IN.
	{"kind": "peripheral", "label": "DVI-A to VGA Cable", "spawn": "dvi_a_vga_cable"},
	{"kind": "peripheral", "label": "Mini DisplayPort to DisplayPort Cable", "spawn": "mini_displayport_cable"},
]

## How a computer's sound reaches its speakers, and the speakers themselves. Listed
## for computers only, for the same reason the VGA lead is: the sockets a 3.5 mm plug
## fits are the tower's line out and the right speaker's line in, and a console has
## neither.
## The link lead, offered on the platforms that have a socket to put it in. Two
## handhelds and one cable is the whole of GBA multiplayer, and that lead carries
## a junction so a third and fourth can chain on.
##
## The Game Boy's are different leads: with nothing in the middle, because a Game
## Boy link is two machines and no more. And two of them, because the Pocket and
## the Color shrank the original's connector: the DMG-04 is large at both ends and
## fits an original Game Boy, the CGB-003 small at both and fits a Color, an
## Advance and the Game Boy Printer, which is a Pocket-era accessory. The DMG-14
## adapter takes a small plug in its back and goes into a large socket, so it is
## offered on both cards: it is how a Color reaches an original. The original's
## card offers the small lead too, because the printer it also offers takes no
## other: in the US and Europe the printer came with the Universal Game Link Cable,
## small plugs and the adapter. The PlayStation's is different again -- different
## connector, different protocol -- so none is ever offered as another.
const _LINK_CABLE: Dictionary = {"kind": "peripheral", "label": "Game Boy Advance Link Cable", "spawn": "link_cable"}
const _DMG_LINK_CABLE: Dictionary = {"kind": "peripheral", "label": "Game Boy Link Cable",
	"spawn": "dmg_link_cable"}
const _GB_LINK_CABLE: Dictionary = {"kind": "peripheral", "label": "Game Boy Color Link Cable",
	"spawn": "gb_link_cable"}
const _GB_LINK_ADAPTER: Dictionary = {"kind": "peripheral", "label": "Link Cable Adapter",
	"spawn": "gb_link_adapter"}
## The small lead on the original Game Boy's card, named for what it is there.
const _GBC_LINK_CABLE_ON_DMG: Dictionary = {"kind": "peripheral",
	"label": "Game Boy Color Link Cable", "spawn": "gb_link_cable"}
const _PSX_LINK_CABLE: Dictionary = {"kind": "peripheral", "label": "PlayStation Link Cable",
	"spawn": "psx_link_cable"}
## The WonderSwan's Communication Cable is two units and no more, like the Game
## Boy's, so it is the same two-ended lead under Bandai's name -- keyed to the
## WonderSwan's socket alone (ws_link_cable.tscn).
const _WS_LINK_CABLE: Dictionary = {"kind": "peripheral", "label": "Communication Cable",
	"spawn": "ws_link_cable"}
## Sega's Gear-to-Gear Cable joins two Game Gears and no more: the same
## two-ended lead again, under Sega's name, keyed to Game Gears alone.
const _GG_LINK_CABLE: Dictionary = {"kind": "peripheral", "label": "Gear-to-Gear Cable",
	"spawn": "gg_link_cable"}
const _SATURN_LINK_CABLE: Dictionary = {"kind": "peripheral", "label": "Sega Saturn Link Cable",
	"spawn": "saturn_link_cable"}
const _JAG_LINK_CABLE: Dictionary = {"kind": "peripheral", "label": "JagLink Cable",
	"spawn": "jag_link_cable"}
## The PlayStation 2's i.LINK is a bus rather than a pair, so its lead comes with
## the hub that puts up to six consoles on one wire (ILinkBus). The hub is not a
## lead and is not in _LINK_LEADS; it is offered beside the lead in items_for.
const _ILINK_CABLE: Dictionary = {"kind": "peripheral", "label": "i.LINK Cable",
	"spawn": "ilink_cable"}
const _ILINK_HUB: Dictionary = {"kind": "peripheral", "label": "i.LINK Hub",
	"spawn": "ilink_hub"}

## LAN play (EthernetBus): a patch lead and the hub that puts up to eight
## consoles on one LAN. Offered on both platforms that had a network adapter
## games used for LAN play -- the GameCube's Broadband Adapter (Mario Kart:
## Double Dash!!) and the PlayStation 2's (Gran Turismo 4) -- and they share the
## one hub and the one lead, as they would on a real LAN. And the Dreamcast's
## (its Broadband Adapter, link port 4) and the Xbox, whose socket is the console's
## own (RetroSystem.BUILTIN_ETHERNET_PORTS): docs/dev/ethernet-lan.md.
const _ETHERNET_CABLE: Dictionary = {"kind": "peripheral", "label": "Ethernet Cable",
	"spawn": "ethernet_cable"}
const _ETHERNET_HUB: Dictionary = {"kind": "peripheral", "label": "Ethernet Hub",
	"spawn": "ethernet_hub"}
const _ETHERNET_PLATFORMS: Array = ["gc", "ps2", "dreamcast", "xbox"]

## ComLynx chains: every cable has a pass-through socket on its plug, so a third
## Lynx (up to eight) joins where the last one plugs in. That is the GBA lead's
## shape -- two ends and a junction -- under Atari's name, keyed to Lynxes alone.
const _COMLYNX_CABLE: Dictionary = {"kind": "peripheral", "label": "ComLynx Cable",
	"spawn": "comlynx_cable"}
## The SNK link cable joins two Neo Geo Pockets (either model, one core, one
## wire) and no more, so it is the same two-ended lead, keyed to NGPs alone.
const _NGP_LINK_CABLE: Dictionary = {"kind": "peripheral", "label": "Neo Geo Pocket Link Cable",
	"spawn": "ngp_link_cable"}
## The Virtual Boy's link cable joins two units by their EXT. sockets. Nintendo
## never sold one and no retail game used it; what does is homebrew, and Mario's
## Tennis with its two-player code patched back in (docs/dev/vb-link.md).
const _VB_LINK_CABLE: Dictionary = {"kind": "peripheral", "label": "Virtual Boy Link Cable",
	"spawn": "vb_link_cable"}

## The console-to-handheld lead, offered on BOTH platforms it joins. A player
## spawning a GameCube for Four Swords Adventures should be offered one without
## having to know it is filed under the handheld, and a player spawning a Game
## Boy Advance should be offered it without having to know it is filed under the
## console: it is one cable and it belongs to neither of them.
const _GC_GBA_CABLE: Dictionary = {"kind": "peripheral", "label": "GC-GBA Cable",
	"spawn": "gc_gba_cable"}
const _GC_GBA_PLATFORMS: Array = ["gc", "gba"]

## Which lead each platform is offered, keyed on the PLATFORM rather than the
## model: the GBA and the SP are two models of one platform and both have the
## socket.
const _LINK_LEADS: Dictionary = {
	"gba": _LINK_CABLE,
	"gb": _DMG_LINK_CABLE,
	"gbc": _GB_LINK_CABLE,
	"psx": _PSX_LINK_CABLE,
	"wonderswan": _WS_LINK_CABLE,
	"wonderswancolor": _WS_LINK_CABLE,
	"gamegear": _GG_LINK_CABLE,
	"saturn": _SATURN_LINK_CABLE,
	"atarijaguar": _JAG_LINK_CABLE,
	"ps2": _ILINK_CABLE,
	"atarilynx": _COMLYNX_CABLE,
	"ngp": _NGP_LINK_CABLE,
	"ngpc": _NGP_LINK_CABLE,
	"virtualboy": _VB_LINK_CABLE,
}


## The gun, offered on the platforms that sold one. One prop rather than a row per
## card because RetroXR models few of them (the Light Phaser only as a mod) -- it is
## the generic stand-in, the same one the Controllers tab offers, so it is labelled
## for what it spawns rather than for the gun a given console shipped. The Super
## NES also has its Super Scope (SuperScope, its own rows above); the generic row
## stays there for the Justifier and the M.A.C.S. rifle, which it stands in for.
## The Genesis has its Menacer (Menacer, its own rows above); the generic row
## stays there for Konami's Justifier.
##
## Listed is hardware that really existed for the platform: the Zapper, the Super
## Scope, the Light Phaser, the Menacer and the Justifier, the Saturn's Stunner,
## the GunCon, Atari's XG-1, the Magnum Light Phaser on the three home computers
## it was sold for, the 3DO's Gamegun and the CD-i's Peacekeeper. A console that
## never had one does not get the row, so the card stays a hardware fact.
const _LIGHT_GUN: Dictionary = {"kind": "peripheral", "label": "Light Gun",
	"spawn": "light_gun", "variants": RETROPAD_VARIANTS, "own_variants": true}
const _LIGHT_GUN_PLATFORMS: Array = [
	# No sega_cd: its card is the Mega-CD UNIT now, not a console, and the
	# Menacer and the Justifier plug into the Mega Drive underneath it -- whose
	# card is listed here and still offers the row. A gun on a card that spawns a
	# drive would describe a socket the drive does not have.
	"nes", "snes", "mastersystem", "genesis", "saturn",
	"dreamcast", "psx", "ps2", "atari2600", "atari7800",
	"atari800", "c64", "zxspectrum", "amstradcpc", "3do", "cdi",
	# Gun cabinets were a whole genre: the cabinet's front sockets take one.
	"arcade",
	# The laserdisc shooters (Mad Dog McCree, Crime Patrol) were played with a gun too.
	"daphne",
]


const _TRS_KIT: Array = [
	{"kind": "peripheral", "label": "Speakers", "spawn": "speaker_pair", "variants": SpeakerFinish.VARIANTS},
	{"kind": "peripheral", "label": "3.5 mm Cable", "spawn": "trs_cable"},
	{"kind": "peripheral", "label": "Headphones", "spawn": "headphones"},
]

## The platforms whose machine has a headphone jack (RetroSystemModel.headphone_jack),
## offered the same kit: the jack's lead takes the sound to the speakers. The GBA's
## SP has none, but the platform is the GBA's and its first model does.
const _HEADPHONE_JACK_PLATFORMS: Array = [
	"gb", "gbc", "gba", "gamegear", "atarilynx", "psp", "psvita", "nds", "n3ds", "virtualboy",
	"ngp", "ngpc", "supervision", "megaduck", "cdi", "coolbar", "fmtowns", "vflash", "gamecom",
]

## The Game Boy Advance SP has no jack: its sound leaves by EXT.2, through
## Nintendo's headphone adapter (PhonesAdapter), offered on the platform's card
## beside the kit it plugs the speakers into.
const _SP_PHONES_ADAPTER: Dictionary = {"kind": "peripheral",
	"label": "SP Headphone Adapter", "spawn": "sp_phones_adapter"}

## The N-Gages' jack is 2.5 mm, which nothing of the 3.5 mm kit fits: their card
## offers the headset that does (Earphones).
const _NGAGE_HEADSET: Dictionary = {"kind": "peripheral",
	"label": "N-Gage Headset", "spawn": "ngage_headset"}

## The DS's own headset (DsHeadset) and the big pen that came with the DSi XL (LooseStylus), on the DS's card.
const _DS_ACCESSORIES: Array = [
	{"kind": "peripheral", "label": "DS Headset", "spawn": "ds_headset"},
	{"kind": "peripheral", "label": "DS Stylus", "spawn": "ds_stylus"},
]

## Leads of machines whose core has no link port (UnwiredLinkCable): they plug in, and nothing passes.
const _UNWIRED_LEADS: Dictionary = {
	"ti_83": [{"kind": "peripheral", "label": "TI Link Cable", "spawn": "ti_link_cable"},
		{"kind": "peripheral", "label": "TI-GRAPH LINK", "spawn": "ti_graph_link"}],
	"wenquxing": [{"kind": "peripheral", "label": "NC1020 Link Cable", "spawn": "nc1020_link_cable"}],
}


## The spawnable items for a system: its stand-in hardware, then the models that
## need imported assets, then its peripherals.
##
## The stand-ins lead the list — the platform's authored primitive models where it
## has any, then the Primitive System box, which is the only stand-in a platform
## without one has.
##
## A hardware row is labelled by its registry row rather than by the system's
## name, so a platform with two models says which is which.
## Bumped by every register_* and drop_mod here: what a card shows changed. Read
## by anything that keeps what items_for made (SpawnMenuSpawnView's cards).
static var revision := 0


static func items_for(systemid: String) -> Array:
	return _with_coin_designs(_with_coin_fills(_with_offered_variants(_items_for(systemid), systemid)))


## The game's coins' rows, by spawn token -> their ArcadeCoins kind.
const COIN_ROWS := {"arcade_token": ArcadeCoins.TOKEN, "coin_us_quarter": ArcadeCoins.US_QUARTER,
	"coin_jp_100yen": ArcadeCoins.JP_100_YEN}


## The game's coins' rows offer the designs mods added to them too (ModApi.add_coin_design): ArcadeCoins.variants is the
## whole list, the coin's own first.
static func _with_coin_designs(items: Array) -> Array:
	for item: Variant in items:
		var row := item as Dictionary
		var kind := str(COIN_ROWS.get(str(row.get("spawn", "")), ""))
		if not kind.is_empty():
			var designs := ArcadeCoins.variants(kind)
			if designs.is_empty():
				row.erase("variants")
			else:
				row["variants"] = designs
	return items


## The coin buckets' rows offer every coin there is: the game's (their rows' own variants) and any a mod has added.
static func _with_coin_fills(items: Array) -> Array:
	if ArcadeCoins.mod_kinds().is_empty():
		return items
	for item: Variant in items:
		var row := item as Dictionary
		if str(row.get("spawn", "")).begins_with(ArcadeCoinBucket.SPAWN_PREFIX):
			row["variants"] = ArcadeCoinBucket.fills()
	return items


# ── Colors of a row a mod does not own ────────────────────────────────────────
#
# A console's row is a model row and lists its own `variants`. A controller a
# mod BRINGS lists them on the item it adds (register_mod_peripherals). A
# controller that is the game's own, which a mod only dresses, has a row the
# mod cannot reach: it offers that row its variants here, by the row's token.

## spawn token, or "<systemid>|<spawn token>" for one card's row alone ->
## [{"variants": Array, "owner": String}], one per mod that offered, in the order they did (mods register in priority order).
static var _offered_variants: Dictionary = {}


## Offer `variants` for the row that spawns `spawn`. "" on success, else why not.
##
## Offers ADD to the row: several mods can each give one row designs (two holiday packs, one cushion). A list's first entry
## is the thing as it comes, so the row's own colours stay first and whole when it has any, else the first mod's list does;
## every later list adds what follows its first entry (offered_variants). An id another mod already offered there is refused.
##
## With `systemid`, that card's row alone. A token can be shared by rows that
## spawn different things: every console's "Memory Card" row is "memory_card",
## and each spawns the card of its own console's family, so a PlayStation 2
## card's colors offered by the token alone would be offered on the PlayStation,
## GameCube and Wii pages too. A card's own offers win over the token's.
static func register_mod_row_variants(spawn: String, variants: Array, owner_id: String,
		systemid: String = "") -> String:
	revision += 1
	if spawn.is_empty():
		return "no spawn token"
	if variants.is_empty():
		return "no variants given for '%s'" % spawn
	var err := SystemModelRegistry.variants_error(variants)
	if not err.is_empty():
		return err
	var key := spawn if systemid.is_empty() else "%s|%s" % [systemid, spawn]
	var offers: Array = _offered_variants.get(key, [])
	for offer: Dictionary in offers:
		if str(offer["owner"]) == owner_id:
			return "'%s' already has variants from this mod" % key
		# Its first entry is the thing as it comes, which every list shares and the merge keeps once.
		for theirs: Dictionary in (offer["variants"] as Array).slice(1):
			for mine: Dictionary in variants.slice(1):
				if str(mine["id"]) == str(theirs["id"]):
					return "'%s' already offers variant '%s' (mod '%s')" % [key, str(mine["id"]), str(offer["owner"])]
	offers.append({"variants": variants.duplicate(true), "owner": owner_id})
	_offered_variants[key] = offers
	return ""


## The whole list a row comes in once the mods' offers under `key` are laid over `own` (the row's own colours, [] for a row
## with none or with ones a mod's may replace): `own`, else the first offer whole, then what every other offer lists after its
## first entry (its "as it comes", already there), an id once only. [] when nothing was offered there.
static func offered_variants(key: String, own: Array = []) -> Array:
	var offers: Array = _offered_variants.get(key, [])
	if offers.is_empty():
		return []
	var out: Array = own.duplicate(true)
	var seen := {}
	for v: Dictionary in out:
		seen[str(v["id"])] = true
	for offer: Dictionary in offers:
		var list: Array = offer["variants"]
		for v: Dictionary in (list if out.is_empty() else list.slice(1)):
			if not seen.has(str(v["id"])):
				seen[str(v["id"])] = true
				out.append(v.duplicate(true))
	return out


static func _with_offered_variants(items: Array, systemid: String = "") -> Array:
	if _offered_variants.is_empty():
		return items
	for item: Variant in items:
		var row := item as Dictionary
		if row.get("kind", "system") != "peripheral":
			continue
		var spawn := str(row.get("spawn", ""))
		var key := "%s|%s" % [systemid, spawn]
		if not _offered_variants.has(key):
			key = spawn
		if not _offered_variants.has(key):
			continue
		# A row's colours of the game's own (own_variants: the RETRO XR pad's and gun's) give way to a mod's: a
		# mod that dresses the row offers the swatches its dressing paints. Any other row's own colours stay first.
		var own: Array = [] if bool(row.get("own_variants", false)) else row.get("variants", [])
		row["variants"] = offered_variants(key, own)
		row.erase("own_variants")
	return items


static func _items_for(systemid: String) -> Array:
	# An expansion with a card of its own IS this card, and is the whole of it.
	#
	# Almost every unit is also a systemid -- a 64DD's disks are "n64dd",
	# a Mega-CD's discs are "segacd" -- so each already had a tile in the systems
	# list, sitting beside the console it bolts to. That tile opened on "Primitive
	# System", because no model registry row serves those ids and the generic box
	# is the fallback. Pressing it spawned a whole imaginary console: a "Nintendo
	# 64DD system" that never existed, which is the exact fiction ExpansionCatalog
	# was written to replace. The tile was always the right home for the unit; it
	# was spawning the wrong thing.
	#
	# Nothing else belongs on this card. An expansion has no controller ports and
	# no sockets for a television -- it borrows both from the console standing on
	# it, and that console's own card still offers them. Offering a pad "for your
	# 64DD" would describe hardware that has nowhere to plug it in. The Mega-CD
	# loses its light-gun row the same way and for the same reason: the Menacer
	# goes into the Mega Drive, whose card already lists it.
	#
	# Not quite the whole of it: a unit with no card of its own that runs THIS
	# card's media belongs here too. The BS-X cartridge is one -- the Satellaview
	# card is the base station, the cartridge and the pack that goes in it, which
	# is the machine as a player has to build it.
	if ExpansionCatalog.has(systemid) and ExpansionCatalog.has_own_card(systemid):
		var unit_items: Array = []
		# Offered whether or not its firmware is installed, as every unit is: see
		# _units_carded_here.
		unit_items.append(_unit_item(systemid))
		unit_items.append_array(_units_carded_here(systemid))
		# And what it carries into the room (_PERIPHERALS: the Satellaview's AV selector).
		unit_items.append_array(_peripheral_rows(systemid))
		unit_items.append_array(_unit_power_items(systemid))
		return unit_items

	# The same card under another name: the MEDIA of a unit whose id differs from
	# it. The Jaguar CD is the one -- its id is jaguar_cd (persisted, so it
	# stays) and its discs are atarijaguarcd -- and without this its card fell
	# through to the console path below and grew a "Primitive System": a Jaguar
	# CD console, which never existed. It is an add-on for the Jaguar, the
	# Jaguar's card offers the console, and this card offers only the unit --
	# and whatever that unit carries into the room with it (_PERIPHERALS: the
	# 32X's Model 2 spacer), never a console or a pad.
	if _is_expansion_media(systemid):
		var media_items := _units_carded_here(systemid) + _peripheral_rows(systemid)
		# Except a console with the drive built in, whose row names this card's
		# systemid among its platforms: RetroXR-models' TurboDuo (xenu.turboduo,
		# ["tg16", "tg-cd"]) is a CD console here and a HuCard one on the PC
		# Engine's card. No shipped row names such a card, so this adds nothing else.
		for row: Dictionary in SystemModelRegistry.rows_for(systemid):
			if not bool(row.get("unlisted", false)):
				media_items.append({"kind": "system", "model_id": row.get("id", ""),
					"label": row.get("card_label", row.get("label", "Console"))})
		return media_items + _unit_power_items(systemid)

	var primitive: Array = []
	var imported: Array = []
	# The cable sockets the consoles on this card list on their rows, for the
	# leads that fit them. A row that lists none is taken to wear phono jacks, as
	# the box below does.
	var sockets: Array[String] = []
	var phono := false
	var mod_console := false
	var rows := SystemModelRegistry.rows_for(systemid)
	for row: Dictionary in rows:
		# A row kept for the rooms that name it and not for the card: what was
		# once a color's own row and is now one of another row's variants.
		if bool(row.get("unlisted", false)):
			continue
		if not row.has("sockets"):
			phono = true
		for socket: Variant in row.get("sockets", []):
			if str(socket) == Connectors.PHONO:
				phono = true
			elif not sockets.has(str(socket)):
				sockets.append(str(socket))
		if SystemModelRegistry.is_mod_row(str(row.get("id", ""))):
			mod_console = true
		# A machine that is one game (OwnGame) comes from that game's own tile, not from here.
		if row.has("games"):
			continue
		# `card_label`: what the card calls a row whose machine is named otherwise in the room (the modular PC's empty case).
		var item := {"kind": "system", "model_id": row.get("id", ""),
			"label": row.get("card_label", row.get("label", "Console"))}
		# The colors the shell comes in, for a row that lists them: the menu
		# offers them when the row is held.
		var variants: Array = row.get("variants", [])
		if not variants.is_empty():
			item["variants"] = variants.duplicate(true)
			if row.has("variants_heading"):
				item["variants_heading"] = row["variants_heading"]
		if (row.get("requires", []) as Array).is_empty():
			primitive.append(item)
		else:
			imported.append(item)

	# Anything not played in the hand can also take the primitive box and the
	# primitive pad. A handheld gets neither: a console box is shaped nothing like
	# the device, and its controls are its own buttons. Nor does a platform in
	# _NO_STANDINS, which brings both of its own.
	# Machines that are each one game (OwnGame) leave the platform's other games with nothing to go in: there the
	# box and its pad stay.
	var one_game_only := not rows.is_empty() and rows.all(func(r: Dictionary) -> bool: return r.has("games"))
	var handheld := SystemModelRegistry.platform_is_handheld(systemid) and not one_game_only
	var standins := not handheld and not _NO_STANDINS.has(systemid)

	var items: Array = []
	items.append_array(primitive)
	# The generic box stands in for a platform with NO plain model of its own.
	# Where the platform authored one — the PC tower, the Virtual Boy — it is a
	# second and worse console on the same card.
	# A mod's console on the card is that for a platform the game ships no model
	# of. Only while one is really on it: a model that failed to load cannot leave
	# a card with no console.
	var own_console := (_NO_STANDIN_CONSOLE.has(systemid) or mod_console) \
		and not imported.is_empty() and not one_game_only
	var boxed := standins and (primitive.is_empty() or one_game_only) and not own_console and not _BOARD_CARDS.has(systemid)
	if boxed:
		items.append({"kind": "system", "label": "Primitive System",
			"model_id": SystemModelRegistry.PLACEHOLDER_ID})
		# The box has no row to list its sockets on, so the Multi Out it wears in
		# place of the phono row (RetroSystemModelDefault._MULTI_OUT_SCENES) is named
		# here: without it the Super NES card offered none of that socket's
		# S-Video and RGB leads.
		var box_socket := str(_BOX_MULTI_OUT.get(systemid, ""))
		if not box_socket.is_empty() and not sockets.has(box_socket):
			sockets.append(box_socket)
	items.append_array(imported)
	# The prebuilt PCs are machines, not accessories: listed under Consoles, right after the empty tower (SpawnMenuSpawnView.
	# _system_section). Their rows spawn by token like a peripheral's.
	if PC_CARDS.has(systemid):
		for preset_id: String in PcPresets.offered_ids():
			items.append({"kind": "peripheral", "label": PcPresets.label_of(preset_id),
				"spawn": PcPresets.token(preset_id, systemid)})
	# With more than one console on the card, say which the game reaches for
	# when nothing names a model: the first available row. Two mods modelling
	# the same console is the case this is for -- which of them that is follows
	# from their priority, and the card is the only place it can be seen.
	# Not on the arcade card: its cabinets are a choice of body, not of a console the game reaches for,
	# and "default" beside the first one read as a flaw.
	# Nor on a PC's: what the game reaches for there is a prebuilt PC (PcPresets.default_for), not the empty tower.
	if items.size() > 1 and not rows.is_empty() and not one_game_only and not ArcadeProfiles.is_arcade_system(systemid) \
			and not PC_CARDS.has(systemid):
		var chosen := str((rows[0] as Dictionary).get("id", ""))
		for item: Dictionary in items:
			if str(item.get("model_id", "")) == chosen:
				item["default"] = true
	items.append_array(_peripheral_rows(systemid))
	# The stands a console of this card is mounted in (StandCatalog), shipped and
	# a mod's alike, beside its other accessories.
	for stand_id: String in StandCatalog.stands_for_card(systemid):
		items.append({"kind": "peripheral", "label": StandCatalog.label_of(stand_id),
			"spawn": CONSOLE_STAND_PREFIX + stand_id})
	# The manual, blank floppies and the parts of a PC (PcPartCatalog) by kind, on the cards of the machine the modular tower is.
	if PC_CARDS.has(systemid):
		items.append({"kind": "peripheral", "label": "PC Building Manual", "spawn": PcManual.TOKEN})
		for floppy_kind: String in BlankFloppy.kinds():
			items.append({"kind": "peripheral", "label": BlankFloppy.label_of(floppy_kind),
				"spawn": BlankFloppy.token(floppy_kind, systemid)})
		for kind: String in PcPartCatalog.KINDS:
			for part_id: String in PcPartCatalog.of_kind(kind):
				items.append({"kind": "peripheral", "label": PcPartCatalog.label_of(part_id),
					"spawn": PC_PART_PREFIX + part_id})
	# What it runs on (docs/dev/power.md): its AC adapter, or the figure-eight cord
	# for a console with its supply inside. Each in its outlet region's model.
	var inlets: Array = [str(PowerProfiles.for_machine("", systemid).get("inlet", ""))]
	# The adapters that fit the card, and the one each of its models' profiles names: an
	# adapter whose `fits` names one MODEL (the Amiga 500's 312503, not the A1000's) is
	# that model's, and the card offered none.
	var card_bricks: Array = PowerBrickCatalog.for_machine("", systemid)
	for model_row: Dictionary in SystemModelRegistry.rows_for(systemid):
		var named := str(PowerProfiles.for_machine(str(model_row.get("id", "")), systemid).get("brick", ""))
		if not named.is_empty() and PowerBrickCatalog.has(named) and not card_bricks.has(named):
			card_bricks.append(named)
	for brick_id: String in card_bricks:
		var brick_row := PowerSpawnRows.brick_row(brick_id)
		items.append({"kind": "peripheral", "label": str(brick_row["label"]),
			"spawn": PowerBrickCatalog.PREFIX + brick_id, "power_row": brick_row})
		# An adapter with a mains inlet of its own needs its cord too (the PSP-380's and the
		# Vita's figure-eight, the Xbox 360 bricks' C14): the card offered the brick and not
		# the cord it cannot run without.
		inlets.append_array(_brick_mains_inlets(brick_id))
	for model_row: Dictionary in SystemModelRegistry.rows_for(systemid):
		inlets.append(str(PowerProfiles.for_machine(str(model_row.get("id", "")), systemid).get("inlet", "")))
	# And the units filed on this card with a mains supply inside (the 1541's C14).
	for unit_id: String in ExpansionCatalog.ids_carded_on(systemid):
		if PowerProfiles.has_row(unit_id):
			inlets.append(str(PowerProfiles.for_machine(unit_id, "").get("inlet", "")))
	for cord_row: Dictionary in PowerSpawnRows.cord_rows():
		var wanted := (str(cord_row["key"]) == "cord_c7" and (inlets.has("c8") or inlets.has("c8p"))) \
			or (str(cord_row["key"]) == "cord_c13" and inlets.has("c14")) \
			or (str(cord_row["key"]) == "cord_c17" and inlets.has("c18"))
		if wanted:
			items.append({"kind": "peripheral", "label": str(cord_row["label"]),
				"spawn": str((cord_row["variants"] as Array)[0]["token"]), "power_row": cord_row})
	# The machines that bolt onto this one -- but ONLY those actually filed under
	# this card, or a unit would be offered from two places at once and this card
	# would grow a row that duplicates a whole tile.
	#
	# ExpansionCatalog.card_systemid is what decides. It files a unit with no card
	# of its own under its MEDIA unless the row names a `card`, and what reaches
	# THIS call is whatever that lands on an ordinary console: currently the two
	# Super Game Boys, on the Super Famicom's card.
	#
	# They are the reason `card` exists. The media rule put them on the GAME BOY
	# card, which is defensible -- that is where you are standing when you want to
	# play a Game Boy game -- and it was tried. Then the person who asked for the
	# feature went looking for one, on the Super Famicom card, and did not find it.
	# A Super Game Boy is a Super Famicom cartridge that goes into a Super Famicom
	# slot, and that is where a hand reaches for it.
	#
	# The other two units with no tile do NOT arrive here, and both are worth
	# knowing about because each used to. The BS-X cartridge is filed under
	# satellaview, which is itself a row with a card, so the branch above catches
	# it -- before that it landed here and put Satellaview hardware on the Super
	# Famicom card among the pads and the leads. The Jaguar CD was the plain case
	# this call was written for until its discs became a systemid of their own; it
	# has a tile now and is spawned from that.
	items.append_array(_units_carded_here(systemid))
	# What mods bring for this card, whichever card they listed it on or none: the
	# pads and guns made for this console (one made for another console that
	# shares its port still plugs in -- a Genesis pad into a Master System -- it is
	# just not offered here), and the leads that fit its consoles' sockets. Each
	# stand-in below stays only while nothing installed does its job: the generic
	# gun while no gun is made for this console, the pad while no pad is, the
	# game's lead for a socket while no mod's lead fits it.
	var made_for := mod_objects_made_for(systemid)
	var own := func(role: String) -> bool:
		return made_for.any(func(f: Dictionary) -> bool: return f["role"] == role)
	var fitting := mod_objects_fitting(sockets)
	var fits := func(socket: String) -> bool:
		return fitting.any(func(f: Dictionary) -> bool:
			return f["role"] == ConnectorScan.ROLE_LEAD and f["plug"] == socket)
	# With the peripherals rather than the leads below: it is something you hold.
	if _LIGHT_GUN_PLATFORMS.has(systemid) and not own.call(ConnectorScan.ROLE_LIGHT_GUN):
		items.append(_LIGHT_GUN.duplicate())
	# Each link row says what BIOS this card's console cannot start without, as a
	# unit's row does (_unit_item): a lead is only worth spawning once both ends
	# can run, and the line says so before the player cables two machines up.
	var link_items: Array = []
	if _LINK_LEADS.has(systemid):
		link_items.append((_LINK_LEADS[systemid] as Dictionary).duplicate())
	if systemid == "gb":
		link_items.append(_GBC_LINK_CABLE_ON_DMG.duplicate())
	if systemid == "gb" or systemid == "gbc":
		link_items.append(_GB_LINK_ADAPTER.duplicate())
	if systemid == "ps2":
		link_items.append(_ILINK_HUB.duplicate())
	if _ETHERNET_PLATFORMS.has(systemid):
		link_items.append(_ETHERNET_CABLE.duplicate())
		link_items.append(_ETHERNET_HUB.duplicate())
	if _GC_GBA_PLATFORMS.has(systemid):
		link_items.append(_GC_GBA_CABLE.duplicate())
	# Only for a card that has link rows: the note resolves this card's core and
	# its BIOS, and the Systems grid asks every card for its items on each show.
	var link_note := link_bios_note(systemid) if not link_items.is_empty() else ""
	for link_item: Dictionary in link_items:
		if not link_note.is_empty():
			link_item["missing"] = link_note
		items.append(link_item)
	var info := SystemInfo.for_system(systemid)
	if info != null and info.computer:
		if not _OWN_KEYBOARD.has(systemid):
			items.append_array(_COMPUTER_INPUT.duplicate(true))
		# The leads for the tower's VGA, DVI, DisplayPort and line-out sockets: not on
		# the card of a computer the tower is not offered for (the C64's and the
		# VIC-20's wedges have none of them).
		if SystemModelRegistry.serves("pc_tower", systemid) or PC_CARDS.has(systemid):
			# A PC's picture goes to a computer MONITOR (the Plain Monitor of the TVs tab) by VGA, and its sound to the speakers by
			# the 3.5 mm lead: the card lists them together, with no composite lead (2026-12-11).
			if PC_CARDS.has(systemid):
				items.append(_PC_MONITOR.duplicate())
			items.append(_VGA_CABLE.duplicate())
			items.append_array(_DIGITAL_VIDEO_CABLES.duplicate(true))
			items.append_array(_TRS_KIT.duplicate(true))
	elif _HEADPHONE_JACK_PLATFORMS.has(systemid):
		items.append_array(_TRS_KIT.duplicate(true))
	if systemid == "gba":
		items.append(_SP_PHONES_ADAPTER.duplicate())
	if systemid == "symbian":
		items.append(_NGAGE_HEADSET.duplicate())
	if systemid == "nds":
		items.append_array(_DS_ACCESSORIES.duplicate(true))
	items.append_array((_UNWIRED_LEADS.get(systemid, []) as Array).duplicate(true))
	if standins and not own.call(ConnectorScan.ROLE_CONTROLLER) \
			and not _has_own_pad(systemid, rows, items + (_mod_peripherals.get(systemid, []) as Array)):
		items.append({"kind": "peripheral", "label": "Primitive Controller",
			"spawn": PRIMITIVE_CONTROLLER, "variants": RETROPAD_VARIANTS.duplicate(true),
			"own_variants": true})
	# The generic lead fits phono jacks. Once no console on the card has any --
	# the box is gone and every row lists sockets without them -- it would fit the
	# television and nothing on the console, which is _OWN_AV_LEAD's reason.
	var no_phono := not boxed and not rows.is_empty() and not phono
	if not handheld and not _NO_AV_SOCKETS.has(systemid) and not PC_CARDS.has(systemid) \
			and not _OWN_AV_LEAD.has(systemid) and not no_phono:
		items.append(_AV_CABLE.duplicate())
	# A socket a console names needs a lead that fits it, and the mod that
	# brings the console need not bring one: the game's own lead for it stands in
	# while no installed mod's lead fits it.
	var mod_rows: Array = _mod_peripherals.get(systemid, [])
	for socket: String in sockets:
		var lead := Connectors.game_lead(socket)
		if lead.is_empty() or fits.call(socket):
			continue
		var spawn := str(lead["spawn"])
		if not _listed(items, spawn) and not _listed(mod_rows, spawn):
			items.append({"kind": "peripheral", "label": str(lead["label"]), "spawn": spawn})
	# A console with an S-VIDEO OUT of its own (a mod's PC-FX) takes the room's S-Video
	# Cable: a room lead, so no socket's game lead names it, but the card says it fits.
	if sockets.has("svideo_plug") and not _listed(items, "svideo_cable"):
		items.append({"kind": "peripheral", "label": "S-Video Cable", "spawn": "svideo_cable"})
		items.append({"kind": "peripheral", "label": "S-Video to Phono Adapter",
			"spawn": Connectors.PHONO_FROM_SVIDEO})
	# And the S-Video and component leads off the same socket, which no mod lead
	# replaces: a different cable, not a stand-in (Connectors.BETTER_LEADS).
	for socket: String in sockets:
		for better: Dictionary in Connectors.better_leads(socket):
			var spawn := str(better["spawn"])
			if not _listed(items, spawn) and not _listed(mod_rows, spawn):
				items.append({"kind": "peripheral", "label": str(better["label"]), "spawn": spawn})
	# Mod peripherals go LAST, after the stand-ins and the shipped accessories,
	# so a mod adds to a console's card rather than reordering it. A row the card
	# already has, by name and spawn, is not listed twice: two mods modelling the
	# same machine both list what goes with it (both Super NES mods offer the RF
	# switch). Two names for one spawn are two rows.
	for row: Dictionary in mod_rows:
		var same := func(i: Dictionary) -> bool:
			return str(i.get("spawn", "")) == str(row.get("spawn", "")) \
				and str(i.get("label", "")) == str(row.get("label", ""))
		if not items.any(same):
			items.append(row.duplicate(true))
	# Then whatever else is for this card, from mods that listed it elsewhere or
	# nowhere: another author's pad for this console, a lead for its socket.
	for f: Dictionary in made_for + fitting:
		if not _listed(items, str(f["spawn"])):
			items.append(_row_for_mod_object(str(f["type"])))
	return items


## The game's own pads, by spawn token: a card that lists one of these has a pad.
const _PAD_SPAWNS: Array[String] = ["vb_controller", "nes_controller", "ps1_controller", "ps1_dualshock", "dualshock4",
	"n64_controller", "atari_2600_cx40", "atari_2600_cx30", "wiimote", "wiiu_gamepad", "wiiu_pro_controller",
	"fmtowns_pad", "hyperscan_controller", "supracan_controller", "gametank_controller", "loopy_controller", "vflash_controller",
	"cdi_touchpad", "cdi_paddle", "cdi_gamepad", "cdi_commander", "cdi_thumbstick"]

## Platforms played with controls built into the console itself: the Pico's Magic Pen,
## wired to it, and its buttons (RetroSystemModelSegaPico), on every model of it.
const _BUILT_IN_CONTROLS: Array[String] = ["sega_pico"]

## model id|script -> whether that console is wired to its pads (_wired_to_pads).
static var _wired_answers: Dictionary = {}


## Whether the card already has a pad of its own, so the Primitive Controller would be a
## second, worse one beside it (the owner, 2026-12-14: the SG-1000, Pico, Virtual Boy,
## Wii, SuperGrafx, Channel F and Intellivision cards all still offered it):
##   - a row on it is a pad: the game's own (_PAD_SPAWNS: the Virtual Boy's, the Wiimote),
##     or a mod's pad listed on this card whatever console its scene names (the PC
##     Engine Pad on the SuperGrafx's card, its scene's systemid tg16);
##   - a console on it is wired to its pads (its model's captive_controllers(): a
##     Channel F's or an Intellivision's two, which no spawn row could add to);
##   - the platform's controls are the console's own (_BUILT_IN_CONTROLS).
static func _has_own_pad(systemid: String, rows: Array, listed: Array) -> bool:
	if _BUILT_IN_CONTROLS.has(systemid):
		return true
	for item: Variant in listed:
		var spawn := str((item as Dictionary).get("spawn", ""))
		if _PAD_SPAWNS.has(spawn):
			return true
		if spawn.begins_with("mod:"):
			var scene := ScenePersistence.mod_object_scene(spawn.substr(4))
			if not scene.is_empty() and ConnectorScan.of_scene(scene)["role"] == ConnectorScan.ROLE_CONTROLLER:
				return true
	if ArcadeProfiles.is_arcade_system(systemid):
		return false
	for row: Dictionary in rows:
		if not bool(row.get("unlisted", false)) and _wired_to_pads(row):
			return true
	return false


## Whether a console row's model is wired to its pads, asked of its model script the way
## the room asks it (RetroSystemModel.captive_controllers): a bare instance, then freed.
## Script rows only (a scene row is a primitive the game ships, its card handled above);
## once per model a session.
static func _wired_to_pads(row: Dictionary) -> bool:
	var path := str(row.get("script", ""))
	if path.is_empty() or not ResourceLoader.exists(path):
		return false
	var key := "%s|%s" % [str(row.get("id", "")), path]
	if _wired_answers.has(key):
		return bool(_wired_answers[key])
	var answer := false
	var script := load(path) as Script
	if script != null and script.can_instantiate():
		var model: Object = script.new()
		if model.has_method("captive_controllers"):
			answer = not (model.call("captive_controllers") as Array).is_empty()
		if model is Node:
			(model as Node).free()
	_wired_answers[key] = answer
	if answer:
		print("[SpawnCatalog] %s is wired to its pads: no Primitive Controller on its card" % key.get_slice("|", 0))
	return answer


static func _listed(items: Array, spawn: String) -> bool:
	return items.any(func(i: Dictionary) -> bool: return str(i.get("spawn", "")) == spawn)


## Every pad and gun a mod registered that was made for `systemid` (its scene's
## systemid, ConnectorScan), as [{type, spawn, role}].
static func mod_objects_made_for(systemid: String) -> Array:
	var out: Array = []
	for type: String in ScenePersistence.mod_object_types():
		var info := ConnectorScan.of_scene(ScenePersistence.mod_object_scene(type))
		if not str(info["systemid"]).is_empty() and info["systemid"] == systemid:
			out.append({"type": type, "spawn": "mod:" + type, "role": info["role"]})
	return out


## Every object a mod registered that plugs into one of `sockets`, as
## [{type, spawn, role, plug}]: read from its scene (ConnectorScan), never from
## anything the mod said about it. A room connector (a phono end) fits nothing in
## particular, so it never matches.
static func mod_objects_fitting(sockets: Array) -> Array:
	var out: Array = []
	for type: String in ScenePersistence.mod_object_types():
		var info := ConnectorScan.of_scene(ScenePersistence.mod_object_scene(type))
		for plug: String in (info["plugs"] as PackedStringArray):
			if sockets.has(plug) and not Connectors.is_room(plug):
				out.append({"type": type, "spawn": "mod:" + type, "role": info["role"], "plug": plug})
				break
	return out


## The card row for a mod's object listed on a card it did not name: the row its
## mod gave it on another card, colors and all, else its menu label, else its name.
static func _row_for_mod_object(type: String) -> Dictionary:
	var spawn := "mod:" + type
	for systemid: String in _mod_peripherals:
		for row: Dictionary in _mod_peripherals[systemid]:
			if str(row.get("spawn", "")) == spawn:
				return row.duplicate(true)
	var label := str((_mod_spawnables.get(type, {}) as Dictionary).get("label", ""))
	if label.is_empty():
		label = type.get_slice(":", 1).replace("_", " ").capitalize()
	return {"kind": "peripheral", "label": label, "spawn": spawn}


## What `owner_id`'s page should say about its consoles' sockets: one that
## nothing installed fits, and one its row and its built console disagree on.
## Asked when the page is drawn, never stored at registration, because the lead
## may come from a mod that registers later or is switched on later.
static func socket_problems_for(owner_id: String) -> PackedStringArray:
	var out := PackedStringArray()
	var seen: Array[String] = []
	for row: Dictionary in SystemModelRegistry.rows_of_mod(owner_id):
		for socket: Variant in row.get("sockets", []):
			var name := str(socket)
			if seen.has(name) or Connectors.is_room(name) or game_lead_connectors().has(name):
				continue
			seen.append(name)
			if mod_objects_fitting([name]).is_empty():
				out.append("nothing installed fits its socket '%s': enable a lead mod for it" % name)
	out.append_array(_built_socket_notes.get(owner_id, PackedStringArray()))
	return out


## Every connector a lead the game ships has a plug for -- its A/V leads, its
## link cables, the i.LINK cable -- read off the leads' own scene FILES as text
## (ConnectorScan), so none is loaded for it.
static func game_lead_connectors() -> PackedStringArray:
	if _game_lead_connectors.is_empty():
		for type: String in ScenePersistence.LEAD_SCENES:
			var path := str(ScenePersistence.LEAD_SCENES[type])
			if path.is_empty():
				continue
			for plug: String in (ConnectorScan.of_scene(path)["plugs"] as PackedStringArray):
				if not _game_lead_connectors.has(plug):
					_game_lead_connectors.append(plug)
	return _game_lead_connectors


## Said once a mod's console is built: the sockets its row lists and the ones
## the console really wears, which the card cannot build it to look at.
static func note_built_sockets(owner_id: String, model_id: String, listed: Array, built: Array) -> void:
	var notes := PackedStringArray()
	for c: String in built:
		if not listed.has(c):
			notes.append("%s has a '%s' socket its row's sockets do not list" % [model_id, c])
	for c: String in listed:
		if not built.has(c):
			notes.append("%s's row lists a '%s' socket the console does not have" % [model_id, c])
	if notes.is_empty():
		_built_socket_notes.erase(owner_id)
	else:
		_built_socket_notes[owner_id] = notes


## The expansion units this card offers as rows of its own: the ones with no
## tile, filed here, and whose firmware is actually installed.
##
## The firmware gate is the reason this is a function rather than a loop written
## twice. A unit that names firmware and has not got it is not offered at all --
## it is not a machine yet, it is a box that goes into a slot and does nothing,
## and a spawn row for one is a promise the room cannot keep. The BS-X cartridge
## is the only unit that names any: without BS-X.bin in snes9x's system
## directory there is no shell for it to run.
## Whether `systemid` is only the media of an expansion unit -- a card that
## files a unit and is no console of its own (its host is somebody else).
## What the units on an expansion's card run on (docs/dev/power.md "Expansions with a
## supply of their own"): the adapter each one's PowerProfiles row names -- the 32X's
## MK-2103, the Sega CD's MK-1602, the Disk System drive's HVC-025 -- and any brick
## whose `fits` names the card. This card returns before the console path that lists
## adapters, so the 32X's card offered a unit that will not start without an
## adapter and not the adapter. A unit that runs off its console (a 64DD) adds none.
static func _unit_power_items(systemid: String) -> Array:
	var bricks: Array[String] = []
	var units: Array[String] = []
	if ExpansionCatalog.has(systemid) and ExpansionCatalog.has_own_card(systemid):
		units.append(systemid)
	units.append_array(ExpansionCatalog.ids_carded_on(systemid))
	for unit_id: String in units:
		var brick := str(PowerProfiles.for_machine(unit_id, "").get("brick", ""))
		if not brick.is_empty() and PowerBrickCatalog.has(brick) and not bricks.has(brick):
			bricks.append(brick)
	for brick: String in PowerBrickCatalog.for_machine("", systemid):
		if not bricks.has(brick):
			bricks.append(brick)
	var out: Array = []
	for brick: String in bricks:
		var brick_row := PowerSpawnRows.brick_row(brick)
		out.append({"kind": "peripheral", "label": str(brick_row["label"]),
			"spawn": PowerBrickCatalog.PREFIX + brick, "power_row": brick_row})
	return out


## The mains inlets an adapter's variants wear: "c8" for an `inlet` body (a figure-eight
## cord feeds it), its `ac_inlet` where it names another ("c14": a C13 cord), none for a
## wall wart or a body with its mains cord fixed.
static func _brick_mains_inlets(brick_id: String) -> Array:
	var out: Array = []
	for name: Variant in PowerBrickCatalog.variants_of(brick_id):
		var v := PowerBrickCatalog.variant(brick_id, str(name))
		if str(v.get("form", "")) != "inlet":
			continue
		var kind := str(v.get("ac_inlet", "c8"))
		if not out.has(kind):
			out.append(kind)
	return out


static func _is_expansion_media(systemid: String) -> bool:
	for id: String in ExpansionCatalog.ids_carded_on(systemid):
		if ExpansionCatalog.media_of(id) == systemid 				and ExpansionCatalog.host_of(id) != systemid:
			return true
	return false


## The card's own accessory rows (_PERIPHERALS), copied. A row that runs a core of
## its own (`needs_core`: the Game Boy Printer, the DMG-07) still spawns without
## it, and until the core is downloaded it carries the same small red `missing`
## line a unit without its BIOS does. Without that line the only word that the
## core was missing came after the printer was on the table and a game printed
## to it.
static func _peripheral_rows(systemid: String) -> Array:
	var rows := (_PERIPHERALS.get(systemid, []) as Array).duplicate(true)
	for row: Dictionary in rows:
		var core := str(row.get("needs_core", ""))
		if not core.is_empty() and CoreDownloadManager.installed_core_lib(core).is_empty():
			row["missing"] = "Core missing: %s (BIOS / Extras)" % core
	return rows


## The red line under a link lead's row when the console this card spawns cannot
## start: "BIOS missing: <files>" for the files its core's .info marks REQUIRED
## and that are not installed (BiosBoot.missing_required, the same list the power
## button refuses on), or "" when nothing is. Optional boot ROMs never count: a
## Game Boy links without one. `core` defaults to the core a console of this card
## boots (the player's default from the CORES panel, else the recommended one),
## which is the core whose BIOS decides it.
static func link_bios_note(systemid: String, core := "") -> String:
	if core.is_empty():
		core = _card_core(systemid)
	if core.is_empty():
		return ""
	var files: Array[String] = []
	for row: Dictionary in BiosBoot.missing_required(core, systemid):
		var path := str(row.get("path", ""))
		if not path.is_empty() and not files.has(path):
			files.append(path)
	if files.is_empty():
		return ""
	print("[SpawnCatalog] %s link rows: %s is missing required BIOS %s" % [systemid, core, files])
	return "BIOS missing: %s" % ", ".join(files)


## The core a console spawned from this card boots with nothing bolted to it,
## as RetroSystem._bare_core_default resolves it before a per-instance pick.
##
## Read through CoreDefaults.saved_default_core, not a CoreDefaults.setup() per
## call: setup() re-parses the file and stats every system's ROM folder, and the
## Systems grid reached this once per card on every show -- 77 cards, ~6,000
## folder checks on the Quest's /sdcard, seconds of a frozen menu (2026-11-08).
static func _card_core(systemid: String) -> String:
	var core := CoreDefaults.saved_default_core(systemid)
	if core.is_empty():
		core = CoreRecommendations.core_for(systemid)
	return core


## Offered whether or not the unit's firmware is installed. A unit without it
## used to be left off every card, which read as "RetroXR has no Sega CD" to a
## player who had the discs and no BIOS: nothing said a file was missing, because
## nothing was there to say it. Now the unit spawns, and switching the machine on
## refuses with "BIOS required" naming the file (ExpansionLaunch.missing_firmware).
static func _units_carded_here(systemid: String) -> Array:
	var out: Array = []
	for id: String in ExpansionCatalog.ids_carded_on(systemid):
		out.append(_unit_item(id))
	return out


## One unit's row. `missing` is the short red line the systems page prints under
## a unit whose firmware is not installed, so the row says why it will not start
## before it is spawned rather than after.
static func _unit_item(id: String) -> Dictionary:
	var item := {"kind": "peripheral", "label": ExpansionCatalog.display_label_of(id),
		"spawn": "expansion:%s" % id}
	# The finishes the unit comes in (the 64DD's development unit), offered when the row is held.
	var variants := ExpansionCatalog.variants_of(id)
	if not variants.is_empty():
		item["variants"] = variants
	var miss := ExpansionCatalog.missing_row(id)
	if not miss.is_empty():
		if miss.has("where"):
			item["missing"] = "Not in your library: %s" % str(miss["path"])
		else:
			var files: Array = miss.get("any_of", miss.get("all_missing", [miss["path"]]))
			item["missing"] = "BIOS missing: %s" % ", ".join(files)
	return item


# ── mod contributions ─────────────────────────────────────────────────────────

## systemid -> extra peripheral rows contributed by mods.
static var _mod_peripherals: Dictionary = {}
## An owner per systemid entry, so a failed mod's rows can be withdrawn.
static var _peripheral_owners: Dictionary = {}

## owner -> what its built consoles said about their sockets (note_built_sockets).
static var _built_socket_notes: Dictionary = {}
## See game_lead_connectors. The game's leads do not change while it runs.
static var _game_lead_connectors := PackedStringArray()

## The SPAWN menu's three loose-object tabs, key -> title, in tab order. A mod's prop picks
## one with `"tab"` in its menu (register_mod_spawnable); with none it goes on Objects.
const SPAWN_TABS := {"furniture": "Furniture", "electronics": "Electronics", "objects": "Objects"}
const DEFAULT_SPAWN_TAB := "objects"

## Each tab's shipped rows, [label, token(, variants)] -- the token a ScenePersistence
## type, as every spawn token is. tab_rows() adds the mods' props after them. A lead or
## accessory that belongs to a console (its link lead and hub, the Wii's Sensor Bar, the
## NES and Famicom's RF Switch) is offered on that console's card (items_for), not here.
## One Objects tab held all of these once and grew past eighty rows (2026-11-15).
const FURNITURE := [
	["Table",           "table"],
	# A bedside table whose drawer pulls out by its brass bar (VRDrawer); what is in it rides along.
	["Nightstand",      "nightstand"],
	# The Mission bedroom pair, every drawer pulling out by its ring pulls (DrawerFurniture).
	["Mission Nightstand", "mission_nightstand"],
	["Mission Chest",      "mission_chest"],
	# The living-room set (DrawerFurniture): TV stands, bookcases and coffee tables; their drawers and sliding doors pull,
	# their cabinet doors swing (VRDoor), their tops and shelves hold a set and its consoles.
	["Mission TV Stand",         "tv_stand_mission"],
	["Oak Wall Unit",            "tv_stand_wall_unit"],
	["Mid-Century Credenza",     "tv_stand_credenza"],
	["TV Bench",                 "tv_stand_bench"],
	["Corner TV Stand",          "tv_stand_corner"],
	["Walnut TV Stand",          "tv_stand_cubby"],
	["Oak Bookcase",             "bookshelf_oak"],
	["Mission Bookcase",         "bookshelf_mission"],
	["Mid-Century Bookcase",     "bookshelf_midcentury"],
	["Cube Bookcase",            "bookshelf_cube"],
	["Pine Bookcase",            "bookshelf_pine"],
	["Mission Coffee Table",     "coffee_table_mission"],
	["Mid-Century Coffee Table", "coffee_table_midcentury"],
	["Glass Coffee Table",       "coffee_table_glass"],
	["Pine Coffee Table",        "coffee_table_pine"],
	# Computer desks (the same set): the PC tower stands in a cubby with an open back, the keyboard rides a pull-out
	# tray, the monitor stands on the top.
	["Laminate Computer Desk",   "computer_desk_laminate"],
	["Corner Computer Desk",     "computer_desk_corner"],
	["Mission Computer Desk",    "computer_desk_mission"],
	# Somewhere to sit (ContractSeat): press a cushion to sit there, again to get up; hold on it to carry it. A bed's
	# pillow end lies you down, the rest of it sits you on its edge.
	["Mid-Century Sofa",   "sofa_midcentury"],
	["Overstuffed Sofa",   "sofa_overstuffed"],
	["Futon",              "sofa_futon"],
	["Mission Stool",      "stool_mission"],
	["Mid-Century Stool",  "stool_midcentury"],
	["Desk Chair",         "chair_desk"],
	["Papasan Chair",      "chair_papasan"],
	["Pouf",               "pouf"],
	# Floor seats: their tops under 0.3 m, sat on as a person sits on the floor.
	["Floor Cushion",      "floor_cushion_square"],
	["Round Floor Cushion", "floor_cushion_round"],
	["Zabuton",            "zabuton"],
	["Flip Chair",         "flip_chair"],
	["Floor Pillow",       "floor_pillow"],
	["Floor Rocker",       "floor_rocker"],
	["Bean Bag",           "bean_bag"],
	["Captain's Bed (Queen)", "bed_captain"],
	["Navy Captain's Bed (Queen)", "bed_captain_navy"],
	["Brass Bed (Queen)",     "bed_brass"],
	["Waterbed (Queen)",      "bed_waterbed"],
	["Wooden Bed (Twin)",     "bed_wooden"],
	["Plaid Wooden Bed (Twin)", "bed_wooden_plaid"],
	["Race Car Bed (Twin)",   "bed_racecar"],
	# Floor stands, so a satellite is at ear height instead of on the carpet.
	# The height named is to the plate a cabinet stands on.
	["Speaker Stand 1.2m", "speaker_stand_120"],
	["Speaker Stand 1m",   "speaker_stand_100"],
]

## The decks, the sound and the leads that join them.
const ELECTRONICS := [
	["VCR",             "vcr_player"],
	["DVD Player",      "dvd_player"],
	["CD Player",       "cd_player"],
	["Cassette Player", "cassette_player"],
	["Record Player",   "record_player"],
	# Four composite inputs, one TO TV: the slide on the front picks which one the set sees.
	["AV Switch",       "av_switch"],
	["TV Remote",       "tv_remote"],
	["Composite Cable", "composite_cable"],
	["Mono Composite Cable", "mono_composite_cable"],
	["VGA Cable",       "vga_cable"],
	["HDMI Cable",      "hdmi_cable"],
	# A box's S-VIDEO OUT or Y/Pb/Pr OUT (a mod's AV pack) to a set's S-Video or component input.
	["S-Video Cable",   "svideo_cable"],
	["Component Cable", "component_cable"],
	["DVI Cable",       "dvi_cable"],
	["DisplayPort Cable", "displayport_cable"],
	["DVI-D Single Link Cable", "dvi_sl_cable"],
	# Fits a DVI-I socket only (the set's), not a DVI-D card's.
	["DVI-I Cable",     "dvi_i_cable"],
	["DVI-A to VGA Cable", "dvi_a_vga_cable"],
	["Mini HDMI to HDMI Cable", "hdmi_mini_cable"],
	["Micro HDMI to HDMI Cable", "hdmi_micro_cable"],
	["Mini DisplayPort to DisplayPort Cable", "mini_displayport_cable"],
	# An F-type lead (an aerial's, an RF switch's) onto a US set's 300-ohm VHF terminals.
	["75-300 Ohm Balun", "balun_75_300"],
	# The other way round: twin-lead spade lugs (an Atari switch box's) on its screws, a coax lead from its F socket.
	["300-75 Ohm Transformer", "transformer_300_75"],
	# A male F plug at each end: an F socket to a set's F aerial socket.
	["Coax Cable", "coax_cable"],
	# A phono plug at each end: a console's RF OUT jack (an Intellivision's) to a switch box's GAME jack.
	["RF Game Cable", "rf_game_cable"],
	# An F-type lead into a PAL set's Belling-Lee aerial socket.
	["F to Belling-Lee Adapter", "f_to_iec_adapter"],
	["3.5 mm Cable",   "trs_cable"],
	# A white (left) and a red (right) phono lead, a plug at each end: a deck's or a console's
	# AUDIO OUT to a set's, an amplifier's or a speaker's AUDIO IN.
	["Stereo RCA Cable", "stereo_rca_cable"],
	# A 3.5 mm stereo plug to a white and a red phono jack: a PHONES jack's sound onto a pair of phono leads.
	["3.5 mm to RCA Adapter", "trs_rca_adapter"],
	# Separated video (2026-12-16): an S-Video lead's mini-DIN to a luma and a chroma phono
	# (a Commodore 1702's rear LUMA / CHROMA), and the other way, luma and chroma phono jacks
	# to a mini-DIN plug (a Commodore monitor cable into any set's S-VIDEO IN).
	["S-Video to Phono Adapter", "svideo_rca_adapter"],
	["Phono to S-Video Adapter", "rca_svideo_adapter"],
	# An optical (TOSLINK) lead: a console's DIGITAL OUT (OPTICAL) to the amplifier's OPTICAL IN.
	["Optical Audio Cable", "toslink_cable"],
	# A SCART plug with three phono jacks: a composite lead into a set that has only SCART (composite quality).
	["SCART Adapter", "scart_adapter"],
	["Ethernet Cable", "ethernet_cable"],
	["Ethernet Hub",   "ethernet_hub"],
	# USB leads, USB-A at the host's end: a console's USB socket takes it. The device ends'
	# sockets are UsbMicroBPort / UsbMiniBPort / UsbCPort, for a mod's device.
	["USB-A to USB-B Cable",     "usb_b_cable"],
	["USB-A to Micro-B Cable",   "usb_micro_b_cable"],
	["USB-A to Mini-B Cable",    "usb_mini_b_cable"],
	["USB-A to USB-C Cable",     "usb_c_cable"],
	["USB-C to USB-C Cable",     "usb_c_c_cable"],
	# Held, the loudspeakers offer their finishes: black, or the 1990s computer beige.
	["Speakers",       "speaker_pair", SpeakerFinish.VARIANTS],
	# Portable on-ear headphones on a 1.2 m cord: into any headphone jack (a handheld's, a set's).
	["Headphones",     "headphones"],
	# A surround rig: a satellite per channel and one subwoofer, each cabled to
	# a socket on the back of the set with a speaker lead.
	["Loudspeaker",    "loudspeaker", SpeakerFinish.VARIANTS],
	["Subwoofer",      "subwoofer", SpeakerFinish.VARIANTS],
	# Takes a stereo pair in — a machine's own cords, or a set's FL and FR on
	# STEREO OUT — and drives the six with Pro Logic II or Dolby Surround.
	["Surround Amp",   "surround_amp"],
	["RCA Speaker Cable",  "speaker_cable"],
	# Broadcast television: its lead goes in a set's aerial socket, or in the
	# RF Switch's ANT socket so a console and the channels share one hole. The
	# tuner's settings are on ITS menu, not the television's.
	["Antenna", "antenna"],
]

## The catch-all: whatever is neither furniture nor electronics.
const OBJECTS := [
	["Storage Box",     "trash_can"],
	# Pick it up and pull the trigger: it plays its handheld (RobotGamer).
	["Robot Gamer",     "robot_gamer"],
	# For a nightstand, a desk or a shelf (BedroomDecor): lamps that switch, clocks at the real time, and props.
	# The boomboxes (Boombox) play cassettes, the CD one CDs too.
	["Ceramic Lamp", "lamp_ceramic"],
	["Oak Lamp", "lamp_oak"],
	["Touch Lamp", "lamp_touch"],
	["Swing-Arm Lamp", "lamp_swing_arm"],
	["Gooseneck Lamp", "lamp_gooseneck"],
	["Halogen Desk Lamp", "lamp_halogen"],
	["Silver Boombox", "boombox_silver"],
	["CD Boombox", "boombox_cd"],
	["Red Cassette Player", "boombox_red"],
	["Pothos", "plant_pothos"],
	["Snake Plant", "plant_snake"],
	["Cactus", "plant_cactus"],
	["Rubber Plant", "plant_rubber"],
	["Clock Radio", "clock_led_black"],
	["Woodgrain Clock Radio", "clock_led_wood"],
	["Twin-Bell Alarm Clock", "clock_twin_bell"],
	["Globe Lamp", "lamp_globe"],
	# These three hang on what they are let go against; a Poster let go against a frame fits itself into it.
	["String Lights", "string_lights"],
	["Small Picture Frame", "frame_small"],
	["Wide Picture Frame", "frame_wide"],
	# So do these two: a Poster let go against the cork is pinned up, and the shelf holds things.
	["Corkboard", "corkboard"],
	["Wall Shelf", "wall_shelf"],
	["Tin Robot", "robot_tin"],
	["Red Toy Car", "toy_car_red"],
	["Yellow Toy Car", "toy_car_yellow"],
	["Kettle", "kettle"],
	# Its door opens; its glass plate and its top hold things.
	["Microwave", "microwave"],
	["Storage Basket", "basket"],
]

## Standalone spawnable props, shown on their own rather than under a console
## (on the tab their menu names, after that tab's shipped rows: tab_rows()).
## type -> {label, tab, owner}
static var _mod_spawnables: Dictionary = {}


## "" on success, else why the rows were refused. An empty list is an error and
## not a no-op: a mod that meant to add pads and added none would otherwise be
## told it succeeded, and its console's spawn card would simply have no pads.
static func register_mod_peripherals(systemid: String, items: Array,
		owner_id: String) -> String:
	revision += 1
	if systemid.is_empty():
		return "systemid is empty"
	if items.is_empty():
		return "no peripherals given for '%s'" % systemid
	if not _mod_peripherals.has(systemid):
		_mod_peripherals[systemid] = []
	for item: Variant in items:
		var colors_error := SystemModelRegistry.variants_error((item as Dictionary).get("variants", []))
		if not colors_error.is_empty():
			return "%s: %s" % [str((item as Dictionary).get("label", "?")), colors_error]
	for item: Variant in items:
		var row := (item as Dictionary).duplicate(true)
		row["kind"] = "peripheral"
		# Tagged per ROW, like _mod_spawnables. A systemid's list is shared by
		# every mod that adds pads to that console, so the owner cannot live on
		# the list -- see drop_mod.
		row["owner"] = owner_id
		(_mod_peripherals[systemid] as Array).append(row)
	if not _peripheral_owners.has(owner_id):
		_peripheral_owners[owner_id] = []
	(_peripheral_owners[owner_id] as Array).append(systemid)
	return ""


## A prop the spawn menu can offer directly. `menu` carries at least a label, and
## optionally `tab` (a SPAWN_TABS key, any case; Objects when absent).
## "" on success, else why the entry was refused, like every other registrar a
## mod reaches. A spawnable filed under an empty type could never be spawned and
## could never be found again to be withdrawn; one naming a tab that does not exist
## is refused rather than quietly put on Objects, where its author would never look.
static func register_mod_spawnable(type: String, menu: Dictionary,
		owner_id: String) -> String:
	revision += 1
	if type.is_empty():
		return "spawnable type is empty"
	var tab := str(menu.get("tab", DEFAULT_SPAWN_TAB)).strip_edges().to_lower()
	if not SPAWN_TABS.has(tab):
		return "unknown spawn tab '%s' (%s)" % [str(menu.get("tab", "")), ", ".join(SPAWN_TABS.keys())]
	# Its colors, as a card's row lists them: held, the row offers them; what it spawns carries the id picked.
	var colors_error := SystemModelRegistry.variants_error(menu.get("variants", []))
	if not colors_error.is_empty():
		return colors_error
	var row := menu.duplicate(true)
	row["owner"] = owner_id
	row["label"] = str(menu.get("label", type))
	row["tab"] = tab
	_mod_spawnables[type] = row
	return ""


## Every mod prop offered on the menu, as {type, label, tab, variants} (variants [] for one in one look).
static func mod_spawnables() -> Array:
	var out: Array = []
	for type: String in _mod_spawnables:
		var row: Dictionary = _mod_spawnables[type]
		out.append({"type": type, "label": str(row.get("label", type)),
			"tab": str(row.get("tab", DEFAULT_SPAWN_TAB)),
			"variants": (row.get("variants", []) as Array).duplicate(true)})
	return out


## The shipped rows of one SPAWN_TABS tab.
static func _shipped_tab(tab: String) -> Array:
	match tab:
		"furniture": return FURNITURE
		"electronics": return ELECTRONICS
	return OBJECTS


## Every shipped row of every loose-object tab: "is this token offered anywhere".
static func shipped_tab_rows() -> Array:
	return FURNITURE + ELECTRONICS + OBJECTS


## One SPAWN menu tab (a SPAWN_TABS key), as [label, token(, variants)] rows: its shipped rows, then
## every prop a mod registered for it with a menu label (register_object(type, scene,
## {"label": ..., "tab": ...})), by label, as "mod:<type>". Before these were read here
## the label was kept and shown nowhere, so a prop that plugs into no console's card
## could not be spawned at all.
static func tab_rows(tab: String) -> Array:
	var mods: Array = []
	for item: Dictionary in mod_spawnables():
		if str(item["tab"]) == tab:
			var row := [str(item["label"]), "mod:" + str(item["type"])]
			if not (item["variants"] as Array).is_empty():
				row.append(item["variants"])
			mods.append(row)
	mods.sort_custom(func(a: Array, b: Array) -> bool: return str(a[0]).naturalnocasecmp_to(str(b[0])) < 0)
	return _with_offered_tab_variants(_shipped_tab(tab).duplicate(true)) + mods


## A shipped tab row a mod offered colors for (ModApi.offer_variants, by its token: "floor_cushion_square") lists them,
## as `[label, token, variants]`, the row then held to pick one. A row with colors of its own (the speakers' finishes)
## keeps them, first, and the mods' follow (offered_variants). A card-only offer ("<systemid>|<token>") is a card's,
## never a tab's.
static func _with_offered_tab_variants(rows: Array) -> Array:
	if _offered_variants.is_empty():
		return rows
	for row: Array in rows:
		var token := str(row[1])
		if not _offered_variants.has(token):
			continue
		var looks := offered_variants(token, row[2] if row.size() > 2 else [])
		if row.size() > 2:
			row[2] = looks
		else:
			row.append(looks)
	return rows


static func furniture() -> Array:
	return tab_rows("furniture")


static func electronics() -> Array:
	return tab_rows("electronics")


## The catch-all Objects tab, and where a mod prop naming no tab goes.
static func objects() -> Array:
	return tab_rows("objects")


## What a case's variant is called on its row. One with no name here (a model added since) is named by its id.
const CASE_NAMES := {
	"jewel": {"single": "Standard", "double": "Double (2 discs)", "fatbox2": "Fat Box (2 discs)",
		"fatbox4": "Fat Box (4 discs)", "pal": "PlayStation PAL", "pal_mini": "PAL, short",
		"pal_multi2": "PlayStation PAL (2 discs)", "pal_multi4": "PlayStation PAL (4 discs)", "longbox": "Long Box",
		"slim": "Slim", "dc_pal": "Dreamcast PAL", "cdi": "CD-i"},
	"keep": {"single": "Standard (DVD)", "double": "Double (2 discs)", "triple": "Triple (3 discs)",
		"multi5": "Multi (5 discs)", "ps2": "PlayStation 2", "gc": "GameCube", "gc_double": "GameCube (2 discs)",
		"gc_double_pal": "GameCube PAL (2 discs)", "gc_jp": "GameCube Japan", "gc_jp_double": "GameCube Japan (2 discs)",
		"saturn_pal": "Saturn PAL", "bluray": "Blu-ray", "bluray_game": "Blu-ray Game (PS3)", "x360": "Xbox 360",
		"wiiu": "Wii U", "umd": "UMD (PSP)", "3do_long": "3DO Long Box"},
}
const CASE_FAMILY_NAMES := {"jewel": "Jewel Case", "keep": "Poly Case"}
const CASE_TOKEN := "game_case:"


## Every case there is, empty, as [label, token] rows: each variant of each family GameCaseModel has a model of,
## in the order its contract lists them. Shown on the Objects tab when AppPrefs.cases_in_objects is on.
static func case_rows() -> Array:
	var out: Array = []
	for family: String in CASE_FAMILY_NAMES:
		for variant: String in GameCaseModel.variants_of(family):
			var names: Dictionary = CASE_NAMES.get(family, {})
			out.append(["%s: %s" % [CASE_FAMILY_NAMES[family], str(names.get(variant, variant.capitalize()))],
				"%s%s:%s" % [CASE_TOKEN, family, variant]])
	return out


static func drop_mod(owner_id: String) -> void:
	revision += 1
	# Row by row, not systemid by systemid. Two mods may both add pads to the
	# same console -- a console mod and a controller pack, say -- and they land
	# in one list, so erasing the systemid took the other mod's rows with it and
	# left that console short of pads with nothing to say why.
	for systemid: String in (_peripheral_owners.get(owner_id, []) as Array):
		var rows: Array = _mod_peripherals.get(systemid, [])
		var kept: Array = []
		for row: Variant in rows:
			if (row as Dictionary).get("owner", "") != owner_id:
				kept.append(row)
		if kept.is_empty():
			_mod_peripherals.erase(systemid)
		else:
			_mod_peripherals[systemid] = kept
	_peripheral_owners.erase(owner_id)
	for spawn: String in _offered_variants.keys():
		var kept := (_offered_variants[spawn] as Array).filter(
			func(o: Dictionary) -> bool: return str(o.get("owner", "")) != owner_id)
		if kept.is_empty():
			_offered_variants.erase(spawn)
		else:
			_offered_variants[spawn] = kept
	_built_socket_notes.erase(owner_id)
	for type: String in _mod_spawnables.keys():
		if _mod_spawnables[type].get("owner", "") == owner_id:
			_mod_spawnables.erase(type)


## The single place that turns a catalog item into the string emitted on
## SpawnMenu2D.spawn_requested. Keeping this here means SpawnMenuController stays
## the one and only spawn authority.
##   system     → "model:<systemid>:<model_id>"
##                or, asked for in one of its row's colors,
##                "model_as:<variant>:<systemid>:<model_id>"
##   peripheral → the item's existing spawn string, verbatim
##                or, asked for in one of its colors,
##                "as:<variant>:<that string>"
##
## The systemid rides along because the placeholder row belongs to no platform, so
## its id alone cannot say which core to load. The variant goes in FRONT of it,
## under a prefix of its own: a mod's model id has a colon in it and is everything
## after the last field, so nothing can follow it.
static func spawn_token(systemid: String, item: Dictionary, variant: String = "") -> String:
	if item.get("kind", "system") == "peripheral":
		var spawn: String = item.get("spawn", "")
		return spawn if variant.is_empty() else "%s%s:%s" % [AS, variant, spawn]
	if not variant.is_empty():
		return "%s%s:%s:%s" % [MODEL_AS, variant, systemid, item.get("model_id", "")]
	return "%s%s:%s" % [MODEL, systemid, item.get("model_id", "")]


## What pressing a peripheral's row asks for: its token, and on a television's row that says one, the `input` the set
## starts on ("tv:<shell>@<RetroTV.Source id>"). Kept off the row's own token, which names its picture.
static func press_token(item: Dictionary) -> String:
	var token := str(item.get("spawn", ""))
	return "%s@%d" % [token, int(item["input"])] if item.has("input") else token


## RetroTV.Source.LUMA_CHROMA, said here so the catalog does not load the set (spawn_menu_tests holds the two alike):
## the picture a C64 and a C128 put out, in CVBS and CHROMA with the 1084S's rear slide at LCA.
const TV_LUMA_CHROMA := 17

const MODEL := "model:"
const MODEL_AS := "model_as:"
## Any other row asked for in a color: the color, then the row's own token whole.
const AS := "as:"


## Whether a token asks for a console, in a color or as it comes.
static func is_model_token(token: String) -> bool:
	return token.begins_with(MODEL) or token.begins_with(MODEL_AS)


## The color a console's token asks for, or "" for the model as it comes.
static func variant_of_token(token: String) -> String:
	for prefix: String in [MODEL_AS, AS]:
		if token.begins_with(prefix):
			return token.substr(prefix.length()).get_slice(":", 0)
	return ""


## A row's own token, with the color it was asked for in taken off the front:
## what to spawn. A console's token is read by model_of_token instead.
static func plain_token(token: String) -> String:
	if not token.begins_with(AS):
		return token
	var rest := token.substr(AS.length())
	var colon := rest.find(":")
	return rest.substr(colon + 1) if colon >= 0 else ""


## The other way: what a "model:<systemid>:<model_id>" token asks for, as
## [systemid, model_id].
##
## The id is everything after the SECOND colon, because a mod's model id has a
## colon of its own ("xenu.sfc:shvc001"). Split at every colon and that row
## reaches the console as "xenu.sfc", which is no row at all: the platform's
## first row was spawned whichever one the player picked, so a mod's console
## only came out right while it was the only console on its card.
static func model_of_token(token: String) -> PackedStringArray:
	# Asked for in a color, the color is one more field in front.
	if token.begins_with(MODEL_AS):
		var rest := token.substr(MODEL_AS.length())
		var colon := rest.find(":")
		token = MODEL + (rest.substr(colon + 1) if colon >= 0 else "")
	var parts := token.split(":", true, 2)
	return PackedStringArray([
		parts[1] if parts.size() > 1 else "",
		parts[2] if parts.size() > 2 else "",
	])


# ── Reading a token back ──────────────────────────────────────────────────────
#
# Every prefixed token the menu sends is read here, beside spawn_token that
# writes most of them, so the controller only instantiates. A prefix has to be
# tested before anything compares the token whole: `match` is literal equality,
# and a prefixed token that fell through to the default once spawned a console
# with the whole token as its systemid.

## The spawn token of a console stand: this + its StandCatalog id.
const CONSOLE_STAND_PREFIX := "console_stand:"
const PC_PART_PREFIX := "pc_part:"
## The cards whose machine is a PC the player can build from parts.
const PC_CARDS: Array[String] = SystemIds.PC_MEDIA


## What parse_token found a token to ask for.
enum TokenKind {
	MODEL,          ## "model:<systemid>:<model_id>" / "model_as:<variant>:..." -- systemid, model_id, model_variant
	EXPANSION,      ## "expansion:<id>" -- expansion_id
	SPEAKER_CABLE,  ## "speaker_cable:<color>[:<length>]" -- color, has_length, length
	MEMCARD,        ## "memcard:<family>:<card_id>" -- family, card_id (an EXISTING card)
	BLANK_MEMCARD,  ## "<family>_memory_card" -- family (a new blank card)
	PAD_RECEIVER,   ## "pad_receiver:<guid>:<ordinal>" -- guid, ordinal
	CASE,           ## "game_case:<family>:<variant>" -- family, case_variant (an empty case)
	TV_SHELL,       ## "tv:<shell>[@<input>]" -- shell, input (-1: the cabinet's own)
	CONSOLE_STAND,  ## "console_stand:<id>" -- stand_id (a StandCatalog id)
	PC_PART,        ## "pc_part:<id>" -- part_id (a PcPartCatalog id)
	PC_BLANK_FLOPPY, ## "pc_blank_floppy:<kind>:<systemid>" -- a new formatted floppy image, spawned as the disk (BlankFloppy)
	PC_PRESET,      ## "pc_preset:<preset>:<systemid>" -- a modular PC with its parts seated (PcPresets)
	PC_MANUAL,      ## "pc_manual" -- the PC Building Manual, a PDF the game writes itself (PcManual)
	POWER_BRICK,    ## "power_brick:<id>" -- brick_id (a PowerBrickCatalog id); variant = its region's model
	EXTENSION_CABLE, ## "extension_cable[:<length>]" -- length (metres)
	MOD,            ## "mod:<type>" -- mod_type
	PLAIN,          ## anything else: a literal type, a persistence type or a bare systemid
}


## A spawn token taken apart: always "kind" (a TokenKind), "variant" (the color
## an "as:" token asked for, else "") and "token" (the token with that color
## taken off, which is what the row spawns as), plus the fields its kind lists.
static func parse_token(raw: String) -> Dictionary:
	var variant := ""
	var type := raw
	# A row held and asked for in one of its colors: "as:<variant>:<its own
	# token>". (A console's row says it its own way, "model_as:", below.)
	if type.begins_with(AS):
		variant = variant_of_token(type)
		type = plain_token(type)
	var parsed := {"variant": variant, "token": type}
	if is_model_token(type):
		# A mod's model id has a colon of its own, so this is not a split at
		# every colon (model_of_token says why).
		var asked := model_of_token(type)
		parsed["kind"] = TokenKind.MODEL
		parsed["systemid"] = asked[0]
		parsed["model_id"] = asked[1]
		parsed["model_variant"] = variant_of_token(type)
	elif type.begins_with("expansion:"):
		parsed["kind"] = TokenKind.EXPANSION
		parsed["expansion_id"] = type.substr("expansion:".length())
	elif type.begins_with("speaker_cable:"):
		# Either field may be empty for "the scene's own", and a token with no
		# length at all is the one the menu sent before lengths were offered.
		var fields := type.substr("speaker_cable:".length()).split(":")
		parsed["kind"] = TokenKind.SPEAKER_CABLE
		parsed["color"] = fields[0]
		parsed["has_length"] = fields.size() > 1
		parsed["length"] = fields[1].to_float() if fields.size() > 1 else 0.0
	elif type == "extension_cable" or type.begins_with("extension_cable:"):
		parsed["kind"] = TokenKind.EXTENSION_CABLE
		var metres := type.substr("extension_cable:".length()).to_float() 			if type.contains(":") else 0.0
		parsed["length"] = metres if metres > 0.0 else ExtensionCable.SHIPPED_LENGTH
	elif type.begins_with("memcard:"):
		# Split on the FIRST colon only: sanitize_card_name strips colons from a
		# card's name, so neither the family nor the id can contain one.
		var rest := type.substr("memcard:".length())
		var sep := rest.find(":")
		parsed["kind"] = TokenKind.MEMCARD
		parsed["family"] = rest.substr(0, sep) if sep >= 0 else "playstation"
		parsed["card_id"] = rest.substr(sep + 1) if sep >= 0 else rest
	elif type.ends_with("_memory_card"):
		parsed["kind"] = TokenKind.BLANK_MEMCARD
		parsed["family"] = type.substr(0, type.length() - "_memory_card".length())
	elif type.begins_with("pad_receiver:"):
		var fields := type.substr("pad_receiver:".length()).split(":")
		parsed["kind"] = TokenKind.PAD_RECEIVER
		parsed["guid"] = fields[0] if fields.size() > 0 else ""
		parsed["ordinal"] = int(fields[1]) if fields.size() > 1 else 0
	elif type.begins_with(CASE_TOKEN):
		var fields := type.substr(CASE_TOKEN.length()).split(":")
		parsed["kind"] = TokenKind.CASE
		parsed["family"] = fields[0] if fields.size() > 0 else "jewel"
		parsed["case_variant"] = fields[1] if fields.size() > 1 else "single"
	elif type.begins_with("tv:"):
		parsed["kind"] = TokenKind.TV_SHELL
		var tv_fields := type.substr("tv:".length()).split("@")
		parsed["shell"] = tv_fields[0]
		parsed["input"] = int(tv_fields[1]) if tv_fields.size() > 1 else -1
	elif type.begins_with(BlankFloppy.PREFIX):
		var floppy_fields := type.substr(BlankFloppy.PREFIX.length()).split(":")
		parsed["kind"] = TokenKind.PC_BLANK_FLOPPY
		parsed["floppy"] = floppy_fields[0] if floppy_fields.size() > 0 else "floppy35"
		parsed["systemid"] = floppy_fields[1] if floppy_fields.size() > 1 else "dos"
	elif type.begins_with(PcPresets.PREFIX):
		var preset_fields := type.substr(PcPresets.PREFIX.length()).split(":")
		parsed["kind"] = TokenKind.PC_PRESET
		parsed["preset"] = preset_fields[0] if preset_fields.size() > 0 else "bare"
		parsed["systemid"] = preset_fields[1] if preset_fields.size() > 1 else "dos"
	elif type == PcManual.TOKEN:
		parsed["kind"] = TokenKind.PC_MANUAL
	elif type.begins_with(PC_PART_PREFIX):
		parsed["kind"] = TokenKind.PC_PART
		parsed["part_id"] = type.substr(PC_PART_PREFIX.length())
	elif type.begins_with(CONSOLE_STAND_PREFIX):
		parsed["kind"] = TokenKind.CONSOLE_STAND
		parsed["stand_id"] = type.substr(CONSOLE_STAND_PREFIX.length())
	elif type.begins_with(PowerBrickCatalog.PREFIX):
		parsed["kind"] = TokenKind.POWER_BRICK
		parsed["brick_id"] = type.substr(PowerBrickCatalog.PREFIX.length())
	elif type.begins_with("mod:"):
		parsed["kind"] = TokenKind.MOD
		parsed["mod_type"] = type.substr("mod:".length())
	else:
		parsed["kind"] = TokenKind.PLAIN
	return parsed
