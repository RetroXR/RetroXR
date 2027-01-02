## PhysicalMouse — the player's real mouse bound to ONE thing in the room that reads a mouse.
##
## PhysicalKeyboard's arrangement, for the mouse: a computer's menu (Controllers tab, "Physical Mouse",
## which names the CONTROL PORT the mouse is to be in) or a held mouse's own menu ("Physical mouse")
## binds the real mouse to it, and from then on its moves and buttons go to that machine's core with
## nothing held and nothing slid across a table. Saved with the room, on the thing it is bound to. One
## mouse, one target: binding another lets go of the first.
##
## **Bound to a computer** the mouse is in a socket (from 0) as a seated mouse would be: its moves go
## through RetroSystem._core_mouse to the libretro port a mouse in that socket reports on
## (SystemPorts.libretro_port_for: port 0 for VICE, DOS and ScummVM, the Amiga's own per port), and the
## machine pins what its core needs to read one there exactly as for a seated 1351 or Amiga mouse
## (RetroSystem.c1351_port / amiga_mouse_port ask socket_on when no mouse is seated). On a VICE machine
## that makes the port a mouse's: a joystick in it is not read meanwhile.
##
## **Bound to a RetroMouse** (any: the generic one, the SNES, 1351 and Amiga mice) its moves are that
## mouse's (RetroMouse.feed_physical): they go out of the port the mouse is plugged into, on its own
## report path, and its buttons sink its keys. The counts go 1:1, as MouseReceiver's do: the mouse's
## Sensitivity scales metres of hand travel, not a real mouse.
##
## It is a child node of the target, named NODE_NAME, so it lives and dies with it.
##
## ── Live ───────────────────────────────────────────────────────────────────────
## Bound is not always live. Moves go to the target only while it can take them (a machine powered on,
## a mouse plugged in), the player is not typing into a text field (ScrollLockCapture.is_suspended),
## and ON A DESKTOP while the cursor is captured and no menu is up (menu_up): on a desktop the real
## mouse is also the player's look and hand, so while live its moves and clicks are the machine's and
## the player does not turn (the events are marked handled, which MovementDesktopTurn and DesktopPickup
## never then see). Esc frees the cursor (xr-tools' mouse capture) and so the mouse; a menu opened
## (Tab) frees it while it is up. In a headset the real mouse moves nothing else and is always the
## target's.
##
## Out: **Ctrl+F12 unbinds** (UNBIND_HINT), the keyboard's chord: one press gives both back.
##
## On a desktop, F3 / Scroll Lock pointed at a computer binds the keyboard AND this, in default_socket,
## and again unbinds both (PhysicalKeyboard.desktop_toggle).
##
## ── Only state changes, and every button let go ─────────────────────────────
## Every button down is released when the binding goes, stops being live, the window loses focus, or
## the target leaves the tree: a core that never sees a button come up holds it forever.
class_name PhysicalMouse
extends Node

const NODE_NAME := "PhysicalMouse"
## What the menus show under the row.
const UNBIND_HINT := "Ctrl+F12 unbinds it and gives your mouse back (on a desktop, Esc frees it too)."
## Nodes whose being shown means the desktop mouse is pointing at a menu (FloatingObjectPanel3D, the
## spawn menu's quad).
const MENU_GROUP := &"pointer_menu"
## Menus showing a binding row join this and are told (`on_input_binding_changed`) whenever a real
## keyboard or mouse is bound or unbound anywhere: one bound with F3 while its menu was open showed
## "None" until it was opened again.
const WATCH_GROUP := &"input_binding_watch"
## On a machine: the socket the mouse was last bound into there, which F3 binds it into again.
const SOCKET_META := &"physical_mouse_socket"
## A suite's stand-in for "a headset is on" (null: ask the viewport).
static var xr_override: Variant = null
## A suite's stand-in for "the desktop cursor is captured" (null: ask Input).
static var captured_override: Variant = null
## Nerd Font: nf-md-mouse, the keyboard glyph's (0xF11C) sibling for "your real mouse is this thing's".
const GLYPH := 0xF037D
const GLYPH_SIZE := 0.035
const GLYPH_NODE := "PhysicalMouseGlyph"
const GLYPH_DIM := 0.4

