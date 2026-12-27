## MediaForm — what PHYSICAL medium one game file is: a cartridge, a tape, a 5.25-inch
## disk, a 3.5-inch disk, a 3-inch disc (Amstrad's) or a disc.
##
## Most systems had one medium, and their answer is the system's (MediaDimensions:
## a disc system's games are discs, a floppy system's disks). A home computer had
## several: a Commodore 64 game came on a cartridge, a cassette or a 1541 disk, and
## which one is in the FILE's extension (.crt, .tap, .d64). kind_for answers per
## file, so the spawn menu, the tile's picture, the body a piece wears, its size and
## every slot that filters by kind agree.
##
## The default is the system's own answer, so a system with no row here behaves as
## it always did. Rows are per system, by lower-case extension; a mod adds its own
## through register_media's "extensions" (ModApi.register_media,
## MediaDimensions.register_mod_media).
##
## Statics over plain values only: nothing of the menu, nothing in the tree.
class_name MediaForm
extends RefCounted

const KIND_CART := "cart"
const KIND_TAPE := "tape"
const KIND_FLOPPY_525 := "floppy525"
const KIND_FLOPPY := "floppy"
## Amstrad's rigid 3-inch compact floppy disc.
const KIND_FLOPPY_3 := "floppy3"
const KIND_DISC := "disc"

const KINDS: Array[String] = [KIND_CART, KIND_TAPE, KIND_FLOPPY_525, KIND_FLOPPY, KIND_FLOPPY_3, KIND_DISC]

## The compact cassette's own bounds (generic/audio-cassette, side A +Z, head edge
## -Y): 100.4 x 63.8 x 12 mm. A tape piece is that size, whatever its system.
const TAPE_SIZE := Vector3(0.1004, 0.0638, 0.012)

## A cartridge piece of a system whose default medium is not a cartridge, by
## systemid, in the cartridge frame (connector -Y, label +Z). The Commodore 64's is
## Commodore's own black shell (RetroXR-models commodore/c64/cart: 68.47 x 88.87 x
## 20.1). A system not listed takes the generic cartridge.
const CART_SIZES := {
	"c64": Vector3(0.06847, 0.08887, 0.0201),
	# The VIC-20's: Commodore's wide shell (RetroXR-models commodore/vic20/cart: 138 x 78 x 15).
	"vic20": Vector3(0.138, 0.078, 0.015),
	# The C128 takes the 64's cartridges (and its own, in the same shell).
	"commodore_c128": Vector3(0.06847, 0.08887, 0.0201),
	# The ZX Spectrum's Interface 2 cartridge: its case (RetroXR-models sinclair/zx-spectrum/
	# rom-cart: 50.8 x 28.4 x 14.4), its bare board hanging 14.6 below that.
	"zxspectrum": Vector3(0.0508, 0.0284, 0.0144),
	# The Atari 8-bits': the brown shell (RetroXR-models atari/800xl/cart: 65 x 79.9 x 20).
	"atari800": Vector3(0.065, 0.0799, 0.020),
	# The MSX's (RetroXR-models sony/msx/cart: 109 x 69.4 x 16.8).
	"msx": Vector3(0.109, 0.0694, 0.0168),
}

## Systems whose medium, when the file says nothing, no size table gives. A cassette for the
## Sinclairs: neither ever had a disk drive or a cartridge slot of its own. The 3-inch disc for
## the Amstrad CPC, whose drive took no other.
const DEFAULT_KINDS := {
	"zx81": KIND_TAPE,
	"zxspectrum": KIND_TAPE,
	"amstradcpc": KIND_FLOPPY_3,
}

