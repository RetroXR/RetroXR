## BiosBoot — which machines can show their own BIOS, and what it takes.
##
## Two separate things live here because a player thinks of them as one:
##
##   * `empty_media` — the machine switched on with NOTHING in it lands in the
##     console's own BIOS. A PlayStation with no disc shows "Please insert
##     PlayStation CD-ROM" and its CD player / memory card menu.
##   * `splash` — a game IS loaded, and the machine plays the real boot ROM
##     first instead of skipping straight to it. The GameCube IPL animation.
##
## Both are gated on `boot_rom`, which is the answer to "is the BIOS actually
## there?". It is an ANY-OF group, and that is the thing the .info's own
## `firmwareN_opt` flag cannot express: pcsx_rearmed lists four PS1 BIOSes all
## marked optional because you need exactly one of them, and neocd lists twelve
## for the same reason. Reading `optional` there would conclude a machine with
## no BIOS at all is fully provisioned.
##
## PROVENANCE. Every row was measured by Tools/bios_boot_probe, run one core
## per process by Tools/bios_boot_survey.sh. Nothing here is
## inferred from the .info files, and in particular nothing is inferred from
## `supports_no_game`: all sixteen candidates declare it false, including
## pcsx_rearmed, whose BIOS this feature demonstrably reaches.
##
## What the survey ruled OUT, so nobody re-derives these rows from the tables in
## the original request:
##
##   * Few cores start with no content at all. Sixteen were tried both ways the
##     libretro API allows (a null retro_game_info and a zeroed one) and six
##     crash the process outright: mgba and parallel_n64 dereference a null,
##     while mednafen_saturn, neocd, same_cdi and upstream dolphin die on a
##     zeroed one. flycast, pcsx2 and RetroXR's dolphin fork start on a null one
##     and draw their BIOS menus; the
##     installed pcee2 does not declare SET_SUPPORT_NO_GAME, so it is refused.
##     That is why the usual mechanism here is empty MEDIA -- a real file,
##     taking the ordinary content path -- and not an empty path.
##   * Only pcsx_rearmed accepts a zero-byte image. flycast (gdi/cdi/chd),
##     mednafen_saturn, mednafen_pce and neocd all refuse one. mednafen_saturn
##     takes a cue sheet over one silent audio track (`empty_media_track`),
##     which lands in the Saturn's CD player; a blank data track is "Disc
##     unsuitable for this system".
##   * mgba, flycast, mednafen_pce and pcsx_rearmed already ship with their
##     boot-ROM options set the way this feature wants them. mgba's and
##     pcsx_rearmed's measured keys carry a `splash` anyway: these values are
##     PINNED every launch rather than seeded once, and a pin's job is to beat a
##     saved value, which a shipped default cannot do -- a run that left
##     mgba_skip_bios "ON" behind is the case, and the survey itself produced
##     one. flycast and mednafen_pce have no `splash` because the survey never
##     recorded their key names, and a key a core does not declare is rejected
##     rather than applied.
##   * The N64 has no BIOS. Both N64 cores' only firmware entry is the 64DD IPL,
##     and the N64's own boot animation lives in each cartridge's IPL3. The real
##     machine here is nintendo_64dd, which does boot to the 64DD menu.
##
## Keyed on "<core>/<systemid>", never on core alone. mgba wants gba_bios.bin on
## a GBA and the Game Boy boot ROMs on a Game Boy; dolphin wants an IPL on a
## GameCube and a NAND on a Wii; and the filenames differ between cores serving
## one machine too (sameboy's dmg_boot.bin against gambatte's gb_bios.bin).
class_name BiosBoot


