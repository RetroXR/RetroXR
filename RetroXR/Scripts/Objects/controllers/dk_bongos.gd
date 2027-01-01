## DkBongos — the DK Bongos (DOL-021), Donkey Konga's drum controller for the
## GameCube: two barrels with a soft head each, START/PAUSE on the bridge between
## them and a microphone that hears a hand clap.
##
## The console sees it as a pad, but not as the standard one: Donkey Konga takes A, B,
## X and Y of a standard pad for the right drum, all four. So the core is told what it
## is by name (device_names). Each head has two switches, a front and a rear,
## and the clap is the analog R trigger (Dolphin's SI_DeviceGCController.cpp,
## CSIDevice_TaruKonga: A, B, X, Y, START and R are all it passes on):
##
##     left head,  front -> B     right head, front -> A
##     left head,  rear  -> Y     right head, rear  -> X
##     START/PAUSE       -> START      clap -> R (RetroPad R2)
##
## HOW IT IS PLAYED
##   on a table or lap: a fingertip coming DOWN through a head strikes the half it
##       lands on (_track_strikes), and the two empty hands brought together near it
##       are a clap (_track_clap). Not ControlPoke's box test, which START uses: a
##       slap crosses a head in one frame, so the head is a plane the tip crosses.
##   held, or on desktop: the bindings of any pad, on the same six bits.
##
## Origin: the middle of its height, over the bridge. +Z the player's side.
## Meters, from RetroXR-models nintendo/gamecube/dk-bongos (301 x 160 x 141 mm).
class_name DkBongos
extends AnimatedController

## The middle of each head is this far from the bridge, its top this high.
const HEAD_X := 0.0799
const HEAD_TOP := 0.08
const HEAD_RADIUS := 0.0616

## [front bit, rear bit] of the left head and the right.
const HEAD_BITS := [
	[ControllerBindings.JOYPAD_B, ControllerBindings.JOYPAD_Y],
	[ControllerBindings.JOYPAD_A, ControllerBindings.JOYPAD_X],
]
const CLAP_BIT := ControllerBindings.JOYPAD_R2

## The plane a tip crosses stands this far over the head.
const STRIKE_OVER := 0.004
## A tip this far back over that plane, off the head's edge or under it lets go.
const LET_GO_OVER := 0.010
const LET_GO_BESIDE := 0.020
const LET_GO_UNDER := 0.090
## A tip that moved further than this in a frame was not swung there: tracking lost and
## found, or the player teleporting.
const JUMP := 0.5
## The least time a strike or a clap is held, so a core polling once a frame sees it.
const TAP_SECONDS := 0.07

## A clap: the two hands this close, closing at least this fast (m/s), and this far
## apart before the next. Two controllers knock together at about 0.10.
const CLAP_NEAR := 0.14
const CLAP_SPEED := 0.5
const CLAP_REARM := 0.20
## How far off the sensor hears one, and where it is.
const CLAP_EARSHOT := 1.5
const SENSOR := Vector3(0.0, 0.0372, 0.0)
## Hands over the heads are drumming, not clapping.
const DRUMMING_OVER := 0.15

const HEAD_PRESS := 0.002
const START_PRESS := 0.0015
const HAPTIC_KEY := &"dk_bongos"

## What the core lists it by (SystemPorts.core_device_id). One that lists no bongos is
## told of a plain pad.
var device_names := PackedStringArray(["bongos"])

## Per hand (instance id): {"tip": last tip in this frame, "bit": struck or -1}.
var _hand_state: Dictionary = {}
## bit -> seconds it is still held for.
var _taps: Dictionary = {}
## The bits the heads and the clap hold down this frame.
var _struck := 0
var _hands_apart := -1.0
var _clap_armed := true
## Hands given by a suite in place of the rig's.
var _given_hands: Array[Node3D] = []


## Played, not held: a palm over each head (HeldDeviceHand).
func _hand_grip() -> Dictionary:
	return {"style": "palm"}


func _cache_meshes() -> void:
	_anim.buttons.clear()
	for side in 2:
		var bits: Array = HEAD_BITS[side]
		_add("HeadLeft" if side == 0 else "HeadRight",
			{"mask": (1 << int(bits[0])) | (1 << int(bits[1])), "depth": HEAD_PRESS})
	_add("ButtonStart", {"bit": ControllerBindings.JOYPAD_START, "depth": START_PRESS,
		"dir": Vector3.FORWARD})


func _add(stem: String, entry: Dictionary) -> void:
	var m := _find_mesh(stem)
	if m == null:
		push_warning("[DkBongos] control mesh not found: " + stem)
		return
	entry["node"] = m
	entry["rest"] = m.transform
	_anim.buttons.append(entry)


## START is poked as any cap is. The heads are struck (see the class comment).
func _bind_poke() -> void:
	super._bind_poke()
	_poke.targets = _poke.targets.filter(func(t: Dictionary) -> bool:
		return not (t.get("src", {}) as Dictionary).has("mask"))


