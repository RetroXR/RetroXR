## Jump Pack self-tests — the pack is seen to buzz while its motor runs, headless.
##
##     "$godot" --headless --path RetroXR res://Tests/jump_pack_tests.tscn
##     "$godot" --headless --path RetroXR res://Tests/jump_pack_tests.tscn -- --only=rumble
##
## Exits 0 when everything passes, 1 otherwise.
##
## The core's rumble reaches a pad through SystemPorts.on_rumble -> set_rumble;
## the pad hands it to what is in its expansion slots (VmuPort.set_rumble), and a
## Jump Pack there shakes its shell (the stand-in's parts, or a dressing's Shell,
## named in shake_nodes). The pack's body never moves: only its drawing.
extends "res://Tests/test_suite.gd"

const PACK := preload("res://Scenes/Objects/controllers/dreamcast/jump_pack.tscn")
const CARD := preload("res://Scenes/Objects/controllers/dreamcast/vmu_card.tscn")
const PAD := preload("res://Scenes/Objects/controllers/retro_controller.tscn")
const RECEIVER := preload("res://Scenes/Objects/controllers/pad_receiver.tscn")

var _only := ""


func _ready() -> void:
	suite_tag = "jump_pack"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			_only = arg.substr(7)
	get_tree().create_timer(60.0).timeout.connect(func() -> void:
		print("[jump_pack] TIMEOUT")
		get_tree().quit(1))
	if _wants("rumble"):
		await _test_rumble()
	if _wants("loose"):
		await _test_loose()
	if _wants("dressed"):
		await _test_dressed()
	if _wants("receiver"):
		await _test_receiver()
	_finish()


func _wants(group: String) -> bool:
	return _only.is_empty() or _only == group


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _pad() -> Node3D:
	var pad := PAD.instantiate() as Node3D
	add_child(pad)
	return pad


## The largest distance any of the pack's shaken parts stands from where it rests.
func _moved(pack: Node3D, rest: Dictionary) -> float:
	var far := 0.0
	for path: NodePath in rest:
		far = maxf(far, (pack.get_node(path) as Node3D).position.distance_to(rest[path]))
	return far


func _rest_of(pack: Node3D) -> Dictionary:
	var out := {}
	for path: NodePath in pack.get("shake_nodes"):
		var node := pack.get_node_or_null(path) as Node3D
		if node != null:
			out[path] = node.position
	return out


func _test_rumble() -> void:
	var pad := _pad()
	var pack := PACK.instantiate() as JumpPack
	add_child(pack)
	await _frames(3)
	var rest := _rest_of(pack)
	_ok(rest.size() == 4, "rumble/the stand-in shakes its four parts", str(rest.size()))
	pad.call("restore_vmu", pack, 1)
	await _frames(30)
	_ok(pack.seated_slot() == 1, "rumble/seated in slot 2")
	# Relative to the pad: nothing here holds the pad up, and it falls with the pack in it.
	var body_at := pad.global_transform.affine_inverse() * pack.global_position

	pad.call("set_rumble", 0.0, 1.0)
	await _frames(3)
	_ok(is_equal_approx(pack.rumble_level(), 1.0), "rumble/the pad hands its rumble to the pack", str(pack.rumble_level()))
	var far := 0.0
	for i in 6:
		await _frames(1)
		far = maxf(far, _moved(pack, rest))
	_ok(far > 0.00005 and far <= JumpPack.SHAKE_AMPLITUDE * 1.5,
		"rumble/its parts buzz, by no more than the amplitude", "%.3f mm" % (far * 1000.0))
	var drift := (pad.global_transform.affine_inverse() * pack.global_position).distance_to(body_at)
	_ok(drift < 1e-5, "rumble/and its body does not move in the pad", "%.4f mm" % (drift * 1000.0))

	pad.call("set_rumble", 0.25, 0.0)
	await _frames(2)
	_ok(is_equal_approx(pack.rumble_level(), 0.25), "rumble/the weak motor alone counts too")

	pad.call("set_rumble", 0.0, 0.0)
	await _frames(2)
	_ok(pack.rumble_level() == 0.0 and _moved(pack, rest) < 1e-7,
		"rumble/stopped, every part is back where it rests", "%.4f mm" % (_moved(pack, rest) * 1000.0))

	# Pulled out mid-buzz: still at once, and a pad's later rumble no longer reaches it.
	pad.call("set_rumble", 0.0, 1.0)
	await _frames(2)
	var zone := pad.get_node_or_null("VmuSlot2") as XRToolsSnapZone
	_ok(zone != null, "rumble/the pad's second socket is there")
	if zone != null:
		zone.drop_object()
		await _frames(2)
		_ok(pack.seated_slot() == -1 and pack.rumble_level() == 0.0 and _moved(pack, rest) < 1e-7,
			"rumble/pulled out, it stops and settles")
		pad.call("set_rumble", 0.0, 1.0)
		await _frames(2)
		_ok(pack.rumble_level() == 0.0, "rumble/and a pad it has left no longer buzzes it")
	pad.call("set_rumble", 0.0, 0.0)
	pad.queue_free()
	pack.queue_free()
	await _frames(2)


