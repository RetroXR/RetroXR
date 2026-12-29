## The PlayStation 4s in primitives, their pad, its attachment, its charging station and the stands.
##
##     "$godot" --headless --path RetroXR res://Tests/ps4_tests.tscn
##
## registry/  the rows, what the card lists, the recommended core.
## case/      each console: size, USB ports, HDMI and optical, no captive lead, the inlet, POWER, EJECT.
## core/      PS4 Pro Mode by console, controllers by how many are on it.
## disc/      in at the slot and out by EJECT.
## pad/       its lead, what it sends, its light.
## back/      the attachment: its seat, its paddles, its profiles.
## dock/      the station: two pads, not one with an attachment on; its supply.
## stand/     each stand takes its own console and no other.
## save/      a room with all of it comes back.
extends "res://Tests/stand_in_suite.gd"

const EXPECTED_CASES := 68
const ROOM := "__ps4_tests"
const PAD_SCENE := preload("res://Scenes/Objects/controllers/playstation/dualshock4.tscn")
const BACK_SCENE := preload("res://Scenes/Objects/peripherals/ps4/ps4_back_button.tscn")
const DOCK_SCENE := preload("res://Scenes/Objects/peripherals/ps4/ps4_charging_station.tscn")
const STAND_SCENE := preload("res://Scenes/Objects/stands/console_stand.tscn")
## model id -> [size mm, USB ports, optical, inlet, pro, stand].
const CONSOLES := {
	"ps4_primitive": [Vector3(275.0, 55.1, 305.0), 2, true, "iec_c7_plug", "disabled", "ps4_stand_zst1"],
	"ps4slim_primitive": [Vector3(265.0, 41.0, 288.0), 2, false, "iec_c7_plug", "disabled", "ps4_stand_zst2"],
	"ps4pro_primitive": [Vector3(295.0, 57.0, 327.0), 3, true, "iec_c17_plug", "enabled", "ps4_stand_zst2_pro"],
}


func _ready() -> void:
	_begin("ps4", "ps4")
	# Its card would stand in front of every picture.
	LoadingOverlay.suspend()
	# `-- --part=<name>` runs one part, for pictures of it.
	var part := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--part="):
			part = arg.trim_prefix("--part=")
	_registry()
	for id: String in CONSOLES:
		if part in ["", id]:
			await _console(id)
	if part in ["", "pad"]:
		await _pad()
	if part in ["", "wired"]:
		await _wired()
	if part in ["", "dock"]:
		await _dock()
	if part in ["", "stands"]:
		await _stands()
	if part in ["", "save"]:
		await _saved_room()
	if part.is_empty():
		_eq(_case_count(), EXPECTED_CASES, "suite/every case ran")
	_finish()


func _registry() -> void:
	for id: String in CONSOLES:
		_ok(SystemModelRegistry.serves(id, platform) and bool((SystemModelRegistry._ROWS[id] as Dictionary).get("yields")), "registry/%s is a PS4 and yields to a mod's" % id)
	var spawns := SpawnCatalog.items_for(platform).map(func(i: Dictionary) -> String: return str(i.get("spawn", "")))
	var missing := ["dualshock4", "ps4_back_button", "ps4_charging_station", "usb_micro_b_cable", "hdmi_cable"].filter(func(s: String) -> bool: return not s in spawns)
	_ok(missing.is_empty() and not SpawnCatalog.PRIMITIVE_CONTROLLER in spawns, "registry/its card lists its things and no generic pad", str(spawns))
	_eq(CoreRecommendations.core_for(platform), "shadps4", "registry/shadPS4 is its core")


