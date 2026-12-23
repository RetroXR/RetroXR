## HingeDrawer — a DeckDrawer whose model has no animation: the door is a part of its own on every level, its origin on
## the hinge, turned about its own X by code (the boomboxes' cassette doors).
class_name HingeDrawer
extends DeckDrawer

## The model's moving part, and how far it swings open (degrees about its X).
var door_part := ""
var open_deg := 30.0
## How long it takes, each way.
var swing_s := 0.45

# The part on every level, and how it stands shut.
var _rests: Dictionary = {}


func setup() -> void:
	for p in model.parts(door_part):
		_rests[p] = p.transform
	super()


## How far open it stands now, 0 to 1.
func opened() -> float:
	for p: Node3D in _rests:
		return ((_rests[p] as Transform3D).basis.inverse() * p.transform.basis).get_euler().x / deg_to_rad(open_deg)
	return 0.0


func _has(_which: String) -> bool:
	return not _rests.is_empty()


func _length(_which: String) -> float:
	return swing_s


func _pose(which: String, t: float) -> void:
	var f := smoothstep(0.0, 1.0, t / swing_s)
	if which == "Close":
		f = 1.0 - f
	for p: Node3D in _rests:
		p.transform = (_rests[p] as Transform3D) * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(open_deg) * f), Vector3.ZERO)
