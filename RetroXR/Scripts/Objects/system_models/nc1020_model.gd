## RetroSystemModelNC1020 — the Wenquxing NC1020, a pocket electronic dictionary that shuts like a book.
## docs/dev/nc1020.md.
##
## THE KEYS are the core's keyboard (WQXEmu, a key at a time as RETROK codes): KEYS says which. The core has no key for
## Say, Hour and the five on the lid's outside, so those give under a finger and send nothing. ON/OFF is the machine's
## power, both ways; a bound keyboard's F12 and Delete, which the core takes for it, do the same.
##
## THE LID turns on the back edge. Its hinge's own angle is 180 shut, 55 as the shell is modeled, 49 against its stop.
## Shut, no key is in reach. In its pouch (a ConsoleStand's row) the lid is shut and stays shut.
##
## THE POWER is a rechargeable cell inside, which nothing opens, and the adapter's jack in the left side.
class_name RetroSystemModelNC1020
extends RetroSystemModelPocketDevice

const SegmentLcd := preload("res://Scripts/Objects/system_models/segment_lcd.gd")
const HINGE := Vector3(0, 32.7, 6.9)
## The lid as it is modeled is open this far, and stops a little farther.
const OPEN := 125.0
const OPEN_MOST := 131.0
## No key is in reach until the lid is open this far.
const REACH_OPEN := 30.0
const LATCH_TRAVEL := 0.0017
## The lid's own directions, open as modeled: up its face, and out of the screen.
const UP := Vector3(0, 0.573576, 0.819152)
const OUT := Vector3(0, -0.819152, 0.573576)

const WHITE := Color(0.82, 0.82, 0.8)
const BLUE := Color(0.05, 0.14, 0.45)
const PALE := Color(0.36, 0.47, 0.74)
const PANEL := Color(0.72, 0.73, 0.74)

