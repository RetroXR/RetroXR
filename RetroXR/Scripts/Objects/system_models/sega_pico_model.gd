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
##
## The lid folds down over the base on its hinge (PicoLidHinge, taken by its top edge); what is on it rides it.
##
## The book's pages turn by hand (PicoPageHinge): a cartridge model's PageHinge0..5 empties, or, on a plain
## box cartridge, card pages built here. The page is the number turned, as the console's six sensors read it.
## PicoDrive's page pictures beside the ROM (<name>_0.png the cover, _1 to _6 the spreads) are printed on them.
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

## The lid shut: turned this far toward the child, its face on the deck (sega/pico/console: the closed console
## stands on the lid's foot with the base folded up against it, 118 = 90 + the lid's 28 degree lean).
const LID_CLOSED_DEG := 118.0
## The lid turns about a line this far over the knuckles' axis: about the knuckles themselves its face would close
## 14 mm into the deck (the face is 4 from the axis, the deck 18 over it), and the open lid is the same either way.
const LID_AXIS_LIFT := 0.0095
## The lid's grab: along its top edge (the handle), standing just above it so a pointer meets it before the body.
const LID_GRAB_BOX := Vector3(0.30, 0.02, 0.05)
const LID_GRAB_AT := Vector3(0.0, 0.266, -0.012)

## The pages that turn (the last is stuck to the tray), and each turned page's lift over the one before.
const TURNING := 6
const STACK_DEG := 0.8
## A box cartridge's card pages (sega/pico/cart: 151.6 x 150, about 1 thick, their middle 28.6 above the
## body's, their left edge 6 in from its left, hinged 2 in from it).
const CARD_SIZE := Vector2(0.1516, 0.150)
const CARD_T := 0.0008
const CARD_PITCH := 0.0009
const CARD_Y := 0.0286
const CARD_INSET := 0.006
const CARD_HINGE := 0.002
## Each page's index tab, in its hinge's frame: the grab (152.5 out, 49.65 up less 19.0 a page).
const TAB_X := 0.1525
const TAB_Y := 0.04965
const TAB_PITCH := 0.019
const TAB_BOX := Vector3(0.022, 0.026, 0.012)
## How far a tab's grab stands in front of the cartridge's face (_raise_tabs).
const TAB_PROUD := 0.001

var _pad: PicoPad = null
var _red: VRButton = null
var _keys: Dictionary = {}
## The seated book's page hinges, cover first.
var _book: Array = []
var _lid_turn: Node3D = null
var _lid_hinge: PicoLidHinge = null
## Page-picture loads under way (WorkerThreadPool ids): each is waited for, as every task must be.
var _art_tasks: Array[int] = []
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


## No sockets: the pen is wired in (captive_gear), so none is shown.
func has_controller_sockets() -> bool:
	return false


func _ready() -> void:
	_build_pad()
	_build_keys()
	_build_lid()
	_ride_inlet()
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
	if wheel != 0:
		print("[Pico] page %s sent to the core: it is at page %d of the book's %d" % ["down" if wheel == MOUSE_WHEEL_DOWN else "up", _core_page, _page])
	if mouse != _sent_mouse or wheel != 0:
		lib.call("SetMouseState", 0, 0, 0, mouse | wheel)
		# Cleared by the next call: an extension that holds the bit would turn on every frame.
		_sent_mouse = -1 if wheel != 0 else mouse


func _on_pen_press(pressed: bool) -> void:
	_pen_down = pressed


## Turn the core's page by `by`, within the book (the pages read it themselves: _read_pages).
func turn_pages(by: int) -> void:
	set_page(_page + by, "turned by %+d" % by)


func set_page(page: int, why: String = "set") -> void:
	var was := _page
	_page = clampi(page, 0, PAGE_COUNT - 1)
	if _page != was:
		print("[Pico] page %d -> %d (%s%s)" % [was, _page, why, "" if _page == page else ", clamped from %d" % page])


func get_page() -> int:
	return _page


## The core starts at the cover: so does the book.
func on_power_on() -> void:
	super()
	print("[Pico] powered on: the book back to the cover (%d page hinges seated)" % _book.size())
	_page = 0
	_core_page = 0
	_sent_mouse = -1
	_sent_pad = -1
	_read_pages()


