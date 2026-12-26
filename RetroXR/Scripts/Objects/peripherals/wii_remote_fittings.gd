## WiiRemoteFittings — what goes ON a Wii Remote and works nothing: a wrist strap on its
## tail (WiiWristStrap) and a jacket over its body (WiiRemoteJacket).
##
## A node of the remote's named "Fittings", made by Wiimote._ready. It has the two seats
## and the few things a jacket changes about the remote: the battery cover shut under it,
## SYNC reached only through a hole, a MotionPlus kept in or out of the socket, and no
## shell (WiiRemoteShell) while one is on.
##
## Both seats are in ScenePersistence.MOD_ZONE_GROUP, so what is in one is saved by its own
## entry ("attached"): a remote with neither saves exactly as it did.
class_name WiiRemoteFittings
extends Node3D

const NODE_NAME := "Fittings"
## Named in saves: never renamed.
const STRAP_SEAT := "StrapSeat"
const JACKET_SEAT := "JacketSeat"

const SNAP_ZONE_SCENE := preload("res://addons/godot-xr-tools/objects/snap_zone.tscn")

## The strap's own origin on the remote: the modeled remote's StrapAnchor (where the hole
## through the tail is), less the strap's RemoteAnchor.
const STRAP_AT := Vector3(0.0, -0.00911, 0.070853)
## How near a hand's fist must come to the lock and the slide to take a strap off.
const STRAP_REACH := 0.025
## A jacket is pulled off by its nose, and only there: anywhere else the hand is taking the
## remote. In the seat's frame (the remote's grab point).
const NOSE_CORE := AABB(Vector3(-0.027, -0.019, -0.098), Vector3(0.054, 0.042, 0.01))
const NOSE_REACH := AABB(Vector3(-0.05, -0.05, -0.17), Vector3(0.1, 0.1, 0.075))
## A jacketed remote is pointed at by the jacket's sides too, up to under the remote's face:
## its buttons stand over that.
const JACKET_POINTER := AABB(Vector3(-0.0245, -0.019, -0.072), Vector3(0.049, 0.031, 0.148))

var _remote: Wiimote = null
var _strap_seat: XRToolsSnapZone = null
var _jacket_seat: XRToolsSnapZone = null
var _jacket_pointer: CollisionShape3D = null
## The dongle a long jacket holds in, given back its own `enabled` when the jacket goes.
var _kept_in: MotionPlus = null


static func on(remote: Wiimote) -> WiiRemoteFittings:
	var it := WiiRemoteFittings.new()
	it.name = NODE_NAME
	it._remote = remote
	remote.add_child(it)
	return it


func _ready() -> void:
	_strap_seat = _seat(STRAP_SEAT, WiiWristStrap.GROUP, STRAP_AT, 0.04)
	_strap_seat.reach_gate = func(_hand: Vector3) -> bool: return not _remote_in_use()
	_strap_seat.has_picked_up.connect(_on_strap_on)
	_strap_seat.has_dropped.connect(_on_strap_off)
	_jacket_seat = _seat(JACKET_SEAT, WiiRemoteJacket.GROUP, WiiRemoteJacket.GRAB_ON_REMOTE, 0.07)
	_jacket_seat.snap_filter = _takes_jacket
	_jacket_seat.reach_core = NOSE_CORE
	_jacket_seat.reach_box = NOSE_REACH
	_jacket_seat.has_picked_up.connect(_on_jacket_on)
	_jacket_seat.has_dropped.connect(_on_jacket_off)
	SeatedCollision.follow(_remote, _jacket_seat)
	_remote.grabbed.connect(func(_what: Node3D, _by: Node3D) -> void: look_again())
	_remote.released.connect(func(_what: Node3D, _by: Node3D) -> void: look_again())
	_remote.dropped.connect(func(_what: Node3D) -> void: look_again())


