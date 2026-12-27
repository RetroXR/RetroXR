## SuperACanBody -- Funtech's Super A'Can (UMCF-001, Taiwan 1995) and its pad (UMCF-002) in
## boxes, at the sizes and places of RetroXR-models funtech/super-acan. No logo.
class_name SuperACanBody
extends AnchoredBody

const CONSOLE := "super_acan_console"
const PAD := "super_acan_pad"
const CASE := [SOLID, Color8(58, 61, 67)]
const DOOR := [SOLID, Color8(50, 55, 59)]
const PAD_CASE := [SOLID, Color8(66, 67, 72)]
const LAVENDER := [SOLID, Color8(150, 134, 200)]
const RED := Color8(190, 26, 44)
const WHITE := Color8(222, 222, 216)
const YELLOW := Color8(238, 186, 14)
const LAMP := Color8(60, 10, 14)

var _kind := ""


func _init(kind: String) -> void:
	_kind = kind


static func make(kind: String) -> Node3D:
	return raise(kind, SuperACanBody.new(kind))


func _build() -> void:
	if _kind == PAD:
		_build_pad()
	else:
		_build_console()


func _build_console() -> void:
	# The deck, a bay across its back for the jacks and another in its front for the ports.
	var plan := rrect(-110.2, 110.2, -100.0, 104.0, [6.0, 6.0, 14.0, 14.0])
	loft(CASE, plan, [Vector2(4.0, 0.0), Vector2(52.0, 0.0), Vector2(56.0, 4.0)])
	box(CASE, Vector3(-110.2, 40.0, -115.7), Vector3(110.2, 52.0, -100.0), ["+z"])
	box(CASE, Vector3(-110.2, 4.0, -115.7), Vector3(110.2, 14.0, -100.0), ["+z"])
	for x: float in [-110.2, 98.0]:
		box(CASE, Vector3(x, 14.0, -115.7), Vector3(x + 12.2, 40.0, -100.0), ["+z", "+y", "-y"])
	box(CASE, Vector3(-62.0, 36.0, 104.0), Vector3(62.0, 46.0, 118.2), ["-z"])
	box(CASE, Vector3(-62.0, 4.0, 104.0), Vector3(62.0, 14.0, 118.2), ["-z"])
	for at: Vector2 in [Vector2(-92.0, -92.0), Vector2(92.0, -92.0), Vector2(-92.0, 88.0), Vector2(92.0, 88.0)]:
		tube(DARK, Vector3(at.x, 4.0, at.y), Vector3.DOWN, 7.0, 4.0)
	# The raised cradle round the slot, and the strip the three controls stand in.
	box(CASE, Vector3(-78.0, 56.0, -86.0), Vector3(78.0, 71.0, -53.0), ["-y"])
	for x: float in [-78.0, 63.0]:
		box(CASE, Vector3(x, 56.0, -53.0), Vector3(x + 15.0, 66.0, -26.0), ["-y", "-z"])
	box(CASE, Vector3(-63.0, 56.0, -27.5), Vector3(63.0, 61.0, 14.0), ["-y"])
	top(HOLE, -62.8, 62.8, -52.9, -27.6, 58.2)
	box(DARK, Vector3(-66.0, 56.0, 17.0), Vector3(66.0, 58.0, 50.0), ["-y"])
	# The front: two DE-9s in the bay. The back: the picture and the sound's jacks, DC IN.
	for x: float in [-29.9, 29.9]:
		de9(Vector3(x, 25.2, 108.9), 4.9)
	phono(Vector3(-32.6, 28.0, -110.4), 10.4, YELLOW)
	phono(Vector3(-18.5, 28.0, -110.4), 10.4, WHITE)
	phono(Vector3(-4.7, 28.0, -110.4), 10.4, RED)
	barrel_jack(Vector3(-81.8, 26.3, -109.0), Vector3(12.0, 12.0, 9.0))
	# The expansion bay in the right side.
	quad(HOLE, Vector3(110.25, 10.0, -80.0), Vector3(110.25, 30.0, -80.0), Vector3(110.25, 30.0, -16.0),
		Vector3(110.25, 10.0, -16.0), Vector3.RIGHT)
	node("Case", "", Vector3.ZERO, Quaternion.IDENTITY, true)
	box([lamp(LAMP), LAMP], Vector3(-3.5, 56.0, 53.5), Vector3(3.5, 57.0, 57.0), ["-y"])
	node("PowerLamp", "", Vector3.ZERO, Quaternion.IDENTITY, true)
	box_cap("SlotDoor", "SlotDoorPivot", Vector3(0.0, 60.1, -51.8), Vector3(-61.6, 59.3, -51.8), Vector3(61.6, 61.2, -28.9), DOOR)
	box_cap("PowerSlider", "PowerSliderPivot", Vector3(-48.0, 61.4, 35.6), Vector3(-61.0, 57.0, 21.5), Vector3(-35.0, 64.0, 46.7), CASE)
	box_cap("EjectButton", "EjectButtonPivot", Vector3(0.0, 61.4, 32.7), Vector3(-23.1, 57.0, 20.2), Vector3(23.1, 62.9, 45.2), CASE)
	box_cap("ResetButton", "ResetButtonPivot", Vector3(47.6, 61.4, 33.25), Vector3(34.7, 57.0, 20.1), Vector3(60.5, 61.3, 46.4), CASE)
	node("CartridgeAnchor", "", Vector3(0.0, 27.5, -38.3))
	node("ControllerPort1", "", Vector3(-29.9, 25.2, 108.9))
	node("ControllerPort2", "", Vector3(29.9, 25.2, 108.9))
	node("VideoOut", "", Vector3(-32.6, 28.0, -110.4))
	node("AudioLeft", "", Vector3(-18.5, 28.0, -110.4))
	node("AudioRight", "", Vector3(-4.7, 28.0, -110.4))
	node("DCIn", "", Vector3(-81.8, 26.3, -109.0))
	node("ExpansionPort", "", Vector3(105.0, 19.3, -47.75))


