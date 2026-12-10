## pc_blank_disk_tests — the empty hard disk a PC's second disk starts as (PcBlankDisk): a dynamic VHD with one formatted FAT16
## partition, written without overwriting anything.
##
## Read back by the rules the core reads a sparse VHD by (dosbox_pure bios_disk.cpp sparseVhd::Init: the footer copy at sector 0 equals
## the last sector, the checksums, the table, no parent) and by the FAT16 rules (the BIOS parameter block adds up, the cluster count is
## FAT16's, both FATs open with the media byte). The same files were also checked once with qemu-img, sfdisk, fsck.fat and mtools
## (docs/dev/pc.md): none of which this suite can run, so it holds the numbers they agreed on.
##
## No node, no core. Writes only into a scratch folder under user://.
##
##   "$godot" --headless --path RetroXR res://Tests/pc_blank_disk_tests.tscn
extends "res://Tests/test_suite.gd"

const EXPECTED_CASES := 106
const SCRATCH := "user://pc_blank_disk_tests"


func _ready() -> void:
	suite_tag = "blankdisk"
	get_tree().create_timer(60.0).timeout.connect(func() -> void:
		push_error("[blankdisk] TIMEOUT")
		get_tree().quit(1))
	_group_sizes()
	_group_vhd()
	_group_mbr()
	_group_fat()
	_group_files()
	if EXPECTED_CASES > 0:
		_eq(_case_count(), EXPECTED_CASES, "suite/every case ran")
	_finish()


func _be32(b: PackedByteArray, at: int) -> int:
	return (b[at] << 24) | (b[at + 1] << 16) | (b[at + 2] << 8) | b[at + 3]


func _be64(b: PackedByteArray, at: int) -> int:
	return (_be32(b, at) << 32) | _be32(b, at + 4)


## The VHD checksum as the spec has it: the one's complement of the sum of the bytes, the field itself as zero.
func _checksum(b: PackedByteArray, field_at: int) -> int:
	var sum := 0
	for i in b.size():
		if i < field_at or i >= field_at + 4:
			sum += b[i]
	return (~sum) & 0xFFFFFFFF


func _group_sizes() -> void:
	for mb in [16, 100, 512, 1024, 2000]:
		var total := PcBlankDisk.total_sectors(mb)
		_eq(total % PcBlankDisk.CYLINDER_SECTORS, 0, "sizes/%d MB is a whole number of cylinders" % mb)
		_ok(absi(total * 512 - mb * 1048576) < PcBlankDisk.CYLINDER_SECTORS * 512, "sizes/%d MB is %d MB (within a cylinder)" % [mb, total * 512 / 1048576])
	_eq(PcBlankDisk.total_sectors(1), PcBlankDisk.total_sectors(PcBlankDisk.MIN_MB), "sizes/a disk below the smallest is the smallest")
	_eq(PcBlankDisk.total_sectors(99999), PcBlankDisk.total_sectors(PcBlankDisk.MAX_MB), "sizes/a disk above the biggest is the biggest")
	for mb in [16, 32, 100, 512, 1024, 1040, 2000]:
		var part := PcBlankDisk.total_sectors(mb) - PcBlankDisk.PARTITION_START
		var lay := PcBlankDisk.fat_layout(part)
		var clusters := int(lay["clusters"])
		_ok(clusters >= 4085 and clusters <= 65524, "sizes/%d MB is FAT16 (%d clusters of %d sectors)" % [mb, clusters, int(lay["spc"])])
		_ok(int(lay["fat_sectors"]) * 512 >= (clusters + 2) * 2, "sizes/%d MB: the FAT has an entry for every cluster" % mb)
		_ok(int(lay["spc"]) & (int(lay["spc"]) - 1) == 0, "sizes/%d MB: clusters are a power of two sectors" % mb)


