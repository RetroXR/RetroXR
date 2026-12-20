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
## Not modelled (no reference yet, docs/dev/2-xl.md): the back, the battery cover's exact place, the
## claws' plates (one block each).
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
const HEAD_AT := Vector3(0.0, (1070.0 - 278.0) * 0.00032, -0.01)
const HEAD_SIZE := Vector3(208.0 * 0.00032, 162.0 * 0.00032, 0.0475)
const HEAD_EXP := Vector2(0.8, 0.85)
## What is laid on the head's front, as drawn: [x0, x1, y0, y1] in drawing units (a rounded rectangle each).
const VISOR := [297.0, 644.0, 190.0, 395.0]
const BROW := [385.0, 556.0, 122.0, 196.0]
const MOUTH_PLATE := [362.0, 578.0, 338.0, 395.0]
## The deck keys' words: [word, drawing x].
const KEY_WORDS := {
	"StopButton": ["STOP", 363.5], "EjectButton": ["EJECT", 436.5], "RewindButton": ["REW.", 503.0],
	"PlayButton": ["PLAY", 578.5],
}

## The torso's front face and the door on it (the door's hinge is its bottom edge).
const TORSO_FRONT := 0.06
const DOOR_THICK := 0.006
## The door is a shallow tray: its face stands this far out of the chest when shut, the cassette lying in the gap
## between the chest and the face (behind the window), not sunk into the torso where nothing showed it.
const DOOR_DEPTH := 0.014
## How far the door swings out and down when open (from shut, about its bottom edge): past 45 degrees,
## so the cassette lying in it is in plain view and can be taken.
const DOOR_OPEN_DEG := 68.0
## Where the cassette's middle lies in the door's hinge frame, side A out.
const SEAT_IN_DOOR := Vector3(0.0, 0.0463, 0.0068)
## How it lies there: as authored, head edge down, its label upright through the window.
const SEAT_BASIS := Basis.IDENTITY

## The answer keys' middles across the base (drawing x 350 / 430.5 / 510.5 / 591).
const ANSWER_X := [350.0, 430.5, 510.5, 591.0]
## The deck keys on the chest, left to right. EJECT stands in the drawing's gap between STOP and REW:
## the drawing has no eject key and a reference of the real key is still to come (docs/dev/2-xl.md).
const DECK_KEYS := {
	"StopButton": [333.0, 403.0], "EjectButton": [407.0, 466.0], "RewindButton": [470.0, 536.0],
	"PlayButton": [544.0, 610.0],
}


static func X(x: float) -> float:
	return (x - MID_X) * S


static func Y(y: float) -> float:
	return (FLOOR_Y - y) * S