## name, x, y (mm), the key it is (RETROK_*, -1: none), what its legend says, its RetroPad button, a keyboard's other
## keys for it. The core makes the digits of the letters under them: 1 to 9 are B N M G H J T Y U.
const KEYS := [
	["Say", -42.05, 4.47, -1, "Say", -1, []], ["Hour", -32.706, 4.47, -1, "Hour", -1, []],
	["EnCn", -14.018, 4.47, 286, "E/C", -1, []], ["Card", -4.674, 4.47, 287, "Card", -1, []],
	["Calc", 4.67, 4.47, 288, "Calc", -1, []], ["Plan", 14.014, 4.47, 289, "Plan", -1, []],
	["Quiz", 23.358, 4.47, 290, "Quiz", -1, []],
	["Time", 32.702, 4.47, 291, "Time", ControllerBindings.JOYPAD_START, []],
	["Net", 42.046, 4.47, 292, "Net", ControllerBindings.JOYPAD_SELECT, []],
	["Q", -42.05, -3.74, 113, "Q", -1, []], ["W", -32.706, -3.74, 119, "W", -1, []],
	["E", -23.362, -3.74, 101, "E", -1, []], ["R", -14.018, -3.74, 114, "R", -1, []],
	["T", -4.674, -3.74, 116, "T 7", -1, [55]], ["Y", 4.67, -3.74, 121, "Y 8", -1, [56]],
	["U", 14.014, -3.74, 117, "U 9", -1, [57]], ["I", 23.358, -3.74, 105, "I", -1, []],
	["O", 32.702, -3.74, 111, "O", -1, []], ["P", 42.046, -3.74, 112, "P", -1, []],
	["A", -42.05, -12.0, 97, "A", -1, []], ["S", -32.706, -12.0, 115, "S", -1, []],
	["D", -23.362, -12.0, 100, "D", -1, []], ["F", -14.018, -12.0, 102, "F", -1, []],
	["G", -4.674, -12.0, 103, "G 4", -1, [52]], ["H", 4.67, -12.0, 104, "H 5", -1, [53]],
	["J", 14.014, -12.0, 106, "J 6", -1, [54]], ["K", 23.358, -12.0, 107, "K", -1, []],
	["L", 32.702, -12.0, 108, "L", -1, []],
	["Enter", 42.046, -12.0, 13, "Enter", ControllerBindings.JOYPAD_A, [271]],
	["Z", -42.05, -20.34, 122, "Z", -1, []], ["X", -32.706, -20.34, 120, "X", -1, []],
	["C", -23.362, -20.34, 99, "C", -1, []], ["V", -14.018, -20.34, 118, "V", -1, []],
	["B", -4.674, -20.34, 98, "B 1", -1, [49]], ["N", 4.67, -20.34, 110, "N 2", -1, [50]],
	["M", 14.014, -20.34, 109, "M 3", -1, [51]],
	["PgUp", 23.358, -20.34, 280, "PgUp", ControllerBindings.JOYPAD_L, []],
	["Up", 32.702, -20.34, 273, "▲", ControllerBindings.JOYPAD_UP, []],
	["PgDn", 42.046, -20.34, 281, "PgDn", ControllerBindings.JOYPAD_R, []],
	["Help", -42.05, -28.6, 91, "Help", -1, []], ["Mode", -32.706, -28.6, 93, "Shift", -1, [303, 304]],
	["IME", -23.362, -28.6, 92, "IME", -1, []],
	["Esc", -14.018, -28.6, 27, "Esc", ControllerBindings.JOYPAD_B, []],
	["0", -4.674, -28.6, 48, "0", -1, []], ["Dot", 4.67, -28.6, 46, ".", -1, []],
	["Space", 14.014, -28.6, 32, "Space", -1, []],
	["Left", 23.358, -28.6, 276, "◀", ControllerBindings.JOYPAD_LEFT, []],
	["Down", 32.702, -28.6, 274, "▼", ControllerBindings.JOYPAD_DOWN, []],
	["Right", 42.046, -28.6, 275, "▶", ControllerBindings.JOYPAD_RIGHT, []],
]
## On the lid: name, its middle in the lid's pivot's frame (mm, open as modeled), its key, legend, RetroPad button, other
## keys, and whether it is on the outside.
const LID_KEYS := [
	["F1", Vector3(43.3, 34.324, 46.405), 282, "F1", ControllerBindings.JOYPAD_X, [], false],
	["F2", Vector3(43.3, 29.56, 39.61), 283, "F2", -1, [8], false],
	["F3", Vector3(43.3, 24.8, 32.81), 284, "F3", -1, [], false],
	["F4", Vector3(43.3, 20.04, 26.01), 285, "F4", ControllerBindings.JOYPAD_Y, [], false],
	["OnOff", Vector3(43.05, 10.06, 11.75), -1, "ON/OFF", -1, [], false],
	["Hot1", Vector3(44.95, 10.33, 4.12), -1, "", -1, [], true],
	["Hot2", Vector3(44.65, 15.61, 11.66), -1, "", -1, [], true],
	["Hot3", Vector3(43.0, 23.75, 23.29), -1, "", -1, [], true],
	["Hot4", Vector3(44.6, 31.9, 34.92), -1, "", -1, [], true],
	["Hot5", Vector3(44.95, 37.17, 42.46), -1, "", -1, [], true],
]
## RETROK_F12 and RETROK_DELETE: ON/OFF to the core.
const POWER_CODES := [293, 127]

var _driver: Node3D = null
var _hinge: VRHinge = null
var _latch: Node3D = null
var _latch_rest := Vector3.ZERO
var _posed := INF
var _lid_shapes: Array = []      # [CollisionShape3D, the body it is on]


func _init() -> void:
	rest_box = AABB(Vector3(-0.0495, -0.0357, 0.0), Vector3(0.099, 0.0714, 0.0099))
	picture_size = Vector2(0.0545, 0.0273)
	picture_pose = Transform3D(Basis(Vector3.RIGHT, UP, OUT), Vector3(-0.00605, 0.02701, 0.03413))
	key_reach = 0.004
	panel_look = paint(Color(0.42, 0.48, 0.37), 0.5)
	_reflective_lcd = true
	_lcd_shader = SegmentLcd.GLOWING
	_lcd_shader_lit = SegmentLcd.LIT


