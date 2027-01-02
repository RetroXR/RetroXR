## Connectors — what a socket takes and what a plug is, by name.
##
## Every socket and every plug in the room carries a `connector`, and a plug goes
## into a socket when the two name the same one. That string is the whole of the
## agreement: a socket's snap zone requires it as a group, and a plug joins it.
## It is set on the NODE, in its scene, so a socket or a lead -- the game's or a
## mod's -- needs no script of its own just to say what it is.
##
## A connector names an INTERCHANGEABLE family, not a machine: plugs that both fit
## and work. Nintendo put one 12-pin shell on the Super NES, the N64, the GameCube
## and the Wii, and a lead off the first three works on all three, so they share
## "n64_av_plug"; the Wii moved the pins, so its lead is "wii_av_plug" and is
## refused where it would have given no picture. Mods follow the same rule and
## name a socket of their own "<systemid>_<socket>" in lower case (see
## docs/modding.md); one only their own mod should ever fit is namespaced
## "<mod id>:<name>".
##
## This file holds only what the game knows ABOUT connectors -- what to call
## them, and the few that also fit another's socket. It is not a list of the
## names allowed: any name is a connector.
class_name Connectors
extends RefCounted

## The phono plug, and what a socket or plug is when its scene names nothing.
const PHONO := "composite_plug"