func _group_vhd() -> void:
	var f := PcBlankDisk.build(1024)
	var total := PcBlankDisk.total_sectors(1024)
	_eq(f.size() % 512, 0, "vhd/the file is whole sectors")
	_ok(f.size() < 4 * 1024 * 1024, "vhd/a gigabyte is a small file (%d KB): one block holds the data" % (f.size() / 1024))
	var head := f.slice(0, 512)
	var foot := f.slice(f.size() - 512)
	_eq(head, foot, "vhd/the footer copy at the start equals the footer at the end, byte for byte (the core refuses one that differs)")
	_eq(head.slice(0, 8).get_string_from_ascii(), "conectix", "vhd/the footer's cookie")
	_eq(_be32(head, 60), 3, "vhd/a dynamic disk (type 3)")
	_eq(_be64(head, 16), 512, "vhd/its header follows the footer copy")
	_eq(_be64(head, 40), total * 512, "vhd/original size is the capacity")
	_eq(_be64(head, 48), total * 512, "vhd/current size is the capacity")
	_eq(PcDisks.virtual_size("user://nothing"), 0, "vhd/(a missing file has no size)")
	_eq(_be32(head, 64), _checksum(head, 64), "vhd/the footer checksum is right")
	var hdr := f.slice(512, 1536)
	_eq(hdr.slice(0, 8).get_string_from_ascii(), "cxsparse", "vhd/the dynamic header's cookie")
	_eq(_be32(hdr, 36), _checksum(hdr, 36), "vhd/the header checksum is right")
	_eq(_be64(hdr, 8), -1, "vhd/no next structure")
	_eq(_be64(hdr, 16), 1536, "vhd/the table follows the header")
	_eq(_be32(hdr, 32), 2 * 1024 * 1024, "vhd/blocks are 2 MiB")
	var blocks := _be32(hdr, 28)
	_eq(blocks, (total * 512 + 2 * 1024 * 1024 - 1) / (2 * 1024 * 1024), "vhd/the table has exactly the entries the capacity needs (the core asserts it)")
	var parent_name_empty := true
	for i in range(64, 64 + 512):
		if hdr[i] != 0:
			parent_name_empty = false
	_ok(parent_name_empty, "vhd/no parent disk")
	var table_sectors := (blocks * 4 + 511) / 512
	_eq(_be32(f, 1536), 3 + table_sectors, "vhd/block 0 starts right after the table")
	var allocated := 0
	for i in blocks:
		if _be32(f, 1536 + i * 4) != 0xFFFFFFFF:
			allocated += 1
	_eq(allocated, 1, "vhd/only block 0 is allocated")
	_eq(f.size(), (3 + table_sectors + 1 + 4096 + 1) * 512, "vhd/footer copy, header, table, one block with its bitmap, footer")
	_eq(f[(3 + table_sectors) * 512], 0xFF, "vhd/block 0's bitmap says every sector is in use")
	var f2 := PcBlankDisk.build(1024)
	_ok(f.slice(68, 84) != f2.slice(68, 84), "vhd/every disk has its own unique id")


func _group_mbr() -> void:
	var f := PcBlankDisk.build(1024)
	var table_sectors := (_be32(f.slice(512, 1536), 28) * 4 + 511) / 512
	var data_at := (3 + table_sectors + 1) * 512
	var mbr := f.slice(data_at, data_at + 512)
	var total := PcBlankDisk.total_sectors(1024)
	_eq(mbr.decode_u16(510), 0xAA55, "mbr/the boot signature")
	_eq(mbr[446], 0, "mbr/the partition is not active: nothing boots from this disk")
	_eq(mbr.decode_u32(446 + 8), 63, "mbr/the partition starts one track in")
	_eq(mbr.decode_u32(446 + 12), total - 63, "mbr/and runs to the end of the disk")
	_eq(mbr[446 + 4], 0x0E, "mbr/a FAT16 LBA partition (it ends past cylinder 1023)")
	for e in range(1, 4):
		var empty := true
		for i in 16:
			if mbr[446 + e * 16 + i] != 0:
				empty = false
		_ok(empty, "mbr/entry %d is empty" % (e + 1))
	var small := PcBlankDisk.build(100)
	var small_mbr := small.slice((3 + 1 + 1) * 512, (3 + 1 + 1) * 512 + 512)
	_eq(small_mbr[446 + 4], 0x06, "mbr/a disk that fits under cylinder 1024 is plain FAT16 (0x06)")
	# The CHS of the first sector: cylinder 0, head 1, sector 1 -- track 0 is the MBR's.
	_eq(Array(mbr.slice(447, 450)), [1, 1, 0], "mbr/the partition's first sector is cylinder 0, head 1, sector 1")
	_eq(Array(mbr.slice(451, 454)), [15, 0xFF, 0xFF], "mbr/and its end, past cylinder 1023, is the 'use LBA' triple")


