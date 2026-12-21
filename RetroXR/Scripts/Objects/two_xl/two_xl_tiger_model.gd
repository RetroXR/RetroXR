## TwoXlTigerModel — the Tiger 2-XL talking robot, built from primitives (as the Sega CD 2 and R.O.B.
## stand-ins are) until a detailed model comes from RetroXR-models.
##
## Proportions are the de-branded front drawing the twixel core ships (assets/svg/robot.svg, "Twixel
## robot"), read at its own scale (~3.12 drawing units a millimetre, its note on the spindles): every
## part's bounds in that drawing are restated below in its units and turned into metres by X() / Y(), so
## a part can be checked against the drawing by its numbers. The drawing is a front view: depths are
## not in it and are set from the real toy's proportions (about 17 cm deep at the base).
##
## Frame: metres, +Y up, the robot faces +Z, the origin on the floor under its middle.
## The back's blue backpack, the underside's battery bay and the head's details follow photos of the real toy
## (docs/dev/2-xl.md). Not modelled: the back's relief in detail.
class_name TwoXlTigerModel
extends RefCounted

## Metres per drawing unit, and the drawing's middle (x) and floor (y, after its viewBox offset of 120).
const S := 0.00032
const MID_X := 470.5
const FLOOR_Y := 1070.0

const CREAM := Color(0.92, 0.89, 0.80)
const BLUE := Color(0.16, 0.33, 0.66)
const NAVY := Color(0.05, 0.08, 0.17)
const TAN := Color(0.78, 0.68, 0.52)
const DARK := Color(0.04, 0.04, 0.05)
const WHITE := Color(0.95, 0.95, 0.93)
const LAMP_RED := Color(1.0, 0.12, 0.08)
## The lamps: the eyes' core radius (m, before HEAD_SCALE) and each glow's radius over its core's.
const EYE_R := 0.0045
const EYE_GLOW := 2.3
## The eyes' middles, drawing x (the toy's eyes sit closer than the visor's ends: spacing ~0.17 of its height).
const EYE_X := [396.0, 545.0]
const MOUTH_GLOW := 2.8
## The drawing's print: the deck keys' words (#122744), the answer plate's navy frame, its dark pill, its yellow header
## words, the red dots under the keys.
const INK := Color(0.071, 0.153, 0.267)
const PLATE_BLUE := Color(0.09, 0.23, 0.56)
const PLATE_PILL := Color(0.106, 0.141, 0.251)
const PLATE_YELLOW := Color(0.957, 0.812, 0.118)
const PLATE_DOT := Color(0.89, 0.086, 0.122)
const PLATE_HOLE := Color(0.02, 0.047, 0.122)

## The head: an oval shell, a superellipsoid round HEAD_AT with semi-axes HEAD_SIZE and exponents HEAD_EXP (x: up and
## down, y: round its middle; 1 is an ellipsoid, less is squarer). The drawing's head is 416 x 324 units, rounder at
## the crown than at the jaw.
## Its middle stands forward of the torso's, over the deck keys' back edge, as on the toy (not overhanging behind
## them).
## The neck: the head stands NECK_LIFT over the drawing's place, so its chin clears the deck keys' tops.
const NECK_LIFT := 0.008
## The head is bigger than the drawing's, as on the toy (the photos: wider than the torso's top, and large): the head
## and all on it (visor, brow, mouth plate, lamps, ears, handle) scale by HEAD_SCALE about the chin (HEAD_CHIN, drawing
## y), which stays where it was, clear of the deck keys. HX / HY / HS map the drawing onto the scaled head.
const HEAD_SCALE := Vector3(1.25, 1.1, 1.2)
const HEAD_CHIN := 440.0
## Its face stands where the drawing-sized head's did (z 0.0515), the bigger shell growing backwards: forward it would
## hang over the deck keys and the pointer would meet the head before them.
const HEAD_AT := Vector3(0.0, (1070.0 - HEAD_CHIN) * 0.00032 + NECK_LIFT + (HEAD_CHIN - 278.0) * 0.00032 * HEAD_SCALE.y,
	0.0515 - 0.0475 * HEAD_SCALE.z)
const HEAD_SIZE := Vector3(208.0 * 0.00032 * HEAD_SCALE.x, 162.0 * 0.00032 * HEAD_SCALE.y, 0.0475 * HEAD_SCALE.z)
const HEAD_EXP := Vector2(0.8, 0.85)
## What is laid on the head's front, in drawing units. The visor's outline (round it, drawing x / y): its top a wide
## chevron, highest under the brow and sloping down to its outer corners, its foot rounded (the photos).
const VISOR := [Vector2(385, 192), Vector2(556, 192), Vector2(640, 250), Vector2(646, 330), Vector2(630, 378),
	Vector2(590, 398), Vector2(351, 398), Vector2(311, 378), Vector2(295, 330), Vector2(301, 250)]
## The blue ribbed brow block from the visor's top over the crown, and its ribs: [x0, x1, y0, y1] (rounded rectangles).
const BROW := [392.0, 549.0, 118.0, 196.0]
const BROW_RIBS := 6
const MOUTH_PLATE := [360.0, 580.0, 340.0, 400.0]
## The round dark speaker hole in the mouth plate's middle (drawing units: middle y, radius).
const MOUTH_HOLE := Vector2(371.0, 22.0)
## The answer plate's words, by language: [the header row (over the keys), the row under them].
const PLATE_WORDS := {
	"en": [["QUESTION", "A", "B", "C"], ["YES", "NO", "TRUE", "FALSE"]],
	"it": [["DOMANDA", "A", "B", "C"], ["SÌ", "NO", "VERO", "FALSO"]],
}
## The door's lettering (our own, not the toy's brand): the small blue wordmark and the big outlined name.
const DOOR_LOGO := "res://Textures/two_xl/door_logo.png"
const DOOR_LOGO_W := 0.085
## The deck's spindles on the bay's back wall, where the hubs of the cassette lying in the shut door are
## (CompactCassette.HUB_SUPPLY / HUB_TAKEUP, mm from its middle).
const SPINDLE_R := 0.0036
const SPINDLE_LEN := 0.005
## The blue backpack on the torso's back: its block [x0, x1, y0, y1] in drawing units and how deep it stands; a
## cassette is dropped into it from the top (inert, it plays nothing): a pouch, its back plate on the torso, a gap
## a cassette thick, the relief panel in front covering its lower part, open at the top.
const BACKPACK := [292.0, 649.0, 560.0, 820.0]
const BACKPACK_PLATE := 0.003
const BACKPACK_GAP := 0.0135
const BACKPACK_PANEL := 0.005
const BACKPACK_DEPTH := BACKPACK_PLATE + BACKPACK_GAP + BACKPACK_PANEL
## How much of the pouch's height its front panel covers (the stored cassette's top shows over it).
const BACKPACK_COVER := 0.72
## The deck keys' words: [word, drawing x].
const KEY_WORDS := {
	"StopButton": ["STOP", 367.0], "RewindButton": ["REW.", 503.0],
	"PlayButton": ["PLAY", 578.5],
}

## The torso's front face and the door on it (the door's hinge is its bottom edge).
const TORSO_FRONT := 0.06
const DOOR_THICK := 0.006
## The door's dark navy and its raised window frame.
const DOOR_NAVY := Color(0.07, 0.11, 0.19)
const DOOR_RIM := Color(0.12, 0.17, 0.27)
## The door is a shallow tray: its face stands this far out of the chest when shut, the cassette lying in the gap
## between the chest and the face (behind the window), not sunk into the torso where nothing showed it.
const DOOR_DEPTH := 0.014
## How far the door swings out and down when open (from shut, about its bottom edge): past 45 degrees,
## so the cassette lying in it is in plain view and can be taken.
const DOOR_OPEN_DEG := 68.0
## Where the cassette's middle lies in the door's hinge frame, side A out.
const SEAT_IN_DOOR := Vector3(0.0, 0.0453, 0.0068)
## How it lies there: as authored, head edge down, its label upright through the window.
const SEAT_BASIS := Basis.IDENTITY

