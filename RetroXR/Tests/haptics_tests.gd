## Shaped haptics: HapticEffect, HapticDriver, the rumble manager's hook and the
## controls that play them. No headset: a fake runtime keeps XR_EXT_haptic_parametric's
## own validation rules, so an effect or a stream it would refuse goes red here.
## How any of it FEELS is a headset's.
##   godot --headless --path RetroXR res://Tests/haptics_tests.tscn
##
##   effects/  every effect is one the runtime takes, scaled ones too
##   play/     an effect goes out; unsupported, refused or switched off is the plain pulse
##   hold/     nothing pulses over an effect, and a rumble comes back after it
##   rumble/   two motors: pitch, a legal stream with no hole, a change felt soon, the end
##   where/    the knob, the NES and a cartridge's last hand
##   library/  the haptics-godot library registers its singleton and is off with no headset
##   prefs/    the switch is saved
extends "res://Tests/test_suite.gd"

const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const CART_SCENE := preload("res://Scenes/Objects/media/cartridge.tscn")
const L := &"left_hand"

var _now := 0.0
var _rt: FakeRuntime
var _pref: bool


## XR_EXT_haptic_parametric as its specification has it, for one controller.
class FakeRuntime:
	extends RefCounted
	var supported := true
	var refuse := false
	## The Quest 3's own figures. 0.072 matters: as a 32-bit float it is a hair less.
	var minimum_first := 0.072
	var interval := 0.036
	var now := Callable()
	## Every accepted call: {hand, amplitude, frequency, clicks, frame, at}
	var calls: Array[Dictionary] = []
	var refusals: Array[String] = []
	var stops := 0
	var streaming := false
	var given := 0.0
	var began := 0.0
	## The longest the controller was left with nothing, while streaming.
	var worst_hole := 0.0

	func is_supported() -> bool:
		return supported

	func get_properties(_a: String, _h: String) -> Dictionary:
		return {"ideal_interval": interval, "minimum_first_frame": minimum_first, "min_hz": 50.0, "max_hz": 300.0}

	func result_name(r: int) -> String:
		return "XrResult %d" % r

	func stop(_a: String, _h: String) -> int:
		stops += 1
		streaming = false
		return 0

	func play(_action: String, hand: String, amplitude: PackedVector2Array, frequency: PackedVector2Array,
			clicks: PackedVector3Array, frame: int) -> int:
		var why := _why(amplitude, frequency, clicks, frame)
		if refuse or why != "":
			refusals.append(why)
			return -1
		var at := float(now.call())
		if frame == HapticDriver.FRAME_FIRST:
			began = at
			given = 0.0
		elif frame == HapticDriver.FRAME_NEXT:
			worst_hole = maxf(worst_hole, at - began - given)
		streaming = frame != HapticDriver.FRAME_WHOLE
		given = amplitude[amplitude.size() - 1].x
		calls.append({"hand": hand, "amplitude": amplitude, "frequency": frequency, "clicks": clicks, "frame": frame, "at": at})
		return 0

	func _why(amplitude: PackedVector2Array, frequency: PackedVector2Array, clicks: PackedVector3Array, frame: int) -> String:
		if frame == HapticDriver.FRAME_NEXT:
			if not streaming:
				return "no stream to continue"
			if amplitude.is_empty() or amplitude[0].x < given:
				return "a frame before the last one's end"
			return ""
		var e := HapticEffect.new()
		e.amplitude = amplitude
		e.frequency = frequency
		e.clicks = clicks
		if e.problem() != "":
			return e.problem()
		if frame == HapticDriver.FRAME_FIRST and e.length() < minimum_first:
			return "a first frame shorter than the minimum"
		return ""


## What a control asked for.
class SpyDriver:
	extends HapticDriver
	var played: Array[HapticEffect] = []
	func play(_tracker: StringName, effect: HapticEffect) -> bool:
		played.append(effect)
		return true


func _ready() -> void:
	suite_tag = "haptics"
	_pref = AppPrefs.detailed_haptics
	AppPrefs.detailed_haptics = true
	_effects()
	_play()
	_hold()
	_rumble()
	_knob()
	await _nes()
	_library()
	var saved := _app_prefs_round_trip({"detailed_haptics": false})
	_eq(saved["detailed_haptics"], false, "prefs/the switch is saved")
	_eq(_app_prefs_default("detailed_haptics"), true, "prefs/and is on to begin with")
	AppPrefs.detailed_haptics = _pref
	XRToolsRumbleManager.driver = null
	_finish()


func _driver() -> HapticDriver:
	_now = 100.0
	_rt = FakeRuntime.new()
	_rt.now = func() -> float: return _now
	var d := HapticDriver.new()
	d.bridge = _rt
	d.clock = func() -> float: return _now
	return d


