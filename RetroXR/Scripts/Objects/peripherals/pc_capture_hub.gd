## PcCaptureHub — the node that reads the real keyboard and mouse for a captured PC.
##
## Made by PcCapture.begin as a child of the PC and freed when the capture ends. It reads `_input`,
## ahead of everything that reads `_unhandled_input` (the desktop hand's clicks and wheel, the
## mouse-look, the menus' shortcuts), and consumes what it takes, so none of those see it. WASD is
## not an event (the walking providers poll the Input singleton), so walking is blocked through
## LocomotionManager for as long as the hub lives.
##
## Keys go to the keyboard plugged into the PC when there is one (its caps sink as typed) and
## straight to the machine when there is none; the mouse's motion, buttons and wheel go to the
## mouse plugged in, and are left alone, look and clicks included, when there is none to take them.
## Scroll Lock held and the chord are the way out (PcExitGesture). A mouse button held when the capture starts (the
## click that picked the device up) is let through until it comes up, so the hand sees its own release.
class_name PcCaptureHub
extends Node

const NODE_NAME := "PcCaptureHub"

var system: Node = null
var gesture := PcExitGesture.new()

var _armed := false
var _loco: LocomotionManager = null
## RETROK codes sent straight to the machine (no keyboard plugged in), so letting go lets them go.
var _down: Dictionary = {}
## Scroll Lock taps held back and now down for the core: [{event, left}]
var _taps: Array[Dictionary] = []
var _last_ring := -1.0
## When each key went down (msec, by PcCaptureHub.key_id), so a key let go too soon is held for its dwell.
var _down_at: Dictionary = {}

## A key stays down at least this long on the board (seconds): a virtual keyboard sends the press and the
## release in one frame, and a cap that sinks for a frame is a cap nobody saw move.
const KEY_DWELL := 0.08

## The pad's pointer, in counts a second with the stick at full tilt (the stick's own curve eases the rest).
const PAD_POINTER_SPEED := 900.0
## Tests: the pad's state in place of the real one, as {lx, ly, rx, ry, lt, rt, lb}; empty = read the pad.
var pad_source: Callable = Callable()
## Alt is down: the real mouse's motion is the player's look, not the PC's pointer (the Alt key itself still reaches the PC).
var _alt_down := false
var _system_keyboard := false
var _pad_left := false
var _pad_right := false


func _ready() -> void:
	gesture.hold_enabled = AppPrefs.pc_exit_hold
	gesture.chord = PcExitGesture.chord_from_name(AppPrefs.pc_exit_chord)
	_armed = not _button_down()
	_find_locomotion.call_deferred()
	_show_system_keyboard()
	print("[PcCapture] hub up on %s: hold Scroll Lock %s, chord %s, mouse %s, pad pointer %s" % [system.name,
		"on" if gesture.hold_enabled else "off", AppPrefs.pc_exit_chord,
		"taken" if PcCapture.mouse_of(system) != null else "not plugged in (left to the player)",
		AppPrefs.pc_pad_mouse])


func _input(event: InputEvent) -> void:
	if not is_instance_valid(system) or ScrollLockCapture.is_suspended():
		return
	var key := event as InputEventKey
	if key != null:
		_on_key(key)
	elif event is InputEventMouseMotion or event is InputEventMouseButton:
		_on_mouse(event)


func _process(delta: float) -> void:
	if not _armed and not _button_down():
		_armed = true
	if gesture.update(delta) == PcExitGesture.Out.EXIT:
		PcCapture.exit(system, "Scroll Lock held")
		return
	_pad_pointer(delta)
	var ring := gesture.progress()
	if not is_equal_approx(ring, _last_ring):
		_last_ring = ring
		PcCapture.set_exit_progress(ring)
		get_tree().call_group("desktop_reticle", "set_hold_progress", ring)
	for tap: Dictionary in _taps.duplicate():
		tap["left"] = float(tap["left"]) - delta
		if float(tap["left"]) <= 0.0:
			_taps.erase(tap)
			_send(tap["event"] as InputEventKey, false)


func _notification(what: int) -> void:
	# The window lost focus: a key's release will go to another window.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		release_all()


func _exit_tree() -> void:
	_hide_system_keyboard()
	if _loco != null:
		_loco.set_block(_block_owner(), LocomotionManager.CHANNEL_DESKTOP_MOVE, false)
	if PcCapture.exit_progress() > 0.0:
		PcCapture.set_exit_progress(0.0)
		get_tree().call_group("desktop_reticle", "set_hold_progress", 0.0)


## The headset's overlay keyboard (Meta's, through Godot's Android keyboard) comes up while a PC has the keyboard,
## for a player with no keyboard to hand: what it types arrives as keys with a character and no keycode
## (PcVirtualKeys). Whether it should: pure, so the rule is testable.
static func wants_system_keyboard(has_virtual: bool, is_android: bool, pref: bool) -> bool:
	return has_virtual and is_android and pref


