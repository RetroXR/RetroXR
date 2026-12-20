## pc_blank_floppy_tests — the blank floppy a PC saves to (BlankFloppy): a FAT12 image with the geometry DOS formats a disk
## with, written without overwriting anything, offered on every PC card.
##
## The image is checked against the FAT12 rules, not against itself: the BIOS parameter block must add up (the sectors the
## FATs and the root directory take plus one boot sector leave a data area), the media byte must agree in the boot sector
## and at the head of both FATs, and the disk must be the size a floppy drive of that kind reads.
##
## No node, no core. Writes only into a scratch folder under user://.
##
##   "$godot" --headless --path RetroXR res://Tests/pc_blank_floppy_tests.tscn
extends "res://Tests/test_suite.gd"

const EXPECTED_CASES := 48


func _ready() -> void:
	suite_tag = "blankfloppy"
	get_tree().create_timer(30.0).timeout.connect(func() -> void:
		push_error("[blankfloppy] TIMEOUT")
		get_tree().quit(1))
	_group_image()
	_group_files()
	_group_menu()
	await _group_picture()
	_eq(_case_count(), EXPECTED_CASES, "suite/every case ran")
	_finish()


func _group_image() -> void:
	_eq(BlankFloppy.kinds().size(), 2, "image/two disk kinds")
	_eq(BlankFloppy.size_of("floppy35"), 1474560, "image/a 3.5 inch disk is 1,474,560 bytes")
	_eq(BlankFloppy.size_of("floppy525"), 1228800, "image/a 5.25 inch disk is 1,228,800 bytes")
	_ok(BlankFloppy.image("nope").is_empty(), "image/an unknown kind gives nothing")
	for kind: String in BlankFloppy.kinds():
		var img := BlankFloppy.image(kind)
		_eq(img.size(), BlankFloppy.size_of(kind), "image/%s has its disk's size" % kind)
		_eq(img.decode_u16(510), 0xAA55, "image/%s has the boot signature" % kind)
		_eq(img.decode_u16(11), 512, "image/%s has 512-byte sectors" % kind)
		var spc := img.decode_u8(13)
		var reserved := img.decode_u16(14)
		var fats := img.decode_u8(16)
		var root := img.decode_u16(17)
		var total := img.decode_u16(19)
		var media := img.decode_u8(21)
		var fat_sectors := img.decode_u16(22)
		_eq(total * 512, img.size(), "image/%s: total sectors match the file" % kind)
		var data_start := reserved + fats * fat_sectors + int(ceil(root * 32.0 / 512.0))
		var clusters := (total - data_start) / spc
		_ok(clusters < 4085, "image/%s is FAT12 (%d clusters)" % [kind, clusters])
		# The FAT must be big enough for every cluster at 12 bits each.
		_ok(fat_sectors * 512 >= int(ceil((clusters + 2) * 1.5)), "image/%s: the FAT holds every cluster" % kind)
		for copy in fats:
			var at := (reserved + copy * fat_sectors) * 512
			_eq([img.decode_u8(at), img.decode_u8(at + 1), img.decode_u8(at + 2)], [media, 0xFF, 0xFF],
				"image/%s: FAT %d opens with the media byte" % [kind, copy + 1])
		_eq(img.decode_u16(24) * img.decode_u16(26) * 80, total, "image/%s: 80 tracks of the stated geometry" % kind)
		var empty := true
		for i in range(data_start * 512, mini(img.size(), data_start * 512 + 4096)):
			if img[i] != 0:
				empty = false
				break
		_ok(empty, "image/%s: the root directory and data start empty" % kind)
	_eq(BlankFloppy.image("floppy35").decode_u8(21), 0xF0, "image/the 3.5 inch media byte is F0")
	_eq(BlankFloppy.image("floppy525").decode_u8(21), 0xF9, "image/the 5.25 inch media byte is F9")


func _group_files() -> void:
	var dir := "user://blank_floppy_tests"
	_wipe(dir)
	var a := BlankFloppy.create_in(dir, "floppy35")
	var b := BlankFloppy.create_in(dir, "floppy35")
	var c := BlankFloppy.create_in(dir, "floppy525")
	_ok(not a.is_empty() and FileAccess.file_exists(a), "files/a disk is written")
	_ok(a != b and FileAccess.file_exists(b), "files/a second disk is a new file, not the first overwritten")
	_ok(c.get_file() != a.get_file() and FileAccess.file_exists(c), "files/a 5.25 inch disk has its own name")
	_eq(FileAccess.get_file_as_bytes(a).size(), 1474560, "files/the file holds the whole disk")
	_eq(FileAccess.get_file_as_bytes(a), BlankFloppy.image("floppy35"), "files/the file is the image")
	# A file the player already wrote to must survive a new blank being made.
	var f := FileAccess.open(a, FileAccess.READ_WRITE)
	f.seek(100000)
	f.store_8(0x42)
	f.close()
	BlankFloppy.create_in(dir, "floppy35")
	_eq(FileAccess.get_file_as_bytes(a).decode_u8(100000), 0x42, "files/an existing disk is never touched")
	_ok(BlankFloppy.create_in(dir, "nope").is_empty(), "files/an unknown kind writes nothing")
	_ok(BlankFloppy.folder_for("win3x").ends_with("/roms/win3x"), "files/disks go in the system's ROM folder")
	_wipe(dir)