## libretro's RETRO_DEVICE_ID_MOUSE_* as bits (SetMouseState tests buttons & (1 << id)), RetroMouse's.
const MOUSE_BTN_LEFT   := RetroMouse.MOUSE_BTN_LEFT
const MOUSE_BTN_RIGHT  := RetroMouse.MOUSE_BTN_RIGHT
const MOUSE_BTN_MIDDLE := RetroMouse.MOUSE_BTN_MIDDLE
## A wheel bit is one NOTCH to libretro-godot (InputHandler::SetMouseButtons), not a held button.
const MOUSE_WHEEL_UP   := 1 << 4
const MOUSE_WHEEL_DOWN := 1 << 5
const WHEEL_BITS := MOUSE_WHEEL_UP | MOUSE_WHEEL_DOWN

## The one PhysicalMouse bound now (a WeakRef), or null.
static var _bound: WeakRef = null

## (dx: int, dy: int, buttons: int) -> void: one frame's moves and the buttons held, to the target.
var _send: Callable = Callable()
## () -> bool: may the target take a mouse now (powered on, plugged in).
var _can_take: Callable = Callable()
## The socket it is in, bound to a computer (from 0); -1 bound to a RetroMouse.
var socket := -1
## What it is bound to, for the log.
var label := ""
var _live := false
## Motion since the last report, in mouse counts, and the fraction carried.
var _accum := Vector2.ZERO
var _carry := Vector2.ZERO
var _buttons := 0
var _sent_buttons := 0
## Wheel notches waiting, one sent a frame: negative up, positive down.
var _wheel := 0


# ── Binding ───────────────────────────────────────────────────────────────────

## Bind the real mouse to `target`. One mouse, one target: whatever had it lets go first.
static func bind(target: Node, send: Callable, can_take: Callable, what: String,
		in_socket := -1) -> PhysicalMouse:
	var prev := current()
	if prev != null and (prev.get_parent() != target or prev.socket != in_socket):
		unbind(prev.get_parent())
	var pm := of(target)
	if pm == null:
		pm = PhysicalMouse.new()
		pm.name = NODE_NAME
		target.add_child(pm)
	pm._send = send
	pm._can_take = can_take
	pm.label = what
	pm.socket = in_socket
	_bound = weakref(pm)
	pm._show_glyph()
	print("[Mouse] the physical mouse is bound to %s" % what)
	announce(target)
	return pm


## Bind it to a machine, the mouse in socket `in_socket` (from 0): its moves go through
## RetroSystem._core_mouse, and the machine re-pins its core's mouse options (a running VICE or PUAE
## is told at once).
static func bind_system(sys: RetroSystem, in_socket: int) -> PhysicalMouse:
	in_socket = maxi(in_socket, 0)
	var what := "%s, port %d" % [sys.systemid if sys.system_label.is_empty() else sys.system_label,
		in_socket + 1]
	var pm := bind(sys, func(dx: int, dy: int, buttons: int) -> void:
			if is_instance_valid(sys):
				sys._core_mouse(in_socket, dx, dy, buttons),
		func() -> bool: return is_instance_valid(sys) and sys.is_powered_on,
		what, in_socket)
	sys.set_meta(SOCKET_META, in_socket)
	_tell_machine(sys)
	return pm


## The socket F3 binds the mouse into on `sys`: the one it is in, else the one it was last bound into
## there (its menu's choice), else port 1 (the Amiga's mouse port, the 1351's usual one; DOS and ScummVM
## read a mouse on libretro port 0 whichever socket it is in).
static func default_socket(sys: RetroSystem) -> int:
	if socket_on(sys) >= 0:
		return socket_on(sys)
	if sys != null and sys.has_meta(SOCKET_META):
		return clampi(int(sys.get_meta(SOCKET_META)), 0, sockets_for(sys) - 1)
	return 0


## Let go of `target`'s binding, releasing every button still down through it.
static func unbind(target: Node) -> void:
	var pm := of(target)
	if pm == null:
		return
	pm._set_live(false)
	if current() == pm:
		_bound = null
	target.remove_child(pm)
	pm.queue_free()
	# Under the target, or under a held mouse's visual (glyph_host).
	var glyph := pm.glyph()
	if glyph != null:
		glyph.get_parent().remove_child(glyph)
		glyph.queue_free()
	print("[Mouse] the physical mouse is no longer bound to %s" % pm.label)
	if target is RetroSystem:
		_tell_machine(target as RetroSystem)
	announce(target)


## Tell open menus a binding changed (WATCH_GROUP), deferred: a bind or unbind can run in the middle of a
## menu's own signal, and the menu rebuilds its rows.
static func announce(from: Node) -> void:
	if from != null and from.is_inside_tree():
		from.get_tree().call_group_flags(SceneTree.GROUP_CALL_DEFERRED, WATCH_GROUP, "on_input_binding_changed")


