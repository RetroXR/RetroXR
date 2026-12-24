class_name ZxCartridge
extends RefCounted

## ZxCartridge -- a ZX Spectrum Interface 2 cartridge (.rom), in the form Fuse takes.
##
## A cartridge is 16K that replaces the computer's own ROM, and the libretro Fuse opens no bare
## ROM image. Its snapshot format (.szx, spectaculator.com's ZX-State) has a block for an
## Interface 2 cartridge, though, so the ROM is handed over inside a snapshot of a 48K Spectrum
## at the moment of power-on: every register clear, the program counter at 0, the RAM empty.
## The machine then starts from the cartridge exactly as the real one does.
##
##     roms/zxspectrum/<name>.rom       <- never written to
##     user://zx_cartridges/<hash>.szx  <- what the core is handed
##
## MEASURED 2026-12-23 on Fuse built from its libretro source, with a ROM written for the test.

const SYSTEMID := "zxspectrum"
const EXT := "rom"
const CACHE_DIR := "user://zx_cartridges"
## A cartridge: 16K, its lower 8K alone on the smaller ones (the upper half then reads as the
## lower one's mirror).
const ROM_SIZE := 16384
const PAGE_SIZE := 16384
## The 48K machine's RAM pages, at 4000h, 8000h and C000h.
const PAGES_48K: Array[int] = [5, 2, 0]


## What the core should load for `rom_path`: the path itself for anything but a cartridge.
static func resolved_path(rom_path: String) -> String:
	if rom_path.get_extension().to_lower() != EXT:
		return rom_path
	var rom := FileAccess.get_file_as_bytes(rom_path)
	var szx := snapshot(rom)
	if szx.is_empty():
		push_warning("[ZxCartridge] %s is %d bytes, not a cartridge's 8K or 16K" % [rom_path.get_file(), rom.size()])
		return rom_path
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(rom)
	# A path of the disk's: the core's loader knows nothing of user://.
	var cached := ProjectSettings.globalize_path(CACHE_DIR).path_join(ctx.finish().hex_encode().substr(0, 16) + ".szx")
	if FileAccess.file_exists(cached):
		return cached
	DirAccess.make_dir_recursive_absolute(CACHE_DIR)
	var f := FileAccess.open(cached, FileAccess.WRITE)
	if f == null:
		return rom_path
	f.store_buffer(szx)
	f.close()
	return cached


## A power-on snapshot of a 48K Spectrum with `rom` in its Interface 2, or an empty array when
## it is not a cartridge's size.
static func snapshot(rom: PackedByteArray) -> PackedByteArray:
	var image := rom.duplicate()
	if image.size() * 2 == ROM_SIZE:
		image.append_array(rom)
	if image.size() != ROM_SIZE:
		return PackedByteArray()
	var out := "ZXST".to_ascii_buffer()
	# Version 1.4, machine 1 (the 48K Spectrum), no flags.
	out.append_array(PackedByteArray([1, 4, 1, 0]))

	# The Z80: twelve register pairs (SP at FFFFh, all the rest 0, PC among them), then I, R,
	# the two interrupt flip-flops, the mode, the cycle count and the last bytes.
	var z80 := PackedByteArray()
	z80.resize(37)
	z80.encode_u16(20, 0xFFFF)
	z80[24] = 0x3F
	z80[28] = 1
	_block(out, "Z80R", z80)

	var ula := PackedByteArray()
	ula.resize(8)
	_block(out, "SPCR", ula)

	var blank := PackedByteArray()
	blank.resize(PAGE_SIZE)
	var packed := blank.compress(FileAccess.COMPRESSION_DEFLATE)
	for page in PAGES_48K:
		# Flag 1: the page is compressed.
		var ram := PackedByteArray([1, 0, page])
		ram.append_array(packed)
		_block(out, "RAMP", ram)

	var body := image.compress(FileAccess.COMPRESSION_DEFLATE)
	var cart := PackedByteArray()
	cart.resize(4)
	cart.encode_u32(0, body.size())
	cart.append_array(body)
	_block(out, "IF2R", cart)
	return out


static func _block(out: PackedByteArray, id: String, data: PackedByteArray) -> void:
	out.append_array(id.to_ascii_buffer())
	var size := PackedByteArray()
	size.resize(4)
	size.encode_u32(0, data.size())
	out.append_array(size)
	out.append_array(data)
