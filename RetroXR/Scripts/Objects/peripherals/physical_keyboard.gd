## PhysicalKeyboard — the player's real keyboard bound to ONE thing in the room that has keys.
##
## The keyboard's answer to a controller's "Physical controller" row (RetroController.set_physical_pad):
## a computer's or a keyed console's menu (Controllers tab, "Physical Keyboard") or a RetroKeyboard's
## own menu binds the real keyboard to it, and from then on every key the machine knows types on it
## and moves its key, with nothing held and no capture toggled. Saved with the room, on the thing it is
## bound to. One keyboard, one target: binding another lets go of the first.
##
## **A headset's paired Bluetooth/USB keyboard, or the desktop's own.** Godot on Android delivers a
## paired keyboard as ordinary InputEventKeys through the same input path (GodotInputHandler), which
## nothing in the Quest build consumes before `_unhandled_key_input` but a focused text field
## (TypingGuard). On a desktop the real keyboard is also the player's (WASD), so while a binding is
## live walking is blocked (LocomotionManager's desktop move channel), and every key the target has
## is its; holding a RetroKeyboard and pressing F3 / Scroll Lock (ScrollLockCapture) is still the
## other way in, and while one is captured it wins.
##
## It is a child node of the target, named NODE_NAME, so it lives and dies with it (scene change,
## despawn) and the binding is found by asking the target.
##
## ── Live, and what the player keeps ──────────────────────────────────────────
## Bound is not always live. Keys go to the target only in XR, while it can take them (a machine
## powered on, a RetroKeyboard plugged in), the player is not typing into a text field (TypingGuard),
## and no held device has taken the keys with F3 / Scroll Lock (ScrollLockCapture, the explicit act
## wins). While live, the keys the target has are consumed; every other key still reaches the game.
##
## Out: **F3 or Scroll Lock HELD** (HOLD_MS) lets go, and **Ctrl+F12 unbinds** at once (UNBIND_HINT, shown
## under the menus' rows), as the menu's "None" does. While the binding is live a TAP of F3 / Scroll Lock is
## the machine's own key (the C64's f3), sent when it comes up: one rule on every machine (from PR #35).
## Not Escape (the C64's RUN/STOP); no C64 key is F12.
##
## ── On a desktop: point and press F3 / Scroll Lock ──────────────────────────────
## Pointing the crosshair at a machine that offers the row (offered_for) and pressing F3 or Scroll Lock
## (ScrollLockCapture.TOGGLE_KEYS) binds it, as the row does; pressing it again on the bound machine
## unbinds it. A COMPUTER takes the real mouse with it (PhysicalMouse.offered_for, in the port its menu
## last chose, else port 1: PhysicalMouse.default_socket), and lets it go with it: one press is the
## whole machine (the player's word, 2026-12-17). A keyed console takes the keyboard alone. Pointed at a
## held MOUSE (RetroMouse), the same press binds the real mouse to it, and again unbinds it
## (pointed_target; the keyboard is not touched). The press is heard by the DesktopKeyboardBind autoload (physical_keyboard_desktop.gd),
## which also puts a row on the machine's HeldHint while it is pointed at. What is pointed at is the
## Tab menu's object (InteractionResolver.options_host) when that is such a machine: a mod's computer
## works as the game's own do. A held device that could capture the keys (ScrollLockCapture.any_eligible)
## has the press first. On the bound machine, live, F3 stays the machine's own key when it has one
## (the C64's and the VIC-20's f3): Scroll Lock and Ctrl+F12 unbind it then.
##
## While bound, a keyboard glyph (ScrollLockCapture's look) stands on the table just in front of the
## target's +Z edge (PLACE_FRONT_FOOT), dimmed while the keys do not reach it (switched off), hidden while
## a held device has captured them.
##
## ── Only state changes, and every key let go ─────────────────────────────────
## Auto-repeat (`is_echo`) never reaches the target, nor a second press of a key already down, nor a
## release of a key it never pressed. Every key down is released when the binding goes, the keyboard
## stops being live (power off, unplug, paused, a capture taken), the window loses focus, and the
## target leaves the tree: a core that never sees a key-up holds the key forever.
class_name PhysicalKeyboard
extends Node

