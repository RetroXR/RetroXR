## RobPiece — one of R.O.B.'s pieces (the Gyro Set and the Block Set), the base of
## each: its rig is the model's own (RobGeometry.PARTS, from RetroXR-models
## nintendo/nes/rob-parts) and its body a primitive on it. docs/dev/rob.md.
##
## A piece is always in one of five places, and follows what holds it:
##   FREE    loose in the room, Jolt's;
##   SEATED  standing in another piece's seat (a gyro in a holder's cup, on a tray's
##           cap or on the spinner; a block on a tray's dish or on another block);
##   KEYED   its T key in a robot's slot (the holder, the tray, the spinner, a block
##           tray), so it turns, lifts and is carried with the robot's base;
##   ON_HAND a hand attachment slipped over one of the robot's hands;
##   HELD    between the robot's closed hands.
## Every follower is frozen and put where its holder says, every physics tick. A hand
## taking it lets go of all of it; letting it go settles it: into a slot, onto a hand
## or into a seat when it is near enough, else it falls (settle()).
##
## The anchors are the model's: SlotNAnchor (a key), GyroSeat*/BlockSeat/Stack
## (seats), GripAnchor (where the hands close), HandSocketAnchor (a hand attachment's
## origin on the robot's GripL/RAnchor).
class_name RobPiece
extends XRToolsPickable

const GROUP := &"rob_piece"

enum { FREE, SEATED, KEYED, ON_HAND, HELD }
const MODE_NAMES := ["free", "seated", "keyed", "on_hand", "held"]

## A piece let go by a hand this near a free seat stands in it; the robot sets one
## down where the model puts every seat, so its reach is tighter. Let go by hand,
## the reaches are generous: placed in a headset or by the laser, 5 cm and 35
## degrees were too tight to hit, and nothing showed what was missed.
const SEAT_REACH := 0.06
const ROB_SEAT_REACH := 0.015
## A keyed piece let go this near its slot, and turned this little from it, keys in.
const KEY_REACH := 0.10
const KEY_YAW_DEG := 60.0
## A hand attachment let go this near a robot hand slips onto it.
const HAND_REACH := 0.08
## Let go this near the place it was just taken out of, it goes back in.
const BACK_REACH := 0.025
## Let go (by the robot's hands or a player's) upright over a free seat, a piece
## FALLS INTO it: a cup is a funnel, and a dish or a block's top locates what comes
## down on it. Caught as it comes within FALL_CATCH above the seat (a cup's rim
## stands 6 mm over its seat), ROB_SEAT_REACH across, for FALL_TIME after the let-go.
## The spinner's cup is one lift stop below the top: let go at the top, a gyro is
## 16.5 mm over it, and used to be left loose on the motor box, through the spindle.
const FALL_CATCH := 0.012
const FALL_UNDER := 0.008
const FALL_TIME := 1.5
const FALL_TILT_DEG := 30.0
## How far a piece's menu looks for a R.O.B. to put it on ("Put on R.O.B.").
const MENU_REACH := 2.0

## "nes" (gray) or "hvc" (the Famicom sets' cream and maroon).
@export var variant: String = "nes"

## The piece rebuilt itself in another shape (a block tray keyed into another slot):
## a mod that dressed it dresses it again.
signal reshaped

var mode := FREE
var _rig: Dictionary = {}
var _host: Node3D = null
var _host_anchor := ""
var _seat_yaw := 0.0


# ── What each kind says about itself (overridden) ───────────────────────────────

## The RobGeometry.PARTS key.
func part() -> String:
	return ""


func save_type() -> String:
	return ""


## "gyro" or "block" for a piece the robot's hands can take, else "".
func grip_kind() -> String:
	return ""


## What stands in this piece's seats: "gyro", "block" or "" for none.
func seat_kind() -> String:
	return ""


func seat_names() -> Array[String]:
	return []


## The anchor this piece keys into a robot by, and the robot slot it goes in.
func key_anchor() -> String:
	return ""


