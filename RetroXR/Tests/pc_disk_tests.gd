## pc_disk_tests — a modular PC's hard disk files (PcDisks, PcDiskStorage): moved into dosbox_pure's folder for a run, home
## after it, the install's image adopted by the blank disk, and nothing ever copied over, overwritten or deleted.
##
## The folders are scratch ones under user://; the player's data root and libretro root are never touched (the storage takes
## its disks folder through `disks_dir_override`). A "disk" here is a file of known bytes: what the core writes inside a VHD
## is not this layer's business, so the checks are that the SAME BYTES arrive where they should and that every other file
## in the core's folder is exactly as it was.
##
##   "$godot" --headless --path RetroXR res://Tests/pc_disk_tests.tscn
extends "res://Tests/test_suite.gd"

const EXPECTED_CASES := 195
const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const PART_SCENE := preload("res://Scenes/Objects/pc/pc_part.tscn")
const SCRATCH := "user://pc_disk_tests"

var _spawned: Array[Node] = []


func _ready() -> void:
	suite_tag = "pcdisk"
	get_tree().create_timer(60.0).timeout.connect(func() -> void:
		push_error("[pcdisk] TIMEOUT")
		get_tree().quit(1))
	_clean(SCRATCH)
	_group_ids()
	_group_run()
	_group_adopt()
	_group_crash()
	_group_link()
	_group_volume()
	await _group_images()
	_group_move()
	_group_legacy()
	await _group_storage()
	_clean(SCRATCH)
	for n in _spawned:
		if is_instance_valid(n):
			n.queue_free()
	if EXPECTED_CASES > 0:
		_eq(_case_count(), EXPECTED_CASES, "suite/every case ran")
	_finish()


# ── helpers ───────────────────────────────────────────────────────────────────

func _dirs(tag: String) -> Dictionary:
	var base := SCRATCH.path_join(tag)
	var sys_dir := ProjectSettings.globalize_path(base.path_join("system/dosbox_pure"))
	var disks := ProjectSettings.globalize_path(base.path_join("pc_disks"))
	DirAccess.make_dir_recursive_absolute(sys_dir)
	DirAccess.make_dir_recursive_absolute(disks)
	return {"sys": sys_dir, "disks": disks, "root": ProjectSettings.globalize_path(base)}


func _put(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)


func _read(path: String) -> String:
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else "<missing>"


func _clean(path: String) -> void:
	var abs := ProjectSettings.globalize_path(path) if path.begins_with("user://") else path
	if not DirAccess.dir_exists_absolute(abs):
		return
	for d in DirAccess.get_directories_at(abs):
		_clean(abs.path_join(d))
	for f in DirAccess.get_files_at(abs):
		DirAccess.remove_absolute(abs.path_join(f))
	DirAccess.remove_absolute(abs)


# ── volume/ ───────────────────────────────────────────────────────────────────

## Put `bytes` at virtual byte `at` of the VHD at `path`, where a guest would (through the table), and say whether it landed.
func _poke(path: String, at: int, bytes: PackedByteArray) -> bool:
	var where := PcVolumeLabel.file_offset(path, at)
	if where < 0:
		return false
	var f := FileAccess.open(path, FileAccess.READ_WRITE)
	f.seek(where)
	f.store_buffer(bytes)
	f.close()
	return true


## A directory entry for a volume label, as DOS writes it.
func _label_entry(text: String, attr: int = 0x08, first: int = -1) -> PackedByteArray:
	var e := PackedByteArray()
	e.resize(32)
	var padded := text.rpad(11, " ")
	for i in 11:
		e[i] = padded.unicode_at(i)
	e[11] = attr
	if first >= 0:
		e[0] = first
	return e


## Where the root directory of a 16 MB blank disk is, in virtual bytes.
func _root_at() -> int:
	var total := PcBlankDisk.total_sectors(16)
	var fat_sectors := int(PcBlankDisk.fat_layout(total - PcBlankDisk.PARTITION_START)["fat_sectors"])
	return (PcBlankDisk.PARTITION_START + 1 + 2 * fat_sectors) * 512


