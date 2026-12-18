## KeyboardCapture — a machine that has the player's real keyboard (and mouse, if one is plugged in) on a desktop.
##
## One system for EVERY keyboard in the room: a keyboard object plugged into a machine (RetroKeyboard, any
## system), and a machine whose keys are its own (RetroSystem.has_keyboard: the C64's, the Amiga's case, a
## PC's, the Odyssey 2's membrane). Aiming at either and pressing F3 / Scroll Lock, or grabbing the keyboard
## with the desktop hand, hands the machine every key (WASD and F3 included), the plugged mouse's motion as
## relative counts and its buttons and wheel, and the crosshair, mouse-look and walking go quiet. Holding Alt
## lends the mouse back to the look; holding F3 / Scroll Lock (or the chord) is the way out (KeyboardExitGesture).
## It is the controller's F3 capture (ScrollLockCapture) taken further, because a keyboard machine reads the
## whole keyboard and often a pointer.
##
## One state per SYSTEM, not per device: the keyboard and the mouse plug into the same machine and
## either one holding it keeps it. A machine with a keyboard of its own is its own holder when aimed at.
## The first holder makes a KeyboardCaptureHub on the machine (the node that reads the input), the last one
## letting go frees it. `exit()` is the player's own way out: it ends the capture for everyone and the
## devices stay in the hand until they are put down.
##
## Static, like ScrollLockCapture's registry: the devices are far apart in the tree and ask each
## other nothing. Devices call begin/end/register; the hub calls exit; the crosshair asks any_on().
class_name KeyboardCapture
extends RefCounted

## F3 and Scroll Lock start a capture the player ended (Ctrl+Alt, hold Scroll Lock), as they toggle a controller's.
## One list for every F3 / Scroll Lock verb (the controllers' capture, PhysicalKeyboard's pointed binding and this one).
const TOGGLE_KEYS: Array[int] = ScrollLockCapture.TOGGLE_KEYS

## system instance id -> {system: WeakRef, holders: {device iid: WeakRef}, hub: WeakRef}
static var _states: Dictionary = {}
## system instance id -> {mouse: WeakRef, keyboard: WeakRef}: what is plugged into it, held or not.
static var _plugged: Dictionary = {}


## Whether a capture can happen on this system at all: a desktop session (a headset has its own
## paired keyboard and a hand) and something on the machine to pass through (takes_keys / takes_mouse).
static func eligible(system: Object) -> bool:
	if system == null or not is_instance_valid(system):
		return false
	var node := system as Node
	if node == null or not node.is_inside_tree() or node.get_viewport().use_xr:
		return false
	return takes_keys(system) or takes_mouse(system)


## The capture passes through what the machine has, nothing more: the real KEYBOARD when it has keys
## (its own, has_keyboard, or a keyboard plugged in), the real MOUSE when a mouse is plugged in, both
## when both. Asked live, so plugging or pulling a device mid-capture changes what is taken.
static func takes_keys(system: Object) -> bool:
	return has_keyboard(system) or keyboard_of(system) != null


static func takes_mouse(system: Object) -> bool:
	return mouse_of(system) != null


## Whether `obj` has keys of its own: a keyboard object, or a machine with an integrated keyboard.
## Duck-typed (`has_keyboard()`), so a mod's object joins by answering it.
static func has_keyboard(obj: Object) -> bool:
	return obj != null and is_instance_valid(obj) and obj.has_method("has_keyboard") and bool(obj.call("has_keyboard"))


static func is_toggle_key(keycode: int) -> bool:
	return TOGGLE_KEYS.has(keycode)


## A keyboard or mouse plugged into a machine, aimed at (highlighted by the desktop crosshair, NOT in the hand), takes the toggle key
## as the keyboard and mouse of that machine, the way an arcade panel is attached to by aiming at it: nothing to pick up. True when
## the key was taken. `device` is the one aimed at; a capture already running is the hub's.
static func aimed_toggle(system: Object, device: Node, aimed: bool, key: InputEventKey) -> bool:
	if key == null or not key.pressed or key.is_echo() or not is_toggle_key(key.keycode):
		return false
	# A toggle key seen by a keyboard or mouse plugged into a machine that nobody holds: say why it did nothing (read from a log).
	if not aimed:
		print("[KeyboardCapture] %s pressed, %s is not aimed at: the crosshair must be on the keyboard or mouse" % [
			OS.get_keycode_string(key.keycode), device.name if device != null else "the device"])
		return false
	if system == null or not eligible(system):
		print("[KeyboardCapture] %s pressed on %s but the machine cannot be captured (no keyboard or mouse, own or plugged in, or a headset)" % [
			OS.get_keycode_string(key.keycode), device.name if device != null else "the device"])
		return false
	if is_on(system):
		return false
	return begin(system, device, "aimed at + toggle key")