const NODE_NAME := "PhysicalKeyboard"
## What the menus show under the row.
const UNBIND_HINT := "Hold F3 or press Ctrl+F12 to unbind it and get your keyboard back."
## How long F3 / Scroll Lock is held to let go; shorter is a tap, which is the machine's key.
const HOLD_MS := 600
## How long a tapped key stays down in the core: sent down and up in one frame, a core can miss it.
const TAP_DOWN_MS := 80
## The locomotion block's owner while a binding is live on a desktop.
const _MOVE_BLOCK := &"physical_keyboard"
## A suite's stand-in for "a headset is on" (null: ask the viewport).
static var xr_override: Variant = null
## Nerd Font: keyboard, the glyph the game's captures show (RetroKeyboard.ICON_CAPTURE).
const GLYPH := 0xF11C
const GLYPH_SIZE := 0.035
const GLYPH_NODE := "PhysicalKeyboardGlyph"
const GLYPH_DIM := 0.4
## HeldHint rows on a pointed machine.
const ROW_BIND := &"bind_keyboard"
const ROW_UNBIND := &"unbind_keyboard"
const HINT_GLYPHS: Array = ["keyboard_scroll_lock_outline"]

## The one PhysicalKeyboard bound now (a WeakRef), or null.
static var _bound: WeakRef = null

## (retrok: int, down: bool, character: int) -> void: one key to the target.
var _send: Callable = Callable()
## (event: InputEventKey) -> int: the RETROK code of a real key, 0 for one the target has none of.
var _translate: Callable = Callable()
## () -> bool: may the target take keys now (powered on, plugged in).
var _can_take: Callable = Callable()
## What it is bound to, for the log.
var label := ""
## RETROK codes down through this binding.
var _down: Dictionary = {}
## F3 / Scroll Lock down on the live target (keycode -> msec it went down): a tap or a hold, not known yet.
var _toggle_held: Dictionary = {}
## Tapped keys sent down, waiting to go up (RETROK code -> msec it goes up).
var _tap_ups: Dictionary = {}
var _live := false


# ── Binding ───────────────────────────────────────────────────────────────────

## Bind the real keyboard to `target`. One keyboard, one target: whatever had it lets go first.
static func bind(target: Node, send: Callable, translate: Callable, can_take: Callable,
		what: String) -> PhysicalKeyboard:
	var prev := current()
	if prev != null and prev.get_parent() != target:
		unbind(prev.get_parent())
	var pk := of(target)
	if pk == null:
		pk = PhysicalKeyboard.new()
		pk.name = NODE_NAME
		target.add_child(pk)
	pk._send = send
	pk._translate = translate
	pk._can_take = can_take
	pk.label = what
	_bound = weakref(pk)
	pk._show_glyph()
	print("[Keyboard] the physical keyboard is bound to %s" % what)
	PhysicalMouse.announce(target)
	return pk


## Bind it to a machine: its keys go through RetroSystem._core_key, the one key path (netplay
## schedule, port 0, the model's on_core_key), translated by its own Libretro node.
static func bind_system(sys: RetroSystem) -> PhysicalKeyboard:
	return bind(sys, Callable(sys, "_core_key"), _system_translate.bind(sys),
		func() -> bool: return is_instance_valid(sys) and sys.is_powered_on,
		sys.systemid if sys.system_label.is_empty() else sys.system_label)


static func _system_translate(event: InputEventKey, sys: RetroSystem) -> int:
	if not is_instance_valid(sys):
		return 0
	var lib: Libretro = sys.get_libretro_node()
	return lib.GodotKeyToRetroKey(event) if lib != null else 0


