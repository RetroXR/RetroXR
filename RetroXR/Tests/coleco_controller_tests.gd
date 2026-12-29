## The ColecoVision's special controllers: the Super Action Controller, the steering wheel and its pedal, the Roller
## Controller. What every ConsoleController kind shares is console_controller_tests'.
##
##     "$godot" --headless --path RetroXR res://Tests/coleco_controller_tests.tscn
##
## pulses/  the mouse counts the core makes a number of pulses of, by its own arithmetic.
## option/  the core's spinner option follows what is in port 1.
## action/  the Super Action Controller's keys, triggers and roller.
## wheel/   the wheel turns with no stops; the pedal in its well, on the floor, pressed, saved.
## roller/  the ball, the switch, both leads, the pads in its sockets, saved.
##
## Exits 0 when everything passes, 1 otherwise.
extends "res://Tests/test_suite.gd"

const EXPECTED_CASES := 48
const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const PAD := preload("res://Scenes/Objects/controllers/retro_controller.tscn")
const ROOM := "__coleco_controller_tests"
const HAND_SRC := """extends Node3D
var inputs := {}
func get_float(n: String) -> float: return float(inputs.get(n, 0.0))
func get_vector2(n: String) -> Vector2: return inputs.get(n, Vector2.ZERO)
"""
## Stands in for the core: what each port was last told, and the mouse's travel.
const LIB_SRC := """extends Libretro
var pads := {}
var mouse := Vector2i.ZERO
@warning_ignore("native_method_override")
func SetJoypadState(p: int, b: int, lx: int, ly: int, rx: int, ry: int) -> void: pads[p] = [b, lx, ly, rx, ry]
@warning_ignore("native_method_override")
func SetMouseState(_p: int, x: int, y: int, _b: int) -> void: mouse += Vector2i(x, y)
"""

var _spawned: Array = []
var _hand_script := GDScript.new()


func _ready() -> void:
	suite_tag = "coleco_controller"
	get_tree().create_timer(200.0).timeout.connect(func() -> void:
		print("[coleco_controller] FAIL  timed out")
		get_tree().quit(1))
	_hand_script.source_code = HAND_SRC
	_hand_script.reload()
	_arithmetic()
	await _option()
	await _action()
	await _wheel()
	await _roller()
	await _saved_room()
	_eq(_case_count(), EXPECTED_CASES, "suite/every case ran")
	_finish()


func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().process_frame


