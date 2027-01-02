## ConsoleMouse -- the console makers' own mice: Sega's for the Mega Drive, Saturn and Dreamcast, NEC's for the
## PC Engine and PC-FX, Panasonic's for the 3DO, Casio's for the Loopy and Sony's for the PlayStation and PlayStation 2.
##
## One class, one scene; `kind` (set before _ready) picks the row of KINDS: the port it fits, the name the core
## lists it by, its buttons with the libretro bit each core reads for them, and the shell, built here at the sizes
## of RetroXR-models' mice. docs/dev/console-mice.md.
##
## Held: trigger = left, A = right, B = the third button, the stick's click = the fourth. Every button also takes
## a fingertip.
##
## A mod dresses one through ModApi.dress(&"ConsoleMouse", ...) and returns unless `kind` is its own: it replaces
## MouseVisual/Model (buttons by the names in KINDS, each under its "<name>Pivot"), moves CableAttachPoint to the
## model's CordExit and sets plug_mesh_path.
class_name ConsoleMouse
extends RetroMouse

const MM := 0.001
const WHEEL := "Wheel"
## The spawn token: this + a kind.
const SPAWN_PREFIX := "console_mouse:"
## libretro's RETRO_DEVICE_ID_MOUSE_BUTTON_4.
const BTN_4 := 1 << 9
## Not a mouse button: the PC Engine core reads SELECT off the port's joypad (SetJoypadExtraButtons).
const PAD_SELECT := 1 << 16
const PAD_SELECT_BIT := 1 << 2

const _SATURN_BODY := [[57.3, 5.3, 12.9], [54.3, 13.7, 16.3], [48.5, 21.1, 19.4], [39.3, 27.6, 23.7], [25.4, 32.5, 28.1],
	[9.2, 34.1, 30.0], [-6.9, 33.7, 28.6], [-23.1, 32.5, 24.8], [-37.0, 30.8, 19.6], [-46.2, 29.3, 16.2], [-53.1, 28.0, 13.2],
	[-57.4, 15.9, 8.7]]
const _PSX_BODY := [[54.5, 5.4, 15.3], [51.6, 14.3, 21.6], [46.1, 22.1, 26.9], [37.3, 28.6, 31.2], [24.0, 32.0, 36.1],
	[8.5, 32.0, 37.7], [-7.0, 31.6, 34.3], [-22.4, 30.9, 29.5], [-35.7, 29.9, 25.6], [-44.5, 28.5, 22.6], [-51.2, 23.8, 18.9],
	[-54.8, 14.6, 13.0]]
const _SATURN_KEYS := [
	{"name": "LeftButton", "bit": MOUSE_BTN_LEFT, "turn": 1.0, "box": [-32.0, -13.6, -55.0, -10.0]},
	{"name": "RightButton", "bit": MOUSE_BTN_RIGHT, "turn": 1.0, "box": [13.6, 32.0, -55.0, -10.0]},
	{"name": "MiddleButton", "bit": MOUSE_BTN_MIDDLE, "turn": 1.0, "box": [-13.0, 13.0, -55.5, -25.4]},
	{"name": "StartButton", "bit": BTN_4, "sink": Vector3(0.0, -0.8, 0.0), "box": [-9.9, 9.9, -24.4, -18.0]}]
const _PSX_KEYS := [
	{"name": "LeftButton", "bit": MOUSE_BTN_LEFT, "turn": 0.75, "box": [-30.2, 2.4, -53.0, -21.7]},
	{"name": "RightButton", "bit": MOUSE_BTN_RIGHT, "turn": 0.75, "box": [3.1, 30.2, -53.0, -21.7]}]