## Let go of `target`'s binding, releasing every key still down through it.
static func unbind(target: Node) -> void:
	var pk := of(target)
	if pk == null:
		return
	pk.release_all("unbound")
	pk._set_live(false)
	if current() == pk:
		_bound = null
	target.remove_child(pk)
	pk.queue_free()
	var glyph := target.get_node_or_null(GLYPH_NODE)
	if glyph != null:
		target.remove_child(glyph)
		glyph.queue_free()
	print("[Keyboard] the physical keyboard is no longer bound to %s" % pk.label)
	PhysicalMouse.announce(target)


static func of(target: Object) -> PhysicalKeyboard:
	if not (target is Node) or not is_instance_valid(target):
		return null
	var pk := (target as Node).get_node_or_null(NODE_NAME) as PhysicalKeyboard
	return pk if pk != null and not pk.is_queued_for_deletion() else null


static func bound_to(target: Object) -> bool:
	return of(target) != null


## The binding in force, or null.
static func current() -> PhysicalKeyboard:
	if _bound == null:
		return null
	var pk := _bound.get_ref() as PhysicalKeyboard
	if pk == null or pk.is_queued_for_deletion():
		_bound = null
		return null
	return pk


## True in a headset. Off one the keyboard is the player's and F3 / Scroll Lock captures it.
static func in_xr(from: Node) -> bool:
	if xr_override != null:
		return bool(xr_override)
	return from != null and from.is_inside_tree() and from.get_viewport().use_xr


## Whether a machine's menu offers "Physical Keyboard": a home computer (SystemInfo `computer`) or a
## model with keys of its own (RetroSystemModel.builtin_keyboard), in a headset or on a desktop.
static func offered_for(sys: RetroSystem) -> bool:
	if sys == null:
		return false
	var info := SystemInfo.for_system(sys.systemid)
	if info != null and info.computer:
		return true
	var model := sys.get_model()
	return model != null and model.builtin_keyboard()


# ── Live ──────────────────────────────────────────────────────────────────────

func is_live() -> bool:
	return _live


## Whether keys should go to the target right now (see the header).
func _want_live() -> bool:
	return is_inside_tree() and not ScrollLockCapture.is_suspended() \
		and not ScrollLockCapture.any_active() and _target_ready()


func _target_ready() -> bool:
	return _can_take.is_valid() and bool(_can_take.call())


func _process(_delta: float) -> void:
	var want := _want_live()
	if want != _live:
		_set_live(want)
	_update_glyph()
	var now := Time.get_ticks_msec()
	for code: int in _tap_ups.keys():
		if now >= int(_tap_ups[code]):
			_tap_ups.erase(code)
			if _send.is_valid():
				_send.call(code, false, 0)
	for keycode: int in _toggle_held.keys():
		if now - int(_toggle_held[keycode]) >= HOLD_MS:
			_toggle_held.clear()
			_let_go("%s held" % OS.get_keycode_string(keycode))
			return


## F3 / Scroll Lock held: the binding goes, and on a computer the real mouse with it (F3 gave it both).
func _let_go(why: String) -> void:
	var target := get_parent()
	print("[Keyboard] %s: %s -- unbinding" % [label, why])
	unbind(target)
	if target is RetroSystem:
		PhysicalMouse.unbind(target)
	if target is Node3D:
		refresh_hint(target as Node3D)


## F3 / Scroll Lock on the live target: held, it lets go (_process); tapped, it is the target's own key, sent
## when it comes up and held down TAP_DOWN_MS. Always consumed.
func _tap_or_hold(key: InputEventKey) -> bool:
	if key.is_echo():
		return true
	if key.is_pressed():
		if not _toggle_held.has(key.keycode):
			_toggle_held[key.keycode] = Time.get_ticks_msec()
		return true
	if not _toggle_held.has(key.keycode):
		return true
	_toggle_held.erase(key.keycode)
	var code := int(_translate.call(key)) if _translate.is_valid() else 0
	if code == 0:
		print("[Keyboard] %s: %s tapped, a key it has none of" % [label, OS.get_keycode_string(key.keycode)])
		return true
	if _send.is_valid():
		_send.call(code, true, 0)
	_tap_ups[code] = Time.get_ticks_msec() + TAP_DOWN_MS
	return true


