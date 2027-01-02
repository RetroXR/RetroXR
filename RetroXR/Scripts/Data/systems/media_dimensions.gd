## MediaDimensions — per-system physical media data (cartridge sizes, disc
## diameters) plus the scraped label-art loader shared by RetroCartridge and
## RetroDisc. Single source of truth for "which systems use discs" and how big
## each system's media is. Sizes are real-world approximations in metres.
class_name MediaDimensions
extends RefCounted

## The e-Reader card, and there is only one.
##
## An earlier version of this file carried a second, landscape shape and chose
## between them per card -- first from the strip layout, then from the aspect of
## the scraped scan. Both were wrong, and the second was worse: a card scraped
## mid-session changed shape under the player. Every card in the No-Intro set is
## a portrait trading card, so the size is a constant and the strip layout says
## only which EDGES are coded.
const CARD_SIZE_EREADER := Vector3(0.063, 0.088, 0.0008)


## Cartridge dimensions: systemid -> Vector3(width, height, thickness).
## Axes match cartridge.tscn (label faces +Z). Unlisted systems fall back to
## the generic scene size via cart_size().
const CART_SIZES: Dictionary = {
	"nes":              Vector3(0.120, 0.134, 0.017),   # the cartridge model's shell (nes_cart.glb), measured
	# The HVC cartridge is much squatter than the NES-005 beside it. Estimated
	# from photographs scaled against the console's 150 mm depth; no dimensioned
	# drawing was found.
	"famicom":          Vector3(0.110, 0.070, 0.017),
	"snes":        Vector3(0.1355, 0.087, 0.02015),  # the cartridge model's shell, caliper-measured
	"n64":      Vector3(0.116, 0.0766, 0.0185),  # the cartridge model's shell
	"gb":         Vector3(0.057, 0.065, 0.0075),  # the cartridge model's shell
	# A Game Boy Color cartridge is the same DMG-shaped shell (the notch is the
	# only difference), and spawns as the same model.
	"gbc":        Vector3(0.057, 0.065, 0.0075),
	# The cartridge model's shell (gba_cart.glb, 60 x 35 x 9 mm over the grip), so
	# the body is not squashed per axis: the laser-scanned console slot it seats in
	# is 61 x 7.85 mm, which a 9 mm grip clears only because it stands above it.
	"gba": Vector3(0.060, 0.035, 0.009),
	# The cartridge model's shell (genesis_cart.glb, a caliper-measured US cart), so
	# the per-axis fit is 1:1. The 32X's `connector` is derived from this height.
	"genesis":       Vector3(0.108, 0.067, 0.017),
	# A Storyware book closed (RetroXR-models sega/pico/cart): 182 wide, 225 to its tab, 14 thick.
	"sega_pico":     Vector3(0.182, 0.225, 0.0143),
	# A JAMMA arcade board (arcade_board.tscn, baked by DevTools/gen/gen_arcade_board.gd):
	# a bare PCB, 200 mm across the comb edge, 300 mm to insert, 35 mm over its
	# tallest part. Real boards were every size, so this is one that stands for
	# them all. The 111 mm comb (28 contacts a side at 3.96 mm) sits in the edge.
	"arcade":        Vector3(0.200, 0.300, 0.035),
	# The Neo Geo MVS cassette (neogeo_cart.tscn): the edge connector is documented (240
	# contacts, about 152 mm), the shell's 200 x 130 x 22 mm is an ESTIMATE.
	"neogeo":        Vector3(0.200, 0.130, 0.022),
	# The NAOMI ROM cartridge: the case's foot is 254.6 x 125.8 (Sega Retro's scans), its height 20 is
	# an estimate (the models repo's sega/naomi/cart, whose frame this is: its long side along X, its
	# label +Z). It lies flat on the board, label up, its long side front to back (the NAOMI bay's
	# CartSeat is turned for it); the NAOMI 2 takes the same carts.
	"naomi":         Vector3(0.2546, 0.1258, 0.020),
	"naomi2":        Vector3(0.2546, 0.1258, 0.020),
	# The Atomiswave's cartridge (the models repo's sammy/atomiswave/cart, whose frame this is: across its label X,
	# up from its connector edge Y, the label +Z): 98.3 x 91.5 x 24.1. It lies label up in the board's well, its
	# connector toward the board's right (the Atomiswave bay's CartSeat is turned for it).
	"atomiswave":    Vector3(0.0983, 0.0915, 0.0241),
	# The laserdisc and discrete-logic cabinets take the bare board (their real discs and
	# shells are not modelled yet), so they stand the same size in the bay.
	"daphne":        Vector3(0.200, 0.300, 0.035),
	"dice":          Vector3(0.200, 0.300, 0.035),
	# A 32X game is a Mega Drive cartridge -- same shell, same slot, and it goes
	# into the 32X's own slot the way a plain cart goes into the console's. Listed
	# so it is not handed CART_SIZE_DEFAULT, which is a different shape entirely
	# and made the 32X's slot the wrong size for what stands in it. The size is
	# the cartridge model's shell (sega32x_cart.glb), so the per-axis fit is 1:1.
	"sega32x":         Vector3(0.1128, 0.073, 0.017),
	"atari2600":       Vector3(0.08255, 0.0984, 0.0198),  # the cartridge model's shell
	"atari5200":       Vector3(0.108, 0.104, 0.021),   # squarer, wider shell than the 2600 cart
	"vectrex":         Vector3(0.0748, 0.072, 0.0214),  # the cartridge model's shell (RetroXR-models)
	"virtualboy":      Vector3(0.065, 0.054, 0.006),   # VB cart, measured off the model
	"nds":              Vector3(0.033, 0.035, 0.0038),  # the card model's shell, caliper-measured
	# The 3DS card is the DS body plus a 2 mm tab on one side at the top.
	"n3ds":              Vector3(0.035, 0.035, 0.0038),
	"atarilynx":       Vector3(0.073, 0.086, 0.006),   # Lynx card
	"gamegear":        Vector3(0.068, 0.047, 0.012),
	"wonderswan":       Vector3(0.048, 0.052, 0.008),
	"wonderswancolor":  Vector3(0.048, 0.052, 0.008),   # the same cartridge shell
	"ngp":   Vector3(0.048, 0.052, 0.008),
	"ngpc":  Vector3(0.048, 0.052, 0.008),              # the same cartridge shell
	"n64dd":    Vector3(0.10025, 0.10165, 0.0100),  # 64DD magnetic disk: the disk model's own, so it loads at scale 1
	# The 8M Memory Pack, which is NOT a Super Famicom cartridge -- it is a small
	# pack that goes into a well in the top of the BS-X cart and stands proud of
	# it. Approximate: proportioned from photographs against the SFC shell it
	# slots into, not measured off one. Without an entry it took CART_SIZE_DEFAULT
	# and arrived nearly as big as the cartridge carrying it.
	"satellaview":      Vector3(0.062, 0.042, 0.011),
	# A Sufami Turbo cartridge is a small one -- nearer the 8M pack above than the
	# Super Famicom cart it plugs in behind. Without an entry it took
	# CART_SIZE_DEFAULT, a 100 mm slab, and the adapter has to hold TWO side by
	# side: at that size they do not fit in the unit at all, so the fallback was
	# not merely untuned here, it was load-bearing geometry.
	"sufami":     Vector3(0.055, 0.045, 0.012),
	"pokemini":     Vector3(0.022, 0.033, 0.007),
	# RetroXR-models watara/supervision/cart and welback/mega-duck/cart: the case with its board's edge.
	"supervision":      Vector3(0.05684, 0.0584, 0.0106),
	"megaduck":         Vector3(0.054, 0.0629, 0.007835),
	"gamecom":          Vector3(0.041, 0.0398, 0.010905),   # tiger/gamecom/cart
	# UMD caddy — square footprint, thin. RetroUMD builds its shell straight off
	# this; without an entry it would fall back to CART_SIZE_DEFAULT (10x8 cm) and
	# hand out a caddy ~40% too big. Note the PSP appears in DISC_DIAMETERS too:
	# that is the bare platter sealed inside, this is the caddy you actually hold.
	"psp": Vector3(0.064, 0.064, 0.0042),
	# The PS Vita game card: 22 x 30 x 2 mm (consolemods.org's cartridge table),
	# not measured off a card here.
	"psvita": Vector3(0.022, 0.030, 0.002),
	# An N-Gage game card is a MultiMediaCard: 24 x 32 x 1.4 mm (the MMC standard).
	"symbian": Vector3(0.024, 0.032, 0.0014),
	# Neither took a cartridge: a TI-83 program came over the link cable, and a Coolbar phone read its games off a memory
	# card. The calculator's is a card of the game's own size; the phone's is a microSD (docs/dev/ti83.md, coolbar.md).
	"ti_83": Vector3(0.016, 0.022, 0.004),
	"coolbar": Vector3(0.011, 0.015, 0.001),
	# The Arcadia 2001's short shell (RetroXR-models emerson/arcadia-2001/cart).
	"arcadia": Vector3(0.0932, 0.0976, 0.020),
	# RetroXR-models: funtech/super-acan/cart, clydeware/gametank/cart, and the SD card
	# the Uzebox reads its games from (uzebox/uzebox/sd-card).
	"supracan": Vector3(0.1218, 0.0894, 0.0231),
	"gametank": Vector3(0.060, 0.05696, 0.01615),
	"uzebox": Vector3(0.024, 0.032, 0.0021),
	# RetroXR-models: casio/loopy/cart, its bowed face included.
	"loopy": Vector3(0.1175, 0.10018, 0.01658),
	# A dotcode card, which is a trading card: every e-Reader card is the same
	# portrait 63 x 88 mm stock, Nintendo's own series and the Pokemon-e TCG
	# cards alike. Nominal, not measured off a card.
	"ereader":          CARD_SIZE_EREADER,
}

