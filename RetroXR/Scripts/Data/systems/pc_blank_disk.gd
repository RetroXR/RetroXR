## PcBlankDisk — an empty, ready-to-use hard disk image for a second disk (the PC's D:).
##
## A hard disk object's file is normally made by dosbox_pure's own OS install (PcDisks). A SECOND disk has nothing to install
## onto it, so RetroXR makes the file itself: a DYNAMIC VHD (the format the core reads and the one its installs write), one
## partition of type FAT16 from sector 63 to the end, formatted, so Windows sees a drive with a letter the moment it boots.
## Only the first 2 MiB block holds data (MBR, boot sector, two FATs, the root directory); every other block is unallocated, so
## a 1 GB disk is a 2 MB file until something is written to it.
##
## Layout (it is the core's own, dosbox_pure bios_disk.cpp sparseVhd::Export / Init, which reads it back strictly: the footer
## copy at sector 0 must equal the footer in the last sector byte for byte, the header's table must be as long as the capacity
## needs, and there must be no parent):
##   0     footer copy (512)           1536 + table   block 0: a bitmap sector, then 4096 data sectors
##   512   dynamic header (1024)       ...            footer (512)
##   1536  allocation table (4 bytes a block, padded to whole sectors with 0xFF)
## Geometry: 16 heads, 63 sectors a track (what the core assumes for a disk without a partition table and what the boot sector
## says), capacity a whole number of cylinders.
##
## Pure: bytes in, bytes out, one function writes a file and never over one that exists. A suite checks the result with
## qemu-img, sfdisk and fsck.fat as well as its own reading of the fields.
class_name PcBlankDisk
extends RefCounted

const SECTOR := 512
const HEADS := 16
const SECTORS_PER_TRACK := 63
const CYLINDER_SECTORS := HEADS * SECTORS_PER_TRACK
## The partition starts one track in, as DOS and Windows lay it out.
const PARTITION_START := SECTORS_PER_TRACK
const BLOCK_BYTES := 2 * 1024 * 1024
const BLOCK_SECTORS := BLOCK_BYTES / SECTOR
## The sizes a blank disk comes in, MB. FAT16 tops out just under 2 GB (65524 clusters of 32 KB): 2000 MB is the biggest that stays FAT16.
const DEFAULT_MB := 1024
const MIN_MB := 16
const MAX_MB := 2000
## FAT16's cluster count must stay under this (a bigger count is FAT32 to every reader).
const MAX_CLUSTERS := 65524
const ROOT_ENTRIES := 512
const VOLUME_LABEL := "NO NAME    "
const FILE_SYSTEM := "FAT16   "


## Capacity in sectors for `megabytes`: clamped to the sizes above, a whole number of cylinders.
static func total_sectors(megabytes: int) -> int:
	var mb := clampi(megabytes, MIN_MB, MAX_MB)
	return (mb * 1048576 / SECTOR) / CYLINDER_SECTORS * CYLINDER_SECTORS


## The sizes of a formatted partition: {spc, fat_sectors, root_sectors, clusters, data_start (from the partition's first sector)}. The
## cluster is the smallest power of two (in sectors) that keeps the count of clusters, once the FATs are paid for, under FAT16's limit.
static func fat_layout(partition_sectors: int) -> Dictionary:
	var root_sectors := ROOT_ENTRIES * 32 / SECTOR
	var spc := 1
	while true:
		var fat_sectors := 1
		for _i in 8:
			var clusters := (partition_sectors - 1 - 2 * fat_sectors - root_sectors) / spc
			var need := ((clusters + 2) * 2 + SECTOR - 1) / SECTOR
			if need == fat_sectors:
				break
			fat_sectors = need
		var count := (partition_sectors - 1 - 2 * fat_sectors - root_sectors) / spc
		if count <= MAX_CLUSTERS or spc >= 64:
			return {"spc": spc, "fat_sectors": fat_sectors, "root_sectors": root_sectors, "clusters": count,
				"data_start": 1 + 2 * fat_sectors + root_sectors}
		spc *= 2
	return {}


## The partition table's CHS triple for an absolute sector (cylinder over 1023 is written as 1023, the usual way of saying "use LBA").
static func chs(sector: int) -> PackedByteArray:
	var cyl := sector / CYLINDER_SECTORS
	var rest := sector % CYLINDER_SECTORS
	var head := rest / SECTORS_PER_TRACK
	var sec := rest % SECTORS_PER_TRACK + 1
	if cyl > 1023:
		cyl = 1023
		head = HEADS - 1
		sec = SECTORS_PER_TRACK
	return PackedByteArray([head, (sec & 0x3F) | ((cyl >> 2) & 0xC0), cyl & 0xFF])