func _group_volume() -> void:
	var d := _dirs("volume")
	var path := (d["disks"] as String).path_join("labelled.vhd")
	_ok(PcBlankDisk.create(path, 16), "volume/a blank disk is made")
	var root_at := _root_at()
	_eq(PcVolumeLabel.read(path), "", "volume/a freshly formatted disk has no label (NO NAME is not one)")
	# A guest renames the volume: `LABEL`, or the drive's Properties, writes a root directory entry.
	_ok(_poke(path, root_at, _label_entry("WIN98 DATA")), "volume/the fixture writes into the allocated block")
	_eq(PcVolumeLabel.read(path), "WIN98 DATA", "volume/the root directory's volume entry is the label")
	# A deleted entry and a long-name piece are not labels; the live one after them is.
	_poke(path, root_at, _label_entry("GONE", 0x08, 0xE5))
	_eq(PcVolumeLabel.read(path), "", "volume/a deleted volume entry is no label")
	_poke(path, root_at, _label_entry("LONG NAME", 0x0F))
	_poke(path, root_at + 32, _label_entry("GAMES"))
	_eq(PcVolumeLabel.read(path), "GAMES", "volume/a long-name piece is skipped and the next volume entry read")
	_poke(path, root_at + 32, _label_entry("SUBDIR", 0x18))
	_eq(PcVolumeLabel.read(path), "", "volume/a directory is not a volume label")
	# With no directory entry the boot sector's copy is read.
	_poke(path, PcBlankDisk.PARTITION_START * 512 + 43, "OLD LABEL".rpad(11, " ").to_ascii_buffer())
	_eq(PcVolumeLabel.read(path), "OLD LABEL", "volume/with no directory entry the boot sector's label is read")
	_poke(path, root_at, _label_entry("NEWER"))
	_eq(PcVolumeLabel.read(path), "NEWER", "volume/and the directory entry wins over it")
	# Not a VHD, or not there.
	var junk := (d["disks"] as String).path_join("junk.vhd")
	_put(junk, "this is not a virtual disk at all, only text " + "x".repeat(900))
	_eq(PcVolumeLabel.read(junk), "", "volume/a file that is no VHD has no label")
	_eq(PcVolumeLabel.read((d["disks"] as String).path_join("absent.vhd")), "", "volume/a missing file has no label")
	# The part: with the automatic label on (the default) the sticker follows the guest; a name written by hand switches it off and stays.
	var part := PART_SCENE.instantiate() as PcPart
	part.part_id = "hdd_disk"
	part.disks_dir_override = d["disks"] as String
	add_child(part)
	_spawned.append(part)
	_ok(part.disk_label_auto, "volume/the automatic label is on by default")
	_ok(part.note_volume_label("games"), "volume/a label the part has not seen goes on the sticker")
	_eq(part.disk_title(), "GAMES", "volume/in the sticker's own spelling")
	_ok(not part.note_volume_label("GAMES"), "volume/the same label again changes nothing")
	_ok(part.note_volume_label("DATA 2"), "volume/a renamed volume goes on the sticker again")
	_ok(not part.note_volume_label(""), "volume/no label changes nothing")
	_eq(part.disk_title(), "DATA 2", "volume/the new name is on it")
	part.set_disk_label("my disk")
	_ok(not part.disk_label_auto, "volume/a name written by hand switches the automatic label off")
	_ok(not part.note_volume_label("GAMES"), "volume/and the guest's label no longer changes the sticker")
	_eq(part.disk_title(), "MY DISK", "volume/so a name typed by hand stays")
	_eq(part.disk_volume, "GAMES", "volume/the guest's label is still recorded")
	# The switch in the menu: On puts the guest's label back; Off keeps what is there.
	var rows: Array = part.options_choices()
	_eq(str((rows[rows.size() - 1] as Dictionary)["caption"]), "Label from the operating system", "volume/the disk's menu has the switch (last row)")
	_eq(int((rows[rows.size() - 1] as Dictionary)["selected"]), 1, "volume/showing Off")
	part.options_choose(part.options_choices().size() - 1, 0)
	_ok(part.disk_label_auto, "volume/On is on again")
	_eq(part.disk_title(), "GAMES", "volume/and the sticker takes the guest's label at once")
	part.options_choose(part.options_choices().size() - 1, 1)
	_ok(not part.disk_label_auto and part.disk_title() == "GAMES", "volume/Off keeps the sticker as it is")
	# A disk file home in the disks folder is read by the part itself (no need for a run's stop or the menu): the label follows on its own.
	_ok(part.options_choices().size() >= 1, "volume/still the rows")
	var other := PART_SCENE.instantiate() as PcPart
	other.part_id = "drive_cd"
	add_child(other)
	_spawned.append(other)
	_eq(other.options_choices(), [], "volume/another part has no switch")
	var synced := PART_SCENE.instantiate() as PcPart
	synced.part_id = "hdd_disk"
	synced.disk_id = "0a1b2c3d"
	synced.disks_dir_override = d["disks"] as String
	add_child(synced)
	_spawned.append(synced)
	var own := PcDisks.disk_path(d["disks"] as String, "0a1b2c3d")
	_ok(PcBlankDisk.create(own, 16) and _poke(own, root_at, _label_entry("WIN98 DATA")), "volume/a disk file the guest has named is in the disks folder")
	_ok(synced.sync_volume_label(), "volume/the part reads it by itself")
	_eq(synced.disk_title(), "WIN98 DATA", "volume/and the sticker shows it, with no stop and no menu")
	_ok(not synced.sync_volume_label(), "volume/a file nobody wrote since is not read again")
	_poke(own, root_at, _label_entry("RENAMED"))
	_ok(synced.sync_volume_label(true), "volume/a renamed volume is read when the file is written")
	_eq(synced.disk_title(), "RENAMED", "volume/and the sticker follows")
	synced.options_choose(synced.options_choices().size() - 1, 1)
	_poke(own, root_at, _label_entry("IGNORED"))
	_ok(not synced.sync_volume_label(true) and synced.disk_title() == "RENAMED", "volume/with the switch off the file is not read")


# ── images/ ───────────────────────────────────────────────────────────────────

