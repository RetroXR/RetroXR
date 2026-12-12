## A Stack-Up block tray (NES-014): a round dish on a post, keyed into one of
## R.O.B.'s five slots. The five real ones are alike; against the robot the hands
## come down a few millimeters apart at each slot, so the model has one per slot
## (blocktray1 to 5), its dish where the hands come down there. `tray_slot` says
## which.
class_name RobBlockTray
extends RobPiece

const SAVE_TYPE := "rob_block_tray"

@export var tray_slot: int = 1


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
	tray_slot = clampi(int(data.get("tray_slot", 1)), 1, 5)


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
