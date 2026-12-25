## RetroSystemModelNGage — Nokia's two N-Gages, primitive stand-ins: the N-Gage of 2003 (NEM-4) and, with `qd`, the
## N-Gage QD of 2004. docs/dev/ngage.md; the scenes come from Tools/gen/gen_ngage_primitives.py.
##
## They are phones, and that is what this adds to the shared stand-in:
##
##   The keys. EKA2L1 gives the RetroPad's buttons to the direction keys, OK, 5, 7, 0, *, #, both soft keys, Send, End,
##   Menu and Clear, and reads the other digits off the keyboard alone. So a cap of the first kind presses its button
##   (_KEYS) and a digit with no button sends its key (_core_key), which is also how a bound keyboard reaches them; the
##   cap goes in whichever of the ways its key was pressed. Edit, Music and Radio have no input behind them: they give
##   under a finger and send nothing.
##
##   The battery. One flat lithium-ion pack under the back cover, a BL-5C (the QD: BL-6C). The bay is empty on a fresh
##   phone, as every handheld's is (docs/dev/power.md).
##
##   The game card. An MMC. The N-Gage's lies beside its battery, so the cover comes off to change the game; the QD's
##   goes in through the bottom edge.
class_name RetroSystemModelNGage
extends RetroSystemModelHandheld

## The QD's shell, not the original's.
@export var qd := false

const _DOWN := Vector3(0, -1, 0)
const _KEY_TRAVEL := 0.0008
const _KEY_W := 0.35
## Cap -> the RetroPad button EKA2L1 reads as that key.
const _KEYS := {
	"KeyOK": ControllerBindings.JOYPAD_A,
	"Key5": ControllerBindings.JOYPAD_B,
	"Key0": ControllerBindings.JOYPAD_X,
	"Key7": ControllerBindings.JOYPAD_Y,
	"KeySoftLeft": ControllerBindings.JOYPAD_L,
	"KeySoftRight": ControllerBindings.JOYPAD_R,
	"KeyStar": ControllerBindings.JOYPAD_L2,
	"KeyHash": ControllerBindings.JOYPAD_R2,
	"KeyMenu": ControllerBindings.JOYPAD_L3,
	"KeyEnd": ControllerBindings.JOYPAD_R3,
	"KeySend": ControllerBindings.JOYPAD_START,
	"KeyClear": ControllerBindings.JOYPAD_SELECT,
}
## Caps with no input behind them.
const _DEAD_KEYS: Array[String] = ["KeyEdit", "KeyMusic", "KeyRadio"]
## RETROK_0; the digits follow it. RETROK_KP0 likewise.
const _RETROK_0 := 48
const _RETROK_KP0 := 256
## The other keys the core reads as a phone key: * and #, and the keypad's * and /.
const _KEY_CODES := {42: "KeyStar", 268: "KeyStar", 35: "KeyHash", 267: "KeyHash"}

const _SHELL := Color(0.6, 0.62, 0.64)
const _INSIDE := Color(0.06, 0.06, 0.065)
const _CONTACT := Color(0.85, 0.7, 0.35)
## Each phone's body and bay, meters: the corners' radius; the pocket in the back (x, z); the pack's middle (x, z).
const _CORNER := 0.024
const _POCKET := Rect2(-0.042, -0.0275, 0.0725, 0.055)
const _PACK_AT := Vector2(0.0125, 0.0)
const _CORNER_QD := 0.026
const _POCKET_QD := Rect2(-0.02845, -0.018, 0.056, 0.036)
const _PACK_AT_QD := Vector2(-0.00045, 0.0)
## A BL-5C and a BL-6C are the same size: 53 x 34 x 5.7 mm.
const PACK := Vector3(0.034, 0.0057, 0.053)
## The original's card beside the pack: its middle.
const _CARD_AT := Vector3(-0.025, -0.0067, -0.008)
## The QD's card slot: its middle's x and y.
const _CARD_QD := Vector2(0.0105, 0.0012)
## How far out of the back the bared card's pointer target reaches (BatteryBay.POINTER_REACH says why).
const _CARD_REACH := 0.007

## Rows {name, node, rest, bit, code, in}: every cap, with -1 for a bit or a key code it has not; `in` is how far in
## it stands, 0..1.
var _caps: Array[Dictionary] = []
## Caps a key press from anywhere (a keyboard, the wire, a fingertip) is holding: name -> true.
var _keyed := {}
## Digits a fingertip is holding down in the core: key code -> true.
var _sent := {}
var _digit_targets: Array[Dictionary] = []
var _card_slot: XRToolsSnapZone = null
var _card: Node3D = null


