## RetroKeyboard — pickable keyboard that plugs into a RetroSystem controller
## port (same cable/plug as a controller). Cores see RETRO_DEVICE_KEYBOARD:
## key presses update the poll bitset AND fire the core's keyboard event
## callback (ScummVM, DOSBox, home computers).
##
## VR typing: the key grid is built procedurally; each hand presses at most the
## single nearest key under its controller tip (so a palm can't mash a row).
## Real-keyboard passthrough is OPT-IN: hold the board and press Scroll Lock — or
## F3, for the many boards that have no Scroll Lock key — to capture, which
## floats a keyboard glyph off its near edge and suspends WASD locomotion so
## the keys reach the core instead of the player. Either key again — or simply
## dropping the board — releases it. Neither reaches the core while capture is on,
## so a literal F3 or Scroll Lock is typed on this board's own F3 and SCR caps.
## Keys route from here, offline straight to the core and in netplay through the
## deterministic schedule, sinking the matching virtual keycap on the way. This is
## the only OS-keyboard path; the extension no longer feeds keys on its own.
class_name RetroKeyboard
extends XRToolsPickable


const CONTROLLER_CABLE_SCENE := preload("res://Scenes/Objects/cables/controller_cable.tscn")
## PC99 purple, the keyboard half of the colour code. Swapped in over the cable
## scene's generic tapered cylinder, which is a 20 mm cone standing in for any
## plug at all — fine for the console controllers that share this cable, twice
## life size for a mini-DIN. RetroXR-models generic/ps2-plug's purple edition
## (imported-assets/connectors/README.md): the molded mini-DIN 6 with its own CordExit.
const PLUG_MESH := "res://imported-assets/connectors/ps2_plug/ps2_plug_purple.glb"
const RETRO_DEVICE_KEYBOARD := 3

## The RETRO XR keyboard's caps (RetroXR-models generic/pc-keyboard, build_keyboard.py export_caps): one node a
## key, Key_<row>_<column> in _layout's own indices (spacers counted), each the sculpted cap with its legends printed
## on its top from one atlas. Laid flat, origin at the top's middle; they go in the tilted Keys root (the scene tilts
## it, keyboard_contract.json "deck"). A key the file does not have keeps the plain box and a floating label.
const CAPS_SCENE := "res://imported-assets/peripherals/pc_keyboard/keycaps_mobile.glb"
## The cord leaves the case's back edge this far behind the case (the model's CordBoot).
const CORD_EXIT_BEHIND := 0.007

# Key grid geometry (Keys-root metres: the deck, tilted in the scene). X = right, Z = toward the user.
const KEY_PITCH := 0.021       # 1u - full-size 104-key board is ~50 cm wide
const KEY_GAP := 0.0025        # spacing between caps
const KEY_TOP_Y := 0.014       # resting key-cap top
const PRESS_TRAVEL := 0.0015   # cap sink when pressed: rests 2 mm proud of
							   # the 0.012 plate top, so this leaves it just
							   # barely above rather than buried under it
## Rumble queue slot for a keystroke. Per hand, so both may type at once.
const HAPTIC_KEY := &"kb_key"

const PRESS_Y := 0.010         # tip below this (board-local) = pressed
const RELEASE_Y := 0.0135      # tip must clear this to let go, and to re-arm
const PRESS_FLOOR := -0.05     # driven below this, the tip has left the board

# RETROK_* keycodes (libretro.h).
const RK := {
	"esc": 27, "bksp": 8, "tab": 9, "return": 13, "space": 32, "pause": 19,
	"minus": 45, "equals": 61, "lbracket": 91, "backslash": 92, "rbracket": 93,
	"backquote": 96, "semicolon": 59, "quote": 39, "comma": 44, "period": 46,
	"slash": 47, "delete": 127,
	"up": 273, "down": 274, "right": 275, "left": 276,
	"insert": 277, "home": 278, "end": 279, "pgup": 280, "pgdn": 281,
	"numlock": 300, "capslock": 301, "scrlk": 302,
	"rshift": 303, "lshift": 304, "rctrl": 305, "lctrl": 306,
	"ralt": 307, "lalt": 308, "lsuper": 311, "rsuper": 312,
	"print": 316, "menu": 319,
	"kp0": 256, "kp1": 257, "kp2": 258, "kp3": 259, "kp4": 260, "kp5": 261,
	"kp6": 262, "kp7": 263, "kp8": 264, "kp9": 265, "kp_dot": 266,
	"kp_div": 267, "kp_mul": 268, "kp_minus": 269, "kp_plus": 270,
	"kp_enter": 271,
}

## US layout: keycode -> the CHARACTER produced while shift is held
## (shift+4 = $, shift+; = :, ...). Letters are handled separately.
const SHIFT_MAP := {
	49: 33,   # 1 !
	50: 64,   # 2 @
	51: 35,   # 3 #
	52: 36,   # 4 $
	53: 37,   # 5 %
	54: 94,   # 6 ^
	55: 38,   # 7 &
	56: 42,   # 8 *
	57: 40,   # 9 (
	48: 41,   # 0 )
	45: 95,   # - _
	61: 43,   # = +
	91: 123,  # [ {
	93: 125,  # ] }
	92: 124,  # \ |
	59: 58,   # ; :
	39: 34,   # ' "
	44: 60,   # , <
	46: 62,   # . >
	47: 63,   # / ?
	96: 126,  # ` ~
}

