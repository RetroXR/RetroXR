## Pads on a lead: a pad with a socket instead of a cord (RetroController.lead_socket,
## the DualShock 3) is the pad of the console socket its USB lead's host end is in
## (PadLeadPlug, SystemPorts.relink_lead), and a pairable one pulled from a powered
## console keeps its port over the air until the console powers off or another pad
## takes the port. No core.
##
##     "$godot" --headless --path RetroXR res://Tests/pad_lead_tests.tscn
##     "$godot" --headless --path RetroXR res://Tests/pad_lead_tests.tscn -- --only=pairing
##
## Groups: socket wired save pairing
extends "res://Tests/test_suite.gd"

const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const PAD_SCENE := preload("res://Scenes/Objects/controllers/retro_controller.tscn")
const LEAD_SCENE := preload("res://Scenes/Objects/cables/usb_mini_b_cable.tscn")
const OWNER := "padlead.fixture"
const MODEL := "padlead.fixture:usb_console"

var _only := ""
var _spawned: Array[Node] = []


func _ready() -> void:
	suite_tag = "pad_lead"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			_only = arg.substr(7)
	get_tree().create_timer(90.0).timeout.connect(func() -> void:
		print("[pad_lead] TIMEOUT")
		get_tree().quit(1))
	_eq(SystemModelRegistry.register_mod_row(MODEL, {"platform": "ps3", "label": "USB Console",
		"script": "res://Tests/usb_console_model_fixture.gd"}, OWNER), "", "setup/the USB console's row registers")

	if _wants("socket"):
		await _test_a_lead_pad_wears_a_socket()
	if _wants("wired"):
		await _test_the_lead_makes_it_the_sockets_pad()
	if _wants("save"):
		await _test_the_lead_saves_both_ends()
	if _wants("pairing"):
		await _test_a_pairable_pad_stays_on_the_air()

	for n in _spawned:
		if is_instance_valid(n):
			n.queue_free()
	await _wait(60)
	_finish()


func _wants(group: String) -> bool:
	return _only.is_empty() or _only == group


func _wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _console(model := MODEL, systemid := "ps3") -> RetroSystem:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = systemid
	sys.model_id = model
	sys.position = Vector3(_spawned.size() * 2.0, 0, 0)
	sys.freeze = true
	add_child(sys)
	_spawned.append(sys)
	await _wait(6)
	return sys


## The RETRO XR pad made a lead pad, its socket's anchor on its top edge.
func _lead_pad(pairable := true, anchor := true) -> RetroController:
	var pad := PAD_SCENE.instantiate() as RetroController
	pad.lead_socket = "usb_mini_b"
	pad.pairable = pairable
	if anchor:
		var at := Marker3D.new()
		at.name = "LeadSocket"
		at.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.004, -0.032))
		pad.add_child(at)
	pad.position = Vector3(0, 2, _spawned.size() * 0.5)
	pad.freeze = true
	add_child(pad)
	_spawned.append(pad)
	await _wait(2)
	return pad


func _lead() -> CompositeCable:
	var lead := LEAD_SCENE.instantiate() as CompositeCable
	lead.position = Vector3(0, 1, -2.0 - _spawned.size() * 0.5)
	add_child(lead)
	_spawned.append(lead)
	await _wait(10)
	return lead


func _host_end(lead: Node) -> RcaPlug:
	return lead.get_node("PlugA0") as RcaPlug


func _pad_end(lead: Node) -> RcaPlug:
	return lead.get_node("PlugB0") as RcaPlug


func _zone(sys: RetroSystem, i: int) -> XRToolsSnapZone:
	return sys.controller_ports().zones[i] as XRToolsSnapZone


## Both ends in: the host end in socket `i`, the far end in the pad.
func _wire(sys: RetroSystem, i: int, lead: Node, pad: RetroController) -> void:
	_zone(sys, i).pick_up_object(_host_end(lead))
	pad.lead_port().pick_up_object(_pad_end(lead))
	await _wait(4)


# ── socket/ ──────────────────────────────────────────────────────────────────

