## RetroSystemModelTI83 — Texas Instruments' TI-83 graphing calculator. docs/dev/ti83.md.
##
## THE KEYS. The core (Numero) draws a calculator's keypad beside the display and takes nothing else: a key is a touch
## where it draws that key (UV). The RetroPad's buttons are keys too with its "Gaming Buttons" pad, which on_power_on
## picks; `pad` in a row is which, so the cap goes in with the button. The touch reads only while the left stick is still
## (past a dead zone the core turns the stick into a mouse and drops the pointer), so no stick reaches it, and neither do
## L2 and R2, its big display and its mouse button.
##
## ON. Off, it switches the calculator on. On, it is the calculator's own ON (it stops a program). 2nd and then ON is
## OFF, printed over the key: the core gets it, and then the machine is switched off.
##
## THE PICTURE is the display's corner of the core's frame (SOURCE).
##
## THE CELLS. Four AAA behind the door in the back. The memory's own backup cell, a CR1616 under a screwed cover, is no
## cell the game has; it is left out.
##
## A PROGRAM. A real one came over the link port from another calculator or a computer. The core takes it as a file, so
## here it is a small card in the bottom edge, left of the link port: the game's own idea, on no real TI-83.
class_name RetroSystemModelTI83
extends RetroSystemModelPocketDevice

const LCD := preload("res://Shaders/game_and_watch_lcd.gdshader")
const LCD_LIT := preload("res://Shaders/game_and_watch_lcd_lit.gdshader")
## The core's frame, and the display in it: x, y, w, h.
const FRAME := Vector2(640, 480)
const SOURCE := Vector4(0.0, 0.0, 0.45, 0.4)
## RETRO_DEVICE_SUBCLASS(RETRO_DEVICE_JOYPAD, 0): the core's "Gaming Buttons".
const GAMING_BUTTONS := 257
const COVER := "ti83_battery_cover"
const OFF_AFTER := 0.3
## The card's middle across the bottom edge, and its place through the thickness, shell frame.
const CARD_X := -0.0145
const CARD_Z := -0.001

const DARK := Color(0.115, 0.12, 0.135)
const COLORS := {
	"black": Color(0.055, 0.058, 0.065), "gray": Color(0.52, 0.54, 0.56), "blue": Color(0.13, 0.27, 0.55),
	"yellow": Color(0.86, 0.62, 0.12), "green": Color(0.16, 0.5, 0.36),
}