func on_power_off() -> void:
	super()
	print("[Pico] powered off")
	_pen_down = false
	if _pad != null:
		_pad.release_all()


# ── the pen ───────────────────────────────────────────────────────────────────

func captive_gear() -> Array:
	var host := get_parent() as Node3D
	var entry := cord_entry(lid_part("PenCordAnchor"))
	if host == null or entry == null:
		return []
	var to_host := host.global_transform.affine_inverse() * global_transform
	return [{"scene": PEN_SCENE, "kind": "pico_pen", "player": 0, "side": 0, "cord": PEN_CORD,
			"entry": entry, "rest": to_host * Transform3D(Basis(), PEN_REST), "front": Vector3.RIGHT}]


## Where the pen's cord is tied: a shapeless Area3D at the grommet. The rope leaves out the first collision object
## above each end, and tied to the anchor itself that is the console's body, so the cord went through the console.
func cord_entry(anchor: Node3D) -> Node3D:
	if anchor == null:
		return null
	var entry := anchor.get_node_or_null("CordEntry") as Area3D
	if entry == null:
		entry = Area3D.new()
		entry.name = "CordEntry"
		entry.collision_layer = 0
		entry.collision_mask = 0
		entry.monitoring = false
		entry.monitorable = false
		anchor.add_child(entry)
	return entry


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
		var lid := lid_node()
		if lid != null:
			_add_box(body, "LidCollisionShape3D", _LID_BOX, _in_model(lid) * Transform3D(Basis(), _LID_POS))
			ride_lid(body.get_node("LidCollisionShape3D") as Node3D)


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
	var seat := lid_part(seat_path)
	if btn == null or seat == null:
		return
	btn.global_transform = seat.global_transform
	btn.scale = Vector3(0.4, 0.4, 0.4)
	if on_lid(seat):
		ride_lid(btn)


func configure_cartridge_slot(slot: Node3D) -> void:
	var seat := lid_part("CartSeat")
	if seat != null:
		slot.global_transform = seat.global_transform
		ride_lid(slot)
	var v := slot.get_node_or_null("SlotVisual") as MeshInstance3D
	if v != null:
		v.visible = false


## Down the lid's face, tab first into the socket in its ledge.
func get_cartridge_insert_direction() -> Vector3:
	var lid := lid_node()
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
	var seat := lid_part("AvSeat")
	if port == null or seat == null:
		return
	port.transform = _in_model(seat)
	if on_lid(seat):
		ride_lid(port)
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


# ── the book's pages ──────────────────────────────────────────────────────────

func play_cartridge_insert(cartridge: Node3D, _slot: Node3D) -> void:
	_book = pages_of(cartridge)
	print("[Pico] cartridge inserted: %s, %s" % [_cart_name(cartridge),
			"%d turning pages" % _book.size() if not _book.is_empty() else "NO pages (the book cannot turn; see the warning above)"])
	_read_pages()


func play_cartridge_eject(cartridge: Node3D, _slot: Node3D) -> void:
	print("[Pico] cartridge ejected: %s, it was open at page %d" % [_cart_name(cartridge), _page])
	_book = []
	set_page(0, "cartridge out")


## A cartridge as a log line names it: its ROM's file, else its node.
func _cart_name(cartridge: Node3D) -> String:
	if cartridge == null or not is_instance_valid(cartridge):
		return "<none>"
	var rom = cartridge.get("rom_path")
	return str(rom).get_file() if rom != null and not str(rom).is_empty() else "'%s' (no ROM path)" % cartridge.name


