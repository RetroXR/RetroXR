## AmigaA520Body -- the Amiga 500's A520 TV modulator, built (UnitBody).
##
## The box at its real 58 x 30.25 x 142.5 mm, laid out from RetroXR-models
## commodore/amiga500/a520 (README's node list; the GLB frame: Y up, the DB-23 end +Z): a
## beige box that goes straight onto the computer's RGB port with the female DB-23 in its
## front end (RGBAnchor, the box going on along +Z) and stands behind the computer. The front
## half is low, the back half steps up with vent grooves and ribs at the far end. AUDIO IN and
## VIDEO OUT (phono jacks) are on its +X side (AudioInAnchor, VideoOutAnchor, a plug going in
## along -X), RF OUT and the L/H channel switch on the far end (RFOutAnchor, a plug going in
## along +Z; SwitchPivot, drawn at L). The low front's top and the step are estimates read
## off the review renders.
class_name AmigaA520Body
extends UnitBody

const LOW := 21.0
const TOP := 30.25
const FRONT := 72.47
const BACK := -67.5


func _build() -> void:
	# Centred on the GLB's bounds (x -27.75..30.25, y 0..30.25, z -70..72.47).
	offset_mm = Vector3(-1.25, -TOP * 0.5, -1.235)
	var case_c := [SOLID, Color8(200, 192, 172)]
	var shade := [SOLID, Color8(184, 176, 156)]
	var plate := [SOLID, Color8(96, 92, 84)]
	var black := [SOLID, Color8(22, 22, 22)]
	var cavity := [CAVITY, Color8(4, 4, 4)]
	var metal := [METAL, Color8(176, 178, 180)]
	var white := [GLOSS, Color8(236, 236, 232)]

	# The low front and the high back, each its top edges rolled, the step a slope.
	var front_plan := UnitBody.rrect(-27.75, 27.75, 4.0, FRONT, [2.0, 2.0, 2.0, 2.0], 2)
	loft(case_c, front_plan, [Vector2(0.0, 0.0), Vector2(LOW - 1.0, 0.0), Vector2(LOW, 1.0)], Callable(), true, true)
	var back_plan := UnitBody.rrect(-27.75, 27.75, BACK, 4.0, [2.0, 2.0, 2.0, 2.0], 2)
	loft(case_c, back_plan, [Vector2(0.0, 0.0), Vector2(TOP - 1.2, 0.0), Vector2(TOP, 1.2)], Callable(), true, true)
	quad(case_c, Vector3(-27.0, LOW, 16.0), Vector3(27.0, LOW, 16.0), Vector3(27.0, TOP - 1.2, 4.0),
		Vector3(-27.0, TOP - 1.2, 4.0), Vector3(0.0, 0.7, 0.7).normalized())
	for s: float in [-1.0, 1.0]:
		var x := 27.75 * s
		tri(case_c, Vector3(x, LOW - 1.0, 16.0), Vector3(x, LOW - 1.0, 4.0), Vector3(x, TOP - 1.2, 4.0),
			Vector3(s, 0, 0), Vector3(s, 0, 0), Vector3(s, 0, 0), Vector3(s, 0, 0))
	# The parting line round the sides, the label plate, the grooves and the end's ribs.
	for s: float in [-1.0, 1.0]:
		var x := (27.75 + 0.02) * s
		quad(shade, Vector3(x, 9.5, BACK), Vector3(x, 10.2, BACK), Vector3(x, 10.2, FRONT), Vector3(x, 9.5, FRONT), Vector3(s, 0, 0))
	top(plate, -22.0, 22.0, 30.0, 46.0, LOW + 0.02)
	for i in 5:
		var z := -40.0 + 3.0 * i
		top(shade, -24.0, 24.0, z - 0.6, z + 0.6, TOP + 0.02)
	for i in 13:
		var x := -24.0 + 4.0 * i
		box(shade, Vector3(x - 0.8, TOP - 2.0, BACK - 1.2), Vector3(x + 0.8, TOP, -54.0))
	# The front end's pocket and the DB-23 in it.
	face(cavity, -24.0, 24.0, 5.0, 19.0, FRONT + 0.02)
	face(metal, -19.5, 19.5, 8.0, 20.0, FRONT + 0.04)
	face(black, -17.0, 17.0, 10.0, 18.0, FRONT + 0.06)
	for i in 4:
		tube(black, Vector3(-25.0 + 16.7 * i, 0.8, -50.0 + 33.0 * i), Vector3.DOWN, 3.0, 0.8, 8)
	node("Body", "", Vector3.ZERO, Quaternion.IDENTITY, true)

	# The jacks: AUDIO IN and VIDEO OUT on the side, RF OUT on the far end.
	for z: float in [-33.0, -45.9]:
		tube(white, Vector3(27.75, 19.7, z), Vector3.RIGHT, 3.6, 2.5, 12)
		tube(cavity, Vector3(30.27, 19.7, z), Vector3.RIGHT, 1.2, 0.05, 8)
	tube(metal, Vector3(-14.8, 18.1, BACK), Vector3.FORWARD, 3.6, 2.5, 12)
	tube(cavity, Vector3(-14.8, 18.1, -70.02), Vector3.FORWARD, 1.2, 0.05, 8)
	face(cavity, -5.0, 5.0, 15.6, 18.8, BACK - 0.02, Vector3.FORWARD)
	node("Jacks", "", Vector3.ZERO, Quaternion.IDENTITY, true)

	var sw := Vector3(0.05, 17.2, -67.5)
	_at = sw
	box(black, sw + Vector3(-2.0, -1.2, -2.0), sw + Vector3(2.0, 1.2, 0.0))
	node("SwitchPivot", "", sw)
	node("Switch", "SwitchPivot", sw, Quaternion.IDENTITY, true)
	_at = Vector3.ZERO

	node("RGBAnchor", "", Vector3(0.0, 14.0, 66.87))
	node("AudioInAnchor", "", Vector3(30.25, 19.7, -33.0))
	node("VideoOutAnchor", "", Vector3(30.25, 19.7, -45.9))
	node("RFOutAnchor", "", Vector3(-14.8, 18.1, -70.0))
