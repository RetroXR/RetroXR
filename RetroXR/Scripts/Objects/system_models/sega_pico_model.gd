## RetroSystemModelPico — a primitive Sega Pico at the sizes of RetroXR-models' sega/pico/console: a base 379 wide
## and 286 deep lying flat, a lid standing at its back leaning 28 degrees, the Storyware cartridge seated in the
## lid's right half and its pages' bay in the left.
##
## What it feeds Genesis Plus GX, which reads all of it on port 0 (libretro.c, DEVICE_PICO):
##   the pad        the pointer (its full range is the pad), and the mouse's left button while the pen or a
##                  finger is on it (the pen pressing);
##   the red button the mouse's right button;
##   the four keys  the joypad's directions;
##   the pages      the wheel: one notch a page, down to turn on, up to turn back (the core counts them).
## The pen is wired to the console (PicoPen, built by the gear rack) and its tip pokes.
class_name RetroSystemModelPico
extends RetroSystemModelDefault

const PEN_SCENE := "res://Scenes/Objects/peripherals/pico_pen.tscn"
## The pen's cord (m). Not measured: long enough to reach every corner of the pad from the channel.
const PEN_CORD := 0.75
## The pen lying in its channel, tip under the hood toward the lid.
const PEN_REST := Vector3(0.158, 0.026, 0.016)
## The pages a Storyware cartridge has as the sensors read them: closed (0) to the last spread (6).
const PAGE_COUNT := 7

const MOUSE_LEFT := 1 << 2
const MOUSE_RIGHT := 1 << 3
const MOUSE_WHEEL_UP := 1 << 4
const MOUSE_WHEEL_DOWN := 1 << 5

## The base, and its strip under the pen's channel (the channel is open to the hand).
const _BASE_BOX := Vector3(0.3365, 0.028, 0.286)
const _BASE_POS := Vector3(-0.02125, 0.014, -0.007)
const _CHANNEL_BOX := Vector3(0.0425, 0.014, 0.286)
const _CHANNEL_POS := Vector3(0.16825, 0.007, -0.007)
## The lid, in its own frame (Lid: x across, y up its face, z out of it).
const _LID_BOX := Vector3(0.379, 0.245, 0.030)
const _LID_POS := Vector3(0.0, 0.1345, -0.019)

const PAD_SIZE := Vector2(0.225, 0.168)
const PAD_POS := Vector3(0.016, 0.0285, 0.007)
const RED_POS := Vector3(-0.139, 0.028, 0.009)
const KEYS_POS := Vector3(-0.139, 0.028, 0.068)
const KEY_OFF := 0.016
const PAGE_ROW_Z := -0.090

var _pad: PicoPad = null
var _red: VRButton = null
var _keys: Dictionary = {}
var _page_prev: VRButton = null
var _page_next: VRButton = null
var _page_label: Label3D = null
## The page the cartridge is open at, and the one the core has been told of.
var _page := 0
var _core_page := 0
var _pen_down := false
var _sent_mouse := -1
var _sent_pad := -1


## The pad: a HandheldTouchPad whose touch is also the pen pressing.
class PicoPad extends HandheldTouchPad:
	var on_press: Callable = Callable()

	func send_local(idx: int, p: Vector2, pressed: bool) -> void:
		super(idx, p, pressed)
		if on_press.is_valid():
			on_press.call(pressed)


func brings_own_body() -> bool:
	return true


func get_controller_port_count() -> int:
	return 0


func _ready() -> void:
	_build_pad()
	_build_keys()
	_build_pages()
	await get_tree().process_frame
	if is_inside_tree() and _pad != null:
		for node in XrControllers.all(get_tree()):
			_pad.controllers.append(node as XRController3D)


func _process(delta: float) -> void:
	var host := get_parent()
	if host == null or host.get("is_powered_on") != true:
		return
	if _pad != null:
		_pad.process_fingertips(delta)
	_feed(host)


# ── what the core is told ─────────────────────────────────────────────────────

