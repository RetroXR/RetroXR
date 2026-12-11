## pc_capture_tests — a PC (DOS, Windows) that has the player's real keyboard and mouse, and the
## ways to give them back (docs/dev/pc.md, Phase 2).
##
## Grabbing a computer's keyboard or mouse hands the whole of both to the machine, which is the
## controller's F3 capture taken further -- and F3 is then a key the PC wants, so the way out is a
## HELD Scroll Lock or a Ctrl+Alt chord, never a plain Scroll Lock. Every case here is a way that goes wrong in play:
## a quick Scroll Lock that exits, a Ctrl+Alt+Del that lets go
## instead of reaching the PC, a key left down in the machine after the hand let go, a mouse button
## held across the grab that the hand never sees released.
##
## No core, no window: a fake machine records what it was told, and the hub is driven by calling its
## handlers with synthetic events.
##
##   "$godot" --headless --path RetroXR res://Tests/pc_capture_tests.tscn
extends "res://Tests/test_suite.gd"

const EXPECTED_CASES := 197


## A machine that records the keys it hears. is_computer() is what PcCapture.eligible asks.
class FakeSystem extends Node:
	var keys: Array = []
	var lib := FakeLibretro.new()

	func is_computer() -> bool:
		return true

	func get_libretro_node() -> Object:
		return lib

	func _core_key(code: int, down: bool, character: int) -> void:
		keys.append([code, down, character])

	func last() -> Array:
		return keys[keys.size() - 1] if not keys.is_empty() else []


class FakeLibretro extends RefCounted:
	func GodotKeyToRetroKey(ev: InputEventKey) -> int:
		return ev.keycode


class NotAComputer extends Node:
	func is_computer() -> bool:
		return false


## What a plugged-in mouse hears from the hub, and what a keyboard hears.
class FakeMouse extends Node:
	var motion := Vector2.ZERO
	var buttons := 0
	var wheel := 0
	var changes: Array = []

	func pc_capture_changed(on: bool) -> void:
		changes.append(on)

	func pc_raw_motion(rel: Vector2) -> void:
		motion += rel

	func pc_set_button(bit: int, down: bool) -> void:
		if down:
			buttons |= bit
		else:
			buttons &= ~bit

	func pc_wheel(dir: int) -> void:
		wheel += dir


class FakeKeyboard extends Node:
	var typed: Array = []
	var released := 0
	var changes: Array = []

	func pc_capture_changed(on: bool) -> void:
		changes.append(on)

	func pc_os_key(ev: InputEventKey, pressed: bool) -> void:
		typed.append([ev.keycode, pressed])

	func pc_release_keys() -> void:
		released += 1


func _ready() -> void:
	suite_tag = "pccap"
	get_tree().create_timer(60.0).timeout.connect(func() -> void:
		push_error("[pccap] TIMEOUT")
		get_tree().quit(1))

	_group_gesture()
	await _group_capture()
	await _group_hub_keys()
	await _group_virtual()
	await _group_hub_mouse()
	await _group_real_mouse()
	await _group_aim_ray()
	await _group_desk()
	await _group_pad()
	_group_prefs()

	PcCapture.clear()
	_eq(_case_count(), EXPECTED_CASES, "suite/every case ran")
	_finish()


# ── virtual/ ──────────────────────────────────────────────────────────────────

## A character with no key, as a virtual keyboard sends it.
func _vkey(c: int, pressed: bool) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.unicode = c
	ev.pressed = pressed
	return ev


func _codes(events: Array[InputEventKey]) -> Array:
	return events.map(func(e: InputEventKey) -> Array: return [e.keycode, e.pressed])


func _group_virtual() -> void:
	_ok(PcVirtualKeys.is_virtual(_vkey(97, true)), "virtual/a character with no keycode is a virtual key")
	_ok(not PcVirtualKeys.is_virtual(_ev(KEY_A, true)), "virtual/a keycode is a real key")
	_eq(_codes(PcVirtualKeys.expand(_ev(KEY_A, true))), [[KEY_A, true]], "virtual/a real key is left as it is")
	_eq(_codes(PcVirtualKeys.expand(_vkey(97, true))), [[KEY_A, true]], "virtual/a lower-case letter is its key")
	_eq(_codes(PcVirtualKeys.expand(_vkey(65, true))), [[KEY_SHIFT, true], [KEY_A, true]], "virtual/a capital is Shift then its key")
	_eq(_codes(PcVirtualKeys.expand(_vkey(65, false))), [[KEY_A, false], [KEY_SHIFT, false]], "virtual/and Shift comes up after it")
	_eq(_codes(PcVirtualKeys.expand(_vkey(33, true))), [[KEY_SHIFT, true], [KEY_1, true]], "virtual/! is Shift+1")
	_eq(_codes(PcVirtualKeys.expand(_vkey(58, true))), [[KEY_SHIFT, true], [KEY_SEMICOLON, true]], "virtual/: is Shift+;")
	_eq(_codes(PcVirtualKeys.expand(_vkey(49, true))), [[KEY_1, true]], "virtual/a digit is its key")
	_eq(_codes(PcVirtualKeys.expand(_vkey(32, true))), [[KEY_SPACE, true]], "virtual/a space is the space bar")
	_eq(_codes(PcVirtualKeys.expand(_vkey(10, true))), [[KEY_ENTER, true]], "virtual/a newline is Enter")
	_eq(_codes(PcVirtualKeys.expand(_vkey(8, true))), [[KEY_BACKSPACE, true]], "virtual/a backspace is Backspace")
	_eq(PcVirtualKeys.expand(_vkey(0x20AC, true)).size(), 0, "virtual/a character with no key here is not typed")
	_eq(PcVirtualKeys.expand(_vkey(65, true))[1].unicode, 65, "virtual/the key carries its character")

	PcCapture.clear()
	var sys := _machine()
	var holder := Node.new()
	add_child(holder)
	PcCapture.begin(sys, holder, "test")
	var hub := _hub(sys)
	hub._input(_vkey(72, true))
	_eq(sys.keys, [[KEY_SHIFT, true, 0], [KEY_H, true, 72]], "virtual/a capital H typed through the hub is Shift down, H down")
	hub._input(_vkey(72, false))
	_eq(sys.keys.size(), 2, "virtual/a release in the same frame is held for its dwell")
	hub._process(PcCaptureHub.KEY_DWELL + 0.01)
	_eq(sys.keys.slice(2), [[KEY_H, false, 72], [KEY_SHIFT, false, 0]], "virtual/then H comes up, then Shift")
	# A key struck again before its release went out: up first, then down.
	sys.keys.clear()
	hub._input(_ev(KEY_Z, true))
	hub._input(_ev(KEY_Z, false))
	hub._input(_ev(KEY_Z, true))
	_eq(sys.keys.map(func(k: Array) -> bool: return k[1]), [true, false, true], "virtual/a quick second strike is up, then down")
	hub._input(_ev(KEY_Z, false))
	hub._process(PcCaptureHub.KEY_DWELL + 0.01)
	_eq(sys.last()[1], false, "virtual/and it ends up")
	# A key held longer than the dwell is let go at once.
	sys.keys.clear()
	hub._input(_ev(KEY_Q, true))
	await get_tree().create_timer(PcCaptureHub.KEY_DWELL + 0.05).timeout
	hub._input(_ev(KEY_Q, false))
	_eq(sys.last(), [KEY_Q, false, KEY_Q], "virtual/a key held past the dwell comes up at once")
	# Letting go of the capture lets go of what is still held back.
	hub._input(_ev(KEY_E, true))
	hub._input(_ev(KEY_E, false))
	hub.release_all()
	_eq(sys.last()[1], false, "virtual/release_all flushes a held-back release")
	PcCapture.clear()


