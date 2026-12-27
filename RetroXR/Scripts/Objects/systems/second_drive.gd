## SecondDrive -- the drive beside a machine's own slot, on a machine whose two drives are both read at
## once (the Sharp X68000's 0 and 1), and what the core is told of the two.
##
## The machine's own slot is drive 0: its disk is the content, rom_path and the save's "cartridge". A disk
## in this one is a second medium and never the content, so it has none of RetroSystem's cartridge state;
## it has a snap zone, a lent collision box and a line in the room's file ("second_drive_media").
##
## px68k has one disk list and one tray, and an option naming the drive that tray is
## (ForcedCoreOptions.px68k_drive). Every change is therefore the option, then the tray's call; both go
## through the core's one queue of commands, so the pair cannot be parted. A disk alone in drive 1 starts
## the machine with no content and goes in once the core is up.
class_name SecondDrive
extends Node

const CORE := "px68k"
const OPTION := "px68k_disk_drive"

## The snap zone, a sibling of the machine's own.
var zone: XRToolsSnapZone = null

var _host: RetroSystem = null
var _media: Node3D = null
## What each drive holds as far as the core knows, and whether this run has been brought up to date.
var _in: Array[String] = ["", ""]
var _settled := false
var _start := 0
var _told := 1


## A drive for `host`, its zone a copy of `primary` at `seat` (in the host's frame).
static func build(host: RetroSystem, primary: XRToolsSnapZone, seat: Transform3D) -> SecondDrive:
	var drive := SecondDrive.new()
	drive.name = "SecondDrive"
	drive._host = host
	# Without its signals (the machine's own handlers are on the primary): a plain copy of the node and its shapes.
	var copy := primary.duplicate(Node.DUPLICATE_SCRIPTS | Node.DUPLICATE_USE_INSTANTIATION) as XRToolsSnapZone
	copy.name = "SecondDriveSlot"
	primary.get_parent().add_child(copy)
	copy.transform = seat
	copy.enabled = true
	copy.snap_filter = drive.accepts
	copy.has_picked_up.connect(drive._on_in)
	copy.has_dropped.connect(drive._on_out)
	drive.zone = copy
	return drive


func _notification(what: int) -> void:
	# The model went (another took its place): its drive goes with it, and lets go of its disk.
	if what == NOTIFICATION_PREDELETE and is_instance_valid(zone) and not zone.is_queued_for_deletion():
		if is_instance_valid(zone.picked_up_object):
			zone.drop_object()
		zone.queue_free()


## Whatever the machine's own slot takes, this one does.
func accepts(what: Node3D) -> bool:
	return is_instance_valid(_host) and _host.accepts_media(what)


func media() -> Node3D:
	return _media if is_instance_valid(_media) else null


## A saved disk back into the drive.
func restore(what: Node3D) -> void:
	if is_instance_valid(zone) and what != null and not is_instance_valid(zone.picked_up_object):
		zone.pick_up_object(what)


func _on_in(what: Node3D) -> void:
	_media = what
	_host.add_collision_exception_with(what)
	if what is CollisionObject3D:
		SeatedCollision.lend(_host, what as CollisionObject3D, zone)
	if "systemid" in what and str(what.get("systemid")).is_empty():
		what.set("systemid", _host.systemid)
	print("[SecondDrive] %s: %s in drive 1" % [_host.name, _path_of(what).get_file()])
	_say(true)


func _on_out() -> void:
	var gone := media()
	_media = null
	if not is_instance_valid(_host):
		return
	if gone != null:
		_host.remove_collision_exception_with(gone)
		SeatedCollision.withdraw(_host, gone as CollisionObject3D)
	print("[SecondDrive] %s: drive 1 empty" % _host.name)
	_say(false)


func _say(inside: bool) -> void:
	var model := get_parent()
	if model != null and model.has_method("on_second_media"):
		model.call("on_second_media", inside)
	sync()


static func _path_of(what: Node3D) -> String:
	return str(what.get("rom_path")) if is_instance_valid(what) and "rom_path" in what else ""


## The disk a medium puts in ONE drive: of a list its first, of an archive what it holds. "" when there is none.
static func image_of(path: String, systemid: String) -> String:
	if path.get_extension().to_lower() == "zip":
		var got := RomCompat.resolve(path, CORE, systemid)
		if int(got["verdict"]) == RomCompat.Verdict.UNSUPPORTED:
			print("[SecondDrive] %s: %s" % [path.get_file(), got["message"]])
			return ""
		path = str(got["path"])
	return CpcMachine.image_of(path)


## What is in the two drives now.
func wanted() -> Array[String]:
	var own := _host.get_snapped_cartridge()
	return [image_of(_path_of(own), _host.systemid) if own != null else "",
		image_of(_path_of(media()), _host.systemid) if media() != null else ""]


## Which drive the core's tray is, for the options a start pins: the last one spoken to.
func told_drive() -> int:
	return _told


## The core is starting on `content` (drive 0's disk, or "" for none). Its tray answers a moment later: then
## the disk in drive 1 goes in, and whatever was changed meanwhile.
func settle(content: String) -> void:
	_settled = false
	_start += 1
	if _host.resolve_core_name() != CORE:
		return
	var start := _start
	var lib := _host.get_libretro_node()
	while not _host.disc_tray().has_disk_control or int(lib.call("GetFrameCount")) < 2:
		await get_tree().process_frame
		if start != _start or not is_instance_valid(_host) or not _host.is_powered_on or not is_instance_valid(lib):
			return
	begin(content)


## The core is up, with `content`'s disk in drive 0.
func begin(content: String) -> void:
	_in = [image_of(content, _host.systemid) if not content.is_empty() else "", ""]
	_settled = true
	sync()


func stopped() -> void:
	_start += 1
	_settled = false


## The core's two drives made what the room's are. Called when a disk went in or came out of either.
func sync() -> void:
	if not _settled or not _host.is_powered_on:
		return
	var want := wanted()
	if want == _in:
		return
	if NetworkManager.netplay_running() and NetworkManager.netplay_covers(_host):
		print("[SecondDrive] %s: a disk changed in a session: read at the next power-on" % _host.name)
		return
	var tray := _host.disc_tray()
	for i in 2:
		if want[i] == _in[i]:
			continue
		_in[i] = want[i]
		_told = i
		_host.set_core_option(OPTION, "FDD%d" % i)
		if want[i].is_empty():
			tray.drive_call("SetDiskEjectState", [true])
		else:
			tray.drive_call("AttachDriveImage", ["x68000_fdd%d" % i, want[i]])
		print("[SecondDrive] %s: drive %d %s" % [_host.name, i, want[i].get_file() if not want[i].is_empty() else "empty"])