## name, x, y (mm), the core's rectangle for it (x0, y0, x1, y1), its RetroPad button or -1, color, legend.
const KEYS := [
	["KeyYEquals", -27.3, 115.05, [331, 23, 379, 45], -1, "blue", "Y="],
	["KeyWindow", -13.65, 115.05, [391, 23, 441, 45], -1, "blue", "WINDOW"],
	["KeyZoom", 0.0, 115.05, [453, 23, 501, 45], -1, "blue", "ZOOM"],
	["KeyTrace", 13.65, 115.05, [512, 23, 562, 45], -1, "blue", "TRACE"],
	["KeyGraph", 27.3, 115.05, [573, 23, 623, 45], -1, "blue", "GRAPH"],
	["Key2nd", -27.3, 98.65, [331, 87, 380, 119], ControllerBindings.JOYPAD_A, "yellow", "2nd"],
	["KeyMode", -13.65, 98.65, [390, 87, 442, 119], ControllerBindings.JOYPAD_X, "black", "MODE"],
	["KeyDel", 0.0, 98.65, [451, 87, 502, 119], -1, "black", "DEL"],
	["KeyAlpha", -27.3, 88.65, [330, 130, 380, 162], ControllerBindings.JOYPAD_B, "green", "ALPHA"],
	["KeyXTThetaN", -13.65, 88.65, [389, 130, 442, 162], ControllerBindings.JOYPAD_L, "black", "X,T,Θ,n"],
	["KeyStat", 0.0, 88.65, [448, 130, 501, 162], ControllerBindings.JOYPAD_R, "black", "STAT"],
	["KeyMath", -27.3, 78.65, [327, 172, 379, 206], -1, "black", "MATH"],
	["KeyMatrx", -13.65, 78.65, [390, 172, 440, 206], -1, "black", "MATRX"],
	["KeyPrgm", 0.0, 78.65, [450, 172, 501, 204], ControllerBindings.JOYPAD_Y, "black", "PRGM"],
	["KeyVars", 13.65, 78.65, [510, 172, 562, 204], -1, "black", "VARS"],
	["KeyClear", 27.3, 78.65, [570, 172, 622, 204], ControllerBindings.JOYPAD_SELECT, "black", "CLEAR"],
	["KeyInverse", -27.3, 68.6, [328, 216, 379, 248], -1, "black", "x⁻¹"],
	["KeySin", -13.65, 68.6, [388, 216, 441, 248], -1, "black", "SIN"],
	["KeyCos", 0.0, 68.6, [450, 216, 501, 248], -1, "black", "COS"],
	["KeyTan", 13.65, 68.6, [510, 216, 561, 248], -1, "black", "TAN"],
	["KeyPower", 27.3, 68.6, [571, 216, 622, 250], -1, "black", "^"],
	["KeySquare", -27.3, 58.6, [328, 260, 379, 292], -1, "black", "x²"],
	["KeyComma", -13.65, 58.6, [389, 260, 440, 292], -1, "black", ","],
	["KeyLeftParen", 0.0, 58.6, [450, 260, 501, 292], -1, "black", "("],
	["KeyRightParen", 13.65, 58.6, [510, 260, 562, 292], -1, "black", ")"],
	["KeyDivide", 27.3, 58.6, [571, 260, 622, 292], -1, "blue", "÷"],
	["KeyLog", -27.3, 48.45, [327, 302, 379, 337], -1, "black", "LOG"],
	["Key7", -13.65, 48.45, [388, 302, 441, 337], -1, "gray", "7"],
	["Key8", 0.0, 48.45, [449, 302, 501, 337], -1, "gray", "8"],
	["Key9", 13.65, 48.45, [510, 302, 561, 337], -1, "gray", "9"],
	["KeyMultiply", 27.3, 48.45, [570, 302, 622, 337], -1, "blue", "×"],
	["KeyLn", -27.3, 38.3, [328, 347, 380, 380], -1, "black", "LN"],
	["Key4", -13.65, 38.3, [388, 344, 439, 380], -1, "gray", "4"],
	["Key5", 0.0, 38.3, [449, 344, 501, 380], -1, "gray", "5"],
	["Key6", 13.65, 38.3, [510, 344, 561, 380], -1, "gray", "6"],
	["KeyMinus", 27.3, 38.3, [570, 347, 621, 380], -1, "blue", "−"],
	["KeySto", -27.3, 28.15, [328, 389, 380, 423], -1, "black", "STO"],
	["Key1", -13.65, 28.15, [389, 387, 439, 423], -1, "gray", "1"],
	["Key2", 0.0, 28.15, [449, 387, 501, 423], -1, "gray", "2"],
	["Key3", 13.65, 28.15, [510, 387, 561, 423], -1, "gray", "3"],
	["KeyPlus", 27.3, 28.15, [570, 390, 621, 423], -1, "blue", "+"],
	["KeyOn", -27.3, 18.05, [328, 433, 379, 466], -1, "black", "ON"],
	["Key0", -13.65, 18.05, [388, 430, 440, 469], -1, "gray", "0"],
	["KeyDecimal", 0.0, 18.05, [449, 430, 500, 469], -1, "gray", "."],
	["KeyNegative", 13.65, 18.05, [510, 430, 561, 469], -1, "gray", "(−)"],
	["KeyEnter", 27.3, 17.15, [570, 435, 621, 472], ControllerBindings.JOYPAD_START, "blue", "ENTER"],
	["KeyUp", 21.42, 104.55, [545, 62, 595, 94], ControllerBindings.JOYPAD_UP, "blue", "▲"],
	["KeyDown", 21.42, 88.55, [545, 130, 594, 161], ControllerBindings.JOYPAD_DOWN, "blue", "▼"],
	["KeyLeft", 11.07, 96.55, [510, 88, 544, 136], ControllerBindings.JOYPAD_LEFT, "blue", "◀"],
	["KeyRight", 31.77, 96.55, [596, 88, 630, 136], ControllerBindings.JOYPAD_RIGHT, "blue", "▶"],
]
## What a cap measures, where it is not a letter key's: name -> [size mm, its front mm before its pivot].
const CAP := Vector3(10.6, 5.7, 3.9)
const CAPS := {
	"graph": Vector3(10.6, 4.3, 3.9), "KeyEnter": Vector3(10.6, 7.7, 3.9), "KeyUp": Vector3(13.0, 6.2, 3.9),
	"KeyDown": Vector3(13.0, 6.2, 3.9), "KeyLeft": Vector3(6.4, 12.5, 3.9), "KeyRight": Vector3(6.5, 12.5, 3.9),
}
const CAP_OUT := 0.15
const GRAPH_KEYS := ["KeyYEquals", "KeyWindow", "KeyZoom", "KeyTrace", "KeyGraph"]
## The battery door in the back, and each cell: x, y, and which way its + end is.
const DOOR := Rect2(-24.7, 19.3, 49.4, 77.9)
const CELLS := [[-17.4, 49.85, 1], [-5.8, 46.35, -1], [5.8, 49.85, 1], [17.4, 46.35, -1]]
const CELL_Z := -4.05