## body: the shell over its length, [z, half width, height] in mm, the palm's end first. keys: box is
## [x0, x1, z0, z1] on the shell; turn is degrees about its pivot's X, sink mm. third / fourth: what B and the
## stick's click press.
const KINDS := {
	"dreamcast": {"label": "Dreamcast Mouse", "systemid": "dreamcast", "size": [69.9, 35.1, 126.5], "mid": 18.0,
		"exit": [0.0, 3.6, -45.2], "case": Color8(214, 214, 208), "key": Color8(222, 222, 216), "plug": [22.0, 11.5, 11.0],
		"third": MOUSE_BTN_MIDDLE, "wheel": [-15.3, 14.95, 11.7],
		"body": [[80.8, 3.7, 13.7], [77.5, 12.1, 21.5], [71.2, 20.5, 28.3], [61.0, 28.3, 32.1], [45.9, 33.7, 34.6], [28.2, 35.0, 34.8],
			[10.5, 34.2, 32.0], [-7.3, 31.8, 27.2], [-22.4, 28.1, 22.5], [-32.6, 18.2, 14.3], [-40.0, 6.0, 7.0]],
		"keys": [{"name": "LeftButton", "bit": MOUSE_BTN_LEFT, "turn": 1.0, "box": [-29.7, -3.4, -36.0, 0.8]},
			{"name": "RightButton", "bit": MOUSE_BTN_RIGHT, "turn": 1.0, "box": [3.4, 29.7, -36.0, 0.8]},
			{"name": "SideButton", "bit": MOUSE_BTN_MIDDLE, "sink": Vector3(0.6, 0.0, 0.0), "side": [5.8, -1.2, 9.0, 18.0]}]},
	"pcengine": {"label": "PC Engine Mouse", "systemid": "tg16", "size": [67.9, 34.6, 125.0], "mid": -1.7,
		"exit": [0.0, 5.1, -80.6], "case": Color8(205, 205, 200), "key": Color8(214, 214, 209), "plug": [],
		"third": MOUSE_BTN_MIDDLE, "fourth": PAD_SELECT,
		"body": [[60.6, 5.8, 17.7], [56.9, 15.8, 21.6], [49.8, 24.7, 24.4], [38.5, 31.4, 28.4], [21.5, 33.3, 32.6], [1.6, 33.8, 33.8],
			[-18.2, 33.8, 34.0], [-38.1, 31.9, 29.2], [-55.1, 18.2, 20.0], [-64.0, 5.5, 10.1]],
		"keys": [{"name": "LeftButton", "bit": MOUSE_BTN_LEFT, "turn": 0.97, "box": [-30.3, -0.5, -55.0, 1.1]},
			{"name": "RightButton", "bit": MOUSE_BTN_RIGHT, "turn": 0.97, "box": [0.5, 30.3, -55.0, 1.1]},
			{"name": "RunButton", "bit": MOUSE_BTN_MIDDLE, "sink": Vector3(0.6, 0.0, 0.0), "side": [8.3, -0.1, 7.0, 10.0]},
			{"name": "SelectButton", "bit": PAD_SELECT, "sink": Vector3(0.6, 0.0, 0.0), "side": [8.3, -15.5, 7.0, 10.0]}]},
	"pcfx": {"label": "PC-FX Mouse", "systemid": "pcfx", "size": [65.1, 35.4, 113.0], "mid": -1.5,
		"exit": [2.4, 7.1, -58.0], "case": Color8(208, 208, 204), "key": Color8(214, 214, 210), "plug": [19.0, 9.0, 10.0],
		"body": [[54.5, 5.2, 12.9], [51.5, 14.1, 21.7], [45.9, 21.9, 28.1], [36.9, 28.4, 32.7], [23.3, 31.9, 35.0], [7.5, 32.6, 35.2],
			[-8.3, 32.0, 32.8], [-24.1, 30.8, 28.3], [-37.7, 29.6, 23.9], [-46.7, 27.1, 20.8], [-53.5, 17.7, 14.9], [-56.5, 6.0, 9.0]],
		"keys": [{"name": "LeftButton", "bit": MOUSE_BTN_LEFT, "turn": 0.8, "box": [-30.6, 1.4, -53.0, -21.1]},
			{"name": "RightButton", "bit": MOUSE_BTN_RIGHT, "turn": 0.8, "box": [2.0, 30.6, -53.0, -21.1]}]},
	"loopy": {"label": "Loopy Mouse", "systemid": "loopy", "size": [54.0, 31.4, 101.0], "mid": -2.0,
		"exit": [-1.0, 3.75, -52.5], "case": Color8(133, 137, 166), "key": Color8(139, 143, 172), "plug": "loopy",
		"body": [[48.3, 20.5, 12.5], [44.0, 24.0, 17.0], [39.0, 26.5, 23.4], [31.0, 27.0, 28.9], [20.0, 26.9, 31.1], [6.0, 26.7, 30.3],
			[-8.0, 26.4, 27.6], [-22.0, 25.6, 23.6], [-34.0, 24.5, 19.6], [-43.0, 23.4, 15.2], [-49.3, 21.2, 12.2]],
		"keys": [{"name": "LeftButton", "bit": MOUSE_BTN_LEFT, "turn": 1.01, "box": [-25.5, -0.4, -48.2, -19.5]},
			{"name": "RightButton", "bit": MOUSE_BTN_RIGHT, "turn": 1.01, "box": [0.4, 25.5, -48.2, -19.5]}]},
	"3do": {"label": "3DO Mouse", "systemid": "3do", "size": [58.2, 29.4, 100.0], "mid": -1.5,
		"exit": [0.0, 7.8, -51.5], "case": Color8(58, 58, 60), "key": Color8(66, 66, 68), "plug": "de9",
		"third": MOUSE_BTN_MIDDLE,
		"body": [[48.1, 26.5, 15.2], [45.5, 28.7, 17.6], [40.5, 28.9, 20.0], [32.5, 28.9, 23.5], [20.5, 28.9, 26.9], [6.5, 29.0, 29.1],
			[-7.5, 29.0, 28.9], [-21.5, 29.0, 26.7], [-33.5, 29.1, 23.5], [-41.5, 29.1, 20.3], [-48.2, 27.4, 17.0]],
		"keys": [{"name": "LeftButton", "bit": MOUSE_BTN_LEFT, "turn": 1.0, "box": [-28.5, -10.3, -48.0, -19.5]},
			{"name": "MiddleButton", "bit": MOUSE_BTN_MIDDLE, "turn": 1.0, "box": [-9.5, 9.5, -48.0, -19.5]},
			{"name": "RightButton", "bit": MOUSE_BTN_RIGHT, "turn": 1.0, "box": [10.3, 28.5, -48.0, -19.5]}]},
	"ps2": {"label": "PlayStation 2 USB Mouse", "systemid": "ps2", "usb": true, "size": [52.8, 25.9, 96.3], "mid": -1.5,
		"exit": [-3.0, 4.8, -49.6], "case": Color8(30, 30, 33), "key": Color8(36, 36, 39), "plug": "usb",
		"third": MOUSE_BTN_MIDDLE, "wheel": [-25.4, 12.0, 9.2], "wheel_press": true,
		"body": [[46.3, 4.8, 10.7], [43.8, 12.1, 17.0], [38.9, 18.4, 22.6], [31.2, 23.3, 25.4], [19.7, 25.8, 25.6], [6.2, 26.4, 24.6],
			[-7.3, 25.6, 23.0], [-20.7, 23.7, 20.4], [-32.3, 21.9, 17.6], [-40.0, 19.5, 14.4], [-45.8, 10.5, 10.5], [-48.6, 4.9, 6.6]],
		"keys": [{"name": "LeftButton", "bit": MOUSE_BTN_LEFT, "turn": 0.76, "box": [-24.0, -3.8, -45.5, -15.6]},
			{"name": "RightButton", "bit": MOUSE_BTN_RIGHT, "turn": 0.76, "box": [3.8, 24.0, -45.5, -15.6]}]},
	"psx": {"label": "PlayStation Mouse", "systemid": "psx", "size": [64.1, 37.8, 110.6], "mid": 0.0,
		"exit": [2.5, 7.2, -54.2], "case": Color8(178, 178, 180), "key": Color8(184, 184, 186), "plug": "psx",
		"body": _PSX_BODY, "keys": _PSX_KEYS},
	"saturn": {"label": "Shuttle Mouse (HSS-0102)", "systemid": "saturn", "size": [68.2, 30.1, 115.5], "mid": 0.0,
		"exit": [0.0, 5.1, -56.2], "case": Color8(120, 122, 126), "key": Color8(130, 132, 136), "plug": [24.0, 8.0, 12.0],
		"third": MOUSE_BTN_MIDDLE, "fourth": BTN_4, "body": _SATURN_BODY, "keys": _SATURN_KEYS},
	"saturn_white": {"label": "Shuttle Mouse (HSS-0139)", "systemid": "saturn", "size": [68.2, 30.1, 115.5], "mid": 0.0,
		"exit": [0.0, 5.1, -56.2], "case": Color8(216, 216, 212), "key": Color8(222, 222, 218), "plug": [24.0, 8.0, 12.0],
		"third": MOUSE_BTN_MIDDLE, "fourth": BTN_4, "body": _SATURN_BODY, "keys": _SATURN_KEYS},
	"megamouse": {"label": "Mega Mouse (MK-1645)", "systemid": "genesis", "size": [66.5, 32.9, 113.9], "mid": 0.0,
		"exit": [0.0, 5.2, -52.3], "case": Color8(34, 34, 36), "key": Color8(44, 44, 47), "plug": "de9",
		"third": WHEEL_DOWN_BIT, "fourth": MOUSE_BTN_MIDDLE,
		"body": [[56.5, 4.1, 22.3], [53.5, 10.9, 25.0], [47.8, 16.9, 27.6], [38.7, 22.4, 30.6], [25.1, 28.0, 32.7], [9.1, 32.0, 32.1],
			[-6.8, 33.2, 28.6], [-22.8, 31.9, 23.5], [-36.5, 27.2, 18.5], [-45.6, 21.6, 15.1], [-52.4, 14.8, 12.8], [-56.6, 5.0, 11.0]],
		"keys": [{"name": "LeftButton", "bit": MOUSE_BTN_LEFT, "turn": 1.0, "box": [-30.0, -9.5, -50.0, -24.1]},
			{"name": "MiddleButton", "bit": WHEEL_DOWN_BIT, "turn": 1.0, "box": [-8.5, 8.5, -55.0, -31.8]},
			{"name": "RightButton", "bit": MOUSE_BTN_RIGHT, "turn": 1.0, "box": [9.5, 30.0, -50.0, -24.1]},
			{"name": "StartButton", "bit": MOUSE_BTN_MIDDLE, "sink": Vector3(0.0, -0.8, 0.0), "box": [-18.0, -11.4, -17.9, 1.4]}]},
	"segamouse": {"label": "Sega Mouse (HAA-2651)", "systemid": "genesis", "size": [53.8, 41.1, 104.0], "mid": -7.0,
		"exit": [0.0, 19.6, -58.3], "case": Color8(36, 36, 39), "key": Color8(64, 66, 72), "plug": "de9",
		"body": [[44.6, 9.1, 23.5], [41.9, 19.1, 31.2], [36.7, 25.0, 37.0], [28.4, 26.9, 39.9], [15.9, 25.2, 41.1], [1.3, 23.6, 40.5],
			[-13.2, 24.0, 37.9], [-27.8, 25.0, 34.4], [-40.3, 20.0, 29.8], [-48.6, 4.6, 24.2]],
		"keys": [{"name": "LeftButton", "bit": MOUSE_BTN_LEFT, "turn": 1.0, "box": [-16.5, -5.3, -43.0, -19.6]},
			{"name": "RightButton", "bit": MOUSE_BTN_RIGHT, "turn": 1.0, "box": [5.3, 16.5, -43.0, -19.6]}]},
}