func _motors(weak: float, strong: float) -> MotorRumbleEvent:
	var e := MotorRumbleEvent.new()
	e.weak = weak
	e.strong = strong
	e.indefinite = true
	e.magnitude = XRToolsRumbleManager.combine_magnitudes(weak, strong)
	return e


func _same(a: HapticEffect, b: HapticEffect) -> bool:
	return a.frequency == b.frequency and a.fallback_ms == b.fallback_ms and a.clicks.size() == b.clicks.size()


func _effects() -> void:
	var all := {"cartridge": HapticEffect.cartridge_insert(), "press": HapticEffect.arcade_press(),
		"release": HapticEffect.arcade_release(), "detent": HapticEffect.knob_detent(), "end": HapticEffect.knob_end()}
	for n: String in all:
		var e := all[n] as HapticEffect
		_eq(e.problem(), "", "effects/%s is legal" % n)
		_eq(e.scaled(3.0).problem(), "", "effects/%s is legal turned up past full" % n)
		_ok(e.fallback_magnitude > 0.0, "effects/%s has a plain pulse" % n)
	var half := HapticEffect.arcade_press().scaled(0.5)
	_ok(is_equal_approx(half.clicks[0].y, 0.4) and is_equal_approx(half.clicks[0].z, 1.0),
		"effects/half strength halves a click and keeps its sharpness", str(half.clicks))
	_ok(is_equal_approx(HapticEffect.arcade_press().clicks[0].y, 0.8), "effects/and leaves the shared effect alone")
	_ok(HapticEffect.arcade_press().length() < 0.05, "effects/an arcade press is over before a fast second one")
	_ok(absf(HapticEffect.cartridge_insert().length() - 0.25) < 0.03, "effects/the cartridge lasts as long as its slide")
	_ok(HapticEffect.make([Vector2(0.0, 1.0), Vector2(0.1, 0.0)], [], [Vector3(0.2, 1, 1)], 1, 1).problem() != "",
		"effects/a click after the end is caught")


func _play() -> void:
	var d := _driver()
	_ok(d.play(L, HapticEffect.arcade_press()) and _rt.calls.size() == 1, "play/an effect goes out")
	_eq(_rt.calls[0]["hand"], "/user/hand/left", "play/to the hand that asked")
	_ok(not d.play(&"/user/vive_tracker", HapticEffect.arcade_press()), "play/something that is no hand gets the plain pulse")
	_rt.supported = false
	_ok(not d.play(L, HapticEffect.arcade_press()), "play/unsupported is the plain pulse")
	d = _driver()
	_rt.refuse = true
	_ok(not d.play(L, HapticEffect.arcade_press()), "play/refused is the plain pulse")
	_ok(not d.take(L, null, 0.5), "play/and a refused effect does not silence it")
	d = _driver()
	d.bridge = null
	_ok(not d.play(L, HapticEffect.arcade_press()) and not d.take(L, _motors(1, 1), 1.0), "play/no library is the plain pulse")

	# Through Haptics.play, with the manager's own queue as the witness.
	var ctrl := XRController3D.new()
	ctrl.tracker = L
	add_child(ctrl)
	var spy := SpyDriver.new()
	XRToolsRumbleManager.driver = spy
	Haptics.play(ctrl, HapticEffect.arcade_press(), 1.0, &"t_on")
	_ok(spy.played.size() == 1 and not XRToolsRumbleManager._queues[L].events.has(&"t_on"), "play/on: the effect and no pulse")
	AppPrefs.detailed_haptics = false
	Haptics.play(ctrl, HapticEffect.arcade_press(), 1.0, &"t_off")
	var pulse := XRToolsRumbleManager._queues[L].events.get(&"t_off") as XRToolsRumbleEvent
	_ok(spy.played.size() == 1 and pulse != null and is_equal_approx(pulse.magnitude, Haptics.CLICK_DOWN_MAGNITUDE),
		"play/switched off: the pulse it always was, and no effect")
	AppPrefs.detailed_haptics = true
	XRToolsRumbleManager.clear(&"t_off")
	Haptics.play(null, HapticEffect.arcade_press())
	_eq(spy.played.size(), 1, "play/no hand (the mouse), nothing")
	ctrl.free()


