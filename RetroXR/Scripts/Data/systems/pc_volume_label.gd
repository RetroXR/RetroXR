class_name PcVolumeLabel
extends RefCounted
## The name a PC's hard disk carries INSIDE it: the FAT volume label Windows or DOS writes (`LABEL`, a drive's Properties).
##
## The sticker on a disk object is the player's own text (PcDisks.clean_label); a label set in the guest never reached it, so the
## disk kept saying "NEW DISK" after D: was renamed in Windows 98. This reads the label out of the disk's VHD, read-only and only
## while no core holds the file (the storage asks once the disk is home).
##
## Where a FAT volume keeps its label: an entry of the ROOT DIRECTORY with the volume attribute (0x08), which is what `LABEL` and
## Windows write, and a copy in the boot sector's BPB (FAT16 offset 43, FAT32 offset 71), which formatting writes ("NO NAME" while
## there is none). The directory entry wins; the boot sector is the fallback. A FAT32 root directory is a cluster chain: only its
## first cluster is read (a label is written into the first free slot of the directory, and a freshly renamed volume has few entries).
##
## A dynamic VHD (the kind the core makes and PcBlankDisk writes) is read through its allocation table; a fixed one is the raw
## image plus its 512-byte footer. Anything else, or any structure that does not add up, answers "".

const SECTOR := 512
## The BPB's "no label" text, which is not a name.
const NO_NAME := "NO NAME"
## A label's length on disk.
const LABEL_BYTES := 11


## The volume label of the first partition (or of a disk with no partition table) of the VHD at `path`, trimmed; "" when it has
## none, when the file is no VHD, or when it cannot be read.
static func read(path: String) -> String:
	var f := _open(path)
	if f == null:
		return ""
	var vhd := _vhd_info(f)
	if vhd.is_empty():
		f.close()
		return ""
	var label := _label_of(f, vhd)
	f.close()
	return label


## Where virtual byte `offset` of the VHD at `path` is in the FILE, or -1 for a block the table has not allocated (reads as zeros)
## and for anything that is not a VHD. A fixture writes through this to put bytes where a guest would.
static func file_offset(path: String, offset: int) -> int:
	var f := _open(path)
	if f == null:
		return -1
	var vhd := _vhd_info(f)
	var at := -1 if vhd.is_empty() else _locate(f, vhd, offset)
	f.close()
	return at


static func _open(path: String) -> FileAccess:
	if not FileAccess.file_exists(path):
		return null
	return FileAccess.open(path, FileAccess.READ)


## {fixed: bool, size: virtual bytes, table: offset of the table, entries, block: block bytes} or {} for a file that is no VHD.
static func _vhd_info(f: FileAccess) -> Dictionary:
	var length := f.get_length()
	if length < 2 * SECTOR:
		return {}
	f.seek(length - SECTOR)
	var footer := f.get_buffer(SECTOR)
	if footer.size() < SECTOR or footer.slice(0, 8).get_string_from_ascii() != "conectix":
		return {}
	var size := _be(footer, 48, 8)
	var kind := _be(footer, 60, 4)
	if kind == 2:
		return {"fixed": true, "size": size}
	if kind != 3:
		return {}
	var header_at := _be(footer, 16, 8)
	if header_at <= 0 or header_at + 1024 > length:
		return {}
	f.seek(header_at)
	var header := f.get_buffer(1024)
	if header.size() < 1024 or header.slice(0, 8).get_string_from_ascii() != "cxsparse":
		return {}
	var entries := _be(header, 28, 4)
	var block := _be(header, 32, 4)
	if entries <= 0 or block < SECTOR or block % SECTOR != 0:
		return {}
	return {"fixed": false, "size": size, "table": _be(header, 16, 8), "entries": entries, "block": block}


## The file offset of virtual byte `offset`, -1 when unallocated.
static func _locate(f: FileAccess, vhd: Dictionary, offset: int) -> int:
	if offset < 0 or offset >= int(vhd["size"]):
		return -1
	if bool(vhd["fixed"]):
		return offset
	var block := int(vhd["block"])
	var index := offset / block
	if index >= int(vhd["entries"]):
		return -1
	f.seek(int(vhd["table"]) + index * 4)
	var raw := f.get_buffer(4)
	if raw.size() < 4:
		return -1
	var sector := _be(raw, 0, 4)
	if sector == 0xFFFFFFFF:
		return -1
	# Each block opens with a bitmap of its sectors (one bit each), padded to a whole sector.
	var bitmap := ((block / SECTOR + 7) / 8 + SECTOR - 1) / SECTOR * SECTOR
	return sector * SECTOR + bitmap + offset % block


