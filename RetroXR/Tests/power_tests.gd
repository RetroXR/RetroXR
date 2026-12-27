extends "res://Tests/test_suite.gd"

## Power (docs/dev/power.md): MainsPower's graph from the wall through strips,
## travel adapters and cords; PowerInput's answer and its words; the "Enable Power
## Simulation" option and a room with no outlets; a console that will not switch
## on unplugged, goes off when its plug is pulled, and a handheld whose slide, left
## ON, brings it back when its supply arrives.
##
## Runs with "Enable Power Simulation" ON unless a case says otherwise, and puts the
## player's value back. No core: a machine's start is core_start_stand_in.

const OUTLET := preload("res://Scenes/Objects/room/wall_outlet.tscn")
const STRIP := preload("res://Scenes/Objects/appliances/power_strip.tscn")
const ADAPTER := preload("res://Scenes/Objects/appliances/travel_adapter.tscn")
const C7_CORD := preload("res://Scenes/Objects/cables/nema_1_15_to_c7_cord.tscn")
const C8_INLET := preload("res://Scenes/Objects/cables/iec_c8_port.tscn")
const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const CELL_SCENE := "res://Scenes/Objects/batteries/battery_aa.tscn"
const TV_SCENE := preload("res://Scenes/Objects/tv.tscn")
const VCR_SCENE := preload("res://Scenes/Objects/appliances/vcr_player.tscn")
const AMP_SCENE := preload("res://Scenes/Objects/appliances/surround_amp.tscn")
const CD_SCENE := preload("res://Scenes/Objects/appliances/cd_player.tscn")
const BRICK_SCENE := preload("res://Scenes/Objects/power/power_brick.tscn")
const VB_PAD := preload("res://Scenes/Objects/controllers/vb/vb_controller.tscn")
const VB_TAP := preload("res://Scenes/Objects/power/vb_ac_tap.tscn")
const SUB_SCENE := preload("res://Scenes/Objects/appliances/subwoofer.tscn")

var _only := ""
var _room: Node3D = null


func _ready() -> void:
	suite_tag = "power"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.substr(7)
	get_tree().create_timer(120.0).timeout.connect(func() -> void:
		print("[power] TIMEOUT")
		get_tree().quit(1))
	var sim_before := AppPrefs.power_simulation
	var region_before := AppPrefs.mains_region
	AppPrefs.mains_region = MainsRegions.DEFAULT
	AppPrefs.power_simulation = true

	if _want("graph"):
		await _test_graph()
	if _want("strip"):
		await _test_strip_switch()
	if _want("main"):
		await _test_main_power()
	if _want("input"):
		await _test_input()
	if _want("option"):
		await _test_option()
	if _want("console"):
		await _test_console()
	if _want("latch"):
		await _test_latch()
	if _want("rooms"):
		_test_rooms()
	if _want("tv"):
		await _test_tv()
	if _want("decks"):
		await _test_decks()
	if _want("sub"):
		await _test_sub()
	if _want("bay"):
		await _test_bay()
	if _want("brick"):
		await _test_brick()
	if _want("case"):
		await _test_case()
	if _want("save"):
		await _test_save()
	if _want("spawn"):
		_test_spawn()
	if _want("cabinet"):
		await _test_cabinet()
	if _want("models"):
		await _test_models()
	if _want("vb"):
		await _test_vb()
	if _want("standards"):
		await _test_standards()
	if _want("expansion"):
		await _test_expansion()
	if _want("units"):
		await _test_units()
	if _want("c1541"):
		await _test_c1541()
	if _want("amiga"):
		await _test_amiga()
	if _want("c18"):
		await _test_c18()
	if _want("iecdraw"):
		_test_iec_draw()
	if _want("modbrick"):
		await _test_mod_brick()
	if _want("spawnhand"):
		await _test_spawn_hand()
	if _want("menus"):
		await _test_power_menus()
	if _want("cord"):
		await _test_cord_inlet()

	AppPrefs.power_simulation = sim_before
	AppPrefs.mains_region = region_before
	_finish()


func _want(group: String) -> bool:
	return _only.is_empty() or _only == group


func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().process_frame


func _new_room(with_outlet := true) -> WallOutlet:
	_room = Node3D.new()
	_room.name = "PowerRoom"
	add_child(_room)
	if not with_outlet:
		return null
	var plate := OUTLET.instantiate() as WallOutlet
	plate.name = "WallOutlet"
	plate.position = Vector3(0, 0.3, -1)
	_room.add_child(plate)
	return plate


func _clear() -> void:
	for n in get_tree().get_nodes_in_group("spawned"):
		if n.has_method("drop_and_free"):
			n.call("drop_and_free")
		else:
			n.queue_free()
	if is_instance_valid(_room):
		for n in _room.get_children():
			if n.has_method("drop_and_free"):
				n.call("drop_and_free")
		_room.queue_free()
	_room = null
	await _wait(4)


## Take the plug out of `port` and set it down well clear of every socket, or the
## socket (or the one beside it) snaps it straight back in.
var _parked := 0


func _pull(port: XRToolsSnapZone) -> void:
	var plug := port.picked_up_object as Node3D
	port.drop_object()
	if plug == null:
		return
	_parked += 1
	var away := Vector3(2.0 + _parked * 0.25, 0.05, 2.0)
	# A neighbour can take it as it is let go, before it has moved: drop it again
	# from wherever it went once it stands clear.
	for i in 4:
		var holder := _holder_of(plug)
		if holder != null:
			holder.drop_object()
		plug.global_position = away
		if plug is RigidBody3D:
			(plug as RigidBody3D).freeze = true
		await get_tree().physics_frame


func _holder_of(thing: Node3D) -> XRToolsSnapZone:
	for group: StringName in [&"port", CellSlots.SLOT_GROUP]:
		for n in get_tree().get_nodes_in_group(group):
			var zone := n as XRToolsSnapZone
			if zone != null and zone.picked_up_object == thing:
				return zone
	return null


func _cord() -> PowerCord:
	var cord := C7_CORD.instantiate() as PowerCord
	_room.add_child(cord)
	return cord


## A stand-in appliance: a pickable with a C8 inlet on it and a PowerInput.
func _appliance() -> Array:
	var body := XRToolsPickable.new()
	body.name = "Appliance"
	body.freeze = true
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	body.add_child(shape)
	_room.add_child(body)
	var inlet := C8_INLET.instantiate() as PowerPort
	inlet.name = "PowerInlet"
	body.add_child(inlet)
	var input := PowerInput.on(body)
	input.label = "test appliance"
	input.add_inlet(inlet)
	return [body, inlet, input]


func _strip() -> PowerStrip:
	var strip := STRIP.instantiate() as PowerStrip
	_room.add_child(strip)
	return strip


# ── the graph ────────────────────────────────────────────────────────────────

func _test_graph() -> void:
	var plate := _new_room()
	var cord := _cord()
	var strip := _strip()
	var adapter := ADAPTER.instantiate() as TravelAdapter
	_room.add_child(adapter)
	await _wait(3)
	var top := plate.get_node("TopPort") as PowerPort
	var bottom := plate.get_node("BottomPort") as PowerPort

	_ok(MainsPower.socket_live(top), "graph/a wall receptacle is live")
	_ok(not MainsPower.plug_live(cord.appliance_plug), "graph/a cord's appliance end is dead while its wall end is loose")
	_ok(not MainsPower.plug_live(cord.wall_plug), "graph/a wall plug never carries power out")
	top.pick_up_object(cord.wall_plug)
	await _wait(2)
	_ok(MainsPower.plug_live(cord.appliance_plug), "graph/its appliance end is live with the wall end in the wall")
	await _pull(top)
	await _wait(2)

	var socket := strip.sockets()[0]
	_ok(not MainsPower.socket_live(socket), "graph/a loose strip's sockets are dead")
	socket.pick_up_object(cord.wall_plug)
	await _wait(2)
	_ok(not MainsPower.plug_live(cord.appliance_plug), "graph/a cord in a loose strip is dead")
	bottom.pick_up_object(strip.wall_plug)
	await _wait(2)
	_ok(MainsPower.socket_live(socket), "graph/a strip in the wall makes its sockets live")
	_ok(MainsPower.plug_live(cord.appliance_plug), "graph/and the cord in it")
	await _pull(bottom)
	await _wait(2)
	# Its own plug in one of its own sockets: a loop, and dead.
	strip.sockets()[1].pick_up_object(strip.wall_plug)
	await _wait(2)
	_ok(not MainsPower.socket_live(socket), "graph/a strip plugged into itself has no power")
	_ok(not MainsPower.plug_live(cord.appliance_plug), "graph/nor does anything in it")
	await _pull(strip.sockets()[1])
	await _pull(socket)
	await _wait(2)

	adapter.socket.pick_up_object(cord.wall_plug)
	await _wait(2)
	_ok(not MainsPower.plug_live(cord.appliance_plug), "graph/a cord in a loose travel adapter is dead")
	top.pick_up_object(adapter.wall_plug)
	await _wait(2)
	_ok(MainsPower.plug_live(cord.appliance_plug), "graph/the adapter in the wall feeds it")
	_ok(MainsPower.room_has_mains(get_tree()), "graph/the room has mains")
	await _clear()


# ── the strip's master switch ────────────────────────────────────────────────

const RockerChecks := preload("res://Tests/power_rocker_checks.gd")


func _lamp(strip: PowerStrip) -> float:
	var cap := RockerChecks.cap_of(strip.rocker())
	var m := cap.get_surface_override_material(0) as StandardMaterial3D if cap != null else null
	return m.emission_energy_multiplier if m != null else -1.0


func _test_strip_switch() -> void:
	var plate := _new_room()
	var cord := _cord()
	var strip := _strip()
	await _wait(3)
	var body := strip.get_node("Body") as Node3D
	var rocker := strip.rocker()
	var glb_switch := body.get_node("Shell").find_child("Switch", true, false) as Node3D
	var lean := RockerChecks.lean(body, rocker, Vector3.UP, Vector3.BACK)
	_ok(rocker != null and rocker.is_on() and lean > 0.001 and glb_switch != null and not glb_switch.visible,
		"strip/a lit rocker at the cord end, ON at spawn: its +Z half in (the model's own cap, moved)",
		"lean %.2f mm" % (lean * 1000.0))
	var socket := strip.sockets()[0]
	socket.pick_up_object(cord.wall_plug)
	await _wait(2)
	_ok(_lamp(strip) == 0.0, "strip/unplugged, the switch is ON and dark", str(_lamp(strip)))
	(plate.get_node("BottomPort") as PowerPort).pick_up_object(strip.wall_plug)
	await _wait(3)
	_ok(MainsPower.socket_live(socket) and MainsPower.plug_live(cord.appliance_plug) and _lamp(strip) > 0.0,
		"strip/in the wall, ON: its sockets live and the switch lit")
	rocker.set_on(false)
	await _wait(3)
	var off_lean := RockerChecks.lean(body, rocker, Vector3.UP, Vector3.BACK)
	_ok(not MainsPower.socket_live(socket) and not MainsPower.plug_live(cord.appliance_plug)
			and _lamp(strip) == 0.0 and off_lean < -0.001 and not strip.switched_on(),
		"strip/switched OFF: every socket dead, the cord in it too, the switch dark, its other half in")
	var saved := ScenePersistence.new()._serialize_articulated_controls(strip)
	var rec: Array = saved.filter(func(r: Dictionary) -> bool: return str(r.get("path", "")).ends_with("PowerRocker"))
	_ok(rec.size() == 1 and float(rec[0].get("value", 1.0)) < 0.001,
		"strip/its switch is saved as a lever (OFF)", str(saved))
	_ok(RockerChecks.poke_on_half(body, rocker, Vector3.UP, Vector3.BACK),
		"strip/a fingertip pushing its +Z half in switches it back ON")
	await _wait(3)
	_ok(MainsPower.socket_live(socket) and _lamp(strip) > 0.0, "strip/ON again: live and lit")
	var ui := VBoxContainer.new()
	add_child(ui)
	PowerMenuRows.ensure_switches_in(ui, (strip.get_node("Body") as Node).call("menu_switches"))
	var toggles := ui.find_children("*", "VRToggle", true, false)
	_ok(toggles.size() == 1 and (toggles[0] as VRToggle).button_pressed, "strip/its menu lists its switch, ON")
	if toggles.size() == 1:
		(toggles[0] as VRToggle).button_pressed = false
		await _wait(3)
		_ok(not rocker.is_on() and not MainsPower.socket_live(socket), "strip/switched off from its menu: its sockets go dead")
		rocker.set_on(true)
		await _wait(3)
	ui.queue_free()

	# A region's body draws its switch as one emissive surface: it is split out to move.
	rocker.set_on(false)
	strip.set_region("eu")
	await _wait(3)
	var eu := strip.rocker()
	var cap := RockerChecks.cap_of(eu)
	var whole := body.get_node("RegionBody") as MeshInstance3D
	var body_lit := false
	for i in whole.mesh.get_surface_count():
		var m := whole.mesh.surface_get_material(i) as BaseMaterial3D
		body_lit = body_lit or (m != null and m.emission_enabled)
	_ok(eu == rocker and cap != null and cap.mesh.get_surface_count() == 1 and not body_lit
			and not eu.is_on() and not strip.switched_on(),
		"strip/EU: the same switch on the body's own rocker, split out of its mesh, still OFF")
	var eu_lean := RockerChecks.lean(body, eu, Vector3.UP, Vector3.BACK)
	eu.set_on(true)
	var eu_on := RockerChecks.lean(body, eu, Vector3.UP, Vector3.BACK)
	_ok(eu_lean < -0.0005 and eu_on > 0.0005, "strip/EU: drawn flat, it rocks either way of it",
		"%.2f / %.2f mm" % [eu_lean * 1000.0, eu_on * 1000.0])
	eu.set_on(false)
	strip.set_region("jp")
	await _wait(3)
	_ok(strip.rocker() == null and strip.switched_on(),
		"strip/Japan: a body with no switch, and its sockets always pass power")
	strip.set_region(MainsRegions.DEFAULT)
	await _wait(3)
	_ok(strip.rocker() != null and not strip.rocker().is_on() and not glb_switch.visible,
		"strip/back to the US body: its switch again, as it was left (OFF)")
	await _clear()


# ── MAIN POWER (a PS2's, a PS3's) ────────────────────────────────────────────

func _test_main_power() -> void:
	_new_room()
	# Powered (simulation off) with the switch ON, then the simulation on and its cord put away (plugged in).
	AppPrefs.power_simulation = false
	var sys := await _machine("ps2")
	var model := sys.get_model()
	var cap := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.012, 0.018, 0.004)
	cap.mesh = box
	cap.position = Vector3(0.05, 0.03, -0.15)
	model.add_child(cap)
	var sw := model.build_main_power_rocker(cap, Vector3.FORWARD, Vector3.RIGHT, 8.0, 0.0)
	await _wait(3)
	var input := PowerInput.of(sys)
	_ok(sw != null and sw.is_on() and input != null and input.main_switch == sw and input.is_live()
			and not sw.is_in_group(RetroSystemModel.POWER_SWITCH_GROUP)
			and RockerChecks.lean(model, sw, Vector3.FORWARD, Vector3.RIGHT) > 0.0005,
		"main/a MAIN POWER rocker starts ON (its I half in), and the machine has power")
	sw.set_on(false)
	await _wait(3)
	_ok(input.is_live() and not sw.is_on() and input.describe().contains("MAIN POWER"),
		"main/with power simulation off, switched OFF it cuts nothing", input.describe())
	AppPrefs.power_simulation = true
	var put_away := _HiddenCord.new()
	input.captive = put_away
	MainsPower.changed(get_tree())
	await _wait(3)
	_ok(not input.is_live() and input.why_not().contains("MAIN POWER"),
		"main/with it on, OFF is no power, plugged in or not", input.why_not())
	sys.toggle_power()
	await _wait(2)
	_ok(not sys.is_powered_on, "main/and its POWER does nothing")
	var saved := ScenePersistence.new()._serialize_articulated_controls(sys)
	var rec: Array = saved.filter(func(r: Dictionary) -> bool: return str(r.get("path", "")).ends_with("MainPowerRocker"))
	_ok(rec.size() == 1 and float(rec[0].get("value", 1.0)) < 0.001,
		"main/where it was left is saved (OFF)", str(saved))
	_ok(RockerChecks.poke_on_half(model, sw, Vector3.FORWARD, Vector3.RIGHT),
		"main/a fingertip on its I half switches it back ON")
	await _wait(3)
	_ok(input.is_live(), "main/ON again: power")
	# Its menu's Power section has a MAIN POWER row that reads and throws the switch.
	var ui := VBoxContainer.new()
	add_child(ui)
	var rows := PowerMenuRows.build(ui, input)
	var toggle: VRToggle = rows._switches[0][1] if not rows._switches.is_empty() else null
	_ok(toggle != null and toggle.button_pressed, "main/the menu shows MAIN POWER, ON")
	if toggle != null:
		toggle.button_pressed = false
		await _wait(3)
		_ok(not sw.is_on() and not input.is_live(), "main/switched off from the menu: the rocker throws and the power goes")
		sw.set_on(true)
		await _wait(2)
		_ok(toggle.button_pressed, "main/thrown by hand, the menu's row follows")
	ui.queue_free()
	input.captive = null
	put_away.free()
	await _clear()


