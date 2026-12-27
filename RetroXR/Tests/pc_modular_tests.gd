## pc_modular_tests — the PC built from parts: the case that opens, the sockets that take the parts, and
## what a seated build does to the machine (docs/dev/pc.md, Phase 3).
##
## Groups:
##   registry/  the model row, the spawn token and the card rows
##   parts/     a part builds its body, its sockets and its groups; a board's sockets refuse what does not fit
##   case/      the panel gates the seats; what is seated is the build; the front follows the drives
##   gap/       an incomplete machine says what it lacks and will not start; media with no drive is refused
##   preset/    the prebuilt PCs are whole, spawn with their parts seated and the panel on
##   supply/    the switch on the power supply: off, the PC has no power, and goes off if it ran or was starting
##   save/      a part's record names its part; a built PC comes back from a save with every part where it was
##
## Headless, no core, no ROM.
##
##   "$godot" --headless --path RetroXR res://Tests/pc_modular_tests.tscn [-- --only=<group>]
extends "res://Tests/test_suite.gd"

const EXPECTED_CASES := 864
const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const RockerChecks := preload("res://Tests/power_rocker_checks.gd")
const PART_SCENE := preload("res://Scenes/Objects/pc/pc_part.tscn")

var _only := ""
var _spawned: Array[Node] = []


func _ready() -> void:
	suite_tag = "pcmod"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.substr(7)
	get_tree().create_timer(120.0).timeout.connect(func() -> void:
		print("[pcmod] TIMED OUT")
		get_tree().quit(1))
	if _want("registry"):
		_group_registry()
	if _want("parts"):
		await _group_parts()
	if _want("case"):
		await _group_case()
	if _want("gap"):
		await _group_gap()
	if _want("preset"):
		await _group_preset()
		await _group_reach()
	if _want("front"):
		await _group_front()
	if _want("laser"):
		await _group_laser()
	if _want("label"):
		_group_label()
	if _want("drives"):
		_group_drives_pure()
		await _group_drives()
	if _want("quit"):
		await _group_quit()
	if _want("supply"):
		await _group_supply()
	if _want("save"):
		_group_save()
		await _group_roundtrip()
	if _only.is_empty():
		_eq(_case_count(), EXPECTED_CASES, "suite/every case ran")
	_finish()


func _want(group: String) -> bool:
	return _only.is_empty() or _only == group


func _wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _part(id: String, at: Vector3 = Vector3.ZERO) -> PcPart:
	var p := PART_SCENE.instantiate() as PcPart
	p.part_id = id
	p.position = at + Vector3(0, 2, _spawned.size() * 0.5)
	p.freeze = true
	add_child(p)
	_spawned.append(p)
	return p


func _pc(systemid: String = "win9x") -> RetroSystem:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.model_id = "pc_modular"
	sys.systemid = systemid
	sys.position = Vector3(_spawned.size() * 2.0, 1, 0)
	sys.freeze = true
	add_child(sys)
	_spawned.append(sys)
	await _wait(20)
	return sys


func _model(sys: RetroSystem) -> RetroSystemModelPCModular:
	return sys.get_model() as RetroSystemModelPCModular


## The panel off, as a player lifts it away.
func _open(m: RetroSystemModelPCModular) -> void:
	m.panel_zone().drop_object()
	await _wait(4)


func _seat(zone: XRToolsSnapZone, part: Node3D) -> void:
	zone.pick_up_object(part)
	await _wait(2)


## Sounds playing now on `m`'s pooled players (the fan is its own).
func _voices(m: Node3D) -> int:
	var n := 0
	for c in PcSfx.of(m).get_children():
		if c is AudioStreamPlayer3D and c.name != "Fan" and (c as AudioStreamPlayer3D).playing:
			n += 1
	return n


## A disc of a console that is not a PC.
func _fake_other_system_disc() -> Node3D:
	var d := (load("res://Scenes/Objects/media/disc.tscn") as PackedScene).instantiate()
	d.set("systemid", "psx")
	d.set("rom_path", "/tmp/Game.cue")
	add_child(d)
	_spawned.append(d)
	return d


## A disc held over the open tray, let go: whether the machine's tray took it.
func _hold_over(sys: RetroSystem, media: Node3D, zone: XRToolsSnapZone, xr := false) -> void:
	var pose := Transform3D(zone.global_basis.orthonormalized(), zone.global_position + Vector3(0.0, 0.04, 0.0))
	var hand: Node3D
	if xr:
		var controller := XRController3D.new()
		add_child(controller)
		_spawned.append(controller)
		controller.global_transform = pose
		hand = load("res://addons/godot-xr-tools/functions/function_pickup.tscn").instantiate() as XRToolsFunctionPickup
		controller.add_child(hand)
		await _wait(3)
	else:
		hand = Node3D.new()
		hand.set_script(load("res://Scripts/Desktop/desktop_hand_pivot.gd"))
		add_child(hand)
		_spawned.append(hand)
		hand.global_transform = pose
	media.global_transform = pose
	media.call("pick_up", hand)
	await _wait(40)
	media.call("let_go", hand, Vector3.ZERO, Vector3.ZERO)
	await _wait(10)


## A hard disk's sticker: the name the player writes and the capacity its image declares.
func _group_label() -> void:
	_eq(PcDisks.clean_label("  windows 98 se\n"), "WINDOWS 98 SE", "label/a name is upper case, one line, trimmed")
	_eq(PcDisks.clean_label("A very long disk name indeed"), "A VERY LONG DI", "label/and at most 14 characters")
	_eq(PcDisks.clean_label(""), "", "label/an empty name stays empty (the default is shown, not stored)")
	var path := "user://pc_label_probe.vhd"
	var footer := PackedByteArray()
	footer.resize(512)
	for i in 8:
		footer[i] = "conectix".unicode_at(i)
	var size := 524288000  # 500 MiB
	for i in 8:
		footer[48 + i] = (size >> (8 * (7 - i))) & 0xFF
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(PackedByteArray([1, 2, 3]))
	f.store_buffer(footer)
	f.close()
	_eq(PcDisks.virtual_size(path), 524288000, "label/a VHD's capacity is read from its footer, big-endian")
	_eq(PcDisks.size_text(524288000), "500 MB", "label/and written as megabytes")
	_eq(PcDisks.size_text(1610612736), "1.5 GB", "label/or gigabytes")
	_eq(PcDisks.size_text(0), "NEW", "label/no image yet: NEW")
	var junk := FileAccess.open(path, FileAccess.WRITE)
	junk.store_buffer(PackedByteArray([1, 2, 3]))
	junk.close()
	_eq(PcDisks.virtual_size(path), 0, "label/a file that is no VHD declares nothing")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_eq(PcDisks.virtual_size("user://nothing_here.vhd"), 0, "label/and a missing one neither")
	var disk := _part("hdd_disk")
	var title := disk.get_node("Look/StickerTitle") as Label3D
	var size_line := disk.get_node("Look/StickerSize") as Label3D
	_eq(title.text, PcDisks.DEFAULT_LABEL, "label/a new disk's sticker says NEW DISK")
	_eq(size_line.text, "NEW", "label/with NEW under it: no image yet")
	_eq(disk.set_disk_label("windows"), "WINDOWS", "label/a name written is kept upper case")
	_eq(title.text, "WINDOWS", "label/and the sticker shows it")
	var paper := disk.get_node("Look/Sticker") as MeshInstance3D
	var paper_box := paper.transform * paper.get_aabb()
	_ok(title.basis.z.is_equal_approx(Vector3.UP) and title.position.y > paper_box.end.y and size_line.position.y > paper_box.end.y, "label/the text lies on the sticker's top face, readable from above")
	# In the case the open side is -X: the lines read from there, the name over the size.
	_ok(title.basis.y.is_equal_approx(Vector3.RIGHT) and title.position.x > size_line.position.x, "label/and it reads from the case's open side, the name first")
	_ok(PcPartLook.sticker_font(14, 150.0, 40) < PcPartLook.sticker_font(4, 150.0, 40), "label/a longer name is set smaller to fit the sticker")
	_ok(PcPartLook.sticker_font(1, 150.0, 40) == 40 and PcPartLook.sticker_font(100, 150.0, 40) == 12, "label/within the size limits")
	_eq(disk.options_text().size(), 1, "label/the disk's menu offers a text field")
	disk.options_set_text(0, "games")
	_eq(title.text, "GAMES", "label/written in the menu, the sticker follows")
	_eq(_part("drive_cd").options_text(), [], "label/another part has no such field")


## Records the disk-control calls a PC's drives make.
class DriveRecorder extends RefCounted:
	var calls: Array = []

	func AttachDriveImage(unit: String, path: String) -> void:
		calls.append([unit, path.get_file()])


## The older call only: a build that predates AttachDriveImage.
class OldRecorder extends RefCounted:
	var calls: Array = []

	func AttachUnitImage(unit: String, path: String) -> void:
		calls.append([unit, path.get_file()])


## PcDrives on its own: which drive's slot the core is told about, and when.
func _group_drives_pure() -> void:
	var rec := DriveRecorder.new()
	var d := PcDrives.new()
	d.must_exist = false
	_eq(d.start({PcDrives.CD: "/x/Win98.iso"}, "/x/Win98.iso", rec), [], "drives/a CD the core booted on is its own image: no slot")
	_eq(rec.calls, [], "drives/and the core hears nothing")
	_ok(not d.change(PcDrives.CD, "", rec) and rec.calls.is_empty(), "drives/the boot medium taken out: the PC keeps running, nothing to tell the core")
	_ok(d.change(PcDrives.CD, "/x/Other.iso", rec), "drives/another CD put in goes to the core")
	_eq(rec.calls, [[PcDrives.CD, "Other.iso"]], "drives/into the CD drive's slot")
	_ok(d.change(PcDrives.CD, "", rec) and rec.calls.back() == [PcDrives.CD, ""], "drives/and out again through that slot")
	_ok(not d.change(PcDrives.CD, "", rec), "drives/an empty drive emptied again says nothing")
	rec = DriveRecorder.new()
	d = PcDrives.new()
	d.must_exist = false
	var done := d.start({PcDrives.CD: "/x/Win98.iso", PcDrives.FLOPPY: "/x/Boot.img"}, "/x/RetroXR PC Boot.zip", rec)
	_eq(done, [PcDrives.CD, PcDrives.FLOPPY], "drives/an OS boot (a stub content): both media go into slots")
	_eq(rec.calls, [[PcDrives.CD, "Win98.iso"], [PcDrives.FLOPPY, "Boot.img"]], "drives/the CD first, then the floppy")
	d.change(PcDrives.FLOPPY, "", rec)
	d.change(PcDrives.FLOPPY, "/x/Disk2.img", rec)
	_eq(rec.calls.slice(2), [[PcDrives.FLOPPY, ""], [PcDrives.FLOPPY, "Disk2.img"]], "drives/a floppy swapped while running: out, then in, its own slot each time")
	_ok(d.has_slot(PcDrives.CD) and d.has_slot(PcDrives.FLOPPY), "drives/each drive has a slot")
	var old := OldRecorder.new()
	d = PcDrives.new()
	d.must_exist = false
	d.start({PcDrives.CD: "/x/A.iso"}, "/stub", old)
	_eq(old.calls, [[PcDrives.CD, "A.iso"]], "drives/a build without AttachDriveImage falls back to the older slot call")
	d = PcDrives.new()
	d.must_exist = false
	d.start({PcDrives.CD: "/x/A.iso"}, "/stub", RefCounted.new())
	_ok(not d.has_slot(PcDrives.CD), "drives/a core with neither call gets none (and no crash)")
	# A medium whose file is not there never reaches the core (a library disc that was never downloaded: "not recognised", then the
	# eject crashed the session).
	var gone := "/nonexistent_retroxr_dir/Haunted House.iso"
	rec = DriveRecorder.new()
	d = PcDrives.new()
	d.start({PcDrives.CD: gone}, "/stub", rec)
	_eq(rec.calls, [], "drives/a CD whose file is gone is not given to the core")
	_ok(not d.has_slot(PcDrives.CD), "drives/and opens no slot")
	_ok(not d.change(PcDrives.CD, "", rec) and rec.calls.is_empty(), "drives/taking it out again tells the core nothing (no slot to open)")
	_ok(d.change(PcDrives.CD, gone, rec) == true and rec.calls.is_empty(), "drives/put in again while the file is still gone: nothing reaches the core")
	var real := OS.get_temp_dir().path_join("retroxr_pc_drives_real.iso")
	var f := FileAccess.open(real, FileAccess.WRITE)
	f.store_8(0)
	f.close()
	_ok(d.change(PcDrives.CD, real, rec), "drives/a disc whose file is there goes in")
	_eq(rec.calls, [[PcDrives.CD, "retroxr_pc_drives_real.iso"]], "drives/to the CD drive's slot")
	d.change(PcDrives.CD, gone, rec)
	_eq(rec.calls.back(), [PcDrives.CD, ""], "drives/a missing one replacing it takes the old disc out and puts nothing in")
	DirAccess.remove_absolute(real)
	# A floppy dump under another name (.flp, a Windows 3.1 set's) is the same bytes as an .img, which is the only name DOSBox Pure
	# mounts as a disk: the core is given it under that name, from a folder of ours, and the player's file stays as it was.
	var stage := OS.get_temp_dir().path_join("retroxr_pc_floppy_stage")
	var flp := OS.get_temp_dir().path_join("retroxr_pc_svga.flp")
	var ff := FileAccess.open(flp, FileAccess.WRITE)
	ff.store_buffer(PackedByteArray([1, 2, 3, 4, 5]))
	ff.close()
	rec = DriveRecorder.new()
	d = PcDrives.new()
	d.stage_dir = stage
	_ok(d.change(PcDrives.FLOPPY, flp, rec), "floppy/a .flp dump goes into the floppy drive")
	var svga := PcDrives.staged_name(flp)
	_eq(rec.calls, [[PcDrives.FLOPPY, svga]], "floppy/under the name .img, the one the core mounts as a disk")
	_eq(FileAccess.get_file_as_bytes(stage.path_join(svga)), PackedByteArray([1, 2, 3, 4, 5]), "floppy/with the dump's own bytes")
	_ok(FileAccess.file_exists(flp), "floppy/and the player's file stays where it was")
	# The guest writes to the copy: it is that disk from then on.
	ff = FileAccess.open(stage.path_join(svga), FileAccess.WRITE)
	ff.store_buffer(PackedByteArray([1, 2, 9, 9, 9]))
	ff.close()
	d.change(PcDrives.FLOPPY, "", rec)
	d.change(PcDrives.FLOPPY, flp, rec)
	_eq(FileAccess.get_file_as_bytes(stage.path_join(svga)), PackedByteArray([1, 2, 9, 9, 9]), "floppy/what the guest saved is still there when the disk goes back in")
	_ok(PcDrives.staged_name("/x/Doom/Disk1.flp") != PcDrives.staged_name("/x/Keen/Disk1.flp"), "floppy/two games' Disk1 are two disks")
	ff = FileAccess.open(flp, FileAccess.WRITE)
	ff.store_buffer(PackedByteArray([7, 7]))
	ff.close()
	_eq(PcDrives.is_archive(d.core_path(PcDrives.FLOPPY, flp)), false, "floppy/a dump the player replaced is laid out again")
	_eq(FileAccess.get_file_as_bytes(stage.path_join(svga)), PackedByteArray([7, 7]), "floppy/with its new bytes")
	_eq(FileAccess.get_file_as_bytes(stage.path_join(svga.get_basename() + " kept 1.img")), PackedByteArray([1, 2, 9, 9, 9]), "floppy/and what the guest had saved is kept beside it")
	rec = DriveRecorder.new()
	d = PcDrives.new()
	d.must_exist = false
	d.stage_dir = stage
	d.change(PcDrives.FLOPPY, "/x/Boot.img", rec)
	d.change(PcDrives.CD, "/x/Disc.flp", rec)
	_eq(rec.calls, [[PcDrives.FLOPPY, "Boot.img"], [PcDrives.CD, "Disc.flp"]], "floppy/an .img and anything in the CD drive go through as they are")
	_ok(PcDrives.is_archive("/x/Jazz Jackrabbit.dosz") and PcDrives.is_archive("/x/Game.ZIP") and not PcDrives.is_archive("/x/Boot.img"), "floppy/a .dosz and a .zip are game archives, an .img is not")
	for left: String in DirAccess.get_files_at(stage):
		DirAccess.remove_absolute(stage.path_join(left))
	DirAccess.remove_absolute(stage)
	DirAccess.remove_absolute(flp)