func _group_images() -> void:
	var d := _dirs("images")
	var disks := d["disks"] as String
	for id: String in ["aaaaaaaa", "bbbbbbbb", "cccccccc"]:
		_ok(PcBlankDisk.create(PcDisks.disk_path(disks, id), 16), "images/image %s is made" % id)
	_put(disks.path_join("Windows 98 copy.vhd"), "not ours")
	_put(disks.path_join("notes.txt"), "no")
	_eq(PcDisks.unclaimed(disks, ["aaaaaaaa"]), PackedStringArray(["Windows 98 copy.vhd", "bbbbbbbb.vhd", "cccccccc.vhd"]),
		"images/the unclaimed ones: the id-named images no disk holds, and any other .vhd")
	var inv := PcDisks.inventory(disks, {"aaaaaaaa": ["WINDOWS 98"]})
	_eq(inv.size(), 4, "images/the inventory lists every .vhd, ours or not")
	var by_file: Dictionary = {}
	for e: Variant in inv:
		by_file[(e as Dictionary)["file"]] = e
	_eq((by_file["aaaaaaaa.vhd"] as Dictionary)["holders"], ["WINDOWS 98"], "images/an image names the disk holding it")
	_eq((by_file["bbbbbbbb.vhd"] as Dictionary)["holders"], [], "images/and an unheld one none")
	_eq((by_file["Windows 98 copy.vhd"] as Dictionary)["id"], "", "images/a file not named like ours has no id (it cannot be given to a disk)")
	_ok(int((by_file["aaaaaaaa.vhd"] as Dictionary)["bytes"]) > 0, "images/with its size")
	# Removal: one .vhd of the folder, nothing else.
	_ok(not PcDisks.remove_image(disks, "../escape.vhd"), "images/a path outside the folder is refused")
	_ok(not PcDisks.remove_image(disks, "notes.txt"), "images/a file that is no image is refused")
	_ok(FileAccess.file_exists(disks.path_join("notes.txt")), "images/and stays")
	_ok(PcDisks.remove_image(disks, "cccccccc.vhd") and not FileAccess.file_exists(disks.path_join("cccccccc.vhd")), "images/an image is removed")
	_ok(not PcDisks.remove_image(disks, "cccccccc.vhd"), "images/one that is not there says so")
	# A disk is given an image.
	var part := PART_SCENE.instantiate() as PcPart
	part.part_id = "hdd_disk"
	part.disk_id = "aaaaaaaa"
	part.disks_dir_override = disks
	add_child(part)
	_spawned.append(part)
	_ok(PcBlankDisk.create(PcDisks.disk_path(disks, "dddddddd"), 16), "images/another disk's image is there")
	var other := PART_SCENE.instantiate() as PcPart
	other.part_id = "hdd_disk"
	other.disk_id = "dddddddd"
	other.disks_dir_override = disks
	add_child(other)
	_spawned.append(other)
	_eq(part.unclaimed_images().size(), 2, "images/a disk is offered the images no disk of the room holds")
	_eq(str((part.unclaimed_images()[1] as Dictionary)["file"]), "bbbbbbbb.vhd", "images/an id-named one")
	_eq(str((part.unclaimed_images()[0] as Dictionary)["id"]), "", "images/and a file with a name of its own")
	var rows: Array = part.options_choices()
	_eq(str((rows[0] as Dictionary)["caption"]), "Disk image", "images/its menu has the image row first")
	_ok(not part.associate_image("aaaaaaaa.vhd"), "images/its own image is not 'associated'")
	_ok(not part.associate_image("dddddddd.vhd"), "images/an image another disk holds is refused")
	_ok(not part.associate_image("eeeeeeee.vhd"), "images/and one that is not there")
	part.options_choose(0, 2)
	_eq(part.disk_id, "bbbbbbbb", "images/picking it in the menu gives the disk that image")
	_ok(FileAccess.file_exists(PcDisks.disk_path(disks, "aaaaaaaa")), "images/the old image is kept")
	part._images_at = -100.0
	var offered: Array = part.unclaimed_images().map(func(e: Dictionary) -> String: return str(e["file"]))
	_ok(offered.has("aaaaaaaa.vhd"), "images/and is offered in its turn")
	# A file with a name of its own (a core's VHD, or one copied from elsewhere) is RENAMED to a new id, never copied.
	var foreign_bytes := FileAccess.get_file_as_bytes(disks.path_join("Windows 98 copy.vhd"))
	var idx := offered.find("Windows 98 copy.vhd")
	part.options_choose(0, idx + 1)
	_ok(PcDisks.is_valid_id(part.disk_id) and part.disk_id != "bbbbbbbb" and part.disk_id != "aaaaaaaa", "images/a file with a name of its own gets a new id (%s)" % part.disk_id)
	_ok(FileAccess.file_exists(PcDisks.disk_path(disks, part.disk_id)) and not FileAccess.file_exists(disks.path_join("Windows 98 copy.vhd")),
		"images/by a rename: the new name is there, the old one is not")
	_eq(FileAccess.get_file_as_bytes(PcDisks.disk_path(disks, part.disk_id)), foreign_bytes, "images/with the very same bytes")
	_eq(part.disk_title(), "WINDOWS 98 COP", "images/and the sticker (14 characters) shows its name while the system gives none")
	var held_name := PcDisks.disk_path(disks, "ffffffff")
	_put(disks.path_join("Other.vhd"), "x")
	_put(held_name, "taken")
	_eq(PcDisks.adopt_file(disks, "../Other.vhd"), "", "images/a path is refused")
	_eq(PcDisks.adopt_file(disks, "gone.vhd"), "", "images/and a file that is not there")
	_eq(PcDisks.adopt_file(disks, "ffffffff.vhd"), "ffffffff", "images/a file named like ours keeps its name")
	# The page.
	var dlg := PcDiskImagesDialog.create()
	dlg.disks_dir_override = disks
	add_child(dlg)
	await get_tree().process_frame
	var vhds := Array(DirAccess.get_files_at(disks)).filter(func(f: String) -> bool: return f.get_extension() == "vhd").size()
	_eq(dlg._list.get_child_count(), vhds, "images/the page has a row for each image (%d)" % dlg._list.get_child_count())
	var del := dlg._list.get_child(0).find_child("Delete", true, false) as Button
	var glyph := del.text
	dlg._on_delete("aaaaaaaa.vhd", del)
	_ok(del.text != glyph and FileAccess.file_exists(disks.path_join("aaaaaaaa.vhd")), "images/the first tap arms the can (a warning) and removes nothing")
	dlg._on_delete("aaaaaaaa.vhd", del)
	_ok(FileAccess.file_exists(disks.path_join("aaaaaaaa.vhd")), "images/a second tap in the same instant is the viewport's double click, not a decision")
	dlg._armed_at -= 400
	dlg._on_delete("aaaaaaaa.vhd", del)
	_ok(not FileAccess.file_exists(disks.path_join("aaaaaaaa.vhd")), "images/the second tap removes it")
	_eq(dlg._list.get_child_count(), vhds - 1, "images/and the page loses its row")
	dlg._on_delete("bbbbbbbb.vhd", dlg._list.get_child(1).find_child("Delete", true, false) as Button)
	dlg._armed = ""
	_ok(FileAccess.file_exists(disks.path_join("bbbbbbbb.vhd")), "images/a tap whose arming lapsed removes nothing")
	dlg.queue_free()
	# The disk's menu draws the image row as a combo and the label row as a switch (the object's page, not a row of buttons).
	var menu_rows: Array = part.options_choices()
	_eq(str((menu_rows[0] as Dictionary).get("kind", "")), "dropdown", "images/the image row is a combo list")
	_eq(str((menu_rows[menu_rows.size() - 1] as Dictionary).get("kind", "")), "toggle", "images/the label row is a switch")
	var ui := ObjectOptions2D.new()
	add_child(ui)
	var said: Array = []
	ui.choice_made.connect(func(row: int, item: int) -> void: said.append([row, item]))
	ui.set_choices(menu_rows)
	var drops := ui.find_children("*", "VRDropdown", true, false)
	var switches := ui.find_children("*", "VRToggle", true, false)
	_eq(drops.size(), 1, "images/the page has one combo")
	_eq(switches.size(), 1, "images/and one switch")
	if drops.size() == 1:
		(drops[0] as VRDropdown).item_selected.emit(2)
		_eq(said, [[0, 2]], "images/picking a list entry says its row and item")
	if switches.size() == 1:
		var sw := switches[0] as VRToggle
		var was := sw.button_pressed
		said.clear()
		sw.toggled.emit(not was)
		_eq(said, [[menu_rows.size() - 1, 1 if was else 0]], "images/the switch says item 0 for On and 1 for Off")
	ui.free()