## Generic cartridge size (the original cartridge.tscn values) for systems
## without an entry above.
const CART_SIZE_DEFAULT := Vector3(0.10, 0.08, 0.015)

## The Super Famicom shell, which Japan, Europe and Australia shared
## (SnesCartShell.BODY_SFC): the model's own, caliper-measured, 20 mm over the rear
## ribs. The "snes" row above is the North American shell.
const CART_SIZE_SFC := Vector3(0.128, 0.0875, 0.020)

## The clear Game Boy Color-only shell (GbcCartShell): the model's own,
## caliper-measured, 9 mm over its raised head (the body is 7.2). The "gb" and
## "gbc" rows above are the Game Boy shell, which dual-mode games came in too.
const CART_SIZE_GBC := Vector3(0.057, 0.065, 0.009)

## The 3.5-inch disk: 90 mm across, 94 mm deep, 3.3 mm thick — the real thing.
## One constant rather than a row per system, because every machine below that is
## not in FLOPPY_525_SYSTEMS loaded from the same disk. Axes match a cartridge: the
## paper label faces +Z (the shutter is on +Y; see _apply_floppy_shell).
const FLOPPY_SIZE := Vector3(0.090, 0.094, 0.0033)

## The 5.25-inch disk: a 133.3 mm square jacket, 1.6 mm thick (ECMA-70; the
## standard bounds the thickness at 1.2..2.1). The paper label faces +Z like the
## 3.5-inch disk's, but this disk is printed the other way up: its label strip runs
## across the +Y edge and the head window is toward -Y, on the edge that goes into
## the drive first. That is how the jacket is drawn in ECMA-70, and how
## ScreenScraper's support-2D template draws it.
const FLOPPY_525_SIZE := Vector3(0.1333, 0.1333, 0.0016)

