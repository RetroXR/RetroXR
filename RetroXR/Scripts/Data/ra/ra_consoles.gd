## RaConsoles — project systemid to RetroAchievements console id.
##
## rcheevos needs the console id before it can hash content: the hash rules are
## per-console (the iNES header is skipped for NES, N64 ROMs are byte-order
## normalised, disc images have their data track extracted), so passing the wrong
## id produces a hash that matches nothing on the server.
##
## A single map rather than an @export on each of the 76 SystemInfo resources —
## the same call RommPlatforms.SLUG_MAP makes for RomM's platform slugs.
##
## A system absent from this map, or mapped to 0, has no RetroAchievements
## equivalent and simply runs without achievements. That is the correct outcome
## for the home computers and the formats RA has no console page for; it is not a
## gap to be filled in with the nearest guess, because a wrong id means every
## hash for that system silently fails to resolve.
class_name RaConsoles


## Values are RC_CONSOLE_* from rcheevos/include/rc_consoles.h (v12.4.0).
const CONSOLE_MAP := {
	# Nintendo
	"nes": 7,                     # RC_CONSOLE_NINTENDO
	"famicom": 7,                 # the same console to RetroAchievements
	"fds": 81,                    # RC_CONSOLE_FAMICOM_DISK_SYSTEM
	"snes": 3,               # RC_CONSOLE_SUPER_NINTENDO
	"n64": 2,             # RC_CONSOLE_NINTENDO_64
	"gc": 16,               # RC_CONSOLE_GAMECUBE
	"wii": 19,                    # RC_CONSOLE_WII
	"gb": 4,                # RC_CONSOLE_GAMEBOY
	"gbc": 6,               # RC_CONSOLE_GAMEBOY_COLOR
	"gba": 5,        # RC_CONSOLE_GAMEBOY_ADVANCE
	"nds": 18,                    # RC_CONSOLE_NINTENDO_DS
	"virtualboy": 28,            # RC_CONSOLE_VIRTUAL_BOY
	"pokemini": 24,           # RC_CONSOLE_POKEMON_MINI

	# Sega
	"mastersystem": 11,          # RC_CONSOLE_MASTER_SYSTEM
	"genesis": 1,              # RC_CONSOLE_MEGA_DRIVE
	"segacd": 9,                 # RC_CONSOLE_SEGA_CD
	"sega32x": 10,               # RC_CONSOLE_SEGA_32X
	"saturn": 39,            # RC_CONSOLE_SATURN
	"dreamcast": 40,              # RC_CONSOLE_DREAMCAST
	"gamegear": 15,              # RC_CONSOLE_GAME_GEAR
	"sg-1000": 33,                 # RC_CONSOLE_SG1000
	"sega_pico": 68,              # RC_CONSOLE_PICO

	# Sony
	"psx": 12,            # RC_CONSOLE_PLAYSTATION
	"ps2": 21,           # RC_CONSOLE_PLAYSTATION_2
	"psp": 41,   # RC_CONSOLE_PSP

	# NEC
	"tg16": 8,               # RC_CONSOLE_PC_ENGINE
	"tg-cd": 76,           # RC_CONSOLE_PC_ENGINE_CD
	# RetroAchievements files SuperGrafx titles under the PC Engine console.
	"supergrafx": 8,              # RC_CONSOLE_PC_ENGINE
	"pcfx": 49,                  # RC_CONSOLE_PCFX
	"pc88": 47,                  # RC_CONSOLE_PC8800
	"pc98": 48,                  # RC_CONSOLE_PC9800

	# Atari
	"atari2600": 25,             # RC_CONSOLE_ATARI_2600
	"atari5200": 50,             # RC_CONSOLE_ATARI_5200
	"atari7800": 51,             # RC_CONSOLE_ATARI_7800
	"atarilynx": 13,             # RC_CONSOLE_ATARI_LYNX
	"atarijaguar": 17,           # RC_CONSOLE_ATARI_JAGUAR
	"atarijaguarcd": 77,              # RC_CONSOLE_ATARI_JAGUAR_CD
	"atarist": 36,               # RC_CONSOLE_ATARI_ST

	# Other consoles and handhelds
	"3do": 43,                    # RC_CONSOLE_3DO
	"cdi": 42,                    # RC_CONSOLE_CDI
	"colecovision": 44,           # RC_CONSOLE_COLECOVISION
	"intellivision": 45,          # RC_CONSOLE_INTELLIVISION
	"vectrex": 46,                # RC_CONSOLE_VECTREX
	"odyssey2": 23,               # RC_CONSOLE_MAGNAVOX_ODYSSEY2
	"channelf": 57,              # RC_CONSOLE_FAIRCHILD_CHANNEL_F
	"arcadia": 73,                # RC_CONSOLE_ARCADIA_2001
	"neogeocd": 56,             # RC_CONSOLE_NEO_GEO_CD
	"ngp": 14,         # RC_CONSOLE_NEOGEO_POCKET
	"ngpc": 14,        # the same console to RetroAchievements
	"wonderswan": 53,             # RC_CONSOLE_WONDERSWAN
	"wonderswancolor": 53,        # the same console to RetroAchievements
	"supervision": 63,            # RC_CONSOLE_SUPERVISION
	"megaduck": 69,              # RC_CONSOLE_MEGADUCK
	"gameandwatch": 60,    # RC_CONSOLE_GAME_AND_WATCH
	"uzebox": 80,                 # RC_CONSOLE_UZEBOX

	# Arcade. The one cabinet, and Neo Geo (its sets are arcade sets), are the one RA console.
	"arcade": 27,                 # RC_CONSOLE_ARCADE
	"neogeo": 27,                 # RC_CONSOLE_ARCADE — MVS/AES sets live here

	# Home computers
	"c64": 30,          # RC_CONSOLE_COMMODORE_64
	"vic20": 34,        # RC_CONSOLE_VIC20
	"amiga": 35,        # RC_CONSOLE_AMIGA
	"apple2": 38,               # RC_CONSOLE_APPLE_II
	"amstradcpc": 37,                    # RC_CONSOLE_AMSTRAD_PC
	"msx": 29,                    # RC_CONSOLE_MSX
	"zx81": 31,                   # RC_CONSOLE_ZX81
	"zxspectrum": 59,            # RC_CONSOLE_ZX_SPECTRUM
	"x1": 64,               # RC_CONSOLE_SHARPX1
	"x68000": 52,           # RC_CONSOLE_X68K
	"dos": 26,                    # RC_CONSOLE_MS_DOS

	# Fantasy consoles and calculators
	"tic80": 65,                  # RC_CONSOLE_TIC80
	"ti_83": 79,                  # RC_CONSOLE_TI83
}