## The volume thumbwheel (the photos): a blue ribbed disc standing upright in a slot in the torso's right side (+X),
## its axle front to back, only an arc of its rim out of the wall, behind the arm at mid-torso.
const WHEEL_R := 0.017
const WHEEL_THICK := 0.006
## How far its rim stands out of the side wall, and where its axle is along z (behind the arm).
const WHEEL_OUT := 0.008
const WHEEL_Z := -0.036
const WHEEL_RIBS := 28
## The handle (the toy's photos): a flat cream band, HANDLE_T thick and HANDLE_D deep (front to back), bent into a
## rounded rectangle: straight over the crown (HANDLE_GAP above it), tight corners (HANDLE_R), straight upright legs
## outside the head (centre line HANDLE_LEG_X out, about the ears' outer width), then a short step in onto a pivot
## on each side of the shell at the upper-ear level (drawing y HANDLE_PIVOT_Y), just above the ear cups. Its middle
## is HANDLE_Z behind the head's middle.
const HANDLE_PIVOT_Y := 236.0
const HANDLE_Z := -0.008
const HANDLE_T := 0.008
const HANDLE_D := 0.032
const HANDLE_GAP := 0.016
const HANDLE_R := 0.042 * HEAD_SCALE.x
const HANDLE_LEG_X := 208.0 * 0.00032 * HEAD_SCALE.x + 0.0074
## The jacks on the base's sloped side walls (the photos): PHONES on the right (+X), the DC IN for an AC adapter on
## the left (-X); a fraction of the way down the slope from its top edge.
const SIDE_JACK_AT := 0.4
## The hands' pincers: how far out from the pod's top edge the tips stand (over its slope), their gap over it, how far
## each jaw bows out sideways at mid-length, the tips' half gap, and a jaw plate's section (thin across the
## opening, deep front to back).
const CLAW_OUT := 0.006
const CLAW_GAP := 0.004
const CLAW_BOW := 0.014
const CLAW_TIP_GAP := 0.003
const CLAW_PLATE := Vector2(0.0045, 0.011)
## The robot's DC IN takes a 5.5 x 2.1 mm barrel (the real 2-XL took a 6 V adapter; any 5.5 x 2.1 brick fits).
const DC_PLUG := "barrel_5_5x2_1"

## The answer keys' middles across the base (drawing x 350 / 430.5 / 510.5 / 591).
const ANSWER_X := [350.0, 430.5, 510.5, 591.0]
## The deck keys on the chest, left to right. The EJECT lever in the drawing's gap between STOP and REW (EJECT_SPAN) is
## moulded plastic, not a key: the door opens and shuts by hand (docs/dev/2-xl.md).
## A deck key's cap (x: set by its span): short, as on the toy.
const KEY_CAP := Vector3(0.0, 0.009, 0.016)
const DECK_KEYS := {
	"StopButton": [333.0, 403.0], "RewindButton": [470.0, 536.0], "PlayButton": [544.0, 610.0],
}
## The EJECT lever's span (drawing x): a fixed decoration.
const EJECT_SPAN := [418.0, 453.0]


static func X(x: float) -> float:
	return (x - MID_X) * S


static func Y(y: float) -> float:
	return (FLOOR_Y - y) * S


## Y for a drawing height on the head (it and all on it stand NECK_LIFT higher, scaled by HEAD_SCALE over the chin).
static func HY(y: float) -> float:
	return Y(HEAD_CHIN) + NECK_LIFT + (Y(y) - Y(HEAD_CHIN)) * HEAD_SCALE.y


## X for a drawing x on the head (scaled by HEAD_SCALE about the middle).
static func HX(x: float) -> float:
	return X(x) * HEAD_SCALE.x


## A drawing length on the head, in metres (the head's mean scale).
static func HS(units: float) -> float:
	return units * S * (HEAD_SCALE.x + HEAD_SCALE.y) * 0.5