## Amstrad's 3-inch compact floppy disc (RetroXR-models amstrad/cpc/disc-cf2): a rigid case 80 mm
## across, 100 deep, 5 thick. The label is toward -Y and the head window toward +Y, the edge that
## goes into the drive first, as on the 3.5-inch disk.
const FLOPPY_3_SIZE := Vector3(0.080, 0.100, 0.005)

## Floppy systems whose disk was the 5.25-inch one, out of FLOPPY_SYSTEMS below.
## Each is checked against ScreenScraper (2026-10-20), whose support-2D art draws a
## game's disk on a template of its kind: every disk title surveyed for these
## machines is on the 5.25-inch template, the PC-88 three of four. The
## Commodore 128 has no system of its own there; its disks are the C64's, 1541 and
## 1571 images filed under the C64.
##
## Left on the 3.5-inch disk, and why: DOS is mixed (11 titles on 5.25, 7 on 3.5,
## and CDs), the X1 has no disk art there at all. The PC-98 is mostly 3.5 there (13
## of 18), and is here for its machine: the PC-9801RX2's two drives are 5.25-inch. The VIC-20 is here for its 1540/1541's disks; its cartridges and tapes are
## MediaForm.EXTENSIONS' own rows.
const FLOPPY_525_SYSTEMS: Dictionary = {
	"apple2": true,
	"atari800": true,
	"c64": true,
	"commodore_c128": true,
	"vic20": true,
	"pc88": true,
	"pc98": true,
	"x68000": true,
}

## Systems whose media is a SHUTTERED DISK rather than a cartridge -- a sliding
## metal cover over a head window, and a shell that goes into a slot rather than
## onto a connector.
##
## This is every platform the PC tower is hardware for (SystemModelRegistry's
## _SHARED_TOWER_PLATFORMS) except scummvm, win and win9x, whose games shipped on CD and
## which appear in DISC_DIAMETERS above, plus the C64, the VIC-20, the C128, the Atari 800XL,
## the 520ST, the MSX and the PC-9801, whose disks go in drives of their own. Listed rather than derived for the reason the registry
## lists them too: this is a const table and SystemInfo is a loaded resource, so a
## new computer system has to be added here as well as given its .tres.
##
## Not every one of them really used a floppy — a VIC-20 took cartridges, a ZX81 a
## cassette — but the tower is already an admitted stand-in for twenty-two machines,
## and a floppy is the medium it has drives for. The ones whose disk was the
## 5.25-inch one are FLOPPY_525_SYSTEMS above, and go in the tower's 5.25-inch
## drive; the rest share the 3.5-inch disk.
const FLOPPY_SYSTEMS: Dictionary = {
	# Not PC media, and not the tower's: a 64DD disk and a Famicom Disk System
	# disk are both shuttered magnetic disks that slide into a drive, and both
	# are loaded label-up with the shutter leading. Without an entry here they
	# spawn as moulded cartridges with a connector edge, and a drive that pulls
	# the shutter in first would appear to be swallowing them backwards.
	"n64dd": true,
	"fds": true,
	"apple2": true,
	"atari800": true,
	"atarist": true,
	"amiga": true,
	"commodore_c128": true,
	"c64": true,
	"vic20": true,
	"amstradcpc": true,
	"dos": true,
	# Windows 3.x came on floppies; Windows 95/98/ME and Windows itself came on a CD
	# (DISC_DIAMETERS below), the way scummvm does.
	"win3x": true,
	"msx": true,
	"pc88": true,
	"pc98": true,
	"x1": true,
	"x68000": true,
	"spectravideo": true,
	"amstrad_pcw": true,
	"commander_x16": true,
	"rp6502": true,
}

## Disc diameters: systemid -> diameter in metres. Doubles as the disc-system
## set — a systemid present here spawns a RetroDisc instead of a cartridge.
## (tg16 stays a cartridge: its HuCard — the CD add-on is tg-cd.)
const DISC_DIAMETERS: Dictionary = {
	"psx":           0.12,
	"ps2":          0.12,
	"saturn":           0.12,
	"segacd":               0.12,
	"tg-cd":          0.12,
	"atarijaguarcd":             0.12,
	"neogeocd":            0.12,
	"amigacd32":            0.12,
	"cdtv":            0.12,
	"wii":                   0.12,
	"wiiu":                  0.12,
	"dreamcast":             0.12,
	"3do":                   0.12,
	"cdi":                   0.12,
	"pcfx":                 0.12,
	"xbox":                  0.12,
	"ps3":                   0.12,   # BD-ROM
	"ps4":                   0.12,   # BD-ROM
	"xbox360":               0.12,   # DVD-9
	"gc":              0.08,   # mini-DVD
	"psp":  0.064,  # UMD (bare disc, no caddy)
	# ScummVM is not console hardware — it stands in for a 90s PC, whose adventure
	# games shipped on CD-ROM. Listing it here is what makes the spawn menu hand
	# out a disc and RetroSystem take the tray path; the PC tower model then slides
	# that tray instead of hinging a lid.
	"scummvm":               0.12,
	# The FM Towns is a computer that booted its games off CD-ROM, upright behind a door in
	# its front; its 3.5-inch disks go in a drive of their own (MediaForm.EXTENSIONS).
	"fmtowns":               0.12,
	# Windows (the generic slug RomM files installers and apps under) and Windows 9x
	# (95/98/ME) came on a CD-ROM: the same tower, a disc in its tray. Windows 3.x is
	# FLOPPY_SYSTEMS above, a 3.5-inch disk set.
	"win":                   0.12,
	"win9x":                 0.12,
	"playdia":               0.12,   # top-loading, a lid over the CD
	"hyperscan":             0.12,   # UDF CD-ROM under the player's lid
	"vflash":                0.12,   # a CD-ROM, in its caddy (RetroVDisc)
	"pippin":                0.12,   # CD-ROM
}