## Sector 0: no boot code (a data disk), one FAT16 partition, 0x55AA.
static func mbr(total: int) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(SECTOR)
	var part := total - PARTITION_START
	var at := 446
	out[at] = 0x00  # not active: nothing boots from it
	var first := chs(PARTITION_START)
	var last := chs(total - 1)
	for i in 3:
		out[at + 1 + i] = first[i]
		out[at + 5 + i] = last[i]
	# 0x06 = FAT16B (CHS), 0x0E = FAT16 LBA, which is what a partition that ends past cylinder 1023 is.
	out[at + 4] = 0x0E if total - 1 >= 1024 * CYLINDER_SECTORS else 0x06
	out.encode_u32(at + 8, PARTITION_START)
	out.encode_u32(at + 12, part)
	out[510] = 0x55
	out[511] = 0xAA
	return out


## The partition's boot sector: the BIOS parameter block, a boot message and 0x55AA.
static func boot_sector(partition_sectors: int, serial: int) -> PackedByteArray:
	var lay := fat_layout(partition_sectors)
	var out := PackedByteArray()
	out.resize(SECTOR)
	# jmp short +0x3C; nop -- over the BPB to the boot code
	out[0] = 0xEB
	out[1] = 0x3C
	out[2] = 0x90
	var name := "RETROXR "
	for i in 8:
		out[3 + i] = name.unicode_at(i)
	out.encode_u16(11, SECTOR)
	out[13] = int(lay["spc"])
	out.encode_u16(14, 1)  # reserved sectors: the boot sector
	out[16] = 2  # FATs
	out.encode_u16(17, ROOT_ENTRIES)
	if partition_sectors < 65536:
		out.encode_u16(19, partition_sectors)
	out[21] = 0xF8  # fixed disk
	out.encode_u16(22, int(lay["fat_sectors"]))
	out.encode_u16(24, SECTORS_PER_TRACK)
	out.encode_u16(26, HEADS)
	out.encode_u32(28, PARTITION_START)  # hidden sectors
	if partition_sectors >= 65536:
		out.encode_u32(32, partition_sectors)
	out[36] = 0x80  # drive number
	out[38] = 0x29  # extended boot signature
	out.encode_u32(39, serial)
	for i in 11:
		out[43 + i] = VOLUME_LABEL.unicode_at(i)
	for i in 8:
		out[54 + i] = FILE_SYSTEM.unicode_at(i)
	# Boot code: a data disk, nothing boots from it -- stop the machine (cli; hlt; jmp back) if the BIOS tries.
	var code := PackedByteArray([0xFA, 0xF4, 0xEB, 0xFD])
	for i in code.size():
		out[62 + i] = code[i]
	out[510] = 0x55
	out[511] = 0xAA
	return out


## One FAT (16-bit entries): the media descriptor and the end mark, every cluster free.
static func fat_table(fat_sectors: int) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(fat_sectors * SECTOR)
	out.encode_u16(0, 0xFFF8)
	out.encode_u16(2, 0xFFFF)
	return out


## The VHD's 512-byte footer for a disk of `total` sectors.
static func footer(total: int, stamp: int, unique_id: PackedByteArray) -> PackedByteArray:
	var f := PackedByteArray()
	f.resize(SECTOR)
	var cookie := "conectix"
	for i in 8:
		f[i] = cookie.unicode_at(i)
	_be32(f, 8, 0x00000002)
	_be32(f, 12, 0x00010000)
	_be64(f, 16, SECTOR)  # the dynamic header follows the footer copy
	_be32(f, 24, stamp)
	var app := "rxrd"
	for i in 4:
		f[28 + i] = app.unicode_at(i)
	_be16(f, 32, 5)
	_be16(f, 34, 3)
	var os_name := "Wi2k"
	for i in 4:
		f[36 + i] = os_name.unicode_at(i)
	_be64(f, 40, total * SECTOR)
	_be64(f, 48, total * SECTOR)
	_be16(f, 56, mini(total / CYLINDER_SECTORS, 65535))
	f[58] = HEADS
	f[59] = SECTORS_PER_TRACK
	_be32(f, 60, 3)  # dynamic
	for i in 16:
		f[68 + i] = unique_id[i]
	_be32(f, 64, _checksum(f))
	return f