const PSX_PLUG := "res://Scenes/Objects/controllers/playstation/ps1_plug.res"
const USB_PLUG := "res://imported-assets/connectors/usb_a_plug/usb_a_plug.glb"
const CORD := Color8(52, 52, 54)

@export var kind := "dreamcast"

## The name the cores list a mouse by ("MD Mouse", "PCE Mouse", "3DO Mouse", "Mouse").
var device_names := PackedStringArray(["mouse"])
## The plug's fit where it is not the platform's controller port: the PlayStation 2's mouse is USB.
var connector := ""
## Buttons this frame, before the report (the suite reads it).
var pressed := 0
var _selecting: Libretro = null
var _select_port := -1


static func kinds() -> Array:
	return KINDS.keys()


func spec() -> Dictionary:
	return KINDS[kind]


func label() -> String:
	return str(spec()["label"])


func _ready() -> void:
	if not KINDS.has(kind):
		push_warning("[ConsoleMouse] no kind %s: the Dreamcast's instead" % kind)
		kind = "dreamcast"
	var s := spec()
	systemid = str(s["systemid"])
	if s.get("usb", false):
		connector = Connectors.USB_A
	_build_shell()
	super._ready()


func _exit_tree() -> void:
	_hold_select(false)
	super._exit_tree()


