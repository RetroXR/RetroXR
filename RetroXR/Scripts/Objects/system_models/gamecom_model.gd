## RetroSystemModelGamecom -- Tiger's game.com (1997): a touch screen with a pen, two cartridge slots in the right side, four
## AA cells. docs/dev/gamecom.md.
##
## The shell is GamecomShellBody's; the screen, keys, wheels, cells and covers are RetroSystemModelShellHandheld's. What is
## this machine's own is here: ON/OFF is a push button, the cartridge goes in sideways, and the screen is touched.
##
## THE KEYS go to the core (Cub Spiele.Com) as a RetroPad. It has published no list of which of its buttons is which, so KEYS
## is an assumption, to be put right here when the core has been run.
##
## CARTRIDGE 2 is an empty slot: the game's machine takes one cartridge, in CARTRIDGE 1.
class_name RetroSystemModelGamecom
extends RetroSystemModelShellHandheld

const KEYS := [["Button_A", ControllerBindings.JOYPAD_A, 0.9], ["Button_B", ControllerBindings.JOYPAD_B, 0.9],
	["Button_C", ControllerBindings.JOYPAD_X, 0.9], ["Button_D", ControllerBindings.JOYPAD_Y, 0.9],
	["Button_Menu", ControllerBindings.JOYPAD_SELECT, 0.6], ["Button_Sound", ControllerBindings.JOYPAD_L, 0.6],
	["Button_Pause", ControllerBindings.JOYPAD_START, 0.6]]
## Its cartridge lies contacts to the left, its label to the back.
const CART_TURN := Basis(Vector3.UP, Vector3.RIGHT, Vector3.FORWARD)
## How much of a seated cartridge a hand or a pointer takes it by: what the thumb's dish uncovers.
const CART_STUB := 0.0068

var _touch_pad: HandheldTouchPad = null
var _power_key: VRButton = null
var _covered: Array[Node3D] = []     # a plain cartridge's label and title, under the slot's back


func _init() -> void:
	cart_size = MediaDimensions.cart_size("gamecom")
	_reflective_lcd = true


func spec() -> Dictionary:
	var face := PackedVector2Array([Vector2(-80.0, 2.6), Vector2(80.0, 2.6), Vector2(91.2, 7.5), Vector2(94.6, 37.5), Vector2(94.8, 72.0), Vector2(93.4, 98.0),
		Vector2(87.5, 107.6), Vector2(60.0, 110.3), Vector2(-60.0, 110.3), Vector2(-87.5, 107.6), Vector2(-93.4, 98.0), Vector2(-94.8, 72.0), Vector2(-94.6, 37.5), Vector2(-91.2, 7.5)])
	# Round the screen, the two slots and the open bay, so what is in them can be pointed at.
	var body := []
	for part: PackedVector2Array in [quad(-100.0, -45.4, -5.0, 120.0), quad(45.4, 100.0, -5.0, 120.0), quad(-45.4, 45.4, -5.0, 39.0), quad(-45.4, 45.4, 100.0, 120.0)]:
		body.append(["Shell", Geometry2D.intersect_polygons(face, part)[0], 0.6, 11.1])
	body.append_array([["Shell", quad(-45.4, 45.4, 39.0, 100.0), 0.6, 7.6], ["Shell", quad(-90.0, 55.0, 38.0, 105.0), -11.1, 0.6], ["Shell", quad(-90.0, -83.0, 7.0, 38.0), -11.1, 0.6],
		["Shell", quad(35.0, 55.0, 7.0, 38.0), -11.1, 0.6], ["Shell", quad(55.0, 87.5, 8.0, 104.0), -11.1, -9.7],
		["Shell", quad(55.0, 91.0, 53.5, 56.1), -9.7, 0.6], ["Shell", quad(55.0, 87.0, 98.0, 105.0), -9.7, 0.6], ["Shell", quad(55.0, 87.0, 6.5, 11.5), -9.7, 0.6]])
	return {
		"body": "gamecom", "presses": KEYS, "dpad": "DPad",
		"picture": [66.1, 52.88], "panel": Color8(150, 158, 138),
		"volume": ["VolumeWheel", -1.0, 9.0], "contrast": ["ContrastWheel", -1.0, 9.0],
		"covers": {"BatteryDoor": ["gamecom_battery_cover", Vector3.FORWARD]},
		"jacks": {"DCInPort": Vector3.UP},
		"pieces": body, "pointer": body,
		"cable": ["Shell", Vector3(20.0, 111.9, -2.0), Vector3.UP], "grip": [93.0, 45.0],
	}