const _ROWS := {
	# ── Nintendo ─────────────────────────────────────────────────────────────
	# The one machine here that boots with NOTHING in it rather than with an
	# empty image, and the only reason it can is that this fork's mgba was taught
	# to. Upstream's retro_load_game dereferences the game info without checking
	# it, so the core could not even be asked; it declares SET_SUPPORT_NO_GAME
	# now and creates a Game Boy Advance directly when there is no content.
	#
	# It is worth having beyond the BIOS animation. A GBA with no cartridge is
	# what sits on the end of a GameCube lead in Four Swords Adventures and what
	# receives a program in single-cartridge play: the BIOS draws its screen and
	# then listens on the link port, which is the whole of how both work.
	#
	"mgba/gba": {
		"boot_rom": ["gba_bios.bin"],
		"empty_media": "",
		"no_content": true,
		"empty_options": {"mgba_use_bios": "ON", "mgba_skip_bios": "OFF"},
		"splash": {"mgba_use_bios": "ON", "mgba_skip_bios": "OFF"},
		"why": "Boots its own BIOS with no cartridge, and then listens on the link port",
	},
	# The DS's home screen is the FIRMWARE's menu, not the BIOS's: firmware.bin
	# carries it, and the two BIOSes are what run it, so all three must be there
	# (`also_needs` is all-of where `boot_rom` is any-of). With a cartridge in,
	# booting through the firmware rather than straight into the card is what
	# puts the menu up with the card -- and a GBA cartridge in Slot-2 -- listed
	# on it, as the hardware does; the player taps the card to start it.
	#
	# The DSi is the same DS machine with the core's console mode switched to
	# DSi, which is the player's choice and so is never pinned here. It needs
	# the dsi_* files as well and lands in the DSi Menu, which lists the card
	# beside System Settings.
	#
	# MEASURED 2026-09-21 with DevTools/cores/ds_boot_probe, one core per process,
	# a real DS firmware and BIOS pair and a DSi NAND:
	#   melondsds  no content  -> DS home screen, "There is no DS Card inserted"
	#                             and "no Game Pak"; console mode dsi -> the DSi
	#                             health screen, a touch -> the DSi Menu. With
	#                             Super Mario 64 DS in -> listed on both menus;
	#                             with a GBA cartridge in Slot-2 as well -> "Start
	#                             GBA game." on the DS menu.
	#   melonds    declares no SET_SUPPORT_NO_GAME, so it cannot be asked with
	#              nothing; a ZERO-BYTE .nds reaches the same empty menu, and
	#              console mode DSi the DSi Menu (touch mode must be Touch, which
	#              the DS model pins). Card listed on both.
	#   desmume    no no-content support and refuses the empty image, so an empty
	#              DS stays "no game inserted"; with a card and the external
	#              BIOS/firmware on, the DS menu with the card listed. No DSi mode.
	#
	# The BIOS lookup in melondsds tries system/melondsds/melonDS DS/ first and
	# logs a failure there before finding the files one level up -- that line is
	# noise, not the cause of anything.
	#
	# melondsds lists the firmware files it FOUND as the values of its path
	# options and saves the choice -- so a core first run before the firmware was
	# installed has "/notfound" saved, keeps it for ever, and draws "Oh no!
	# melonDS DS couldn't start... /notfound" once the files are there (measured
	# on a real data root). The paths are pinned to the standard names for that
	# reason; the row is gated on those files, so the DS pin cannot dangle.
	"melondsds/nds": {
		"boot_rom": ["firmware.bin"],
		"also_needs": ["bios7.bin", "bios9.bin"],
		"empty_media": "",
		"no_content": true,
		"empty_options": {"melonds_boot_mode": "native", "melonds_sysfile_mode": "native",
			"melonds_firmware_nds_path": "firmware.bin",
			"melonds_firmware_dsi_path": "dsi_firmware.bin"},
		"splash": {"melonds_boot_mode": "native", "melonds_sysfile_mode": "native",
			"melonds_firmware_nds_path": "firmware.bin",
			"melonds_firmware_dsi_path": "dsi_firmware.bin"},
		# The built-in firmware's Wi-Fi profile ("melonAP"), written by a run
		# with NO firmware installed. Left there, the core merges it into the
		# real firmware and the menu dies at once -- ARM9 "PC in non executable
		# region 00800204", a white screen. Measured with a control leg: the
		# same pristine firmware.bin boots without it and crashes with it. The
		# core does not write it again once real firmware is in use.
		"retire_files": ["melonDS DS/wfcsettings.bin"],
		"why": "Boots to the DS home screen (or the DSi Menu), listing whatever cartridges are in",
	},
	"melonds/nds": {
		"boot_rom": ["firmware.bin"],
		"also_needs": ["bios7.bin", "bios9.bin"],
		"empty_media": "nds",
		"empty_options": {"melonds_boot_directly": "disabled"},
		"splash": {"melonds_boot_directly": "disabled"},
		"why": "Boots to the DS home screen (or the DSi Menu); an empty card slot takes a blank card image",
	},
	"desmume/nds": {
		"boot_rom": ["firmware.bin"],
		"also_needs": ["bios7.bin", "bios9.bin"],
		"empty_media": "",
		"splash": {"desmume_use_external_bios": "enabled", "desmume_boot_into_bios": "enabled"},
		"why": "Boots a DS card through the home screen; DeSmuME cannot start with the slot empty",
	},
	# ── Sony ─────────────────────────────────────────────────────────────────
	# The one machine that reaches a full BIOS UI. Verified visually: an empty
	# .cue gives the real "Please insert PlayStation CD-ROM" screen, from which
	# the CD player and memory card manager are reachable. Its four BIOSes are
	# regional and any one will do.
	"pcsx_rearmed/psx": {
		"boot_rom": ["scph5501.bin", "scph5500.bin", "scph5502.bin", "psxonpsp660.bin"],
		"empty_media": "cue",
		"empty_options": {"pcsx_rearmed_show_bios_bootlogo": "enabled",
			"pcsx_rearmed_bios": "auto"},
		"splash": {"pcsx_rearmed_show_bios_bootlogo": "enabled",
			"pcsx_rearmed_bios": "auto"},
		"why": "An empty disc gives the PS1 BIOS; measured, and the only machine where this works",
	},
	# Two PS2 cores, and they do NOT share the option key -- pcee2 says
	# pcsx2_fast_boot where LRPS2 says pcsx2_fastboot. Measured; the natural
	# guess is the wrong way round.
	"pcee2/ps2": {
		"boot_rom": ["pcsx2/bios"],
		"empty_media": "",
		"splash": {"pcsx2_fast_boot": "disabled"},
		"why": "Fast Boot skips the PS2 boot animation and browser",
	},
	"pcsx2/ps2": {
		"boot_rom": ["pcsx2/bios"],
		"empty_media": "",
		"no_content": true,
		"empty_options": {"pcsx2_fastboot": "disabled"},
		"splash": {"pcsx2_fastboot": "disabled"},
		"why": "Same switch as pcee2 under a different key",
	},

	# ── Nintendo ─────────────────────────────────────────────────────────────
	# One core, one dolphin.opt, two machines. Which console it is comes from
	# `dolphin_console`, pinned on every boot by ForcedCoreOptions.dolphin_console;
	# it is repeated in empty_options so a netplay boot spec names it too.
	"dolphin/gc": {
		"boot_rom": [
			"dolphin-emu/Sys/GC/USA/IPL.bin",
			"dolphin-emu/Sys/GC/EUR/IPL.bin",
			"dolphin-emu/Sys/GC/JAP/IPL.bin",
		],
		"empty_media": "",
		"no_content": true,
		"empty_options": {"dolphin_console": "gamecube"},
		"splash": {"dolphin_skip_gc_bios": "disabled"},
		"why": "Plays the GameCube IPL animation before the disc",
	},
	# The Wii's "BIOS" is the System Menu installed in the NAND, which the .info
	# cannot declare: it lives in the SAVE dir, and "present" means the menu AND
	# its IOS, so the row asks WiiSystemMenu.is_installed() (`wii_menu`) instead
	# of naming a `boot_rom`. Installed from the BIOS / Extras tab, by the core
	# itself. With no menu the fork refuses the load rather than falling back to
	# the GameCube IPL, so the gate matters.
	#
	# With a disc in, the splash boots the menu with the disc in the drive and
	# the player starts it from the Disc Channel, as on a real Wii. The fork
	# honours that option only when dolphin_console is "wii", so a GameCube
	# reading the same .opt still boots its disc. A menu of another region does
	# not list the disc (the core logs it and the Disc Channel stays empty).
	"dolphin/wii": {
		"wii_menu": true,
		"empty_media": "",
		"no_content": true,
		"empty_options": {"dolphin_console": "wii"},
		"splash": {"dolphin_disc_based_games_boot_to_wii_menu": "enabled"},
		"why": "Boots the Wii System Menu, and a disc through its Disc Channel",
	},
	# The 64DD, not the N64. parallel_n64 is the nintendo_64dd core and this is
	# a genuine boot-to-menu; pointing it at a plain N64 would boot every
	# cartridge through a disk drive that is not there.
	"parallel_n64/n64dd": {
		"boot_rom": ["64DD_IPL.bin"],
		"empty_media": "",
		"splash": {"parallel-n64-boot-device": "64DD IPL"},
		"why": "Boots the 64DD IPL menu rather than straight into the disk",
	},

	# ── A calculator and a dictionary ───────────────────────────────────────
	# Both are their own software: with nothing in it a TI-83 is a calculator, and WQXEmu takes no game at all. From the
	# cores' sources and infos; both have since been run on them.
	"numero/ti_83": {
		"boot_rom": ["ti83se.rom", "ti83plus.rom", "ti83.rom"],
		"empty_media": "",
		"no_content": true,
		"why": "Switched on with no program it is the calculator",
	},
	"wqxemu/wenquxing": {
		"boot_rom": ["wqxemu/nc1020/obj_lu.bin"],
		"also_needs": ["wqxemu/nc1020/nc1020.fls"],
		"empty_media": "",
		"no_content": true,
		"why": "The dictionary starts its own software; it takes no game",
	},

	# ── Sega ─────────────────────────────────────────────────────────────────
	# One core, five machines, one option key -- but a different boot ROM each
	# time, which is exactly why these rows cannot be keyed on the core alone.
	"genesis_plus_gx/genesis": {
		"boot_rom": ["bios_MD.bin"],
		"empty_media": "",
		"splash": {"genesis_plus_gx_bios": "enabled"},
		"why": "Plays the Mega Drive TMSS startup screen",
	},
	"genesis_plus_gx/mastersystem": {
		"boot_rom": ["bios_U.sms", "bios_E.sms", "bios_J.sms"],
		"empty_media": "",
		"splash": {"genesis_plus_gx_bios": "enabled"},
		"why": "Plays the Master System boot ROM",
	},
	"genesis_plus_gx/gamegear": {
		"boot_rom": ["bios.gg"],
		"empty_media": "",
		"splash": {"genesis_plus_gx_bios": "enabled"},
		"why": "Plays the Game Gear boot ROM",
	},
	"genesis_plus_gx/segacd": {
		"boot_rom": ["bios_CD_U.bin", "bios_CD_E.bin", "bios_CD_J.bin"],
		"empty_media": "",
		"splash": {"genesis_plus_gx_bios": "enabled"},
		"why": "Plays the Sega CD boot ROM; the CD BIOS is required for the system anyway",
		# A Sega CD disc will not start without one: the core opens the BIOS for
		# the disc's region and refuses the game when it is not there.
		"media_needs_boot_rom": true,
	},
	"flycast/dreamcast": {
		"boot_rom": ["dc/dc_boot.bin"],
		"empty_media": "",
		"no_content": true,
		"empty_options": {"reicast_hle_bios": "disabled"},
		"why": "Boots the Dreamcast menu with no disc in it",
	},
	"mednafen_saturn/saturn": {
		"boot_rom": ["sega_101.bin", "mpr-17933.bin"],
		"empty_media": "cue",
		"empty_media_track": "audio",
		"why": "A silent audio CD gives the Saturn's CD player and memory manager",
	},

	# ── Nintendo Wii U ───────────────────────────────────────────────────────
	# Switched on with no disc a Wii U boots its Wii U Menu, which is software in
	# the system memory (mlc01), not a BIOS: present only when a player has laid
	# their console's dump into the Cemu core's mlc01, so the row asks
	# WiiUSystemMenu.is_installed() (`wiiu_menu`), as the Wii's asks for its NAND.
	# Both Wii U cores: parallel-gx2 (RetroXR's branch, the recommended one) and
	# the old Cemu fork, which boot the same men.rpx the same way.
	# `no_content`: there is no blank disc to hand a Wii U, and the fork, given
	# none, boots the installed menu's men.rpx (libretro_wiiu_menu_path) and
	# refuses the load without one.
	#
	# MEASURED 2026-11-22 (wiiu_boot_probe, the US 5.5.5 menu): 60 fps on both
	# screens, the EULA notice, a tap on the GamePad's Agree, then the home
	# screen -- the Mii plaza on the TV, the app grid on the GamePad.
	"parallel_gx2/wiiu": {
		"wiiu_menu": true,
		"empty_media": "",
		"no_content": true,
		"why": "Boots the Wii U Menu with no disc in the slot",
	},
	"cemu/wiiu": {
		"wiiu_menu": true,
		"empty_media": "",
		"no_content": true,
		"why": "Boots the Wii U Menu with no disc in the slot",
	},

	# ── Sony ─────────────────────────────────────────────────────────────────
	# The PSP's XMB, on PPSSPP 2.0 (2026-12-09) and later. `save_media`: the shell
	# is a file of the firmware installed in the core's own NAND, under
	# save/ppsspp/, and it is handed over as the CONTENT. The file NAME is the
	# switch: the core boots the XMB for any content called vshmain.prx. The core
	# has no installer, so the NAND comes from PPSSPP's own app.
	#
	# `save_media_needs`: a NAND holding only fonts has no version.txt, and neither
	# has an install that stopped early.
	#
	# MEASURED 2026-12-22 (bios_boot_probe, core v2.0-33, firmware 2.81): the
	# opening, then the interactive Game column at 60 fps. STARTING a game from it
	# needs RetroXR's PPSSPP branch: the stock core stays on the PSP logo
	# (bios-boot.md, "The PSP's XMB").
	"ppsspp/psp": {
		"save_media": "PSP/NAND/flash0/vsh/module/vshmain.prx",
		"save_media_needs": ["PSP/NAND/flash0/vsh/etc/version.txt"],
		"empty_media": "",
		"session_options": {"ppsspp_start_in_xmb": "disabled"},
		"why": "Boots the PSP's own XMB with no UMD in it",
	},

	# ── Microsoft ────────────────────────────────────────────────────────────
	# Switched on with an empty tray an Xbox boots its DASHBOARD, and the
	# dashboard is software on the HARD DISK rather than anything in the BIOS --
	# so what a player sees is whatever their disk carries. The stock xemu image
	# has a placeholder where a dashboard would be, and all it draws is one line:
	# "Please insert an Xbox disc...". That is the machine working rather than
	# failing, and it is also the whole of what this row buys until someone
	# supplies a disk with a real dashboard on it.
	#
	# `no_content`, not empty media: there is no blank disc to hand an Xbox, and
	# the core declares SET_SUPPORT_NO_GAME.
	#
	# TWO flash BIOSes, and either will do -- an any-of group exactly like the
	# PlayStation's regional set above, which is the thing the .info's own
	# `firmwareN_opt` cannot say. Both are Complex 4627 dumps and they are
	# different files (md5 21445c6f… and ec00e31e…); each was measured alone in
	# the system folder on 2026-09-20 and boots Halo to its menu. The core takes
	# more names than these, and any .bin of the right size, but a dump nobody
	# here has BOOTED does not go in this list: a retail 3944 stops at "Your Xbox
	# requires service" and a retail 5838 draws nothing.
	#
	# `media_needs_boot_rom`, because with both of them optional in the .info
	# nothing else would notice a console with no BIOS at all -- a disc would
	# start into the core's own error instead of a card naming what is missing.
	#
	# MEASURED 2026-09-20, the v1 release core, on the OpenGL renderer and the
	# Vulkan one alike: 452 lit pixels of 307,200, in a band at x 25..280,
	# y 25..31 -- and twice in one process, stopped and started again, which is
	# the power cycle a core that read a missing path as a medium named "" would
	# fail on. Both no-content conventions were tried and this core takes either.
	#
	# That measurement is also a warning about HOW it was taken. The first pass
	# sampled every eighth pixel and reported the frame as uniform black, because
	# a line of 8-pixel text is twelve rows high and a sparse grid steps between
	# the strokes. A whole day went on that false reading. xbox_boot_probe counts
	# every pixel now and prints the bounding box with it.
	"xemu/xbox": {
		"boot_rom": ["Complex_4627v1.03.bin", "Complex_4627.bin"],
		"empty_media": "",
		"no_content": true,
		"media_needs_boot_rom": true,
		"why": "Boots the console's own dashboard with no disc in the tray",
	},

	# ── Commodore ────────────────────────────────────────────────────────────
	# Switched on empty, a C64 or a VIC-20 lands in BASIC at READY., and with a
	# Datasette or a 1541 plugged in the player types LOAD. The KERNAL and BASIC
	# ROMs are built into VICE, so there is no file to require: `rom_in_core`
	# makes boot_rom_present true for the row. No empty_options: VICE has no
	# option between an empty start and BASIC (autostart acts only on content).
	#
	# MEASURED 2026-12-10 with DevTools/cores/commodore_basic_probe, one core per
	# process, through power_on with nothing in the machine: both cores take the
	# null game (disk control up, no images) and draw READY. -- the C64's "64K RAM
	# SYSTEM 38911 BASIC BYTES FREE", the VIC-20's "3583 BYTES FREE". With a 1541
	# and a Datasette on their leads, a disk put in afterwards answers LOAD"$",8 /
	# LIST and a tape answers LOAD with FOUND (VICE presses PLAY itself).
	"vice_x64sc/c64": {
		"rom_in_core": true,
		"empty_media": "",
		"no_content": true,
		"why": "Starts to BASIC with nothing in it, ready to LOAD from a tape or disk",
	},
	"vice_xvic/vic20": {
		"rom_in_core": true,
		"empty_media": "",
		"no_content": true,
		"why": "Starts to BASIC with nothing in it, ready to LOAD from a tape or disk",
	},
	# The C128 on x128, as the 64's: its ROMs are built into VICE (the core's .info lists
	# only the optional JiffyDOS kernals), and it takes the null game (supports_no_game).
	# UNMEASURED: no x128 core was on this machine to run commodore_basic_probe with;
	# the row is the 64's on the same VICE port.
	"vice_x128/commodore_c128": {
		"rom_in_core": true,
		"empty_media": "",
		"no_content": true,
		"why": "Starts to BASIC 7.0 with nothing in it, ready to LOAD from a tape or disk",
	},
	# The Amiga on PUAE: switched on with no disk in DF0: it shows Kickstart's hand holding
	# a disk, and a disk put in boots. Kickstart is NOT in the core: the Amiga 500 and the
	# Amiga 1000 are both pinned to the "A500OG"/"A500" presets (ForcedCoreOptions.
	# puae_machine), which load Kickstart 1.3 (kick34005.A500, or the same ROM under
	# Amiga Forever's name). Without it PUAE says it is missing and starts nothing (it
	# uses AROS only when told to). It declares SET_SUPPORT_NO_GAME.
	# MEASURED 2026-12-15 (DevTools/cores/amiga_core_probe --leg=nodisk, Kickstart 1.3
	# rev 34.5): the insert-disk screen, on the A500 and the A1000.
	# `machine_firmware`: PUAE's .info marks the A1200's Kickstart 3.1 and the CD32's two
	# ROMs required as well (the core's default model and its CD32), and NONE of them is
	# read by the A500OG/A500 the room pins; without this the power button refused an
	# Amiga 500 for want of kick40068.A1200 (missing_required).
	"puae/amiga": {
		"boot_rom": ["kick34005.A500", "amiga-os-130.rom"],
		"machine_firmware": true,
		"empty_media": "",
		"no_content": true,
		"why": "Starts to Kickstart's insert-disk screen with nothing in the drive",
	},
	# The Amiga 1200 (a model of the same platform: machine_row_id): PUAE's "A1200OG" preset
	# loads Kickstart 3.1 for the A1200, or the same ROM under Amiga Forever's name.
	"puae/amiga:a1200": {
		"boot_rom": ["kick40068.A1200", "amiga-os-310-a1200.rom"],
		"machine_firmware": true,
		"empty_media": "",
		"no_content": true,
		"why": "Starts to Kickstart 3.1's insert-disk screen with nothing in the drive",
	},
	# The Sinclairs: their ROMs are inside both cores. Fuse takes the null game
	# (SET_SUPPORT_NO_GAME) and shows "(C) 1982 Sinclair Research Ltd"; its disk control is
	# up, so a tape put in afterwards goes in. 81 refuses the null game, and a 0-byte .p
	# (nothing on the tape) leaves it at the K cursor with the keys working.
	# MEASURED 2026-12-23 on both cores built from their libretro sources.
	"fuse/zxspectrum": {
		"rom_in_core": true,
		"empty_media": "",
		"no_content": true,
		"why": "Starts to BASIC with nothing in it, ready to LOAD \"\"",
	},
	"81/zx81": {
		"rom_in_core": true,
		"empty_media": "p",
		"why": "Starts to BASIC with no tape; one is read at power-on",
	},
	# The Atari 8-bits: the core carries AltirraOS and Altirra BASIC, and uses them for every
	# ROM it does not find (all of its .info's are optional). An 800XL has BASIC inside and
	# starts to it with nothing in it, unless OPTION is held; with a game in, the core's "auto"
	# leaves BASIC off, but for a dump named [BASIC]. Both are pinned: the option is saved.
	"atari800/atari800": {
		"rom_in_core": true,
		"empty_media": "",
		"no_content": true,
		"empty_options": {"atari800_internalbasic": "enabled"},
		"splash": {"atari800_internalbasic": "auto"},
		"why": "Starts to BASIC with nothing in it, ready to LOAD from a tape or disk",
	},
	# The ST has no OS in the core: hatari reads tos.img, once, as it starts, and without it
	# runs nothing, disk or no disk. With it and no disk, the ST's own desktop. The .info's md5 is
	# one of a dozen TOS versions and languages (1.02 US): any of them, or EmuTOS, will do (`any_dump`).
	"hatari/atarist": {
		"boot_rom": ["tos.img"],
		"any_dump": true,
		"media_needs_boot_rom": true,
		"empty_media": "",
		"no_content": true,
		"why": "Starts to the desktop with nothing in the drive",
	},
	# px68k starts with no content on its IPL ROM and character ROM, which asks for a disk; a disk in
	# drive 1 alone goes in after such a start (SecondDrive). It has no BIOS inside.
	"px68k/x68000": {
		"boot_rom": ["keropi/iplrom.dat"],
		"also_needs": ["keropi/cgrom.dat"],
		"any_dump": true,
		"media_needs_boot_rom": true,
		"empty_media": "",
		"no_content": true,
		"why": "Starts to its request for a disk with nothing in the drives",
	},
	# blueMSX has no BIOS inside, and which files make a machine is a matter of whole sets
	# (`machine_sets`): MsxMachine looks for them, and picks and refuses per medium. With nothing in
	# it, BASIC on a real BIOS, or C-BIOS's no-cartridge screen. Its .info marks one generic MSX.rom
	# required, which a machine with the HB-75P's own or C-BIOS does not need.
	"bluemsx/msx": {
		"machine_sets": true,
		"empty_media": "",
		"no_content": true,
		"why": "Starts to BASIC, or to C-BIOS's screen without a real BIOS",
	},
	"cap32/amstradcpc": {
		"rom_in_core": true,
		"empty_media": "",
		"no_content": true,
		"why": "Starts to BASIC: the core has the CPC's firmware inside",
	},
	# np2kai has a BIOS of its own for every file its .info lists (all optional), though without
	# font.bmp or FONT.ROM the machine's own text does not show. READ in its source (it declares
	# SET_SUPPORT_NO_GAME and starts with a null game), NOT measured: no build of it was at hand.
	"np2kai/pc98": {
		"rom_in_core": true,
		"empty_media": "",
		"no_content": true,
		"why": "Starts with nothing in the drive and waits for a disk",
	},
	# The FM TOWNS' ROMs are its owner's: four files, the 20F's own (FMT_F20.ROM) optional. READ in
	# Geartowns' source (it declares SET_SUPPORT_NO_GAME), NOT measured: no build of it was at hand.
	"geartowns/fmtowns": {
		"boot_rom": ["geartowns/FMT_SYS.ROM"],
		"also_needs": ["geartowns/FMT_DOS.ROM", "geartowns/FMT_FNT.ROM", "geartowns/FMT_DIC.ROM"],
		"empty_media": "",
		"no_content": true,
		"why": "Starts with nothing in its drives and waits for a CD or a disk",
	},
}