# ── The glyph ─────────────────────────────────────────────────────────────────

var _glyph: Label3D = null
var _glyph_frames := 0


func _show_glyph() -> void:
	var host := get_parent() as Node3D
	if host == null:
		return
	_glyph = ScrollLockCapture.make_glyph(host, GLYPH, GLYPH_SIZE, GLYPH_NODE)
	_glyph_frames = 0
	_update_glyph()


## Shown while bound; dimmed while the keys do not reach the target, hidden while a held device has
## them. Re-measured now and then: a model can load (and resize the body) after the binding.
func _update_glyph() -> void:
	if not is_instance_valid(_glyph):
		return
	var on := not ScrollLockCapture.any_active()
	_glyph.visible = on
	if not on:
		return
	_glyph.modulate.a = 1.0 if _live else GLYPH_DIM
	if _glyph_frames % 30 == 0:
		ScrollLockCapture.place_glyph(_glyph, get_parent() as Node3D,
			ScrollLockCapture.PLACE_FRONT_FOOT, GLYPH_SIZE)
	_glyph_frames += 1


func glyph() -> Label3D:
	return _glyph if is_instance_valid(_glyph) else null


func _set_live(on: bool) -> void:
	if on == _live:
		return
	_live = on
	if not on:
		release_all("no longer live")
	_block_walking(on and is_inside_tree() and not in_xr(self))
	print("[Keyboard] keys %s %s (xr=%s, typing=%s, capture=%s, ready=%s)" % [
		"go to" if on else "do not go to", label, str(in_xr(self)),
		str(ScrollLockCapture.is_suspended()), str(ScrollLockCapture.any_active()), str(_target_ready())])


## On a desktop, WASD is the machine's while the keys are: the desktop move channel is blocked.
func _block_walking(on: bool) -> void:
	var tree := get_tree() if is_inside_tree() else null
	if tree == null:
		return
	var loco := tree.root.find_child("LocomotionManager", true, false) as LocomotionManager
	if loco != null:
		loco.set_block(_MOVE_BLOCK, LocomotionManager.CHANNEL_DESKTOP_MOVE, on)


## Whether a key that is F11 goes on to the desktop's fullscreen (TvFullscreen) and not to `machine`: always
## for Ctrl+F11, and for a plain F11 unless the machine keeps it (RetroSystem.f11_to_game). A key that is not
## F11 never does. Every path that hands the real keyboard to a core asks first (this binding, a held
## RetroKeyboard's capture): Godot gives a key to _unhandled_key_input BEFORE _unhandled_input, so a
## binding that took every key it could translate ate F11 and fullscreen never opened while it was live.
static func f11_passes(key: InputEventKey, machine: Variant) -> bool:
	if key == null or not (key.keycode == KEY_F11 or key.physical_keycode == KEY_F11):
		return false
	return key.ctrl_pressed or not _wants_f11(machine)


## Whether a plain F11 is the GAME's now, not the desktop's fullscreen: the real keyboard types on a
## machine whose `f11_to_game` is set, through a live binding here or a held device's capture. Ctrl+F11
## never is. TvFullscreen asks too, for an F11 no binding took (one that is not live).
static func f11_is_game(key: InputEventKey) -> bool:
	if key == null or key.ctrl_pressed or not (key.keycode == KEY_F11 or key.physical_keycode == KEY_F11):
		return false
	var pk := current()
	if pk != null and pk.is_live() and _wants_f11(pk._machine()):
		return true
	for host: Node3D in ScrollLockCapture.active_hosts():
		var machine: Variant = host if host is RetroSystem \
			else (host.call("get_connected_system") if host.has_method("get_connected_system") else null)
		if _wants_f11(machine):
			return true
	return false


static func _wants_f11(machine: Variant) -> bool:
	return machine is RetroSystem and is_instance_valid(machine) and (machine as RetroSystem).f11_to_game