## What to call the thing a player is holding, when telling them where it goes.
## A connector with no row here is "a plug", which is honest if unhelpful.
const LABELS := {
	"composite_plug": "a phono plug",
	# The Commodore 64's units on a lead (ExpansionDefs.MOUNT_LEAD): the Datasette's
	# plug onto the cassette port's 12-way edge, the 1541's into the serial port.
	"cbm_cassette": "a Commodore cassette (12-way edge) plug",
	"zx_ear": "a cassette recorder's 3.5 mm EAR plug",
	"cbm_serial": "a 6-pin DIN serial plug",
	"apple2_disk_1": "a Disk II ribbon (drive 1)",
	"apple2_disk_2": "a Disk II ribbon (drive 2)",
	# The Disk System RAM Adapter's cord, into the drive's RAM socket (a cord between two
	# units: ExpansionCatalog `lead_to` / `lead_socket`).
	"fds_ram": "a Disk System RAM Adapter plug",
	# The FM Sound Unit's flat cable, into the Master System's expansion socket (its
	# 50-way card edge; ExpansionDefs.MOUNT_LEAD).
	"sms_expansion": "the FM Sound Unit's flat cable plug (50-way card edge)",
	# The Commodore 64's own (mods: xenu.c64): its power supply's 7-pin DIN (the VIC-20
	# CR's too: the id stays the 64's, saves and mods name it) and its 8-pin AUDIO/VIDEO
	# DIN; the VIC-20's 5-pin (180 degrees) VIDEO DIN (mods: xenu.vic20).
	"c64_power_plug": "a Commodore power plug (7-pin DIN)",
	"c64_av_plug": "a Commodore 64 A/V plug (8-pin DIN)",
	"vic20_av_plug": "a VIC-20 A/V plug (5-pin DIN)",
	# The Commodore 128's own (mods: xenu.c128): its supply's square 5-pin DIN, its 8-pin
	# VIDEO DIN (the 64's plug in a socket of its own) and its RGBI DE-9.
	"c128_power_plug": "a Commodore 128 power plug (square 5-pin DIN)",
	"c128_av_plug": "a Commodore 128 video plug (8-pin DIN)",
	"c128_rgbi_plug": "an RGBI plug (DE-9)",
	# The Amiga's own (mods: xenu.amiga500, xenu.amiga1000): the Amiga 500 supply's square
	# 5-pin DIN (the C128's connector, another pinout: a C128 supply must never power an
	# Amiga, so it is a connector of its own), the 1010 drive's DB-23 into DISK DRIVE (and
	# into the 1010's own pass-through), and the Amiga 1000 keyboard's 4P4C modular plug.
	"amiga500_power_plug": "an Amiga 500 power plug (square 5-pin DIN)",
	"amiga_disk_plug": "an Amiga disk drive plug (DB-23)",
	# Atari's own: the 800XL's and the 520ST's supplies (two 7-pin DINs of different pinouts),
	# the SF354's 5-pin; the 8-bits' serial bus (SIO), the ST's drive and its monitors.
	"atari800xl_power_plug": "an Atari 800XL power plug (7-pin DIN)",
	"atari520st_power_plug": "an Atari 520ST power plug (7-pin DIN)",
	"atari_sf354_power_plug": "an Atari ST disk drive power plug (5-pin DIN)",
	"atari_sio": "an Atari serial bus (SIO) plug",
	"atari_st_floppy": "an Atari ST disk drive plug (14-pin DIN)",
	"atari_st_monitor_plug": "an Atari ST monitor plug (13-pin DIN)",
	# The Amstrad CPC's MONITOR: its monitors' lead and the RGB SCART lead. The 5 V beside it is
	# a barrel_5_5x2_1.
	"amstrad_monitor_plug": "an Amstrad CPC monitor plug (6-pin DIN)",
	# The PC-9801's: its ANALOG RGB (the Famicom's expansion connector is a DA-15 too, another
	# pinout) and its keyboard's.
	"pc98_rgb_plug": "a PC-9801 analog RGB plug (DA-15)",
	"pc98_keyboard_plug": "a PC-9800 series keyboard plug (8-pin mini-DIN)",
	# The FM TOWNS': its ANALOG RGB, one more DA-15 of a pinout of its own, and its keyboard's.
	"fmtowns_rgb_plug": "an FM TOWNS analog RGB plug (DA-15)",
	"fmtowns_keyboard_plug": "an FM TOWNS keyboard plug (8-way round)",
	# The Sharp X68000's own: its picture's DA-15 (31, 24 and 15 kHz RGB), and the two mini-DINs of its
	# keyboard (7-pin) and its mouse (5-pin).
	"x68000_rgb_plug": "a Sharp X68000 analog RGB plug (DA-15)",
	"x68000_keyboard_plug": "a Sharp X68000 keyboard plug (7-pin mini-DIN)",
	"x68000_mouse_plug": "a Sharp X68000 mouse plug (5-pin mini-DIN)",
	"amstrad_ddi1_ribbon": "a DDI-1 disc drive ribbon plug (34-way)",
	"amiga1000_keyboard_plug": "an Amiga 1000 keyboard plug (4P4C)",
	# The MSX's own (the Sony HB-75P): its AUDIO/VIDEO and cassette DINs, and the HBD-50
	# drive's 34-way plug on its interface cartridge's cord.
	"msx_av_plug": "an MSX A/V plug (6-pin DIN)",
	"msx_tape": "an MSX cassette plug (8-pin DIN)",
	"sony_hbd_drive": "a Sony HBD-50 disk drive plug (34-way)",
	# The Supervision TV-Link: its connection cartridge's cable, into CONNECT SUPERVISION on the base.
	"supervision_tvlink": "a Supervision TV-Link plug (15-way)",
	# The Amiga's analog RGB to Commodore's monitors (2026-12-15): the computer end of
	# both cables (a female DB-23 on the RGB port, the A520's socket: one or the other),
	# the Amiga 1080's DE-9 RGB INPUT and the 1084's 6-pin DIN LIN. RGB. Each its own,
	# though the DB-23 is the disk drive's shell: another pinout, and the drive's lead
	# must never seat in RGB.
	"amiga_rgb_plug": "an Amiga RGB plug (DB-23)",
	# The bodies of the two Y/C adapters: what a hand holds, fitting no socket.
	"svideo_rca_adapter_body": "an S-Video to phono adapter",
	"rca_svideo_adapter_body": "a phono to S-Video adapter",
	"cbm1080_rgb_plug": "an Amiga 1080 RGB plug (DE-9)",
	"cbm1084_rgb_plug": "a 1084 RGB plug (6-pin DIN)",
	"coax_plug": "an F-type coax plug",
	"trs_plug": "a 3.5 mm stereo plug",
	"trs_2_5_plug": "a 2.5 mm headset plug",
	"toslink_plug": "an optical (TOSLINK) plug",
	"vga_plug": "a VGA plug",
	"hdmi_plug": "an HDMI plug",
	"svideo_plug": "an S-Video plug",
	"scart_plug": "a SCART plug",
	"jp21_plug": "an RGB21 (JP-21) plug",
	"dterminal_plug": "a D-Terminal plug",
	"dvi_d_plug": "a DVI-D plug",
	"dvi_i_plug": "a DVI-I plug",
	"dvi_a_plug": "a DVI-A plug",
	"displayport_plug": "a DisplayPort plug",
	"mini_displayport_plug": "a Mini DisplayPort plug",
	"hdmi_mini_plug": "a mini HDMI plug",
	"hdmi_micro_plug": "a micro HDMI plug",
	"iec_aerial_plug": "a Belling-Lee aerial plug",
	"twinlead_spade": "a pair of twin-lead spade lugs",
	"usb_b": "a USB-B plug",
	"jst_vl8": "a NAOMI power plug",
	"gd_50pin": "a GD-ROM cable plug",
	"n64_av_plug": "a Nintendo Multi Out plug",
	"wii_av_plug": "a Wii AV Multi Out plug",
	"dc_av_plug": "a Dreamcast AV OUT plug",
	"genesis_av_plug": "a Sega A/V OUT plug",
	# The ORIGINAL Genesis / Mega Drive's (Model 1) A/V OUT: a full-size 8-pin DIN, not
	# the Model 2's 9-pin mini-DIN. Its own Video Monitor Cable (MK-1605) and the 32X's
	# Conversion Cable (600-6412) are the plugs that fit it.
	"genesis1_av_plug": "a Sega Model 1 A/V OUT plug (8-pin DIN)",
	# The Neo Geo AES's and Neo Geo CD's A/V OUT: an 8-pin DIN wired as the Genesis
	# Model 1's; SNK's AV cable, yellow picture and white mono sound. neogeo_av_port.tscn
	# is the socket, neogeo_av_cable.tscn the lead.
	"neogeo_av_plug": "a Neo Geo A/V OUT plug (8-pin DIN)",
	"ps2_av_multi": "a PlayStation 2 AV MULTI plug",
	# NEC's A/V OUT on the PC Engine CoreGrafx, the SuperGrafx, the Super CD-ROM² and
	# the Duo: a 5-pin DIN (180 degrees) carrying composite video and left and right
	# audio (with +5 V and ground), which NEC's AV cable takes to a yellow, a white and a
	# red phono. pce_av_port.tscn is the socket, pce_av_cable.tscn the lead.
	"pce_av_plug": "a PC Engine AV plug (5-pin DIN)",
	"link_plug": "a Game Boy Color link plug",
	"agb_link_plug": "a Game Boy Advance link plug",
	"dmg_link_plug": "an original Game Boy link plug",
	"gg_link_plug": "a Gear-to-Gear cable plug",
	"ws_link_plug": "a WonderSwan communication cable plug",
	"comlynx_plug": "a ComLynx cable plug",
	"ngp_link_plug": "a Neo Geo Pocket link cable plug",
	# A TI calculator's I/O plug is a 2.5 mm one and the NC1020's a 3.5 mm one; each its own, for neither carries sound.
	"ti_link_plug": "a TI calculator link plug (2.5 mm)",
	"nc1020_link_plug": "an NC1020 link plug (3.5 mm)",
	"de9_serial_plug": "a computer's serial plug (DE-9)",
	"ti_graph_link_box": "a TI-GRAPH LINK's box",
	"vb_link_plug": "a Virtual Boy link cable plug",
	"psx_link_plug": "a PlayStation link cable plug",
	"saturn_link_plug": "a Saturn link cable plug",
	"jag_link_plug": "a JagLink cable plug",
	"ilink_plug": "an i.LINK cable plug",
	# DC IN, named after the plug's STANDARD (RetroXR-models common/powerkit.py BARREL,
	# the key a model's jack `takes` and its adapter's plug `barrel`), so anything that
	# takes the same barrel takes the same adapters, as on the hardware: the Game Boy's
	# and the Lynx's 3.5 x 1.35, the US Game Gear's, Genesis 2's and PSone's EIAJ-03.
	# Voltage and polarity are not modelled; fit is. BARRELS maps the models' keys.
	"barrel_3_5x1_35": "a 3.5 x 1.35 mm barrel plug",
	"barrel_5_5x2_1": "a 5.5 x 2.1 mm barrel plug",
	"barrel_5_5x2_5": "a 5.5 x 2.5 mm barrel plug",
	# The TurboDuo's DC IN 10V and its HES-ACA-05 (RetroXR-models nec/pc-engine/psu-duo).
	"barrel_6_3x3_0": "a 6.3 x 3.0 mm barrel plug",
	"eiaj_01": "a 2.35 x 0.7 mm (EIAJ-01) barrel plug",
	"eiaj_02": "a 4.0 x 1.7 mm (EIAJ-02) barrel plug",
	"eiaj_03": "a 4.75 x 1.7 mm (EIAJ-03) barrel plug",
	# Keyed plugs only their own adapter fits. The DS's DC IN takes the Game Boy
	# Advance SP's EXT.2 plug (ext2_plug).
	"dsi_dc_plug": "a Nintendo DSi or 3DS AC adapter plug",
	"snes_dc_plug": "a Super NES AC adapter plug",
	"gc_dc_plug": "a GameCube AC adapter plug",
	"wii_dc_plug": "a Wii AC adapter plug",
	"wiiu_dc_plug": "a Wii U AC adapter plug",
	"xbox360_dc_plug": "an Xbox 360 AC adapter plug",
	"wiiu_gamepad_dc_plug": "a Wii U GamePad AC adapter plug",
	"atari7800_dc_plug": "an Atari 7800 AC adapter plug",
	# The Atari 2600's CO10472: a 3.5 mm mono phone plug into POWER ADAPTER (atari/2600/psu).
	"ts_3_5_plug": "a 3.5 mm mono phone plug",
	"colecovision_dc_plug": "a ColecoVision power supply plug",
	# The Neo Geo CD's POWCD-J: a keyed nose with three socket tubes, two over one (snk/neo-geo/cd/psu).
	"neogeocd_dc_plug": "a Neo Geo CD AC adapter plug",
	# The Amiga CD32's adapter: a 4-pin 216-degree DIN (commodore/cd32/psu); the 1541-II drives' too.
	"amiga_din4_dc_plug": "an Amiga 4-pin DIN power plug",
	# The PS Vita PCH-1000's multi-use connector: the PCH-ZUC1 cable's plug, its shell 13.3 x 3.6 (sony/vita/common).
	"psvita_multi_plug": "a PS Vita multi-use connector plug",
	# The Channel F's: its transformer's cord runs into a grommet in the back, no plug.
	"channelf_cord": "a Channel F power cord",
	"n64_psu_dock": "a Nintendo 64 power supply",
	# The Satellaview's BS IN: the pin plug of the AV selector's lead (SHVC-030).
	"satellaview_bs": "a Satellaview BS lead plug",
	"jamma_plug": "a JAMMA harness plug",
	"gamecube_controller": "a GameCube controller plug",
	"playstation_controller": "a PlayStation controller plug",
	"de9_controller": "a DE-9 joystick plug",
	# A DE-9 by its shape, its wiring its own: no Atari or Sega pad works in it.
	"supracan_controller": "a Super A'Can controller plug",
	"loopy_controller": "a Loopy controller plug",
	"vflash_controller": "a V.Flash controller plug",
	"vectrex_controller": "a Vectrex controller plug",
	"apple2_controller": "an Apple II game port plug",
	"wii_extension": "a Wii Remote extension plug",
	"usb_a": "a USB-A plug",
	"usb_micro_b": "a USB Micro-B plug",
	"usb_mini_b": "a USB Mini-B plug",
	"usb_c": "a USB-C plug",
	"wii_sensorbar_plug": "a sensor bar plug",
	"nema_5_15_plug": "a grounded US wall plug",
	"nema_1_15_plug": "a two-prong US wall plug",
	"nema_1_15_polarized_plug": "a polarized two-prong US wall plug",
	"iec_c13_plug": "an IEC C13 appliance connector",
	"iec_c7_plug": "an IEC C7 figure-eight connector",
	"iec_c17_plug": "an IEC C17 appliance connector",
	"iec_c7_polarized_plug": "a polarized IEC C7 connector",
	"cee_7_7_plug": "a Schuko plug",
	"cee_7_16_plug": "a Europlug",
	"bs_1363_plug": "a UK three-pin plug",
	"as_3112_plug": "an Australian three-pin plug",
	"as_3112_2pin_plug": "an Australian two-pin plug",
	"sev_1011_plug": "a Swiss three-pin plug",
	"cei_23_50_plug": "an Italian three-pin plug",
	"ds_k_plug": "a Danish three-pin plug",
	"sans_164_2_plug": "a South African three-pin plug",
	"nbr_14136_plug": "a Brazilian three-pin plug",
	"bs_546_plug": "a 15 A round-pin plug",
	"is_1293_plug": "an Indian 6 A plug",
	"si_32_plug": "an Israeli three-pin plug",
}

