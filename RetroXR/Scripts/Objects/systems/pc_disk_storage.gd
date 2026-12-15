## PcDiskStorage — a modular PC's hard disks, moved into dosbox_pure's folder for a run and home after it.
##
## What a disk object is, why it is moved and not pointed at, and what happens to the image a first install makes is in
## PcDisks (the pure half, which a suite drives in a scratch folder). This node is the lifecycle: it stages the seated
## disks before content starts, pins the option that keeps what Windows writes, and brings every disk home after the
## core stops, adopting what a new install made into the blank disk that was in the machine.
##
## Built for every machine and inert on all but a modular PC running dosbox_pure with a disk seated, like its siblings.
## One PC with disks at a time (the folder is the core's, shared by every machine on it), which is what busy_elsewhere says.
class_name PcDiskStorage
extends ConsoleStorage

const CORE := "dosbox_pure"
## Keep what is written on C: on the disk image (the core's default). A saved "Discard" would throw an installed system away
## every time, which is not what a disk in a case means.
const OPTION_KEEP := {"dosbox_pure_bootos_ramdisk": "false"}
## The core writes the image's last blocks as it unloads, on its own thread: coming home keeps trying for a while.
const HOME_RETRY_SEC := 2.0
const HOME_GIVE_UP_SEC := 20.0
## How often a run is looked at for the image its install makes.
const WATCH_SEC := 2.0

## Tests: a folder to keep the disks in, in place of the data root's; the save folder the boot note is written in.
var disks_dir_override := ""
var save_dir_override := ""
## Tests: the core root `recover_left_disks` looks in, in place of the data root's libretro folder.
var core_root_override := ""
var _manifest: Dictionary = {}
var _system_dir := ""
var _disks_dir := ""
var _blank_ids: Array = []
var _timer: Timer = null
var _watch: Timer = null
var _give_up_at := 0.0
## One nonblocking monitor per drive. The two disks share the case lamp.
var _reads: Dictionary = {}
var _read_timer: Timer


func _watch_path(kind: StringName, path: String) -> void:
	if path.is_empty() or not ClassDB.class_exists("DiskReadMonitor"):
		return
	var monitor := _reads.get(kind) as RefCounted
	if monitor == null:
		monitor = ClassDB.instantiate("DiskReadMonitor")
	if not monitor.call("watch", ProjectSettings.globalize_path(path)):
		return
	_reads[kind] = monitor
	if _read_timer == null:
		_read_timer = Timer.new()
		_read_timer.wait_time = 0.06
		_read_timer.timeout.connect(_poll_reads)
		add_child(_read_timer)
	if _read_timer.is_stopped():
		_read_timer.start()


func _watch_reads(entries: Array) -> void:
	for entry: Dictionary in entries:
		_watch_path(&"hdd", str(entry.get("path", _system_dir.path_join(str(entry["name"])))))


## Follow the file passed to the core, including a renamed .flp and a cue's actual tracks.
func watch_medium(unit: String, path: String) -> void:
	var kind := &"cd" if unit == PcDrives.CD else &"floppy"
	_reads.erase(kind)
	if _reads.is_empty() and _read_timer != null:
		_read_timer.stop()
	if path.is_empty():
		return
	if path.get_extension().to_lower() == "scummvm":
		# The marker selects the game, subsequent reads are from its data files.
		_watch_path(kind, path.get_base_dir())
		return
	if path.get_extension().to_lower() == "cue":
		var file := FileAccess.open(path, FileAccess.READ)
		if file != null:
			var track := RegEx.create_from_string('(?i)^FILE\\s+(?:"([^"]+)"|(\\S+))')
			while not file.eof_reached() and file.get_position() < 1048576:
				var found := track.search(file.get_line().strip_edges())
				if found != null:
					var name := found.get_string(1) + found.get_string(2)
					_watch_path(kind, path.get_base_dir().path_join(name))
	_watch_path(kind, path)


func _poll_reads() -> void:
	for kind: StringName in _reads:
		if _reads[kind].call("poll_reads"):
			var model := _host.get_model() as RetroSystemModelPCModular
			if model != null:
				model.drive_read(kind)


func _stop_reads() -> void:
	if _read_timer != null:
		_read_timer.stop()
	_reads.clear()


func _exit_tree() -> void:
	_stop_reads()
	_bring_home()


func is_holding_files() -> bool:
	return not (_manifest.get("staged", []) as Array).is_empty()


