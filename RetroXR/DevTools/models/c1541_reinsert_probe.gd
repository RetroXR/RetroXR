## A disk put into the 1541 by the desktop hand, ejected with the lever, taken in the hand
## again and put back: the second time it must seat as the first did, not fall through.
## Opens the bedroom (the real player and its DesktopPickup), with the mods:
##
##   "$godot" --path RetroXR --resolution 1280x720 res://DevTools/models/c1541_reinsert_probe.tscn
extends Node

const SCENE := preload("res://Scenes/BedroomScene.tscn")
const EXPANSION := preload("res://Scenes/Objects/expansion.tscn")
const MENU_SCRIPT := "res://Scripts/UI/spawn_menu/spawn_menu_controller.gd"
const DISK := "C:/Users/rymcc/retroxr/roms/c64/Viking Raider (USA, Europe).d64"

var _failures: Array[String] = []
var _cam: Node3D = null
var _drive: RetroExpansion = null


func _ok(cond: bool, msg: String) -> void:
	print("[reinsert] %s  %s" % ["PASS" if cond else "FAIL", msg])
	if not cond:
		_failures.append(msg)


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _ready() -> void:
	get_tree().create_timer(150.0).timeout.connect(func() -> void:
		print("[reinsert] TIMEOUT")
		_finish())
	add_child(SCENE.instantiate())
	await _wait(10.0)
	_cam = get_viewport().get_camera_3d()
	var menu := Node3D.new()
	add_child(menu)
	menu.set_script(load(MENU_SCRIPT))
	menu.set_process(false)
	menu.set_process_input(false)
	menu.set_process_unhandled_input(false)

	_drive = EXPANSION.instantiate() as RetroExpansion
	_drive.expansion_id = "c1541"
	_drive.freeze = true
	get_tree().current_scene.add_child(_drive)
	_drive.add_to_group("spawned")
	await _wait(2.0)
	var known := {}
	for n in get_tree().get_nodes_in_group("spawned"):
		known[n] = true
	await menu.call("_on_spawn_cartridge_requested", DISK, "Viking Raider", "c64")
	var disk: RetroCartridge = null
	for w in 300:
		for n in get_tree().get_nodes_in_group("spawned"):
			if not known.has(n) and n is RetroCartridge:
				disk = n
		if disk != null:
			break
		await get_tree().process_frame
	_ok(disk != null, "a disk spawns")
	if disk == null:
		_finish()
		return
	var slot := _drive.get("_slot") as MediaSlot
	print("[reinsert] shell %s, slot %s" % [str((_drive.get("_shell") as Node3D).scene_file_path) if _drive.get("_shell") != null else "none", slot])

	for round in [1, 2]:
		await _hand_insert(disk, round)
		_ok(_drive.get_loaded_media_path() == DISK and slot.has_media(), "round %d: the hand's disk is in the drive" % round)
		var y0 := disk.global_position.y
		await _wait(1.0)
		_ok(absf(disk.global_position.y - y0) < 0.01, "round %d: and stays there (%.3f -> %.3f m)" % [round, y0, disk.global_position.y])
		if round == 1:
			var eject := _drive.get_node("EjectButton") as VRButton
			eject.button_pressed.emit()
			await _wait(1.0)
			_ok(slot.is_parked() and _drive.get_loaded_media_path().is_empty(), "round 1: the lever ejects it to the mouth")
	_finish()


## Grab the disk with the desktop hand, bring the drive's mouth to where the hand holds it,
## and let go as a click does.
func _hand_insert(disk: RetroCartridge, round: int) -> void:
	_cam.call("grab_spawned", disk)
	await _wait(1.2)
	var held := _cam.call("held_object") as Node3D
	_ok(held == disk, "round %d: the hand holds the disk" % round)
	var slot := _drive.get("_slot") as MediaSlot
	var zone := slot.slot as Node3D
	# The drive's mouth onto the disk: turned to face the camera, then moved so the zone's
	# origin is where the disk is held.
	var to_cam := (_cam.global_position - disk.global_position)
	to_cam.y = 0.0
	_drive.global_basis = Basis.looking_at(-to_cam.normalized(), Vector3.UP)
	_drive.global_position += disk.global_position - zone.global_position
	await _wait(0.6)
	print("[reinsert] round %d: disk %.3f m from the mouth, collision exception with the drive: %s, slot enabled %s" % [
		round, disk.global_position.distance_to(zone.global_position),
		str(_drive.get_collision_exceptions().has(disk)), str(zone.get("enabled"))])
	_cam.call("_drop")
	await _wait(1.5)
	print("[reinsert] round %d: after the drop: in the slot %s, parked %s, disk at %s (mouth %s), frozen %s, parent %s" % [
		round, str(slot.has_media()), str(slot.is_parked()), disk.global_position, zone.global_position,
		str(disk.freeze), disk.get_parent().name])


func _finish() -> void:
	print("[reinsert] %s (%d failed)" % ["ALL CHECKS PASSED" if _failures.is_empty() else "FAILURES", _failures.size()])
	for f in _failures:
		print("[reinsert]   failed: %s" % f)
	get_tree().quit(0 if _failures.is_empty() else 1)
