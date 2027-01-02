## LoopyBody -- Casio's Loopy and its gamepad in boxes, at the sizes and places of RetroXR-models
## casio/loopy. The maker's name is left off: its logo is not ours to draw.
##
## The pad's frame is its GLB's: its face toward +Z, the cord out of +Y (UnitBody draws on +Y, so
## `_xf` turns the drawing over).
class_name LoopyBody
extends AnchoredBody

const CONSOLE := "loopy_console"
const PAD := "loopy_pad"
const SHELL := [SOLID, Color8(133, 137, 166)]
const SEAM := [SOLID, Color8(84, 87, 112)]
const INDIGO := [GLOSS, Color8(60, 60, 112)]
const YELLOW := [GLOSS, Color8(242, 207, 69)]
const BLACK := [GLOSS, Color8(18, 17, 20)]
const LAMP := Color8(112, 20, 30)
const PAD_KEY := [GLOSS, Color8(70, 59, 117)]
const PAD_DISC := [SOLID, Color8(64, 55, 102)]
## Y up to the pad's face: (x, y, z) drawn is (x, -z, y) on the pad.
const TO_FACE := Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN)

var _kind := ""


func _init(kind: String) -> void:
	_kind = kind


static func make(kind: String) -> Node3D:
	return raise(kind, LoopyBody.new(kind))


func _build() -> void:
	if _kind == PAD:
		_build_pad()
	else:
		_build_console()


## The case seen from above, its front edge dipping in the middle; `inset` mm inside it.
func _plan(inset := 0.0) -> PackedVector2Array:
	var x := 147.7 - inset
	var back := -111.6 + inset
	var pts := PackedVector2Array()
	for i in 6:
		var a := PI + PI * 0.5 * float(i) / 5.0
		pts.append(Vector2(-x + 34.0 + cos(a) * 34.0, back + 34.0 + sin(a) * 34.0))
	for i in 6:
		var a := PI * 1.5 + PI * 0.5 * float(i) / 5.0
		pts.append(Vector2(x - 34.0 + cos(a) * 34.0, back + 34.0 + sin(a) * 34.0))
	for i in 17:
		var t := float(i) / 16.0
		var px := lerpf(x, -x, t)
		var wide := absf(px) / x
		var z := 98.8 + 11.5 * smoothstep(0.0, 0.55, wide) - 40.0 * pow(maxf(wide - 0.62, 0.0) / 0.38, 3.0)
		pts.append(Vector2(px, z - inset))
	return pts