## A cord put away, for a machine that is plugged in out of sight.
class _HiddenCord extends Node:
	var hidden := true


# ── PowerInput ───────────────────────────────────────────────────────────────

func _test_input() -> void:
	var plate := _new_room()
	var made := _appliance()
	var inlet := made[1] as PowerPort
	var input := made[2] as PowerInput
	var cord := _cord()
	var strip := _strip()
	var events: Array[bool] = []
	input.power_changed.connect(func(live: bool) -> void: events.append(live))
	await _wait(3)

	_ok(not input.is_live(), "input/nothing in the inlet: no power")
	_eq(input.describe(), "Not plugged in", "input/and it says so")
	inlet.pick_up_object(cord.appliance_plug)
	await _wait(3)
	_ok(not input.is_live(), "input/a cord in the inlet, its wall end loose: no power")
	_eq(input.describe(), "Power cord -- not plugged in", "input/it says the cord is not plugged in")
	strip.sockets()[0].pick_up_object(cord.wall_plug)
	await _wait(3)
	_eq(input.describe(), "Power cord -- in a power strip that is not plugged in",
		"input/in a loose strip, it says the strip is not plugged in")
	(plate.get_node("TopPort") as PowerPort).pick_up_object(strip.wall_plug)
	await _wait(3)
	_ok(input.is_live(), "input/the strip in the wall: power")
	_eq(input.describe(), "Power cord, in a power strip", "input/it says where")
	_ok(events.has(true), "input/power_changed said it came", str(events))
	events.clear()
	await _pull(plate.get_node("TopPort") as PowerPort)
	await _wait(3)
	_ok(not input.is_live(), "input/the strip pulled: no power")
	_eq(events, [false] as Array[bool], "input/power_changed said it went, once")
	await _pull(strip.sockets()[0])
	(plate.get_node("BottomPort") as PowerPort).pick_up_object(cord.wall_plug)
	await _wait(3)
	_eq(input.describe(), "Power cord, in a wall outlet", "input/straight into the wall")
	await _clear()

	# Cells: every bay filled, or nothing.
	_new_room()
	var host := XRToolsPickable.new()
	host.name = "CellHost"
	host.freeze = true
	_room.add_child(host)
	host.add_to_group("spawned")
	for i in 2:
		var marker := Node3D.new()
		marker.name = "BatteryAA%d" % (i + 1)
		marker.position = Vector3(i * 0.02, 0, 0)
		host.add_child(marker)
	CellSlots.build_seats(host)
	var cells_in := PowerInput.on(host)
	cells_in.label = "cell host"
	await _wait(3)
	_ok(not cells_in.is_live(), "input/cells: empty bays, no power")
	_eq(cells_in.describe(), "No batteries (takes 2 AA)", "input/cells: it says what it takes")
	var slots := CellSlots.of(host)
	var first := _cell()
	slots.slot("BatteryAA1").pick_up_object(first)
	await _wait(3)
	_ok(not cells_in.is_live(), "input/cells: one of two, no power")
	_eq(cells_in.describe(), "Batteries 1 of 2 AA -- needs 1 more", "input/cells: it says how many more")
	slots.slot("BatteryAA2").pick_up_object(_cell())
	await _wait(3)
	_ok(cells_in.is_live(), "input/cells: both in, power")
	await _pull(slots.slot("BatteryAA1"))
	await _wait(3)
	_ok(not cells_in.is_live(), "input/cells: one out again, none")
	await _clear()

	# A device that takes nothing modelled is always on, and a built-in pack always is.
	_new_room()
	var bare := Node3D.new()
	_room.add_child(bare)
	var nothing := PowerInput.on(bare)
	_ok(nothing.is_live(), "input/a device with no supply modelled is always powered")
	var pack := PowerInput.on(Node3D.new())
	pack.internal_battery = true
	_ok(pack.is_live(), "input/a built-in battery is power")
	pack.get_parent().free()
	await _clear()


func _cell() -> XRToolsPickable:
	var cell := (load(CELL_SCENE) as PackedScene).instantiate() as XRToolsPickable
	_room.add_child(cell)
	cell.add_to_group("spawned")
	return cell


# ── the option, and a room with no outlets ────────────────────────────────────

func _test_option() -> void:
	_new_room()
	var made := _appliance()
	var input := made[2] as PowerInput
	await _wait(3)
	_ok(not input.is_live(), "option/simulation on: an unplugged device has no power")
	var events: Array[bool] = []
	input.power_changed.connect(func(live: bool) -> void: events.append(live))
	AppPrefs.power_simulation = false
	MainsPower.changed(get_tree())
	await _wait(3)
	_ok(input.is_live(), "option/simulation off: it powers with nothing plugged in")
	_ok(not input.supplied(), "option/simulation off: and still says its own supply is not there")
	_ok(input.describe().begins_with("Power simulation off (Options)"), "option/simulation off: it says why",
		input.describe())
	_ok(events.has(true), "option/simulation off: the device heard", str(events))
	AppPrefs.power_simulation = true
	MainsPower.changed(get_tree())
	await _wait(3)
	_ok(not input.is_live(), "option/simulation on again: no power")
	await _clear()

	# No wall outlet anywhere: nothing could ever be plugged in, so everything powers.
	_new_room(false)
	var loose := _appliance()
	await _wait(3)
	var other_plates := get_tree().get_nodes_in_group(WallOutlet.GROUP)
	_ok(other_plates.is_empty(), "option/no plate is left in the tree", str(other_plates.size()))
	_ok((loose[2] as PowerInput).is_live(), "option/a room with no outlets powers everything")
	_ok((loose[2] as PowerInput).describe().begins_with("No outlets in this room"),
		"option/and says why", (loose[2] as PowerInput).describe())
	await _clear()


# ── a console ────────────────────────────────────────────────────────────────

func _machine(systemid: String, model_id: String = "") -> RetroSystem:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = systemid
	sys.model_id = model_id
	sys.position = Vector3(1, 0.5, 0)
	sys.freeze = true
	_room.add_child(sys)
	sys.add_to_group("spawned")
	await _wait(6)
	sys._libretro.content_load_failed.disconnect(sys._on_content_load_failed)
	sys.core_start_stand_in = func() -> void: pass
	return sys


func _test_console() -> void:
	var plate := _new_room()
	# A Saturn wears the procedural box: its inlet is built from PowerProfiles.
	var sys := await _machine("saturn")
	var inlet := sys.get_node_or_null("PowerInlet") as PowerPort
	_ok(inlet != null, "console/a Saturn has a C8 inlet built on it")
	if inlet == null:
		await _clear()
		return
	_eq(inlet.connector, "iec_c7_polarized_plug", "console/the polarized one")
	var body := sys.body_aabb()
	# Set into the back so its face is flush (ApplianceMains.inlet_proud), not stuck on it.
	var face := inlet.position.z - ApplianceMains.inlet_proud(inlet)
	_ok(absf(face - body.position.z) < 0.001, "console/set into the back face, flush",
		"inlet face z %.4f, body back %.4f" % [face, body.position.z])
	_ok(inlet.transform.basis.z.dot(Vector3(0, 0, -1)) > 0.99, "console/facing out of the back",
		str(inlet.transform.basis.z))
	var input := PowerInput.of(sys)
	_ok(input != null and input.inlets().has(inlet), "console/its PowerInput takes the inlet")

	sys.power_on()
	await _wait(2)
	_ok(not sys.is_powered_on, "console/unplugged, it will not switch on")
	sys.toggle_power()
	await _wait(2)
	_ok(not sys.is_powered_on, "console/nor from its power button")

	var cord := _cord()
	await _wait(2)
	_ok(inlet.can_preview(cord.appliance_plug), "console/a plain C7 goes into its polarized inlet")
	inlet.pick_up_object(cord.appliance_plug)
	(plate.get_node("TopPort") as PowerPort).pick_up_object(cord.wall_plug)
	await _wait(3)
	sys.toggle_power()
	await _wait(2)
	_ok(sys.is_powered_on, "console/plugged in, it switches on")

	await _pull(plate.get_node("TopPort") as PowerPort)
	await _wait(4)
	_ok(not sys.is_powered_on, "console/pulling the plug switches it off")
	(plate.get_node("TopPort") as PowerPort).pick_up_object(cord.wall_plug)
	await _wait(4)
	_ok(not sys.is_powered_on, "console/a push button is not latched: plugged back in, it stays off")

	AppPrefs.power_simulation = false
	await _pull(inlet)
	await _wait(3)
	sys.toggle_power()
	await _wait(2)
	_ok(sys.is_powered_on, "console/with power simulation off, it switches on unplugged")
	sys.power_off()
	AppPrefs.power_simulation = true
	await _clear()


## A handheld's slide latches: left ON with no supply, the machine comes on when the
## supply arrives, and goes off (the slide still ON) when it goes.
func _test_latch() -> void:
	var plate := _new_room()
	var gb := await _machine("gb", "game_boy_primitive")
	var jack := gb.find_child("DcInPort", true, false) as DcPort
	var input := PowerInput.of(gb)
	_ok(jack != null and input != null and input.inlets().has(jack),
		"latch/a Game Boy's DC IN is its inlet")
	var slide: VRSlider = gb.get_model().latching_power_switch()
	_ok(slide != null, "latch/its power slide latches")
	if jack == null or slide == null:
		await _clear()
		return
	# A lead whose appliance end is the Game Boy's adapter plug.
	var cord := _cord()
	(cord.appliance_plug as RcaPlug).set_connector("barrel_3_5x1_35")
	await _wait(2)
	jack.pick_up_object(cord.appliance_plug)
	await _wait(2)

	slide.set_value(1.0)
	await _wait(3)
	_ok(not gb.is_powered_on, "latch/slide ON with the adapter loose: nothing")
	_ok(slide.value > 0.5, "latch/and the slide stays ON")
	(plate.get_node("TopPort") as PowerPort).pick_up_object(cord.wall_plug)
	await _wait(4)
	_ok(gb.is_powered_on, "latch/the adapter into the wall: it comes on")
	await _pull(plate.get_node("TopPort") as PowerPort)
	await _wait(4)
	_ok(not gb.is_powered_on, "latch/the adapter pulled: it goes off")
	_ok(slide.value > 0.5, "latch/its slide still ON")
	(plate.get_node("TopPort") as PowerPort).pick_up_object(cord.wall_plug)
	await _wait(4)
	_ok(gb.is_powered_on, "latch/and back on with the supply")
	slide.set_value(0.0)
	await _wait(3)
	_ok(not gb.is_powered_on, "latch/slid OFF, it is off")
	await _clear()


# ── the rooms ────────────────────────────────────────────────────────────────

## The arcade's plates (the Starlight Arcade, 12 x 9 m, the storefront glass at +Z), read off the scene as
## authored (no room is entered): on the inner face of the west, back or east wall, 0.3 m up, the plate's +Z into
## the room, none in the STAFF ONLY doorway, two on each of those walls, and every one the game's WallOutlet.
func _test_rooms() -> void:
	var room := (load(RoomCatalog.path_of("arcade")) as PackedScene).instantiate() as Node3D
	var outlets := room.get_node_or_null("Outlets") as Node3D
	_ok(outlets != null, "rooms/the arcade has its outlets")
	if outlets == null:
		room.free()
		return
	var plates := 0
	var walls := {"north": 0, "east": 0, "west": 0}
	for child in outlets.get_children():
		var plate := child as Node3D
		_ok(plate != null and plate.scene_file_path == OUTLET.resource_path,
			"rooms/%s is the game's WallOutlet" % child.name, plate.scene_file_path if plate != null else "")
		if plate == null or plate.scene_file_path != OUTLET.resource_path:
			continue
		plates += 1
		var at := outlets.transform * plate.position
		var out := (outlets.transform.basis * plate.transform.basis).z.normalized()
		var wall := ""
		if is_equal_approx(at.z, -4.5):
			wall = "north"
		elif is_equal_approx(at.x, 6.0):
			wall = "east"
		elif is_equal_approx(at.x, -6.0):
			wall = "west"
		_ok(not wall.is_empty(), "rooms/%s is on a wall's inner face" % plate.name, str(at))
		_ok(is_equal_approx(at.y, 0.3), "rooms/%s is 0.3 m up" % plate.name, str(at.y))
		# Into the room: toward the middle along the wall's normal.
		var inward := Vector3(-signf(at.x), 0, 0) if wall in ["east", "west"] else Vector3(0, 0, -signf(at.z))
		_ok(out.dot(inward) > 0.999, "rooms/%s faces into the room" % plate.name, str(out))
		if wall == "north":
			# The STAFF ONLY door: 0.92 m wide, centered on x = -4.6.
			_ok(absf(at.x + 4.6) >= 0.46 + 0.05, "rooms/%s is not in the doorway" % plate.name, str(at.x))
		if not wall.is_empty():
			walls[wall] += 1
	_ok(plates >= 6, "rooms/its six plates", str(plates))
	for wall: String in walls:
		_ok(int(walls[wall]) >= 2, "rooms/the %s wall has its plates" % wall, str(walls[wall]))
	room.free()


# ── a set's inlet, the decks' own cords ─────────────────────────────────────

func _spawn(packed: PackedScene, at: Vector3) -> Node3D:
	var obj := packed.instantiate() as Node3D
	obj.position = at
	if obj is RigidBody3D:
		(obj as RigidBody3D).freeze = true
	_room.add_child(obj)
	obj.add_to_group("spawned")
	return obj

func _test_tv() -> void:
	var plate := _new_room()
	# The spawn menu's set, the RETRO XR one, whose model has a PowerCordExit.
	var tv := TV_SCENE.instantiate() as RetroTV
	tv.tv_model = "retroxr_crt"
	tv.position = Vector3(0, 0.5, 0)
	tv.freeze = true
	_room.add_child(tv)
	tv.add_to_group("spawned")
	await _wait(6)
	var input := tv.power_input()
	_ok(input != null, "tv/the set has a PowerInput")
	# Its own cord, as the decks have (2026-11-01; it was a C8 inlet).
	var cord := input.captive as CaptiveMainsCord if input != null else null
	_ok(cord != null, "tv/a cord of its own")
	_ok(tv.get_node_or_null("PowerInlet") == null and input != null and input.inlets().is_empty(),
		"tv/and no inlet")
	if cord == null:
		await _clear()
		return
	_ok(cord.exit != null and bool(cord.exit.get_meta(&"from_model", false)),
		"tv/it leaves from the RETRO XR model's PowerCordExit")
	_ok(not tv.is_on(), "tv/switched on, unplugged: dark")
	_ok(tv.is_switched_on(), "tv/its switch is still in")
	(plate.get_node("TopPort") as PowerPort).pick_up_object(cord.wall_plug)
	await _wait(4)
	_ok(tv.is_on(), "tv/plugged in: on")
	_eq(input.describe(), "Built-in cord, in a wall outlet", "tv/it says where")
	await _pull(plate.get_node("TopPort") as PowerPort)
	await _wait(4)
	_ok(not tv.is_on(), "tv/pulled: dark again")
	tv.remote_power_toggle()
	_ok(tv.is_switched_on(), "tv/the remote does nothing to a set with no power")
	# The menu's section reads the same words, and has Show Power Cord (a cord of its own).
	var holder := VBoxContainer.new()
	add_child(holder)
	var rows := PowerMenuRows.build(holder, input, cord)
	_ok(rows.find_child("ShowPowerCord", true, false) != null, "tv/its menu has Show Power Cord")
	_ok((rows.find_child("PowerSupply", true, false) as Label).text.ends_with(input.describe()),
		"tv/its menu says the supply")
	holder.queue_free()
	# The Plain Monitor is a computer monitor: a C14 inlet for a kettle lead, no cord.
	var monitor := TV_SCENE.instantiate() as RetroTV
	monitor.tv_model = "crt_plain"
	monitor.position = Vector3(-1.5, 0.5, 0)
	monitor.freeze = true
	_room.add_child(monitor)
	monitor.add_to_group("spawned")
	await _wait(6)
	var m_inlet := monitor.get_node_or_null("PowerInlet") as PowerPort
	_ok(m_inlet != null and m_inlet.connector == "iec_c13_plug" and monitor.power_input().captive == null,
		"tv/the Plain Monitor has a C14 inlet and no cord of its own")
	# Commodore's: the Amiga 1080 a C14 in its ACAnchor (a kettle lead), the 1084S its own
	# cord out of the strain relief under its back.
	var a1080 := TV_SCENE.instantiate() as RetroTV
	a1080.tv_model = "cbm_1080"
	a1080.position = Vector3(-3.0, 0.5, 0)
	a1080.freeze = true
	_room.add_child(a1080)
	a1080.add_to_group("spawned")
	var c1084 := TV_SCENE.instantiate() as RetroTV
	c1084.tv_model = "cbm_1084s"
	c1084.position = Vector3(3.0, 0.5, 0)
	c1084.freeze = true
	_room.add_child(c1084)
	c1084.add_to_group("spawned")
	await _wait(6)
	var a_inlet := a1080.get_node_or_null("PowerInlet") as PowerPort
	var ac := a1080.shell().find_child("ACAnchor", true, false) as Node3D
	_ok(a_inlet != null and a_inlet.connector == "iec_c13_plug" and a1080.power_input().captive == null
			and ac != null and a_inlet.global_position.distance_to(ac.global_position) < 0.01
			and a_inlet.global_basis.z.dot(-a1080.global_basis.z) > 0.99,
		"tv/the Amiga 1080 has a C14 inlet at its ACAnchor, looking back, and no cord")
	var c_cord := c1084.power_input().captive as CaptiveMainsCord if c1084.power_input() != null else null
	var relief := c1084.shell().find_child("CordExit", true, false) as Node3D
	_ok(c_cord != null and c1084.get_node_or_null("PowerInlet") == null and relief != null
			and c_cord.exit.global_position.distance_to(relief.global_position) < 0.002,
		"tv/the 1084S has its own cord, out of its CordExit")
	# A set whose model has no exit (the Classic box) still has its cord, leaving from
	# the back its model really has there, not from behind its bounds.
	var plain := _spawn(TV_SCENE, Vector3(1.5, 0.5, 0)) as RetroTV
	await _wait(6)
	var plain_cord := plain.power_input().captive as CaptiveMainsCord if plain.power_input() != null else null
	_ok(plain_cord != null, "tv/the Classic set has its own cord too")
	if plain_cord != null:
		var exit_z := plain_cord.exit.position.z
		var back_z := ApplianceModel.node_bounds(plain, plain).position.z
		_ok(exit_z > back_z + 0.003, "tv/and it leaves from its drawn back, not the bounds' rearmost point",
			"exit z %.3f, bounds' back %.3f" % [exit_z, back_z])
	await _clear()