func key_slot() -> int:
	return 0


## Every robot slot the piece fills when keyed (the holder and the tray take two).
func key_slots() -> Array[int]:
	return [key_slot()] if key_slot() > 0 else []


func _build_primitive() -> void:
	pass


## Before _ready (a save or a spawn): which piece it is.
func apply_identity(data: Dictionary) -> void:
	variant = str(data.get("variant", "nes"))


func identity() -> Dictionary:
	return {"variant": variant}


# ── Built ──────────────────────────────────────────────────────────────────────

func rows() -> Array:
	return RobGeometry.PARTS.get(part(), [])


func _ready() -> void:
	super()
	add_to_group(GROUP)
	_rig = RobPrim.build_rig(self, rows())
	_build_primitive()
	picked_up.connect(_on_picked_up)
	dropped.connect(_on_dropped)
	# The laser (and the desktop's hand) carries by the ray, which says only these.
	ray_grabbed.connect(func(_p: Variant, _by: Variant) -> void: _on_picked_up(_p))
	ray_dropped.connect(_on_dropped)


## Whether a player has `p` (a hand's grab or the laser's): what is_picked_up()
## alone misses for a ray-carried thing.
static func player_holds(p: Node) -> bool:
	var pk := p as XRToolsPickable
	return pk != null and (pk.is_picked_up() or pk.ray_holder != null)


func rig(node_name: String) -> Node3D:
	return _rig.get(node_name) as Node3D


## Build the rig and the stand-in again from rows() as they are now (part() has
## changed): the old nodes go, the new come, and `reshaped` says so.
func _rebuild() -> void:
	for n: Node in _rig.values():
		if is_instance_valid(n) and n.get_parent() == self:
			remove_child(n)
			n.queue_free()
	_rig = RobPrim.build_rig(self, rows())
	_build_primitive()
	print("[ROB] %s reshaped as %s" % [name, part()])
	reshaped.emit()


## An anchor's rest transform in the piece's own frame.
func anchor_local(node_name: String) -> Transform3D:
	return RobPrim.rest_xform(rows(), node_name)


func anchor_xform(node_name: String) -> Transform3D:
	return global_transform * anchor_local(node_name)


## Where what stands in `seat` is put: the anchor, unless the seat itself moves (a
## gyro tray's cap goes down under a gyro).
func seat_xform(seat: String) -> Transform3D:
	return anchor_xform(seat)


func anchor_global(node_name: String) -> Vector3:
	return anchor_xform(node_name).origin


func host() -> Node3D:
	return _host if _host != null and is_instance_valid(_host) else null


func host_anchor() -> String:
	return _host_anchor


func held_by() -> NesRob:
	return host() as NesRob if mode == HELD else null


## Free to be taken by a robot's hands: not in a player's hand, not already held.
## What stands on it goes with it (a block taken out of a stack lifts the blocks on
## it, which ride in their seats).
func can_be_taken() -> bool:
	# A menu tile's picture of a set is in another world, never the room's.
	if has_meta(&"rob_picture"):
		return false
	return not (player_holds(self) or mode == HELD or mode == KEYED or mode == ON_HAND)


## This piece and everything standing on it, bottom first.
func stack_above() -> Array[RobPiece]:
	var out: Array[RobPiece] = [self]
	var i := 0
	while i < out.size() and out.size() < 32:
		for seat: String in out[i].seat_names():
			var up := out[i].occupant(seat)
			if up != null and not out.has(up):
				out.append(up)
		i += 1
	return out


## Knocked by a robot's hand or what it carries: off its seat with everything on it,
## loose and moving the way it was hit.
func knock(push: Vector3) -> void:
	var chain := stack_above()
	print("[ROB] %s knocked off %s%s" % [name, host().name if host() != null else "the table",
		(" with %d on it" % (chain.size() - 1)) if chain.size() > 1 else ""])
	for p: RobPiece in chain:
		if p.mode == SEATED:
			p._set_free(true)
	for p: RobPiece in chain:
		p.freeze = false
		p.sleeping = false
		p.linear_velocity = push * (1.0 + 0.15 * chain.find(p))
		p.angular_velocity = Vector3(push.z, 0.0, -push.x) * 12.0


