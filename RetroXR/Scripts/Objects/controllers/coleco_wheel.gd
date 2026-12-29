## ColecoWheel -- the ColecoVision's Expansion Module #2: a steering wheel with no stops, and its gas pedal.
##
## The pedal is a body of its own (ColecoPedal) on a cord to the jack in front. It comes in its well and is lifted out
## to the floor; the hand controller, which stays in port 2, then goes in the well as the gear shift. The pedal is a
## switch on the left fire button's line, so B, or the trigger of a hand on the wheel, is the gas too.
##
## A model: the pedal under `PedalPivot` (PedalBase, PedalCapPivot, PedalCordExit), `PedalJackAnchor` and `WellAnchor`.
class_name ColecoWheel
extends ConsoleController

const PEDAL_SCENE := "res://Scenes/Objects/controllers/coleco_pedal.tscn"
const SNAP_ZONE := "res://addons/godot-xr-tools/objects/snap_zone.tscn"
## The hand controller's group (the mod that makes one adds it), its key pad's middle from its own (mm; the well
## anchors mark that), and the well's slope.
const PAD_GROUP := "colecovision_pad"
const PAD_KEYS := Vector3(0.0, 9.85, 35.3)
const WELL_UP := Vector3(0.0, 0.8969, 0.4422)
## The real cord's length is not known.
const PEDAL_CORD := 1.5

var _pedal: ColecoPedal = null
var _pedal_part: Node3D = null
var _well := Transform3D.IDENTITY
var _pedal_zone: XRToolsSnapZone = null
var _pad_zone: XRToolsSnapZone = null
var _pedal_cable: Node3D = null
var _pose := {}


func _build() -> void:
	super._build()
	_pedal_part = _part("Pedal")
	if _pedal_part == null:
		push_warning("[ColecoWheel] the model has no PedalPivot")
		return
	_well = _frame_of(_pedal_part)
	_pedal_part.owner = null
	_pedal_part.get_parent().remove_child(_pedal_part)


func _ready() -> void:
	super._ready()
	if _pedal_part == null:
		return
	_pedal = (load(PEDAL_SCENE) as PackedScene).instantiate() as ColecoPedal
	_pedal.take(_pedal_part)
	_pedal_zone = _zone("PedalWell", _well * _pedal_part.transform.affine_inverse())
	_pedal_zone.snap_require = ColecoPedal.GROUP
	_pedal_zone.snap_filter = func(obj: Node3D) -> bool: return obj == _pedal and not is_instance_valid(_pad_zone.picked_up_object)
	var anchor := _part("WellAnchor")
	var at := _frame_of(anchor).origin if anchor != null else _well.origin
	_pad_zone = _zone("ShiftWell", pad_seat(Basis(Vector3.RIGHT, WELL_UP, Vector3.RIGHT.cross(WELL_UP)), at))
	_pad_zone.add_to_group(ScenePersistence.MOD_ZONE_GROUP)
	_pad_zone.snap_require = PAD_GROUP
	_pad_zone.snap_filter = func(_obj: Node3D) -> bool: return not pedal_in_well()
	_set_out_pedal.call_deferred()


## Where a hand controller turned by `turn` has its key pad's middle at `keys`.
static func pad_seat(turn: Basis, keys: Vector3) -> Transform3D:
	return Transform3D(turn, keys - turn * PAD_KEYS * MM)


func _zone(called: String, at: Transform3D) -> XRToolsSnapZone:
	var zone := (load(SNAP_ZONE) as PackedScene).instantiate() as XRToolsSnapZone
	zone.name = called
	zone.grab_distance = 0.08
	zone.transform = at
	add_child(zone)
	return zone


func pedal() -> ColecoPedal:
	return _pedal if is_instance_valid(_pedal) else null


func pedal_in_well() -> bool:
	return is_instance_valid(_pedal) and _pedal_zone.picked_up_object == _pedal


func _set_out_pedal() -> void:
	if not is_inside_tree() or _pedal.is_inside_tree():
		return
	get_parent().add_child(_pedal)
	_pedal.global_transform = _pedal_zone.global_transform
	_pedal.add_collision_exception_with(self)
	_run_cord()
	if _pose.is_empty() or bool(_pose.get("seated", true)):
		_pedal_zone.pick_up_object(_pedal)
	else:
		_place_pedal()


func _run_cord() -> void:
	var from := _pedal.find_child("PedalCordExit", true, false) as Node3D
	var to := _part("PedalJackAnchor")
	if from == null or to == null:
		push_warning("[ColecoWheel] no PedalCordExit or PedalJackAnchor: the pedal has no cord")
		return
	_pedal_cable = SecondLead.CABLE.instantiate()
	# The plug goes before the cord enters the room, where it would hook itself up to hands.
	var own := _pedal_cable.get_node("ControllerPlug")
	_pedal_cable.remove_child(own)
	own.free()
	get_tree().current_scene.add_child(_pedal_cable)
	var rope := _pedal_cable.get_node("VerletRope") as VerletRope
	rope.start_node = from
	rope.end_node = to
	rope.end_anchor_offset = Vector3.ZERO
	rope.start_exit_axis = Vector3.FORWARD
	rope.end_exit_axis = Vector3.BACK
	rope.rope_color = CORD
	CaptiveCord.resize(rope, PEDAL_CORD)
	rope._init_points()


## Saved with this one: in the well, or where it stands.
func pedal_pose() -> Dictionary:
	if not is_instance_valid(_pedal) or not _pedal.is_inside_tree():
		return _pose
	var at := _pedal.global_position
	var r := _pedal.global_rotation_degrees
	return {"seated": pedal_in_well(), "position": [at.x, at.y, at.z], "rotation": [r.x, r.y, r.z]}


func restore_pedal(pose: Dictionary) -> void:
	_pose = pose
	if is_instance_valid(_pedal) and _pedal.is_inside_tree() and not bool(pose.get("seated", true)):
		if pedal_in_well():
			_pedal_zone.drop_object()
		_place_pedal()


func _place_pedal() -> void:
	var at: Array = _pose.get("position", [])
	var r: Array = _pose.get("rotation", [])
	if at.size() == 3 and r.size() == 3:
		_pedal.global_position = Vector3(at[0], at[1], at[2])
		_pedal.global_rotation_degrees = Vector3(r[0], r[1], r[2])


func _map(btn: int, l: Vector2, r: Vector2) -> Dictionary:
	var out := super._map(btn, l, r)
	if pedal() != null and _pedal.is_inside_tree() and _pedal.pressed():
		out["btn"] = int(out["btn"]) | (1 << _B)
	return out


func _animate(delta: float) -> void:
	super._animate(delta)
	if pedal() != null:
		_pedal.pose((_cur_btn >> _B) & 1 == 1 or _pedal.pressed(), delta)


func _exit_tree() -> void:
	super._exit_tree()
	for n: Variant in [_pedal, _pedal_cable]:
		if is_instance_valid(n) and not (n as Node).is_queued_for_deletion():
			(n as Node).queue_free()
