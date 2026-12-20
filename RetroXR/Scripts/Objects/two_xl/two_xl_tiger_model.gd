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
## How it lies there: HEAD EDGE UP (half a turn about the door's normal). The 2-XL cassettes' labels are printed to
## be read that way (the player's photos of them: the title reads upright with the openings at the top), so the
## door holds every cassette so, and its label reads through the window.
const SEAT_BASIS := Basis(Vector3(0, 0, 1), PI)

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
	_box(model, "AnswerPill", Vector3(panel_w * 0.86, 0.008, 0.001), Vector3(0, Y(890.0), 0.0862), navy)
	for i in 4:
		var key := _box(model, "Answer%dCap" % (i + 1), Vector3(36.0 * S, 49.0 * S, 0.008),
			Vector3(X(ANSWER_X[i]), Y(942.5), 0.0872), blue)
		(out["keys"] as Dictionary)["Answer%d" % (i + 1)] = key
	_labels(model, ["QUESTION", "A", "B", "C"], Y(890.0), 0.0864, Color(0.95, 0.95, 0.95), 26)
	_labels(model, ["YES", "NO", "TRUE", "FALSE"], Y(985.0), 0.0864, NAVY, 26)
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
	# The press target: the door's whole face (shown by its outline only).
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
	var key_words := {"StopButton": "STOP", "EjectButton": "EJECT", "RewindButton": "REW.", "PlayButton": "PLAY"}
	for key_name: String in DECK_KEYS:
		var span: Array = DECK_KEYS[key_name]
		var lbl := Label3D.new()
		lbl.name = key_name.replace("Button", "Word")
		lbl.text = key_words[key_name]
		lbl.font_size = 22
		lbl.pixel_size = 0.00012
		lbl.modulate = NAVY
		lbl.outline_size = 0
		lbl.position = Vector3(X((float(span[0]) + float(span[1])) * 0.5), Y(500.0), TORSO_FRONT + 0.0006)
		model.add_child(lbl)

	# --- Head (drawing x 240..690, y 110..440): a box under a low dome, the navy visor, eyes and mouth.
	var head_w := X(690.0) - X(240.0)
	var head_z := -0.01
	var head_d := 0.095
	_box(model, "Head", Vector3(head_w, 0.08, head_d), Vector3(0, Y(440.0) + 0.04, head_z), cream)
	var dome := MeshInstance3D.new()
	dome.name = "Dome"
	var sm := SphereMesh.new()
	sm.radius = head_w * 0.5
	sm.height = 0.06
	sm.is_hemisphere = true
	dome.mesh = sm
	dome.scale = Vector3(1.0, 1.0, head_d / head_w)
	dome.position = Vector3(0, Y(440.0) + 0.08, head_z)
	dome.material_override = cream
	model.add_child(dome)
	var visor_w := X(644.0) - X(297.0)
	var visor_h := Y(190.0) - Y(395.0)
	var face_z := head_z + head_d * 0.5
	_box(model, "Visor", Vector3(visor_w, visor_h, 0.004), Vector3(0, (Y(190.0) + Y(395.0)) * 0.5, face_z + 0.002), navy)
	var eye_mat := _lamp_mat()
	var mouth_mat := _lamp_mat()
	out["eye_mat"] = eye_mat
	out["mouth_mat"] = mouth_mat
	for eye: Array in [["EyeL", 378.0], ["EyeR", 563.0]]:
		_lamp(model, eye[0], Vector3(X(eye[1]), Y(272.0), face_z + 0.0045), 0.0085, eye_mat)
	_lamp(model, "Mouth", Vector3(0.0, Y(385.0), face_z + 0.0045), 0.0075, mouth_mat)
	var speaker := Node3D.new()
	speaker.name = "Speaker"
	speaker.position = Vector3(0.0, Y(385.0), face_z - 0.01)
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
		ear.position = Vector3(side * (head_w * 0.5 + 0.006), Y(281.0), head_z)
		ear.material_override = blue
		model.add_child(ear)
	# Handle over the head (drawing x 242..698, y 29..184).
	var hw := X(698.0) - X(242.0)
	_box(model, "HandleTop", Vector3(hw, 0.012, 0.022), Vector3(0, Y(29.0) - 0.006, head_z), cream)
	for side in [-1.0, 1.0]:
		_box(model, "HandlePost%s" % ("L" if side < 0 else "R"), Vector3(0.012, Y(29.0) - Y(184.0), 0.022),
			Vector3(side * (hw * 0.5 - 0.006), (Y(29.0) + Y(184.0)) * 0.5, head_z), cream)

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
	var head_w := X(690.0) - X(240.0)
	var head_z := -0.01
	var head_d := 0.095
	var head_top := Y(440.0) + 0.08 + 0.03
	var hw := X(698.0) - X(242.0)
	var boxes: Array[AABB] = [
		AABB(Vector3(-base_w * 0.5, 0.0, -0.088), Vector3(base_w, Y(848.0), 0.173)),
		AABB(Vector3(-torso_w * 0.5, Y(848.0), -0.06), Vector3(torso_w, torso_h, 0.06 + TORSO_FRONT)),
		AABB(Vector3(-head_w * 0.5, Y(440.0), head_z - head_d * 0.5), Vector3(head_w, head_top - Y(440.0), head_d)),
		AABB(Vector3(-head_w * 0.5 - 0.014, Y(281.0) - 0.021, head_z - 0.021), Vector3(head_w + 0.028, 0.042, 0.042)),
		AABB(Vector3(-hw * 0.5, Y(184.0), head_z - 0.011), Vector3(hw, Y(29.0) - Y(184.0), 0.022)),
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


static func _labels(parent: Node3D, words: Array, y: float, z: float, color: Color, size: int) -> void:
	for i in words.size():
		var lbl := Label3D.new()
		lbl.name = "Word_%s" % str(words[i]).to_lower()
		lbl.text = str(words[i])
		lbl.font_size = size
		lbl.pixel_size = 0.0001
		lbl.modulate = color
		lbl.outline_size = 0
		lbl.position = Vector3(X(ANSWER_X[i]), y, z)
		parent.add_child(lbl)
