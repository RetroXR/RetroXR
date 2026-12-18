## FrameController — what is particular to Valve's Steam Frame controllers.
##
## The pair is a gamepad cut in two: the left hand has a D-pad and View, the right
## A/B/X/Y and Menu, and each has a shoulder button over its trigger. A held pad
## or handheld therefore reads ControllerBindings' own "frame_buttons" layer for
## one (see Buttons), where every other controller reads "buttons". Everywhere
## else in the room a Frame answers as a Touch controller does: the action map
## gives its lowest face button ax_button and its three upper ones by_button, as
## SteamVR itself maps a Touch game onto a Frame.
##
## See docs/dev/steam-frame.md.
class_name FrameController
extends RefCounted

const PROFILE := "/interaction_profiles/valve/frame_controller_valve"

## The View button's source. While the left hand holds something View is two
## buttons: a tap is the game's (Select by default), a hold is the spawn menu's.
const VIEW_SOURCE := "left_menu_button"
const VIEW_ACTION := "menu_button"

## How long View is held before it is the spawn menu rather than a tap.
const HOLD_MS := 500
## How long a tap is sent for. A tap is only known once it is over, and a core
## polls per emulated frame: 100 ms is six of them.
const TAP_MS := 100


## Where the analog sources press, as on every other controller; the rest at 0.5.
const THRESHOLDS: Dictionary = {"grip": 0.3, "trigger": 0.3}


## True when the hand behind `ctrl` is holding a Frame controller. Asked per
## frame: the runtime names the profile late, and a hand can change hardware.
static func is_frame(ctrl: XRController3D) -> bool:
	return is_instance_valid(ctrl) and _tracker_is_frame(ctrl.tracker)


## True when either hand has one, for the pages that draw the player's controllers.
static func connected() -> bool:
	return _tracker_is_frame(&"left_hand") or _tracker_is_frame(&"right_hand")


static func _tracker_is_frame(tracker: StringName) -> bool:
	var t := XRServer.get_tracker(tracker) as XRControllerTracker
	return t != null and t.profile == PROFILE


## Turns View's press into a tap, sent once it is over, or nothing when it was a
## hold. Takes the time as an argument so a suite can run it without waiting.
class Tap:
	extends RefCounted

	var _since := -1
	var _until := -1

	func pressed(down: bool, now_ms: int) -> bool:
		if down:
			if _since < 0:
				_since = now_ms
			return false
		if _since >= 0:
			if now_ms - _since < FrameController.HOLD_MS:
				_until = now_ms + FrameController.TAP_MS
			_since = -1
		return now_ms < _until

	func clear() -> void:
		_since = -1
		_until = -1


## The RetroPad bits one Frame controller sends, shared by a held pad
## (RetroController) and a handheld (HandheldInput).
class Buttons:
	extends RefCounted

	## [vr_input, threshold, bit, is_view] per hand, so a frame parses no names.
	var _left: Array = []
	var _right: Array = []
	var _tap := Tap.new()

	func _init() -> void:
		set_map(ControllerBindings.DEFAULT_FRAME_BUTTON_MAP)

	## The layer's two sticks, as ControllerBindings.DEFAULT_STICK_MAP is keyed.
	var sticks: Dictionary = {}

	func set_map(map: Dictionary) -> void:
		sticks = {"stick_left": str(map["stick_left"]), "stick_right": str(map["stick_right"])}
		_left = []
		_right = []
		for source: String in map:
			if sticks.has(source):
				continue
			var bit := int(map[source])
			if bit < 0:
				continue
			var left := source.begins_with("left_")
			var vr_input := source.trim_prefix("left_").trim_prefix("right_")
			(_left if left else _right).append([vr_input,
				float(THRESHOLDS.get(vr_input, 0.5)), bit, source == FrameController.VIEW_SOURCE])

	func bits(ctrl: XRController3D, left_hand: bool, latch: InputLatch,
			now_ms: int = Time.get_ticks_msec()) -> int:
		var out := 0
		for entry: Array in (_left if left_hand else _right):
			var vr_input: String = entry[0]
			var down := latch.pressed("%d:%s" % [ctrl.get_instance_id(), vr_input],
				ctrl.get_float(vr_input), entry[1])
			if entry[3]:
				down = _tap.pressed(down, now_ms)
			if down:
				out |= 1 << int(entry[2])
		return out

	func clear() -> void:
		_tap.clear()