func _hold() -> void:
	var d := _driver()
	d.play(L, HapticEffect.cartridge_insert())
	var plain := XRToolsRumbleEvent.new()
	_ok(d.take(L, plain, 0.5), "hold/a plain pulse waits for an effect")
	_ok(not d.take(&"right_hand", plain, 0.5), "hold/the other hand does not")
	_now += HapticEffect.cartridge_insert().length() + 0.001
	_ok(not d.take(L, plain, 0.5), "hold/and goes on once it is over")

	d = _driver()
	d.take(L, _motors(0, 1), 1.0)
	d.play(L, HapticEffect.arcade_press())
	_now += 0.011
	d.take(L, _motors(0, 1), 1.0)
	_eq(_rt.calls.size(), 2, "hold/a rumble leaves an effect alone")
	_now += 0.05
	d.take(L, _motors(0, 1), 1.0)
	_ok(_rt.calls.size() == 3 and int(_rt.calls[2]["frame"]) == HapticDriver.FRAME_FIRST,
		"hold/and comes back after it as a new stream")
	_eq(_rt.refusals.size(), 0, "hold/nothing was refused")

	# The manager asks, every frame.
	var asked := _driver()
	XRToolsRumbleManager.driver = asked
	XRToolsRumbleManager.add(&"t_motor", _motors(1, 0), [L])
	XRToolsRumbleManager._process(0.011)
	_ok(_rt.calls.size() == 1 and is_equal_approx(_rt.calls[0]["frequency"][0].y, HapticDriver.WEAK_PITCH),
		"hold/the rumble manager hands the driver the loudest event")
	XRToolsRumbleManager.clear(&"t_motor")
	XRToolsRumbleManager._process(0.011)
	_eq(_rt.stops, 1, "hold/and tells it when there is none")
	XRToolsRumbleManager.driver = null


func _rumble() -> void:
	_ok(HapticDriver.pitch_of(0, 1) < HapticDriver.pitch_of(1, 1) and HapticDriver.pitch_of(1, 1) < HapticDriver.pitch_of(1, 0),
		"rumble/the big motor is low, the small one high, both between")
	# Two seconds of frames at 72 Hz, one in ten of them late by three.
	var d := _driver()
	var taken := true
	for i in 144:
		taken = d.take(L, _motors(0.0, 1.0), 1.0) and taken
		_now += 0.0139 * (3.0 if i % 10 == 9 else 1.0)
	_ok(taken and _rt.refusals.is_empty(), "rumble/a stream the runtime takes from end to end", str(_rt.refusals))
	_eq(_rt.calls.filter(func(c: Dictionary) -> bool: return int(c["frame"]) == HapticDriver.FRAME_FIRST).size(), 1,
		"rumble/one stream, not many")
	# The runtime carries the last strength on for 50 ms.
	_ok(_rt.worst_hole < 0.05, "rumble/no hole the runtime does not bridge", "%.3f s" % _rt.worst_hole)
	# A change is behind what was already given.
	var ahead := _rt.given - (_now - _rt.began)
	_ok(ahead < 0.06, "rumble/a change is felt within 60 ms", "%.3f s ahead" % ahead)
	d.take(L, _motors(1.0, 0.0), 0.5)
	_now += 0.05
	d.take(L, _motors(1.0, 0.0), 0.5)
	var last: Dictionary = _rt.calls[_rt.calls.size() - 1]
	_ok(is_equal_approx(last["frequency"][0].y, HapticDriver.WEAK_PITCH) and is_equal_approx(last["amplitude"][0].y, 0.5),
		"rumble/and carries the new motors")
	_ok(not d.take(L, null, 0.0) and _rt.stops == 1, "rumble/let go stops it at once")
	d.take(L, null, 0.0)
	_eq(_rt.stops, 1, "rumble/once")
	# Switched off in the middle: the pulse takes over.
	d.take(L, _motors(0, 1), 1.0)
	AppPrefs.detailed_haptics = false
	_ok(not d.take(L, _motors(0, 1), 1.0) and _rt.stops == 2, "rumble/switched off in the middle goes back to the pulse")
	AppPrefs.detailed_haptics = true
	# A game that stood still (the headset taken off) starts a new one.
	d.take(L, _motors(0, 1), 1.0)
	_now += 30.0
	d.take(L, _motors(0, 1), 1.0)
	_eq(int(_rt.calls[_rt.calls.size() - 1]["frame"]), HapticDriver.FRAME_FIRST, "rumble/a long stop starts a new stream")
	# Refused for good: said once a hand, not every frame of both.
	d = _driver()
	_rt.refuse = true
	for i in 5:
		d.take(L, _motors(1, 1), 1.0)
		d.take(&"right_hand", _motors(1, 1), 1.0)
	_eq(d._refused.size(), 2, "rumble/a refusal is said once for each hand")
	# A runtime with no figures.
	d = _driver()
	_rt.minimum_first = 0.0
	_rt.interval = 0.0
	_ok(d.take(L, _motors(1, 1), 1.0) and _rt.calls[0]["amplitude"][1].x >= HapticDriver.FIRST_FRAME_DEFAULT,
		"rumble/a runtime that names no figures gets the default ones")


