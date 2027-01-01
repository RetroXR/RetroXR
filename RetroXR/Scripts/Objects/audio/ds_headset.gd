## The Nintendo DS Headset (NTR-019), a primitive stand-in: a speaker for one ear on a ring behind it, a microphone on an
## arm to the mouth, and a cord to a 3.5 mm plug. A WornHeadset, so it plays, wears and saves as the RETRO XR headphones do.
##
## In a machine's headphone jack it is also where that machine hears from (RetroSystem.microphone_position): worn, the
## player's voice is at full level however far off the DS lies. The sound is the same microphone either way.
##
## Body's frame is the model's (RetroXR-models nintendo/ds/headset): the speaker's middle at the origin, +Z away from the
## ear, +Y up, the microphone forward along -X. Worn it is on the left ear.
class_name DsHeadset
extends WornHeadset

## The speaker's inner face against the left ear: the ears' middle is 9 cm behind the eyes and 2 cm under them, as
## Headphones has it, and an ear 7.8 cm to the side. The body's +Z goes left and its -X forward.
const WORN_OFFSET := Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)), Vector3(-0.0855, -0.02, 0.09))
const EAR := Vector3(0.0, 0.0, -0.0075)

@onready var _mouth: Node3D = $Body/Model/MouthAnchor


func _init() -> void:
	log_tag = "DsHeadset"
	cord_colors = PackedColorArray([Color(0.92, 0.92, 0.915)])


func _ready() -> void:
	super._ready()
	_body.display_name = "DS Headset"
	for plug: RcaPlug in _end_plugs(End.B):
		plug.set("display_name", "DS Headset")
	print("[DsHeadset] %s: ready" % name)


## One ear: both channels play there.
func _ear_points() -> PackedVector3Array:
	return PackedVector3Array([EAR, EAR])


func _worn_offset() -> Transform3D:
	return WORN_OFFSET


## The microphone's end.
func microphone_position() -> Vector3:
	return _mouth.global_position
