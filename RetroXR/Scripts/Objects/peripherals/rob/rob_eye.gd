## What R.O.B. sees: the television its head is aimed at, the machine that set is
## showing, and that machine's frames, one brightness per emulated frame.
##
## The real one reads the screen through a photosensor behind its visor, and the
## manual has the player aim its head at the set (the games' TEST mode blinks its
## LED while it sees the flashes). So a set is seen when it is switched on, its
## screen is inside a cone off the eyes (EyesAnchor's +Z), near enough, facing the
## robot, and nothing in the room stands between them. The cone and the reach are
## ESTIMATES (docs/dev/rob.md): no figure for the sensor's field was found.
##
## The frames come from libretro-godot's frame-luma watch (FrameLuma.hpp): the
## brightness of every frame the core made, read on the emulation thread, because a
## bit is one vertical sync and the room draws at its own rate. Several robots may
## watch one machine: the first to ask on a physics tick drains the queue and the
## rest read the same values (frames_for).
class_name RobEye
extends RefCounted

## ESTIMATES.
const HALF_ANGLE_DEG := 15.0
const REACH := 3.0
## What can stand in the way: the room and loose objects, as for infrared (IrBus).
const SIGHT_MASK := (1 << 0) | (1 << 2)

## libretro node instance id -> {tick, values}.
static var _drained: Dictionary = {}
## libretro node instance id -> {watcher instance id: true}.
static var _watchers: Dictionary = {}


## Whether a screen at `screen` (its center) facing `normal` is in view of eyes at
## `eyes` (looking along +Z). Pure, so the rule can be checked without a room.
static func in_view(eyes: Transform3D, screen: Vector3, normal: Vector3,
		half_angle := HALF_ANGLE_DEG, reach := REACH) -> bool:
	var to := screen - eyes.origin
	var dist := to.length()
	if dist > reach or dist < 0.01:
		return false
	var dir := to / dist
	if eyes.basis.z.normalized().dot(dir) < cos(deg_to_rad(half_angle)):
		return false
	# The picture faces the robot: light leaves the glass on its own side only.
	return normal.dot(-dir) > 0.0


## The middle of a set's glass, in the room.
static func screen_center(tv: RetroTV) -> Vector3:
	var mesh := tv.get_screen_mesh()
	if mesh == null or not mesh.is_inside_tree():
		return tv.global_position
	return mesh.global_transform * mesh.get_aabb().get_center()


## The nearest switched-on set the eyes can see, or null. `looking` is where they
## look from; by default the eyes node's own pose.
static func pick_tv(eyes: Node3D, self_body: CollisionObject3D, looking := Transform3D()) -> RetroTV:
	var best: RetroTV = null
	var best_d := INF
	for row: Dictionary in survey(eyes, self_body, looking):
		if row["seen"] and float(row["dist"]) < best_d:
			best_d = float(row["dist"])
			best = row["tv"]
	return best


## Every set in the room as the eyes judge it, nearest first: {tv, seen, why,
## dist, angle}. `why` is "" for a set in view, else the first rule it fails
## ("off", "too far", "outside the cone", "faces away", "blocked"). pick_tv takes
## the nearest seen one, so what the Debug tab lists is what the robot reads.
static func survey(eyes: Node3D, self_body: CollisionObject3D, looking := Transform3D()) -> Array:
	var out: Array = []
	if eyes == null or not eyes.is_inside_tree():
		return out
	var xf := looking if looking != Transform3D() else eyes.global_transform
	for n: Node in eyes.get_tree().get_nodes_in_group(RetroTV.GROUP):
		var tv := n as RetroTV
		if tv == null or not tv.is_inside_tree():
			continue
		var c := screen_center(tv)
		var to := c - xf.origin
		var dist := to.length()
		var angle := rad_to_deg(xf.basis.z.normalized().angle_to(to)) if dist > 0.0 else 0.0
		var why := ""
		if not tv.is_on():
			why = "off"
		elif not in_view(xf, c, tv.get_screen_normal()):
			if dist > REACH or dist < 0.01:
				why = "too far"
			elif angle > HALF_ANGLE_DEG:
				why = "outside the cone"
			else:
				why = "faces away"
		elif not sight_clear(eyes, c, self_body, tv, xf.origin):
			why = "blocked"
		out.append({"tv": tv, "seen": why.is_empty(), "why": why, "dist": dist, "angle": angle})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["dist"]) < float(b["dist"]))
	return out


static func sight_clear(eyes: Node3D, to: Vector3, self_body: CollisionObject3D, tv: RetroTV,
		from := Vector3.INF) -> bool:
	var world := eyes.get_world_3d()
	if world == null or world.direct_space_state == null:
		return true
	var q := PhysicsRayQueryParameters3D.create(eyes.global_position if from == Vector3.INF else from, to, SIGHT_MASK)
	var ex: Array[RID] = [tv.get_rid()]
	if self_body != null:
		ex.append(self_body.get_rid())
	q.exclude = ex
	return world.direct_space_state.intersect_ray(q).is_empty()


## The machine a set is showing a picture from, or null: on the input the set is
## on AND sending it video (a sound-only cord on the yellow socket is not a picture;
## TvDisplay._pull_from_selected asks the same).
static func shown_system(tv: RetroTV) -> RetroSystem:
	if tv == null:
		return null
	var host := tv.panel().selected_system() as RetroSystem if tv.panel() != null else null
	if host == null:
		return null
	if host.has_method("sends_video_to") and not host.sends_video_to(tv):
		return null
	return host


## This physics tick's frames from `lib` (a Libretro node), oldest first: drained
## once per tick, shared by every robot watching it.
static func frames_for(lib: Object) -> PackedFloat32Array:
	if lib == null or not lib.has_method("TakeFrameLuma"):
		return PackedFloat32Array()
	var key := lib.get_instance_id()
	var tick := Engine.get_physics_frames()
	var row: Dictionary = _drained.get(key, {})
	if int(row.get("tick", -1)) == tick:
		return row["values"]
	var values: PackedFloat32Array = lib.call("TakeFrameLuma")
	_drained[key] = {"tick": tick, "values": values}
	return values


## `who` watches `lib` now: its frames are measured from here on.
static func claim(lib: Object, who: Object) -> void:
	var key := lib.get_instance_id()
	var w: Dictionary = _watchers.get(key, {})
	w[who.get_instance_id()] = true
	_watchers[key] = w
	if lib.has_method("SetFrameLumaWatch"):
		lib.call("SetFrameLumaWatch", true)


## `who` no longer watches `lib`; the last one to go stops the measuring.
static func unclaim(lib: Object, who: Object) -> void:
	if lib == null or not is_instance_valid(lib):
		return
	var key := lib.get_instance_id()
	var w: Dictionary = _watchers.get(key, {})
	w.erase(who.get_instance_id())
	if not w.is_empty():
		_watchers[key] = w
		return
	_watchers.erase(key)
	_drained.erase(key)
	if lib.has_method("SetFrameLumaWatch"):
		lib.call("SetFrameLumaWatch", false)


static func watchers_of(lib: Object) -> int:
	return (_watchers.get(lib.get_instance_id(), {}) as Dictionary).size() if lib != null else 0
