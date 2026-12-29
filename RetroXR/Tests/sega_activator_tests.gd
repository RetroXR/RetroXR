## Sega's Activator (SegaActivator).
##
##     "$godot" --headless --path RetroXR res://Tests/sega_activator_tests.tscn
##
## beam/    which panel a hand is over, low or high.
## header/  a game that reads the panels, from a plain dump, a .zip and an .smd.
## pad/     the three-button pad it is to every other game.
## ring/    its shapes lie on the model, and nothing fills the middle.
## port/    what the core is told of it, and what its hands send.
## save/    a saved room brings it back.
##
## Exits 0 when everything passes, 1 otherwise.
extends "res://Tests/test_suite.gd"

const EXPECTED_CASES := 25
const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const ACTIVATOR := preload("res://Scenes/Objects/controllers/sega_activator.tscn")
const ROOM := "__sega_activator_tests"
const DIR := "user://sega_activator_tests"

var _spawned: Array = []


func _ready() -> void:
	suite_tag = "sega_activator"
	get_tree().create_timer(100.0).timeout.connect(func() -> void:
		print("[sega_activator] FAIL  timed out")
		get_tree().quit(1))
	_beam()
	_header()
	_as_pad()
	await _ring()
	await _port()
	await _saved_room()
	_eq(_case_count(), EXPECTED_CASES, "suite/every case ran")
	_finish()


func _put(node: Node3D, at: Vector3) -> Node3D:
	node.position = at
	if node is RigidBody3D:
		(node as RigidBody3D).freeze = true
	add_child(node)
	_spawned.append(node)
	for i in 6:
		await get_tree().process_frame
	return node


func _clear() -> void:
	for n: Variant in _spawned:
		if is_instance_valid(n):
			(n as Node).queue_free()
	_spawned.clear()
	for i in 20:
		await get_tree().process_frame


func _bits(list: Array) -> int:
	var out := 0
	for b: int in list:
		out |= 1 << b
	return out


func _over(panel: int, y: float, out := 0.5) -> Vector3:
	return Vector3(0, y, -out).rotated(Vector3.UP, -TAU * (panel - 1) / 8.0)


func _beam() -> void:
	var low: Array = []
	var high: Array = []
	for panel in range(1, 9):
		low.append(SegaActivator.beam_at(_over(panel, 0.4)))
		high.append(SegaActivator.beam_at(_over(panel, 1.4)))
	_eq(low, [0, 2, 4, 6, 8, 10, 12, 14], "beam/low over each panel")
	_eq(high, [1, 3, 5, 7, 9, 11, 13, 15], "beam/high over each")
	_eq(SegaActivator.beam_at(Vector3(0.5, 0.4, 0.0)), 4, "beam/the third is to the right")
	_eq([SegaActivator.beam_at(_over(2, 1.2, 0.2)), SegaActivator.beam_at(_over(2, 1.2, 0.9)), SegaActivator.beam_at(_over(2, 0.01))], [-1, -1, -1], "beam/none in the middle, past the ring, or on it")


func _rom(devices: String) -> PackedByteArray:
	var rom := PackedByteArray()
	rom.resize(0x8000)
	for at: Array in [[0x100, "SEGA GENESIS"], [0x190, devices]]:
		var text := str(at[1]).to_ascii_buffer()
		for i in text.size():
			rom[int(at[0]) + i] = text[i]
	return rom


func _write(called: String, data: PackedByteArray) -> String:
	var path := "%s/%s" % [DIR, called]
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(data)
	f.close()
	return path


func _header() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var made: Array[String] = []
	made.append(_write("with.md", _rom("J6L")))
	_ok(SegaActivator.game_reads_it(made[0]), "header/a game with the letter")
	made.append(_write("without.md", _rom("J6")))
	_ok(not SegaActivator.game_reads_it(made[1]), "header/and one without")
	var rom := _rom("JL")
	var smd := PackedByteArray()
	smd.resize(512)
	for block in 2:
		for half in 2:
			for i in 0x2000:
				smd.append(rom[block * 0x4000 + i * 2 + (1 - half)])
	made.append(_write("with.smd", smd))
	_ok(SegaActivator.game_reads_it(made[2]), "header/an interleaved dump")
	var zip := ZIPPacker.new()
	made.append(DIR + "/with.zip")
	zip.open(made[3])
	zip.start_file("game.md")
	zip.write_file(rom)
	zip.close_file()
	zip.close()
	_ok(SegaActivator.game_reads_it(made[3]), "header/one in a .zip")
	made.append(_write("other.bin", "Lorem ipsum L".repeat(200).to_ascii_buffer()))
	_ok(not SegaActivator.game_reads_it(made[4]) and not SegaActivator.game_reads_it(DIR + "/none.md"), "header/no Genesis game, no file")
	for path in made:
		DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(DIR)