func _make_shell() -> Node3D:
	var shell := super()
	if shell == null:
		return null
	var up := Basis.IDENTITY
	for key: String in ["A", "B", "C", "D"]:
		StandInSolids.words(shell.find_child("Button_" + key, true, false), key, Vector3(0, 0, 2.05), 4.4, Color8(225, 225, 225), up)
	var ink := Color8(40, 41, 43)
	StandInSolids.words(shell, "ON/OFF", Vector3(67.5, 93.0, 11.2), 2.6, ink, up)
	var lean := Basis(Vector3.BACK, 0.14)
	for word: Array in [["MENU", 57.4, 43.4], ["SOUND", 70.0, 45.2], ["PAUSE", 82.6, 46.8]]:
		StandInSolids.words(shell, word[0], Vector3(word[1], word[2], 11.2), 2.3, ink, lean)
	for s: Array in [["CARTRIDGE 1", 77.05], ["CARTRIDGE 2", 32.55]]:
		StandInSolids.words(shell, s[0], Vector3(72.0, s[1], -11.2), 3.0, Color8(150, 152, 154), Basis(Vector3.LEFT, Vector3.UP, Vector3.FORWARD))
	return shell


func _on_shell_ready() -> void:
	_add_stylus_bay()
	super()
	_build_touch()
	_build_power_key()


## Where the pen's blunt end lies, for Stylus.dock: a shell without the marker gets it.
func _add_stylus_bay() -> void:
	var pen := _part("Stylus") as MeshInstance3D
	if pen == null or _part("StylusBay") != null:
		return
	var bay := Node3D.new()
	bay.name = "StylusBay"
	pen.get_parent().add_child(bay)
	bay.position = pen.transform * Vector3(pen.get_aabb().position.x, 0, 0)


# ── the touch screen ──

func _build_touch() -> void:
	if _screen == null:
		return
	_touch_pad = HandheldTouchPad.new()
	_touch_pad.name = "Touch"
	_touch_pad.label = "screen"
	_touch_pad.pad_size = screen_size
	_touch_pad.collision_layer = VRButton.POINTABLE_LAYER
	_touch_pad.collision_mask = 0
	_touch_pad.model = self
	_touch_pad.add_child(_touch_box(Vector3(screen_size.x, 0.001, screen_size.y)))
	_screen.add_child(_touch_pad)
	# Out of the glass is the pad's +Y, down the picture its +Z.
	_touch_pad.transform = Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), Vector3.ZERO)


func configure_handheld_controls(host: Node3D) -> void:
	super(host)
	if _touch_pad != null:
		_touch_pad.host = host
		_find_hands.call_deferred()


func _find_hands() -> void:
	if not is_inside_tree():
		return
	var hands: Array[XRController3D] = []
	for hand: Node in XrControllers.all(get_tree()):
		hands.append(hand as XRController3D)
	_touch_pad.controllers = hands


## The hands that hold the machine do not touch its screen.
func is_holding_hand(ctrl: XRController3D) -> bool:
	var driver: Variant = VrHold.grab_driver(_host) if _host != null else null
	if driver == null:
		return false
	if driver.primary and driver.primary.controller == ctrl:
		return true
	return driver.secondary != null and driver.secondary.controller == ctrl


func _process(delta: float) -> void:
	super(delta)
	if _touch_pad != null and _host != null and _host.get("is_powered_on") == true:
		_touch_pad.process_fingertips(delta)


func on_power_off() -> void:
	super()
	if _touch_pad != null:
		_touch_pad.release_all()


# ── ON/OFF ──

func _build_power_key() -> void:
	var cap := _part("Button_Power") as MeshInstance3D
	if cap == null:
		return
	_power_key = VRButton.new()
	_power_key.name = "PowerKey"
	_power_key.trigger_radius = 0.006
	_power_key.interact_margin = 0.008
	_power_key.contact_margin = 0.005
	_power_key.depress_depth = 0.0009
	_power_key.depress_axis = Vector3.FORWARD
	_power_key.add_child(_touch_box(Vector3(0.0075, 0.0075, 0.005)))
	cap.get_parent().add_child(_power_key)
	_power_key.position = cap.position
	_power_key.set_button_mesh(cap)
	_power_key.button_pressed.connect(func() -> void:
		if _host != null and _host.has_method("toggle_power"):
			_host.toggle_power())


# ── the jack and the cartridge ──

func headphone_jack() -> Dictionary:
	var mouth := _part("EarphonePort")
	if mouth == null:
		return {}
	var at := _pose_of(mouth)
	return {"position": at.origin, "normal": (at.basis * Vector3.DOWN).normalized()}


func get_cartridge_insert_direction() -> Vector3:
	return Vector3.LEFT


func _seat_slot() -> void:
	var anchor := _part("CartAnchor1")
	if anchor == null or not is_instance_valid(_cart_slot):
		return
	_cart_slot.global_transform = anchor.global_transform.orthonormalized() * Transform3D(CART_TURN, Vector3.RIGHT * cart_size.y * 0.5)


func play_cartridge_insert(cartridge: Node3D, slot: Node3D) -> void:
	super(cartridge, slot)
	if cartridge.has_method("set_seated_grab_stub"):
		cartridge.call("set_seated_grab_stub", CART_STUB)
	# The plain cartridge's label stands further off its face than the slot's back does.
	for part: String in ["LabelMesh", "GameLabel"]:
		var label := cartridge.get_node_or_null(part) as Node3D
		if label != null and label.visible:
			label.visible = false
			_covered.append(label)


func play_cartridge_eject(cartridge: Node3D, slot: Node3D) -> void:
	super(cartridge, slot)
	for label in _covered:
		if is_instance_valid(label):
			label.visible = true
	_covered.clear()
