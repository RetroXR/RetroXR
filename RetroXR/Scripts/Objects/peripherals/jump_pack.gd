## JumpPack — the Dreamcast's rumble, as a thing you have to go and fetch.
##
## Sega's Puru Puru Pack. It goes into a controller's expansion slot exactly as a
## VMU does, and the two compete for the same two sockets: a pad with a card in
## slot 1 and a pack in slot 2 is the arrangement most players had, which is also
## flycast's own default for slot 2.
##
## It sends nothing to libretro itself, for the same reason RumblePak does not.
## The core drives haptics through RETRO_ENVIRONMENT_GET_RUMBLE_INTERFACE, which
## this project already answers all the way through to the hand holding the pad
## (SystemPorts.on_rumble routes a port's rumble to that port's
## controller). All this has to do is BE SEATED, so flycast is told to fit a
## Purupuru to the slot and starts driving it at all.
##
## Which is the whole of the wiring: with no pack in a slot the option reads
## "None", the core creates no vibration device, and a game's rumble commands go
## nowhere. Seat one and the same commands reach your hand.
class_name JumpPack
extends XRToolsPickable

## What flycast's `reicast_device_port<N>_slot<S>` takes for one of these. The
## core's own spelling, matched in libretro.cpp against MDT_PurupuruPack.
const OPTION_VALUE := "Purupuru"

## Objects in this group seat in a VMU slot. Shared with VmuCard, because the
## socket takes either and has no way to tell them apart otherwise -- see
## VmuPort.SLOT_GROUP.
const SLOT_GROUP := &"dc_slot_device"

@export var pack_label: String = "Jump Pack"

## What shakes while the motor runs: the stand-in's own parts. A mod that dresses
## the pack hides these and puts its shell in their place (shake_nodes =
## [^"Shell"]). Only the drawing moves; the body, its shapes and its seat stay
## where they are, so nothing a hand or a socket holds is disturbed.
@export var shake_nodes: Array[NodePath] = [^"Body", ^"Connector", ^"Recess", ^"Legend"]

## How far the shell is thrown at full strength, in meters. The real motor's
## weight swings the whole pad; the pack itself is seen to buzz by about this much.
const SHAKE_AMPLITUDE := 0.0005

## Which slot this pack is in, or -1 when it is loose. Set by VmuPort.
var _slot := -1
var _pad: Node = null
## The motor's level now (the larger of the core's two), 0 when still.
var _level := 0.0
## Each shaken node's own resting position, taken as the motor starts.
var _rest := {}


func _ready() -> void:
	super._ready()
	add_to_group("spawned")
	# The slot requires this group, the same one every cable plug joins. Being in
	# it is what makes a cable-less accessory seatable at all; the group below is
	# what then narrows the socket to things that belong in a VMU slot.
	add_to_group("controller_plug")
	add_to_group(SLOT_GROUP)
	add_to_group("jump_pack")
	set_process(false)


## What flycast's per-slot device option should be set to. VmuPort asks whatever
## is seated, so a pack and a card answer the same question differently.
func slot_option_value() -> String:
	return OPTION_VALUE


## Told by VmuPort which slot took this pack, and on which pad. Nothing here
## acts on it -- the rumble route is per PORT and the port belongs to the pad --
## but a pack that has been seated can say where it is.
func seated_in(pad: Node, slot: int) -> void:
	_pad = pad
	_slot = slot


func unseated() -> void:
	_pad = null
	_slot = -1
	set_rumble_level(0.0, 0.0)


## The core's rumble for the port this pack's pad is on, handed on by the pad
## (VmuPort.set_rumble). The hand's haptics are the pad's; this is the pack
## seen to buzz. Logged on start and stop only: the core sends it every frame.
func set_rumble_level(weak: float, strong: float) -> void:
	var level := clampf(maxf(weak, strong), 0.0, 1.0)
	if _slot < 0:
		level = 0.0
	if (level > 0.0) == (_level > 0.0):
		_level = level
		return
	_level = level
	if level > 0.0:
		_rest.clear()
		for path in shake_nodes:
			var node := get_node_or_null(path) as Node3D
			if node != null:
				_rest[path] = node.position
		print("[JumpPack] %s in slot %d: motor on (%.2f), shaking %d part(s)" % [name, _slot + 1, level, _rest.size()])
		set_process(true)
	else:
		for path: NodePath in _rest:
			var node := get_node_or_null(path) as Node3D
			if node != null:
				node.position = _rest[path]
		_rest.clear()
		print("[JumpPack] %s: motor off" % name)
		set_process(false)


## The motor's level now, 0 when still (a test, or a dressing that wants it).
func rumble_level() -> float:
	return _level


func _process(_delta: float) -> void:
	# A new direction every frame: an off-centre weight at thousands of turns a
	# minute is a blur, not a swing anyone could follow.
	var reach := SHAKE_AMPLITUDE * _level
	for path: NodePath in _rest:
		var node := get_node_or_null(path) as Node3D
		if node != null:
			node.position = _rest[path] + Vector3(randf_range(-reach, reach), randf_range(-reach, reach),
				randf_range(-reach, reach) * 0.5)


## Which slot this is in, or -1 loose.
func seated_slot() -> int:
	return _slot


func display_name() -> String:
	return pack_label
