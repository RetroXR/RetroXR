## HeldToolPlant — a held poking tool (a stylus, the Pico's pen: anything with poke_tool_tip) does not go through what
## it is pushed against. A tracked hand cannot be stopped, so the tool's DRAWN parts are put back: its tip stays on the
## surface and the tool tilts about it, its shaft through the point the hand holds it at, as a pen pressed on paper.
##
## Each physics tick (after the grab driver has put the tool in the hand: process_physics_priority) a ray runs from the
## holding controller to the tool's tip against solid bodies (the world, consoles and other pickables, held things;
## never the tool itself). Meeting one before the tip, the tool's meshes are re-posed so the tip sits on the hit point;
## meeting none, they go back to rest. Only what is drawn moves: poke_tool_tip() and every touch screen keep reading the
## real tip, so touching works as before. In the physics tick so physics interpolation carries the meshes smoothly.
## A desktop hand is no XRController3D and is left alone (DesktopPickup poses the tool there).
class_name HeldToolPlant
extends Node

## What the ray meets: world (1), pickables and consoles (3), and anything held (17).
const MASK := (1 << 0) | (1 << 2) | HeldObjectPhysics.HELD_BIT
## The tip this far off the surface, so it reads as on it and does not z-fight.
const LIFT := 0.0008

var _tool: XRToolsPickable = null
var _visuals: Array[Node3D] = []
var _rests: Array[Transform3D] = []
var _planted := false


## Whether its tip is pressed on something now.
func is_planted() -> bool:
	return _planted


## Put one on `tool` (once, from its _ready).
static func attach(tool: XRToolsPickable) -> HeldToolPlant:
	var plant := HeldToolPlant.new()
	plant.name = "HeldToolPlant"
	plant._tool = tool
	# After the grab drivers (-80, and -70 up for sockets), before the ropes (0), or the cord trails it by a tick.
	plant.process_physics_priority = -10
	tool.add_child(plant)
	return plant


## The tool's pose with its tip on `contact` and its shaft turned about the tip toward `hand` (the least turn, so it
## keeps its roll), from its pose `tool_xf` with its tip at `tip_local` in its own frame.
static func planted_pose(tool_xf: Transform3D, tip_local: Vector3, hand: Vector3, contact: Vector3) -> Transform3D:
	var tip := tool_xf * tip_local
	var was := hand - tip
	var now := hand - contact
	var turn := Basis.IDENTITY
	if was.length() > 0.001 and now.length() > 0.001:
		turn = Basis(Quaternion(was.normalized(), now.normalized()))
	var basis := turn * tool_xf.basis
	return Transform3D(basis, contact - basis * tip_local)


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(_tool) or not _tool.has_method("poke_tool_tip"):
		return
	var ctrl: Node3D = _tool.get_picked_up_by_controller() if _tool.is_picked_up() else null
	if ctrl == null:
		_unplant()
		return
	var tip: Vector3 = _tool.call("poke_tool_tip")
	var hand := ctrl.global_position
	var query := PhysicsRayQueryParameters3D.create(hand, tip, MASK)
	query.collide_with_areas = false
	var skip: Array[RID] = []
	for n: Node in [_tool] + _tool.find_children("*", "CollisionObject3D", true, false):
		skip.append((n as CollisionObject3D).get_rid())
	query.exclude = skip
	var hit := _tool.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		_unplant()
		return
	var contact: Vector3 = hit.position + (hit.normal as Vector3) * LIFT
	if not _planted:
		_gather()
		_planted = true
		print("[Stylus] %s planted on %s: the hand went %.0f mm past it" % [_tool.name, (hit.collider as Node).name,
				contact.distance_to(tip) * 1000.0])
	var tip_local := _tool.to_local(tip)
	var local := _tool.global_transform.affine_inverse() * planted_pose(_tool.global_transform, tip_local, hand, contact)
	for i in _visuals.size():
		if is_instance_valid(_visuals[i]):
			_visuals[i].transform = local * _rests[i]


## What is drawn of the tool: its direct mesh children, plain Node3D roots holding meshes (a mod's shell), and where its
## cord is tied on, or the cord's end goes on down with the hand and leaves the drawn pen. Not its other markers,
## shapes, grab points or highlight. Read when a plant begins, so a shell dressed on late is included.
func _gather() -> void:
	_visuals.clear()
	_rests.clear()
	for c: Node in _tool.get_children():
		var take := c is VisualInstance3D or (c is Node3D and c.name == &"CableAttachPoint")
		if not take and c.get_class() == "Node3D" and c.get_script() == null:
			take = not c.find_children("*", "VisualInstance3D", true, false).is_empty()
		if take:
			_visuals.append(c as Node3D)
			_rests.append((c as Node3D).transform)


func _unplant() -> void:
	if not _planted:
		return
	_planted = false
	for i in _visuals.size():
		if is_instance_valid(_visuals[i]):
			_visuals[i].transform = _rests[i]
	if is_instance_valid(_tool):
		print("[Stylus] %s off the surface: drawn where the hand holds it" % _tool.name)
