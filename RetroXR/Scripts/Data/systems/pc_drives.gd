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