func _build_console() -> void:
	loft(SHELL, _plan(8.0), [Vector2(0.5, 3.0), Vector2(4.0, 0.0), Vector2(20.0, 0.0)], Callable(), true, false)
	loft(SHELL, _plan(), [Vector2(18.0, 3.0), Vector2(21.0, 0.0), Vector2(36.0, 0.0)], Callable(), true, false)
	loft(SEAM, _plan(0.5), [Vector2(36.0, 0.0), Vector2(36.8, 0.0)], Callable(), false, false)
	loft(SHELL, _plan(), [Vector2(36.8, 0.0), Vector2(49.0, 0.0), Vector2(54.5, 2.5), Vector2(57.0, 8.0)], Callable(), false, true,
		[rect(-124.0, -5.9, -52.8, -37.3)])
	# The raised half over the printer, sloping down to the deck.
	loft(SHELL, rrect(6.0, 143.0, -98.0, 106.0, [30.0, 30.0, 30.0, 30.0], 5),
		[Vector2(53.0, 0.0), Vector2(62.0, 5.0), Vector2(68.0, 11.0), Vector2(70.6, 18.0)], Callable(), false)
	_well(-124.0, -5.9, -52.8, -37.3, 20.0, 57.0)
	# The window the stickers leave by, black and oval, its slit.
	var oval := PackedVector2Array()
	for i in 24:
		var a := TAU * float(i) / 24.0
		oval.append(Vector2(71.5 + cos(a) * 46.0, 35.2 + sin(a) * 27.0))
	extrude(BLACK, oval, 96.0, 110.3)
	face(HOLE, 80.6, 83.2, 17.0, 54.0, 110.35)
	# The box the CONTROL port stands in, its socket; the field of the rear jacks.
	box(SHELL, Vector3(-71.9, 2.0, 70.0), Vector3(21.9, 20.0, 89.7), ["-z", "+y"])
	box(STEEL, Vector3(-35.6, 5.15, 88.0), Vector3(-11.9, 11.55, 90.2), ["-z"])
	face(HOLE, -35.0, -12.5, 5.75, 10.95, 90.25)
	box(DARK, Vector3(-33.3, 7.5, 88.5), Vector3(-14.3, 9.1, 90.6), ["-z"])
	phono(Vector3(67.88, 10.2, -103.7), 0.1, Color8(176, 24, 32))
	phono(Vector3(53.88, 10.2, -103.7), 0.1, Color8(226, 224, 216))
	phono(Vector3(39.08, 10.2, -103.7), 0.1, Color8(232, 208, 30))
	barrel_jack(Vector3(85.28, 10.5, -103.9), Vector3(10.5, 10.5, 8.0))
	# The sunk field of POWER, EJECT's and RESET's rings, the lamp's.
	top(SEAM, -109.7, -85.0, -13.4, 9.4, 57.06)
	tube(SEAM, Vector3(-97.22, 56.0, 55.5), Vector3.UP, 28.0, 1.1, 28)
	tube(SEAM, Vector3(-44.12, 56.0, 55.4), Vector3.UP, 9.0, 1.1, 18)
	# The smoked window in the door, and the panel's line in front of it.
	node("Case", "", Vector3.ZERO, Quaternion.IDENTITY, true)
	tube([lamp(LAMP), LAMP], Vector3(-15.52, 56.5, 55.4), Vector3.UP, 2.25, 1.0, 10)
	node("PowerLamp", "", Vector3.ZERO, Quaternion.IDENTITY, true)
	box_cap("CassetteLid", "CassetteLidPivot", Vector3(-64.92, 55.93, -52.5), Vector3(-123.7, 55.2, -52.5), Vector3(-6.2, 56.7, -37.6), SHELL)
	round_cap("Button_Eject", Vector3(-97.22, 58.54, 55.5), 26.0, 54.0, 58.54, INDIGO)
	round_cap("Button_Reset", Vector3(-44.12, 58.44, 55.4), 7.8, 54.0, 58.44, YELLOW)
	box_cap("Switch_Power", "Switch_PowerPivot", Vector3(-96.02, 57.78, 2.2), Vector3(-107.4, 55.2, -3.9), Vector3(-87.7, 59.3, 4.5), SHELL)
	_door()
	box_cap("Button_Open", "Button_OpenPivot", Vector3(70.98, 72.63, 82.0), Vector3(59.0, 66.1, 75.5), Vector3(83.0, 73.1, 88.5), SHELL)
	_cutter()
	node("Knob_ContrastPivot", "", Vector3(101.48, 10.1, -103.0))
	_at = Vector3(101.48, 10.1, -103.0)
	tube(DARK, Vector3(101.48, 10.1, -99.6), Vector3.FORWARD, 3.0, 5.0, 10)
	node("Knob_Contrast", "Knob_ContrastPivot", _at, Quaternion.IDENTITY, true)
	_at = Vector3.ZERO
	node("CartAnchor", "", Vector3(-64.92, 20.23, -43.25))
	node("ControlAnchor", "", Vector3(-23.77, 8.35, 89.7))
	node("PowerAnchor", "", Vector3(85.28, 10.5, -103.9))
	node("SealOutAnchor", "", Vector3(81.88, 35.2, 110.3))
	node("AudioRightAnchor", "", Vector3(67.88, 10.2, -103.7))
	node("AudioLeftAnchor", "", Vector3(53.88, 10.2, -103.7))
	node("VideoAnchor", "", Vector3(39.08, 10.2, -103.7))


## The slot's shaft, seen from above.
func _well(x0: float, x1: float, z0: float, z1: float, y0: float, y1: float) -> void:
	quad(HOLE, Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x0, y1, z1), Vector3(x0, y0, z1), Vector3.RIGHT)
	quad(HOLE, Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(x1, y0, z1), Vector3.LEFT)
	quad(HOLE, Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x0, y1, z0), Vector3.BACK)
	quad(HOLE, Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x0, y1, z1), Vector3.FORWARD)
	top(HOLE, x0, x1, z0, z1, y0)


func _door() -> void:
	var at := Vector3(70.58, 71.14, -61.2)
	node("DoorPivot", "", at)
	_at = at
	top(SEAM, 27.0, 114.1, -61.2, 66.8, 70.75)
	box(SHELL, Vector3(27.8, 69.6, -60.4), Vector3(113.4, 71.1, 66.1), ["-y"])
	tube([GLOSS, Color8(30, 30, 30)], Vector3(72.0, 70.0, -13.0), Vector3.UP, 16.5, 1.25, 20)
	node("Door", "DoorPivot", at, Quaternion.IDENTITY, true)
	_at = Vector3.ZERO


## The cutter's key: a strap over the right edge and down the side.
func _cutter() -> void:
	var at := Vector3(123.98, 56.08, 54.6)
	node("Button_CutterPivot", "", at)
	_at = at
	box(SHELL, Vector3(125.9, 50.0, 38.2), Vector3(148.2, 67.5, 67.9), ["-y"])
	box(SHELL, Vector3(144.0, 18.8, 38.2), Vector3(148.2, 50.0, 67.9), ["+y"])
	node("Button_Cutter", "Button_CutterPivot", at, Quaternion.IDENTITY, true)
	_at = Vector3.ZERO