## Rows mods declared for their own platforms, keyed like _ROWS, each carrying
## its mod's id under "owner". ModApi.register_bios fills it.
static var _mod_rows: Dictionary = {}

## The keys a mod's row may carry. The rest of a row's vocabulary -- empty media,
## no-content boots, empty_options, retire_files, wii_menu, wiiu_menu -- was MEASURED per
## core by the survey this file's header describes, and a wrong value crashes the
## core (six of sixteen died on a null game) or moves the player's files aside.
## A mod declares what its BIOS is and whether its games need it; that much is
## data the mod knows, and all the power-on check and the splash pin need.
const MOD_ROW_KEYS := ["boot_rom", "also_needs", "media_needs_boot_rom", "splash", "why"]


## The row for one machine, or {} when it has nothing to offer.
static func entry(core_name: String, systemid: String) -> Dictionary:
	if core_name.is_empty() or systemid.is_empty():
		return {}
	var key := core_name + "/" + systemid
	if _ROWS.has(key):
		return _ROWS[key]
	return _mod_rows.get(key, {})


## The row id for a platform's `machine` (RetroSystem.amiga_machine) on a core: "<systemid>:<machine>"
## where that machine has a row of its own, else the platform's.
static func machine_row_id(core_name: String, systemid: String, machine: String) -> String:
	var own := systemid + ":" + machine
	return own if not machine.is_empty() and _ROWS.has(core_name + "/" + own) else systemid


