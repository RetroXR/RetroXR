@tool
class_name XRToolsSnapZone
extends Area3D


## Signal emitted when the snap-zone picks something up
signal has_picked_up(what)

## Signal emitted when the snap-zone drops something
signal has_dropped

# Signal emitted when the highlight state changes
signal highlight_updated(pickable, enable)

# Signal emitted when the highlight state changes
signal close_highlight_updated(pickable, enable)


## Enumeration of snap mode
enum SnapMode {
	DROPPED,	## Snap only when the object is dropped
	RANGE,		## Snap whenever an object is in range
}


## Enable or disable snap-zone
@export var enabled : bool = true: set = _set_enabled

## Optional audio stream to play when a object snaps to the zone
@export var stash_sound : AudioStream

## Grab distance
@export var grab_distance : float = 0.3: set = _set_grab_distance

## Snap mode
@export var snap_mode : SnapMode = SnapMode.DROPPED: set = _set_snap_mode

## Require snap items to be in specified group
@export var snap_require : String = ""

## Deny snapping items in the specified group
@export var snap_exclude : String = ""

## Require grab-by to be in the specified group
@export var grab_require : String = ""

## LOCAL PATCH (RetroXR): optional extra acceptance test `func(obj) -> bool`
## set by the zone's owner — e.g. a console slot only taking media whose
## systemid matches. Applies to hover/snap and the held preview; programmatic
## pick_up_object() (save/netplay restore) bypasses it on purpose.
var snap_filter: Callable = Callable()

## LOCAL PATCH (RetroXR): the OBJECT's say, where snap_filter is the zone's. An
## object carrying this meta, a `func(zone) -> String`, goes into no zone while it
## returns a reason ("" lets it in) — a PocketStation whose cover is not fully
## open is too thick for a card slot (xenu.pocketstation sets it). Asked for the
## held preview and again on release, never on reach, so it may change its mind
## while it is already inside the sphere. pick_up_object() bypasses it, as it
## does snap_filter: a restored or network-seated object is in already.
const SNAP_GATE_META := &"snap_gate"


## Why `obj`'s own gate keeps it out of `zone` now, or "" when it does not.
static func gate_refusal(obj: Node, zone: XRToolsSnapZone) -> String:
	if obj == null or not obj.has_meta(SNAP_GATE_META):
		return ""
	var gate: Variant = obj.get_meta(SNAP_GATE_META)
	if not (gate is Callable) or not (gate as Callable).is_valid():
		return ""
	return str((gate as Callable).call(zone))

## Deny grab-by
@export var grab_exclude : String= ""

## Initial object in snap zone
@export var initial_object : NodePath


# Public fields
var closest_object : Node3D = null
var picked_up_object : Node3D = null
var picked_up_ranged : bool = true


# Private fields
var _object_in_grab_area = Array()


# LOCAL PATCH (RetroXR): registry of live snap zones so held objects can find
# a nearby compatible socket for the snap PREVIEW (see grab_driver.gd).
static var _live_zones: Array[XRToolsSnapZone] = []

## LOCAL PATCH (RetroXR): an EMPTY zone that snaps only what is DROPPED into it
## watches its sphere only while a hand holds something. Nothing it does reads
## its overlaps otherwise: the drop, the release report and the close ghost are
## all about a held object being let go, and the preview is a distance test over
## _live_zones. Watching all the time was the larger part of Jolt's step: 151 empty
## sockets, bays and slots in the Starlight Arcade, -1.2 ms a step with them off
## (Tracy, 2026-11-04). Coming back on, the bodies already inside are reported
## entered again, so nothing is missed. RANGE zones snap what merely arrives and
## always watch; a full zone stops watching on its own (pick_up_object).
##
## Pickables held by anything but a zone (a hand, the desktop's pivots), by id.
static var _hand_held: Dictionary = {}
## Off: every empty zone watches as it always did. A kill switch and a control leg.
static var idle_unmonitored := true
## How long after the last hand lets go before the zones stop watching: a drop is
## taken in deferred `dropped` handlers and reported RELEASE_REPORT_DELAY on.
const IDLE_OFF_DELAY := 0.5
static var _off_serial := 0


## A pickable has been taken by (`held`) or let go of by a holder that is not a
## zone. Called by XRToolsPickable.
static func note_hold(obj: Node, held: bool) -> void:
	var was := not _hand_held.is_empty()
	if held:
		_hand_held[obj.get_instance_id()] = true
	else:
		_hand_held.erase(obj.get_instance_id())
	var now := not _hand_held.is_empty()
	if now == was:
		return
	_off_serial += 1
	if now:
		_apply_all_monitoring("%s taken" % obj.name)
		return
	var serial := _off_serial
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	tree.create_timer(IDLE_OFF_DELAY).timeout.connect(func() -> void:
		if serial == _off_serial:
			_apply_all_monitoring("nothing held for %.1f s" % IDLE_OFF_DELAY))


static func _apply_all_monitoring(why: String) -> void:
	var watching := 0
	for z: XRToolsSnapZone in _live_zones:
		if is_instance_valid(z):
			z._apply_monitoring()
			if z._wants_monitoring():
				watching += 1
	print("[SnapZone] %d of %d zones watching (%s)" % [watching, _live_zones.size(), why])


func _wants_monitoring() -> bool:
	if is_instance_valid(picked_up_object):
		return false
	if snap_mode == SnapMode.RANGE or not idle_unmonitored:
		return true
	return not _hand_held.is_empty()


func _apply_monitoring() -> void:
	var want := _wants_monitoring()
	if want == monitoring:
		return
	if not want:
		for o in _object_in_grab_area.duplicate():
			forget_object(o)
	set_deferred("monitoring", want)