var _second := false          # 2nd is pressed and waiting for its key
var _turning_off := false


func _init() -> void:
	cart_size = MediaDimensions.cart_size("ti_83")
	rest_box = AABB(Vector3(-0.04015, -0.0004, -0.0115), Vector3(0.0803, 0.18246, 0.0204))
	picture_size = Vector2(0.0505, 0.0349)
	picture_pose = Transform3D(Basis.IDENTITY, Vector3(0, 0.14865, 0.00387))
	key_reach = 0.0045
	_reflective_lcd = true
	panel_look = paint(Color(0.46, 0.52, 0.44), 0.5)
	_lcd_shader = LCD
	_lcd_shader_lit = LCD_LIT


func _key_rows() -> Array:
	var out := []
	for row: Array in KEYS:
		var r: Array = row[3]
		var action := {"uv": Vector2(float(r[0] + r[2]) * 0.5 / FRAME.x, float(r[1] + r[3]) * 0.5 / FRAME.y),
			"pad": int(row[4])}
		if row[0] == "KeyOn":
			action["act"] = "on"
		out.append([str(row[0]) + "Pivot", action])
	return out


func _build_stand_in() -> Node3D:
	var root := Node3D.new()
	var dark := paint(DARK, 0.65)
	var center := Vector3(0, 90.83, -3.75)
	var slab := MeshInstance3D.new()
	slab.name = "Case"
	var hole := DOOR.grow(0.3)
	slab.mesh = PocketedSlab.build(Vector3(80.3, 14.7, 182.46) * 0.001, 0.010,
		Rect2(hole.position.x * 0.001, -(hole.end.y - center.y) * 0.001, hole.size.x * 0.001, hole.size.y * 0.001),
		0.0125, dark)
	slab.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), center * 0.001)
	root.add_child(slab)
	block(root, "Keyboard", Vector3(-38.5, 6, 3.4), Vector3(38.5, 123, 5.6), dark)
	# The raised frame round the display.
	var glossy := paint(Color(0.05, 0.053, 0.06), 0.25)
	block(root, "FrameTop", Vector3(-38.5, 168, 3.4), Vector3(38.5, 179, 7.4), glossy)
	block(root, "FrameBottom", Vector3(-38.5, 123, 3.4), Vector3(38.5, 129.5, 7.4), glossy)
	block(root, "FrameLeft", Vector3(-38.5, 129.5, 3.4), Vector3(-27, 168, 7.4), glossy)
	block(root, "FrameRight", Vector3(27, 129.5, 3.4), Vector3(38.5, 168, 7.4), glossy)
	block(root, "Screen", Vector3(-25.25, 131.2, 3.4), Vector3(25.25, 166.1, 3.87), panel_look)
	marker(root, "ScreenAnchor", Vector3(0, 148.65, 3.92))
	var looks := {}
	for tone: String in COLORS:
		looks[tone] = paint(COLORS[tone], 0.6)
	var meshes := {}
	for row: Array in KEYS:
		var key: String = row[0]
		var size: Vector3 = CAPS.get("graph" if key in GRAPH_KEYS else key, CAP)
		if not meshes.has(size):
			meshes[size] = cap_mesh(size, CAP_OUT)
		cap(root, key, Vector3(row[1], row[2], 6.8), meshes[size], looks[row[5]], row[6],
			Color(0.06, 0.06, 0.07) if row[5] == "gray" else Color(0.93, 0.93, 0.9))
	# The back: its door, and where the four cells lie.
	var pivot := marker(root, "BatteryDoorPivot", Vector3(0, DOOR.position.y, -11.1))
	block(pivot, "BatteryDoor", Vector3(DOOR.position.x, 0, 0), Vector3(DOOR.end.x, DOOR.size.y, 1.2), dark)
	for i in CELLS.size():
		var c: Array = CELLS[i]
		var plus := Vector3(0, float(c[2]), 0)
		marker(root, "BatteryAAA%d" % (i + 1), Vector3(c[0], c[1], CELL_Z),
			Basis(Vector3.FORWARD.cross(plus), Vector3.FORWARD, plus))
	marker(root, "LinkPort", Vector3(0, 0.0, 0))
	return root


