## The Casio Loopy's stand-ins: the console, its gamepad, its mouse, its cartridge's size, a 24 V
## adapter (docs/dev/loopy.md).
##
##     "$godot" --headless --path RetroXR res://Tests/loopy_tests.tscn
extends "res://Tests/anchored_console_suite.gd"

const PAD := "res://Scenes/Objects/controllers/casio/loopy_controller.tscn"
const MOUSE := preload("res://Scenes/Objects/peripherals/console_mouse.tscn")


func _checks() -> void:
	suite_tag = "loopy"
	systemid = "loopy"
	model_row = "loopy_primitive"
	cases = 31
	_registry(["Casio Loopy", "Loopy Controller", "Loopy Mouse", "Loopy AC Adapter (24 V)", "Composite Cable"], "loopy_ac_adapter")
	_eq(Connectors.controller_port_of(systemid), "loopy_controller", "registry/its port is its own")
	await _body(LoopyBody.make(LoopyBody.CONSOLE), ["Case", "PowerLamp", "CassetteLidPivot", "CassetteLid", "Button_Eject", "Button_Reset", "Button_Open",
		"Button_Cutter", "Switch_Power", "Knob_Contrast", "Door", "CartAnchor", "ControlAnchor", "PowerAnchor", "SealOutAnchor", "AudioLeftAnchor",
		"AudioRightAnchor", "VideoAnchor"], Vector3(-147.7, 0.5, -111.6), Vector3(148.2, 73.1, 110.35), 2600)
	await _body(LoopyBody.make(LoopyBody.PAD), ["Body", "DPad", "Button_A", "Button_B", "Button_C", "Button_D", "Button_Start", "Shoulder_L", "Shoulder_R",
		"CordExit"], Vector3(-68.7, -67.0, 0.0), Vector3(68.7, 7.5, 21.5), 1800)
	await _clear()

	var sys := await _console()
	var model := sys.get_model() as RetroSystemModelLoopy
	_ok(model != null, "system/a Loopy wears it")
	if model == null:
		return
	_sockets(sys, model)
	_lamp(model)
	var knob := model.part("Switch_Power")
	var rest := model.place_of(knob)
	model.on_power_on()
	await _wait(5)
	_ok((model.place_of(knob) - rest).distance_to(Vector3(0.0, 0.0, -0.0032)) < 0.0003, "system/POWER slides 3.2 mm back for ON", str(model.place_of(knob) - rest))
	model.on_power_off()
	var lid := model.part("CassetteLidPivot")
	var cart := await _media_seat(sys, model, "A.bin", Vector3.UP, Vector3.BACK)
	_ok(model.lid_is_down() and absf(lid.rotation_degrees.x - 88.0) < 0.5, "system/its lid is down under the cartridge", str(lid.rotation_degrees))
	var out := model.eject_cartridge(sys.get_node("CartridgeSlot") as XRToolsSnapZone)
	await _secs(0.8)
	_ok(out == cart and not model.lid_is_down() and absf(lid.rotation_degrees.x) < 0.5, "system/EJECT lifts it out and the lid shuts", str(lid.rotation_degrees))
	_eq(sys.all_forced_options("gloopy").get("loopy_input_device", ""), "", "mouse/nothing is pinned for an empty port")

	var pad := await _pad_checks(sys, PAD, {"Button_A": ControllerBindings.JOYPAD_B, "Button_B": ControllerBindings.JOYPAD_A,
		"Button_C": ControllerBindings.JOYPAD_Y, "Button_D": ControllerBindings.JOYPAD_X, "Button_Start": ControllerBindings.JOYPAD_START,
		"Shoulder_L": ControllerBindings.JOYPAD_L, "Shoulder_R": ControllerBindings.JOYPAD_R})
	_eq(sys.all_forced_options("gloopy").get("loopy_input_device", ""), "", "mouse/nor for the gamepad")
	_rocks(pad)
	_ok(int(LoopyController.plug()["tris"]) < 500, "pad/its plug is cheap", str(LoopyController.plug()["tris"]))

	var port := sys.get_node("ControllerPort1") as XRToolsSnapZone
	port.drop_object()
	await _secs(0.3)
	(pad.call("get_plug") as Node3D).global_position = Vector3(0.0, 1.0, 0.9)
	var mouse := MOUSE.instantiate() as ConsoleMouse
	mouse.kind = "loopy"
	await _put(mouse, Vector3(0.3, 1.0, 0.4))
	port.pick_up_object(mouse.get("_cable_plug"))
	await _secs(0.4)
	_eq([sys.loopy_mouse_in(), sys.all_forced_options("gloopy").get("loopy_input_device", "")], [true, "mouse"], "mouse/Gloopy is told of the mouse")
	_eq(sys.all_forced_options("other_core").get("loopy_input_device", ""), "", "mouse/no other core is")
	port.drop_object()
	await _secs(0.3)
	_ok(not sys.loopy_mouse_in() and sys.all_forced_options("gloopy").get("loopy_input_device", "") == "", "mouse/pulled, nothing is pinned")


## Pressed UP, the disc's far edge goes into the face; pressed RIGHT, its right edge.
func _rocks(pad: AnimatedController) -> void:
	var entry: Dictionary = pad.get("_dpad")
	var disc := entry["node"] as Node3D
	var far := pad.global_basis.inverse() * (disc.global_basis * Vector3(0.0, 0.016, 0.0))
	pad.get("_anim").animate(1 << ControllerBindings.JOYPAD_UP, Vector2.ZERO, Vector2.ZERO, 1.0)
	var up := pad.global_basis.inverse() * (disc.global_basis * Vector3(0.0, 0.016, 0.0)) - far
	pad.get("_anim").animate(1 << ControllerBindings.JOYPAD_RIGHT, Vector2.ZERO, Vector2.ZERO, 1.0)
	var right := pad.global_basis.inverse() * (disc.global_basis * Vector3(0.016, 0.0, 0.0)) - Vector3(0.016, 0.0, 0.0)
	_ok(far.z < -0.015 and up.y < -0.001 and right.y < -0.001, "pad/its disc rocks toward the edge that is pressed", "%s %s %s" % [far, up, right])