## A book's page hinges, cover first, made the first time it is seated: on its model's PageHinge0..5
## empties, or on card pages built here for a plain box cartridge.
func pages_of(cartridge: Node3D) -> Array:
	if cartridge == null:
		return []
	if cartridge.has_meta("pico_pages"):
		return cartridge.get_meta("pico_pages")
	var own := cartridge.find_child("PageHinge0", true, false) != null
	if not own and not _build_cards(cartridge):
		push_warning("[Pico] %s: no PageHinge0 in its model and no box body (CartridgeMesh) to lay card pages on: no pages" % _cart_name(cartridge))
		return []
	print("[Pico] %s: rigging its pages on %s" % [_cart_name(cartridge),
			"the model's PageHinge0..%d" % (TURNING - 1) if own else "card pages built on its box body"])
	var pages: Array = []
	for j in TURNING:
		var hinge := cartridge.find_child("PageHinge%d" % j, true, false) as Node3D
		if hinge == null:
			push_warning("[Pico] %s: PageHinge%d missing (the book needs %d): no pages" % [_cart_name(cartridge), j, TURNING])
			return []
		pages.append(_rig(hinge, j))
	_raise_tabs(cartridge, pages)
	# Each page pivots at its own height in the stack, so turned over it would keep that height and the cover
	# would lie on top: it is lowered as it turns to where the stack is mirrored, the first turned at the bottom.
	var hinges: Array = pages.map(func(g: PicoPageHinge) -> Node3D: return g.get_parent().get_parent().get_parent().get_parent())
	for j in pages.size():
		var g := pages[j] as PicoPageHinge
		g.stack = pages
		var frame := g.get_parent().get_parent().get_parent() as Node3D
		var drop := (hinges[j] as Node3D).to_local((hinges[pages.size() - 1 - j] as Node3D).global_position).z
		g.rotation_changed.connect(func(deg: float) -> void:
			frame.position.z = drop * clampf(deg / 180.0, 0.0, 1.0)
			_read_pages(g))
	cartridge.set_meta("pico_pages", pages)
	_follow_cover(cartridge, pages[0])
	_find_page_art(cartridge)
	return pages


## Each tab's grab stood up to the cartridge's face, TAB_PROUD in front of it. A model's pages lie inside its
## body (sega/pico/cart: 7.5 to 12.5 under the rims), and the cartridge's collision and pointer boxes are its
## whole body, so a tab's own box, 6 either side of its page, stood behind the face: a desktop ray met the
## cartridge first, and a control only beats what encloses it within ENCLOSURE_DEPTH, so the reticle took the
## cartridge out instead. Raised from the page up to the face (at rest, the box's +Z is the cartridge's), a tab
## is the first thing the ray meets; a tab that cannot turn yet declines it (PicoPageHinge.accepts_pointer_at).
## Card pages on a box cartridge lie on its face already, and keep their boxes.
func _raise_tabs(cartridge: Node3D, pages: Array) -> void:
	var front := -INF
	for path in ["CollisionShape3D", "PointerArea/CollisionShape3D"]:
		var col := cartridge.get_node_or_null(path) as CollisionShape3D
		if col != null and col.shape is BoxShape3D:
			var face := cartridge.to_local(col.to_global(Vector3(0, 0, (col.shape as BoxShape3D).size.z / 2.0)))
			front = maxf(front, face.z)
	if front == -INF:
		return
	for g: PicoPageHinge in pages:
		var leaf := g.get_parent() as Node3D
		if leaf.global_basis.z.normalized().dot(cartridge.global_basis.z.normalized()) < 0.99:
			continue
		var at := cartridge.to_local(g.global_position)
		var face_z := g.to_local(cartridge.to_global(Vector3(at.x, at.y, front))).z + TAB_PROUD
		var shape := g.get_node_or_null("TabBox") as CollisionShape3D
		if shape == null or face_z <= TAB_BOX.z / 2.0:
			continue
		var box := shape.shape as BoxShape3D
		box.size = Vector3(TAB_BOX.x, TAB_BOX.y, face_z + TAB_BOX.z / 2.0)
		shape.position = Vector3(0, 0, (face_z - TAB_BOX.z / 2.0) / 2.0)