## What stands in `seat` on this piece, or null.
func occupant(seat: String) -> RobPiece:
	for n: Node in get_tree().get_nodes_in_group(GROUP):
		var p := n as RobPiece
		if p != null and p != self and p.mode == SEATED and p.host() == self and p.host_anchor() == seat:
			return p
	return null


# ── Following what holds it ────────────────────────────────────────────────────

func _physics_process(delta: float) -> void:
	if mode == FREE:
		_fall_step(delta)
		return
	var h := host()
	if h == null or not h.is_inside_tree():
		print("[ROB] %s: what held it (%s) is gone; it falls" % [name, MODE_NAMES[mode]])
		_set_free(true)
		return
	# A host being deleted (Vanish) shrinks and sinks through the floor for 0.3 s
	# before it leaves the tree: followed, this piece went down with it, and was
	# set loose under the floor, a pad standing in a gyro tray with it and the pad's
	# cord stretched up to the console. It is gone now, as far as this piece goes.
	if Vanish.is_vanishing(h):
		print("[ROB] %s: what held it (%s, %s) is being deleted; it falls where it is" % [name, h.name, MODE_NAMES[mode]])
		_set_free(true)
		return
	freeze = true
	global_transform = _rest_on_seat(target_xform()) if mode == HELD else target_xform()


## Seconds left in which a piece just let go is caught by a seat it falls onto.
var _fall_left := 0.0
var _fall_from := Vector3.INF
var _fall_last_y := INF


## Let go over a seat: from now it may fall into one (_fall_step).
func _let_fall() -> void:
	_fall_left = FALL_TIME
	_fall_from = global_position
	_fall_last_y = global_position.y


func _fall_step(delta: float) -> void:
	if _fall_left <= 0.0:
		return
	_fall_left -= delta
	if player_holds(self):
		_fall_left = 0.0
		return
	if freeze:
		return
	var at := global_position
	var last_y := _fall_last_y
	_fall_last_y = at.y
	if linear_velocity.y > 0.02 or global_basis.y.normalized().dot(Vector3.UP) < cos(deg_to_rad(FALL_TILT_DEG)):
		return
	# Between this tick and the last it may have passed the whole band (18 mm a tick
	# after a 6 cm fall): any seat whose band the step crossed.
	var p := _seat_under(at, ROB_SEAT_REACH, FALL_CATCH, maxf(last_y - at.y, 0.0) + FALL_UNDER)
	if p.is_empty():
		return
	_fall_left = 0.0
	print("[ROB] %s fell %.0f mm into %s %s" % [name, maxf(_fall_from.y - (p["pose"] as Transform3D).origin.y, 0.0) * 1000.0,
		(p["host"] as Node).name, p["anchor"]])
	_take_place(p)


## The seat a held piece was lowered onto (or is being taken out of): {host, anchor}.
## It cannot go down through it, so it rests there while the hands go on down (a
## gyro's claws slide down its tube), until they come back up to it or turn away.
var _rest: Dictionary = {}
var _held_last_y := INF


## Held, and set down on a seat the hands have gone on below.
func is_resting() -> bool:
	return mode == HELD and not _rest.is_empty()


func rests_on(piece: RobPiece, seat: String) -> bool:
	return is_resting() and _rest["host"] == piece and String(_rest["anchor"]) == seat


