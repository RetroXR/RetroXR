## ObjectLock — pins a pickable where it stands, so no hand, ray or snap zone
## can move it again until it is unlocked.
##
## The gate is XRToolsPickable.can_pick_up(), which every route into a grab
## already asks: the near grab, the ray grab, the desktop hand and a snap zone
## all call it, and all four refuse when `enabled` is false. So the lock is one
## flag rather than a check bolted onto each of them.
##
## `freeze` goes with it, because "cannot be picked up" is not the same as
## "stays put": an unfrozen body still slides when something is dropped on it,
## and one locked in mid-air would simply fall. What each body had before is
## remembered per node, not assumed — several objects here ship with
## can_ranged_grab off or start frozen, and handing them back a blanket `true`
## would quietly grant a grab the object never allowed.
class_name ObjectLock

const META_LOCKED := &"locked_in_place"
const META_PREV := &"locked_prev_state"


## Anything that can be picked up can be locked; nothing else has a grab to take
## away.
static func can_lock(node: Object) -> bool:
	return node is XRToolsPickable


static func is_locked(node: Object) -> bool:
	if node is Node and is_instance_valid(node):
		return bool((node as Node).get_meta(META_LOCKED, false))
	return false


static func set_locked(node: Node, locked: bool) -> void:
	if not can_lock(node) or not is_instance_valid(node):
		return
	var body := node as XRToolsPickable
	if locked == is_locked(body):
		return
	if locked:
		# Locking something out of a hand is a legitimate gesture — put it down
		# first, or the grab driver keeps driving a body that refuses to be let
		# go of by any later release.
		if body.is_picked_up():
			body.drop()
		body.set_meta(META_PREV, {
			"enabled": body.enabled,
			"ranged": body.can_ranged_grab,
			"freeze": body.freeze,
			"freeze_mode": body.freeze_mode,
		})
		body.set_meta(META_LOCKED, true)
		body.enabled = false
		body.can_ranged_grab = false
		body.linear_velocity = Vector3.ZERO
		body.angular_velocity = Vector3.ZERO
		# STATIC, not the scene's own mode: a locked table authored KINEMATIC
		# (for carrying) stayed an active body for ever once something woke it,
		# and Jolt keeps everything touching an active body awake: twenty motionless
		# objects on the Starlight Arcade's table never slept (2026-11-04).
		body.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
		body.freeze = true
	else:
		var prev: Dictionary = body.get_meta(META_PREV, {})
		body.set_meta(META_LOCKED, false)
		body.enabled = bool(prev.get("enabled", true))
		body.can_ranged_grab = bool(prev.get("ranged", true))
		if prev.has("freeze_mode"):
			body.freeze_mode = int(prev["freeze_mode"]) as RigidBody3D.FreezeMode
		body.freeze = bool(prev.get("freeze", false))


## For whatever else parks a body: a sheet stuck to a wall (SurfaceStick), a device left floating (FloatLock, RetroSystem).
## Use it instead of writing `freeze`. A locked body stays frozen whichever way it goes, and what changes is what unlocking
## gives back. Written straight to the body, a restore locked a rug first and stuck it to the floor after, so unlocking it
## gave back the "loose" from before it was stuck, and it fell through the floor it lay on. `mode` -1 keeps the body's own.
static func set_parked(body: RigidBody3D, parked: bool, mode := -1) -> void:
	if not is_locked(body):
		if mode >= 0:
			body.freeze_mode = mode as RigidBody3D.FreezeMode
		body.freeze = parked
		return
	var prev: Dictionary = body.get_meta(META_PREV, {})
	prev["freeze"] = parked
	if mode >= 0:
		prev["freeze_mode"] = mode
	body.set_meta(META_PREV, prev)


## The freeze mode a body has of its own, whether or not it is locked (STATIC) now.
static func own_freeze_mode(body: RigidBody3D) -> int:
	return int((body.get_meta(META_PREV, {}) as Dictionary).get("freeze_mode", body.freeze_mode)) if is_locked(body) \
		else body.freeze_mode


static func toggle(node: Node) -> bool:
	set_locked(node, not is_locked(node))
	return is_locked(node)