## A page's hinge frame: its -Z along the page (+X), turning up (+Z) and over to -X.
func _rig(hinge: Node3D, j: int) -> PicoPageHinge:
	var frame := Node3D.new()
	frame.name = "Turn"
	hinge.add_child(frame)
	frame.basis = Basis(Vector3(0, -1, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0))
	var turn := Node3D.new()
	turn.name = "Page"
	frame.add_child(turn)
	var inner := Node3D.new()
	inner.name = "Leaf"
	turn.add_child(inner)
	inner.basis = frame.basis.inverse()
	for c in hinge.get_children():
		if c != frame:
			c.reparent(inner, false)
	var grab := PicoPageHinge.new()
	grab.name = "PageGrab%d" % j
	grab.target = turn
	grab.min_deg = 0.0
	grab.max_deg = 180.0 - STACK_DEG * j
	grab.box_engages = true
	grab.grip_engages = true
	grab.engage_radius = 0.03
	grab.index = j
	var shape := CollisionShape3D.new()
	shape.name = "TabBox"
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = TAB_BOX
	grab.add_child(shape)
	inner.add_child(grab)
	grab.position = Vector3(TAB_X, TAB_Y - TAB_PITCH * j, 0.0)
	return grab


## Seven card pages on a box cartridge's face, laid out as a model's are (PageHinge<j> on the hinge line,
## its page out along +X, PageFront<j> and PageBack<j> its printed faces, the last page stuck down).
func _build_cards(cartridge: Node3D) -> bool:
	var body := cartridge.get_node_or_null("CartridgeMesh") as MeshInstance3D
	if body == null or not (body.mesh is BoxMesh):
		return false
	var s := (body.mesh as BoxMesh).size
	var card := StandardMaterial3D.new()
	card.albedo_color = Color(0.95, 0.94, 0.91)
	card.roughness = 0.6
	var face := StandardMaterial3D.new()
	face.albedo_color = Color.WHITE
	face.roughness = 0.55
	var x_hinge := -s.x / 2.0 + CARD_INSET + CARD_HINGE
	var mid := CARD_SIZE.x / 2.0 - CARD_HINGE
	for j in PAGE_COUNT:
		var z := s.z / 2.0 + (PAGE_COUNT - 1 - j) * CARD_PITCH + CARD_T / 2.0
		var holder: Node3D = cartridge
		var at := Vector3(x_hinge + mid, CARD_Y, z)
		if j < TURNING:
			holder = Node3D.new()
			holder.name = "PageHinge%d" % j
			cartridge.add_child(holder)
			holder.position = Vector3(x_hinge, CARD_Y, z)
			at = Vector3(mid, 0.0, 0.0)
		var sheet := MeshInstance3D.new()
		sheet.name = "Page%d" % j if j < TURNING else "Pages"
		var box := BoxMesh.new()
		box.size = Vector3(CARD_SIZE.x, CARD_SIZE.y, CARD_T)
		sheet.mesh = box
		sheet.material_override = card
		holder.add_child(sheet)
		sheet.position = at
		if j > 0:
			_card_face(holder, "PageFront%d" % j, at + Vector3(0, 0, CARD_T / 2.0 + 0.00005), false, face)
		if j < TURNING:
			_card_face(holder, "PageBack%d" % j, at - Vector3(0, 0, CARD_T / 2.0 + 0.00005), true, face)
	return true


func _card_face(holder: Node3D, node_name: String, at: Vector3, back: bool, mat: Material) -> void:
	var q := MeshInstance3D.new()
	q.name = node_name
	var quad := QuadMesh.new()
	quad.size = CARD_SIZE
	quad.material = mat
	q.mesh = quad
	holder.add_child(q)
	# A back face reads upright from behind, as a turned page shows it.
	q.transform = Transform3D(Basis(Vector3.UP, PI) if back else Basis(), at)


## What lies on the cover turns with it: a box cartridge's label and the title printed when there is no
## art. They stay the cartridge's children, where it looks for them; a RemoteTransform3D carries them.
func _follow_cover(cartridge: Node3D, cover: PicoPageHinge) -> void:
	var leaf := cover.get_parent() as Node3D
	var lift := 0.0
	if cartridge.find_child("Label", true, false) == null:
		# A box cartridge's label sat on its face; the pages now lie over it.
		lift = (PAGE_COUNT - 1) * CARD_PITCH + CARD_T
	for node_name in ["LabelMesh", "GameLabel"]:
		var n := cartridge.get_node_or_null(node_name) as Node3D
		if n == null or (node_name == "LabelMesh" and lift == 0.0):
			continue
		var follow := RemoteTransform3D.new()
		follow.name = "%sFollow" % node_name
		leaf.add_child(follow)
		follow.global_transform = n.global_transform.translated(cartridge.global_basis.z.normalized() * lift)
		follow.update_scale = false
		follow.remote_path = follow.get_path_to(n)