## Systems RetroAchievements has no console page for. Listed rather than merely
## absent so the next person to add a cabinet can see these were considered:
##   amigacd32, cdtv  — RA tracks Amiga only as floppy-based Amiga
##   atari800, commodore_c128, spectravideo, n64dd
##   satellaview, sufami_turbo — RA hashes these into SNES subsets, not a console
##   chip_8, pico8, scummvm    — no RA console
##   win, win3x, win9x — RA has no Windows console (it has MS-DOS, which is `dos`)
##   xbox — rcheevos reserves RC_CONSOLE_XBOX (22) but RA has no sets and no hash
##          for it, and xemu publishes no memory map for one to read
##   psvita — RA has no console for it, and vita3k publishes no memory map
##          (memory_descriptors false)
##   symbian — RA has no N-Gage console, and eka2l1 publishes no memory map
##   ps4, loopy, vflash, gamecom, pippin — no RC_CONSOLE_* for any of them
##   ps3, xbox360 — RA has no console for either, and neither core publishes
##          a memory map (rpcs3 and xenia_edge both say memory_descriptors false)
const UNSUPPORTED := [
	"amigacd32", "cdtv", "atari800", "commodore_c128", "spectravideo",
	"n64dd", "satellaview", "sufami", "chip_8", "pico8", "scummvm", "xbox", "win", "win3x", "win9x",
	"ps3", "xbox360", "psvita", "symbian",
	"ps4", "loopy", "vflash", "gamecom", "pippin",
]


## RC_CONSOLE_* for a systemid, or 0 when RetroAchievements has no equivalent.
static func for_systemid(systemid: String) -> int:
	if systemid.is_empty():
		return 0
	return int(CONSOLE_MAP.get(SystemIds.canonical(systemid), 0))


## True when this system can take part in RetroAchievements at all.
static func is_supported(systemid: String) -> bool:
	return for_systemid(systemid) > 0