## RetroXR-models' barrel standards (common/powerkit.py BARREL) as connectors: what a
## model's jack `takes` and a plug's `barrel` say, so a mod's row can name a jack in
## the models' own words (`"power": {"takes": "EIAJ-03"}`, PowerProfiles.plug_of).
## A keyed plug (snes_dc_plug, gc_dc_plug, ...) is named by its connector as it is.
const BARRELS := {
	"3.5x1.35": "barrel_3_5x1_35",
	"5.5x2.1": "barrel_5_5x2_1",
	"5.5x2.5": "barrel_5_5x2_5",
	"6.3x3.0": "barrel_6_3x3_0",
	"EIAJ-01": "eiaj_01",
	"EIAJ-02": "eiaj_02",
	"EIAJ-03": "eiaj_03",
}


## The connector for what a model's jack takes: a BARRELS key, or a connector name.
static func of_takes(takes: String) -> String:
	return str(BARRELS.get(takes, takes))


## A plug that also goes into another connector's socket, as on the hardware. Said
## once, here, by the plug joining that socket's group too -- a snap zone filters
## on ONE group, and the seating gate, the held preview, the aim highlight and the
## missed-socket report all ask the same is_in_group.
##
## A NEMA 5-15R is a 1-15R with a ground hole added under it: the two blade slots
## sit in the same places, at the same widths, so both two-prong plugs drop
## straight into a modern outlet and simply leave the ground hole empty. That is
## how the lamp, the clock radio and every wall wart in the room are really
## powered. Stated one way round on purpose: a 5-15P's ground pin has nowhere to
## go in a two-slot outlet, so a grounded plug still has to find a grounded
## socket, and a C7 is not a mains blade at all.
##
## The Game Boy link connector is the same rule again. The Advance kept the
## Pocket and Color socket and added a key to its own lead's plug, so a Color's
## small plug goes into a Game Boy Advance (and plays in Game Boy mode) while the
## Advance's lead, its tab with nowhere to go, does not enter a Color, a Pocket
## or the Printer.
##
## The world's wall outlets (MainsRegions) are the same rule at length. A socket
## whose name is not a plug's ("cee_7_3_socket") takes more than one family, and
## every plug it takes is listed here. Each row is what the pins and the face
## physically allow, and DevTools/gen/mains_specs.gd holds the numbers: the mains
## region suite seats every plug in every socket by them and fails if this table
## says otherwise. So a Europlug goes into nearly anything with round 19 mm
## holes, a Schuko into a French socket because it has the socket for the earth
## pin, a Brazilian plug into a South African socket but not the reverse, and a
## polarized US plug into a Japanese outlet (now polarized itself) but not into
## a Chinese one, whose slots are both narrow. Every wall plug goes into the
## travel adapter's universal socket, which is what it is for.
const ALSO_FITS := {
	# A DVI-I socket takes every DVI plug: a DVI-D plug lacks only the analog pins it
	# has holes for, a DVI-A plug only the digital ones. A DVI-D socket takes a DVI-D
	# plug alone (the analog pins and the cross blade of the others hit its face).
	"dvi_d_plug": ["dvi_i_plug"],
	"dvi_a_plug": ["dvi_i_plug"],
	"nema_5_15_plug": ["universal_socket"],
	"nema_1_15_plug": ["nema_5_15_plug", "jis_c8303_socket", "gb_1002_2pin_socket",
		"universal_socket"],
	"nema_1_15_polarized_plug": ["nema_5_15_plug", "jis_c8303_socket", "universal_socket"],
	"cee_7_7_plug": ["cee_7_3_socket", "cee_7_5_socket", "ds_k_socket", "is_1293_socket",
		"si_32_socket", "universal_socket"],
	"cee_7_16_plug": ["cee_7_3_socket", "cee_7_5_socket", "sev_1011_socket",
		"cei_23_50_socket", "ds_k_socket", "sans_164_2_socket", "nbr_14136_socket",
		"is_1293_socket", "si_32_socket", "universal_socket"],
	"bs_1363_plug": ["universal_socket"],
	"as_3112_plug": ["as_3112_socket", "universal_socket"],
	"as_3112_2pin_plug": ["as_3112_socket", "universal_socket"],
	"sev_1011_plug": ["sev_1011_socket", "universal_socket"],
	"cei_23_50_plug": ["cei_23_50_socket", "universal_socket"],
	"ds_k_plug": ["ds_k_socket", "universal_socket"],
	"sans_164_2_plug": ["sans_164_2_socket", "universal_socket"],
	"nbr_14136_plug": ["nbr_14136_socket", "sans_164_2_socket", "universal_socket"],
	"bs_546_plug": ["universal_socket"],
	"is_1293_plug": ["is_1293_socket", "universal_socket"],
	"si_32_plug": ["si_32_socket", "universal_socket"],
	"link_plug": ["agb_link_plug"],
	# A plain figure-eight's two round lobes go into a polarized inlet too (its
	# squared lobe has room for a round one); a polarized plug's squared lobe does
	# not go into a plain inlet.
	"iec_c7_plug": ["iec_c7_polarized_plug"],
	# A C17 is a C13 with no earth contact: a C18 inlet (the C14's outline, no earth
	# pin) takes a C13 kettle lead too. A C17 into a C14 would leave its earth pin
	# unmet, so that way round is not allowed.
	"iec_c13_plug": ["iec_c17_plug"],
	# The Neo Geo's 8-pin DIN A/V OUT and the Genesis Model 1's share a pinout, and a
	# composite lead fills only the five lower pins, which both wire alike: SNK's and
	# Sega's composite leads go into either.
	"neogeo_av_plug": ["genesis1_av_plug"],
	"genesis1_av_plug": ["neogeo_av_plug"],
	# A 2.5 mm hole slides over a 2.1 mm pin, loosely; a 2.1 mm hole does not go
	# over a 2.5 mm pin.
	"barrel_5_5x2_5": ["barrel_5_5x2_1"],
}