# ── gesture/ ──────────────────────────────────────────────────────────────────

func _key(g: PcExitGesture, code: int, pressed: bool, right := false) -> int:
	return g.key(code, pressed, right)


func _group_gesture() -> void:
	var O := PcExitGesture.Out
	var g := PcExitGesture.new()
	# A quick Scroll Lock is the PC's own key.
	_eq(_key(g, KEY_SCROLLLOCK, true), O.SWALLOW, "gesture/Scroll Lock down is held back")
	_eq(g.update(0.2), O.FORWARD, "gesture/a short hold has not let go yet")
	_ok(g.progress() > 0.1 and g.progress() < 0.3, "gesture/the ring fills with the hold (%.2f)" % g.progress())
	_eq(_key(g, KEY_SCROLLLOCK, false), O.TAP, "gesture/Scroll Lock up before the ring is full is a tap for the PC")
	_eq(g.progress(), 0.0, "gesture/the ring empties when Scroll Lock comes up")
	# A held Scroll Lock lets go, once.
	_key(g, KEY_SCROLLLOCK, true)
	_eq(g.update(0.6), O.FORWARD, "gesture/0.6 s of Scroll Lock is not enough")
	_eq(g.update(0.6), O.EXIT, "gesture/past a second of Scroll Lock lets go")
	_eq(g.update(0.5), O.FORWARD, "gesture/it lets go once, not every frame after")
	_eq(_key(g, KEY_SCROLLLOCK, false), O.SWALLOW, "gesture/the Scroll Lock that let go is not also typed")
	# F3 is a toggle key of the controllers too: the same hold lets go, and a tap is the PC's F3.
	g = PcExitGesture.new()
	_eq(_key(g, KEY_F3, true), O.SWALLOW, "gesture/F3 down is held back like Scroll Lock")
	_eq(_key(g, KEY_F3, false), O.TAP, "gesture/a quick F3 is the PC's own")
	_key(g, KEY_F3, true)
	_eq(g.update(1.1), O.EXIT, "gesture/a held F3 lets go")
	_eq(_key(g, KEY_SCROLLLOCK, true), O.FORWARD, "gesture/a second toggle key while one is held is the PC's")
	g = PcExitGesture.new()
	# Off: Scroll Lock is just a key.
	g.hold_enabled = false
	_eq(_key(g, KEY_SCROLLLOCK, true), O.FORWARD, "gesture/with the hold off Scroll Lock reaches the PC")
	_eq(g.progress(), 0.0, "gesture/with the hold off there is no ring")
	g.hold_enabled = true
	g.reset()

	# Ctrl+Alt, pressed and released clean.
	_eq(_key(g, KEY_CTRL, true), O.FORWARD, "gesture/Ctrl down reaches the PC")
	_eq(_key(g, KEY_ALT, true), O.FORWARD, "gesture/Alt down reaches the PC")
	_eq(_key(g, KEY_ALT, false), O.EXIT, "gesture/Ctrl+Alt let go clean lets go of the PC")
	_eq(_key(g, KEY_CTRL, false), O.FORWARD, "gesture/the other release after it is nothing")
	# Ctrl+Alt+Del is the PC's.
	_key(g, KEY_CTRL, true)
	_key(g, KEY_ALT, true)
	_eq(_key(g, KEY_DELETE, true), O.FORWARD, "gesture/Ctrl+Alt+Del's Del reaches the PC")
	_key(g, KEY_DELETE, false)
	_eq(_key(g, KEY_ALT, false), O.FORWARD, "gesture/Ctrl+Alt+Del does not let go of the PC")
	_key(g, KEY_CTRL, false)
	# And the next clean chord still does (the typed key does not poison it for ever).
	_key(g, KEY_CTRL, true)
	_key(g, KEY_ALT, true)
	_eq(_key(g, KEY_CTRL, false), O.EXIT, "gesture/a clean chord after a typed one still lets go")
	_key(g, KEY_ALT, false)
	# A key typed BEFORE the modifiers, still down: not a chord.
	g.reset()
	_key(g, KEY_A, true)
	_key(g, KEY_CTRL, true)
	_key(g, KEY_ALT, true)
	_eq(_key(g, KEY_ALT, false), O.FORWARD, "gesture/Ctrl+Alt over a key already down is the PC's")
	_key(g, KEY_CTRL, false)
	_key(g, KEY_A, false)
	# A mouse click in the middle of it too.
	g.reset()
	_key(g, KEY_CTRL, true)
	_key(g, KEY_ALT, true)
	g.other_input()
	_eq(_key(g, KEY_ALT, false), O.FORWARD, "gesture/a click between Ctrl and Alt keeps the chord for the PC")
	_key(g, KEY_CTRL, false)
	# Ctrl alone (Ctrl+C, Ctrl+Z) is typing.
	g.reset()
	_key(g, KEY_CTRL, true)
	_key(g, KEY_C, true)
	_key(g, KEY_C, false)
	_eq(_key(g, KEY_CTRL, false), O.FORWARD, "gesture/Ctrl+C does not let go of the PC")
	# Right Ctrl, the other chord.
	g.chord = PcExitGesture.chord_from_name("right_ctrl")
	g.reset()
	_key(g, KEY_CTRL, true, true)
	_eq(_key(g, KEY_CTRL, false, true), O.EXIT, "gesture/Right Ctrl alone lets go with that chord")
	_key(g, KEY_CTRL, true, false)
	_eq(_key(g, KEY_CTRL, false, false), O.FORWARD, "gesture/Left Ctrl does not, with that chord")
	_key(g, KEY_CTRL, true, false)
	_key(g, KEY_ALT, true)
	_key(g, KEY_ALT, false)
	_eq(_key(g, KEY_CTRL, false, false), O.FORWARD, "gesture/Ctrl+Alt is the PC's with that chord")
	# No chord.
	g.chord = PcExitGesture.chord_from_name("none")
	g.reset()
	_key(g, KEY_CTRL, true)
	_key(g, KEY_ALT, true)
	_eq(_key(g, KEY_ALT, false), O.FORWARD, "gesture/with no chord Ctrl+Alt is always the PC's")
	_eq(PcExitGesture.chord_from_name("nonsense"), PcExitGesture.Chord.CTRL_ALT,
		"gesture/an unknown chord name falls back to Ctrl+Alt")
	# The ring is cleared by a reset (a capture that ended mid-hold).
	g.chord = PcExitGesture.Chord.CTRL_ALT
	_key(g, KEY_SCROLLLOCK, true)
	g.update(0.5)
	g.reset()
	_eq(g.progress(), 0.0, "gesture/a reset empties the ring")
	_eq(g.update(2.0), O.FORWARD, "gesture/a reset forgets a hold in progress")


