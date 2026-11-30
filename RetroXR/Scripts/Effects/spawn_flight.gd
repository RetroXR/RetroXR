## SpawnFlight — what was standing in a menu tile flies out to the object it made.
##
## A tile's thing (MenuTileStage) is a copy of the object's meshes at the tile's
## size: no script and no body, so it cannot become the object, and a body is
## never scaled. So the copy is what travels: out of its box, growing or
## shrinking to the object's true size on the way, to wherever the object is at
## each frame (a hand moves). The object itself is in place from the start, in
## the hand that pressed, and is not drawn until the copy has reached it; then
## the copy is freed. The two are the same meshes, so the swap is not seen.
class_name SpawnFlight
extends Node3D

const DURATION := 0.32

## The object is drawn again: the copy has reached it, or the flight was cut short.
signal landed

## object (instance id) -> the flight on its way to it.
static var _flights: Dictionary = {}


## The flight on its way to `target`, or null: what is made for a thing once it
## is there (a case's discs) waits for `landed`.
static func to(target: Node) -> SpawnFlight:
	var flight := _flights.get(target.get_instance_id()) as SpawnFlight if is_instance_valid(target) else null
	return flight if is_instance_valid(flight) else null

var _thing: Node3D = null
var _target: Node3D = null
var _toward: Node3D = null
## From the part flown toward back to the thing's root (see start).
var _unrest := Transform3D.IDENTITY
var _from := Transform3D.IDENTITY
var _to := Transform3D.IDENTITY
var _began := 0
var _target_id := 0
var _done := false


## Where the copy stands `t` (0..1) of the way from its tile to the object:
## away at once and eased to rest, its place, its turn and its size together.
static func pose_at(from: Transform3D, to: Transform3D, t: float) -> Transform3D:
	var k := 1.0 - pow(1.0 - clampf(t, 0.0, 1.0), 3.0)
	return from.interpolate_with(to, k)


## Fly `thing` (out of the tree, as MenuTileStage.take_pressed gave it) from
## `from` in the room to `target`, which is hidden until it arrives. `toward` is
## the part of it the flight ends at, when that is not the thing's own origin: a
## cable is a root holding its plugs, the hand takes one plug and the rest hangs
## under it, and the root stays where the spawn began. Flown to the root, a
## cable's copy went off to a spot by the menu while the cable was in the hand.
## `toward_rest` is where that part stands in the thing as it was made (the
## part's transform in the root's frame): the copy is of the WHOLE thing, so it
## is flown to where its root must be for that part of it to meet the real one.
## Flown with its root ON the part, it landed off to one side by the part's
## offset and jumped to its place when the object was drawn.
static func start(thing: Node3D, from: Transform3D, target: Node3D, toward: Node3D = null,
		toward_rest: Transform3D = Transform3D.IDENTITY) -> SpawnFlight:
	if not is_instance_valid(thing):
		return null
	if not is_instance_valid(target) or not target.is_inside_tree():
		print("[SpawnMenu] flight: nothing to fly to, the tile's thing is freed")
		thing.queue_free()
		return null
	var flight := SpawnFlight.new()
	flight.name = "SpawnFlight"
	flight._thing = thing
	flight._target = target
	flight._toward = toward if is_instance_valid(toward) and toward.is_inside_tree() else target
	flight._unrest = toward_rest.affine_inverse() if flight._toward != target else Transform3D.IDENTITY
	flight._from = from
	flight._to = flight._toward.global_transform * flight._unrest
	# Moved each drawn frame to where the object is drawn, not eased between ticks.
	flight.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# After the hands have moved what they hold this frame.
	flight.process_priority = 1000
	target.get_tree().current_scene.add_child(flight)
	# In the room's light from the moment it leaves, as the object it becomes is:
	# under the menu's own light as well it flew out washed white and landed dark.
	var parts: Array[Node] = [thing]
	parts.append_array(thing.find_children("*", "VisualInstance3D", true, false))
	for part: Node in parts:
		if part is VisualInstance3D:
			(part as VisualInstance3D).layers &= ~MenuTileStage.LIGHT_LAYER
	flight.add_child(thing)
	thing.global_transform = from
	thing.visible = true
	target.visible = false
	flight._began = Time.get_ticks_msec()
	flight._target_id = target.get_instance_id()
	_flights[flight._target_id] = flight
	print("[SpawnMenu] flight: %s leaves its tile for %s, %.2f m, size x%.2f" % [thing.name,
		target.name if flight._toward == target else "%s's %s" % [target.name, flight._toward.name],
		from.origin.distance_to(flight._to.origin), 1.0 / maxf(from.basis.get_scale().x, 0.0001)])
	return flight


## How far the flight has got, in seconds of frames drawn.
var _age := 0.0


func _process(delta: float) -> void:
	if is_instance_valid(_toward) and _toward.is_inside_tree():
		_to = _toward.get_global_transform_interpolated() * _unrest
	_age += delta
	var t := _age / DURATION
	if is_instance_valid(_thing):
		_thing.global_transform = pose_at(_from, _to, t)
	if t >= 1.0:
		_land()


func _land() -> void:
	set_process(false)
	_finish()
	print("[SpawnMenu] flight: landed in %d ms%s" % [Time.get_ticks_msec() - _began,
		"" if is_instance_valid(_target) else " (the object was gone first)"])
	queue_free()


## Gone before it landed (the room changed): the object is not left undrawn.
func _exit_tree() -> void:
	_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	_flights.erase(_target_id)
	if is_instance_valid(_target) and not _target.is_queued_for_deletion():
		_target.visible = true
	landed.emit()