func _test_loose() -> void:
	var pack := PACK.instantiate() as JumpPack
	add_child(pack)
	await _frames(2)
	pack.set_rumble_level(1.0, 1.0)
	await _frames(2)
	_ok(pack.rumble_level() == 0.0, "loose/a pack in no slot has no motor running")
	# A card in the other slot is passed over: it has no motor.
	var pad := _pad()
	var card := CARD.instantiate() as Node3D
	add_child(card)
	await _frames(3)
	pad.call("restore_vmu", card, 0)
	pad.call("restore_vmu", pack, 1)
	await _frames(2)
	pad.call("set_rumble", 0.5, 0.5)
	await _frames(2)
	_ok(is_equal_approx(pack.rumble_level(), 0.5) and not card.has_method("set_rumble_level"),
		"loose/beside a card, only the pack takes the rumble")
	pad.call("set_rumble", 0.0, 0.0)
	for z in ["VmuSlot1", "VmuSlot2"]:
		var zone := pad.get_node_or_null(z) as XRToolsSnapZone
		if zone != null:
			zone.drop_object()
	await _frames(2)
	pad.queue_free()
	card.queue_free()
	pack.queue_free()
	await _frames(2)


## A dressing hides the stand-in and names its own shell: that is what shakes.
func _test_dressed() -> void:
	var pack := PACK.instantiate() as JumpPack
	var shell := Node3D.new()
	shell.name = "Shell"
	pack.add_child(shell)
	pack.shake_nodes = [^"Shell"]
	add_child(pack)
	var pad := _pad()
	await _frames(3)
	pad.call("restore_vmu", pack, 0)
	await _frames(2)
	var body := pack.get_node("Body") as Node3D
	var body_at := body.position
	pad.call("set_rumble", 1.0, 1.0)
	var far := 0.0
	for i in 6:
		await _frames(1)
		far = maxf(far, shell.position.length())
	_ok(far > 0.00005, "dressed/the dressing's shell buzzes", "%.3f mm" % (far * 1000.0))
	_ok(body.position == body_at, "dressed/and the hidden stand-in is left alone")
	pad.call("set_rumble", 0.0, 0.0)
	await _frames(2)
	_ok(shell.position == Vector3.ZERO, "dressed/stopped, the shell is back on its origin")
	var zone := pad.get_node_or_null("VmuSlot1") as XRToolsSnapZone
	if zone != null:
		zone.drop_object()
	await _frames(2)
	pad.queue_free()
	pack.queue_free()
	await _frames(2)


## A gamepad's dongle has the same slots and hands its rumble on the same way.
func _test_receiver() -> void:
	var rx := RECEIVER.instantiate() as Node3D
	add_child(rx)
	var pack := PACK.instantiate() as JumpPack
	add_child(pack)
	await _frames(4)
	_ok(int(rx.call("vmu_slot_count")) == 2, "receiver/the dongle has two slots")
	rx.call("restore_vmu", pack, 1)
	await _frames(2)
	rx.call("set_rumble", 0.0, 0.8)
	await _frames(2)
	_ok(is_equal_approx(pack.rumble_level(), 0.8), "receiver/its rumble reaches a pack in its slot")
	rx.call("set_rumble", 0.0, 0.0)
	await _frames(2)
	_ok(pack.rumble_level() == 0.0, "receiver/and stops it")
	for z in ["VmuSlot1", "VmuSlot2"]:
		var zone := rx.get_node_or_null(z) as XRToolsSnapZone
		if zone != null:
			zone.drop_object()
	await _frames(2)
	rx.queue_free()
	pack.queue_free()
	await _frames(2)