func _test_decks() -> void:
	var plate := _new_room()
	var vcr := _spawn(VCR_SCENE, Vector3(-0.6, 0.3, 0)) as VCRPlayer
	var amp := _spawn(AMP_SCENE, Vector3(0.6, 0.3, 0)) as SurroundAmp
	var cd := _spawn(CD_SCENE, Vector3(1.4, 0.3, 0)) as CDPlayer
	await _wait(8)
	_ok(vcr.power_input() != null and vcr.power_input().captive != null, "decks/the VCR has its own cord")
	_ok(not vcr.mains_live(), "decks/unplugged, the VCR has no power")
	_ok(not vcr._mains_gate("PLAY"), "decks/and its keys do nothing")
	(plate.get_node("TopPort") as PowerPort).pick_up_object(
		(vcr.power_input().captive as CaptiveMainsCord).wall_plug)
	await _wait(4)
	_ok(vcr.mains_live() and vcr._mains_gate("PLAY"), "decks/plugged in, its keys work")
	_ok(amp.power_input() != null, "decks/the amplifier has its own cord")
	_eq(amp.effective_volume(), 0.0, "decks/an unplugged amplifier puts out nothing")
	_ok(not amp.mains_live(), "decks/unplugged amplifier: no power")
	(plate.get_node("BottomPort") as PowerPort).pick_up_object(
		(amp.power_input().captive as CaptiveMainsCord).wall_plug)
	await _wait(4)
	_ok(amp.mains_live(), "decks/the amplifier plugged in has power")
	_ok(cd.power_input() != null and not cd.mains_live(), "decks/the CD player is its own and unplugged")
	_ok(not cd._mains_gate("PLAY"), "decks/its PLAY does nothing")
	await _clear()


# ── the subwoofer ────────────────────────────────────────────────────────────

## The RETRO XR subwoofer: its own cord from the model's PowerCordExit, a LATCHING rocker, and sound only while both
## say so (Subwoofer.is_sounding, which SpeakerRig obeys). A rocker left ON comes back with the supply.
func _test_sub() -> void:
	var plate := _new_room()
	var sub := _spawn(SUB_SCENE, Vector3(0.4, 0.3, 0)) as Subwoofer
	await _wait(8)
	var input := sub.power_input()
	_ok(input != null and input.captive != null, "sub/the subwoofer has its own mains cord")
	if input == null or input.captive == null:
		await _clear()
		return
	var cord := input.captive as CaptiveMainsCord
	var exit := sub.find_child("PowerCordExit", true, false) as Node3D
	_ok(exit != null and exit.get_meta(&"from_model", false), "sub/it leaves from the model's PowerCordExit")
	_ok(exit != null and exit.global_basis.z.dot(-sub.global_basis.z) < -0.99,
		"sub/the cord's exit is out of the back (its -Z along the sub's -Z)")
	_ok(sub.is_switched_on() and not sub.powered() and not sub.is_sounding(),
		"sub/unplugged with power simulation on, the rocker ON: silent")
	(plate.get_node("TopPort") as PowerPort).pick_up_object(cord.wall_plug)
	await _wait(4)
	_ok(sub.powered() and sub.is_sounding(), "sub/plugged in: it sounds")
	sub.power_switch().set_on(false)
	await _wait(2)
	_ok(sub.powered() and not sub.is_sounding(), "sub/the rocker OFF: silent, though it has power")
	sub.power_switch().set_on(true)
	(plate.get_node("TopPort") as PowerPort).drop_object()
	await _wait(4)
	_ok(not sub.is_sounding(), "sub/pulled out: silent again")
	(plate.get_node("TopPort") as PowerPort).pick_up_object(cord.wall_plug)
	await _wait(4)
	_ok(sub.is_sounding(), "sub/a rocker left ON comes back with the supply (it latches)")
	AppPrefs.power_simulation = false
	MainsPower.changed(get_tree())
	(plate.get_node("TopPort") as PowerPort).drop_object()
	await _wait(4)
	_ok(sub.is_sounding(), "sub/with power simulation off it sounds unplugged")
	AppPrefs.power_simulation = true
	MainsPower.changed(get_tree())
	await _clear()
	# No wall outlet in the room: everything is powered (MainsPower.room_has_mains).
	_new_room(false)
	var loose := _spawn(SUB_SCENE, Vector3(0.4, 0.3, 0)) as Subwoofer
	await _wait(8)
	_ok(loose.is_sounding(), "sub/in a room with no outlet it sounds")
	await _clear()


# ── a handheld's battery bay ─────────────────────────────────────────────────

func _test_bay() -> void:
	_new_room()
	var gb := await _machine("gb", "game_boy_primitive")
	var slots := CellSlots.of(gb)
	var covers := CoverSlots.of(gb)
	_ok(slots != null and slots.seats().size() == 4, "bay/a Game Boy has four seats",
		str(slots.seats().size() if slots != null else -1))
	_ok(slots != null and CellSlots.size_of_seat(slots.seats()[0]) == "AA", "bay/for AA cells")
	_ok(covers != null and covers.sockets().size() == 1, "bay/and one battery cover")
	if slots == null or covers == null or covers.sockets().is_empty():
		await _clear()
		return
	var socket := covers.sockets()[0]
	await _wait(3)
	_ok(covers.is_on(socket), "bay/fresh from the menu its cover is on")
	_ok(slots.is_blocked(), "bay/with the cover on, the bay is shut")
	var input := PowerInput.of(gb)
	# The handheld's own bay comes EMPTY (the user's call, 2026-11-03): cells are the
	# Power tab's rows. Only the DMG-05 Battery Case comes full (case/).
	await _wait(10)
	_eq(slots.cells().size(), 0, "bay/fresh from the menu its bay is empty")
	_ok(not input.is_live(), "bay/no cells, no adapter: no power")
	_ok(input.describe().contains("No batteries (takes 4 AA)"), "bay/it says what it takes", input.describe())
	await _pull(covers.slot(socket))
	await _wait(3)
	_ok(not slots.is_blocked(), "bay/cover off: the bay is open")
	for seat: String in slots.seats():
		slots.slot(seat).pick_up_object(_cell())
	await _wait(4)
	_ok(input.is_live(), "bay/four cells in: power")
	gb.toggle_power()
	await _wait(2)
	_ok(gb.is_powered_on, "bay/and it switches on")
	await _pull(slots.slot(slots.seats()[0]))
	await _wait(4)
	_ok(not gb.is_powered_on, "bay/a cell out while running: it goes off")
	# A handheld with a pack built in needs nothing.
	var ds := await _machine("nds", "nds_primitive")
	_ok(PowerInput.of(ds).is_live(), "bay/a DS runs on its built-in battery")
	await _clear()


# ── an AC adapter ────────────────────────────────────────────────────────────

func _brick(id: String, variant: String, at: Vector3) -> PowerBrick:
	var brick := BRICK_SCENE.instantiate() as PowerBrick
	brick.brick_id = id
	brick.variant = variant
	brick.position = at
	_room.add_child(brick)
	brick.add_to_group("spawned")
	return brick


## The body that IS the adapter falls and flies as a loose object (architecture.md
## "Loose objects"), whichever node its form made it.
func _loose(body: RigidBody3D, what: String) -> void:
	var pm := body.physics_material_override if body != null else null
	_ok(body != null and body.linear_damp <= 0.1 and body.angular_damp <= 0.5 and body.continuous_cd
		and pm != null and pm.friction <= 0.61 and pm.bounce > 0.0,
		"brick/%s falls and flies: no air drag, continuous collision, a material that slides and bounces" % what,
		"damp %s/%s ccd %s friction %s bounce %s" % [body.linear_damp if body else -1.0, body.angular_damp if body else -1.0,
			body.continuous_cd if body else false, pm.friction if pm else -1.0, pm.bounce if pm else -1.0])


func _test_brick() -> void:
	var plate := _new_room()
	var fc := await _machine("famicom", "famicom")
	var jack := fc.get_node_or_null("PowerInlet") as DcPort
	_ok(jack != null and jack.connector == "barrel_5_5x2_1", "brick/a Famicom has a 5.5 x 2.1 DC jack built on",
		jack.connector if jack != null else "none")
	var wart := _brick("hvc_ac_adapter", "jpn", Vector3(-0.5, 0.3, 0.5))
	await _wait(4)
	_eq(wart.form, "wall_wart", "brick/the HVC-002 is a wall wart")
	_ok(wart.get_node_or_null("Body") == null and wart.wall_plug != null, "brick/its body is its wall plug")
	_eq(wart.wall_plug.connector, "nema_1_15_plug", "brick/with Japan's blades")
	_eq(wart.dc_plug.connector, "barrel_5_5x2_1", "brick/and a 5.5 x 2.1 plug")
	_loose(wart.wall_plug, "a wall wart's body (its wall plug)")
	_ok(wart.dc_plug.linear_damp > 1.0, "brick/its DC plug on the cord keeps the rope's damping",
		"linear_damp %s" % wart.dc_plug.linear_damp)
	if jack == null:
		await _clear()
		return
	jack.pick_up_object(wart.dc_plug)
	await _wait(3)
	fc.toggle_power()
	await _wait(2)
	_ok(not fc.is_powered_on, "brick/its adapter not in the wall: the Famicom stays off")
	_eq(PowerInput.of(fc).describe(), "AC adapter -- not plugged in", "brick/and says why")
	(plate.get_node("TopPort") as PowerPort).pick_up_object(wart.wall_plug)
	await _wait(3)
	fc.toggle_power()
	await _wait(2)
	_ok(fc.is_powered_on, "brick/the adapter in the wall: it switches on")
	_eq(PowerInput.of(fc).describe(), "AC adapter, in a wall outlet", "brick/and says where")
	fc.power_off()
	# The PAL NES adapter is an in-line brick, its mains cord fixed, a 2.5 mm hole.
	var pal := _brick("nes_ac_adapter", "eur", Vector3(0.5, 0.3, 0.5))
	await _wait(4)
	_eq(pal.form, "inline", "brick/the NES-002E is an in-line brick")
	_eq(pal.wall_plug.connector, "cee_7_16_plug", "brick/on a Europlug")
	_eq(pal.dc_plug.connector, "barrel_5_5x2_5", "brick/its plug a 5.5 x 2.5")
	_ok(pal.dc_plug.is_in_group(jack.snap_require), "brick/which goes into a 5.5 x 2.1 jack too")
	_loose(pal.get_node_or_null("Body") as RigidBody3D, "an in-line brick's body")
	_ok(pal.wall_plug.linear_damp > 1.0, "brick/its mains plug on the cord keeps the rope's damping",
		"linear_damp %s" % pal.wall_plug.linear_damp)
	var snes := _brick("snes_ac_adapter", "usa", Vector3(0, 0.3, 1))
	await _wait(2)
	_ok(not snes.dc_plug.is_in_group(jack.snap_require), "brick/a Super NES plug does not")
	# An inlet brick is fed by a figure-eight cord.
	var slim := _brick("ps2_slim_ac_adapter", "usa", Vector3(1.0, 0.3, 0.5))
	await _wait(4)
	_ok(slim.inlet != null and slim.wall_plug == null, "brick/the slim PS2's brick has a C8 inlet and no plug")
	var cord := _cord()
	await _wait(2)
	slim.inlet.pick_up_object(cord.appliance_plug)
	(plate.get_node("BottomPort") as PowerPort).pick_up_object(cord.wall_plug)
	await _wait(3)
	_ok(MainsPower.plug_live(slim.dc_plug), "brick/a live cord in its inlet: its DC plug has power")
	# The N64's NUS-002 docks into its back: the module is the plug.
	var n64 := await _machine("n64", "nintendo_64")
	var dock := n64.get_node_or_null("PowerInlet") as DcPort
	var module := _brick("n64_psu", "usa", Vector3(1.5, 0.3, 0.5))
	await _wait(4)
	_eq(module.form, "dock", "brick/the NUS-002 docks")
	_loose(module.dc_plug, "the N64 module (its DC plug)")
	_ok(_on_box_face(module.dc_plug, "AcAnchor"), "brick/its mains cord leaves the module, not the air",
		_anchor_off(module.dc_plug, "AcAnchor"))
	_ok(dock != null and module.dc_plug.is_in_group(dock.snap_require), "brick/into the N64's back")
	if dock != null:
		dock.pick_up_object(module.dc_plug)
		await _pull(plate.get_node("BottomPort") as PowerPort)
		(plate.get_node("BottomPort") as PowerPort).pick_up_object(module.wall_plug)
		await _wait(3)
		_ok(PowerInput.of(n64).is_live(), "brick/docked and in the wall: the N64 has power")
	# A battery pack has power of its own.
	var pack := _brick("dmg_battery_pack", "usa", Vector3(-1.0, 0.3, 0.5))
	await _wait(4)
	_ok(MainsPower.plug_live(pack.dc_plug), "brick/the DMG-03 pack is charged")
	_ok(_on_box_face(pack.get_node("Body"), "DcAnchor"), "brick/its lead leaves the pack, not the air",
		_anchor_off(pack.get_node("Body"), "DcAnchor"))
	await _clear()


## A cord anchor on `carrier` lies on a face of its collision box (within 1 mm).
func _on_box_face(carrier: Node, anchor_name: String) -> bool:
	var box := _collision_box(carrier)
	var anchor := carrier.get_node_or_null(anchor_name) as Node3D
	if anchor == null or box.size == Vector3.ZERO:
		return false
	var d := (anchor.position - box.get_center()).abs() - box.size * 0.5
	return d.x <= 0.001 and d.y <= 0.001 and d.z <= 0.001 and maxf(d.x, maxf(d.y, d.z)) >= -0.001


func _anchor_off(carrier: Node, anchor_name: String) -> String:
	var anchor := carrier.get_node_or_null(anchor_name) as Node3D
	return "%s in box %s" % [str(anchor.position) if anchor != null else "none",
		str(_collision_box(carrier))]


func _collision_box(carrier: Node) -> AABB:
	var col := carrier.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col == null or not (col.shape is BoxShape3D):
		return AABB()
	var size := (col.shape as BoxShape3D).size
	return AABB(col.position - size * 0.5, size)