## The crosshair on the machine ITSELF (not on its keyboard or mouse) and the toggle key: a machine with a keyboard (its own, or
## one plugged in) takes the real keyboard, and the mouse when one is plugged in. Called by PhysicalKeyboard.desktop_toggle before
## it binds. The holder is the plugged keyboard, else the mouse, else the machine itself (its keys are its own). True when it took the key.
static func pointed_toggle(system: Object, key: InputEventKey) -> bool:
	if key == null or not key.pressed or key.is_echo() or not is_toggle_key(key.keycode) or not eligible(system):
		return false
	var device := keyboard_of(system)
	if device == null:
		device = mouse_of(system)
	if device == null:
		device = system as Node
	if is_on(system):
		return false
	return begin(system, device, "pointed at + toggle key")


## `holder` took the machine in hand (or is the machine, aimed at). Returns whether the capture is on for it now.
static func begin(system: Object, holder: Node, why := "grab") -> bool:
	if not eligible(system):
		return false
	var sid := system.get_instance_id()
	var state: Dictionary = _states.get(sid, {})
	var fresh := state.is_empty()
	if fresh:
		state = {"system": weakref(system), "holders": {}, "hub": null}
		_states[sid] = state
	(state["holders"] as Dictionary)[holder.get_instance_id()] = weakref(holder)
	if fresh:
		var hub := KeyboardCaptureHub.new()
		hub.name = KeyboardCaptureHub.NODE_NAME
		hub.system = system as Node
		(system as Node).add_child(hub)
		state["hub"] = weakref(hub)
		print("[KeyboardCapture] %s: %s the machine's (%s, taken by %s)" % [(system as Node).name,
			"the keyboard and mouse are" if takes_keys(system) and takes_mouse(system)
				else ("the keyboard is" if takes_keys(system) else "the mouse is"), why, holder.name])
		_tell(system, true)
	return true


## `holder` let go (dropped, unplugged, freed). The capture ends with the last of them.
static func end(system: Object, holder: Node) -> void:
	if system == null or not is_instance_valid(system):
		return
	var sid := system.get_instance_id()
	var state: Dictionary = _states.get(sid, {})
	if state.is_empty():
		return
	(state["holders"] as Dictionary).erase(holder.get_instance_id())
	for id: int in (state["holders"] as Dictionary).keys():
		if (state["holders"][id] as WeakRef).get_ref() == null:
			(state["holders"] as Dictionary).erase(id)
	if (state["holders"] as Dictionary).is_empty():
		_finish(system, "nothing is held any more")


## The player's own way out (KeyboardExitGesture): ends the capture for every holder, which stay in the
## hand. Called by the hub.
static func exit(system: Object, why: String) -> void:
	if system == null or not is_instance_valid(system):
		return
	if _states.has(system.get_instance_id()):
		_finish(system, why)


static func is_on(system: Object) -> bool:
	return system != null and is_instance_valid(system) and _states.has(system.get_instance_id())


## True while any machine has the keyboard and mouse: the crosshair hides, as for a held controller.
static func any_on() -> bool:
	for sid: int in _states.keys():
		var state: Dictionary = _states[sid]
		if (state["system"] as WeakRef).get_ref() == null:
			_states.erase(sid)
			continue
		return true
	return false


## How far round the exit ring is (the hold of Scroll Lock), for the crosshair.
static var _progress := 0.0

static func exit_progress() -> float:
	return _progress


static func set_exit_progress(p: float) -> void:
	_progress = p


