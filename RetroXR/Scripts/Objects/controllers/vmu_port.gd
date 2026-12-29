## VmuPort — the expansion slots a Dreamcast controller carries.
##
## Shaped after N64PakPort, and different from it in the one way that matters:
## there is more than one, and they are not interchangeable.
##
## Researched rather than recalled, because nobody here grew up with the
## hardware. From flycast's own createDreamcastDevices(): the pad is created at
## maple port 5, and its accessories are MapleExpansionDevices[bus][0] -> maple
## port 0 and [bus][1] -> maple port 1. Those are the `..._slot1` and `..._slot2`
## core options, and they map onto the vmu_save_<Port><Slot>.bin filenames — A1
## and A2 for port A. Four pads, two slots each, eight VMUs per console.
##
## **Only the front slot has a window.** The hardware reference is explicit that
## the screen of the VMU in the front slot is what shows through the controller;
## a VMU in slot 2 is buried. flycast reproduces exactly that — its
## `vmu<N>_screen_display` options are indexed per PORT, not per slot, and the
## code gates on MapleExpansionDevices[i][0] alone. So slot 1 lights up, slot 2
## never does, and that is the hardware rather than a shortcut.
##
## Not every Dreamcast peripheral has two: a Light Gun, Twin Stick, Ascii Stick
## and Racing Controller each create only [0]. Hence a slot COUNT rather than an
## assumption of two.
##
## Unlike the N64's, these zones are BUILT rather than authored, because the
## Dreamcast has no controller scene — it wears the primitive box, as its console
## does — so there is no shell to hang an authored node off.
##
## They are built when the host is, and stay whatever the host is plugged into.
## A card goes into a pad on a desk, or a pad on another console, and is simply
## there when that pad reaches a Dreamcast, which is what a real one allows. They
## used to appear only while the host was on a Dreamcast, which refused a card
## put in ahead of time, and also left nowhere for a load to seat one before the
## pad's own port connection was restored.
##
## A host that DOES have a scene says where its seats are in that scene, as
## "VmuSeat1", "VmuSeat2", ... markers — see authored_seats(). The pad receiver is
## the one such host: a player on a real gamepad holds no virtual pad, so without
## a socket on the dongle a VMU had nowhere to go that player could reach, which
## is the same gap N64PakPort was lifted out of RetroController to close.
##
## **The port-controller protocol.** RetroSystem and VmuStorage reach a host's
## slots by duck typing, asking whatever is in a controller port for these names
## and not caring what class answers; mods call them too, so they never change:
##
##   vmu_slot_count()              -> slot_count()
##   get_vmu(slot)                 -> get_card(slot)
##   get_vmu_device(slot)          -> get_device(slot)
##   vmu_slot_option_value(slot)   -> slot_option_value(slot)
##   restore_vmu(device, slot)     -> restore_card(device, slot)
##   seated_microphone()           -> seated_microphone()
##
## (N64PakPort's three are get_pak / restore_pak / pak_option_value.) The hosts
## are RetroController and PadReceiver, which share no base below
## XRToolsPickable, so each forwards the names in one line to this object: all
## the behaviour lives here, the forwards only give it the protocol's names.
class_name VmuPort
extends RefCounted

const SNAP_ZONE_SCENE := preload("res://addons/godot-xr-tools/objects/snap_zone.tscn")

## Objects in this group, and nothing else, seat here. snap_require alone would
## also take a cable plug, because every ControllerPlug is in the
## "controller_plug" group the zone requires.
##
## The group is the SLOT's, not the card's. Two different things go in these
## sockets — a VMU and a Jump Pack — and they compete for the same two, which is
## the arrangement the hardware has: a card in slot 1 and a pack in slot 2 is
## what most players ran, and is flycast's own default for slot 2. Filtering on
## "vmu" would have made the pack unseatable, and filtering on "controller_plug"
## alone would take a cable end.
const SLOT_GROUP := &"dc_slot_device"

## The Xbox's Memory Unit, which goes in the SAME two sockets rather than a pair
## of its own. Not a shortcut: the pad is the primitive box on both consoles,
## and the top edge is where a Dreamcast pad and an Xbox pad both carry their
## two — so a second pair would be two sockets in one place. A separate group,
## because which console's things a pad takes depends on the pad (see _accepts):
## a pad MADE for a Dreamcast has no business seating an Xbox's unit.
##
## Everything else about a slot is asked of whatever is seated, by method, so a
## Memory Unit needs no more than this: it answers slot_option_value() with
## "None", which is what a Dreamcast should be told about it, and the Xbox finds
## it through get_device() like anything else (XboxStorage).
const XBOX_SLOT_GROUP := &"xbox_slot_device"
const XBOX_SYSTEMID := "xbox"

## The console whose pads have these. A pad made for some other console, with a
## shell and a systemid of its own, has none.
const HOST_SYSTEMID := "dreamcast"