## Build the robot's body under `model` (a Node3D of the host's). Returns the parts the host drives:
##   door_hinge  Node3D   turns about its X axis (0 shut .. DOOR_OPEN_DEG open)
##   door_face   MeshInstance3D   the door's front, a press on it shuts / opens the door
##   eye_mat, mouth_mat   StandardMaterial3D   the lamps (emission energy is the lamp's level)
##   eye_glow_mat, mouth_glow_mat   ShaderMaterial   the lamps' soft glows (`level` 0..1)
##   base_body   MeshInstance3D   the base's box (the battery bay is cut into its floor)
##   speaker     Node3D   where the voice comes from
##   keys        {name: MeshInstance3D}   each key's cap (deck keys, Answer1..4; not the EJECT lever, which is fixed)
##   wheel       MeshInstance3D   the volume thumbwheel
static func build(model: Node3D) -> Dictionary:
	var out := {"keys": {}}
	var cream := _mat(CREAM, 0.55)
	var blue := _mat(BLUE, 0.4)
	var navy := _mat(NAVY, 0.15)
	var tan := _mat(TAN, 0.7)
	var dark := _mat(DARK, 0.9)

	# --- Base (drawing y 855..1068): a truncated pyramid (the deck x 184..757 on top, x 113..828 at its foot) over a
	# skirt, the tan answer panel let into its front between the pods, three vent slots on each pod.
	var deck_w := X(757.0) - X(184.0)
	# The body runs down to the floor (the skirt is only round it), so the battery bay cut into its floor is
	# the underside's.
	var base_h := Y(855.0)
	var base := _box(model, "BaseBody", Vector3(deck_w, base_h, 0.17), Vector3(0, base_h * 0.5, 0), cream)
	out["base_body"] = base
	for side in [-1.0, 1.0]:
		# The sloped outer flank of each pod (its front a right triangle, extruded through the base).
		var x_in := X(757.0) if side > 0 else X(184.0)
		var x_out := X(828.0) if side > 0 else X(113.0)
		_prism(model, "PodSlope%s" % ("L" if side < 0 else "R"), [
			Vector2(x_in, Y(855.0)), Vector2(x_in, Y(1010.0)), Vector2(x_out, Y(1010.0))], 0.17, cream)
		for v in 3:
			var vx := X(215.0 + v * 9.0) if side < 0 else X(726.0 - v * 9.0)
			_box(model, "Vent%s%d" % ["L" if side < 0 else "R", v], Vector3(60.0 * S, 5.0 * S, 0.001),
				Vector3(vx, Y(958.0 + v * 12.0), 0.0851), dark)
	# The skirt: wider than the deck either side, and a lip front and back.
	var skirt_w := X(836.0) - X(105.0)
	var skirt_h := Y(1010.0)
	for side in [-1.0, 1.0]:
		_box(model, "Skirt%s" % ("L" if side < 0 else "R"), Vector3((skirt_w - deck_w) * 0.5, skirt_h, 0.178),
			Vector3(side * (skirt_w + deck_w) * 0.25, skirt_h * 0.5, 0), cream)
		_box(model, "SkirtLip%s" % ("B" if side < 0 else "F"), Vector3(deck_w, skirt_h, 0.004),
			Vector3(0, skirt_h * 0.5, side * 0.087), cream)
	_box(model, "AnswerPanel", Vector3(X(663.0) - X(278.0), Y(865.0) - Y(1003.0), 0.002),
		Vector3(0, (Y(865.0) + Y(1003.0)) * 0.5, 0.0851), tan)
	_answer_plate(model)
	for i in 4:
		var key := _box(model, "Answer%dCap" % (i + 1), Vector3(32.0 * S, 47.0 * S, 0.008),
			Vector3(X(ANSWER_X[i]), Y(942.0), 0.0872), blue)
		(out["keys"] as Dictionary)["Answer%d" % (i + 1)] = key

	# --- Torso (drawing x 220..720, y 435..853): its front outline as drawn, the shoulders sloping in to the top.
	_prism(model, "Torso", [
		Vector2(X(252.0), Y(435.0)), Vector2(X(689.0), Y(435.0)), Vector2(X(711.0), Y(460.0)), Vector2(X(720.5), Y(570.0)),
		Vector2(X(720.5), Y(853.0)), Vector2(X(220.5), Y(853.0)), Vector2(X(220.5), Y(570.0)), Vector2(X(230.0), Y(460.0))],
		TORSO_FRONT * 2.0, cream)
	var door_w := X(661.0) - X(280.0)
	var door_h := Y(545.0) - Y(832.0)
	_box(model, "DoorWell", Vector3(door_w - 0.004, door_h - 0.004, 0.001),
		Vector3(0, Y(832.0) + door_h * 0.5, TORSO_FRONT + 0.0004), dark)
	_spindles(model)
	# The blue notch plates either side of the door, three blocks each (drawing x 238..280 / 661..703, y 617..742).
	for side in [-1.0, 1.0]:
		var px := X(259.0) if side < 0 else X(682.0)
		_box(model, "NotchPlate%s" % ("L" if side < 0 else "R"), Vector3(30.0 * S, 192.0 * S, 0.003),
			Vector3(px, Y(677.0), TORSO_FRONT + 0.0015), navy)
		for k in 3:
			_box(model, "Notch%s%d" % ["L" if side < 0 else "R", k], Vector3(42.0 * S, 38.0 * S, 0.008),
				Vector3(px, Y(638.0 + k * 42.0), TORSO_FRONT + 0.004), blue)

	# --- The door: hinged at its bottom edge, dark navy, its wide window over the whole cassette (x 322..618,
	# y 636..745), the cassette lying behind it.
	var hinge := Node3D.new()
	hinge.name = "DoorHinge"
	hinge.position = Vector3(0, Y(832.0), TORSO_FRONT)
	model.add_child(hinge)
	out["door_hinge"] = hinge
	var door_mat := _mat(DOOR_NAVY, 0.35)
	var win_w := X(618.0) - X(322.0)
	var win_h := Y(636.0) - Y(745.0)
	var win_mid := Y(690.5) - Y(832.0)
	var frame_parts := [
		["DoorBottom", Vector3(door_w, win_mid - win_h * 0.5, DOOR_THICK), Vector3(0, (win_mid - win_h * 0.5) * 0.5, 0)],
		["DoorTop", Vector3(door_w, door_h - win_mid - win_h * 0.5, DOOR_THICK),
			Vector3(0, (door_h + win_mid + win_h * 0.5) * 0.5, 0)],
		["DoorLeft", Vector3((door_w - win_w) * 0.5, win_h, DOOR_THICK), Vector3(-(door_w + win_w) * 0.25, win_mid, 0)],
		["DoorRight", Vector3((door_w - win_w) * 0.5, win_h, DOOR_THICK), Vector3((door_w + win_w) * 0.25, win_mid, 0)],
	]
	for p: Array in frame_parts:
		_box(hinge, p[0], p[1], p[2] + Vector3(0, 0, DOOR_DEPTH + DOOR_THICK * 0.5), door_mat)
	# A raised inner frame round the window, and its four screws.
	var rim := _mat(DOOR_RIM, 0.4)
	for rp: Array in [["RimTop", Vector3(win_w + 0.01, 0.003, 0.002), Vector3(0, win_mid + win_h * 0.5 + 0.0015, 0)],
			["RimBottom", Vector3(win_w + 0.01, 0.003, 0.002), Vector3(0, win_mid - win_h * 0.5 - 0.0015, 0)],
			["RimLeft", Vector3(0.003, win_h, 0.002), Vector3(-win_w * 0.5 - 0.0015, win_mid, 0)],
			["RimRight", Vector3(0.003, win_h, 0.002), Vector3(win_w * 0.5 + 0.0015, win_mid, 0)]]:
		_box(hinge, rp[0], rp[1], rp[2] + Vector3(0, 0, DOOR_DEPTH + DOOR_THICK + 0.001), rim)
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			_disc(hinge, "Screw%s%s" % ["L" if sx < 0 else "R", "B" if sy < 0 else "T"],
				Vector3(sx * door_w * 0.43, door_h * 0.5 + sy * door_h * 0.42, DOOR_DEPTH + DOOR_THICK + 0.0005),
				0.0018, 0.001, dark)
	_box(hinge, "DoorFloor", Vector3(door_w, 0.004, DOOR_DEPTH), Vector3(0, 0.002, DOOR_DEPTH * 0.5), door_mat)
	for side in [-1.0, 1.0]:
		_box(hinge, "DoorSide%s" % ("L" if side < 0 else "R"), Vector3(0.004, door_h, DOOR_DEPTH),
			Vector3(side * (door_w * 0.5 - 0.002), door_h * 0.5, DOOR_DEPTH * 0.5), door_mat)
	var glass := _box(hinge, "DoorGlass", Vector3(win_w, win_h, 0.0015), Vector3(0, win_mid, DOOR_DEPTH + DOOR_THICK * 0.7),
		null)
	var gm := StandardMaterial3D.new()
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.albedo_color = Color(0.2, 0.25, 0.35, 0.3)
	gm.roughness = 0.05
	gm.metallic_specular = 0.9
	glass.material_override = gm
	_door_lettering(hinge, win_mid, win_h, DOOR_DEPTH + DOOR_THICK + 0.0026)
	# The door's face: the spring lid's grab box is fitted to it (shown by its outline only).
	var face := _box(hinge, "DoorFace", Vector3(door_w, door_h, DOOR_THICK),
		Vector3(0, door_h * 0.5, DOOR_DEPTH + DOOR_THICK * 0.5), null)
	face.visible = false
	out["door_face"] = face

	# --- Deck keys at the chest's top front (drawing y 440..493), standing out of it; between STOP and REW the blue
	# EJECT lever (x 418..453, y 452..523) on its dark foot, fixed plastic (no key: the door opens by hand).
	for key_name: String in DECK_KEYS:
		var span: Array = DECK_KEYS[key_name]
		var w := (float(span[1]) - float(span[0])) * S
		var mid := X((float(span[0]) + float(span[1])) * 0.5)
		# On the chest's top front edge, short, pressed down: their middles stand just above the top, so a hand
		# and the pointer reach them from above (the body's boxes end at the top).
		var cap := _box(model, key_name.replace("Button", "Cap"), KEY_CAP - Vector3(0.001 - w, 0, 0),
			Vector3(mid, Y(435.0) + KEY_CAP.y * 0.5 - 0.0015, TORSO_FRONT - KEY_CAP.z * 0.5 - 0.001), blue)
		(out["keys"] as Dictionary)[key_name] = cap
	_box(model, "EjectCap", Vector3((EJECT_SPAN[1] - EJECT_SPAN[0]) * S, 0.02, 0.012),
		Vector3(X((EJECT_SPAN[0] + EJECT_SPAN[1]) * 0.5), Y(435.0) - 0.004, TORSO_FRONT + 0.004), blue)
	_box(model, "EjectFoot", Vector3(46.0 * S, 24.0 * S, 0.006), Vector3(X(435.5), Y(435.0) - 0.017, TORSO_FRONT + 0.003), navy)
	# Their words under them, printed as the drawing prints them (bold, 18 units, #122744, at its own x).
	for key_name: String in KEY_WORDS:
		var word: Array = KEY_WORDS[key_name]
		_print(model, key_name.replace("Button", "Word"), word[0], Vector2(word[1], 478.0), 18.0, INK,
			TORSO_FRONT + 0.0006)

	# --- Head (drawing x 262..678, y 116..440): an oval shell (a superellipsoid, HEAD_EXP), the navy visor, the blue
	# band over its brow and the cream mouth plate laid on its front, the eyes and mouth lamps on them.
	var head := MeshInstance3D.new()
	head.name = "Head"
	head.mesh = head_mesh()
	head.position = HEAD_AT
	head.material_override = _mat(CREAM, 0.3)
	model.add_child(head)
	# A collar under it, on the torso's top behind the keys.
	var collar := MeshInstance3D.new()
	collar.name = "Collar"
	var cm := CylinderMesh.new()
	cm.top_radius = 0.042
	cm.bottom_radius = 0.048
	# The neck: from the torso's top up into the raised head's chin.
	cm.height = 0.012 + NECK_LIFT
	collar.mesh = cm
	collar.scale = Vector3(1.0, 1.0, 0.7)
	collar.position = Vector3(0, Y(435.0) - 0.001 + cm.height * 0.5, HEAD_AT.z - 0.012)
	collar.material_override = cream
	model.add_child(collar)
	var visor_mat := _mat(Color(0.015, 0.015, 0.02), 0.06)
	visor_mat.metallic_specular = 0.9
	_head_poly(model, "Visor", VISOR, 0.0012, visor_mat)
	_head_patch(model, "Brow", BROW, 0.0018, _mat(BLUE.darkened(0.45), 0.5))
	# The brow's horizontal ribs, standing out of it.
	var rib_h := (BROW[3] - BROW[2]) / (BROW_RIBS * 2.0 - 1.0)
	for i in BROW_RIBS:
		var y0: float = BROW[2] + rib_h * 2.0 * i
		_head_patch(model, "BrowRib%d" % i, [BROW[0] + 3.0, BROW[1] - 3.0, y0, y0 + rib_h], 0.0034, blue)
	_head_patch(model, "MouthPlate", MOUTH_PLATE, 0.0026, cream)
	_disc_on_head(model, "MouthHole", Vector2(0.0, HY(MOUTH_HOLE.x)), HS(MOUTH_HOLE.y), 0.0028, dark)
	var eye_mat := _lamp_mat()
	var mouth_mat := _lamp_mat()
	out["eye_mat"] = eye_mat
	out["mouth_mat"] = mouth_mat
	# Unlit, the lamps are not there to see: the visor is plain glossy black and the mouth only the speaker hole. The
	# host shows them while lit (lamp_nodes).
	# Each lamp: an emissive core and round it a soft additive glow falling off outwards (lamp_glow_mat), both shown
	# only while lit. The mouth's core fills the whole speaker hole.
	var eye_glow := lamp_glow_mat()
	var mouth_glow := lamp_glow_mat()
	out["eye_glow_mat"] = eye_glow
	out["mouth_glow_mat"] = mouth_glow
	var eyes: Array[Node3D] = []
	for eye: Array in [["EyeL", EYE_X[0]], ["EyeR", EYE_X[1]]]:
		var at := Vector2(HX(eye[1]), HY(272.0))
		var lamp := _lamp(model, eye[0], on_head(at.x, at.y, 0.0012), EYE_R * HEAD_SCALE.x, eye_mat, 0.45)
		_lamp_glow(lamp, at, EYE_R * HEAD_SCALE.x * EYE_GLOW, eye_glow)
		eyes.append(lamp)
	out["eye_lamps"] = eyes
	var mouth_at := Vector2(0.0, HY(MOUTH_HOLE.x))
	var mouth := _lamp(model, "Mouth", on_head(0.0, mouth_at.y, 0.0030), HS(MOUTH_HOLE.y), mouth_mat, 0.12)
	_lamp_glow(mouth, mouth_at, HS(MOUTH_HOLE.y) * MOUTH_GLOW, mouth_glow)
	out["mouth_lamp"] = mouth
	var speaker := Node3D.new()
	speaker.name = "Speaker"
	speaker.position = on_head(0.0, HY(MOUTH_HOLE.x), -0.01)
	model.add_child(speaker)
	out["speaker"] = speaker
	# Ears: big cream cups on the head's sides (drawing x 183..265, y 252..342), a blue ring round each and the dark
	# toothed cushion between the cup and the head.
	for side in [-1.0, 1.0]:
		var sfx := "L" if side < 0 else "R"
		var ear_y := HY(297.0)
		_drum(model, "EarCushion" + sfx, Vector3(side * (HEAD_SIZE.x - 0.002), ear_y, HEAD_AT.z), HS(50.0), 0.008, navy)
		_drum(model, "EarRing" + sfx, Vector3(side * (HEAD_SIZE.x + 0.004), ear_y, HEAD_AT.z), HS(47.0), 0.006, blue)
		_drum(model, "Ear" + sfx, Vector3(side * (HEAD_SIZE.x + 0.013), ear_y, HEAD_AT.z), HS(43.0), 0.014, cream)
		_drum(model, "EarCap" + sfx, Vector3(side * (HEAD_SIZE.x + 0.021), ear_y, HEAD_AT.z), HS(30.0), 0.002, blue)
		# The cup's moulded detail: a cream boss and two ribs across it.
		_drum(model, "EarBoss" + sfx, Vector3(side * (HEAD_SIZE.x + 0.023), ear_y, HEAD_AT.z), HS(14.0), 0.003, cream)
		for k in 2:
			_box(model, "EarRib%s%d" % [sfx, k], Vector3(0.002, 0.003, HS(50.0)),
				Vector3(side * (HEAD_SIZE.x + 0.0225), ear_y + (k * 2 - 1) * HS(22.0), HEAD_AT.z), cream)
	# The handle: a flat band bent into a rounded rectangle over the head, its legs outside the head stepping in onto
	# a pivot on each side of the shell, a blue patch on the shell behind each.
	var hz := HEAD_AT.z + HANDLE_Z
	var arch: Array[Vector2] = handle_line()
	for i in arch.size() - 1:
		_bar(model, "Handle%d" % i, Vector3(arch[i].x, arch[i].y, hz), Vector3(arch[i + 1].x, arch[i + 1].y, hz),
			Vector2(HANDLE_T, HANDLE_D), cream)
	for side in [-1.0, 1.0]:
		var sfx := "L" if side < 0 else "R"
		var py := HY(HANDLE_PIVOT_Y)
		var sx := shell_side(py, hz)
		_box(model, "HandleWell" + sfx, Vector3(0.004, 0.026, HANDLE_D + 0.006),
			Vector3(side * (sx - 0.0005), py - 0.004, hz), blue)
		_drum(model, "HandlePivot" + sfx, Vector3(side * (sx + 0.002), py, hz), 0.0085, 0.008, cream)

	# --- Arms (drawing: shoulder at the torso's top side, elbow x 75 / 866 y 600, claw x 170 / 771 y 790): a squared
	# upper arm out and down to a grey elbow pin, the forearm in and down with its blue cuff, a three-plate claw on the
	# pod.
	var pin := _mat(Color(0.72, 0.72, 0.74), 0.3)
	for side in [-1.0, 1.0]:
		var sfx := "L" if side < 0 else "R"
		var shoulder := Vector3(side * (X(720.5) - 0.006), Y(495.0), 0.0)
		var elbow := Vector3(side * (X(470.5) + 395.0 * S), Y(600.0), 0.01)
		var wrist := Vector3(side * (X(470.5) + 312.0 * S), Y(770.0), 0.035)
		_bar(model, "UpperArm" + sfx, shoulder, elbow, Vector2(0.024, 0.026), cream)
		_bar(model, "Forearm" + sfx, elbow, wrist, Vector2(0.024, 0.026), cream)
		var elbow_ball := MeshInstance3D.new()
		elbow_ball.name = "Elbow" + sfx
		var sm := SphereMesh.new()
		sm.radius = 0.0155
		sm.height = 0.031
		elbow_ball.mesh = sm
		elbow_ball.position = elbow
		elbow_ball.material_override = cream
		model.add_child(elbow_ball)
		_disc(model, "ElbowPin" + sfx, elbow + Vector3(0, 0, 0.0155), 0.0065, 0.003, pin)
		_bar(model, "Cuff" + sfx, elbow.lerp(wrist, 0.45), elbow.lerp(wrist, 0.75), Vector2(0.028, 0.03), blue)
		# The hand, as on the toy: a round knuckle at the wrist and an open pincer under it, two flat jaws bowed
		# outwards side to side with their tips turned back in, and a short flat blade between them. It points
		# down and a little in, so the tips stand just over the pod's top edge.
		var hub := wrist + Vector3(0, -0.004, 0)
		var slope := (Y(855.0) - Y(1010.0)) / (X(828.0) - X(757.0))
		var rest := Vector3(side * (X(757.0) + CLAW_OUT), Y(855.0) - CLAW_OUT * slope + CLAW_GAP, wrist.z)
		var down := (rest - hub).normalized()
		var across := Vector3(side, 0, 0).slide(down).normalized()
		var reach := hub.distance_to(rest)
		var knuckle := MeshInstance3D.new()
		knuckle.name = "Knuckle" + sfx
		var ks := SphereMesh.new()
		ks.radius = 0.0105
		ks.height = 0.021
		knuckle.mesh = ks
		knuckle.position = hub
		knuckle.material_override = cream
		model.add_child(knuckle)
		for f: float in [-1.0, 1.0]:
			var root: Vector3 = hub + down * 0.006 + across * f * 0.005
			var bow: Vector3 = hub + down * reach * 0.5 + across * f * CLAW_BOW
			var tip: Vector3 = hub + down * reach + across * f * CLAW_TIP_GAP
			var n := "%s%d" % [sfx, 0 if f < 0 else 2]
			_bar(model, "Claw%s" % n, root, bow, CLAW_PLATE, cream)
			_bar(model, "ClawTip%s" % n, bow, tip, CLAW_PLATE, cream)
		_bar(model, "Claw%s1" % sfx, hub + down * 0.006, hub + down * reach * 0.7,
			Vector2(CLAW_PLATE.x, CLAW_PLATE.y * 0.7), cream)

	# --- Volume thumbwheel: a blue knurled disc upright in a dark slot in the torso's right side, an arc of it out.
	out["wheel"] = _wheel(blue)
	var at := wheel_at()
	_box(model, "WheelSlot", Vector3(0.0012, WHEEL_R * 1.7, WHEEL_THICK + 0.003),
		Vector3(X(720.5) + 0.0004, at.y, at.z), dark)
	# --- The jacks' square bezels on the base's sides: PHONES (right), DC IN (left).
	for side in [-1.0, 1.0]:
		var xf := side_jack(side)
		var bezel := _box(model, "JackBezel%s" % ("L" if side < 0 else "R"), Vector3(0.013, 0.013, 0.002),
			Vector3.ZERO, dark)
		bezel.transform = Transform3D(xf.basis, xf.origin - xf.basis.z * 0.0008)
	_backpack(model, blue, navy)
	return out


