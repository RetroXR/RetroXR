## A modular PC with a real bootable hard disk image, switched on with the real dosbox_pure: does it start the system on the disk?
##
## The path a player takes: a prebuilt PC with a hard disk (`dos_pc`), an image copied into <data root>/pc_disks/ under a name of its
## own, handed to the disk through its menu's "Disk image" (PcPart.associate_image: renamed, never copied), the power key pressed.
## What the run draws is saved as stills, and the verdict is whether the picture ever shows anything.
##
##     HOME=<scratch home holding retroxr/probe_home.txt, retroxr/libretro/cores -> the real cores> XDG_DATA_HOME=<scratch>/data \
##     "$godot" --path RetroXR --resolution 320x240 --position 20,20 res://DevTools/cores/pc_disk_boot_probe.tscn \
##       -- --vhd=<bootable .vhd> [--out=<folder for the stills>] [--seconds=40] [--preset=dos_pc|win3x_pc|win9x_pc] [--nodisk] [--input]
##
## `--input` plugs a keyboard and a mouse into the PC once the picture has run for `--seconds`, drags the mouse and presses the Super and
## Menu keys through the objects' own paths, and saves a still before and after each (the VR report: "the mouse does not move, the keys do
## nothing"). `--nodisk` is the control: the same PC with the disk left blank (no image given), which must NOT show the operating system.
## Windowed (the core's picture is read back from a texture) and it writes the data root's disks and the core's folders, so it
## refuses to run unless the data root holds probe_home.txt.
extends Node3D

const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const MARKER := "probe_home.txt"
const IMAGE_NAME := "FreeDOS Probe.vhd"

var _vhd := ""
var _out := ""
var _seconds := 40.0
var _nodisk := false
var _input := false
var _preset := "dos_pc"
var _last_still: Image


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var s := str(a)
		if s.begins_with("--vhd="):
			_vhd = s.substr(6)
		elif s.begins_with("--out="):
			_out = s.substr(6)
		elif s.begins_with("--seconds="):
			_seconds = float(s.substr(10))
		elif s == "--nodisk":
			_nodisk = true
		elif s.begins_with("--preset="):
			_preset = s.substr(9)
		elif s == "--input":
			_input = true
	get_tree().create_timer(_seconds + 120.0).timeout.connect(func() -> void:
		print("[pcboot] TIMEOUT")
		get_tree().quit(2))
	var code := await _run()
	get_tree().quit(code)


