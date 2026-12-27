## SystemMakers — who made each system, for grouping the menu's system grids.
##
## A hundred and fifty tiles in one alphabetical run is a wall; the same tiles
## under ten headings is a shelf. A system's maker is the company a player
## would look for it under (the Famicom Disk System is Nintendo's, the 32X
## Sega's, and so is the Dreamcast's VMU), and four headings are not companies
## at all, because that is how those things are thought of: Arcade (a board is
## an arcade machine whoever built it: Sega's Model 3 is under Arcade), Computers,
## Games and Engines (a core that IS a game, or runs one family of them), and
## Other for the remaining consoles, toys and players.
##
## The shipped table is the base; a mod's platform names its own maker
## (ModApi.register_platform, `maker`). A system in neither is "other", so a
## new systemid still shows -- `spawn_menu_tests` fails on a shipped one left out.
class_name SystemMakers
extends RefCounted

const OTHER := "other"

## maker id -> the heading drawn for it. In menu order.
const LABELS := {
	"nintendo": "Nintendo",
	"sega": "Sega",
	"sony": "Sony",
	"microsoft": "Microsoft",
	"atari": "Atari",
	"nec": "NEC",
	"snk": "SNK",
	"arcade": "Arcade",
	"computers": "Computers",
	"engines": "Games and Engines",
	OTHER: "Other",
}

const _MAKERS := {
	# Nintendo
	"nes": "nintendo", "famicom": "nintendo", "fds": "nintendo", "snes": "nintendo",
	"satellaview": "nintendo", "sufami": "nintendo", "n64": "nintendo", "n64dd": "nintendo",
	"gc": "nintendo", "wii": "nintendo", "wiiu": "nintendo", "gb": "nintendo",
	"gbc": "nintendo", "gba": "nintendo", "ereader": "nintendo", "nds": "nintendo",
	"3ds": "nintendo", "n3ds": "nintendo", "virtualboy": "nintendo", "pokemini": "nintendo",
	"gameandwatch": "nintendo", "amiibo": "nintendo", "dmg07": "nintendo",
	"gbprinter": "nintendo",
	# Sega
	"sg-1000": "sega", "mastersystem": "sega", "genesis": "sega", "segacd": "sega",
	"sega32x": "sega", "saturn": "sega", "dreamcast": "sega", "gamegear": "sega",
	"sega_pico": "sega", "vmu": "sega",
	# Sony
	"psx": "sony", "ps2": "sony", "ps3": "sony", "ps4": "sony", "psp": "sony", "psvita": "sony",
	"pocketstation": "sony",
	# Microsoft
	"xbox": "microsoft", "xbox360": "microsoft",
	# Atari
	"atari2600": "atari", "atari5200": "atari", "atari7800": "atari",
	"atarijaguar": "atari", "atarijaguarcd": "atari", "atarilynx": "atari",
	# NEC
	"tg16": "nec", "tg-cd": "nec", "supergrafx": "nec", "pcfx": "nec",
	# SNK
	"neogeo": "snk", "neogeocd": "snk", "ngp": "snk", "ngpc": "snk",
	# Arcade boards and cabinets, whoever built them
	"arcade": "arcade", "mame": "arcade", "fbneo": "arcade", "hbmame": "arcade",
	"naomi": "arcade", "naomi2": "arcade", "atomiswave": "arcade", "model1": "arcade",
	"hikaru": "arcade", "lindbergh": "arcade", "daphne": "arcade", "dice": "arcade",
	"model2": "arcade", "model3": "arcade", "laserdisc": "arcade",
	# Home computers
	"amiga": "computers", "amigacd32": "computers", "cdtv": "computers",
	"c64": "computers", "commodore_c128": "computers", "vic20": "computers",
	"amstradcpc": "computers", "amstrad_pcw": "computers", "apple2": "computers",
	"atari800": "computers", "atarist": "computers", "dos": "computers", "win": "computers", "win3x": "computers", "win9x": "computers",
	"msx": "computers", "pc88": "computers", "pc98": "computers", "x1": "computers",
	"x68000": "computers", "fmtowns": "computers", "zx81": "computers",
	"zxspectrum": "computers", "spectravideo": "computers", "commander_x16": "computers",
	"rp6502": "computers", "ti_83": "computers", "symbian": "computers",
	"bbcmicro": "computers", "commodore_c64_supercpu": "computers",
	"commodore_c64dtv": "computers", "commodore_cbm2": "computers",
	"commodore_cbm5x0": "computers", "commodore_pet": "computers", "plus4": "computers",
	"ep128": "computers", "galaksija": "computers", "macintosh": "computers",
	"moto": "computers", "p2000t": "computers", "pcxt": "computers",
	"samcoupe": "computers", "palm": "computers", "eternal": "computers",
	"rvvm": "computers", "ibm_pc": "computers", "pc386": "computers",
	# A core that is one game, or one engine's games, or a fantasy console.
	"chip_8": "engines", "pico8": "engines", "tic80": "engines", "scummvm": "engines",
	"openbor": "engines", "2048": "engines", "anarch": "engines", "bgdi": "engines",
	"bomberman": "engines", "chailove": "engines", "craft": "engines", "cruzes": "engines",
	"dinothawr": "engines", "doom": "engines", "doom3": "engines", "doukutsu-rs": "engines",
	"duke3d": "engines", "gong": "engines", "jumpnbump": "engines", "lowresnx": "engines",
	"nxengine": "engines", "onscripter": "engines", "onsyuri": "engines",
	"openlara": "engines", "puzzlescript": "engines", "quake": "engines",
	"quake3": "engines", "quake_2": "engines", "sdlpal": "engines",
	"superbroswar": "engines", "syobonaction": "engines", "wolfenstein": "engines",
	"xrick": "engines", "zmachine": "engines", "uw8": "engines", "uxn": "engines",
	"wasm4": "engines", "vircon32": "engines", "vaporspec": "engines",
	"native32": "engines", "j2me": "engines", "makecode_arcade": "engines",
	# The phone and dictionary app runtimes, J2ME's neighbors.
	"jra": "engines", "lavax": "engines", "mrp": "engines", "snowfish": "engines",
	"vxp": "engines", "zmaee": "engines",
	# Everything else: other makers' consoles, toys to life, engines.
	"3do": OTHER, "cdi": OTHER, "colecovision": OTHER, "intellivision": OTHER,
	"odyssey2": OTHER, "vectrex": OTHER, "channelf": OTHER, "arcadia": OTHER,
	"wonderswan": OTHER, "wonderswancolor": OTHER, "supervision": OTHER,
	"megaduck": OTHER, "supracan": OTHER, "playdia": OTHER, "hyperscan": OTHER,
	"loopy": OTHER, "vflash": OTHER, "gamecom": OTHER, "pippin": OTHER,
	"gametank": OTHER, "uzebox": OTHER, "coolbar": OTHER, "wenquxing": OTHER,
	"omicron": OTHER, "anygm": OTHER, "disneyinfinity": OTHER,
	"legodimensions": OTHER, "skylanders": OTHER,
	"arduboy": OTHER, "dingoo-a320": OTHER, "epochcv": OTHER, "scv": OTHER,
	"jollycv": OTHER, "nuon": OTHER, "piece": OTHER, "spmp8000": OTHER,
	"tamagotchi": OTHER, "bbk": OTHER, "gam4980": OTHER, "taylor": OTHER, "mess": OTHER,
	# Players and tools, which are not machines at all.
	"game_music": OTHER, "music": OTHER, "movie": OTHER, "internet_radio": OTHER,
	"redbook": OTHER, "video_processor": OTHER, "video_capture": OTHER, "adv_test_core": OTHER,
}