## The head's shell (HEAD_AT's frame): a superellipsoid with normals of its own (smooth over the poles).
static func head_mesh() -> ArrayMesh:
	var rings := 28
	var segs := 56
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	var e := HEAD_EXP
	var k := HEAD_SIZE
	for r in rings + 1:
		var v := -PI * 0.5 + PI * float(r) / rings
		for sgi in segs + 1:
			var u := -PI + TAU * float(sgi) / segs
			var cv := _spow(cos(v), e.x)
			verts.append(Vector3(k.x * cv * _spow(cos(u), e.y), k.y * _spow(sin(v), e.x), k.z * cv * _spow(sin(u), e.y)))
			var nv := _spow(cos(v), 2.0 - e.x)
			norms.append(Vector3(nv * _spow(cos(u), 2.0 - e.y) / k.x, _spow(sin(v), 2.0 - e.x) / k.y,
				nv * _spow(sin(u), 2.0 - e.y) / k.z).normalized())
	for r in rings:
		for sgi in segs:
			var a := r * (segs + 1) + sgi
			var b := a + segs + 1
			idx.append_array([a, a + 1, b, b, a + 1, b + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## How far the head's front stands out of its middle (z, HEAD_AT's frame) over model x / y; 0 off its outline.
static func head_front(x: float, y: float) -> float:
	var e := HEAD_EXP
	var ry := pow(absf((y - HEAD_AT.y) / HEAD_SIZE.y), 2.0 / e.x)
	if ry >= 1.0:
		return 0.0
	var t := pow(1.0 - ry, e.x / e.y) - pow(absf((x - HEAD_AT.x) / HEAD_SIZE.x), 2.0 / e.y)
	return HEAD_SIZE.z * pow(t, e.y * 0.5) if t > 0.0 else 0.0


## The point on the head's front over model x / y, `out` metres out of it (model frame).
static func on_head(x: float, y: float, out_by: float) -> Vector3:
	return Vector3(x, y, HEAD_AT.z + head_front(x, y) + out_by)


## A rounded rectangle laid on the head's front, `out_by` over it: `rect` is [x0, x1, y0, y1] in drawing units.
static func _head_patch(parent: Node3D, part: String, rect: Array, out_by: float, mat: Material) -> void:
	var mid := Vector2(HX((rect[0] + rect[1]) * 0.5), HY((rect[2] + rect[3]) * 0.5))
	var half := Vector2((rect[1] - rect[0]) * 0.5 * S * HEAD_SCALE.x, (rect[3] - rect[2]) * 0.5 * S * HEAD_SCALE.y)
	var rings := 10
	var segs := 64
	var verts := PackedVector3Array([on_head(mid.x, mid.y, out_by)])
	var norms := PackedVector3Array([_head_normal(mid.x, mid.y)])
	var idx := PackedInt32Array()
	for r in range(1, rings + 1):
		var f := float(r) / rings
		for sgi in segs:
			var th := TAU * float(sgi) / segs
			var x := mid.x + half.x * f * _spow(cos(th), 0.5)
			var y := mid.y + half.y * f * _spow(sin(th), 0.5)
			verts.append(on_head(x, y, out_by))
			norms.append(_head_normal(x, y))
	for sgi in segs:
		idx.append_array([0, 1 + (sgi + 1) % segs, 1 + sgi])
	for r in range(1, rings):
		for sgi in segs:
			var a := 1 + (r - 1) * segs + sgi
			var a2 := 1 + (r - 1) * segs + (sgi + 1) % segs
			idx.append_array([a, a2, a + segs, a + segs, a2, a2 + segs])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.name = part
	mi.mesh = mesh
	mi.material_override = mat
	parent.add_child(mi)


static func _head_normal(x: float, y: float) -> Vector3:
	var h := 0.0005
	var dx := (head_front(x + h, y) - head_front(x - h, y)) / (2.0 * h)
	var dy := (head_front(x, y + h) - head_front(x, y - h)) / (2.0 * h)
	return Vector3(-dx, -dy, 1.0).normalized()


static func _spow(t: float, p: float) -> float:
	return signf(t) * pow(absf(t), p)


## The answer plate on the tan panel, as drawn: the navy frame (a pill over the keys and a tab under each, its foot
## round round the dot), the dark pill with QUESTION / A / B / C in yellow, each key's hole, YES / NO / TRUE / FALSE in
## white and the red dots numbered 1..4.
static func _answer_plate(model: Node3D) -> void:
	var frame := _mat(PLATE_BLUE, 0.45)
	var pill := _mat(PLATE_PILL, 0.35)
	var hole := _mat(PLATE_HOLE, 0.8)
	var dot := _mat(PLATE_DOT, 0.35)
	var white := _mat(WHITE, 0.5)
	var z := 0.0861
	_pill(model, "PlateFrame", 294.0, 647.0, 894.0, 944.0, z + 0.0005, 0.001, frame)
	_pill(model, "PlatePill", 299.0, 642.0, 899.0, 939.0, z + 0.001, 0.001, pill)
	for i in 4:
		var cx: float = ANSWER_X[i]
		var n := str(i + 1)
		_box(model, "PlateTab" + n, Vector3(64.0 * S, 57.0 * S, 0.001), Vector3(X(cx), Y(954.5), z + 0.0005), frame)
		_disc(model, "PlateTabFoot" + n, Vector3(X(cx), Y(983.0), z + 0.0005), 16.0 * S, 0.001, frame)
		_box(model, "PlateHole" + n, Vector3(34.0 * S, 49.0 * S, 0.001), Vector3(X(cx), Y(942.0), z + 0.0012), hole)
		_disc(model, "PlateDotRim" + n, Vector3(X(cx), Y(988.0), z + 0.001), 9.0 * S, 0.001, white)
		_disc(model, "PlateDot" + n, Vector3(X(cx), Y(988.0), z + 0.0014), 7.6 * S, 0.001, dot)
		_print(model, "PlateDigit" + n, n, Vector2(cx, 988.0), 10.0, WHITE, z + 0.0021)
		_print(model, "PlateTop" + n, PLATE_WORDS["en"][0][i], Vector2(cx, 907.0), 13.5, PLATE_YELLOW, z + 0.0016)
		_print(model, "PlateWord" + n, PLATE_WORDS["en"][1][i], Vector2(cx, 971.5), 13.0, WHITE, z + 0.0011)


## A flat pill (a box between two round ends) over drawing x0..x1, y0..y1, its face at `z`.
static func _pill(parent: Node3D, part: String, x0: float, x1: float, y0: float, y1: float, z: float, depth: float,
		mat: Material) -> void:
	var r := (y1 - y0) * 0.5
	var y := Y((y0 + y1) * 0.5)
	_box(parent, part, Vector3((x1 - x0 - 2.0 * r) * S, (y1 - y0) * S, depth), Vector3(X((x0 + x1) * 0.5), y, z), mat)
	_disc(parent, part + "L", Vector3(X(x0 + r), y, z), r * S, depth, mat)
	_disc(parent, part + "R", Vector3(X(x1 - r), y, z), r * S, depth, mat)


## A convex outline (model x / y, in order round it) extruded `depth` through z, centred on z 0.
static func _prism(parent: Node3D, part: String, pts: Array, depth: float, mat: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := pts.size()
	var zf := depth * 0.5
	var c := Vector2.ZERO
	for q: Vector2 in pts:
		c += q
	c /= n
	var p0: Vector2 = pts[0]
	var p1: Vector2 = pts[1]
	var p2: Vector2 = pts[2]
	var cw: bool = (p1 - p0).cross(p2 - p1) < 0.0
	for i in n:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % n]
		if cw:
			var t := a
			a = b
			b = t
		# front and back caps (a fan from the middle)
		st.set_normal(Vector3.BACK)
		for v in [c, b, a]:
			st.add_vertex(Vector3(v.x, v.y, zf))
		st.set_normal(Vector3.FORWARD)
		for v in [c, a, b]:
			st.add_vertex(Vector3(v.x, v.y, -zf))
		# the side
		var nrm := Vector3(b.y - a.y, a.x - b.x, 0).normalized()
		st.set_normal(nrm)
		for v in [Vector3(a.x, a.y, zf), Vector3(b.x, b.y, -zf), Vector3(a.x, a.y, -zf),
				Vector3(a.x, a.y, zf), Vector3(b.x, b.y, zf), Vector3(b.x, b.y, -zf)]:
			st.add_vertex(v)
	var mi := MeshInstance3D.new()
	mi.name = part
	mi.mesh = st.commit()
	mi.material_override = mat
	parent.add_child(mi)
	return mi


## A bar of section `section` (across, deep) from a to b, its ends rounded by a disc each.
static func _bar(parent: Node3D, part: String, a: Vector3, b: Vector3, section: Vector2, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = part
	var bm := BoxMesh.new()
	bm.size = Vector3(section.x, a.distance_to(b), section.y)
	mi.mesh = bm
	var up := (b - a).normalized()
	var side := up.cross(Vector3.BACK)
	if side.length() < 0.01:
		side = Vector3.RIGHT
	side = side.normalized()
	mi.transform = Transform3D(Basis(side, up, side.cross(up)), (a + b) * 0.5)
	mi.material_override = mat
	parent.add_child(mi)
	for end: Vector3 in [a, b]:
		var d := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = section.x * 0.5
		cm.bottom_radius = section.x * 0.5
		cm.height = section.y
		cm.radial_segments = 20
		d.mesh = cm
		d.rotation = Vector3(PI * 0.5, 0, 0)
		d.position = end
		d.material_override = mat
		parent.add_child(d)


## A drum whose axis runs across (x): an ear cup, a ring, a pivot.
static func _drum(parent: Node3D, part: String, at: Vector3, r: float, width: float, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = part
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = width
	cm.radial_segments = 32
	mi.mesh = cm
	mi.rotation = Vector3(0, 0, PI * 0.5)
	mi.position = at
	mi.material_override = mat
	parent.add_child(mi)


## A flat disc facing +Z.
static func _disc(parent: Node3D, part: String, at: Vector3, r: float, depth: float, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = part
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = depth
	cm.radial_segments = 32
	cm.rings = 1
	mi.mesh = cm
	mi.rotation = Vector3(PI * 0.5, 0, 0)
	mi.position = at
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


## Words printed on the body, bold, centred on drawing point `at`, `size` drawing units tall (the drawing's font size).
static func _print(parent: Node3D, part: String, text: String, at: Vector2, size: float, color: Color, z: float) -> void:
	var lbl := Label3D.new()
	lbl.name = part
	lbl.text = text
	lbl.font = _bold()
	lbl.font_size = 64
	lbl.pixel_size = size * S / 64.0
	lbl.modulate = color
	lbl.outline_size = 0
	lbl.double_sided = false
	lbl.position = Vector3(X(at.x), Y(at.y), z)
	parent.add_child(lbl)


static var _bold_font: FontVariation = null


static func _bold() -> FontVariation:
	if _bold_font == null:
		_bold_font = FontVariation.new()
		_bold_font.base_font = ThemeDB.fallback_font
		_bold_font.variation_embolden = 0.7
	return _bold_font


## A jack's place on the base's sloped side wall (`side` -1 left, +1 right), SIDE_JACK_AT down from its top edge:
## +Z out of the wall (along its normal), +Y up the slope, as every socket is placed.
static func side_jack(side: float) -> Transform3D:
	var top := Vector2(X(757.0), Y(855.0))
	var foot := Vector2(X(828.0), Y(1010.0))
	var p := top.lerp(foot, SIDE_JACK_AT)
	var d := (foot - top).normalized()
	var n := Vector3(side * -d.y, d.x, 0.0).normalized()
	var up := Vector3(-d.x * side, -d.y, 0.0).normalized()
	var x := up.cross(n).normalized()
	return Transform3D(Basis(x, up, n), Vector3(side * p.x, p.y, 0.0) + n * 0.0005)


## Where the PHONES jack is: the base's right side wall (the photos), facing out.
static func phones_seat() -> Transform3D:
	# A TRS socket's origin is its collar's rim, 2 mm proud of the panel (trs_port.tscn).
	var xf := side_jack(1.0)
	return xf.translated(xf.basis.z * 0.0015)


## Where the DC IN is: the base's left side wall, facing out.
static func dc_seat() -> Transform3D:
	return side_jack(-1.0)


## Where the volume wheel's axle is: inside the torso's right side wall, so an arc of its rim (WHEEL_OUT) stands out
## of the wall, behind the arm. Its axle is the knob's Z, front to back.
static func wheel_at() -> Vector3:
	return Vector3(X(720.5) + WHEEL_OUT - WHEEL_R, Y(636.0), WHEEL_Z)


## The thumbwheel's look, in the knob's pivot frame (its axle +Z): a blue disc with ribs round its rim.
static func _wheel(blue: Material) -> Node3D:
	var wheel := Node3D.new()
	wheel.name = "VolumeWheel"
	var disc := MeshInstance3D.new()
	disc.name = "Disc"
	var wm := CylinderMesh.new()
	wm.top_radius = WHEEL_R - 0.0008
	wm.bottom_radius = WHEEL_R - 0.0008
	wm.height = WHEEL_THICK
	wm.radial_segments = 48
	disc.mesh = wm
	disc.rotation = Vector3(PI * 0.5, 0, 0)    # its axis along the pivot's Z
	disc.material_override = blue
	wheel.add_child(disc)
	for i in WHEEL_RIBS:
		var a := TAU * i / WHEEL_RIBS
		var rib := _box(wheel, "Rib%d" % i, Vector3(0.0016, 0.0016, WHEEL_THICK), Vector3.ZERO, blue)
		rib.position = Vector3(cos(a), sin(a), 0.0) * (WHEEL_R - 0.0006)
		rib.rotation.z = a
	return wheel


## The handle band's centre line in the model's x / y (metres), left pivot to right pivot: a short step out from
## the shell to the upright leg, up to a tight corner, straight over the crown, and down the other side.
static func handle_line() -> Array[Vector2]:
	var top := HEAD_AT.y + HEAD_SIZE.y + HANDLE_GAP + HANDLE_T * 0.5
	var py := HY(HANDLE_PIVOT_Y)
	# The leg's foot stands a little over the pivot, the step running down and in onto it.
	var foot := py + 0.012
	var pivot_x := shell_side(py, HEAD_AT.z + HANDLE_Z) - 0.001
	var right: Array[Vector2] = [Vector2(pivot_x, py), Vector2(HANDLE_LEG_X, foot)]
	var steps := 12
	for k in steps + 1:
		var a := PI * 0.5 * float(k) / steps
		right.append(Vector2(HANDLE_LEG_X - HANDLE_R + HANDLE_R * cos(a), top - HANDLE_R + HANDLE_R * sin(a)))
	var out: Array[Vector2] = []
	for p: Vector2 in right:
		out.append(Vector2(-p.x, p.y))
	right.reverse()
	for p: Vector2 in right:
		out.append(p)
	return out


## How far the head's shell reaches out to the side (|x|, model frame) at height `y` and depth `z`.
static func shell_side(y: float, z: float) -> float:
	var e := HEAD_EXP
	var ry := pow(absf((y - HEAD_AT.y) / HEAD_SIZE.y), 2.0 / e.x)
	if ry >= 1.0:
		return 0.0
	var t := pow(1.0 - ry, e.x / e.y) - pow(absf((z - HEAD_AT.z) / HEAD_SIZE.z), 2.0 / e.y)
	return HEAD_SIZE.x * pow(t, e.y * 0.5) if t > 0.0 else 0.0


## The body's bounds (the door shut).
static func bounds() -> AABB:
	var w := X(828.0) - X(113.0) + 0.06
	return AABB(Vector3(-w * 0.5, 0.0, -0.088), Vector3(w, Y(29.0), 0.176))


## The collision and pointer boxes: one per block of the body, as drawn. Never one box round the whole robot: it
## held the chest's keys 3 cm inside it, and a pointer meets the shell first and a control behind it only within
## InteractionResolver.ENCLOSURE_DEPTH (5 mm), so the keys could not be reached. Every key, the door and the jack
## stand OUT of these boxes.
static func collision_boxes() -> Array[AABB]:
	var base_w := X(828.0) - X(113.0) + 0.008
	var torso_w := X(712.0) - X(229.0)
	var torso_h := Y(427.0) - Y(848.0)
	# The head's box ends over the deck keys' tops (its chin is over them), so they stand out of it.
	var head_floor := Y(435.0) + KEY_CAP.y - 0.0015 + 0.004
	var head := AABB(Vector3(-HEAD_SIZE.x, head_floor, HEAD_AT.z - HEAD_SIZE.z),
		Vector3(HEAD_SIZE.x * 2.0, HEAD_AT.y + HEAD_SIZE.y - head_floor, HEAD_SIZE.z * 2.0))
	var ears_x := HEAD_SIZE.x + 0.03
	var hw := (HANDLE_LEG_X + HANDLE_T * 0.5) * 2.0
	var handle_top := HEAD_AT.y + HEAD_SIZE.y + HANDLE_GAP + HANDLE_T
	# The base: its middle block to the top, and either side the pods only up to under the jacks on their slopes, so
	# the PHONES and DC IN jacks (side_jack) stand out of the boxes.
	var mid_w := (X(757.0) - X(184.0)) + 0.004
	var pod_h := Y(1010.0) + 0.006
	var boxes: Array[AABB] = [
		AABB(Vector3(-mid_w * 0.5, 0.0, -0.088), Vector3(mid_w, Y(848.0), 0.173)),
		AABB(Vector3(-base_w * 0.5, 0.0, -0.088), Vector3(base_w, pod_h, 0.173)),
		AABB(Vector3(-torso_w * 0.5, Y(848.0), -0.06), Vector3(torso_w, torso_h, 0.06 + TORSO_FRONT)),
		head,
		AABB(Vector3(X(BACKPACK[0]), Y(BACKPACK[3]), -TORSO_FRONT - BACKPACK_DEPTH),
			Vector3((BACKPACK[1] - BACKPACK[0]) * S, (BACKPACK[3] - BACKPACK[2]) * S * BACKPACK_COVER, BACKPACK_DEPTH)),
		AABB(Vector3(-ears_x, HY(297.0) - HS(50.0), HEAD_AT.z - HS(50.0)), Vector3(ears_x * 2.0, HS(100.0), HS(100.0))),
		AABB(Vector3(-hw * 0.5, HY(HANDLE_PIVOT_Y), HEAD_AT.z + HANDLE_Z - HANDLE_D * 0.5),
			Vector3(hw, handle_top - HY(HANDLE_PIVOT_Y), HANDLE_D)),
	]
	var arm_out := X(470.5) - X(40.0) + 0.016
	for side in [-1.0, 1.0]:
		var x0 := torso_w * 0.5 if side > 0 else -arm_out
		boxes.append(AABB(Vector3(x0, Y(800.0) - 0.027, -0.016),
			Vector3(arm_out - torso_w * 0.5, Y(470.0) + 0.016 - Y(800.0) + 0.027, 0.076)))
	return boxes


static func _mat(c: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m


## A lamp behind the smoked visor (the eyes) or in the speaker hole (the mouth): unlit it is the visor's glossy black
## and cannot be told from it; lit, it glows red through.
static func _lamp_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.015, 0.015, 0.02)
	m.metallic_specular = 0.9
	m.emission_enabled = true
	m.emission = LAMP_RED
	m.emission_energy_multiplier = 0.0
	m.roughness = 0.06
	return m


## A lamp's glow: an additive disc of light round its core, full at the core's edge and falling off to nothing at
## its rim; its `level` is the lamp's (0 nothing at all).
const LAMP_GLOW_SHADER := """
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec4 glow_color : source_color = vec4(1.0, 0.12, 0.08, 1.0);
uniform float level = 0.0;
uniform float core = 0.3;
void fragment() {
	float d = length(UV * 2.0 - 1.0);
	float a = 1.0 - smoothstep(core, 1.0, d);
	ALBEDO = glow_color.rgb * level * a * a * 1.4;
	ALPHA = clamp(a, 0.0, 1.0);
}
"""
static var _glow_shader: Shader = null


static func lamp_glow_mat() -> ShaderMaterial:
	if _glow_shader == null:
		_glow_shader = Shader.new()
		_glow_shader.code = LAMP_GLOW_SHADER
	var m := ShaderMaterial.new()
	m.shader = _glow_shader
	m.set_shader_parameter("glow_color", LAMP_RED)
	m.set_shader_parameter("level", 0.0)
	return m


## The glow under `lamp` (a child, so it shows and hides with it): a quad of radius `r` laid on the head at `xy`, facing
## out along the head's normal there.
static func _lamp_glow(lamp: MeshInstance3D, xy: Vector2, r: float, mat: ShaderMaterial) -> void:
	var g := MeshInstance3D.new()
	g.name = "Glow"
	var q := QuadMesh.new()
	q.size = Vector2(r * 2.0, r * 2.0)
	g.mesh = q
	g.material_override = mat
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var n := _head_normal(xy.x, xy.y)
	var side := Vector3.UP.cross(n).normalized()
	var up := n.cross(side).normalized()
	var world := Transform3D(Basis(side, up, n), on_head(xy.x, xy.y, 0.0035))
	lamp.add_child(g)
	g.transform = lamp.transform.affine_inverse() * world


static func _box(parent: Node3D, part: String, size: Vector3, at: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = part
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = at
	if mat != null:
		mi.material_override = mat
	parent.add_child(mi)
	return mi


static func _lamp(parent: Node3D, part: String, at: Vector3, r: float, mat: Material, flat: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = part
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 16
	sm.rings = 8
	mi.mesh = sm
	mi.scale = Vector3(1, 1, flat)
	mi.position = at
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.visible = false
	return mi


static func _limb(parent: Node3D, part: String, a: Vector3, b: Vector3, r: float, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = part
	var cm := CapsuleMesh.new()
	cm.radius = r
	cm.height = a.distance_to(b) + r * 2.0
	cm.radial_segments = 12
	cm.rings = 4
	mi.mesh = cm
	var up := (b - a).normalized()
	var side := up.cross(Vector3.FORWARD)
	if side.length() < 0.01:
		side = Vector3.RIGHT
	side = side.normalized()
	mi.transform = Transform3D(Basis(side, up, side.cross(up)), (a + b) * 0.5)
	mi.material_override = mat
	parent.add_child(mi)


## The answer plate's words in `lang` (PLATE_WORDS; English when it has none), on a body built by build().
static func label_plate(model: Node3D, lang: String) -> void:
	var words: Array = PLATE_WORDS.get(lang, PLATE_WORDS["en"])
	for i in 4:
		var top := model.get_node_or_null("PlateTop%d" % (i + 1)) as Label3D
		var under := model.get_node_or_null("PlateWord%d" % (i + 1)) as Label3D
		if top:
			top.text = words[0][i]
		if under:
			under.text = words[1][i]


## Where a cassette stored in the backpack lies (model frame): standing in the pouch on its floor, side A out of
## the back, its top over the panel.
static func backpack_seat() -> Transform3D:
	var floor_y := Y(BACKPACK[3]) + 0.004
	var mid := Vector3(X((BACKPACK[0] + BACKPACK[1]) * 0.5), floor_y + 0.032 + 0.0005,
		-TORSO_FRONT - BACKPACK_PLATE - BACKPACK_GAP * 0.5)
	return Transform3D(Basis(Vector3.UP, PI), mid)


## The blue backpack on the torso's back (the photos): a pouch, open at the top, a cassette slips into it. Its back
## plate on the torso, side walls and a floor round the gap, the relief panel in front (ribs, bosses).
static func _backpack(model: Node3D, blue: Material, navy: Material) -> void:
	var w := (BACKPACK[1] - BACKPACK[0]) * S
	var h := (BACKPACK[3] - BACKPACK[2]) * S
	var x := X((BACKPACK[0] + BACKPACK[1]) * 0.5)
	var bottom := Y(BACKPACK[3])
	var back := -TORSO_FRONT
	_box(model, "Backpack", Vector3(w, h, BACKPACK_PLATE), Vector3(x, bottom + h * 0.5, back - BACKPACK_PLATE * 0.5),
		blue)
	var gap_z := back - BACKPACK_PLATE - BACKPACK_GAP * 0.5
	var ph := h * BACKPACK_COVER
	for side in [-1.0, 1.0]:
		var sfx := "L" if side < 0 else "R"
		_box(model, "BackpackWall" + sfx, Vector3(0.005, ph, BACKPACK_GAP),
			Vector3(x + side * (w * 0.5 - 0.0025), bottom + ph * 0.5, gap_z), blue)
		for k in 4:
			_box(model, "BackpackRib%s%d" % [sfx, k], Vector3(0.012, 0.003, 0.004),
				Vector3(x + side * (w * 0.5 + 0.004), bottom + 0.012 + k * 0.012, gap_z), blue)
	_box(model, "BackpackFloor", Vector3(w, 0.004, BACKPACK_GAP), Vector3(x, bottom + 0.002, gap_z), blue)
	var face := back - BACKPACK_PLATE - BACKPACK_GAP
	_box(model, "BackpackPanel", Vector3(w, ph, BACKPACK_PANEL),
		Vector3(x, bottom + ph * 0.5, face - BACKPACK_PANEL * 0.5), blue)
	var outer := face - BACKPACK_PANEL
	# The panel's relief: a bar along its top edge, two ribs, the bosses at its foot.
	_box(model, "BackpackBar", Vector3(w * 0.9, 0.005, 0.003), Vector3(x, bottom + ph - 0.0025, outer - 0.0015), blue)
	for k in 2:
		_box(model, "BackpackRelief%d" % k, Vector3(w * 0.55, 0.004, 0.002),
			Vector3(x, bottom + ph * (0.35 + k * 0.25), outer - 0.001), blue)
	for side in [-1.0, 1.0]:
		_disc(model, "BackpackBoss" + ("L" if side < 0 else "R"),
			Vector3(x + side * w * 0.38, bottom + 0.009, outer - 0.001), 0.004, 0.003, navy)


## The deck's two spindles on the bay's back wall, at the hubs of a cassette lying in the shut door: short cream
## posts with six teeth each. Shapes only (no collision): they never stop the door or the tape.
static func _spindles(model: Node3D) -> void:
	var white := _mat(WHITE, 0.45)
	var mid_y := Y(832.0) + SEAT_IN_DOOR.y
	for hub: Vector2 in [CompactCassette.HUB_SUPPLY, CompactCassette.HUB_TAKEUP]:
		var sfx := "L" if hub.x < 0 else "R"
		var at := Vector3(hub.x * 0.001, mid_y + hub.y * 0.001, TORSO_FRONT + 0.0009 + SPINDLE_LEN * 0.5)
		_disc(model, "Spindle" + sfx, at, SPINDLE_R * 0.7, SPINDLE_LEN, white)
		_disc(model, "SpindleFoot" + sfx, Vector3(at.x, at.y, TORSO_FRONT + 0.0012), SPINDLE_R * 1.6, 0.0012, white)
		for t in 6:
			var a := TAU * t / 6.0
			var tooth := _box(model, "SpindleTooth%s%d" % [sfx, t], Vector3(0.0012, SPINDLE_R * 0.6, SPINDLE_LEN * 0.8),
				at + Vector3(cos(a), sin(a), 0) * SPINDLE_R * 0.85, white)
			tooth.rotation.z = a - PI * 0.5



## The door's lettering on its window (our own, not the toy's brand): a picture with the small blue wordmark and its
## underline hook over the big name, outlined twice and filled silver (DOOR_LOGO), on a quad over the glass.
static func _door_lettering(hinge: Node3D, win_mid: float, _win_h: float, z: float) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "DoorLogo"
	var q := QuadMesh.new()
	q.size = Vector2(DOOR_LOGO_W, DOOR_LOGO_W * 500.0 / 900.0)
	mi.mesh = q
	# The picture's name sits 0.66 down it: its middle is on the window's.
	mi.position = Vector3(0.0, win_mid + (0.66 - 0.5) * q.size.y, z)
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(DOOR_LOGO)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.4
	m.metallic = 0.3
	m.roughness = 0.3
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hinge.add_child(mi)


## A star-shaped outline (drawing units, in order round it) laid on the head's front, `out_by` over it.
static func _head_poly(parent: Node3D, part: String, outline: Array, out_by: float, mat: Material) -> void:
	var pts: Array[Vector2] = []
	var steps := 8
	for i in outline.size():
		var a: Vector2 = outline[i]
		var b: Vector2 = outline[(i + 1) % outline.size()]
		for k in steps:
			var q := a.lerp(b, float(k) / steps)
			pts.append(Vector2(HX(q.x), HY(q.y)))
	var c := Vector2.ZERO
	for q in pts:
		c += q
	c /= pts.size()
	var rings := 10
	var n := pts.size()
	var verts := PackedVector3Array([on_head(c.x, c.y, out_by)])
	var norms := PackedVector3Array([_head_normal(c.x, c.y)])
	var idx := PackedInt32Array()
	for r in range(1, rings + 1):
		var f := float(r) / rings
		for q in pts:
			var p := c.lerp(q, f)
			verts.append(on_head(p.x, p.y, out_by))
			norms.append(_head_normal(p.x, p.y))
	# Winding: the outline runs clockwise on screen when its y (model, up) turns the drawing's over.
	# Winding by the outline's signed area (model x / y): clockwise on screen is a front face.
	var area := 0.0
	for k in n:
		area += pts[k].cross(pts[(k + 1) % n])
	var cw := area < 0.0
	for sgi in n:
		var i1 := 1 + sgi
		var i2 := 1 + (sgi + 1) % n
		if cw:
			idx.append_array([0, i1, i2])
		else:
			idx.append_array([0, i2, i1])
	for r in range(1, rings):
		for sgi in n:
			var a := 1 + (r - 1) * n + sgi
			var a2 := 1 + (r - 1) * n + (sgi + 1) % n
			if cw:
				idx.append_array([a, a + n, a2, a2, a + n, a2 + n])
			else:
				idx.append_array([a, a2, a + n, a + n, a2, a2 + n])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.name = part
	mi.mesh = mesh
	mi.material_override = mat
	parent.add_child(mi)


## A flat disc laid on the head's front at model x / y (its axis along the head's normal there).
static func _disc_on_head(parent: Node3D, part: String, xy: Vector2, r: float, out_by: float, mat: Material) -> void:
	_disc(parent, part, on_head(xy.x, xy.y, out_by), r, 0.001, mat)
	var d := parent.get_node(part) as Node3D
	var nrm := _head_normal(xy.x, xy.y)
	var up := nrm
	var side := Vector3.RIGHT
	var fwd := side.cross(up).normalized()
	side = up.cross(fwd).normalized()
	d.basis = Basis(side, up, fwd) * Basis.IDENTITY