## The core draws black on pure white: its white is the glass, as the panel is with nothing on it.
func _apply_screen_params(mat: ShaderMaterial) -> void:
	super(mat)
	SegmentLcd.paint(mat, _screen_off_material)


## A point of the shell with its lid shut (mm) in the lid's pivot's frame, meters.
static func shut_point(at: Vector3) -> Vector3:
	return Basis(Vector3.RIGHT, deg_to_rad(-OPEN)) * ((at - HINGE) * 0.001)


func _key_rows() -> Array:
	var out := []
	for row: Array in KEYS:
		out.append(["Key_%sPivot" % row[0], {"code": row[3], "pad": row[5], "also": row[6], "travel": 0.0007}])
	for row: Array in LID_KEYS:
		var action := {"code": row[2], "pad": row[4], "also": row[5], "travel": 0.0006, "up": UP,
			"axis": OUT if row[6] else -OUT}
		if row[0] == "OnOff":
			action["act"] = "power"
		out.append(["%sPivot" % row[0], action])
	return out


func _build_stand_in() -> Node3D:
	var root := Node3D.new()
	var white := paint(WHITE)
	var blue := paint(BLUE, 0.45)
	var pale := paint(PALE)
	var dark := paint(Color(0.05, 0.05, 0.055))
	var base := Node3D.new()
	base.name = "Base"
	root.add_child(base)
	block(base, "Tray", Vector3(-49.5, -35.7, 0), Vector3(49.5, 35.7, 4.0), white)
	block(base, "Deck", Vector3(-49.0, -35.2, 4.0), Vector3(49.0, 29.4, 5.8), paint(PANEL, 0.4))
	block(base, "Barrel", Vector3(-30, 30, 4.0), Vector3(30, 35.4, 9.9), blue)
	var keycap := cap_mesh(Vector3(6.7, 5.5, 2.1), -0.05)
	var hot := cap_mesh(Vector3(6.7, 3.9, 2.1), -0.05)
	var ink := Color(0.1, 0.11, 0.14)
	for row: Array in KEYS:
		var top_row: bool = row[2] > 0.0
		cap(root, "Key_" + str(row[0]), Vector3(row[1], row[2], 6.8), hot if top_row else keycap,
			pale if top_row else white, row[4], ink)
	# The lid, drawn shut and turned open.
	var lid := Node3D.new()
	lid.name = "LidPivot"
	lid.position = HINGE * 0.001
	root.add_child(lid)
	_lid_part(lid, "Lid", Vector3(-49.4, -35.7, 9.0), Vector3(49.4, 29.0, 13.0), blue)
	_lid_part(lid, "Face", Vector3(-47.8, -34.0, 8.6), Vector3(47.8, 27.0, 9.0), paint(PANEL, 0.4))
	_lid_part(lid, "Screen", Vector3(-33.3, -24.4, 8.45), Vector3(21.2, 2.9, 8.7), panel_look)
	var inner := cap_mesh(Vector3(5.1, 2.6, 1.6), 0.2)
	var round_one := cap_mesh(Vector3(5.6, 4.6, 1.6), 0.2)
	var outer := cap_mesh(Vector3(4.5, 5.0, 1.5), 0.1)
	for row: Array in LID_KEYS:
		var outside: bool = row[6]
		var turn := Basis(Vector3.LEFT, UP, -OUT) if outside else Basis(Vector3.RIGHT, UP, OUT)
		cap(lid, row[0], row[1], outer if outside else (round_one if row[0] == "OnOff" else inner), pale, row[3], ink, 0.0,
			turn)
	var latch := Node3D.new()
	latch.name = "LatchPivot"
	latch.position = Vector3(0, 0.041055, 0.054754)
	lid.add_child(latch)
	var slide := MeshInstance3D.new()
	slide.name = "Latch"
	slide.mesh = cap_mesh(Vector3(14.5, 2.0, 4.2), 0.0)
	slide.material_override = dark
	slide.basis = Basis(Vector3.RIGHT, UP, OUT)
	latch.add_child(slide)
	marker(root, "LinkPort", Vector3(-49.5, 23.7, 2.4))
	marker(root, "DCPort", Vector3(-49.5, 10.6, 2.4))
	return root