## The controller port each console has, by systemid: what a pad's plug has to be
## to go in. A console not listed has a port of its own, "<systemid>_controller",
## and so does a pad that names its systemid and nothing else, so a NES pad fits a
## NES and nothing else. Physical fit, as on the hardware: a plug that cannot
## enter the socket does not belong however well its buttons would map, and one
## that can is not refused for having come in another box.
const CONTROLLER_PORTS := {
	# Sony kept the port from the PlayStation to the PlayStation 2: a DualShock 2
	# works in a PlayStation, and a PlayStation pad in a PlayStation 2.
	"psx": "playstation_controller",
	"ps2": "playstation_controller",
	# The Wii carries four GameCube ports under its flap.
	"gc": "gamecube_controller",
	"wii": "gamecube_controller",
	# Atari's DE-9 joystick port. Sega kept it on the Master System and the
	# Genesis, and a pad or stick from any of the three works in the others for
	# the buttons they share. Not the 7800: its two-button joysticks wire the same
	# shell differently, so it keeps a port of its own.
	"atari2600": "de9_controller",
	"mastersystem": "de9_controller",
	"genesis": "de9_controller",
	# The Commodore 64 took the Atari joystick port as it was: an Atari stick or paddle
	# works in it, a Sega pad for the stick and its first button, and the 64's own
	# joysticks in an Atari.
	"c64": "de9_controller",
	# The VIC-20's one CONTROL PORT is the same Atari port (the 64 took it from the VIC).
	"vic20": "de9_controller",
	# The 128's two CONTROL PORTs are the 64's.
	"commodore_c128": "de9_controller",
	# The Amiga's two DE-9 ports, the mouse in port 1 and a joystick in port 2: an Atari
	# joystick works in either, as it did on the real machine.
	"amiga": "de9_controller",
	# The Interface 2's two on the ZX Spectrum are Atari's port too.
	"zxspectrum": "de9_controller",
	# And the port's own maker's computers: the 800XL's two, the ST's mouse and joystick ports.
	"atari800": "de9_controller",
	"atarist": "de9_controller",
	# The MSX's two are its shape as well: a one-button Atari stick works as trigger A.
	"msx": "de9_controller",
	# The Amstrad CPC's one JOYSTICK, which a second stick reaches through the first (AmsoftJy2).
	"amstradcpc": "de9_controller",
	# The GameTank's two take a Genesis pad as they are.
	"gametank": "de9_controller",
	# The Uzebox was built round the Super NES's pad and wears its socket.
	"uzebox": "snes_controller",
	# The X68000's JOYSTICK 1 and 2.
	"x68000": "de9_controller",
}