## Declare the BIOS of a platform a mod put on a core
## (CoreInfoDatabase.register_mod_system): which files are its boot ROM
## (`boot_rom`, any one of them), which must all be there as well
## (`also_needs`), whether its games need it to start at all
## (`media_needs_boot_rom`; without it they are not stopped at power-on), and the
## core options that play the boot animation when it is there (`splash`).
##
## Every file must be one the core's .info lists as firmware: those are the only
## files whose presence is checked (FirmwareState), and the only ones the core
## looks for. "" on success, else why it was refused.
static func register_mod_row(systemid: String, row: Dictionary, owner_id: String = "") -> String:
	var core := CoreInfoDatabase.mod_core_of(systemid)
	if core.is_empty():
		return "%s is not on a core; register_core_system first" % systemid
	var key := core + "/" + systemid
	if _mod_rows.has(key) and str((_mod_rows[key] as Dictionary)["owner"]) != owner_id:
		return "%s's BIOS is already declared by mod '%s'" % [systemid, (_mod_rows[key] as Dictionary)["owner"]]
	for k: Variant in row:
		if str(k) not in MOD_ROW_KEYS:
			return "'%s' is not a key a mod's BIOS row may carry (%s)" % [k, ", ".join(MOD_ROW_KEYS)]
	var listed := {}
	for req: Dictionary in FirmwareRequirements.for_core(core):
		listed[str(req["path"])] = true
	var clean := {"owner": owner_id}
	for group: String in ["boot_rom", "also_needs"]:
		var files: Array = []
		for f: Variant in (row.get(group, []) as Array):
			var path := str(f).strip_edges()
			if not listed.has(path):
				return "%s does not list '%s' as firmware" % [core, path]
			if path not in files:
				files.append(path)
		if not files.is_empty():
			clean[group] = files
	if not clean.has("boot_rom"):
		return "a BIOS row needs at least one boot_rom file"
	if row.has("media_needs_boot_rom"):
		clean["media_needs_boot_rom"] = bool(row["media_needs_boot_rom"])
	if row.has("splash"):
		var splash := {}
		for k: Variant in (row["splash"] as Dictionary):
			splash[str(k)] = str((row["splash"] as Dictionary)[k])
		clean["splash"] = splash
	clean["why"] = str(row.get("why", ""))
	_mod_rows[key] = clean
	return ""