## Build the robot's body under `model` (a Node3D of the host's). Returns the parts the host drives:
##   door_hinge  Node3D   turns about its X axis (0 shut .. DOOR_OPEN_DEG open)
##   door_face   MeshInstance3D   the door's front, a press on it shuts / opens the door
##   eye_mat, mouth_mat   StandardMaterial3D   the lamps (emission energy is the lamp's level)
##   base_body   MeshInstance3D   the base's box (the battery bay is cut into its floor)
##   speaker     Node3D   where the voice comes from
##   keys        {name: MeshInstance3D}   each key's cap (deck keys, Answer1..4)
##   wheel       MeshInstance3D   the volume thumbwheel
static func build(model: Node3D) -> Dictionary:
	var out := {"keys": {}}
	var cream := _mat(CREAM, 0.55)
	var blue := _mat(BLUE, 0.4)
	var navy := _mat(NAVY, 0.15)
	var tan := _mat(TAN, 0.7)
	var dark := _mat(DARK, 0.9)

	# --- Base: centre deck, two pods, the recessed answer panel, the skirt (drawing y 848..1070).
	var base_w := X(828.0) - X(113.0)
	var base := _box(model, "BaseBody", Vector3(base_w, Y(848.0), 0.17), Vector3(0, Y(848.0) * 0.5, 0), cream)
	out["base_body"] = base
	_box(model, "Skirt", Vector3(base_w + 0.008, 0.012, 0.176), Vector3(0, 0.006, 0), cream)
	var panel_w := X(670.0) - X(271.0)
	_box(model, "AnswerPanel", Vector3(panel_w, Y(882.0) - Y(1011.0), 0.002),
		Vector3(0, (Y(882.0) + Y(1011.0)) * 0.5, 0.0851), tan)
	_answer_plate(model)
	for i in 4:
		var key := _box(model, "Answer%dCap" % (i + 1), Vector3(32.0 * S, 47.0 * S, 0.008),
			Vector3(X(ANSWER_X[i]), Y(942.0), 0.0872), blue)
		(out["keys"] as Dictionary)["Answer%d" % (i + 1)] = key
	# Pods: the sloped corner blocks under the claws.
	for side in [-1.0, 1.0]:
		_box(model, "Pod%s" % ("L" if side < 0 else "R"), Vector3(0.034, 0.012, 0.16),
			Vector3(side * (base_w * 0.5 - 0.017), Y(848.0) + 0.006, 0), cream)

	# --- Torso (drawing x 229..712, y 427..848), its dark well behind the door.
	var torso_w := X(712.0) - X(229.0)
	var torso_h := Y(427.0) - Y(848.0)
	_box(model, "Torso", Vector3(torso_w, torso_h, 0.12), Vector3(0, Y(848.0) + torso_h * 0.5, 0), cream)
	var door_w := X(704.0) - X(238.0)
	var door_h := Y(545.0) - Y(834.0)
	_box(model, "DoorWell", Vector3(door_w - 0.006, door_h - 0.004, 0.001),
		Vector3(0, Y(834.0) + door_h * 0.5, TORSO_FRONT + 0.0004), dark)

	# --- The door: hinged at its bottom edge, its window over the cassette's.
	var hinge := Node3D.new()
	hinge.name = "DoorHinge"
	hinge.position = Vector3(0, Y(834.0), TORSO_FRONT)
	model.add_child(hinge)
	out["door_hinge"] = hinge
	var win_w := X(567.5) - X(373.5)
	var win_h := 62.0 * S
	var win_mid := Y(691.0) - Y(834.0)     # the window's middle over the hinge (drawing y 660..722)
	var frame_parts := [
		# [name, size, centre] of the frame round the window
		["DoorBottom", Vector3(door_w, win_mid - win_h * 0.5, DOOR_THICK), Vector3(0, (win_mid - win_h * 0.5) * 0.5, 0)],
		["DoorTop", Vector3(door_w, door_h - win_mid - win_h * 0.5, DOOR_THICK),
			Vector3(0, (door_h + win_mid + win_h * 0.5) * 0.5, 0)],
		["DoorLeft", Vector3((door_w - win_w) * 0.5, win_h, DOOR_THICK), Vector3(-(door_w + win_w) * 0.25, win_mid, 0)],
		["DoorRight", Vector3((door_w - win_w) * 0.5, win_h, DOOR_THICK), Vector3((door_w + win_w) * 0.25, win_mid, 0)],
	]
	for p: Array in frame_parts:
		_box(hinge, p[0], p[1], p[2] + Vector3(0, 0, DOOR_DEPTH + DOOR_THICK * 0.5), blue)
	# The tray's floor (the hinge edge) and sides, closing the gap the cassette lies in.
	_box(hinge, "DoorFloor", Vector3(door_w, 0.004, DOOR_DEPTH), Vector3(0, 0.002, DOOR_DEPTH * 0.5), blue)
	for side in [-1.0, 1.0]:
		_box(hinge, "DoorSide%s" % ("L" if side < 0 else "R"), Vector3(0.004, door_h, DOOR_DEPTH),
			Vector3(side * (door_w * 0.5 - 0.002), door_h * 0.5, DOOR_DEPTH * 0.5), blue)
	var glass := _box(hinge, "DoorGlass", Vector3(win_w, win_h, 0.0015), Vector3(0, win_mid, DOOR_DEPTH + DOOR_THICK * 0.7),
		null)
	var gm := StandardMaterial3D.new()
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.albedo_color = Color(0.25, 0.3, 0.4, 0.28)
	gm.roughness = 0.05
	gm.metallic_specular = 0.9
	glass.material_override = gm
	# The door's face: the spring lid's grab box is fitted to it (shown by its outline only).
	var face := _box(hinge, "DoorFace", Vector3(door_w, door_h, DOOR_THICK),
		Vector3(0, door_h * 0.5, DOOR_DEPTH + DOOR_THICK * 0.5), null)
	face.visible = false
	out["door_face"] = face

	# --- Deck keys on the chest's top front edge, pressed down.
	for key_name: String in DECK_KEYS:
		var span: Array = DECK_KEYS[key_name]
		var w := (float(span[1]) - float(span[0])) * S
		var mid := X((float(span[0]) + float(span[1])) * 0.5)
		var cap := _box(model, key_name.replace("Button", "Cap"), Vector3(w - 0.001, 0.009, 0.022),
			Vector3(mid, Y(427.0) + 0.0045, TORSO_FRONT - 0.012), dark if key_name == "EjectButton" else blue)
		(out["keys"] as Dictionary)[key_name] = cap
	# Their words under them, printed as the drawing prints them (bold, 18 units, #122744, at its own x).
	for key_name: String in KEY_WORDS:
		var word: Array = KEY_WORDS[key_name]
		_print(model, key_name.replace("Button", "Word"), word[0], Vector2(word[1], 516.0), 18.0, INK,
			TORSO_FRONT + 0.0006)

	# --- Head (drawing x 262..678, y 116..440): an oval shell (a superellipsoid, HEAD_EXP), the navy visor, the blue
	# band over its brow and the cream mouth plate laid on its front, the eyes and mouth lamps on them.
	var head := MeshInstance3D.new()
	head.name = "Head"
	head.mesh = head_mesh()
	head.position = HEAD_AT
	head.material_override = cream
	model.add_child(head)
	_head_patch(model, "Visor", VISOR, 0.0012, navy)
	_head_patch(model, "Brow", BROW, 0.0018, blue)
	_head_patch(model, "MouthPlate", MOUTH_PLATE, 0.0026, cream)
	var eye_mat := _lamp_mat()
	var mouth_mat := _lamp_mat()
	out["eye_mat"] = eye_mat
	out["mouth_mat"] = mouth_mat
	for eye: Array in [["EyeL", 378.0], ["EyeR", 563.0]]:
		_lamp(model, eye[0], on_head(X(eye[1]), Y(272.0), 0.0012), 0.0085, eye_mat)
	_lamp(model, "Mouth", on_head(0.0, Y(385.0), 0.0026), 0.0075, mouth_mat)
	var speaker := Node3D.new()
	speaker.name = "Speaker"
	speaker.position = on_head(0.0, Y(385.0), -0.01)
	model.add_child(speaker)
	out["speaker"] = speaker
	# Ears: blue drums on the head's sides (drawing x 212..293, y 176..386).
	for side in [-1.0, 1.0]:
		var ear := MeshInstance3D.new()
		ear.name = "Ear%s" % ("L" if side < 0 else "R")
		var cm := CylinderMesh.new()
		cm.top_radius = 0.021
		cm.bottom_radius = 0.021
		cm.height = 0.016
		ear.mesh = cm
		ear.rotation = Vector3(0, 0, PI * 0.5)
		ear.position = Vector3(side * (HEAD_SIZE.x + 0.006), Y(281.0), HEAD_AT.z)
		ear.material_override = blue
		model.add_child(ear)
	# Handle over the head (drawing y 29..184), its posts down into the ears.
	var post_x := HEAD_SIZE.x + 0.006
	var hw := post_x * 2.0 + 0.012
	_box(model, "HandleTop", Vector3(hw, 0.012, 0.022), Vector3(0, Y(29.0) - 0.006, HEAD_AT.z), cream)
	for side in [-1.0, 1.0]:
		_box(model, "HandlePost%s" % ("L" if side < 0 else "R"), Vector3(0.012, Y(29.0) - Y(281.0), 0.022),
			Vector3(side * post_x, (Y(29.0) + Y(281.0)) * 0.5, HEAD_AT.z), cream)

	# --- Arms: shoulder, elbow, the claw resting on its pod (drawing: arm x 29..250, claws y 723..839).
	for side in [-1.0, 1.0]:
		var shoulder := Vector3(side * (torso_w * 0.5 + 0.008), Y(470.0), 0.0)
		var elbow := Vector3(side * (X(470.5) - X(40.0)), Y(620.0), 0.015)
		var hand := Vector3(side * (X(470.5) - X(158.0)), Y(800.0), 0.045)
		_limb(model, "UpperArm%s" % ("L" if side < 0 else "R"), shoulder, elbow, 0.016, cream)
		_limb(model, "Forearm%s" % ("L" if side < 0 else "R"), elbow, hand, 0.014, cream)
		_box(model, "Band%s" % ("L" if side < 0 else "R"), Vector3(0.032, 0.012, 0.032), elbow, blue)
		_box(model, "Claw%s" % ("L" if side < 0 else "R"), Vector3(0.03, 0.03, 0.018),
			hand + Vector3(0, -0.012, 0.004), cream)

	# --- Volume thumbwheel out of the torso's right side (drawing x 628..736, y 583..689).
	var wheel := MeshInstance3D.new()
	wheel.name = "VolumeWheel"
	var wm := CylinderMesh.new()
	wm.top_radius = 0.017
	wm.bottom_radius = 0.017
	wm.height = 0.005
	wheel.mesh = wm
	wheel.rotation = Vector3(PI * 0.5, 0, 0)    # its axis along the pivot's Z
	wheel.material_override = _mat(WHITE, 0.5)
	out["wheel"] = wheel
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
	var mid := Vector2(X((rect[0] + rect[1]) * 0.5), Y((rect[2] + rect[3]) * 0.5))
	var half := Vector2((rect[1] - rect[0]) * 0.5 * S, (rect[3] - rect[2]) * 0.5 * S)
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
		_print(model, "PlateTop" + n, ["QUESTION", "A", "B", "C"][i], Vector2(cx, 907.0), 13.5, PLATE_YELLOW, z + 0.0016)
		_print(model, "PlateWord" + n, ["YES", "NO", "TRUE", "FALSE"][i], Vector2(cx, 971.5), 13.0, WHITE, z + 0.0011)