## Gloopy is told by an option that its one port holds the mouse: the machine pins it, in and out.
func on_plugged_in(system: RetroSystem, port_index: int) -> void:
	super.on_plugged_in(system, port_index)
	system.call_deferred("refresh_loopy_mouse_option")


func on_unplugged() -> void:
	_hold_select(false)
	var was := _connected_system
	super.on_unplugged()
	if is_instance_valid(was):
		was.call_deferred("refresh_loopy_mouse_option")


# ── Buttons ───────────────────────────────────────────────────────────────────

func _key_of(part: Node) -> Dictionary:
	for k: Dictionary in spec()["keys"]:
		if _norm(str(k["name"])) == _norm(part.name):
			return k
	return {}


func _cache_buttons() -> void:
	for k: Dictionary in spec()["keys"]:
		var cap := _find_button(str(k["name"]))
		if cap == null:
			push_warning("[ConsoleMouse] %s: no %s" % [kind, k["name"]])
			continue
		_anim_btns.append({"node": cap, "rest": cap.transform, "bit": int(k["bit"])})
	if spec().has("wheel"):
		var wheel := _find_button(WHEEL)
		if wheel != null:
			_anim_btns.append({"node": wheel, "rest": wheel.transform, "bit": MOUSE_BTN_MIDDLE})