## Where the two sockets sit on the primitive pad, in its local space.
##
## A seat is a whole TRANSFORM rather than a position, because the card bakes in
## no insertion offset of its own: its grab point is the identity at the body
## centre, so the seat is the entire seating geometry. The card's axes are +Y the
## 80 mm length with the connector on that end, and +Z the face carrying the
## screen (see vmu_card.tscn).
##
## They slot into the pad's TOP EDGE, flat and in the shell's own plane, which is
## where a Dreamcast carries them. The card's +Y goes to the pad's +Z and its +Z
## to the pad's +Y — a half turn about the axis between the two, which sends the
## connector into the shell, turns the screen upward and flips X along with them.
##
## z=-73 is measured off the CONNECTOR rather than the body. The connector spans
## the card's own y=39..46, so its tip lands 5 mm inside the rear face at -27 and
## the body's end stops at -33, a millimetre clear of the shell. So the black
## connector is the only part that goes in, and it goes most of the way.
##
## y=0 puts the card on the shell's mid-plane, inside its 26 mm thickness, so it
## reads as slotted into the edge rather than resting on top of it.
##
## x=-24.5 and +24.5 straddle the cable, which leaves the middle of that same
## face at x=0 (see CableAttachPoint). The cards clear it by 1 mm each, so slot 1
## is the one left of the wire and slot 2 the one right of it, and neither covers
## it.
##
## PLACEHOLDER GEOMETRY all the same, and deliberately labeled as such: the
## Dreamcast wears the primitive box, so there is no measured shell to seat these
## against. If a Dreamcast pad shell is ever authored, measure the seats then and
## author them as markers, the way a host with a scene does below.
const PAD_SEATS: Array[Transform3D] = [
	Transform3D(Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0),
		Vector3(-0.0245, 0.0, -0.073)),
	Transform3D(Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0),
		Vector3(0.0245, 0.0, -0.073)),
]

const GRAB_DISTANCE := 0.05

var _owner: Node = null
var _on_change: Callable = Callable()
var _zones: Array[XRToolsSnapZone] = []
var _seats: Array[Transform3D] = []
var _cards: Array = []


## Bind to a host, and build its sockets if it is one that has them.
func attach(owner: Node, on_change: Callable = Callable()) -> void:
	_owner = owner
	_on_change = on_change
	_seats = authored_seats(owner)
	if _seats.is_empty():
		_seats = PAD_SEATS.duplicate()
	if hosts_slots(owner):
		_build()


## Whether a host carries these sockets at all.
##
## A host that authors seats in its scene does, whatever it is: the pad receiver
## is the one such host. Otherwise it is the primitive pad, whose systemid is
## empty because it stands in for every console, or a pad made for a Dreamcast. A
## NES or N64 pad has its own shell and its own systemid and no VMU slot.
static func hosts_slots(owner: Node) -> bool:
	if not is_instance_valid(owner):
		return false
	if not authored_seats(owner).is_empty():
		return true
	# A Dreamcast controller Sega gave no slot (ConsoleController: the fishing rod).
	if "no_vmu_slots" in owner and owner.get("no_vmu_slots"):
		return false
	var sid := str(owner.get("systemid")) if "systemid" in owner else ""
	return sid.is_empty() or sid == HOST_SYSTEMID or sid == XBOX_SYSTEMID


## The seats a host's SCENE authors, as "VmuSeat1", "VmuSeat2", ... taken in
## order until one is missing.
##
## The primitive pad has no scene, which is the whole reason PAD_SEATS exists; a
## host that does have one authors its seats there instead, so the numbers sit
## beside the geometry they were measured against rather than in a script that
## cannot see it. The slot COUNT comes from the same place, which is why a host
## with fewer than two needs nothing here: a Light Gun, Twin Stick, Ascii Stick
## and Racing Controller each create only [0] on real hardware, and this counts
## markers rather than assuming a pair.
static func authored_seats(owner: Node) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	if not is_instance_valid(owner):
		return out
	var seat := owner.get_node_or_null(NodePath("VmuSeat1")) as Node3D
	while seat != null:
		out.append(seat.transform)
		seat = owner.get_node_or_null(
			NodePath("VmuSeat%d" % (out.size() + 1))) as Node3D
	return out


func has_ports() -> bool:
	return not _zones.is_empty()


func slot_count() -> int:
	return _zones.size()


func _build() -> void:
	if not is_instance_valid(_owner):
		return
	for slot in range(_seats.size()):
		var zone := SNAP_ZONE_SCENE.instantiate() as XRToolsSnapZone
		zone.name = "VmuSlot%d" % (slot + 1)
		zone.snap_require = "controller_plug"
		zone.snap_filter = _accepts
		zone.grab_distance = GRAB_DISTANCE
		_owner.add_child(zone)
		# The whole transform, not the position: a seat says which way up the
		# card goes in as well as where, and a dongle's is a half turn from a
		# pad's.
		(zone as Node3D).transform = _seats[slot]
		zone.has_picked_up.connect(_on_seated.bind(slot))
		zone.has_dropped.connect(_on_removed.bind(slot))
		# A card stands out of the pad's top and rides frozen: the pad carries it.
		if _owner is CollisionObject3D:
			SeatedCollision.follow(_owner as CollisionObject3D, zone)
		_zones.append(zone)
	_cards.resize(_seats.size())
	_cards.fill(null)