## Default disc diameter (standard CD/DVD) for a disc systemid without an entry.
const DISC_DIAMETER_DEFAULT := 0.12

## Track pitch in MICROMETRES — the spacing of the data spiral, which is what
## Shaders/disc.gdshader diffracts light off. A CD's coarse 1.6 um puts four
## diffraction orders in the visible band and shows repeating spectral bands; a
## DVD's 0.74 um puts one there and shows a single broad sweep. Getting this right
## is the whole difference between a PS1 disc and a Wii disc.
const PITCH_CD := 1.6
const PITCH_DVD := 0.74
const PITCH_GD := 1.1   # GD-ROM packed ~1 GB onto a CD by tightening the pitch
const PITCH_BD := 0.32  # Blu-ray: a 405 nm laser, so finer still than a DVD

## Disc finishes:
##   data   the reflective layer seen through the substrate (the underside)
##   poly   bare polycarbonate — bore, rim, edge, and the clear annulus inside
##          the metal, which on a CD reaches all the way out to 22 mm
##   alpha  opacity of that bare substrate. A normal disc's hub is a window; a
##          dyed one is not, which is the whole reason this is per-system.
##   pitch  track pitch, micrometres
const FINISH_CD := {"data": Color(0.78, 0.80, 0.84), "poly": Color(0.09, 0.10, 0.12), "alpha": 0.28, "pitch": PITCH_CD}
const FINISH_DVD := {"data": Color(0.72, 0.71, 0.79), "poly": Color(0.09, 0.10, 0.12), "alpha": 0.28, "pitch": PITCH_DVD}
const FINISH_GD := {"data": Color(0.76, 0.78, 0.80), "poly": Color(0.09, 0.10, 0.12), "alpha": 0.28, "pitch": PITCH_GD}
## The PS1's black disc: the polycarbonate itself is dyed, so the edge goes black
## too, not just the playing surface, and the hub stops being a window. Near-black
## albedo is why this one needs the analytic rainbow most — with no reflection
## probe in any room, the diffraction term is the only thing keeping it from
## rendering as a featureless black hole.
const FINISH_PS1 := {"data": Color(0.07, 0.06, 0.09), "poly": Color(0.035, 0.03, 0.045), "alpha": 0.90, "pitch": PITCH_CD}
## Dual-layer DVD-9. The second layer is semi-reflective gold rather than plain
## aluminium, which is why a DVD-9 reads bronze against a DVD-5's silver-violet —
## and most of the big PS2 and Wii titles are DVD-9.
const FINISH_DVD9 := {"data": Color(0.70, 0.58, 0.34), "poly": Color(0.09, 0.10, 0.12), "alpha": 0.28, "pitch": PITCH_DVD}
## Blu-ray. At 0.32 um the first order only reaches the visible band at grazing
## angles, so a BD-ROM reads as plain metal with a faint violet sheen where a DVD
## sweeps a rainbow. A dual-layer BD-50 is silver too (both layers are the same
## semi-reflective alloy, unlike a DVD-9's gold), which disc_finish() keeps.
const FINISH_BD := {"data": Color(0.74, 0.75, 0.80), "poly": Color(0.09, 0.10, 0.12), "alpha": 0.28, "pitch": PITCH_BD}
## The PS2's blue CD-ROM. Its DVD titles are FINISH_DVD — see disc_finish().
const FINISH_PS2_CD := {"data": Color(0.10, 0.20, 0.48), "poly": Color(0.04, 0.07, 0.16), "alpha": 0.55, "pitch": PITCH_CD}

## systemid -> finish. Unlisted disc systems are silver CDs, which is most of them.
const DISC_FINISHES: Dictionary = {
	"psx":  FINISH_PS1,
	"dreamcast":    FINISH_GD,
	"gc":     FINISH_DVD,   # mini-DVD
	"wii":          FINISH_DVD,
	"wiiu":         FINISH_DVD,
	"psp": FINISH_DVD,   # UMD is DVD-derived, not a CD
	# Every Xbox game is a DVD; disc_finish() turns the big ones gold by image size.
	"xbox":         FINISH_DVD,
	"ps3":          FINISH_BD,
	"ps4":          FINISH_BD,
	# Every Xbox 360 game shipped on a DVD-9, which disc_finish() turns gold by size.
	"xbox360":      FINISH_DVD,
	# playstation2 is resolved per-title in disc_finish(): CD-ROM or DVD.
}

## CD descriptor formats. A DVD is never described by a .cue, and this check has to
## come before any size test: rom_path frequently points at the descriptor rather
## than the data, and "Final Fantasy VII (USA) (Disc 1).cue" is 98 bytes next to a
## 747 MB .bin.
const _CD_DESCRIPTORS: PackedStringArray = ["cue", "gdi", "toc", "m3u", "ccd"]

## A PS2 CD-ROM cannot hold more than one CD. A raw 2352-byte-per-sector image
## inflates that well past the nominal 700 MB — a full 80-minute disc reaches
## ~783 MB — so the line sits at 1 GiB, still four times under a 4.7 GB DVD5.
const _CD_MAX_BYTES := 1073741824

## A single-layer DVD-5 holds 4.7 GB decimal = 4.377 GiB. Anything past that had
## to be pressed as dual-layer, so the image size tells you the disc was gold.
const _DVD5_MAX_BYTES := 4831838208   # 4.5 GiB, just clear of a full DVD-5


## Disc loading mechanisms.
const LOADER_NONE := 0   # cartridge system — no disc loader
const LOADER_TRAY := 1   # lid/tray: OPEN button gates insert/remove (PS1, GameCube…)
const LOADER_SLOT := 2   # slot-load: disc injects on insert, EJECT slides it out (PS2)
const LOADER_SWIPE := 3  # through-slot: the medium is slid past a reader and back out