# ── capture/ ──────────────────────────────────────────────────────────────────

func _machine() -> FakeSystem:
	var sys := FakeSystem.new()
	sys.name = "FakePc"
	add_child(sys)
	return sys


func _hub(sys: Node) -> PcCaptureHub:
	return sys.get_node_or_null(PcCaptureHub.NODE_NAME) as PcCaptureHub


func _group_capture() -> void:
	PcCapture.clear()
	var sys := _machine()
	var kb := FakeKeyboard.new()
	var mouse := FakeMouse.new()
	add_child(kb)
	add_child(mouse)

	var other := NotAComputer.new()
	add_child(other)
	_ok(not PcCapture.eligible(other), "capture/a machine that is not a computer is not eligible")
	_ok(not PcCapture.begin(other, kb), "capture/begin refuses a machine that is not a computer")
	_ok(not PcCapture.eligible(null), "capture/nothing is not eligible")
	var loose := FakeSystem.new()
	_ok(not PcCapture.eligible(loose), "capture/a machine outside the tree is not eligible")
	loose.free()
	_ok(PcCapture.eligible(sys), "capture/a computer in the tree is eligible")
	other.queue_free()

	PcCapture.register(sys, kb, &"keyboard")
	PcCapture.register(sys, mouse, &"mouse")
	_eq(PcCapture.keyboard_of(sys), kb, "capture/the plugged keyboard is found")
	_eq(PcCapture.mouse_of(sys), mouse, "capture/the plugged mouse is found")

	_ok(PcCapture.begin(sys, kb, "test"), "capture/grabbing the keyboard starts it")
	_ok(PcCapture.is_on(sys) and PcCapture.any_on(), "capture/it is on for that machine and for the crosshair")
	_ok(_hub(sys) != null, "capture/the machine got a hub")
	_eq(mouse.changes, [true], "capture/the mouse is told, though it is not the one held")
	_eq(kb.changes, [true], "capture/the keyboard is told")
	var hub := _hub(sys)
	PcCapture.begin(sys, mouse, "test")
	_eq(sys.get_children().filter(func(n: Node) -> bool: return n is PcCaptureHub).size(), 1,
		"capture/a second holder shares the one hub")
	PcCapture.end(sys, kb)
	_ok(PcCapture.is_on(sys), "capture/it stays on while one device is still held")
	PcCapture.end(sys, mouse)
	_ok(not PcCapture.is_on(sys) and not PcCapture.any_on(), "capture/it ends with the last one let go")
	await get_tree().process_frame
	_ok(not is_instance_valid(hub), "capture/the hub is freed")
	_eq(kb.changes, [true, false], "capture/the keyboard is told it is over")

	# exit() is the player's way out: it ends it for everyone and the devices stay held.
	PcCapture.begin(sys, kb, "test")
	PcCapture.begin(sys, mouse, "test")
	PcCapture.exit(sys, "test")
	_ok(not PcCapture.is_on(sys), "capture/exit ends it though both devices are still held")
	await get_tree().process_frame
	_ok(_hub(sys) == null, "capture/exit frees the hub")
	PcCapture.end(sys, kb)
	PcCapture.end(sys, mouse)
	_ok(not PcCapture.is_on(sys), "capture/the devices being put down afterwards changes nothing")

	# A device unplugged is forgotten.
	PcCapture.unregister(sys, mouse, &"mouse")
	_ok(PcCapture.mouse_of(sys) == null, "capture/an unplugged mouse is no longer found")
	_eq(PcCapture.keyboard_of(sys), kb, "capture/the keyboard is still found")
	# A device freed while the capture is on: the last holder going ends it.
	PcCapture.begin(sys, kb, "test")
	kb.free()
	PcCapture.end(sys, null) if false else null
	PcCapture.exit(sys, "cleanup")
	_ok(PcCapture.is_on(sys) == false, "capture/exit with a freed holder still ends it")
	_ok(PcCapture.is_toggle_key(KEY_F3) and PcCapture.is_toggle_key(KEY_SCROLLLOCK)
		and not PcCapture.is_toggle_key(KEY_A), "capture/F3 and Scroll Lock are the toggle keys")
	# Aimed at, not held: a toggle key takes the keyboard and mouse of the computer it is plugged into.
	var kb2 := FakeKeyboard.new()
	add_child(kb2)
	_ok(not PcCapture.aimed_toggle(sys, kb2, false, _ev(KEY_F3, true)), "aim/not aimed at, the toggle key does nothing")
	_ok(not PcCapture.is_on(sys), "aim/and no capture began")
	_ok(not PcCapture.aimed_toggle(sys, kb2, true, _ev(KEY_A, true)), "aim/aimed at, an ordinary key is not the toggle")
	_ok(not PcCapture.aimed_toggle(sys, kb2, true, _ev(KEY_F3, false)), "aim/a key coming up is not the toggle")
	var echo := _ev(KEY_F3, true)
	echo.echo = true
	_ok(not PcCapture.aimed_toggle(sys, kb2, true, echo), "aim/an auto-repeat is not the toggle")
	_ok(PcCapture.aimed_toggle(sys, kb2, true, _ev(KEY_F3, true)), "aim/aimed at, F3 gives the computer the keyboard and mouse")
	_ok(PcCapture.is_on(sys), "aim/the capture is on with nothing picked up")
	_ok(not PcCapture.aimed_toggle(sys, kb2, true, _ev(KEY_SCROLLLOCK, true)), "aim/a capture already running is the hub's: no second begin")
	PcCapture.exit(sys, "cleanup")
	_ok(PcCapture.aimed_toggle(sys, kb2, true, _ev(KEY_SCROLLLOCK, true)), "aim/Scroll Lock does it too")
	PcCapture.exit(sys, "cleanup")
	var plain := NotAComputer.new()
	add_child(plain)
	_ok(not PcCapture.aimed_toggle(plain, kb2, true, _ev(KEY_F3, true)), "aim/not on a machine that is not a computer")
	plain.queue_free()
	kb2.queue_free()
	PcCapture.clear()
	sys.queue_free()
	mouse.queue_free()
	await get_tree().process_frame