func _seat(seat_name: String, group: String, at: Vector3, grab: float) -> XRToolsSnapZone:
	var zone := SNAP_ZONE_SCENE.instantiate() as XRToolsSnapZone
	zone.name = seat_name
	zone.snap_require = group
	zone.grab_distance = grab
	zone.position = at
	zone.add_to_group(ScenePersistence.MOD_ZONE_GROUP)
	add_child(zone)
	return zone


func _remote_in_use() -> bool:
	return _remote.is_picked_up() or is_instance_valid(_remote.ray_holder)


## Who holds the remote, what it lies in or what is on it changed.
func look_again() -> void:
	var it := strap()
	if it != null:
		it.look_again()


func strap() -> WiiWristStrap:
	return _strap_seat.picked_up_object as WiiWristStrap if is_instance_valid(_strap_seat.picked_up_object) else null


func jacket() -> WiiRemoteJacket:
	return _jacket_seat.picked_up_object as WiiRemoteJacket if is_instance_valid(_jacket_seat.picked_up_object) else null


# ── The strap ─────────────────────────────────────────────────────────────────

func _on_strap_on(what: Node3D) -> void:
	(what as WiiWristStrap).seated_on(_remote, _strap_seat)
	print("[WiiFittings] %s: strap %s on" % [_remote.name, what.name])


func _on_strap_off() -> void:
	print("[WiiFittings] %s: strap off" % _remote.name)


## Where the strap's lock and slide are now, in the seat's frame: what a hand takes hold of.
func strap_moved(where: AABB) -> void:
	_strap_seat.reach_core = where
	_strap_seat.reach_box = where.grow(STRAP_REACH)


# ── The jacket ────────────────────────────────────────────────────────────────

## A bare remote takes the short jackets, one with a MotionPlus in it the long one. Neither
## goes on in a wheel or a gun.
func _takes_jacket(what: Node3D) -> bool:
	var it := what as WiiRemoteJacket
	return it != null and _remote.get_carrier() == null \
		and it.for_motion_plus == (_remote.get_motion_plus() != null)


## Whether the expansion socket takes `what` with what is on the remote now: no MotionPlus
## goes in behind a jacket, or in a wheel or a gun (Wiimote._accepts_extension).
func lets_in(what: Node3D) -> bool:
	return not (what is MotionPlus and (jacket() != null or _remote.get_carrier() != null))


## Whether a finger can get to SYNC, the battery cover being off.
func sync_reachable() -> bool:
	var it := jacket()
	return it == null or it.sync_hole


func _on_jacket_on(what: Node3D) -> void:
	var it := what as WiiRemoteJacket
	it.set_worn(true)
	if _jacket_pointer == null:
		_jacket_pointer = CollisionShape3D.new()
		_jacket_pointer.name = "Jacket"
		var shape := BoxShape3D.new()
		shape.size = JACKET_POINTER.size
		_jacket_pointer.shape = shape
		var area := _remote.get_node(^"PointerArea") as Node3D
		area.add_child(_jacket_pointer)
		_jacket_pointer.position = area.transform.affine_inverse() * JACKET_POINTER.get_center()
	_jacket_pointer.disabled = false
	print("[WiiFittings] %s: jacket %s on" % [_remote.name, what.name])
	refresh()


func _on_jacket_off() -> void:
	_jacket_pointer.disabled = true
	print("[WiiFittings] %s: jacket off" % _remote.name)
	refresh()


## What a jacket shuts, set for the jacket there is now. Also the remote's to call when its
## socket fills or empties and when a shell takes it: a saved room's dongle and its jacket
## come back in either order.
func refresh() -> void:
	look_again()
	var it := jacket()
	var keep: MotionPlus = _remote.get_motion_plus() if it != null else null
	if is_instance_valid(_kept_in) and _kept_in != keep:
		_kept_in.enabled = true
	_kept_in = keep
	if keep != null:
		keep.enabled = false
	(_remote.get_node(^"ExpansionPort") as XRToolsSnapZone).enabled = keep == null
	_remote.fittings_changed()