func _bind_poke() -> void:
	_poke = ControlPoke.new(self)
	for e: Dictionary in _anim_btns:
		var cap := e["node"] as MeshInstance3D
		if _norm(cap.name) == _norm(WHEEL):
			_poke.targets.append(ControlPoke.scroller(cap, Vector3.FORWARD, WHEEL_NOTCH_TRAVEL, 0.004,
				MOUSE_BTN_MIDDLE if spec().get("wheel_press", false) else 0))
			continue
		var way: Vector3 = _key_of(cap).get("sink", Vector3.DOWN)
		_poke.targets.append(ControlPoke.button(cap, -1, way.normalized(), {"mask": int(e["bit"])}))


func _wheel_turn(node: Node3D) -> Transform3D:
	return super._wheel_turn(node) if _norm(node.name) == _norm(WHEEL) else Transform3D.IDENTITY


func _button_pose(entry: Dictionary, down: float) -> Transform3D:
	var rest: Transform3D = entry["rest"]
	var k := _key_of(entry["node"] as Node)
	if k.is_empty():          # the wheel
		return rest.translated(Vector3.DOWN * (BUTTON_PRESS * down)) if spec().get("wheel_press", false) else rest
	if k.has("turn"):
		return Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-float(k["turn"]) * down)), Vector3.ZERO) * rest
	return rest.translated((k["sink"] as Vector3) * (MM * down))


## A hand's or a real mouse's buttons as this mouse's: left and right as they are, the middle one the third.
func _as_own(b: int) -> int:
	var out := b & ~MOUSE_BTN_MIDDLE
	if (b & MOUSE_BTN_MIDDLE) != 0:
		out |= int(spec().get("third", 0))
	return out