## LOCAL PATCH (RetroXR): how deep in a stack of sockets each zone sits, and a
## counter that changes whenever the answer might have.
##
## Every snap-zone grab driver used to be created at ONE process_physics_priority,
## so which of them ran first each physics frame was decided by nothing but the
## order they were added to the tree. That is fine for a single socket and wrong
## the moment sockets are stacked: a driver that runs BEFORE the one holding its
## own host reads its host's pose one frame late, and the error is cumulative.
##
## Measured on the Tower of Power (Mega-CD, Mega Drive, 32X, cartridge), built
## the way a player builds it -- cartridge into the 32X, loaded 32X into the
## console, console onto the base -- the 32X trailed by 25 mm and the cartridge
## by 51 mm, exactly double, one frame per hop. Built root-first the same stack
## measured zero, which is why this only ever showed up on some assemblies.
##
## `_holder_epoch` is bumped rather than recomputing eagerly: the graph changes
## only when something is snapped or released, and a driver can then refresh its
## own priority the next time it runs.
static var _holder_of: Dictionary = {}
static var _holder_epoch: int = 0


## The zone currently holding `obj`, or null.
static func holder_of(obj: Node3D) -> XRToolsSnapZone:
	var z: XRToolsSnapZone = _holder_of.get(obj)
	return z if is_instance_valid(z) else null


## Bumped whenever the holder graph changes; a driver compares it to decide
## whether its cached priority is still right.
static func holder_epoch() -> int:
	return _holder_epoch


## How many sockets stand between this zone and something nothing else is
## holding. Zero for a socket on a machine sitting on the floor, one for a
## socket on a machine that is itself snapped into another, and so on.
##
## Walks the chain by asking, for the body this zone belongs to, which zone is
## holding THAT -- the tree cannot answer it, because a snapped object is never
## reparented under the zone holding it; it stays where it was and is driven.
static func stack_depth(zone: XRToolsSnapZone) -> int:
	var depth := 0
	var z := zone
	# Bounded so a cycle -- which should be impossible, but would otherwise hang
	# the physics frame -- costs a wrong priority rather than the room.
	while depth < 8:
		var body := _owning_body(z)
		if body == null:
			break
		var up := holder_of(body)
		if up == null:
			break
		depth += 1
		z = up
	return depth


## The machine a zone is mounted on: its nearest PhysicsBody3D ancestor.
static func _owning_body(zone: Node3D) -> Node3D:
	var n := zone.get_parent()
	while n != null:
		if n is PhysicsBody3D:
			return n as Node3D
		n = n.get_parent()
	return null


static func _note_held(obj: Node3D, zone: XRToolsSnapZone) -> void:
	if obj == null:
		return
	if zone == null:
		_holder_of.erase(obj)
	else:
		_holder_of[obj] = zone
	_holder_epoch += 1
	XRToolsGrabDriver.wake_all()


## LOCAL PATCH (RetroXR): the zone the preview ghost last lit, so releasing an
## object puts it where the player was shown it would go. Distance alone cannot be
## trusted to agree: the ghost is ranked from the HAND's desired position while the
## drop is ranked from where the object actually IS when it lands, and a plug
## released among sockets 18 mm apart moves far enough between those two moments to
## change the winner.
static var _preview_zone: XRToolsSnapZone = null


# Add support for is_xr_class on XRTools classes
func is_xr_class(xr_name:  String) -> bool:
	return xr_name == "XRToolsSnapZone"


func _enter_tree() -> void:
	if not Engine.is_editor_hint():
		_live_zones.append(self)


## LOCAL PATCH (RetroXR): a grab driver resting in this zone is not ticked (XRToolsGrabDriver.REST_AFTER); the zone
## moving -- its console carried, nudged or falling -- wakes the one driving what it holds.
func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED and is_instance_valid(picked_up_object):
		var driver: Variant = picked_up_object.get("_grab_driver")
		if driver is XRToolsGrabDriver:
			(driver as XRToolsGrabDriver).wake()


func _exit_tree() -> void:
	_live_zones.erase(self)
	# LOCAL PATCH (RetroXR): release whatever we are holding on the way out.
	# A zone goes away with the object it belongs to — a machine deleted with a
	# controller plugged into it takes its ports with it — but the plug lives at
	# the scene root and survives, still recording this zone as its grabber. The
	# next drop() on that plug then calls drop_object() on a freed instance.
	# XRToolsPickable._exit_tree already does the mirror of this.
	if is_instance_valid(picked_up_object):
		drop_object()


## LOCAL PATCH (RetroXR): every zone currently in the tree. A dropped object that
## seated nowhere uses this to say which sockets were in reach and why each one
## declined it, because a zone that refuses an object otherwise does nothing at
## all and the silence is indistinguishable from a socket being full, switched
## off, or simply not quite reached.
static func live_zones() -> Array[XRToolsSnapZone]:
	return _live_zones


## LOCAL PATCH (RetroXR): false keeps this zone out of the held-object preview altogether: a thing in a hand near it is NOT drawn seated in it (to the player that reads as
## the thing having gone in by itself), and is taken only if it is let go within `grab_distance` (Holster.prepare_seat: a cabinet's guns, sticks and guitars).
var show_preview := true