## Systems that slot-load instead of using a lid/tray.
## NOTE: playstation2 was here (the fat PS2's front slot) but the console we model
## is the PS2 SLIM, which is top-loading (hinged disc cover) — so LOADER_TRAY.
## Slot-load = the disc injects on insert and the EJECT button slides it out
## (PS2). Everything else with a disc is a lid/tray (OPEN reveals a well). The
## PSP is a tray: its UMD sits behind a hinged door you flick open, not a slot.
const SLOT_LOAD_SYSTEMS: Dictionary = {
	# The one true slot-loader we model: the disc is drawn in and the
	# EJECT button spits it back out. No lid, no tray.
	"wii": true,
	"wiiu": true,
	# Every PS3 but the last (the CECH-4000 "super slim" has a top lid) draws its
	# Blu-ray in through a front slot and spits it out on EJECT.
	"ps3": true,
	# The PS4 draws its Blu-ray in through a front slot too, on every model.
	"ps4": true,
}

## Lid/tray systems whose tray SLIDES OUT THE FRONT instead of hinging open — the
## fat PS2, and any PC-style optical drive.
##
## Still LOADER_TRAY: MediaTray owns the gating, seating, spin and collision either
## way, and only the geometry and the button's word change. This is the same split
## RetroSystemModelPCTower already runs on with authored geometry — it keeps
## LOADER_TRAY and makes play_open/play_close a slide — so a system opting in here
## gets that motion built procedurally on the placeholder box instead.
const FRONT_TRAY_SYSTEMS: Dictionary = {
	"ps2": true,
	# Model 1, the machine our icon draws — a motorised tray out of the front.
	# Model 2 is a hinged top lid, which is the other branch.
	"segacd": true,
	"xbox": true,
	# A motorised tray out of the front, on every model.
	"xbox360": true,
	# The Pippin's CD-ROM drive is a computer's: a motorised tray.
	"pippin": true,
}


## True when this system's tray slides out of the front face rather than hinging.
static func has_front_tray(systemid: String) -> bool:
	if _mod_media.has(systemid):
		return bool(_mod_media[systemid].get("front_tray", false))
	return FRONT_TRAY_SYSTEMS.has(systemid)


## True when the systemid's games ship on discs (spawn a RetroDisc).
static func is_disc_system(systemid: String) -> bool:
	if _mod_media.has(systemid):
		return _mod_media[systemid].has("disc_diameter")
	return DISC_DIAMETERS.has(systemid)


## True when this system's media is a floppy disk (a dark shell with a sprung
## metal shutter, or a 5.25-inch jacket) rather than a moulded cartridge.
static func uses_floppy(systemid: String) -> bool:
	if _mod_media.has(systemid):
		return bool(_mod_media[systemid].get("floppy", false))
	return FLOPPY_SYSTEMS.has(systemid)


## True when this system's floppy is the 5.25-inch disk rather than the 3.5-inch
## one. A mod's descriptor replaces the system's row, and its `floppy` is the
## 3.5-inch disk.
static func uses_floppy_525(systemid: String) -> bool:
	if _mod_media.has(systemid):
		return false
	return FLOPPY_525_SYSTEMS.has(systemid)


## True when a real-world size is known for this system's media, so the generic
## cartridge body is worth resizing to it. Ask this rather than CART_SIZES.has():
## a floppy system carries its size in FLOPPY_SIZE or FLOPPY_525_SIZE and is in
## neither table.
static func has_cart_size(systemid: String) -> bool:
	if _mod_media.has(systemid):
		var mod_row: Dictionary = _mod_media[systemid]
		return mod_row.has("cart_size") or bool(mod_row.get("floppy", false))
	return CART_SIZES.has(systemid) or FLOPPY_SYSTEMS.has(systemid) \
		or ModCartShells.has(systemid)


## Cartridge body size for a system, or the generic default.
## `rom_path` is consulted for the one system whose media is two different
## objects. Everything under "satellaview" is an 8M pack EXCEPT the BS-X shell
## itself, which is an ordinary Super Famicom cartridge and is the file the town
## boots from -- sizing it off the systemid alone shrank it to pack size.
## `body_model` is the model the cartridge spawns as, for a system whose bodies
## differ in size: a Super NES cartridge in the Super Famicom shell is smaller
## than the North American one, and the Game Boy Color shell is thicker than the
## Game Boy's.
static func cart_size(systemid: String, rom_path := "", body_model := "") -> Vector3:
	# A mod's body is fitted to the size its author measured, whatever the
	# system's other bodies are.
	if not body_model.is_empty():
		var modded := ModCartShells.size_of(systemid, body_model)
		if modded != Vector3.ZERO:
			return modded
	if _mod_media.has(systemid):
		var mod_row: Dictionary = _mod_media[systemid]
		if bool(mod_row.get("floppy", false)):
			return FLOPPY_SIZE
		if mod_row.has("cart_size"):
			return mod_row["cart_size"] as Vector3
	# A system whose games come on more than one medium (MediaForm: a C64 .crt is a
	# cartridge, a .tap a cassette, a .d64 a 5.25-inch disk) is sized by the file's.
	if not rom_path.is_empty() and MediaForm.has_rows(systemid):
		var kind := MediaForm.kind_for(systemid, rom_path)
		if kind != MediaForm.system_kind(systemid):
			var by_kind := MediaForm.size_of_kind(systemid, kind)
			if kind == MediaForm.KIND_FLOPPY_525 and body_model == FloppyShell.BODY_525:
				return FloppyShell.SIZE_525
			# A mod's cartridge shell for the system, asked without its body: its first.
			if kind == MediaForm.KIND_CART and ModCartShells.applies(systemid, rom_path):
				return ModCartShells.default_size(systemid)
			if by_kind != Vector3.ZERO:
				return by_kind
	# A system whose games were cassettes first (the Sinclairs).
	if MediaForm.DEFAULT_KINDS.has(systemid):
		return MediaForm.size_of_kind(systemid, MediaForm.system_kind(systemid))
	# A floppy system with a row of its own (the 64DD) is sized by that row.
	if FLOPPY_SYSTEMS.has(systemid) and not CART_SIZES.has(systemid):
		# The 5.25-inch model is thicker than the slab through its flaps and tab.
		if body_model == FloppyShell.BODY_525:
			return FloppyShell.SIZE_525
		return FLOPPY_525_SIZE if FLOPPY_525_SYSTEMS.has(systemid) else FLOPPY_SIZE
	if systemid == SnesCartShell.SYSTEMID and body_model == SnesCartShell.BODY_SFC:
		return CART_SIZE_SFC
	if GbCartShell.is_shell(systemid) and GbcCartShell.is_body(body_model):
		return CART_SIZE_GBC
	if systemid == "satellaview" and not rom_path.is_empty() \
			and BsxPack.kind_of(rom_path) != BsxPack.KIND_PACK:
		return CART_SIZES["snes"]
	if not CART_SIZES.has(systemid) and ModCartShells.has(systemid):
		return ModCartShells.default_size(systemid)
	return CART_SIZES.get(systemid, CART_SIZE_DEFAULT)