## True while this machine's run has anything in the core's folder: staged disks, or a blank one whose install writes its image there
## (is_holding_files does not count that one: no file of ours was moved). The folder and its manifest are one run's at a time.
func is_using_core_folder() -> bool:
	for key: String in ["staged", "blank", "made"]:
		if not (_manifest.get(key, []) as Array).is_empty():
			return true
	return false


## Another PC of the room that uses the core's folder, or null.
func _other_user() -> RetroSystem:
	for node: Node in _host.get_tree().get_nodes_in_group(ExpansionPort.GROUP_SYSTEM):
		var sys := node as RetroSystem
		if sys == null or sys == _host:
			continue
		var other := sys.pc_disk_storage()
		if other != null and other.is_using_core_folder():
			return sys
	return null


## This stopped machine's disks home NOW, not at the next retry. False while the core still holds one: a start decided then would not
## find the system on it.
func put_away() -> bool:
	if not is_using_core_folder():
		return true
	if not _host.is_powered_on:
		_bring_home()
	return not is_using_core_folder()


## After power-off a mounted VHD may still be waiting for the core to release it.
## An ID alone is allocated even to a blank disk that never got an image.
func has_image(id: String) -> bool:
	if not PcDisks.is_valid_id(id):
		return false
	var root := disks_dir_override if not disks_dir_override.is_empty() else PcDisks.disks_root()
	if FileAccess.file_exists(PcDisks.disk_path(root, id)):
		return true
	var manifest := _manifest
	if manifest.is_empty():
		# The room may have been restored after a crash, before the next boot.
		var core_root := core_root_override if not core_root_override.is_empty() else CoreDownloadManager.default_core_root()
		manifest = PcDisks.read_manifest(core_root.path_join("system").path_join(CORE))
	for key in ["staged", "made"]:
		for entry: Dictionary in manifest.get(key, []):
			if entry.get("id") == id:
				return true
	return false


## The seated hard disks of this machine (empty on every other machine).
func _disks() -> Array[PcPart]:
	var out: Array[PcPart] = []
	if not is_instance_valid(_host):
		return out
	var model := _host.get_model() as RetroSystemModel if _host.has_method("get_model") else null
	if model != null and model.has_method("hdd_parts"):
		for p: Variant in model.call("hdd_parts"):
			out.append(p as PcPart)
	return out


func _keeps_disks(core: String) -> bool:
	return core == CORE and not _disks().is_empty()


func forced_options_for(core: String) -> Dictionary:
	return OPTION_KEEP.duplicate() if _keeps_disks(core) else {}


func busy_title() -> String:
	return "PC disks in use"


func busy_elsewhere(core: String) -> String:
	if not _keeps_disks(core):
		return ""
	var other := _other_user()
	if other == null:
		return ""
	if other.is_powered_on:
		return "Another PC is using its disks. Power it off first."
	return "Another PC is still putting its disks away. Try again in a few seconds."


# --- before the core starts ---------------------------------------------------

## The disks a run that never got to put them away (a crash, a killed process) left in the core's folder go home, BEFORE the boot is
## decided: the plan looks for an installed system in the disks' own folder, so a disk still "lent" to the core read as no system at all
## (2026-12-10: the crash on a CD eject left Windows 98's disk in system/dosbox_pure and the next start said "no operating system").
## Nothing is touched while any PC of the room holds its files (a running machine's disks are in use).
func recover_left_disks() -> void:
	if is_using_core_folder():
		return
	if _other_user() != null:
		print("[PcDisk] %s: another PC holds its disks: nothing is brought home before this start" % _host.name)
		return
	var root := core_root_override if not core_root_override.is_empty() else CoreDownloadManager.default_core_root()
	var system_dir := root.path_join("system").path_join(CORE)
	var disks_dir := disks_dir_override if not disks_dir_override.is_empty() else PcDisks.disks_root()
	if PcDisks.read_manifest(system_dir).is_empty():
		return
	print("[PcDisk] %s: a previous run left disks in %s: bringing them home before the boot is decided" % [_host.name, system_dir])
	PcDisks.recover(system_dir, disks_dir)


