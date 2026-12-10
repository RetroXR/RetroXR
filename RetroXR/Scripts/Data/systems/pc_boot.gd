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

const STUB_NAME := "RetroXR PC Boot"
const AUTOBOOT := "AUTOBOOT.DBP"
## The core lists only images of at least 7 MiB made of whole 512-byte sectors (dosbox_pure_libretro.cpp, the system folder scan).
const MIN_OS_BYTES := 7 * 1024 * 1024


## The decision. `os_disk_id`: the id of a seated disk with an operating system on it ("" if none); `media_path`: what the
## player put in the drive ("" if nothing).
static func plan(os_disk_id: String, media_path: String) -> Dictionary:
	if not os_disk_id.is_empty():
		return {"kind": KIND_OS, "disk": os_disk_id, "media": media_path}
	if not media_path.is_empty():
		return {"kind": KIND_MEDIA, "disk": "", "media": media_path}
	return {"kind": KIND_NONE, "disk": "", "media": ""}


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


## The save the core reads for that content.
static func save_path(save_dir: String) -> String:
	return save_dir.path_join("%s.pure.zip" % STUB_NAME)


## The AUTOBOOT.DBP text: boot the OS image the disk was staged as.
static func autoboot_text(disk_id: String) -> String:
	return "O*%s" % PcDisks.stage_name(disk_id).get_basename()


## Make the stub content (a zip with one note in it), replacing any earlier one. False when the file cannot be written.
static func write_stub(path: String) -> bool:
	return _zip(path, "README.TXT", "RetroXR PC: the operating system on the hard disk is started by the core.\r\n")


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