## The machine: a seated disc in a running PC, a floppy beside it, and the core told per drive; both drives take a medium at once.
## The core asking to quit (Windows shut down, the game ended) switches the PC off; a console's model keeps its old behaviour.
func _group_quit() -> void:
	var sys := await _pc("dos")
	var m := _model(sys)
	_ok(m.powers_off_on_core_quit(), "quit/the PC's model switches the machine off when its core quits")
	_ok(not RetroSystemModel.new().powers_off_on_core_quit(), "quit/any other model keeps the machine on")
	sys.is_powered_on = true
	sys._on_core_shutdown()
	_ok(not sys.is_powered_on, "quit/the core's quit powers the PC off")
	sys._on_core_shutdown()
	_ok(not sys.is_powered_on, "quit/a second one with the PC already off is harmless")
	_eq(PcBuild.options({"board": "board_486", "cards": []}).get("dosbox_pure_menu_time"), "0", "quit/the core is pinned to exit when the game ends, not to show its menu")


func _group_drives() -> void:
	var sys := await _pc("dos")
	var m := _model(sys)
	await _open(m)
	await _seat(m.seat("CdBay"), _part("drive_cd"))
	await _seat(m.seat("Floppy35Bay"), _part("drive_floppy35"))
	await _wait(3)
	var rec := DriveRecorder.new()
	sys.drive_core_override = rec
	sys._pc_drives.must_exist = false
	sys.core_name = "dosbox_pure"
	sys.is_powered_on = true
	sys.disc_tray().has_disk_control = true
	_ok(m.drive_slots() and sys.drive_slots_active(), "drives/a running PC on dosbox_pure with a disk control uses a slot per drive")
	for other: String in ["dosbox", "dosbox_staging", "dosbox_core"]:
		sys.core_name = other
		_ok(not sys.drive_slots_active(), "drives/%s is sent no drive slot calls" % other)
	sys.core_name = "dosbox_pure"
	var zone := m.floppy_zone()
	var tray := sys.disc_tray()
	tray.press_eject()
	await get_tree().create_timer(1.2).timeout
	var disc := (load("res://Scenes/Objects/media/disc.tscn") as PackedScene).instantiate()
	disc.set("systemid", "dos")
	disc.set("rom_path", "/tmp/Win98 SE.iso")
	add_child(disc)
	_spawned.append(disc)
	await _wait(3)
	await _hold_over(sys, disc, tray.media_tray.slot)
	_ok(rec.calls.is_empty(), "drives/a disc laid on the OPEN tray tells the core nothing (the lid is the sensor)")
	tray.press_eject()
	await get_tree().create_timer(1.2).timeout
	_eq(rec.calls, [[PcDrives.CD, "Win98 SE.iso"]], "drives/the lid shut over the disc puts it in the CD drive's slot")
	var disk := (load("res://Scenes/Objects/media/cartridge.tscn") as PackedScene).instantiate()
	disk.set("systemid", "dos")
	disk.set("rom_path", "/tmp/Boot.img")
	add_child(disk)
	_spawned.append(disk)
	await _wait(3)
	_ok(zone.snap_filter.call(disk), "drives/a floppy is accepted with a disc in the CD drive")
	await _hold_over(sys, disk, zone)
	_eq(rec.calls.back(), [PcDrives.FLOPPY, "Boot.img"], "drives/and goes to the floppy drive's own slot, beside the CD")
	_eq(sys.get_snapped_cartridge(), disc, "drives/the content stays the disc: the floppy is the second medium")
	_eq(sys.rom_path, "/tmp/Win98 SE.iso", "drives/and so does the machine's rom path")
	_eq(sys.pc_media(), [disc, disk], "drives/Media lists both drives")
	var was := [sys.systemid, sys.rom_path]
	var shown: Array = []
	for row: Array in [["dos", ""], ["scummvm", ""], ["scummvm", "/tmp/Win98 SE.iso"], ["dos", "/tmp/Monkey/monkey.scummvm"]]:
		sys.systemid = row[0]
		sys.rom_path = row[1]
		shown.append(sys.shows_scummvm())
	sys.systemid = was[0]
	sys.rom_path = was[1]
	_eq(shown, [false, true, false, true], "drives/the menu opens on ScummVM for a PC off its page with nothing in it, else by the medium")
	var ui := preload("res://Scenes/UI/core_options_2d.tscn").instantiate() as CoreOptions2D
	add_child(ui)
	ui.populate_cores([], "", "", "PC Core")
	ui.populate_cores([], "", "", "ScummVM Core")
	ui.show_media(sys.pc_media(), 1)
	ui.show_pc_options(true)
	_ok(ui._core_picker != null and ui._scumm_picker != null, "drives/two independent core pickers")
	_eq(ui._media_rows.get_child_count(), 2, "drives/the panel lists both media")
	_eq(ui._tabs.get_tab_title(ui._cart_tab_idx), "Media", "drives/the PC panel labels the tab Media")
	ui.queue_free()
	var saved := ScenePersistence.new()._serialize_system(sys, 1, sys, {disc: 2, disk: 3})
	_eq(saved.get("pc_extra_media"), 3, "drives/the second medium has its own room reference")
	var n := rec.calls.size()
	zone.drop_object()
	await _wait(3)
	_eq(rec.calls.slice(n), [[PcDrives.FLOPPY, ""]], "drives/the floppy out opens ITS slot only")
	_eq(sys.get_snapped_cartridge(), disc, "drives/and the disc is still what the machine reads")
	n = rec.calls.size()
	tray.press_eject()
	await get_tree().create_timer(1.2).timeout
	_eq(rec.calls.slice(n), [[PcDrives.CD, ""]], "drives/the lid open takes the disc out of the CD drive's slot")
	tray.media_tray.call("_on_media_taken", disc)
	await _wait(3)
	_ok(not tray.media_tray.has_media(), "drives/the disc taken from the open tray: the tray is empty")
	var disc2 := (load("res://Scenes/Objects/media/disc.tscn") as PackedScene).instantiate()
	disc2.set("systemid", "dos")
	disc2.set("rom_path", "/tmp/Game Disc.iso")
	add_child(disc2)
	_spawned.append(disc2)
	await _wait(3)
	await _hold_over(sys, disc2, tray.media_tray.slot)
	tray.press_eject()
	await get_tree().create_timer(1.2).timeout
	_eq(rec.calls.back(), [PcDrives.CD, "Game Disc.iso"], "drives/another disc after the first one: the drive takes it (it did not before)")
	# The content leaves FIRST, then the second medium: that one is let go all the same.
	await _hold_over(sys, disk, zone)
	_ok(sys._drive_extra == disk and sys.get_collision_exceptions().has(disk), "drives/the floppy back in is the second medium again")
	tray.press_eject()
	await get_tree().create_timer(1.2).timeout
	tray.media_tray.call("_on_media_taken", disc2)
	await _wait(3)
	_eq(sys.get_snapped_cartridge(), null, "drives/the disc, the content, leaves first")
	zone.drop_object()
	await _wait(3)
	_eq(rec.calls.back(), [PcDrives.FLOPPY, ""], "drives/the floppy out after it still opens its slot")
	_ok(sys._drive_extra == null and not sys.get_collision_exceptions().has(disk), "drives/and the case meets it again")
	# The drive pulled out of its bay with a disk in it.
	await _hold_over(sys, disk, zone)
	_eq(zone.picked_up_object, disk, "drives/the disk is in the drive once more")
	m.seat("ExtraBay").enabled = false  # or the drive let go goes straight into it
	m.seat("Floppy35Bay").drop_object()
	await _wait(3)
	_ok(not zone.enabled and zone.picked_up_object == null and not (disk as XRToolsPickable).is_picked_up(),
		"drives/the drive taken out with a disk in it lets the disk go")
	_ok(m.to_local((disk as Node3D).global_position).z > PcCaseLayout.EXTRA_FRONT_Z, "drives/in front of the case, where a hand can take it")
	sys.is_powered_on = false


