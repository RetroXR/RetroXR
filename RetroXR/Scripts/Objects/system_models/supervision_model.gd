## RetroSystemModelSupervision -- the Watara Supervision (1992; 160 x 160, four AA cells): the 9205, whose screen half bends
## up on a rubber neck and stands on two legs of its own, and the flat GB-2000. `look` says which.
##
## The shells are SupervisionShellBody's; everything on them is RetroSystemModelShellHandheld's. What is here is the numbers and
## the neck. Sizes and places are RetroXR-models watara/supervision/console's (README.md: photographs, no unit measured).
##
## The keys go to the core (potator) as an ordinary pad's: the cross, A, B, SELECT and START.
class_name RetroSystemModelSupervision
extends RetroSystemModelShellHandheld

const SegmentLcd := preload("res://Scripts/Objects/system_models/segment_lcd.gd")
const BEND := "bend"
const FLAT := "flat"
const NECK_FOLDS := 5
const NECK_MAX := 30.0             # as far as the 9205's neck is seen bent
const STAND_MAX := 70.0

const KEYS := [
	["ButtonA", ControllerBindings.JOYPAD_A, 1.4], ["ButtonB", ControllerBindings.JOYPAD_B, 1.4],
	["Select", ControllerBindings.JOYPAD_SELECT, 1.2], ["Start", ControllerBindings.JOYPAD_START, 1.2],
]
const PADS := [
	["PadUp", ControllerBindings.JOYPAD_UP, 1.4], ["PadDown", ControllerBindings.JOYPAD_DOWN, 1.4],
	["PadLeft", ControllerBindings.JOYPAD_LEFT, 1.4], ["PadRight", ControllerBindings.JOYPAD_RIGHT, 1.4],
]

@export var look := BEND

var _neck: VRHinge = null
var _head: Node3D = null
var _folds: Array = []             # [pivot, its share of the bend]
var _stands: Array = []            # VRHinge
var _posed := NAN


## A hinge whose wheel rolls it toward its far end first.
class Opening extends VRHinge:
	func _open_toward_max() -> bool:
		return true


func _init() -> void:
	cart_size = MediaDimensions.cart_size("supervision")
	_reflective_lcd = true         # no light of its own
	_lcd_shader = SegmentLcd.GLOWING
	_lcd_shader_lit = SegmentLcd.LIT


## The core draws black and grays on pure white: its white is the bare panel. (The TV-Link's picture is not drawn by this.)
func _apply_screen_params(mat: ShaderMaterial) -> void:
	super(mat)
	SegmentLcd.paint(mat, _screen_off_material)


func spec() -> Dictionary:
	var out := {
		"presses": KEYS.duplicate(), "volume": ["VolumeWheel", 1.0, 9.0], "jacks": {"DCPort": Vector3.LEFT},
		"power": {"way": 1.0, "travel": 3.1, "out": 3.0}, "cart": [29.2, 2.2],
		"covers": {"BatteryDoor": ["supervision_battery_cover", Vector3.FORWARD]},
	}
	if look == FLAT:
		out.merge(_flat_spec(), true)
		(out["presses"] as Array).append_array(PADS)
	else:
		out.merge(_bend_spec(), true)
		out["covers"]["CommCover"] = ["supervision_comm_cover", Vector3.RIGHT]
	return out


func _bend_spec() -> Dictionary:
	var base := UnitBody.rrect(-53.9, 53.9, -152.7, -64.9, [36.0, 36.0, 2.8, 2.8], 3)
	var body := [["Base", base, -4.4, 11.9], ["Head", UnitBody.rrect(-61.1, 61.1, -51.6, 50.6, [9.0, 9.0, 9.0, 9.0], 2), -9.1, 13.0],
		["Head", quad(-61.1, -29.0, -50.0, 48.0), -21.0, -9.1], ["Head", quad(29.0, 61.1, -50.0, 48.0), -21.0, -9.1],
		["Head", quad(-29.0, 29.0, -50.0, -7.6), -21.0, -9.1], ["Neck3", quad(-46.0, 46.0, -6.7, 6.7), -12.0, 12.0],
		["Base", quad(-53.9, -29.6, -125.0, -64.9), -19.0, -4.4], ["Base", quad(29.6, 53.9, -125.0, -64.9), -19.0, -4.4],
		["Base", quad(-29.6, 29.6, -152.7, -139.1), -19.0, -4.4], ["Base", quad(-29.6, 29.6, -81.5, -64.9), -19.0, -4.4],
		["KickstandL", quad(-4.3, 4.3, -28.0, 1.4), -1.1, 1.1], ["KickstandR", quad(-4.3, 4.3, -28.0, 1.4), -1.1, 1.1]]
	return {"body": "supervision_bend", "dpad": "DPad", "contrast": ["ContrastWheel", -1.0, 7.7], "opens": 16.4,
		"pieces": _on_head(body), "pointer": _on_head(body.slice(0, 10)),
		"cable": ["Base", Vector3(53.9, -100.0, -4.0), Vector3.RIGHT], "grip": [53.9, -104.0]}