## Layout: array of {z: row position in key units, keys: Array}. Each key is
## [label, retrok, width_u] with optional 4th element height_u (numpad + and
## Enter are 2 rows tall); a null label = spacer gap. Column plan: main block
## 0..15u, nav cluster 15.5..18.5u, numpad 19..23u - the standard US ANSI
## 104-key arrangement.
var _layout: Array = []

## libretro device type reported to the system when plugged in.
var device_type: int = RETRO_DEVICE_KEYBOARD

# Port connection state
var _connected_system: RetroSystem = null
## Held by the desktop hand (not a controller): what lets its machine take the real keyboard (KeyboardCapture).
var _desktop_held := false
## The desktop crosshair is on this board (highlighted): a toggle key gives its computer the keyboard and mouse without picking it up.
var _aimed := false
var _aimed_hl := false
var _aimed_ray := false
var _kb_captured := false


## The desktop crosshair is on this object (any part of it, which the highlight is not for the key field): KeyboardCapture's aimed toggle.
func set_desktop_aimed(on: bool) -> void:
	_aimed_ray = on
	_aimed = _aimed_hl or _aimed_ray
	if not _held and KeyboardCapture.eligible(_connected_system):
		if on:
			_hint.show_unheld()
		else:
			_hint.hide_now()


func _refresh_pc_hint() -> void:
	KeyboardCapture.undress_hint(_hint)
	_hint.remove_row(&"pc_bind")
	if _kb_captured or _held:
		KeyboardCapture.dress_hint(_hint, [&"capture"])
	else:
		_hint.remove_row(&"capture")
		_hint.add_row(&"pc_bind", HeldHint.PLATFORM_DESKTOP, PhysicalKeyboard.HINT_GLYPHS,
			"or F3 — type on it (hold F3 to let go)", HeldHint.WHEN_PLACED)
	if _aimed_ray and not _held and is_inside_tree():
		_hint.show_unheld()


var _port_index: int = -1


## The console this peripheral is plugged into, or null. Part of the port-
## peripheral contract ScenePersistence and NetObjectSync ask for by method
## rather than by field name.
func get_connected_system() -> RetroSystem:
	return _connected_system if is_instance_valid(_connected_system) else null


## Which port of that console it occupies, or -1 when unplugged.
func get_port_index() -> int:
	return _port_index

# Cable (same pattern as RetroController / RetroMouse)
var _cable_instance: Node3D = null


## The captive cable spawned for this keyboard, or null. Parented to the scene
## root, so the storage box asks for it to unplug and free it with the keyboard.
func cable_instance() -> Node3D:
	return _cable_instance
var _cable_plug: ControllerPlug = null
var _cable_rope: VerletRope = null
var _max_rope_length: float = 0.0
var _pending_port_restore: Dictionary = {}

# Key grid: array of {rect: Rect2 (x,z), keycode, char, mesh, base_y}.
var _keys: Array = []
# Currently pressed keycode per hand tracker name ("" -> keycode or -1).
var _hand_pressed: Dictionary = {}
# Per hand: may it START a press? Set only by rising clear of the caps, so a tip
# driven through the board cannot type again on its way back out.
var _hand_armed: Dictionary = {}
var _controllers: Array = []
# keycode -> key index (visual feedback when a REAL keyboard drives us).
var _key_index_by_code: Dictionary = {}
# True while any hand (VR or desktop) holds the board.
var _held := false
# Scroll Lock capture: while on, real keys go to the core instead of the game.
# Opt-in (holding alone no longer hijacks the keyboard) and always a subset of
# _held, so it can never outlive the grip and strand the player with WASD blocked.
var _capture: ScrollLockCapture = null
var _hint: HeldHint = null
# Key index the desktop pointer / VR laser is currently holding down, or -1,
# and the controller behind it when that pointer is a VR laser.
var _pointer_key := -1
var _pointer_ctrl: XRController3D = null
# Key index the desktop pointer / VR laser is over (outlined), or -1, and that pointer.
var _hover_key := -1
var _hover_pointer: Node3D = null
var _key_outline: WidgetOutline = null
# Whether the caps currently show their shifted glyphs, and whether a real
# keyboard's Shift is down (so passthrough typing relabels the caps too).
var _labels_shifted := false
var _os_shift_held := false
# RETROK codes a real keyboard holds down through capture, so letting capture go lets them go.
var _os_down: Dictionary = {}

## Nerd Font: keyboard — shown off the near edge of the board while Scroll Lock
## capture is on.
const ICON_CAPTURE := 0xF11C
const SYMBOL_FONT_PATH := "res://fonts/SymbolsNerdFont-Regular.ttf"
## Height of the capture glyph, in metres.
const ICON_SIZE := 0.035
## Height of the hint popup above the board, in metres.
const HINT_HEIGHT := 0.20

@onready var _cable_attach_point: Node3D = $CableAttachPoint
@onready var _key_root: Node3D = $Keys


func _ready() -> void:
	super._ready()
	press_to_hold = false
	add_to_group("spawned")
	highlight_updated.connect(func(_p: Variant, on: bool) -> void:
		_aimed_hl = on
		_aimed = _aimed_hl or _aimed_ray)
	_build_layout()
	_build_keys()
	for led_name: String in LED_NAMES:
		_set_led(led_name, false)
	_spawn_cable()
	grabbed.connect(_on_grabbed_signal)
	dropped.connect(_on_dropped_signal)
	_capture = ScrollLockCapture.attach(self, _can_capture,
		ICON_CAPTURE, ICON_SIZE)
	# No drop row: the board lets go on a plain release on both platforms.
	_hint = HeldHint.attach(self, false, HINT_HEIGHT)
	_hint.add_row(&"capture", HeldHint.PLATFORM_DESKTOP,
		["keyboard_scroll_lock_outline"], "or F3 — send keys here")
	call_deferred("_find_controllers")
	# Runs only while a key is outlined (_set_hover_key).
	set_process(false)