## The systemid sentinel is what narrows a socket that would otherwise take any
## cable plug in the room to this one object.
##
## A pad made for one console takes that console's devices. The primitive pad
## and the dongle stand in for every console's, and take either.
func _accepts(obj: Node3D) -> bool:
	if obj == null:
		return false
	var sid := str(_owner.get("systemid")) if is_instance_valid(_owner) and "systemid" in _owner else ""
	if obj.is_in_group(SLOT_GROUP):
		return sid != XBOX_SYSTEMID
	if obj.is_in_group(XBOX_SLOT_GROUP):
		return sid != HOST_SYSTEMID
	return false


func _on_seated(obj: Node3D, slot: int) -> void:
	if slot < 0 or slot >= _cards.size():
		return
	# Whatever it is, not `as VmuCard`: a Jump Pack is not one, and the cast
	# turned it into null -- a seated pack that the port believed was an empty
	# slot, so flycast was told "None" and no rumble device was ever created.
	_cards[slot] = obj
	if _cards[slot] != null:
		if _owner is CollisionObject3D:
			(_owner as CollisionObject3D).add_collision_exception_with(obj)
		# It cannot work out which slot took it, or reach the machine on the far
		# side of this pad, so it is told. Only slot 1 drives a screen.
		_cards[slot].seated_in(_owner, slot)
	announce()


## has_dropped carries no argument, so this hears that a slot emptied, not what
## left. Which is enough — a slot holds one thing and _cards[slot] is it.
func _on_removed(slot: int) -> void:
	if slot < 0 or slot >= _cards.size():
		return
	if is_instance_valid(_cards[slot]):
		if _owner is CollisionObject3D:
			(_owner as CollisionObject3D).remove_collision_exception_with(_cards[slot])
		# Back to a dark panel: a card in a hand shows nothing.
		_cards[slot].unseated()
	_cards[slot] = null
	announce()


## Tell the machine what is in the slots now.
##
## MEASURED: flycast does not re-create its maple devices when the per-slot
## option changes at runtime, so this cannot take effect on a hand movement. The
## system records it and applies it at the next content start; see
## DevTools/cores/vmu_slot_probe for the measurement and why the obvious probe for
## it proves nothing.
func announce(system: Node = null) -> void:
	var sys: Node = system
	if sys == null and _owner != null and _owner.has_method("get_connected_system"):
		sys = _owner.call("get_connected_system")
	if is_instance_valid(sys) and sys.has_method("reapply_vmu"):
		sys.call("reapply_vmu", _owner)
	if _on_change.is_valid():
		_on_change.call()


## The CARD in one slot, or null -- including when that slot holds a Jump Pack,
## which is not a card and has no image, no icons and no panel. Callers asking
## this want somewhere to read saves from.
func get_card(slot: int) -> VmuCard:
	return get_device(slot) as VmuCard


## Whatever is in one slot, card or pack, or null.
func get_device(slot: int) -> Node3D:
	if slot < 0 or slot >= _cards.size():
		return null
	return _cards[slot] if is_instance_valid(_cards[slot]) else null


## Put a card or a pack back into a slot after a load.
##
## Node3D rather than VmuCard: a Jump Pack goes in the same sockets and is not
## one, and a signature that says VmuCard refuses it at PARSE time -- which is a
## broken build rather than a bug you find in the room.
func restore_card(device: Node3D, slot: int) -> void:
	if slot < 0 or slot >= _zones.size() or not is_instance_valid(device):
		return
	_zones[slot].pick_up_object(device)


## What flycast's `reicast_device_port<N>_slot<S>` should be set to.
##
## "" means this pad has no slots AT ALL, which is not the same as an empty one:
## flycast fits a VMU to every port's slot 1 by default, and answering "None" for
## a pad that cannot take one would quietly pull out a card the player has been
## saving to. "None" must mean genuinely absent rather than a blank card, or a
## game offers to format something instead of saying no card is present.
func slot_option_value(slot: int) -> String:
	if slot < 0 or slot >= _zones.size():
		return ""
	var device := get_device(slot)
	if device == null:
		return "None"
	# Asked of whatever is seated, so a card answers "VMU" and a pack answers
	# "Purupuru" without this having to know which it is holding.
	return str(device.call("slot_option_value"))


## A microphone seated in one of these slots (a Dreamcast HKT-7200), or null.
## Shared by every host so the walk is written once; each host forwards it as
## seated_microphone() -- see the protocol in this file's header.
func seated_microphone() -> Node3D:
	for slot in slot_count():
		var device := get_device(slot)
		if device != null and device.has_method("microphone_position"):
			return device
	return null


## Hand a port's rumble to whatever in these slots shows it: a Jump Pack shakes
## its shell while its motor runs. Asked by method, as slot_option_value is, so
## a card (which has no motor) is passed over without this knowing what it is.
## The hand's haptics are the host's own (set_rumble on the pad); this is only
## what the pack in it looks like meanwhile.
func set_rumble(weak: float, strong: float) -> void:
	for slot in slot_count():
		var device := get_device(slot)
		if device != null and device.has_method("set_rumble_level"):
			device.call("set_rumble_level", weak, strong)