## The connectors every room has a socket for, on the television, the wall and
## the monitor. A lead's end that is one of these says nothing about which
## console it is for, so the spawn card never offers a lead for one: the
## Composite Cable is the game's own answer to a phono jack.
const ROOM := ["composite_plug", "coax_plug", "trs_plug", "vga_plug", "hdmi_plug", "svideo_plug", "scart_plug", "jp21_plug",
	"dterminal_plug", "dvi_d_plug", "dvi_i_plug", "dvi_a_plug", "displayport_plug",
	"mini_displayport_plug", "hdmi_mini_plug", "hdmi_micro_plug", "iec_aerial_plug", "twinlead_spade", "nema_5_15_plug",
	"nema_1_15_plug", "nema_1_15_polarized_plug", "iec_c13_plug", "iec_c7_plug",
	"iec_c7_polarized_plug", "iec_c17_plug", "cee_7_7_plug", "cee_7_16_plug", "bs_1363_plug",
	"as_3112_plug", "as_3112_2pin_plug", "sev_1011_plug", "cei_23_50_plug", "ds_k_plug",
	"sans_164_2_plug", "nbr_14136_plug", "bs_546_plug", "is_1293_plug", "si_32_plug"]

## The leads the game ships for a console's own socket, offered on the card of a
## console that has one when no installed mod brings a lead for it. Game content,
## not a list of the sockets allowed. `spawn` is the lead's spawn token, `label`
## its row.
const GAME_LEADS := {
	# A plain lead for a socket of a console the game itself has no model of, so
	# a PlayStation 2 mod installed without its lead mod can still reach a set.
	"ps2_av_multi": {"spawn": "ps2_av_cable", "label": "Primitive AV Cable"},
	"n64_av_plug": {"spawn": "n64_av_cable", "label": "Stereo AV Cable"},
	# A Saturn mod names the Genesis Model 2's socket too: the Saturn's 10-pin A/V
	# OUT is a round mini-DIN of the same look, and the game has no lead of its own
	# for that socket.
	"genesis_av_plug": {"spawn": "genesis_av_cable", "label": "A/V Cable"},
	# The Model 1's own lead for a mod's Model 1 (the game has no model of it).
	"genesis1_av_plug": {"spawn": "genesis1_av_cable", "label": "Video Monitor Cable (Model 1)"},
	"neogeo_av_plug": {"spawn": "neogeo_av_cable", "label": "Neo Geo AV Cable"},
	"wii_av_plug": {"spawn": "wii_av_cable", "label": "AV Cable"},
	# NEC's AV cable, for a mod's SuperGrafx or CoreGrafx and the Super CD-ROM²'s AV OUT
	# (the game has no model of any of them).
	"pce_av_plug": {"spawn": "pce_av_cable", "label": "PC Engine AV Cable"},
	# Commodore's A/V leads (DIN to a yellow and a white phono), for the game's primitive
	# 64, 128 and VIC-20 and any mod's machine with the same socket, while no mod's lead fits.
	"c64_av_plug": {"spawn": "c64_av_cable", "label": "A/V Cable"},
	"c128_av_plug": {"spawn": "c128_av_cable", "label": "A/V Cable"},
	"vic20_av_plug": {"spawn": "vic20_av_cable", "label": "A/V Cable"},
	"dc_av_plug": {"spawn": "dc_av_cable", "label": "Stereo AV Cable"},
	# The 520ST has no television jack: a set takes it by SCART, its own monitors by their cable.
	"atari_st_monitor_plug": {"spawn": "atari_st_scart_cable", "label": "RGB SCART Cable"},
	# The CPC has none either: a set takes its picture by SCART (its sound is its own speaker's).
	"amstrad_monitor_plug": {"spawn": "amstrad_scart_cable", "label": "RGB SCART Cable"},
	# Nor the X68000: ANALOG RGB to a set's SCART, or its own monitor by its own lead.
	"x68000_rgb_plug": {"spawn": "x68000_scart_cable", "label": "RGB SCART Cable"},
	"msx_av_plug": {"spawn": "msx_av_cable", "label": "A/V Cable"},
	# The PC-9801 has neither composite nor SCART: a set takes its picture by VGA (its sound is its
	# own speaker's), its own monitor by the lead on its card.
	"pc98_rgb_plug": {"spawn": "pc98_vga_cable", "label": "Analog RGB to VGA Cable"},
	# Nor has the FM TOWNS.
	"fmtowns_rgb_plug": {"spawn": "fmtowns_vga_cable", "label": "Analog RGB to VGA Cable"},
	# A console's DIGITAL OUT (OPTICAL) to the amplifier's OPTICAL IN. Not ROOM: only
	# the amplifier has the socket, so a console naming it is offered the lead.
	"toslink_plug": {"spawn": "toslink_cable", "label": "Optical Audio Cable"},
}

