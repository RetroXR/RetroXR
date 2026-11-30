## N64VruMicHolder — a holder for the Voice Recognition Unit's microphone (NUS-021): NUS-025, the tray strapped to the
## back of an N64 controller's top-center hump with a channel on its face that the microphone lies in, standing up past
## the controller's top edge, or NUS-022, the band worn round the neck with a clip on its chest piece that the
## microphone lies in.
##
## A pickable with one snap zone, MicSeat, that takes the microphone and nothing else (N64VruMic.GROUP). Put the
## microphone to it and let go, and it stays there, going with the holder, until it is taken out. Which unit's
## microphone it holds is saved here, as a reference to that unit: the microphone has no entry of its own, and rides
## with its unit's cord.
##
## The two scenes are stand-ins with this one script: boxes and cylinders the size of the real holders
## (RetroXR-models nintendo/n64/vru-mic-holder), all under StandIn so a mod's model can take their place.
class_name N64VruMicHolder
extends XRToolsPickable

## "controller" (NUS-025) or "neck" (NUS-022).
@export var kind := "controller"

## The snap zone on the back of an N64 controller's top-center hump that takes NUS-025 (n64_controller.tscn): its
## straps go round the hump the expansion port is in, so it goes on only while the port is empty.
const MOUNT := &"MicHolderMount"

## The controller this is fitted to, or null.
var mounted_on: Node3D = null

## A unit whose microphone a load put here, kept until its cord has grown the microphone.
var _pending_unit: N64Vru = null

@onready var _seat: XRToolsSnapZone = $MicSeat


func _ready() -> void:
	super._ready()
	add_to_group("spawned")
	_seat.snap_require = String(N64VruMic.GROUP)


## The microphone in the seat, or null.
func held_mic() -> N64VruMic:
	return _seat.picked_up_object as N64VruMic if is_instance_valid(_seat) else null


## The unit whose microphone this holds, or null: what a save records.
func held_unit() -> N64Vru:
	var mic := held_mic()
	return mic.get_unit() if mic != null else null


## Put `unit`'s microphone in the seat after a load. A unit grows its microphone a frame after it is ready, so it is
## waited for rather than assumed.
func restore_mic(unit: N64Vru) -> void:
	_pending_unit = unit
	for attempt in 60:
		if not is_instance_valid(self) or not is_instance_valid(_pending_unit):
			return
		var mic := _pending_unit.get_mic()
		if mic != null and is_inside_tree() and mic.is_inside_tree():
			_pending_unit = null
			_seat.pick_up_object(mic)
			return
		await get_tree().process_frame
	_pending_unit = null


## Put this on `pad`'s hump after a load.
func restore_mount(pad: Node3D) -> void:
	var zone := pad.get_node_or_null(NodePath(String(MOUNT))) as XRToolsSnapZone if is_instance_valid(pad) else null
	if zone != null:
		zone.pick_up_object(self)


## Make `pad`'s MicHolderMount take NUS-025, and only while its expansion port is empty (and the port no pak while the
## holder is on): the holder is strapped round it. Seated,
## the holder is frozen and collides with nothing, so the pad carries its shapes (SeatedCollision), as it does a pak's.
static func bind_mount(pad: PhysicsBody3D) -> void:
	var zone := pad.get_node_or_null(NodePath(String(MOUNT))) as XRToolsSnapZone
	if zone == null:
		return
	zone.snap_filter = func(obj: Node3D) -> bool:
		var holder := obj as N64VruMicHolder
		return holder != null and holder.kind == "controller" and not (pad.has_method("get_pak") and pad.call("get_pak") != null)
	# And the expansion port takes no pak while the holder covers it.
	var port := pad.get_node_or_null("ExpansionPort") as XRToolsSnapZone
	if port != null:
		var takes: Callable = port.snap_filter
		port.snap_filter = func(obj: Node3D) -> bool:
			return zone.picked_up_object == null and (not takes.is_valid() or takes.call(obj))
	zone.has_picked_up.connect(func(obj: Node3D) -> void:
		var holder := obj as N64VruMicHolder
		if holder == null:
			return
		holder.mounted_on = pad
		pad.add_collision_exception_with(holder)
		SeatedCollision.lend(pad, holder, zone))
	zone.has_dropped.connect(func() -> void:
		for holder: Node in pad.get_collision_exceptions():
			if holder is N64VruMicHolder and (holder as N64VruMicHolder).mounted_on == pad:
				(holder as N64VruMicHolder).mounted_on = null
				pad.remove_collision_exception_with(holder as PhysicsBody3D)
		SeatedCollision.withdraw_zone(pad, zone))
