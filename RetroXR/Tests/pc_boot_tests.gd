## pc_boot_tests — what a modular PC boots (PcBoot) and how an installed system is started: the decision (OS on disk > media >
## error), the stub content and its AUTOBOOT.DBP save, the BIOS words for each, and RetroSystem.power_on following it.
##
##   "$godot" --headless --path RetroXR res://Tests/pc_boot_tests.tscn
extends "res://Tests/test_suite.gd"

const EXPECTED_CASES := 62
const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const SCRATCH := "user://pc_boot_tests"
const MIB := 1024 * 1024

var _spawned: Array[Node] = []


func _ready() -> void:
	suite_tag = "pcboot"
	get_tree().create_timer(60.0).timeout.connect(func() -> void:
		push_error("[pcboot] TIMEOUT")
		get_tree().quit(1))
	_clean()
	_group_plan()
	_group_files()
	await _group_machine()
	await _group_power()
	await _group_storage()
	_clean()
	for n in _spawned:
		if is_instance_valid(n):
			n.queue_free()
	if EXPECTED_CASES > 0:
		_eq(_case_count(), EXPECTED_CASES, "suite/every case ran")
	_finish()


# ── helpers ───────────────────────────────────────────────────────────────────

func _dir(tag: String) -> String:
	var d := ProjectSettings.globalize_path(SCRATCH.path_join(tag))
	DirAccess.make_dir_recursive_absolute(d)
	return d


func _clean() -> void:
	var root := ProjectSettings.globalize_path(SCRATCH)
	if DirAccess.dir_exists_absolute(root):
		_rm(root)


func _rm(dir: String) -> void:
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		_rm(dir.path_join(d))
	DirAccess.remove_absolute(dir)


## A file of `bytes` zeros.
func _file(path: String, bytes: int) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(PackedByteArray([0]) if bytes == 1 else _zeros(bytes))
	f.close()


func _zeros(n: int) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(n)
	return b


func _zip_text(path: String, entry: String) -> String:
	var z := ZIPReader.new()
	if z.open(path) != OK:
		return "<no zip>"
	var out := z.read_file(entry).get_string_from_utf8() if z.file_exists(entry) else "<no entry>"
	z.close()
	return out


func _machine(preset: String) -> RetroSystem:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.model_id = "pc_modular"
	sys.systemid = "dos"
	sys.set_meta(RetroSystemModelPCModular.PRESET_META, preset)
	sys.position = Vector3(_spawned.size() * 2.0, 1, 0)
	sys.freeze = true
	add_child(sys)
	_spawned.append(sys)
	await get_tree().create_timer(0.6).timeout
	await get_tree().process_frame
	return sys


# ── plan/ ─────────────────────────────────────────────────────────────────────

func _group_plan() -> void:
	_eq(PcBoot.plan("3f9a12cd", "")["kind"], PcBoot.KIND_OS, "plan/a disk with a system boots it with nothing in the drive")
	_eq(PcBoot.plan("3f9a12cd", "/r/Win98.iso")["kind"], PcBoot.KIND_OS, "plan/and with a media in the drive too: the system wins")
	_eq(PcBoot.plan("3f9a12cd", "/r/Win98.iso")["disk"], "3f9a12cd", "plan/the plan names the disk")
	_eq(PcBoot.plan("", "/r/Win98.iso")["kind"], PcBoot.KIND_MEDIA, "plan/no system on disk, a media: the media boots")
	_eq(PcBoot.plan("", "")["kind"], PcBoot.KIND_NONE, "plan/no system and no media: nothing to boot")
	# The words.
	var disk := PcPost.disk_label("3F9A12CD", 0)
	_eq(PcPost.boot_lines([disk], "Win98", PcBoot.KIND_OS), ["Hard disk %s found. Booting in normal mode" % disk], "text/a system on disk: normal mode")
	_eq(PcPost.boot_lines([disk], "Win98", PcBoot.KIND_MEDIA), ["Hard disk %s found, no operating system on it. Booting Win98 directly" % disk], "text/a disk with no system: the media, said so")
	_eq(PcPost.boot_lines([], "Win98", PcBoot.KIND_MEDIA), ["Hard disk not found, booting Win98 directly"], "text/no disk: as before")
	var none := PcPost.boot_lines([], "", PcBoot.KIND_NONE)
	_ok(none.size() == 2 and none[0].begins_with("Boot error") and none[1].contains("Insert a floppy disk or a CD-ROM"), "text/nothing to boot: an error that asks for a media")
	_eq(PcPost.boot_lines([disk], "Doom"), ["Hard disk %s found. Booting in normal mode" % disk], "text/no kind given keeps the earlier rule")


