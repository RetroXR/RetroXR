## PcBoot — what a modular PC boots, and how an installed system is started without the core's menu.
##
## The rule (docs/dev/pc.md, "What the PC boots"):
##
##   a hard disk with an operating system on it   -> the operating system, whatever media is in the drives
##   no such disk, and a media in the drive        -> the media (the install, a game, DOS), as the consolized PC always did
##   neither                                        -> an error screen: insert a media
##
## dosbox_pure has no option to boot its installed OS: its menu offers "Run Installed Operating System" and remembers the
## choice in an AUTOBOOT.DBP file inside the content's save (`<save dir>/<content name>.pure.zip`, first line `O*<image name
## without .vhd>`, source: dosbox_pure_run.h ReadAutoBoot). So an OS boot hands the core a stub content of RetroXR's own (a zip
## of one text file, `RetroXR PC Boot.zip`) whose save holds exactly that line, naming the staged disk (PcDisks.stage_name).
## The stub and its save are ours entirely, so they are rewritten every run; no media or save of the player's is touched.
##
## Pure files: a suite drives it in a scratch folder.
class_name PcBoot
extends RefCounted

const KIND_OS := "os"
const KIND_MEDIA := "media"
const KIND_NONE := "none"

## The startup menu's answer for "start the computer normally".
const CHOICE_OS := "os"

const STUB_NAME := "RetroXR PC Boot"
const AUTOBOOT := "AUTOBOOT.DBP"
## The core lists only images of at least 7 MiB made of whole 512-byte sectors (dosbox_pure_libretro.cpp, the system folder scan).
const MIN_OS_BYTES := 7 * 1024 * 1024


## The BIOS, POST and panel ask repeatedly about the same archive.
static var _archives := {}


## RomLibrary resolves a ScummVM folder to the target marker that its core declares.
static func is_scummvm(path: String) -> bool:
	var ext := path.get_extension().to_lower()
	if ext.is_empty():
		return false
	if ext != "zip":
		return ext in CoreInfoDatabase.extensions_for_systemid("scummvm")
	if not FileAccess.file_exists(path):
		return false
	var stamp := FileAccess.get_modified_time(path)
	var cached: Dictionary = _archives.get(path, {})
	if cached.get("stamp") != stamp:
		var verdict := RomCompat.evaluate(path, "scummvm")
		cached = {"stamp": stamp, "marker": verdict.verdict == RomCompat.Verdict.EXTRACT}
		_archives[path] = cached
	return cached.marker


## The decision. `os_disk_id`: the id of a seated disk with an operating system on it ("" if none); `media_path`: what the
## player put in the drive ("" if nothing). `choice`: the answer of the startup menu (needs_choice): "" or CHOICE_OS keep the
## operating system, a game archive's path boots that game directly, as the consolized PC always did.
static func plan(os_disk_id: String, media_path: String, choice := "") -> Dictionary:
	if is_scummvm(media_path):
		return {"kind": KIND_MEDIA, "disk": "", "media": media_path, "game": true}
	if not os_disk_id.is_empty() and not choice.is_empty() and choice != CHOICE_OS:
		return {"kind": KIND_MEDIA, "disk": "", "media": choice, "game": true}
	if not os_disk_id.is_empty():
		return {"kind": KIND_OS, "disk": os_disk_id, "media": media_path}
	if not media_path.is_empty():
		return {"kind": KIND_MEDIA, "disk": "", "media": media_path}
	return {"kind": KIND_NONE, "disk": "", "media": ""}


## The game archives (.dosz, .zip: PcDrives.is_archive) among the media in the drives, each once, in the drives' order.
static func archives(media_paths: Array) -> Array[String]:
	var out: Array[String] = []
	for path: Variant in media_paths:
		var text := str(path)
		if not text.is_empty() and PcDrives.is_archive(text) and not out.has(text):
			out.append(text)
	return out