func _test_a_lead_pad_wears_a_socket() -> void:
	var pad := await _lead_pad()
	var port := pad.lead_port()
	_ok(port != null, "socket/a lead pad builds its socket")
	if port == null:
		return
	_eq(Connectors.of(port), "usb_mini_b", "socket/of its lead_socket connector")
	_eq(str(port.get_parent().name), "LeadSocket", "socket/on its anchor")
	_ok(port.get_device() == pad, "socket/and the socket belongs to the pad (a lead's end saves against it)")
	_ok(pad.cable_instance() == null and pad.get_plug() == null, "socket/no cord of its own")
	var bare := await _lead_pad(false, false)
	_ok(bare.lead_port() != null and bare.lead_port().get_parent() == bare,
		"socket/with no anchor node the socket is still built, on the pad")
	var corded := PAD_SCENE.instantiate() as RetroController
	corded.position = Vector3(3, 2, 0)
	corded.freeze = true
	add_child(corded)
	_spawned.append(corded)
	await _wait(3)
	_ok(corded.lead_port() == null and not corded.uses_lead(), "socket/a corded pad has none")
	_ok(corded.cable_instance() != null, "socket/and keeps its cord")


# ── wired/ ───────────────────────────────────────────────────────────────────

func _test_the_lead_makes_it_the_sockets_pad() -> void:
	var sys := await _console()
	var snes := await _console("", "snes")
	var pad := await _lead_pad(false)
	var lead := await _lead()
	var host := _host_end(lead)
	_ok(host.is_in_group("controller_plug") and host.has_method("relays_pad"),
		"wired/the lead's USB-A end is a controller plug that relays a pad")
	_ok(sys.controller_ports().accepts_plug_at(host, 0), "wired/a USB-A console's socket takes it")
	_ok(not snes.controller_ports().accepts_plug_at(host, 0), "wired/a Super NES's does not")
	_ok(not sys.controller_ports().accepts_usb_plug(host), "wired/nor is it a USB device")

	# Host end first: idle, nothing bound.
	_zone(sys, 1).pick_up_object(host)
	await _wait(4)
	_ok(sys.port_holder(1) == null, "wired/a lead with nothing on its far end binds nothing")
	_ok(host.get("seated_system") == sys and int(host.get("seated_port_index")) == 1,
		"wired/the host end knows its socket")
	pad.lead_port().pick_up_object(_pad_end(lead))
	await _wait(4)
	_ok(sys.port_holder(1) == pad, "wired/the far end in the pad makes it socket 2's pad")
	_ok(pad.get_connected_system() == sys and pad.get_port_index() == 1, "wired/the pad hears it")
	_ok(pad.is_lead_wired(), "wired/by its lead")
	_eq(sys.cabinet_port_of(pad), 1, "wired/the cabinet files it under the socket")

	# Pad end out: the console lets go.
	pad.lead_port().drop_object()
	await _wait(4)
	_ok(sys.port_holder(1) == null and pad.get_connected_system() == null, "wired/the pad end pulled lets it go")
	pad.lead_port().pick_up_object(_pad_end(lead))
	await _wait(4)
	_ok(sys.port_holder(1) == pad, "wired/plugged back in, it is the pad again")

	# Console end out: the same.
	_zone(sys, 1).drop_object()
	await _wait(4)
	_ok(sys.port_holder(1) == null and pad.get_connected_system() == null, "wired/the console end pulled lets it go")
	_ok(host.get("seated_system") == null, "wired/and the host end forgets its socket")
	_zone(sys, 0).pick_up_object(host)
	await _wait(4)
	_ok(sys.port_holder(0) == pad and pad.get_port_index() == 0, "wired/into socket 1, it is socket 1's pad")


# ── save/ ────────────────────────────────────────────────────────────────────

func _test_the_lead_saves_both_ends() -> void:
	var sys := await _console()
	var pad := await _lead_pad(false)
	var lead := await _lead()
	await _wire(sys, 2, lead, pad)
	_ok(sys.port_holder(2) == pad, "save/wired in socket 3")
	var seats := lead.seating()
	var by_end := {}
	for s: Dictionary in seats:
		by_end[int(s["end"])] = s
	_ok(by_end.has(0) and by_end[0]["device"] == sys and by_end[0]["port"] == "ControllerPort3",
		"save/the host end saves as the console's ControllerPort3", str(by_end.get(0, {})))
	_ok(by_end.has(1) and by_end[1]["device"] == pad and by_end[1]["port"] == "LeadPort",
		"save/the far end saves as the pad's LeadPort", str(by_end.get(1, {})))
	var store := ScenePersistence.new()
	var entry := store.serialize_node(pad, 1, {pad: 1, sys: 2})
	_eq(int(entry.get("port_index", -9)), -1, "save/a wired pad saves no port of its own (the lead brings it back)")

	# Pull both ends, then put the lead back as a load does.
	var restore: Array = []
	for s: Dictionary in seats:
		restore.append({"end": s["end"], "cord": s["cord"], "device": s["device"], "port": s["port"]})
	_zone(sys, 2).drop_object()
	pad.lead_port().drop_object()
	await _wait(4)
	_ok(sys.port_holder(2) == null, "save/both ends out")
	lead.restore_seating(restore)
	await _wait(8)
	_ok(sys.port_holder(2) == pad and pad.is_lead_wired(), "save/a restore of the lead's seats wires the pad again")
	_ok(_zone(sys, 2).picked_up_object == _host_end(lead)
		and pad.lead_port().picked_up_object == _pad_end(lead), "save/both ends in their sockets")