# ── hub keys/ ─────────────────────────────────────────────────────────────────

func _ev(code: int, pressed: bool, right := false) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = code as Key
	ev.physical_keycode = code as Key
	ev.pressed = pressed
	if right:
		ev.location = KEY_LOCATION_RIGHT
	return ev


func _group_hub_keys() -> void:
	PcCapture.clear()
	var sys := _machine()
	var holder := Node.new()
	add_child(holder)
	_ok(PcCapture.begin(sys, holder, "test"), "keys/a bare machine can be captured")
	var hub := _hub(sys)

	hub._input(_ev(KEY_A, true))
	_eq(sys.last(), [KEY_A, true, KEY_A], "keys/a letter reaches the machine, with its character")
	hub._input(_ev(KEY_A, false))
	hub._process(PcCaptureHub.KEY_DWELL + 0.01)
	_eq(sys.last(), [KEY_A, false, KEY_A], "keys/and its release")
	# WASD is the PC's, not the player's.
	hub._input(_ev(KEY_W, true))
	_eq(sys.last()[0], KEY_W, "keys/W is typed on the PC, not walked")
	hub._input(_ev(KEY_W, false))
	# Echoes are dropped.
	var echo := _ev(KEY_B, true)
	echo.echo = true
	var before := sys.keys.size()
	hub._input(echo)
	_eq(sys.keys.size(), before, "keys/an auto-repeat is not sent again")

	# Scroll Lock tap: a press now, a release a moment later.
	sys.keys.clear()
	hub._input(_ev(KEY_SCROLLLOCK, true))
	_eq(sys.keys.size(), 0, "keys/Scroll Lock down is held back")
	hub._input(_ev(KEY_SCROLLLOCK, false))
	_eq(sys.keys, [[KEY_SCROLLLOCK, true, 0]], "keys/a quick Scroll Lock reaches the PC as a press")
	_ok(PcCapture.is_on(sys), "keys/a quick Scroll Lock does not let go")
	hub._process(PcExitGesture.TAP_SECONDS + 0.01)
	_eq(sys.last(), [KEY_SCROLLLOCK, false, 0], "keys/the tap is released a moment later")

	# Scroll Lock held: the ring, then out.
	var reticle := _RingProbe.new()
	reticle.add_to_group("desktop_reticle")
	add_child(reticle)
	hub._input(_ev(KEY_SCROLLLOCK, true))
	hub._process(0.5)
	_ok(PcCapture.exit_progress() > 0.4, "keys/the ring reaches the crosshair (%.2f)" % PcCapture.exit_progress())
	hub._process(0.6)
	_ok(not PcCapture.is_on(sys), "keys/a held Scroll Lock lets go of the PC")
	_eq(PcCapture.exit_progress(), 0.0, "keys/the ring is gone after it")
	_ok(reticle.last > 0.4 and reticle.last_call == 0.0, "keys/the crosshair's ring is told to go too, not left filled (was %.2f, last word %.2f)" % [reticle.last, reticle.last_call])
	reticle.queue_free()
	await get_tree().process_frame

	# Ctrl+Alt out.
	PcCapture.begin(sys, holder, "test")
	hub = _hub(sys)
	hub._input(_ev(KEY_CTRL, true))
	hub._input(_ev(KEY_ALT, true))
	hub._input(_ev(KEY_ALT, false))
	_ok(not PcCapture.is_on(sys), "keys/Ctrl+Alt lets go of the PC")
	await get_tree().process_frame

	# Whatever the PC saw go down is let go of at the end (a key held while Scroll Lock is held).
	sys.keys.clear()
	PcCapture.begin(sys, holder, "test")
	hub = _hub(sys)
	hub._input(_ev(KEY_SHIFT, true))
	hub._input(_ev(KEY_D, true))
	hub._input(_ev(KEY_SCROLLLOCK, true))
	hub._process(1.1)
	_ok(not PcCapture.is_on(sys), "keys/Scroll Lock held with keys down still lets go")
	var downs := sys.keys.filter(func(k: Array) -> bool: return k[1]).map(func(k: Array) -> int: return k[0])
	var ups := sys.keys.filter(func(k: Array) -> bool: return not k[1]).map(func(k: Array) -> int: return k[0])
	_eq(downs.size(), 2, "keys/two keys went down in the PC")
	for code: int in downs:
		_ok(ups.has(code), "keys/key %d the PC saw go down is let go of at the end" % code)
	await get_tree().process_frame

	# A plugged keyboard types the keys instead, and is told to let go.
	var kb := FakeKeyboard.new()
	add_child(kb)
	PcCapture.register(sys, kb, &"keyboard")
	sys.keys.clear()
	PcCapture.begin(sys, holder, "test")
	hub = _hub(sys)
	hub._input(_ev(KEY_Q, true))
	_eq(kb.typed, [[KEY_Q, true]], "keys/a plugged-in keyboard types the key (its caps sink)")
	_eq(sys.keys.size(), 0, "keys/and the machine is not also told directly")
	PcCapture.exit(sys, "test")
	_ok(kb.released >= 1, "keys/the keyboard lets go of its keys when the capture ends")
	await get_tree().process_frame

	# A suspended capture (TypingGuard: a text field has focus) lets the keys through.
	PcCapture.clear()
	PcCapture.register(sys, kb, &"keyboard")
	PcCapture.begin(sys, holder, "test")
	hub = _hub(sys)
	kb.typed.clear()
	ScrollLockCapture.set_suspended(true)
	hub._input(_ev(KEY_Z, true))
	ScrollLockCapture.set_suspended(false)
	_eq(kb.typed.size(), 0, "keys/a focused text field keeps its typing while the capture is suspended")

	PcCapture.clear()
	kb.queue_free()
	holder.queue_free()
	sys.queue_free()
	await get_tree().process_frame