func _console(id: String) -> void:
	var want: Array = CONSOLES[id]
	var sys := await _spawn(id)
	var model := sys.get_model() as RetroSystemModelPs4
	_ok(model != null, "case/%s wears its own case" % id, str(sys.get_model()))
	if model == null:
		return
	var shell := model.get_node("Shell") as Node3D
	var box := bounds(shell)
	_ok((box.size - (want[0] as Vector3)).abs().length() < 6.0 and triangles(shell) < 9000, "case/%s at its size" % id, "%s, %d triangles" % [box, triangles(shell)])
	var off := []
	for i in 4:
		var port := sys.get_node_or_null("ControllerPort%d" % (i + 1)) as XRToolsSnapZone
		if i >= int(want[1]):
			if port != null and port.enabled:
				off.append("an extra port %d" % (i + 1))
			continue
		var at := model._at(model._usb_anchors()[i])
		var out := sys.global_basis.z * signf(at.z)
		if port == null or not port.enabled or port.global_position.distance_to(model.to_global(at)) > 0.001 or port.global_basis.z.dot(out) < 0.999:
			off.append("port %d" % (i + 1))
	_ok(off.is_empty(), "case/%s: %d USB ports, on their sockets" % [id, want[1]], str(off))
	var hdmi := sys.av.ports[0] as RcaPort if sys.get("av") != null and not (sys.get("av").ports as Array).is_empty() else sys.find_child("AvMultiOut", true, false) as RcaPort
	_ok(hdmi is HdmiPort and hdmi.rf_feed and hdmi.global_position.distance_to(model.to_global(model._at("HdmiAnchor"))) < 0.0015, "case/%s: HDMI OUT carries both" % id, str(hdmi))
	_ok(sys.find_children("*", "RcaPort", true, false).size() == (2 if want[2] else 1) and (model.get_node_or_null("OpticalOut") != null) == want[2], "case/%s: no other A/V socket but its optical one" % id, str(sys.find_children("*", "RcaPort", true, false)))
	var inlets := PowerInput.of(sys).inlets()
	_ok(inlets.size() == 1 and str(inlets[0].get("connector")) == want[3] and (inlets[0] as Node3D).global_position.distance_to(model.to_global(model._at("AcInAnchor"))) < 0.02,
		"case/%s: its inlet" % id, str(inlets.map(func(n: Node) -> String: return "%s %s" % [n.get("connector"), (n as Node3D).global_position])))
	var options := model.get_forced_core_options()
	_eq([options["shadps4_neo_mode"], options["shadps4_controllers"]], [want[4], "1"], "core/%s: Pro mode and one controller" % id)
	var tag := id.trim_suffix("_primitive")
	await _shoot(tag + "_front", Vector3(0, 1.02, 0), Vector3(-0.28, 1.28, 0.75))
	await _shoot(tag + "_back", Vector3(0, 1.02, 0), Vector3(0.22, 1.2, -0.75))
	var sockets := model.to_global(model._at("HdmiAnchor"))
	await _shoot(tag + "_sockets", sockets, sockets + Vector3(0.03, 0.05, -0.25), 38.0)
	var usb := model.to_global(model._at("Usb1Anchor"))
	await _shoot(tag + "_usb", usb, usb + Vector3(0.02, 0.05, 0.25), 38.0)

	var disc := await _disc("Game (USA).bin")
	_ok(sys.accepts_media(disc), "disc/%s takes one" % id)
	var slot := sys.get_node("CartridgeSlot") as XRToolsSnapZone
	slot.pick_up_object(disc)
	await _secs(1.2)
	var inside := sys.global_transform.affine_inverse() * disc.global_position
	_ok(sys.game_media() == disc and absf(inside.z) < 0.03, "disc/%s: drawn right in" % id, str(inside))
	var eject := sys.get_node("EjectButton") as VRButton
	eject.button_pressed.emit()
	await _secs(1.5)
	var after := sys.global_transform.affine_inverse() * disc.global_position
	_ok(sys.game_media() != disc and after.z > inside.z + 0.05, "disc/%s: EJECT hands it back" % id, "%s -> %s" % [inside, after])
	model.on_power_on()
	_ok(model._lamp != null and model._lamp.emission_energy_multiplier > 0.5, "case/%s: its lamp lights" % id)
	model.on_power_off()
	_clear()
	await _wait(3)


