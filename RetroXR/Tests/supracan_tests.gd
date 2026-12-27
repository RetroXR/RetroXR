## The Super A'Can's stand-ins: the console, its pad with the turbo switch, its cartridge's
## size, its adaptor (docs/dev/supracan.md).
##
##     "$godot" --headless --path RetroXR res://Tests/supracan_tests.tscn
extends "res://Tests/anchored_console_suite.gd"

const PAD := "res://Scenes/Objects/controllers/funtech/super_acan_controller.tscn"


func _checks() -> void:
	suite_tag = "supracan"
	systemid = "supracan"
	model_row = "supracan_primitive"
	cases = 28
	_registry(["Super A'Can", "Super A'Can Controller", "Super A'Can AC Adaptor", "Composite Cable"], "supracan_ac_adapter")
	_eq(Connectors.controller_port_of(systemid), "supracan_controller", "registry/its port is its own: no Atari or Sega pad fits")
	await _body(SuperACanBody.make(SuperACanBody.CONSOLE), ["Case", "PowerLamp", "SlotDoor", "PowerSlider", "EjectButton", "ResetButton",
		"CartridgeAnchor", "ControllerPort1", "ControllerPort2", "VideoOut", "AudioLeft", "AudioRight", "DCIn", "ExpansionPort"],
		Vector3(-110.2, 0.0, -115.7), Vector3(110.2, 71.0, 118.2), 1800)
	await _body(SuperACanBody.make(SuperACanBody.PAD), ["Shell", "DPad", "Select", "Start", "ShoulderL", "ShoulderR", "TurboSwitch", "CordExit"],
		Vector3(-79.0, -25.0, -53.0), Vector3(79.0, 3.1, 42.4), 1500)
	await _clear()

	var sys := await _console()
	var model := sys.get_model() as RetroSystemModelSuperACan
	_ok(model != null, "system/a Super A'Can wears it")
	if model == null:
		return
	_sockets(sys, model)
	_lamp(model)
	var knob := model.part("PowerSlider")
	var rest := model.place_of(knob)
	model.on_power_on()
	await _wait(5)
	_ok((model.place_of(knob) - rest).distance_to(Vector3(0.0, 0.0, -0.004)) < 0.0003, "system/POWER slides 4 mm back for ON", str(model.place_of(knob) - rest))
	model.on_power_off()
	var door := model.part("SlotDoorPivot")
	var cart := await _media_seat(sys, model, "A.bin", Vector3.UP, Vector3.BACK)
	_ok(model.door_is_down() and absf(door.rotation_degrees.x - 88.0) < 0.5, "system/its door is down under the cartridge", str(door.rotation_degrees))
	var out := model.eject_cartridge(sys.get_node("CartridgeSlot") as XRToolsSnapZone)
	await _secs(0.8)
	_ok(out == cart and not model.door_is_down() and absf(door.rotation_degrees.x) < 0.5, "system/EJECT lifts it out and the door shuts", str(door.rotation_degrees))

	var pad := await _pad_checks(sys, PAD, {"ButtonA": ControllerBindings.JOYPAD_B, "ButtonB": ControllerBindings.JOYPAD_A,
		"ButtonX": ControllerBindings.JOYPAD_Y, "ButtonY": ControllerBindings.JOYPAD_X, "Select": ControllerBindings.JOYPAD_SELECT,
		"Start": ControllerBindings.JOYPAD_START, "ShoulderL": ControllerBindings.JOYPAD_L, "ShoulderR": ControllerBindings.JOYPAD_R}) as SuperACanController
	var turbo := pad.turbo_switch()
	var cap := pad.find_child("TurboSwitch", true, false) as Node3D
	var off := pad.to_local(cap.global_position)
	_ok(turbo != null and not pad.turbo_on(), "pad/its turbo switch starts at OFF")
	turbo.set_value(1.0)
	await _wait(4)
	_ok(pad.turbo_on() and (pad.to_local(cap.global_position) - off).distance_to(Vector3(-0.0038, 0.0, 0.0)) < 0.0003, "pad/it slides 3.8 mm to ON",
		str(pad.to_local(cap.global_position) - off))
	var held := (1 << ControllerBindings.JOYPAD_B) | (1 << ControllerBindings.JOYPAD_START)
	_eq([SuperACanController.fired(held, 0.0), SuperACanController.fired(held, 0.6 / SuperACanController.TURBO_HZ)],
		[held, 1 << ControllerBindings.JOYPAD_START], "pad/turbo lets the face buttons go every other half beat, and no other")
	_ok(SuperACanController.plug()["mesh"] != null and int(SuperACanController.plug()["tris"]) < 500, "pad/its plug is cheap", str(SuperACanController.plug()["tris"]))