func _rest_on_seat(xf: Transform3D) -> Transform3D:
	var last_y := _held_last_y
	_held_last_y = xf.origin.y
	if _rest.is_empty() and last_y != INF and xf.origin.y < last_y:
		# Coming down: a free seat the hold passed this tick.
		var p := _seat_under(xf.origin, ROB_SEAT_REACH, 0.0, last_y - xf.origin.y + 0.0005)
		if not p.is_empty():
			_rest = {"host": p["host"], "anchor": p["anchor"]}
			print("[ROB] %s rests on %s %s; the hands go on down" % [name, (p["host"] as Node).name, p["anchor"]])
	if _rest.is_empty():
		return xf
	var on := _rest["host"] as RobPiece
	if on != null and is_instance_valid(on) and on.occupant(String(_rest["anchor"])) == null:
		var seat := on.anchor_global(String(_rest["anchor"]))
		if xf.origin.y < seat.y and Vector2(seat.x - xf.origin.x, seat.z - xf.origin.z).length() <= ROB_SEAT_REACH:
			xf.origin.y = seat.y
			return xf
	_rest = {}
	return xf


## Where its holder puts it now.
func target_xform() -> Transform3D:
	var h := host()
	match mode:
		SEATED:
			var piece := h as RobPiece
			var seat := piece.seat_xform(_host_anchor)
			return Transform3D(seat.basis * Basis(Vector3.UP, _seat_yaw), seat.origin)
		KEYED:
			var rob := h as NesRob
			return rob.global_transform * RobPrim.rest_xform(RobGeometry.ROB, _host_anchor) \
				* anchor_local(key_anchor()).affine_inverse()
		ON_HAND:
			var rob := h as NesRob
			return (rob.rig(_host_anchor).global_transform
				* anchor_local("HandSocketAnchor").affine_inverse())
		HELD:
			var rob := h as NesRob
			var grip := anchor_local("GripAnchor").origin
			return rob.hold_xform() * Transform3D(Basis.IDENTITY, -grip)
	return global_transform


func _set_mode(m: int, h: Node3D, anchor_name: String) -> void:
	var was := mode
	# A follower is kinematic and stands inside its holder's shapes (a key in its
	# slot, a gyro in its cup): never let the two push each other.
	if _host != null and is_instance_valid(_host) and _host is PhysicsBody3D and _host != h:
		remove_collision_exception_with(_host)
	if h is PhysicsBody3D:
		add_collision_exception_with(h)
	mode = m
	_host = h
	_host_anchor = anchor_name
	_fall_left = 0.0
	if m != HELD:
		_rest = {}
	if m != FREE:
		freeze = true
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		global_transform = _rest_on_seat(target_xform()) if m == HELD else target_xform()
	print("[ROB] %s %s -> %s%s" % [name, MODE_NAMES[was], MODE_NAMES[m],
		(" (%s %s)" % [h.name, anchor_name]) if h != null else ""])
	_mode_changed(was)


## For a kind that reacts to being moved (the tray's caps, a hand on a robot).
func _mode_changed(_was: int) -> void:
	pass


## Loose again; `fall` unfreezes it to drop.
func _set_free(fall: bool) -> void:
	var was_held := held_by()
	if was_held != null:
		was_held.forget_held(self)
	_set_mode(FREE, null, "")
	if fall and not player_holds(self):
		freeze = false
		sleeping = false


func seat_on(piece: RobPiece, seat: String) -> void:
	_seat_yaw = 0.0
	_set_mode(SEATED, piece, seat)


func key_into(rob: NesRob, slot: int) -> void:
	_set_mode(KEYED, rob, "Slot%dAnchor" % slot)


## The robot's hands closed on it.
func rob_take(rob: NesRob) -> void:
	# Taken out of a seat by hands closed below it: it stays on the seat until they lift it.
	_rest = {"host": host(), "anchor": _host_anchor} if mode == SEATED else {}
	_held_last_y = INF
	_set_mode(HELD, rob, "")


## The robot's hands opened: it stands in the seat under it, or falls.
func rob_release(rob: NesRob) -> void:
	if host() != rob:
		return
	_set_free(false)
	if not _try_seat(ROB_SEAT_REACH):
		print("[ROB] %s: no seat within %.0f mm of the hands; it drops" % [name, ROB_SEAT_REACH * 1000.0])
		freeze = false
		sleeping = false
		_let_fall()