## The DMG-05 Battery Case: four C cells in a bay of its own, full fresh from the
## menu, and its plug live only while every seat holds a cell.
func _test_case() -> void:
	_new_room()
	_ok(PowerBrickCatalog.for_machine("", "gb").has("dmg_battery_case"), "case/the Game Boy card offers the DMG-05")
	var case_ := _brick("dmg_battery_case", "", Vector3(-1.0, 0.3, 0.5))
	await _wait(6)
	_eq(case_.form, "battery_case", "case/the DMG-05 is a battery case")
	_eq(case_.dc_plug.connector, "barrel_3_5x1_35", "case/on the Game Boy's plug")
	var slots := CellSlots.of(case_)
	var covers := CoverSlots.of(case_)
	_ok(slots != null and slots.seats().size() == 4, "case/it has four seats, on the brick (what a save records)",
		str(slots.seats().size() if slots != null else -1))
	if slots == null or covers == null or covers.sockets().is_empty():
		await _clear()
		return
	_eq(CellSlots.size_of_seat(slots.seats()[0]), "C", "case/for C cells")
	_eq(slots.cells().size(), 4, "case/fresh from the menu it has its four C cells in")
	_ok(covers.is_on(covers.sockets()[0]), "case/its cover on")
	_ok(MainsPower.plug_live(case_.dc_plug), "case/full: its plug is live")
	# A Game Boy on it runs; a cell out and it is dead.
	var gb := await _machine("gb", "game_boy_primitive")
	var jack := gb.find_child("DcInPort", true, false) as DcPort
	if jack != null:
		jack.pick_up_object(case_.dc_plug)
		await _wait(4)
		_ok(PowerInput.of(gb).is_live(), "case/a Game Boy on the full case has power")
	await _pull(covers.slot(covers.sockets()[0]))
	await _wait(3)
	await _pull(slots.slot(slots.seats()[0]))
	await _wait(4)
	_ok(not MainsPower.plug_live(case_.dc_plug), "case/a cell out: its plug is dead")
	if jack != null:
		_ok(not PowerInput.of(gb).is_live(), "case/and the Game Boy on it has none")
	# A save's entry names the cells on the brick.
	var ids := {case_: 7}
	for cell: Variant in slots.cells().values():
		ids[(cell as Array)[0]] = ids.size() + 7
	var entry: Dictionary = ScenePersistence.new("arcade").serialize_node(case_, 7, ids)
	_ok(entry.has("cell_slots") and (entry["cell_slots"] as Dictionary).size() == 3,
		"case/a save records the three cells left", str(entry.get("cell_slots", {})))
	_ok(entry.has("cover_slots"), "case/and its cover")
	# A case that is not a fresh spawn (a save's, a room's own) is not filled.
	var bare := BRICK_SCENE.instantiate() as PowerBrick
	bare.brick_id = "dmg_battery_case"
	bare.position = Vector3(1.0, 0.3, 0.5)
	_room.add_child(bare)
	await _wait(6)
	_eq(CellSlots.of(bare).cells().size(), 0, "case/one not spawned from the menu comes empty")
	# The DMG-03 is still a sealed, charged pack.
	var pack := _brick("dmg_battery_pack", "usa", Vector3(-1.5, 0.3, 0.5))
	await _wait(4)
	_ok(CellSlots.of(pack) == null and MainsPower.plug_live(pack.dc_plug), "case/the DMG-03 has no bay and is charged")
	await _clear()


# ── saved and restored ───────────────────────────────────────────────────────

func _test_save() -> void:
	var plate := _new_room()
	var vcr := _spawn(VCR_SCENE, Vector3(0.6, 0.3, 0)) as VCRPlayer
	var wart := _brick("hvc_ac_adapter", "jpn", Vector3(-0.5, 0.3, 0.5))
	await _wait(8)
	var cord := vcr.power_input().captive as CaptiveMainsCord
	(plate.get_node("TopPort") as PowerPort).pick_up_object(cord.wall_plug)
	(plate.get_node("BottomPort") as PowerPort).pick_up_object(wart.wall_plug)
	await _wait(4)
	var sp := ScenePersistence.new("arcade")
	var ids := {vcr: 0, wart: 1}
	var entries := [sp.serialize_node(vcr, 0, ids), sp.serialize_node(wart, 1, ids)]
	_ok((entries[0] as Dictionary).has("mains_cord"), "save/a deck's entry carries its cord")
	_eq(str(((entries[0] as Dictionary)["mains_cord"] as Dictionary).get("port", "")), "TopPort",
		"save/and the socket its plug is in")
	_eq(str((entries[1] as Dictionary).get("kind", "")), "power_brick", "save/a brick saves as a lead")
	_eq(str((entries[1] as Dictionary).get("variant", "")), "jpn", "save/with its region's model")
	for e: Dictionary in entries:
		_eq(ScenePersistence._entry_validation_error(e, {0: true, 1: true}), "",
			"save/the entry validates (%s)" % e.get("type", ""))
	await _clear()
	# The same room again: its plate at the same path, which is how a save names it.
	var room_plate := _new_room()
	await _wait(3)
	var spawned := sp.instantiate_objects(_room, entries)
	await _wait(12)
	var vcr2 := spawned.get(0) as VCRPlayer
	var wart2 := spawned.get(1) as PowerBrick
	_ok(vcr2 != null and wart2 != null, "save/both came back")
	if vcr2 == null or wart2 == null:
		await _clear()
		return
	var cord2 := vcr2.power_input().captive as CaptiveMainsCord
	_ok(cord2 != null and PowerCord.socket_holding(cord2.wall_plug) == room_plate.get_node("TopPort"),
		"save/the deck's plug is back in its socket")
	_eq(wart2.variant, "jpn", "save/the brick is the same model")
	_ok(PowerCord.socket_holding(wart2.wall_plug) == room_plate.get_node("BottomPort"),
		"save/and back in the wall")
	# A deck's cord put away is saved put away.
	vcr2.set_mains_cord_hidden(true)
	await _wait(3)
	var hidden := sp.serialize_node(vcr2, 0, {vcr2: 0})
	_ok(bool((hidden.get("mains_cord", {}) as Dictionary).get("hidden", false)), "save/a hidden cord saves hidden")
	await _clear()


# ── the spawn menu's rows ────────────────────────────────────────────────────

func _test_spawn() -> void:
	var rows := PowerSpawnRows.cord_rows()
	var c13: Dictionary = rows[0]
	var c7: Dictionary = rows[1]
	_eq(str(c13["key"]), "cord_c13", "spawn/a C13 row")
	_eq(str(PowerSpawnRows.region_default(c13, "na")["token"]), "power_cord", "spawn/US: the 5-15P lead")
	_eq(str(PowerSpawnRows.region_default(c13, "uk")["token"]), "bs_1363_cord", "spawn/UK: the BS 1363 lead")
	_eq(str(PowerSpawnRows.region_default(c7, "eu")["token"]), "europlug_c7_cord", "spawn/Europe's C7: Europlug")
	_eq(str(PowerSpawnRows.region_default(c7, "za")["token"]), "europlug_c7_cord",
		"spawn/a region listing no C7 of its own still gets one that fits")
	var kept := PowerSpawnRows.default_of(c13, "bs_1363_cord", "na")
	_eq(str(kept["token"]), "bs_1363_cord", "spawn/MAKE DEFAULT beats the region")
	_eq(str(PowerSpawnRows.default_of(c13, "no_such_cord", "na")["token"]), "power_cord",
		"spawn/a default the row no longer lists falls back to the region")
	for v: Dictionary in c13["variants"]:
		_ok(ScenePersistence.LEAD_SCENES.has(str(v["token"])), "spawn/%s still spawns and restores" % v["token"])
	var nes := PowerSpawnRows.brick_row("nes_ac_adapter")
	_eq(str(PowerSpawnRows.region_default(nes, "uk")["id"]), "ukv", "spawn/NES adapter in the UK: the UK one")
	_eq(str(PowerSpawnRows.region_default(nes, "na")["id"]), "usa", "spawn/in the US: the US one")
	_eq(str(PowerSpawnRows.region_default(PowerSpawnRows.brick_row("snes_ac_adapter"), "uk")["id"]), "usa",
		"spawn/an adapter with no UK model: its first")
	var parsed := SpawnCatalog.parse_token(str(PowerSpawnRows.region_default(nes, "uk")["token"]))
	_eq(int(parsed["kind"]), SpawnCatalog.TokenKind.POWER_BRICK, "spawn/its token reads back as a brick")
	_eq(str(parsed["brick_id"]), "nes_ac_adapter", "spawn/which brick")
	_eq(str(parsed["variant"]), "ukv", "spawn/which model")
	var on_card := false
	for item: Dictionary in SpawnCatalog.items_for("nes"):
		if item.has("power_row") and str(item.get("spawn", "")) == PowerBrickCatalog.PREFIX + "nes_ac_adapter":
			on_card = true
	_ok(on_card, "spawn/the NES card offers its adapter")
	var c7_on_card := false
	for item: Dictionary in SpawnCatalog.items_for("dreamcast"):
		if item.has("power_row"):
			c7_on_card = true
	_ok(c7_on_card, "spawn/the Dreamcast card offers a figure-eight cord")
	# An adapter with a mains inlet of its own (the PSP-380's figure-eight) brings its
	# cord onto the card: it offered the brick and not the cord it cannot run without.
	var psp_c7 := false
	for item: Dictionary in SpawnCatalog.items_for("psp"):
		if item.has("power_row") and str((item["power_row"] as Dictionary).get("key", "")) == "cord_c7":
			psp_c7 = true
	_ok(psp_c7, "spawn/the PSP card offers the figure-eight cord its PSP-380 takes")

	# A row's mark: the flag of where the model was sold and the outlet its REAL plug
	# goes in. A US adapter's plug is a two-blade Type A; it showed North America's B.
	var snes := PowerSpawnRows.brick_row("snes_ac_adapter")
	var usa: Dictionary = (snes["variants"] as Array)[0]
	_eq(str(usa.get("plug", "")), "nema_1_15_plug", "spawn/a US adapter's variant names its plug")
	var mark := PowerSpawnRows.mark_of(usa)
	_ok(mark.begins_with(MainsRegions.flag_of("na")) and mark.ends_with(String.chr(0xF1109)),
		"spawn/its mark is the US flag and a Type A outlet, not North America's Type B", mark)
	_eq(MainsRegions.plug_type("nema_1_15_polarized_plug"), "Type A", "spawn/a polarized 1-15 is a Type A too")
	var us_cord := PowerSpawnRows.region_default(c13, "na")
	_ok(PowerSpawnRows.mark_of(us_cord).ends_with(String.chr(MainsRegions.glyph_of("na"))),
		"spawn/the US C13 lead's 5-15P is a Type B")
	# Every outlet glyph is in a symbols fallback: one in neither draws as tofu.
	var no_glyph: Array[String] = []
	for id: String in MainsRegions.ids():
		var cp := MainsRegions.glyph_of(id)
		var drawn := false
		for f: Font in MenuIcons.symbols().fallbacks:
			drawn = drawn or f.has_char(cp)
		if not drawn:
			no_glyph.append(id)
	_ok(no_glyph.is_empty(), "spawn/every region's outlet glyph is in a symbols font", str(no_glyph))
	_eq(MainsRegions.plug_glyph("ds_k_plug", "na"), MainsRegions.glyph_of("dk"),
		"spawn/a Type K plug wears Denmark's outlet")
	# A mod's model can say what it runs on (a PSone on the PlayStation's platform).
	var row := {"platform": "psx", "label": "Test PSone",
		"scene": "res://Scenes/Objects/system_models/game_boy_primitive.tscn",
		"power": {"inlet": "dc", "plug": "eiaj_03", "brick": "psone_ac_adapter"}}
	_eq(SystemModelRegistry.register_mod_row("power.test:psone", row, "power.test"), "",
		"spawn/a model row with its own power registers")
	_eq(str(PowerProfiles.for_machine("power.test:psone", "psx").get("plug", "")), "eiaj_03",
		"spawn/and its own power wins over its platform's figure-eight inlet")
	_eq(str(PowerProfiles.for_machine("power.test:psone", "psx").get("inlet", "")), "dc",
		"spawn/laid over it field by field: the inlet is the PSone's")
	# A handheld shell names only its jack, in the models' words, and keeps the
	# stand-in's cells, bay and adapter.
	var gb_row := {"platform": "gb", "label": "Test Game Boy", "handheld": true,
		"scene": "res://Scenes/Objects/system_models/game_boy_primitive.tscn",
		"power": {"takes": "EIAJ-01"}}
	_eq(SystemModelRegistry.register_mod_row("power.test:gb", gb_row, "power.test"), "",
		"spawn/a handheld row naming its jack registers")
	var gb_power := PowerProfiles.for_machine("power.test:gb", "gb")
	_eq(PowerProfiles.plug_of(gb_power), "eiaj_01", "spawn/its jack takes what it says")
	_eq(str(gb_power.get("cells", "")), "4 x AA", "spawn/and it keeps the stand-in's cells")
	_ok(gb_power.has("bay") and str(gb_power.get("brick", "")) == "dmg_battery_pack",
		"spawn/its bay and its adapter")
	# A platform with two stand-ins: a mod row takes the supply of the one it `replaces`,
	# not the first one's (an A1000 dressed by a mod had the A500's brick and DIN).
	var a1000_row := {"platform": "amiga", "label": "Test A1000", "replaces": "amiga1000_desktop",
		"scene": "res://Scenes/Objects/system_models/game_boy_primitive.tscn"}
	_eq(SystemModelRegistry.register_mod_row("power.test:a1000", a1000_row, "power.test"), "",
		"spawn/an A1000 row naming the stand-in it replaces registers")
	var a1000_power := PowerProfiles.for_machine("power.test:a1000", "amiga")
	_ok(str(a1000_power.get("inlet", "")) == "c14" and not a1000_power.has("brick") and not a1000_power.has("plug"),
		"spawn/it takes the A1000 stand-in's C14, not the A500's supply", str(a1000_power))
	SystemModelRegistry.drop_mod("power.test")
	_ok(PowerBrickCatalog.for_machine("", "psx").has("psone_ac_adapter"),
		"spawn/the PlayStation card offers the PSone's adapter")
	# An expansion with a supply of its own: its adapter is on the card it is spawned
	# from (its own card returns before the console's adapter rows).
	for unit_id: String in ["sega_32x", "sega_cd", "fds"]:
		var brick := str(PowerProfiles.for_machine(unit_id, "").get("brick", ""))
		var card := ExpansionCatalog.card_systemid(unit_id)
		var unit_there := false
		var brick_there := false
		for item: Dictionary in SpawnCatalog.items_for(card):
			var token := str(item.get("spawn", ""))
			if token == PowerBrickCatalog.PREFIX + brick and item.has("power_row"):
				brick_there = true
			if token == "expansion:%s" % unit_id:
				unit_there = true
		_ok(not brick.is_empty() and unit_there and brick_there,
			"spawn/the %s card offers the %s and its %s" % [card, unit_id, brick],
			"unit %s, brick %s" % [unit_there, brick_there])


## An arcade cabinet takes a kettle lead in the C14 inlet on its back; a deck a room
## authors (not spawned) starts with its own cord put away.
func _test_cabinet() -> void:
	var plate := _new_room()
	var cab := SYSTEM_SCENE.instantiate() as RetroSystem
	cab.systemid = "arcade"
	cab.model_id = "arcade_cabinet_generic"
	cab.position = Vector3(0, 0, 0.2)
	cab.freeze = true
	_room.add_child(cab)
	cab.add_to_group("spawned")
	await _wait(10)
	var input := cab.power_input()
	var inlet := cab.get_node_or_null("PowerInlet") as PowerPort
	_ok(inlet != null and input != null and input.inlets().has(inlet), "cabinet/an arcade cabinet has a mains inlet")
	_ok(input != null and input.captive == null, "cabinet/and no cord of its own")
	if inlet != null:
		_eq(inlet.connector, "iec_c13_plug", "cabinet/a C14: the kettle lead goes in")
		# Flush in the drawn back panel, which stands in from the bounds' rearmost point.
		var face := inlet.position.z - ApplianceMains.inlet_proud(inlet)
		var back := cab.body_aabb().position.z
		_ok(face >= back - 0.001 and face <= back + 0.06, "cabinet/set into its back",
			"inlet face %.3f, bounds' back %.3f" % [face, back])
		_ok(not input.is_live(), "cabinet/unplugged, no power")
		var lead := preload("res://Scenes/Objects/cables/power_cord.tscn").instantiate() as PowerCord
		_room.add_child(lead)
		await _wait(2)
		inlet.pick_up_object(lead.appliance_plug)
		(plate.get_node("TopPort") as PowerPort).pick_up_object(lead.wall_plug)
		await _wait(3)
		_ok(input.is_live(), "cabinet/its lead in the wall: power")
	var on_card := false
	for item: Dictionary in SpawnCatalog.items_for("arcade"):
		if item.has("power_row") and str((item["power_row"] as Dictionary).get("key", "")) == "cord_c13":
			on_card = true
	_ok(on_card, "cabinet/the arcade card offers the kettle lead")
	var authored := VCR_SCENE.instantiate() as VCRPlayer
	authored.position = Vector3(2, 0.5, 0)
	authored.freeze = true
	_room.add_child(authored)
	await _wait(6)
	var its: CaptiveMainsCord = authored.power_input().captive as CaptiveMainsCord
	_ok(its != null and its.hidden, "cabinet/a deck a room authors starts with its cord put away")
	_ok(authored.mains_live(), "cabinet/and counts as plugged in")
	authored.queue_free()
	await _clear()