## `length` virtual bytes from `offset`, zeros where a block is unallocated, across block edges.
static func _read(f: FileAccess, vhd: Dictionary, offset: int, length: int) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(length)
	var done := 0
	var block := int(vhd.get("block", length + SECTOR))
	while done < length:
		var at := offset + done
		var take := mini(length - done, block - at % block) if not bool(vhd["fixed"]) else length - done
		var where := _locate(f, vhd, at)
		if where >= 0:
			f.seek(where)
			var got := f.get_buffer(take)
			for i in got.size():
				out[done + i] = got[i]
		done += take
	return out


static func _label_of(f: FileAccess, vhd: Dictionary) -> String:
	var mbr := _read(f, vhd, 0, SECTOR)
	var start := 0
	# A partition table: the first entry whose type is not empty; otherwise the disk is one volume from sector 0.
	if mbr[510] == 0x55 and mbr[511] == 0xAA and not _looks_like_boot_sector(mbr):
		for i in 4:
			var at := 446 + i * 16
			if mbr[at + 4] != 0:
				start = _le(mbr, at + 8, 4)
				break
		if start == 0:
			return ""
	var boot := _read(f, vhd, start * SECTOR, SECTOR)
	if boot[510] != 0x55 or boot[511] != 0xAA or _le(boot, 11, 2) != SECTOR:
		return ""
	var spc := int(boot[13])
	var reserved := _le(boot, 14, 2)
	var fats := int(boot[16])
	var root_entries := _le(boot, 17, 2)
	var fat_sectors := _le(boot, 22, 2)
	var fat32 := fat_sectors == 0
	if fat32:
		fat_sectors = _le(boot, 36, 4)
	if spc == 0 or fats == 0 or fat_sectors == 0:
		return ""
	var data_start := start + reserved + fats * fat_sectors
	var dir: PackedByteArray
	if fat32:
		var cluster := _le(boot, 44, 4)
		dir = _read(f, vhd, (data_start + (cluster - 2) * spc) * SECTOR, spc * SECTOR)
	else:
		var root_sectors := (root_entries * 32 + SECTOR - 1) / SECTOR
		dir = _read(f, vhd, data_start * SECTOR, root_sectors * SECTOR)
	var named := _root_label(dir)
	if not named.is_empty():
		return named
	var bpb := _text(boot, 71 if fat32 else 43, LABEL_BYTES)
	return "" if bpb == NO_NAME else bpb


## The volume entry of a root directory: attribute 0x08 alone (0x0F is a long-name piece), a live entry, before the end mark.
static func _root_label(dir: PackedByteArray) -> String:
	var at := 0
	while at + 32 <= dir.size():
		var first := dir[at]
		if first == 0x00:
			break
		var attr := int(dir[at + 11])
		if first != 0xE5 and attr != 0x0F and (attr & 0x08) != 0 and (attr & 0x10) == 0:
			return _text(dir, at, LABEL_BYTES)
		at += 32
	return ""


## A boot sector starts with a jump (EB xx 90 or E9 xx xx), an MBR with boot code that is neither with a BPB's sector size at 11.
static func _looks_like_boot_sector(b: PackedByteArray) -> bool:
	return (b[0] == 0xEB or b[0] == 0xE9) and _le(b, 11, 2) == SECTOR and b[16] > 0


static func _text(b: PackedByteArray, at: int, length: int) -> String:
	var s := b.slice(at, at + length).get_string_from_ascii()
	return s.strip_edges()


static func _be(b: PackedByteArray, at: int, bytes: int) -> int:
	var v := 0
	for i in bytes:
		v = (v << 8) | int(b[at + i])
	return v


static func _le(b: PackedByteArray, at: int, bytes: int) -> int:
	var v := 0
	for i in bytes:
		v |= int(b[at + i]) << (8 * i)
	return v