## Disc diameter for a system, or the standard 12 cm.
static func disc_diameter(systemid: String) -> float:
	if _mod_media.has(systemid) and _mod_media[systemid].has("disc_diameter"):
		return float(_mod_media[systemid]["disc_diameter"])
	return float(DISC_DIAMETERS.get(systemid, DISC_DIAMETER_DEFAULT))


## True when this disc image is a CD rather than a DVD. Extension first, size
## second — see _CD_DESCRIPTORS and _CD_MAX_BYTES. Unknowable means CD, because a
## PS2 game whose file can't be read is more usefully blue than wrongly silver.
static func _is_cd_image(rom_path: String) -> bool:
	if rom_path.is_empty():
		return true
	if _CD_DESCRIPTORS.has(rom_path.get_extension().to_lower()):
		return true
	var f := FileAccess.open(rom_path, FileAccess.READ)
	if f == null:
		return true
	var n := f.get_length()   # metadata only, nothing is read
	f.close()
	return n < _CD_MAX_BYTES


## True when this image is too big to have been a single-layer DVD-5.
static func _is_dual_layer(rom_path: String) -> bool:
	if rom_path.is_empty():
		return false
	var f := FileAccess.open(rom_path, FileAccess.READ)
	if f == null:
		return false
	var n := f.get_length()
	f.close()
	return n > _DVD5_MAX_BYTES


## Disc finish for a system: {"data", "poly", "alpha", "pitch"}.
##
## Two of these need the ROM, not just the systemid. The PS2 shipped both CD-ROM
## (the blue discs) and DVD, roughly half the library each. And any DVD-family
## system can be dual-layer, which is gold rather than silver — the image size is
## the tell for both.
static func disc_finish(systemid: String, rom_path: String = "") -> Dictionary:
	if systemid == "ps2":
		if _is_cd_image(rom_path):
			return FINISH_PS2_CD
		return FINISH_DVD9 if _is_dual_layer(rom_path) else FINISH_DVD
	var finish: Dictionary = FINISH_CD
	if _mod_media.has(systemid) and _mod_media[systemid].has("disc_finish"):
		finish = _mod_media[systemid]["disc_finish"] as Dictionary
	else:
		finish = DISC_FINISHES.get(systemid, FINISH_CD)
	# A DVD-9's second layer is gold; a Blu-ray's is not, whatever its size.
	if float(finish["pitch"]) < 1.0 and float(finish["pitch"]) > PITCH_BD 			and _is_dual_layer(rom_path):
		return FINISH_DVD9
	return finish


## Radii in metres of the disc's optical zones, as (metal_start, data_start,
## data_end): where the clear polycarbonate gives way to aluminium, where the
## unrecorded mirror band gives way to pits, and where the pits stop and the
## clear outer rim begins.
##
## Numbers below are off the standards, not guessed. Diameters halved to radii:
##
## CD — ECMA-130 (2nd ed.) clause 8, the free equivalent of ISO/IEC 10149:
##   d1 = 15,0        centre hole
##   d3 = 33 min      clamping area outer edge
##   d4 = 44 max      Information Area starts, and 8.6 puts the REFLECTIVE LAYER
##                    between d4 and d5 — so metal begins at r 16,5..22
##   d6 <= 46 max     physical tracks (pits) start (clause 20)
##   d7 = 50,0        User Data zone;  d8 = 116 max;  d5 = 118 max;  d10 = 120
## d4 is a MAXIMUM, so a real disc may metallise well inside r 22 and show a mirror
## band several mm wide rather than the 1 mm the extreme case implies. Measured on
## a pressed audio CD: clear ring ~12 mm wide (metal from r 19,5), mirror band
## ~4 mm. That is in spec, and is what the CD row uses.
##
## DVD — ECMA-267 (3rd ed.) clause 10:
##   d2 = 15          centre hole;  d4 = 22,0 max -> Clamping Zone;  d5 = 33 min
##   d6 = 44,0 max, d7 = 45,2 max   Lead-in starts (so pits from r ~22,6)
##   d8 = 48,0        Data Zone;  d9 = 116 max
## Note ECMA-267 does NOT pin the reflective layer's inner edge the way ECMA-130
## does — clause 12.6 only constrains reflectivity of the recorded layer. So how
## far in a DVD is silvered is a manufacturing choice, and in practice a bonded
## two-half disc reads metallic from about the clamping zone out. Hence r 11
## (= d4/2) rather than the CD's r 19,5: on a Wii disc only the bore is clear.
##
## The UMD is NOT covered by either standard; its row is scaled from the DVD and
## is the one set of numbers here that is still an estimate.
static func disc_zones(systemid: String, pitch: float = PITCH_CD) -> Vector3:
	var d := disc_diameter(systemid)
	var dvd := pitch < 1.0
	if d < 0.07:
		return Vector3(0.0105, 0.0160, 0.0300)   # UMD platter — estimated
	if d < 0.10:
		return Vector3(0.0110, 0.0226, 0.0380) if dvd else Vector3(0.0195, 0.0230, 0.0380)
	return Vector3(0.0110, 0.0226, 0.0580) if dvd else Vector3(0.0195, 0.0230, 0.0580)


