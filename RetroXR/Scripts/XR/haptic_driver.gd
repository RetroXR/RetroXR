class_name HapticDriver
extends RefCounted

## Plays HapticEffects and two-motor rumble on the controllers, through the engine
## singleton "ParametricHaptics" (the haptics-godot extension).
##
## A controller plays ONE thing: starting anything cancels what was on it. The
## XRToolsRumbleManager pulses every frame something is held, so it asks take()
## first and keeps quiet while this has the hand. An effect wins over a rumble,
## which comes back when the effect is over.

const ACTION := "haptic"
## XRToolsRumbleManager's tracker name -> OpenXR's.
const HANDS := {&"left_hand": "/user/hand/left", &"right_hand": "/user/hand/right"}

## ParametricHaptics.Frame, restated: the class is absent where the library is.
const FRAME_WHOLE := 0
const FRAME_FIRST := 1
const FRAME_NEXT := 2

## The two motors' pitches, 0-1 of the controller's range.
const STRONG_PITCH := 0.1
const WEAK_PITCH := 0.85
## What to use when the runtime names no figure (the extension's own examples).
const INTERVAL_DEFAULT := 0.05
const FIRST_FRAME_DEFAULT := 0.1
## A rumble is given this many submission intervals ahead, once an interval: enough that
## a late frame leaves no hole, little enough that a change is felt at once.
const LEAD_INTERVALS := 1.5
## Over the runtime's minimum: a Vector2 holds 32-bit floats, and the Quest 3's 0.072 s
## came out 3 ns short of itself and was refused.
const FIRST_FRAME_MARGIN := 0.001

## The bridge, or null. A suite supplies one.
var bridge: Object = null
## Seconds. A suite supplies one.
var clock := func() -> float: return Time.get_ticks_usec() * 1e-6

## tracker -> when the effect on it is over
var _busy := {}
## tracker -> Stream
var _streams := {}
## tracker -> its runtime figures
var _figures := {}
## what was refused, to say it once: this is asked every frame
var _refused := {}


class Stream:
	var began := 0.0
	## How far it has been given, in seconds from began.
	var given := 0.0


static func pitch_of(weak: float, strong: float) -> float:
	var both := weak + strong
	return lerpf(STRONG_PITCH, WEAK_PITCH, weak / both) if both > 0.0 else STRONG_PITCH


func available(tracker: StringName) -> bool:
	return bridge != null and HANDS.has(tracker) and bool(bridge.call("is_supported"))


## Play [param effect] now. False when it could not: the caller plays its fallback.
func play(tracker: StringName, effect: HapticEffect) -> bool:
	if not available(tracker):
		return false
	var result := int(bridge.call("play", ACTION, HANDS[tracker], effect.amplitude, effect.frequency,
		effect.clicks, FRAME_WHOLE))
	if result < 0:
		_say_refused("effect", tracker, result)
		return false
	_streams.erase(tracker)
	_busy[tracker] = float(clock.call()) + effect.length()
	return true


## XRToolsRumbleManager, every frame and tracker: the loudest event on it (or null)
## and its magnitude with the player's setting in it. True = leave the hand alone.
func take(tracker: StringName, loudest: XRToolsRumbleEvent, magnitude: float) -> bool:
	if _busy.has(tracker):
		if float(clock.call()) < float(_busy[tracker]):
			return true
		_busy.erase(tracker)
	var motors := loudest as MotorRumbleEvent
	if motors == null or magnitude <= 0.0 or not Haptics.detailed() or not available(tracker):
		_end_stream(tracker)
		return false
	return _feed(tracker, magnitude, pitch_of(motors.weak, motors.strong))


## A two-motor rumble is on this controller now.
func streaming(tracker: StringName) -> bool:
	return _streams.has(tracker)


func _feed(tracker: StringName, strength: float, pitch: float) -> bool:
	var now := float(clock.call())
	var figures := _figures_of(tracker)
	var lead := float(figures["interval"]) * LEAD_INTERVALS
	var stream := _streams.get(tracker) as Stream
	# Not fed for so long that the game itself stood still: what is on the controller
	# has stopped, and a new stream starts cleaner than an old one resumed.
	if stream != null and now - stream.began - stream.given > 1.0:
		stream = null
	var frame := FRAME_NEXT
	var amplitude := PackedVector2Array()
	var frequency := PackedVector2Array()
	if stream == null:
		stream = Stream.new()
		stream.began = now
		stream.given = maxf(float(figures["first"]) + FIRST_FRAME_MARGIN, lead)
		frame = FRAME_FIRST
		amplitude.append(Vector2(0.0, strength))
		frequency.append(Vector2(0.0, pitch))
	elif stream.given - (now - stream.began) > lead - float(figures["interval"]):
		return true
	else:
		stream.given = now - stream.began + lead
	amplitude.append(Vector2(stream.given, strength))
	frequency.append(Vector2(stream.given, pitch))
	var result := int(bridge.call("play", ACTION, HANDS[tracker], amplitude, frequency, PackedVector3Array(), frame))
	if result < 0:
		_say_refused("rumble", tracker, result)
		_streams.erase(tracker)
		return false
	if frame == FRAME_FIRST:
		print("[Haptics] rumble on %s: strength %.2f, pitch %.2f" % [tracker, strength, pitch])
	_streams[tracker] = stream
	return true


func _end_stream(tracker: StringName) -> void:
	if _streams.erase(tracker) and available(tracker):
		bridge.call("stop", ACTION, HANDS[tracker])


## The runtime's own timing for this controller, asked once.
func _figures_of(tracker: StringName) -> Dictionary:
	if _figures.has(tracker):
		return _figures[tracker]
	var said: Dictionary = bridge.call("get_properties", ACTION, HANDS[tracker])
	var interval := float(said.get("ideal_interval", 0.0))
	var first := float(said.get("minimum_first_frame", 0.0))
	var figures := {
		"interval": interval if interval > 0.0 else INTERVAL_DEFAULT,
		"first": first if first > 0.0 else FIRST_FRAME_DEFAULT,
	}
	print("[Haptics] %s: the runtime says %s" % [tracker, said])
	_figures[tracker] = figures
	return figures


func _say_refused(what: String, tracker: StringName, result: int) -> void:
	var line := "[Haptics] the runtime refused a%s on %s (%s): a plain pulse instead" % [
		"n effect" if what == "effect" else " rumble", tracker, bridge.call("result_name", result)]
	if _refused.has(line):
		return
	_refused[line] = true
	push_warning(line)