func stage_for_run(dir: String, core: String) -> void:
	_finish()
	if _host.drive_slots_model():
		for unit in PcDrives.UNITS:
			var path := _host._pc_medium_path(unit)
			if not path.is_empty() and path == _host.rom_path:
				watch_medium(unit, path)
	if core != CORE:
		return
	if _host.pc_game_boot:
		print("[PcDisk] %s: the startup menu chose a game: the disks stay where they are for this run" % _host.name)
		return
	var parts := _disks()
	# The manifest in the core's folder is another PC's while that one runs: neither its disks nor the image its install is writing are
	# a crash's leftovers. (A start with disks was refused by busy_elsewhere; this holds for the ways in that do not ask it.)
	var user_pc := _other_user()
	if user_pc != null:
		if parts.is_empty():
			print("[PcDisk] %s: %s is using the core's folder, which is left alone" % [_host.name, user_pc.name])
		else:
			push_error("[PcDisk] %s: %s is using the core's folder: this machine's disks are not mounted this run" % [_host.name, user_pc.name])
		return
	if is_using_core_folder():
		_bring_home()
		if is_using_core_folder():
			push_error("[PcDisk] %s: the core still holds this machine's disks from the run before: they are not mounted this run" % _host.name)
			return
	_system_dir = dir.path_join("system").path_join(CORE)
	_disks_dir = disks_dir_override if not disks_dir_override.is_empty() else PcDisks.disks_root()
	# A run that did not get to put its disks away: they go home before anything else.
	PcDisks.recover(_system_dir, _disks_dir)
	if parts.is_empty():
		return
	var taken: Array = []
	for node: Node in get_tree().get_nodes_in_group(PcPart.GROUP):
		var other := node as PcPart
		if other != null and not other.disk_id.is_empty():
			taken.append(other.disk_id)
	for part: PcPart in parts:
		if part.disk_id.is_empty():
			part.disk_id = PcDisks.new_id(taken)
			taken.append(part.disk_id)
			print("[PcDisk] a new disk object gets id %s" % part.disk_id)
	# The run that boots an installed system also gets the machine's SECOND disk as its D: (a file the core mounts beside the
	# stub). It is not staged with the rest: it goes where the core looks for it, and a blank one is formatted first.
	var second := _second_disk(parts)
	var ids: Array = []
	_blank_ids = []
	for part: PcPart in parts:
		if part == second:
			continue
		ids.append(part.disk_id)
		if not FileAccess.file_exists(PcDisks.disk_path(_disks_dir, part.disk_id)):
			_blank_ids.append(part.disk_id)
	var second_ready := false
	if second != null:
		var second_file := PcDisks.disk_path(_disks_dir, second.disk_id)
		second_ready = FileAccess.file_exists(second_file) or PcBlankDisk.create(second_file)
		if not second_ready:
			push_error("[PcDisk] %s: the second disk %s could not be made: the machine starts without a D:" % [_host.name, second.disk_id])
	_manifest = PcDisks.stage(_system_dir, _disks_dir, ids)
	if second_ready and not PcDisks.stage_companion(_system_dir, _disks_dir, second.disk_id, PcBoot.companion_path(_host.rom_path), _manifest):
		push_error("[PcDisk] %s: the second disk %s is not mounted this run" % [_host.name, second.disk_id])
	# The ids are in the room's save from now on, not at the next periodic one: a crash must find the disk object by the id its file is named.
	_save_room_soon()
	_start_watch()
	print("[PcDisk] %s: %d disk(s) in the case, %d mounted, %d blank (the OS install makes the file)"
		% [_host.name, ids.size(), (_manifest["staged"] as Array).size(), _blank_ids.size()])
	_note_os_boot(dir)
	_watch_reads(_manifest.get("staged", []))


## Is this run the boot stub's (an installed system, started without the core's menu)?
func _is_stub_run() -> bool:
	return _host.rom_path.get_file() == "%s.zip" % PcBoot.STUB_NAME


## The disk that becomes D: on a run of the boot stub: the first seated disk that is not the one with the operating system (C:). Null
## for any other run (an install from a disc has no stub to carry the file) and when no seated disk holds a system.
func _second_disk(parts: Array[PcPart]) -> PcPart:
	if not _is_stub_run():
		return null
	var os_id := ""
	for part: PcPart in parts:
		if PcBoot.has_os(_disks_dir, part.disk_id):
			os_id = part.disk_id
			break
	if os_id.is_empty():
		return null
	for part: PcPart in parts:
		if part.disk_id != os_id:
			print("[PcDisk] %s: disk %s boots (C:), disk %s is the second disk (D:)" % [_host.name, os_id, part.disk_id])
			return part
	return null


## A run on the boot stub (PcBoot: an installed OS wins over any media) gets the save that makes the core start the OS image of
## the first staged disk that has one. A stub run with no staged OS disk is left to the core's own menu, and said.
func _note_os_boot(dir: String) -> void:
	if _host.rom_path.get_file() != "%s.zip" % PcBoot.STUB_NAME:
		return
	var staged: Array = _manifest.get("staged", [])
	for part: PcPart in _disks():
		for entry: Variant in staged:
			if str((entry as Dictionary).get("id", "")) == part.disk_id \
					and PcBoot.is_boot_image(_system_dir.path_join(str((entry as Dictionary).get("name", "")))):
				var save_dir := save_dir_override if not save_dir_override.is_empty() else dir.path_join("save").path_join(CORE)
				print("[PcDisk] %s: booting the operating system on disk %s" % [_host.name, part.disk_id])
				PcBoot.write_autoboot(save_dir, part.disk_id)
				return
	push_error("[PcDisk] %s: started to boot an operating system but no staged disk is left to boot: the core's menu shows instead" % _host.name)


