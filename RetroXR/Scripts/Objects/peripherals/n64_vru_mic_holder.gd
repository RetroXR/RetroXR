## N64VruMicHolder — a holder for the Voice Recognition Unit's microphone (NUS-021): NUS-025, the tray that goes over
## an N64 controller's middle grip with a socket on top that the microphone stands in, or NUS-022, the band worn round
## the neck with a clip on its chest piece that the microphone lies in.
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