## systemid -> maker id, for platforms a mod registered. systemid -> mod in _owners.
static var _mod_makers: Dictionary = {}
static var _owners: Dictionary = {}


## The maker id a system is grouped under. Never empty.
static func maker_of(systemid: String) -> String:
	if _mod_makers.has(systemid):
		return _mod_makers[systemid]
	return _MAKERS.get(systemid, OTHER)


## True when the shipped table names this system (not a mod's, not the fallback).
static func is_listed(systemid: String) -> bool:
	return _MAKERS.has(systemid)


static func label_of(maker: String) -> String:
	return LABELS.get(maker, LABELS[OTHER])


## Maker ids in the order their headings are shown.
static func order() -> Array:
	return LABELS.keys()


## Name a mod platform's maker. Returns "" or why it was refused. A maker that
## is not one of LABELS is refused rather than filed under Other: a typo would
## otherwise put a console where its author never looks for it.
static func register_mod_maker(systemid: String, maker: String, mod_id: String) -> String:
	if not LABELS.has(maker):
		return "unknown maker '%s' (one of: %s)" % [maker, ", ".join(LABELS.keys())]
	_mod_makers[systemid] = maker
	_owners[systemid] = mod_id
	return ""


static func drop_mod(mod_id: String) -> void:
	for systemid: String in _owners.keys():
		if _owners[systemid] == mod_id:
			_owners.erase(systemid)
			_mod_makers.erase(systemid)
