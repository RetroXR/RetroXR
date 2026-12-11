## A Commodore 64 or VIC-20 switched on with NOTHING in it, through the game's own
## power-on (BiosBoot's no-content row): VICE must take the null game and draw BASIC's
## READY. Then, with a 1541 and a Datasette on their leads, a disk goes into the drive
## and a tape into the deck while it runs, and LOAD"$",8 / LIST and LOAD are typed, as
## a player would. One machine per process:
##
##   "$godot" --path RetroXR res://DevTools/cores/commodore_basic_probe.tscn -- --machine=c64 --no-mods [--tape-first] [--cart=PATH] [--disk=PATH] [--tape=PATH] [--out=DIR]
##
## Prints [cbm] lines and saves <machine>_ready/_dir/_tape.png in --out.
## --relist lists the disk again after the tape; --cart starts the machine on a
## cartridge instead, as a control. VICE opens a tape for writing: pass a copy.
## 2026-12-10: a tape put in AFTER a disk crashed both cores (the disk's re-attach
## replaced a slot that was not the last: VICE's dupe check read its freed path);
## fixed in libretro-godot 7392373, both orders pass with --relist listing the disk.
## On the VIC-20 pass a VIC tape (or a blank .tap): a C64 tape's LOAD never ends.
extends Node3D

const MENU_SCRIPT := "res://Scripts/UI/spawn_menu/spawn_menu_controller.gd"
const ROMS := "C:/Users/rymcc/retroxr/roms/c64/"
var _disk := ROMS + "Gradius (USA).nib"
var _tape := ROMS + "3D Pool (Europe).tap"
const MACHINES := {
	"c64": {"model": "c64_wedge", "drive": "c1541", "deck": "c64_datasette"},
	"vic20": {"model": "vic20_wedge", "drive": "vic20_1541", "deck": "vic20_datasette"},
}

const K_RETURN := 13
const K_LSHIFT := 304

var _failures: Array[String] = []
var _menu: Node3D = null
var _disk_info: Array = []
var _console := "c64"
var _tape_first := false
var _relist := false
## A control leg: a cartridge in the port first, so the machine starts WITH content.
var _cart := ""
var _out := OS.get_user_data_dir().path_join("commodore_basic_probe")


func _ok(cond: bool, msg: String) -> void:
	print("[cbm] %s  %s" % ["PASS" if cond else "FAIL", msg])
	if not cond:
		_failures.append(msg)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _ensure_menu() -> void:
	if _menu != null:
		return
	_menu = Node3D.new()
	add_child(_menu)
	_menu.set_script(load(MENU_SCRIPT))
	_menu.set_process(false)
	_menu.set_physics_process(false)
	_menu.set_process_input(false)
	_menu.set_process_unhandled_input(false)


func _known() -> Dictionary:
	var known := {}
	for n in get_tree().get_nodes_in_group("spawned"):
		known[n] = true
	return known


func _new_spawned(known: Dictionary, want: Callable) -> Node3D:
	for waited in 300:
		for n in get_tree().get_nodes_in_group("spawned"):
			if not known.has(n) and want.call(n):
				return n as Node3D
		await get_tree().process_frame
	return null


func _spawn_token(token: String, want: Callable) -> Node3D:
	_ensure_menu()
	var known := _known()
	await _menu.call("_on_spawn_requested", token)
	return await _new_spawned(known, want)


func _spawn_piece(path: String) -> RetroCartridge:
	_ensure_menu()
	var known := _known()
	await _menu.call("_on_spawn_cartridge_requested", path, path.get_file().get_basename(), _console)
	return await _new_spawned(known, func(n: Node) -> bool: return n is RetroCartridge) as RetroCartridge


func _token_for(pred: Callable) -> String:
	for item: Dictionary in SpawnCatalog.items_for(_console):
		if pred.call(item):
			return SpawnCatalog.spawn_token(_console, item)
	return ""


