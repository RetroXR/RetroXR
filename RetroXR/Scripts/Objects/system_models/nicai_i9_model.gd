## RetroSystemModelNicaiI9 — the Nicai "DaDa" i9, sold as the MORAL i9: a touch phone of the Coolbar platform.
## docs/dev/coolbar.md.
##
## THE SCREEN is the touch surface: a HandheldTouchPad on the picture, to the core's pointer. A game that draws a wide
## picture turns it: its top is then the phone's right side, and the touch turns with it.
##
## THE KEYS. The core (CoolbarEmu) reads a RetroPad for a phone's keypad, which this phone has not got: only its two soft
## keys and OK, for the three under the glass. Which of the three is which is this file's choice, not the maker's: Call
## the left soft key, the middle one OK, End the right soft key. End is the phone's power too: it switches it on, and held
## a second and a half it switches it off. The rocker on the side is the phone's volume; the camera key has nothing behind
## it.
##
## A GAME (.cbe) was on the phone's memory card. Where that went in is not known: no picture shows a card slot, and the
## back has no line of a door. So the card goes in the left side, below the sockets: the game's own idea.
class_name RetroSystemModelNicaiI9
extends RetroSystemModelPocketDevice

const HOLD_OFF_S := 1.5
const VOLUME_STEP := 0.1
const ROCK_DEG := 1.0
## The card's middle along the left side, and through the thickness, shell frame.
const CARD_Y := 0.0755
const CARD_Z := -0.0063
const HEADSET := Vector3(-0.0293, 0.101, -0.0066)

const GOLD := Color(0.62, 0.52, 0.36)

var _touch_pad: HandheldTouchPad = null
var _shown := Vector2.ZERO       # the size of the picture the panel is set for
var _end_since := -1.0
var _volume := 1.0


func _init() -> void:
	cart_size = MediaDimensions.cart_size("coolbar")
	rest_box = AABB(Vector3(-0.0293, 0.0, -0.0118), Vector3(0.0586, 0.1152, 0.0121))
	picture_size = Vector2(0.04286, 0.07047)
	picture_pose = Transform3D(Basis.IDENTITY, Vector3(0, 0.065485, 0.00015))
	key_reach = 0.0045
	panel_look = paint(Color(0.03, 0.032, 0.036), 0.2)


func _key_rows() -> Array:
	var side := {"axis": Vector3.LEFT, "travel": 0.0003}
	return [
		["KeyCallPivot", {"bit": ControllerBindings.JOYPAD_A, "travel": 0.0003}],
		["KeyCenterPivot", {"bit": ControllerBindings.JOYPAD_START, "travel": 0.0003}],
		["KeyEndPivot", {"bit": ControllerBindings.JOYPAD_B, "act": "end", "travel": 0.0003}],
		["KeyCameraPivot", side],
		["KeyVolumePivot", side.merged({"act": "volume_up", "id": "VolumeUp", "half": 1})],
		["KeyVolumePivot", side.merged({"act": "volume_down", "id": "VolumeDown", "half": -1})],
	]


func _build_stand_in() -> Node3D:
	var root := Node3D.new()
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = PocketedSlab.build(Vector3(0.0586, 0.0117, 0.1152), 0.009, Rect2(), 0.0, paint(GOLD, 0.4, 0.3))
	body.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.0576, -0.00595))
	root.add_child(body)
	block(root, "Glass", Vector3(-26.2, 10.5, -0.3), Vector3(26.2, 111.5, 0.04), paint(Color(0.015, 0.015, 0.018), 0.15))
	block(root, "Screen", Vector3(-21.43, 30.25, 0.0), Vector3(21.43, 100.72, 0.15), panel_look)
	var flat := cap_mesh(Vector3(12.5, 3.7, 0.6), -0.05)
	var dark := paint(Color(0.05, 0.05, 0.055), 0.3)
	cap(root, "KeyCall", Vector3(-13.6, 12.6, 0.12), flat, dark, "—", Color(0.25, 0.8, 0.35))
	cap(root, "KeyCenter", Vector3(0, 12.1, 0.12), cap_mesh(Vector3(11, 5, 0.6), -0.05), paint(Color(0.6, 0.6, 0.62), 0.3, 0.6))
	cap(root, "KeyEnd", Vector3(13.6, 12.6, 0.12), flat, dark, "—", Color(0.9, 0.25, 0.2))
	var turn := Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT)
	cap(root, "KeyVolume", Vector3(29.3, 76.55, -4.73), cap_mesh(Vector3(2.4, 21, 1.2), -0.3), dark, "", Color.WHITE, 0.0, turn)
	cap(root, "KeyCamera", Vector3(29.3, 27.3, -4.73), cap_mesh(Vector3(2.4, 9.5, 1.2), -0.3), dark, "", Color.WHITE, 0.0, turn)
	marker(root, "HeadsetPort", HEADSET * 1000.0)
	marker(root, "DataPort", Vector3(-29.3, 91, -6.25))
	return root


func _on_shell_ready() -> void:
	super()
	_add_card_mouth(Vector3(0.0004, cart_size.z + 0.0007, cart_size.x + 0.001), Vector3(rest_box.position.x, CARD_Y, CARD_Z))
	if _screen == null:
		return
	_touch_pad = HandheldTouchPad.new()
	_touch_pad.name = "Touch"
	_touch_pad.label = "screen"
	_touch_pad.pad_size = picture_size
	_touch_pad.collision_layer = VRButton.POINTABLE_LAYER
	_touch_pad.collision_mask = 0
	_touch_pad.model = self
	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	col.shape = BoxShape3D.new()
	(col.shape as BoxShape3D).size = Vector3(picture_size.x, 0.001, picture_size.y)
	_touch_pad.add_child(col)
	_screen.add_child(_touch_pad)
	# Out of the glass is the pad's +Y, down the picture its +Z.
	_touch_pad.transform = Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), Vector3.ZERO)