## The head's rows above are in the head's own numbers (0 at its middle); its mesh is drawn from the neck's middle.
func _on_head(rows: Array) -> Array:
	var out := []
	for row: Array in rows:
		var moved := row.duplicate()
		if row[0] == "Head":
			var at := PackedVector2Array()
			for p: Vector2 in row[1]:
				at.append(p + Vector2(0.0, 58.25))
			moved = [row[0], at, float(row[2]) + 3.0, float(row[3]) + 3.0]
		out.append(moved)
	return out


func _flat_spec() -> Dictionary:
	var body := [["Base", UnitBody.rrect(-47.9, 47.9, -116.6, 51.0, [11.0, 11.0, 3.5, 3.5], 2), -3.4, 12.7],
		["Base", quad(-47.9, -29.6, -108.0, 49.0), -20.3, -3.4], ["Base", quad(29.6, 47.9, -108.0, 49.0), -20.3, -3.4],
		["Base", quad(-29.6, 29.6, -116.6, -109.0), -18.0, -3.4], ["Base", quad(-29.6, 29.6, -51.4, -6.7), -20.3, -3.4]]
	return {"body": "supervision_flat", "covers": {"BatteryDoor": ["supervision_flat_battery_cover", Vector3.FORWARD]}, "contrast": ["ContrastWheel", -1.0, 9.0], "opens": 20.7,
		"power": {"way": 1.0, "travel": 3.4, "out": 3.0}, "pieces": body, "pointer": body,
		"cable": ["Base", Vector3(39.0, 51.0, -3.0), Vector3.UP], "grip": [47.9, -70.0]}


func _on_shell_ready() -> void:
	super()
	_build_neck()


# ── the neck and the legs ──

func _build_neck() -> void:
	_head = _part("HeadPivot")
	if look != BEND or _head == null:
		return
	for k in NECK_FOLDS:
		var fold := _part("Neck%dPivot" % (k + 1))
		if fold != null:
			_folds.append([fold, float(k + 1) / float(NECK_FOLDS + 1)])
	# Taken by the frame above the screen, and turned about the neck.
	_neck = _hinge(_head, _head, "NeckHinge", NECK_MAX, Vector3(0.0, 104.5, 8.0), Vector3(96.0, 9.0, 18.0), 5.0)
	for side: String in ["KickstandL", "KickstandR"]:
		var leg := _part(side + "Pivot")
		if leg != null:
			_stands.append(_hinge(leg, leg, side + "Hinge", STAND_MAX, Vector3(0.0, -22.0, 0.0), Vector3(10.0, 14.0, 6.0), 10.0))


func _hinge(on: Node3D, turns: Node3D, hinge_name: String, most: float, at: Vector3, box: Vector3, step: float) -> VRHinge:
	var hinge := Opening.new()
	hinge.name = hinge_name
	hinge.target = turns
	hinge.min_deg = 0.0
	hinge.max_deg = most
	hinge.engage_radius = 0.02
	hinge.box_engages = true
	hinge.wheel_step_deg = step
	hinge.add_child(_touch_box(box * MM))
	on.add_child(hinge)
	hinge.position = at * MM
	return hinge


## How far the screen half is bent up, in degrees; 0 for the flat one.
func neck_deg() -> float:
	return rad_to_deg(_head.rotation.x) if _neck != null else 0.0


func set_neck_deg(deg: float) -> void:
	if _neck != null:
		_neck.set_rotation_deg_no_signal(clampf(deg, 0.0, NECK_MAX))
		_pose_neck()


func _process(delta: float) -> void:
	super(delta)
	_pose_neck()


## The folds share the bend out between the halves; what is built on the case follows. Nothing while nothing has turned.
func _pose_neck() -> void:
	if _neck == null:
		return
	var turned := _head.rotation.x
	for stand: VRHinge in _stands:
		turned += stand.target.rotation.x * 16.0
	if turned == _posed:
		return
	_posed = turned
	for e: Array in _folds:
		(e[0] as Node3D).rotation.x = _head.rotation.x * float(e[1])
	_case_moved()


func menu_rows() -> Array:
	var out := super()
	if _neck != null:
		out.append({"id": "neck", "label": "Screen angle", "value": roundf(neck_deg()), "min": 0.0, "max": NECK_MAX,
			"step": 1.0, "format": "%d"})
	return out


func set_menu_row(id: String, value: Variant) -> void:
	super(id, value)
	if id == "neck":
		set_neck_deg(float(value))