# ── files/ ────────────────────────────────────────────────────────────────────

func _group_files() -> void:
	var d := _dir("files")
	_ok(not PcBoot.is_boot_image(d.path_join("none.vhd")), "files/a missing file is no system")
	_file(d.path_join("tiny.vhd"), 1024)
	_ok(not PcBoot.is_boot_image(d.path_join("tiny.vhd")), "files/a 1 KiB file is no system (the core lists 7 MiB and up)")
	_file(d.path_join("small.vhd"), 7 * MIB - 512)
	_ok(not PcBoot.is_boot_image(d.path_join("small.vhd")), "files/just under 7 MiB is no system")
	_file(d.path_join("ok.vhd"), 7 * MIB)
	_ok(PcBoot.is_boot_image(d.path_join("ok.vhd")), "files/7 MiB of whole sectors is one")
	_file(d.path_join("odd.vhd"), 8 * MIB + 1)
	_ok(not PcBoot.is_boot_image(d.path_join("odd.vhd")), "files/a size that is not whole sectors is not")
	_file(PcDisks.disk_path(d, "3f9a12cd"), 8 * MIB)
	_ok(PcBoot.has_os(d, "3f9a12cd") and not PcBoot.has_os(d, "00000000") and not PcBoot.has_os(d, ""), "files/has_os looks the disk's id up in the disks folder")
	# The stub and the save.
	var stub := PcBoot.stub_path(d)
	_eq(stub.get_file(), "RetroXR PC Boot.zip", "files/the stub is named for RetroXR")
	_ok(PcBoot.write_stub(stub) and FileAccess.file_exists(stub), "files/the stub is written")
	_ok(_zip_text(stub, "README.TXT").begins_with("RetroXR PC"), "files/and is a zip the core can open, with its note in it")
	# The stub's stamp is fixed: dosbox_pure names the machine's writable D: after a hash of the content's files' dates and times, and a
	# stub stamped with the clock lost whatever was written there at the next run (a game installed on D:).
	_eq(PcBoot._crc32("123456789".to_ascii_buffer(), 0), 0xCBF43926, "stub/the CRC is zlib's (the check value of the standard)")
	_eq(PcBoot.virtual_disk_save_name(stub), "RetroXR PC Boot-C07F9BFC.sav", "stub/its virtual disk is the one the owner's D: was saved as")
	var stub2 := d.path_join("again/RetroXR PC Boot.zip")
	OS.delay_msec(2100)
	_ok(PcBoot.write_stub(stub2), "stub/written again two seconds later")
	_eq(FileAccess.get_file_as_bytes(stub2), FileAccess.get_file_as_bytes(stub), "stub/the same bytes: nothing of the clock is in it")
	_eq(PcBoot.virtual_disk_save_name(stub2), PcBoot.virtual_disk_save_name(stub), "stub/so the same virtual disk, run after run")
	_eq(PcBoot.virtual_disk_save_name(d.path_join("ok.vhd")), "", "stub/a file that is no zip has none")
	var save := _dir("save")
	_ok(PcBoot.write_autoboot(save, "3f9a12cd"), "files/the OS-boot save is written")
	_eq(PcBoot.save_path(save).get_file(), "RetroXR PC Boot.pure.zip", "files/under the name the core reads for that content")
	_eq(_zip_text(PcBoot.save_path(save), "AUTOBOOT.DBP"), "O*PC Hard Disk 3f9a12cd", "files/AUTOBOOT.DBP names the staged disk, without .vhd")
	_eq(PcBoot.autoboot_text("3f9a12cd") + ".vhd", "O*" + PcDisks.stage_name("3f9a12cd"), "files/the line is the staged file's name")
	PcBoot.write_autoboot(save, "aaaaaaaa")
	_eq(_zip_text(PcBoot.save_path(save), "AUTOBOOT.DBP"), "O*PC Hard Disk aaaaaaaa", "files/another disk replaces the note")


# ── machine/ ──────────────────────────────────────────────────────────────────