## The game's better-picture leads for a console's own socket, offered BESIDE its
## GAME_LEADS lead rather than in place of it, and whatever mod lead fits: an S-Video
## or a component lead is a different cable, not a stand-in for a composite one. Off
## the same Multi Out, as Nintendo's and Sony's own were: S-Video for the Super NES,
## N64 and GameCube (SNS-009-style) and the PlayStation 2 (SCPH-10060), component for
## the Wii (RVL-011) and the PlayStation 2 (SCPH-10100), and the Wii's own S-Video lead
## (RVL-010, sold in Japan; Nintendo lists it, the component and the composite leads as
## working on the Wii U, which kept the socket). And an RGB SCART lead (Europe's
## best picture) off every Multi Out the game knows: Nintendo's, the Wii's, a PS2's, the
## Dreamcast's and the Genesis Model 2's (each console's own PAL RGB SCART lead).
## The two Y/C adapters (2026-12-16): an S-Video lead's mini-DIN to a luma and a chroma
## phono plug (a 1702's rear), and two phono jacks to a mini-DIN plug (a Commodore monitor
## cable into any set's S-VIDEO IN). Spawn tokens; the S-Video to phono one is offered on
## every card that offers an S-Video lead.
const PHONO_FROM_SVIDEO := "svideo_rca_adapter"
const SVIDEO_FROM_PHONO := "rca_svideo_adapter"