## Does the machine ask how to start (docs/dev/pc.md, "The startup menu"): an operating system on a seated disk AND a game archive
## in a drive. The core cannot read an archive as a disk the system sees, so the archive is a game to run on its own or nothing.
static func needs_choice(os_disk_id: String, media_paths: Array) -> bool:
	return not os_disk_id.is_empty() and not archives(media_paths).is_empty()


## Does a disk's file hold an installed system: it exists and is something the core would list as a boot image.
static func has_os(disks_dir: String, disk_id: String) -> bool:
	if disk_id.is_empty():
		return false
	return is_boot_image(PcDisks.disk_path(disks_dir, disk_id))


## A file the core would list as an operating system image (exists, 7 MiB or more, whole sectors).
static func is_boot_image(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var size := int(f.get_length())
	f.close()
	return size >= MIN_OS_BYTES and size % 512 == 0


## Where the stub content lives (a folder of the core's own temp files, which BiosBoot keeps its empty discs in).
static func stub_path(core_root: String) -> String:
	return core_root.path_join("temp").path_join("%s.zip" % STUB_NAME)


## The file the core mounts as the machine's second hard disk (D: in Windows) when it boots an OS: `<content path>.img`, written as
## `dbp_content_path + ".img"` in dosbox_pure_run.h BootOS. It must be a hard disk image (a VHD the core reads is one); when it is
## there the content's own virtual disk is NOT made.
static func companion_path(stub: String) -> String:
	return stub + ".img"


## The save the core reads for that content.
static func save_path(save_dir: String) -> String:
	return save_dir.path_join("%s.pure.zip" % STUB_NAME)


## The AUTOBOOT.DBP text: boot the OS image the disk was staged as.
static func autoboot_text(disk_id: String) -> String:
	return "O*%s" % PcDisks.stage_name(disk_id).get_basename()


## The stub's one entry and the time stamped on it. The stamp is FIXED, and it must be: while the core boots an OS it gives the
## machine a writable virtual disk (the D: drive of a Windows booted from the hard disk) saved as `<content>-<HASH>.sav`, the hash
## being a CRC of the content's files' names, sizes, DATES and TIMES (dosbox_pure_libretro.cpp DBP_GetSaveFile, SFT_VIRTUALDISK). A
## stub written with the clock's time got a new hash every run, so what was written to D: was saved under a name the next run never
## looked for: gone (2026-12-10: a game installed on D:). 2026-12-10 18:54:32 is the stamp of the run whose D: the player had
## written, so that disk (RetroXR PC Boot-C07F9BFC.sav) comes back with it; the date itself means nothing.
const STUB_ENTRY := "README.TXT"
const STUB_TEXT := "RetroXR PC: the operating system on the hard disk is started by the core.\r\n"
const STUB_DOS_DATE := ((2026 - 1980) << 9) | (12 << 5) | 10
const STUB_DOS_TIME := (18 << 11) | (54 << 5) | (32 / 2)
## dosbox_pure_bootos_dfreespace's default (the core option, MB of free space on that disk), part of the hash's start value.
const DFREESPACE_MB := 1024


## Make the stub content (a zip with one note in it, stamped STUB_DOS_*), replacing any earlier one. False when the file cannot be
## written.
static func write_stub(path: String) -> bool:
	if not _zip(path, STUB_ENTRY, STUB_TEXT):
		return false
	return _stamp(path, STUB_DOS_DATE, STUB_DOS_TIME)


## The name the core saves the stub's virtual disk under, without the folder: `<stub name>-<HASH>.sav` (the hash dosbox_pure
## computes from the files of the content, here read off the zip's own directory: size, date and time of its one entry). "" for a
## file that is not the stub's shape.
static func virtual_disk_save_name(stub_path: String, dfreespace_mb: int = DFREESPACE_MB) -> String:
	var hash := virtual_disk_hash(stub_path, dfreespace_mb)
	if hash < 0:
		return ""
	return "%s-%08X.sav" % [stub_path.get_file().get_basename(), hash]


static func virtual_disk_hash(stub_path: String, dfreespace_mb: int = DFREESPACE_MB) -> int:
	var bytes := FileAccess.get_file_as_bytes(stub_path)
	var cd := _find(bytes, [0x50, 0x4B, 0x01, 0x02])
	if bytes.size() < 22 or cd < 0 or cd + 46 > bytes.size():
		return -1
	var time := bytes.decode_u16(cd + 12)
	var date := bytes.decode_u16(cd + 14)
	var size := bytes.decode_u32(cd + 24)
	var name_len := bytes.decode_u16(cd + 28)
	var name := bytes.slice(cd + 46, cd + 46 + name_len).get_string_from_ascii()
	var start := (0x11111111 - 1024 + dfreespace_mb) & 0xFFFFFFFF
	var hash := _crc32(name.to_ascii_buffer(), start)
	var arr := PackedByteArray([(size >> 24) & 255, (size >> 16) & 255, (size >> 8) & 255, size & 255,
		(date >> 8) & 255, date & 255, (time >> 8) & 255, time & 255, 0x20])
	return _crc32(arr, hash)


## Put a fixed DOS date and time on a zip's every entry (local header and central directory both), in place.
static func _stamp(path: String, dos_date: int, dos_time: int) -> bool:
	var bytes := FileAccess.get_file_as_bytes(path)
	var patched := 0
	var at := 0
	while true:
		var local := _find(bytes, [0x50, 0x4B, 0x03, 0x04], at)
		if local < 0:
			break
		bytes.encode_u16(local + 10, dos_time)
		bytes.encode_u16(local + 12, dos_date)
		patched += 1
		at = local + 4
	at = 0
	while true:
		var central := _find(bytes, [0x50, 0x4B, 0x01, 0x02], at)
		if central < 0:
			break
		bytes.encode_u16(central + 12, dos_time)
		bytes.encode_u16(central + 14, dos_date)
		patched += 1
		at = central + 4
	if patched < 2:
		push_error("[PcBoot] %s has no zip entry to stamp" % path)
		return false
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("[PcBoot] cannot stamp %s" % path)
		return false
	f.store_buffer(bytes)
	f.close()
	print("[PcBoot] stub stamped %04d-%02d-%02d %02d:%02d:%02d: its virtual disk is saved as %s" % [
		1980 + (dos_date >> 9), (dos_date >> 5) & 15, dos_date & 31, dos_time >> 11, (dos_time >> 5) & 63, (dos_time & 31) * 2,
		virtual_disk_save_name(path)])
	return true


static func _find(bytes: PackedByteArray, sig: Array, from: int = 0) -> int:
	for i in range(from, bytes.size() - sig.size() + 1):
		var ok := true
		for j in sig.size():
			if bytes[i + j] != int(sig[j]):
				ok = false
				break
		if ok:
			return i
	return -1


## zlib's crc32(data, crc) -- the form dosbox_pure's DriveCalculateCRC32 has.
static func _crc32(data: PackedByteArray, crc: int) -> int:
	var res := (~crc) & 0xFFFFFFFF
	for b in data:
		res ^= b
		for _bit in 8:
			res = (res >> 1) ^ (0xEDB88320 if (res & 1) == 1 else 0)
	return (~res) & 0xFFFFFFFF


## Write the save that makes the core boot the disk's OS. False when it cannot be written.
static func write_autoboot(save_dir: String, disk_id: String) -> bool:
	DirAccess.make_dir_recursive_absolute(save_dir)
	return _zip(save_path(save_dir), AUTOBOOT, autoboot_text(disk_id))


static func _zip(path: String, entry: String, text: String) -> bool:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var zip := ZIPPacker.new()
	var err := zip.open(path)
	if err != OK:
		push_error("[PcBoot] cannot write %s (error %d)" % [path, err])
		return false
	zip.start_file(entry)
	zip.write_file(text.to_utf8_buffer())
	zip.close_file()
	zip.close()
	print("[PcBoot] wrote %s (%s: %s)" % [path, entry, text.strip_edges()])
	return true