# ── move/ ─────────────────────────────────────────────────────────────────────

## A move across filesystems (a Quest: the data root on /sdcard, the core's folder internal) is a copy, a size check and a removal.
func _group_move() -> void:
	var d := _dirs("move")
	var a := (d["disks"] as String)
	var b := (d["sys"] as String)
	DirAccess.make_dir_recursive_absolute(a)
	DirAccess.make_dir_recursive_absolute(b)
	var big := PackedByteArray()
	big.resize(PcDisks.COPY_BLOCK * 2 + 12345)
	for i in range(0, big.size(), 4093):
		big[i] = (i / 4093) % 251
	var src := a.path_join("x.vhd")
	var f := FileAccess.open(src, FileAccess.WRITE)
	f.store_buffer(big)
	f.close()
	var to := b.path_join("y.vhd")
	_eq(PcDisks.move_file(src, to, true), OK, "move/a copy-only move succeeds")
	_eq(FileAccess.get_file_as_bytes(to), big, "move/with every byte, over three blocks")
	_ok(not FileAccess.file_exists(src), "move/and the original is gone")
	_ok(not FileAccess.file_exists(to + ".part"), "move/no partial file is left behind")
	_eq(PcDisks.move_file(src, b.path_join("z.vhd"), true), ERR_FILE_NOT_FOUND, "move/a missing source is an error, nothing is made")
	var other := a.path_join("w.vhd")
	_put(other, "w")
	_eq(PcDisks.move_file(other, to, true), ERR_ALREADY_EXISTS, "move/an existing target is never overwritten")
	_ok(FileAccess.file_exists(other) and FileAccess.get_file_as_bytes(to) == big, "move/and both files stay as they were")
	# A file somebody holds open: Windows will not rename it, and it is not copied either. Elsewhere an open file moves like any other.
	var windows := OS.get_name() == "Windows"
	for copy_only: bool in [false, true]:
		var busy := a.path_join("held%d.vhd" % int(copy_only))
		var busy_to := b.path_join("held%d.vhd" % int(copy_only))
		_put(busy, "held")
		var holder := FileAccess.open(busy, FileAccess.READ)
		_eq(PcDisks.move_file(busy, busy_to, copy_only), ERR_BUSY if windows else OK, "move/a file held open is not moved on Windows (copy %s)" % copy_only)
		_ok(FileAccess.file_exists(busy) == windows and FileAccess.file_exists(busy_to) != windows and not FileAccess.file_exists(busy_to + ".part"),
			"move/and is in one place only (copy %s)" % copy_only)
		holder.close()
	# The same move through the lifecycle: a disk staged and brought home by copy comes back whole.
	var ids := ["abcdef01"]
	_put(PcDisks.disk_path(a, "abcdef01"), "disk-bytes")
	PcDisks.copy_only_moves = true
	var manifest := PcDisks.stage(b, a, ids)
	_ok((manifest["staged"] as Array).size() == 1 and FileAccess.file_exists(b.path_join(PcDisks.stage_name("abcdef01"))) and not FileAccess.file_exists(PcDisks.disk_path(a, "abcdef01")),
		"move/staging a disk across filesystems puts it in the core's folder")
	var back := PcDisks.restore(b, a, manifest)
	PcDisks.copy_only_moves = false
	_eq(back["back"], ["abcdef01"], "move/and it comes home across them")
	_eq(FileAccess.get_file_as_bytes(PcDisks.disk_path(a, "abcdef01")).get_string_from_utf8(), "disk-bytes", "move/with its bytes")


# ── legacy/ ───────────────────────────────────────────────────────────────────