const BETTER_LEADS := {
	"n64_av_plug": [{"spawn": "n64_svideo_cable", "label": "S-Video Cable"},
		{"spawn": PHONO_FROM_SVIDEO, "label": "S-Video to Phono Adapter"},
		{"spawn": "n64_scart_cable", "label": "RGB SCART Cable"},
		{"spawn": "n64_jp21_cable", "label": "RGB21 Cable (Japan)"}],
	"wii_av_plug": [{"spawn": "wii_svideo_cable", "label": "S-Video Cable (RVL-010)"},
		{"spawn": PHONO_FROM_SVIDEO, "label": "S-Video to Phono Adapter"},
		{"spawn": "wii_component_cable", "label": "Component Cable"},
		{"spawn": "wii_scart_cable", "label": "RGB SCART Cable"},
		{"spawn": "wii_dterminal_cable", "label": "D-Terminal Cable (Japan)"}],
	"ps2_av_multi": [{"spawn": "ps2_svideo_cable", "label": "S-Video Cable"},
		{"spawn": PHONO_FROM_SVIDEO, "label": "S-Video to Phono Adapter"},
		{"spawn": "ps2_component_cable", "label": "Component Cable"},
		{"spawn": "ps2_scart_cable", "label": "RGB SCART Cable"},
		{"spawn": "ps2_jp21_cable", "label": "RGB21 Cable (Japan)"},
		{"spawn": "ps2_dterminal_cable", "label": "D-Terminal Cable (Japan)"}],
	"dc_av_plug": [{"spawn": "dc_scart_cable", "label": "RGB SCART Cable"}],
	# Commodore's monitor cable (2026-12-16): the 8-pin DIN's luma, chroma and audio on a
	# yellow, a red and a white phono, for a 1701 / 1702's rear LUMA, CHROMA and AUDIO; and
	# the adapter that takes its yellow and red into any set's S-VIDEO IN. The VIC-20's
	# 5-pin carries no chroma, so its card is offered neither.
	"c64_av_plug": [{"spawn": "c64_lca_cable", "label": "Monitor Cable (Luma/Chroma/Audio)"},
		{"spawn": SVIDEO_FROM_PHONO, "label": "Phono to S-Video Adapter"}],
	"c128_av_plug": [{"spawn": "c128_lca_cable", "label": "Monitor Cable (Luma/Chroma/Audio)"},
		{"spawn": SVIDEO_FROM_PHONO, "label": "Phono to S-Video Adapter"}],
	# The MSX's RGB is on a SCART socket of its own beside VIDEO AUDIO.
	"msx_av_plug": [{"spawn": "scart_cable", "label": "SCART Cable (RGB)"}],
	"genesis_av_plug": [{"spawn": "genesis_scart_cable", "label": "RGB SCART Cable"},
		{"spawn": "genesis_jp21_cable", "label": "RGB21 Cable (Japan)"}],
}