func _feed(host: Node) -> void:
	var lib: Object = host.call("get_libretro_node") if host.has_method("get_libretro_node") else null
	if lib == null:
		return
	var pad := 0
	for bit: int in _keys:
		if (_keys[bit] as VRButton).is_held():
			pad |= 1 << bit
	if pad != _sent_pad:
		lib.call("SetJoypadState", 0, pad, 0, 0, 0, 0)
		_sent_pad = pad
	var mouse := (MOUSE_LEFT if _pen_down else 0) | (MOUSE_RIGHT if _red != null and _red.is_held() else 0)
	# A wheel bit is one notch (the extension queues them a frame apiece): one call per page.
	var wheel := 0
	if _core_page < _page:
		wheel = MOUSE_WHEEL_DOWN
		_core_page += 1
	elif _core_page > _page:
		wheel = MOUSE_WHEEL_UP
		_core_page -= 1
	if mouse != _sent_mouse or wheel != 0:
		lib.call("SetMouseState", 0, 0, 0, mouse | wheel)
		# Cleared by the next call: an extension that holds the bit would turn on every frame.
		_sent_mouse = -1 if wheel != 0 else mouse


func _on_pen_press(pressed: bool) -> void:
	_pen_down = pressed


## Turn the cartridge's pages by `by` (the page buttons), within the book.
func turn_pages(by: int) -> void:
	set_page(_page + by)


func set_page(page: int) -> void:
	_page = clampi(page, 0, PAGE_COUNT - 1)
	if _page_label != null:
		_page_label.text = "PAGE %d" % _page


func get_page() -> int:
	return _page


## The core starts at the cover: so does the book.
func on_power_on() -> void:
	super()
	_page = 0
	_core_page = 0
	_sent_mouse = -1
	_sent_pad = -1
	set_page(0)


func on_power_off() -> void:
	super()
	_pen_down = false
	if _pad != null:
		_pad.release_all()


# ── the pen ───────────────────────────────────────────────────────────────────

func captive_gear() -> Array:
	var host := get_parent() as Node3D
	var entry := get_node_or_null("PenCordAnchor") as Node3D
	if host == null or entry == null:
		return []
	var to_host := host.global_transform.affine_inverse() * global_transform
	return [{"scene": PEN_SCENE, "kind": "pico_pen", "player": 0, "side": 0, "cord": PEN_CORD,
			"entry": entry, "rest": to_host * Transform3D(Basis(), PEN_REST), "front": Vector3.RIGHT}]


# ── fitting out ───────────────────────────────────────────────────────────────

func configure_collision(host: Node3D) -> void:
	for path in ["CollisionShape3D", "PointerArea/CollisionShape3D"]:
		var col := host.get_node_or_null(path) as CollisionShape3D
		if col == null or not (col.shape is BoxShape3D):
			continue
		col.shape = col.shape.duplicate()
		(col.shape as BoxShape3D).size = _BASE_BOX
		col.position = _BASE_POS
		var body := col.get_parent() as CollisionObject3D
		_add_box(body, "ChannelCollisionShape3D", _CHANNEL_BOX, Transform3D(Basis(), _CHANNEL_POS))
		var lid := get_node_or_null("Lid") as Node3D
		if lid != null:
			_add_box(body, "LidCollisionShape3D", _LID_BOX, lid.transform * Transform3D(Basis(), _LID_POS))


func _add_box(body: CollisionObject3D, node_name: String, size: Vector3, xf: Transform3D) -> void:
	if body == null or body.has_node(node_name):
		return
	var col := CollisionShape3D.new()
	col.name = node_name
	var box := BoxShape3D.new()
	box.size = size
	col.shape = box
	body.add_child(col)
	col.transform = xf


func configure_buttons(power_btn: VRButton, reset_btn: VRButton, eject_btn: VRButton) -> void:
	super(power_btn, reset_btn, eject_btn)
	_seat(power_btn, "PowerSeat")
	_seat(reset_btn, "ResetSeat")


func _seat(btn: Node3D, seat_path: String) -> void:
	var seat := get_node_or_null(seat_path) as Node3D
	if btn == null or seat == null:
		return
	btn.global_transform = seat.global_transform
	btn.scale = Vector3(0.4, 0.4, 0.4)


func configure_cartridge_slot(slot: Node3D) -> void:
	var seat := get_node_or_null("Lid/CartSeat") as Node3D
	if seat != null:
		slot.global_transform = seat.global_transform
	var v := slot.get_node_or_null("SlotVisual") as MeshInstance3D
	if v != null:
		v.visible = false