func _pad() -> void:
	var pad := await _thing(PAD_SCENE) as DualShock4
	var box := bounds(pad.get_node("Model") as Node3D)
	_ok((box.size - Vector3(161.0, 63.9, 98.9)).abs().length() < 14.0, "pad/at its size", str(box))
	_eq([pad._anim.buttons.size(), pad._triggers.size(), pad._anim.stick_l.is_empty(), pad._anim.stick_r.is_empty()], [12, 2, false, false], "pad/every control moves")
	var lead := pad.lead_port()
	_ok(lead != null and lead.global_basis.z.dot(-pad.global_basis.z) > 0.999 and lead.global_basis.y.dot(pad.global_basis.y) > 0.999, "pad/its USB socket looks out of the top edge", str(lead))
	pad.set_external_buttons(&"test", (1 << ControllerBindings.JOYPAD_L2) | (1 << ControllerBindings.JOYPAD_B))
	var cross := pad._model_node("CrossPivot")
	var trigger := pad._model_node("L2Pivot")
	await _secs(0.5)
	_ok(cross.position.y < 0.0012 and trigger.basis.y.z < -0.1, "pad/CROSS and L2 go in", "%s %s" % [cross.position, trigger.basis.y])
	pad.set_external_buttons(&"test", 0)
	await _shoot("pad_top", pad.global_position, pad.global_position + Vector3(0, 0.36, 0.16))
	await _shoot("pad_front", pad.global_position, pad.global_position + Vector3(0.14, 0.12, -0.34))
	_eq(pad.light_color(), Color.BLACK, "pad/unplugged, its light is off")

	var back := await _thing(BACK_SCENE, Vector3(0.2, 1, 0.6)) as Ps4BackButton
	_eq(back._paddles.size(), 2, "back/two paddles")
	await _shoot("back_out", back.global_position, back.global_position + Vector3(0.03, -0.16, 0.05))
	await _shoot("back_in", back.global_position, back.global_position + Vector3(0.05, 0.13, 0.10))
	var seat := pad.get_node(DualShock4.BACK_SEAT) as XRToolsSnapZone
	var before := pad._poke.targets.size()
	seat.pick_up_object(back)
	await _secs(0.4)
	var plugs := (back.get_node("Model") as Node3D).to_global(Ps4BackButton.PORT_SEAT * 0.001)
	_ok(pad.seated_back_button() == back and plugs.distance_to(pad.to_global(pad.model_point(DualShock4.PORTS_AT))) < 0.0005 and back.global_basis.is_equal_approx(pad.global_basis),
		"back/its plugs are in the pad's sockets", str(plugs - pad.global_position))
	_eq(pad._poke.targets.size(), before + 2, "back/the pad has two more things to press")
	await _shoot("back_on_pad", pad.global_position, pad.global_position + Vector3(0.06, -0.24, 0.22))
	var bits := []
	for i in 3:
		bits.append_array(back._paddles.map(func(p: Dictionary) -> int: return int((p["entry"] as Dictionary)["bit"])))
		back.next_profile()
	_eq(bits, [ControllerBindings.JOYPAD_B, ControllerBindings.JOYPAD_A, ControllerBindings.JOYPAD_Y, ControllerBindings.JOYPAD_X, ControllerBindings.JOYPAD_L, ControllerBindings.JOYPAD_R], "back/three profiles, each its two buttons")
	_eq([back.profile, back._display.text], [0, "\u25CB  P1  \u2715"], "back/and round again")
	seat.drop_object()
	await _wait(5)
	_ok(pad.seated_back_button() == null and back.pad() == null and pad._poke.targets.size() == before, "back/pulled, the pad is as it was")

	_clear()
	await _wait(3)