## No motor in it.
func set_rumble(_weak: float, _strong: float) -> void:
	super.set_rumble(0.0, 0.0)


func external_buttons() -> int:
	return super.external_buttons() | _struck


func _process(delta: float) -> void:
	_track(delta)
	super._process(delta)


## Play it with these instead of the rig's hands (ControlPoke.set_controllers).
func set_hands(hands: Array[Node3D]) -> void:
	_given_hands = hands
	_hand_state.clear()
	_hands_apart = -1.0
	_poke.set_controllers(hands)


func _track(delta: float) -> void:
	for bit: int in _taps.keys():
		_taps[bit] = float(_taps[bit]) - delta
		if float(_taps[bit]) <= 0.0:
			_taps.erase(bit)
	var hands := _free_hands()
	_track_strikes(hands)
	_track_clap(hands, delta)
	_struck = 0
	for bit: int in _taps:
		_struck |= 1 << bit
	for id: int in _hand_state:
		var bit := int(_hand_state[id]["bit"])
		if bit >= 0:
			_struck |= 1 << bit


## The hands that may play: tracked and empty. None with the touch option off.
func _free_hands() -> Array[Node3D]:
	var out: Array[Node3D] = []
	if AppPrefs.poke_controls:
		var all: Array[Node3D] = _given_hands
		if all.is_empty():
			all = [_left_vr_ctrl, _right_vr_ctrl]
		for hand: Node3D in all:
			if not is_instance_valid(hand) or not PokeTip.is_poking(hand):
				continue
			if hand is XRController3D and not (hand as XRController3D).get_is_active():
				continue
			out.append(hand)
	for id: int in _hand_state.keys():
		if not out.any(func(h: Node3D) -> bool: return h.get_instance_id() == id):
			_hand_state.erase(id)
	return out


func _track_strikes(hands: Array[Node3D]) -> void:
	var inv := global_transform.affine_inverse()
	var plane := HEAD_TOP + STRIKE_OVER
	for hand: Node3D in hands:
		var id := hand.get_instance_id()
		var tip := inv * PokeTip.tip_of(hand)
		if not _hand_state.has(id):
			_hand_state[id] = {"tip": tip, "bit": -1}
			continue
		var state: Dictionary = _hand_state[id]
		var was: Vector3 = state["tip"]
		state["tip"] = tip
		if int(state["bit"]) >= 0:
			if tip.y > plane + LET_GO_OVER or tip.y < plane - LET_GO_UNDER \
					or _off_center(tip) > HEAD_RADIUS + LET_GO_BESIDE:
				state["bit"] = -1
				_click(hand, false)
		elif was.y > plane and tip.y <= plane and was.distance_to(tip) < JUMP:
			var at := was.lerp(tip, (was.y - plane) / (was.y - tip.y))
			if _off_center(at) <= HEAD_RADIUS:
				var bit := _bit_at(at)
				state["bit"] = bit
				_taps[bit] = TAP_SECONDS
				_click(hand, true)
		if _over_a_head(tip):
			PokeTip.set_contact(hand, global_transform * Vector3(tip.x, HEAD_TOP, tip.z),
				global_transform.basis.y.normalized(),
				PokeTip.CONTACT_ENGAGED if int(state["bit"]) >= 0 else PokeTip.CONTACT_HOVER)


## Two empty hands brought together, wherever the sensor would hear it.
func _track_clap(hands: Array[Node3D], delta: float) -> void:
	if hands.size() < 2 or delta <= 0.0:
		_hands_apart = -1.0
		return
	var a := hands[0].global_position
	var b := hands[1].global_position
	var apart := a.distance_to(b)
	var was := _hands_apart
	_hands_apart = apart
	if apart > CLAP_REARM:
		_clap_armed = true
	if not _clap_armed or was < 0.0 or apart > CLAP_NEAR or (was - apart) / delta < CLAP_SPEED:
		return
	if ((a + b) * 0.5).distance_to(global_transform * SENSOR) > CLAP_EARSHOT:
		return
	for hand: Node3D in hands:
		if _over_a_head(_hand_state[hand.get_instance_id()]["tip"]):
			return
	_clap_armed = false
	_taps[CLAP_BIT] = TAP_SECONDS
	for hand: Node3D in hands:
		_click(hand, true)


## How far `p` is from the middle of the head on its side, along the heads.
static func _off_center(p: Vector3) -> float:
	return Vector2(absf(p.x) - HEAD_X, p.z).length()


static func _bit_at(p: Vector3) -> int:
	return int((HEAD_BITS[0 if p.x < 0.0 else 1] as Array)[0 if p.z >= 0.0 else 1])


static func _over_a_head(p: Vector3) -> bool:
	return p.y > HEAD_TOP - LET_GO_UNDER and p.y < HEAD_TOP + DRUMMING_OVER \
		and _off_center(p) <= HEAD_RADIUS


static func _click(hand: Node3D, down: bool) -> void:
	if hand is XRController3D:
		Haptics.click(hand as XRController3D, down, HAPTIC_KEY)
