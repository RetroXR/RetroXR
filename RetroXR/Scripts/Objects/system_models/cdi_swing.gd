## CdiSwing -- a lid, a door or a display of a CD-i player on its hinge.
##
## A hidden frame stands on the real hinge line and the grab turns that, 0 (shut) to `open_deg`; the
## part follows it. `way` is the sign of the part's own turn about X as it opens. A sprung one
## (SPRUNG) flies open when its button lets it go and latches when pushed home; any other stays
## where a hand leaves it. Its angle is in the room's save with every other control's.
class_name CdiSwing
extends Node3D

signal swung(degrees: float)

const TIME := 0.35

var part: Node3D = null
var open_deg := 60.0
var way := -1.0
var hinge: VRHinge = null

var _part_rest := Basis.IDENTITY
var _shown := 0.0
var _tween: Tween = null


## Hang `part` (a pivot, its origin on the hinge line) under `model`. `grab` is the box a hand takes
## hold of, in the part's frame.
static func hang(model: Node3D, part: Node3D, called: String, open_deg: float, way: float, sprung: bool, grab: AABB) -> CdiSwing:
	var s := CdiSwing.new()
	s.name = called + "Swing"
	s.part = part
	s.open_deg = open_deg
	s.way = way
	s._part_rest = part.transform.basis
	model.add_child(s)
	s.transform = Transform3D(Basis(Vector3.UP, PI) if way < 0.0 else Basis.IDENTITY, model.to_local(part.global_position))
	var h: VRHinge = VRSpringLatchedHinge.new() if sprung else VRHinge.new()
	h.name = called + "Grab"
	h.target = s
	h.min_deg = 0.0
	h.max_deg = open_deg
	h.box_engages = true
	h.collision_layer = 1 | (1 << 20)
	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = grab.size
	col.shape = box
	h.add_child(col)
	part.add_child(h)
	h.position = grab.get_center()
	h.engage_radius = clampf(maxf(grab.size.x, grab.size.z) * 0.4, 0.03, 0.09)
	h.place_hint(Vector3(0.0, grab.size.y * 0.5 + 0.015, 0.0))
	h.rotation_changed.connect(s._on_grabbed)
	s.hinge = h
	return s


## The box of every mesh under `part`, in its frame.
static func bounds(part: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for n: Node in part.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		var box: AABB = (part.global_transform.affine_inverse() * mi.global_transform) * mi.get_aabb()
		out = box if first else out.merge(box)
		first = false
	return out


func degrees() -> float:
	return _shown


func is_open() -> bool:
	if hinge is VRSpringLatchedHinge:
		return not (hinge as VRSpringLatchedHinge).is_latched_closed()
	return _shown > open_deg * 0.2


## Swing to `deg` with nobody's hand on it.
func swing_to(deg: float, at_once := false) -> void:
	_stop()
	var sprung := hinge as VRSpringLatchedHinge
	if sprung != null:
		if at_once:
			sprung.set_state_remote(deg, deg <= open_deg * 0.5, false)
		elif deg > open_deg * 0.5:
			sprung.open()
		else:
			sprung.latch_closed()
	elif at_once or not is_inside_tree():
		hinge.set_rotation_deg_no_signal(deg)
	else:
		_tween = create_tween()
		_tween.tween_method(hinge.set_rotation_deg_no_signal, _shown, deg, TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_follow()


func is_moving() -> bool:
	return _tween != null and _tween.is_valid() and _tween.is_running()


func _stop() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()


func _on_grabbed(_deg: float) -> void:
	_stop()
	_follow()
	swung.emit(_shown)


## The spring moves the frame without a word, so its angle is read; nothing is done while it holds.
func _process(_delta: float) -> void:
	if hinge != null and not is_equal_approx(hinge.get_rotation_deg(), _shown):
		_follow()


func _follow() -> void:
	_shown = hinge.get_rotation_deg()
	part.transform.basis = Basis(Vector3.RIGHT, deg_to_rad(way * _shown)) * _part_rest