# ── hub mouse/ ────────────────────────────────────────────────────────────────

func _motion(rel: Vector2) -> InputEventMouseMotion:
	var ev := InputEventMouseMotion.new()
	ev.relative = rel
	return ev


func _click(index: int, pressed: bool) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = index as MouseButton
	ev.pressed = pressed
	return ev


func _group_hub_mouse() -> void:
	PcCapture.clear()
	var sys := _machine()
	var holder := Node.new()
	add_child(holder)
	var mouse := FakeMouse.new()
	add_child(mouse)
	PcCapture.register(sys, mouse, &"mouse")
	PcCapture.begin(sys, holder, "test")
	var hub := _hub(sys)

	hub._input(_motion(Vector2(3, -2)))
	hub._input(_motion(Vector2(1, 1)))
	_eq(mouse.motion, Vector2(4, -1), "mouse/relative motion is passed on as counts")
	# Alt held: the motion is the player's look, not the PC's pointer.
	hub._input(_ev(KEY_ALT, true))
	hub._input(_motion(Vector2(9, 9)))
	_eq(mouse.motion, Vector2(4, -1), "mouse/with Alt held the motion is not sent to the PC")
	hub._input(_ev(KEY_ALT, false))
	hub._input(_motion(Vector2(1, 0)))
	_eq(mouse.motion, Vector2(5, -1), "mouse/Alt let go, the motion is the PC's again")
	hub._input(_click(MOUSE_BUTTON_LEFT, true))
	_eq(mouse.buttons, RetroMouse.MOUSE_BTN_LEFT, "mouse/left button down")
	hub._input(_click(MOUSE_BUTTON_RIGHT, true))
	_eq(mouse.buttons, RetroMouse.MOUSE_BTN_LEFT | RetroMouse.MOUSE_BTN_RIGHT, "mouse/right button joins it")
	hub._input(_click(MOUSE_BUTTON_LEFT, false))
	hub._input(_click(MOUSE_BUTTON_RIGHT, false))
	_eq(mouse.buttons, 0, "mouse/both let go")
	hub._input(_click(MOUSE_BUTTON_MIDDLE, true))
	_eq(mouse.buttons, RetroMouse.MOUSE_BTN_MIDDLE, "mouse/middle button")
	hub._input(_click(MOUSE_BUTTON_MIDDLE, false))
	hub._input(_click(MOUSE_BUTTON_WHEEL_UP, true))
	hub._input(_click(MOUSE_BUTTON_WHEEL_DOWN, true))
	hub._input(_click(MOUSE_BUTTON_WHEEL_DOWN, true))
	_eq(mouse.wheel, -1, "mouse/wheel notches are counted by direction (one up, two down)")

	# A click while Ctrl+Alt is half down makes it the PC's chord, not a way out.
	hub._input(_ev(KEY_CTRL, true))
	hub._input(_ev(KEY_ALT, true))
	hub._input(_click(MOUSE_BUTTON_LEFT, true))
	hub._input(_click(MOUSE_BUTTON_LEFT, false))
	hub._input(_ev(KEY_ALT, false))
	_ok(PcCapture.is_on(sys), "mouse/Ctrl+Alt with a click between is the PC's (Ctrl+Alt+click)")
	hub._input(_ev(KEY_CTRL, false))

	# Not armed: a button held when the capture began belongs to the hand until it comes up.
	hub._armed = false
	mouse.motion = Vector2.ZERO
	hub._input(_motion(Vector2(5, 5)))
	_eq(mouse.motion, Vector2.ZERO, "mouse/nothing is taken until the grabbing click has come up")
	hub._process(0.0)
	hub._input(_motion(Vector2(5, 5)))
	_eq(mouse.motion, Vector2(5, 5), "mouse/it is taken once no button is down any more")

	# No mouse plugged in: the pointer is the player's, to look round with.
	PcCapture.unregister(sys, mouse, &"mouse")
	mouse.motion = Vector2.ZERO
	hub._input(_motion(Vector2(9, 9)))
	_eq(mouse.motion, Vector2.ZERO, "mouse/with no mouse plugged in nothing goes to the PC")

	PcCapture.clear()
	mouse.queue_free()
	holder.queue_free()
	sys.queue_free()
	await get_tree().process_frame