func _on_shell_ready() -> void:
	super()
	_add_port(LINK_PORT, "LinkPort", &"ti_link_plug", _link_mouth(), Vector3.DOWN)
	var edge := _card_edge()
	for i in edge.size() - 1:
		var a := edge[i]
		var b := edge[i + 1]
		_add_card_mouth(Vector3(a.distance_to(b) + 0.0002, cart_size.z + 0.0008, 0.0006), Vector3((a.x + b.x) * 0.5, (a.y + b.y) * 0.5, CARD_Z),
			rad_to_deg(atan2(b.y - a.y, b.x - a.x)))


## The bottom edge where the card goes in, left to right: x and y in the shell's frame.
func _card_edge() -> PackedVector2Array:
	var half := cart_size.x * 0.5 + 0.0005
	return PackedVector2Array([Vector2(CARD_X - half, rest_box.position.y), Vector2(CARD_X + half, rest_box.position.y)])


func _link_mouth() -> Vector3:
	var at := _part("LinkPort")
	return at.position if at != null else Vector3.ZERO


# ── the picture ──

func _apply_screen_params(mat: ShaderMaterial) -> void:
	super(mat)
	mat.set_shader_parameter("source_rect", SOURCE)


func _update_screen_light() -> void:
	if _screen_light != null and not screen_self_lit():
		_screen_light.turn_off()
		return
	_drive_screen_light(_screen, _screen_light, Rect2(SOURCE.x, SOURCE.y, SOURCE.z, SOURCE.w))


# ── the keys ──

## No stick, no L2, no R2 (this file's head).
func poke_merge(btn: int, alx: int, aly: int, _arx: int, _ary: int, axis_scale: int) -> Dictionary:
	var out := super(btn, alx, aly, 0, 0, axis_scale)
	out["alx"] = 0
	out["aly"] = 0
	return out


func get_unsupported_button_mask() -> int:
	var out := 0
	for bit: int in [ControllerBindings.JOYPAD_L2, ControllerBindings.JOYPAD_R2, ControllerBindings.JOYPAD_L3,
			ControllerBindings.JOYPAD_R3]:
		out |= 1 << bit
	return out


## 2nd waits for the next key, whatever it is.
func _note_press(key: Dictionary) -> void:
	if key["name"] == "Key2ndPivot":
		_second = not _second
	elif key["name"] != "KeyOnPivot":
		_second = false


func _act(key: Dictionary, pressed: bool) -> void:
	if _host == null:
		return
	if not _powered():
		if pressed and not _turning_off:
			_second = false
			_host.call("toggle_power")    # this press only switches it on
		return
	if not pressed:
		_send(key, false)
		return
	_send(key, true)
	if _second:
		_turn_off()
	_second = false


## The calculator has had its OFF; now the machine.
func _turn_off() -> void:
	if _turning_off:
		return
	_turning_off = true
	print("[TI83] %s: 2nd, ON: off" % _host.name)
	await get_tree().create_timer(OFF_AFTER).timeout
	_turning_off = false
	if _powered():
		_host.call("toggle_power")


func on_power_on() -> void:
	super()
	_second = false
	if _host != null and _host.has_method("set_controller_port_device"):
		_host.call("set_controller_port_device", 0, GAMING_BUTTONS)