## Take back one mod's BIOS rows.
static func drop_mod(owner_id: String) -> void:
	for key: String in _mod_rows.keys():
		if str((_mod_rows[key] as Dictionary)["owner"]) == owner_id:
			_mod_rows.erase(key)


## The files a mod declared for its platform's BIOS, or [] for a platform with
## no mod row. What its BIOS tile lists, rather than every file of the core.
static func mod_boot_files(systemid: String) -> Array:
	var core := CoreInfoDatabase.mod_core_of(systemid)
	var row: Dictionary = _mod_rows.get(core + "/" + systemid, {})
	return (row.get("boot_rom", []) as Array) + (row.get("also_needs", []) as Array)


## Does a game of this systemid need one of the row's boot ROMs to start at all,
## rather than only for a splash? The .info cannot say: genesis_plus_gx marks
## every Sega CD BIOS optional, because the same core runs Genesis cartridges
## without one.
static func media_needs_boot_rom(core_name: String, systemid: String) -> bool:
	return bool(entry(core_name, systemid).get("media_needs_boot_rom", false))


## The row power_on reports when such a game has none of its boot ROMs, in the
## shape missing_required returns plus `any_of`: the regional files, any one of
## which would do.
static func media_boot_rom_row(core_name: String, systemid: String) -> Dictionary:
	var wanted: Array = entry(core_name, systemid).get("boot_rom", [])
	if wanted.is_empty():
		return {}
	var info := SystemInfo.for_system(systemid.get_slice(":", 0))
	var name := info.display_name if info != null else systemid
	return {"path": str(wanted[0]), "desc": "%s BIOS" % name, "dest": "", "any_of": wanted}