## A flat pill (a box between two round ends) over drawing x0..x1, y0..y1, its face at `z`.
static func _pill(parent: Node3D, part: String, x0: float, x1: float, y0: float, y1: float, z: float, depth: float,
		mat: Material) -> void:
	var r := (y1 - y0) * 0.5
	var y := Y((y0 + y1) * 0.5)
	_box(parent, part, Vector3((x1 - x0 - 2.0 * r) * S, (y1 - y0) * S, depth), Vector3(X((x0 + x1) * 0.5), y, z), mat)
	_disc(parent, part + "L", Vector3(X(x0 + r), y, z), r * S, depth, mat)
	_disc(parent, part + "R", Vector3(X(x1 - r), y, z), r * S, depth, mat)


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


## Where the PHONES jack's mouth is (the base's right pod, on its front).
static func phones_at() -> Vector3:
	return Vector3(X(470.5) - X(380.0) + 0.012, 0.045, 0.0852)


## Where the volume wheel's axis is (the torso's right side, the wheel half out of it).
static func wheel_at() -> Vector3:
	return Vector3((X(712.0) - X(229.0)) * 0.5 + 0.001, Y(636.0), 0.02)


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
	var head := AABB(HEAD_AT - HEAD_SIZE, HEAD_SIZE * 2.0 + Vector3(0, 0, 0.004))
	var ears_x := HEAD_SIZE.x + 0.014
	var hw := (HEAD_SIZE.x + 0.006) * 2.0 + 0.012
	var boxes: Array[AABB] = [
		AABB(Vector3(-base_w * 0.5, 0.0, -0.088), Vector3(base_w, Y(848.0), 0.173)),
		AABB(Vector3(-torso_w * 0.5, Y(848.0), -0.06), Vector3(torso_w, torso_h, 0.06 + TORSO_FRONT)),
		head,
		AABB(Vector3(-ears_x, Y(281.0) - 0.021, HEAD_AT.z - 0.021), Vector3(ears_x * 2.0, 0.042, 0.042)),
		AABB(Vector3(-hw * 0.5, Y(184.0), HEAD_AT.z - 0.011), Vector3(hw, Y(29.0) - Y(184.0), 0.022)),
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


static func _lamp_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.35, 0.05, 0.05)
	m.emission_enabled = true
	m.emission = LAMP_RED
	m.emission_energy_multiplier = 0.0
	m.roughness = 0.2
	return m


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


static func _lamp(parent: Node3D, part: String, at: Vector3, r: float, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = part
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 16
	sm.rings = 8
	mi.mesh = sm
	mi.scale = Vector3(1, 1, 0.45)
	mi.position = at
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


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