## LOCAL PATCH (RetroXR): where a hand reaches for what this zone HOLDS, when that is not a ball round the zone's
## origin: a box in the zone's own space (a booklet lying in a game case's lid, whose zone stands at its spine
## edge: only a grip within 6 cm of that edge's middle took it, anywhere else on it took the case). Empty, the rule
## is the one XRToolsFunctionPickup always had: within grab_distance of the origin. Taking OUT only: what the zone
## accepts, and its preview, still go by grab_distance.
var reach_box := AABB()
## LOCAL PATCH (RetroXR): with a reach_box, the thing itself inside it (the booklet's own slab under the space a
## hand reaches through). A hand's nearness is its distance to this, so of a booklet two centimetres under the
## hand and a disc's hub five away, the booklet is the nearer. Empty, nearness is to the box's middle.
var reach_core := AABB()
## LOCAL PATCH (RetroXR): a further say on that reach, for what no ball or box can say (a booklet's reach is the
## space over it, and stops at the other half of its case): a world point -> bool, asked only of a hand already
## inside the ball or the box.
var reach_gate: Callable


## LOCAL PATCH (RetroXR): how near a hand at `hand` (world) is to what this zone holds, squared, or -1.0 when it is
## not reaching for it at all (see reach_box, reach_gate). XRToolsFunctionPickup ranks zones by this.
func reaches(hand: Vector3) -> float:
	var near := -1.0
	if reach_box.size == Vector3.ZERO:
		var d := global_position.distance_squared_to(hand)
		if d <= grab_distance * grab_distance:
			near = d
	else:
		var p := global_transform.affine_inverse() * hand
		if reach_box.has_point(p):
			var to := reach_box.get_center()
			if reach_core.size != Vector3.ZERO:
				to = p.clamp(reach_core.position, reach_core.end)
			near = p.distance_squared_to(to)
	if near >= 0.0 and reach_gate.is_valid() and not reach_gate.call(hand):
		return -1.0
	return near


## LOCAL PATCH (RetroXR): whether this zone would accept `obj` if dropped here
## right now (used by the held-object snap preview). Only zones with an explicit
## snap_require participate — generic catch-all zones don't preview.
func can_preview(obj: Node3D) -> bool:
	if not enabled or not show_preview or is_instance_valid(picked_up_object):
		return false
	if snap_require.is_empty() or not obj.is_in_group(snap_require):
		return false
	if not snap_exclude.is_empty() and obj.is_in_group(snap_exclude):
		return false
	if snap_filter.is_valid() and not snap_filter.call(obj):
		return false
	if not gate_refusal(obj, self).is_empty():
		return false
	return true


## LOCAL PATCH (RetroXR): the pose `obj` would occupy if snapped here — this
## zone offset by the object's snap grab point, the same correction
## pickable.pick_up -> create_snap applies and grab_driver's preview ghost draws.
## Zones are compared by this pose, not by their own origin: a plug's grab point
## carries a 180-degree flip and an offset, so zone origins alone rank wrongly.
func snap_pose_for(obj: Node3D) -> Transform3D:
	var t := global_transform
	# LOCAL PATCH (RetroXR): typed, not has_method + a dynamic call - this runs
	# for every zone within reach on every physics tick a hand holds something.
	var pickable := obj as XRToolsPickable
	if pickable != null and is_instance_valid(pickable):
		var gp: XRToolsGrabPoint = pickable._get_grab_point(self, null)
		if gp:
			t = t * gp.transform.affine_inverse()
	elif is_instance_valid(obj) and obj.has_method("_get_grab_point"):
		var gp: XRToolsGrabPoint = obj._get_grab_point(self, null)
		if gp:
			t = t * gp.transform.affine_inverse()
	return t


## LOCAL PATCH (RetroXR): how far a snapped pose can sit from its zone's origin
## - a grab point's own offset, a few centimetres on a plug, a hand's width on
## a cartridge. find_preview_zone rejects a zone by its origin at this slack
## before asking anything of it, so a room's forty zones cost forty distance
## checks per tick and not forty group tests and grab-point calls.
const PREVIEW_ORIGIN_SLACK := 0.3


## LOCAL PATCH (RetroXR): where a held object is SHOWN before release, as an
## offset from the seated pose in this zone's own local metres. Zero for every
## zone but a bay whose media is presented before it goes in — the NES cart sits
## proud of the mouth and slides the last centimetre on release, and a controller
## plug stands off its socket. Local to the zone on purpose: the NES bay's zone
## rides a cradle that hinges, so the offset follows the tray's angle without
## anything here knowing the tray can move.
var preview_offset: Vector3 = Vector3.ZERO


## LOCAL PATCH (RetroXR): the orientation the ghost draws in, relative to this
## zone. Identity for every zone that seats its object as-authored.
##
## A bay driven by MediaSlot or MediaTray does NOT seat its media by the grab
## point the way an ordinary snap zone does -- it reparents the media and writes
## a slot-local pose built from `media_local_basis`. The ghost knew nothing about
## that basis, so a 64DD disk was offered standing on end and then lay flat the
## instant it was let go: the preview and the seat disagreed about rotation while
## agreeing about position, which is exactly what it looked like.
##
## Kept out of `snap_pose_for` for the same reason `preview_offset` is: that one
## also RANKS which of several sockets wins a release, and turning the ranking
## pose would change which socket catches an object dropped between two.
var preview_basis: Basis = Basis.IDENTITY


## LOCAL PATCH (RetroXR): the ghost is drawn at the zone's own origin, turned by
## `preview_basis` alone, without the object's grab point. Set by a bay that
## seats its media that way (MediaSlot): the VHS tape's snap grab point is
## turned 90 degrees to lay it flat, the bay lays it flat again, and a ghost
## that did both was offered on its end.
var preview_at_seat := false


