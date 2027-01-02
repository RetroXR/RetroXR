## CoreRecommendations — the one core we suggest per system, badged in the Cores
## downloader and manager, sorted to the top of that system's list, and the set
## the Download tab's "Download All Recommended" button installs.
##
## Keyed by systemid rather than a flat set of core names: the same core can be
## the right pick for one machine and a poor one for another (the Mednafen family
## serves a dozen systems at very different quality), so a global "good cores"
## list would badge them everywhere.
##
## Exactly ONE core per system per platform. That invariant is what lets the
## download-all button install a full set without ever fetching two cores for one
## machine, so a new entry replaces the existing pick rather than joining it.
##
## `core` is the pick on desktop; `android` overrides it on Quest, where the
## budget is a phone SoC holding stereo at framerate and the more accurate core
## often buys nothing a player can see. A lighter core is named there only where
## it is mature enough to be a default — never to dodge a compatibility problem.
##
## Provenance: the table is seeded from RetroDECK's recommended-core list, which
## is community consensus rather than anything measured here. The entries below
## carrying a "measured here" note are the exceptions — those were run on this
## hardware and their reason is the observation, not the consensus. Anything else
## is a sensible default that has not been tested on a Quest.
class_name CoreRecommendations
extends RefCounted

const RECOMMENDED := {
	# ── Atari ────────────────────────────────────────────────────────────────
	"atari2600": {
		"core": "stella",
		"why":  "Upstream Stella, still maintained; stella2014 is a fork of a decade-old snapshot",
	},
	"atari5200": {
		"core": "atari800",
		"why":  "Covers the 5200 and the 8-bit line from one core, and is the maintained option",
	},
	"atari800": {
		"core": "atari800",
		"why":  "The only core here for the 400, 800, XL and XE",
	},
	"atari7800": {
		"core": "prosystem",
		"why":  "The only 7800 core here",
	},
	"atarilynx": {
		"core": "mednafen_lynx",
		"why":  "The most complete Lynx core; Handy is its unmaintained ancestor",
	},
	"atarijaguar": {
		"core": "virtualjaguar",
		"why":  "The only Jaguar core here",
	},
	"atarijaguarcd": {
		"core": "virtualjaguar",
		"why":  "Same core as the Jaguar — one download covers cartridge and CD games",
	},
	"atarist": {
		"core": "hatari",
		"why":  "The only ST core here",
	},

	# ── Early consoles ───────────────────────────────────────────────────────
	"colecovision": {
		"core": "gearcoleco",
		"why":  "Purpose-built for the machine, where blueMSX reaches it as a sideline",
	},
	"intellivision": {
		"core": "freeintv",
		"why":  "The only Intellivision core here",
	},
	"odyssey2": {
		"core": "o2em",
		"why":  "The only Odyssey² core here",
	},
	"channelf": {
		"core": "freechaf",
		"why":  "The only Channel F core here",
	},
	"vectrex": {
		"core": "vecx",
		"why":  "The only Vectrex core here",
	},
	"supervision": {
		"core": "potator",
		"why":  "The only Supervision core here",
	},
	"megaduck": {
		"core": "sameduck",
		"why":  "The only Mega Duck core here",
	},
	"cdi": {
		"core": "same_cdi",
		"why":  "Measured here: it plays, where Philips CD-i 2015 stops the game as a disc starts",
	},
	"supracan": {
		"core": "funacan",
		"why":  "The one that can be downloaded, for PC and Quest: the buildbot has no V-Bear",
	},
	"loopy": {
		"core": "gloopy",
		"why":  "The only Casio Loopy core here",
	},
	"vflash": {
		"core": "flashem",
		"why":  "The only V.Flash core here",
	},
	"gamecom": {
		"core": "cubspielecom",
		"why":  "The only game.com core here",
	},
	"arduboy": {
		"core": "arduous",
		"why":  "Cheaper than Ardens and accurate enough for a 1-bit handheld",
	},

	# ── Nintendo handhelds ───────────────────────────────────────────────────
	# Game Boy Color is a tile of its own (the Game Boy cores' overlays name
	# `gbc` in secondary_systemids), and the same cores run both. On 2026-10-13
	# the Game Boy Color's desktop pick moved from SameBoy to Gambatte: the
	# machine has an infrared window, and only our Gambatte and mGBA forks put
	# anything behind it (docs/dev/gb-link.md). A core with no port leaves two
	# machines pointed at each other linked to nothing. On 2026-10-20 the Game
	# Boy's followed, for its cable rather than a window, so both machines run
	# our Gambatte on every platform.
	"gb": {
		"core": "gambatte",
		"why":  "RetroXR's own build, on desktop and Quest alike: mature, light, and the far end of every Game Boy cable in the room; SameBoy is more exact, and a lead plugged into it joins nothing",
	},
	"gbc": {
		"core": "gambatte",
		"why":  "Mature, light, and it carries the infrared port, so two Game Boy Colors pointed at each other can trade a Mystery Gift; SameBoy is more exact and has nothing behind that window",
	},
	"gba": {
		"core": "mgba",
		"why":  "Accurate, fast, and the only GBA core still actively developed",
	},
	"virtualboy": {
		"core": "mednafen_vb",
		"why":  "The only Virtual Boy core here",
	},
	"pokemini": {
		"core": "pokemini",
		"why":  "The only Pokémon Mini core here",
	},

	# ── Nintendo consoles ────────────────────────────────────────────────────
	# Desktop was Mesen until 2026-10-20. FCEUmm is our fork (CoreSources) and
	# already the Famicom's and the Disk System's core, so one core now runs the
	# whole NES family on every platform.
	"nes": {
		"core": "fceumm",
		"why":  "RetroXR's own build, on desktop and Quest alike: the widest mapper coverage of the light cores, the only NES core verified for netplay, and the same core the Famicom and its Disk System run",
	},
	"famicom": {
		"core": "fceumm",
		"why":  "The only core here that reads the Controller II microphone, through RetroXR's own build; Mesen offers one but gates it on its own database deciding the game is Japanese",
	},
	"fds": {
		"core": "fceumm",
		"why":  "RetroXR's own build, the same core as the NES and the Famicom the Disk System plugs into",
	},
	"snes": {
		"core": "snes9x",
		"why":  "Drives the SNES Mouse, and runs full speed on Quest where bsnes does not — measured here. Kept on desktop too so saves and core options are the same file on both platforms",
	},
	"sufami": {
		"core": "snes9x",
		"why":  "The Sufami Turbo runs on the SNES pick — snes9x's Multi-Cart Link, both slots and STBIOS.bin — on desktop and Quest alike",
	},
	"satellaview": {
		"core": "snes9x",
		"why":  "The Satellaview runs on the SNES pick, so one core covers the console and its BS-X broadcasts",
	},
	"n64": {
		"core":    "parallel_n64",
		"why":     "The Angrylion/ParaLLEl RDP path is the accurate one, and desktop can afford it",
		"android": "mupen64plus_next_gles3",
		"why_android": "Measured here: mupen64plus_next_gles2 runs at full speed on Quest but never draws a pixel — the gles3 build of the same core renders the same ROM correctly",
	},
	"nds": {
		"core": "melondsds",
		"why":  "The maintained melonDS port, and the one whose dual-screen layout the DS model's screen rects are cut against",
	},
	"n3ds": {
		"core": "azahar",
		"why":  "The only 3DS core that emits side-by-side stereo, which the n3ds model's screen rects rely on",
	},
	# Both Dolphin systems point at the same core, and the recommendation is
	# really about WHICH BUILD: CoreSources replaces the buildbot's Dolphin with
	# our fork, which is the only one that can do Wiimote IR passthrough. On the
	# stock build a Wii Remote still points, but by a constant fitted per game.
	"gc": {
		"core": "dolphin",
		"why":  "The only GameCube core here, and the retroXR build adds the Wiimote IR passthrough a Wii disc in this cabinet needs",
	},
	"wii": {
		"core": "dolphin",
		"why":  "The retroXR build takes the Wiimote's aim from the real sensor bar in the room rather than a cursor position, which is what makes pointing land where you point",
	},

	# Every platform: RetroXR's branch is released for Windows, Linux, Android and
	# macOS. On a Quest 3 Nintendo Land runs at 55-62 fps in the room, the room
	# holding 72 (wiiu.md).
	"wiiu": {
		"core": "parallel_gx2",
		"why":  "libretro's Wii U core, with retroXR's additions: the TV and GamePad pictures come over separately, so the GamePad shows its own screen in your hands, and its speaker plays from it",
	},

	# ── Sega ─────────────────────────────────────────────────────────────────
	# Genesis Plus GX serves five of these machines, so one core covers the whole
	# 8/16-bit line and the download-all button fetches it once.
	"mastersystem": {
		"core": "genesis_plus_gx",
		"why":  "Accurate across the whole Sega 8/16-bit line, so one core covers five systems",
	},
	"gamegear": {
		"core": "genesis_plus_gx",
		"why":  "Accurate across the whole Sega 8/16-bit line, so one core covers five systems",
	},
	"sg-1000": {
		"core": "genesis_plus_gx",
		"why":  "Accurate across the whole Sega 8/16-bit line, so one core covers five systems",
	},
	"genesis": {
		"core": "genesis_plus_gx",
		"why":  "The accuracy reference for Mega Drive, and cheap enough to run everywhere",
	},
	"segacd": {
		"core": "genesis_plus_gx",
		"why":  "Best Sega CD compatibility, and shares its saves with the Mega Drive library",
	},
	"sega32x": {
		"core": "picodrive",
		"why":  "The only core here that emulates the 32X at all",
	},
	# PicoDrive was written around the Pico and plays it best (the player's call, 2026-12-13). Stock PicoDrive's
	# libretro port takes a joypad only; RetroXR's build (RetroXR/picodrive) reads the pen as a pointer over the pad
	# and the Storyware book, as RetroXR's Genesis Plus GX build does, which stays the second choice.
	"sega_pico": {
		"core": "picodrive",
		"why":  "Built around the Pico, and RetroXR's build reads the pen on the pad and the book",
	},
	"saturn": {
		"core":    "mednafen_saturn",
		"why":     "The accurate Saturn core; it needs a fast CPU and desktop has one",
		"android": "yabasanshiro",
		"why_android": "Beetle Saturn cannot hold framerate on a phone SoC; YabaSanshiro is built for ARM and is the only practical Saturn core there",
	},
	"dreamcast": {
		"core": "flycast",
		"why":  "The only maintained Dreamcast core, and it runs well on both platforms",
	},
	# The arcade boards built on the Dreamcast's hardware, which flycast serves
	# as secondary platforms. flycast_gles2 is older and lists only NAOMI.
	"naomi": {
		"core": "flycast",
		"why":  "The only maintained core for Sega's Dreamcast-based arcade board",
	},
	"naomi2": {
		"core": "flycast",
		"why":  "The only core here that runs NAOMI 2",
	},
	"atomiswave": {
		"core": "flycast",
		"why":  "The only core here that runs Sammy's Dreamcast-based arcade board",
	},
	"vmu": {
		"core": "vemulator",
		"why":  "The only VMU core here, and the retroXR build is the one that loads a game on Quest and survives being powered off",
	},
	"model3": {
		"core": "supermodel",
		"why":  "The only Model 3 core here",
	},

	# ── NEC ──────────────────────────────────────────────────────────────────
	"tg16": {
		"core":    "mednafen_pce",
		"why":     "The accurate PC Engine core, superseding the split PCE/SuperGrafx builds",
		"android": "mednafen_pce_fast",
		"why_android": "The accuracy the full core adds is not visible on this hardware, and Fast leaves headroom for the room around it",
	},
	"tg-cd": {
		"core":    "mednafen_pce",
		"why":     "Same core as PC Engine — one download covers card and CD games",
		"android": "mednafen_pce_fast",
		"why_android": "Same core as PC Engine — one download covers card and CD games",
	},
	"supergrafx": {
		"core": "mednafen_supergrafx",
		"why":  "Beetle PCE Fast does not declare SuperGrafx, so this is the light option as well as the accurate one",
	},
	"pcfx": {
		"core": "mednafen_pcfx",
		"why":  "The only PC-FX core here",
	},

	# ── Sony / 3DO ───────────────────────────────────────────────────────────
	"3do": {
		"core": "opera",
		"why":  "The only 3DO core here",
	},
	"psx": {
		"core": "pcsx_rearmed",
		"why":  "Best speed-to-accuracy balance on Quest hardware, and kept on desktop too so saves, memory cards and core options are the same files on both platforms",
	},
	"psp": {
		"core": "ppsspp",
		"why":  "The only PSP core here, and it scales from Quest to desktop on its own settings",
	},
	"pocketstation": {
		"core": "pokket",
		"why":  "The only PocketStation core here, and the one the PocketStation in the room runs",
	},
	"ps2": {
		"core": "pcsx2",
		"why":  "The only PS2 core here",
		# pcsx2 is not on Quest (CoreSources: hidden, no Android build); ARMSX2 is
		# the buildbot's ARM64 PCSX2 fork, built for Android arm64-v8a.
		"android": "armsx2",
		"why_android": "ARMSX2, the PCSX2 fork built for ARM64, is the PS2 core for Quest",
	},
	# Offered on Quest too, wherever the buildbot publishes an Android build, for
	# players to try: nobody has run either on a headset (seventh-gen.md).
	#
	# RPCS3's libretro port, as the buildbot builds it. It installs PS3UPDAT.PUP
	# from system/rpcs3/ on its first start and keeps the console's flash, hard
	# disk and every game save there, outside any libretro save file.
	"ps3": {
		"core": "rpcs3",
		"why":  "The only PS3 core: the buildbot's port of RPCS3, with no save states (so no rewind or netplay), and untested on Quest",
	},
	"ps4": {
		"core": "shadps4",
		"why":  "The only PS4 core: the buildbot's port of shadPS4, for 64-bit Windows and Linux alone (none for Quest), with no save states; many games do not start",
	},
	# RetroXR's build of libretro's Vita3K port (CoreSources): the rear touchpad on
	# a pointer of its own. Firmware and the Vita's storage live in
	# system/vita3k/vita3k/ (docs/dev/psvita.md).
	"psvita": {
		"core": "vita3k",
		"why":  "The only PS Vita core: RetroXR's build of Vita3K, front and rear touch at once, no save states (so no rewind or netplay), and untested on Quest",
	},

	# ── Nokia ────────────────────────────────────────────────────────────────
	# EKA2L1's libretro port. It runs nothing until a phone's firmware is in its own
	# folder (docs/dev/ngage.md).
	"symbian": {
		"core": "eka2l1",
		"why":  "The only Symbian and N-Gage core: needs a dump of the phone's firmware, has no save states (so no rewind or netplay), and is untested on Quest",
	},

	# ── Microsoft ────────────────────────────────────────────────────────────
	# directxbox declares the system too, and is a stub that boots nothing. xemu
	# is RetroXR's own port, published from its own repository (see CoreSources):
	# the buildbot has never built one.
	"xbox": {
		"core": "xemu",
		"why":  "The only Xbox core that runs a game: RetroXR's libretro port of xemu, experimental, with no save states",
	},
	# Xenia Edge's libretro port, as the buildbot builds it. No firmware; its saves,
	# title updates and DLC live in system/xenia_edge/Xenia-Edge/content/.
	"xbox360": {
		"core": "xenia_edge",
		"why":  "The Xbox 360 core with a build: the buildbot's port of Xenia Edge, with no save states (so no rewind or netplay), and untested on Quest",
	},

	# ── SNK ──────────────────────────────────────────────────────────────────
	"neogeocd": {
		"core": "neocd",
		"why":  "The only Neo Geo CD core here",
	},
	"ngp": {
		"core": "mednafen_ngp",
		"why":  "More complete than RACE, and cheap on both platforms",
	},
	# The Colors are tiles of their own, run by the same cores for the same
	# reasons, so each entry is its parent's.
	"ngpc": {
		"core": "mednafen_ngp",
		"why":  "More complete than RACE, and cheap on both platforms",
	},
	"wonderswan": {
		"core": "mednafen_wswan",
		"why":  "The only WonderSwan core here (upstream renamed it Beetle Cygne)",
	},
	"wonderswancolor": {
		"core": "mednafen_wswan",
		"why":  "The only WonderSwan core here (upstream renamed it Beetle Cygne)",
	},

	# ── Home computers ───────────────────────────────────────────────────────
	"msx": {
		"core": "bluemsx",
		"why":  "The widest machine coverage of the MSX cores, and it reaches ColecoVision, SG-1000 and SVI too",
	},
	"pc98": {
		"core": "np2kai",
		"why":  "The maintained Neko Project fork",
	},
	"pc88": {
		"core": "quasi88",
		"why":  "The only PC-88 core here",
	},
	"x68000": {
		"core": "px68k",
		"why":  "The only X68000 core here",
	},
	"fmtowns": {
		"core": "geartowns",
		"why":  "Swaps CDs and disks while it runs, and knows the TOWNS' own keyboard and pads",
	},
	"amstradcpc": {
		"core": "cap32",
		"why":  "More complete and better maintained than CrocoDS",
	},
	"zxspectrum": {
		"core": "fuse",
		"why":  "The only ZX Spectrum core here",
	},
	"zx81": {
		"core": "81",
		"why":  "The only ZX81 core here",
	},
	"vic20": {
		"core": "vice_xvic",
		"why":  "The VICE build for the VIC-20, and the only VIC-20 core here",
	},
	"apple2": {
		"core": "applewin",
		"why":  "The Apple IIe itself with its Disk II card, and the only Apple II core here",
	},
	"commodore_c128": {
		"core": "vice_x128",
		"why":  "The VICE build for the C128 (its MMU, the 80-column VDC, the Z80), and the only C128 core here",
	},
	"c64": {
		"core": "vice_x64sc",
		"why":  "The cycle-accurate VICE build; plain x64 trades that accuracy for speed neither platform needs",
	},
	"amiga": {
		"core": "puae",
		"why":  "The maintained UAE port, and it covers CD32 and CDTV from the same download",
	},
	"dos": {
		"core": "dosbox_pure",
		"why":  "Boots a game straight from its archive with no mount script, which is the only DOS core that suits a room with no keyboard",
	},
	"win": {
		"core": "dosbox_pure",
		"why":  "The one DOSBox that boots an installed Windows 9x from a disk image it makes itself (Boot and Install New Operating System)",
	},
	"win3x": {
		"core": "dosbox_pure",
		"why":  "Runs Windows 3.x from its floppies or an installed disk image, with the same install flow as Windows 9x",
	},
	"win9x": {
		"core": "dosbox_pure",
		"why":  "Installs Windows 95/98/ME from the disc onto a disk image of its own, and boots it again later",
	},

	# ── Arcade ───────────────────────────────────────────────────────────────
	# One tile for every MAME and FinalBurn core (docs/dev/arcade.md). FinalBurn Neo is the
	# default on desktop: it works with the least setup (its sets are self-contained, the
	# QSound DSP and the BIOS sets it needs are built in or optional) and starts a game the
	# player drops in at once. MAME runs more sets but is picky about its romset version and
	# its device ROMs (a CPS-2 game wants qsound.zip); it is one pick away on the System tab.
	# FinalBurn Neo is also the only core vetted for netplay rollback (NetplayCores).
	"arcade": {
		"core":    "fbneo",
		"why":     "FinalBurn Neo — the most games that start the moment you drop them in, with the least romset fuss",
		"android": "mame2003_plus",
		"why_android": "Current MAME is far past a phone SoC's budget; 2003-Plus is the tuned ARM set and covers the arcade era this room is built around",
	},
}


