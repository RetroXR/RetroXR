## The GameTank's stand-ins: the console, its pad, its cartridge's size, a 6 V adapter; and a
## Genesis pad in its ports (docs/dev/gametank.md).
##
##     "$godot" --headless --path RetroXR res://Tests/gametank_tests.tscn
extends "res://Tests/anchored_console_suite.gd"

const PAD := "res://Scenes/Objects/controllers/clydeware/gametank_controller.tscn"


func _checks() -> void:
	suite_tag = "gametank"
	systemid = "gametank"
	model_row = "gametank_primitive"
	cases = 29
	_registry(["GameTank", "GameTank Controller", "6 V AC Adapter", "Mono Composite Cable"], "gametank_ac_adapter")
	_eq(Connectors.controller_port_of(systemid), Connectors.controller_port_of("genesis"), "registry/a Genesis pad fits its ports")
	await _body(GameTankBody.make(GameTankBody.CONSOLE), ["Case", "PowerLamp", "Button_Power", "Button_Reset", "CartridgeAnchor", "Port1Anchor",
		"Port2Anchor", "VideoAnchor", "AudioAnchor", "DcJackAnchor", "ExpansionAnchor"], Vector3(-102.9, 0.0, -98.15), Vector3(102.9, 45.83, 83.29), 1800)
	await _body(GameTankBody.make(GameTankBody.PAD), ["Shell", "DPad", "ButtonA", "ButtonB", "ButtonC", "ButtonS", "CordExit"],
		Vector3(-76.75, -0.5, -45.5), Vector3(76.75, 23.2, 31.75), 1500)
	await _clear()

	var sys := await _console()
	var model := sys.get_model() as RetroSystemModelGameTank
	_ok(model != null, "system/a GameTank wears it")
	if model == null:
		return
	_sockets(sys, model)
	_lamp(model)
	_ok(model.part("PowerLamp").get_parent() == model.part("Button_Power"), "system/the lamp goes down with POWER")
	model.on_power_on()
	_ok(bool((sys.get_node("PowerButton") as VRButton).get("_latched_pressed")), "system/POWER stays down while it runs")
	model.on_power_off()
	_ok(not bool((sys.get_node("PowerButton") as VRButton).get("_latched_pressed")), "system/and comes up as it goes off")
	_ok(not (sys.get_node("EjectButton") as Node3D).is_visible_in_tree(), "system/it has no EJECT")
	await _media_seat(sys, model, "A.gtr", Vector3.UP, Vector3.BACK)
	var a := 1 << ControllerBindings.JOYPAD_A
	var b := 1 << ControllerBindings.JOYPAD_B
	var y := 1 << ControllerBindings.JOYPAD_Y
	var start := 1 << ControllerBindings.JOYPAD_START
	_eq([RetroSystemModelGameTank.genesis_keys(y | start), RetroSystemModelGameTank.genesis_keys(b), RetroSystemModelGameTank.genesis_keys(a)],
		[a | start, b, y], "pad/a Genesis pad's A, B and C are the GameTank's A, B and C")
	var pad := await _pad_checks(sys, PAD, {"ButtonA": ControllerBindings.JOYPAD_A, "ButtonB": ControllerBindings.JOYPAD_B,
		"ButtonC": ControllerBindings.JOYPAD_Y, "ButtonS": ControllerBindings.JOYPAD_START})
	_eq(sys.filter_port_input(0, {"btn": a | start})["btn"], a | start, "pad/its own pad goes through as it is")
	pad.set("systemid", "genesis")
	_eq(sys.filter_port_input(0, {"btn": a | start})["btn"], y | start, "pad/a Genesis pad in the port is put right")
	pad.set("systemid", "gametank")
	_ok(int(GameTankController.plug()["tris"]) < 500, "pad/its plug is cheap", str(GameTankController.plug()["tris"]))