func _find_controllers() -> void:
	for node: Node in XrControllers.all(get_tree()):
		_controllers.append(node)


func _build_layout() -> void:
	_layout = []
	var F: Array = []
	for i in range(12):
		F.append(["F%d" % (i + 1), 282 + i, 1.0])

	# Function row (z 0): ESC, F1-F4 / F5-F8 / F9-F12 groups, PrtSc/ScrLk/Pause.
	var func_row: Array = [["ESC", RK.esc, 1.0], [null, 0, 1.0]]
	func_row += F.slice(0, 4) + [[null, 0, 0.5]] + F.slice(4, 8)
	func_row += [[null, 0, 0.5]] + F.slice(8, 12)
	func_row += [[null, 0, 0.5],
		["PRT", RK.print, 1.0], ["SCR", RK.scrlk, 1.0], ["PAU", RK.pause, 1.0]]
	_layout.append({"z": 0.0, "keys": func_row})

	# Main rows sit 0.4u below the function row.
	var digits: Array = [["`", RK.backquote, 1.0]]
	for d in "1234567890":
		digits.append([d, d.unicode_at(0), 1.0])
	digits += [["-", RK.minus, 1.0], ["=", RK.equals, 1.0], ["BKSP", RK.bksp, 2.0]]
	digits += [[null, 0, 0.5],
		["INS", RK.insert, 1.0], ["HOM", RK.home, 1.0], ["PUP", RK.pgup, 1.0],
		[null, 0, 0.5],
		["NUM", RK.numlock, 1.0], ["/", RK.kp_div, 1.0], ["*", RK.kp_mul, 1.0],
		["-", RK.kp_minus, 1.0]]
	_layout.append({"z": 1.4, "keys": digits})

	var qrow: Array = [["TAB", RK.tab, 1.5]]
	for c in "qwertyuiop":
		qrow.append([c.to_upper(), c.unicode_at(0), 1.0])
	qrow += [["[", RK.lbracket, 1.0], ["]", RK.rbracket, 1.0],
		["\\", RK.backslash, 1.5]]
	qrow += [[null, 0, 0.5],
		["DEL", RK.delete, 1.0], ["END", RK.end, 1.0], ["PDN", RK.pgdn, 1.0],
		[null, 0, 0.5],
		["7", RK.kp7, 1.0], ["8", RK.kp8, 1.0], ["9", RK.kp9, 1.0],
		["+", RK.kp_plus, 1.0, 2.0]]
	_layout.append({"z": 2.4, "keys": qrow})

	var arow: Array = [["CAPS", RK.capslock, 1.75]]
	for c in "asdfghjkl":
		arow.append([c.to_upper(), c.unicode_at(0), 1.0])
	arow += [[";", RK.semicolon, 1.0], ["'", RK.quote, 1.0],
		["ENTER", RK["return"], 2.25]]
	arow += [[null, 0, 4.0],
		["4", RK.kp4, 1.0], ["5", RK.kp5, 1.0], ["6", RK.kp6, 1.0]]
	_layout.append({"z": 3.4, "keys": arow})

	var zrow: Array = [["SHIFT", RK.lshift, 2.25]]
	for c in "zxcvbnm":
		zrow.append([c.to_upper(), c.unicode_at(0), 1.0])
	zrow += [[",", RK.comma, 1.0], [".", RK.period, 1.0], ["/", RK.slash, 1.0],
		["SHIFT", RK.rshift, 2.75]]
	zrow += [[null, 0, 1.5], ["↑", RK.up, 1.0], [null, 0, 1.5],
		["1", RK.kp1, 1.0], ["2", RK.kp2, 1.0], ["3", RK.kp3, 1.0],
		["ENT", RK.kp_enter, 1.0, 2.0]]
	_layout.append({"z": 4.4, "keys": zrow})

	var space_row: Array = [
		["CTRL", RK.lctrl, 1.25], ["SUPER", RK.lsuper, 1.25], ["ALT", RK.lalt, 1.25],
		["SPACE", RK.space, 6.25],
		["ALT", RK.ralt, 1.25], ["SUPER", RK.rsuper, 1.25], ["MENU", RK.menu, 1.25],
		["CTRL", RK.rctrl, 1.25],
		[null, 0, 0.5],
		["←", RK.left, 1.0], ["↓", RK.down, 1.0], ["→", RK.right, 1.0],
		[null, 0, 0.5],
		["0", RK.kp0, 2.0], [".", RK.kp_dot, 1.0]]
	_layout.append({"z": 5.4, "keys": space_row})