func _on_picked_up(_p: Variant) -> void:
	if mode != FREE:
		# Taken out of a place: not drawn (nor set) back into it until carried out of
		# its reach once, or the preview holds it there and it cannot be lifted out.
		_left = {"host": host(), "anchor": _host_anchor}
		_set_free(false)
	# Picked up out of a seat it was frozen in: let go it is Jolt's again.
	restore_freeze = false


func _on_dropped(_p: Variant) -> void:
	settle()


## Let go by a hand: key in, slip onto a robot hand or stand in a seat when near
## enough; else it stays loose.
func settle() -> void:
	var p := find_place(global_transform, false)
	# The place it was just taken from is not DRAWN (that held it there), but let go
	# right over it, it goes back: a gyro lifted a little and set down on the spinner
	# again used to drop loose, through the cup.
	if _is_left(p) and (p["pose"] as Transform3D).origin.distance_to(global_position) > BACK_REACH:
		print("[ROB] %s let go %.0f mm from where it was taken: it stays loose" % [name,
			(p["pose"] as Transform3D).origin.distance_to(global_position) * 1000.0])
		p = {}
	_left = {}
	if not _take_place(p) and not grip_kind().is_empty():
		_let_fall()


## The place it was taken out of, this hold: {host, anchor}, or {}.
var _left: Dictionary = {}


func _is_left(p: Dictionary) -> bool:
	if p.is_empty() or _left.is_empty() or p["host"] != _left["host"]:
		return false
	var anchor: String = String(p["anchor"]) if p.has("anchor") else ("Slot%dAnchor" % int(p["slot"]) if p.has("slot") else String(_left["anchor"]))
	return anchor == String(_left["anchor"])


## Where it would go let go at `at` (its own pose): {mode, host, slot | anchor, pose}
## (pose: where it then stands), or {} for nowhere. `quiet` keeps a slot found taken
## out of the log (the preview asks every frame).
func find_place(at: Transform3D, quiet: bool = true) -> Dictionary:
	if not key_anchor().is_empty():
		var k := _find_key(at, quiet)
		if not k.is_empty():
			return k
	var h := _find_hand(at, quiet)
	if not h.is_empty():
		return h
	if not grip_kind().is_empty():
		return _find_seat(at.origin, SEAT_REACH)
	return {}


func _take_place(p: Dictionary) -> bool:
	if p.is_empty():
		return false
	match int(p["mode"]):
		KEYED:
			_key_at(p["host"] as NesRob, int(p["slot"]))
		ON_HAND:
			_hand_at(p["host"] as NesRob)
		SEATED:
			seat_on(p["host"] as RobPiece, String(p["anchor"]))
	return true


## Held near where it would go, the hand (or the laser) draws it there, outlined, as
## a snap zone's preview does (XRToolsGrabDriver.seat_previewers); null for nowhere.
func seat_preview(want: Transform3D) -> Variant:
	if mode != FREE or has_meta(&"rob_picture"):
		return null
	var p := find_place(want)
	if p.is_empty():
		_left = {}  # out of every place's reach: the one it left is offered again
		return null
	return null if _is_left(p) else p["pose"]


## Its key's pose in its own frame, keyed into `slot` (a block tray's arm is the slot's).
func _key_local(_slot: int) -> Transform3D:
	return anchor_local(key_anchor())


func _key_pose(rob: NesRob, slot: int) -> Transform3D:
	return rob.global_transform * RobPrim.rest_xform(RobGeometry.ROB, "Slot%dAnchor" % slot) * _key_local(slot).affine_inverse()


## Its slot on a robot near `at`, its key over the notch and turned the right way.
func _find_key(at: Transform3D, quiet: bool) -> Dictionary:
	var mine := at * anchor_local(key_anchor())
	for n: Node in get_tree().get_nodes_in_group(NesRob.GROUP):
		var rob := n as NesRob
		if rob == null or not _key_fits(rob, key_slot(), mine):
			continue
		var taken := slot_taker(rob, key_slots(), self)
		if taken != null:
			if not quiet:
				print("[ROB] %s: slot %s of %s is taken by %s" % [name, key_slots(), rob.name, taken.name])
			continue
		return {"mode": KEYED, "host": rob, "slot": key_slot(), "pose": _key_pose(rob, key_slot())}
	return {}