# ── real mouse/ ───────────────────────────────────────────────────────────────

func _group_real_mouse() -> void:
	var mouse := (load("res://Scenes/Objects/peripherals/retro_mouse.tscn") as PackedScene).instantiate() as RetroMouse
	add_child(mouse)
	await get_tree().process_frame
	_eq(mouse._poll_buttons(), 0, "realmouse/nothing is down on a mouse nobody holds")
	mouse.pc_capture_changed(true)
	mouse.pc_set_button(RetroMouse.MOUSE_BTN_LEFT, true)
	_eq(mouse._poll_buttons(), RetroMouse.MOUSE_BTN_LEFT, "realmouse/a captured mouse reports the real left button")
	mouse.pc_set_button(RetroMouse.MOUSE_BTN_LEFT, false)
	_eq(mouse._poll_buttons(), 0, "realmouse/and its release")
	mouse.pc_wheel(1)
	_eq(mouse._poll_buttons(), RetroMouse.WHEEL_UP_BIT, "realmouse/a wheel notch up is the core's wheel-up bit")
	mouse._poll_buttons()
	_eq(mouse._poll_buttons(), 0, "realmouse/a notch lasts a couple of frames, not for ever")
	mouse.pc_wheel(-1)
	_eq(mouse._poll_buttons(), RetroMouse.WHEEL_DOWN_BIT, "realmouse/a notch down is the wheel-down bit")
	mouse.pc_raw_motion(Vector2(7, -3))
	_eq(mouse._pc_motion, Vector2(7, -3), "realmouse/raw counts are kept for the next report")
	mouse.pc_capture_changed(false)
	_eq(mouse._pc_motion, Vector2.ZERO, "realmouse/a capture ending drops what was pending")
	mouse.pc_set_button(RetroMouse.MOUSE_BTN_RIGHT, true)
	_eq(mouse._poll_buttons(), 0, "realmouse/with no capture the real buttons are not read")
	# The held hint teaches the way out once it is on a computer, and drops it off one.
	var hint := HeldHint.new()
	add_child(hint)
	PcCapture.dress_hint(hint, [&"capture"])
	var ids := hint._rows.map(func(r: Array) -> StringName: return r[0])
	_ok(ids.has(&"pc_exit_hold") and ids.has(&"pc_exit_chord"), "realmouse/the hint names the hold and the chord")
	PcCapture.undress_hint(hint)
	ids = hint._rows.map(func(r: Array) -> StringName: return r[0])
	_ok(not ids.has(&"pc_exit_hold") and not ids.has(&"pc_exit_chord"), "realmouse/and takes them off again")
	hint.queue_free()
	mouse.queue_free()
	await get_tree().process_frame


# ── aimray/ ───────────────────────────────────────────────────────────────────

## Aiming at a keyboard is the crosshair on its KEY FIELD, a pointer target that is never a grab target, so the desktop hand
## never highlights the board: "aimed at" has to come from where the ray is, not from the highlight (F3 / Scroll Lock did nothing).
func _group_aim_ray() -> void:
	var kb := (load("res://Scenes/Objects/peripherals/retro_keyboard.tscn") as PackedScene).instantiate() as RetroKeyboard
	var mouse := (load("res://Scenes/Objects/peripherals/retro_mouse.tscn") as PackedScene).instantiate() as RetroMouse
	add_child(kb)
	add_child(mouse)
	await get_tree().process_frame
	for dev: Node in [kb, mouse]:
		var tag := "aimray/" + dev.name + " "
		_ok(not bool(dev.get("_aimed")), tag + "not aimed at to begin with")
		dev.call("set_desktop_aimed", true)
		_ok(bool(dev.get("_aimed")), tag + "the crosshair on it is aimed at, with no highlight")
		dev.emit_signal("highlight_updated", dev, false)
		_ok(bool(dev.get("_aimed")), tag + "a highlight going out does not undo the crosshair")
		dev.call("set_desktop_aimed", false)
		_ok(not bool(dev.get("_aimed")), tag + "the crosshair leaving ends it")
		dev.emit_signal("highlight_updated", dev, true)
		_ok(bool(dev.get("_aimed")), tag + "a highlight alone still counts (a ray or a hand)")
		dev.emit_signal("highlight_updated", dev, false)
		_ok(not bool(dev.get("_aimed")), tag + "and its going out ends it")
	# The desktop hand: the ray on a key's field (a child of the board) is the board.
	var pickup := DesktopPickup.new()
	add_child(pickup)
	pickup.set_physics_process(false)
	var on_keys := InteractionTarget.new()
	on_keys.kind = InteractionTarget.KIND_POINTER
	on_keys.hit_node = kb.get_node("Keys") as Node3D
	on_keys.pointer_event_target = kb.get_node("Keys") as Node3D
	_eq(pickup._aim_owner(on_keys), kb, "aimray/the ray on the keys is the keyboard")
	var on_wall := InteractionTarget.new()
	on_wall.kind = InteractionTarget.KIND_POINTER
	on_wall.hit_node = pickup
	on_wall.pointer_event_target = pickup
	_eq(pickup._aim_owner(on_wall), null, "aimray/the ray on anything else is nobody")
	_eq(pickup._aim_owner(InteractionTarget.none()), null, "aimray/the ray on nothing is nobody")
	pickup._set_aimed_at(kb)
	_ok(bool(kb._aimed), "aimray/the hand tells the keyboard it is aimed at")
	pickup._set_aimed_at(mouse)
	_ok(not bool(kb._aimed) and bool(mouse._aimed), "aimray/moving to the mouse hands the aim over")
	pickup._set_aimed_at(null)
	_ok(not bool(mouse._aimed), "aimray/looking away ends it")
	pickup.queue_free()
	kb.queue_free()
	mouse.queue_free()
	await get_tree().process_frame