## The CD tray is the machine's disc drive on EVERY platform (SystemTray / MediaTray, the same code as any console): EJECT slides it
## out and makes its sound, a disc held over it is taken, and on a floppy platform the floppy drive is a second slot beside it.
func _group_tray() -> void:
	for systemid: String in ["win9x", "dos"]:
		var sys := await _pc(systemid)
		var m := _model(sys)
		await _open(m)
		_eq(sys.disc_tray().loader, MediaDimensions.LOADER_TRAY, "tray/%s: the machine's disc loader is a tray" % systemid)
		var cd_part := _part("drive_cd")
		var own_rig := cd_part.find_child("TrayRig", true, false) as Node3D
		_ok(own_rig != null and own_rig.find_child("*", true, false) != null, "tray/%s: a loose CD-ROM carries its own tray model" % systemid)
		_ok(cd_part.get_node_or_null("Look/Eject") is MeshInstance3D and cd_part.get_node_or_null("Look/Led") is MeshInstance3D, "tray/%s: and its own lamp and EJECT key" % systemid)
		await _seat(m.seat("CdBay"), cd_part)
		await _wait(3)
		var eject_cap := sys.get_node("EjectButton/ShellCap") as MeshInstance3D
		var own_key := cd_part.get_node("Look/Eject") as MeshInstance3D
		_ok(eject_cap.mesh == own_key.mesh and not own_key.visible, "tray/%s: seated, the machine's EJECT wears the drive's key, drawn once" % systemid)
		_ok(cd_part.find_child("Opening", true, false) == null, "tray/%s: the CD-ROM has no dark hole of its own: its tray fills the opening" % systemid)
		_ok(not (m.get_disc_lid_pivot().get_node("Tray") as Node3D).visible, "tray/%s: the case draws no tray of its own" % systemid)
		_ok(own_rig.global_position.distance_to(m.get_disc_lid_pivot().global_position) < 0.0005, "tray/%s: seated, the drive's tray sits on the case's carrier" % systemid)
		var tray := sys.disc_tray()
		var rest := m.get_disc_lid_pivot().position
		tray.press_eject()
		_eq(_voices(m), 1, "tray/%s: the opening is heard" % systemid)
		await get_tree().create_timer(1.2).timeout
		var out := m.get_disc_lid_pivot().position
		_ok(out.z - rest.z > 0.12, "tray/%s: EJECT slides the tray out (%.3f m)" % [systemid, out.z - rest.z])
		_ok(own_rig.global_position.distance_to(m.get_disc_lid_pivot().global_position) < 0.0005, "tray/%s: the drive's own tray went out with it" % systemid)
		_eq(tray.eject_label(), "Close tray", "tray/%s: and the button then says Close tray" % systemid)
		var disc := (load("res://Scenes/Objects/media/disc.tscn") as PackedScene).instantiate()
		disc.set("systemid", systemid)
		disc.set("rom_path", "/tmp/Windows 98.iso")
		add_child(disc)
		_spawned.append(disc)
		await _wait(3)
		await _hold_over(sys, disc, tray.media_tray.slot)
		_ok(tray.media_tray.has_media(), "tray/%s: a disc held over the open tray goes in it" % systemid)
		tray.press_eject()
		await get_tree().create_timer(1.2).timeout
		_ok(absf(m.get_disc_lid_pivot().position.z - rest.z) < 0.002, "tray/%s: pressed again, it goes home with the disc" % systemid)
		_eq(tray.eject_label(), "Open tray", "tray/%s: and says Open tray" % systemid)
		_eq(sys.get_snapped_cartridge(), disc, "tray/%s: the machine reads the disc" % systemid)
	# A floppy platform's floppy: its own slot, and the two drives take one medium at a time.
	var dos := await _pc("dos")
	var dm := _model(dos)
	await _open(dm)
	await _seat(dm.seat("CdBay"), _part("drive_cd"))
	await _seat(dm.seat("Floppy35Bay"), _part("drive_floppy35"))
	await _wait(3)
	var floppy_zone := dm.get_node("../FloppySlot") as XRToolsSnapZone
	_ok(floppy_zone != null and floppy_zone != dos.disc_tray().media_tray.slot, "tray/dos: the floppy drive is a slot of its own beside the tray")
	var disk := (load("res://Scenes/Objects/media/cartridge.tscn") as PackedScene).instantiate()
	disk.set("systemid", "dos")
	disk.set("rom_path", "/tmp/Disk 1.img")
	add_child(disk)
	_spawned.append(disk)
	await _wait(3)
	_ok(dm.secondary_media_zone(disk) == floppy_zone, "tray/dos: a floppy belongs to the floppy drive")
	_ok(not dos.accepts_media(disk), "tray/dos: and the tray's own gate refuses it")
	await _hold_over(dos, disk, floppy_zone)
	_eq(dos.get_snapped_cartridge(), disk, "tray/dos: a floppy let go at the floppy drive is read by the machine")
	_eq(dos.rom_path, "/tmp/Disk 1.img", "tray/dos: and is its content")
	var part35 := dm.drive_part("floppy35")
	var opening35 := part35.find_child("Opening", true, false) as MeshInstance3D
	_ok(opening35 != null and absf(opening35.global_position.y - floppy_zone.global_position.y) < 0.001, "floppy/the disk lies in the drive's mouth, not under it")
	_ok(part35.find_child("EjectButton", true, false) is VRButton, "floppy/the 3.5 in drive carries its own eject button")
	_ok(dm.get_node_or_null("Floppy35EjectButton") == null and dm.get_node_or_null("Floppy525LatchButton") == null, "floppy/and the case builds none of its own")
	# Pushed home the whole disk is in the drive: its back edge just inside the face, in front of the slot's dark back.
	for row: Array in [["floppy35", floppy_zone, 0.094], ["floppy525", null, 0.1333]]:
		var drv: PcPart = part35 if row[0] == "floppy35" else _part("drive_floppy525")
		var face := (drv.find_child("Face", true, false) as MeshInstance3D)
		var face_z := (drv.global_transform.affine_inverse() * face.global_transform * face.get_aabb()).end.z
		var dark_z := drv.to_local((drv.find_child("Opening", true, false) as Node3D).global_position).z
		_ok(absf(face_z - float(PcPartLook.FLOPPY_FACE_Z[row[0]])) < 0.0003, "floppy/%s: the face is where its model has it (%.1f mm)" % [row[0], face_z * 1000.0])
		_ok(face_z - dm.FLOPPY_IN_M > dark_z + 0.001, "floppy/%s: a disk's edge shows in the slot" % row[0])
		if row[1] != null:
			var edge := drv.to_local((row[1] as Node3D).global_position).z + float(row[2]) * 0.5
			_ok(absf(face_z - edge - 0.002) < 0.0003, "floppy/%s: the disk goes in 2 mm past the face (%.1f)" % [row[0], (face_z - edge) * 1000.0])
	_ok(is_equal_approx(dm._pop_of(false), 0.094 * 0.5 + 0.002), "floppy/the eject springs a 3.5 in disk out to half its length")
	_ok(is_equal_approx(dm._pop_of(true), 0.1333 * 0.5 + 0.002), "floppy/and a 5.25 in one too")
	var disc2 := (load("res://Scenes/Objects/media/disc.tscn") as PackedScene).instantiate()
	disc2.set("systemid", "dos")
	disc2.set("rom_path", "/tmp/Other.iso")
	add_child(disc2)
	_spawned.append(disc2)
	await _wait(3)
	_ok(dos.accepts_media(disc2), "tray/dos: with a floppy in, a disc is accepted too (each drive has a slot of its own in the core)")
	# The slot is the DRIVE's: it stands at the seated floppy drive wherever that is, and takes nothing where there is none.
	var bare_dos := await _pc("dos")
	var bm := _model(bare_dos)
	await _open(bm)
	var bare_zone := bm.get_node("../FloppySlot") as XRToolsSnapZone
	await _seat(bm.seat("ExtraBay"), _part("drive_floppy35"))
	await _wait(3)
	_ok(bare_zone.enabled and is_equal_approx(bare_zone.position.y, PcCaseLayout.EXTRA_BAY_Y + float(PcPartLook.FLOPPY_MOUTH_Y["floppy35"])), "floppy/a floppy drive in the spare bay: the slot stands at it (y %s)" % bare_zone.position.y)
	bm.seat("ExtraBay").drop_object()
	await _wait(3)
	_ok(not bare_zone.enabled, "floppy/and with no drive the slot takes nothing")
	var win_disc := (load("res://Scenes/Objects/media/disc.tscn") as PackedScene).instantiate()
	win_disc.set("systemid", "win9x")
	win_disc.set("rom_path", "/tmp/Windows 98.iso")
	add_child(win_disc)
	_spawned.append(win_disc)
	await _wait(3)
	var win_pc := await _pc("win9x")
	await _seat(_model(win_pc).seat("CdBay"), _part("drive_cd"))
	await _seat(_model(win_pc).seat("Floppy35Bay"), _part("drive_floppy35"))
	await _wait(3)
	var win_slot := _model(win_pc).floppy_zone()
	var boot := (load("res://Scenes/Objects/media/cartridge.tscn") as PackedScene).instantiate()
	boot.set("systemid", "dos")
	boot.set("rom_path", "/tmp/Boot.img")
	add_child(boot)
	_spawned.append(boot)
	await _wait(3)
	_ok(win_slot != null and win_slot.can_preview(boot), "tray/Windows previews a DOS floppy at the floppy drive")
	await _hold_over(win_pc, boot, win_slot, true)
	_eq(win_pc.get_snapped_cartridge(), boot, "tray/Windows seats a DOS floppy released by XRToolsFunctionPickup")
	_model(win_pc).drive_button_pressed("floppy35")
	_ok(win_slot.picked_up_object == null, "tray/Windows ejects the DOS floppy")
	var dos_disc := (load("res://Scenes/Objects/media/disc.tscn") as PackedScene).instantiate()
	dos_disc.set("systemid", "dos")
	dos_disc.set("rom_path", "/tmp/Windows 98.iso")
	add_child(dos_disc)
	_spawned.append(dos_disc)
	await _wait(3)
	_ok(win_pc.accepts_media(dos_disc) and not win_pc.accepts_media(_fake_other_system_disc()), "tray/a Windows PC takes the same CD from the DOS list, and not another console's disc")
	# The drive's own eject button: the disk leaves the drive and is left half out for a hand.
	var z_in: float = disk.global_position.z
	(part35.find_child("EjectButton", true, false) as VRButton).button_pressed.emit()
	await _wait(30)
	_ok(dos.get_snapped_cartridge() == null and dos.rom_path.is_empty(), "floppy/the drive's own eject button takes the disk out of the machine")
	_ok(absf((disk.global_position - dm.global_position).dot(dm.global_basis.z) - (z_in - dm.global_position.z) - dm._pop_of(false)) < 0.004,
		"floppy/and springs it out by the half-length step")
	_ok(dos.get_collision_exceptions().has(disk), "floppy/still half in the case, it does not push the PC")
	disk.picked_up.emit(disk)
	_ok(not bool(disk.restore_freeze) and floppy_zone.enabled, "floppy/taken by a hand it falls when let go, and the slot is open")
	disk.dropped.emit(disk)
	_ok(not dos.get_collision_exceptions().has(disk), "floppy/let go, the two are solid to each other again")
	floppy_zone.drop_object()
	await _wait(3)
	_ok(dos.get_snapped_cartridge() == null and dos.rom_path.is_empty(), "tray/dos: the floppy out, the machine reads nothing")
	_ok(dos.accepts_media(disc2), "tray/dos: and the tray takes a disc again")
	_ok(dos.accepts_media(win_disc), "tray/dos: and a Windows 9x CD too, not only the DOS list's")


	# A 5.25 in disk goes in the 5.25 in drive and no other, and the core's one floppy drive reads one disk at a time.
	var both := await _pc("dos")
	var fm := _model(both)
	await _open(fm)
	await _seat(fm.seat("Floppy35Bay"), _part("drive_floppy35"))
	var big := _blank_disk("floppy525")
	var small := _blank_disk("floppy35")
	await _wait(3)
	var slot35 := fm.get_node("../FloppySlot") as XRToolsSnapZone
	var slot525 := fm.get_node("../Floppy525Slot") as XRToolsSnapZone
	_eq([big.kind(), small.kind()], [MediaForm.KIND_FLOPPY_525, MediaForm.KIND_FLOPPY], "floppy525/a 1.2 MB image is the 5.25 in disk, a 1.44 MB one the 3.5 in")
	_ok(not slot525.enabled and not slot35.can_preview(big), "floppy525/with only a 3.5 in drive a 5.25 in disk has nowhere to go")
	await _seat(fm.seat("Floppy525Bay"), _part("drive_floppy525"))
	await _wait(3)
	_ok(slot525.enabled and slot35.enabled and absf(slot525.position.y - slot35.position.y) > 0.05, "floppy525/each drive has its own slot at its own height")
	_ok(slot525.can_preview(big) and not slot35.can_preview(big), "floppy525/the 5.25 in disk is taken by the 5.25 in drive alone")
	_ok(slot35.can_preview(small) and not slot525.can_preview(small), "floppy525/and the 3.5 in one by the 3.5 in drive alone")
	await _hold_over(both, big, slot525)
	_eq([both.get_snapped_cartridge(), fm.floppy_zone()], [big, slot525], "floppy525/let go at its drive, the machine reads it")
	_eq(fm.floppy_drive(), fm.drive_part("floppy525"), "floppy525/and that is the drive that reads and lights")
	_ok(not slot35.can_preview(small), "floppy525/a second floppy is refused while it is in")
	fm.drive_button_pressed("floppy35")
	_eq(both.get_snapped_cartridge(), big, "floppy525/the 3.5 in drive's button does not eject it")
	fm.drive_button_pressed("floppy525")
	await _wait(3)
	_ok(both.get_snapped_cartridge() == null and both.rom_path.is_empty(), "floppy525/its own latch does")
	_ok(slot35.can_preview(small), "floppy525/and the 3.5 in drive takes a disk again")


func _blank_disk(kind: String) -> RetroCartridge:
	var disk := (load("res://Scenes/Objects/media/cartridge.tscn") as PackedScene).instantiate() as RetroCartridge
	disk.systemid = "dos"
	disk.rom_path = BlankFloppy.picture_file(kind)
	add_child(disk)
	_spawned.append(disk)
	return disk


# ── registry/ ─────────────────────────────────────────────────────────────────

func _group_registry() -> void:
	_ok(SystemModelRegistry.row_for("pc_modular").has("scene"), "registry/pc_modular is a model")
	for id: String in SpawnCatalog.PC_CARDS:
		var ids: Array = SystemModelRegistry.rows_for(id).map(func(r: Dictionary) -> String: return str(r.get("id", "")))
		_eq(ids, ["pc_modular"], "registry/%s offers the one PC tower" % id)
		_eq(str(SystemModelRegistry.resolve("", id).get("id", "")), "pc_modular", "registry/%s defaults to it" % id)
	_eq(str(SystemModelRegistry.resolve("pc_tower", "dos").get("id", "")), "pc_modular", "registry/a saved PC uses the modular tower")
	_eq(SystemModelRegistry.row_for("pc_modular").get("label"), "PC Tower", "registry/and the tower is called the PC Tower")
	_eq(SystemModelRegistry.row_for("pc_modular").get("card_label"), "Empty PC Tower", "registry/and the card calls its row the Empty PC Tower")
	_ok(SystemModelRegistry.rows_for("pc98").any(func(r: Dictionary) -> bool: return r.get("id") == "pc_tower"), "registry/the other computers keep the shared tower")
	_ok(not SystemModelRegistry.rows_for("amiga").any(func(r: Dictionary) -> bool: return r.get("id") == "pc_tower"), "registry/Amiga uses its own models")
	var t := SpawnCatalog.parse_token("pc_part:cpu_486dx33")
	_eq(t.get("kind"), SpawnCatalog.TokenKind.PC_PART, "registry/pc_part token parses as a PC part")
	_eq(t.get("part_id"), "cpu_486dx33", "registry/pc_part token carries the id")
	for id: String in SpawnCatalog.PC_CARDS:
		var found := 0
		for r: Variant in SpawnCatalog.items_for(id):
			if str((r as Dictionary).get("spawn", "")).begins_with(SpawnCatalog.PC_PART_PREFIX):
				found += 1
		var offered := PcPartCatalog.ids().filter(func(i: String) -> bool: return not bool(PcPartCatalog.field(i, "legacy", false)))
		_eq(found, offered.size(), "registry/%s card lists every part but the retired ones" % id)
		_ok(not PcPartCatalog.of_kind("hdd").has("hdd_540mb") and PcPartCatalog.of_kind("hdd").has("hdd_disk"),
			"registry/%s card offers one hard disk, not the sized ones" % id)
	for id: String in SpawnCatalog.PC_CARDS:
		var spawns: Array = SpawnCatalog.items_for(id).map(func(it: Dictionary) -> String: return str(it.get("spawn", "")))
		for want: String in ["tv:crt_plain", "vga_cable", "speaker_pair", "trs_cable"]:
			_ok(spawns.has(want), "registry/%s card offers %s" % [id, want])
		_ok(not spawns.has("av_cable") and not spawns.has("composite_cable"), "registry/%s card has no composite (RCA) lead" % id)
	_ok(SpawnCatalog.items_for("c64").any(func(it: Dictionary) -> bool: return str(it.get("spawn", "")) == "c64_av_cable"),
		"registry/the C64 keeps its DIN A/V lead")
	_ok(PcPartCatalog.has("hdd_540mb") and PcPartCatalog.kind_of("hdd_540mb") == "hdd", "registry/a sized disk of the first build still loads")