func _as_pad() -> void:
	var got: Array = []
	for panel in 8:
		got.append([SegaActivator.as_pad(1 << (panel * 2)), SegaActivator.as_pad(2 << (panel * 2))])
	var want: Array = []
	for b: int in [ControllerBindings.JOYPAD_UP, ControllerBindings.JOYPAD_B, ControllerBindings.JOYPAD_RIGHT, ControllerBindings.JOYPAD_Y,
			ControllerBindings.JOYPAD_DOWN, ControllerBindings.JOYPAD_Y, ControllerBindings.JOYPAD_LEFT, ControllerBindings.JOYPAD_A]:
		want.append([1 << b, 1 << b])
	_eq(got, want, "pad/each panel is its button, low or high")
	_eq(SegaActivator.as_pad(_bits([7, 11])), 1 << ControllerBindings.JOYPAD_START, "pad/4 and 6 together are START")
	_eq(SegaActivator.as_pad(_bits([6, 11])), 1 << ControllerBindings.JOYPAD_Y, "pad/one low and one high are not")
	_eq(SegaActivator.as_beams(_bits([ControllerBindings.JOYPAD_UP, ControllerBindings.JOYPAD_A])), _bits([0, 14]), "pad/a held one's buttons are its panels")
	_eq(SegaActivator.as_beams(_bits([ControllerBindings.JOYPAD_UP, ControllerBindings.JOYPAD_L])), 1 << 1, "pad/and high ones with L")


func _ring() -> void:
	var ring := await _put(ACTIVATOR.instantiate() as Node3D, Vector3(0, 0.015, 0)) as SegaActivator
	var body := ring.find_child("Body", true, false) as MeshInstance3D
	var box := body.global_transform * body.get_aabb()
	_ok(absf(box.position.y) < 0.002 and absf(box.size.x - 1.104) < 0.004, "ring/the model stands on the floor, 1.1 m across", str(box))
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space := ring.get_world_3d().direct_space_state
	var hit := 0
	for i in 8:
		var anchor := ring.find_child("Panel%dAnchor" % (i + 1), true, false) as Node3D
		var q := PhysicsRayQueryParameters3D.create(anchor.global_position + Vector3.UP * 0.2, anchor.global_position + Vector3.DOWN * 0.02, ring.collision_layer)
		hit += int(space.intersect_ray(q).get("collider") == ring)
		_eq(SegaActivator.beam_at(anchor.global_position + Vector3.UP * 0.4), i * 2, "ring/panel %d is where the model has it" % (i + 1)) if i in [1, 4] else null
	_eq(hit, 8, "ring/something solid under each panel")
	var mid := PhysicsRayQueryParameters3D.create(Vector3(0, 0.5, 0), Vector3(0, -0.5, 0), ring.collision_layer)
	_ok(space.intersect_ray(mid).get("collider") != ring, "ring/nothing in the middle")
	await _clear()


func _port() -> void:
	var ring := await _put(ACTIVATOR.instantiate() as Node3D, Vector3(2, 0.015, 0)) as SegaActivator
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = "genesis"
	sys.core_start_stand_in = func() -> void: pass
	await _put(sys, Vector3(0, 1, 0))
	sys.restore_controller_plug(0, ring.get_plug())
	await get_tree().create_timer(0.4).timeout
	var ports := sys.controller_ports()
	ports.controller_info = [{"port": 0, "controllers": [{"name": "MD Joypad 3 Button", "id": 257}, {"name": "MD Activator", "id": 1537}]}]
	_eq(ports.core_device_id(ring.get_plug().device_type, 0, RetroSystem.device_names_of(ring.get_plug())), 257, "port/a three-button pad to a game that does not know it")
	var hand := Node3D.new()
	await _put(hand, ring.global_position + _over(3, 1.3))
	ring.set_hands([hand] as Array[Node3D])
	await get_tree().process_frame
	await get_tree().process_frame
	_eq(ring.last_sent["btn"], 1 << ControllerBindings.JOYPAD_RIGHT, "port/a hand over the third is RIGHT")
	ring.set_reads_panels(true)
	_eq(ports.core_device_id(ring.get_plug().device_type, 0, RetroSystem.device_names_of(ring.get_plug())), 1537, "port/the Activator to one that does")
	ring._send_joypad(0, 0, 0, 0, 0)
	_eq(ring.last_sent["btn"], 1 << 5, "port/and the hand the third's high")
	hand.global_position.y += 5.0
	ring._send_joypad(0, 0, 0, 0, 0)
	_eq(ring.last_sent["btn"], 0, "port/lifted away, nothing")
	await _clear()


func _saved_room() -> void:
	await _put(ACTIVATOR.instantiate() as Node3D, Vector3(1, 0.015, 0))
	var saves := ScenePersistence.new(ROOM)
	saves.save_slot(self, "a")
	ScenePersistence.flush_pending_writes()
	for i in 10:
		await get_tree().process_frame
	await _clear()
	saves.load_slot_async(self, "a")
	await get_tree().create_timer(3.0).timeout
	var back := 0
	for n: Node in get_tree().get_nodes_in_group("spawned"):
		_spawned.append(n)
		back += int(n is SegaActivator)
	_eq(back, 1, "save/it comes back")
	saves.delete_slot("a")
	await _clear()