## The machine the keys go to: the bound machine, or the one a bound RetroKeyboard is plugged into.
func _machine() -> RetroSystem:
	var parent := get_parent()
	if parent is RetroSystem:
		return parent as RetroSystem
	if parent != null and parent.has_method("get_connected_system"):
		return parent.call("get_connected_system") as RetroSystem
	return null


## Ctrl+F12: unbinds, giving the player their keyboard back.
static func is_unbind(event: InputEventKey) -> bool:
	return event.keycode == KEY_F12 and event.ctrl_pressed


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	# Held first: Ctrl+F12 unbinds, which takes this node out of the tree, and then it has no viewport.
	var viewport := get_viewport()
	if key != null and handle_key(key) and viewport != null:
		viewport.set_input_as_handled()


## One real key event. Returns true when it was the target's (the caller marks it handled). Public
## for the suites, which hand events in.
func handle_key(key: InputEventKey) -> bool:
	if is_unbind(key):
		if key.is_pressed() and not key.is_echo():
			print("[Keyboard] %s: Ctrl+F12 -- unbinding" % label)
			# Ctrl is crouch, and it is still down: hold walking and crouching until the chord is let go.
			_KeysUpHold.start(get_tree() if is_inside_tree() else null)
			unbind(get_parent())
		return true
	var want := _want_live()
	if want != _live:
		_set_live(want)
	if ScrollLockCapture.TOGGLE_KEYS.has(key.keycode):
		var pointed: Node3D = null
		if not in_xr(self):
			# A held device that could capture has it; something else pointed at is bound by it
			# (DesktopKeyboardBind's verb).
			if ScrollLockCapture.any_eligible():
				return false
			pointed = pointed_target(get_viewport())
			if pointed != null and pointed != get_parent():
				return desktop_toggle(key, pointed)
		# Live, wherever it is aimed: a tap is the target's key, a hold lets go. Not live (switched off,
		# unplugged), the target pointed at is let go at once, as it always was.
		if _live:
			return _tap_or_hold(key)
		if pointed != null:
			return desktop_toggle(key, pointed)
	if not _live or not _translate.is_valid():
		return false
	if f11_passes(key, _machine()):
		return false
	var code := int(_translate.call(key))
	if code == 0:
		return false
	# Consumed even when it changes nothing: a repeat must not walk or open a menu either.
	if key.is_echo():
		return true
	var down := key.is_pressed()
	if down == _down.has(code):
		return true
	var character := 0
	if down:
		_down[code] = true
		character = int(key.unicode)
		if character == 0 and code >= 32 and code <= 126:
			character = code
	else:
		_down.erase(code)
	if _send.is_valid():
		_send.call(code, down, character)
	return true


## Whether `key` is the target's own key right now (live, and the target has it).
func owns_key(key: InputEventKey) -> bool:
	return _want_live() and _translate.is_valid() and int(_translate.call(key)) != 0


# ── Desktop: point and press ──────────────────────────────────────────────────

## The machine the desktop crosshair is on, when it offers the keyboard (offered_for), else null.
static func pointed_computer(viewport: Viewport) -> RetroSystem:
	var sys := _pointed_host(viewport) as RetroSystem
	return sys if sys != null and offered_for(sys) else null


## What F3 / Scroll Lock acts on under the desktop crosshair: a machine that offers the keyboard
## (pointed_computer), a keyboard OBJECT (anything with set_physical_keyboard: a RetroKeyboard, a mod's),
## or a held mouse (RetroMouse: the real mouse), else null.
static func pointed_target(viewport: Viewport) -> Node3D:
	var host := _pointed_host(viewport)
	if host is RetroMouse or is_keyboard_object(host):
		return host
	var sys := host as RetroSystem
	return sys if sys != null and offered_for(sys) else null