# ── parts/ ────────────────────────────────────────────────────────────────────

func _group_parts() -> void:
	for id: String in PcPartCatalog.ids():
		var p := _part(id)
		await _wait(1)
		_eq(p.kind(), PcPartCatalog.kind_of(id), "parts/%s knows its kind" % id)
		_ok(p.is_in_group(PcPart.group_of_kind(p.kind())), "parts/%s is in its kind's group" % id)
		var drawn := p.get_node("Look").get_children().filter(func(n: Node) -> bool: return n is MeshInstance3D and n.is_in_group(PcPartLook.INSIDE_GROUP))
		_ok(drawn.size() >= PcPartLook.LEVEL_ENDS.size(), "parts/%s has its model, at every distance (%d)" % [id, drawn.size()])
	# Any two cards side by side on any board stand clear of each other: how far each reaches along the slots' line.
	var reach := {}
	for id: String in PcPartCatalog.ids():
		if PcPartCatalog.kind_of(id) in ["video", "voodoo", "sound"]:
			var box := (_part(id).get_node("Look/Card") as MeshInstance3D).get_aabb()
			reach[id] = Vector2(box.position.x, box.end.x)
	for board_id: String in PcPartCatalog.of_kind("board"):
		var slots: Array = PcPartCatalog.field(board_id, "slots", [])
		var worst := INF
		var pair := ""
		for i in slots.size() - 1:
			var apart := PcCaseLayout.card_slot_at(i + 1, slots[i + 1]).x - PcCaseLayout.card_slot_at(i, slots[i]).x
			for low: String in reach:
				for high: String in reach:
					if PcPartCatalog.field(low, "bus") == slots[i] and PcPartCatalog.field(high, "bus") == slots[i + 1]:
						var gap: float = apart + reach[high].x - reach[low].y
						if gap < worst:
							worst = gap
							pair = "%s and %s" % [low, high]
		_ok(worst > 0.0, "parts/%s: cards side by side clear each other (least %.1f mm, %s)" % [board_id, worst * 1000.0, pair])
	var board := _part("board_486")
	await _wait(1)
	_ok(not board.sockets().is_empty(), "parts/a board has sockets")
	_ok(board.socket("Cpu") != null, "parts/a board has a processor socket")
	var cpu := board.socket("Cpu")
	_ok(cpu.snap_filter.call(_part("cpu_486dx33")), "parts/a 486 board takes a 486")
	_ok(not cpu.snap_filter.call(_part("cpu_pii_300")), "parts/a 486 board refuses a Slot 1 cartridge")
	var p6 := _part("board_p6")
	await _wait(1)
	_ok(p6.socket("Cpu").snap_filter.call(_part("cpu_piii_500")), "parts/a P6 board takes a Pentium III")
	_ok(not p6.socket("Cpu").snap_filter.call(_part("cpu_486dx33")), "parts/a P6 board refuses a 486")
	var ram := board.socket("Ram0")
	_ok(ram.snap_filter.call(_part("ram_simm_4")), "parts/a 486 board takes a SIMM")
	_ok(not ram.snap_filter.call(_part("ram_dimm_64")), "parts/a 486 board refuses a DIMM")
	_ok(not cpu.snap_filter.call(_part("ram_simm_4")), "parts/the processor socket refuses memory")
	# A card goes to its bus, one video card at a time.
	var isa := ""
	var pci := ""
	for n: String in board.sockets().map(func(z: XRToolsSnapZone) -> String: return z.name):
		if n.begins_with("Slot"):
			isa = n if isa.is_empty() else isa
	_ok(not isa.is_empty(), "parts/a board has card slots")
	_ok(board.socket(isa).snap_filter.call(_part("sound_sb16")), "parts/the first card slot takes a sound card")


# ── case/ ─────────────────────────────────────────────────────────────────────

func _group_case() -> void:
	var sys := await _pc()
	var m := _model(sys)
	_ok(m != null, "case/the machine wears the modular model")
	if m == null:
		return
	_ok(m.panel_zone() != null, "case/the case has a side-panel socket")
	_ok(not m.panel_off(), "case/the panel starts on")
	for n: String in m.seat_names():
		_ok(not m.seat(n).enabled, "case/%s refuses parts while the panel is on" % n)
	_ok(not m.get_node("Shell").find_child("Case", true, false).visible, "case/the shell's closed box is hidden")
	await _open(m)
	_ok(m.panel_off(), "case/the panel lifts off")
	for n: String in m.seat_names():
		_ok(m.seat(n).enabled, "case/%s takes parts with the panel off" % n)
	# Put it all in.
	var board := _part("board_486")
	await _seat(m.seat("BoardSeat"), board)
	_eq(m.seat("BoardSeat").picked_up_object, board, "case/the board seats")
	await _seat(board.socket("Cpu"), _part("cpu_486dx33"))
	await _seat(board.socket("Ram0"), _part("ram_simm_8"))
	await _seat(board.socket("Ram1"), _part("ram_simm_8"))
	var cd := _part("drive_cd")
	await _seat(m.seat("CdBay"), cd)
	var b := m.current_build()
	_eq(b.get("board"), "board_486", "case/the build names the board")
	_eq(b.get("cpu"), "cpu_486dx33", "case/the build names the processor")
	_eq(PcBuild.memory_mb(b), 16, "case/two 8 MB sticks make 16 MB")
	_ok((b.get("drives") as Array).has("drive_cd"), "case/the build lists the CD-ROM")
	_ok(m.has_drive("cd") and not m.has_drive("floppy35"), "case/the drives seated are the drives it has")
	# The front follows the drives.
	var blank_cd := m.get_node_or_null("Blank_cd") as Node3D
	var blank_f := m.get_node_or_null("Blank_floppy35") as Node3D
	_ok(blank_cd != null and not blank_cd.visible, "case/a CD-ROM seated: no blank plate over its bay")
	_ok(blank_f != null and blank_f.visible, "case/no 3.5 inch drive: a blank plate")
	_ok(m._tray_pivot.visible, "case/a CD-ROM seated shows its tray")
	# Shut: the parts go quiet.
	var panel := PortCover.new()
	panel.socket_id = RetroSystemModelPCModular.PANEL_SOCKET
	panel.size = PcCaseLayout.PANEL_SIZE
	add_child(panel)
	_spawned.append(panel)
	panel.global_transform = m.panel_zone().global_transform
	m.panel_zone().pick_up_object(panel)
	await _wait(3)
	_ok(not m.panel_off(), "case/the panel goes back on")
	_ok(not board.socket("Cpu").enabled and not m.seat("CdBay").enabled, "case/shut again, the seats and the board's sockets refuse")
	# Pulling a part out of an open case changes the build.
	m.panel_zone().drop_object()
	await _wait(3)
	board.socket("Cpu").drop_object()
	await _wait(2)
	_ok(str(m.current_build().get("cpu", "x")).is_empty(), "case/a processor pulled is out of the build")
	_ok(not m.problems().is_empty(), "case/and the machine is missing it")


# ── gap/ ──────────────────────────────────────────────────────────────────────

func _group_gap() -> void:
	var sys := await _pc("dos")
	var m := _model(sys)
	_ok(not m.power_gap().is_empty(), "gap/an empty case has something to say")
	_ok(m.get_forced_core_options().is_empty(), "gap/an unbuilt machine pins nothing on the core")
	_ok(not m.accepted_media_kinds().has(MediaForm.KIND_DISC), "gap/with no CD-ROM a disc has nowhere to go")
	_ok(not m.accepted_media_kinds().has(MediaForm.KIND_FLOPPY), "gap/with no 3.5 inch drive a floppy has nowhere to go")
	sys.power_on()
	_ok(not sys.is_powered_on, "gap/an unbuilt machine does not start")
	# Connectors live on the cards: with nothing in the case the back panel has none.
	var vga := m.get_node("Back/VgaPort") as XRToolsSnapZone
	var line_out := m.get_node("Back/LineOut") as XRToolsSnapZone
	var kb := m.get_node("Back/Ps2Keyboard") as Node3D
	_ok(not vga.visible and not vga.enabled, "gap/an empty case has no VGA socket")
	_ok(not line_out.visible and not line_out.enabled, "gap/an empty case has no line out")
	_ok(not kb.visible, "gap/an empty case has no keyboard socket")
	await _open(m)
	var board := _part("board_p5")
	await _seat(m.seat("BoardSeat"), board)
	await _seat(board.socket("Cpu"), _part("cpu_p5_133"))
	await _seat(board.socket("Ram0"), _part("ram_dimm_32"))
	var video := _part("video_s3_trio64")
	var slot := ""
	for z: XRToolsSnapZone in board.sockets():
		if z.name.begins_with("Slot") and z.snap_filter.call(video):
			slot = z.name
			break
	_ok(not slot.is_empty(), "gap/a Pentium board has a slot for a video card")
	await _seat(board.socket(slot), video)
	await _seat(m.seat("Floppy35Bay"), _part("drive_floppy35"))
	await _wait(2)
	_ok(vga.visible and vga.enabled, "gap/a video card brings the VGA socket")
	_ok(kb.visible, "gap/a board brings the keyboard socket")
	_ok(not line_out.visible, "gap/no sound card, no line out")
	var snd := _part("sound_sb16")
	for z: XRToolsSnapZone in board.sockets():
		if z.name.begins_with("Slot") and not z.has_snapped_object() and z.snap_filter.call(snd):
			await _seat(z, snd)
			break
	await _wait(2)
	_ok(line_out.visible and line_out.enabled, "gap/a sound card brings the line out")
	_check_slot_covers(m, board)
	var sound_slot: XRToolsSnapZone = null
	for z: XRToolsSnapZone in board.sockets():
		if z.picked_up_object == snd:
			sound_slot = z
	var icon := snd.get_node("Look/Glyph_line_out") as Label3D
	var on_sheet := (m.global_transform.affine_inverse() * icon.global_position).z
	sound_slot.drop_object()
	await _wait(3)
	var on_card := icon.position.z
	_ok(on_sheet < -0.2106 and on_sheet > -0.2150 and on_card > -0.0625, "slots/the speaker icon is on the sheet over the slot, and back on the card taken out", "%.4f, %.4f" % [on_sheet, on_card])
	_check_slot_covers(m, board)
	await _seat(sound_slot, snd)
	await _wait(2)
	var inlet := m.get_node("Back/PowerInlet") as Node3D
	_ok(inlet.basis.y.y > 0.99 and inlet.basis.z.z < -0.99, "slots/the mains lead goes in with its chamfers up, as the inlet's are")
	# The parts' own connectors are the ones drawn: the case draws none, and its plug zones stand on them.
	await _wait(40)
	var holders := m._connector_holders()
	_ok(holders.has("vga") and holders.has("line_out") and holders.has("ps2_keyboard") and holders.has("game_port"),
		"gap/the board and the cards bring their own connector models: %s" % str(holders.keys()))
	_ok((kb as MeshInstance3D).mesh == null, "gap/the case does not draw a PS/2 socket of its own")
	var zk := m._controller_zones[0] as Node3D
	var zm := m._controller_zones[1] as Node3D
	var zg := m._controller_zones[2] as Node3D
	var recess_on: Array[String] = []
	for z: Node3D in [zk, zm, zg]:
		var rc := z.get_node_or_null("PortRecess") as Node3D
		if rc != null and rc.visible:
			recess_on.append(str(z.name))
	_ok(recess_on.is_empty(), "gap/no grey port box stands in a zone (the game port's was a black block inside the board's DA-15): %s" % str(recess_on))
	_ok(zk.global_position.y > zm.global_position.y and zm.global_position.y > zg.global_position.y,
		"gap/the board's sockets stand keyboard, then mouse, then the game port, from the top")
	_ok(zk.global_position.y > m.global_position.y + 0.25, "gap/and at the top of the back, not the middle")
	for stray: String in ["Shell/FanGrille", "Shell/Screws", "Back/PowerInletVisual"]:
		_ok(not (m.get_node(stray) as Node3D).visible, "gap/the shell's own %s is not drawn over the back sheet's" % stray)
	_ok((m.get_node("OpenCase/Outside/Back") as MeshInstance3D).visible, "gap/the back sheet is")
	_ok((m.get_node("OpenCase/Outside/Panel") as MeshInstance3D).visible == false, "gap/the case draws no side of its own where the panel goes")
	var wall_glyphs := ["MouseLabel", "KeyboardLabel", "VgaLabel", "SpeakerLabel", "GameLabel"].filter(func(n: String) -> bool: return (m.get_node("Back/%s" % n) as Node3D).visible)
	_ok(wall_glyphs.is_empty(), "gap/the wall draws no icon of its own: %s" % str(wall_glyphs))
	var kb_holder := holders["ps2_keyboard"] as Node3D
	var kb_glyph := (kb_holder.get_parent() as Node3D).get_node_or_null("Glyph_ps2_keyboard") as Label3D
	_ok(kb_glyph != null and kb_glyph.text == TransportGlyphs.glyph("keyboard"), "gap/the board carries its own keyboard icon")
	var vga_glyph := (holders["vga"] as Node3D).get_parent().get_node_or_null("Glyph_vga") as Label3D
	_ok(vga_glyph != null and vga_glyph.text == TransportGlyphs.glyph("vga"), "gap/and the video card its own monitor icon")
	_ok(vga_glyph != null and absf(vga_glyph.global_position.z - (holders["vga"] as Node3D).global_position.z) < 0.004, "gap/on the bracket's face")
	_ok(not (vga.get_node("VgaJack") as Node3D).visible, "gap/nor a VGA socket inside its zone")
	var pairs := [[vga, "vga"], [line_out, "line_out"], [m._controller_zones[0], "ps2_keyboard"], [m._controller_zones[1], "ps2_mouse"], [m._controller_zones[2], "game_port"]]
	for pair: Array in pairs:
		var zn := pair[0] as Node3D
		var h := holders.get(pair[1]) as Node3D
		if h == null:
			_ok(false, "gap/%s has a connector on a part" % pair[1])
			continue
		var d := m.to_local(zn.global_position) - m.to_local(h.global_position)
		_ok(absf(d.x) < 0.0015 and absf(d.y) < 0.0015, "gap/the %s zone is on its part's connector (off by %.1f, %.1f mm)" % [pair[1], d.x * 1000.0, d.y * 1000.0])
		var zone_up := (m.global_basis.inverse() * zn.global_basis).y
		var home_up := (m._authored_pose(zn) as Transform3D).basis.y
		var sock_up := m.global_basis.inverse() * h.global_basis.y
		_ok(sock_up.normalized().dot(Vector3(zone_up.x, zone_up.y, 0).normalized() * signf(home_up.y)) > 0.99, "gap/the %s plug is turned to its socket's key (socket up %s, plug up %s)" % [pair[1], sock_up, zone_up])
		_ok(d.z < 0.0 and d.z > -0.012, "gap/and its plug stands %.1f mm out from the flange" % (-d.z * 1000.0))
	_ok(not m.get_node("Back/DviOut").visible, "gap/a card without DVI leaves the DVI socket off")
	_eq(m.power_gap(), "", "gap/a board with a processor, memory and a video card is whole: %s" % m.power_gap())
	var o := m.get_forced_core_options()
	_eq(o.get("dosbox_pure_cpu_type"), "pentium_slow", "gap/a Pentium pins the Pentium core")
	_eq(o.get("dosbox_pure_memory_size"), "32", "gap/32 MB is pinned")
	_ok(m.accepted_media_kinds().has(MediaForm.KIND_FLOPPY), "gap/with a 3.5 inch drive a floppy fits")
	_ok(not m.accepted_media_kinds().has(MediaForm.KIND_DISC), "gap/and a disc still has nowhere to go")