func _group_machine() -> void:
	var d := _dir("machine")
	var sys := await _machine("dos_pc")
	var model := sys.get_model() as RetroSystemModelPCModular
	model.disks_dir_override = d
	model.stub_override = PcBoot.stub_path(d)
	var part := model.hdd_parts()[0]
	part.disk_id = "3f9a12cd"
	_ok(model.os_disk() == null, "machine/a disk with no file has no system")
	_eq(model.boot_plan("")["kind"], PcBoot.KIND_NONE, "machine/so a PC with it and no media has nothing to boot")
	_eq(model.boot_plan("/r/Win98.iso")["kind"], PcBoot.KIND_MEDIA, "machine/and with a media boots the media (the install)")
	_ok(model.pre_core_hold("") < 0.0, "machine/the error is held until the player acts")
	var err_lines := model.pre_core_lines("")
	_ok(err_lines.any(func(l: String) -> bool: return l.begins_with("Boot error")), "machine/the BIOS says so")
	var inst_lines := model.pre_core_lines("/r/Win98 Setup.iso")
	_ok(inst_lines.any(func(l: String) -> bool: return l.ends_with("no operating system on it. Booting Win98 Setup directly")), "machine/and names the install media")
	_file(PcDisks.disk_path(d, "3f9a12cd"), 8 * MIB)
	_ok(model.os_disk() == part, "machine/with a system on the disk the model finds it")
	var plan := model.boot_plan("")
	_eq(plan["kind"], PcBoot.KIND_OS, "machine/the PC boots it with nothing in the drive")
	_eq(plan["content"], model.stub_override, "machine/by way of the stub content")
	_ok(FileAccess.file_exists(model.stub_override), "machine/which now exists")
	_eq(model.boot_plan("/r/Doom.zip")["kind"], PcBoot.KIND_OS, "machine/a media in the drive does not stop it")
	_eq(model.pre_core_hold(""), 1.0, "machine/no error to read")
	var os_lines := model.pre_core_lines("/r/Doom.zip")
	_ok(os_lines.any(func(l: String) -> bool: return l.ends_with("found. Booting in normal mode")), "machine/the BIOS says normal mode")
	var seat := sys.get_node_or_null("FloppySlot") as Node3D
	_ok(seat != null, "machine/a floppy platform's floppy drive is a slot of its own")
	if seat != null:
		var out_m := seat.transform.origin.z + MediaDimensions.FLOPPY_SIZE.y * 0.5 - PcCaseLayout.EXTRA_FRONT_Z
		_ok(out_m > 0.005 and out_m < 0.03, "machine/a floppy goes into its drive: %.0f mm outside, not hanging off the front" % (out_m * 1000.0))
	else:
		_ok(false, "machine/the machine has its media slot")
	var plain := await _machine("dos")
	_eq((plain.get_model() as RetroSystemModelPCModular).boot_plan("/r/Doom.zip")["kind"], PcBoot.KIND_MEDIA, "machine/the consolized PC boots its media as ever")
	_eq((plain.get_model() as RetroSystemModelPCModular).boot_plan("")["kind"], PcBoot.KIND_NONE, "machine/and has nothing to boot without one")


# ── power/ ────────────────────────────────────────────────────────────────────