func configure_handheld_controls(host: Node3D) -> void:
	super(host)
	if _touch_pad == null:
		return
	_touch_pad.host = host
	_find_hands.call_deferred()


func _find_hands() -> void:
	if not is_inside_tree():
		return
	var hands: Array[XRController3D] = []
	for hand: Node in XrControllers.all(get_tree()):
		hands.append(hand as XRController3D)
	_touch_pad.controllers = hands


func is_holding_hand(ctrl: XRController3D) -> bool:
	var driver: Variant = VrHold.grab_driver(_host) if _host != null else null
	if driver == null:
		return false
	if driver.primary and driver.primary.controller == ctrl:
		return true
	return driver.secondary != null and driver.secondary.controller == ctrl


func _process(delta: float) -> void:
	super(delta)
	_fit_picture()
	if not _powered():
		return
	if _touch_pad != null:
		_touch_pad.process_fingertips(delta)
	if _end_since >= 0.0 and Time.get_ticks_msec() / 1000.0 - _end_since >= HOLD_OFF_S:
		_end_since = -1.0
		print("[NicaiI9] %s: End held, off" % _host.name)
		_host.call("toggle_power")


func _fit_picture() -> void:
	var tex := host_picture()
	var size := tex.get_size() if tex != null else Vector2.ZERO
	if size != _shown:
		fit_picture(size)


## A picture of `size` pixels as large as the panel lets it be in its own shape, a wide one turned with its top to the
## phone's right side.
func fit_picture(size: Vector2) -> void:
	_shown = size
	if _screen == null:
		return
	var wide := size.x > size.y
	var room := Vector2(picture_size.y, picture_size.x) if wide else picture_size
	var quad := room
	if size.x > 0.0 and size.y > 0.0:
		quad = size * minf(room.x / size.x, room.y / size.y)
		# 240 x 400 is the panel's own picture, to a percent.
		if quad.x > room.x * 0.98 and quad.y > room.y * 0.98:
			quad = room
	(_screen.mesh as QuadMesh).size = quad
	screen_size = quad
	var turn := Basis(Vector3.BACK, -PI * 0.5) if wide else Basis.IDENTITY
	_screen.transform = (picture_pose * Transform3D(turn, Vector3.ZERO)).translated_local(Vector3(0, 0, SCREEN_LIFT))
	if _touch_pad != null:
		_touch_pad.pad_size = quad
		var col := _touch_pad.get_node("CollisionShape3D") as CollisionShape3D
		(col.shape as BoxShape3D).size = Vector3(quad.x, 0.001, quad.y)


# ── the keys ──

func _act(key: Dictionary, pressed: bool) -> void:
	if _host == null:
		return
	match str(key["act"]):
		"end":
			if not pressed:
				_end_since = -1.0
			elif _powered():
				_end_since = Time.get_ticks_msec() / 1000.0
			else:
				_host.call("toggle_power")
		"volume_up":
			if pressed:
				set_volume(_volume + VOLUME_STEP)
		"volume_down":
			if pressed:
				set_volume(_volume - VOLUME_STEP)


func get_volume() -> float:
	return _volume


func set_volume(v: float) -> void:
	_volume = clampf(v, 0.0, 1.0)
	if _host != null and _host.has_method("set_audio_volume"):
		_host.call("set_audio_volume", _volume)


func on_power_on() -> void:
	super()
	set_volume(_volume)


func on_power_off() -> void:
	super()
	_end_since = -1.0
	if _touch_pad != null:
		_touch_pad.release_all()


## The rocker is one cap with a key at each end.
func _pose_key(key: Dictionary, at: float) -> void:
	if not str(key["act"]).begins_with("volume"):
		super(key, at)
		return
	var up: Dictionary = keys.get("VolumeUp", {})
	var down: Dictionary = keys.get("VolumeDown", {})
	var lean := float(up.get("in", 0.0)) - float(down.get("in", 0.0))
	var rest: Transform3D = key["rest"]
	(key["node"] as Node3D).transform = Transform3D(Basis(Vector3.BACK, deg_to_rad(ROCK_DEG) * lean) * rest.basis, rest.origin)


# ── the sides ──

func headphone_jack() -> Dictionary:
	var at := _part("HeadsetPort")
	return {"position": shell_point(at.position if at != null else HEADSET), "normal": Vector3.LEFT}


## A memory card is small: five of its fifteen millimeters stand out.
func _cart_protrude() -> float:
	return 0.005


func configure_cartridge_slot(slot: Node3D) -> void:
	super(slot)
	slot.transform = Transform3D(Basis(Vector3.FORWARD, Vector3.LEFT, Vector3.UP),
		shell_point(Vector3(rest_box.position.x + cart_size.y * 0.5 - _cart_protrude(), CARD_Y, CARD_Z)))


func get_cartridge_insert_direction() -> Vector3:
	return Vector3(-1, 0, 0)


func _pieces(_pointer: bool) -> Array[AABB]:
	var out: Array[AABB] = [AABB(Vector3(-0.0293, 0, -0.0118), Vector3(0.0586, 0.1152, 0.0116))]
	return out
