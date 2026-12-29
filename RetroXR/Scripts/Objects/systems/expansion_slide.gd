## ExpansionSlide — the slider on a unit whose row has a `slide_travel` (The Voice's volume), quiet at
## its left end. A shell's is the mesh under its `VolumeKnobPivot`, modeled at that end; the stand-in
## gets a knob on its front. The unit keeps the value (RetroExpansion.slide_value).
class_name ExpansionSlide
extends RefCounted

const KNOB := "VolumeKnobPivot"
const NODE := "VolumeSlide"


static func build(unit: RetroExpansion) -> VRSlider:
	var travel := float(ExpansionCatalog.field_of(unit.expansion_id, "slide_travel"))
	if travel <= 0.0:
		return null
	var knob: MeshInstance3D = null
	var pivot := unit.shell_node(KNOB)
	if pivot != null:
		for mi: Node in pivot.find_children("*", "MeshInstance3D", true, false):
			knob = mi as MeshInstance3D
			break
	elif not unit.has_shell():
		knob = _stand_in(unit, travel)
	if knob == null:
		return null
	var to_unit := unit.global_transform.affine_inverse() * knob.global_transform
	var box := to_unit * knob.get_aabb()
	var slider := VRSlider.new()
	slider.name = NODE
	slider.axis_local = Vector3.RIGHT
	slider.travel = travel
	slider.steps = 0
	slider.value = 0.0
	slider.mouse_drag = true
	slider.engage_radius = 0.014
	slider.collision_layer = 1 | (1 << 20)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box.size + Vector3.ONE * 0.006
	col.shape = shape
	slider.add_child(col)
	unit.add_child(slider)
	slider.position = box.get_center() + Vector3.RIGHT * travel * 0.5
	slider.set_knob_mesh(knob)
	slider.set_value_no_signal(unit.slide_value)
	slider.value_changed.connect(unit.set_slide_value)
	return slider


## A dark slot in the stand-in's front with its knob at the left end.
static func _stand_in(unit: RetroExpansion, travel: float) -> MeshInstance3D:
	var s := unit.size()
	var at := Vector3(-s.x * 0.25 - travel * 0.5, 0.0, s.z * 0.5)
	_box(unit, "VolumeSlot", Vector3(travel + 0.012, 0.005, 0.001), at + Vector3(travel * 0.5, 0.0, 0.0), Color(0.05, 0.05, 0.06))
	return _box(unit, "VolumeKnob", Vector3(0.008, 0.016, 0.012), at + Vector3(0.0, 0.0, 0.006), Color(0.75, 0.75, 0.77))


static func _box(unit: Node3D, node_name: String, box_size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = box_size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.6
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	unit.add_child(mi)
	mi.position = at
	return mi