## LOCAL PATCH (RetroXR): a slot on a RAIL, this many metres long, out of the seat along this zone's +Y. What is held at
## it is shown on that line at the depth the hold has it, not standing in the seat: a drawer comes out with the hand from
## the first centimetre and goes in with it to the last. Without it a thing taken out of its seat stays there until the hand
## has left the slot's reach and then catches the hand up in a tenth of a second, faster than the hand (a cabinet's cash box
## of coins: 2 to 6 m/s). Zero for every other zone. Asked through preview_pose_for's `want`, the hold's own place for it.
var preview_rail := 0.0


## LOCAL PATCH (RetroXR): "no hand" for preview_pose_for's `held`. A zero
## basis rather than identity, because identity is a pose a hand can hold.
const NO_HAND := Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)


## LOCAL PATCH (RetroXR): the pose the ghost draws — `snap_pose_for` offset by
## `preview_offset`. Kept apart from snap_pose_for because that one also RANKS
## which of several sockets wins a release; moving the ranking pose would change
## which socket catches a plug dropped between two.
## [param amount] scales the stand-off, so a caller can ease between the seat (0)
## and the offer (1) rather than jumping the object the whole way.
## [param held] is the world basis the HAND wants the object at, before any
## preview blend, for an object whose seat keeps something of the hand's pose:
## a round disc is seated at the spin it was offered at, so its ghost has to
## show that spin or the disc turns on release. An object with no
## preview_basis_for, or a caller with no hand (a restore, a test), gets the
## authored pose.
func preview_pose_for(obj: Node3D, amount: float = 1.0,
		held: Basis = NO_HAND, want: Vector3 = Vector3.INF) -> Transform3D:
	var t := global_transform if preview_at_seat else snap_pose_for(obj)
	# In the ZONE's frame, not the object's: the seat is written as a slot-local
	# pose, so the ghost has to be turned the same way about the same origin.
	if preview_basis != Basis.IDENTITY:
		t.basis = t.basis * preview_basis
	# A zero basis, not identity, is "no hand": a disc held at exactly the
	# world identity is still held at SOME spin relative to its seat.
	if held.determinant() != 0.0 and obj.has_method("preview_basis_for"):
		t.basis = obj.preview_basis_for(t.basis, held)
	if preview_offset != Vector3.ZERO and amount > 0.0:
		t.origin += global_transform.basis * (preview_offset * amount)
	# LOCAL PATCH (RetroXR): on its rail, as far out as the hold has it (see preview_rail).
	if preview_rail > 0.0 and want.is_finite():
		var out := global_transform.basis.y.normalized()
		t.origin += out * clampf((want - t.origin).dot(out), 0.0, preview_rail)
	return t


## LOCAL PATCH (RetroXR): nearest zone that could capture `obj` if released at
## `at` (the HAND's desired object position — not the object's actual one,
## which sits at the zone while previewing). `radius` is the object's bounding
## radius so the preview engages when the object's SURFACE reaches the grab
## sphere — i.e. at the same range the old blue ghost lit (which triggered on
## the Area3D body overlap, not the object centre). Null when none in range.
static func find_preview_zone(obj: Node3D, at: Vector3, radius: float = 0.0) -> XRToolsSnapZone:
	var best: XRToolsSnapZone = null
	var best_d := INF
	# Sockets the hand is at that would not show the ghost, for the log below.
	var turned_down: Array[XRToolsSnapZone] = []
	for z: XRToolsSnapZone in _live_zones:
		if not is_instance_valid(z):
			continue
		var reach: float = z.grab_distance + radius + PREVIEW_ORIGIN_SLACK
		if z.global_position.distance_squared_to(at) > reach * reach:
			continue
		if not z.can_preview(obj):
			if z.global_position.distance_to(at) < z.grab_distance + radius:
				turned_down.append(z)
			continue
		# Ranked by the pose the object would OCCUPY, the same measure
		# _on_target_dropped uses. Ranking by zone origin here and by snapped pose
		# there let the two disagree, which is the ghost lighting on one socket
		# and the plug landing in its neighbour.
		var d := z.snap_pose_for(obj).origin.distance_to(at)
		if d < z.grab_distance + radius and d < best_d:
			best_d = d
			best = z
	# Remembered so the release can honour it — see _on_target_dropped.
	_preview_zone = best
	if best == null and not turned_down.is_empty():
		_log_no_preview(obj, turned_down)
	return best


## LOCAL PATCH (RetroXR): the sockets each held object has already been told
## about in this hold, by its instance id: {zone: true}. Cleared when it is let
## go (report_release), so the next hold says it again.
static var _preview_logged: Dictionary = {}


## The hand has a held object at sockets and none of them lights the ghost:
## say once per socket per hold which socket and why, so a plug that "will not
## go in" says so while it is still in the hand. Sockets of its kind are named
## alone when there are any (a link plug at a console is not told about the
## cartridge slot as well), and catch-all zones, which never preview, not at all.
static func _log_no_preview(obj: Node3D, zones: Array[XRToolsSnapZone]) -> void:
	var fitting: Array[XRToolsSnapZone] = []
	var others: Array[XRToolsSnapZone] = []
	for z in zones:
		if z.snap_require.is_empty() or z.is_ancestor_of(obj) or obj.is_ancestor_of(z):
			continue
		if z._fits_kind(obj):
			fitting.append(z)
		elif z.enabled:
			others.append(z)
	var shown := fitting if not fitting.is_empty() else others
	var id := obj.get_instance_id()
	var told: Dictionary = _preview_logged.get(id, {})
	for z in shown:
		if told.has(z):
			continue
		told[z] = true
		print("[Snap] held %s at %s: no preview -- %s" % [
			_object_label(obj), _zone_label(z), z._why_no_preview(obj)])
	_preview_logged[id] = told