## Per-system extension -> kind. Only what differs from the system's default needs a
## row, but listing a system's own medium too documents it and costs nothing.
##
## The Commodore 64 (VICE's autostart formats): .crt is a cartridge image; .tap and
## .t64 are tapes (a .t64 is a tape ARCHIVE, a cassette's files, so it goes in the
## Datasette); the 1541/1571/8050-family images and the raw GCR ones are 5.25-inch
## disks. .d81 is the 1581's 3.5-inch disk, so it is the 3.5-inch one. A bare program
## (.prg, .p00) was loaded from disk on a real machine: the 5.25-inch disk.
## A raw cartridge dump is a cartridge too: VICE's .bin, and the No-Intro sets' ROM
## images named for the address they sit at (.20, .40, .60, .70, .80, .a0, .b0 --
## $2000 ... $B000), which a RomM library carries as hundreds of C64/MAX carts.
const PC_DISCS := {"iso": KIND_DISC, "cue": KIND_DISC, "chd": KIND_DISC, "mdf": KIND_DISC, "nrg": KIND_DISC, "scummvm": KIND_DISC}
const PC_DISKS := {"img": KIND_FLOPPY, "ima": KIND_FLOPPY, "flp": KIND_FLOPPY, "vfd": KIND_FLOPPY}
## A raw image's extension says "floppy" and not which. 1,228,800 bytes was only ever the PC's 5.25-inch high-density disk
## (the 3.5-inch ones are 720 KB and 1.44 MB), so on a PC an image of that size is the 5.25-inch one.
const RAW_FLOPPIES: Array[String] = ["img", "ima", "flp", "vfd"]
const PC_525_BYTES := 1228800
const EXTENSIONS := {
	# The PC's floppy platforms: a CD image is a disc all the same (the tower's CD-ROM is the machine's own drive, whatever the
	# platform), and goes in the tray; everything else stays the platform's floppy.
	"dos": PC_DISCS,
	"win3x": PC_DISCS,
	"win": PC_DISKS,
	"win9x": PC_DISKS,
	"c64": {
		"crt": KIND_CART, "bin": KIND_CART,
		"20": KIND_CART, "40": KIND_CART, "60": KIND_CART, "70": KIND_CART,
		"80": KIND_CART, "a0": KIND_CART, "b0": KIND_CART,
		"tap": KIND_TAPE, "t64": KIND_TAPE,
		"d64": KIND_FLOPPY_525, "d71": KIND_FLOPPY_525, "d80": KIND_FLOPPY_525,
		"d82": KIND_FLOPPY_525, "g64": KIND_FLOPPY_525, "g41": KIND_FLOPPY_525,
		"x64": KIND_FLOPPY_525, "nib": KIND_FLOPPY_525, "nbz": KIND_FLOPPY_525,
		"prg": KIND_FLOPPY_525, "p00": KIND_FLOPPY_525,
		"d81": KIND_FLOPPY,
	},
	# The VIC-20 (xvic's formats), read as the 64's: its cartridges are the raw dumps
	# named for the address they sit at (.20 ... .b0, No-Intro's VIC-20 set) and .crt;
	# tapes for the Datasette; the 1540/1541's 5.25-inch disks; a bare program from disk.
	"vic20": {
		"crt": KIND_CART, "bin": KIND_CART, "rom": KIND_CART,
		"20": KIND_CART, "40": KIND_CART, "60": KIND_CART, "70": KIND_CART,
		"80": KIND_CART, "a0": KIND_CART, "b0": KIND_CART,
		"tap": KIND_TAPE, "t64": KIND_TAPE,
		"d64": KIND_FLOPPY_525, "d71": KIND_FLOPPY_525, "d80": KIND_FLOPPY_525,
		"d82": KIND_FLOPPY_525, "g64": KIND_FLOPPY_525, "g41": KIND_FLOPPY_525,
		"x64": KIND_FLOPPY_525, "nib": KIND_FLOPPY_525, "nbz": KIND_FLOPPY_525,
		"prg": KIND_FLOPPY_525, "p00": KIND_FLOPPY_525,
		"d81": KIND_FLOPPY,
	},
	# The FM TOWNS: its games are CDs; these are its 3.5-inch disks (Geartowns' formats).
	"fmtowns": {
		"d77": KIND_FLOPPY, "d88": KIND_FLOPPY, "hdm": KIND_FLOPPY, "xdf": KIND_FLOPPY,
		"mfm": KIND_FLOPPY, "img": KIND_FLOPPY,
	},
	# The Apple II (AppleWin's formats): the Disk II's 5.25-inch disks. A hard disk image
	# (.hdv, .2mg) has no drive here and stays unlisted.
	"apple2": {
		"dsk": KIND_FLOPPY_525, "do": KIND_FLOPPY_525, "po": KIND_FLOPPY_525,
		"nib": KIND_FLOPPY_525, "woz": KIND_FLOPPY_525,
	},
	# The Commodore 128 (x128's formats): C64 and C128 cartridges (.crt, .bin; the raw
	# dumps named for a load address, .20 ... .b0, are the VIC-20's and x128 doesn't list
	# them); tapes for the Datasette; the 1541's and 1571's 5.25-inch disks (.d64, .d71,
	# .g64, .g71 ...); the 1581's 3.5-inch disk (.d81, the 3.5-inch kind); a bare program
	# from disk.
	"commodore_c128": {
		"crt": KIND_CART, "bin": KIND_CART,
		"tap": KIND_TAPE, "t64": KIND_TAPE,
		"d64": KIND_FLOPPY_525, "d71": KIND_FLOPPY_525, "d80": KIND_FLOPPY_525,
		"d82": KIND_FLOPPY_525, "g64": KIND_FLOPPY_525, "g71": KIND_FLOPPY_525, "g41": KIND_FLOPPY_525,
		"x64": KIND_FLOPPY_525, "nib": KIND_FLOPPY_525, "nbz": KIND_FLOPPY_525,
		"prg": KIND_FLOPPY_525, "p00": KIND_FLOPPY_525,
		"d81": KIND_FLOPPY,
	},
	# The ZX81 (81's formats): all cassettes.
	"zx81": {"p": KIND_TAPE, "tzx": KIND_TAPE, "t81": KIND_TAPE, "zip": KIND_TAPE},
	# The ZX Spectrum (Fuse's formats): a 16K .rom is an Interface 2 cartridge (ZxCartridge),
	# and all the rest are cassettes, for the one recorder there is to play them: the tapes
	# themselves, the snapshots of a loaded game, and also the disk images of drives (the +3's,
	# Beta 128's, DISCiPLE's) and the Timex .dck cartridge that this 48K machine has nothing
	# to put in. Fuse changes its machine for the file.
	"zxspectrum": {
		"rom": KIND_CART,
		"tap": KIND_TAPE, "tzx": KIND_TAPE, "zip": KIND_TAPE,
		"z80": KIND_TAPE, "sna": KIND_TAPE, "szx": KIND_TAPE, "rzx": KIND_TAPE,
		"scl": KIND_TAPE, "trd": KIND_TAPE, "dsk": KIND_TAPE, "ipf": KIND_TAPE, "dck": KIND_TAPE,
	},
	# The Atari 8-bits (atari800's formats): cartridge images (.car, and the bare .rom and
	# .bin); cassettes for the 1010; the 1050's 5.25-inch disks, a bare program (.xex, .com)
	# among them.
	"atari800": {
		"car": KIND_CART, "rom": KIND_CART, "bin": KIND_CART,
		"cas": KIND_TAPE,
		"atr": KIND_FLOPPY_525, "xfd": KIND_FLOPPY_525, "dcm": KIND_FLOPPY_525, "atx": KIND_FLOPPY_525,
		"xex": KIND_FLOPPY_525, "com": KIND_FLOPPY_525,
	},
	# The MSX (blueMSX's formats): cartridge images, .mx1 and .mx2 naming their generation, and an
	# archive, which is mostly one; 3.5-inch disks for the HBD-50 and lists of them; cassettes.
	"msx": {
		"rom": KIND_CART, "ri": KIND_CART, "mx1": KIND_CART, "mx2": KIND_CART, "zip": KIND_CART,
		"dsk": KIND_FLOPPY, "m3u": KIND_FLOPPY,
		"cas": KIND_TAPE,
	},
	# The Amstrad CPC (cap32's formats): 3-inch discs for the DDI-1 and lists of them, and an
	# archive, which is mostly one; a snapshot (.sna), which a disc is the likeliest carrier of;
	# cassettes; and the GX4000 and Plus machines' cartridge. The .tap and .voc the core also lists
	# it does not open (RomCompat).
	"amstradcpc": {
		"dsk": KIND_FLOPPY_3, "m3u": KIND_FLOPPY_3, "zip": KIND_FLOPPY_3, "sna": KIND_FLOPPY_3,
		"cdt": KIND_TAPE,
		"cpr": KIND_CART,
	},
}