func _wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _run() -> int:
	if not FileAccess.file_exists(DataPaths.media_root(MARKER)):
		print("[pcboot] SKIP  %s has no %s: this writes disks and core folders, so it runs in a scratch home only" % [DataPaths.media_root(), MARKER])
		return 0
	var core := CoreDownloadManager.default_cores_dir().path_join("dosbox_pure_libretro.so")
	if not FileAccess.file_exists(core):
		print("[pcboot] SKIP  no dosbox_pure core at %s" % core)
		return 0
	if not _nodisk and not FileAccess.file_exists(_vhd):
		print("[pcboot] SKIP  pass --vhd=<a bootable .vhd>")
		return 0
	if not _out.is_empty():
		DirAccess.make_dir_recursive_absolute(_out)
	var disks := PcDisks.disks_root()
	DirAccess.make_dir_recursive_absolute(disks)
	if not _nodisk:
		DirAccess.copy_absolute(_vhd, disks.path_join(IMAGE_NAME))
		print("[pcboot] image copied in as %s (%d bytes)" % [IMAGE_NAME, FileAccess.get_file_as_bytes(disks.path_join(IMAGE_NAME)).size()])

	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.model_id = "pc_modular"
	sys.systemid = "dos"
	sys.core_name = "dosbox_pure"
	sys.set_meta(&"pc_preset", _preset)
	sys.freeze = true
	add_child(sys)
	sys.global_position = Vector3(0, 1, 0)
	await _wait(60)
	var model := sys.get_model() as RetroSystemModelPCModular
	var drives := model.hdd_parts()
	print("[pcboot] the PC has %d hard disk(s); build: %s" % [drives.size(), model.power_gap() if not model.power_gap().is_empty() else "complete"])
	if drives.is_empty():
		print("[pcboot] FAIL  no hard disk seated by the preset")
		return 1
	var part := drives[0]
	print("[pcboot] disk object %s, id before: '%s'" % [part.name, part.disk_id])
	if not _nodisk:
		var ok := part.associate_image(IMAGE_NAME)
		print("[pcboot] associate_image -> %s; the disk's id is now %s" % [ok, part.disk_id])
		if not ok:
			print("[pcboot] FAIL  the image could not be given to the disk")
			return 1
		print("[pcboot] has_os(%s): %s" % [part.disk_id, PcBoot.has_os(disks, part.disk_id)])
	print("[pcboot] boot decision: %s" % [model.call("_decide", "")])

	sys.power_on()
	var shown := 0
	var t := 0.0
	var last_hash := 0
	var changes := 0
	while t < _seconds:
		await get_tree().create_timer(2.0).timeout
		t += 2.0
		var tex := sys.get_video_texture()
		var img: Image = tex.get_image() if tex != null else null
		var lit := 0.0
		if img != null and not img.is_empty():
			var small := img.duplicate() as Image
			small.convert(Image.FORMAT_L8)
			var data := small.get_data()
			var bright := 0
			for i in range(0, data.size(), 7):
				if data[i] > 40:
					bright += 1
			lit = float(bright) / maxf(1.0, float(data.size()) / 7.0)
			var h := hash(data)
			if h != last_hash:
				changes += 1
				last_hash = h
			if lit > 0.001:
				shown += 1
			if not _out.is_empty() and (int(t) % 6 == 0):
				img.save_png("%s/%s_%02ds.png" % [_out, "nodisk" if _nodisk else "disk", int(t)])
		print("[pcboot] t=%2ds powered=%s picture=%s lit=%.3f changes=%d" % [int(t), sys.is_powered_on,
			("%dx%d" % [img.get_width(), img.get_height()]) if img != null and not img.is_empty() else "none", lit, changes])
	if _input:
		await _input_leg(sys)
	print("[pcboot] RESULT picture lit in %d of %d looks, %d changes; disk %s %s" % [shown, int(_seconds / 2.0), changes,
		part.disk_id, "(control: no image given)" if _nodisk else ""])
	sys.power_off()
	await get_tree().create_timer(4.0).timeout
	return 0 if shown > 0 else 1


func _still(sys: RetroSystem, tag: String) -> void:
	var tex := sys.get_video_texture()
	var img: Image = tex.get_image() if tex != null else null
	if img == null or img.is_empty():
		print("[pcboot] still %s: no picture" % tag)
		return
	img.convert(Image.FORMAT_RGBA8)
	if not _out.is_empty():
		img.save_png("%s/input_%s.png" % [_out, tag])
	var diff := -1
	if _last_still != null and _last_still.get_size() == img.get_size():
		diff = 0
		var a := _last_still.get_data()
		var b := img.get_data()
		for i in range(0, a.size(), 4):
			if a[i] != b[i] or a[i + 1] != b[i + 1] or a[i + 2] != b[i + 2]:
				diff += 1
	_last_still = img
	print("[pcboot] still %s: %dx%d, %d pixels differ from the one before" % [tag, img.get_width(), img.get_height(), diff])


func _plug(zone_name: String, device: Node3D, plug: Node3D, sys: RetroSystem) -> bool:
	var zone := sys.find_child(zone_name, true, false) as XRToolsSnapZone
	if zone == null:
		print("[pcboot] no %s on the machine" % zone_name)
		return false
	zone.pick_up_object(plug)
	await _wait(3)
	print("[pcboot] %s -> %s: held=%s" % [device.name, zone_name, is_instance_valid(zone.picked_up_object)])
	return is_instance_valid(zone.picked_up_object)