# ── a mod's models (ModApi.override_power_brick) ─────────────────────────────

## A scene shaped as RetroXR-models' adapters are: a body box and empties named as
## theirs, saved where a mod's would load from.
func _fake_model(path: String, size: Vector3, center: Vector3, anchors: Dictionary) -> void:
	var root := Node3D.new()
	root.name = "FakeAdapter"
	var mesh := MeshInstance3D.new()
	mesh.name = "Body"
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.position = center
	root.add_child(mesh)
	mesh.owner = root
	for anchor_name: String in anchors:
		var a := Node3D.new()
		a.name = anchor_name
		a.position = anchors[anchor_name]
		root.add_child(a)
		a.owner = root
	var packed := PackedScene.new()
	packed.pack(root)
	ResourceSaver.save(packed, path)
	root.free()


func _test_models() -> void:
	var plate := _new_room()
	var brick_path := "user://power_test_brick.tscn"
	var wart_path := "user://power_test_wart.tscn"
	var plug_path := "user://power_test_plug.tscn"
	# The PAL NES brick's frame: floor at the origin, cords out of the +-Z ends.
	_fake_model(brick_path, Vector3(0.06, 0.05, 0.12), Vector3(0, 0.025, 0),
		{"DCCordAnchor": Vector3(0, 0.025, 0.06), "ACCordAnchor": Vector3(0, 0.025, -0.06)})
	# The US wart: blades out of the face along +Z, the body behind it, the lead out of the bottom.
	_fake_model(wart_path, Vector3(0.057, 0.1, 0.08), Vector3(0, -0.007, -0.04),
		{"DCCordAnchor": Vector3(0, -0.057, -0.032)})
	# The plug: the hood's face at the origin, the barrel in front, the lead 28.5 mm back.
	_fake_model(plug_path, Vector3(0.0096, 0.0096, 0.038), Vector3(0, 0, -0.0095),
		{"CordExit": Vector3(0, 0, -0.0285)})

	_ok(not PowerBrickCatalog.override_brick("no_such_brick", {"plug_model": plug_path}, "test.mod").is_empty(),
		"models/an unknown adapter is refused")
	_ok(not PowerBrickCatalog.override_brick("nes_ac_adapter", {"variants": {"kor": {"model": brick_path}}},
		"test.mod").is_empty(), "models/a region it was never sold in is refused")
	_ok(not PowerBrickCatalog.override_brick("nes_ac_adapter", {"dc_plug": "eiaj_03"}, "test.mod").is_empty(),
		"models/its plug's standard is the game's, not the mod's")
	_ok(not PowerBrickCatalog.override_brick("nes_ac_adapter",
		{"variants": {"eur": {"model": "res://mods/nothing/here.glb"}}}, "test.mod").is_empty(),
		"models/a scene that is not there is refused")
	var err := PowerBrickCatalog.override_brick("nes_ac_adapter", {"plug_model": plug_path,
		"variants": {"eur": {"model": brick_path}, "usa": {"model": wart_path}}}, "test.mod")
	_eq(err, "", "models/a mod dresses the NES adapter")
	_ok(not PowerBrickCatalog.override_brick("nes_ac_adapter", {"plug_model": plug_path}, "other.mod").is_empty(),
		"models/a second mod cannot dress it again")

	var pal := _brick("nes_ac_adapter", "eur", Vector3(0.5, 0.3, 0.5))
	var wart := _brick("nes_ac_adapter", "usa", Vector3(-0.5, 0.3, 0.5))
	var plain := _brick("nes_ac_adapter", "ukv", Vector3(0, 0.3, 1.0))
	await _wait(4)
	var body := pal.get_node("Body") as Node3D
	_ok(body.get_node_or_null("Model") != null and body.get_node_or_null("Box") == null,
		"models/the PAL brick wears the model, no box")
	var dc_anchor := body.get_node_or_null("DcAnchor") as Node3D
	_ok(dc_anchor != null and dc_anchor.position.distance_to(Vector3(0, 0.025, 0.06)) < 0.0005,
		"models/its DC cord leaves from the model's DCCordAnchor",
		str(dc_anchor.position) if dc_anchor != null else "none")
	_ok(dc_anchor != null and (-dc_anchor.transform.basis.z).dot(Vector3(0, 0, 1)) > 0.99,
		"models/out of the +Z end it is on")
	var shape := (body.get_node("CollisionShape3D") as CollisionShape3D).shape as BoxShape3D
	_ok(shape.size.distance_to(Vector3(0.06, 0.05, 0.12)) < 0.001, "models/its box is the model's",
		str(shape.size))
	_ok(pal.dc_plug.get_node_or_null("Model") != null and not (pal.dc_plug.get_node("PlugTip") as Node3D).visible,
		"models/its DC plug wears the plug model")
	_ok(pal.dc_plug.cable_anchor.distance_to(Vector3(0, 0, -0.0285)) < 0.0005,
		"models/the lead leaves the plug at its CordExit", str(pal.dc_plug.cable_anchor))
	_eq(pal.dc_plug.connector, "barrel_5_5x2_5", "models/and it is still the PAL 5.5 x 2.5 plug")
	_ok(wart.wall_plug.get_node_or_null("Model") != null and wart.wall_plug.get_node_or_null("Box") == null
		and not (wart.wall_plug.get_node("PlugTip") as Node3D).visible,
		"models/the US wart wears its model, blades and all")
	var wart_shape := (wart.wall_plug.get_node("CollisionShape3D") as CollisionShape3D).shape as BoxShape3D
	_ok(wart_shape.size.z <= 0.081, "models/the wart's box stops at its face, not its blades",
		str(wart_shape.size))
	var wart_anchor := wart.wall_plug.get_node_or_null("DcAnchor") as Node3D
	_ok(wart_anchor != null and (-wart_anchor.transform.basis.z).dot(Vector3(0, -1, 0)) > 0.99,
		"models/its lead leaves its bottom")
	_ok((plain.get_node("Body") as Node3D).get_node_or_null("Box") != null,
		"models/a region the mod gave no model keeps the primitive")
	(plate.get_node("TopPort") as PowerPort).pick_up_object(wart.wall_plug)
	await _wait(3)
	_ok(MainsPower.plug_live(wart.dc_plug), "models/a dressed wart still powers its plug")

	PowerBrickCatalog.drop_mod("test.mod")
	var again := _brick("nes_ac_adapter", "eur", Vector3(1.0, 0.3, 1.0))
	await _wait(4)
	_ok((again.get_node("Body") as Node3D).get_node_or_null("Box") != null,
		"models/the mod withdrawn, the box is back")
	await _clear()
	for path: String in [brick_path, wart_path, plug_path]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


# ── the Virtual Boy: its supply is on its controller ─────────────────────────

func _vb_pad(at: Vector3) -> VbController:
	var pad := VB_PAD.instantiate() as VbController
	pad.position = at
	pad.freeze = true
	_room.add_child(pad)
	pad.add_to_group("spawned")
	await _wait(6)
	return pad


func _test_vb() -> void:
	var plate := _new_room()
	var vb := await _machine("virtualboy", "virtual_boy_primitive")
	var input := PowerInput.of(vb)
	_ok(input != null and input.through.is_valid() and input.inlets().is_empty(),
		"vb/the console has no supply of its own: it comes through a controller")
	if input == null:
		await _clear()
		return
	vb.toggle_power()
	await _wait(2)
	_ok(not vb.is_powered_on, "vb/no controller: it will not switch on")
	_ok(input.why_not().begins_with("No controller plugged in"), "vb/and says so", input.why_not())

	var pad := await _vb_pad(Vector3(1.5, 0.5, 0))
	var pack := pad.get_power_unit()
	_ok(pack != null and pack.kind == "pack", "vb/a fresh controller comes with its battery pack on")
	if pack == null:
		await _clear()
		return
	var mount := pad.get_node("PackMount") as XRToolsSnapZone
	var on_back := pad.to_local(pack.global_position)
	_ok(on_back.distance_to(VbController.PACK_MOUNT_AT) < 0.002, "vb/on the controller's back", str(on_back))
	var cells := CellSlots.of(pack)
	_ok(cells != null and cells.seats().size() == 6, "vb/the pack has six seats",
		str(cells.seats().size() if cells != null else -1))
	_ok(cells != null and CellSlots.size_of_seat(cells.seats()[0]) == "AA", "vb/for AA cells")
	var covers := CoverSlots.of(pack)
	_ok(covers != null and covers.is_on(VbPowerUnit.LID_SOCKET), "vb/its end lid is on")
	_ok(cells != null and cells.is_blocked(), "vb/and with the lid on, nothing goes in")
	if cells == null or covers == null:
		await _clear()
		return
	# A cell's + end: the front layer's toward the lid (+Z), the back layer's away.
	var first := pack.find_child("BatteryAA1", true, false) as Node3D
	var fourth := pack.find_child("BatteryAA4", true, false) as Node3D
	_ok(first != null and first.transform.basis.z.dot(Vector3.BACK) > 0.99
		and fourth != null and fourth.transform.basis.z.dot(Vector3.FORWARD) > 0.99,
		"vb/front cells + toward the lid, back cells + toward the far end")
	_ok(first != null and first.position.y > fourth.position.y, "vb/the front layer is the one on the controller")

	vb.restore_controller_plug(0, pad.get_plug())
	await _wait(4)
	_ok(vb.get_port_controllers()[0] == pad, "vb/the controller is in the console's port")
	vb.toggle_power()
	await _wait(2)
	_ok(not vb.is_powered_on, "vb/an empty pack: no power")
	_ok(input.why_not().contains("Battery pack: No batteries (takes 6 AA)"), "vb/it says the pack is empty",
		input.why_not())

	await _pull(covers.slot(VbPowerUnit.LID_SOCKET))
	await _wait(3)
	_ok(not cells.is_blocked(), "vb/the lid off, the pack is open")
	var seats := cells.seats()
	for i in 5:
		cells.slot(seats[i]).pick_up_object(_cell())
	await _wait(3)
	var slide := pad.latching_power_switch()
	_ok(slide != null, "vb/the controller's POWER slide latches")
	slide.set_value(1.0)
	await _wait(3)
	_ok(not vb.is_powered_on, "vb/switch ON, five cells: nothing")
	_ok(input.why_not().contains("5 of 6 AA"), "vb/one short, it says so", input.why_not())
	cells.slot(seats[5]).pick_up_object(_cell())
	await _wait(4)
	_ok(vb.is_powered_on, "vb/the sixth cell in under a switch left ON: it comes on")
	_ok(input.describe().begins_with("Controller: Battery pack: Batteries (6 AA)"), "vb/its supply, said",
		input.describe())

	await _pull(mount)
	await _wait(4)
	_ok(pad.get_power_unit() == null, "vb/the pack is off the controller")
	_ok(not vb.is_powered_on, "vb/the pack taken off while running: it goes off")
	_ok(slide.value > 0.5, "vb/the switch still ON")

	# The tap in the pack's place, the Super NES adapter in it.
	var tap := VB_TAP.instantiate() as VbPowerUnit
	tap.position = Vector3(1.8, 0.5, 0.4)
	tap.freeze = true
	_room.add_child(tap)
	await _wait(3)
	_eq(tap.variant, "usa", "vb/a tap in North America is the US one")
	_eq(tap.jack.connector if tap.jack != null else "", "snes_dc_plug",
		"vb/which takes the Super NES adapter's plug")
	mount.pick_up_object(tap)
	await _wait(3)
	_ok(pad.get_power_unit() == tap, "vb/the tap goes on in the pack's place")
	_ok(not vb.is_powered_on, "vb/a tap with nothing in it: no power")
	var tap_covers := CoverSlots.of(tap)
	var tap_lid := tap_covers.slot(VbPowerUnit.TAP_LID_SOCKET) if tap_covers != null else null
	_ok(tap_lid != null and tap_covers.is_on(VbPowerUnit.TAP_LID_SOCKET), "vb/the tap comes with its lid on")
	_ok(not tap.jack.enabled, "vb/and with the lid on, its jack takes nothing")
	var lid_cover := tap_lid.picked_up_object as Node3D if tap_lid != null else null
	if tap_lid != null:
		await _pull(tap_lid)
	await _wait(3)
	_ok(tap.jack.enabled, "vb/the lid off, the jack is open")
	var snes := _brick("snes_ac_adapter", "usa", Vector3(0.5, 0.3, 0.5))
	await _wait(4)
	_ok(tap.jack.can_preview(snes.dc_plug), "vb/the SNS-002's plug fits the tap")
	tap.jack.pick_up_object(snes.dc_plug)
	(plate.get_node("TopPort") as PowerPort).pick_up_object(snes.wall_plug)
	await _wait(4)
	_ok(vb.is_powered_on, "vb/the adapter into the tap and the wall: on (its switch was left ON)")
	_ok(input.describe().begins_with("Controller: AC adapter tap: AC adapter, in a wall outlet"),
		"vb/its supply, said", input.describe())
	# The lid closes over the plug, as the real one closes over the SNS-002's.
	if tap_lid != null and lid_cover != null:
		tap_lid.pick_up_object(lid_cover)
	await _wait(3)
	_ok(tap_covers.is_on(VbPowerUnit.TAP_LID_SOCKET) and not snes.dc_plug.enabled,
		"vb/the lid back on over the plug: the plug cannot be pulled")
	_ok(vb.is_powered_on, "vb/and the console stays on")

	# The save: the controller names what is on it; the tap keeps its jack.
	var sp := ScenePersistence.new("arcade")
	var ids := {pad: 0, tap: 1}
	ids[snes] = 3
	var pad_entry := sp.serialize_node(pad, 0, ids)
	var tap_entry := sp.serialize_node(tap, 1, ids)
	var snes_entry := sp.serialize_node(snes, 3, ids)
	var in_tap := false
	for rec: Dictionary in snes_entry.get("plugs", []):
		if str(rec.get("port", "")) == "DcIn" and rec.get("device") == 1:
			in_tap = true
	_ok(in_tap, "save/vb: the adapter's plug is saved in the TAP's jack", str(snes_entry.get("plugs")))
	_eq(pad_entry.get("power_unit"), 1, "save/vb: the controller's entry names the unit on it")
	_eq(str(tap_entry.get("type", "")), "vb_ac_tap", "save/vb: a tap saves as one")
	_eq(str(tap_entry.get("variant", "")), "usa", "save/vb: with its jack")
	_eq(ScenePersistence._entry_validation_error(pad_entry, {0: true, 1: true}), "",
		"save/vb: the controller's entry validates")
	var bare := sp.serialize_node(await _vb_pad(Vector3(-1.0, 0.5, 0.5)), 2, {})
	_ok(bare.has("power_unit"), "save/vb: a pad with its pack in, but not in the map, still writes the key")

	# Unplugging the controller from the console cuts it.
	var port := vb.controller_ports().zones[0] as XRToolsSnapZone
	await _pull(port)
	await _wait(4)
	_ok(not vb.is_powered_on, "vb/the controller unplugged: off")
	_ok(input.why_not().begins_with("No controller plugged in"), "vb/and it says why", input.why_not())
	await _clear()

	# Restored: the tap on the pad, the plain old pad (no key) gets its pack.
	_new_room()
	await _wait(3)
	var old_pad := pad_entry.duplicate(true)
	old_pad.erase("power_unit")
	old_pad["id"] = 2
	var before := get_tree().get_nodes_in_group(VbPowerUnit.GROUP)
	snes_entry["plugs"] = (snes_entry["plugs"] as Array).filter(
		func(rec: Dictionary) -> bool: return str(rec.get("port", "")) == "DcIn")
	var spawned := sp.instantiate_objects(_room, [pad_entry, tap_entry, old_pad, snes_entry])
	await _wait(12)
	var pad2 := spawned.get(0) as VbController
	var tap2 := spawned.get(1) as VbPowerUnit
	var old2 := spawned.get(2) as VbController
	_ok(pad2 != null and tap2 != null and pad2.get_power_unit() == tap2, "save/vb: the tap is back on its pad")
	_ok(tap2 != null and tap2.jack != null and tap2.jack.connector == "snes_dc_plug", "save/vb: the same jack")
	_ok(old2 != null and old2.get_power_unit() != null and old2.get_power_unit().kind == "pack",
		"save/vb: a pad saved before packs comes back with one")
	var made := 0
	for n in get_tree().get_nodes_in_group(VbPowerUnit.GROUP):
		if not before.has(n):
			made += 1
	_eq(made, 2, "save/vb: and no other pack was made (the tap and the old pad's)")
	var snes2 := spawned.get(3) as PowerBrick
	_ok(snes2 != null and tap2 != null and tap2.jack.picked_up_object == snes2.dc_plug,
		"save/vb: the adapter's plug is back in the tap")
	await _clear()

	# Japan's tap takes the Famicom adapter's plug.
	var region := AppPrefs.mains_region
	AppPrefs.mains_region = "jp"
	_new_room()
	var jp := VB_TAP.instantiate() as VbPowerUnit
	_room.add_child(jp)
	await _wait(2)
	_eq(jp.variant, "jpn", "vb/a tap bought in Japan")
	_eq(jp.jack.connector if jp.jack != null else "", "barrel_5_5x2_1", "vb/takes the HVC-002's plug")
	AppPrefs.mains_region = region
	await _clear()