# ── pairing/ ─────────────────────────────────────────────────────────────────

func _test_a_pairable_pad_stays_on_the_air() -> void:
	var sys := await _console()
	var ds3 := await _lead_pad(true)
	var lead := await _lead()
	var ports := sys.controller_ports()

	# Console off: pulling ends it, as for any pad.
	await _wire(sys, 0, lead, ds3)
	_zone(sys, 0).drop_object()
	await _wait(4)
	_ok(sys.port_holder(0) == null, "pairing/pulled from a console that is off, it lets go")

	# Console on: it stays, over the air, in the same port.
	sys.is_powered_on = true
	_zone(sys, 0).pick_up_object(_host_end(lead))
	await _wait(4)
	_ok(sys.port_holder(0) == ds3 and ds3.is_lead_wired(), "pairing/wired to a powered console")
	_zone(sys, 0).drop_object()
	await _wait(4)
	_ok(sys.port_holder(0) == ds3 and ds3.get_port_index() == 0, "pairing/pulled with the console on, it keeps port 1")
	_eq(ports.wireless_port_of(ds3), 0, "pairing/over the air")
	_ok(ds3._has_input_target() and ds3._input_system() == sys, "pairing/and its input still goes there")
	var store := ScenePersistence.new()
	var entry := store.serialize_node(ds3, 1, {ds3: 1, sys: 2})
	_eq(int(entry.get("port_index", -9)), 0, "pairing/a paired pad saves its port")

	# The pad end out too changes nothing: it is not on the lead now.
	ds3.lead_port().drop_object()
	await _wait(4)
	_ok(sys.port_holder(0) == ds3, "pairing/its lead taken off entirely, still paired")

	# Another pad by wire takes the port.
	var other := await _lead_pad(false)
	var lead2 := await _lead()
	await _wire(sys, 0, lead2, other)
	_ok(sys.port_holder(0) == other, "pairing/another pad wired into socket 1 takes port 1")
	_ok(ds3.get_connected_system() == null and ports.wireless_port_of(ds3) < 0,
		"pairing/and the paired pad is let go")

	# Wired back by its own lead in socket 2, then pulled: paired on port 2.
	await _wire(sys, 1, lead, ds3)
	_ok(sys.port_holder(1) == ds3 and ds3.is_lead_wired(), "pairing/wired again in socket 2")
	ds3.lead_port().drop_object()
	await _wait(4)
	_eq(ports.wireless_port_of(ds3), 1, "pairing/its pad end pulled with the console on, paired on port 2")

	# Plugged back in while paired: wired again, off the air.
	ds3.lead_port().pick_up_object(_pad_end(lead))
	await _wait(4)
	_ok(ds3.is_lead_wired() and ports.wireless_port_of(ds3) < 0 and sys.port_holder(1) == ds3,
		"pairing/a paired pad plugged back in is wired again")
	_zone(sys, 1).drop_object()
	await _wait(4)
	_eq(ports.wireless_port_of(ds3), 1, "pairing/and pulled again, paired again")

	# A pad that does not pair lets go even with the console on.
	_zone(sys, 0).drop_object()
	await _wait(4)
	_ok(sys.port_holder(0) == null and other.get_connected_system() == null,
		"pairing/a pad that does not pair lets go with the console on")

	# The console powers off: the pairing ends.
	sys.power_off()
	await _wait(2)
	_ok(not sys.is_powered_on and sys.port_holder(1) == null and ds3.get_connected_system() == null,
		"pairing/the console powered off lets the paired pad go")

	# A saved pairing comes back only to a console that is on.
	ds3.restore_port_connection(sys, 2)
	await _wait(2)
	_ok(sys.port_holder(2) == null, "pairing/a saved pairing is not restored to a console that is off")
	sys.is_powered_on = true
	ds3.restore_port_connection(sys, 2)
	await _wait(2)
	_ok(sys.port_holder(2) == ds3 and ports.wireless_port_of(ds3) == 2,
		"pairing/to one that is on, it is paired on its port")
	sys.is_powered_on = false
	ports.on_power_off()