## Whether this platform reads the `android` override. Quest is the only Android
## target, so the OS name is the whole test.
static func _is_mobile() -> bool:
	return OS.get_name() == "Android"


## The recommended core_name for a system on THIS platform, or "" when we have
## no opinion.
static func core_for(systemid: String) -> String:
	var entry: Dictionary = RECOMMENDED.get(systemid, {})
	if entry.is_empty():
		return ""
	if _is_mobile():
		var mobile := str(entry.get("android", ""))
		if not mobile.is_empty():
			return mobile
	return str(entry.get("core", ""))


static func is_recommended(systemid: String, core_name: String) -> bool:
	return not core_name.is_empty() and core_for(systemid) == core_name


## Every core this platform recommends, deduplicated, in table order.
##
## Deduplicated because the mapping is one core per SYSTEM, not per core: Genesis
## Plus GX is the pick for five Sega machines and Dolphin for two Nintendo ones,
## and a download-all built from the raw values would fetch each of them over
## again for every system it serves.
static func core_names() -> PackedStringArray:
	var names := PackedStringArray()
	for systemid: String in RECOMMENDED:
		var pick := core_for(systemid)
		if not pick.is_empty() and not names.has(pick):
			names.append(pick)
	return names


## Move the recommended entry to the front of a list of Dictionaries, leaving
## every other entry in the order it arrived. A partition rather than a
## sort_custom: Array.sort_custom is not stable, so ranking only by
## recommended-ness would shuffle the rest of the list arbitrarily.
static func first(systemid: String, entries: Array, key: String = "core_name") -> Array:
	var pick := core_for(systemid)
	if pick.is_empty():
		return entries
	var head: Array = []
	var tail: Array = []
	for e: Dictionary in entries:
		if str(e.get(key, "")) == pick:
			head.append(e)
		else:
			tail.append(e)
	return head + tail
