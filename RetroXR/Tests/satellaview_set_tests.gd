## The Satellaview set's power and wiring: the SHVC-032 adapter, the unit's DC IN, DC OUT and BS IN, the SHVC-033
## relay into the Super Famicom, and the SHVC-030 AV selector.
##
##   godot --headless --path RetroXR res://Tests/satellaview_set_tests.tscn [-- --only=<group>]
##
## Groups: jacks/ relay/ save/.
extends "res://Tests/test_suite.gd"

const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const EXPANSION_SCENE := preload("res://Scenes/Objects/expansion.tscn")
const BRICK_SCENE := preload("res://Scenes/Objects/power/power_brick.tscn")
const OUTLET := preload("res://Scenes/Objects/room/wall_outlet.tscn")

var _only := ""
var _room: Node3D = null


func _ready() -> void:
	suite_tag = "svset"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.substr(7)
	get_tree().create_timer(120.0).timeout.connect(func() -> void:
		print("[svset] TIMEOUT")
		get_tree().quit(1))
	var sim_before := AppPrefs.power_simulation
	var region_before := AppPrefs.mains_region
	AppPrefs.mains_region = "jp"
	AppPrefs.power_simulation = true
	if _want("jacks"):
		await _test_jacks()
	if _want("relay"):
		await _test_relay()
	AppPrefs.power_simulation = sim_before
	AppPrefs.mains_region = region_before
	_finish()


func _want(group: String) -> bool:
	return _only.is_empty() or _only == group


func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().process_frame


func _new_room() -> WallOutlet:
	_room = Node3D.new()
	_room.name = "SvRoom"
	add_child(_room)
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
		_room.queue_free()
	_room = null
	await _wait(3)


## A Super Famicom: the plain console with the 5.5 x 2.1 DC IN the Super Famicom has (its model comes with a mod).
func _machine() -> RetroSystem:
	PowerProfiles.extra["snes"] = {"inlet": "dc", "plug": "barrel_5_5x2_1"}
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = "snes"
	sys.model_id = "sfc"
	sys.position = Vector3(1, 0.5, 0)
	sys.freeze = true
	_room.add_child(sys)
	sys.add_to_group("spawned")
	await _wait(6)
	PowerProfiles.extra.erase("snes")
	sys._libretro.content_load_failed.disconnect(sys._on_content_load_failed)
	sys.core_start_stand_in = func() -> void: pass
	return sys


func _unit() -> RetroExpansion:
	var unit := EXPANSION_SCENE.instantiate() as RetroExpansion
	unit.expansion_id = "satellaview"
	unit.position = Vector3(-1, 0.5, 0)
	unit.freeze = true
	_room.add_child(unit)
	unit.add_to_group("spawned")
	await _wait(8)
	return unit


func _brick(id: String, at: Vector3) -> PowerBrick:
	var brick := BRICK_SCENE.instantiate() as PowerBrick
	brick.brick_id = id
	brick.variant = "jpn"
	brick.position = at
	_room.add_child(brick)
	brick.add_to_group("spawned")
	return brick


## The unit's three jacks, where the shell draws them, and the adapter powering it and its DC OUT.
func _test_jacks() -> void:
	var plate := _new_room()
	var unit := await _unit()
	var dc_in := unit.get_node_or_null(ExpansionPower.INLET_NAME) as DcPort
	var dc_out := unit.get_node_or_null("%s/%s" % [ExpansionPower.OUTLET_HOLDER, ExpansionPower.OUTLET_NAME]) as DcPort
	var bs_in := unit.get_node_or_null("BsIn") as DcPort
	_ok(dc_in != null and dc_out != null and bs_in != null, "jacks/the Satellaview has a DC IN, a DC OUT and a BS IN")
	if dc_in == null or dc_out == null or bs_in == null:
		await _clear()
		return
	_eq(dc_in.connector, "snes_dc_plug", "jacks/its DC IN takes the Super NES's fat plug")
	_eq(dc_out.connector, "snes_dc_plug", "jacks/and so does its DC OUT")
	_eq(bs_in.connector, "satellaview_bs", "jacks/its BS IN takes the BS lead's pin")
	var s := unit.size()
	for jack: DcPort in [dc_in, dc_out, bs_in]:
		var at := unit.to_local(jack.global_position)
		_ok(at.z < -s.z * 0.4, "jacks/%s is on the back" % jack.name, str(at))
		_ok(jack.global_transform.basis.z.dot(unit.global_transform.basis.z) < -0.99, "jacks/%s faces out of it" % jack.name)
	var a := unit.to_local(dc_in.global_position)
	var b := unit.to_local(dc_out.global_position)
	var c := unit.to_local(bs_in.global_position)
	_ok(absf(a.x - b.x - 0.015) < 0.002 and absf(c.x - a.x - 0.0156) < 0.002, "jacks/DC OUT, DC IN, BS IN 15 mm apart in a row",
		"%s %s %s" % [b, a, c])
	# No supply: the unit is dead, and so is its DC OUT.
	_ok(not PowerInput.of(unit).is_live(), "jacks/nothing in its DC IN: no power", PowerInput.of(unit).describe())
	_ok(not MainsPower.socket_live(dc_out), "jacks/and none at its DC OUT")
	# The SHVC-032 straight into its DC IN, in the wall.
	var brick := _brick("shvc032_ac_adapter", Vector3(0.5, 0.3, 0.5))
	await _wait(4)
	_eq(brick.form, "inline", "jacks/the SHVC-032 is a desk brick")
	_ok(brick.dc_plug.is_in_group(dc_in.snap_require), "jacks/its plug fits the Satellaview's DC IN")
	dc_in.pick_up_object(brick.dc_plug)
	(plate.get_node("TopPort") as PowerPort).pick_up_object(brick.wall_plug)
	await _wait(4)
	_ok(PowerInput.of(unit).is_live(), "jacks/the SHVC-032 in the wall: the Satellaview has power", PowerInput.of(unit).describe())
	_ok(MainsPower.socket_live(dc_out), "jacks/and its DC OUT has power")
	(plate.get_node("TopPort") as PowerPort).drop_object()
	await _wait(4)
	_ok(not MainsPower.socket_live(dc_out), "jacks/pulled from the wall: its DC OUT has none")
	await _clear()


