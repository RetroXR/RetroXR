## KeyboardExitGesture — how a player lets go of a machine that has their keyboard and mouse.
##
## While a machine owns the real keyboard (KeyboardCapture) every key is the machine's, F3 included (a DOS shell recalls its last command with it),
## so a TAP of the toggle keys a controller or a handheld uses (ScrollLockCapture: F3 / Scroll Lock) cannot be the way out: the machine wants
## them. The same keys HELD are. Two ways out, both on by default
## and both switchable (Options > Desktop):
##
##   * HOLD F3 or SCROLL LOCK (the keys that toggle a controller's capture) for HOLD_SECONDS, with the ring round the crosshair the long grab draws. A QUICK
##     tap of either is that key for the machine: it is held back until the key comes up (or the hold
##     completes), and then sent as a press that lasts TAP_SECONDS, so the core sees it.
##   * A CHORD, the way a virtual machine lets go: Ctrl+Alt (or Right Ctrl on its own, the
##     VirtualBox host key) PRESSED AND LET GO WITH NOTHING TYPED BETWEEN. A third key while they
##     are down (Ctrl+Alt+Del, Ctrl+Alt+F1...) is the machine's, which is why the chord acts on the way
##     UP, not the way down.
##
## Pure state: no node, no input, no clock. KeyboardCaptureHub feeds it events and the frame's delta,
## and pcsys's sibling suite (keyboard_capture_tests) drives it directly.
class_name KeyboardExitGesture
extends RefCounted

## What the caller does with the key it just gave: send it on, keep it from the machine, let go of the
## machine, or send a quick Scroll Lock (a press and a short release) that was held back.
enum Out { FORWARD, SWALLOW, EXIT, TAP }

## Which chord lets go (AppPrefs.pc_exit_chord).
enum Chord { CTRL_ALT, RIGHT_CTRL, NONE }

const HOLD_SECONDS := 1.0
## How long a held-back Scroll Lock tap is down for the core (a few frames: a core polls once a frame).
const TAP_SECONDS := 0.06

const CHORD_NAMES := {"ctrl_alt": Chord.CTRL_ALT, "right_ctrl": Chord.RIGHT_CTRL, "none": Chord.NONE}

var hold_enabled := true
var chord: int = Chord.CTRL_ALT

var _f3 := false
var _f3_code := 0
var _f3_t := 0.0
var _f3_done := false

var _ctrl := false
var _alt := false
var _right_ctrl := false
## Keys other than Ctrl/Alt that are down right now, and whether one was pressed while a chord key was.
var _others := 0
var _dirty := false
var _live := false


static func chord_from_name(chord_name: String) -> int:
	return int(CHORD_NAMES.get(chord_name, Chord.CTRL_ALT))


## One key transition (never an auto-repeat). `right` is the key's right-hand location.
func key(keycode: int, pressed: bool, right := false) -> int:
	if (keycode == KEY_SCROLLLOCK or keycode == KEY_F3) and hold_enabled:
		# The two keys a controller's capture toggles on (ScrollLockCapture). One at a time: a second is the machine's.
		if _f3 and keycode != _f3_code:
			return Out.FORWARD
		_f3_code = keycode
		return _f3_key(pressed)
	if keycode == KEY_CTRL or keycode == KEY_ALT:
		return _modifier(keycode, pressed, right)
	_other(pressed)
	return Out.FORWARD


## Something else was pressed that is not a key (a mouse button, a wheel notch): a chord in the
## making is the machine's now.
func other_input() -> void:
	if _ctrl or _alt:
		_dirty = true
		_live = false


## Step the Scroll Lock hold by `delta` seconds; EXIT the frame it completes, FORWARD otherwise.
func update(delta: float) -> int:
	if _f3 and not _f3_done:
		_f3_t += delta
		if _f3_t >= HOLD_SECONDS:
			_f3_done = true
			return Out.EXIT
	return Out.FORWARD


## How far round the ring is, 0 (hidden) to 1.
func progress() -> float:
	return clampf(_f3_t / HOLD_SECONDS, 0.0, 1.0) if _f3 else 0.0


## Forget everything: the capture ended, so a key still "down" is the caller's to let go of.
func reset() -> void:
	_f3 = false
	_f3_t = 0.0
	_f3_done = false
	_ctrl = false
	_alt = false
	_right_ctrl = false
	_others = 0
	_dirty = false
	_live = false


func _f3_key(pressed: bool) -> int:
	if pressed:
		_f3 = true
		_f3_t = 0.0
		_f3_done = false
		return Out.SWALLOW
	if not _f3:
		return Out.SWALLOW
	var finished := _f3_done
	_f3 = false
	_f3_t = 0.0
	_f3_done = false
	return Out.SWALLOW if finished else Out.TAP


func _modifier(keycode: int, pressed: bool, right: bool) -> int:
	if pressed:
		if keycode == KEY_CTRL:
			_ctrl = true
			_right_ctrl = right
		else:
			_alt = true
		if _others > 0:
			_dirty = true
		# Recomputed on every press: Right Ctrl, then Alt, is Ctrl+Alt+something's start, not the host key.
		_live = not _dirty and _chord_down()
		return Out.FORWARD
	var was_live := _live
	var was_right := _right_ctrl
	if keycode == KEY_CTRL:
		_ctrl = false
		_right_ctrl = false
	else:
		_alt = false
	if not _ctrl and not _alt:
		_dirty = false
	if was_live and (keycode == KEY_CTRL or keycode == KEY_ALT):
		_live = false
		# Right Ctrl's chord is that key alone; Ctrl+Alt's is either of the pair.
		if chord == Chord.CTRL_ALT or (chord == Chord.RIGHT_CTRL and keycode == KEY_CTRL and was_right):
			return Out.EXIT
	return Out.FORWARD


func _chord_down() -> bool:
	match chord:
		Chord.CTRL_ALT:
			return _ctrl and _alt
		Chord.RIGHT_CTRL:
			return _ctrl and _right_ctrl and not _alt
	return false


func _other(pressed: bool) -> void:
	if pressed:
		_others += 1
		if _ctrl or _alt:
			_dirty = true
			_live = false
	else:
		_others = maxi(_others - 1, 0)