func _shot(lib: Libretro, name: String) -> void:
	var img := lib.GetVideoImage() as Image
	if img == null or img.is_empty():
		_ok(false, "%s: a frame to save" % name)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	var path := _out.path_join("%s_%s.png" % [_console, name])
	img.save_png(path)
	print("[cbm] frame %dx%d -> %s" % [img.get_width(), img.get_height(), path])


func _key(lib: Libretro, code: int, shift := false) -> void:
	if shift:
		lib.SetKeyState(0, K_LSHIFT, true, 0)
		await _wait(0.06)
	lib.SetKeyState(0, code, true, code if code >= 32 and code <= 126 else 0)
	await _wait(0.08)
	lib.SetKeyState(0, code, false, 0)
	if shift:
		await _wait(0.06)
		lib.SetKeyState(0, K_LSHIFT, false, 0)
	await _wait(0.08)


## Type `text` on the core's keyboard (positional: " is shift+2, $ shift+4), then RETURN.
func _type(lib: Libretro, text: String) -> void:
	print("[cbm] typing %s" % text)
	for c in text:
		match c:
			"\"":
				await _key(lib, "2".unicode_at(0), true)
			"$":
				await _key(lib, "4".unicode_at(0), true)
			_:
				await _key(lib, c.to_lower().unicode_at(0))
	await _key(lib, K_RETURN)


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--machine="):
			_console = a.get_slice("=", 1)
		elif a.begins_with("--disk="):
			_disk = a.get_slice("=", 1)
		elif a.begins_with("--tape="):
			_tape = a.get_slice("=", 1)
		elif a.begins_with("--cart="):
			_cart = a.get_slice("=", 1)
		elif a == "--relist":
			_relist = true
		elif a == "--tape-first":
			_tape_first = true
		elif a.begins_with("--out="):
			_out = a.get_slice("=", 1)
	get_tree().create_timer(200.0).timeout.connect(func() -> void:
		print("[cbm] TIMEOUT")
		_finish())
	var m: Dictionary = MACHINES[_console]
	await _frames(5)
	for o in LoadingOverlay.owners():
		LoadingOverlay.end(o)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(8, 0.2, 8)
	shape.position = Vector3(0, -0.1, 0)
	floor_body.add_child(shape)
	add_child(floor_body)

	var sys := await _spawn_token(_token_for(func(i: Dictionary) -> bool:
		return str(i.get("kind", "")) == "system" and str(i.get("model_id", "")) == str(m["model"])),
		func(n: Node) -> bool: return n is RetroSystem) as RetroSystem
	if sys == null:
		_ok(false, "the %s spawns" % m["model"])
		_finish()
		return
	(sys as RigidBody3D).freeze = true
	sys.global_transform = Transform3D.IDENTITY
	await _frames(30)
	var core := sys.resolve_core_name()
	print("[cbm] %s: core %s, can_boot_empty %s, no_content %s" % [_console, core,
		BiosBoot.can_boot_empty(core, _console), BiosBoot.boots_with_no_content(core, _console)])
	var lib := sys.get_libretro_node()
	lib.disk_control_ready.connect(func(has: bool, count: int, index: int, ejected: bool) -> void:
		_disk_info = [has, count, index, ejected]
		print("[cbm] disk control: has=%s images=%d index=%d ejected=%s" % [has, count, index, ejected]))
	lib.connect("content_load_failed", func(reason: String) -> void:
		_ok(false, "content_load_failed: %s" % reason.replace("\n", " | ")))

	# Both units on their leads, both empty.
	var deck := await _spawn_token(_token_for(func(i: Dictionary) -> bool:
		return str(m["deck"]) in SpawnCatalog.spawn_token(_console, i)),
		func(n: Node) -> bool: return n is RetroExpansion) as RetroExpansion
	var drive := await _spawn_token(_token_for(func(i: Dictionary) -> bool:
		return str(m["drive"]) in SpawnCatalog.spawn_token(_console, i)),
		func(n: Node) -> bool: return n is RetroExpansion) as RetroExpansion
	if deck == null or drive == null:
		_ok(false, "the Datasette and the 1541 spawn")
		_finish()
		return
	(deck as RigidBody3D).freeze = true
	(drive as RigidBody3D).freeze = true
	deck.global_position = Vector3(-0.30, 0.03, -0.32)
	drive.global_position = Vector3(0.36, 0.05, -0.45)
	await _frames(10)
	sys.build_lead_sockets()
	for pair: Array in [[deck, "cbm_cassette"], [drive, "cbm_serial"]]:
		var unit := pair[0] as RetroExpansion
		var lead := unit.get_lead()
		lead.plug.freeze = false
		sys.lead_socket(str(pair[1])).pick_up_object(lead.plug)
		await _frames(40)
		_ok(unit.get_host() == sys, "%s joined to the %s" % [unit.expansion_id, _console])

	if not _cart.is_empty():
		sys.restore_cartridge(await _spawn_piece(_cart))
		await _wait(0.6)
	print("[cbm] --- power on, nothing in it")
	sys.power_on()
	for w in 600:
		if sys.is_powered_on:
			break
		await get_tree().process_frame
	await _wait(5.0)
	_ok(sys.is_powered_on, "the %s is on with nothing in it" % _console)
	_ok(sys.rom_path.is_empty(), "no content was handed over (rom_path '%s')" % sys.rom_path)
	_ok(bool((sys.get("_disc_tray") as Object).get("started_without_content")),
		"the core started with a null game")
	_shot(lib, "ready")

	if _tape_first:
		await _tape_step(lib, deck)
		await _disk_step(lib, drive)
	else:
		await _disk_step(lib, drive)
		await _tape_step(lib, deck)
	if _relist:
		await _type(lib, "LOAD\"$\",8")
		await _wait(12.0)
		await _type(lib, "LIST")
		await _wait(2.0)
		_shot(lib, "relist")
	_ok(sys.is_powered_on, "still running")
	sys.power_off()
	await _wait(1.0)
	_finish()