func _build_keys() -> void:
	var cap_mat := StandardMaterial3D.new()
	cap_mat.albedo_color = Color(0.22, 0.22, 0.26)
	var caps: Node = null
	if ResourceLoader.exists(CAPS_SCENE):
		var ps := load(CAPS_SCENE) as PackedScene
		if ps != null:
			caps = ps.instantiate()
	if caps == null:
		push_warning("[RetroKeyboard] no keycaps at %s: plain caps and floating labels" % CAPS_SCENE)
	var modelled := 0

	# Board extents from the layout (key units), centred on the body.
	var max_xu := 0.0
	var max_zu := 0.0
	for rowd: Dictionary in _layout:
		var xu := 0.0
		var hz := 1.0
		for k: Array in rowd["keys"]:
			xu += float(k[2])
			if k.size() > 3:
				hz = maxf(hz, float(k[3]))
		max_xu = maxf(max_xu, xu)
		max_zu = maxf(max_zu, float(rowd["z"]) + hz)
	var x0 := -(max_xu * KEY_PITCH) / 2.0
	var z0 := -(max_zu * KEY_PITCH) / 2.0

	for r in _layout.size():
		var rowd: Dictionary = _layout[r]
		var zr := float(rowd["z"])
		var x := x0
		for c in (rowd["keys"] as Array).size():
			var k: Array = rowd["keys"][c]
			var w := float(k[2]) * KEY_PITCH
			if k[0] == null:
				x += w   # spacer gap
				continue
			var hu := float(k[3]) if k.size() > 3 else 1.0
			var d := hu * KEY_PITCH
			var mesh := MeshInstance3D.new()
			var cz := z0 + (zr + hu / 2.0) * KEY_PITCH
			var model: MeshInstance3D = null
			if caps != null:
				model = caps.get_node_or_null("Key_%d_%d" % [r, c]) as MeshInstance3D
			if model != null and model.mesh != null:
				# The modelled cap, its top at KEY_TOP_Y: its legends are printed on it, both of a key's
				# characters as a real board's are, so it has no floating label to swap on SHIFT.
				mesh.mesh = model.mesh
				_sort_legends_under_outline(mesh)
				mesh.position = Vector3(x + w / 2.0, KEY_TOP_Y, cz)
				_key_root.add_child(mesh)
				modelled += 1
				_keys.append({
					"rect": Rect2(x, z0 + zr * KEY_PITCH, w, d),
					"keycode": int(k[1]),
					"mesh": mesh,
					"label": null,
					"base_text": str(k[0]),
					"shift_text": str(k[0]),
					"base_y": mesh.position.y,
					"label_base_y": 0.0,
				})
				if not _key_index_by_code.has(int(k[1])):
					_key_index_by_code[int(k[1])] = _keys.size() - 1
				x += w
				continue
			var box := BoxMesh.new()
			box.size = Vector3(w - KEY_GAP, 0.008, d - KEY_GAP)
			mesh.mesh = box
			mesh.set_surface_override_material(0, cap_mat)
			mesh.position = Vector3(x + w / 2.0, KEY_TOP_Y - 0.004, cz)
			_key_root.add_child(mesh)
			var lbl := Label3D.new()
			var base_text := str(k[0])
			lbl.text = base_text
			lbl.pixel_size = 0.0004
			lbl.font_size = 18 if base_text.length() == 1 else 9
			lbl.rotation_degrees = Vector3(-90, 0, 0)
			lbl.position = Vector3(x + w / 2.0, KEY_TOP_Y + 0.001, cz)
			_key_root.add_child(lbl)
			# Glyph shown while shift is held: number-row / punctuation keys swap
			# to their US shifted symbol; letters already read uppercase so they
			# (and every non-symbol key) keep their label.
			var shift_text := base_text
			if SHIFT_MAP.has(int(k[1])):
				shift_text = String.chr(int(SHIFT_MAP[int(k[1])]))
			_keys.append({
				"rect": Rect2(x, z0 + zr * KEY_PITCH, w, d),
				"keycode": int(k[1]),
				"mesh": mesh,
				"label": lbl,
				"base_text": base_text,
				"shift_text": shift_text,
				"base_y": mesh.position.y,
				"label_base_y": lbl.position.y,
			})
			# First physical key wins the visual-feedback slot (left modifiers).
			if not _key_index_by_code.has(int(k[1])):
				_key_index_by_code[int(k[1])] = _keys.size() - 1
			x += w

	if caps != null:
		caps.free()
		print("[RetroKeyboard] %d of %d keys wear the modelled caps" % [modelled, _keys.size()])

	# Fit the body + collision to the computed grid (the tscn ships a
	# placeholder size; resources are duplicated so instances never share).
	var bw := max_xu * KEY_PITCH + 0.024
	var bd := max_zu * KEY_PITCH + 0.024
	var base := get_node_or_null("BaseMesh") as MeshInstance3D
	if base and base.mesh is BoxMesh:
		var bm := base.mesh.duplicate() as BoxMesh
		bm.size = Vector3(bw, 0.012, bd)
		base.mesh = bm
	var col := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col and col.shape is BoxShape3D:
		var shape := col.shape.duplicate() as BoxShape3D
		shape.size = Vector3(bw, 0.02, bd)
		col.shape = shape
	var attach := get_node_or_null("CableAttachPoint") as Node3D
	if attach:
		attach.position = Vector3(0, 0.008, -bd / 2.0 - CORD_EXIT_BEHIND)

	# Pointer-clickable key field. One thin box over the whole grid — the caps
	# are bare meshes with no colliders, so _key_at() resolves which one was hit.
	# In the Keys root, so it tilts with the caps it stands over.
	if _key_root.get_node_or_null("KeyPointerField") == null:
		var field := KeyboardKeyField.create(self,
			Vector3(0.0, KEY_TOP_Y + 0.002, 0.0),
			Vector3(max_xu * KEY_PITCH, 0.006, max_zu * KEY_PITCH))
		_key_root.add_child(field)


# ── Cable (mirrors RetroController) ──────────────────────────────────────────