func _init() -> void:
	cart_size = MediaDimensions.cart_size("symbian")


func _on_shell_ready() -> void:
	if not has_baked_shell():
		_build_body()
		_bind_caps()
		_print_digits()


# --- the shell ------------------------------------------------------------------

func pack_size_id() -> String:
	return "BL6C" if qd else "BL5C"


## The socket its battery cover goes on. Saved: never renamed.
func cover_socket() -> String:
	return "ngage_qd_battery_cover" if qd else "ngage_battery_cover"


func _pocket_depth() -> float:
	return BatteryBay.COVER_THICK + BatteryBay.CLEARANCE * 2.0 + PACK.y


## The rounded body with the battery's pocket in its back, in place of the scene's plain box.
func _build_body() -> void:
	var box := get_node_or_null("HandheldBody") as MeshInstance3D
	var body := MeshInstance3D.new()
	body.name = "RoundedBody"
	body.mesh = PocketedSlab.build(body_size, _CORNER_QD if qd else _CORNER, _POCKET_QD if qd else _POCKET,
		_pocket_depth(), box.get_active_material(0) if box != null else null)
	add_child(body)
	# The pocket's floor, dark, just in front of the body's own.
	var hole := _POCKET_QD if qd else _POCKET
	var floor_y := -body_size.y * 0.5 + _pocket_depth()
	_block(self, Vector3(hole.size.x, 0.0002, hole.size.y),
		Vector3(hole.get_center().x, floor_y - 0.0002, hole.get_center().y), _INSIDE)
	if not qd:
		# The card's bed fills the pocket beside the pack, up to the card's underside.
		var right := _PACK_AT.x - PACK.x * 0.5 - 0.003
		var top := _CARD_AT.y + cart_size.z * 0.5 + 0.0001
		_block(self, Vector3(right - hole.position.x - 0.0004, floor_y - top, hole.size.y - 0.0004),
			Vector3((right + hole.position.x) * 0.5, (floor_y + top) * 0.5, hole.get_center().y), Color(0.12, 0.12, 0.13))


static func _block(root: Node3D, size: Vector3, at: Vector3, color: Color) -> void:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.3 if color == _CONTACT else 0.7
	m.metallic = 0.9 if color == _CONTACT else 0.0
	box.material = m
	mi.mesh = box
	mi.position = at
	root.add_child(mi)


## The digits on their caps, one label a column. The other keys' legends are Nokia's own drawings, left off.
func _print_digits() -> void:
	for column: Array in [["Key1", "Key4", "Key7", "KeyStar"], ["Key2", "Key5", "Key8", "Key0"],
			["Key3", "Key6", "Key9", "KeyHash"]]:
		var text := PackedStringArray()
		var middle := Vector3.ZERO
		var ends: Array[float] = []
		for cap: String in column:
			var node := get_node_or_null(cap) as Node3D
			if node == null:
				push_warning("[NGage] %s: no cap %s to print" % [name, cap])
				return
			text.append({"KeyStar": "*", "KeyHash": "#"}.get(cap, cap.trim_prefix("Key")))
			middle += node.position / column.size()
			ends.append(node.position.z)
		var label := Label3D.new()
		label.name = "Digits" + text[0]
		label.text = "\n".join(text)
		label.font_size = 48
		label.pixel_size = 0.00008
		label.outline_size = 0
		label.modulate = Color(0.08, 0.09, 0.12)
		label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
		var pitch := (ends[-1] - ends[0]) / (column.size() - 1)
		label.line_spacing = pitch / label.pixel_size - ThemeDB.fallback_font.get_height(label.font_size)
		label.rotation_degrees = Vector3(-90, 0, 0)
		label.position = middle + Vector3(0, 0.0009, 0)
		add_child(label)


## No cabinet-style buttons: power is the sprung key in the right end.
func has_eject_button() -> bool:
	return false


func configure_buttons(_power_btn: VRButton, _reset_btn: VRButton, _eject_btn: VRButton) -> void:
	pass


## The cabinet's nameplate would run across both sides' keys; the phone's own small name is a trademark the stand-in
## leaves off.
func prints_own_name() -> bool:
	return true


## The headset socket takes a 2.5 mm plug, not a 3.5 mm one. On the original's bottom edge; on the QD's top.
func headphone_jack() -> Dictionary:
	var seat := edge_jack(-0.05, -1.0) if qd else edge_jack(-0.184)
	seat["connector"] = "trs_2_5_plug"
	return seat


# --- the back: battery and card ---------------------------------------------------

func configure_handheld_controls(host: Node3D) -> void:
	super.configure_handheld_controls(host)
	_build_bay(host)
	_watch_cover(host)


