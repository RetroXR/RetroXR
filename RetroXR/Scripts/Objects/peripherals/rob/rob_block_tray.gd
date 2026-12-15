## A Stack-Up block tray (NES-014): a hollow dish on a ribbed arm, keyed into one of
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
	# The cone rests inside the opening, 7 mm below the lip.
	_build_dish(holder, light, seat.y + 0.007)
	var gap := 0.001 if tray_slot == 3 else 0.0003
	var plate := key.origin + Vector3.BACK * (gap + 0.0015)
	var height := key.origin.y + 0.003
	RobPrim.box(holder, "Plate", Vector3(0.018, height, 0.003), Vector3(plate.x, height * 0.5, plate.z), light)
	var end := Vector2(plate.x, plate.z)
	var axis := end.normalized()
	var root := axis * 0.017
	var side := Vector2(axis.y, -axis.x) * 0.0037
	RobPrim.bar(holder, "Arm", root + axis * 0.0052, end - axis * 0.0052, 0.0104, 0.003, 0.0335, light)
	RobPrim.bar(holder, "Rib", root + side + axis * 0.0015, end + side - axis * 0.0015, 0.003, 0.007, 0.0285, light)
	RobPrim.box(holder, "Key", Vector3(0.0114, 0.004, 0.005), key.origin + Vector3(0, -0.0023, -0.001), light)
	var col := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col != null:
		var shape := CylinderShape3D.new()
		shape.radius = 0.025
		shape.height = seat.y
		col.shape = shape
		col.position = Vector3(seat.x, seat.y * 0.5, seat.z)


## Revolve the rim and skirt together, leaving a 26 mm through hole.
func _build_dish(holder: Node3D, light: Material, top: float) -> void:
	var profile := [Vector2(0.025, top - 0.002), Vector2(0.025, top), Vector2(0.013, top),
		Vector2(0.013, top - 0.002), Vector2(0.0167, top - 0.002), Vector2(0.0167, 0.032),
		Vector2(0.0187, 0.032), Vector2(0.0187, top - 0.002)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in profile.size():
		var a: Vector2 = profile[i]
		var b: Vector2 = profile[(i + 1) % profile.size()]
		var normal := Vector2(b.y - a.y, a.x - b.x).normalized()
		for j in 32:
			for k: int in [0, 1, 2, 2, 1, 3]:
				var angle := TAU * (j + (k % 2)) / 32.0
				var radial := Vector3(cos(angle), 0, sin(angle))
				var point := a if k < 2 else b
				st.set_normal(radial * normal.x + Vector3.UP * normal.y)
				st.add_vertex(radial * point.x + Vector3.UP * point.y)
	var dish := MeshInstance3D.new()
	dish.name = "Dish"
	dish.mesh = st.commit()
	dish.material_override = light
	holder.add_child(dish)