## Why can_preview says no, test by test.
func _why_no_preview(obj: Node3D) -> String:
	if not enabled:
		return "switched off"
	if is_instance_valid(picked_up_object):
		return "already holds %s" % picked_up_object.name
	if not obj.is_in_group(snap_require):
		return "takes %s only, and this is %s" % [snap_require, _kind_of(obj)]
	if not snap_exclude.is_empty() and obj.is_in_group(snap_exclude):
		return "refuses %s" % snap_exclude
	if snap_filter.is_valid() and not snap_filter.call(obj):
		return "its own test (%s) refused it" % snap_filter.get_method()
	var gated := gate_refusal(obj, self)
	if not gated.is_empty():
		return "the object says no: %s" % gated
	return "no reason found"


func _ready():
	# LOCAL PATCH (RetroXR): see _notification -- this zone moving wakes the grab driver it holds.
	set_notify_transform(true)

	# Set collision shape radius
	if has_node("CollisionShape3D") and "radius" in $CollisionShape3D.shape:
		$CollisionShape3D.shape.radius = grab_distance

	# Add important connections
	if not body_entered.is_connected(_on_snap_zone_body_entered):
		body_entered.connect(_on_snap_zone_body_entered)
	if not body_exited.is_connected(_on_snap_zone_body_exited):
		body_exited.connect(_on_snap_zone_body_exited)

	# Perform updates
	_update_snap_mode()

	# Perform the initial object check when next idle
	if not Engine.is_editor_hint():
		_initial_object_check.call_deferred()


# Called on each frame to update the pickup
func _process(_delta):
	# Skip if in editor or not enabled
	if Engine.is_editor_hint() or not enabled:
		return

	# Skip if we aren't doing range-checking
	if snap_mode != SnapMode.RANGE:
		return

	# Skip if already holding a valid object
	if is_instance_valid(picked_up_object):
		return

	# Check for any object in range that can be grabbed
	for o in _object_in_grab_area:
		# skip objects that can not be picked up
		if not o.can_pick_up(self):
			continue

		# pick up our target
		pick_up_object(o)
		return


# Pickable Method: snap-zone can be grabbed if holding object
func can_pick_up(by: Node3D) -> bool:
	# Refuse if not enabled
	if not enabled:
		return false

	# Refuse if no object is held
	if not is_instance_valid(picked_up_object):
		return false

	# Refuse if the grab-by is not in the required group
	if not grab_require.is_empty() and not by.is_in_group(grab_require):
		return false

	# Refuse if the grab-by is in the excluded group
	if not grab_exclude.is_empty() and by.is_in_group(grab_exclude):
		return false

	# Grab is permitted
	return true


# Pickable Method: Snap points can't be picked up
func is_picked_up() -> bool:
	return false


# Pickable Method: Gripper-actions can't occur on snap zones
func action():
	pass


# Ignore highlighting requests from XRToolsFunctionPickup
func request_highlight(from : Node, on : bool = true) -> void:
	if is_instance_valid(picked_up_object):
		picked_up_object.request_highlight(from, on)


# Pickable Method: Object being grabbed from this snap zone
func pick_up(_by: Node3D) -> void:
	pass


# Pickable Method: Player never graps snap-zone
func let_go(_by: Node3D, _p_linear_velocity: Vector3, _p_angular_velocity: Vector3) -> void:
	pass


# Pickup Method: Drop the currently picked up object
func drop_object() -> void:
	if not is_instance_valid(picked_up_object):
		return

	# let go of this object
	_note_held(picked_up_object, null)
	picked_up_object.let_go(self, Vector3.ZERO, Vector3.ZERO)
	picked_up_object = null
	# LOCAL PATCH (RetroXR): see pick_up_object. Bodies still inside re-enter
	# on the next physics step. Empty, it watches only while a hand holds
	# something (_wants_monitoring): a hand pulling the object out is counted a
	# moment after this, and switches every empty zone back on then.
	monitoring = _wants_monitoring()
	has_dropped.emit()
	highlight_updated.emit(self, enabled)
	# LOCAL PATCH (RetroXR): the ghost may come back now that the zone is free
	_update_close_highlight()


# Check for an initial object pickup
func _initial_object_check() -> void:
	# Check for an initial object
	if initial_object:
		# Force pick-up the initial object
		pick_up_object(get_node(initial_object))
	else:
		# Show highlight when empty and enabled
		highlight_updated.emit(self, enabled)

	# Stop any audio from initial pickup
	var audio := get_node("AudioStreamPlayer3D") if has_node("AudioStreamPlayer3D") else null

	# Only stop if the user doesn't intend to auto-play
	if audio is AudioStreamPlayer3D and !audio.autoplay:
		audio.stop()

	# LOCAL PATCH (RetroXR): an empty zone starts out not watching unless a hand
	# holds something (see _wants_monitoring).
	_apply_monitoring()


