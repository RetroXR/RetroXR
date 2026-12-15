class_name PcDrives
extends RefCounted
## What a running PC's two drives hold, kept in the core's disk-control list one SLOT PER DRIVE.
##
## DOSBox Pure takes media through libretro's disk control: an image list, one current index, and a drive letter
## picked from the image's type (a floppy image -> A:, a CD image -> D:). A PC has two drives, and a medium put
## in or taken out of one must not disturb the other nor the machine's own content (the stub that boots the
## installed OS holds NO image: the core reports images=0), so each drive keeps a slot of its own the first time it
## is used (Libretro.AttachDriveImage, which selects the slot before replacing its image: DOSBox Pure
## unmounts the CURRENT slot's drive on a replace). Pure: the core is whatever answers `AttachDriveImage`
## (or the older `AttachUnitImage`), so a suite hands it a recorder.

## Exact image handed to disk control, or an empty path on eject.
signal image_changed(unit: String, path: String)

const CD := "pc_cd"
const FLOPPY := "pc_floppy"
const UNITS := [CD, FLOPPY]

## unit -> the path its drive holds now ("" = empty).
var _shown := {}
## unit -> true once the core has a slot for it.
var _slot := {}
## A medium whose file is not there is never given to the core (it cannot open it, says so, and the next eject of that slot crashed the
## session, 2026-12-10: a disc of a library entry whose file was gone). A suite that hands over made-up paths switches it off.
var must_exist := true


## DOSBox Pure mounts a disk-control image as a DISK only by its extension (dosbox_pure_libretro.cpp: IMG, IMA, VHD, JRC); a ZIP/DOSZ/DOSC is a
## game archive it mounts as a DOS-level folder drive (letter D unless the name says otherwise, refused silently when D is taken), and
## anything else is tried as a CD image and fails. The raw floppy dumps the libraries hold under other names (`.flp` in a Windows 3.1
## set, `.vfd`) are the same bytes as an .img, so the core is given them under that name.
const FLOPPY_ALIASES: Array[String] = ["flp", "vfd"]
const ARCHIVE_EXTENSIONS: Array[String] = ["zip", "dosz", "dosc", "7z"]
## Where a floppy dump is laid out under its `.img` name (the core's own temp folder; set by the machine). Never one of the player's files.
var stage_dir := ""


## True for a game archive (.dosz, .zip...): not a disk image, so a floppy drive cannot read it as a disk.
static func is_archive(path: String) -> bool:
	return path.get_extension().to_lower() in ARCHIVE_EXTENSIONS


## The path the core is given for `path` in `unit`: a floppy dump with another name becomes an `.img` copy in `stage_dir`; everything else
## is itself. "" when the copy cannot be made.
## The guest writes to the copy, so it is the disk from then on and is made ONCE: laid out again only when the player's dump itself has
## changed, and a copy the guest wrote to is then kept beside it under another name.
func core_path(unit: String, path: String) -> String:
	if unit != FLOPPY or path.is_empty() or path.contains("://") or not (path.get_extension().to_lower() in FLOPPY_ALIASES):
		return path
	if stage_dir.is_empty():
		print("[PcDrives] %s: no folder to lay a .%s floppy out as an .img in: the core is given it as it is" % [path.get_file(), path.get_extension()])
		return path
	var target := stage_dir.path_join(staged_name(path))
	var note := target + ".source"
	var dump := FileAccess.get_md5(path)
	if dump.is_empty():
		push_error("[PcDrives] cannot read %s (error %d)" % [path, FileAccess.get_open_error()])
		return ""
	if FileAccess.file_exists(target):
		var laid_from := FileAccess.get_file_as_string(note).strip_edges() if FileAccess.file_exists(note) else ""
		if laid_from == dump:
			print("[PcDrives] %s: its .img copy is already laid out: %s" % [path.get_file(), target])
			return target
		if FileAccess.get_md5(target) != laid_from and not _set_aside(target):
			return ""
	var err := DirAccess.make_dir_recursive_absolute(stage_dir)
	if err == OK:
		err = DirAccess.copy_absolute(path, target)
	if err != OK:
		push_error("[PcDrives] cannot lay %s out as %s (error %d)" % [path, target, err])
		return ""
	var out := FileAccess.open(note, FileAccess.WRITE)
	if out == null:
		push_error("[PcDrives] cannot write %s (error %d)" % [note, FileAccess.get_open_error()])
		return ""
	out.store_string(dump)
	out.close()
	print("[PcDrives] %s is read as a disk image: laid out as %s" % [path.get_file(), target])
	return target