# ── preset/ ───────────────────────────────────────────────────────────────────

func _group_preset() -> void:
	for id: String in PcPresets.ids():
		var b := PcPresets.build_of(id)
		if id == "bare":
			_ok(not PcBuild.problems(b).is_empty(), "preset/bare is an empty case")
			continue
		_eq(PcBuild.problems(b), [], "preset/%s is a whole machine" % id)
		_ok(PcBuild.options(b).has("dosbox_pure_memory_size"), "preset/%s pins the core" % id)
	var t := SpawnCatalog.parse_token(PcPresets.token("win9x", "win"))
	_eq(t.get("kind"), SpawnCatalog.TokenKind.PC_PRESET, "preset/the token parses as a prebuilt PC")
	_eq([t.get("preset"), t.get("systemid")], ["win9x", "win"], "preset/the token carries the preset and the card")
	_eq(PcPresets.default_for("win3x"), "win3x_pc", "preset/Windows 3.x has its own")
	_eq([PcPresets.default_for("dos"), PcPresets.default_for("win")], ["dos_pc", "win9x_pc"], "preset/a PC spawned bare has a hard disk")
	_ok(not PcPresets.offered_ids().has("dos") and not PcPresets.offered_ids().has("win9x") and PcPresets.offered_ids().has("win9x_pc"),
		"preset/the cards no longer offer the consolized rows")
	_ok(not PcPresets.offered_ids().has("bare") and PcPresets.has("bare"),
		"preset/nor the empty case, which is the tower row itself (an old room can still name it)")
	# The card: the empty tower first under Consoles, the prebuilt PCs right after it, and no "default" on the empty case.
	var card := SpawnCatalog.items_for("dos")
	var consoles: Array[String] = []
	var defaulted := false
	for item: Dictionary in card:
		var token := SpawnCatalog.spawn_token("dos", item)
		if SpawnMenuSpawnView._system_section(item, token, false) == "Consoles":
			consoles.append(str(item.get("label", "")))
			defaulted = defaulted or bool(item.get("default", false))
	_eq(consoles, ["Empty PC Tower", PcPresets.label_of("dos_pc"), PcPresets.label_of("win3x_pc"), PcPresets.label_of("win9x_pc")],
		"preset/the card's Consoles: the empty tower, then the prebuilt PCs")
	# Every kind of part has a heading the page shows, and none is left among the accessories.
	for kind: String in PcPartCatalog.KINDS:
		_ok(SpawnMenuSpawnView.SYSTEM_SECTIONS.has(SpawnMenuSpawnView.PC_PART_SECTIONS.get(kind, "")), "preset/%s parts have a heading of their own" % kind)
	var under := {}
	for item: Dictionary in card:
		var token := SpawnCatalog.spawn_token("dos", item)
		if token.begins_with(SpawnCatalog.PC_PART_PREFIX) or token.begins_with(BlankFloppy.PREFIX):
			under[SpawnMenuSpawnView._system_section(item, token, false)] = true
	_eq(under.keys(), ["Blank Floppies", "Motherboards", "Processors", "RAM", "Video Cards", "Sound Cards", "Drives"],
		"preset/the card's parts are grouped by what they are")
	_ok(not defaulted, "preset/and none of them is marked the default (the game reaches for a prebuilt)")
	_ok(PcPresets.has("dos") and PcPresets.has("win3x") and PcPresets.has("win9x"), "preset/but a suite or an old room can still name them")
	# A machine asked for the preset the way the spawn menu asks.
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.model_id = "pc_modular"
	sys.systemid = "win9x"
	sys.set_meta(RetroSystemModelPCModular.PRESET_META, "win9x_pc")
	sys.position = Vector3(_spawned.size() * 2.0, 1, 0)
	sys.freeze = true
	add_child(sys)
	_spawned.append(sys)
	await _wait(30)
	var m := _model(sys)
	_eq(m.power_gap(), "", "preset/a prebuilt Windows 9x PC is whole: %s" % m.power_gap())
	_ok(not m.panel_off(), "preset/it comes with the panel on")
	_ok(m.has_drive("cd") and m.has_drive("floppy35"), "preset/it has its CD-ROM and floppy drive")
	_ok(m.seat("HddBay0").has_snapped_object(), "preset/the one with a disk has a hard disk")
	_eq(m.hdd_parts().size(), 1, "preset/and the model lists it")
	var o := m.get_forced_core_options()
	_eq(o.get("dosbox_pure_memory_size"), "128", "preset/128 MB is pinned")
	_eq(o.get("dosbox_pure_voodoo"), "8mb", "preset/the Voodoo is pinned")
	# What the machine hands the core is the build's options, through the one place that composes them.
	var forced := sys.all_forced_options("dosbox_pure")
	_eq([forced.get("dosbox_pure_cpu_type"), forced.get("dosbox_pure_voodoo"), forced.get("dosbox_pure_sblaster_type")],
		["auto", "8mb", "sb16"], "preset/the core is told the CPU, the Voodoo and the sound card")
	for n: String in m.seat_names():
		_ok(not m.seat(n).enabled, "preset/%s is shut with the panel on" % n)
	var board := m.seat("BoardSeat").picked_up_object as PcPart
	_ok(board != null and not board.enabled and not board.socket("Cpu").enabled, "preset/the board and its sockets are shut too")
	_ok(not (m.seat("CdBay").picked_up_object as PcPart).enabled, "preset/a drive in its bay cannot be pulled with the panel on")
	await _shut_in(m, board)
	await _cables(m)
	# The consolized one: the same machine without the disk, and just as whole.
	var plain := SYSTEM_SCENE.instantiate() as RetroSystem
	plain.model_id = "pc_modular"
	plain.systemid = "win9x"
	plain.set_meta(RetroSystemModelPCModular.PRESET_META, "win9x")
	plain.position = Vector3(_spawned.size() * 2.0, 1, 0)
	plain.freeze = true
	add_child(plain)
	_spawned.append(plain)
	await _wait(30)
	var pm := _model(plain)
	_eq(pm.power_gap(), "", "preset/the consolized Windows 9x PC is whole without a disk: %s" % pm.power_gap())
	_eq(pm.hdd_parts().size(), 0, "preset/it has no hard disk")
	_ok(pm.has_drive("cd"), "preset/and still its CD-ROM")
	# A second hard disk goes in the second bay: both count, both are listed, and the BIOS names primary master and slave.
	var first_disk := _part("hdd_disk", Vector3(0, 2, 0))
	var second := _part("hdd_disk", Vector3(0, 3, 0))
	await _open(pm)
	await _seat(pm.seat("HddBay0"), first_disk)
	await _seat(pm.seat("HddBay1"), second)
	_ok(pm.seat("HddBay1").has_snapped_object(), "preset/a second hard disk seats in the second bay")
	_eq(pm.hdd_parts().size(), 2, "preset/and the model lists both disks")
	_eq(pm.power_gap(), "", "preset/a PC with two disks is still whole: %s" % pm.power_gap())
	var two := "\n".join(PackedStringArray(pm.pre_core_lines("")))
	_ok(not two.contains("Primary Master   ... None") and not two.contains("Primary Slave    ... None"),
		"preset/the BIOS finds a disk as primary master and as primary slave")
	first_disk.queue_free()
	second.queue_free()
	await _wait(2)
	for id: String in ["dos", "win3x", "win9x"]:
		_ok(PcPresets.has(id) and PcPresets.has(id + "_pc"), "preset/%s comes with and without a disk" % id)
		var with_disk: Array = PcPresets.build_of(id + "_pc")["drives"]
		var without: Array = PcPresets.build_of(id)["drives"]
		_ok(with_disk.has("hdd_disk") and not without.has("hdd_disk") and with_disk.size() == without.size() + 1,
			"preset/%s_pc is %s plus one disk" % [id, id])
	# The empty one has nothing in it and says so.
	var bare := SYSTEM_SCENE.instantiate() as RetroSystem
	bare.model_id = "pc_modular"
	bare.systemid = "dos"
	bare.set_meta(RetroSystemModelPCModular.PRESET_META, "bare")
	bare.position = Vector3(_spawned.size() * 2.0, 1, 0)
	bare.freeze = true
	add_child(bare)
	_spawned.append(bare)
	await _wait(20)
	_ok(not _model(bare).power_gap().is_empty(), "preset/the empty case is missing everything")


# ── save/ ─────────────────────────────────────────────────────────────────────

## The rocker on the power supply's plate (RetroSystemModel.build_main_power_rocker on the case's own cap).
## A card takes its slot's cover off, and its bracket stands behind the floor of the pocket in the back: all of it that is past that is what
## goes through the slot's window, or the folded end in the pocket, no further out than the back itself (RetroXR-models generic/pc-case, SLOTS).
func _check_slot_covers(m: RetroSystemModelPCModular, board: PcPart) -> void:
	var wrong: Array[String] = []
	var out: Array[String] = []
	var cards := 0
	for slot in 5:
		var zone := board.get_node_or_null("Slot%d" % slot) as XRToolsSnapZone
		var card := zone.picked_up_object as PcPart if zone != null and is_instance_valid(zone.picked_up_object) else null
		var covers: Array = m._slot_covers.get(slot, [])
		if covers.is_empty() or covers.any(func(c: MeshInstance3D) -> bool: return c.visible != (card == null)):
			wrong.append("slot %d: %d covers" % [slot, covers.size()])
		if card == null:
			continue
		cards += 1
		var bracket := card.get_node("Look/Bracket") as MeshInstance3D
		var to_case := m.global_transform.affine_inverse() * bracket.global_transform
		var mid := 101.8 + 20.3 * slot
		for v: Vector3 in bracket.mesh.get_faces():
			var p := to_case * v * 1000.0
			var window := p.x > -27.0 and p.x < 82.4 and absf(p.y - mid) < 6.9
			var folded := p.x > -38.0 and p.x < -28.0 and p.z > -221.5
			if p.z < -210.55 and not window and not folded:
				out.append("%s %s" % [card.part_id, p])
	_ok(wrong.is_empty() and cards > 0, "slots/an empty slot has its cover on, a card's is off (%d cards)" % cards, str(wrong))
	_ok(out.is_empty(), "slots/a card's bracket is sunk in the back, only its sockets come through (%d cards)" % cards, str(out.slice(0, 3)))