## The two devices in their ports, then the three gestures. Each goes the way the objects send it in a room.
func _input_leg(sys: RetroSystem) -> void:
	var kb := (load("res://Scenes/Objects/peripherals/retro_keyboard.tscn") as PackedScene).instantiate() as RetroKeyboard
	var mouse := (load("res://Scenes/Objects/peripherals/retro_mouse.tscn") as PackedScene).instantiate() as RetroMouse
	add_child(kb)
	add_child(mouse)
	kb.global_position = sys.global_position + Vector3(0.6, 0.1, 0.5)
	mouse.global_position = sys.global_position + Vector3(0.9, 0.1, 0.5)
	await _wait(10)
	var kb_plug: Node3D = kb._cable_plug
	var mouse_plug: Node3D = mouse._cable_plug
	print("[pcboot] keyboard plug %s, mouse plug %s" % [kb_plug, mouse_plug])
	var kb_ok := false
	var mouse_ok := false
	for zone_name: String in ["ControllerPort1", "ControllerPort2"]:
		if not kb_ok and kb_plug != null:
			kb_ok = await _plug(zone_name, kb, kb_plug, sys)
		elif not mouse_ok and mouse_plug != null:
			mouse_ok = await _plug(zone_name, mouse, mouse_plug, sys)
	if not (kb_ok and mouse_ok):
		for zone_name: String in ["ControllerPort1", "ControllerPort2"]:
			var zone := sys.find_child(zone_name, true, false) as XRToolsSnapZone
			if zone != null and not is_instance_valid(zone.picked_up_object):
				if not mouse_ok and mouse_plug != null:
					mouse_ok = await _plug(zone_name, mouse, mouse_plug, sys)
				elif not kb_ok and kb_plug != null:
					kb_ok = await _plug(zone_name, kb, kb_plug, sys)
	print("[pcboot] plugged: keyboard=%s mouse=%s; kb port=%d mouse port=%d" % [kb_ok, mouse_ok, kb._port_index, mouse._port_index])
	await get_tree().create_timer(3.0).timeout
	_still(sys, "0_before")
	# Windows 98 may stand a modal dialog on the desktop (a changed video card): Enter through the keyboard path dismisses it, and is the
	# first proof a key reaches the guest.
	var rk0: Dictionary = RetroKeyboard.RK
	sys._core_key(int(rk0["return"]), true, 0)
	await get_tree().create_timer(0.2).timeout
	sys._core_key(int(rk0["return"]), false, 0)
	await get_tree().create_timer(3.0).timeout
	_still(sys, "0b_after_enter")
	# The mouse dragged along a desk: what _update_sticky adds each physics frame (metres), 40 frames of 4 mm.
	for _i in 10:
		mouse._accum += Vector2(-0.004, -0.004)
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	_still(sys, "1_mouse_right")
	for _i in 10:
		mouse._accum += Vector2(0.008, 0.002)
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	_still(sys, "2_mouse_down")
	# A click on the desktop, then the Super key (opens the Start menu in Windows 98).
	var rk: Dictionary = RetroKeyboard.RK
	sys._core_key(int(rk["lsuper"]), true, 0)
	await get_tree().create_timer(0.3).timeout
	sys._core_key(int(rk["lsuper"]), false, 0)
	await get_tree().create_timer(2.0).timeout
	_still(sys, "3_super")
	sys._core_key(int(rk["menu"]), true, 0)
	await get_tree().create_timer(0.3).timeout
	sys._core_key(int(rk["menu"]), false, 0)
	await get_tree().create_timer(2.0).timeout
	_still(sys, "4_menu")
	# The control for the two above: Ctrl+Esc is what Windows 9x also opens its Start menu with, so it shows whether a chord reaches the guest.
	sys._core_key(int(rk["lctrl"]), true, 0)
	sys._core_key(int(rk["esc"]), true, 0)
	await get_tree().create_timer(0.3).timeout
	sys._core_key(int(rk["esc"]), false, 0)
	sys._core_key(int(rk["lctrl"]), false, 0)
	await get_tree().create_timer(2.0).timeout
	_still(sys, "5_ctrl_esc")