## The real mouse's wheel turns this one's, where it has one.
func feed_physical(dx: int, dy: int, buttons: int) -> void:
	super(dx, dy, buttons)
	if not spec().has("wheel") or (buttons & PhysicalMouse.WHEEL_BITS) == 0:
		return
	var notch := 1 if (buttons & WHEEL_UP_BIT) != 0 else -1
	_poke_wheel_queue = clampi(_poke_wheel_queue + notch, -WHEEL_QUEUE_MAX, WHEEL_QUEUE_MAX)
	_wheel_angle_to -= notch * WHEEL_NOTCH_ANGLE


func _poll_buttons() -> int:
	var b := 0
	if is_instance_valid(_holding_ctrl):
		if _holding_ctrl.get_float("trigger") > 0.5:
			b |= MOUSE_BTN_LEFT
		if _holding_ctrl.is_button_pressed("ax_button"):
			b |= MOUSE_BTN_RIGHT
		if _holding_ctrl.is_button_pressed("by_button"):
			b |= MOUSE_BTN_MIDDLE
	elif _desktop_held:
		for pair: Array in [[MOUSE_BUTTON_LEFT, MOUSE_BTN_LEFT], [MOUSE_BUTTON_RIGHT, MOUSE_BTN_RIGHT], [MOUSE_BUTTON_MIDDLE, MOUSE_BTN_MIDDLE]]:
			if Input.is_mouse_button_pressed(int(pair[0])):
				b |= int(pair[1])
	b = _as_own(b | _phys_buttons)
	if is_instance_valid(_holding_ctrl) and _holding_ctrl.is_button_pressed("primary_click"):
		b |= int(spec().get("fourth", 0))
	pressed = b | _poked_buttons()
	_hold_select((pressed & PAD_SELECT) != 0)
	return pressed & ~PAD_SELECT


## The buttons as the shell shows them: SELECT is not among those sent as the mouse's.
func _animate_buttons(_buttons: int) -> void:
	super._animate_buttons(pressed)


## SELECT, held on the port's joypad. Not in netplay, whose schedule carries the mouse alone.
func _hold_select(on: bool) -> void:
	var core: Libretro = null
	if on and _connected_system != null and _port_index >= 0 and _connected_system.is_powered_on \
			and not NetworkManager.is_active():
		core = _connected_system.get_libretro_node()
	if core == _selecting:
		return
	if is_instance_valid(_selecting):
		_selecting.SetJoypadExtraButtons(_select_port, 0)
	_selecting = core
	_select_port = _port_index
	if core != null:
		core.SetJoypadExtraButtons(_port_index, PAD_SELECT_BIT)


# ── Plug ──────────────────────────────────────────────────────────────────────

func _dress_plug(plug: ControllerPlug) -> void:
	_cable_rope.rope_color = CORD
	if not plug_mesh_path.is_empty():
		super(plug)
		return
	var how: Variant = spec()["plug"]
	var path := PSX_PLUG if how is String and how == "psx" else (USB_PLUG if how is String and how == "usb" else "")
	if not path.is_empty():
		plug.set_plug_mesh(path)
		return
	var shape := LoopyController.plug() if how is String and how == "loopy" else (C1351Mouse.plug_shape() if how is String else _own_plug(how))
	plug.set_plug_shape(shape["mesh"], shape["exit"])


