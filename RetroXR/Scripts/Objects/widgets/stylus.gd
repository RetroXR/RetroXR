## Stylus — a handheld's own stylus, out of its silo: a pickable whose tip pokes in the hand's place (PokeTip.held_tool),
## so it works the touch screens, the buttons and the pointer widgets a fingertip does.
##
## A model brings its stylus as a mesh named `Stylus` and the silo's mouth as a node named `StylusBay` (the DS, DS Lite,
## 3DS, 3DS XL, New 3DS XL and 2DS shells all do). `dock` hides that mesh and builds this from a copy of it, lying in a
## cradle of the machine (a snap zone at the silo: let go near it and it goes back in). The tip is the stylus's end
## farthest from the silo's mouth, the end that goes in first.
##
## Kept out of the "spawned" group, as captive gear is: the machine builds it again every time and frees it with itself.
##
## A HAND holds it along the controller's handle, tip out past the handle's BOTTOM (the little finger's side), however
## it lay when taken: the hand's grip pose (OpenXR's grip -Z runs from the little finger to the thumb, so +Z is the
## way to the bottom) is read live off the tracker, since the controller node follows the AIM pose, which tilts away
## from the handle. Its stick turns it there from that hold (HeldToolTurn), kept for the next time. With no grip pose (the desktop hand, hand
## tracking) it points along the hand's own -Z. A snap zone (its cradle) still takes it as it lies.
class_name Stylus
extends XRToolsPickable

const SNAP_ZONE_SCENE := preload("res://addons/godot-xr-tools/objects/snap_zone.tscn")
const GROUP := "stylus"
## How near its head a hand takes a docked stylus out, and how near its seat one let go of goes back in (m).
const WELL_REACH := 0.06
## How far its reach to the cradle counts for the grab driver's preview (XRToolsGrabDriver asks `preview_radius`).
const PREVIEW_RADIUS := 0.02
## Its inertia, as a multiple of a solid rod's: Jolt gives a body this light a metre ball's otherwise (ArcadeToken).
const INERTIA_SCALE := 2.0
## The least a held tool's tip stands past the middle of the hold, down the handle (m): the fingers cover about 60 mm of
## it (Meta's Touch Plus model in grip space: the handle ends 73 mm down). A longer tool is held by its middle (tip_reach).
const MIN_TIP_REACH := 0.065
## The handle's middle, off the grip pose's origin along its X, out of the palm: + in the right hand (m; same model).
const HANDLE_SIDE := 0.0105
## How far the tip is pitched down from the grip pose's axis, toward the handle's end as the hand sees it (rad).
const TIP_PITCH := deg_to_rad(15.0)

## The tip, in this body's frame.
var tip_local := Vector3.ZERO
## The cradle it came out of (Holster.well_of reads this).
var captive_well: XRToolsSnapZone = null
## The grab point a hand takes it by, made at the first hand grab and re-aimed at every one. Never in
## `_grab_points`: a plain XRToolsGrabPoint accepts snap zones too, and the cradle must not take it this way.
var _hand_hold: XRToolsGrabPoint = null


func _ready() -> void:
	super._ready()
	add_to_group(GROUP)
	HeldToolPlant.attach(self)   # pushed against a surface, it tilts about its tip rather than going through
	var turn := HeldToolTurn.attach(self)        # the holding hand's stick turns it in the hand
	HeldToolHand.attach(self, tip_local.length(), turn)   # which is drawn holding it as a pencil


## The point that pokes, in the world.
func poke_tool_tip() -> Vector3:
	return global_transform * tip_local


func preview_radius() -> float:
	return PREVIEW_RADIUS


func _get_grab_point(grabber: Node3D, current: XRToolsGrabPoint) -> XRToolsGrabPoint:
	var pickup := grabber as XRToolsFunctionPickup
	if pickup == null:
		return super(grabber, current)
	return aim_hold(pickup)


## Its hand hold, aimed for `pickup`'s hand as the player has it now (HeldToolTurn).
func aim_hold(pickup: XRToolsFunctionPickup, quiet := false) -> XRToolsGrabPoint:
	_hand_hold = aim_hand_hold(self, _hand_hold, tip_local, tip_local.length(), pickup, quiet)
	return _hand_hold


## The stick turns it (HeldToolTurn), so trigger and stick do not push it out onto the laser.
func wants_ray_handoff() -> bool:
	return false


## The grab point `pickup`'s hand takes a poking `tool` by (a stylus, the Pico's pen), `point` re-aimed or a new one:
## `tip` in the tool's frame, whose origin is on its axis, and the tool `length` long. `quiet` while its stick turns it.
static func aim_hand_hold(tool: Node3D, point: XRToolsGrabPoint, tip: Vector3, length: float,
		pickup: XRToolsFunctionPickup, quiet := false) -> XRToolsGrabPoint:
	var ctrl := pickup.get_controller()
	var grabber_in_hand := Transform3D.IDENTITY
	if ctrl != null:
		grabber_in_hand = ctrl.global_transform.affine_inverse() * pickup.global_transform
		grabber_in_hand.basis = grabber_in_hand.basis.orthonormalized()
	if point == null:
		point = XRToolsGrabPoint.new()
		point.name = "HandHold"
		tool.add_child(point)
	point.transform = hold_in_body(tip, _hold_in_hand(tool, ctrl, quiet), tip_reach(length)) * grabber_in_hand
	return point


