## Stylus — a handheld's own stylus, out of its silo: a pickable whose tip pokes in the hand's place (PokeTip.held_tool),
## so it works the touch screens, the buttons and the pointer widgets a fingertip does.
##
## A model brings its stylus as a mesh named `Stylus` and the silo's mouth as a node named `StylusBay` (the DS, DS Lite,
## 3DS, 3DS XL, New 3DS XL and 2DS shells all do). `dock` hides that mesh and builds this from a copy of it, lying in a
## cradle of the machine (a snap zone at the silo: let go near it and it goes back in). The tip is the stylus's end
## farthest from the silo's mouth, the end that goes in first.
##
## Kept out of the "spawned" group, as captive gear is: the machine builds it again every time and frees it with itself.
class_name Stylus
extends XRToolsPickable

const SNAP_ZONE_SCENE := preload("res://addons/godot-xr-tools/objects/snap_zone.tscn")
const GROUP := "stylus"
## How near its seat a stylus let go of goes back in (m).
const WELL_REACH := 0.04
## How far its reach to the cradle counts for the grab driver's preview (XRToolsGrabDriver asks `preview_radius`).
const PREVIEW_RADIUS := 0.02
## Its inertia, as a multiple of a solid rod's: Jolt gives a body this light a metre ball's otherwise (ArcadeToken).
const INERTIA_SCALE := 2.0

## The tip, in this body's frame.
var tip_local := Vector3.ZERO
## The cradle it came out of (Holster.well_of reads this).
var captive_well: XRToolsSnapZone = null


func _ready() -> void:
	super._ready()
	add_to_group(GROUP)


## The point that pokes, in the world.
func poke_tool_tip() -> Vector3:
	return global_transform * tip_local


func preview_radius() -> float:
	return PREVIEW_RADIUS


## Build the stylus of `model` (a system's model) in a cradle of `system`, or return null when the model has none.
static func dock(system: Node3D, model: Node3D) -> Stylus:
	if system == null or model == null or not system.is_inside_tree():
		return null
	var baked := model.find_child("Stylus", true, false) as MeshInstance3D
	if baked == null or baked.mesh == null:
		return null
	var bay := model.find_child("StylusBay", true, false) as Node3D
	var mesh_xf := baked.global_transform
	var body_xf := Transform3D(mesh_xf.basis.orthonormalized(), mesh_xf.origin)
	var to_body := body_xf.affine_inverse() * mesh_xf
	var box := _box_in(to_body, baked.mesh.get_aabb())
	var axis := _long_axis(box.size)
	var mouth := body_xf.affine_inverse() * (bay.global_position if bay != null else model.global_position)
	var lo := box.position[axis]
	var hi := box.position[axis] + box.size[axis]
	var tip := box.get_center()
	tip[axis] = lo if absf(lo - mouth[axis]) > absf(hi - mouth[axis]) else hi
	var radius := 0.0
	for i in 3:
		if i != axis:
			radius = maxf(radius, box.size[i] * 0.5)
	radius = maxf(radius, 0.002)
	var length := box.size[axis]

	var s := Stylus.new()
	s.name = "Stylus"
	s.collision_layer = 4
	s.collision_mask = 1 | 4
	s.mass = 0.008
	s.inertia = Vector3.ONE * (s.mass * length * length / 12.0) * INERTIA_SCALE
	s.inertia[axis] = s.mass * radius * radius * 0.5 * INERTIA_SCALE
	s.continuous_cd = true
	s.tip_local = tip
	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	var cap := CapsuleShape3D.new()
	cap.radius = radius
	cap.height = maxf(length, radius * 2.0 + 0.001)
	col.shape = cap
	# A capsule stands along its Y: turned onto the stylus's own axis.
	var up := Vector3.ZERO
	up[axis] = 1.0
	col.transform = Transform3D(Basis(Quaternion(Vector3.UP, up)), box.get_center())
	s.add_child(col)
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = baked.mesh
	for i in baked.get_surface_override_material_count():
		mi.set_surface_override_material(i, baked.get_surface_override_material(i))
	mi.material_override = baked.material_override
	mi.transform = to_body
	s.add_child(mi)
	var highlight := Node3D.new()
	highlight.name = "PickableHighlight"
	highlight.set_script(load("res://Scripts/Objects/highlights/pickable_highlight.gd"))
	s.add_child(highlight)

	var tree := system.get_tree()
	var parent: Node = tree.current_scene if tree.current_scene != null else system.get_parent()
	parent.add_child(s)
	s.global_transform = body_xf
	baked.visible = false

	var well := SNAP_ZONE_SCENE.instantiate() as XRToolsSnapZone
	well.name = "StylusWell"
	# `snap_require` cannot be left empty or the zone never takes a thing back (ArcadeGearRack._build_well).
	well.snap_require = GROUP
	well.snap_filter = func(obj: Node3D) -> bool: return obj == s
	well.grab_distance = WELL_REACH
	Holster.prepare_seat(well)
	system.add_child(well)
	well.global_transform = body_xf
	s.captive_well = well
	well.pick_up_object(s)
	print("[Stylus] docked in %s: %.1f mm long, tip %s" % [model.name, length * 1000.0, str(tip)])
	return s


## Take a docked stylus and its cradle away (the machine leaving), and show the model's own mesh again.
static func undock(s: Stylus) -> void:
	if s == null or not is_instance_valid(s):
		return
	var well := s.captive_well
	if is_instance_valid(well):
		well.enabled = false
		well.queue_free()
	s.queue_free()


static func _box_in(xf: Transform3D, aabb: AABB) -> AABB:
	var out := AABB(xf * aabb.position, Vector3.ZERO)
	for i in 8:
		out = out.expand(xf * aabb.get_endpoint(i))
	return out


static func _long_axis(v: Vector3) -> int:
	if v.x >= v.y and v.x >= v.z:
		return 0
	return 1 if v.y >= v.z else 2
