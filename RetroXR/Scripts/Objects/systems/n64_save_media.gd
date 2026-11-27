## N64SaveMedia — an N64's save media, each bound to a file of its own (§2p).
##
## Both N64 cores put every save medium in one RETRO_MEMORY_SAVE_RAM block, and
## parallel_n64's differs from mupen64plus_next's (it appends a 64DD field), so the
## block was kept per core and a save made on one core was missing on the other.
## The cartridge's battery, a Controller Pak and a 64DD disk are three different
## objects, and RetroXR's forks of both cores answer each by its own memory id
## (N64Card.MEMORY_*, extensions/libretro-godot/src/N64SaveRegions.hpp). Bound
## here through Libretro.SetSaveRegionPath:
##
##   the cartridge's EEPROM / SRAM / FlashRAM  save/carts/n64/<stem>/<save_id>.{eep,sra,fla}
##   a 64DD disk's image                       save/carts/n64dd/<stem>/<save_id>.ndd
##   a Controller Pak                          its card file (SystemPorts.bind_pak_storage)
##
## A buildbot core does not answer the ids. The cartridge's media are then taken
## from the same place inside SAVE_RAM (the fallback offset), which is the same in
## every N64 core, so the files stay shared; a disk is then saved by the core
## itself, as before.
class_name N64SaveMedia
extends RefCounted

## Cores whose SAVE_RAM is save_memory_data (eeprom, four paks, sram, flashram):
## the fallback offsets are only true for them.
const CORE_PREFIXES: Array[String] = ["mupen64plus_next", "parallel_n64"]

## Netplay payload key (var_to_bytes of {NET_KEY: {memory id: bytes}}).
const NET_KEY := "n64_save_media"


static func applies(systemid: String, core: String) -> bool:
	if systemid != "n64" and systemid != "n64dd":
		return false
	for prefix: String in CORE_PREFIXES:
		if core.begins_with(prefix):
			return true
	return false


## Whether this build of the extension has save regions. Without them the old
## per-core block (SramPaths.legacy_core_save) is all there is.
static func supported(lib: Object) -> bool:
	return lib != null and lib.has_method("SetSaveRegionPath")


## The cartridge media's files, [[memory id, path, fallback offset, size], ...].
## Empty without a cartridge.
static func cart_bindings(rom_path: String, save_id: String) -> Array:
	var out: Array = []
	if rom_path.is_empty() or save_id.is_empty():
		return out
	for m: Array in N64Card.CART_MEDIA:
		out.append([int(m[0]), SramPaths.medium_save_path("n64", rom_path, save_id, str(m[1])),
			int(m[2]), int(m[3])])
	return out


static func disk_save_path(disk_rom: String, save_id: String) -> String:
	return SramPaths.medium_save_path("n64dd", disk_rom, save_id, "ndd")


## Bind a run's media. `cart_rom`/`cart_id` and `disk_rom`/`disk_id` empty for
## the medium that is not there, which unbinds it. `local` false is a netplay
## run: no file is read or written, every peer starts from the host's bytes.
static func bind(lib: Object, core: String, cart_rom: String, cart_id: String,
		disk_rom: String, disk_id: String, local := true) -> void:
	var bound: Array[String] = []
	var cart := cart_bindings(cart_rom, cart_id)
	if cart.is_empty():
		for m: Array in N64Card.CART_MEDIA:
			lib.call("ClearSaveRegion", int(m[0]))
	else:
		for b: Array in cart:
			var path := str(b[1]) if local else ""
			lib.call("SetSaveRegionPath", int(b[0]), path, int(b[2]), int(b[3]))
		bound.append("cartridge %s (%s)" % [cart_id, cart_rom.get_file()])

	if disk_rom.is_empty() or disk_id.is_empty():
		lib.call("ClearSaveRegion", N64Card.MEMORY_DD_DISK)
	else:
		var path := disk_save_path(disk_rom, disk_id)
		if local:
			adopt_core_disk_save(path, disk_rom, core)
		# No fallback: a disk is no part of the SAVE_RAM block a core without the
		# id has. Such a core keeps its own .disk_save, as it always did.
		lib.call("SetSaveRegionPath", N64Card.MEMORY_DD_DISK, path if local else "", -1, 0)
		bound.append("64DD disk %s (%s)" % [disk_id, disk_rom.get_file()])

	print("[N64SaveMedia] %s: %s%s" % [core, ", ".join(bound) if not bound.is_empty() else "no media",
		"" if local else " (netplay: the host's bytes, no files)"])