func _secs(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _put(node: Node3D, at: Vector3) -> Node3D:
	node.position = at
	if node is RigidBody3D:
		(node as RigidBody3D).freeze = true
	add_child(node)
	_spawned.append(node)
	await _wait(6)
	return node


func _clear() -> void:
	for n: Variant in _spawned:
		if is_instance_valid(n):
			(n as Node).queue_free()
	_spawned.clear()
	await _wait(20)


func _make(kind: String, at := Vector3(0.5, 1.0, 0.5)) -> ConsoleController:
	return await _put(ConsoleController.make(kind), at) as ConsoleController


func _console() -> RetroSystem:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = "colecovision"
	sys.core_start_stand_in = func() -> void: pass
	return await _put(sys, Vector3(0, 1, 0)) as RetroSystem


func _seated(kind: String, port := 0) -> ConsoleController:
	var pad := await _make(kind)
	var sys := await _console()
	sys.restore_controller_plug(port, pad.get_plug())
	await _secs(0.4)
	return pad


func _hand_node() -> Node3D:
	var hand := Node3D.new()
	hand.set_script(_hand_script)
	return await _put(hand, Vector3(5, 5, 5)) as Node3D


func _tip(hand: Node3D, at: Vector3) -> void:
	hand.global_position += at - PokeTip._tip_of_now(hand)


func _bit(b: int) -> int:
	return 1 << b


## gearcoleco's Input::ReadInput as the BIOS calls it: two reads by the scan, then its interrupt routine's, each of
## which counts one while there is a quarter to take.
func _core_pulses(count: int) -> int:
	var out := 0
	for i in 2:
		count -= count / 4
	for i in 200:
		var rel := count / 4
		count -= rel
		out += signi(rel)
	return out


func _arithmetic() -> void:
	var got: Array = []
	var want: Array = []
	for n in range(-12, 13):
		got.append(_core_pulses(ConsoleController.mouse_for(n)))
		want.append(n)
	_eq(got, want, "pulses/the core makes just as many of them")


func _option() -> void:
	var wants := {"coleco_super_action": "Super Action Controller", "coleco_wheel": "Wheel Controller", "coleco_roller": "Roller Controller"}
	for kind: String in wants:
		var pad := await _seated(kind)
		var sys := pad.get_connected_system()
		_eq(sys.all_forced_options("gearcoleco").get("gearcoleco_spinners"), wants[kind], "option/%s in port 1" % kind)
		_ok(not sys.all_forced_options("bluemsx").has("gearcoleco_spinners"), "option/%s: no other core is told" % kind)
		pad.get_plug().drop()
		await _secs(0.3)
		_ok(not sys.all_forced_options("gearcoleco").has("gearcoleco_spinners"), "option/%s out: the player's own" % kind)
		await _clear()
	var second := await _seated("coleco_super_action", 1)
	_ok(not second.get_connected_system().all_forced_options("gearcoleco").has("gearcoleco_spinners"), "option/in port 2 the core reads no spinner")
	await _clear()


func _action() -> void:
	var pad := await _seated("coleco_super_action")
	var lib: Variant = _lib(pad.get_connected_system())
	pad.set_process(false)
	for row: Array in [[ConsoleController._L2, 0, ConsoleController._B, 0], [ConsoleController._R2, 0, ConsoleController._A, 0],
			[ConsoleController._L, 4, -1, 32767], [ConsoleController._R, 3, -1, 32767]]:
		pad._send_joypad(_bit(row[0]), 0, 0, 0, 0)
		var got: Array = lib.pads[0]
		_eq([got[0], got[row[1]] if row[1] > 0 else 0], [_bit(row[2]) if row[2] >= 0 else 0, row[3]], "action/a hand's %d is its trigger" % row[0])
	pad._send_joypad(0, 0, 0, 0, 0)
	pad._deliver_joypad({"btn": _bit(16) | _bit(ConsoleController._START), "alx": 0, "aly": 0, "arx": 0, "ary": 0})
	_eq(lib.pads[0], [_bit(ConsoleController._START), 0, 32767, 0, 0], "action/9 and * as the core has them")
	pad._send_joypad(0, 0, -30000, 0, 0)
	_eq(lib.pads[0], [_bit(ConsoleController._UP), 0, 0, 0, 0], "action/the stick is the four ways")
	pad.set_process(true)
	var hand := await _hand_node()
	pad.set_hands([hand] as Array[Node3D])
	var roller: ControlHandles.Handle = pad.get("_by_node")["Roller"]
	var top := roller.node.global_position + Vector3.UP * roller.radius
	lib.mouse = Vector2i.ZERO
	for i in 12:
		_tip(hand, top + Vector3(-0.006 + 0.001 * i, 0, 0))
		await _wait(1)
	await _wait(20)
	_ok(roller.angle > 0.4 and lib.mouse.x > 0 and lib.mouse.y == 0, "action/a finger over the roller to the right turns it so", "%s rad, %s" % [roller.angle, lib.mouse])
	await _clear()


func _wheel() -> void:
	var pad := await _seated("coleco_wheel") as ColecoWheel
	var lib: Variant = _lib(pad.get_connected_system())
	var pedal := pad.pedal()
	_ok(pedal != null and pad.pedal_in_well(), "wheel/its pedal comes in the well")
	if pedal == null:
		return
	var cap := pedal.find_child("PedalCap", true, false) as Node3D
	var well := pad.find_child("WellAnchor", true, false) as Node3D
	_ok(cap.global_position.distance_to(well.global_position) < 0.12, "wheel/and lies where the model has it", str(cap.global_position.distance_to(well.global_position)))
	var shift := pad.get("_pad_zone") as Node3D
	_ok((shift.global_transform * (ColecoWheel.PAD_KEYS * 0.001)).distance_to(well.global_position) < 0.0005, "wheel/a hand controller in the well has its key pad on the mark")
	var hand := await _hand_node()
	pad.set_hands([hand] as Array[Node3D])
	var wheel: ControlHandles.Handle = pad.get("_by_node")["Wheel"]
	var hub := wheel.frame() * wheel.rest.origin
	_tip(hand, hub + Vector3(wheel.ring, 0, 0))
	await _wait(2)
	hand.get("inputs")["grip"] = 1.0
	await _wait(2)
	lib.mouse = Vector2i.ZERO
	for i in 60:
		_tip(hand, hub + Vector3(wheel.ring, 0, 0).rotated(wheel.axis.normalized(), -TAU * 1.25 * (i + 1) / 60.0))
		await _wait(1)
	_ok(absf(wheel.angle - TAU * 1.25) < 0.1, "wheel/a hand turns it past a full turn", str(wheel.angle))
	_ok(lib.mouse.x > 0 and lib.mouse.y == 0, "wheel/and right is right to the core", str(lib.mouse))
	hand.get("inputs")["trigger"] = 1.0
	await _wait(3)
	_eq(lib.pads[0][0], _bit(ConsoleController._B), "wheel/that hand's trigger is the gas")
	hand.get("inputs").clear()
	await _wait(4)
	var was := wheel.angle
	await _wait(20)
	_ok(absf(wheel.angle - was) < 0.001, "wheel/let go, it stays")
	(pad.get("_pedal_zone") as XRToolsSnapZone).drop_object()
	await _wait(2)
	pedal.freeze = true
	pedal.global_transform = Transform3D(Basis.IDENTITY, Vector3(0.5, 0.031, 1.0))
	_ok(not pad.pedal_in_well(), "wheel/the pedal lifts out")
	pedal.set_hands([hand] as Array[Node3D])
	_tip(hand, Vector3(5, 5, 5))
	await _wait(5)
	_eq(lib.pads[0][0], 0, "wheel/nothing on it, no gas")
	var box := ControlPoke.box_of(cap)
	_tip(hand, cap.global_transform * box.get_center())
	await _wait(6)
	_eq(lib.pads[0][0], _bit(ConsoleController._B), "wheel/pressed on the floor, it is the gas")
	await _secs(0.3)
	var pivot := pedal.find_child("PedalCapPivot", true, false) as Node3D
	_ok(rad_to_deg((pedal.get("_cap_rest") as Basis).get_rotation_quaternion().angle_to(pivot.basis.get_rotation_quaternion())) > 8.0, "wheel/and goes down")
	var low := INF
	for m: Node in pedal.find_children("*", "MeshInstance3D", true, false):
		var mesh := m as MeshInstance3D
		for v: Vector3 in mesh.mesh.get_faces():
			low = minf(low, (mesh.global_transform * v).y)
	_ok(absf(low) < 0.004, "wheel/it stands on the floor", str(low))
	var cable: Node = pad.get("_pedal_cable")
	pad.queue_free()
	await _wait(3)
	_ok(not is_instance_valid(pedal) and not is_instance_valid(cable), "wheel/they go together")
	await _clear()


## A generic pad with its plug in the Roller's socket.
func _pad_in(roller: ColecoRoller, i: int) -> RetroController:
	var pad := PAD.instantiate() as RetroController
	pad.systemid = "colecovision"
	await _put(pad, Vector3(-0.5 - 0.3 * i, 1.0, 0.6))
	roller.restore_pad(i, pad)
	await _secs(0.3)
	return pad


func _roller() -> void:
	var pad := await _seated("coleco_roller") as ColecoRoller
	var off := 0.0
	for i in [1, 2]:
		var rest := pad.get_node("PadWell%d" % i) as Node3D
		var mark := pad.find_child("Well%dAnchor" % i, true, false) as Node3D
		off = maxf(off, (rest.global_transform * (ColecoWheel.PAD_KEYS * 0.001)).distance_to(mark.global_position))
	_ok(off < 0.0005, "roller/a hand controller in a well has its key pad on the mark", str(off))
	var sys := pad.get_connected_system()
	var lib: Variant = _lib(sys)
	pad.set_process(false)
	var ball: ControlHandles.Handle = pad.get("_by_node")["Ball"]
	pad.set("_since", 1.0)
	ball.roll = Vector2(0.006, 0.004)
	pad._send_joypad(0, 0, 0, 0, 0)
	_eq(lib.mouse, Vector2i(ConsoleController.mouse_for(3), 0), "roller/with one lead in, the ball's sideways roll only")
	pad.restore_second_lead(sys, 1)
	await _secs(0.4)
	_eq([sys.cabinet_port_of_plug(pad.get_plug()), pad.second_port(), pad.get_port_index()], [0, 1, 0], "roller/both leads in, and it is still on port 1")
	pad.set("_count", Vector2.ZERO)
	pad.set("_since", 1.0)
	lib.mouse = Vector2i.ZERO
	ball.roll = Vector2(0.006, 0.004)
	pad._send_joypad(0, 0, 0, 0, 0)
	_eq(lib.mouse, Vector2i(ConsoleController.mouse_for(3), ConsoleController.mouse_for(2)), "roller/then both ways")
	ball.roll = Vector2.ZERO
	pad._send_joypad(_bit(ConsoleController._B) | _bit(ConsoleController._Y), 0, 0, 0, 0)
	_eq([lib.pads[0][0], lib.pads[1][0]], [_bit(ConsoleController._B), _bit(ConsoleController._A)], "roller/the left pair is player 1's, the right player 2's")
	var one := await _pad_in(pad, 0)
	var two := await _pad_in(pad, 1)
	_eq([pad.pad_in(0), pad.pad_in(1)], [one, two], "roller/a pad in each socket")
	_eq([one.get_port_index(), two.get_port_index()], [0, 1], "roller/is on that port")
	_eq(sys.controller_ports().controllers[0], pad, "roller/which the Roller still holds")
	one.set_process(false)
	two.set_process(false)
	one._deliver_joypad({"btn": _bit(ConsoleController._START), "alx": 0, "aly": 0, "arx": 0, "ary": 0})
	two._deliver_joypad({"btn": _bit(ConsoleController._SEL), "alx": 0, "aly": 0, "arx": 0, "ary": 0})
	pad._send_joypad(_bit(ConsoleController._B), 0, 0, 0, 0)
	_eq([lib.pads[0][0], lib.pads[1][0]], [_bit(ConsoleController._START) | _bit(ConsoleController._B), _bit(ConsoleController._SEL)], "roller/and is heard beside its buttons")
	_eq(sys.filter_port_input(0, {"btn": 0, "alx": 0, "aly": 0, "arx": 0, "ary": 0})["btn"], _bit(ConsoleController._B), "roller/a pad let go leaves the Roller's button down")
	pad.set_switch("Switch", 1.0)
	lib.mouse = Vector2i.ZERO
	pad.set("_count", Vector2.ZERO)
	ball.roll = Vector2(0.01, 0.0)
	pad._send_joypad(0, 0, 0, 0, 0)
	_eq([lib.pads[0][0], lib.pads[1][0]], [_bit(ControllerBindings.JOYPAD_RIGHT), _bit(ConsoleController._SEL)], "roller/at JOYSTICK the ball is player 1's stick")
	pad.set_switch("Switch", 0.5)
	pad._send_joypad(0, 0, 0, 0, 0)
	_eq(lib.pads[0][0], 0, "roller/at CARTRIDGE it is nothing")
	(pad.get("_sockets")[0] as XRToolsSnapZone).drop_object()
	await _wait(3)
	_eq([one.get_connected_system(), one.get_port_index(), two.get_port_index()], [null, -1, 1], "roller/a pad pulled is on no port, the other stays")
	pad.get_plug().drop()
	await _wait(4)
	_eq([two.get_connected_system(), sys.controller_ports().input_filters.size()], [null, 0], "roller/its lead out, so is its pad")
	await _clear()


func _saved_room() -> void:
	var sys := await _console()
	sys.add_to_group("spawned")
	var roller := await _make("coleco_roller") as ColecoRoller
	sys.restore_controller_plug(0, roller.get_plug())
	roller.restore_second_lead(sys, 1)
	roller.set_switch("Switch", 1.0)
	await _pad_in(roller, 1)
	var wheel := await _make("coleco_wheel", Vector3(1.5, 1.0, 0.5)) as ColecoWheel
	(wheel.get("_pedal_zone") as XRToolsSnapZone).drop_object()
	wheel.pedal().freeze = true
	wheel.pedal().global_position = Vector3(1.5, 0.5, 1.2)
	await _make("coleco_wheel", Vector3(2.3, 1.0, 0.5))
	await _wait(5)
	var saves := ScenePersistence.new(ROOM)
	saves.save_slot(self, "a")
	ScenePersistence.flush_pending_writes()
	await _wait(10)
	await _clear()
	saves.load_slot_async(self, "a")
	await _secs(5.0)
	var got := {"in": 0, "out": 0}
	var back: ColecoRoller = null
	for n: Node in get_tree().get_nodes_in_group("spawned"):
		_spawned.append(n)
		if n is ColecoRoller:
			back = n
		elif n is ColecoWheel:
			got["in" if (n as ColecoWheel).pedal_in_well() else "out"] += 1
	_eq(got, {"in": 1, "out": 1}, "save/a pedal in its well and one on the floor")
	_ok(back != null and back.mode() == ColecoRoller.JOYSTICK and back.get_port_index() == 0 and back.second_port() == 1, "save/the Roller's switch and both leads")
	_ok(back != null and back.pad_in(0) == null and back.pad_in(1) != null and back.pad_in(1).get_port_index() == 1, "save/and the pad in its socket")
	saves.delete_slot("a")
	await _clear()


## The console's own core node, listening. Only untyped calls reach it: a plain pad's own frame does not.
func _lib(sys: RetroSystem) -> Object:
	var script := GDScript.new()
	script.source_code = LIB_SRC
	script.reload()
	var lib := sys.get_libretro_node() as Object
	lib.set_script(script)
	return lib
