## DesktopKeyboardBind (autoload) -- on a desktop, F3 / Scroll Lock with the crosshair on a computer binds
## the real keyboard to it, and again unbinds it (PhysicalKeyboard.desktop_toggle); while the crosshair is
## on one, its HeldHint offers the verb.
##
## An autoload hears an unhandled key after the scene's nodes: a held device that captures with the same
## keys, and a bound machine's own PhysicalKeyboard, have had it first. Nothing here in a headset.
extends Node

## The machine the crosshair was last on, and whether this showed its hint.
var _hovered: WeakRef = null
var _showed := false


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not ScrollLockCapture.TOGGLE_KEYS.has(key.keycode):
		return
	var viewport := get_viewport()
	if PhysicalKeyboard.in_xr(self):
		return
	if PhysicalKeyboard.desktop_toggle(key, PhysicalKeyboard.pointed_computer(viewport)):
		viewport.set_input_as_handled()


func _process(_delta: float) -> void:
	var now: RetroSystem = null
	if not PhysicalKeyboard.in_xr(self) and not ScrollLockCapture.is_suspended() \
			and not ScrollLockCapture.any_eligible():
		now = PhysicalKeyboard.pointed_computer(get_viewport())
	var was := _hovered.get_ref() as RetroSystem if _hovered != null else null
	if now == was:
		return
	if was != null and _showed:
		var old := was.get_node_or_null("HeldHint") as HeldHint
		if old != null:
			old.hide_now()
	_hovered = weakref(now) if now != null else null
	_showed = false
	# A machine in the hand shows its own held hint (the row is on it now, WHEN_ANY).
	if now == null or now.is_picked_up():
		if now != null:
			PhysicalKeyboard.refresh_hint(now)
		return
	var hint := PhysicalKeyboard.refresh_hint(now)
	if hint != null:
		hint.show_unheld()
		_showed = true