## How far past the middle of the hold the tip of a tool `length` long stands: a long one is held by its middle, a
## short one so that its tip still clears the little finger.
static func tip_reach(length: float) -> float:
	return maxf(MIN_TIP_REACH, length * 0.5)


## The frame a tool is held along (its -Z the way the tip points) for a grip pose: turned over, since the grip's own
## -Z leaves the fist at the thumb and the tip leaves it at the handle's bottom; its origin moved from the palm to the
## middle of the handle, and the tip pitched down by TIP_PITCH (the grip's -Y is forward and down). From there the
## player's own hold: `tilt` degrees more the same way, then `turn` degrees to the right (the left hand's is mirrored).
static func down_handle(grip: Transform3D, left := false, tilt := 0.0, turn := 0.0) -> Transform3D:
	var side := -HANDLE_SIDE if left else HANDLE_SIDE
	var aside := deg_to_rad(turn if left else -turn)
	return grip * Transform3D(Basis(Vector3.RIGHT, PI + TIP_PITCH + deg_to_rad(tilt)) * Basis(Vector3.UP, aside),
		Vector3(side, 0.0, 0.0))


## Where the hand's controller node sits in a tool's body frame (its origin on its axis, `tip` its tip) for the tool
## to lie along `hold_in_hand`'s -Z, its tip `reach` ahead of that pose's origin. Roll about the tool is free.
static func hold_in_body(tip: Vector3, hold_in_hand: Transform3D, reach: float) -> Transform3D:
	var along := tip.normalized() if tip.length() > 0.0001 else Vector3.FORWARD
	var z := -along
	var ref := Vector3.UP if absf(z.y) < 0.9 else Vector3.RIGHT
	var x := ref.cross(z).normalized()
	var hold_in_body_frame := Transform3D(Basis(x, z.cross(x), z), tip - along * reach)
	return hold_in_body_frame * hold_in_hand.affine_inverse()


## The frame `tool` is held along, in the controller node's own (aim) frame: down its handle, or IDENTITY (along the
## hand's -Z) when the tracker has no grip pose to read.
static func _hold_in_hand(tool: Node3D, ctrl: XRController3D, quiet := false) -> Transform3D:
	if ctrl == null:
		print("[Stylus] %s taken by a hand with no controller: held along the hand's -Z" % tool.name)
		return Transform3D.IDENTITY
	var tracker := XRServer.get_tracker(ctrl.tracker) as XRPositionalTracker
	var own: XRPose = tracker.get_pose(ctrl.pose) if tracker != null else null
	var grip: XRPose = tracker.get_pose(&"grip") if tracker != null else null
	if own == null or grip == null or not own.has_tracking_data or not grip.has_tracking_data:
		print("[Stylus] %s: %s has no tracked grip pose (tracker %s): held along its -Z" % [tool.name, ctrl.name, ctrl.tracker])
		return Transform3D.IDENTITY
	var rel := own.transform.affine_inverse() * grip.transform
	rel.basis = rel.basis.orthonormalized()
	var hold := down_handle(rel, ctrl.tracker == &"left_hand", AppPrefs.stylus_tilt, AppPrefs.stylus_turn)
	if not quiet:
		print("[Stylus] %s taken by %s, tilt %.0f and turn %.0f off down its handle: %.0f deg off its %s pose, at %s" % [
			tool.name, ctrl.name, AppPrefs.stylus_tilt, AppPrefs.stylus_turn,
			rad_to_deg((-hold.basis.z).angle_to(Vector3.FORWARD)), ctrl.pose, str(hold.origin)])
	return hold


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
	var mouth_world := bay.global_position if bay != null else model.global_position
	# The body's origin is the stylus's HEAD (the end at the silo's mouth): the cradle stands at the origin and a
	# hand takes the stylus within WELL_REACH of it, so a mesh with its origin mid-stylus (the DS and 3DS
	# stand-ins) put that ball inside the console, over its face buttons and d-pad, where a grip meant for the
	# console pulled the stylus out instead.
	var first := _box_in(body_xf.affine_inverse() * mesh_xf, baked.mesh.get_aabb())
	var first_axis := _long_axis(first.size)
	var first_mouth := body_xf.affine_inverse() * mouth_world
	var head := first.get_center()
	var f_lo := first.position[first_axis]
	var f_hi := f_lo + first.size[first_axis]
	head[first_axis] = f_lo if absf(f_lo - first_mouth[first_axis]) <= absf(f_hi - first_mouth[first_axis]) else f_hi
	body_xf.origin = body_xf * head
	var to_body := body_xf.affine_inverse() * mesh_xf
	var box := _box_in(to_body, baked.mesh.get_aabb())
	var axis := _long_axis(box.size)
	var mouth := body_xf.affine_inverse() * mouth_world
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
	# Its mass stays in its middle, whichever end the origin is.
	s.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	s.center_of_mass = box.get_center()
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
	print("[Stylus] docked in %s: %.1f mm long, tip %s, taken within %.0f mm of its head" % [
		model.name, length * 1000.0, str(tip), WELL_REACH * 1000.0])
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