func _group_menu() -> void:
	for id: String in SpawnCatalog.PC_CARDS:
		var found: Array[String] = []
		for r: Variant in SpawnCatalog.items_for(id):
			var spawn := str((r as Dictionary).get("spawn", ""))
			if spawn.begins_with(BlankFloppy.PREFIX):
				found.append(spawn)
		_eq(found.size(), 2, "menu/%s offers both blank disks" % id)
	var t := SpawnCatalog.parse_token(BlankFloppy.token("floppy525", "dos"))
	_eq(t.get("kind"), SpawnCatalog.TokenKind.PC_BLANK_FLOPPY, "menu/the token parses as a blank floppy")
	_eq([t.get("floppy"), t.get("systemid")], ["floppy525", "dos"], "menu/the token carries the kind and the card")


func _wipe(dir: String) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for f in d.get_files():
		d.remove(f)
	DirAccess.remove_absolute(dir)


## A menu tile's picture (and its standing model) is a disk BUILT FOR LOOKING AT: nothing is written into the player's ROM
## folder and nothing lands in the room or a hand. (It once did both, on every menu open: the picture baker asked the spawn
## token for its thing, and the token made a real disk and spawned it.)
func _group_picture() -> void:
	var rom_dir := BlankFloppy.folder_for("dos")
	var before := _blank_files(rom_dir)
	var scene_before := SceneManager.current_scene_id
	SceneManager.current_scene_id = "test"
	var ctl := Node3D.new()
	ctl.position = Vector3(0, 1.2, 0)
	ctl.name = "SpawnMenuController"
	ctl.set_script(load("res://Scripts/UI/spawn_menu/spawn_menu_controller.gd"))
	var menu_viewport := (load("res://addons/godot-xr-tools/objects/viewport_2d_in_3d.tscn") as PackedScene).instantiate() as XRToolsViewport2DIn3D
	menu_viewport.name = "SpawnMenuViewport"
	menu_viewport.scene = load("res://Scenes/UI/spawn_menu.tscn")
	ctl.add_child(menu_viewport)
	add_child(ctl)
	for i in 4:
		await get_tree().process_frame
	var carts_before := get_tree().get_nodes_in_group("cartridges").size()
	for kind: String in BlankFloppy.kinds():
		var thing := await ctl.call("build_for_picture", BlankFloppy.token(kind, "dos")) as Node3D
		_ok(thing != null, "picture/%s has a thing to take a picture of" % kind)
		if thing != null:
			var made := (thing as RetroCartridge).rom_path if thing is RetroCartridge else ""
			_ok(made.begins_with(ProjectSettings.globalize_path(BlankFloppy.PICTURE_DIR)) and FileAccess.file_exists(made),
				"picture/%s is a disk from the scratch folder (%s)" % [kind, made])
			if thing is RetroCartridge:
				_eq((thing as RetroCartridge).kind(), MediaForm.KIND_FLOPPY if kind == "floppy35" else MediaForm.KIND_FLOPPY_525, "picture/%s is that size of disk" % kind)
				_eq(RetroCartridge.body_model_for("dos", made, "", &""), FloppyShell.BODY_35 if kind == "floppy35" else FloppyShell.BODY_525, "picture/%s wears that disk's model" % kind)
			_ok(not thing.is_inside_tree(), "picture/and it is not put in the room")
			thing.free()
	var after := _blank_files(rom_dir)
	var fresh: Array[String] = []
	for f in after:
		if not before.has(f):
			fresh.append(f)
	_eq(fresh, [] as Array[String], "picture/no disk is written into the ROM folder")
	for f in fresh:
		DirAccess.remove_absolute(rom_dir.path_join(f))
	SceneManager.current_scene_id = scene_before
	ctl.queue_free()
	await get_tree().process_frame


func _blank_files(dir: String) -> Array[String]:
	var out: Array[String] = []
	for f in DirAccess.get_files_at(dir):
		if f.begins_with("Blank") and f.to_lower().ends_with(".img"):
			out.append(f)
	return out
