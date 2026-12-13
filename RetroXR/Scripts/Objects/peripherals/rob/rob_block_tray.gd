## A Stack-Up block tray (NES-014): a round dish on a post, keyed into one of
## R.O.B.'s five slots. The five real ones are ALIKE (one part, "Block Trays (5)",
## any in any slot), and so is this one: let go at any free slot, it keys in. The
## model, fitted to the robot's own model, puts the hands a few millimeters apart at
## each slot (50.1 mm out at 1 and 5, 56.6 at 2 and 4, slot 3's T 5.6 lower), so it
## draws one arm per slot (blocktray1 to 5) with the dish on the hands' spot; keyed,
## the tray wears its slot's (`tray_slot`), loose the middle one's.
class_name RobBlockTray
extends RobPiece

const SAVE_TYPE := "rob_block_tray"
## The shape a loose tray wears: the middle slot's.
const LOOSE_SHAPE := 3

@export var tray_slot: int = LOOSE_SHAPE


func part() -> String:
	return "blocktray%d" % clampi(tray_slot, 1, 5)


func save_type() -> String:
	return SAVE_TYPE


func seat_kind() -> String:
	return "block"


func seat_names() -> Array[String]:
	return ["BlockSeatAnchor"]


func key_anchor() -> String:
	return "SlotAnchor"


func key_slot() -> int:
	return clampi(tray_slot, 1, 5)


func apply_identity(data: Dictionary) -> void:
	super(data)
	tray_slot = clampi(int(data.get("tray_slot", LOOSE_SHAPE)), 1, 5)


## Any free slot near where it is let go: the nearest whose notch its key is over,
## turned the right way. It then wears that slot's arm and keys in.
func _find_key(at: Transform3D, quiet: bool) -> Dictionary:
	var mine := at * anchor_local(key_anchor())
	var best := {}
	var best_d := KEY_REACH
	for n: Node in get_tree().get_nodes_in_group(NesRob.GROUP):
		var rob := n as NesRob
		if rob == null:
			continue
		for slot in range(1, 6):
			if not _key_fits(rob, slot, mine):
				continue
			var d := rob.slot_anchor(slot).global_position.distance_to(mine.origin)
			if d > best_d:
				continue
			var taken := slot_taker(rob, [slot], self)
			if taken != null:
				if not quiet:
					print("[ROB] %s: slot %d of %s is taken by %s" % [name, slot, rob.name, taken.name])
				continue
			best_d = d
			best = {"mode": KEYED, "host": rob, "slot": slot, "pose": _key_pose(rob, slot)}
	return best


func _key_local(slot: int) -> Transform3D:
	return RobPrim.rest_xform(RobGeometry.PARTS["blocktray%d" % slot], key_anchor())


func _key_at(rob: NesRob, slot: int) -> void:
	set_shape(slot)
	key_into(rob, slot)


## From the menu: the nearest robot's nearest free slot to where it stands.
func put_on_rob() -> bool:
	var rob := nearest_rob()
	if rob == null:
		print("[ROB] %s: no R.O.B. within %.0f m" % [name, MENU_REACH])
		return false
	var best := 0
	var best_d := INF
	for slot in range(1, 6):
		if slot_taker(rob, [slot], self) != null:
			continue
		var d := rob.slot_anchor(slot).global_position.distance_to(global_position)
		if d < best_d:
			best_d = d
			best = slot
	if best == 0:
		print("[ROB] %s: every slot of %s is taken" % [name, rob.name])
		return false
	set_shape(best)
	key_into(rob, best)
	return true


## Wear slot `slot`'s arm (1-5).
func set_shape(slot: int) -> void:
	slot = clampi(slot, 1, 5)
	if slot == tray_slot:
		return
	tray_slot = slot
	if is_node_ready():
		_rebuild()


func identity() -> Dictionary:
	var out := super()
	out["tray_slot"] = tray_slot
	return out


func _build_primitive() -> void:
	var holder := rig("BlockTray")
	var light := RobPrim.mat(RobPrim.color(variant, "light"), 0.5)
	var seat := anchor_local("BlockSeatAnchor").origin
	var key := anchor_local("SlotAnchor")
	RobPrim.cyl(holder, "Dish", 0.025, 0.022, 0.007, Transform3D(Basis.IDENTITY, Vector3(seat.x, seat.y - 0.0035, seat.z)), light, 32)
	RobPrim.cyl(holder, "Post", 0.006, 0.008, seat.y - 0.007, Transform3D(Basis.IDENTITY, Vector3(seat.x, (seat.y - 0.007) * 0.5, seat.z)), light)
	RobPrim.cyl(holder, "Foot", 0.014, 0.014, 0.003, Transform3D(Basis.IDENTITY, Vector3(seat.x, 0.0015, seat.z)), light)
	RobPrim.bar(holder, "Arm", Vector2(seat.x, seat.z), Vector2(key.origin.x, key.origin.z), 0.009, 0.006, 0.035, light)
	RobPrim.box(holder, "Key", Vector3(0.0117, 0.018, 0.004), key.origin + key.basis * Vector3(0, -0.01, -0.002), light, key.basis)
	var col := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col != null:
		var shape := CylinderShape3D.new()
		shape.radius = 0.025
		shape.height = seat.y
		col.shape = shape
		col.position = Vector3(seat.x, seat.y * 0.5, seat.z)
