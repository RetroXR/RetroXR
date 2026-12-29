## RetroSystemModelPs4Slim -- a primitive PlayStation 4 of 2016, the slim CUH-2000, at the sizes and marker
## places of RetroXR-models' sony/ps4/console-slim. Two slabs; POWER, a pill with the lamp along it, and
## EJECT, round, stand in the lower slab's front ledge and go down a little. No optical output.
class_name RetroSystemModelPs4Slim
extends RetroSystemModelPs4

const PRESS := 0.0004
const PRESS_DIR := Vector3(0.0, -0.9803, -0.1974)


func _init() -> void:
	name = "Ps4Slim"
	log_tag = "PS4 Slim"


func _size() -> Vector3:
	return Vector3(265.0, 41.0, 288.0)


func _lamp_part() -> String:
	return "Power_Light"


func _build_case() -> void:
	var shell := _new_shell()
	var matte := StandInSolids.paint(MATTE, 0.6)
	var gloss := StandInSolids.paint(GLOSS, 0.1)
	var lean := 22.5 / 39.0
	var s := StandInSolids.new()
	var plan := _plan(265.0, 144.0, -121.5, 0.0, 10.0)
	var low := _notched(265.0, 144.0, -121.5, [[13.1, 82.8, -100.0], [93.5, 122.5, -100.0]])
	_leaning(s, matte, plan, 2.0, 5.0, lean, 2.0)
	_leaning(s, matte, low, 5.0, 20.2, lean, 2.0)
	# The ledge in front of the waist is 2 mm lower than the slab behind it.
	var over := [[93.5, 122.5, -100.0]]
	_leaning(s, matte, _notched(265.0, 144.0, -121.5, over), 20.2, 21.0, lean, 2.0)
	_leaning(s, matte, _notched(265.0, 133.0, -121.5, over), 21.0, 23.0, lean, 2.0)
	s.box(gloss, Vector3(93.5, 5.0, -120.52), Vector3(122.5, 31.9, -95.0))
	s.box(gloss, Vector3(13.1, 5.0, -125.5), Vector3(82.8, 20.2, -110.0))
	s.box(gloss, Vector3(-124.7, 23.0, -128.4), Vector3(93.5, 31.9, 122.22))
	s.box(gloss, Vector3(93.5, 23.0, -100.0), Vector3(124.7, 31.9, 122.22))
	_leaning(s, matte, plan, 31.9, 41.0, lean, 2.0)
	for x: float in [-107.3, 107.3]:
		for z: float in [-87.4, 17.6, 122.4]:
			s.post(gloss, Vector3(x, 0.0, z), Vector3.UP, 2.1, 4.0, -1.0, 12)
	_slot(s, Vector3(-50.65, 27.4, 122.3), 124.0)
	_front_usb(s, [Vector3(30.2, 27.75, 122.22), Vector3(114.6, 27.75, 122.22)])
	_lan(s, Vector3(23.98, 15.2, -125.5))
	_aux(s, Vector3(71.95, 14.8, -125.5))
	_ac_inlet(s, "c8", Vector3(107.9, 26.7, -128.52))
	s.commit(shell, "Console_Body")
	for row: Array in [["AUX", 71.95], ["HDMI OUT", 47.97], ["LAN", 23.98]]:
		_print(shell, row[0], Vector3(row[1], 7.0, -125.6), 1.6)

	var power := StandInSolids.empty(shell, "PowerButtonPivot", Vector3(-115.4, 21.85, 128.8))
	var flat := Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), Vector3.ZERO)
	var cap := StandInSolids.new()
	cap.slab(gloss, ConnectorShapes.rrect(13.8, 5.2, 2.5, 4), -0.3, 1.5, flat)
	cap.commit(power, "Power_Button")
	var lamp := StandInSolids.new()
	lamp.box(StandInSolids.paint(LAMP_OFF, 0.3), Vector3(-4.6, 0.2, 1.4), Vector3(4.6, 0.45, 1.9))
	lamp.commit(power, "Power_Light")
	var eject := StandInSolids.empty(shell, "EjectButtonPivot", Vector3(-100.4, 21.85, 128.8))
	var knob := StandInSolids.new()
	knob.post(gloss, Vector3(0.0, -1.5, 0.0), Vector3.UP, 1.8, 2.6)
	knob.commit(eject, "Eject_Button")
	_markers(shell, {"AcInAnchor": Vector3(107.9, 26.7, -128.52), "AuxAnchor": Vector3(71.95, 14.8, -125.5), "DiscSlotAnchor": Vector3(-50.65, 27.4, 122.61),
		"EthernetAnchor": Vector3(23.98, 15.2, -125.5), "HdmiAnchor": Vector3(47.97, 14.0, -125.5), "Usb1Anchor": Vector3(30.2, 27.75, 122.22),
		"Usb2Anchor": Vector3(114.6, 27.75, 122.22)})
	print("[%s] built" % log_tag)


func _build_touch_caps() -> void:
	pass


## The lamp goes down with POWER.
func _wire_case() -> void:
	super()
	var cap := _part("Power_Button")
	var lamp := _part("Power_Light")
	if cap != null and lamp != null and lamp.get_parent() != cap:
		lamp.reparent(cap)


func configure_buttons(power_btn: VRButton, reset_btn: VRButton, eject_btn: VRButton) -> void:
	_give_cap(power_btn, "Power_Button", PRESS, PRESS_DIR)
	_give_cap(eject_btn, "Eject_Button", PRESS, PRESS_DIR)
	_no_button(reset_btn)
