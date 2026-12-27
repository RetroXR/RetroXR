## The Uzebox's stand-ins: the board, the SD card its games are on, the Uzenet module, a 9 V
## adapter; the Super NES's pads in its sockets (docs/dev/uzebox.md).
##
##     "$godot" --headless --path RetroXR res://Tests/uzebox_tests.tscn
extends "res://Tests/anchored_console_suite.gd"

const EXPANSION_SCENE := preload("res://Scenes/Objects/expansion.tscn")
const PAD := "res://Scenes/Objects/controllers/retro_controller.tscn"
const UNIT := "uzenet_module"


func _checks() -> void:
	suite_tag = "uzebox"
	systemid = "uzebox"
	model_row = "uzebox_primitive"
	cases = 23
	_registry(["Uzebox", "Uzenet Module", "9 V AC Adapter", "Mono Composite Cable", "S-Video Cable"], "uzebox_ac_adapter")
	_eq(Connectors.controller_port_of(systemid), Connectors.controller_port_of("snes"), "registry/a Super NES pad fits its sockets")
	await _body(UzeboxBody.make(UzeboxBody.CONSOLE), ["Console", "PowerLED", "ButtonPower", "ButtonReset", "Controller1Anchor", "Controller2Anchor",
		"PowerAnchor", "SVideoAnchor", "VideoAnchor", "AudioAnchor", "SDCardAnchor", "ExtAnchor", "ISPAnchor"],
		Vector3(-50.0, 0.0, -47.8), Vector3(50.0, 21.0, 58.7), 2200)
	await _clear()

	var sys := await _console()
	var model := sys.get_model() as RetroSystemModelUzebox
	_ok(model != null, "system/a Uzebox wears it")
	if model == null:
		return
	_sockets(sys, model)
	_lamp(model)
	var sv := sys.find_child("SvideoOut", true, false) as Node3D
	_ok(sv != null and sv.global_position.distance_to(model.part("SVideoAnchor").global_position) < 0.002
		and sv.global_basis.z.normalized().dot(-sys.global_basis.z) > 0.999, "system/S-Video is on the back", str(sv))
	var card := await _media_seat(sys, model, "A.uze", Vector3.BACK, Vector3.UP)
	_ok(model.get_cartridge_insert_direction().dot(sys.global_basis.z) > 0.999, "system/the card goes in from the back")
	var rear := sys.to_local(card.global_position).z - MediaDimensions.cart_size(systemid).y * 0.5
	_ok(rear < -0.0445 and rear > -0.05, "system/its end stands out of the holder to be pulled", str(rear))

	var unit := EXPANSION_SCENE.instantiate() as RetroExpansion
	unit.set("expansion_id", UNIT)
	await _put(unit, Vector3(0.4, 1.0, 0.3))
	var zone: XRToolsSnapZone = null
	for z: XRToolsSnapZone in sys.find_children("*", "XRToolsSnapZone", true, false):
		if z.global_position.distance_to(model.part("ExtAnchor").global_position) < 0.001:
			zone = z
	_ok(zone != null, "unit/its socket is on the EXT header")
	if zone != null:
		zone.pick_up_object(unit)
		await _secs(0.5)
		_ok(Array(sys.expansion_ids()) == [UNIT], "unit/the module goes on it", str(sys.expansion_ids()))
		var foot := unit.to_global(Vector3(0.0, -0.00825, 0.0))
		_ok(foot.distance_to(model.part("ExtAnchor").global_position) < 0.0006 and unit.global_basis.y.normalized().dot(sys.global_basis.y) > 0.999,
			"unit/standing on it", str(sys.to_local(foot) * 1000.0))
	_ok(ExpansionCatalog.boot_for(systemid, [UNIT]).is_empty(), "unit/it changes nothing a game is given")

	var pad := await _put((load(PAD) as PackedScene).instantiate() as Node3D, Vector3(0.0, 1.0, 0.5))
	pad.set("systemid", "snes")
	var plug := pad.call("get_plug") as Node3D
	_ok(plug != null and sys.call("_accepts_plug", plug), "pad/a Super NES pad's plug fits")
	(sys.get_node("ControllerPort2") as XRToolsSnapZone).pick_up_object(plug)
	await _secs(0.4)
	_ok(sys.port_holder(1) == pad, "pad/it goes in port 2")