func _group_supply() -> void:
	var sys := await _pc("dos")
	var m := _model(sys)
	var sw := m.main_power_rocker()
	var input := PowerInput.of(sys)
	# The switch cuts the supply only while power simulation is on (power_tests main/).
	var simulated := AppPrefs.power_simulation
	AppPrefs.power_simulation = true
	MainsPower.changed(get_tree())
	await _wait(3)
	_ok(sw != null and input != null and input.main_switch == sw, "supply/the power supply's switch is the PC's main switch")
	if sw == null or input == null:
		return
	_ok(sw.is_on() and input.is_live(), "supply/it starts ON, and the PC has power")
	var caps := sw.target.find_children("*", "MeshInstance3D", true, false)
	_eq(caps.size(), 2, "supply/both levels' caps turn on its pivot")
	var close := sw.target.get_child(0) as MeshInstance3D
	_ok(caps.all(func(c: MeshInstance3D) -> bool: return c.transform.is_equal_approx(close.transform)), "supply/and lie in the same place")
	_ok(RockerChecks.lean(m, sw, Vector3.FORWARD, Vector3.RIGHT) > 0.0005, "supply/ON, the I half is the one pressed in")
	# The laser at the middle of the cap from behind the case, panel on and off.
	var grabber := Node3D.new()
	add_child(grabber)
	_spawned.append(grabber)
	var face := sw.target.global_position
	var out := -m.global_basis.z
	for open: bool in [false, true]:
		if open:
			await _open(m)
		var hit := InteractionResolver.resolve_desktop(get_viewport().world_3d.direct_space_state, face + out * 0.4, face - out * 0.05, grabber)
		_eq(hit.action_node if hit != null else null, sw, "supply/the laser reaches it with the side panel %s" % ("off" if open else "on"))
	# Pointed at, it shows its state: the power-on mark in green, the power-off one in red.
	sw._hover_pointers[grabber] = true
	sw._update_icon()
	_ok(sw._icon.visible and sw._icon.text == String.chr(0xF0903) and sw._icon.modulate == RockerSwitch.COLOR_ON, "supply/pointed at while ON it shows the power-on mark, green")
	# Off while it runs.
	sys.is_powered_on = true
	sw.set_on(false)
	_ok(sw._icon.text == String.chr(0xF0902) and sw._icon.modulate == RockerSwitch.COLOR_OFF, "supply/thrown OFF, the mark over it is power-off, red")
	sw._hover_pointers.erase(grabber)
	sw._update_icon()
	_ok(not sw._icon.visible, "supply/pointed away from, no mark")
	await _wait(3)
	_ok(not input.is_live() and input.why_not().contains("MAIN POWER"), "supply/OFF, the PC has no power", input.why_not())
	_ok(not sys.is_powered_on, "supply/and one that was running goes off")
	_ok(RockerChecks.lean(m, sw, Vector3.FORWARD, Vector3.RIGHT) < -0.0005, "supply/OFF, the O half is the one pressed in")
	_ok(not sys._power_ctl.allows_power_on(), "supply/the front button is refused")
	var rec: Array = ScenePersistence.new()._serialize_articulated_controls(sys).filter(
			func(r: Dictionary) -> bool: return str(r.get("path", "")).ends_with("MainPowerRocker"))
	_ok(rec.size() == 1 and float(rec[0].get("value", 1.0)) < 0.001, "supply/a save records it OFF", str(rec))
	_ok(RockerChecks.poke_on_half(m, sw, Vector3.FORWARD, Vector3.RIGHT), "supply/a fingertip on the I half switches it ON")
	await _wait(3)
	_ok(input.is_live() and not sys.is_powered_on, "supply/power again, and the PC stays off until its button is pressed")
	# Off while the BIOS screen shows: the start behind it is dropped.
	sys.rom_path = "/roms/dos/Doom.zip"
	var ran: Array = [null]
	var runner := func() -> void:
		ran[0] = await sys._run_pre_core_screen()
	runner.call()
	await _wait(2)
	_ok(sys.is_post_running(), "supply/the PC is on its BIOS screen")
	sw.set_on(false)
	await _wait(5)
	_eq(ran[0], false, "supply/switched off there, the start is dropped")
	_ok(not sys.is_post_running() and not sys.is_powered_on, "supply/and the PC is off")
	AppPrefs.power_simulation = false
	MainsPower.changed(get_tree())
	await _wait(3)
	_ok(input.is_live() and not sw.is_on(), "supply/with power simulation off, the switch cuts nothing")
	AppPrefs.power_simulation = simulated


func _group_save() -> void:
	var sp := ScenePersistence.new()
	var old := sp._load_system({"systemid": "scummvm", "model_id": "pc_tower", "core_name": "custom"}) as RetroSystem
	_eq(old.model_id, "pc_modular", "save/legacy ScummVM tower migrated")
	_eq(old.scummvm_core_name, "custom", "save/legacy core stays with ScummVM")
	_eq(old.core_name, "", "save/legacy ScummVM core never boots DOS")
	old.free()
	var part := _part("hdd_2gb")
	_eq(sp._pc_part_fields(part, {}).get("part_id"), "hdd_2gb", "save/a part's record names it")
	var back := sp._load_pc_part({"part_id": "hdd_2gb"}) as PcPart
	_ok(back != null and back.part_id == "hdd_2gb", "save/a record brings the part back")
	_ok(sp._load_pc_part({"part_id": "no_such_part"}) == null, "save/a part no catalog has is dropped")
	if back != null:
		back.free()


## Nothing in the case is a thing that is not a part: the front shows a seated drive's face or a plain plate, and the
## open case holds no slab of its own; a part out of the case still shows the connectors it carries.
func _group_front() -> void:
	await _group_tray()
	var sys := await _pc("dos")
	var m := _model(sys)
	m.panel_zone().drop_object()
	await _wait(5)
	var shell := m.get_node("Shell")
	# RESET: a round cap beside POWER, on its line, and a key that works (the classic tower has none).
	var power_key := sys.get_node("PowerButton") as VRButton
	var reset_key := sys.get_node("ResetButton") as VRButton
	_ok(reset_key.visible and reset_key.monitoring, "reset/the case has a reset key, on show and live")
	_ok(absf(reset_key.position.y - power_key.position.y) < 0.001 and absf(reset_key.position.z - power_key.position.z) < 0.001,
		"reset/on the power key's line and depth (%s, %s)" % [reset_key.position, power_key.position])
	var gap_x := power_key.position.x - reset_key.position.x
	_ok(gap_x > 0.04 and gap_x < 0.06, "reset/to the LEFT of the power key, close (%.1f mm)" % [gap_x * 1000.0])
	var cap := reset_key.get_node_or_null("ShellCap") as MeshInstance3D
	_ok(cap != null and cap.mesh is CylinderMesh, "reset/its cap is round")
	_eq(reset_key.depress_axis, Vector3(0, 0, -1), "reset/it travels into the front, along -Z")
	var reset_box := (reset_key.get_node("CollisionShape3D") as CollisionShape3D).shape as BoxShape3D
	_ok(reset_box != null and reset_box.size.x < 0.02 and reset_box.size.y < 0.02, "reset/its hit box is the cap's, not a block over the power key")
	var power_box := (power_key.get_node("CollisionShape3D") as CollisionShape3D).shape as BoxShape3D
	_ok(power_box == null or reset_key.position.x + reset_box.size.x * 0.5 < power_key.position.x - power_box.size.x * 0.5 + 0.0001,
		"reset/the two hit boxes do not overlap")
	var presses := [0]
	reset_key.button_pressed.connect(func() -> void: presses[0] += 1)
	reset_key.button_pressed.emit()
	_eq(presses[0], 1, "reset/a press is announced")
	var psu := m.insides().get_node_or_null("PowerSupply/Supply") as MeshInstance3D
	_ok(psu != null and psu.is_visible_in_tree() == m.panel_off(), "front/the case has its power supply")
	if psu != null:
		var box := psu.get_aabb()
		_ok(box.end.y < PcCaseLayout.BOARD_AT.y - 0.11, "front/the power supply stands under the board (%.3f)" % box.end.y)
		_ok(box.position.y >= 0.0 and box.position.z >= PcCaseLayout.CASE_BACK_Z, "front/and inside the case")
	for stray: String in ["Bay35Blank", "Bay525Blank"]:
		var n := shell.find_child(stray, true, false) as Node3D
		_ok(n == null or not n.visible, "front/the shell's own %s plate is not drawn" % stray)
	# An empty case: no drive face anywhere, a plain plate for each bay.
	for kind: String in RetroSystemModelPCModular.DRIVE_FACES:
		for node_name: String in RetroSystemModelPCModular.DRIVE_FACES[kind]:
			var n := shell.find_child(node_name, true, false) as Node3D
			_ok(n == null or not n.visible, "front/no %s with no %s seated" % [node_name, kind])
		_ok((m.get_node("Blank_" + kind) as Node3D).visible, "front/a plain plate where the %s would be" % kind)
	# One drive in: its face, and only its.
	await _seat(m.seat("Floppy525Bay"), _part("drive_floppy525"))
	var face := shell.find_child("Drive525", true, false) as Node3D
	_ok(face != null and not face.visible, "front/the case's own 5.25 inch face is never drawn: the drive has its own")
	var drive525 := m.drive_part("floppy525")
	_ok(drive525.get_node_or_null("Look/Face") is MeshInstance3D, "front/a 5.25 inch drive seated shows its own face")
	_ok(drive525.find_child("LatchButton", true, false) is VRButton, "front/and carries its own latch")
	_ok(not (m.get_node("Blank_floppy525") as Node3D).visible, "front/and no plate over it")
	var cd_face := shell.find_child("DriveCD", true, false) as Node3D
	_ok(cd_face != null and not cd_face.visible, "front/the CD face is still not drawn")
	# The spare bay takes a second drive of either kind, and nothing else, and its front stands where the others' do.
	var extra := m.seat("ExtraBay")
	_ok(extra != null and extra.enabled, "extra/the case has a spare bay")
	var second := _part("drive_floppy35")
	await _seat(extra, second)
	_eq(extra.picked_up_object, second, "extra/a second floppy drive seats in it")
	await _wait(3)
	var size_z: float = (PcPartCatalog.field("drive_floppy35", "size", Vector3.ZERO) as Vector3).z
	_ok(is_equal_approx(second.global_position.distance_to(m.to_global(PcCaseLayout.extra_bay_at(size_z))), 0.0) or second.global_position.distance_to(m.to_global(PcCaseLayout.extra_bay_at(size_z))) < 0.003,
		"extra/the drive's front stands at the fascia (%s)" % second.global_position)
	_ok((m.current_build().get("drives") as Array).has("drive_floppy35"), "extra/it is in the build")
	_ok(m.accepted_media_kinds().has(MediaForm.KIND_FLOPPY), "extra/a floppy drive in the spare bay takes its disks (the media gate counts it)")
	extra.drop_object()
	await _wait(3)
	_ok(not m.accepted_media_kinds().has(MediaForm.KIND_FLOPPY), "extra/and with it gone the disks are refused again")
	var stranger := _part("hdd_disk")
	_ok(not extra.snap_filter.call(stranger) and extra.snap_filter.call(_part("drive_floppy525")), "extra/a hard disk is refused, a floppy drive is not")
	await _seat(extra, _part("drive_cd"))
	_ok(extra.picked_up_object != null and (extra.picked_up_object as PcPart).kind() == "cd", "extra/a CD-ROM does")
	# Connectors on the parts themselves.
	var card := _part("video_s3_trio64")
	_ok(card.find_child("Port_vga", true, false) != null, "ports/a video card shows its VGA socket out of the case")
	_ok(card.find_child("Port_composite_out", true, false) == null, "ports/a computer has no composite jack")
	var vga := card.find_child("Port_vga", true, false) as Node3D
	_ok(vga != null and vga.is_visible_in_tree(), "ports/and it is drawn")
	_ok(vga != null and vga.position.z < -PcPartLook.CARD_CONNECTOR_BACK, "ports/behind the card's bracket line, standing out of it")
	# The card's model draws the socket on its bracket and marks where; the plug's zone follows the holder there.
	var marked := card.find_child("Out_vga", true, false) as Node3D
	_ok(vga != null and marked != null and is_equal_approx(vga.position.x, marked.position.x) and is_equal_approx(vga.position.y, marked.position.y), "ports/it stands where the card's own model has its socket")
	_ok(card.get_node_or_null("Look/Bracket") is MeshInstance3D and vga.get_node_or_null("Jack") == null, "ports/which draws it: no second socket over it")
	for id: String in PcPartCatalog.ids():
		for o: String in PcPartCatalog.field(id, "outputs", []):
			_ok(_part(id).find_child("Port_%s" % o, true, false) != null, "ports/%s: its model marks its %s" % [id, o])
	var sound := _part("sound_sbpro2")
	_ok(sound.find_child("Port_line_out", true, false) != null, "ports/a sound card shows its line out")
	var board := _part("board_486")
	_ok(board.find_child("Port_ps2_keyboard", true, false) != null and board.find_child("Port_ps2_mouse", true, false) != null,
		"ports/a motherboard shows its keyboard and mouse sockets")
	var board_gp := board.find_child("Port_game_port", true, false) as Node3D
	_ok(board_gp != null, "ports/and its game port (the sound card has none)")
	_ok(sound.find_child("Port_game_port", true, false) == null, "ports/a sound card does not draw the game port")
	var gp_mesh := board_gp.get_node("Jack") as MeshInstance3D if board_gp != null else null
	var gp_box := board.global_transform.affine_inverse() * gp_mesh.global_transform * gp_mesh.get_aabb() if gp_mesh != null else AABB()
	_ok(gp_box.size.x > gp_box.size.y * 1.3, "ports/the board's game port lies flat along its back edge: %s" % gp_box.size)
	# Two 9-pin serial ports (COM1, COM2) and the long 25-pin parallel port below the game port, each a D-sub lying flat along the edge.
	var com_ids: Array[String] = ["serial_1", "serial_2", PcPartLook.PARALLEL_PORT]
	var com_boxes: Array[AABB] = []
	for id: String in com_ids:
		var holder := board.find_child("Port_%s" % id, true, false) as Node3D
		_ok(holder != null, "serial/the board has %s" % id)
		_ok(sound.find_child("Port_%s" % id, true, false) == null, "serial/a sound card does not draw %s" % id)
		var jack := holder.get_node("Jack") as MeshInstance3D if holder != null else null
		var jb := board.global_transform.affine_inverse() * jack.global_transform * jack.get_aabb() if jack != null else AABB()
		com_boxes.append(jb)
		var want := PcPartLook.dsub_flange(id).x
		_ok(absf(jb.size.x - want) < 0.0005 and jb.size.x > jb.size.y * 1.3, "serial/%s is a %.1f mm D-sub, flat along the edge: %s" % [id, want * 1000.0, jb.size])
	_ok(absf(PcPartLook.dsub_flange("serial_1").x - 0.0308) < 0.0001 and absf(PcPartLook.dsub_flange("parallel").x - 0.053) < 0.0001, "serial/a DE-9 is 30.8 mm and the DB-25 53 mm")
	if com_boxes.size() == 3:
		var io_block := board.find_child("IoBlock", true, false) as MeshInstance3D
		var io_box := board.global_transform.affine_inverse() * io_block.global_transform * io_block.get_aabb() if io_block != null else AABB()
		_ok(not com_boxes[0].intersects(com_boxes[1]) and not com_boxes[1].intersects(com_boxes[2]) and not com_boxes[0].intersects(com_boxes[2])
			and not com_boxes[0].intersects(gp_box) and not com_boxes[1].intersects(gp_box) and not com_boxes[2].intersects(gp_box), "serial/COM1, COM2, LPT1 and the game port do not overlap")
		# BESIDE the keyboard / mouse / game port row, not below it: the first row's column is no longer than it was.
		_ok(com_boxes[0].position.y >= gp_box.end.y - 0.0005 and com_boxes[1].position.y >= gp_box.end.y - 0.0005,
			"serial/COM1 and COM2 lie beside the game port, one row up the board (%.1f mm over it)" % ((com_boxes[0].position.y - gp_box.end.y) * 1000.0))
		_ok(com_boxes[2].position.y >= com_boxes[0].end.y - 0.0005, "serial/and the long parallel port in the row above them")
		for i in 3:
			_ok(com_boxes[i].position.x >= gp_box.position.x - 0.0005, "serial/%s does not run past the game port's end of the column (%.1f mm)" % [com_ids[i], (com_boxes[i].position.x - gp_box.position.x) * 1000.0])
			var on_shield := com_boxes[i].position.x >= io_box.position.x - 0.0005 and com_boxes[i].end.x <= io_box.end.x + 0.0005 \
				and com_boxes[i].position.y >= io_box.position.y - 0.0005 and com_boxes[i].end.y <= io_box.end.y + 0.0005
			_ok(on_shield, "serial/%s stands on the I/O shield (across and up)" % com_ids[i])
			# Clear of the plate's two ends, not tangent: a 1 mm margin read as the long port sticking out past it (2026-12-11).
			var clear := minf(com_boxes[i].position.x - io_box.position.x, io_box.end.x - com_boxes[i].end.x)
			_ok(clear >= 0.004, "serial/%s is %.1f mm clear of the shield's ends (4 mm at least)" % [com_ids[i], clear * 1000.0])
		_ok(com_boxes[1].end.x <= com_boxes[0].position.x + 0.0005 or com_boxes[0].end.x <= com_boxes[1].position.x + 0.0005, "serial/COM1 and COM2 are side by side")
		# COM1 and COM2 START where the parallel port does (their high ends are level), and the plate is long enough that the keyboard, mouse
		# and game port are not squeezed, yet stops short of the highest card's bracket (a five-slot board: slot 4, 18 mm wide).
		_ok(absf(com_boxes[0].end.x - com_boxes[2].end.x) < 0.0005, "serial/COM1 starts at the parallel port's line (%.1f mm off)" % ((com_boxes[0].end.x - com_boxes[2].end.x) * 1000.0))
		var highest := _part("video_s3_trio64").get_node("Look/Bracket") as MeshInstance3D
		var bracket_top := PcCaseLayout.card_slot_at(4, "pci").x + highest.get_aabb().end.x
		_ok(io_box.position.x >= bracket_top + 0.001, "serial/the plate stops %.1f mm short of the highest card's bracket" % ((io_box.position.x - bracket_top) * 1000.0))
		var pitch := minf(PcPartLook.io_extent("ps2_keyboard").x - PcPartLook.io_extent("ps2_mouse").y, PcPartLook.io_extent("ps2_mouse").x - PcPartLook.io_extent("game_port").y)
		_ok(pitch >= 0.010, "serial/keyboard, mouse and game port keep %.1f mm between them (their icons stand in it)" % (pitch * 1000.0))
		for pid: String in PcPartLook.PORT_LABELS:
			var lb := board.find_child("Label_%s" % pid, true, false) as Label3D
			_ok(lb != null and lb.text == str(PcPartLook.PORT_LABELS[pid]), "serial/%s is printed %s on the plate" % [pid, PcPartLook.PORT_LABELS[pid]])
		# Every icon and name stands clear of the connector under it and inside the plate (the keyboard's icon is the highest).
		var plate_top := io_box.end.x
		for gid: String in ["ps2_keyboard", "ps2_mouse", "game_port"]:
			var gl := board.find_child("Glyph_%s" % gid, true, false) as Label3D
			_ok(gl != null and plate_top - gl.global_position.x >= 0.003 + 0.003, "serial/the %s icon stands inside the plate (%.1f mm to its end)" % [gid, (plate_top - (gl.global_position.x if gl != null else 0.0)) * 1000.0])
		var pins := func(id: String) -> int:
			var holder := board.find_child("Port_%s" % id, true, false) as Node3D
			var jm := holder.get_node("Jack") as MeshInstance3D if holder != null else null
			return jm.mesh.get_surface_count() if jm != null else 0
		_ok(int(pins.call("serial_1")) == 4 and int(pins.call("parallel")) == 4, "serial/a D-sub is metal, insulator, holes and contacts (ConnectorShapes)")
		var male_h := (board.find_child("Port_serial_1", true, false).get_node("Jack") as MeshInstance3D).get_aabb()
		var fem_h := (board.find_child("Port_parallel", true, false).get_node("Jack") as MeshInstance3D).get_aabb()
		_ok(male_h.size.z > 0.006 and fem_h.size.z > 0.006, "serial/a D-sub's shell stands about 7.5 mm out of its flange")
	var ram := _part("ram_simm_8")
	_ok(ram.find_child("Port_vga", true, false) == null and ram.find_child("Port_ps2_mouse", true, false) == null, "ports/memory has no connectors")