## The ring is gone: the crosshair's too. The hub that filled it is freed on the way out, and its own last word to the crosshair was
## the ring's last fill (the circle stayed in the middle of the screen after F3 was held to leave).
static func _clear_ring() -> void:
	var had := _progress > 0.0
	_progress = 0.0
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null:
		tree.call_group("desktop_reticle", "set_hold_progress", 0.0)
	if had:
		print("[KeyboardCapture] the exit ring is put away")


## A keyboard or a mouse plugged into `system` (held or on the desk): the hub hands it the input.
## `kind` is &"keyboard" or &"mouse".
static func register(system: Object, device: Node, kind: StringName) -> void:
	if system == null or not is_instance_valid(system):
		return
	var sid := system.get_instance_id()
	var entry: Dictionary = _plugged.get(sid, {})
	entry[kind] = weakref(device)
	_plugged[sid] = entry


static func unregister(system: Object, device: Node, kind: StringName) -> void:
	if system == null or not is_instance_valid(system):
		return
	var entry: Dictionary = _plugged.get(system.get_instance_id(), {})
	var ref: WeakRef = entry.get(kind)
	if ref != null and ref.get_ref() == device:
		entry.erase(kind)
	end(system, device)


static func keyboard_of(system: Object) -> Node:
	return _device(system, &"keyboard")


static func mouse_of(system: Object) -> Node:
	return _device(system, &"mouse")


static func _device(system: Object, kind: StringName) -> Node:
	if system == null or not is_instance_valid(system):
		return null
	var ref: WeakRef = (_plugged.get(system.get_instance_id(), {}) as Dictionary).get(kind)
	return ref.get_ref() as Node if ref != null else null


static func _finish(system: Object, why: String) -> void:
	var sid := system.get_instance_id()
	var state: Dictionary = _states.get(sid, {})
	_states.erase(sid)
	var hub_ref := state.get("hub") as WeakRef
	var hub: KeyboardCaptureHub = hub_ref.get_ref() as KeyboardCaptureHub if hub_ref != null else null
	if hub != null:
		hub.release_all()
		hub.queue_free()
	_clear_ring()
	print("[KeyboardCapture] %s: the keyboard and mouse are yours again (%s)" % [(system as Node).name, why])
	_tell(system, false)


## Tell what is plugged in, so the keyboard lights its Scroll Lock and the mouse goes back to
## travel.
static func _tell(system: Object, on: bool) -> void:
	var entry: Dictionary = _plugged.get(system.get_instance_id(), {})
	for kind: StringName in entry.keys():
		var dev := (entry[kind] as WeakRef).get_ref() as Node
		if dev != null and dev.has_method("keyboard_capture_changed"):
			dev.call("keyboard_capture_changed", on)


## Teach the way out on a held keyboard's or mouse's hint once it is plugged into a machine with a keyboard: the rows
## say what the player's prefs say (a switched-off way is not offered). `drop_rows` are rows the
## capture replaces (the keyboard's own "F3: send keys here").
static func dress_hint(hint: HeldHint, drop_rows: Array[StringName] = []) -> void:
	if hint == null:
		return
	for id: StringName in drop_rows:
		hint.remove_row(id)
	if AppPrefs.pc_exit_hold:
		hint.add_row(&"pc_exit_hold", HeldHint.PLATFORM_DESKTOP, ["keyboard_f3_outline"],
			"hold — give the keyboard and mouse back")
	match AppPrefs.pc_exit_chord:
		"ctrl_alt":
			hint.add_row(&"pc_exit_chord", HeldHint.PLATFORM_DESKTOP,
				["keyboard_ctrl_outline", "keyboard_alt_outline"], "tap together — give them back")
		"right_ctrl":
			hint.add_row(&"pc_exit_chord", HeldHint.PLATFORM_DESKTOP, ["keyboard_ctrl_outline"],
				"right one, tapped — give them back")


## Take the exit rows back off (the device was unplugged from the machine).
static func undress_hint(hint: HeldHint) -> void:
	if hint == null:
		return
	hint.remove_row(&"pc_exit_hold")
	hint.remove_row(&"pc_exit_chord")


## Forget everything: a suite's reset.
static func clear() -> void:
	for sid: int in _states.keys():
		var hub := ((_states[sid] as Dictionary).get("hub") as WeakRef)
		var node := hub.get_ref() as Node if hub != null else null
		if node != null:
			node.queue_free()
	_states.clear()
	_plugged.clear()
	_clear_ring()