## A USB-A socket and plug, the standard's own: the PlayStation 2's two on its
## front take a GunCon 2.
const USB_A := "usb_a"

## The Famicom's 15-pin expansion connector (a DA-15), on its front: the plug of
## everything that went into that port, and the sockets of the 4 Players Adaptor,
## which take the same expansion-port pads.
const FAMICOM_EXPANSION := "famicom_expansion"

## The accessory connector each console has, by systemid, and the libretro port its
## device is announced on: fceumm and Mesen both read the Famicom's expansion port
## as their fifth (port 4), listing the four-player adapter there.
const ACCESSORY_PORTS := {
	"famicom": {"connector": FAMICOM_EXPANSION, "port": 4},
	# The X68000's MOUSE. "silent": the core is told of no device, since port 0 is JOYSTICK 1's and
	# px68k reads the mouse there beside it whatever the port is said to hold.
	"x68000": {"connector": "x68000_mouse_plug", "port": 0, "silent": true},
}

## The USB-A sockets each console has, by systemid. A plug in USB socket k is the
## device on the core's port k, which the core plugs into its own USB port k and
## keeps the pad on that port besides (SystemPorts.announce_port).
const USB_PORTS := {"ps2": 2, "wii": 2, "wiiu": 4}

## The consoles whose USB sockets seat a plug and tell the core of no device: the Wii's
## two on its back and the Wii U's two on its back and two behind its front flap. Their
## libretro ports are the remotes' and the GamePad's, which a USB device must not take.
const USB_PASSIVE := ["wii", "wiiu"]

## A Wii Remote's expansion port: the Nunchuk, the MotionPlus, and any extension
## a mod brings.
const WII_EXTENSION := "wii_extension"

## The characters a connector name is made of. Lower case, because a group is
## compared byte for byte and "PS2_av_multi" would fit nothing; the rest are what
## a mod id ("xenu.ps2") and its namespace separator need.
const NAME_CHARS := "abcdefghijklmnopqrstuvwxyz0123456789_.:-"


static func label_of(connector: String) -> String:
	return str(LABELS.get(connector, "a plug"))


## Every group a plug of `connector` joins: its own, and any it also fits.
static func groups_of(connector: String) -> PackedStringArray:
	var out := PackedStringArray([connector])
	for other: Variant in ALSO_FITS.get(connector, []):
		out.append(str(other))
	return out


## Whether `connector` is spelled as a connector can be.
## Returns "" when ok, else the reason.
static func problem(connector: String) -> String:
	if connector.is_empty():
		return "the connector name is empty"
	for c: String in connector:
		if not NAME_CHARS.contains(c):
			return "'%s' is not a connector name: use lower-case letters, digits and _ . : -" % connector
	return ""


## What a console's controller ports take, from its systemid; "" for none.
static func controller_port_of(systemid: String) -> String:
	if systemid.is_empty():
		return ""
	return str(CONTROLLER_PORTS.get(systemid, systemid + "_controller"))


## The connector `obj` presents to a socket: the `connector` it says it is, else
## what its `systemid` makes it (a pad's: see CONTROLLER_PORTS), else "". A
## controller port takes "" whatever it is, for the game's own generic props --
## the stand-in pad, the keyboard, the mouse, the multitap, the light gun -- which
## stand in for hardware nobody modelled and must work on every console.
static func of(obj: Object) -> String:
	if obj == null:
		return ""
	if "connector" in obj and not str(obj.get("connector")).is_empty():
		return str(obj.get("connector"))
	if "systemid" in obj:
		return controller_port_of(str(obj.get("systemid")))
	return ""


static func is_room(connector: String) -> bool:
	return ROOM.has(connector)


## The game's own lead for `connector` as {spawn, label}, or {} when it ships none.
static func game_lead(connector: String) -> Dictionary:
	return (GAME_LEADS.get(connector, {}) as Dictionary).duplicate()


## The S-Video and component leads for `connector` (BETTER_LEADS), as [{spawn, label}].
static func better_leads(connector: String) -> Array:
	return (BETTER_LEADS.get(connector, []) as Array).duplicate(true)