## The dynamic header (1024 bytes): where the table is, how many blocks, how big.
static func sparse_header(blocks: int) -> PackedByteArray:
	var h := PackedByteArray()
	h.resize(1024)
	var cookie := "cxsparse"
	for i in 8:
		h[i] = cookie.unicode_at(i)
	_be64(h, 8, -1)  # no next structure
	_be64(h, 16, 1536)  # the table
	_be32(h, 24, 0x00010000)
	_be32(h, 28, blocks)
	_be32(h, 32, BLOCK_BYTES)
	_be32(h, 36, _checksum(h))
	return h


## The whole file for a disk of about `megabytes`: footer copy, header, table, block 0, footer.
static func build(megabytes: int = DEFAULT_MB, serial: int = 0, stamp: int = 0, unique_id: PackedByteArray = PackedByteArray()) -> PackedByteArray:
	var total := total_sectors(megabytes)
	var part := total - PARTITION_START
	var lay := fat_layout(part)
	var blocks := (total + BLOCK_SECTORS - 1) / BLOCK_SECTORS
	var table_sectors := (blocks * 4 + SECTOR - 1) / SECTOR
	if unique_id.size() != 16:
		unique_id = Crypto.new().generate_random_bytes(16)
		unique_id[6] = (unique_id[6] & 0x0F) | 0x40
		unique_id[8] = (unique_id[8] & 0x3F) | 0x80
	if serial == 0:
		serial = Crypto.new().generate_random_bytes(4).decode_u32(0)
	if stamp == 0:
		stamp = maxi(0, int(Time.get_unix_time_from_system()) - 946684800)
	var foot := footer(total, stamp, unique_id)

	# block 0's data: the sectors that are not zero
	var data := PackedByteArray()
	data.resize(BLOCK_BYTES)
	var sector0 := mbr(total)
	for i in SECTOR:
		data[i] = sector0[i]
	var boot := boot_sector(part, serial)
	var fat := fat_table(int(lay["fat_sectors"]))
	var boot_at := PARTITION_START * SECTOR
	for i in SECTOR:
		data[boot_at + i] = boot[i]
	var fat1 := boot_at + SECTOR
	var fat2 := fat1 + int(lay["fat_sectors"]) * SECTOR
	for i in fat.size():
		data[fat1 + i] = fat[i]
		data[fat2 + i] = fat[i]
	assert(fat2 + int(lay["fat_sectors"]) * SECTOR + int(lay["root_sectors"]) * SECTOR <= BLOCK_BYTES)

	var out := PackedByteArray()
	out.append_array(foot)
	out.append_array(sparse_header(blocks))
	var table := PackedByteArray()
	table.resize(table_sectors * SECTOR)
	table.fill(0xFF)
	_be32(table, 0, 3 + table_sectors)  # block 0 starts right after the table, in sectors
	out.append_array(table)
	var bitmap := PackedByteArray()
	bitmap.resize(SECTOR)
	bitmap.fill(0xFF)  # the block is fully used
	out.append_array(bitmap)
	out.append_array(data)
	out.append_array(foot)
	return out


## Write a blank disk to `path`: false (and nothing written) when a file is already there, or on a write error. Never over a file.
static func create(path: String, megabytes: int = DEFAULT_MB) -> bool:
	if FileAccess.file_exists(path):
		push_error("[PcDisk] %s already exists: a blank disk is never written over a file" % path)
		return false
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var tmp := path + ".part"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("[PcDisk] cannot write %s (error %d)" % [tmp, FileAccess.get_open_error()])
		return false
	var bytes := build(megabytes)
	f.store_buffer(bytes)
	f.close()
	if DirAccess.rename_absolute(tmp, path) != OK:
		push_error("[PcDisk] cannot move %s to %s" % [tmp, path])
		DirAccess.remove_absolute(tmp)
		return false
	print("[PcDisk] a blank %d MB disk (FAT16, one partition) made: %s (%d KB on disk)" % [megabytes, path, bytes.size() / 1024])
	return true


static func _be16(b: PackedByteArray, at: int, v: int) -> void:
	b[at] = (v >> 8) & 0xFF
	b[at + 1] = v & 0xFF


static func _be32(b: PackedByteArray, at: int, v: int) -> void:
	for i in 4:
		b[at + i] = (v >> (24 - 8 * i)) & 0xFF


static func _be64(b: PackedByteArray, at: int, v: int) -> void:
	for i in 8:
		b[at + i] = (v >> (56 - 8 * i)) & 0xFF


## The VHD checksum: the one's complement of the byte sum, the checksum field itself counting as zero (it is, when this runs).
static func _checksum(b: PackedByteArray) -> int:
	var sum := 0
	for v in b:
		sum += v
	return (~sum) & 0xFFFFFFFF
