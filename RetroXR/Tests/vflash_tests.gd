## VTech's V.Flash in primitives (vflash_primitive): console, controller, V.Disc, adapter.
##
##     "$godot" --headless --path RetroXR res://Tests/vflash_tests.tscn
##
## registry/  its row yields to a mod's; its adapter; what its card lists; no case for its games.
## case/      size, the ports, the sockets in the back, the headphone jack.
## power/     ON, OFF, RESTART; the lamps; the strip's keys.
## lid/       EJECT swings it, the tray rises and carries the V.Disc; a hand can too.
## disc/      the caddy: its size, sealed, its platter turning alone.
## pad/       what it sends: the stick as the direction pad, A to D as keys.
## save/      a room with all of it comes back.
extends "res://Tests/stand_in_suite.gd"

const EXPECTED_CASES := 47
const ROOM := "__vflash_tests"
const MODEL := "vflash_primitive"
const PAD_SCENE := preload("res://Scenes/Objects/controllers/vtech/vflash_controller.tscn")
const DISC_SCENE := preload("res://Scenes/Objects/media/v_disc.tscn")


func _ready() -> void:
	_begin("vflash", "vflash")
	_registry()
	await _case()
	await _pad()
	await _saved_room()
	_eq(_case_count(), EXPECTED_CASES, "suite/every case ran")
	_finish()


func _registry() -> void:
	var row: Dictionary = SystemModelRegistry._ROWS[MODEL]
	_ok(bool(row.get("yields")) and SystemModelRegistry.serves(MODEL, platform), "registry/the platform's stand-in, yielding to a mod's")
	var brick := PowerBrickCatalog.row("vflash_ac_adapter")
	_eq([brick.get("dc_plug"), brick.get("fits")], ["barrel_5_5x2_1", ["vflash"]], "registry/its adapter has its plug")
	var spawns := SpawnCatalog.items_for(platform).map(func(i: Dictionary) -> String: return str(i.get("spawn", "")))
	_ok("vflash_controller" in spawns and "headphones" in spawns, "registry/its card lists the controller and headphones", str(spawns))
	_ok(not (SpawnCatalog.PRIMITIVE_CONTROLLER in spawns) and not ("composite_cable" in spawns), "registry/and no generic pad or lead", str(spawns))
	_ok(GameCase.NO_CASE.has(platform), "registry/its games come in no disc case")


func _vdisc(file: String) -> RetroVDisc:
	var disc := DISC_SCENE.instantiate() as RetroVDisc
	disc.systemid = platform
	disc.rom_path = "/roms/%s/%s" % [platform, file]
	disc.game_label = file.get_basename()
	disc.position = Vector3(0.6, 2.5, 0)
	disc.freeze = true
	add_child(disc)
	disc.add_to_group("spawned")
	_spawned.append(disc)
	await _wait(10)
	return disc


