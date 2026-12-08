## PhysicalKeyboard — the player's real keyboard bound to ONE thing in the room that has keys.
##
## The keyboard's answer to a controller's "Physical controller" row (RetroController.set_physical_pad):
## a computer's or a keyed console's menu (Controllers tab, "Physical Keyboard") or a RetroKeyboard's
## own menu binds the real keyboard to it, and from then on every key the machine knows types on it
## and moves its key, with nothing held and no capture toggled. Saved with the room, on the thing it is
## bound to. One keyboard, one target: binding another lets go of the first.
##
## **For a headset (the Quest's paired Bluetooth/USB keyboard), never a desktop.** Off a headset the
## real keyboard IS the player (WASD), and it reaches a game the way it always has: hold the
## RetroKeyboard and press F3 / Scroll Lock (ScrollLockCapture). So the menus offer this row only in
## XR, and a binding restored off a headset is kept but never live. Godot on Android delivers a paired
## keyboard as ordinary InputEventKeys through the same input path (GodotInputHandler), which nothing
## in the Quest build consumes before `_unhandled_key_input` but a focused text field (TypingGuard).
##
## It is a child node of the target, named NODE_NAME, so it lives and dies with it (scene change,
## despawn) and the binding is found by asking the target.
##
## ── Live, and what the player keeps ──────────────────────────────────────────
## Bound is not always live. Keys go to the target only in XR, while it can take them (a machine
## powered on, a RetroKeyboard plugged in), the player is not typing into a text field (TypingGuard),
## no held device has taken the keys with F3 / Scroll Lock (ScrollLockCapture, the explicit act wins),
## and the player has not handed them back (`paused`). While live, the keys the target has are
## consumed (in VR no key moves the player); every other key still reaches the game.
##
## Out: **Scroll Lock, or Ctrl+F12**, hands the keys back (and takes them again), keeping the binding.
## Not F3 (a home computer has its own: the C64's F3/F4) and not Escape (the C64's RUN/STOP). The
## menu's "None" unbinds.
##
## ── Only state changes, and every key let go ─────────────────────────────────
## Auto-repeat (`is_echo`) never reaches the target, nor a second press of a key already down, nor a
## release of a key it never pressed. Every key down is released when the binding goes, the keyboard
## stops being live (power off, unplug, paused, a capture taken), the window loses focus, and the
## target leaves the tree: a core that never sees a key-up holds the key forever.
class_name PhysicalKeyboard
extends Node

const NODE_NAME := "PhysicalKeyboard"
## A suite's stand-in for "a headset is on" (null: ask the viewport).
static var xr_override: Variant = null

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
## True while the player has handed the keys back (Scroll Lock / Ctrl+F12). Not saved: a restored
## binding starts with the keys on the machine, and only while it is powered on.
var paused := false
## RETROK codes down through this binding.
var _down: Dictionary = {}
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
	pk.paused = false
	_bound = weakref(pk)
	print("[Keyboard] the physical keyboard is bound to %s" % what)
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
	print("[Keyboard] the physical keyboard is no longer bound to %s" % pk.label)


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


## Whether a machine's menu offers "Physical Keyboard": in XR, a home computer (SystemInfo `computer`)
## or a model with keys of its own (RetroSystemModel.builtin_keyboard).
static func offered_for(sys: RetroSystem) -> bool:
	if sys == null or not in_xr(sys):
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
	return is_inside_tree() and in_xr(self) and not paused and not ScrollLockCapture.is_suspended() \
		and not ScrollLockCapture.any_active() and _target_ready()


func _target_ready() -> bool:
	return _can_take.is_valid() and bool(_can_take.call())


func _process(_delta: float) -> void:
	var want := _want_live()
	if want != _live:
		_set_live(want)


func _set_live(on: bool) -> void:
	if on == _live:
		return
	_live = on
	if not on:
		release_all("no longer live")
	print("[Keyboard] keys %s %s (xr=%s, paused=%s, typing=%s, capture=%s, ready=%s)" % [
		"go to" if on else "do not go to", label, str(in_xr(self)), str(paused),
		str(ScrollLockCapture.is_suspended()), str(ScrollLockCapture.any_active()), str(_target_ready())])


## Scroll Lock, or Ctrl+F12: hands the keys back to the player, or takes them again.
static func is_toggle(event: InputEventKey) -> bool:
	return event.keycode == KEY_SCROLLLOCK or (event.keycode == KEY_F12 and event.ctrl_pressed)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and handle_key(key):
		get_viewport().set_input_as_handled()


## One real key event. Returns true when it was the target's (the caller marks it handled). Public
## for the suites, which hand events in.
func handle_key(key: InputEventKey) -> bool:
	if is_toggle(key):
		# Only while the target could take keys: a machine switched off leaves the key to a held
		# device's capture or to nothing.
		if not _target_ready():
			return false
		if key.is_pressed() and not key.is_echo():
			paused = not paused
			print("[Keyboard] %s: keys %s" % [label, "handed back to the player" if paused else "taken again"])
			_set_live(_want_live())
		return true
	var want := _want_live()
	if want != _live:
		_set_live(want)
	if not _live or not _translate.is_valid():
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


## Release every key still down through this binding.
func release_all(why: String) -> void:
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
	# finds the binding live again on its next frame.
	_set_live(false)
	release_all("left the tree")