## The sensors see one more slot uncovered for every page turned.
func _read_pages(moved: PicoPageHinge = null) -> void:
	var n := 0
	for g in _book:
		if is_instance_valid(g) and (g as PicoPageHinge).turned():
			n += 1
	set_page(n, "page %d turned %s" % [moved.index, "over" if moved.turned() else "back"] if moved != null else "pages read")


# ── the pages' pictures ───────────────────────────────────────────────────────

## PicoDrive's page pictures (page_art_files): <name>_0.png the cover, <name>_1 to _6 the spreads (2:1),
## whose left half is the back of the page just turned and right half the front of the next. Read off the
## main thread; a page without one stays white.
func _find_page_art(cartridge: Node3D) -> void:
	var rom := str(cartridge.get("rom_path"))
	if rom.is_empty():
		print("[Pico] %s: no ROM path, so no page pictures to look for" % cartridge.name)
		return
	var cart_ref: WeakRef = weakref(cartridge)
	_art_tasks.append(WorkerThreadPool.add_task(func() -> void:
		var faces := {}
		var files := page_art_files(rom)
		for n: int in files:
			var img := Image.load_from_file(files[n])
			if img == null or img.is_empty():
				push_warning("[Pico] Storyware page %d: %s did not load as an image, that page stays white" % [n, files[n]])
				continue
			print("[Pico] Storyware page %d loaded: %s (%dx%d)" % [n, str(files[n]).get_file(), img.get_width(), img.get_height()])
			if n == 0:
				faces["Label"] = img
				continue
			var half := img.get_width() / 2
			faces["PageBack%d" % (n - 1)] = img.get_region(Rect2i(0, 0, half, img.get_height()))
			faces["PageFront%d" % n] = img.get_region(Rect2i(half, 0, img.get_width() - half, img.get_height()))
		for k: String in faces:
			(faces[k] as Image).generate_mipmaps()
		_art_loaded.call_deferred(cart_ref, faces)))


func _art_loaded(cart_ref: WeakRef, faces: Dictionary) -> void:
	for id in _art_tasks.duplicate():
		if WorkerThreadPool.is_task_completed(id):
			WorkerThreadPool.wait_for_task_completion(id)
			_art_tasks.erase(id)
	print("[Pico] %s: %s" % [_cart_name(cart_ref.get_ref() as Node3D),
			"%d Storyware faces painted (the cover, and each spread's two halves)" % faces.size() if not faces.is_empty() else "no Storyware pictures loaded (the pages stay white)"])
	if not faces.is_empty():
		_paint_pages(cart_ref, faces)


func _exit_tree() -> void:
	for id in _art_tasks:
		WorkerThreadPool.wait_for_task_completion(id)
	_art_tasks.clear()


## A book's pictures, page number to file: <rom name>_<n>.png beside the ROM, or PicoDrive's older layout,
## a folder beside the ROMs (or in one below them) named for the title in the ROM's header: the longest
## <name>_<n>.png whose name begins that title, case and spacing aside, after the folder's alias.txt
## ("HEADER TITLE = picture name"). Reads files: call it off the main thread.
## Logs where it looked and what it took (from the worker thread: print is safe there).
static func page_art_files(rom: String) -> Dictionary:
	var stem := rom.get_file().get_basename().to_lower()
	var files := _numbered(rom.get_base_dir(), stem)
	if not files.is_empty():
		print("[Pico] Storyware for %s: %d pictures named for the ROM beside it (%s_<n>.png), pages %s" % [rom.get_file(), files.size(), stem, str(files.keys())])
		return files
	var titles := _header_titles(rom)
	if titles.is_empty():
		print("[Pico] Storyware for %s: no %s_<n>.png beside it, and no header title to look for a PicoDrive folder by: none" % [rom.get_file(), stem])
		return {}
	print("[Pico] Storyware for %s: no %s_<n>.png beside it; looking by its header titles %s in %s and its subfolders" % [rom.get_file(), stem, str(titles), rom.get_base_dir()])
	var picture := _picture()
	var dirs: Array[String] = [rom.get_base_dir()]
	for d in DirAccess.get_directories_at(rom.get_base_dir()):
		dirs.append(rom.get_base_dir().path_join(d))
	for dir in dirs:
		var names := {}
		for f in DirAccess.get_files_at(dir):
			var m := picture.search(f)
			if m != null:
				names[m.get_string(1).to_lower()] = true
		if names.is_empty():
			continue
		var alias := _aliases(dir.path_join("alias.txt"))
		for title: String in titles:
			var t: String = alias.get(title, title)
			var best := ""
			for n: String in names:
				if t.begins_with(n) and n.length() > best.length():
					best = n
			if not best.is_empty():
				var found := _numbered(dir, best)
				print("[Pico] Storyware for %s: '%s' in %s matches title '%s'%s: %d pictures, pages %s" % [rom.get_file(), best, dir, title,
						" (alias '%s')" % t if t != title else "", found.size(), str(found.keys())])
				return found
		print("[Pico] Storyware: %s has %d picture sets, none a title of %s starts with" % [dir, names.size(), rom.get_file()])
	print("[Pico] Storyware for %s: none found" % rom.get_file())
	return {}