func _knob() -> void:
	var spy := SpyDriver.new()
	XRToolsRumbleManager.driver = spy
	var ctrl := XRController3D.new()
	ctrl.tracker = L
	add_child(ctrl)
	var k := VRKnob.new()
	k.haptics = true
	k.detents = 4
	k._trigger_ctrl = ctrl
	k.value = 0.3
	k._feel(0.2)
	k.value = 1.0
	k._feel(0.9)
	_ok(spy.played.size() == 2 and _same(spy.played[0], HapticEffect.knob_detent()) and _same(spy.played[1], HapticEffect.knob_end()),
		"where/a dial clicks at a stop and thuds at its end")
	_ok(is_equal_approx(spy.played[0].clicks[0].y, k.detent_magnitude * XRToolsUserSettings.haptics_scale),
		"where/as hard as the knob says")
	k.free()
	for path: String in ["boombox_cd:FunctionKnob", "boombox_silver:BalanceKnob"]:
		var box := (load("res://Scenes/Objects/decor/%s.tscn" % path.get_slice(":", 0)) as PackedScene).instantiate()
		add_child(box)
		var dial := box.get_node(path.get_slice(":", 1)) as VRKnob
		_ok(dial.haptics and dial.detents > 0, "where/%s is felt" % path)
		_ok(not (box.get_node("VolumeKnob") as VRKnob).haptics, "where/and its volume knob, which has no stops, is not")
		box.free()
	ctrl.free()


func _nes() -> void:
	var spy := SpyDriver.new()
	XRToolsRumbleManager.driver = spy
	var sys := SYSTEM_SCENE.instantiate() as Node3D
	sys.set("model_id", "nes")
	sys.set("systemid", "nes")
	sys.set("freeze", true)
	add_child(sys)
	var cart := CART_SCENE.instantiate() as RetroCartridge
	cart.systemid = "nes"
	cart.freeze = true
	cart.position = Vector3(0, 3, 0)
	add_child(cart)
	for i in 90:
		await get_tree().process_frame
	var ctrl := XRController3D.new()
	ctrl.tracker = L
	var pickup := Node3D.new()
	ctrl.add_child(pickup)
	add_child(ctrl)
	var slot := sys.get_node("CartridgeSlot") as XRToolsSnapZone
	_eq(cart.hand_that_let_go(), null, "where/a cartridge nobody held has no hand")
	slot.pick_up_object(cart)
	for i in 4:
		await get_tree().process_frame
	_eq(spy.played.size(), 0, "where/one put in by no hand (a peer, the mouse) is felt by none")
	slot.drop_object()
	for i in 4:
		await get_tree().process_frame
	cart.released.emit(cart, pickup)
	_eq(cart.hand_that_let_go(), ctrl, "where/a cartridge knows the hand that let it go")
	cart.released.emit(cart, slot)
	_eq(cart.hand_that_let_go(), ctrl, "where/and a slot letting go is no hand")
	slot.pick_up_object(cart)
	for i in 4:
		await get_tree().process_frame
	_ok(spy.played.size() == 1 and _same(spy.played[0], HapticEffect.cartridge_insert()),
		"where/an NES cartridge is felt going in", "%d played" % spy.played.size())
	cart._let_go_at -= RetroCartridge.LET_GO_MS + 1
	_eq(cart.hand_that_let_go(), null, "where/a hand that let go long ago feels nothing")
	cart._let_go_at = Time.get_ticks_msec()
	ctrl.free()
	_eq(cart.hand_that_let_go(), null, "where/nor does one that is gone")
	sys.queue_free()
	cart.queue_free()
	for i in 10:
		await get_tree().process_frame


func _library() -> void:
	var there := Engine.has_singleton("ParametricHaptics")
	_ok(there, "library/ParametricHaptics is registered")
	if not there:
		return
	var lib := Engine.get_singleton("ParametricHaptics")
	_ok(not lib.call("is_supported"), "library/and unsupported with no headset")
	_ok(int(lib.call("play", "haptic", "/user/hand/left", PackedVector2Array(), PackedVector2Array(), PackedVector3Array(), 0)) < 0,
		"library/playing on nothing fails and does not crash")
	_eq([lib.get("FRAME_WHOLE"), ClassDB.class_get_integer_constant("ParametricHaptics", "FRAME_FIRST"),
		ClassDB.class_get_integer_constant("ParametricHaptics", "FRAME_NEXT")].slice(1),
		[HapticDriver.FRAME_FIRST, HapticDriver.FRAME_NEXT], "library/the driver's frame numbers are the library's")
	XRToolsRumbleManager.driver = null
	_eq(Haptics.driver().bridge, lib, "library/the driver finds it by itself")