## How this system loads discs: LOADER_NONE / LOADER_TRAY / LOADER_SLOT.
static func disc_loader(systemid: String) -> int:
	if _mod_media.has(systemid):
		var mod_row: Dictionary = _mod_media[systemid]
		if not mod_row.has("disc_diameter"):
			return LOADER_NONE
		return LOADER_SLOT if bool(mod_row.get("slot_load", false)) else LOADER_TRAY
	if not DISC_DIAMETERS.has(systemid):
		return LOADER_NONE
	return LOADER_SLOT if SLOT_LOAD_SYSTEMS.has(systemid) else LOADER_TRAY


## rom path -> its label, decoded and mipmapped already. load_label_texture
## takes one ONCE, in place of reading the file, and whoever put it here builds
## the object that will ask for it straight away.
static var prepared_labels: Dictionary = {}


## Load the scraped "support" art (physical media label) for a ROM, or null.
## The scraper saves support-texture media to
## <roms_root>/<systemid>/media/label/<rom_basename>.<ext> (screenscraper_client
## download_all_media), named after the ROM file — mirror _load_wheel_texture.
static func load_label_texture(systemid: String, rom_path: String, picture := false) -> Texture2D:
	# One made ahead of time, off the main thread, for exactly this object
	# (MenuThumbBaker): decoding a label scan here is 25 ms on a desktop.
	if prepared_labels.has(rom_path):
		var ready: Texture2D = prepared_labels[rom_path]
		prepared_labels.erase(rom_path)
		return ready
	# An arcade board's sticker shows the game's COVER (or a real label), not the cabinet
	# render the scraper used to leave in the label slot.
	if ArcadeProfiles.is_cabinet_system(systemid):
		var art := ArcadeProfiles.board_art(load_media_image(systemid, rom_path, "box"),
			load_media_image(systemid, rom_path, "label"))
		if art == null:
			return null
		art.generate_mipmaps()
		return ImageTexture.create_from_image(art)
	return load_media_texture(systemid, rom_path, "label", picture)


## The image for a medium's edge label (a 64DD disk's spine), from
## <roms_root>/<systemid>/media/spine/<rom_basename>.<ext>, or null.
static func load_spine_texture(systemid: String, rom_path: String, picture := false) -> Texture2D:
	return load_media_texture(systemid, rom_path, "spine", picture)


## A ROM's image from one of its media folders, named after the ROM file.
## `picture`: for a thing built for the menu (RetroCartridge.for_picture), kept at a tile's size and compressed,
## here on the main thread (a small picture: a few ms). The room's full one is decoded as it was and not
## compressed here: that would be an encode on the main thread at every spawn.
static func load_media_texture(systemid: String, rom_path: String, folder: String, picture := false) -> Texture2D:
	# One texture for every cartridge, disc and tile of the same game (MediaArtCache): the room's copy of a game and
	# its tile's drew two.
	var found := find_media(systemid, rom_path, folder, picture)
	if found["tex"] != null:
		return found["tex"] as Texture2D
	var key: String = found["key"]
	var img := found["img"] as Image
	if img == null:
		return null
	# These are ~600x600 photographic scans wrapped onto a disc face or a cartridge label,
	# both of which are read at a glancing angle in VR. Without mips the print shimmers as the
	# head moves. (The project's no-mipmaps rule is about emulator SCREENS, where sharp aliased
	# pixel art is the point — the opposite case.)
	if picture:
		return MediaArtCache.adopt(key, img, MediaArtCache.finish(img, true), true)
	img.generate_mipmaps()
	return MediaArtCache.adopt(key, img, img.get_size(), false)


## A ROM's picture from `folder`, looked for once: { "key", "tex": the texture already made for it, or null, "img": the
## decoded file when there is no texture yet, or null }. Any thread.
static func find_media(systemid: String, rom_path: String, folder: String, picture := false) -> Dictionary:
	var out := {"key": "", "tex": null, "img": null}
	var paths := media_image_paths(systemid, rom_path, folder)
	if paths.is_empty():
		return out
	out["key"] = MediaArtCache.key_of("media:" + folder, [paths[0]])
	out["tex"] = MediaArtCache.find(out["key"], picture)
	if out["tex"] == null:
		out["img"] = _first_image(paths)
	return out


## The key a ROM's picture from `folder` is shared under (MediaArtCache): the file load_media_image reads first.
static func media_key(systemid: String, rom_path: String, folder: String) -> String:
	var paths := media_image_paths(systemid, rom_path, folder)
	return "" if paths.is_empty() else MediaArtCache.key_of("media:" + folder, [paths[0]])


## The same image as load_media_texture, before it becomes a texture, or null.
static func load_media_image(systemid: String, rom_path: String, folder: String) -> Image:
	return _first_image(media_image_paths(systemid, rom_path, folder))


static func _first_image(paths: PackedStringArray) -> Image:
	for path in paths:
		var img := Image.load_from_file(path)
		if img:
			return img
	return null