# Called when a body enters the snap zone
func _on_snap_zone_body_entered(target: Node3D) -> void:
	# Ignore objects already known about
	if _object_in_grab_area.find(target) >= 0:
		return

	# Reject objects which don't support picking up
	if not target.has_method('pick_up'):
		return

	# Reject objects not in the required snap group
	if not snap_require.is_empty() and not target.is_in_group(snap_require):
		return

	# Reject objects in the excluded snap group
	if not snap_exclude.is_empty() and target.is_in_group(snap_exclude):
		return

	# LOCAL PATCH (RetroXR): owner-supplied acceptance test (media matching)
	if snap_filter.is_valid() and not snap_filter.call(target):
		return

	# Reject climbable objects
	if target is XRToolsClimbable:
		return

	# Add to the list of objects in grab area
	_object_in_grab_area.push_back(target)

	# If this snap zone is configured to snap objects that are dropped, then
	# start listening for the objects dropped signal
	if snap_mode == SnapMode.DROPPED and target.has_signal("dropped"):
		target.connect("dropped", _on_target_dropped, CONNECT_DEFERRED)

	# LOCAL PATCH (RetroXR): re-evaluate the highlight when this object's
	# held-state changes — an object snapped into a NEIGHBORING zone stays
	# inside our grab sphere forever (no body_exited), which used to leave
	# the ghost lit permanently.
	if target.has_signal("picked_up") and not target.is_connected("picked_up", _on_area_object_state_changed):
		target.connect("picked_up", _on_area_object_state_changed, CONNECT_DEFERRED)
	if target.has_signal("dropped") and not target.is_connected("dropped", _on_area_object_state_changed):
		target.connect("dropped", _on_area_object_state_changed, CONNECT_DEFERRED)

	# Show highlight when something could be snapped
	_update_close_highlight()


# Called when a body leaves the snap zone
func _on_snap_zone_body_exited(target: Node3D) -> void:
	forget_object(target)


## Forget an overlap immediately when external state teleports an object away.
## Physics will normally call this through body_exited, but network restores
## must close neighbouring sockets, release, and move a plug in one operation;
## retaining the old overlap until the next tick lets a deferred dropped signal
## re-seat it in an adjacent zone first.
func forget_object(target: Node3D) -> void:
	_object_in_grab_area.erase(target)
	if target.has_signal("dropped") and target.is_connected("dropped", _on_target_dropped):
		target.disconnect("dropped", _on_target_dropped)
	if target.has_signal("picked_up") and target.is_connected("picked_up", _on_area_object_state_changed):
		target.disconnect("picked_up", _on_area_object_state_changed)
	if target.has_signal("dropped") and target.is_connected("dropped", _on_area_object_state_changed):
		target.disconnect("dropped", _on_area_object_state_changed)
	_update_close_highlight()


## LOCAL PATCH (RetroXR): take `target` as if it had just come into the grab area, when it
## is inside it. An object that never left the area while this zone held it or was
## off (a disk ejected to a drive's mouth and taken from there) gets no body_entered
## when the zone is free again, so without this it was never a candidate and a drop
## right at the mouth fell through the drive.
func reconsider_object(target: Node3D) -> void:
	if not is_instance_valid(target):
		return
	forget_object(target)
	var inside := target is PhysicsBody3D and overlaps_body(target as PhysicsBody3D)
	var shape := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if not inside and shape != null and shape.shape is SphereShape3D:
		inside = target.global_position.distance_to(shape.global_position) <= (shape.shape as SphereShape3D).radius
	if inside:
		_on_snap_zone_body_entered(target)


# LOCAL PATCH (RetroXR): true when the object could still be snapped here —
# objects currently snapped INTO a snap zone (this one or a neighbor) don't
# count. Hand-held and free-lying objects do.
func _is_candidate_available(o: Node3D) -> bool:
	if not o.has_method("is_picked_up") or not o.is_picked_up():
		return true
	var driver: Variant = o.get("_grab_driver")
	# The holder may be gone (a hand's rig freed with the thing still in it): `freed is Class` is an error.
	if driver and driver.primary and is_instance_valid(driver.primary.by) and driver.primary.by is XRToolsSnapZone:
		return false
	return true


# LOCAL PATCH (RetroXR): recompute and emit the close-highlight state.
func _update_close_highlight() -> void:
	if not enabled or is_instance_valid(picked_up_object):
		close_highlight_updated.emit(self, false)
		return
	for o in _object_in_grab_area:
		if is_instance_valid(o) and _is_candidate_available(o):
			close_highlight_updated.emit(self, true)
			return
	close_highlight_updated.emit(self, false)


# LOCAL PATCH (RetroXR): an object in our grab area was picked up or dropped
# somewhere (by a hand, another zone, or us) — refresh the ghost.
func _on_area_object_state_changed(_target: Node3D) -> void:
	_update_close_highlight()


# Test if this snap zone has a picked up object
func has_snapped_object() -> bool:
	return is_instance_valid(picked_up_object)


# Pick up the specified object
func pick_up_object(target: Node3D) -> void:
	# check if already holding an object
	if is_instance_valid(picked_up_object):
		# skip if holding the target object
		if picked_up_object == target:
			return
		# holding something else? drop it
		drop_object()

	# skip if target null or freed
	if not is_instance_valid(target):
		return

	# Pick up our target. Note, target may do instant drop_and_free
	picked_up_object = target
	# LOCAL PATCH (RetroXR): remember who holds what, so a driver can work out
	# how deep it sits and run after the one above it. See stack_depth.
	_note_held(target, self)
	if has_node("AudioStreamPlayer3D"):
		var player = get_node("AudioStreamPlayer3D")
		if is_instance_valid(player):
			if player.playing:
				player.stop()
			player.stream = stash_sound
			player.play()

	target.pick_up(self)

	# If object picked up then emit signal
	if is_instance_valid(picked_up_object):
		has_picked_up.emit(picked_up_object)
		highlight_updated.emit(self, false)
		# LOCAL PATCH (RetroXR): a full zone ignores every enter and drop until
		# it lets go, so its Area3D need not monitor for the hold - a room's
		# thirty-odd sockets and bays were a measurable slice of the physics
		# step in overlap bookkeeping alone. The overlap list is flushed here
		# and rebuilt by the entered callbacks when monitoring returns in
		# drop_object.
		for o in _object_in_grab_area.duplicate():
			forget_object(o)
		monitoring = false