## A jack is named by the plug STANDARD it takes, in RetroXR-models' words: the NES
## takes the NES-002's 5.5 x 2.5, the (US) Game Gear the MK-2103's EIAJ-03, the Game
## Boy and the Lynx one 3.5 x 1.35, and a mod's row can say so with `takes`.
func _test_standards() -> void:
	_new_room()
	_eq(Connectors.of_takes("EIAJ-03"), "eiaj_03", "standards/a models BARREL key is a connector")
	_eq(Connectors.of_takes("3.5x1.35"), "barrel_3_5x1_35", "standards/the Game Boy's barrel")
	_eq(Connectors.of_takes("snes_dc_plug"), "snes_dc_plug", "standards/a keyed plug is named as it is")
	_eq(PowerProfiles.plug_of({"inlet": "dc", "takes": "EIAJ-01", "plug": "eiaj_03"}), "eiaj_01",
		"standards/a row's takes wins over its plug")
	for key: String in Connectors.BARRELS:
		_ok(Connectors.LABELS.has(Connectors.BARRELS[key]), "standards/%s has a label" % key)
	# Each shipped adapter's plug is what its model's params.py `barrel` says.
	var want := {"nes_ac_adapter": "barrel_5_5x2_5", "hvc_ac_adapter": "barrel_5_5x2_1",
		"dmg_battery_pack": "barrel_3_5x1_35", "lynx_ac_adapter": "barrel_3_5x1_35",
		"nokia_ac_adapter": "barrel_3_5x1_35",
		"gbc_ac_adapter": "eiaj_01", "psp_ac_adapter": "eiaj_02", "sega_mk2103_adapter": "eiaj_03",
		"psone_ac_adapter": "eiaj_03", "ps2_slim_ac_adapter": "eiaj_03", "jaguar_ac_adapter": "barrel_5_5x2_1",
		"gamegear_ac_adapter": "barrel_5_5x2_1", "sega_mk1602_adapter": "barrel_5_5x2_1",
		"hvc025_ac_adapter": "barrel_5_5x2_1", "sms_ac_adapter": "barrel_5_5x2_1",
		"pce_ac_adapter": "barrel_5_5x2_1", "tg16_ac_adapter": "barrel_5_5x2_1"}
	for id: String in want:
		for v: String in PowerBrickCatalog.variants_of(id):
			_eq(str(PowerBrickCatalog.variant(id, v).get("dc_plug", "")), want[id],
				"standards/%s (%s) has a %s plug" % [id, v, want[id]])
	var nes := await _machine("nes", "nes")
	var nes_jack := PowerInput.of(nes).inlets()[0] as DcPort
	_eq(nes_jack.connector, "barrel_5_5x2_5", "standards/the NES's jack takes 5.5 x 2.5")
	var hvc := _brick("hvc_ac_adapter", "jpn", Vector3(-0.5, 0.3, 0.5))
	var nes_us := _brick("nes_ac_adapter", "usa", Vector3(0.5, 0.3, 0.5))
	await _wait(4)
	_ok(nes_us.dc_plug.is_in_group(nes_jack.snap_require), "standards/the NES-002 goes into it")
	_ok(not hvc.dc_plug.is_in_group(nes_jack.snap_require),
		"standards/a Famicom adapter's 2.1 mm plug does not (its pin is 2.5)")
	await _clear()
	_new_room()
	var gg := await _machine("gamegear", "game_gear")
	var inlets := PowerInput.of(gg).inlets()
	var gg_jack: DcPort = inlets[0] as DcPort if not inlets.is_empty() else null
	_eq(gg_jack.connector if gg_jack != null else "none", "eiaj_03", "standards/the US Game Gear takes EIAJ-03")
	_eq(str(PowerProfiles.for_machine("game_gear", "gamegear").get("brick", "")), "sega_mk2103_adapter",
		"standards/its adapter is the MK-2103")
	var mk := _brick("sega_mk2103_adapter", "usa", Vector3(0.5, 0.3, 0.5))
	var pal_gg := _brick("gamegear_ac_adapter", "eur", Vector3(-0.5, 0.3, 0.5))
	await _wait(4)
	if gg_jack != null:
		_ok(mk.dc_plug.is_in_group(gg_jack.snap_require), "standards/the MK-2103 goes in")
		_ok(not pal_gg.dc_plug.is_in_group(gg_jack.snap_require),
			"standards/a European Game Gear adapter's 5.5 mm plug does not")
	await _clear()
	_new_room()
	# The Genesis's socket is its shell's moulded DC jack, beside the A/V OUT, not a
	# stand-in on the back (genesis_model.gd _DC_IN).
	var md := await _machine("genesis", "")
	var md_jack := PowerInput.of(md).inlets()[0] as DcPort
	var md_mouth := (md._model as Node).find_child("DCInPort", true, false) as Node3D
	_ok(md_mouth != null and md_jack.has_meta(&"on_model_inlet"),
		"standards/the Genesis's adapter goes in the moulded jack (DCInPort)")
	if md_mouth != null:
		_ok(md_jack.global_position.distance_to(md_mouth.global_position) < 0.002,
			"standards/its socket is at the moulded mouth",
			"%.1f mm" % (md_jack.global_position.distance_to(md_mouth.global_position) * 1000.0))
		_ok(not (md_jack.get_node("DcMouth") as Node3D).visible, "standards/and the stand-in jack is not drawn over it")
	await _clear()
	_new_room()
	var gb := await _machine("gb", "game_boy_primitive")
	var gb_jack := PowerInput.of(gb).inlets()[0] as DcPort
	var lynx := _brick("lynx_ac_adapter", "usa", Vector3(0.5, 0.3, 0.5))
	await _wait(4)
	_eq(gb_jack.connector, "barrel_3_5x1_35", "standards/the Game Boy's jack takes 3.5 x 1.35")
	_ok(lynx.dc_plug.is_in_group(gb_jack.snap_require), "standards/so the Lynx's adapter fits it, as it does")
	await _clear()
	# The Master System, PC Engine and TG-16 have their own adapters, and run on them.
	for row: Array in [["mastersystem", "sms_ac_adapter", "usa"], ["pcengine", "pce_ac_adapter", "jpn"],
			["tg16", "tg16_ac_adapter", "usa"]]:
		var plate := _new_room()
		var sys := await _machine(str(row[0]), "")
		_eq(str(PowerProfiles.for_machine("", str(row[0])).get("brick", "")), str(row[1]),
			"standards/the %s's adapter is %s" % row.slice(0, 2))
		_ok(PowerBrickCatalog.for_machine("", str(row[0])).has(str(row[1])),
			"standards/its card offers %s" % row[1])
		var ins := PowerInput.of(sys).inlets()
		var jack: DcPort = ins[0] as DcPort if not ins.is_empty() else null
		_ok(jack != null, "standards/the %s has a DC jack" % row[0])
		if jack == null:
			await _clear()
			continue
		var brick := _brick(str(row[1]), str(row[2]), Vector3(0.5, 0.3, 0.5))
		await _wait(4)
		_ok(brick.dc_plug.is_in_group(jack.snap_require), "standards/%s fits the %s" % [row[1], row[0]])
		jack.pick_up_object(brick.dc_plug)
		(plate.get_node("TopPort") as PowerPort).pick_up_object(brick.wall_plug)
		await _wait(4)
		_ok(PowerInput.of(sys).is_live(), "standards/the %s: its adapter in the wall, power" % row[0],
			PowerInput.of(sys).describe())
		(plate.get_node("TopPort") as PowerPort).drop_object()
		await _wait(2)
		await _clear()
	# A barrel adapter with no plug model of its own wears the game's generic plug (an
	# L one where its plug is much taller than wide), its body in the cord's colour; a
	# keyed plug keeps the primitive.
	_eq(DcPlugShape.model_path("eiaj_03", Vector3(0.0095, 0.0255, 0.0225)).get_file(), "barrel_plug_eiaj03_l.glb",
		"standards/a tall EIAJ-03 plug is the L one")
	_eq(DcPlugShape.model_path("barrel_3_5x1_35", Vector3(0.0079, 0.0079, 0.0335)).get_file(), "barrel_plug_3513.glb",
		"standards/a round 3.5 mm plug is the straight one")
	_eq(DcPlugShape.model_path("gc_dc_plug", Vector3(0.0178, 0.014, 0.0565)), "", "standards/a keyed plug has none")
	for key: String in DcPlugShape.MODELS:
		for tail: String in ["", "_l"]:
			var path := DcPlugShape.MODEL_DIR + "barrel_plug_%s%s.glb" % [DcPlugShape.MODELS[key], tail]
			_ok(ResourceLoader.exists(path), "standards/%s is in the game" % path.get_file())
	_new_room()
	var sms := _brick("sms_ac_adapter", "usa", Vector3(0.5, 0.3, 0.5))
	await _wait(4)
	var worn := sms.dc_plug.get_node_or_null("Model") as Node3D
	_ok(worn != null and worn.scene_file_path.ends_with("barrel_plug_5521.glb"),
		"standards/the MK-3025 wears the generic 5.5 x 2.1 plug", worn.scene_file_path if worn != null else "none")
	_ok(not (sms.dc_plug.get_node("PlugTip") as Node3D).visible, "standards/and not the primitive")
	var tinted := false
	if worn != null:
		for node: Node in worn.find_children("*", "MeshInstance3D", true, false):
			var mi := node as MeshInstance3D
			for i in mi.get_surface_override_material_count():
				var m := mi.get_surface_override_material(i) as StandardMaterial3D
				if m != null and m.albedo_color.is_equal_approx(Color8(26, 26, 28)):
					tinted = true
	_ok(tinted, "standards/its body takes the cord's colour")
	var exit := sms.dc_plug.cable_anchor
	_ok(exit.z < -0.02, "standards/its lead leaves the plug's back (CordExit)", str(exit))
	sms.drop_and_free()
	await _clear()


## The 32X takes its own adapter (ExpansionPower): a Genesis with an unpowered 32X
## on it will not start, and pulling the 32X's adapter switches the pair off.
func _test_expansion() -> void:
	var plate := _new_room()
	var md := await _machine("genesis", "")
	var unit := preload("res://Scenes/Objects/expansion.tscn").instantiate() as RetroExpansion
	unit.expansion_id = "sega_32x"
	unit.position = Vector3(-1, 0.5, 0)
	unit.freeze = true
	_room.add_child(unit)
	unit.add_to_group("spawned")
	await _wait(8)
	var jack := unit.get_node_or_null(ExpansionPower.INLET_NAME) as DcPort
	_ok(jack != null, "expansion/the 32X has its own DC IN")
	if jack == null:
		await _clear()
		return
	_eq(jack.connector, "eiaj_03", "expansion/which takes the MK-2103's EIAJ-03")
	var s := unit.size()
	# On the rear panel, where the shell draws it: (-18.9, 31.4, -53.7) mm in the GLB.
	# A barrel jack's point IS its face (it has no proud Inlet body, as a C8 does).
	var face := jack.position
	var shell := unit.get_node_or_null("Shell") as Node3D
	if shell != null:
		var want := shell.transform * Vector3(-0.01887, 0.0314, -0.05366)
		_ok(face.distance_to(want) < 0.001, "expansion/its face is the shell's jack mouth",
			"%s vs %s" % [face, want])
		_ok(not (jack.get_node("DcMouth") as Node3D).visible, "expansion/and the shell draws it, not the stand-in")
	_ok(jack.transform.basis.z.dot(Vector3.BACK) < -0.99, "expansion/facing out of the back (-Z)",
		str(jack.transform.basis.z))
	_ok(face.z < -s.z * 0.4, "expansion/on the back of the unit", str(face))
	# The Genesis on its own adapter, in the wall.
	var md_jack := PowerInput.of(md).inlets()[0] as DcPort
	var md_brick := _brick("sega_mk2103_adapter", "usa", Vector3(0.5, 0.3, 0.5))
	var x_brick := _brick("sega_mk2103_adapter", "usa", Vector3(-0.5, 0.3, 0.5))
	await _wait(4)
	md_jack.pick_up_object(md_brick.dc_plug)
	(plate.get_node("TopPort") as PowerPort).pick_up_object(md_brick.wall_plug)
	await _wait(3)
	unit.bind_to_host(md)
	await _wait(2)
	_ok(md.expansion_ids() == ["sega_32x"], "expansion/the 32X is on the Genesis")
	md.toggle_power()
	await _wait(2)
	_ok(not md.is_powered_on, "expansion/its 32X unplugged: the Genesis will not start")
	_ok(ExpansionPower.dead_unit(md) == unit, "expansion/and it is the 32X that has none")
	_ok(x_brick.dc_plug.is_in_group(jack.snap_require), "expansion/the MK-2103 fits the 32X")
	jack.pick_up_object(x_brick.dc_plug)
	(plate.get_node("BottomPort") as PowerPort).pick_up_object(x_brick.wall_plug)
	await _wait(3)
	_ok(PowerInput.of(unit).is_live(), "expansion/its own adapter in the wall: the 32X has power",
		PowerInput.of(unit).describe())
	md.toggle_power()
	await _wait(2)
	_ok(md.is_powered_on, "expansion/and the pair starts")
	# A save records the plug against the 32X (DcPort.get_device), so it comes back in it.
	var seats := x_brick.seating()
	var dc_seat: Dictionary = {}
	for seat: Dictionary in seats:
		if int(seat["end"]) == PowerBrick.END_DC:
			dc_seat = seat
	_ok(dc_seat.get("device") == unit and str(dc_seat.get("port", "")) == ExpansionPower.INLET_NAME,
		"expansion/a save names the 32X's PowerInlet", str(dc_seat))
	# Pulled from the wall, the 32X loses its supply, and the Genesis goes off.
	(plate.get_node("BottomPort") as PowerPort).drop_object()
	await _wait(4)
	_ok(not md.is_powered_on, "expansion/the 32X's adapter pulled: the Genesis switches off")
	unit.unbind_from_host()
	await _wait(2)
	md.toggle_power()
	await _wait(2)
	_ok(md.is_powered_on, "expansion/the 32X taken off, the Genesis runs alone again")
	md.power_off()
	unit.queue_free()
	await _clear()