## Down the lid's face, tab first into the socket in its ledge.
func get_cartridge_insert_direction() -> Vector3:
	var lid := get_node_or_null("Lid") as Node3D
	return -lid.global_transform.basis.y.normalized() if lid != null else Vector3.DOWN


## A/V OUT is the Mega Drive 2's 9-pin mini-DIN, on the right side.
func av_ports_are_multi_way() -> bool:
	return true


func av_multi_port_scene() -> String:
	return "res://Scenes/Objects/system_models/genesis/genesis_av_port.tscn"


func configure_av_ports(ports: Array) -> void:
	if ports.is_empty():
		return
	var port := ports[0] as Node3D
	var seat := get_node_or_null("AvSeat") as Node3D
	if port == null or seat == null:
		return
	port.transform = seat.transform
	if port is MultiAvPort:
		(port as MultiAvPort).draw_jack(true)


func prints_own_name() -> bool:
	return true


# ── the controls, built here so their caps are in place before they enter the tree ──

func _build_pad() -> void:
	_pad = PicoPad.new()
	_pad.name = "PadTouch"
	_pad.collision_layer = VRButton.POINTABLE_LAYER | 1
	_pad.pad_size = PAD_SIZE
	_pad.label = "pico pad"
	_pad.model = self
	_pad.on_press = _on_pen_press
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(PAD_SIZE.x, 0.002, PAD_SIZE.y)
	shape.shape = box
	_pad.add_child(shape)
	add_child(_pad)
	_pad.position = PAD_POS
	_pad.host = get_parent()


func _build_keys() -> void:
	_red = _button("RedButton", RED_POS, 0.0195, 0.006, Color(0.86, 0.16, 0.14))
	var offsets := {
		ControllerBindings.JOYPAD_UP: [Vector3(0, 0, -KEY_OFF), Color(0.95, 0.95, 0.92)],
		ControllerBindings.JOYPAD_LEFT: [Vector3(-KEY_OFF, 0, 0), Color(0.55, 0.36, 0.75)],
		ControllerBindings.JOYPAD_RIGHT: [Vector3(KEY_OFF, 0, 0), Color(0.3, 0.7, 0.35)],
		ControllerBindings.JOYPAD_DOWN: [Vector3(0, 0, KEY_OFF), Color(0.95, 0.55, 0.15)],
	}
	for bit: int in offsets:
		var row: Array = offsets[bit]
		_keys[bit] = _button("Key%d" % bit, KEYS_POS + (row[0] as Vector3), 0.0075, 0.004, row[1] as Color)


func _build_pages() -> void:
	_page_prev = _button("PagePrev", Vector3(-0.012, 0.028, PAGE_ROW_Z), 0.007, 0.004, Color(0.95, 0.8, 0.2))
	_page_next = _button("PageNext", Vector3(0.044, 0.028, PAGE_ROW_Z), 0.007, 0.004, Color(0.95, 0.8, 0.2))
	_page_prev.button_pressed.connect(turn_pages.bind(-1))
	_page_next.button_pressed.connect(turn_pages.bind(1))
	_page_label = Label3D.new()
	_page_label.name = "PageLabel"
	_page_label.font_size = 32
	_page_label.pixel_size = 0.0004
	_page_label.modulate = Color(0.2, 0.2, 0.3)
	_page_label.outline_size = 0
	add_child(_page_label)
	_page_label.transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0.016, 0.0285, PAGE_ROW_Z))
	set_page(0)


func _button(node_name: String, pos: Vector3, radius: float, height: float, color: Color) -> VRButton:
	var b := VRButton.new()
	b.name = node_name
	b.state_tint = false
	b.depress_depth = height * 0.5
	b.trigger_radius = 0.008
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(radius * 2.0, height + 0.004, radius * 2.0)
	shape.shape = box
	b.add_child(shape)
	var mesh := MeshInstance3D.new()
	mesh.name = "ButtonMesh"
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = height
	cyl.radial_segments = 24
	cyl.rings = 1
	mesh.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.5
	mesh.material_override = mat
	b.add_child(mesh)
	add_child(b)
	b.position = pos + Vector3(0, height * 0.5, 0)
	return b
