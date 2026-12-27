## RetroSystemModelStandIn -- a console drawn in code whose behavior reads named parts.
##
## _build_case() makes one node, "Shell", holding the case with every part and marker under the names
## and at the places of the detailed model's file (RetroXR-models). Everything else in the class that
## extends this finds them by name (_part), so a mod's model overrides _build_case alone, loads its file
## there, and does the same things: xenu.hyperscan, xenu.arcadia.
class_name RetroSystemModelStandIn
extends RetroSystemModel

const MM := 0.001

var log_tag := "StandIn"
var _case: Node3D = null


func _ready() -> void:
	_build_case()
	_case = get_node_or_null("Shell") as Node3D
	if _case == null:
		push_warning("[%s] no case was built" % log_tag)
		return
	_wire_case()


## Make the "Shell" child.
func _build_case() -> void:
	pass


## The case is in: hinges, lamps, slides.
func _wire_case() -> void:
	pass


## A mod's file as the "Shell".
func _load_case(path: String) -> void:
	var scene := load(path) as PackedScene
	if scene == null:
		push_warning("[%s] failed to load %s" % [log_tag, path])
		return
	var shell := scene.instantiate() as Node3D
	# MUST be "Shell": has_baked_shell() looks for exactly this.
	shell.name = "Shell"
	add_child(shell)


func _part(part_name: String) -> Node3D:
	return _case.find_child(part_name, true, false) as Node3D if _case != null else null


## Where a part is in this model's frame.
func _pose(part: Node3D) -> Transform3D:
	return global_transform.affine_inverse() * part.global_transform


func _at(part_name: String) -> Vector3:
	var part := _part(part_name)
	if part == null:
		push_warning("[%s] %s is missing" % [log_tag, part_name])
		return Vector3.ZERO
	return _pose(part).origin


func brings_own_body() -> bool:
	return true


func prints_own_name() -> bool:
	return true


func port_count_is_fixed() -> bool:
	return true


func card_slot_count() -> int:
	return 0


func is_handheld() -> bool:
	return false


func has_eject_button() -> bool:
	return false


## Give one of the console's buttons the cap `part`, going `depth` meters along `into` (this model's frame).
func _give_cap(btn: VRButton, part: String, depth: float, into: Vector3) -> void:
	var cap := _part(part) as MeshInstance3D
	if btn == null:
		return
	if cap == null:
		push_warning("[%s] %s is missing" % [log_tag, part])
		return
	btn.depress_depth = depth
	btn.set_latched_pressed(false)
	btn.set_button_mesh(cap)
	btn.global_position = cap.global_transform * cap.get_aabb().get_center()
	btn.set_depress_axis_world((global_basis * into).normalized())
	var lbl := btn.get_node_or_null("ButtonLabel") as Label3D
	if lbl != null:
		lbl.hide()


static func _no_button(btn: VRButton) -> void:
	if btn != null:
		btn.set_active(false)
		btn.hide()


## The DC jack's mouth under the name SystemPower looks for, looking out of the back.
func _mark_dc_jack(part: String) -> void:
	var dc := Node3D.new()
	dc.name = "DCInPort"
	dc.set_meta(&"out", Vector3.FORWARD)
	add_child(dc)
	dc.position = _at(part)


## `boxes` (AABB, meters, this model's frame) as the console's body and as what a pointer finds: the first
## in the shape the scene has, the rest beside it as Body2, Body3 ... Returns the body's own.
static func _box_shapes(host: Node3D, boxes: Array[AABB]) -> Array[CollisionShape3D]:
	var body: Array[CollisionShape3D] = []
	for path in ["CollisionShape3D", "PointerArea/CollisionShape3D"]:
		var first := host.get_node_or_null(path) as CollisionShape3D
		if first == null:
			continue
		for i in boxes.size():
			var shape := first
			if i > 0:
				var part := "Body%d" % (i + 1)
				shape = first.get_parent().get_node_or_null(part) as CollisionShape3D
				if shape == null:
					shape = CollisionShape3D.new()
					shape.name = part
					first.get_parent().add_child(shape)
			var box := BoxShape3D.new()
			box.size = boxes[i].size
			shape.shape = box
			shape.position = boxes[i].get_center()
			if path == "CollisionShape3D":
				body.append(shape)
	return body