## A Quest keeps its disks in internal storage, beside the core's folder, so staging one is a rename; the images the old folder
## (<data root>/pc_disks) holds are moved in once.
func _group_legacy() -> void:
	PcDisks.android_override = true
	_ok(PcDisks.disks_root().begins_with(OS.get_user_data_dir()) and PcDisks.disks_root().ends_with("/pc_disks"), "legacy/on a Quest the disks are in internal storage (%s)" % PcDisks.disks_root())
	_eq(PcDisks.legacy_root(), DataPaths.media_root("pc_disks"), "legacy/and the old folder is the data root's")
	var roots := WebFileServer._roots()
	_ok(roots.has("pc_disks") and roots["pc_disks"] == PcDisks.disks_root(), "legacy/the web file manager shows the internal disks folder as a root of its own")
	PcDisks.android_override = false
	_ok(not WebFileServer._roots().has("pc_disks"), "legacy/anywhere else the disks are a folder of media and need no root")
	_eq(PcDisks.legacy_root(), "", "legacy/anywhere else there is no old folder")
	_eq(PcDisks.disks_root(), DataPaths.media_root("pc_disks"), "legacy/and the disks stay in the data root")
	var d := _dirs("legacy")
	var old := d["disks"] as String
	var inner := (d["root"] as String).path_join("internal")
	_put(old.path_join("aaaaaaaa.vhd"), "A")
	_put(old.path_join("Windows 98.vhd"), "W")
	_put(old.path_join("notes.txt"), "n")
	_put(old.path_join("taken.vhd"), "old")
	DirAccess.make_dir_recursive_absolute(inner)
	_put(inner.path_join("taken.vhd"), "new")
	var moved := PcDisks.migrate_legacy(old, inner, 0)
	moved.sort()
	_eq(moved, ["Windows 98.vhd", "aaaaaaaa.vhd"], "legacy/the images are moved, whatever their names")
	_ok(not FileAccess.file_exists(old.path_join("aaaaaaaa.vhd")) and FileAccess.get_file_as_string(inner.path_join("Windows 98.vhd")) == "W", "legacy/with their bytes, and gone from the old folder")
	_ok(FileAccess.file_exists(old.path_join("notes.txt")), "legacy/a file that is no image stays")
	_ok(FileAccess.get_file_as_string(inner.path_join("taken.vhd")) == "new" and FileAccess.file_exists(old.path_join("taken.vhd")), "legacy/a name taken in the new folder is never overwritten: the old file stays")
	_put(old.path_join("fresh.vhd"), "f")
	_eq(PcDisks.migrate_legacy(old, inner, 3600), [] as Array[String], "legacy/a file touched a moment ago (an upload) is left for later")
	_eq(PcDisks.migrate_legacy(old, old, 0), [] as Array[String], "legacy/the same folder twice is nothing")


# ── ids/ ──────────────────────────────────────────────────────────────────────

func _group_ids() -> void:
	var id := PcDisks.new_id()
	_ok(PcDisks.is_valid_id(id), "ids/a new id is eight hex digits (%s)" % id)
	_ok(not PcDisks.is_valid_id("ABCDEF12") and not PcDisks.is_valid_id("abc") and not PcDisks.is_valid_id("../../etc"),
		"ids/a capital, a short one and a path are not ids")
	var seen := {}
	for _i in 50:
		seen[PcDisks.new_id()] = true
	_ok(seen.size() > 45, "ids/fifty new ones are nearly all different (%d)" % seen.size())
	_eq(PcDisks.stage_name("0a1b2c3d"), "PC Hard Disk 0a1b2c3d.vhd", "ids/a staged disk's name in the core's list")
	_eq(PcDisks.id_of_stage_name("PC Hard Disk 0a1b2c3d.vhd"), "0a1b2c3d", "ids/and the id read back from it")
	_eq(PcDisks.id_of_stage_name("Windows 98 SE (Full Boot CD).vhd"), "", "ids/another name is no disk of ours")
	var d := _dirs("ids")
	_put((d["sys"] as String).path_join("a.VHD"), "x")
	_put((d["sys"] as String).path_join("b.img"), "x")
	_put((d["sys"] as String).path_join("c.txt"), "x")
	_put((d["sys"] as String).path_join("d.sav"), "x")
	_eq(Array(PcDisks.images_in(d["sys"])), ["a.VHD", "b.img"], "ids/only disk images are listed, whatever the case")


# ── run/ ──────────────────────────────────────────────────────────────────────

func _group_run() -> void:
	var d := _dirs("run")
	var sys_dir: String = d["sys"]
	var disks: String = d["disks"]
	var own := sys_dir.path_join("Windows 98 SE (Full Boot CD).vhd")
	_put(own, "the player's own install")
	_put(PcDisks.disk_path(disks, "0a1b2c3d"), "disk one bytes")
	var m := PcDisks.stage(sys_dir, disks, ["0a1b2c3d", "ffffffff"])
	_eq((m["staged"] as Array).size(), 1, "run/the disk with a file is mounted, the blank one is not")
	_eq(_read(sys_dir.path_join(PcDisks.stage_name("0a1b2c3d"))), "disk one bytes", "run/it arrives in the core's folder byte for byte")
	_ok(not FileAccess.file_exists(PcDisks.disk_path(disks, "0a1b2c3d")), "run/and is MOVED: nothing is left in the disks folder")
	_eq(_read(own), "the player's own install", "run/the player's own image is untouched")
	_ok((m["before"] as Array).has("Windows 98 SE (Full Boot CD).vhd"), "run/the manifest says what the folder held")
	_ok(FileAccess.file_exists(sys_dir.path_join(PcDisks.MANIFEST)), "run/a manifest is on disk for a crash")
	# While it ran the core wrote into the image: the bytes that come home are the changed ones.
	_put(sys_dir.path_join(PcDisks.stage_name("0a1b2c3d")), "disk one bytes, then Windows wrote")
	var r := PcDisks.restore(sys_dir, disks, m)
	_eq(r["back"], ["0a1b2c3d"], "run/the disk goes home")
	_eq(_read(PcDisks.disk_path(disks, "0a1b2c3d")), "disk one bytes, then Windows wrote", "run/with what was written")
	_ok(not FileAccess.file_exists(sys_dir.path_join(PcDisks.stage_name("0a1b2c3d"))), "run/and is gone from the core's folder")
	_eq(_read(own), "the player's own install", "run/the player's own image is still untouched")

	# Never overwrite: a file in the way on the way in is set aside, one on the way home keeps the disk where it is.
	var d2 := _dirs("run2")
	_put(PcDisks.disk_path(d2["disks"], "0a1b2c3d"), "ours")
	_put((d2["sys"] as String).path_join(PcDisks.stage_name("0a1b2c3d")), "somebody's file")
	var m2 := PcDisks.stage(d2["sys"], d2["disks"], ["0a1b2c3d"])
	_eq(_read((d2["sys"] as String).path_join(PcDisks.stage_name("0a1b2c3d"))), "ours", "run/a file in the way is not overwritten: the disk is mounted")
	_eq(_read((d2["sys"] as String).path_join("PC Hard Disk 0a1b2c3d (found).vhd")), "somebody's file", "run/and the file that was there is kept by name")
	_put(PcDisks.disk_path(d2["disks"], "0a1b2c3d"), "a new file at home")
	var r2 := PcDisks.restore(d2["sys"], d2["disks"], m2)
	_eq(r2["back"], [], "run/a disk is not brought home over a file that is there")
	_eq(_read(PcDisks.disk_path(d2["disks"], "0a1b2c3d")), "a new file at home", "run/the file at home is untouched")
	_eq(_read((d2["sys"] as String).path_join(PcDisks.stage_name("0a1b2c3d"))), "ours", "run/and the disk stays where it is, not lost")