func _group_fat() -> void:
	for mb in [32, 1024]:
		var f := PcBlankDisk.build(mb)
		var blocks := _be32(f.slice(512, 1536), 28)
		var data_at := (3 + (blocks * 4 + 511) / 512 + 1) * 512
		var boot := f.slice(data_at + 63 * 512, data_at + 64 * 512)
		var total := PcBlankDisk.total_sectors(mb)
		var part := total - 63
		_eq(boot.decode_u16(510), 0xAA55, "fat/%d MB: the boot sector's signature" % mb)
		_eq(boot.decode_u16(11), 512, "fat/%d MB: 512-byte sectors" % mb)
		var spc := boot[13]
		var reserved := boot.decode_u16(14)
		var fats := boot[16]
		var root := boot.decode_u16(17)
		var fat_sectors := boot.decode_u16(22)
		_eq(fats, 2, "fat/%d MB: two FATs" % mb)
		_eq(boot[21], 0xF8, "fat/%d MB: a fixed disk" % mb)
		_eq(boot.decode_u16(24), 63, "fat/%d MB: 63 sectors a track (what the core reads the geometry from)" % mb)
		_eq(boot.decode_u16(26), 16, "fat/%d MB: 16 heads" % mb)
		_eq(boot.decode_u32(28), 63, "fat/%d MB: 63 hidden sectors, the MBR's track" % mb)
		var declared := boot.decode_u16(19) if boot.decode_u16(19) != 0 else boot.decode_u32(32)
		_eq(declared, part, "fat/%d MB: the sector count is the partition's" % mb)
		var data_start := reserved + fats * fat_sectors + root * 32 / 512
		var clusters := (part - data_start) / spc
		_ok(clusters >= 4085 and clusters <= 65524, "fat/%d MB: FAT16 by its cluster count (%d)" % [mb, clusters])
		_ok(fat_sectors * 512 >= (clusters + 2) * 2, "fat/%d MB: the FAT covers every cluster" % mb)
		_eq(boot.slice(54, 62).get_string_from_ascii(), "FAT16   ", "fat/%d MB: the file system type says FAT16" % mb)
		var fat1 := f.slice(data_at + (63 + reserved) * 512, data_at + (63 + reserved + fat_sectors) * 512)
		var fat2 := f.slice(data_at + (63 + reserved + fat_sectors) * 512, data_at + (63 + reserved + 2 * fat_sectors) * 512)
		_eq(fat1, fat2, "fat/%d MB: the two FATs are the same" % mb)
		_eq(fat1.decode_u16(0), 0xFF00 | boot[21], "fat/%d MB: the FAT opens with the media byte" % mb)
		_eq(fat1.decode_u16(2), 0xFFFF, "fat/%d MB: and the end mark" % mb)
		var used := 0
		for i in range(2, clusters + 2):
			if fat1.decode_u16(i * 2) != 0:
				used += 1
		_eq(used, 0, "fat/%d MB: every cluster is free" % mb)
		var root_at := data_at + (63 + reserved + 2 * fat_sectors) * 512
		var root_empty := true
		for i in root * 32:
			if f[root_at + i] != 0:
				root_empty = false
				break
		_ok(root_empty, "fat/%d MB: the root directory is empty" % mb)
		_ok(root_at + root * 32 <= data_at + 2 * 1024 * 1024, "fat/%d MB: all of it is inside block 0" % mb)


func _group_files() -> void:
	var dir := ProjectSettings.globalize_path(SCRATCH)
	_rm(dir)
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir.path_join("new disk.vhd")
	_ok(PcBlankDisk.create(path, 256), "files/a disk is written")
	_ok(FileAccess.file_exists(path) and not FileAccess.file_exists(path + ".part"), "files/in one piece, no half-written file left")
	_eq(PcDisks.virtual_size(path), PcBlankDisk.total_sectors(256) * 512, "files/PcDisks reads its capacity (%d)" % PcDisks.virtual_size(path))
	var before := FileAccess.get_file_as_bytes(path)
	_ok(not PcBlankDisk.create(path, 256), "files/a disk is never written over a file")
	_eq(FileAccess.get_file_as_bytes(path), before, "files/and the file that was there is untouched")
	_eq(PcDisks.size_text(PcDisks.virtual_size(path)), "256 MB", "files/its sticker says its size")
	_rm(dir)


func _rm(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)
