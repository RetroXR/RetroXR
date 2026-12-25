class_name HapticEffect
extends RefCounted

## What a hand feels, over time: how strong, how low or sharp, and the clicks on top.
##
## Played by [method Haptics.play] through XR_EXT_haptic_parametric (the
## haptics-godot extension). Where a headset has none, or the player switched
## detailed haptics off, the same call is the plain pulse named here
## (fallback_magnitude, fallback_ms), which is what the control did before.
##
## Pitch 0-1 is the controller's own range, lowest to highest. A controller with
## one pitch (Touch before Quest 3) ignores it and keeps the strengths and clicks.

## (seconds, strength 0-1), in order, the first at 0. The last one's time is the length.
var amplitude := PackedVector2Array()
## (seconds, pitch 0-1), in order, the first at 0 and none past the length.
var frequency := PackedVector2Array()
## (seconds, strength 0-1, sharpness 0-1), each later than the one before.
var clicks := PackedVector3Array()
var fallback_magnitude := 0.0
var fallback_ms := 10

static var _cartridge_insert: HapticEffect = null
static var _arcade_press: HapticEffect = null
static var _arcade_release: HapticEffect = null
static var _knob_detent: HapticEffect = null
static var _knob_end: HapticEffect = null


static func make(p_amplitude: Array[Vector2], p_frequency: Array[Vector2], p_clicks: Array[Vector3],
		p_fallback_magnitude: float, p_fallback_ms: int) -> HapticEffect:
	var e := HapticEffect.new()
	e.amplitude = PackedVector2Array(p_amplitude)
	e.frequency = PackedVector2Array(p_frequency)
	e.clicks = PackedVector3Array(p_clicks)
	e.fallback_magnitude = p_fallback_magnitude
	e.fallback_ms = p_fallback_ms
	return e


func length() -> float:
	return amplitude[amplitude.size() - 1].x if not amplitude.is_empty() else 0.0


## The same effect, its strengths multiplied by [param by].
func scaled(by: float) -> HapticEffect:
	var e := HapticEffect.new()
	e.frequency = frequency
	for p in amplitude:
		e.amplitude.append(Vector2(p.x, clampf(p.y * by, 0.0, 1.0)))
	for c in clicks:
		e.clicks.append(Vector3(c.x, clampf(c.y * by, 0.0, 1.0), c.z))
	e.fallback_magnitude = clampf(fallback_magnitude * by, 0.0, 1.0)
	e.fallback_ms = fallback_ms
	return e


## Why the runtime would refuse this effect (the extension's validation rules), or "".
func problem() -> String:
	if amplitude.size() < 2:
		return "fewer than two strengths"
	if amplitude[0].x != 0.0 or (not frequency.is_empty() and frequency[0].x != 0.0):
		return "a curve does not start at 0"
	for curve: PackedVector2Array in [amplitude, frequency]:
		for i in curve.size():
			if curve[i].y < 0.0 or curve[i].y > 1.0:
				return "a value outside 0-1"
			if i > 0 and curve[i].x < curve[i - 1].x:
				return "a curve runs backward"
	for i in clicks.size():
		if clicks[i].x < 0.0 or clicks[i].y < 0.0 or clicks[i].y > 1.0 or clicks[i].z < 0.0 or clicks[i].z > 1.0:
			return "a click outside its range"
		if i > 0 and clicks[i].x <= clicks[i - 1].x:
			return "two clicks at one time"
	if (not frequency.is_empty() and frequency[frequency.size() - 1].x > length()) \
			or (not clicks.is_empty() and clicks[clicks.size() - 1].x > length()):
		return "something after the end"
	return ""


## An NES cartridge laid in its cradle: plastic scraping in, the knock as it meets
## the back, then the smaller one as it settles. Timed on the eight recorded inserts
## (Audio/nes/nes_cart_insert_*: loudest 30-40 ms in, a second knock at 130-240 ms
## in half of them) and on the 0.25 s slide NESModel plays with it.
static func cartridge_insert() -> HapticEffect:
	if _cartridge_insert == null:
		_cartridge_insert = make(
			[Vector2(0.0, 0.15), Vector2(0.03, 0.45), Vector2(0.045, 0.8), Vector2(0.09, 0.25),
				Vector2(0.16, 0.12), Vector2(0.2, 0.35), Vector2(0.26, 0.0)],
			[Vector2(0.0, 0.75), Vector2(0.03, 0.65), Vector2(0.045, 0.15), Vector2(0.26, 0.1)],
			[Vector3(0.035, 1.0, 0.3), Vector3(0.2, 0.5, 0.5)],
			0.5, 10)
	return _cartridge_insert


## An arcade button bottoming out: its microswitch snaps, then the plunger lands.
static func arcade_press() -> HapticEffect:
	if _arcade_press == null:
		_arcade_press = make(
			[Vector2(0.0, 0.1), Vector2(0.012, 0.5), Vector2(0.035, 0.0)],
			[Vector2(0.0, 0.9), Vector2(0.012, 0.3)],
			[Vector3(0.0, 0.8, 1.0)],
			0.5, 10)
	return _arcade_press


## The same button let up: the switch alone, lighter, with nothing to land on.
static func arcade_release() -> HapticEffect:
	if _arcade_release == null:
		_arcade_release = make(
			[Vector2(0.0, 0.08), Vector2(0.015, 0.0)],
			[Vector2(0.0, 1.0)],
			[Vector3(0.0, 0.35, 1.0)],
			0.2, 10)
	return _arcade_release


## A dial dropping into its next stop, at the strength of a full one: VRKnob scales it.
static func knob_detent() -> HapticEffect:
	if _knob_detent == null:
		_knob_detent = make(
			[Vector2(0.0, 0.15), Vector2(0.012, 0.0)],
			[Vector2(0.0, 0.8)],
			[Vector3(0.0, 1.0, 0.8)],
			1.0, 10)
	return _knob_detent


## A dial against its end: duller and heavier than a stop.
static func knob_end() -> HapticEffect:
	if _knob_end == null:
		_knob_end = make(
			[Vector2(0.0, 0.9), Vector2(0.02, 0.5), Vector2(0.05, 0.0)],
			[Vector2(0.0, 0.2)],
			[Vector3(0.0, 1.0, 0.1)],
			1.0, 10)
	return _knob_end