func _spawn_cable() -> void:
	_cable_instance = CONTROLLER_CABLE_SCENE.instantiate()
	call_deferred("_add_cable_to_scene")


func _add_cable_to_scene() -> void:
	get_tree().current_scene.add_child(_cable_instance)
	_cable_instance.add_to_group("spawned")
	_cable_plug = _cable_instance.get_node("ControllerPlug") as ControllerPlug
	_cable_rope = _cable_instance.get_node("VerletRope") as VerletRope
	_cable_plug.set_plug_mesh(PLUG_MESH)
	_cable_plug.set_controller(self)
	_cable_plug.add_collision_exception_with(self)
	_cable_plug.global_position = _cable_attach_point.global_position + Vector3(0, 0, -0.12)
	_cable_rope.start_node = _cable_attach_point
	_cable_rope.end_node = _cable_plug
	# End the cord AT the connector's cable boss. The plug's origin is its
	# SEATING reference, buried up at the collar, so a zero offset runs the tube
	# out through the barrel.
	_cable_rope.end_anchor_offset = _cable_plug.cable_anchor
	_cable_rope._init_points()
	_max_rope_length = _cable_rope.segment_count * _cable_rope.segment_length

	if not _pending_port_restore.is_empty():
		var sys: RetroSystem = _pending_port_restore.get("system")
		var idx: int = _pending_port_restore.get("port_index", -1)
		_pending_port_restore = {}
		if is_instance_valid(sys) and idx >= 0:
			sys.restore_controller_plug(idx, _cable_plug)


# ── Port events (duck-typed contract used by RetroSystem) ────────────────────

func on_plugged_in(system: RetroSystem, port_index: int) -> void:
	_connected_system = system
	_port_index = port_index
	print("[RetroKeyboard] plugged into system port %d" % port_index)
	# Plugging in only makes capture *possible*; the player still opts in.
	if _capture:
		_capture.refresh()
	# A keyboard is its machine's whole input on a desktop (KeyboardCapture), on any system, not a controller's.
	KeyboardCapture.register(system, self, &"keyboard")
	if KeyboardCapture.is_on(system):
		keyboard_capture_changed(true)
	elif KeyboardCapture.eligible(system):
		_refresh_pc_hint()
	if _desktop_held and AppPrefs.pc_auto_capture:
		KeyboardCapture.begin(system, self, "keyboard plugged in while held")


func on_unplugged() -> void:
	print("[RetroKeyboard] unplugged from port %d" % _port_index)
	var bound := PhysicalKeyboard.of(self)
	if bound != null:
		bound.release_all("unplugged")
	_release_all()
	_set_capture(false)
	KeyboardCapture.unregister(_connected_system, self, &"keyboard")
	if _kb_captured:
		keyboard_capture_changed(false)
	_hint.hide_now()
	_hint.remove_row(&"pc_bind")
	KeyboardCapture.undress_hint(_hint)
	_hint.add_row(&"capture", HeldHint.PLATFORM_DESKTOP,
		["keyboard_scroll_lock_outline"], "or F3 — send keys here")
	_connected_system = null
	_port_index = -1


func _on_grabbed_signal(_pickable: Node3D, by: Node3D) -> void:
	_held = true
	_desktop_held = by != null and by.is_in_group("desktop_hand")
	if _desktop_held and _connected_system != null and AppPrefs.pc_auto_capture:
		KeyboardCapture.begin(_connected_system, self, "keyboard grabbed")
	if KeyboardCapture.eligible(_connected_system):
		_refresh_pc_hint()
	if _hint:
		_hint.on_grabbed(by)
	if _capture:
		_capture.refresh()


func _on_dropped_signal(_pickable: Node3D) -> void:
	_held = false
	_desktop_held = false
	KeyboardCapture.end(_connected_system, self)
	if _hint:
		_hint.on_dropped()
	if KeyboardCapture.eligible(_connected_system):
		_refresh_pc_hint()
	# Capture never outlives the grip — otherwise WASD stays blocked with no way
	# to walk back to the board and press Scroll Lock (or F3) again.
	_set_capture(false)
	if _capture:
		_capture.refresh()


## True while this board owns the real keyboard: Scroll Lock capture is on, a
## hand holds it, and it is plugged into a system. Real keys (desktop OS keyboard,
## or a Bluetooth keyboard paired to the Quest) then route through here, netplay
## schedule included. There is no longer a raw C++ keyboard path to suppress.
func _os_capture_active() -> bool:
	return _capture != null and _capture.is_active()


## Whether capture could be turned on right now — held and plugged into a port.
func _can_capture() -> bool:
	return _held and _connected_system != null and _port_index >= 0


func _set_capture(active: bool) -> void:
	if _capture == null:
		return
	var was := _capture.is_active()
	_capture.set_active(active)
	_light_scroll_lock(_capture.is_active())
	if was and not _capture.is_active():
		_release_all()


## The case's three lock lights. The model draws them lit (its KB_Led glows), so each is given the dark lens until
## something lights it. Only Scroll Lock means anything here: it shows capture, the state the Scroll Lock key toggles.
## Num and Caps stay dark -- the core keeps those states and does not tell the room.
const LED_NAMES := ["LedNum", "LedCaps", "LedScroll"]
static var _led_off_mat: StandardMaterial3D = null
static var _led_on_mat: StandardMaterial3D = null