## The pack's seat, its contacts and the cover over the pocket. A detailed shell builds these from its own parts.
func _build_bay(host: Node3D) -> void:
	var back := -body_size.y * 0.5
	var at := _PACK_AT_QD if qd else _PACK_AT
	var hole := _POCKET_QD if qd else _POCKET
	var bay := Node3D.new()
	bay.name = "BatteryBay"
	add_child(bay)
	# +Z of the seat toward the pack's contacts, +Y out of the back.
	var contacts := Vector3.RIGHT if qd else Vector3.FORWARD
	var seat := Marker3D.new()
	seat.name = "Battery%s1" % pack_size_id()
	var y := back + BatteryBay.COVER_THICK + BatteryBay.CLEARANCE + PACK.y * 0.5
	seat.transform = Transform3D(Basis(Vector3.DOWN.cross(contacts), Vector3.DOWN, contacts), Vector3(at.x, y, at.y))
	bay.add_child(seat)
	for k: int in [-1, 0, 1]:
		_block(bay, Vector3(0.0008, 0.002, 0.002) if qd else Vector3(0.002, 0.002, 0.0008),
			seat.position + contacts * (PACK.z * 0.5 + 0.0005) + seat.basis.x * k * 0.004, _CONTACT)
	var box := get_node_or_null("HandheldBody") as MeshInstance3D
	var paint := (box.get_active_material(0) if box != null else null) as StandardMaterial3D
	var middle := hole.get_center()
	BatteryBay.mouth_cover(host, bay, Vector3(middle.x, back, middle.y), hole.size, cover_socket(),
		paint.albedo_color if paint != null else _SHELL)
	var seats := CellSlots.build_seats(bay)
	print("[NGage] %s: %s bay built, %d seat(s), cover %s" % [host.name, pack_size_id(), seats.size(), cover_socket()])


## The original's card is behind the cover: nothing goes in or comes out while it is on.
func _watch_cover(host: Node3D) -> void:
	if not card_under_cover():
		return
	var covers := CoverSlots.of(host)
	var zone := covers.slot(cover_socket()) if covers != null else null
	if zone == null:
		push_warning("[NGage] %s: no cover %s; its card stays in reach" % [host.name, cover_socket()])
		return
	zone.has_picked_up.connect(func(_what: Variant) -> void: _gate_card.call_deferred())
	zone.has_dropped.connect(func() -> void: _gate_card.call_deferred())
	_gate_card()


## Whether the card is reached only with the back cover off.
func card_under_cover() -> bool:
	return not qd


func _cover_on() -> bool:
	var covers := CoverSlots.of(_host) if _host != null else null
	return covers != null and covers.is_on(cover_socket())


var _was_open := -1


func _gate_card() -> void:
	if not card_under_cover() or not is_instance_valid(_card_slot):
		return
	var open := not _cover_on()
	_card_slot.enabled = open
	if is_instance_valid(_card):
		_card.set("enabled", open)
		var aim := _card.get_node_or_null("PointerArea/CollisionShape3D") as CollisionShape3D
		if aim != null:
			aim.disabled = not open
	if int(open) != _was_open:
		_was_open = int(open)
		print("[NGage] %s: the game card is %s" % [_host.name if _host != null else name,
			"in reach, the back is off" if open else "shut in"])


func configure_cartridge_slot(slot: Node3D) -> void:
	super.configure_cartridge_slot(slot)
	_card_slot = slot as XRToolsSnapZone
	if qd:
		# In through the bottom edge, contacts first, the label toward the back.
		slot.rotation_degrees = Vector3(90, 0, 0)
		slot.position = Vector3(_CARD_QD.x, _CARD_QD.y, body_size.z * 0.5 - cart_size.y * 0.5 + _cart_protrude())
	else:
		# Laid in its bed, contacts toward the left end, the label out of the back.
		slot.transform = Transform3D(Basis(Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, -1, 0)), _CARD_AT)
		var reach := slot.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if reach != null:
			reach.position = Vector3.ZERO
	var seat := _seat_marker("CartSeat")
	if seat != null:
		slot.global_transform = seat.global_transform


func get_cartridge_insert_direction() -> Vector3:
	return Vector3(0, 0, 1) if qd else Vector3(0, -1, 0)