# ── adopt/ ────────────────────────────────────────────────────────────────────

func _group_adopt() -> void:
	var d := _dirs("adopt")
	var sys_dir: String = d["sys"]
	var disks: String = d["disks"]
	var own := sys_dir.path_join("Old install.vhd")
	_put(own, "old")
	var m := PcDisks.stage(sys_dir, disks, ["0a1b2c3d"])
	_eq(PcDisks.made_during(sys_dir, m).size(), 0, "adopt/nothing is made before the core installs")
	# The core installs: a new image, named after the content.
	_put(sys_dir.path_join("Windows 98 SE (Full Boot CD).vhd"), "windows installed")
	var made := PcDisks.made_during(sys_dir, m)
	_eq(Array(made), ["Windows 98 SE (Full Boot CD).vhd"], "adopt/the image the core made is found, the older one is not")
	var moved := PcDisks.adopt(sys_dir, disks, ["0a1b2c3d"], made)
	_eq(moved.size(), 1, "adopt/the blank disk takes it")
	_eq(_read(PcDisks.disk_path(disks, "0a1b2c3d")), "windows installed", "adopt/byte for byte")
	_ok(not FileAccess.file_exists(sys_dir.path_join("Windows 98 SE (Full Boot CD).vhd")), "adopt/and it is MOVED")
	_eq(_read(own), "old", "adopt/an older image of the player's is never taken")
	# Two images, one blank disk: the first is taken, the other stays.
	var d2 := _dirs("adopt2")
	_put((d2["sys"] as String).path_join("A.vhd"), "a")
	_put((d2["sys"] as String).path_join("B.vhd"), "b")
	var moved2 := PcDisks.adopt(d2["sys"], d2["disks"], ["0a1b2c3d"], PackedStringArray(["A.vhd", "B.vhd"]))
	_eq(moved2.size(), 1, "adopt/one blank disk takes one image")
	_ok(FileAccess.file_exists((d2["sys"] as String).path_join("B.vhd")), "adopt/the other stays where the core put it")
	# A disk that already has its file takes nothing.
	_put(PcDisks.disk_path(d2["disks"], "11111111"), "keep")
	var moved3 := PcDisks.adopt(d2["sys"], d2["disks"], ["11111111"], PackedStringArray(["B.vhd"]))
	_eq(moved3.size(), 0, "adopt/a disk that has its file is never replaced")
	_eq(_read(PcDisks.disk_path(d2["disks"], "11111111")), "keep", "adopt/and keeps its bytes")


# ── crash/ ────────────────────────────────────────────────────────────────────

func _group_crash() -> void:
	var d := _dirs("crash")
	var sys_dir: String = d["sys"]
	var disks: String = d["disks"]
	_put(PcDisks.disk_path(disks, "0a1b2c3d"), "survives a crash")
	PcDisks.stage(sys_dir, disks, ["0a1b2c3d"])
	# The process dies here: no restore. The next start recovers from the manifest.
	var r := PcDisks.recover(sys_dir, disks)
	_eq((r.get("back", []) as Array), ["0a1b2c3d"], "crash/the next start puts the disk home")
	_eq(_read(PcDisks.disk_path(disks, "0a1b2c3d")), "survives a crash", "crash/with its bytes")
	_ok(not FileAccess.file_exists(sys_dir.path_join(PcDisks.MANIFEST)), "crash/and forgets the manifest")
	_eq(PcDisks.recover(sys_dir, disks), {}, "crash/with nothing to recover it does nothing")


# ── link/ ─────────────────────────────────────────────────────────────────────
## The link between the image an install makes and the disk it belongs to is written when the image APPEARS, not when the run
## ends: whatever kills the run afterwards still finds it.