## The 1541 has its supply inside: a C14 inlet on its back that the C13 Power Cord
## goes into. It is a device of its own on the serial bus, so the 64 starts with it
## switched off (it only has nothing in drive 8), and the C64 card offers the cord.
## ConnectorShapes.iec_inlet draws every IEC inlet PowerProfiles names, for any primitive
## to wear at its inlet (2026-12-16; the A1000's C14 first): its blades or pins inside the
## recess, nothing in front of the mouth, nothing outside the host's cutout; the C14's
## chamfers and earth on +Y, the line pair on -Y; a C18 with no earth; the C8P's squared
## lobe on +X (where the game's C7P plug, turned in to the inlet, has its own).
func _test_iec_draw() -> void:
	var kinds := {}
	for id: String in PowerProfiles._ROWS:
		var inlet := str((PowerProfiles._ROWS[id] as Dictionary).get("inlet", ""))
		if PowerProfiles.inlet_connector({"inlet": inlet}).begins_with("iec_"):
			kinds[inlet] = true
	kinds["c18"] = true
	_ok(kinds.has("c14") and kinds.has("c8") and kinds.has("c8p"), "iecdraw/PowerProfiles names the C14, C8 and C8P", str(kinds.keys()))
	for kind: String in kinds:
		var sts := {}
		for r: String in ["metal", "core", "cavity"]:
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			sts[r] = st
		var s := ConnectorShapes.Sink.new(sts, Transform3D.IDENTITY)
		var made := ConnectorShapes.iec_inlet(s, kind, 0.0, true)
		var cut := ConnectorShapes.iec_cutout(kind) * 0.5
		var metal := (sts["metal"] as SurfaceTool).commit_to_arrays()[Mesh.ARRAY_VERTEX] as PackedVector3Array
		var all := PackedVector3Array(metal)
		for r: String in ["core", "cavity"]:
			all.append_array((sts[r] as SurfaceTool).commit_to_arrays()[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		var inside := not all.is_empty()
		for v: Vector3 in all:
			var mm := v * 1000.0
			inside = inside and mm.z <= 0.001 and absf(mm.x) <= cut.x + 0.001 and absf(mm.y) <= cut.y + 0.001
		_ok(ConnectorShapes.has_iec_inlet(kind) and int(made.get("tris", 0)) > 40 and inside,
			"iecdraw/%s: drawn behind its mouth, inside its cutout" % kind, "%d triangles, cutout %s" % [int(made.get("tris", 0)), cut * 2.0])
		var mm_metal: Array[Vector3] = []
		for v: Vector3 in metal:
			mm_metal.append(v * 1000.0)
		var middle := mm_metal.filter(func(v: Vector3) -> bool: return absf(v.x) < 1.5)
		if kind in ["c14", "c18"]:
			var pair := mm_metal.filter(func(v: Vector3) -> bool: return absf(absf(v.x) - 7.0) < 1.5)
			# The blades' middles: the pair's 2 under the opening's, the earth's 2 over it.
			var mean_y := func(vs: Array) -> float: return vs.reduce(func(acc: float, v: Vector3) -> float: return acc + v.y, 0.0) / maxf(float(vs.size()), 1.0)
			var pair_low := not pair.is_empty() and float(mean_y.call(pair)) < -1.5
			var earth_ok := middle.is_empty() if kind == "c18" else (not middle.is_empty() and float(mean_y.call(middle)) > 1.5)
			var open := ConnectorShapes.c14_opening()
			var chamfered := not Geometry2D.is_point_in_polygon(Vector2(11.5, 7.5), open) and Geometry2D.is_point_in_polygon(Vector2(11.5, -7.5), open)
			_ok(pair_low and earth_ok and chamfered, "iecdraw/%s: the line pair under the middle, %s, the chamfers up" % [kind,
				"no earth" if kind == "c18" else "the earth over it"], "%d pair, %d middle" % [pair.size(), middle.size()])
		else:
			var open := ConnectorShapes.c8_opening(kind == "c8p")
			var squared := Geometry2D.is_point_in_polygon(Vector2(7.6, 3.6), open)
			var pins := mm_metal.filter(func(v: Vector3) -> bool: return absf(absf(v.x) - 4.3) < 1.3)
			_ok(squared == (kind == "c8p") and not Geometry2D.is_point_in_polygon(Vector2(-7.6, 3.6), open)
					and middle.is_empty() and pins.size() == mm_metal.size() and not pins.is_empty(),
				"iecdraw/%s: two pins 8.6 apart, %s" % [kind, "the +X lobe squared" if kind == "c8p" else "both lobes round"])
	# The C13 and C17 plugs go INTO those openings: what stands past their mouth is inside the outline, the right way up, and nearly to the floor.
	for plug: String in ["iec_c13_plug", "iec_c17_plug"]:
		var mesh := load("res://Scenes/Objects/cables/%s.res" % plug) as Mesh
		var open := ConnectorShapes.c14_opening()
		var clear := true
		var deep := 0.0
		for v: Vector3 in mesh.get_faces():
			if v.z > 0.0001:
				deep = maxf(deep, v.z * 1000.0)
				# A seated plug is turned half round to face the inlet: its +X is the inlet's -X.
				clear = clear and Geometry2D.is_point_in_polygon(Vector2(-v.x, v.y) * 1000.0, open)
		_ok(clear and deep > 11.0 and deep < float((ConnectorShapes.IEC_C14 as Dictionary)["depth"]),
			"iecdraw/%s: its front goes inside the inlet" % plug, "%.1f mm in, %s" % [deep, "clear" if clear else "through the wall"])
	for port: String in ["iec_c14_inlet", "iec_c18_inlet"]:
		var mesh := load("res://Scenes/Objects/cables/%s.res" % port) as Mesh
		_ok(absf(mesh.get_aabb().end.z) < 0.0001 and mesh.has_meta(&"stands"), "iecdraw/%s: its mouth is where the plug's is" % port, str(mesh.get_aabb()))
	_ok(not ConnectorShapes.has_iec_inlet("dc") and ConnectorShapes.iec_cutout("dc") == Vector2.ZERO, "iecdraw/a DC jack is not an IEC inlet")


## The Philips CD-i's MAINS A.C. is a C18 (a C14 with no earth pin): the two-pin C17
## lead goes in, and so does a C13 kettle lead (the same outline); a C17 does not go
## into a C14, whose earth pin it has no contact for. Its card offers the C17 lead.
func _test_c18() -> void:
	_new_room()
	_eq(PowerProfiles.inlet_connector({"inlet": "c18"}), "iec_c17_plug", "c18/a C18 inlet takes the C17 connector")
	_ok(Connectors.groups_of("iec_c13_plug").has("iec_c17_plug"), "c18/a C13 fits a C18")
	_ok(not Connectors.groups_of("iec_c17_plug").has("iec_c13_plug"), "c18/a C17 does not fit a C14")
	_eq(PowerSpawnRows.cord_end("nema_1_15_to_c17_cord"), "iec_c17_plug", "c18/the C17 lead's appliance end")
	var c17_row := {}
	for row: Dictionary in PowerSpawnRows.cord_rows():
		if str(row["key"]) == "cord_c17":
			c17_row = row
	_ok(not c17_row.is_empty() and str(PowerSpawnRows.region_default(c17_row, "na")["token"]) == "nema_1_15_to_c17_cord",
		"c18/a C17 cord row, the US lead its North American model")
	_ok(ScenePersistence.LEAD_SCENES.has("nema_1_15_to_c17_cord"), "c18/the C17 lead spawns and restores")
	var results := {}
	for token: String in ["nema_1_15_to_c17_cord", "power_cord"]:
		for port_path: String in ["res://Scenes/Objects/cables/iec_c18_port.tscn", "res://Scenes/Objects/cables/iec_c14_port.tscn"]:
			var port := load(port_path).instantiate() as PowerPort
			_room.add_child(port)
			var cord := ScenePersistence.load_scene(ScenePersistence.LEAD_SCENES[token]).instantiate() as PowerCord
			_room.add_child(cord)
			await _wait(2)
			# What a hand can put in: the zone's own gate (snap_require), which pick_up_object skips.
			results["%s>%s" % [token, port_path.get_file().get_basename()]] = cord.appliance_plug.is_in_group(port.snap_require)
			cord.queue_free()
			port.queue_free()
			await _wait(1)
	_ok(results.get("nema_1_15_to_c17_cord>iec_c18_port", false), "c18/the C17 lead seats in a C18", str(results))
	_ok(results.get("power_cord>iec_c18_port", false), "c18/a C13 kettle lead seats in a C18 too", str(results))
	_ok(not results.get("nema_1_15_to_c17_cord>iec_c14_port", true), "c18/a C17 is refused by a C14", str(results))
	_ok(results.get("power_cord>iec_c14_port", false), "c18/control: the C13 still seats in a C14", str(results))
	await _clear()


func _test_c1541() -> void:
	var plate := _new_room()
	var c64 := await _machine("c64", "c64_wedge")
	var unit := preload("res://Scenes/Objects/expansion.tscn").instantiate() as RetroExpansion
	unit.expansion_id = "c1541"
	unit.position = Vector3(-1, 0.5, 0)
	unit.freeze = true
	_room.add_child(unit)
	unit.add_to_group("spawned")
	await _wait(8)
	var jack := unit.get_node_or_null(ExpansionPower.INLET_NAME) as PowerPort
	_ok(jack != null, "c1541/the 1541 has a mains inlet of its own")
	if jack == null:
		await _clear()
		return
	_eq(jack.connector, "iec_c13_plug", "c1541/a C14, which takes the C13 Power Cord")
	_ok(jack.transform.basis.z.dot(Vector3.BACK) < -0.99, "c1541/facing out of the back (-Z)",
		str(jack.transform.basis.z))
	_ok(jack.position.z < -unit.size().z * 0.4, "c1541/on the back of the drive", str(jack.position))
	var c64_jack := PowerInput.of(c64).inlets()[0] as Node
	var c64_brick := _brick("c64_power_supply", "usa", Vector3(0.5, 0.3, 0.5))
	await _wait(4)
	c64_jack.call("pick_up_object", c64_brick.dc_plug)
	(plate.get_node("TopPort") as PowerPort).pick_up_object(c64_brick.wall_plug)
	await _wait(3)
	unit.bind_to_host(c64)
	await _wait(2)
	_ok(c64.expansion_ids().has("c1541"), "c1541/the 1541 is the 64's")
	_ok(not PowerInput.of(unit).is_live(), "c1541/unplugged, the 1541 has no power")
	_ok(ExpansionPower.dead_unit(c64) == null, "c1541/and that does not stop the 64")
	c64.toggle_power()
	await _wait(2)
	_ok(c64.is_powered_on, "c1541/the 64 starts with its drive off")
	c64.power_off()
	await _wait(2)
	var cord := load("res://Scenes/Objects/cables/power_cord.tscn").instantiate() as PowerCord
	_room.add_child(cord)
	await _wait(2)
	_ok(cord.appliance_plug.is_in_group(jack.snap_require), "c1541/the Power Cord's C13 fits it")
	jack.pick_up_object(cord.appliance_plug)
	(plate.get_node("BottomPort") as PowerPort).pick_up_object(cord.wall_plug)
	await _wait(4)
	_ok(PowerInput.of(unit).is_live(), "c1541/the cord in the wall: the 1541 has power",
		PowerInput.of(unit).describe())
	var tokens: Array = []
	for item: Dictionary in SpawnCatalog.items_for("c64"):
		tokens.append(str(item.get("spawn", "")))
	_ok(tokens.has("power_cord") or tokens.any(func(t: String) -> bool: return t.contains("cord")),
		"c1541/the C64's card offers a power cord", str(tokens))
	unit.unbind_from_host()
	cord.queue_free()
	unit.queue_free()
	await _clear()


## The Amiga 500 runs off its 312503 brick (the square DIN in POWER, no switch on it or on
## the brick), the Amiga 1000 off a kettle lead in its C14; the 1010 off the computer.
func _test_amiga() -> void:
	var plate := _new_room()
	var a500 := await _machine("amiga", "amiga500_wedge")
	var inlets := PowerInput.of(a500).inlets()
	var jack := inlets[0] as Node if not inlets.is_empty() else null
	_ok(jack is DcPort and (jack as DcPort).connector == "amiga500_power_plug", "amiga/the A500's inlet takes its square DIN",
		str(jack))
	if not jack is DcPort:
		await _clear()
		return
	a500.toggle_power()
	await _wait(2)
	_ok(not a500.is_powered_on, "amiga/unplugged, the A500 does not start")
	var brick := _brick("amiga500_power_supply", "usa", Vector3(0.5, 0.3, 0.5))
	await _wait(4)
	_ok(not brick.dc_plug.is_in_group("c128_power_plug"), "amiga/its plug is not the C128's")
	jack.call("pick_up_object", brick.dc_plug)
	(plate.get_node("TopPort") as PowerPort).pick_up_object(brick.wall_plug)
	await _wait(3)
	_ok(PowerInput.of(a500).is_live(), "amiga/the 312503 in the wall: the A500 has power", PowerInput.of(a500).describe())
	a500.toggle_power()
	await _wait(2)
	_ok(a500.is_powered_on, "amiga/and switches on")
	var drive := preload("res://Scenes/Objects/expansion.tscn").instantiate() as RetroExpansion
	drive.expansion_id = "amiga_1010"
	drive.position = Vector3(-1, 0.5, 0)
	drive.freeze = true
	_room.add_child(drive)
	drive.add_to_group("spawned")
	await _wait(6)
	_ok(drive.get_node_or_null(ExpansionPower.INLET_NAME) == null and not PowerProfiles.has_row("amiga_1010"),
		"amiga/the 1010 has no supply of its own: it runs off the computer")
	a500.power_off()
	drive.queue_free()
	await _clear()
	_new_room()
	var a1000 := await _machine("amiga", "amiga1000_desktop")
	var mains := PowerInput.of(a1000).inlets()
	_ok(not mains.is_empty() and mains[0] is PowerPort and (mains[0] as PowerPort).connector == "iec_c13_plug",
		"amiga/the A1000's inlet is a C14 for a kettle lead", str(mains))
	await _clear()


## The Sega CD and the Disk System's drive take their own 5.5 x 2.1 adapter, and the
## Game Boy Printer runs on six AA cells in a bay underneath.
func _test_units() -> void:
	var plate := _new_room()
	for row: Array in [["sega_cd", "sega_mk1602_adapter", "usa"], ["fds", "hvc025_ac_adapter", "jpn"]]:
		var unit := preload("res://Scenes/Objects/expansion.tscn").instantiate() as RetroExpansion
		unit.expansion_id = str(row[0])
		unit.freeze = true
		unit.position = Vector3(-1, 0.5, 0)
		_room.add_child(unit)
		unit.add_to_group("spawned")
		await _wait(6)
		var jack := unit.get_node_or_null(ExpansionPower.INLET_NAME) as DcPort
		_ok(jack != null and jack.connector == "barrel_5_5x2_1",
			"units/%s has its own 5.5 x 2.1 DC IN" % row[0], jack.connector if jack != null else "none")
		if jack == null:
			continue
		_ok(jack.position.z < -unit.size().z * 0.45, "units/%s's jack is on its back" % row[0], str(jack.position))
		# The FDS drive is a box and draws the stand-in jack; the Sega CD wears the
		# Model 2's shell, whose AC ADAPTOR mouth (DCInPort) the jack sits in, drawn by it.
		var shelled := unit.get_node_or_null("Shell") != null
		_ok((jack.get_node("DcMouth") as Node3D).visible != shelled,
			"units/%s's %s draws the jack" % [row[0], "shell" if shelled else "box"])
		var brick := _brick(str(row[1]), str(row[2]), Vector3(0.5, 0.3, 0.5))
		await _wait(4)
		_ok(brick.dc_plug.is_in_group(jack.snap_require), "units/its %s fits it" % row[1])
		_ok(not PowerInput.of(unit).is_live(), "units/%s: unplugged, no power" % row[0])
		jack.pick_up_object(brick.dc_plug)
		(plate.get_node("TopPort") as PowerPort).pick_up_object(brick.wall_plug)
		await _wait(4)
		_ok(PowerInput.of(unit).is_live(), "units/%s: its adapter in the wall, power" % row[0],
			PowerInput.of(unit).describe())
		(plate.get_node("TopPort") as PowerPort).drop_object()
		await _wait(2)
		brick.drop_and_free()
		unit.queue_free()
		await _wait(3)
	_ok(PowerBrickCatalog.for_machine("", "genesis").has("sega_mk1602_adapter"),
		"units/the Genesis card offers the Sega CD's MK-1602")
	# The Disk System's drive runs on six C cells too, with no adapter at all.
	_eq(CellSlots.size_of_seat("BatteryC3"), "C", "units/BatteryC3 is a C seat")
	var fds := preload("res://Scenes/Objects/expansion.tscn").instantiate() as RetroExpansion
	fds.expansion_id = "fds"
	fds.freeze = true
	fds.position = Vector3(-1, 0.5, 0)
	_room.add_child(fds)
	fds.add_to_group("spawned")
	await _wait(6)
	var fds_slots := CellSlots.of(fds)
	var fds_covers := CoverSlots.of(fds)
	_eq(fds_slots.seats().size() if fds_slots != null else -1, 6, "units/the drive has six seats")
	_ok(fds_slots != null and CellSlots.size_of_seat(fds_slots.seats()[0]) == "C", "units/for C cells")
	_ok(PowerInput.of(fds).describe().contains("No batteries (takes 6 C)"), "units/and says so",
		PowerInput.of(fds).describe())
	if fds_slots != null and fds_covers != null and not fds_covers.sockets().is_empty():
		await _pull(fds_covers.slot(fds_covers.sockets()[0]))
		await _wait(3)
		var c_cell := ScenePersistence.instantiate("battery_c") as XRToolsPickable
		var aa_cell := _cell()
		_room.add_child(c_cell)
		await _wait(2)
		var first_seat := fds_slots.slot(fds_slots.seats()[0])
		_ok(not aa_cell.is_in_group(first_seat.snap_require), "units/an AA does not fit a C seat")
		_ok(c_cell.is_in_group(first_seat.snap_require), "units/a C does")
		first_seat.pick_up_object(c_cell)
		for seat: String in fds_slots.seats().slice(1):
			var more := ScenePersistence.instantiate("battery_c") as XRToolsPickable
			_room.add_child(more)
			fds_slots.slot(seat).pick_up_object(more)
		await _wait(4)
		_ok(PowerInput.of(fds).is_live(), "units/six C cells in: the drive has power, no adapter",
			PowerInput.of(fds).describe())
	fds.queue_free()
	await _wait(3)
	# The printer: six AA underneath, nothing else.
	var printer := (load("res://Scenes/Objects/peripherals/gb_printer.tscn") as PackedScene).instantiate() as GbPrinter
	printer.freeze = true
	printer.position = Vector3(1, 0.5, 0)
	_room.add_child(printer)
	await _wait(6)
	var slots := CellSlots.of(printer)
	var covers := CoverSlots.of(printer)
	_eq(slots.seats().size() if slots != null else -1, 6, "units/the printer has six seats")
	_ok(slots != null and CellSlots.size_of_seat(slots.seats()[0]) == "AA", "units/for AA cells")
	var supply := PowerInput.of(printer)
	_ok(supply != null and not supply.is_live(), "units/no cells: the printer has no power")
	_ok(not printer.power_on(), "units/and will not switch on")
	_ok(not printer.is_powered_on, "units/it stays off")
	if slots != null and covers != null and not covers.sockets().is_empty():
		await _pull(covers.slot(covers.sockets()[0]))
		await _wait(3)
		for seat: String in slots.seats():
			slots.slot(seat).pick_up_object(_cell())
		await _wait(4)
		_ok(supply.is_live(), "units/six cells in: power", supply.describe())
	printer.queue_free()
	await _clear()


## A mod adds an adapter of its own (ModApi.register_power_brick): refused when the
## row is wrong, and when right it is on the Power tab and the cards it fits, builds,
## fits what its plug standard fits, and goes when the mod does.
func _test_mod_brick() -> void:
	var plate := _new_room()
	var good := {"label": "Test MK-1602", "fits": ["sega_cd", "genesis"], "takes": "5.5x2.1",
		"cord": Color8(200, 40, 40),
		"variants": {"usa": {"form": "wall_wart", "size_mm": [57.0, 85.0, 69.0], "dc": [0.0, -46.0, -34.0]}}}
	var bad := {
		"no label": {"takes": "5.5x2.1", "variants": good["variants"]},
		"an unknown plug": good.merged({"takes": "9x9"}, true),
		"no variants": good.merged({"variants": {}}, true),
		"an unknown model name": good.merged({"variants": {"mars": good["variants"]["usa"]}}, true),
		"a form with no anchor": good.merged({"variants": {"usa": {"form": "inline", "size_mm": [1, 2, 3],
			"dc": [0, 0, 0]}}}, true),
		"a field it does not have": good.merged({"voltage": 9}, true),
	}
	for why: String in bad:
		_ok(not PowerBrickCatalog.register_mod_brick("test.mod:bad", bad[why], "test.mod").is_empty(),
			"modbrick/refused: %s" % why)
	_ok(not PowerBrickCatalog.has("test.mod:bad"), "modbrick/and none of them was added")
	_ok(not PowerBrickCatalog.register_mod_brick("nes_ac_adapter", good, "test.mod").is_empty(),
		"modbrick/a shipped id is refused")
	_eq(PowerBrickCatalog.register_mod_brick("test.mod:mk1602", good, "test.mod"), "", "modbrick/a good row takes")
	_ok(PowerBrickCatalog.ids().has("test.mod:mk1602"), "modbrick/it is in the catalog")
	_eq(str(PowerBrickCatalog.variant("test.mod:mk1602", "usa").get("dc_plug", "")), "barrel_5_5x2_1",
		"modbrick/its plug is the BARREL key's connector")
	_ok(PowerBrickCatalog.for_machine("", "genesis").has("test.mod:mk1602"), "modbrick/on the Genesis card")
	var on_tab := false
	for row: Dictionary in PowerSpawnRows.brick_rows():
		if str(row.get("key", row.get("id", ""))).contains("test.mod:mk1602") 				or str(row).contains("test.mod:mk1602"):
			on_tab = true
	_ok(on_tab, "modbrick/and on the Power tab")
	var brick := _brick("test.mod:mk1602", "usa", Vector3(0.5, 0.3, 0.5))
	await _wait(4)
	_eq(brick.form, "wall_wart", "modbrick/it builds as its form")
	_eq(brick.wall_plug.connector, "nema_1_15_plug", "modbrick/with its model name's blades")
	var unit := preload("res://Scenes/Objects/expansion.tscn").instantiate() as RetroExpansion
	unit.expansion_id = "sega_cd"
	unit.freeze = true
	_room.add_child(unit)
	unit.add_to_group("spawned")
	await _wait(6)
	var jack := unit.get_node(ExpansionPower.INLET_NAME) as DcPort
	_ok(brick.dc_plug.is_in_group(jack.snap_require), "modbrick/it fits the Sega CD's jack")
	jack.pick_up_object(brick.dc_plug)
	(plate.get_node("TopPort") as PowerPort).pick_up_object(brick.wall_plug)
	await _wait(4)
	_ok(PowerInput.of(unit).is_live(), "modbrick/and powers it", PowerInput.of(unit).describe())
	_ok(not PowerBrickCatalog.register_mod_brick("test.mod:mk1602", good, "other.mod").is_empty(),
		"modbrick/a second mod cannot take the same id")
	PowerBrickCatalog.drop_mod("test.mod")
	_ok(not PowerBrickCatalog.has("test.mod:mk1602"), "modbrick/the mod gone, it is gone")
	await _clear()


## A stand-in desktop hand for the spawn menu: the pivot it looks up, and a
## grabber that keeps what it was handed.
class FakeGrabber:
	extends Node3D
	var given: Node = null
	# As DesktopPickup does, it puts what it is handed where it will be held: the
	# rest of a lead is hung under the held part, not under the camera.
	func grab_spawned(obj: Node, _spawned_at: Vector3 = Vector3.INF) -> void:
		given = obj
		if obj is Node3D:
			(obj as Node3D).global_position = global_position
	func is_holding() -> bool:
		return false


class FakeHand:
	extends Node3D
	var grabber := FakeGrabber.new()
	func owner_pickup() -> Node:
		return grabber


## A travel adapter, a power strip and an AC adapter spawn INTO the hand that asked
## (their roots are plain Node3Ds: they used to be left standing by the menu).
func _test_spawn_hand() -> void:
	_new_room()
	var hand := FakeHand.new()
	hand.add_to_group("desktop_hand")
	_room.add_child(hand)
	hand.add_child(hand.grabber)
	# Where a hand is: a metre up, in front of the menu; and a floor under it all.
	hand.grabber.position = Vector3(0.2, 1.0, -0.4)
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var floor_box := BoxShape3D.new()
	floor_box.size = Vector3(6, 0.02, 6)
	floor_shape.shape = floor_box
	floor_body.add_child(floor_shape)
	floor_body.position.y = -0.01
	_room.add_child(floor_body)
	# The production controller and its real menu, as power_spawn_menu_probe builds
	# them; "test" names no room, so it restores no slot.
	var scene_before := str(SceneManager.current_scene_id)
	SceneManager.current_scene_id = "test"
	var ctl := Node3D.new()
	ctl.position = Vector3(0, 1.2, 0)
	ctl.name = "SpawnMenuController"
	ctl.set_script(load("res://Scripts/UI/spawn_menu/spawn_menu_controller.gd"))
	var menu_viewport := (load("res://addons/godot-xr-tools/objects/viewport_2d_in_3d.tscn") as PackedScene) 		.instantiate() as XRToolsViewport2DIn3D
	menu_viewport.name = "SpawnMenuViewport"
	menu_viewport.scene = load("res://Scenes/UI/spawn_menu.tscn")
	ctl.add_child(menu_viewport)
	_room.add_child(ctl)
	await _wait(4)
	for spec: Array in [["travel_adapter", "WallPlug"], ["power_strip", "Body"],
			["power_brick:nes_ac_adapter", "WallPlug"], ["power_brick:ps2_slim_ac_adapter", "Body"],
			["power_brick:n64_psu", "DcPlug"]]:
		var token := str(spec[0])
		var obj: Node3D = null
		if token.begins_with(PowerBrickCatalog.PREFIX):
			var b := BRICK_SCENE.instantiate() as PowerBrick
			b.brick_id = token.trim_prefix(PowerBrickCatalog.PREFIX)
			obj = b
		else:
			obj = ScenePersistence.instantiate(token) as Node3D
		hand.grabber.given = null
		ctl.call("_place_spawned", obj, token)
		await _wait(3)
		var given := hand.grabber.given as Node
		_ok(given != null and given is XRToolsPickable and given.name == str(spec[1]) 				and obj.is_ancestor_of(given),
			"spawnhand/%s goes into the hand by its %s" % [token, spec[1]],
			str(given.name) if given != null else "nothing handed over")
		obj.queue_free()
		await _wait(2)
	# Every lead: a power cord by its appliance end; a composite lead by its yellow
	# plug; a console AV cable by its console plug; a symmetric lead by its A end; a
	# lead with a body (headphones, RF switch, antenna) by the body.
	var cables := "res://Scenes/Objects/cables/%s.tscn"
	var leads := [
		[cables % "power_cord", "AppliancePlug"],
		[cables % "nema_1_15_to_c7_cord", "AppliancePlug"],
		[cables % "bs_1363_c7_cord", "AppliancePlug"],
		[cables % "composite_cable", "yellow"],
		[cables % "mono_composite_cable", "yellow"],
		["res://Scenes/Objects/system_models/nintendo_64/n64_av_cable.tscn", "PlugA0"],
		["res://Scenes/Objects/system_models/dreamcast/dc_av_cable.tscn", "PlugA0"],
		[cables % "ps2_av_cable", "PlugA0"],
		[cables % "speaker_cable", "PlugA0"],
		[cables % "trs_cable", "PlugA0"],
		[cables % "vga_cable", "PlugA0"],
		[cables % "hdmi_cable", "PlugA0"],
		[cables % "gb_link_cable", "PlugA0"],
		[cables % "ilink_cable", "PlugA0"],
		[cables % "ethernet_cable", "PlugA0"],
		[cables % "link_cable", "PlugA0"],
		[cables % "psx_link_cable", "PlugA0"],
		[cables % "saturn_link_cable", "PlugA0"],
		[cables % "jag_link_cable", "PlugA0"],
		[cables % "gc_gba_cable", "PlugA0"],
		[cables % "sp_phones_adapter", "PlugA0"],
		["res://Scenes/Objects/appliances/headphones.tscn", "Body"],
		["res://Scenes/Objects/appliances/ngage_headset.tscn", "Body"],
		["res://Scenes/Objects/appliances/rf_switch.tscn", "Body"],
		["res://Scenes/Objects/appliances/antenna.tscn", "Body"],
	]
	for spec: Array in leads:
		var path := str(spec[0])
		var obj := (load(path) as PackedScene).instantiate() as Node3D
		hand.grabber.given = null
		ctl.call("_place_spawned", obj, path.get_file().get_basename())
		await _wait(3)
		var given := hand.grabber.given as Node
		var want := str(spec[1])
		var ok := given != null and given is XRToolsPickable and obj.is_ancestor_of(given)
		if ok and want == "yellow":
			var cable := obj as CompositeCable
			var idx := int(str(given.name).trim_prefix("PlugA"))
			ok = str(given.name).begins_with("PlugA") and cable.cord_count() > 1 				and cable.cord_colors[idx].is_equal_approx(RcaJack.COMPOSITE_YELLOW)
		elif ok:
			ok = given.name == want
		_ok(ok, "spawnhand/%s goes into the hand by its %s" % [path.get_file().get_basename(), want],
			str(given.name) if given != null else "nothing handed over")
		# The rest of it hangs under the hand and, a second on, has not gone through
		# the floor (nor been left out by the menu).
		if given != null:
			(given as RigidBody3D).freeze = true
			await get_tree().create_timer(1.0).timeout
			var worst := ""
			for n in obj.find_children("*", "XRToolsPickable", true, false):
				var part := n as Node3D
				if part == given or given.is_ancestor_of(part) or part.is_ancestor_of(given):
					continue
				var p := part.global_position
				if p.y < -0.005 or Vector2(p.x - 0.2, p.z + 0.4).length() > 0.6:
					worst = "%s at %s" % [part.name, p]
			_ok(worst.is_empty(), "spawnhand/%s: the rest stays by the hand, above the floor"
				% path.get_file().get_basename(), worst)
		obj.queue_free()
		await _wait(2)
	# A table top just under the hand: the rest rests on it rather than starting
	# inside it.
	var table := StaticBody3D.new()
	var table_shape := CollisionShape3D.new()
	var table_box := BoxShape3D.new()
	table_box.size = Vector3(1.0, 0.04, 1.0)
	table_shape.shape = table_box
	table.add_child(table_shape)
	table.position = Vector3(0.2, 0.88, -0.4)
	_room.add_child(table)
	await _wait(2)
	var on_table := (load(cables % "composite_cable") as PackedScene).instantiate() as CompositeCable
	ctl.call("_place_spawned", on_table, "composite_cable")
	await _wait(2)
	var lowest := 9.0
	for n in on_table.find_children("Plug*", "XRToolsPickable", false, false):
		if n != hand.grabber.given:
			lowest = minf(lowest, (n as Node3D).global_position.y)
	_ok(lowest >= 0.9, "spawnhand/with a table just under the hand, the rest starts on it, not in it",
		"lowest %.3f" % lowest)
	on_table.queue_free()
	table.queue_free()
	await _wait(2)
	# The yellow plug by its colour, not its place: a composite lead whose yellow cord
	# comes last is still taken by it.
	var odd := (load(cables % "composite_cable") as PackedScene).instantiate() as CompositeCable
	odd.cord_colors = PackedColorArray([RcaJack.AUDIO_WHITE, RcaJack.AUDIO_RED,
		RcaJack.COMPOSITE_YELLOW])
	hand.grabber.given = null
	ctl.call("_place_spawned", odd, "composite_cable")
	await _wait(3)
	_eq(str(hand.grabber.given.name) if hand.grabber.given != null else "nothing", "PlugA2",
		"spawnhand/a lead whose yellow cord is its third goes in by that one")
	odd.queue_free()
	await _wait(2)
	ctl.queue_free()
	SceneManager.current_scene_id = scene_before
	await _clear()



## Everything that runs on a supply of its own shows it on its menu: the Power
## section (PowerMenuRows) in the generic panel, through its power_input(). The
## printer, the NES Satellite, the Super Scope, the Virtual Boy's pack and an
## expansion with its own adapter had none; a unit run off its console still has
## none.
func _test_power_menus() -> void:
	_new_room()
	var objects := {
		"gb_printer": ScenePersistence.instantiate("gb_printer"),
		"super_scope": ScenePersistence.instantiate("super_scope"),
		"nes_satellite": (load("res://Scenes/Objects/controllers/nes/nes_satellite.tscn") as PackedScene).instantiate(),
		"vb_battery_pack": ScenePersistence.instantiate("vb_battery_pack"),
	}
	for unit_id: String in ["sega_32x", "fds", "satellaview", "nintendo_64dd"]:
		var unit := preload("res://Scenes/Objects/expansion.tscn").instantiate() as RetroExpansion
		unit.expansion_id = unit_id
		objects[unit_id] = unit
	var x := 0.0
	for key: String in objects:
		var obj := objects[key] as Node3D
		if obj is RigidBody3D:
			(obj as RigidBody3D).freeze = true
		obj.position = Vector3(x, 0.5, 0)
		x += 0.6
		_room.add_child(obj)
		obj.add_to_group("spawned")
	await _wait(8)
	for key: String in objects:
		var obj := objects[key] as Node3D
		var expect := key != "nintendo_64dd"
		ObjectOptionsPanel.toggle_for(obj, null)
		await _wait(6)
		var panel := obj.get_node_or_null(ObjectOptionsPanel.NODE_NAME) as ObjectOptionsPanel
		var vp: SubViewport = panel._ui_viewport() if panel != null else null
		var ui: Node = vp.get_child(0) if vp != null and vp.get_child_count() > 0 else null
		var rows: Node = ui.find_child("PowerRows", true, false) if ui != null else null
		if expect:
			_ok(rows != null, "menus/%s's menu shows what it runs on" % key)
		else:
			_ok(ui != null and rows == null, "menus/%s runs off its console: no Power section" % key)
		if panel != null:
			panel.hide_panel()
	await _clear()


# ── a mains cord wired in (SystemPower.CORD_INLET) ───────────────────────────

## A profile whose `inlet` is "cord" (the PC-FX's, xenu.pcfx): the machine wears its own
## mains cord, as a deck does, and has no socket to plug one into.
func _test_cord_inlet() -> void:
	_new_room()
	var had: Variant = PowerProfiles.extra.get("saturn")
	PowerProfiles.extra["saturn"] = {"inlet": SystemPower.CORD_INLET}
	var sys := await _machine("saturn")
	if had == null:
		PowerProfiles.extra.erase("saturn")
	else:
		PowerProfiles.extra["saturn"] = had
	var input := PowerInput.of(sys)
	_ok(input != null and input.captive is CaptiveMainsCord, "cord/the machine wears its own mains cord",
		str(input.captive if input != null else null))
	_ok(sys.get_node_or_null(SystemPower.INLET_NAME) == null, "cord/and has no inlet to plug one into")
	_ok(input != null and not input.is_live(), "cord/its cord not in the wall: no power")
	await _clear()