# Called when the enabled property has been modified
func _set_enabled(p_enabled: bool) -> void:
	enabled = p_enabled
	if is_inside_tree:
		highlight_updated.emit(
			self,
			enabled and not is_instance_valid(picked_up_object))
	# LOCAL PATCH (RetroXR): the close ghost follows the enabled state too
	_update_close_highlight()


# Called when the grab distance has been modified
func _set_grab_distance(new_value: float) -> void:
	grab_distance = new_value
	if is_inside_tree() and $CollisionShape3D:
		$CollisionShape3D.shape.radius = grab_distance


# Called when the snap mode property has been modified
func _set_snap_mode(new_value: SnapMode) -> void:
	snap_mode = new_value
	if is_inside_tree():
		_update_snap_mode()


# Handle changes to the snap mode
func _update_snap_mode() -> void:
	match snap_mode:
		SnapMode.DROPPED:
			# Disable _process as we aren't using RANGE pickups
			set_process(false)

			# Start monitoring all objects in range for drop
			for o in _object_in_grab_area:
				o.connect("dropped", _on_target_dropped, CONNECT_DEFERRED)

		SnapMode.RANGE:
			# Enable _process to scan for RANGE pickups
			set_process(true)

			# Clear any dropped signal hooks
			for o in _object_in_grab_area:
				o.disconnect("dropped", _on_target_dropped)


# Called when a target in our grab area is dropped
func _on_target_dropped(target: Node3D) -> void:
	# Skip if not enabled
	if not enabled:
		_note_refusal(target, "switched off")
		return

	# Skip if already holding a valid object
	if is_instance_valid(picked_up_object):
		_note_refusal(target, "already holds %s" % picked_up_object.name)
		return

	# Skip if the target is not valid
	if not is_instance_valid(target):
		return

	# LOCAL PATCH (RetroXR): zones close enough to overlap — the NES's two
	# controller ports sit 18 mm apart inside 30 mm grab spheres, and its A/V
	# sockets the same — hold the object in several grab areas at once, and this
	# handler fires on every one of them. Without a tiebreak the winner is whichever
	# area the object entered FIRST, decided by approach direction rather than aim.
	#
	# The preview ghost decides, and decides ALONE. It is what the player was shown,
	# so it is the only answer that cannot surprise them. Every other zone stands
	# down; the ghost skips the distance test entirely.
	#
	# It has to be the sole decider, not merely preferred: an earlier version had
	# the others yield to the ghost while the ghost still ran the distance test
	# below, so whenever the ghost was not ALSO the nearest by snapped pose it
	# yielded to a zone that had already yielded to it, and the object fell through
	# every zone onto the floor. That is the "sometimes it just drops" case.
	#
	# Membership of `_object_in_grab_area` carries every acceptance test in
	# _on_snap_zone_body_entered, and is set in the same breath as the `dropped`
	# connection, so a zone that has it will really receive this callback.
	var ghost: XRToolsSnapZone = _preview_zone
	var ghost_can_take: bool = is_instance_valid(ghost) and ghost.enabled 		and not is_instance_valid(ghost.picked_up_object) 		and ghost._object_in_grab_area.has(target)
	if ghost_can_take:
		if ghost != self:
			_note_refusal(target, "the preview showed it going into %s" % _zone_label(ghost))
			return
	else:
		# Nothing previewed — an object let go without a ghost ever lighting. Fall
		# back to the nearest snapped pose. Strict, so the nearest never yields and
		# a tie falls back to entry order.
		var mine := snap_pose_for(target).origin.distance_squared_to(target.global_position)
		for z: XRToolsSnapZone in _live_zones:
			if z == self or not is_instance_valid(z):
				continue
			if not z.enabled or is_instance_valid(z.picked_up_object):
				continue
			if not z._object_in_grab_area.has(target):
				continue
			if z.snap_pose_for(target).origin.distance_squared_to(target.global_position) < mine:
				_note_refusal(target, "%s was nearer, and nothing was previewed" % _zone_label(z))
				return

	# LOCAL PATCH (RetroXR): the object's own gate, asked now rather than on reach.
	var gated := gate_refusal(target, self)
	if not gated.is_empty():
		_note_refusal(target, "the object says no: %s" % gated)
		return

	# Pick up the target if we can
	if target.can_pick_up(self):
		pick_up_object(target)
	else:
		_note_refusal(target, "the object would not go in (can_pick_up refused)")


# --- LOCAL PATCH (RetroXR): why a release went into no socket -----------------

## How far past a zone's own grab sphere an object let go still counts as let go
## AT that zone, for the report. Generous: the question it answers is "I was
## aiming at that socket", and a hand that never reached the sphere is the
## commonest answer.
const RELEASE_REPORT_REACH := 0.15

## How long after a release the report waits. The zones take a release in
## deferred `dropped` handlers, and a socket's own seating can take a physics
## tick after that, so the object's state is read only once all of it has run.
const RELEASE_REPORT_DELAY := 0.1

## What each zone that was handed a release said, by the object's instance id:
## {zone: reason}. Written in _on_target_dropped, read and cleared by the report.
static var _release_refusals: Dictionary = {}


func _note_refusal(target: Node3D, reason: String) -> void:
	if not is_instance_valid(target):
		return
	var id := target.get_instance_id()
	if not _release_refusals.has(id):
		_release_refusals[id] = {}
	(_release_refusals[id] as Dictionary)[self] = reason


## Called by XRToolsPickable.let_go once the object has been let go by its last
## hand. If shortly afterwards it is in no socket, and there were sockets near it,
## one [Snap] line says why each of them did not take it. Nothing is printed for
## an object put down away from every socket, or one that went in.
static func report_release(obj: Node3D) -> void:
	if not is_instance_valid(obj):
		return
	_preview_logged.erase(obj.get_instance_id())
	if not obj.is_inside_tree():
		return
	obj.get_tree().create_timer(RELEASE_REPORT_DELAY, true, true).timeout.connect(
		_report_release_now.bind(obj.get_instance_id()))