## The piece keyed into any of `slots` on `rob`, other than `except`, or null.
static func slot_taker(rob: NesRob, slots: Array, except: RobPiece) -> RobPiece:
	for n: Node in rob.get_tree().get_nodes_in_group(GROUP):
		var p := n as RobPiece
		if p == null or p == except or p.mode != KEYED or p.host() != rob:
			continue
		for s: int in p.key_slots():
			if s in slots:
				return p
	return null


## Whether a key at `mine` is near enough slot `slot` of `rob`, and turned near enough its way.
func _key_fits(rob: NesRob, slot: int, mine: Transform3D) -> bool:
	var s := rob.slot_anchor(slot)
	if s == null:
		return false
	var at := s.global_transform
	if at.origin.distance_to(mine.origin) > KEY_REACH:
		return false
	var a := at.basis.z
	var b := mine.basis.z
	return absf(rad_to_deg(Vector2(a.x, a.z).angle_to(Vector2(b.x, b.z)))) <= KEY_YAW_DEG


func _key_at(rob: NesRob, slot: int) -> void:
	key_into(rob, slot)


## A robot hand it goes on near `at` (a hand attachment's).
func _find_hand(_at: Transform3D, _quiet: bool) -> Dictionary:
	return {}


func _hand_at(_rob: NesRob) -> void:
	pass


## Stand in the nearest free seat that takes this piece, within `reach`.
func _try_seat(reach: float) -> bool:
	return _take_place(_find_seat(global_position, reach))


func _find_seat(at: Vector3, reach: float) -> Dictionary:
	var kind := grip_kind()
	if kind.is_empty():
		return {}
	var best: RobPiece = null
	var best_seat := ""
	var best_d := reach
	for n: Node in get_tree().get_nodes_in_group(GROUP):
		var p := n as RobPiece
		if p == null or p == self or p.seat_kind() != kind or player_holds(p) or _carries(p) or p.has_meta(&"rob_picture"):
			continue
		for seat: String in p.seat_names():
			if p.occupant(seat) != null:
				continue
			var d := p.anchor_global(seat).distance_to(at)
			if d < best_d:
				best_d = d
				best = p
				best_seat = seat
	if best == null:
		return {}
	return {"mode": SEATED, "host": best, "anchor": best_seat, "pose": best.anchor_xform(best_seat)}


## The nearest free seat that takes this piece whose middle is within `across` of
## `at` level, and no more than `under` below `at` nor `over` above it (a column, not
## _find_seat's ball).
func _seat_under(at: Vector3, across: float, under: float, over: float) -> Dictionary:
	var kind := grip_kind()
	if kind.is_empty():
		return {}
	var best: RobPiece = null
	var best_seat := ""
	var best_d := INF
	for n: Node in get_tree().get_nodes_in_group(GROUP):
		var p := n as RobPiece
		if p == null or p == self or p.seat_kind() != kind or player_holds(p) or _carries(p) or p.has_meta(&"rob_picture"):
			continue
		for seat: String in p.seat_names():
			var s := p.anchor_global(seat)
			var up := at.y - s.y
			if up < -over or up > under or Vector2(s.x - at.x, s.z - at.z).length() > across:
				continue
			if p.occupant(seat) != null:
				continue
			if absf(up) < best_d:
				best_d = absf(up)
				best = p
				best_seat = seat
	if best == null:
		return {}
	return {"mode": SEATED, "host": best, "anchor": best_seat, "pose": best.anchor_xform(best_seat)}


## Whether `p` stands on this piece, directly or on something that does (a block
## is never set down on the stack it is the bottom of).
func _carries(p: RobPiece) -> bool:
	var at: RobPiece = p
	for i in 16:
		if at == null or at.mode != SEATED:
			return false
		var h := at.host() as RobPiece
		if h == self:
			return true
		at = h
	return false