## A box of the shut lid (mm), as it stands with the lid open.
static func _lid_part(lid: Node3D, part: String, lo: Vector3, hi: Vector3, look: Material) -> void:
	var box := BoxMesh.new()
	box.size = (hi - lo) * 0.001
	var st := SurfaceTool.new()
	st.append_from(box, 0, Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-OPEN)), shut_point((lo + hi) * 0.5)))
	var mi := MeshInstance3D.new()
	mi.name = part
	mi.mesh = st.commit()
	mi.material_override = look
	lid.add_child(mi)


func _on_shell_ready() -> void:
	super()
	var link := _part("LinkPort")
	var jack := _part("DCPort")
	_add_port(LINK_PORT, "LinkPort", &"nc1020_link_plug", link.position if link != null else Vector3(-0.0495, 0.0237, 0.0039),
		Vector3.LEFT, Vector3.FORWARD)     # a plug sits half a turn round: its cord goes toward the hinge, clear of the adapter's
	_add_port(DC_PORT, "DcInPort", &"eiaj_01", jack.position if jack != null else Vector3(-0.0495, 0.0106, 0.0039),
		Vector3.LEFT)
	_latch = _part("LatchPivot")
	if _latch != null:
		_latch_rest = _latch.position
	_build_hinge()


# ── the lid ──

func _build_hinge() -> void:
	var lid := _part("LidPivot")
	if lid == null:
		return
	_driver = Node3D.new()
	_driver.name = "LidDriver"
	lid.get_parent().add_child(_driver)
	_driver.position = lid.position
	_hinge = VRHinge.new()
	_hinge.name = "LidHinge"
	_hinge.target = _driver
	_hinge.min_deg = 180.0 - OPEN_MOST
	_hinge.max_deg = 180.0
	_hinge.engage_radius = 0.03
	_hinge.box_engages = true
	# Its grip is the lid's free edge.
	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	col.shape = BoxShape3D.new()
	(col.shape as BoxShape3D).size = Vector3(0.096, 0.007, 0.0065)
	_hinge.add_child(col)
	lid.add_child(_hinge)
	_hinge.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-OPEN)), shut_point(Vector3(0, -34.2, 10.8)))
	set_lid_angle_deg(OPEN)


func _process(delta: float) -> void:
	super(delta)
	_pose_lid()


func _pose_lid() -> void:
	if _driver == null or is_equal_approx(_driver.rotation.x, _posed):
		return
	_posed = _driver.rotation.x
	var open := get_lid_angle_deg()
	_part("LidPivot").rotation.x = deg_to_rad(OPEN - open)
	# The latch is pushed aside for the lid to come away, and springs back.
	if _latch != null:
		_latch.position = _latch_rest + Vector3.RIGHT * LATCH_TRAVEL \
			* clampf(open / 1.5, 0.0, 1.0) * clampf((12.0 - open) / 4.0, 0.0, 1.0)
	for e: Array in _lid_shapes:
		_follow_lid(e[0], e[1])
	set_keys_live(open > REACH_OPEN and not in_case())


## How far open, in degrees: 0 shut, 125 as it is used, 131 against its stop.
func get_lid_angle_deg() -> float:
	return 180.0 - rad_to_deg(_driver.rotation.x) if _driver != null else -1.0


func set_lid_angle_deg(open_deg: float) -> void:
	if _hinge == null:
		return
	_hinge.set_rotation_deg_no_signal(180.0 - clampf(0.0 if in_case() else open_deg, 0.0, OPEN_MOST))
	_pose_lid()