func _group_link() -> void:
	var d := _dirs("link")
	var sys_dir: String = d["sys"]
	var disks: String = d["disks"]
	_put(sys_dir.path_join("Player's own.vhd"), "player's")
	var m := PcDisks.stage(sys_dir, disks, ["0a1b2c3d"])
	_eq(m.get("blank", []), ["0a1b2c3d"], "link/the manifest names the blank disk")
	_eq(PcDisks.note_made(sys_dir, m).size(), 0, "link/nothing is linked before the core makes an image")
	_put(sys_dir.path_join("Windows 98 SE (Full Boot CD).vhd"), "windows, half installed")
	var links := PcDisks.note_made(sys_dir, m)
	_eq(links, [{"id": "0a1b2c3d", "name": "Windows 98 SE (Full Boot CD).vhd"}], "link/the image is linked to the blank disk the moment it exists")
	_eq(PcDisks.read_manifest(sys_dir).get("made", []), links, "link/and the link is on disk, not only in memory")
	_ok(FileAccess.file_exists(sys_dir.path_join("Windows 98 SE (Full Boot CD).vhd")), "link/the image is not moved while the core holds it")
	_eq(PcDisks.note_made(sys_dir, m).size(), 0, "link/a second look links nothing again")
	_eq(_read(sys_dir.path_join("Player's own.vhd")), "player's", "link/the player's own image is never linked")
	# The process dies here. The next start finishes the adoption from the manifest on disk.
	var r := PcDisks.recover(sys_dir, disks)
	_eq(r.get("adopted", 0), 1, "link/after a crash the next start adopts it")
	_eq(_read(PcDisks.disk_path(disks, "0a1b2c3d")), "windows, half installed", "link/as that disk's file, byte for byte")
	_ok(not FileAccess.file_exists(sys_dir.path_join(PcDisks.MANIFEST)), "link/and forgets the manifest")
	# A run nobody watched (no link was written): recovering still adopts the image, by order.
	var d2 := _dirs("link2")
	PcDisks.stage(d2["sys"], d2["disks"], ["11223344"])
	_put((d2["sys"] as String).path_join("Install.vhd"), "unwatched")
	var r2 := PcDisks.recover(d2["sys"], d2["disks"])
	_eq(r2.get("adopted", 0), 1, "link/an install nobody watched is adopted by recover too")
	_eq(_read(PcDisks.disk_path(d2["disks"], "11223344")), "unwatched", "link/with its bytes")
	# A file the core still holds: it stays, the link survives for the next try.
	var d3 := _dirs("link3")
	var m3 := PcDisks.stage(d3["sys"], d3["disks"], ["55667788"])
	_put((d3["sys"] as String).path_join("Held.vhd"), "held")
	PcDisks.note_made(d3["sys"], m3)
	_put(PcDisks.disk_path(d3["disks"], "55667788"), "someone made this")
	var r3 := PcDisks.adopt_run(d3["sys"], d3["disks"], m3)
	_eq((r3["moved"] as Array).size(), 0, "link/a disk that already has its file never takes an image over it")
	_eq(_read(PcDisks.disk_path(d3["disks"], "55667788")), "someone made this", "link/and keeps its bytes")
	_ok(FileAccess.file_exists((d3["sys"] as String).path_join("Held.vhd")), "link/the image stays where the core put it")


# ── storage/ ──────────────────────────────────────────────────────────────────

func _machine(preset: String, systemid: String) -> RetroSystem:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.model_id = "pc_modular"
	sys.systemid = systemid
	sys.set_meta(RetroSystemModelPCModular.PRESET_META, preset)
	sys.position = Vector3(_spawned.size() * 2.0, 1, 0)
	sys.freeze = true
	add_child(sys)
	_spawned.append(sys)
	return sys