## A machine's core options follow which socket a mouse is in (VICE's joyport, PUAE's second-port
## mouse): re-pinned on a running core, deferred as a seated mouse's are.
static func _tell_machine(sys: RetroSystem) -> void:
	if not is_instance_valid(sys):
		return
	sys.call_deferred("refresh_vice_mouse_option")
	sys.call_deferred("refresh_amiga_mouse_option")
	sys.call_deferred("refresh_loopy_mouse_option")


static func of(target: Object) -> PhysicalMouse:
	if not (target is Node) or not is_instance_valid(target):
		return null
	var pm := (target as Node).get_node_or_null(NODE_NAME) as PhysicalMouse
	return pm if pm != null and not pm.is_queued_for_deletion() else null


static func bound_to(target: Object) -> bool:
	return of(target) != null


## The socket the real mouse is in on `sys` (from 0), or -1 when it is not bound to it.
static func socket_on(sys: Object) -> int:
	var pm := of(sys)
	return pm.socket if pm != null else -1


## The binding in force, or null.
static func current() -> PhysicalMouse:
	if _bound == null:
		return null
	var pm := _bound.get_ref() as PhysicalMouse
	if pm == null or pm.is_queued_for_deletion():
		_bound = null
		return null
	return pm


static func in_xr(from: Node) -> bool:
	if xr_override != null:
		return bool(xr_override)
	return from != null and from.is_inside_tree() and from.get_viewport().use_xr


## Whether a machine's menu offers "Physical Mouse": a home computer (SystemInfo `computer`), in a
## headset or on a desktop. A console's mouse is bound through the mouse object instead.
static func offered_for(sys: RetroSystem) -> bool:
	if sys == null:
		return false
	var info := SystemInfo.for_system(sys.systemid)
	return info != null and info.computer


## The sockets a machine's menu offers, from 0: one per controller port, at least one.
static func sockets_for(sys: RetroSystem) -> int:
	if sys == null:
		return 0
	return maxi(sys.get_port_zones().size(), 1)


## Whether a menu the desktop pointer works is up (a FloatingObjectPanel3D, the spawn menu).
static func menu_up(tree: SceneTree) -> bool:
	if tree == null:
		return false
	for n: Node in tree.get_nodes_in_group(MENU_GROUP):
		if n is Node3D and (n as Node3D).is_visible_in_tree():
			return true
	return false


# ── Live ──────────────────────────────────────────────────────────────────────

func is_live() -> bool:
	return _live


func _want_live() -> bool:
	if not is_inside_tree() or ScrollLockCapture.is_suspended() or not _target_ready():
		return false
	if in_xr(self):
		return true
	var captured: bool = bool(captured_override) if captured_override != null \
		else Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	return captured and not menu_up(get_tree())


func _target_ready() -> bool:
	return _can_take.is_valid() and bool(_can_take.call())


func _set_live(on: bool) -> void:
	if on == _live:
		return
	_live = on
	if not on:
		release_all("no longer live")
	_accum = Vector2.ZERO
	_carry = Vector2.ZERO
	print("[Mouse] moves %s %s (xr=%s, typing=%s, ready=%s, menu=%s)" % [
		"go to" if on else "do not go to", label, str(in_xr(self)),
		str(ScrollLockCapture.is_suspended()), str(_target_ready()),
		str(menu_up(get_tree()) if is_inside_tree() else false)])


func _process(_delta: float) -> void:
	var want := _want_live()
	if want != _live:
		_set_live(want)
	_update_glyph()
	if _live:
		flush()


## Send what has gathered since the last frame: the whole counts, the fraction carried, and one wheel
## notch if any wait. Nothing at all when nothing moved, no button changed and the wheel is still (a
## delta is a per-frame quantity; buttons are state; a wheel bit is a notch each time it is sent).
func flush() -> void:
	var move := _accum + _carry
	_accum = Vector2.ZERO
	var dx := int(move.x)
	var dy := int(move.y)
	_carry = move - Vector2(dx, dy)
	var notch := 0
	if _wheel < 0:
		notch = MOUSE_WHEEL_UP
		_wheel += 1
	elif _wheel > 0:
		notch = MOUSE_WHEEL_DOWN
		_wheel -= 1
	if (dx != 0 or dy != 0 or notch != 0 or _buttons != _sent_buttons) and _send.is_valid():
		_send.call(dx, dy, _buttons | notch)
		_sent_buttons = _buttons


# ── Input ─────────────────────────────────────────────────────────────────────