## systemid -> {ext: kind} a mod added (register_media "extensions"), laid over
## EXTENSIONS row by row; systemid -> owner, to take them back.
static var _mod_rows: Dictionary = {}
static var _mod_owners: Dictionary = {}
## A playlist's first entry's extension, by path, read once.
static var _playlist_first: Dictionary = {}


## The kind a system's games are when the file says nothing: today's per-system
## answer (a disc system's discs, a 5.25-inch or 3.5-inch floppy system's disks,
## else a cartridge).
static func system_kind(systemid: String) -> String:
	if DEFAULT_KINDS.has(systemid):
		return str(DEFAULT_KINDS[systemid])
	if MediaDimensions.is_disc_system(systemid):
		return KIND_DISC
	if MediaDimensions.uses_floppy_525(systemid):
		return KIND_FLOPPY_525
	if MediaDimensions.uses_floppy(systemid):
		return KIND_FLOPPY
	return KIND_CART


## The kind of `rom_path` on `systemid`. An .m3u's first entry decides for it; a
## .zip, or any extension no row names, is the system's default.
static func kind_for(systemid: String, rom_path: String) -> String:
	var fallback := system_kind(systemid)
	if rom_path.is_empty():
		return fallback
	var ext := rom_path.get_extension().to_lower()
	if ext == "m3u":
		ext = _playlist_first_ext(rom_path)
	var kind := row_kind(systemid, ext)
	if kind.is_empty():
		kind = fallback
	if kind == KIND_FLOPPY and RAW_FLOPPIES.has(ext) and SystemIds.hardware_id(systemid) == "dos" and _is_pc_525(rom_path):
		return KIND_FLOPPY_525
	return kind


