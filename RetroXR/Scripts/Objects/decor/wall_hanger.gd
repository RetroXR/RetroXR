## WallHanger — hangs a piece on whatever it is let go against, as a Poster is (SurfaceStick does the sticking), for a
## thing with a DEPTH and a back: a picture frame, a string of lights. The piece's origin is the middle of its back, its
## front +Z.
##
## What differs from a sheet of paper: it hangs level, or a quarter turn round, never at the angle a beam happened to
## hold it; and what is stuck to it (a Poster in a frame) goes with it and is not a surface to it.
##
## A FIXTURE is a thing that holds other things up (a wall shelf): on a wall only, always level, and it stays the room's
## child (SurfaceStick.walls_only).
class_name WallHanger
extends Node

const OUTLINE_COLOR := Color(1.0, 0.85, 0.30, 0.35)
const QUARTER := PI * 0.5

var stick: SurfaceStick = null

var _body: XRToolsPickable = null
var _ghost: MeshInstance3D = null


## `box` is the piece's own box in its frame: where it would hang is shown as that.
static func attach(body: XRToolsPickable, box: AABB, stuck_from_save: bool, fixture := false) -> WallHanger:
	var h := WallHanger.new()
	h.name = "WallHanger"
	h._body = body
	h.stick = SurfaceStick.attach(body, null)
	h.stick.roll_step = TAU if fixture else QUARTER
	h.stick.walls_only = fixture
	h._build_ghost(box)
	body.add_child(h)
	body.picked_up.connect(func(_p: Node3D) -> void:
		h.stick.aim_direction = Vector3.ZERO
		h.stick.peel(true))
	h.stick.stuck_changed.connect(func(target: Node3D) -> void:
		h._ghost.visible = false
		print("[Decor] %s: %s" % [body.name, "hung on %s" % target.name if target != null else "taken down"]))
	if stuck_from_save:
		h._hang_again.call_deferred()
	return h


## Back where a save says it hung: the short ray that hung it finds the wall again, 2 mm behind it (Poster has the
## story). It keeps the quarter turn it came back at.
func _hang_again() -> void:
	if not is_instance_valid(_body) or not _body.is_inside_tree():
		return
	stick.keep_held_roll()
	stick.try_stick()
	if not stick.is_stuck():
		push_warning("[Decor] %s: saved hanging, and there is no wall behind it now; it falls" % _body.name)


func _process(_delta: float) -> void:
	var holder := _ray_holder()
	if holder != null:
		# A beam's grab and release are silent on the pickable: the aim is kept for the release, and a piece on the wall
		# notices the beam itself.
		stick.aim_direction = -holder.global_basis.z
		if stick.is_stuck():
			stick.peel(true)
	var hit: Dictionary = stick.predict() if _body.freeze and not stick.is_stuck() else {}
	_ghost.visible = not hit.is_empty()
	if _ghost.visible:
		_ghost.global_transform = stick.pose_for(hit) * Transform3D(Basis.IDENTITY, _ghost.get_meta(&"centre"))


func _ray_holder() -> XRController3D:
	if not _body.freeze:
		return null
	for ctrl: Node in XrControllers.all(get_tree()):
		for child in ctrl.get_children():
			if child.has_method("is_ray_grabbing_target") and child.call("is_ray_grabbing_target", _body):
				return ctrl as XRController3D
	return null


func _build_ghost(box: AABB) -> void:
	var mesh := BoxMesh.new()
	mesh.size = box.size
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = OUTLINE_COLOR
	mesh.material = mat
	_ghost = MeshInstance3D.new()
	_ghost.name = "WhereItHangs"
	_ghost.mesh = mesh
	_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost.set_meta(&"centre", box.get_center())
	_ghost.top_level = true
	_ghost.visible = false
	_ghost.add_to_group("outline_exclude")
	add_child(_ghost)