func _show_system_keyboard() -> void:
	var want := wants_system_keyboard(DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD),
		OS.has_feature("android"), AppPrefs.pc_system_keyboard)
	if not want:
		return
	DisplayServer.virtual_keyboard_show("", Rect2(), DisplayServer.KEYBOARD_TYPE_DEFAULT)
	_system_keyboard = true
	print("[PcCapture] %s: the system keyboard is up (type on it; keys without a keycode are mapped to a US layout)" % system.name)


func _hide_system_keyboard() -> void:
	if not _system_keyboard:
		return
	_system_keyboard = false
	DisplayServer.virtual_keyboard_hide()
	print("[PcCapture] the system keyboard is put away")


## Let go of every key this hub pressed on its own and any Scroll Lock tap still down, and forget the gesture.
func release_all() -> void:
	for code: int in _down.keys():
		system.call("_core_key", code, false, 0)
	_down.clear()
	for tap: Dictionary in _taps:
		_send(tap["event"] as InputEventKey, false)
	_taps.clear()
	_down_at.clear()
	_pad_release()
	var kb := PcCapture.keyboard_of(system)
	if kb != null and kb.has_method("pc_release_keys"):
		kb.call("pc_release_keys")
	gesture.reset()
	_alt_down = false
	_last_ring = -1.0


func _on_key(ev: InputEventKey) -> void:
	get_viewport().set_input_as_handled()
	if ev.is_echo():
		return
	if ev.keycode == KEY_ALT:
		_alt_down = ev.pressed
	match gesture.key(ev.keycode, ev.pressed, ev.location == KEY_LOCATION_RIGHT):
		PcExitGesture.Out.FORWARD:
			for e: InputEventKey in PcVirtualKeys.expand(ev):
				_deliver(e)
			if PcVirtualKeys.is_virtual(ev) and PcVirtualKeys.expand(ev).is_empty():
				print("[PcCapture] virtual key U+%04X has no key on a US layout: not typed" % ev.unicode)
		PcExitGesture.Out.TAP:
			# Scroll Lock came up before the ring filled: it was a key for the PC after all.
			var press := ev.duplicate() as InputEventKey
			press.pressed = true
			_send(press, true)
			var release := ev.duplicate() as InputEventKey
			release.pressed = false
			_taps.append({"event": release, "left": PcExitGesture.TAP_SECONDS})
		PcExitGesture.Out.EXIT:
			PcCapture.exit(system, "chord")


func _on_mouse(event: InputEvent) -> void:
	# Alt held: the mouse looks round the room instead of moving the PC's pointer (nothing is sent, nothing is taken from the look).
	if _alt_down and event is InputEventMouseMotion:
		return
	var mouse := PcCapture.mouse_of(system)
	if mouse == null or not _armed:
		return
	if event.device == DesktopPadService.SYNTH_DEVICE and _pad_owns_pointer():
		# The pad's own mouse events (right stick = look, RT/LT = buttons): the pointer is its left stick now,
		# so the clicks are not sent twice and the look is left to the player unless LB lends the stick.
		var synth_motion := event as InputEventMouseMotion
		if synth_motion != null:
			if _pad_lb():
				get_viewport().set_input_as_handled()
			return
		var synth_button := event as InputEventMouseButton
		if synth_button.button_index == MOUSE_BUTTON_LEFT or synth_button.button_index == MOUSE_BUTTON_MIDDLE:
			get_viewport().set_input_as_handled()
			return
	var motion := event as InputEventMouseMotion
	if motion != null:
		mouse.call("pc_raw_motion", motion.relative)
		get_viewport().set_input_as_handled()
		return
	var button := event as InputEventMouseButton
	if button.pressed:
		gesture.other_input()
	match button.button_index:
		MOUSE_BUTTON_LEFT:
			mouse.call("pc_set_button", RetroMouse.MOUSE_BTN_LEFT, button.pressed)
		MOUSE_BUTTON_RIGHT:
			mouse.call("pc_set_button", RetroMouse.MOUSE_BTN_RIGHT, button.pressed)
		MOUSE_BUTTON_MIDDLE:
			mouse.call("pc_set_button", RetroMouse.MOUSE_BTN_MIDDLE, button.pressed)
		MOUSE_BUTTON_WHEEL_UP:
			if button.pressed:
				mouse.call("pc_wheel", 1)
		MOUSE_BUTTON_WHEEL_DOWN:
			if button.pressed:
				mouse.call("pc_wheel", -1)
		_:
			return
	get_viewport().set_input_as_handled()


## The pad moves the PC's pointer with its left stick, clicks with its triggers (RT left, LT right) and keeps
## the look on the right stick; holding LB lends it the right stick as well. Off: the pad's own mouse events
## (right stick, RT, LT) reach the PC as the mouse's, as they did.
func _pad_owns_pointer() -> bool:
	return AppPrefs.pc_pad_mouse == "left" and _pad_device() >= 0


func _pad_device() -> int:
	return 0 if pad_source.is_valid() else DesktopPad.main_device