## Whether `obj` is a keyboard the real keyboard can be bound to: it has set_physical_keyboard (duck-typed, so a
## mod's keyboard joins by having it). Not a machine.
static func is_keyboard_object(obj: Object) -> bool:
	return obj != null and is_instance_valid(obj) and not (obj is RetroSystem) \
		and obj.has_method("set_physical_keyboard")


## The Tab menu's object under the desktop crosshair (InteractionResolver.options_host), or null.
static func _pointed_host(viewport: Viewport) -> Node3D:
	if viewport == null or viewport.use_xr:
		return null
	var cam := viewport.get_camera_3d()
	if cam == null or not cam.is_inside_tree():
		return null
	var from := cam.global_position
	var to := from - cam.global_transform.basis.z * 10.0
	return InteractionResolver.options_host(cam.get_world_3d().direct_space_state, from, to)


## F3 / Scroll Lock on a desktop with `pointed` under the crosshair: binds it, or unbinds it when it is
## the one bound. A machine takes the keyboard (and a computer the mouse); a held mouse the real mouse.
## Returns true when the key was this verb's (the caller marks it handled).
static func desktop_toggle(key: InputEventKey, pointed: Node3D) -> bool:
	if key == null or pointed == null or not ScrollLockCapture.TOGGLE_KEYS.has(key.keycode):
		return false
	if in_xr(pointed) or ScrollLockCapture.is_suspended() or ScrollLockCapture.any_eligible():
		if key.is_pressed() and not key.is_echo():
			print("[Keyboard] %s on %s: not a bind (xr=%s, typing=%s, a held device can capture=%s)" % [
				OS.get_keycode_string(key.keycode), pointed.name, str(in_xr(pointed)),
				str(ScrollLockCapture.is_suspended()), str(ScrollLockCapture.any_eligible())])
		return false
	if not key.is_pressed() or key.is_echo():
		return true
	if pointed is RetroMouse:
		var mouse := pointed as RetroMouse
		var on := not PhysicalMouse.bound_to(mouse)
		print("[Keyboard] %s pointed at, %s -- %s the physical mouse" % [mouse.name,
			OS.get_keycode_string(key.keycode), "binding" if on else "unbinding"])
		mouse.set_physical_mouse(on)
		HeldHint.note_on(mouse, ROW_BIND if on else ROW_UNBIND)
		var mhint := refresh_hint(mouse)
		if mhint != null and not mouse.is_picked_up():
			mhint.show_unheld()
		return true
	if is_keyboard_object(pointed):
		var on_kb := not bound_to(pointed)
		print("[Keyboard] %s pointed at, %s -- %s the physical keyboard" % [pointed.name,
			OS.get_keycode_string(key.keycode), "binding" if on_kb else "unbinding"])
		pointed.call("set_physical_keyboard", on_kb)
		HeldHint.note_on(pointed, ROW_BIND if on_kb else ROW_UNBIND)
		var khint := refresh_hint(pointed)
		if khint != null and pointed.has_method("is_picked_up") and not pointed.call("is_picked_up"):
			khint.show_unheld()
		return true
	if not (pointed is RetroSystem):
		return false
	if bound_to(pointed):
		print("[Keyboard] %s pointed at, %s -- unbinding" % [of(pointed).label, OS.get_keycode_string(key.keycode)])
		unbind(pointed)
		PhysicalMouse.unbind(pointed)
		HeldHint.note_on(pointed, ROW_UNBIND)
	else:
		bind_system(pointed as RetroSystem)
		if PhysicalMouse.offered_for(pointed as RetroSystem):
			PhysicalMouse.bind_system(pointed as RetroSystem, PhysicalMouse.default_socket(pointed as RetroSystem))
		HeldHint.note_on(pointed, ROW_BIND)
	var hint := refresh_hint(pointed)
	if hint != null and not pointed.is_picked_up():
		hint.show_unheld()
	return true


