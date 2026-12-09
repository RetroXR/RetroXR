## A Commodore 64 (the wedge, no mods) with a cartridge in its port, a disk in its
## 1541 and a tape in its Datasette, powered on with the real VICE core: the cartridge
## boots, and the disk and the tape go into drive 8 and the Datasette behind it, as on
## the real machine (RetroSystem._attach_unit_drives). Then the disk and the tape are
## changed while it runs, which must not touch the cartridge. The games are the owner's
## RomM downloads (Tools: DevTools/romm/c64_romm_probe fetches them):
##
##   "$godot" --path RetroXR res://DevTools/cores/c64_units_probe.tscn -- --no-mods
##
## Prints [c64u] lines; the core's own log lines say what VICE attached.
extends Node3D

const CONSOLE := "c64"
const MODEL_ID := "c64_wedge"
const MENU_SCRIPT := "res://Scripts/UI/spawn_menu/spawn_menu_controller.gd"
const ROMS := "C:/Users/rymcc/retroxr/roms/c64/"
const CART := "Attack of the Mutant Camels (USA).crt"
const DISK := "Viking Raider (USA, Europe).d64"
const DISK2 := "4th & Inches (USA).nib"
const TAPE := "Attack of the Mutant Camels (Europe).tap"

var _failures: Array[String] = []
var _menu: Node3D = null
var _disk_info: Array = []


func _ok(cond: bool, msg: String) -> void:
	print("[c64u] %s  %s" % ["PASS" if cond else "FAIL", msg])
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


func _new_spawned(known: Dictionary, want: Callable) -> Node3D:
	for waited in 300:
		for n in get_tree().get_nodes_in_group("spawned"):
			if not known.has(n) and want.call(n):
				return n as Node3D
		await get_tree().process_frame
	return null


func _known() -> Dictionary:
	var known := {}
	for n in get_tree().get_nodes_in_group("spawned"):
		known[n] = true
	return known


func _spawn_token(token: String, want: Callable) -> Node3D:
	_ensure_menu()
	var known := _known()
	await _menu.call("_on_spawn_requested", token)
	return await _new_spawned(known, want)


func _spawn_piece(file: String) -> RetroCartridge:
	_ensure_menu()
	var known := _known()
	await _menu.call("_on_spawn_cartridge_requested", ROMS + file, file.get_basename(), CONSOLE)
	return await _new_spawned(known, func(n: Node) -> bool: return n is RetroCartridge) as RetroCartridge


func _token_for(pred: Callable) -> String:
	for item: Dictionary in SpawnCatalog.items_for(CONSOLE):
		if pred.call(item):
			return SpawnCatalog.spawn_token(CONSOLE, item)
	return ""


func _ready() -> void:
	get_tree().create_timer(240.0).timeout.connect(func() -> void:
		print("[c64u] TIMEOUT")
		_finish())
	for f in [CART, DISK, DISK2, TAPE]:
		_ok(FileAccess.file_exists(ROMS + f), "%s is downloaded" % f)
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
		return str(i.get("kind", "")) == "system" and str(i.get("model_id", "")) == MODEL_ID),
		func(n: Node) -> bool: return n is RetroSystem) as RetroSystem
	if sys == null:
		_ok(false, "the wedge spawns")
		_finish()
		return
	(sys as RigidBody3D).freeze = true
	sys.global_transform = Transform3D.IDENTITY
	await _frames(30)
	var lib := sys.get_libretro_node()
	lib.disk_control_ready.connect(func(has: bool, count: int, index: int, ejected: bool) -> void:
		_disk_info = [has, count, index, ejected]
		print("[c64u] disk control: has=%s images=%d index=%d ejected=%s" % [has, count, index, ejected]))

	var cart := await _spawn_piece(CART)
	var disk := await _spawn_piece(DISK)
	var disk2 := await _spawn_piece(DISK2)
	var tape := await _spawn_piece(TAPE)
	_ok(cart != null and cart.kind() == "cart" and disk.kind() == "floppy525" and tape.kind() == "tape",
		"the three pieces spawn as a cart, a disk and a tape")
	sys.restore_cartridge(cart)
	await _wait(0.6)

	var deck := await _spawn_token(_token_for(func(i: Dictionary) -> bool:
		return "c64_datasette" in SpawnCatalog.spawn_token(CONSOLE, i)), func(n: Node) -> bool: return n is RetroExpansion) as RetroExpansion
	var drive := await _spawn_token(_token_for(func(i: Dictionary) -> bool:
		return "c1541" in SpawnCatalog.spawn_token(CONSOLE, i)), func(n: Node) -> bool: return n is RetroExpansion) as RetroExpansion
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
		_ok(unit.get_host() == sys, "%s joined to the 64" % unit.expansion_id)
	var tray := deck.get("_tray") as MediaTray
	tray.set_open(true)
	await _wait(0.5)
	deck.restore_media_in_slot(tape)
	await _wait(0.5)
	tray.set_open(false)
	await _wait(0.5)
	drive.restore_media_in_slot(disk)
	await _wait(0.8)
	_ok(deck.get_loaded_media_path().ends_with(TAPE) and drive.get_loaded_media_path().ends_with(DISK),
		"the tape is in the Datasette and the disk in the 1541 (%s, %s)" % [deck.get_loaded_media_path().get_file(), drive.get_loaded_media_path().get_file()])

	print("[c64u] --- power on")
	sys.power_on()
	for w in 600:
		if sys.is_powered_on and _disk_info.size() == 4 and int(_disk_info[1]) >= 3:
			break
		await get_tree().process_frame
	await _wait(6.0)
	_ok(sys.rom_path.ends_with(CART), "the cartridge boots (%s)" % sys.rom_path.get_file())
	_ok(_disk_info.size() == 4 and int(_disk_info[1]) == 3,
		"the core holds the cart, the tape and the disk (%s)" % str(_disk_info))

	# A disk changed while the cartridge runs: into drive 8, the cart untouched.
	print("[c64u] --- disk swapped while running")
	var slot := drive.get("_slot") as MediaSlot
	slot.eject()
	await _wait(1.0)
	_ok(drive.get_loaded_media_path().is_empty(), "the disk ejected from the 1541 (%s)" % drive.get_loaded_media_path().get_file())
	disk.picked_up.emit(disk)
	await _frames(5)
	drive.restore_media_in_slot(disk2)
	await _wait(1.5)
	_ok(drive.get_loaded_media_path().ends_with(DISK2), "the second disk is in the 1541")
	await _wait(1.0)
	_ok(_disk_info.size() == 4 and int(_disk_info[1]) == 3,
		"a second disk reuses the 1541's slot (%s)" % str(_disk_info))
	_ok(sys.rom_path.ends_with(CART) and sys.is_powered_on, "the cartridge still runs")
	var shot := lib.GetVideoImage() as Image
	if shot != null and not shot.is_empty():
		shot.save_png("C:/Users/rymcc/.claude/jobs/3ed9a397/tmp/c64_units_screen.png")
		print("[c64u] screen %dx%d saved" % [shot.get_width(), shot.get_height()])
	await _wait(2.0)
	sys.power_off()
	await _wait(1.0)
	_finish()


func _finish() -> void:
	print("[c64u] %s (%d failed)" % ["ALL CHECKS PASSED" if _failures.is_empty() else "FAILURES", _failures.size()])
	for f in _failures:
		print("[c64u]   failed: %s" % f)
	get_tree().quit(0 if _failures.is_empty() else 1)