## On a console: one lead per pad, and a second pad makes two controllers.
func _wired() -> void:
	var sys := await _spawn("ps4_primitive")
	var pad := await _thing(PAD_SCENE, Vector3(0.4, 1, 0.6)) as DualShock4
	var second := await _thing(PAD_SCENE, Vector3(-0.4, 1, 0.6)) as DualShock4
	var model := sys.get_model() as RetroSystemModelPs4
	var wired := []
	for row: Array in [[pad, 1], [second, 2]]:
		var cable := await _thing(preload("res://Scenes/Objects/cables/usb_micro_b_cable.tscn"), Vector3(0, 1.2, 0.8))
		var ends := cable.get_children()
		var host := ends.filter(func(n: Node) -> bool: return str(n.get("connector")) == "usb_a")
		var device := ends.filter(func(n: Node) -> bool: return str(n.get("connector")) == "usb_micro_b")
		if host.is_empty() or device.is_empty():
			wired.append("no ends: %s" % [ends])
			continue
		(sys.get_node("ControllerPort%d" % int(row[1])) as XRToolsSnapZone).pick_up_object(host[0])
		(row[0] as DualShock4).lead_port().pick_up_object(device[0])
		await _secs(0.4)
	_ok(wired.is_empty() and pad.get_connected_system() == sys and second.get_connected_system() == sys and pad.get_port_index() == 0 and second.get_port_index() == 1,
		"pad/two pads on two leads", "%s %s %s" % [wired, pad.get_port_index(), second.get_port_index()])
	_eq(model.get_forced_core_options()["shadps4_controllers"], "2", "core/two controllers when two are on it")
	sys.is_powered_on = true
	_eq([pad.light_color(), second.light_color()], [DualShock4.PLAYER_LIGHTS[0], DualShock4.PLAYER_LIGHTS[1]], "pad/each lights in its player's color")
	sys.is_powered_on = false
	await _shoot("wired", Vector3(0.1, 1.02, 0.3), Vector3(-0.2, 1.7, 1.6), 40.0)
	_clear()
	await _wait(3)


func _dock() -> void:
	var dock := await _thing(DOCK_SCENE, Vector3(0, 1, 0)) as Ps4ChargingStation
	await _shoot("dock", dock.global_position + Vector3(0, 0.03, 0), dock.global_position + Vector3(0.25, 0.16, 0.25))
	await _shoot("dock_under", dock.global_position + Vector3(0, 0.02, 0), dock.global_position + Vector3(0.08, -0.22, -0.16))
	var one := await _thing(PAD_SCENE, Vector3(0.5, 1, 0)) as DualShock4
	var two := await _thing(PAD_SCENE, Vector3(-0.5, 1, 0)) as DualShock4
	var seats := [dock.get_node("Pad1Seat") as XRToolsSnapZone, dock.get_node("Pad2Seat") as XRToolsSnapZone]
	seats[0].pick_up_object(one)
	seats[1].pick_up_object(two)
	await _secs(0.5)
	var far := []
	for row: Array in [[one, "Pad1Seat"], [two, "Pad2Seat"]]:
		var pad := row[0] as DualShock4
		far.append(pad.to_global(pad.model_point(DualShock4.EXT_AT)).distance_to(dock.to_global(dock._marker(row[1]))))
	_ok(one.is_docked() and two.is_docked() and far.max() < 0.0005, "dock/a pad's port is down on each plug", str(far))
	_ok(one.global_basis.y.z > 0.9 and (-one.global_basis.z).y < -0.9 or (-one.global_basis.z).y > 0.9, "dock/upright, its face to the front", str(one.global_basis))
	await _shoot("dock_pads", dock.global_position + Vector3(0, 0.08, 0), dock.global_position + Vector3(0.35, 0.2, 0.42), 34.0)
	await _shoot("dock_side", dock.global_position + Vector3(0, 0.08, 0), dock.global_position + Vector3(0.6, 0.08, 0.0), 30.0)
	_eq([one.is_charging(), one.light_color()], [false, Color.BLACK], "dock/with no supply it charges nothing")
	var brick := await _thing(preload("res://Scenes/Objects/power/power_brick.tscn"), Vector3(0.3, 1, -0.4)) as PowerBrick if ResourceLoader.exists("res://Scenes/Objects/power/power_brick.tscn") else null
	_eq([PowerBrickCatalog.row("ps4_charger_adaptor").get("dc_plug"), str(dock.get_node("PowerInlet").get("connector"))], ["eiaj_02", "eiaj_02"], "dock/its adaptor has its plug")
	if brick != null:
		brick.queue_free()
	seats[0].drop_object()
	await _wait(5)
	_ok(not one.is_docked(), "dock/lifted out")
	var back := await _thing(BACK_SCENE, Vector3(0.2, 1, 0.6)) as Ps4BackButton
	(one.get_node(DualShock4.BACK_SEAT) as XRToolsSnapZone).pick_up_object(back)
	await _wait(5)
	_ok(not seats[0].snap_filter.call(one) and not (two.get_node(DualShock4.BACK_SEAT) as XRToolsSnapZone).snap_filter.call(back), "dock/not with a back button on, nor one onto a docked pad")
	_clear()
	await _wait(3)