func _build_pad() -> void:
	# The kidney: two round grips and the middle between them; y 0 is the front face.
	for x: float in [-49.4, 49.4]:
		var plan := PackedVector2Array()
		for i in 24:
			var a := TAU * float(i) / 24.0
			plan.append(Vector2(x + cos(a) * 29.6, 12.4 + sin(a) * 29.97))
		loft(PAD_CASE, plan, [Vector2(-25.0, 9.0), Vector2(-16.0, 0.5), Vector2(-3.0, 0.0), Vector2(0.0, 2.5)])
	loft(PAD_CASE, rrect(-50.0, 50.0, -25.0, 34.0, [14.0, 14.0, 6.0, 6.0]),
		[Vector2(-19.0, 5.0), Vector2(-15.0, 0.0), Vector2(-3.0, 0.0), Vector2(-0.3, 2.5)])
	box(DARK, Vector3(-4.2, -17.0, -53.0), Vector3(4.2, -8.8, -24.0), ["+z"])
	box(DARK, Vector3(-4.6, -19.3, 7.0), Vector3(4.6, -18.9, 14.7))
	node("Shell", "", Vector3.ZERO, Quaternion.IDENTITY, true)
	cross(Vector3(-49.4, -3.0, 12.6), 24.4, 8.6, -4.0, 2.9, LAVENDER)
	round_cap("ButtonY", Vector3(49.7, 0.0, 1.75), 5.6, -4.5, 3.1, [GLOSS, Color8(196, 40, 52)])
	round_cap("ButtonX", Vector3(36.5, 0.0, 12.2), 5.6, -4.5, 3.1, [GLOSS, Color8(46, 140, 82)])
	round_cap("ButtonB", Vector3(63.2, 0.0, 12.1), 5.6, -4.5, 3.1, [GLOSS, Color8(232, 180, 34)])
	round_cap("ButtonA", Vector3(49.8, 0.0, 22.6), 5.6, -4.5, 3.1, [GLOSS, Color8(44, 86, 176)])
	box_cap("Select", "SelectPivot", Vector3(-7.15, -1.0, 21.4), Vector3(-12.0, -3.5, 19.3), Vector3(-2.3, 1.6, 23.5), DARK)
	box_cap("Start", "StartPivot", Vector3(8.25, -1.0, 21.35), Vector3(3.4, -3.5, 19.3), Vector3(13.1, 1.6, 23.4), DARK)
	for side: Array in [["ShoulderL", -1.0], ["ShoulderR", 1.0]]:
		var at := Vector3(51.6 * float(side[1]), -12.212, -21.55)
		box_cap(side[0], str(side[0]) + "Pivot", at, at - Vector3(7.5, 4.4, 1.4), at + Vector3(7.5, 4.4, 5.0), LAVENDER, -22.5 * float(side[1]))
	box_cap("TurboSwitch", "TurboSwitchPivot", Vector3(1.9, -19.1, 10.85), Vector3(0.6, -20.4, 9.1), Vector3(3.2, -18.0, 12.6), DARK)
	node("CordExit", "", Vector3(0.0, -12.9, -52.95))