# --- the pad ------------------------------------------------------------------------

## A point of the pad's own frame, as the drawing has it.
static func _flat(at: Vector3) -> Vector3:
	return Vector3(at.x, at.z, -at.y)


func _pad_cap(part: String, at: Vector3, r: float, deep: float, paint: Array) -> void:
	node(part + "Pivot", "", at)
	_at = _flat(at)
	tube(paint, _at + Vector3(0.0, -deep, 0.0), Vector3.UP, r, deep, 16)
	node(part, part + "Pivot", at, Quaternion.IDENTITY, true)
	_at = Vector3.ZERO


func _build_pad() -> void:
	_xf = Transform3D(TO_FACE, Vector3.ZERO)
	# Drawn on its back: x across, z toward the player, the lower edge dipping between the grips.
	var plan := PackedVector2Array()
	for i in 17:
		var x := lerpf(-50.0, 50.0, float(i) / 16.0)
		plan.append(Vector2(x, 2.4 * pow(absf(x) / 50.0, 2.0)))
	for p: Vector2 in [Vector2(60.0, 5.0), Vector2(66.5, 11.0), Vector2(68.7, 20.0), Vector2(67.5, 36.0), Vector2(63.0, 51.0), Vector2(55.5, 62.0), Vector2(46.0, 66.7)]:
		plan.append(p)
	for i in 9:
		var x := lerpf(36.0, -36.0, float(i) / 8.0)
		plan.append(Vector2(x, 67.0 - 6.6 * (0.5 + 0.5 * cos(PI * x / 40.0))))
	for p: Vector2 in [Vector2(-46.0, 66.7), Vector2(-55.5, 62.0), Vector2(-63.0, 51.0), Vector2(-67.5, 36.0), Vector2(-68.7, 20.0), Vector2(-66.5, 11.0), Vector2(-60.0, 5.0)]:
		plan.append(p)
	loft(SHELL, plan, [Vector2(0.0, 4.5), Vector2(3.0, 0.8), Vector2(8.0, 0.0), Vector2(14.0, 0.5), Vector2(17.5, 4.0), Vector2(19.2, 10.0)])
	tube(DARK, Vector3(-0.65, 9.0, 2.0), Vector3.FORWARD, 2.5, 9.5, 10)
	tube(SEAM, Vector3(-37.39, 17.0, 29.98), Vector3.UP, 19.0, 2.5, 26)
	node("Body", "", Vector3.ZERO, Quaternion.IDENTITY, true)
	_pad_disc()
	for row: Array in [["Button_A", Vector3(19.91, -47.12, 20.98)], ["Button_B", Vector3(26.14, -32.51, 20.98)],
			["Button_C", Vector3(38.02, -22.49, 20.6)], ["Button_D", Vector3(53.27, -19.34, 20.4)]]:
		_pad_cap(row[0], row[1], 5.0, 6.0, PAD_KEY)
	_pad_cap("Button_Start", Vector3(23.89, -17.22, 20.71), 3.4, 5.0, YELLOW)
	for row: Array in [["Shoulder_L", Vector3(-41.85, -1.98, 9.15), -54.0, -29.3], ["Shoulder_R", Vector3(40.95, -1.86, 9.15), 28.0, 53.5]]:
		var at: Vector3 = row[1]
		node(str(row[0]) + "Pivot", "", at)
		_at = _flat(at)
		box(SHELL, Vector3(float(row[2]), 5.5, -1.2), Vector3(float(row[3]), 12.8, 6.0), ["+z"])
		node(row[0], str(row[0]) + "Pivot", at, Quaternion.IDENTITY, true)
		_at = Vector3.ZERO
	_xf = Transform3D.IDENTITY
	node("CordExit", "", Vector3(-0.65, 7.5, 9.0))


## The direction pad: a disc with a raised cross on it.
func _pad_disc() -> void:
	var at := Vector3(-37.39, -29.98, 13.3)
	node("DPadPivot", "", at)
	_at = _flat(at)
	tube(PAD_DISC, Vector3(at.x, 12.0, -at.y), Vector3.UP, 16.6, 8.2, 24)
	for half: Vector2 in [Vector2(12.0, 4.2), Vector2(4.2, 12.0)]:
		box(PAD_KEY, Vector3(at.x - half.x, 20.0, -at.y - half.y), Vector3(at.x + half.x, 21.2, -at.y + half.y), ["-y"])
	node("DPad", "DPadPivot", at, Quaternion.IDENTITY, true)
	_at = Vector3.ZERO