## The files load_media_image would try, in its order: for a caller that decodes one off the main thread.
static func media_image_paths(systemid: String, rom_path: String, folder: String) -> PackedStringArray:
	var out := PackedStringArray()
	if systemid.is_empty() or rom_path.is_empty():
		return out
	var base := RomLibrary.content_stem(rom_path)
	if base.is_empty():
		return out
	# Every folder the system's ROMs live under, not only the first: an arcade game scraped from the
	# `mame` tile has its art in mame/media while `arcade/` (the primary) exists and is empty.
	for rom_dir in RomLibrary.rom_dirs_for_system(systemid):
		var media_dir := rom_dir.path_join("media").path_join(folder)
		for ext in [".png", ".jpg", ".jpeg", ".webp"]:
			var path := media_dir.path_join(base + ext)
			if DataPaths.could_exist(path) and FileAccess.file_exists(path):
				out.append(path)
	return out


## The picture a floppy's or a disc's label wears when its game has no label scan of its own: the game's cover from the
## library (the case's front panel, then the scraper's box), or "" when it has none. The caller cuts it to fit
## (MediaLabelLoader.crop_aspect, .square), so this only says WHERE it is.
static func cover_for_label(systemid: String, rom_path: String) -> String:
	if ArcadeProfiles.is_cabinet_system(systemid):
		return ""
	for folder: String in ["box_front", "box"]:
		var found := media_image_paths(systemid, rom_path, folder)
		if not found.is_empty():
			return found[0]
	return ""


## The path of a ROM's file in one of its media folders (<rom dir>/media/<folder>/<rom basename>.<ext>),
## for the first of `exts` that exists in any folder the system's ROMs live under, or "". The same search
## as load_media_image, for a medium that is not an image (a video snap).
static func media_file_path(systemid: String, rom_path: String, folder: String, exts: PackedStringArray) -> String:
	if systemid.is_empty() or rom_path.is_empty():
		return ""
	var base := RomLibrary.content_stem(rom_path)
	if base.is_empty():
		return ""
	for rom_dir in RomLibrary.rom_dirs_for_system(systemid):
		var media_dir := rom_dir.path_join("media").path_join(folder)
		for ext in exts:
			var path := media_dir.path_join(base + ext)
			if DataPaths.could_exist(path) and FileAccess.file_exists(path):
				return path
	return ""


# ── mod media ─────────────────────────────────────────────────────────────────

## Media descriptors contributed by mods, one per systemid, replacing what the
## six const tables above would say for that platform.
##
## One descriptor rather than six overlays because the tables are not
## independent: disc_loader() is derived from DISC_DIAMETERS and
## SLOT_LOAD_SYSTEMS together, and SystemInfo.media_type is documented as
## matching LOADER_* exactly. A mod filling three of the six would produce a
## platform whose loader and descriptor disagree, which surfaces as a disc bay
## that will not open rather than as anything resembling its cause.
##
## Keys, all optional:
##   cart_size      Vector3  cartridge body, metres
##   floppy         bool     media is a floppy (uses FLOPPY_SIZE)
##   disc_diameter  float    metres; PRESENCE is what makes it a disc system
##   disc_finish    Dictionary  as DISC_FINISHES rows
##   slot_load      bool     front slot rather than a hinged tray
##   front_tray     bool     tray slides from the front face
##   extensions     Dictionary  file extension -> MediaForm kind ("tap": "tape"),
##                  for a system whose games came on several media. Kept by
##                  MediaForm, not here: a row of ONLY extensions replaces none
##                  of the system's own answers.
static var _mod_media: Dictionary = {}
## systemid -> the mod that contributed it, so it can be taken back again.
static var _mod_owners: Dictionary = {}


## Returns "" when the descriptor was accepted.
static func register_mod_media(systemid: String, dims: Dictionary,
		owner_id: String = "") -> String:
	if systemid.is_empty():
		return "no systemid"
	if dims.has("cart_size") and not (dims["cart_size"] is Vector3):
		return "cart_size must be a Vector3"
	if dims.has("disc_diameter") and not (dims["disc_diameter"] is float or dims["disc_diameter"] is int):
		return "disc_diameter must be a number"
	if dims.has("slot_load") and not dims.has("disc_diameter"):
		return "slot_load needs a disc_diameter, or there is no disc to load"
	if dims.has("case"):
		var c: Variant = dims["case"]
		if not c is Dictionary or not str((c as Dictionary).get("family", "")) in GameCaseModel.FAMILIES:
			return "case must be {family: \"jewel\" or \"keep\", variant, color}"
		if GameCaseModel.variant_contract(str(c["family"]), str((c as Dictionary).get("variant", ""))).is_empty():
			return "case variant '%s' is not a %s case" % [(c as Dictionary).get("variant", ""), c["family"]]
	if dims.has("extensions"):
		var err := MediaForm.register_mod_rows(systemid, dims["extensions"], owner_id)
		if not err.is_empty():
			return err
		dims = dims.duplicate(true)
		dims.erase("extensions")
		# Only the extensions: the system's own sizes and loader stay the game's.
		if dims.is_empty():
			return ""
	_mod_media[systemid] = dims.duplicate(true)
	_mod_owners[systemid] = owner_id
	return ""


## Take back one mod's sizings. Not on ModOverlayTable like the five tables that
## are: the readers below reach into individual keys of a row and fall through to
## a shipped default per key, rather than resolving a whole row, so there is no
## merged table for the overlay to serve. What was missing was only the owner.
static func drop_mod(owner_id: String) -> void:
	MediaForm.drop_mod(owner_id)
	for systemid: String in _mod_owners.keys():
		if _mod_owners[systemid] != owner_id:
			continue
		_mod_media.erase(systemid)
		_mod_owners.erase(systemid)


static func is_mod_media(systemid: String) -> bool:
	return _mod_media.has(systemid)


## The case a mod gave its platform's games ({family, variant, color}; GameCase), or {}.
static func mod_case(systemid: String) -> Dictionary:
	var c: Variant = (_mod_media.get(systemid, {}) as Dictionary).get("case", {})
	return c if c is Dictionary else {}