func _case() -> void:
	var sys := await _spawn()
	var model := sys.get_model() as RetroSystemModelVFlash
	_ok(model != null, "case/a V.Flash wears its own case", str(sys.get_model()))
	if model == null:
		return
	var shell := model.get_node("Shell") as Node3D
	var box := bounds(shell)
	_ok((box.size - Vector3(329.6, 77.8, 214.0)).abs().length() < 6.0, "case/at its size, 330 x 214 mm", str(box))
	_ok(triangles(shell) < 9000, "case/few enough triangles", str(triangles(shell)))
	var off := []
	for i in 2:
		var port := sys.get_node("ControllerPort%d" % (i + 1)) as XRToolsSnapZone
		if not port.enabled or port.global_position.distance_to(model.to_global(model._at("Player%dAnchor" % (i + 1)))) > 0.001 or port.global_basis.z.dot(sys.global_basis.z) < 0.999:
			off.append(port)
	_ok(off.is_empty(), "case/its two ports are in the front", str(off))
	var dc := model.get_node_or_null("DCInPort") as Node3D
	var jacks := sys.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is Node3D and str(n.get("connector")) == "barrel_5_5x2_1")
	_ok(dc != null and not jacks.is_empty() and (jacks[0] as Node3D).global_position.distance_to(dc.global_position) < 0.02, "case/its DC jack takes the adapter's plug", str(jacks))
	var phones := sys.get("_av").phones as Node3D
	_ok(phones != null and phones.global_position.distance_to(model.to_global(model._at("HeadphoneAnchor"))) < 0.01, "case/headphones go in the right side", str(phones))

	# ON and OFF, the lamps, the strip.
	var power := sys.get_node("PowerButton") as VRButton
	var reset := sys.get_node("ResetButton") as VRButton
	_ok(power.global_position.distance_to(model.to_global(Vector3(0.1149, 0.0507, 0.1094))) < 0.006, "power/ON is the console's power button", str(power.position))
	_ok(reset.visible and reset.global_position.distance_to(model.to_global(Vector3(-0.1194, 0.0752, 0.0878))) < 0.004, "power/RESTART its reset", str(reset.position))
	_ok(model.reset_is_power_cycle(), "power/which switches it off and on")
	model.on_power_on()
	await _wait(3)
	_ok(model.lamp_is_lit(0) and not model.lamp_is_lit(1), "power/ON lights")
	_eq(power.collision_layer, 0, "power/pressed again it does nothing")
	model.on_core_led(1, true)
	_ok(model.lamp_is_lit(1), "power/the core lights PLAY")
	sys.is_powered_on = true
	var sent: Array = []
	sys.core_key_sink = func(code: int, down: bool) -> void: sent.append([code, down])
	for part: String in RetroSystemModelVFlash.STRIP:
		model._press_strip(part)
	await _secs(0.3)
	var want := []
	for code in [53, 54, 55, 56, 57]:
		want.append([code, true])
	for code in [53, 54, 55, 56, 57]:
		want.append([code, false])
	_eq(sent, want, "power/PLAY, STOP, NEXT and the volume are keys 5 to 9, down and up")
	sys.core_key_sink = Callable()
	sys.is_powered_on = false
	await _shoot("vf_front", Vector3(0, 1.035, 0), Vector3(-0.16, 1.36, 0.72))
	await _shoot("vf_ports", Vector3(-0.07, 1.05, 0.1), Vector3(-0.03, 1.1, 0.42))
	await _shoot("vf_side", Vector3(0.14, 1.05, 0.02), Vector3(0.52, 1.25, 0.3))
	await _shoot("vf_back", Vector3(0, 1.035, 0), Vector3(-0.1, 1.25, -0.72))
	model.on_power_off()
	_ok(not model.lamp_is_lit(0) and not model.lamp_is_lit(1) and power.collision_layer != 0, "power/off, the lamps are out and ON works")

	# The lid, the tray, the disc.
	var disc := await _vdisc("Cars (USA).cue")
	var in_hand := bounds(disc.get_node("Shell") as Node3D).size
	_ok((in_hand - Vector3(142.8, 156.5, 10.1)).abs().length() < 3.0, "disc/the caddy is at its size", str(in_hand))
	_ok(not disc.can_visually_spin() and not disc.is_in_group("case_disc") and not RetroGameCase.is_disc(disc), "disc/sealed, and for no disc case")
	_ok((disc.get_node("GameLabel") as Label3D).visible and (disc.get_node("GameLabel") as Label3D).text.contains("Cars"), "disc/its name is on the label")
	_ok(disc.get_node_or_null("CaseBox") != null and (disc.get_node("CaseBox") as CollisionShape3D).shape is BoxShape3D, "disc/a hand meets a box")
	await _shoot("vf_vdisc", disc.global_position, disc.global_position + Vector3(0.1, 0.4, 0.3))
	_ok(sys.accepts_media(disc), "lid/the console takes a V.Disc")
	_ok(model.has_eject_button() and not model.is_lid_open(), "lid/shut, with EJECT to open it")
	var rest := model._at("TrayPivot")
	(sys.get_node("EjectButton") as VRButton).button_pressed.emit()
	_ok(model.is_tray_moving(), "lid/EJECT sets it moving")
	await _secs(0.7)
	_ok(model.is_lid_open() and absf(model.get_lid_angle_deg() - 51.0) < 0.1 and bool(sys.get("_disc_tray").open), "lid/up 51 degrees, and the drive is open", str(model.get_lid_angle_deg()))
	var moved := (model._at("TrayPivot") - rest) * 1000.0
	_ok(moved.distance_to(Vector3(0.0, 32.8, 13.1)) < 0.2 and absf(model._part("TrayPivot").rotation_degrees.x + 11.5) < 0.1, "lid/the tray is up, forward and tipped", str(moved))
	var slot := sys.get_node("CartridgeSlot") as XRToolsSnapZone
	_ok(slot.enabled and slot.global_position.distance_to(model._part("DiscAnchor").global_position) > 0.03, "lid/where a disc goes in rides the tray", str(slot.position))
	slot.pick_up_object(disc)
	await _secs(0.6)
	_ok(disc.global_basis.y.dot(model._part("TrayPivot").global_basis.y) > 0.9999, "lid/the V.Disc lies in it", str(disc.global_basis.y))
	await _shoot("vf_open", Vector3(0.02, 1.07, 0), Vector3(-0.3, 1.5, 0.62))
	(sys.get_node("EjectButton") as VRButton).button_pressed.emit()
	await _secs(0.7)
	_ok(not model.is_lid_open() and disc.global_position.distance_to(model.to_global(model._at("DiscAnchor"))) < 0.0005 and absf(disc.global_basis.y.dot(Vector3.UP)) > 0.9999,
		"lid/shut, it has gone down with the tray", str(disc.global_position))
	_eq(str(sys.get("_disc_tray").seated_disc_path()), disc.rom_path, "lid/and the drive has it")
	var platter := disc.get_node("DiscMesh") as Node3D
	var was := [disc.global_basis, platter.basis]
	model.spin_disc_mechanism(0.7)
	_ok((disc.global_basis.x - (was[0] as Basis).x).length() < 0.0001 and platter.basis.x.angle_to((was[1] as Basis).x) > 0.6, "disc/the platter turns, the caddy does not")
	(model.get("_lid") as CdiSwing).hinge.set_rotation_deg_remote(30.0)
	await _wait(3)
	_ok(bool(sys.get("_disc_tray").open) and absf(model.get_lid_angle_deg() - 30.0) < 0.1, "lid/a hand lifts it too, and it stays there", str(model.get_lid_angle_deg()))
	(model.get("_lid") as CdiSwing).hinge.set_rotation_deg_remote(0.0)
	await _wait(3)
	_ok(not bool(sys.get("_disc_tray").open) and model._at("TrayPivot").distance_to(rest) < 0.0002, "lid/and pushes it shut")
	await _clear()