func _set_led(led_name: String, on: bool) -> void:
	var led := find_child(led_name, true, false) as MeshInstance3D
	if led == null or led.mesh == null:
		return
	if _led_off_mat == null:
		_led_off_mat = StandardMaterial3D.new()
		_led_off_mat.albedo_color = Color(0.06, 0.16, 0.08)
		_led_off_mat.roughness = 0.2
		_led_on_mat = StandardMaterial3D.new()
		_led_on_mat.albedo_color = Color(0.25, 1.0, 0.35)
		_led_on_mat.emission_enabled = true
		_led_on_mat.emission = Color(0.25, 1.0, 0.35)
		_led_on_mat.emission_energy_multiplier = 2.5
	led.set_surface_override_material(0, _led_on_mat if on else _led_off_mat)


func _light_scroll_lock(on: bool) -> void:
	_set_led("LedScroll", on)


func restore_port_connection(system: RetroSystem, port_index: int) -> void:
	if _cable_plug != null:
		system.restore_controller_plug(port_index, _cable_plug)
	else:
		_pending_port_restore = {"system": system, "port_index": port_index}


# ── VR key pressing ───────────────────────────────────────────────────────────

func _physics_process(_delta: float) -> void:
	# Cable rope clamp (same as RetroController).
	if _cable_plug != null and _cable_attach_point != null and _max_rope_length > 0.0 \
			and not _cable_plug.is_picked_up() and _connected_system == null:
		PlugTether.reel_in(_cable_plug, _cable_plug.global_position,
				_cable_attach_point.global_position, _max_rope_length)

	_scan_hands()


## One key per hand, on a press-down / rise-to-release cycle. There is nothing
## solid under a controller, so a hand pushing a key keeps going and ends up
## BELOW the board; the press therefore has to survive that, and the way back up
## must not read as a fresh keystroke. Hence the two rules: the band reaches well
## past the underside (PRESS_FLOOR), and only a hand that has risen clear of the
## caps is armed to begin a press at all.
func _scan_hands() -> void:
	for ctrl: Node in _controllers:
		if not is_instance_valid(ctrl) or not (ctrl as XRController3D).get_is_active():
			continue
		var name_key := str((ctrl as XRController3D).tracker)
		var tip: Vector3 = _key_root.to_local(PokeTip.tip_of(ctrl as Node3D))
		var prev: int = _hand_pressed.get(name_key, -1)
		if tip.y > RELEASE_Y:
			_hand_armed[name_key] = true
		# Hysteresis: a key goes down at PRESS_Y and only lets go at the higher
		# RELEASE_Y, so a tip resting on the threshold cannot chatter.
		var enter := RELEASE_Y if prev >= 0 else PRESS_Y
		var hit := -1
		if tip.y <= enter and tip.y >= PRESS_FLOOR:
			var k := _key_at(Vector2(tip.x, tip.z))
			# A hand already holding a key may slide onto its neighbour.
			if k >= 0 and (prev >= 0 or bool(_hand_armed.get(name_key, false))):
				hit = k
		if hit >= 0:
			_hand_armed[name_key] = false
		if hit == prev:
			continue
		if prev >= 0:
			_set_key(prev, false)
		if hit >= 0:
			_set_key(hit, true)
		# The cap has no travel you can feel, so the tick is the whole of the
		# key's feedback. Sliding onto a neighbour reads as a fresh press.
		Haptics.click(ctrl as XRController3D, hit >= 0, HAPTIC_KEY)
		_hand_pressed[name_key] = hit
	_refresh_shift_labels()


## Pointer (desktop reticle / VR laser) pressed or dragged onto the key field.
## `at` is a global point; KeyboardKeyField routes it here. Independent of Scroll
## Lock capture — clicking a specific cap is unambiguous intent and cannot
## collide with WASD the way raw keyboard input does.
## `by` is the pointer node behind the press; the laser's rumbles, the desktop
## reticle's resolves to no controller and silently does not.
## True when a cap lies under this world point. KeyboardKeyField asks before
## claiming a press, so aims that land between the keys reach the board instead.
func has_key_at(at: Vector3) -> bool:
	var local := _key_root.to_local(at)
	return _key_at(Vector2(local.x, local.z)) >= 0


func pointer_press_at(at: Vector3, by: Node3D = null) -> void:
	var local := _key_root.to_local(at)
	var hit := _key_at(Vector2(local.x, local.z))
	if by != null:
		_pointer_ctrl = Haptics.controller_of(by)
	if hit == _pointer_key:
		return
	if _pointer_key >= 0:
		_set_key(_pointer_key, false)
	if hit >= 0:
		_set_key(hit, true)
	Haptics.click(_pointer_ctrl, hit >= 0, HAPTIC_KEY)
	_pointer_key = hit


## Pointer released or left the field — let go of whatever it was holding.
func pointer_release() -> void:
	if _pointer_key >= 0:
		_set_key(_pointer_key, false)
		_pointer_key = -1
		Haptics.click(_pointer_ctrl, false, HAPTIC_KEY)
	_pointer_ctrl = null
	_sync_key_outline()


## Blended legend material -> its copy drawn ahead of the hover outline, shared by every board.
static var _legend_mats: Dictionary = {}


## A cap's legend is a blended surface. The outline's depth primer (foveation on) sorts at
## MASK_RENDER_PRIORITY - 2 and would hide a legend drawn after it, so the legends go first.
func _sort_legends_under_outline(cap: MeshInstance3D) -> void:
	for s in cap.mesh.get_surface_count():
		var m := cap.mesh.surface_get_material(s) as BaseMaterial3D
		if m == null or m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
			continue
		if not _legend_mats.has(m):
			var early := m.duplicate() as BaseMaterial3D
			early.render_priority = PickableHighlight.MASK_RENDER_PRIORITY - 3
			_legend_mats[m] = early
		cap.set_surface_override_material(s, _legend_mats[m])