## A console's own molded plug as a block: `how` the insert's width, height and length, or [] for the PC
## Engine's round one. The origin on the port's rim, the insert out along +Z, the cord out of -Z.
static func _own_plug(how: Array) -> Dictionary:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if how.is_empty():
		C1351Mouse._tube(st, Vector3(0.0, 0.0, 7.0) * MM, 4.7 * MM, 4.7 * MM, 7.0 * MM)
		C1351Mouse._tube(st, Vector3.ZERO, 7.5 * MM, 6.5 * MM, 20.0 * MM)
		C1351Mouse._tube(st, Vector3(0.0, 0.0, -20.0) * MM, 3.4 * MM, 2.4 * MM, 10.0 * MM)
	else:
		var w := float(how[0])
		var h := float(how[1])
		var l := float(how[2])
		C1351Mouse._box(st, Vector3(w, h, l) * MM, Vector3(0.0, 0.0, l * 0.5) * MM)
		C1351Mouse._box(st, Vector3(w + 5.0, h + 4.5, 20.0) * MM, Vector3(0.0, 0.0, -10.0) * MM)
		C1351Mouse._tube(st, Vector3(0.0, 0.0, -20.0) * MM, 3.4 * MM, 2.4 * MM, 10.0 * MM)
	var mesh := st.commit()
	mesh.surface_set_material(0, AtariStMouse._paint(CORD, 0.55))
	return {"mesh": mesh, "exit": Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -30.0) * MM)}


# ── Shell ─────────────────────────────────────────────────────────────────────

## The shell's top at (x, z), mm.
static func _top(rows: Array, x: float, z: float) -> float:
	var a: Array = rows[0]
	var b: Array = rows[-1]
	for i in rows.size() - 1:
		if z <= float(rows[i][0]) and z >= float(rows[i + 1][0]):
			a = rows[i]
			b = rows[i + 1]
			break
	var t := clampf(inverse_lerp(float(a[0]), float(b[0]), z), 0.0, 1.0)
	return _crown(lerpf(float(a[1]), float(b[1]), t), lerpf(float(a[2]), float(b[2]), t), x)


static func _crown(half: float, height: float, x: float) -> float:
	return 0.8 + (height - 0.8) * pow(maxf(1.0 - pow(minf(absf(x) / half, 1.0), 2.8), 0.0), 0.42)


static func _half_at(rows: Array, z: float) -> float:
	for i in rows.size() - 1:
		if z <= float(rows[i][0]) and z >= float(rows[i + 1][0]):
			return remap(z, float(rows[i][0]), float(rows[i + 1][0]), float(rows[i][1]), float(rows[i + 1][1]))
	return float(rows[-1][1])


