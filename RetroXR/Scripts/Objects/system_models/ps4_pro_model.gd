## RetroSystemModelPs4Pro -- a primitive PlayStation 4 Pro (CUH-7000), at the sizes and marker places of
## RetroXR-models' sony/ps4/console-pro. Three slabs. One long bar under the middle one is both buttons:
## its left end pressed in is POWER, its right end EJECT, and it rocks about its middle. The lamp runs along
## its lower edge. A third USB socket on the back; a C18 inlet, where the others have a C8.
class_name RetroSystemModelPs4Pro
extends RetroSystemModelPs4

const LEAN := 32.0 / 55.0
## How far an end of the bar goes in, and the bar's half length: its turn.
const BAR_PRESS := 0.0006
const BAR_HALF := 0.116
const BAR_TIME := 0.07

var _bar: Node3D = null
var _bar_rest := Basis.IDENTITY
var _bar_move: Tween = null


func _init() -> void:
	name = "Ps4Pro"
	log_tag = "PS4 Pro"


func _size() -> Vector3:
	return Vector3(295.0, 57.0, 327.0)


func _usb_anchors() -> Array[String]:
	return ["Usb1Anchor", "Usb2Anchor", "UsbRearAnchor"]


func _lamp_part() -> String:
	return "Power_Light"


func _is_pro() -> bool:
	return true


func _build_case() -> void:
	var shell := _new_shell()
	var matte := StandInSolids.paint(MATTE, 0.65)
	var gloss := StandInSolids.paint(GLOSS, 0.1)
	var s := StandInSolids.new()
	var plan := _plan(295.0, 163.5, -131.5, 0.0, 4.5)
	var bay := _notched(295.0, 163.5, -131.5, [[-34.6, 131.7, -100.0]])
	_leaning(s, matte, plan, 2.0, 4.0, LEAN, 2.0)
	_leaning(s, matte, bay, 4.0, 16.05, LEAN, 2.0)
	# The middle slab, over the bar in front, let in over the port bay behind.
	_leaning(s, matte, _notched(295.0, 163.5, -131.5, [[-34.6, 131.7, -90.0]]), 24.7, 28.6, LEAN, 2.0)
	_leaning(s, matte, plan, 28.6, 36.6, LEAN, 2.0)
	_leaning(s, matte, plan, 42.95, 57.0, LEAN, 2.0)
	# The rest of the bar's band: behind it, and right of the USB sockets.
	_leaning(s, matte, _notched(295.0, 155.0, -131.5, [[-34.6, 131.7, -100.0]]), 22.5, 24.7, LEAN, 2.0)
	_leaning(s, matte, _plan(17.5, 163.5, 140.0, 138.75), 22.5, 24.7, LEAN, 2.0)
	s.box(gloss, Vector3(-34.6, 4.0, -130.8), Vector3(94.0, 28.6, -85.0))
	s.box(gloss, Vector3(94.0, 4.0, -122.8), Vector3(131.7, 28.6, -85.0))
	s.box(gloss, Vector3(-137.3, 16.05, -100.0), Vector3(137.3, 22.5, 144.82))
	s.box(gloss, Vector3(-137.3, 16.05, -130.8), Vector3(-34.6, 22.5, -100.0))
	s.box(gloss, Vector3(85.0, 16.05, 130.0), Vector3(128.5, 24.7, 144.82))
	s.box(gloss, Vector3(-137.3, 36.6, -139.5), Vector3(137.3, 42.95, 133.1))
	for x: float in [-112.6, 112.6]:
		for z: float in [-87.8, 29.2, 141.8]:
			s.post(gloss, Vector3(x, 0.0, z), Vector3.UP, 2.1, 4.0, -1.0, 12)
	_slot(s, Vector3(-56.62, 39.75, 133.1), 124.0)
	_front_usb(s, [Vector3(95.65, 20.45, 144.82), Vector3(118.4, 20.45, 144.82)])
	_front_usb(s, [Vector3(5.95, 16.4, -130.8)], -1.0)
	_lan(s, Vector3(-18.0, 17.7, -130.8))
	_aux(s, Vector3(53.8, 17.0, -130.8))
	_ac_inlet(s, "c18", Vector3(112.95, 19.1, -130.8))
	s.commit(shell, "Console_Body")
	for row: Array in [["HDMI OUT", 77.6], ["AUX", 53.8], ["DIGITAL OUT", 30.0], ["LAN", -18.0]]:
		_print(shell, row[0], Vector3(row[1], 9.7, -130.9), 1.6)

	var at := Vector3(-30.0, 23.52, 149.15)
	var pivot := StandInSolids.empty(shell, "ButtonBarPivot", at)
	var bar := StandInSolids.new()
	bar.box(gloss, Vector3(-147.5, 22.7, 145.5) - at, Vector3(84.2, 24.5, 151.2) - at)
	bar.commit(pivot, "Button_Bar")
	var lamp := StandInSolids.new()
	lamp.box(StandInSolids.paint(LAMP_OFF, 0.3), Vector3(-136.0, 22.65, 150.6) - at, Vector3(62.0, 22.95, 151.4) - at)
	lamp.commit(pivot, "Power_Light")
	for row: Array in [["\u23FB", -122.5], ["\u23CF", 58.4]]:
		StandInSolids.words(pivot, row[0], Vector3(row[1], 23.7, 151.3) - at, 1.3, Color8(200, 200, 202), Basis.IDENTITY)
	_markers(shell, {"AcInAnchor": Vector3(112.95, 19.1, -130.8), "AuxAnchor": Vector3(53.8, 17.0, -130.8), "DiscSlotAnchor": Vector3(-56.62, 39.75, 133.35),
		"EthernetAnchor": Vector3(-18.0, 17.7, -130.8), "HdmiAnchor": Vector3(77.6, 16.1, -130.8), "OpticalAnchor": Vector3(30.0, 17.5, -130.8),
		"Usb1Anchor": Vector3(95.65, 20.45, 144.82), "Usb2Anchor": Vector3(118.4, 20.45, 144.82), "UsbRearAnchor": Vector3(5.95, 16.4, -130.8)})
	print("[%s] built" % log_tag)


func _wire_case() -> void:
	super()
	_bar = _part("ButtonBarPivot")
	if _bar != null:
		_bar_rest = _bar.basis


## A place at each end of the bar, clear of its sign.
func _build_touch_caps() -> void:
	_touch_cap("Power_Touch", -146.0, -127.0, 22.9, 24.4, LEAN, 2.0)
	_touch_cap("Eject_Touch", 63.0, 82.0, 22.9, 24.4, LEAN, 2.0)


func configure_buttons(power_btn: VRButton, reset_btn: VRButton, eject_btn: VRButton) -> void:
	super(power_btn, reset_btn, eject_btn)
	for row: Array in [[power_btn, 1.0], [eject_btn, -1.0]]:
		var btn := row[0] as VRButton
		if btn != null and not btn.button_pressed.is_connected(_rock):
			btn.button_pressed.connect(_rock.bind(row[1]))


## The bar's left end goes in (`side` 1) or its right (-1), and it springs back.
func _rock(side: float) -> void:
	if _bar == null or not is_inside_tree():
		return
	if _bar_move != null:
		_bar_move.kill()
	var pressed := Basis(Vector3.UP, side * -BAR_PRESS / BAR_HALF) * _bar_rest
	_bar_move = create_tween()
	_bar_move.tween_property(_bar, "basis", pressed, BAR_TIME)
	_bar_move.tween_property(_bar, "basis", _bar_rest, BAR_TIME * 2.0)