## The pointer is over the key field at this world point: outline the cap under it.
func pointer_hover_at(at: Vector3, by: Node3D = null) -> void:
	var local := _key_root.to_local(at)
	_hover_pointer = by
	_set_hover_key(_key_at(Vector2(local.x, local.z)))


## The pointer left the key field. Another pointer's exit leaves this one's outline.
func pointer_hover_end(by: Node3D = null) -> void:
	if by == _hover_pointer:
		_hover_pointer = null
		_set_hover_key(-1)


func _set_hover_key(index: int) -> void:
	if index == _hover_key:
		_sync_key_outline()
		return
	_hover_key = index
	if index >= 0:
		if _key_outline == null:
			_key_outline = WidgetOutline.attach(self)
		_key_outline.set_source(_keys[index]["mesh"] as MeshInstance3D)
	set_process(index >= 0)
	# Now, not next _process: the old cap's ring must not linger a frame.
	_sync_key_outline()


## Green while hovered, amber while the pointer holds it down (VRButton's colors).
func _sync_key_outline() -> void:
	if _key_outline == null:
		return
	_key_outline.set_color(WidgetOutline.ACTIVE_COLOR if _hover_key >= 0 and _hover_key == _pointer_key
		else WidgetOutline.HOVER_COLOR)
	_key_outline.sync(_hover_key >= 0)


func _process(_delta: float) -> void:
	# Every frame while shown: the board moves in a hand and the cap sinks when pressed.
	_sync_key_outline()


func _key_at(p: Vector2) -> int:
	for i in range(_keys.size()):
		if (_keys[i]["rect"] as Rect2).has_point(p):
			return i
	return -1


func _set_key(index: int, down: bool) -> void:
	var key: Dictionary = _keys[index]
	_set_cap_pressed(key, down)
	_send_key(int(key["keycode"]), down)


## Sink or raise one cap. The legend is a separate Label3D floating just above the
## cap, so it has to travel with it or a pressed key keeps its lettering hovering
## at rest height. Single place for the move: the real-keyboard path used to
## duplicate it and could only ever drift.
func _set_cap_pressed(key: Dictionary, down: bool) -> void:
	var sink := PRESS_TRAVEL if down else 0.0
	(key["mesh"] as MeshInstance3D).position.y = float(key["base_y"]) - sink
	var lbl := key["label"] as Label3D
	if lbl != null:
		lbl.position.y = float(key["label_base_y"]) - sink


func _release_all() -> void:
	pointer_release()
	for name_key: String in _hand_pressed:
		var idx: int = _hand_pressed[name_key]
		if idx >= 0:
			_set_key(idx, false)
	_hand_pressed.clear()
	for keycode: int in _os_down.keys():
		_os_key(keycode, false, 0)
	_os_down.clear()
	_os_shift_held = false
	_refresh_shift_labels()


## True while a SHIFT is held — either on-board cap (either hand) or a real
## keyboard's Shift while this board owns the OS-keyboard feed.
func _shift_held() -> bool:
	if _os_shift_held:
		return true
	for name_key: String in _hand_pressed:
		var idx: int = _hand_pressed[name_key]
		if idx >= 0 and int(_keys[idx]["keycode"]) in [RK.lshift, RK.rshift]:
			return true
	return false


## Swap every keycap's label between its normal and shifted glyph to match the
## current shift state. Cheap: only touches labels when the state flips.
func _refresh_shift_labels() -> void:
	var want := _shift_held()
	if want == _labels_shifted:
		return
	_labels_shifted = want
	for k: Dictionary in _keys:
		var lbl := k["label"] as Label3D
		if lbl == null:
			continue
		var text: String = k["shift_text"] if want else k["base_text"]
		if lbl.text == text:
			continue
		lbl.text = text
		lbl.font_size = 18 if text.length() == 1 else 9


# ── Key routing ───────────────────────────────────────────────────────────────

func _send_key(keycode: int, down: bool) -> void:
	if _connected_system == null:
		return
	var character := 0
	if keycode >= 32 and keycode <= 126:
		character = keycode
		if _shift_held():
			if keycode >= 97 and keycode <= 122:
				character = keycode - 32           # uppercase letters
			elif SHIFT_MAP.has(keycode):
				character = int(SHIFT_MAP[keycode])  # US shifted symbols ($, :, ...)
	# The machine's one key path: netplay schedule, else port 0, and its model hears it.
	_connected_system._core_key(keycode, down, character)


## Real-keyboard passthrough: while this board is PICKED UP and plugged, keys
## from a physical keyboard (desktop OS, or a Bluetooth keyboard on Quest)
## drive it — offline straight to the core, during netplay through the
## deterministic schedule. The matching virtual keycap sinks for feedback.
## (The C++ raw OS path is suppressed via SetOsKeyboardCapture while active.)
func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or key.is_echo():
		return

	# Aimed at and not held: the same toggle key hands the computer the real keyboard and mouse.
	if not _desktop_held and KeyboardCapture.aimed_toggle(_connected_system, self, _aimed, key):
		get_viewport().set_input_as_handled()
		return

	# On a PC the toggle keys (re)start the PC capture; the keys it is already running on are
	# the hub's (it reads them ahead of this node), so only the OFF -> ON edge arrives here.
	if _desktop_held and _connected_system != null and key.pressed \
			and KeyboardCapture.is_toggle_key(key.keycode) and KeyboardCapture.eligible(_connected_system):
		KeyboardCapture.begin(_connected_system, self, "toggle key")
		get_viewport().set_input_as_handled()
		return

	# Scroll Lock and F3 both toggle capture. Tested BEFORE the capture
	# gate below — behind it, the toggle could only ever switch capture off.
	if _capture != null and _capture.handle_key(key):
		get_viewport().set_input_as_handled()
		return

	if not _os_capture_active():
		return
	if _handle_os_key(key, key.is_pressed()):
		get_viewport().set_input_as_handled()


