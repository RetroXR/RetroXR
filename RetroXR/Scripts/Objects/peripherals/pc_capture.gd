## PcCapture — a PC that has the player's real keyboard and mouse (desktop).
##
## Grabbing the keyboard or the mouse of a computer (DOS, Windows) with the desktop hand hands the
## whole of both to that machine: every key (WASD and F3 included), the mouse's motion as relative
## counts and its buttons and wheel, and the crosshair, mouse-look and walking go quiet. It is the
## controller's F3 capture (ScrollLockCapture) taken further, because a PC reads the whole keyboard
## and a pointer: either grab starts it for BOTH, a fingertip of the other device is not needed.
##
## One state per SYSTEM, not per device: the keyboard and the mouse plug into the same machine and
## either one holding it keeps it. The first holder makes a PcCaptureHub on the machine (the node
## that reads the input), the last one letting go frees it. `exit()` is the player's own way out
## (PcExitGesture: hold Scroll Lock, or Ctrl+Alt): it ends the capture for everyone and the devices stay in
## the hand until they are put down.
##
## Static, like ScrollLockCapture's registry: the devices are far apart in the tree and ask each
## other nothing. Devices call begin/end/register; the hub calls exit; the crosshair asks any_on().
class_name PcCapture
extends RefCounted

## F3 and Scroll Lock start a capture the player ended (Ctrl+Alt, hold Scroll Lock), as they toggle a controller's.
const TOGGLE_KEYS: Array[int] = [KEY_SCROLLLOCK, KEY_F3]

## system instance id -> {system: WeakRef, holders: {device iid: WeakRef}, hub: WeakRef}
static var _states: Dictionary = {}
## system instance id -> {mouse: WeakRef, keyboard: WeakRef}: what is plugged into it, held or not.
static var _plugged: Dictionary = {}


## Whether a capture can happen on this system at all: a desktop session (a headset has its own
## paired keyboard and a hand) and a machine that is a computer.
static func eligible(system: Object) -> bool:
	if not is_instance_valid(system) or not system.has_method("is_computer"):
		return false
	var node := system as Node
	if node == null or not node.is_inside_tree() or node.get_viewport().use_xr:
		return false
	return bool(system.call("is_computer"))


static func is_toggle_key(keycode: int) -> bool:
	return TOGGLE_KEYS.has(keycode)


## A keyboard or mouse plugged into a computer, aimed at (highlighted by the desktop crosshair, NOT in the hand), takes the toggle key
## as the keyboard and mouse of that computer, the way an arcade panel is attached to by aiming at it: nothing to pick up. True when
## the key was taken. `device` is the one aimed at; a capture already running is the hub's.
static func aimed_toggle(system: Object, device: Node, aimed: bool, key: InputEventKey) -> bool:
	if key == null or not key.pressed or key.is_echo() or not is_toggle_key(key.keycode):
		return false
	# A toggle key seen by a keyboard or mouse plugged into a PC that nobody holds: say why it did nothing (read from a log).
	if not aimed:
		print("[PcCapture] %s pressed, %s is not aimed at: the crosshair must be on the keyboard or mouse" % [
			OS.get_keycode_string(key.keycode), device.name if device != null else "the device"])
		return false
	if system == null or not eligible(system):
		print("[PcCapture] %s pressed on %s but the machine cannot be captured (not a computer, or a headset)" % [
			OS.get_keycode_string(key.keycode), device.name if device != null else "the device"])
		return false
	if is_on(system):
		return false
	return begin(system, device, "aimed at + toggle key")


## `holder` took the PC in its hand. Returns whether the capture is on for it now.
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
		var hub := PcCaptureHub.new()
		hub.name = PcCaptureHub.NODE_NAME
		hub.system = system as Node
		(system as Node).add_child(hub)
		state["hub"] = weakref(hub)
		print("[PcCapture] %s: the keyboard and mouse are the PC's (%s, taken by %s)" % [
			(system as Node).name, why, holder.name])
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


## The player's own way out (PcExitGesture): ends the capture for every holder, which stay in the
## hand. Called by the hub.
static func exit(system: Object, why: String) -> void:
	if system == null or not is_instance_valid(system):
		return
	if _states.has(system.get_instance_id()):
		_finish(system, why)


static func is_on(system: Object) -> bool:
	return system != null and is_instance_valid(system) and _states.has(system.get_instance_id())


## True while any PC has the keyboard and mouse: the crosshair hides, as for a held controller.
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
		print("[PcCapture] the exit ring is put away")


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
	var hub: PcCaptureHub = hub_ref.get_ref() as PcCaptureHub if hub_ref != null else null
	if hub != null:
		hub.release_all()
		hub.queue_free()
	_clear_ring()
	print("[PcCapture] %s: the keyboard and mouse are yours again (%s)" % [(system as Node).name, why])
	_tell(system, false)


## Tell what is plugged in, so the keyboard lights its Scroll Lock and the mouse goes back to
## travel.
static func _tell(system: Object, on: bool) -> void:
	var entry: Dictionary = _plugged.get(system.get_instance_id(), {})
	for kind: StringName in entry.keys():
		var dev := (entry[kind] as WeakRef).get_ref() as Node
		if dev != null and dev.has_method("pc_capture_changed"):
			dev.call("pc_capture_changed", on)


## Teach the way out on a held keyboard's or mouse's hint once it is plugged into a computer: the rows
## say what the player's prefs say (a switched-off way is not offered). `drop_rows` are rows the PC's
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


## Take the exit rows back off (the device was unplugged from the computer).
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