## <name>_<page>.png, any case of png.
static func _picture() -> RegEx:
	return RegEx.create_from_string("^(.+)_[0-6][.][pP][nN][gG]$")


## <dir>/<stem>_<n>.png for each page that has one, matched without regard to case.
static func _numbered(dir: String, stem: String) -> Dictionary:
	var out := {}
	var picture := _picture()
	for f in DirAccess.get_files_at(dir):
		var m := picture.search(f)
		if m != null and m.get_string(1).to_lower() == stem:
			out[int(f.get_basename().get_slice("_", f.get_basename().get_slice_count("_") - 1))] = dir.path_join(f)
	return out


## The overseas then the domestic title in a Mega Drive header (0x150, 0x120), lower case, single-spaced.
static func _header_titles(rom: String) -> Array[String]:
	var out: Array[String] = []
	var f := FileAccess.open(rom, FileAccess.READ)
	if f == null or f.get_length() < 0x180:
		return out
	f.seek(0x120)
	var h := f.get_buffer(0x60)
	for at in [0x30, 0x00]:
		var t := " ".join(h.slice(at, at + 0x30).get_string_from_ascii().to_lower().split(" ", false))
		if not t.is_empty() and not out.has(t):
			out.append(t)
	return out


static func _aliases(path: String) -> Dictionary:
	var out := {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return out
	for line in f.get_as_text().split("\n"):
		line = line.strip_edges()
		if line.begins_with("#") or not line.contains("="):
			continue
		var k := " ".join(line.get_slice("=", 0).to_lower().split(" ", false))
		out[k] = " ".join(line.get_slice("=", 1).to_lower().split(" ", false))
	return out


func _paint_pages(cart_ref: WeakRef, faces: Dictionary) -> void:
	var cartridge := cart_ref.get_ref() as Node3D
	if cartridge == null or not is_instance_valid(cartridge):
		return
	for k: String in faces:
		var face := cartridge.find_child(k, true, false) as MeshInstance3D
		if k == "Label":
			if face == null:
				face = cartridge.get_node_or_null("LabelMesh") as MeshInstance3D
			# The scraper's cover art wins; the book's own cover only fills in.
			if face == null or face.get_surface_override_material(0) != null:
				continue
			var title := cartridge.get_node_or_null("GameLabel") as Node3D
			if title != null:
				title.visible = false
		if face == null:
			continue
		if face.mesh is BoxMesh:
			# A box spreads a texture over its six sides: the label is a quad on its face.
			var box := face.mesh as BoxMesh
			var quad := QuadMesh.new()
			quad.size = Vector2(box.size.x, box.size.y)
			quad.material = box.material
			face.mesh = quad
		_paint(face, faces[k])


func _paint(face: MeshInstance3D, img: Image) -> void:
	var source := face.get_active_material(0) as BaseMaterial3D
	var mat := source.duplicate() as BaseMaterial3D if source != null else StandardMaterial3D.new()
	mat.albedo_color = Color.WHITE
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.texture_repeat = false
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	face.set_surface_override_material(0, mat)


# ── the lid ───────────────────────────────────────────────────────────────────

## The lid's node (its parts and seats under it), wherever its hinge has put it.
func lid_node() -> Node3D:
	return (_lid_turn.get_node_or_null("Lid") if _lid_turn != null else get_node_or_null("Lid")) as Node3D


## A seat or anchor of this model by name, on the lid or off it.
func lid_part(part_name: String) -> Node3D:
	var n := get_node_or_null(part_name) as Node3D
	var lid := lid_node()
	if n == null and lid != null:
		n = lid.find_child(part_name, true, false) as Node3D
	return n


func on_lid(n: Node) -> bool:
	var lid := lid_node()
	return n != null and lid != null and lid.is_ancestor_of(n)


func lid_closed() -> bool:
	return _lid_hinge != null and _lid_hinge.closed()


func lid_hinge() -> PicoLidHinge:
	return _lid_hinge


## A node of ours in this model's frame, without needing the tree.
func _in_model(n: Node3D) -> Transform3D:
	var xf := n.transform
	var p := n.get_parent() as Node3D
	while p != null and p != self:
		xf = p.transform * xf
		p = p.get_parent() as Node3D
	return xf


## The lid on its hinge: "Lid" moves under LidTurn, which turns about X on the line LID_AXIS_LIFT over the lid's
## own origin (the knuckles' axis).
func _build_lid() -> void:
	var lid := get_node_or_null("Lid") as Node3D
	if lid == null or _lid_turn != null:
		return
	var at := lid.transform.origin + Vector3(0.0, LID_AXIS_LIFT, 0.0)
	_lid_turn = Node3D.new()
	_lid_turn.name = "LidTurn"
	add_child(_lid_turn)
	_lid_turn.position = at
	remove_child(lid)
	_lid_turn.add_child(lid)
	lid.transform = Transform3D(lid.transform.basis, lid.transform.origin - at)
	_lid_hinge = PicoLidHinge.new()
	_lid_hinge.name = "LidGrab"
	_lid_hinge.target = _lid_turn
	_lid_hinge.min_deg = 0.0
	_lid_hinge.max_deg = LID_CLOSED_DEG
	_lid_hinge.box_engages = true
	_lid_hinge.engage_radius = 0.05
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = LID_GRAB_BOX
	_lid_hinge.add_child(shape)
	lid.add_child(_lid_hinge)
	_lid_hinge.position = LID_GRAB_AT
	# Logged on the change only: the hinge reports every degree as it falls.
	var shut := [_lid_hinge.closed()]
	_lid_hinge.rotation_changed.connect(func(_deg: float) -> void:
		if _lid_hinge.closed() != shut[0]:
			shut[0] = _lid_hinge.closed()
			print("[Pico] lid %s" % ("shut" if shut[0] else "opened")))


## Something of the machine's on the lid (the cartridge's slot, a jack, the lid's collision) follows it as it turns.
func ride_lid(node: Node3D) -> void:
	var lid := lid_node()
	if node == null or lid == null:
		return
	if not node.is_inside_tree() or not lid.is_inside_tree():
		ride_lid.call_deferred(node)
		return
	var rider_name := "Ride%d" % node.get_instance_id()
	if lid.has_node(rider_name):
		return
	var r := RemoteTransform3D.new()
	r.name = rider_name
	r.update_scale = false
	lid.add_child(r)
	r.global_transform = node.global_transform.orthonormalized()
	r.remote_path = r.get_path_to(node)


## The DC jack goes in the model's DcInAnchor after the machine is built (SystemPower, deferred): once it is
## there, it rides the lid when the anchor is on it.
func _ride_inlet() -> void:
	var mouth := lid_part("DcInAnchor")
	if mouth == null or not on_lid(mouth):
		return
	for i in 120:
		await get_tree().process_frame
		if not is_inside_tree():
			return
		var host := get_parent()
		if host == null:
			continue
		for port: Node in host.find_children("*", "Port", true, false):
			if port is DcPort and not is_ancestor_of(port) and (port as Node3D).global_position.distance_to(mouth.global_position) < 0.01:
				ride_lid(port as Node3D)
				return