## The copy's file name: the dump's own, and eight digits of where it is in the library, since every other game has a "Disk1.flp".
static func staged_name(path: String) -> String:
	var where := path.trim_prefix(DataPaths.media_root().path_join("")).to_lower()
	return "%s (%s).img" % [path.get_file().get_basename(), where.md5_text().left(8)]


## A copy the guest wrote to, whose dump has been replaced: renamed beside itself, never overwritten.
static func _set_aside(target: String) -> bool:
	var n := 1
	var kept := ""
	while kept.is_empty() or FileAccess.file_exists(kept):
		kept = "%s kept %d.img" % [target.get_basename(), n]
		n += 1
	var err := DirAccess.rename_absolute(target, kept)
	print("[PcDrives] %s was written to and its dump has changed: kept as %s (%s)" % [target.get_file(), kept.get_file(), "ok" if err == OK else "error %d" % err])
	return err == OK


## The power-on: `paths` is unit -> the medium seated now ("" = none), `content` what the core was started on. A
## medium that IS the content is the core's own image already; every other one goes into a slot of its drive.
## Returns the unit ids that were attached, in order.
func start(paths: Dictionary, content: String, core: Object) -> Array:
	_shown.clear()
	_slot.clear()
	var done := []
	for unit in UNITS:
		var path := str(paths.get(unit, ""))
		if path.is_empty():
			continue
		_shown[unit] = path
		if path == content:
			print("[PcDrives] %s: %s is what the core booted on" % [unit, path.get_file()])
			continue
		_put(core, unit, path)
		done.append(unit)
	return done


## A drive's medium changed while the PC runs (`path` "" = taken out). True when the core was told something.
func change(unit: String, path: String, core: Object) -> bool:
	var was := str(_shown.get(unit, ""))
	if path == was:
		return false
	_shown[unit] = path
	if path.is_empty() and not _slot.get(unit, false):
		image_changed.emit(unit, "")
		# What the core booted on: it keeps running on it (taking the boot medium out never stops a PC), and there is no
		# slot of this drive to open.
		print("[PcDrives] %s: %s out, it is what the core booted on: nothing to tell it" % [unit, was.get_file()])
		return false
	_put(core, unit, path)
	return true


## True once `unit` has a slot of its own in the core.
func has_slot(unit: String) -> bool:
	return bool(_slot.get(unit, false))


func shown(unit: String) -> String:
	return str(_shown.get(unit, ""))


## Is `path` a medium the core can be given: a file that is there (anything with a scheme is not a file here and is passed on).
func _readable(path: String) -> bool:
	return path.is_empty() or not must_exist or path.contains("://") or FileAccess.file_exists(path)


func _put(core: Object, unit: String, path: String) -> void:
	if not _readable(path):
		# Never hand over what is not there. A medium already in this drive's slot is taken out instead (the new one replaces it in the
		# drive, and the drive is empty); a drive with no slot has nothing in it to take out.
		push_error("[PcDrives] %s: %s is not there (the file is gone or never downloaded): the drive stays empty" % [unit, path])
		if not bool(_slot.get(unit, false)):
			return
		path = ""
	if unit == FLOPPY and is_archive(path):
		print("[PcDrives] %s: %s is a game archive, not a disk image: DOSBox Pure mounts it as a folder drive, never as a floppy" % [unit, path.get_file()])
	path = core_path(unit, path)
	image_changed.emit(unit, path)
	print("[PcDrives] %s: %s" % [unit, ("%s into its drive" % path.get_file()) if not path.is_empty() else "its medium out of the drive"])
	if core == null:
		print("[PcDrives] %s: no core to tell" % unit)
		return
	if core.has_method("AttachDriveImage"):
		core.call("AttachDriveImage", unit, path)
	elif core.has_method("AttachUnitImage"):
		print("[PcDrives] this libretro-godot build has no AttachDriveImage: the older slot call, which can take out the other drive")
		core.call("AttachUnitImage", unit, path)
	else:
		print("[PcDrives] this libretro-godot build has no per-unit image call: %s is read at the next power-on" % unit)
		return
	_slot[unit] = true