static func _is_pc_525(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var f := FileAccess.open(path, FileAccess.READ)
	return f != null and f.get_length() == PC_525_BYTES


## The kind a row (a mod's, then the game's) names for this extension, or "".
static func row_kind(systemid: String, ext: String) -> String:
	if ext.is_empty():
		return ""
	var modded: Dictionary = _mod_rows.get(systemid, {})
	if modded.has(ext):
		return str(modded[ext])
	return str((EXTENSIONS.get(systemid, {}) as Dictionary).get(ext, ""))


## The kinds this system's rows name (a mod's and the game's), each once.
static func kinds_of(systemid: String) -> Array[String]:
	var out: Array[String] = []
	for table: Dictionary in [EXTENSIONS.get(systemid, {}), _mod_rows.get(systemid, {})]:
		for kind: Variant in table.values():
			if not out.has(str(kind)):
				out.append(str(kind))
	return out


## The key a library matches a game's file by: its name without the extension, and, on a
## system whose games are more than one kind, the kind its extension names ("frogger
## (usa, europe)|cart"), so a cartridge and a disk of one name are two files, never one
## standing in for the other. An extension no row names (a server's .zip) keys by name.
static func match_key(systemid: String, stem: String, ext: String) -> String:
	var kind := row_kind(systemid, ext.to_lower()) if has_rows(systemid) else ""
	return stem.to_lower() if kind.is_empty() else "%s|%s" % [stem.to_lower(), kind]


## Whether this system's games can be more than one kind (it has a row).
static func has_rows(systemid: String) -> bool:
	return EXTENSIONS.has(systemid) or _mod_rows.has(systemid)


## The size of a piece of `kind` for `systemid`, or Vector3.ZERO where the
## system's own sizing answers (MediaDimensions.cart_size asks this first).
static func size_of_kind(systemid: String, kind: String) -> Vector3:
	match kind:
		KIND_TAPE:
			return TAPE_SIZE
		KIND_CART:
			return CART_SIZES.get(systemid, MediaDimensions.CART_SIZE_DEFAULT)
		KIND_FLOPPY_525:
			return MediaDimensions.FLOPPY_525_SIZE
		KIND_FLOPPY:
			return MediaDimensions.FLOPPY_SIZE
		KIND_FLOPPY_3:
			return MediaDimensions.FLOPPY_3_SIZE
	return Vector3.ZERO


## The first entry's extension of a playlist, "" when it cannot be read.
static func _playlist_first_ext(path: String) -> String:
	if _playlist_first.has(path):
		return _playlist_first[path]
	var ext := ""
	var f := FileAccess.open(path, FileAccess.READ)
	if f != null:
		while not f.eof_reached():
			var line := f.get_line().strip_edges()
			if line.is_empty() or line.begins_with("#"):
				continue
			ext = line.get_extension().to_lower()
			break
		f.close()
	_playlist_first[path] = ext
	return ext


## A mod's rows for a system: {ext: kind}. "" when accepted, else why not.
static func register_mod_rows(systemid: String, rows: Variant, owner_id: String) -> String:
	if not rows is Dictionary:
		return "extensions must be a dictionary of extension -> kind"
	var clean := {}
	for ext: Variant in (rows as Dictionary):
		var kind := str((rows as Dictionary)[ext])
		if not KINDS.has(kind):
			return "extension '%s': '%s' is not a kind (%s)" % [ext, kind, ", ".join(KINDS)]
		clean[str(ext).to_lower().trim_prefix(".")] = kind
	_mod_rows[systemid] = clean
	_mod_owners[systemid] = owner_id
	print("[Media] %s: %d extension row(s) from %s" % [systemid, clean.size(), owner_id])
	return ""


static func drop_mod(owner_id: String) -> void:
	for systemid: String in _mod_owners.keys():
		if _mod_owners[systemid] == owner_id:
			_mod_rows.erase(systemid)
			_mod_owners.erase(systemid)