## In the pouch it is shut, and there is no room to open it.
func _on_case(inside: bool) -> void:
	if _hinge == null:
		return
	if inside:
		set_lid_angle_deg(0.0)
	_hinge.process_mode = Node.PROCESS_MODE_DISABLED if inside else Node.PROCESS_MODE_INHERIT
	for col in _hinge.find_children("*", "CollisionShape3D", false, false):
		(col as CollisionShape3D).set_deferred("disabled", inside)
	set_keys_live(not inside and get_lid_angle_deg() > REACH_OPEN)


## What does not fold: the name label's, and what a case takes it by.
func name_label_body() -> Node3D:
	return _part("Base")


# ── the keys ──

## A bound keyboard types on it.
func builtin_keyboard() -> bool:
	return true


func _act(_key: Dictionary, pressed: bool) -> void:
	if pressed and _host != null:
		_host.call("toggle_power")


## ON/OFF from a keyboard is the machine's too: the core would only stop its own clock.
func core_key_code(retrok: int, down: bool) -> int:
	if retrok in POWER_CODES:
		if down and _powered():
			_host.call_deferred("toggle_power")
		return -1
	return retrok


## The core's stick buttons are its debug keys.
func get_unsupported_button_mask() -> int:
	var out := 0
	for bit: int in [ControllerBindings.JOYPAD_L2, ControllerBindings.JOYPAD_R2, ControllerBindings.JOYPAD_L3,
			ControllerBindings.JOYPAD_R3]:
		out |= 1 << bit
	return out


## The bare display (the core can draw a whole dictionary round it), and this model's firmware.
func get_forced_core_options() -> Dictionary:
	return {"wqxemu_device_shell": "disabled", "wqxemu_model": "nc1020"}


# ── the body ──

## Nothing goes in it: its programs are its own.
func configure_cartridge_slot(slot: Node3D) -> void:
	super(slot)
	slot.position = Vector3.ZERO
	slot.set("enabled", false)


## The video lead leaves the back edge, beside the hinge.
func configure_cable_attach(attach_point: Node3D) -> void:
	super(attach_point)
	attach_point.position = Vector3(-0.043, -0.0022, -body_size.z * 0.5 - 0.002)
	aim_cable_exit(attach_point, Vector3(0, 0, -1))


func _pieces(_pointer: bool) -> Array[AABB]:
	var out: Array[AABB] = [AABB(Vector3(-0.0495, -0.0357, 0), Vector3(0.099, 0.0714, 0.0057)),
		AABB(Vector3(-0.0493, 0.030, 0.0057), Vector3(0.0986, 0.0054, 0.0041)),
		AABB(Vector3(-0.0545, -0.0314, 0.0022), Vector3(0.007, 0.0032, 0.0014))]     # the strap's loop
	return out


func configure_handheld_body(host: Node3D) -> void:
	super(host)
	_lid_shapes.clear()
	# The lid shut: its slab, and what goes round the hinge.
	var slabs := [AABB(Vector3(-49.4, -35.8, 7.6), Vector3(98.8, 65.4, 5.6)), AABB(Vector3(-41.2, 29.6, 4.4), Vector3(83.0, 5.6, 7.0))]
	for body: Node3D in [host, host.get_node_or_null("PointerArea") as Node3D]:
		if body == null:
			continue
		for i in slabs.size():
			var points := PackedVector3Array()
			for k in 8:
				points.append(shut_point((slabs[i] as AABB).get_endpoint(k)))
			var col := CollisionShape3D.new()
			col.name = "LidPiece" if i == 0 else "LidHingePiece"
			col.shape = _hull_shape(points, PIECE_MARGIN)
			body.add_child(col)
			_lid_shapes.append([col, body])
			_follow_lid(col, body)


func _follow_lid(col: CollisionShape3D, body: Node3D) -> void:
	var lid := _part("LidPivot")
	if lid != null and is_instance_valid(col) and is_instance_valid(body):
		col.transform = body.global_transform.affine_inverse() * lid.global_transform