# --- after it stops -----------------------------------------------------------

func after_stop(_dir: String, core: String) -> void:
	_stop_reads()
	_stop_watch()
	if core != CORE or _manifest.is_empty():
		return
	_give_up_at = Time.get_unix_time_from_system() + HOME_GIVE_UP_SEC
	_bring_home()
	if not _manifest.is_empty():
		_start_timer()


func _start_timer() -> void:
	if _timer == null:
		_timer = Timer.new()
		_timer.name = "PcDiskHomeTimer"
		_timer.wait_time = HOME_RETRY_SEC
		_timer.timeout.connect(_on_tick)
		add_child(_timer)
	_timer.start()


func _on_tick() -> void:
	_bring_home()
	if _manifest.is_empty():
		_finish()
	elif Time.get_unix_time_from_system() >= _give_up_at:
		push_error("[PcDisk] %s: the core still holds a disk after %d s -- it stays in %s (a manifest remembers it for the next start)"
			% [_host.name, int(HOME_GIVE_UP_SEC), _system_dir])
		_finish()


## Every staged disk home; then the install's image to its blank disk; then the manifest forgotten. A disk the core holds
## stays staged and is tried again.
func _bring_home() -> void:
	if _manifest.is_empty():
		return
	var result := PcDisks.restore(_system_dir, _disks_dir, _manifest)
	var left: Array = result["left"]
	if not left.is_empty():
		var still: Array = []
		for entry: Variant in _manifest["staged"]:
			if left.has(str((entry as Dictionary).get("id", ""))):
				still.append(entry)
		_manifest["staged"] = still
		return
	var adopted := PcDisks.adopt_run(_system_dir, _disks_dir, _manifest)
	if not (adopted["left"] as Array).is_empty():
		# The core still holds the image it made: tried again, and the link is on disk meanwhile.
		PcDisks.write_manifest(_system_dir, _manifest)
		return
	var made := PcDisks.made_during(_system_dir, _manifest)
	if not made.is_empty():
		print("[PcDisk] %d more image(s) the core made stay in %s: %s" % [made.size(), _system_dir, ", ".join(made)])
	PcDisks.clear_manifest(_system_dir)
	_manifest = {}
	_blank_ids = []
	_refresh_stickers()


## The files are home: each disk's sticker shows the size its image has now.
func _refresh_stickers() -> void:
	var renamed := false
	for part in _disks():
		if is_instance_valid(part):
			# What the guest named the volume (Windows' "D:" renamed) goes on the sticker.
			if PcDisks.is_valid_id(part.disk_id) and part.note_volume_label(PcVolumeLabel.read(PcDisks.disk_path(_disks_dir, part.disk_id))):
				renamed = true
			part.refresh_disk_label()
	if renamed:
		_save_room_soon()


func _finish() -> void:
	_stop_reads()
	_stop_watch()
	if _timer != null:
		_timer.stop()


## While the core runs and a blank disk is in the case: look for the image its install makes, and link it the moment it exists.
func _start_watch() -> void:
	if _blank_ids.is_empty():
		return
	if _watch == null:
		_watch = Timer.new()
		_watch.name = "PcDiskWatch"
		_watch.wait_time = WATCH_SEC
		_watch.timeout.connect(_on_watch)
		add_child(_watch)
	_watch.start()


func _stop_watch() -> void:
	if _watch != null:
		_watch.stop()


func _on_watch() -> void:
	if _manifest.is_empty():
		_stop_watch()
		return
	var made := PcDisks.note_made(_system_dir, _manifest)
	if not made.is_empty():
		_watch_reads(made)
		_save_room_soon()
	if (_manifest.get("made", []) as Array).size() >= (_manifest.get("blank", []) as Array).size():
		_stop_watch()


## The room's autosave next frame instead of at its interval (SceneManager.autosave_soon), where there is one.
func _save_room_soon() -> void:
	var sm := get_node_or_null("/root/SceneManager")
	if sm != null and sm.has_method("autosave_soon"):
		sm.call("autosave_soon")
	else:
		print("[PcDisk] no scene manager to ask for a save: the disk id waits for the periodic one")