func _stands() -> void:
	for id: String in CONSOLES:
		var stand_id := str(CONSOLES[id][5])
		var stand := STAND_SCENE.instantiate() as ConsoleStand
		stand.stand_id = stand_id
		add_child(stand)
		_spawned.append(stand)
		stand.freeze = true
		stand.global_position = Vector3(0, 1, 0)
		var sys := await _spawn(id, Vector3(0.6, 1, 0))
		var other := str(CONSOLES.keys()[(CONSOLES.keys().find(id) + 1) % 3])
		_ok(stand._accepts(sys) and not StandCatalog.fits(stand_id, platform, other), "stand/%s takes its own console alone" % stand_id)
		stand.mount().pick_up_object(sys)
		await _secs(0.4)
		var at := stand.global_transform.affine_inverse() * sys.global_transform
		var seat := {"ps4_stand_zst1": Vector3(-0.0286, 0.1554, 0), "ps4_stand_zst2": Vector3(-0.0215, 0.1433, 0), "ps4_stand_zst2_pro": Vector3(-0.0295, 0.1583, 0)}[stand_id] as Vector3
		_ok(at.origin.distance_to(seat) < 0.001 and at.basis.x.y < -0.999 and at.basis.z.z > 0.999, "stand/%s: the console where the model's seat has it" % stand_id, "%s want %s, box %s" % [at.origin, seat, sys.body_aabb()])
		await _shoot(stand_id, Vector3(0, 1.15, 0), Vector3(-0.35, 1.35, 0.95), 30.0)
		_clear()
		await _wait(3)


func _saved_room() -> void:
	_forget(ROOM)
	var sys := await _spawn("ps4pro_primitive")
	var pad := await _thing(PAD_SCENE, Vector3(0.5, 1, 0.6)) as DualShock4
	var back := await _thing(BACK_SCENE, Vector3(0.2, 1, 0.6)) as Ps4BackButton
	(pad.get_node(DualShock4.BACK_SEAT) as XRToolsSnapZone).pick_up_object(back)
	back.profile = 2
	var dock := await _thing(DOCK_SCENE, Vector3(-0.5, 1, 0.6)) as Ps4ChargingStation
	var docked := await _thing(PAD_SCENE, Vector3(-0.5, 1.3, 0.6)) as DualShock4
	(dock.get_node("Pad2Seat") as XRToolsSnapZone).pick_up_object(docked)
	await _secs(0.4)
	_ok(sys != null and docked.is_docked() and pad.seated_back_button() == back, "save/a room set up")
	await _save_and_load(ROOM)
	var found := _loaded(func(n: Node) -> bool: return n is RetroSystem) as RetroSystem
	_ok(found != null and found.get_model() is RetroSystemModelPs4Pro, "save/the Pro comes back a Pro", str(found))
	var unit := _loaded(func(n: Node) -> bool: return n is Ps4BackButton) as Ps4BackButton
	_ok(unit != null and unit.pad() != null and unit.profile == 2, "save/the attachment on its pad, in its profile", str(unit))
	var held := _loaded(func(n: Node) -> bool: return n is DualShock4 and (n as DualShock4).is_docked())
	var home := _loaded(func(n: Node) -> bool: return n is Ps4ChargingStation) as Ps4ChargingStation
	_ok(held != null and home != null and (home.get_node("Pad2Seat") as XRToolsSnapZone).picked_up_object == held, "save/the docked pad in the same seat", "%s %s" % [held, home])
	_forget(ROOM)