# ── desk/ ─────────────────────────────────────────────────────────────────────

func _group_desk() -> void:
	var lim := RetroMouse.DESK_TRAVEL_LIMIT
	_eq(RetroMouse.travel_after(Vector2.ZERO, Vector2(2400, 0), 2400.0, lim), Vector2(lim, 0), "desk/a metre of counts is clamped to the mat")
	_eq(RetroMouse.travel_after(Vector2.ZERO, Vector2(120, -240), 2400.0, lim), Vector2(0.05, -0.1), "desk/counts are metres over the sensitivity")
	_eq(RetroMouse.travel_after(Vector2(0.01, 0), Vector2(0, 0), 0.0, lim), Vector2(0.01, 0), "desk/no sensitivity moves nothing")
	_eq(RetroMouse.travel_recentred(Vector2(0.1, 0), 0.2, 0.5), Vector2(0.1, 0), "desk/a mouse just moved stays put")
	_ok(RetroMouse.travel_recentred(Vector2(0.1, 0), 2.0, 0.5).x < 0.1, "desk/a still mouse drifts back to the hand")

	# A floor 20 cm square, and a mouse stuck to it.
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.4, 0.1, 0.4)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(0, -0.05, 0)
	add_child(floor_body)
	var mouse := (load("res://Scenes/Objects/peripherals/retro_mouse.tscn") as PackedScene).instantiate() as RetroMouse
	add_child(mouse)
	await get_tree().physics_frame
	await get_tree().physics_frame
	mouse._stuck = true
	mouse._plane = Plane(Vector3.UP, Vector3.ZERO)
	mouse._visual.top_level = true
	mouse._apply_stick_visual()
	var home := mouse._visual.global_position
	var right := mouse._visual.global_transform.basis.x
	var fwd := -mouse._visual.global_transform.basis.z

	mouse._desk_follow(Vector2(120, 0), 0.016)
	var d := mouse._visual.global_position - home
	_ok(absf(d.dot(right) - 0.05) < 0.002, "desk/counts to the right slide the mouse right by metres (%s)" % d.dot(right))
	mouse._desk_follow(Vector2(0, 120), 0.016)
	d = mouse._visual.global_position - home
	_ok(absf(d.dot(fwd) + 0.05) < 0.002, "desk/counts down pull the mouse toward the user (%s)" % d.dot(fwd))
	mouse._desk_follow(Vector2(24000, 0), 0.016)
	_ok(mouse._desk_travel.x <= lim + 0.0001, "desk/it stops at the mat's edge (%s)" % mouse._desk_travel.x)
	# The hand's spot is near the floor's right edge (x = 0.2): a move that would leave it is refused.
	mouse.global_position = Vector3(0.12, 0, 0)
	mouse._plane = Plane(Vector3.UP, Vector3.ZERO)
	mouse._desk_travel = Vector2(0.05, 0)
	mouse._desk_follow(Vector2(200, 0), 0.016)
	_ok(absf(mouse._desk_travel.x - 0.05) < 0.0001, "desk/it does not go out over the floor's edge (%s)" % mouse._desk_travel.x)
	mouse._desk_follow(Vector2(-240, 0), 0.016)
	_ok(mouse._desk_travel.x < 0.0, "desk/and comes back the other way (%s)" % mouse._desk_travel.x)
	# The core's counts are what they were.
	mouse.pc_capture_changed(true)
	mouse.pc_raw_motion(Vector2(30, -12))
	_eq(mouse._pc_motion, Vector2(30, -12), "desk/the counts the core gets are untouched")
	# Switched off in the options: it stays under the hand.
	var was := AppPrefs.pc_mouse_desk_travel
	AppPrefs.pc_mouse_desk_travel = false
	mouse._desk_travel = Vector2.ZERO
	mouse._desk_follow(Vector2(120, 0), 0.016)
	_eq(mouse._desk_travel, Vector2.ZERO, "desk/with the option off the mouse does not travel")
	AppPrefs.pc_mouse_desk_travel = was
	# Lifted: a mouse let go of gives its travel back.
	mouse._desk_travel = Vector2(0.1, 0.1)
	mouse._unstick()
	_eq(mouse._desk_travel, Vector2.ZERO, "desk/a mouse lifted off the desk forgets its travel")
	_eq(_app_prefs_default("pc_mouse_desk_travel"), true, "desk/travel is on by default")
	_eq(_app_prefs_round_trip({"pc_mouse_desk_travel": false}).get("pc_mouse_desk_travel"), false, "desk/the option is saved and loaded")

	mouse.queue_free()
	floor_body.queue_free()
	await get_tree().process_frame


# ── pad/ ──────────────────────────────────────────────────────────────────────

var _pad_state := {}


func _pad_read() -> Dictionary:
	return _pad_state


