## KeyboardVirtualKeys — what a virtual keyboard's key events mean to a machine (docs/dev/pc.md, Phase 2).
##
## A keyboard that is not a keyboard (the Quest's system keyboard, an IME, a remote desktop's text box) sends
## each character as an InputEventKey with a `unicode` and NO keycode, so `GodotKeyToRetroKey` has nothing to
## map and the key vanished. This turns one such event into the events a real keyboard would have sent for it:
## the key itself, and a Shift around it when the character is a capital or a shifted symbol on a US layout.
## A real event (a keycode, or a physical keycode) is returned as it is.
##
## Pure functions over events: no node, nothing in the tree.
class_name KeyboardVirtualKeys
extends RefCounted

## US layout: the character a shifted key makes -> the key it is on (RETRO_KEYBOARD.SHIFT_MAP's inverse).
const SHIFTED := {
	33: 49, 64: 50, 35: 51, 36: 52, 37: 53, 94: 54, 38: 55, 42: 56, 40: 57, 41: 48,
	95: 45, 43: 61, 123: 91, 125: 93, 124: 92, 58: 59, 34: 39, 60: 44, 62: 46, 63: 47, 126: 96,
}

## Control characters a virtual keyboard sends for the keys that make no character.
const CONTROL := {8: KEY_BACKSPACE, 9: KEY_TAB, 10: KEY_ENTER, 13: KEY_ENTER, 27: KEY_ESCAPE, 127: KEY_DELETE}


## True for an event that carries a character and no key.
static func is_virtual(ev: InputEventKey) -> bool:
	return ev.keycode == KEY_NONE and ev.physical_keycode == KEY_NONE and ev.unicode != 0


## The key events a real keyboard would have sent. `ev` itself when it already names a key; [] for a character
## this layout has no key for (it is not typed, and the caller says so).
static func expand(ev: InputEventKey) -> Array[InputEventKey]:
	var out: Array[InputEventKey] = []
	if not is_virtual(ev):
		out.append(ev)
		return out
	var c := int(ev.unicode)
	var key := KEY_NONE
	var shift := false
	if CONTROL.has(c):
		key = CONTROL[c]
	elif c >= 97 and c <= 122:
		key = c - 32                      # Godot's letter keycodes are the capitals'
	elif c >= 65 and c <= 90:
		key = c
		shift = true
	elif SHIFTED.has(c):
		key = SHIFTED[c]
		shift = true
	elif c >= 32 and c <= 126:
		key = c
	if key == KEY_NONE:
		return out
	var main := InputEventKey.new()
	main.keycode = key as Key
	main.physical_keycode = key as Key
	main.unicode = c if not CONTROL.has(c) else 0
	main.pressed = ev.pressed
	if shift:
		var s := _shift(ev.pressed)
		if ev.pressed:
			out.append(s)
			out.append(main)
		else:
			out.append(main)
			out.append(s)
	else:
		out.append(main)
	return out


static func _shift(pressed: bool) -> InputEventKey:
	var s := InputEventKey.new()
	s.keycode = KEY_SHIFT
	s.physical_keycode = KEY_SHIFT
	s.location = KEY_LOCATION_LEFT
	s.pressed = pressed
	return s