func _pad_state() -> Dictionary:
	if pad_source.is_valid():
		return pad_source.call() as Dictionary
	var d := DesktopPad.main_device
	return {
		"lx": Input.get_joy_axis(d, JOY_AXIS_LEFT_X), "ly": Input.get_joy_axis(d, JOY_AXIS_LEFT_Y),
		"rx": Input.get_joy_axis(d, JOY_AXIS_RIGHT_X), "ry": Input.get_joy_axis(d, JOY_AXIS_RIGHT_Y),
		"lt": Input.get_joy_axis(d, JOY_AXIS_TRIGGER_LEFT), "rt": Input.get_joy_axis(d, JOY_AXIS_TRIGGER_RIGHT),
		"lb": Input.is_joy_button_pressed(d, JOY_BUTTON_LEFT_SHOULDER),
	}


func _pad_lb() -> bool:
	return bool(_pad_state().get("lb", false))


## Pointer counts a step of the pad asks for: the left stick, plus the right while LB is held (pure).
static func pad_counts(state: Dictionary, delta: float) -> Vector2:
	var v := DesktopPadService.stick_vector(float(state.get("lx", 0.0)), float(state.get("ly", 0.0)))
	if bool(state.get("lb", false)):
		v += DesktopPadService.stick_vector(float(state.get("rx", 0.0)), float(state.get("ry", 0.0)))
	return v.limit_length(1.0) * PAD_POINTER_SPEED * delta


func _pad_pointer(delta: float) -> void:
	if not _armed or not _pad_owns_pointer():
		_pad_release()
		return
	var mouse := PcCapture.mouse_of(system)
	if mouse == null:
		return
	var state := _pad_state()
	var counts := pad_counts(state, delta)
	if counts != Vector2.ZERO:
		mouse.call("pc_raw_motion", counts)
		gesture.other_input()
	var left := DesktopPadService._trigger(_pad_left, float(state.get("rt", 0.0)))
	var right := DesktopPadService._trigger(_pad_right, float(state.get("lt", 0.0)))
	if left != _pad_left:
		_pad_left = left
		mouse.call("pc_set_button", RetroMouse.MOUSE_BTN_LEFT, left)
	if right != _pad_right:
		_pad_right = right
		mouse.call("pc_set_button", RetroMouse.MOUSE_BTN_RIGHT, right)


## The pad lets go of the buttons it holds on the PC's mouse.
func _pad_release() -> void:
	if not (_pad_left or _pad_right):
		return
	var mouse := PcCapture.mouse_of(system)
	if mouse != null:
		if _pad_left:
			mouse.call("pc_set_button", RetroMouse.MOUSE_BTN_LEFT, false)
		if _pad_right:
			mouse.call("pc_set_button", RetroMouse.MOUSE_BTN_RIGHT, false)
	_pad_left = false
	_pad_right = false


static func key_id(ev: InputEventKey) -> int:
	return int(ev.keycode) * 4 + int(ev.location)


## One key transition with its dwell: a release that comes before KEY_DWELL is held back, and a press of a key whose
## release is still held back sends that release first (the PC sees it up, then down, as it was typed).
func _deliver(ev: InputEventKey) -> void:
	var id := key_id(ev)
	if ev.pressed:
		for tap: Dictionary in _taps.duplicate():
			if tap.get("id", -1) == id:
				_taps.erase(tap)
				_send(tap["event"] as InputEventKey, false)
		_down_at[id] = Time.get_ticks_msec()
		_send(ev, true)
		return
	var age := (Time.get_ticks_msec() - int(_down_at.get(id, -100000))) / 1000.0
	_down_at.erase(id)
	if age < KEY_DWELL:
		var release := ev.duplicate() as InputEventKey
		release.pressed = false
		_taps.append({"event": release, "left": KEY_DWELL - age, "id": id})
		return
	_send(ev, false)


## One key to the PC: the plugged-in keyboard types it (its caps sink), else the machine hears it.
func _send(ev: InputEventKey, pressed: bool) -> void:
	var kb := PcCapture.keyboard_of(system)
	if kb != null and kb.has_method("pc_os_key"):
		kb.call("pc_os_key", ev, pressed)
		return
	var lib: Object = system.call("get_libretro_node")
	if lib == null:
		return
	var code := int(lib.call("GodotKeyToRetroKey", ev))
	if code == 0:
		return
	var character := int(ev.unicode)
	if character == 0 and code >= 32 and code <= 126:
		character = code
	if pressed:
		_down[code] = true
	else:
		_down.erase(code)
	system.call("_core_key", code, pressed, character)


func _button_down() -> bool:
	return Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) \
		or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) \
		or Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE)


func _block_owner() -> StringName:
	return StringName("pc_capture_%d" % system.get_instance_id())


func _find_locomotion() -> void:
	if not is_inside_tree():
		return
	_loco = get_tree().root.find_child("LocomotionManager", true, false) as LocomotionManager
	if _loco != null:
		_loco.set_block(_block_owner(), LocomotionManager.CHANNEL_DESKTOP_MOVE, true)