## The SHVC-033 in the Super Famicom's DC IN carries the Satellaview's DC OUT up: the set runs off one adapter.
func _test_relay() -> void:
	var plate := _new_room()
	var sfc := await _machine()
	var unit := await _unit()
	unit.bind_to_host(sfc)
	await _wait(3)
	_ok(sfc.expansion_ids() == ["satellaview"], "relay/the Super Famicom stands on the Satellaview")
	var sfc_jack := PowerInput.of(sfc).inlets()[0] as DcPort
	var dc_in := unit.get_node(ExpansionPower.INLET_NAME) as DcPort
	var dc_out := unit.get_node("%s/%s" % [ExpansionPower.OUTLET_HOLDER, ExpansionPower.OUTLET_NAME]) as DcPort
	var relay := _brick("shvc033_relay", Vector3(0.0, 0.3, 0.5))
	var brick := _brick("shvc032_ac_adapter", Vector3(0.5, 0.3, 0.5))
	await _wait(4)
	_eq(relay.form, "relay", "relay/the SHVC-033 is a relay")
	_ok(relay.wall_plug == null, "relay/with no mains side")
	_ok(relay.spawn_hold_target() == relay.dc_plug, "relay/held by its body, which is its plug")
	_ok(relay.dc_plug.is_in_group(sfc_jack.snap_require), "relay/its plug fits the Super Famicom's DC IN",
		"%s needs %s; plug %s in %s" % [sfc_jack.connector, sfc_jack.snap_require, relay.dc_plug.connector, str(relay.dc_plug.get_groups())])
	sfc_jack.pick_up_object(relay.dc_plug)
	await _wait(3)
	_ok(relay.relay_outlet() == dc_out, "relay/seated, it draws from the Satellaview's DC OUT")
	_ok(not PowerInput.of(sfc).is_live(), "relay/nothing feeds the Satellaview: the console has no power",
		PowerInput.of(sfc).describe())
	dc_in.pick_up_object(brick.dc_plug)
	(plate.get_node("TopPort") as PowerPort).pick_up_object(brick.wall_plug)
	await _wait(4)
	_ok(PowerInput.of(sfc).is_live(), "relay/the SHVC-032 in the wall: the console has power through the relay",
		PowerInput.of(sfc).describe())
	_ok(PowerInput.of(sfc).describe().to_lower().contains("power relay"), "relay/and says it is the relay",
		PowerInput.of(sfc).describe())
	sfc.toggle_power()
	await _wait(2)
	_ok(sfc.is_powered_on, "relay/and the pair starts")
	# Something else in the DC OUT: the relay's own plug has nowhere to go.
	var other := _brick("shvc032_ac_adapter", Vector3(-0.5, 0.3, 0.5))
	await _wait(3)
	dc_out.pick_up_object(other.dc_plug)
	await _wait(4)
	_ok(relay.relay_outlet() == null and not PowerInput.of(sfc).is_live(),
		"relay/another plug in the DC OUT: the relay has no power")
	dc_out.drop_object()
	await _wait(3)
	# Off the Satellaview, the relay feeds nothing.
	sfc.power_off()
	unit.unbind_from_host()
	await _wait(3)
	_ok(relay.relay_outlet() == null and not PowerInput.of(sfc).is_live(),
		"relay/the console off the Satellaview: no power through the relay", "%s %s %s" % [relay.relay_outlet(), sfc.expansion_ids(), PowerInput.of(sfc).describe()])
	# A save names the console's jack for the relay's plug.
	var seat: Dictionary = {}
	for s: Dictionary in relay.seating():
		if int(s["end"]) == PowerBrick.END_DC:
			seat = s
	_ok(seat.get("device") == sfc, "save/the relay's plug is saved against the console", str(seat))
	await _clear()
