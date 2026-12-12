## A Stack-Up block (NES-013): a round block 39.6 across and 22.4 tall, red, white,
## blue, yellow or green, the cone on one face nesting into the hollow of the next.
## It stands on a block tray's dish or on another block (StackAnchor) and the block
## hands take it by its sides.
class_name RobBlock
extends RobPiece

const SAVE_TYPE := "rob_block"

## RobPrim.BLOCK_COLORS index: red, white, blue, yellow, green.
@export var block_color: int = 0


func part() -> String:
	return "block"


func save_type() -> String:
	return SAVE_TYPE


func grip_kind() -> String:
	return "block"


func seat_kind() -> String:
	return "block"


func seat_names() -> Array[String]:
	return ["StackAnchor"]


func apply_identity(data: Dictionary) -> void:
	super(data)
	block_color = clampi(int(data.get("block_color", 0)), 0, RobPrim.BLOCK_COLORS.size() - 1)


func identity() -> Dictionary:
	var out := super()
	out["block_color"] = block_color
	return out


func _build_primitive() -> void:
	var holder := rig("Block")
	var m := RobPrim.mat(RobPrim.BLOCK_COLORS[clampi(block_color, 0, 4)], 0.6)
	RobPrim.cyl(holder, "Drum", 0.0198, 0.0198, 0.0154, Transform3D(Basis.IDENTITY, Vector3(0, 0.0077, 0)), m, 32)
	RobPrim.cyl(holder, "Cone", 0.006, 0.0165, 0.007, Transform3D(Basis.IDENTITY, Vector3(0, 0.0189, 0)), m, 32)
	var col := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col != null:
		var shape := CylinderShape3D.new()
		shape.radius = 0.0198
		shape.height = 0.0154
		col.shape = shape
		col.position = Vector3(0, 0.0077, 0)