## KeyboardCaptureHub's door: one real key from the captured desktop, typed on this board.
func capture_os_key(event: InputEventKey, pressed: bool) -> void:
	_handle_os_key(event, pressed)


## KeyboardCaptureHub let go of the keys it typed (capture over, window out of focus).
func capture_release_keys() -> void:
	_release_all()


## The PC capture began or ended: Scroll Lock's lamp shows it, as it shows a controller capture.
func keyboard_capture_changed(on: bool) -> void:
	_kb_captured = on
	_light_scroll_lock(on)
	_release_all()
	_hover_pointer = null
	_set_hover_key(-1)
	var field := _key_root.get_node_or_null("KeyPointerField") as KeyboardKeyField
	if field != null:
		field.set_captured(on)
	_refresh_pc_hint()


## Route one real-keyboard transition. Returns true when consumed.
## Takes the whole event: GodotKeyToRetroKey reads its `location` to tell the
## left and right Shift/Ctrl/Alt/Super apart, which a bare keycode cannot.
func _handle_os_key(event: InputEventKey, pressed: bool) -> bool:
	# A virtual keyboard sends a character and no key: it becomes the key (and the Shift) a real one would have sent.
	if KeyboardVirtualKeys.is_virtual(event):
		var expanded := KeyboardVirtualKeys.expand(event)
		if expanded.is_empty():
			print("[Keyboard] virtual key U+%04X has no key on a US layout: not typed" % event.unicode)
			return false
		for e: InputEventKey in expanded:
			_handle_os_key(e, e.pressed)
		return true
	# F11 is the desktop's fullscreen unless the machine keeps it (and Ctrl+F11 always is).
	if PhysicalKeyboard.f11_passes(event, _connected_system):
		return false
	var lib: Libretro = _connected_system.get_libretro_node()
	if lib == null:
		return false
	var keycode: int = lib.GodotKeyToRetroKey(event)
	if keycode == 0:
		return false
	var character := int(event.unicode)
	if character == 0 and keycode >= 32 and keycode <= 126:
		character = keycode
	if pressed:
		_os_down[keycode] = true
	else:
		_os_down.erase(keycode)
	_os_key(keycode, pressed, character)
	return true


## One real key on this board, from capture or a bound PhysicalKeyboard: a real Shift relabels
## the caps as an on-board SHIFT does, the matching cap sinks, and the key goes to the machine.
func _os_key(keycode: int, pressed: bool, character: int) -> void:
	if keycode in [RK.lshift, RK.rshift]:
		_os_shift_held = pressed
		_refresh_shift_labels()
	var idx: int = _key_index_by_code.get(keycode, -1)
	if idx >= 0:
		_set_cap_pressed(_keys[idx], pressed)
	if _connected_system != null:
		_connected_system._core_key(keycode, pressed, character)


# ── Physical keyboard (PhysicalKeyboard) ─────────────────────────────────────
# The headset's paired keyboard bound to this board from its menu, as a pad's
# "Physical controller" binds a real pad: typed keys sink these caps and go to the
# machine it is plugged into, nothing held and no capture.

## A keyboard object: KeyboardCapture treats it as every keyboard is treated (aim or grab, F3, hold F3 to let go).
func has_keyboard() -> bool:
	return true


func set_physical_keyboard(on: bool) -> void:
	if on:
		PhysicalKeyboard.bind(self, _os_key, _translate_key,
			func() -> bool: return _connected_system != null, "the keyboard (%s)" % name)
	else:
		PhysicalKeyboard.unbind(self)


func _translate_key(event: InputEventKey) -> int:
	if _connected_system == null:
		return 0
	var lib: Libretro = _connected_system.get_libretro_node()
	return lib.GodotKeyToRetroKey(event) if lib != null else 0


## The generic object menu's row (ObjectOptionsPanel): the real keyboard (a headset's paired one, or
## the desktop's) types on this board and moves its keys. Its note says how to let go.
func options_choices() -> Array:
	return [{"caption": "Physical keyboard", "items": ["None", "Keyboard"],
		"selected": 1 if PhysicalKeyboard.bound_to(self) else 0,
		"note": "Your real keyboard types on this keyboard and moves its keys. " + PhysicalKeyboard.UNBIND_HINT}]


func options_choose(row: int, item: int) -> void:
	if row == 0:
		set_physical_keyboard(item == 1)

# ── Capture teardown ──────────────────────────────────────────────────────────

func _exit_tree() -> void:
	# The cable is not a child, so a despawn would otherwise leave its plug and
	# rope standing in the room (RetroController._exit_tree).
	if is_instance_valid(_cable_instance):
		_cable_instance.queue_free()
	if _capture:
		_capture.release()
	KeyboardCapture.end(_connected_system, self)
	super._exit_tree()