## The pointed thing's HeldHint row: how to bind it, or how to let it go. A held mouse's speaks of the
## real mouse.
static func refresh_hint(target: Node3D) -> HeldHint:
	var hint := HeldHint.for_node(target)
	if hint == null:
		return null
	hint.remove_row(ROW_BIND)
	hint.remove_row(ROW_UNBIND)
	if is_keyboard_object(target):
		# Put down only: held, F3 is its capture (ScrollLockCapture's own row).
		var kb := of(target)
		if kb == null:
			hint.add_row(ROW_BIND, HeldHint.PLATFORM_DESKTOP, HINT_GLYPHS, "or F3 — bind keyboard", HeldHint.WHEN_PLACED)
		else:
			hint.add_row(ROW_UNBIND, HeldHint.PLATFORM_DESKTOP, HINT_GLYPHS,
				"hold F3 — unbind keyboard" if kb.is_live() else "or F3 — unbind keyboard", HeldHint.WHEN_PLACED)
		return hint
	if target is RetroMouse:
		if PhysicalMouse.bound_to(target):
			hint.add_row(ROW_UNBIND, HeldHint.PLATFORM_DESKTOP, HINT_GLYPHS, "or F3 — unbind mouse")
		else:
			hint.add_row(ROW_BIND, HeldHint.PLATFORM_DESKTOP, HINT_GLYPHS, "or F3 — bind mouse")
		return hint
	var sys := target as RetroSystem
	if sys == null:
		return hint
	var pk := of(sys)
	var what := "keyboard and mouse" if PhysicalMouse.offered_for(sys) else "keyboard"
	if pk == null:
		hint.add_row(ROW_BIND, HeldHint.PLATFORM_DESKTOP, HINT_GLYPHS, "or F3 — bind %s" % what)
	else:
		var f3 := InputEventKey.new()
		f3.keycode = KEY_F3
		f3.pressed = true
		hint.add_row(ROW_UNBIND, HeldHint.PLATFORM_DESKTOP, HINT_GLYPHS,
			"hold F3 — unbind %s (a tap is its F3)" % what if pk.owns_key(f3) else "or F3 — unbind %s" % what)
	return hint


## Release every key still down through this binding.
func release_all(why: String) -> void:
	_toggle_held.clear()
	for code: int in _tap_ups.keys():
		if _send.is_valid():
			_send.call(code, false, 0)
	_tap_ups.clear()
	if _down.is_empty():
		return
	print("[Keyboard] %s: releasing %d key(s), %s" % [label, _down.size(), why])
	var codes := _down.keys()
	_down.clear()
	for code: int in codes:
		if _send.is_valid():
			_send.call(code, false, 0)


func held_keys() -> Array:
	return _down.keys()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		release_all("the window lost focus")


func _exit_tree() -> void:
	# Despawn, scene change, or a reparent (a console into a stand): the keys go up; a reparent
	# finds the binding live again on its next frame. The walking block goes with them.
	_set_live(false)
	_block_walking(false)
	release_all("left the tree")


## Keeps the desktop move channel (walking, crouch) blocked after Ctrl+F12 until Ctrl and F12 are both up.
## Unbinding lifts the binding's own block at once, and crouch reads Ctrl's held state every physics frame:
## without this the player crouched for as long as Ctrl stayed down.
class _KeysUpHold extends Node:
	const OWNER := &"physical_keyboard_unbind"
	var _loco: LocomotionManager = null

	static func start(tree: SceneTree) -> void:
		if tree == null or tree.root.has_node(NodePath(String(OWNER))):
			return
		var loco := tree.root.find_child("LocomotionManager", true, false) as LocomotionManager
		if loco == null:
			return
		var hold := _KeysUpHold.new()
		hold.name = String(OWNER)
		hold._loco = loco
		loco.set_block(OWNER, LocomotionManager.CHANNEL_DESKTOP_MOVE, true)
		tree.root.add_child(hold)

	func _process(_delta: float) -> void:
		if Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_F12):
			return
		if is_instance_valid(_loco):
			_loco.set_block(OWNER, LocomotionManager.CHANNEL_DESKTOP_MOVE, false)
		queue_free()