# ── Its menu (ObjectOptionsPanel) ────────────────────────────────────────────────
# What a hand does by letting go in the right place, said from the menu, for a
# desktop or a laser: put it on the nearest R.O.B. (keyed into its slot, or the hand
# attachment on its hand), take it off, stand a gyro or block in the nearest seat.

## [{caption, items, selected, note, choose: Callable(item)}]
func _menu_rows() -> Array:
	var rows: Array = []
	if not key_anchor().is_empty() or self is RobHandAttachment:
		var on := mode == KEYED or mode == ON_HAND
		rows.append({"caption": "R.O.B.", "items": ["Loose", "On R.O.B."], "selected": 1 if on else 0,
			"note": "Keyed into R.O.B.'s slot, or fitted on its hand: the nearest R.O.B. within 2 m.",
			"choose": func(item: int) -> void:
				if item == 1:
					put_on_rob()
				elif mode == KEYED or mode == ON_HAND:
					take_off()})
	if not grip_kind().is_empty():
		rows.append({"caption": "Seat", "items": ["Loose", "In the nearest free seat"],
			"selected": 1 if mode == SEATED else 0,
			"note": "A holder's cup, a tray's cap, the spinner, a block tray's dish or a block.",
			"choose": func(item: int) -> void:
				if item == 1 and mode != SEATED:
					if not _try_seat(0.5):
						print("[ROB] %s: no free seat within 0.5 m" % name)
				elif item == 0 and mode == SEATED:
					take_off()})
	return rows


func options_choices() -> Array:
	var out: Array = []
	for r: Dictionary in _menu_rows():
		var row := r.duplicate()
		row.erase("choose")
		out.append(row)
	return out


func options_choose(row: int, item: int) -> void:
	var rows := _menu_rows()
	if row >= 0 and row < rows.size():
		(rows[row]["choose"] as Callable).call(item)


## The nearest R.O.B. within MENU_REACH, or null.
func nearest_rob() -> NesRob:
	var best: NesRob = null
	var best_d := MENU_REACH
	for n: Node in get_tree().get_nodes_in_group(NesRob.GROUP):
		var rob := n as NesRob
		if rob != null and rob.global_position.distance_to(global_position) < best_d:
			best_d = rob.global_position.distance_to(global_position)
			best = rob
	return best


## Key into the nearest robot's slot (or, a hand attachment, onto its hand), as a
## hand letting it go right there would. False, and says why, when it cannot.
func put_on_rob() -> bool:
	var rob := nearest_rob()
	if rob == null:
		print("[ROB] %s: no R.O.B. within %.0f m" % [name, MENU_REACH])
		return false
	var taken := slot_taker(rob, key_slots(), self)
	if taken != null:
		print("[ROB] %s: slot %s of %s is taken by %s" % [name, key_slots(), rob.name, taken.name])
		return false
	key_into(rob, key_slot())
	return true


## Off whatever holds it, set down just clear of where it was.
func take_off() -> void:
	_set_free(true)
	global_position += Vector3.UP * 0.03


# ── Saving ─────────────────────────────────────────────────────────────────────

## Where it is, for ScenePersistence: the holder as a node (written as a reference).
func save_links() -> Dictionary:
	if mode == FREE:
		return {}
	return {"rob_mode": MODE_NAMES[mode], "rob_host": host(), "rob_anchor": _host_anchor,
		"rob_yaw": _seat_yaw}


## Put back where a save had it (the holder resolved to a node, or null).
func restore_links(rec: Dictionary, h: Node3D) -> void:
	var m := MODE_NAMES.find(str(rec.get("rob_mode", "free")))
	if m <= FREE or h == null:
		return
	_seat_yaw = float(rec.get("rob_yaw", 0.0))
	_set_mode(m, h, str(rec.get("rob_anchor", "")))
	if m == HELD and h is NesRob:
		(h as NesRob).adopt_held(self)