func _disk_step(lib: Libretro, drive: RetroExpansion) -> void:
	# A disk into the 1541 while BASIC waits, then LOAD"$",8 and LIST.
	print("[cbm] --- disk into the 1541")
	var disk := await _spawn_piece(_disk)
	drive.restore_media_in_slot(disk)
	await _wait(1.5)
	_ok(drive.get_loaded_media_path().ends_with(_disk.get_file()), "the disk is in the drive (%s)" % drive.get_loaded_media_path().get_file())
	_ok(_disk_info.size() == 4 and int(_disk_info[1]) >= 1, "the core holds the disk (%s)" % str(_disk_info))
	await _type(lib, "LOAD\"$\",8")
	await _wait(12.0)
	await _type(lib, "LIST")
	await _wait(2.0)
	_shot(lib, "dir")


func _tape_step(lib: Libretro, deck: RetroExpansion) -> void:
	# A tape into the Datasette while running, then LOAD.
	print("[cbm] --- tape into the Datasette")
	var tape := await _spawn_piece(_tape)
	var tray := deck.get("_tray") as MediaTray
	tray.set_open(true)
	await _wait(0.5)
	deck.restore_media_in_slot(tape)
	await _wait(0.5)
	tray.set_open(false)
	await _wait(1.5)
	_ok(deck.get_loaded_media_path().ends_with(_tape.get_file()), "the tape is in the Datasette (%s)" % deck.get_loaded_media_path().get_file())
	_ok(_disk_info.size() == 4 and int(_disk_info[1]) >= (1 if _tape_first else 2),
		"the core holds the tape (%s)" % str(_disk_info))
	await _type(lib, "LOAD")
	await _wait(15.0)
	_shot(lib, "tape")
	# RUN/STOP (Esc) ends the tape load, back at READY.
	await _key(lib, 27)
	await _wait(1.0)


func _finish() -> void:
	print("[cbm] %s (%d failed)" % ["ALL CHECKS PASSED" if _failures.is_empty() else "FAILURES", _failures.size()])
	for f in _failures:
		print("[cbm]   failed: %s" % f)
	get_tree().quit(0 if _failures.is_empty() else 1)