func _pad() -> void:
	var sys := await _spawn()
	var pad := await _thing(PAD_SCENE) as VFlashController
	var size := bounds(pad.get_node("Model") as Node3D).size
	_ok((size - Vector3(171.4, 110.5, 54.0)).abs().length() < 6.0, "pad/at its size", str(size))
	_ok(triangles(pad.get_node("Model")) < 6000, "pad/few enough triangles", str(triangles(pad.get_node("Model"))))
	var anim := pad.get("_anim") as ControlAnimator
	_eq([anim.buttons.size(), anim.dpad.is_empty()], [14, false], "pad/fourteen buttons and a stick to move")
	sys.restore_controller_plug(0, pad.get_plug())
	await _secs(0.4)
	_ok(sys.get("_ports").controllers[0] == pad and (pad.get_plug() as Node3D).global_basis.z.normalized().dot(-sys.global_basis.z) > 0.999, "pad/its plug goes straight into port 1")
	var keys: Array = []
	sys.core_key_sink = func(code: int, down: bool) -> void: keys.append([code, down])
	pad._deliver_joypad({"btn": (1 << ControllerBindings.JOYPAD_A) | (1 << 17), "alx": -30000, "aly": 30000, "arx": 0, "ary": 0})
	_eq(int(pad.last_sent["btn"]), (1 << ControllerBindings.JOYPAD_A) | (1 << ControllerBindings.JOYPAD_LEFT) | (1 << ControllerBindings.JOYPAD_DOWN), "pad/its stick is sent as the direction pad")
	pad._deliver_joypad({"btn": 0, "alx": 5000, "aly": 0, "arx": 0, "ary": 0})
	_eq([int(pad.last_sent["btn"]), keys], [0, [[50, true], [50, false]]], "pad/B is the keyboard's 2, and a nudge nothing")
	sys.core_key_sink = Callable()
	var stick := pad.find_child("Stick", true, false) as Node3D
	var tip := stick.get_parent() as Node3D
	anim.dpad_tilt_deg = VFlashController.TILT_DEG
	anim.animate(0, Vector2(0.0, -1.0), Vector2.ZERO, 1.0)
	var lean: Vector3 = tip.global_transform * (stick.transform * Vector3(0, 0, 0.02)) - tip.global_transform * stick.transform.origin
	lean = lean.normalized()
	_ok(lean.dot(-pad.global_basis.z) > 0.2, "pad/pushed up, the stick leans away", str(lean))
	anim.animate(0, Vector2.ZERO, Vector2.ZERO, 1.0)
	_ok(int(VFlashController.plug()["tris"]) < 500, "pad/its plug is cheap", str(VFlashController.plug()["tris"]))
	await _shoot("vf_pad", Vector3(0.5, 0.99, 0.6), Vector3(0.4, 1.25, 0.95))
	await _shoot("vf_plug", Vector3(-0.08, 1.05, 0.12), Vector3(-0.25, 1.15, 0.35))
	await _clear()


func _saved_room() -> void:
	var ground := _floor()
	var sys := await _spawn()
	var model := sys.get_model() as RetroSystemModelVFlash
	var pad := await _thing(PAD_SCENE) as VFlashController
	sys.restore_controller_plug(1, pad.get_plug())
	(sys.get_node("EjectButton") as VRButton).button_pressed.emit()
	await _secs(0.7)
	(sys.get_node("CartridgeSlot") as XRToolsSnapZone).pick_up_object(await _vdisc("Scooby-Doo (USA).cue"))
	await _secs(0.5)
	_ok(model.is_lid_open(), "save/saved with the lid up")
	await _save_and_load(ROOM)
	var back := _loaded(func(n: Node) -> bool: return n is RetroSystem) as RetroSystem
	_ok(back != null and back.get_model() is RetroSystemModelVFlash and back.get("_ports").controllers[1] is VFlashController, "save/the console and its pad in port 2")
	_ok(back != null and str(back.get("_disc_tray").seated_disc_path()).ends_with("Scooby-Doo (USA).cue") and _loaded(func(n: Node) -> bool: return n is RetroVDisc) != null, "save/its V.Disc, in its caddy")
	_ok(back != null and (back.get_model() as RetroSystemModelVFlash).is_lid_open() and bool(back.get("_disc_tray").open), "save/the lid still up")
	await _clear()
	ground.queue_free()
	_forget(ROOM)