static func _report_release_now(id: int) -> void:
	var recorded: Dictionary = _release_refusals.get(id, {})
	_release_refusals.erase(id)
	var obj := instance_from_id(id) as Node3D
	if obj == null or not obj.is_inside_tree():
		return
	# In a socket (or back in a hand): nothing went wrong.
	if obj.has_method("is_picked_up") and obj.is_picked_up():
		return
	var near: Array[XRToolsSnapZone] = []
	for z: XRToolsSnapZone in _live_zones:
		if not is_instance_valid(z) or not z.is_inside_tree() or z.is_ancestor_of(obj) or obj.is_ancestor_of(z):
			continue
		# A switched-off zone of another kind is a socket the machine does not
		# have (a handheld's unused card and controller slots): not worth a word.
		if not z.enabled and not z._fits_kind(obj):
			continue
		if z.global_position.distance_to(obj.global_position) <= z.grab_distance + RELEASE_REPORT_REACH:
			near.append(z)
	if near.is_empty():
		return
	# A socket of its kind nearby is the one the player meant: report those alone,
	# so a plug let go at a console's link socket is not buried under the console's
	# A/V and controller sockets saying they take something else.
	var fitting: Array[XRToolsSnapZone] = []
	for z in near:
		if z._fits_kind(obj):
			fitting.append(z)
	var shown := fitting if not fitting.is_empty() else near
	var parts: PackedStringArray = []
	for z in shown:
		var why: String = recorded.get(z, "")
		if why.is_empty():
			why = z._why_not(obj)
		parts.append("%s: %s" % [_zone_label(z), why])
	print("[Snap] %s let go near %d socket%s and went into none%s -- %s" % [
		_object_label(obj), near.size(), "" if near.size() == 1 else "s",
		"" if not fitting.is_empty() else " (none of them takes this kind)",
		"; ".join(parts)])


## Whether `obj` is the kind this zone takes, by the zone's group tests alone.
func _fits_kind(obj: Node3D) -> bool:
	if not obj.has_method("pick_up"):
		return false
	if not snap_require.is_empty() and not obj.is_in_group(snap_require):
		return false
	if not snap_exclude.is_empty() and obj.is_in_group(snap_exclude):
		return false
	return true


## Why this zone would not take `obj`, worked out from its acceptance tests in
## the order _on_snap_zone_body_entered and _on_target_dropped make them. For a
## zone the release never reached, which is most often a hand that stopped short.
func _why_not(obj: Node3D) -> String:
	if not enabled:
		return "switched off"
	if is_instance_valid(picked_up_object):
		return "already holds %s" % picked_up_object.name
	if not obj.has_method("pick_up"):
		return "cannot take an object that is not pickable"
	if not snap_require.is_empty() and not obj.is_in_group(snap_require):
		return "takes %s only, and this is %s" % [snap_require, _kind_of(obj)]
	if not snap_exclude.is_empty() and obj.is_in_group(snap_exclude):
		return "refuses %s" % snap_exclude
	if snap_filter.is_valid() and not snap_filter.call(obj):
		return "its own test (%s) refused it" % snap_filter.get_method()
	if obj is XRToolsClimbable:
		return "cannot take a climbable"
	var body := obj as CollisionObject3D
	if body != null and (body.collision_layer & collision_mask) == 0:
		return "does not see its collision layer (layer %d, the socket watches %d)" % [
			body.collision_layer, collision_mask]
	if not _object_in_grab_area.has(obj):
		return "it never reached the socket: %.0f mm from it, and the socket takes within about %.0f mm" % [
			global_position.distance_to(obj.global_position) * 1000.0, grab_distance * 1000.0]
	var gated := gate_refusal(obj, self)
	if not gated.is_empty():
		return "the object says no: %s" % gated
	if snap_mode != SnapMode.DROPPED:
		return "takes on reach, not on release"
	if obj.has_method("can_pick_up") and not obj.can_pick_up(self):
		return "the object would not go in (can_pick_up refused)"
	return "no reason found; it was in reach and of its kind"


## The socket, by the node that owns it and its own name: "GameBoyColor/LinkPort".
static func _zone_label(z: XRToolsSnapZone) -> String:
	if not is_instance_valid(z):
		return "?"
	var owner_node := z.get_parent()
	while owner_node != null and owner_node.get_parent() != null and not (owner_node is RigidBody3D):
		owner_node = owner_node.get_parent()
	var where := str(owner_node.name) if owner_node != null else "?"
	return "%s/%s" % [where, str(owner_node.get_path_to(z)) if owner_node != null else str(z.name)]


## The object, with what kind of thing it is when it says.
static func _object_label(obj: Node3D) -> String:
	var lead := obj.get_parent()
	var name_part := "%s/%s" % [lead.name, obj.name] if lead != null and not (lead is Window) else str(obj.name)
	return "%s (%s)" % [name_part, _kind_of(obj)]


## A plug's connector when it has one, else the groups it is in that are not the
## engine's own.
static func _kind_of(obj: Node3D) -> String:
	var connector: Variant = obj.get("connector")
	if connector is String and not (connector as String).is_empty():
		return "plug %s" % connector
	var groups: PackedStringArray = []
	for g in obj.get_groups():
		if not str(g).begins_with("_"):
			groups.append(str(g))
	return "in groups [%s]" % ", ".join(groups) if not groups.is_empty() else "in no group"