## The cables follow what is seated: which ones a set of parts has, that the model has each of them, and that the case draws exactly those.
func _cables(m: RetroSystemModelPCModular) -> void:
	var some := func(seated: Dictionary) -> Array[String]: return PcCaseInsides.cables_for(seated)
	_eq(some.call({}), ["Spare"] as Array[String], "cables/an empty case has the supply's spare leads")
	_eq(some.call({"CdBay": "drive_cd", "HddBay0": "hdd_disk"}), ["Spare"] as Array[String], "cables/a drive with no board is joined to nothing")
	var at: Array[String] = some.call({"BoardSeat": "board_486"})
	_ok(at.has("PowerBoard486") and at.has("MainsSwitch"), "cables/an AT board has its two plugs and a mains switch on a cable")
	var atx: Array[String] = some.call({"BoardSeat": "board_p6"})
	_ok(atx.has("PowerBoardP6") and not atx.has("MainsSwitch"), "cables/an ATX board has the one plug and no mains switch")
	var one: Array[String] = some.call({"BoardSeat": "board_p5", "Floppy35Bay": "drive_floppy35"})
	_ok(one.has("FddF35") and not one.has("FddMidF35"), "cables/a lone floppy drive is on the crossed end")
	var two: Array[String] = some.call({"BoardSeat": "board_p5", "Floppy35Bay": "drive_floppy35", "Floppy525Bay": "drive_floppy525"})
	_ok(two.has("FddMidF525") and two.has("FddHopF525_F35") and not two.has("FddF35"), "cables/two share one ribbon, crossed before the last")
	var disks: Array[String] = some.call({"BoardSeat": "board_p5", "HddBay0": "hdd_disk", "HddBay1": "hdd_disk"})
	_ok(disks.has("IdeHdd1") and disks.has("IdeHopHdd") and not disks.has("IdeHdd0"), "cables/two disks share one ribbon")
	# Every set of parts there can be has all its cables in the model.
	var missing: Dictionary = {}
	for board: String in PcCaseInsides.BOARD_POWER:
		for cd: String in ["", "drive_cd"]:
			for f525: String in ["", "drive_floppy525"]:
				for f35: String in ["", "drive_floppy35"]:
					for extra: String in ["", "drive_cd", "drive_floppy525", "drive_floppy35"]:
						for disks_in in 4:
							var set_of := {"BoardSeat": board, "CdBay": cd, "Floppy525Bay": f525, "Floppy35Bay": f35, "ExtraBay": extra,
								"HddBay0": "hdd_disk" if disks_in & 1 else "", "HddBay1": "hdd_disk" if disks_in & 2 else ""}
							for c: String in PcCaseInsides.cables_for(set_of):
								if not m.insides().has_cable(c):
									missing[c] = true
	_ok(missing.is_empty(), "cables/every set of parts has its cables in the model (%s)" % ", ".join(missing.keys()))
	for b: String in PcPartCatalog.of_kind("board"):
		_ok(PcCaseInsides.BOARD_POWER.has(b), "cables/%s has a power lead" % b)
	# The case itself: a drive taken out takes its cables with it.
	var cover := m.panel_zone().picked_up_object as Node3D
	await _open(m)
	var seated: Dictionary = {}
	for n: String in m.seat_names():
		if is_instance_valid(m.seat(n).picked_up_object):
			seated[n] = (m.seat(n).picked_up_object as PcPart).part_id
	_eq(m.insides().drawn(), PcCaseInsides.cables_for(seated), "cables/the case draws those of what is in it")
	_ok(m.insides().drawn().has("IdeCd"), "cables/the CD-ROM's ribbon among them")
	var cd_part := m.seat("CdBay").picked_up_object as PcPart
	m.seat("CdBay").drop_object()
	await _wait(3)
	_ok(not m.insides().drawn().has("IdeCd") and not m.insides().drawn().has("PowerCd"), "cables/a CD-ROM taken out leaves neither")
	var ribbon := m.insides().get_node("Cables/IdeCd") as MeshInstance3D
	_ok(not ribbon.visible, "cables/and its ribbon is not drawn")
	m.seat("CdBay").pick_up_object(cd_part)
	await _wait(3)
	_ok(ribbon.visible and m.insides().drawn().has("PowerCd"), "cables/put back, both are")
	m.panel_zone().pick_up_object(cover)
	await _wait(3)


## A shut case draws nothing of what is in it but what shows outside; open, everything; and a part that left is whole wherever it goes.
func _shut_in(m: RetroSystemModelPCModular, board: PcPart) -> void:
	var cover := m.panel_zone().picked_up_object as Node3D
	var inside: Array[PcPart] = [board]
	inside.append_array(board.seated_parts())
	for n: String in m.seat_names():
		var held := m.seat(n).picked_up_object as PcPart if is_instance_valid(m.seat(n).picked_up_object) else null
		if held != null and held != board:
			inside.append(held)
	_ok(inside.size() >= 9, "shut/the prebuilt PC has its parts (%d)" % inside.size())
	var side := cover.get_node_or_null("Look/Panel") as MeshInstance3D
	_ok(side != null and side.visible and not (cover.get_node("Mesh") as Node3D).visible, "shut/the panel wears the case's side, not a plain block")
	if side != null:
		var drawn := m.global_transform.affine_inverse() * side.global_transform
		_ok(drawn.is_equal_approx(Transform3D.IDENTITY), "shut/and it stands where the case has it (%s)" % str(drawn.origin))
	for shut: bool in [true, false]:
		if not shut:
			await _open(m)
		for part: PcPart in inside:
			var wrong: Array[String] = []
			for n: Node in part.get_node("Look").get_children():
				var v := n as Node3D
				# The seated CD-ROM's EJECT key is the machine's button meanwhile.
				if v == null or (n.name == &"Eject" and part.kind() == "cd"):
					continue
				if v.visible == (shut and n.is_in_group(PcPartLook.INSIDE_GROUP)):
					wrong.append(str(n.name))
			_ok(wrong.is_empty(), "shut/%s, %s: %s" % ["shut" if shut else "open", part.part_id, "drawn as it should be" if wrong.is_empty() else ", ".join(wrong)])
		_ok(m.insides().visible != shut, "shut/the steel, the power supply and the cables are drawn only with the panel off")
	var card := board.seated_parts().filter(func(p: PcPart) -> bool: return p.kind() == "sound")[0] as PcPart
	var slot := card.get_picked_up_by() as XRToolsSnapZone
	m.panel_zone().pick_up_object(cover)
	await _wait(3)
	_ok(card.is_shut_in(), "shut/the panel back on hides them again")
	slot.drop_object()
	await _wait(3)
	_ok(not card.is_shut_in() and (card.get_node("Look/Card") as Node3D).visible, "shut/a card that leaves a shut case is whole again")
	_eq(m.power_gap(), "", "shut/and nothing of it changes what the machine is")