func _on_case(inside: bool) -> void:
	set_keys_live(not inside)


# ── the back, the edge ──

func configure_handheld_controls(host: Node3D) -> void:
	super(host)
	var door := _part("BatteryDoor") as MeshInstance3D
	if door == null or CoverSlots.host_of(self) == null:
		return
	var look := door.get_active_material(0)
	var zone := CoverSlots.shell_cover(door, COVER, Vector3.FORWARD)
	if zone != null and look != null and _plain_door():
		var put_on := func(cover: Node3D) -> void:
			var mesh := cover.get_node_or_null("Mesh") as MeshInstance3D
			if mesh != null and mesh.material_override == null:
				mesh.material_override = look
		zone.has_picked_up.connect(put_on)
		if zone.picked_up_object != null:
			put_on.call(zone.picked_up_object)
	CellSlots.build_seats(_glb)


## The door is all one color: the stand-in's.
func _plain_door() -> bool:
	return true


func configure_cartridge_slot(slot: Node3D) -> void:
	super(slot)
	slot.basis = Basis(Vector3.LEFT, Vector3.BACK, Vector3.UP)
	var at := shell_point(Vector3(CARD_X, 0, CARD_Z))
	slot.position = Vector3(at.x, at.y, body_size.z * 0.5 - cart_size.y * 0.5 + _cart_protrude())


func get_cartridge_insert_direction() -> Vector3:
	return Vector3(0, 0, 1)


## The shell's outline up its length, mm: y, then half its width and the height there, at the face, at the widest, at the
## back's edge and where the back is flat.
const OUTLINE := [
	[0.3, 10.0, 5.6, 14.0, 1.4, 12.0, -1.5, 8.0, -2.5],
	[4.0, 27.0, 6.4, 29.0, 1.4, 22.0, -5.0, 14.0, -7.8],
	[10.0, 33.0, 6.8, 36.3, 1.4, 28.2, -10.0, 24.0, -11.1],
	[18.8, 36.0, 6.8, 37.9, 1.4, 32.8, -10.0, 30.0, -11.1],
	[60.0, 38.0, 6.8, 39.1, 1.4, 34.0, -10.0, 32.0, -11.1],
	[97.7, 38.6, 6.8, 40.0, 1.4, 39.3, -10.0, 38.0, -11.1],
	[122.0, 38.8, 6.6, 40.1, 1.4, 39.6, -10.0, 38.4, -11.1],
	[176.0, 37.6, 6.6, 38.5, 1.4, 38.0, -10.0, 37.0, -11.1],
	[181.8, 18.0, 5.8, 28.0, 1.4, 20.0, -10.0, 18.0, -10.8],
]


func _hulls(pointer: bool) -> Array[PackedVector3Array]:
	var out: Array[PackedVector3Array] = []
	# A pointer finds the keys and the screen above it.
	var face := 5.5 if pointer else 6.8
	for i in OUTLINE.size() - 1:
		var front := PackedVector3Array()
		var back := PackedVector3Array()
		var sides: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
		var beside_door := pointer and i >= 3 and i < 5
		for r: Array in [OUTLINE[i], OUTLINE[i + 1]]:
			for s: float in [-1.0, 1.0]:
				front.append(Vector3(s * r[1], r[0], minf(r[2], face)) * 0.001)
				front.append(Vector3(s * r[3], r[0], r[4]) * 0.001)
				for k in [3, 5, 7]:
					back.append(Vector3(s * r[k], r[0], r[k + 1]) * 0.001)
					sides[int(s > 0.0)].append(Vector3(s * r[k], r[0], r[k + 1]) * 0.001)
				# The battery bay is left open to a pointer, for the door and the cells.
				for z: float in [r[4], r[8]]:
					sides[int(s > 0.0)].append(Vector3(s * (DOOR.end.x + 0.5), r[0], z) * 0.001)
		out.append(front)
		if beside_door:
			out.append_array(sides)
		else:
			out.append(back)
	if not pointer:
		var keys := AABB(Vector3(-0.0327, 0.0132, 0.005), Vector3(0.0654, 0.1041, 0.0039))     # to lie on
		var points := PackedVector3Array()
		for k in 8:
			points.append(keys.get_endpoint(k))
		out.append(points)
	return out