## The bytes of every medium file that exists, for the netplay cold start. A
## medium with no file is left out: each peer's core then keeps its own blank,
## which is the same blank on every peer running the same core.
static func pack_for_net(cart_rom: String, cart_id: String, disk_rom: String,
		disk_id: String) -> PackedByteArray:
	var media := {}
	for b: Array in cart_bindings(cart_rom, cart_id):
		var path := str(b[1])
		if FileAccess.file_exists(path):
			media[int(b[0])] = FileAccess.get_file_as_bytes(path)
	if not disk_rom.is_empty() and not disk_id.is_empty():
		var path := disk_save_path(disk_rom, disk_id)
		if FileAccess.file_exists(path):
			media[N64Card.MEMORY_DD_DISK] = FileAccess.get_file_as_bytes(path)
	if media.is_empty():
		return PackedByteArray()
	return var_to_bytes({NET_KEY: media})


## pack_for_net's media, {memory id: bytes}; empty for anything else.
static func unpack_net(bytes: PackedByteArray) -> Dictionary:
	# Shorter than a Variant's header: an older peer's whole block, or nothing.
	# (bytes_to_var would say so as an engine error.)
	if bytes.size() < 8:
		return {}
	var v: Variant = bytes_to_var(bytes)
	if not (v is Dictionary) or not (v as Dictionary).has(NET_KEY):
		return {}
	var media: Variant = (v as Dictionary)[NET_KEY]
	return media if media is Dictionary else {}


## Before the frontend kept a disk's writes, each core kept them itself: next to
## the disk for mupen64plus_next (<disk>.disk_save), and in its system folder
## under a name hashed from the disk for parallel_n64. The first run with a disk
## and no .ndd takes the newest of those, COPIED (the core's file stays where it
## is), so a disk saved on before keeps what is on it.
static func adopt_core_disk_save(dest: String, disk_rom: String, core: String) -> void:
	if dest.is_empty() or FileAccess.file_exists(dest):
		return
	var candidates: Array[String] = [disk_rom + ".disk_save"]
	var staged := parallel_staged_disk_save(disk_rom)
	if not staged.is_empty():
		candidates.append(staged)
	var best := ""
	var best_mtime := -1
	for c: String in candidates:
		if FileAccess.file_exists(c) and FileAccess.get_modified_time(c) > best_mtime:
			best = c
			best_mtime = FileAccess.get_modified_time(c)
	if best.is_empty():
		return
	DirAccess.make_dir_recursive_absolute(dest.get_base_dir())
	var err := DirAccess.copy_absolute(best, dest)
	if err != OK:
		push_warning("[N64SaveMedia] cannot adopt %s's disk save %s as %s (%s)"
			% [core, best, dest, error_string(err)])
		return
	print("[N64SaveMedia] adopted the core's disk save %s -> %s" % [best, dest])


## parallel_n64's <system>/parallel_n64_dd_<hash>.ndd.disk_save for this disk
## (dd_staged_name in its libretro.c: FNV-1a 64 over the image's first 64 KiB,
## then its length), or "" when the disk cannot be read.
static func parallel_staged_disk_save(disk_rom: String) -> String:
	var f := FileAccess.open(disk_rom, FileAccess.READ)
	if f == null:
		return ""
	var size := f.get_length()
	var head := f.get_buffer(mini(size, 0x10000))
	f.close()
	return CoreDownloadManager.default_system_dir("parallel_n64").path_join(
		"parallel_n64_dd_%s.ndd.disk_save" % fnv1a64_hex(head, size))


## FNV-1a 64 of `bytes`, then of `length` folded in as one more step, as
## dd_staged_name does. In 32-bit halves: a GDScript int is 64-bit and signed, and
## a product that overflows it is not promised to wrap.
##
## Seeded with dd_staged_name's 1469598103934665603 (0x14650FB0739D0383), which is
## the standard offset basis, 14695981039346656037, one digit short. The core's
## number is what names its file, so it is the one used here.
static func fnv1a64_hex(bytes: PackedByteArray, length: int) -> String:
	var hi := 0x14650FB0
	var lo := 0x739D0383
	for b in bytes:
		lo = lo ^ b
		var r := _fnv_mul(hi, lo)
		hi = r[0]
		lo = r[1]
	hi = hi ^ ((length >> 32) & 0xFFFFFFFF)
	lo = lo ^ (length & 0xFFFFFFFF)
	var r2 := _fnv_mul(hi, lo)
	return "%08x%08x" % [r2[0], r2[1]]


## (hi, lo) * 0x100000001B3 mod 2^64, each half 32 bits.
static func _fnv_mul(hi: int, lo: int) -> Array[int]:
	var low := lo * 0x1B3
	var new_lo := low & 0xFFFFFFFF
	var new_hi := (hi * 0x1B3 + lo * 0x100 + (low >> 32)) & 0xFFFFFFFF
	return [new_hi, new_lo]