func play_cartridge_insert(cartridge: Node3D, slot: Node3D) -> void:
	if not card_under_cover():
		super.play_cartridge_insert(cartridge, slot)
		return
	_card = cartridge
	# The bared card is aimed at by a box standing out of the back, past the phone's own grab box.
	var aim := cartridge.get_node_or_null("PointerArea/CollisionShape3D") as CollisionShape3D
	if aim != null:
		var depth := body_size.y * 0.5 + _card_slot.position.y + _CARD_REACH + cart_size.z * 0.5
		var hull := BoxShape3D.new()
		hull.size = Vector3(cart_size.x, cart_size.y, depth)
		aim.shape = hull
		aim.position = Vector3(0, 0, (depth - cart_size.z) * 0.5)
	_gate_card()


func play_cartridge_eject(cartridge: Node3D, slot: Node3D) -> void:
	super.play_cartridge_eject(cartridge, slot)
	if is_instance_valid(_card):
		_card.set("enabled", true)
		var aim := _card.get_node_or_null("PointerArea/CollisionShape3D") as CollisionShape3D
		if aim != null:
			aim.disabled = false
	_card = null


# --- the keys -----------------------------------------------------------------------

## The key code a digit's cap stands for, or -1.
static func _digit_code(cap: String) -> int:
	var digit := cap.trim_prefix("Key")
	return _RETROK_0 + int(digit) if digit.length() == 1 and digit.is_valid_int() else -1


func _bind_caps() -> void:
	_caps.clear()
	for node in get_children():
		if node is MeshInstance3D and str(node.name).begins_with("Key"):
			_add_cap(str(node.name), node as MeshInstance3D)


## `node` is the cap called `cap` (Key1, KeySend...). A detailed shell adds its own the same way.
func _add_cap(cap: String, node: Node3D) -> void:
	_caps.append({"name": cap, "node": node, "rest": node.transform, "bit": int(_KEYS.get(cap, -1)),
		"code": _digit_code(cap), "in": 0.0})


## Which way a cap goes in, in its parent's frame.
func _press_dir() -> Vector3:
	return _DOWN


func _poke_targets() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	_digit_targets.clear()
	for cap: Dictionary in _caps:
		var node: Node3D = cap["node"]
		if _DEAD_KEYS.has(cap["name"]):
			out.append(ControlPoke.button(node, -1, _press_dir(), {"depth": _KEY_TRAVEL}))
			continue
		var target := ControlPoke.button(node, int(cap["bit"]), _press_dir())
		target["rest"] = cap["rest"]
		out.append(target)
		if int(cap["bit"]) < 0:
			target["code"] = cap["code"]
			target["depth"] = _KEY_TRAVEL   # animate_controls has the last word on where it stands
			_digit_targets.append(target)
	return out


## Buttons merge as everywhere; a digit with no button behind it goes to the core as its key.
func poke_merge(btn: int, alx: int, aly: int, arx: int, ary: int, axis_scale: int) -> Dictionary:
	var out := super.poke_merge(btn, alx, aly, arx, ary, axis_scale)
	for target: Dictionary in _digit_targets:
		_hold_digit(int(target["code"]), not (target.get("_held", {}) as Dictionary).is_empty())
	return out


func _hold_digit(code: int, down: bool) -> void:
	if down == _sent.has(code):
		return
	if down:
		_sent[code] = true
	else:
		_sent.erase(code)
	_keyed[_cap_of(code)] = down
	if _host != null and bool(_host.get("is_powered_on")) and _host.has_method("_core_key"):
		_host.call("_core_key", code, down)


static func _cap_of(code: int) -> String:
	if code >= _RETROK_0 and code < _RETROK_0 + 10:
		return "Key%d" % (code - _RETROK_0)
	if code >= _RETROK_KP0 and code < _RETROK_KP0 + 10:
		return "Key%d" % (code - _RETROK_KP0)
	return str(_KEY_CODES.get(code, ""))


## A key reached the core from anywhere: its cap goes with it.
func on_core_key(retrok: int, down: bool) -> void:
	var cap := _cap_of(retrok)
	if not cap.is_empty():
		_keyed[cap] = down


func on_power_off() -> void:
	super.on_power_off()
	_sent.clear()
	_keyed.clear()


func animate_controls(btn: int, lstick: Vector2, rstick: Vector2) -> void:
	super.animate_controls(btn, lstick, rstick)
	for cap: Dictionary in _caps:
		if _DEAD_KEYS.has(cap["name"]):
			continue
		var bit := int(cap["bit"])
		var down := bool(_keyed.get(cap["name"], false)) or (bit >= 0 and btn & (1 << bit) != 0)
		cap["in"] = lerpf(float(cap["in"]), 1.0 if down else 0.0, _KEY_W)
		(cap["node"] as Node3D).position = (cap["rest"] as Transform3D).origin \
			+ _press_dir() * (_KEY_TRAVEL * float(cap["in"]))