## _input, not _unhandled_input, as MouseReceiver: a panel under the pointer must not stop the game's
## mouse in a headset, and on a desktop this has to come BEFORE the look and the hand to keep the
## mouse from them.
func _input(event: InputEvent) -> void:
	var viewport := get_viewport()
	if handle_event(event) and viewport != null:
		viewport.set_input_as_handled()


## One real input event. Returns true when it was the target's (the caller marks it handled, on a
## desktop only: in a headset the mouse drives nothing else). Public for the suites.
func handle_event(event: InputEvent) -> bool:
	var key := event as InputEventKey
	if key != null:
		# Not consumed: PhysicalKeyboard unbinds on the same chord.
		if PhysicalKeyboard.is_unbind(key) and key.is_pressed() and not key.is_echo():
			print("[Mouse] %s: Ctrl+F12 -- unbinding" % label)
			unbind(get_parent())
		return false
	if not (event is InputEventMouse):
		return false
	var want := _want_live()
	if want != _live:
		_set_live(want)
	if not _live:
		return false
	var motion := event as InputEventMouseMotion
	if motion != null:
		_accum += motion.relative
		return not in_xr(self)
	var press := event as InputEventMouseButton
	if press != null:
		var bit := 0
		match press.button_index:
			MOUSE_BUTTON_LEFT:
				bit = MOUSE_BTN_LEFT
			MOUSE_BUTTON_RIGHT:
				bit = MOUSE_BTN_RIGHT
			MOUSE_BUTTON_MIDDLE:
				bit = MOUSE_BTN_MIDDLE
			MOUSE_BUTTON_WHEEL_UP:
				if press.pressed:
					_wheel -= 1
			MOUSE_BUTTON_WHEEL_DOWN:
				if press.pressed:
					_wheel += 1
		if bit != 0:
			_buttons = (_buttons | bit) if press.pressed else (_buttons & ~bit)
		# The wheel too, on a desktop: it would pull the hand in and out.
		return not in_xr(self)
	return false


## Every button up, now.
func release_all(why: String) -> void:
	_buttons = 0
	_wheel = 0
	if _sent_buttons == 0:
		return
	print("[Mouse] %s: releasing the buttons, %s" % [label, why])
	_sent_buttons = 0
	if _send.is_valid():
		_send.call(0, 0, 0)


func held_buttons() -> int:
	return _buttons


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		release_all("the window lost focus")


func _exit_tree() -> void:
	_set_live(false)
	release_all("left the tree")


# ── The glyph ─────────────────────────────────────────────────────────────────

var _glyph: Label3D = null
var _glyph_frames := 0


func _show_glyph() -> void:
	var host := get_parent() as Node3D
	if host == null:
		return
	_glyph = ScrollLockCapture.make_glyph(glyph_host(host), GLYPH, GLYPH_SIZE, GLYPH_NODE)
	_glyph_frames = 0
	_update_glyph()


## Where the glyph hangs: on a machine, the machine; on a held mouse, its VISUAL, which is what is drawn
## on the table (it is top_level on the surface while the body follows the hand), so the glyph stays
## with the mouse you see. The visual rests at the body's origin, so it is placed off the body's shapes.
static func glyph_host(target: Node3D) -> Node3D:
	if target is RetroMouse and (target as RetroMouse).glyph_anchor() != null:
		return (target as RetroMouse).glyph_anchor()
	return target


## Shown while bound, dimmed while the moves do not reach the target. A machine's stands on the table in
## front of it (the keyboard's place, beside the keyboard's glyph when that is bound too); a held mouse's
## behind it, past its palm end (+Z, the edge toward the player, as a held keyboard's past its near edge).
func _update_glyph() -> void:
	if not is_instance_valid(_glyph):
		return
	_glyph.visible = true
	_glyph.modulate.a = 1.0 if _live else GLYPH_DIM
	if _glyph_frames % 30 == 0:
		var host := get_parent() as Node3D
		if host is RetroMouse:
			ScrollLockCapture.place_glyph(_glyph, host, ScrollLockCapture.PLACE_FRONT, GLYPH_SIZE)
		else:
			ScrollLockCapture.place_glyph(_glyph, host, ScrollLockCapture.PLACE_FRONT_FOOT, GLYPH_SIZE)
			if host != null and host.get_node_or_null(PhysicalKeyboard.GLYPH_NODE) != null:
				_glyph.global_position += host.global_transform.basis.x.normalized() * GLYPH_SIZE * 1.6
	_glyph_frames += 1


func glyph() -> Label3D:
	return _glyph if is_instance_valid(_glyph) else null