func _group_storage() -> void:
	var sys := _machine("dos_pc", "dos")
	await get_tree().create_timer(0.6).timeout
	await get_tree().process_frame
	var d := _dirs("storage")
	var root: String = d["root"]
	var st := sys.pc_disk_storage()
	_ok(st != null, "storage/every machine has one")
	st.disks_dir_override = d["disks"]
	var model := sys.get_model()
	_eq((model.call("hdd_parts") as Array).size(), 1, "storage/the machine has a disk in it")
	_eq(st.forced_options_for("dosbox_pure"), {"dosbox_pure_bootos_ramdisk": "false"}, "storage/with a disk the core is told to keep what Windows writes")
	_eq(st.forced_options_for("mame"), {}, "storage/another core is told nothing")
	_put((d["sys"] as String).path_join("Player's own.vhd"), "player's")
	st.stage_for_run(root, "dosbox_pure")
	var part := (model.call("hdd_parts") as Array)[0] as PcPart
	_ok(PcDisks.is_valid_id(part.disk_id), "storage/the disk gets an id the first time it is mounted (%s)" % part.disk_id)
	_ok(not st.is_holding_files(), "storage/a blank disk mounts nothing")
	_ok(not st.has_image(part.disk_id), "storage/an ID alone does not make a used disk")
	# The core installs a system, then the machine stops.
	_put((d["sys"] as String).path_join("Windows 98 SE (Full Boot CD).vhd"), "windows installed")
	st._on_watch()
	_ok(st.has_image(part.disk_id), "storage/keep a newly linked image before adoption")
	_eq(PcDisks.read_manifest(d["sys"]).get("made", []), [{"id": part.disk_id, "name": "Windows 98 SE (Full Boot CD).vhd"}], "storage/the running machine links the image as soon as it sees it")
	st.after_stop(root, "dosbox_pure")
	_eq(_read(PcDisks.disk_path(d["disks"], part.disk_id)), "windows installed", "storage/the install is the blank disk's file after the stop")
	_eq(_read((d["sys"] as String).path_join("Player's own.vhd")), "player's", "storage/the player's own image is untouched")
	# Second run: the disk is mounted, changes come home.
	st.stage_for_run(root, "dosbox_pure")
	_ok(st.is_holding_files(), "storage/the second run mounts the disk")
	_ok(st.has_image(part.disk_id), "storage/keep a mounted VHD")
	var restored := PcDiskStorage.new()
	restored.disks_dir_override = d["disks"]
	restored.core_root_override = root
	_ok(restored.has_image(part.disk_id), "storage/keep a VHD still staged after a restart")
	restored.free()
	_eq(_read((d["sys"] as String).path_join(PcDisks.stage_name(part.disk_id))), "windows installed", "storage/with the system on it")
	if ClassDB.class_exists("DiskReadMonitor"):
		st._poll_reads()
		_ok(PcSfx.of(model)._drives.has(&"hdd"), "storage/reading a mounted disk triggers a seek")
		_ok(not st._reads[&"hdd"].call("poll_reads"), "storage/idle disks have no more reads")
		var disc := root.path_join("game.cue")
		var track := root.path_join("game 01.bin")
		var floppy := root.path_join("disk.flp")
		_put(disc, 'FILE "game 01.bin" BINARY')
		_put(track, "disc data")
		_put(floppy, "floppy data")
		var slots := sys._pc_drives
		slots.stage_dir = root
		slots.change(PcDrives.CD, disc, null)
		slots.change(PcDrives.FLOPPY, floppy, null)
		_read(track)
		st._poll_reads()
		var voices := PcSfx.of(model)._drives
		_ok(voices.has(&"cd") and not voices.has(&"floppy"), "storage/reading a CUE track only starts the CD")
		_read(root.path_join(PcDrives.staged_name(floppy)))
		st._poll_reads()
		_ok(voices.has(&"floppy"), "storage/reading a staged floppy starts its own sound")
		slots.change(PcDrives.CD, "", null)
		_ok(not st._reads.has(&"cd") and st._reads.has(&"floppy"), "storage/eject retires only that drive")
		st.watch_medium(PcDrives.CD, root.path_join("game.scummvm"))
		_read(track)
		_ok(st._reads[&"cd"].call("poll_reads"), "storage/ScummVM reads its data folder")
		_ok(not st._reads[&"cd"].call("poll_reads"), "storage/a folder read is consumed once")
	else:
		_eq(st._reads, {}, "storage/no native disk monitor on this platform")
		_eq(st._read_timer, null, "storage/no polling without a monitor")
		for unit: String in [PcDrives.CD, PcDrives.FLOPPY]:
			st.watch_medium(unit, root.path_join("disk.img"))
			_ok(st._reads.is_empty(), "storage/%s stays inactive without a monitor" % unit)
			st.watch_medium(unit, "")
			_ok(st._reads.is_empty(), "storage/%s can still eject" % unit)
		_eq(st._read_timer, null, "storage/no timers for removable media either")
	_put((d["sys"] as String).path_join(PcDisks.stage_name(part.disk_id)), "windows installed + a save game")
	st.after_stop(root, "dosbox_pure")
	_eq(_read(PcDisks.disk_path(d["disks"], part.disk_id)), "windows installed + a save game", "storage/what the core wrote is home")
	_ok(not st.is_holding_files(), "storage/and the machine holds nothing")
	# The guest renamed the volume while it ran: the label is on the sticker once the disk is home.
	st.stage_for_run(root, "dosbox_pure")
	var staged := (d["sys"] as String).path_join(PcDisks.stage_name(part.disk_id))
	DirAccess.remove_absolute(staged)
	_ok(PcBlankDisk.create(staged, 16), "storage/the run leaves a real disk image")
	_ok(_poke(staged, _root_at(), _label_entry("WIN98 D")), "storage/and the guest wrote its label")
	st.after_stop(root, "dosbox_pure")
	_eq(part.disk_title(), "WIN98 D", "storage/the disk's own label is on its sticker once it is home")
	# Another core: inert.
	st.stage_for_run(root, "mame")
	_ok(not st.is_holding_files(), "storage/another core stages nothing")
	# The consolized machine has nothing to mount.
	var plain := _machine("dos", "dos")
	await get_tree().create_timer(0.6).timeout
	var pst := plain.pc_disk_storage()
	pst.disks_dir_override = d["disks"]
	_eq(pst.forced_options_for("dosbox_pure"), {}, "storage/a PC with no disk pins nothing")
	pst.stage_for_run(root, "dosbox_pure")
	_ok(not pst.is_holding_files(), "storage/and mounts nothing")
	# One PC with disks at a time.
	st.stage_for_run(root, "dosbox_pure")
	var second := _machine("dos_pc", "dos")
	await get_tree().create_timer(0.6).timeout
	_ok(second.pc_disk_storage().busy_elsewhere("dosbox_pure") != "", "storage/a second PC with a disk waits while the first holds the folder")
	_eq(pst.busy_elsewhere("dosbox_pure"), "", "storage/a PC with no disk never waits")
	var in_use := (d["sys"] as String).path_join(PcDisks.stage_name(part.disk_id))
	pst.stage_for_run(root, "dosbox_pure")
	_ok(FileAccess.file_exists(in_use) and not FileAccess.file_exists(PcDisks.disk_path(d["disks"], part.disk_id)),
		"storage/and its start leaves the running PC's disk where that one reads it")
	_ok(not PcDisks.read_manifest(d["sys"]).is_empty(), "storage/with its manifest")
	st.after_stop(root, "dosbox_pure")
	# The first PC installs onto a blank disk: nothing of ours is staged, but the image being written is that run's.
	var had_id := part.disk_id
	part.disk_id = "b1a4c001"
	st.stage_for_run(root, "dosbox_pure")
	var installing := (d["sys"] as String).path_join("Installing.vhd")
	_put(installing, "half an install")
	pst.stage_for_run(root, "dosbox_pure")
	_ok(FileAccess.file_exists(installing), "storage/a PC with no disk leaves the image another one's install is writing")
	_ok(second.pc_disk_storage().busy_elsewhere("dosbox_pure") != "", "storage/and a second PC with a disk waits for the install")
	st.after_stop(root, "dosbox_pure")
	_eq(_read(PcDisks.disk_path(d["disks"], "b1a4c001")), "half an install", "storage/which is its own disk's after the stop")
	part.disk_id = had_id
	_eq(second.pc_disk_storage().busy_elsewhere("dosbox_pure"), "", "storage/and may start once the first has put its disk away")