static func _body(rows: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mid := Vector3(0.0, 8.0, (float(rows[0][0]) + float(rows[-1][0])) * 0.5) * MM
	var rings: Array = []
	for row: Array in rows:
		var ring: Array[Vector3] = [Vector3(-float(row[1]), 0.8, float(row[0])) * MM]
		for i in range(0, 15):
			# Closer together toward the edges, where the crown turns down.
			var x := -cos(PI * float(i) / 14.0) * float(row[1])
			ring.append(Vector3(x, _crown(float(row[1]), float(row[2]), x), float(row[0])) * MM)
		ring.append(Vector3(float(row[1]), 0.8, float(row[0])) * MM)
		rings.append(ring)
	for i in rings.size() - 1:
		var a: Array[Vector3] = rings[i]
		var b: Array[Vector3] = rings[i + 1]
		for j in a.size():
			var k := (j + 1) % a.size()
			AmigaMouse._face(st, [a[j], b[j], b[k], a[k]], mid)
	for end: Array[Vector3] in [rings[0], rings[-1]]:
		for j in range(1, end.size() - 1):
			AmigaMouse._face(st, [end[0], end[j], end[j + 1], end[j + 1]], mid)
	return st.commit()


## A key: a patch of the shell standing a little proud of it, in its pivot's frame.
static func _patch(rows: Array, box: Array, pivot: Vector3) -> ArrayMesh:
	const N := 8
	const PROUD := 0.7
	const DEEP := 2.0
	var top: Array = []
	for i in N + 1:
		var z := lerpf(float(box[2]), float(box[3]), float(i) / N)
		var lim := _half_at(rows, z) * 0.97
		var row: Array[Vector3] = []
		for j in N + 1:
			var x := lerpf(clampf(float(box[0]), -lim, lim), clampf(float(box[1]), -lim, lim), float(j) / N)
			row.append(Vector3(x, _top(rows, x, z) + PROUD, z) - pivot)
		top.append(row)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mid := Vector3((float(box[0]) + float(box[1])) * 0.5, 0.0, (float(box[2]) + float(box[3])) * 0.5) - pivot
	for i in N:
		for j in N:
			AmigaMouse._face(st, [top[i][j] * MM, top[i][j + 1] * MM, top[i + 1][j + 1] * MM, top[i + 1][j] * MM], mid * MM)
	var rim: Array[Vector3] = []
	for j in N:
		rim.append(top[0][j])
	for i in N:
		rim.append(top[i][N])
	for j in N:
		rim.append(top[N][N - j])
	for i in N:
		rim.append(top[N - i][0])
	for i in rim.size():
		var a := rim[i]
		var b := rim[(i + 1) % rim.size()]
		AmigaMouse._face(st, [a * MM, b * MM, (b + Vector3.DOWN * DEEP) * MM, (a + Vector3.DOWN * DEEP) * MM], mid * MM)
	return st.commit()


func _build_shell() -> void:
	var s := spec()
	var size: Array = s["size"]
	var box := BoxShape3D.new()
	box.size = Vector3(float(size[0]), float(size[1]), float(size[2])) * MM
	var col := get_node("CollisionShape3D") as CollisionShape3D
	col.shape = box
	col.position = Vector3(0.0, float(size[1]) * 0.5, float(s["mid"])) * MM
	var aim := BoxShape3D.new()
	aim.size = box.size + Vector3(0.03, 0.035, 0.03)
	var aimed := get_node("PointerArea/CollisionShape3D") as CollisionShape3D
	aimed.shape = aim
	aimed.position = col.position
	var out: Array = s["exit"]
	(get_node("MouseVisual/CableAttachPoint") as Node3D).position = Vector3(float(out[0]), float(out[1]), float(out[2])) * MM

	var model := get_node_or_null("MouseVisual/Model") as Node3D
	if model == null or model.get_child_count() > 0:
		return          # a mod's shell is in place
	var rows: Array = s["body"]
	_mesh(model, "Body", _body(rows), s["case"], 0.5)
	for k: Dictionary in s["keys"]:
		var pivot := Node3D.new()
		pivot.name = "%sPivot" % k["name"]
		model.add_child(pivot)
		var mesh: Mesh
		if k.has("side"):
			# A button on the left flank: its height, place, height and length.
			var side: Array = k["side"]
			var at := float(side[1])
			var bar := BoxMesh.new()
			bar.size = Vector3(5.0, float(side[2]), float(side[3])) * MM
			mesh = bar
			pivot.position = Vector3(-_half_at(rows, at) + 2.0, float(side[0]), at) * MM
		else:
			var b: Array = k["box"]
			var mid := (float(b[0]) + float(b[1])) * 0.5
			var hinge := Vector3(mid, _top(rows, mid, float(b[3])), float(b[3]))
			mesh = _patch(rows, b, hinge)
			pivot.position = hinge * MM
		_mesh(pivot, str(k["name"]), mesh, s["key"], 0.45)
	var ball := SphereMesh.new()
	ball.radius = 10.5 * MM
	ball.height = 21.0 * MM
	ball.radial_segments = 16
	ball.rings = 8
	_mesh(model, "Ball", ball, Color8(70, 72, 75), 0.6).position = Vector3(0.0, 10.7, 4.0) * MM
	if s.has("wheel"):
		var w: Array = s["wheel"]
		var disc := CylinderMesh.new()
		disc.top_radius = float(w[2]) * MM
		disc.bottom_radius = disc.top_radius
		disc.height = 5.6 * MM
		disc.radial_segments = 24
		disc.rings = 1
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.append_from(disc, 0, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.ZERO))
		_mesh(model, WHEEL, st.commit(), Color8(66, 68, 72), 0.6).position = Vector3(0.0, float(w[1]), float(w[0])) * MM


static func _mesh(parent: Node3D, node_name: String, mesh: Mesh, paint: Color, rough: float) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	out.name = node_name
	out.mesh = mesh
	out.set_surface_override_material(0, AtariStMouse._paint(paint, rough))
	parent.add_child(out)
	return out