func _group_pad() -> void:
	var was := AppPrefs.pc_pad_mouse
	AppPrefs.pc_pad_mouse = "left"
	_eq(PcCaptureHub.pad_counts({}, 0.1), Vector2.ZERO, "pad/a pad at rest points nowhere")
	_eq(PcCaptureHub.pad_counts({"lx": 0.1, "ly": -0.1}, 0.1), Vector2.ZERO, "pad/a stick inside its dead zone points nowhere")
	var full := PcCaptureHub.pad_counts({"lx": 1.0}, 0.1)
	_ok(absf(full.x - PcCaptureHub.PAD_POINTER_SPEED * 0.1) < 0.01 and full.y == 0.0, "pad/the left stick at full tilt is the pointer speed (%s)" % full)
	_ok(PcCaptureHub.pad_counts({"ly": 1.0}, 0.1).y > 0.0, "pad/stick down is the pointer down")
	_eq(PcCaptureHub.pad_counts({"rx": 1.0}, 0.1), Vector2.ZERO, "pad/the right stick looks, it does not point")
	_ok(PcCaptureHub.pad_counts({"rx": 1.0, "lb": true}, 0.1).x > 0.0, "pad/with LB the right stick points too")
	_ok(PcCaptureHub.pad_counts({"lx": 1.0, "rx": 1.0, "lb": true}, 0.1).length() <= PcCaptureHub.PAD_POINTER_SPEED * 0.1 + 0.01, "pad/both sticks together are no faster than one")

	PcCapture.clear()
	var sys := _machine()
	var holder := Node.new()
	add_child(holder)
	var mouse := FakeMouse.new()
	add_child(mouse)
	PcCapture.register(sys, mouse, &"mouse")
	PcCapture.begin(sys, holder, "test")
	var hub := _hub(sys)
	hub.pad_source = _pad_read
	_pad_state = {"lx": 1.0, "rt": 1.0}
	hub._process(0.1)
	_ok(mouse.motion.x > 0.0, "pad/the left stick moves the PC's mouse (%s)" % mouse.motion)
	_eq(mouse.buttons, RetroMouse.MOUSE_BTN_LEFT, "pad/RT is the left button")
	_pad_state = {"lt": 1.0}
	hub._process(0.1)
	_eq(mouse.buttons, RetroMouse.MOUSE_BTN_RIGHT, "pad/LT is the right button, and RT let go")
	_pad_state = {}
	hub._process(0.1)
	_eq(mouse.buttons, 0, "pad/both let go")
	_pad_state = {"rt": 1.0}
	hub._process(0.1)
	hub.release_all()
	_eq(mouse.buttons, 0, "pad/letting go of the capture lets go of the pad's button")

	# The pad's own mouse events (device 4242): clicks are not sent twice, the look is left alone.
	mouse.motion = Vector2.ZERO
	var synth := InputEventMouseButton.new()
	synth.device = DesktopPadService.SYNTH_DEVICE
	synth.button_index = MOUSE_BUTTON_LEFT
	synth.pressed = true
	hub._input(synth)
	_eq(mouse.buttons, 0, "pad/the pad's synthetic left click is not a second click")
	var look := InputEventMouseMotion.new()
	look.device = DesktopPadService.SYNTH_DEVICE
	look.relative = Vector2(9, 9)
	hub._input(look)
	_eq(mouse.motion, Vector2.ZERO, "pad/the right stick's look is not the PC's pointer")
	_pad_state = {"lb": true}
	hub._input(look)
	_eq(mouse.motion, Vector2.ZERO, "pad/and with LB held it is not both")
	# Pad pointer off: the pad's mouse events reach the PC as they did.
	AppPrefs.pc_pad_mouse = "off"
	hub._input(look)
	_eq(mouse.motion, Vector2(9, 9), "pad/with the pointer off the right stick is the PC's mouse")
	AppPrefs.pc_pad_mouse = "left"
	_eq(_app_prefs_default("pc_pad_mouse"), "left", "pad/the left stick points by default")
	_eq(_app_prefs_round_trip({"pc_pad_mouse": "off"}).get("pc_pad_mouse"), "off", "pad/the choice is saved and loaded")
	_eq(_app_prefs_round_trip({"pc_pad_mouse": "sideways"}).get("pc_pad_mouse"), "left", "pad/an unknown choice loads as left")

	_ok(PcCaptureHub.wants_system_keyboard(true, true, true), "pad/the headset's keyboard comes up on a headset")
	_ok(not PcCaptureHub.wants_system_keyboard(true, false, true), "pad/not on a desktop")
	_ok(not PcCaptureHub.wants_system_keyboard(false, true, true), "pad/not where the platform has none")
	_ok(not PcCaptureHub.wants_system_keyboard(true, true, false), "pad/not when the player turned it off")
	_eq(_app_prefs_default("pc_system_keyboard"), true, "pad/the headset keyboard is on by default")
	_eq(_app_prefs_round_trip({"pc_system_keyboard": false}).get("pc_system_keyboard"), false, "pad/and saved and loaded")

	AppPrefs.pc_pad_mouse = was
	PcCapture.clear()
	mouse.queue_free()
	holder.queue_free()
	sys.queue_free()
	await get_tree().process_frame


# ── prefs/ ────────────────────────────────────────────────────────────────────

func _group_prefs() -> void:
	_eq(_app_prefs_default("pc_auto_capture"), true, "prefs/a grab takes the PC's input by default")
	_eq(_app_prefs_default("pc_exit_hold"), true, "prefs/holding Scroll Lock lets go by default")
	_eq(_app_prefs_default("pc_exit_chord"), "ctrl_alt", "prefs/Ctrl+Alt lets go by default")
	var back := _app_prefs_round_trip({"pc_auto_capture": false, "pc_exit_hold": false,
		"pc_exit_chord": "right_ctrl"})
	_eq(back.get("pc_auto_capture"), false, "prefs/auto capture is saved and loaded")
	_eq(back.get("pc_exit_hold"), false, "prefs/the Scroll Lock hold switch is saved and loaded")
	_eq(back.get("pc_exit_chord"), "right_ctrl", "prefs/the chord is saved and loaded")
	var bad := _app_prefs_round_trip({"pc_exit_chord": "hyper_space"})
	_eq(bad.get("pc_exit_chord"), "ctrl_alt", "prefs/an unknown chord loads as Ctrl+Alt")


## Stands in for the desktop crosshair: remembers the biggest fill it was told and the last one.
class _RingProbe extends Node:
	var last := 0.0
	var last_call := -1.0

	func set_hold_progress(p: float) -> void:
		last_call = p
		last = maxf(last, p)
