## Light gun expansion slot self-tests -- a gun whose scene authors one takes a
## VMU or a Jump Pack, headless.
##
##     "$godot" --headless --path RetroXR res://Tests/light_gun_slot_tests.tscn
##
## Exits 0 when everything passes, 1 otherwise.
##
## Sega's Dreamcast Gun has one socket at its back (the xenu.dcgun mod's scene
## authors it as VmuSeat1), and flycast's light gun has exactly one expansion
## device. LightGun builds that socket with VmuPort as a pad's are, answers the
## port-controller protocol (VmuStorage, ScenePersistence), hands a core's rumble
## to a Jump Pack in it, and a save keeps what is in it on the gun. The game's own
## gun, which authors no seat, has no slot at all.
extends "res://Tests/test_suite.gd"

const PACK := preload("res://Scenes/Objects/controllers/dreamcast/jump_pack.tscn")
const GUN := preload("res://Scenes/Objects/peripherals/light_gun.tscn")


func _ready() -> void:
	suite_tag = "light_gun_slot"
	get_tree().create_timer(60.0).timeout.connect(func() -> void:
		print("[light_gun_slot] TIMEOUT")
		get_tree().quit(1))
	await _test_gun()
	_finish()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## A gun whose scene authors one expansion slot (Sega's Dreamcast Gun, a mod's
## scene: VmuSeat1) takes a pack or a card there, as flycast's gun takes one; the
## game's own gun, which authors none, has no slot at all -- not the primitive
## pad's two.
func _gun(with_seat: bool) -> LightGun:
	var gun := GUN.instantiate() as LightGun
	gun.systemid = "dreamcast"
	gun.freeze = true
	if with_seat:
		var seat := Node3D.new()
		seat.name = "VmuSeat1"
		seat.transform = Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)), Vector3(0.0, 0.06, 0.05))
		gun.add_child(seat)
	add_child(gun)
	return gun


func _test_gun() -> void:
	var plain := _gun(false)
	await _frames(3)
	_ok(plain.vmu_slot_count() == 0 and plain.get_node_or_null("VmuSlot1") == null and plain.vmu_slot_option_value(0) == "",
		"the game's own gun has no slot", str(plain.vmu_slot_count()))
	plain.set_rumble(0.0, 1.0)
	_ok(not bool(plain.get("_rumble_pack")), "and a core's rumble does not reach a hand through it")
	plain.queue_free()

	var gun := _gun(true)
	var pack := PACK.instantiate() as JumpPack
	add_child(pack)
	await _frames(4)
	_ok(gun.vmu_slot_count() == 1 and gun.get_node_or_null("VmuSlot1") != null, "a gun scene with VmuSeat1 has one slot",
		str(gun.vmu_slot_count()))
	_ok(gun.vmu_slot_option_value(0) == "None", "empty, flycast is told None", gun.vmu_slot_option_value(0))
	gun.restore_vmu(pack, 0)
	await _frames(4)
	_ok(gun.get_vmu_device(0) == pack and pack.seated_slot() == 0, "a pack seats in it")
	var zone := gun.get_node("VmuSlot1") as Node3D
	_ok(pack.global_position.distance_to(zone.global_position) < 0.002, "where the scene's seat is")
	_ok(gun.vmu_slot_option_value(0) == pack.slot_option_value(), "flycast is told what it is", gun.vmu_slot_option_value(0))
	gun.set_rumble(0.0, 0.7)
	await _frames(2)
	_ok(is_equal_approx(pack.rumble_level(), 0.7) and bool(gun.get("_rumble_pack")), "the core's rumble buzzes the pack in it")
	gun.set_rumble(0.0, 0.0)
	await _frames(2)
	_ok(pack.rumble_level() == 0.0, "and stops")

	# A save keeps it on the gun, and a load puts it back.
	var store := ScenePersistence.new()
	var entry := store.serialize_node(gun, 1, {gun: 1, pack: 2})
	_ok(entry.get("vmus") is Array and (entry["vmus"] as Array).size() == 1, "a save records the slot on the gun", str(entry.get("vmus")))
	var plain_entry := store.serialize_node(_gun(false), 3, {})
	_ok(not plain_entry.has("vmus"), "and writes nothing for a gun with no slot")
	(gun.get_node("VmuSlot1") as XRToolsSnapZone).drop_object()
	await _frames(2)
	_ok(gun.get_vmu_device(0) == null, "pulled out, the slot is empty")
	var again := _gun(true)
	await _frames(3)
	store.call("_restore_vmu_slots", again, self, {2: pack}, entry.get("vmus"))
	await _frames(4)
	_ok(again.get_vmu_device(0) == pack, "a load seats it again")
	(again.get_node("VmuSlot1") as XRToolsSnapZone).drop_object()
	await _frames(2)
	for n in get_children():
		if n is LightGun:
			n.queue_free()
	pack.queue_free()
	await _frames(2)