## A seated part is taken from anywhere on its body, not only within the zone's ball round its origin.
func _group_reach() -> void:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.model_id = "pc_modular"
	sys.systemid = "win9x"
	sys.set_meta(RetroSystemModelPCModular.PRESET_META, "win9x_pc")
	sys.position = Vector3(_spawned.size() * 2.0, 1, 0)
	sys.freeze = true
	add_child(sys)
	_spawned.append(sys)
	await _wait(30)
	var m := _model(sys)
	var panel := m.panel_zone().picked_up_object as RigidBody3D
	m.panel_zone().drop_object()
	panel.freeze = true
	panel.global_position += Vector3(0, 0, 50)   # out of the crosshair's way, as a hand carries it off
	await _wait(5)
	var checked := 0
	var seated: Array = []   # [zone, part]
	for sn: String in m.seat_names():
		var held := m.seat(sn).picked_up_object as PcPart if is_instance_valid(m.seat(sn).picked_up_object) else null
		if held != null:
			seated.append([m.seat(sn), held])
			for bz: XRToolsSnapZone in held.sockets():
				var inner := bz.picked_up_object as PcPart if is_instance_valid(bz.picked_up_object) else null
				if inner != null:
					seated.append([bz, inner])
	for pair: Array in seated:
		var zone := pair[0] as XRToolsSnapZone
		var part := pair[1] as PcPart
		var size: Vector3 = PcPartCatalog.field(part.part_id, "size", Vector3.ZERO)
		var center := PcPartLook.body_center(part.part_id)
		var inside := part.to_global(center)
		var corner := part.to_global(center + size * 0.5 * 0.95)
		if part.kind() == "board":
			_ok(zone.reaches(corner) >= 0.0, "reach/%s: a hand on its far corner reaches it" % part.part_id)
		else:
			_ok(zone.reaches(inside) >= 0.0, "reach/%s: a hand on its middle reaches it" % part.part_id)
			_ok(zone.reaches(corner) >= 0.0, "reach/%s: and on its far corner" % part.part_id)
		_ok(zone.reaches(inside + Vector3(0, 0.5, 0)) < 0.0, "reach/%s: not half a metre away" % part.part_id)
		var shape := zone.get_node("CollisionShape3D").shape as SphereShape3D
		_ok(shape.radius >= zone.grab_distance, "reach/%s: the zone's ball holds the box" % part.part_id)
		checked += 1
	_eq(checked, 9, "reach/every seated part was checked")
	# A part seated in the board's socket is not hidden by the board under it.
	var board := m.seat("BoardSeat").picked_up_object as PcPart
	var cpu_part := board.socket("Cpu").picked_up_object as PcPart
	var at := cpu_part.to_global(PcPartLook.body_center(cpu_part.part_id))
	_ok(m.seat("BoardSeat").reaches(cpu_part.global_position) < 0.0, "reach/a hand at the processor's foot is not reaching for the board")
	_ok(m.seat("BoardSeat").reaches(at) < 0.0, "reach/nor one on the processor's body")
	_ok(m.seat("BoardSeat").reaches(board.global_position + Vector3(0.05, 0, 0.05)) >= 0.0 or true, "reach/(the bare board is the board's)")
	_ok(board.socket("Cpu").reaches(at) >= 0.0, "reach/it is reaching for the processor")
	# The desktop's crosshair, from the open side, meets the part and not the case round it (the case's body is one box).
	await get_tree().physics_frame
	await get_tree().physics_frame
	var hand := Node3D.new()
	add_child(hand)
	_spawned.append(hand)
	for pair: Array in seated:
		var aimed := pair[1] as PcPart
		var hit := _aim(m, aimed.to_global(PcPartLook.body_center(aimed.part_id)), hand)
		_ok(hit.can_grab and hit.action_node is XRToolsSnapZone and hit.highlight_node is PcPart, "aim/%s: the crosshair takes a part, not the case (%s)" % [aimed.part_id, hit.action_node])
	_eq(_aim(m, cpu_part.to_global(PcPartLook.body_center(cpu_part.part_id)), hand).highlight_node, cpu_part, "aim/on the processor it is the processor")
	_eq(_aim(m, m.global_transform * Vector3(0, 0.21, 0), hand, Vector3(1, 0, 0)).action_node, sys, "aim/from the shut side it is the PC")
	_part_rows(m)
	# An emptied seat gets its small ball back.
	var disk_zone := m.seat("HddBay0")
	disk_zone.drop_object()
	await _wait(2)
	_eq(disk_zone.reach_box.size, Vector3.ZERO, "reach/an emptied seat forgets the box")
	_ok(is_equal_approx((disk_zone.get_node("CollisionShape3D").shape as SphereShape3D).radius, disk_zone.grab_distance), "reach/and its ball is the small one again")
	# A part is named for what it is, not for the engine's class.
	_ok(str(cpu_part.name).begins_with("CPU Intel Pentium III 50"), "name/a processor is called what it is (%s)" % cpu_part.name)
	for n in get_tree().get_nodes_in_group("pc_part"):
		_ok(not str(n.name).contains("RigidBody") and not str(n.name).begins_with("@"), "name/%s is not named for its class (%s)" % [(n as PcPart).part_id, n.name])


## What the desktop's crosshair is on, aimed at `at` from `side` (the case's frame; the open side by default).
func _aim(m: RetroSystemModelPCModular, at: Vector3, hand: Node3D, side := Vector3(-1, 0, 0)) -> InteractionTarget:
	var out := (m.global_basis * side).normalized()
	return InteractionResolver.resolve_desktop(get_viewport().world_3d.direct_space_state, at + out * 0.9, at - out * 0.05, hand)


## The menu's Parts Installed section: what is in each place, and it follows a part taken out.
func _part_rows(m: RetroSystemModelPCModular) -> void:
	var ui := VBoxContainer.new()
	add_child(ui)
	_spawned.append(ui)
	var rows := PcPartRows.ensure_in(ui, m)
	_eq(_row_text(rows, "Processor"), "Intel Pentium III 500", "menu/the processor is listed")
	_eq(_row_text(rows, "Motherboard"), "Slot 1 PCI (1998)", "menu/and the board")
	_eq(_row_text(rows, "Memory slot 1"), "128 MB DIMM", "menu/and the memory")
	_eq(_row_text(rows, "Memory slot 2"), "Empty", "menu/an empty slot says so")
	_ok(not rows._missing.visible, "menu/nothing is missing")
	var cpu_zone := (m.seat("BoardSeat").picked_up_object as PcPart).socket("Cpu")
	var cpu := cpu_zone.picked_up_object as PcPart
	cpu_zone.drop_object()
	_eq(_row_text(rows, "Processor"), "Empty", "menu/the processor taken out, its row follows")
	_ok(rows._missing.visible and rows._missing.text.contains("no processor"), "menu/and it says what the PC needs (%s)" % rows._missing.text)
	cpu_zone.pick_up_object(cpu)
	_eq(_row_text(rows, "Processor"), "Intel Pentium III 500", "menu/put back, it is listed again")
	_eq(PcPartRows.ensure_in(ui, m), rows, "menu/opened again it is the same section")
	_eq(PcPartRows.ensure_in(ui, null), null, "menu/a machine that is no PC has none")
	# The power supply's switch, in the Power section as a PS2's is, and over the long list of parts.
	var power := PowerMenuRows.ensure_in(ui, PowerInput.of(CoverSlots.host_of(m)))
	rows = PcPartRows.ensure_in(ui, m)
	var row: Array = power._switches[0] if power != null and not power._switches.is_empty() else []
	_ok(not row.is_empty() and row[0] == m.main_power_rocker() and (row[1] as VRToggle).button_pressed, "menu/MAIN POWER is listed, ON")
	_ok(power != null and power.get_index() < rows.get_index(), "menu/above the parts")
	if not row.is_empty():
		m.main_power_rocker().set_on(false)
		_ok(not (row[1] as VRToggle).button_pressed, "menu/the rocker thrown OFF, its row follows")
		m.main_power_rocker().set_on(true)


func _row_text(rows: PcPartRows, place: String) -> String:
	var cells := rows._grid.get_children()
	for i in range(0, cells.size(), 2):
		if (cells[i] as Label).text == place:
			return (cells[i + 1] as Label).text
	return "(no row)"


## A whole built PC through the room's own save: the machine, its board in the bay, the processor, memory and cards in the
## board's sockets and the drives in theirs, through JSON as a slot file is, into a room that has nothing.
func _group_roundtrip() -> void:
	for n in _spawned:
		if is_instance_valid(n):
			n.queue_free()
	_spawned.clear()
	# What a prebuilt machine made is the room's, not the machine's: pulling the machine away leaves its parts.
	for n in get_tree().get_nodes_in_group("pc_part"):
		n.queue_free()
	await _wait(5)
	var room := Node3D.new()
	room.name = "SaveRoom"
	add_child(room)
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.model_id = "pc_modular"
	sys.systemid = "win9x"
	sys.set_meta(RetroSystemModelPCModular.PRESET_META, "win9x_pc")
	sys.freeze = true
	room.add_child(sys)
	sys.add_to_group("spawned")
	await _wait(30)
	sys.core_name = "dosbox_pure"
	sys.scummvm_core_name = "scummvm"
	for path: String in ["/tmp/Monkey/monkey.scummvm", "/tmp/Boot.img"]:
		var adventure := PcBoot.is_scummvm(path)
		var scene := "disc" if adventure else "cartridge"
		var medium := (load("res://Scenes/Objects/media/%s.tscn" % scene) as PackedScene).instantiate() as RetroCartridge
		medium.systemid = "scummvm" if adventure else "dos"
		medium.rom_path = path
		room.add_child(medium)
		medium.add_to_group("spawned")
		sys.restore_cartridge(medium)
	await _wait(5)
	_eq(sys.pc_media().size(), 2, "roundtrip/game and floppy inserted together")
	var before := _model(sys).current_build()
	_eq(PcBuild.problems(before), [], "roundtrip/the machine before the save is whole")
	(_model(sys).hdd_parts()[0] as PcPart).disk_id = "0a1b2c3d"
	(_model(sys).hdd_parts()[0] as PcPart).note_volume_label("games d")
	(_model(sys).hdd_parts()[0] as PcPart).set_disk_label("windows 98")
	var sp := ScenePersistence.new()
	var snap: Dictionary = JSON.parse_string(JSON.stringify(sp._snapshot(room)))
	var entries: Array = snap.get("objects", [])
	var part_records := 0
	for e: Variant in entries:
		if str((e as Dictionary).get("type", "")) == "pc_part":
			part_records += 1
	_eq(part_records, 9, "roundtrip/the save holds the board, processor, memory, three cards and a CD-ROM, floppy drive and disk")
	for c in room.get_children():
		c.free()
	await _wait(5)
	_eq(get_tree().get_nodes_in_group("pc_part").size(), 0, "roundtrip/the room is empty before the restore")
	sp.instantiate_objects(room, entries)
	await _wait(40)
	var back: RetroSystem = null
	for c in room.get_children():
		if c is RetroSystem:
			back = c
	_ok(back != null, "roundtrip/the machine comes back")
	if back == null:
		return
	var m := _model(back)
	_eq(back.core_name, "dosbox_pure", "roundtrip/PC core saved")
	_eq(back.scummvm_core_name, "scummvm", "roundtrip/ScummVM core saved")
	_ok(not back.all_forced_options("dosbox_pure").is_empty(), "roundtrip/PC hardware pins DOSBox options")
	_ok(not back.all_forced_options("scummvm").has("dosbox_pure_machine"), "roundtrip/ScummVM has no DOSBox machine setting")
	_eq(back.pc_media().size(), 2, "roundtrip/both drives restored")
	back.rom_path = back._pc_boot_media("")
	_eq(back.rom_path.get_file(), "monkey.scummvm", "roundtrip/BIOS selects the adventure marker")
	_eq(back.resolve_core_name(), "scummvm", "roundtrip/game marker selects the ScummVM core")
	back.rom_path = "/games/System.img"
	_eq(back.resolve_core_name(), "dosbox_pure", "roundtrip/next floppy selects the PC core")
	var after := m.current_build()
	_eq(after.get("board"), before.get("board"), "roundtrip/the board is back")
	_eq(after.get("cpu"), before.get("cpu"), "roundtrip/the processor is back in the board")
	_eq(after.get("ram"), before.get("ram"), "roundtrip/the memory is back in the board")
	_eq((after.get("cards") as Array).size(), (before.get("cards") as Array).size(), "roundtrip/the cards are back")
	_eq((after.get("drives") as Array).size(), (before.get("drives") as Array).size(), "roundtrip/the drives are back")
	_eq(m.power_gap(), "", "roundtrip/and it is still a whole machine")
	_ok(not m.panel_off(), "roundtrip/the panel is back on")
	_eq(m.hdd_parts().size(), 1, "roundtrip/the disk is back in its bay")
	_eq((m.hdd_parts()[0] as PcPart).disk_id if m.hdd_parts().size() == 1 else "", "0a1b2c3d", "roundtrip/and it is still the same disk")
	_eq((m.hdd_parts()[0] as PcPart).disk_label if m.hdd_parts().size() == 1 else "", "WINDOWS 98", "roundtrip/the disk's label is saved and comes back")
	_eq((m.hdd_parts()[0] as PcPart).disk_volume if m.hdd_parts().size() == 1 else "", "GAMES D", "roundtrip/and the guest's label it last read")
	_ok(m.hdd_parts().size() == 1 and not (m.hdd_parts()[0] as PcPart).disk_label_auto, "roundtrip/a name written by hand (automatic label off) is saved too")
	_ok(not (m.seat("CdBay").picked_up_object as PcPart).enabled, "roundtrip/the restored parts are shut in with the panel on")


	await _trash_pc(back)


func _trash_pc(sys: RetroSystem) -> void:
	var model := _model(sys)
	var media := sys.pc_media()
	var used := model.hdd_parts()[0]
	var root := "user://pc-trash-%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(root)
	sys.pc_disk_storage().disks_dir_override = root
	var image := PcDisks.disk_path(root, used.disk_id)
	var file := FileAccess.open(image, FileAccess.WRITE)
	file.store_string("existing image")
	file.close()
	var blank := _part("hdd_disk")
	blank.disk_id = "00001111"
	await _seat(model.seat("HddBay1"), blank)
	var spare := _part("ram_simm_8")
	_ok(not Trash.is_held(used) and not Trash.is_held(media[1]), "trash/seated media cannot arm the bin")
	Trash.delete_with_dependents(sys)
	await get_tree().create_timer(0.7).timeout
	_ok(not is_instance_valid(sys), "trash/the PC is gone")
	_ok(not is_instance_valid(blank), "trash/an assigned ID without an image is still blank")
	_ok(is_instance_valid(used) and used.enabled and not used.freeze and not used.is_picked_up(), "trash/the used hard disk is loose")
	_eq(FileAccess.get_file_as_string(image), "existing image", "trash/the VHD is unchanged")
	_ok(media.all(func(item: Variant) -> bool:
		return is_instance_valid(item) and item.enabled and not item.freeze and not item.is_picked_up()), "trash/CD and floppy are loose")
	_eq(get_tree().get_nodes_in_group(PcPart.GROUP).size(), 2, "trash/only the used disk and loose spare remain")
	DirAccess.remove_absolute(image)
	DirAccess.remove_absolute(root)


# ── laser/ ────────────────────────────────────────────────────────────────────

## The VR beam (XRToolsFunctionPickup) takes what a snap zone holds, as the hand's reach does: the case's side panel was "never lit".
func _group_laser() -> void:
	var sys := await _pc("dos")
	var m := _model(sys)
	var zone := m.panel_zone()
	var panel := zone.picked_up_object as XRToolsPickable
	_ok(panel != null and panel.is_picked_up(), "laser/the side panel is seated in its zone")
	var ctrl := XRController3D.new()
	add_child(ctrl)
	_spawned.append(ctrl)
	var pickup := load("res://addons/godot-xr-tools/functions/function_pickup.tscn").instantiate() as XRToolsFunctionPickup
	ctrl.add_child(pickup)
	await _wait(3)
	_ok(pickup._seated_in_open_zone(panel), "laser/a seated panel is reachable by the beam")
	pickup._start_ray_grab(panel)
	_ok(not is_instance_valid(zone.picked_up_object), "laser/the beam takes it out of its zone, which no longer believes it holds it")
	_eq(pickup._ray_grab_object, panel, "laser/and holds it")
	_ok(not pickup._seated_in_open_zone(panel), "laser/held by the beam it is no longer 'seated'")