func _group_power() -> void:
	var d := _dir("power")
	# No system, no media: the screen says so and the machine stays off.
	var bare := await _machine("dos")
	var started: Array = [false]
	bare.core_start_stand_in = func() -> void: started[0] = true
	var done: Array = [false]
	var run := func() -> void:
		await bare.power_on()
		done[0] = true
	run.call()
	await get_tree().process_frame
	await get_tree().process_frame
	_ok(bare._post_running and bare._pre_core != null, "power/with nothing to boot the BIOS screen comes up")
	var text := "\n".join(PackedStringArray(bare._pre_core.shown_lines())) + "\n" + "\n".join(PackedStringArray(bare._pre_core._lines))
	_ok(text.contains("Boot error") and text.contains("Insert a floppy disk or a CD-ROM"), "power/and asks for a media")
	bare._pre_core.finish_now()
	for i in 6:
		await get_tree().process_frame
	_ok(done[0] and not bare._post_running, "power/it runs its course")
	_ok(not started[0] and not bare.is_powered_on, "power/and no core is started: the machine stays off")
	_eq(bare.rom_path, "", "power/with nothing handed to it")
	# A system on the disk: the core is started on the stub, with nothing in the drive.
	var pc := await _machine("dos_pc")
	var model := pc.get_model() as RetroSystemModelPCModular
	model.disks_dir_override = d
	model.stub_override = PcBoot.stub_path(d)
	model.hdd_parts()[0].disk_id = "3f9a12cd"
	_file(PcDisks.disk_path(d, "3f9a12cd"), 8 * MIB)
	var os_started: Array = [false]
	pc.core_start_stand_in = func() -> void: os_started[0] = true
	await pc.power_on()
	_ok(os_started[0], "power/with a system on the disk the machine starts with nothing in the drive")
	_eq(pc.rom_path, model.stub_override, "power/on the stub content, which the core boots the disk's system from")
	_eq(pc._post_media, "", "power/the BIOS was told there was no media")
	# With a media inserted: still the system.
	var pc2 := await _machine("dos_pc")
	var model2 := pc2.get_model() as RetroSystemModelPCModular
	model2.disks_dir_override = d
	model2.stub_override = PcBoot.stub_path(d)
	model2.hdd_parts()[0].disk_id = "3f9a12cd"
	var started2: Array = [false]
	pc2.core_start_stand_in = func() -> void: started2[0] = true
	await pc2.power_on()
	_ok(started2[0], "power/the other PC starts too")
	# Only the hard disk: every drive taken out of the case, and the disk's system still boots (it needs no drive).
	var solo := await _machine("dos_pc")
	var solo_model := solo.get_model() as RetroSystemModelPCModular
	for seat_name: String in ["CdBay", "Floppy35Bay", "Floppy525Bay", "ExtraBay"]:
		var zone := solo_model.seat(seat_name)
		if zone != null and is_instance_valid(zone.picked_up_object):
			var gone: Node = zone.picked_up_object
			zone.drop_object()
			gone.queue_free()
	await get_tree().process_frame
	solo_model.disks_dir_override = d
	solo_model.stub_override = PcBoot.stub_path(d)
	solo_model.hdd_parts()[0].disk_id = "3f9a12cd"
	_ok(not solo_model.has_drive("cd") and not solo_model.has_drive("floppy35"), "solo/the case has no drive at all")
	var solo_started: Array = [false]
	solo.core_start_stand_in = func() -> void: solo_started[0] = true
	await solo.power_on()
	_ok(solo_started[0] and solo.is_powered_on, "solo/with only a hard disk (no CD-ROM, no floppy) the machine boots from it")
	_eq(solo.rom_path, solo_model.stub_override, "solo/on the stub content, the disk's system")


# ── storage/ ──────────────────────────────────────────────────────────────────

func _group_storage() -> void:
	var d := _dir("storage")
	var root := _dir("storage_root")
	var sys_dir := root.path_join("system/dosbox_pure")
	DirAccess.make_dir_recursive_absolute(sys_dir)
	var save := root.path_join("save/dosbox_pure")
	var sys := await _machine("dos_pc")
	var st := sys.pc_disk_storage()
	st.disks_dir_override = d
	st.save_dir_override = save
	var part := (sys.get_model() as RetroSystemModelPCModular).hdd_parts()[0]
	part.disk_id = "3f9a12cd"
	_file(PcDisks.disk_path(d, "3f9a12cd"), 8 * MIB)
	# A run on the stub gets the note that boots the system.
	sys.rom_path = PcBoot.stub_path(d)
	st.stage_for_run(root, "dosbox_pure")
	_eq(_zip_text(PcBoot.save_path(save), "AUTOBOOT.DBP"), "O*PC Hard Disk 3f9a12cd", "storage/a run on the stub is told to boot the staged disk")
	_ok(FileAccess.file_exists(sys_dir.path_join(PcDisks.stage_name("3f9a12cd"))), "storage/the disk is in the core's folder under that name")
	st.after_stop(root, "dosbox_pure")
	DirAccess.remove_absolute(PcBoot.save_path(save))
	# A run on a media gets no note: the core's own menu and the player's saves are untouched.
	sys.rom_path = "/r/Win98 Setup.iso"
	st.stage_for_run(root, "dosbox_pure")
	_ok(not FileAccess.file_exists(PcBoot.save_path(save)), "storage/a run on a media writes no boot note")
	st.after_stop(root, "dosbox_pure")