## [media_boot_rom_row] when this game needs a boot ROM and none is installed,
## otherwise [].
static func missing_for_media(core_name: String, systemid: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if media_needs_boot_rom(core_name, systemid) and not boot_rom_present(core_name, systemid):
		var row := media_boot_rom_row(core_name, systemid)
		if not row.is_empty():
			out.append(row)
	return out


## The regional boot ROMs such a game needs that are not installed. The core
## wants the one for the disc's region, which nothing here can read before the
## core does, so a refused load with some of these missing is most likely that.
static func absent_media_boot_roms(core_name: String, systemid: String) -> Array[String]:
	var out: Array[String] = []
	if not media_needs_boot_rom(core_name, systemid):
		return out
	var present := {}
	for status_row: Dictionary in _firmware_rows(core_name):
		if int(status_row.get("status", -1)) == FirmwareState.Status.PRESENT:
			present[str(status_row.get("path", ""))] = true
	for file: Variant in entry(core_name, systemid).get("boot_rom", []):
		if not present.has(str(file)):
			out.append(str(file))
	return out


## Is this machine's boot ROM actually on disk?
##
## ANY of the group satisfies it -- they are regional alternatives, not a set.
## A MISMATCH does not count: a file whose md5 disagrees with the .info is the
## wrong dump, classically a PS1 BIOS from the wrong region, and booting it is
## a worse outcome than not offering the boot at all. Unless the row says `any_dump`: the .info
## then names one version of many that do.
static func boot_rom_present(core_name: String, systemid: String) -> bool:
	var row := entry(core_name, systemid)
	if row.is_empty():
		return false
	# The ROMs ship inside the core (VICE's KERNAL and BASIC).
	if bool(row.get("rom_in_core", false)):
		return true
	if bool(row.get("machine_sets", false)):
		return MsxMachine.has_firmware(CoreDownloadManager.default_system_dir(core_name))
	if bool(row.get("wii_menu", false)):
		return WiiSystemMenu.is_installed()
	if bool(row.get("wiiu_menu", false)):
		return WiiUSystemMenu.is_installed()
	if row.has("save_media"):
		return save_media_present_at(SramPaths.core_save_dir(core_name), row)
	var wanted: Array = row.get("boot_rom", [])
	if wanted.is_empty():
		return false
	# `also_needs` is the opposite shape: every one of these, as well as one of
	# the group. A DS menu is in its firmware but runs on its two BIOSes.
	var needed: Dictionary = {}
	for file: Variant in row.get("also_needs", []):
		needed[str(file)] = true
	var any_of := false
	var good: Array = [FirmwareState.Status.PRESENT]
	if bool(row.get("any_dump", false)):
		good.append(FirmwareState.Status.MISMATCH)
	for status_row: Dictionary in _firmware_rows(core_name):
		var path := str(status_row.get("path", ""))
		if not good.has(int(status_row.get("status", -1))):
			continue
		if wanted.has(path):
			any_of = true
		needed.erase(path)
	return any_of and needed.is_empty()


## Extension of the empty image that reaches this machine's BIOS, or "" when
## switching it on with an empty slot cannot get there.
static func empty_media_extension(core_name: String, systemid: String) -> String:
	return str(entry(core_name, systemid).get("empty_media", ""))


## Can this machine be switched on with nothing in it and show its own BIOS?
## The two halves are separate on purpose: a PlayStation with no BIOS installed
## has to keep saying "no game inserted", because an empty disc would only get
## it to a black screen.
static func can_boot_empty(core_name: String, systemid: String) -> bool:
	var has_empty := not empty_media_extension(core_name, systemid).is_empty() \
		or not save_media_file(core_name, systemid).is_empty()
	if not has_empty and not boots_with_no_content(core_name, systemid):
		return false
	return boot_rom_present(core_name, systemid)


## Does this machine start with NOTHING handed to it, rather than with an empty
## image standing in for a disc?
##
## Two different mechanisms, and the difference is not cosmetic. Empty media is a
## real file taking the ordinary content path, which is what a PlayStation needs
## because its BIOS wants a drive to look at. No content at all is the core being
## asked to start with a null game info, which most cores do not survive -- of
## sixteen surveyed, six took the process down -- so this is opt-in per row and
## measured, never assumed.
static func boots_with_no_content(core_name: String, systemid: String) -> bool:
	return bool(entry(core_name, systemid).get("no_content", false))


## Options that make an empty-slot boot take the measured BIOS path. They are
## explicit even when they match a core's shipped defaults: netplay cannot let
## one peer's saved option skip the BIOS while another waits in it.
static func empty_boot_options(core_name: String, systemid: String) -> Dictionary:
	return (entry(core_name, systemid).get("empty_options", {}) as Dictionary).duplicate()


## Firmware paths whose bytes decide the BIOS boot. Public for netplay's local
## fingerprint; firmware is never transferred.
static func boot_rom_paths(core_name: String, systemid: String) -> Array:
	var row := entry(core_name, systemid)
	return (row.get("boot_rom", []) as Array) + (row.get("also_needs", []) as Array)


## Core options that make a loaded game play its boot ROM first. Empty unless
## the boot ROM is there -- every one of these tells a core to run a file, and
## switching them on without it is how a machine that used to start a game ends
## up on a black screen instead.
static func splash_options(core_name: String, systemid: String) -> Dictionary:
	var row := entry(core_name, systemid)
	var splash: Dictionary = row.get("splash", {})
	if splash.is_empty():
		return {}
	if not boot_rom_present(core_name, systemid):
		return {}
	return splash.duplicate()


## The options this machine's run pins, for the slot it is actually starting
## with. An empty slot and a loaded game reach the BIOS by different keys, so the
## caller says which boot it is rather than this guessing from the table.
##
## Both halves stay separately callable: net_boot_spec composes a launch
## description rather than a set of pins, and picks its own half.
static func pinned_options(core_name: String, systemid: String, empty_boot: bool) -> Dictionary:
	if empty_boot:
		return empty_boot_options(core_name, systemid)
	return splash_options(core_name, systemid)


## Every key any row for this core pins, as a set. For the core manager, which
## edits a core's options with no machine in front of it and so has no systemid
## to ask with -- a key one of this core's machines pins is shown locked for all
## of them, which is the safe way round: the alternative offers an edit that the
## next power-on silently reverts.
##
## Keys only. A value here would be a value for the wrong machine, since one core
## serves several and genesis_plus_gx's five rows share a key.
static func pinned_keys_for_core(core_name: String) -> Dictionary:
	var out: Dictionary = {}
	if core_name.is_empty():
		return out
	var rows := _ROWS.duplicate()
	rows.merge(_mod_rows)
	for row_key: String in rows:
		if row_key.get_slice("/", 0) != core_name:
			continue
		var row: Dictionary = rows[row_key]
		for group: String in ["splash", "empty_options"]:
			for key: Variant in (row.get(group, {}) as Dictionary):
				out[str(key)] = true
	return out


## Move aside the files the row names under `retire_files`: leftovers a core
## wrote in some earlier state that break the boot this row pins. Only when the
## boot ROM is present, because only then is that boot taken. Renamed, never
## deleted -- it is the core's file, and a player may want it back. Returns the
## paths moved.
static func retire_stale_files(core_name: String, systemid: String) -> Array[String]:
	var out: Array[String] = []
	if not boot_rom_present(core_name, systemid):
		return out
	for rel: Variant in entry(core_name, systemid).get("retire_files", []):
		var path := FirmwareRequirements.destination(core_name, str(rel))
		if not FileAccess.file_exists(path):
			continue
		var aside := path + ".retroxr-retired"
		var n := 1
		while FileAccess.file_exists(aside):
			n += 1
			aside = path + ".retroxr-retired%d" % n
		if DirAccess.rename_absolute(path, aside) == OK:
			push_warning("[BiosBoot] moved %s aside to %s: it breaks the %s boot" % [path, aside.get_file(), systemid])
			out.append(path)
	return out


## Files this core cannot run at all without, and has not got.
##
## Straight from the .info's own required flag rather than from `boot_rom`:
## those two answer different questions. `boot_rom` asks whether a BIOS UI is
## reachable, which is a bonus; this asks whether the core will start, which
## decides whether the power button does anything. A machine can be missing its
## boot ROM and still play games perfectly (a Mega Drive), or have every
## optional file and still refuse to start (a PS2 with no bios folder).
##
## Returns the FirmwareState rows, each carrying `path`, `desc` and `dest`.
##
## With `systemid`, for the machine that core is running: a row that says
## `machine_firmware` (a core of several machines whose .info marks every machine's
## ROM required, PUAE's A1200 and CD32 Kickstarts beside the A500's) needs its own
## `boot_rom` group alone, any one of them, and the .info's other required files are
## another machine's.
static func missing_required(core_name: String, systemid := "") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	# MsxMachine's plan says what is missing, for the medium that is in (ExpansionLaunch).
	if bool(entry(core_name, systemid).get("machine_sets", false)):
		return out
	if bool(entry(core_name, systemid).get("machine_firmware", false)):
		if not boot_rom_present(core_name, systemid):
			out.append(media_boot_rom_row(core_name, systemid))
		return out
	for row: Dictionary in _firmware_rows(core_name):
		if int(row.get("status", -1)) == FirmwareState.Status.MISSING_REQUIRED:
			out.append(row)
	return out


static func _firmware_rows(core_name: String) -> Array[Dictionary]:
	var reqs := FirmwareRequirements.for_core(core_name)
	if reqs.is_empty():
		return [] as Array[Dictionary]
	return FirmwareState.shared().evaluate(core_name, reqs)


# ── Empty media ───────────────────────────────────────────────────────────────

## A 4 s track, the shortest a CD may carry.
const _SILENT_TRACK_SECTORS := 300
const _RAW_SECTOR_BYTES := 2352


## What the empty image holds: "" for a zero-byte file, "audio" for a cue sheet
## over one silent audio track.
static func empty_media_track(core_name: String, systemid: String) -> String:
	return str(entry(core_name, systemid).get("empty_media_track", ""))


## The file in the core's save folder that an empty machine boots (`save_media`,
## the PSP's XMB), or "" for a machine with no such row. Not whether it is there:
## that is boot_rom_present.
static func save_media_file(core_name: String, systemid: String) -> String:
	var rel := str(entry(core_name, systemid).get("save_media", ""))
	return "" if rel.is_empty() else SramPaths.core_save_dir(core_name).path_join(rel)


## Core options a session pins while a game is loaded, over the player's own: what starts
## something of the player's that is never sent (the PSP's "Start in the XMB").
static func session_options(core_name: String, systemid: String) -> Dictionary:
	return (entry(core_name, systemid).get("session_options", {}) as Dictionary).duplicate()


## Is a `save_media` row's file, and everything it needs, in `save_dir`? Against
## any folder, so a suite can build one.
static func save_media_present_at(save_dir: String, row: Dictionary) -> bool:
	var files: Array = [row.get("save_media", "")]
	files.append_array(row.get("save_media_needs", []))
	for rel: Variant in files:
		var f := FileAccess.open(save_dir.path_join(str(rel)), FileAccess.READ)
		if f == null or f.get_length() == 0:
			return false
	return true


## This machine's empty image, created if it is not already there; "" when the
## machine has none or it could not be written.
static func empty_media_for(core_name: String, systemid: String) -> String:
	var installed := save_media_file(core_name, systemid)
	if not installed.is_empty():
		return installed if boot_rom_present(core_name, systemid) else ""
	return empty_media_path(empty_media_extension(core_name, systemid),
		empty_media_track(core_name, systemid))


## Where the empty image for `extension` and `track` lives, without creating it.
static func empty_media_file(extension: String, track := "") -> String:
	if extension.is_empty():
		return ""
	var stem := "no_disc" if track.is_empty() else "no_disc_" + track
	return _empty_media_dir().path_join(stem + "." + extension)


## Is `path` one of the empty images (or an installed shell, `save_media`) rather
## than a game?
static func is_empty_media(path: String) -> bool:
	if path.is_empty():
		return false
	for key: String in _ROWS:
		var shell := save_media_file(key.get_slice("/", 0), key.get_slice("/", 1))
		if not shell.is_empty() and path.simplify_path() == shell.simplify_path():
			return true
	return path.simplify_path().get_base_dir() == _empty_media_dir().simplify_path() \
		and path.get_file().begins_with("no_disc")


static func _empty_media_dir() -> String:
	return CoreDownloadManager.default_core_root().path_join("temp")


## A blank image for a machine switched on with an empty slot.
##
## Kept in the libretro temp dir rather than the ROM library: it is not a game,
## nothing should index it, and a player browsing their PlayStation folder must
## never be offered it. One file per extension and track, reused -- it is
## read-only to the core, so two machines can share it.
##
## Returns "" if it could not be written, which the caller must treat as "this
## machine cannot show its BIOS" rather than pressing on with an empty path.
static func empty_media_path(extension: String, track := "") -> String:
	var path := empty_media_file(extension, track)
	if path.is_empty():
		return ""
	var dir := path.get_base_dir()
	if DirAccess.make_dir_recursive_absolute(dir) != OK and not DirAccess.dir_exists_absolute(dir):
		push_warning("[BiosBoot] cannot create %s" % dir)
		return ""
	if track == "audio":
		var bin := path.get_basename() + ".bin"
		var silence := PackedByteArray()
		silence.resize(_SILENT_TRACK_SECTORS * _RAW_SECTOR_BYTES)
		silence.fill(0)
		if not _write_once(bin, silence):
			return ""
		var sheet := 'FILE "%s" BINARY\n  TRACK 01 AUDIO\n    INDEX 01 00:00:00\n' % bin.get_file()
		return path if _write_once(path, sheet.to_utf8_buffer()) else ""
	return path if _write_once(path, PackedByteArray()) else ""


## Write `bytes` to `path` unless a file of that size is already there.
static func _write_once(path: String, bytes: PackedByteArray) -> bool:
	var existing := FileAccess.open(path, FileAccess.READ)
	if existing != null:
		var size := existing.get_length()
		existing.close()
		if size == bytes.size():
			return true
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("[BiosBoot] cannot write %s" % path)
		return false
	f.store_buffer(bytes)
	f.close()
	return true
