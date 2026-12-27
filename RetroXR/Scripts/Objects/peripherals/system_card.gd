## SystemCard -- a loose card that belongs to a machine and lies on a place of its own there:
##
##   hyperscan_card    a HyperScan card (62.2 x 88.4 x 0.8 mm), on the console's scan plate. For show: the
##                     core reads cards from its own save memory only.
##   arcadia_overlay   an Arcadia 2001 keypad overlay (57.2 x 74.2 x 0.75 mm), over a controller's keys.
##
## It stands in the card's own frame: middle at the origin, its face to +Z, +Y up. The machine or the pad
## makes its place with seat_on(), a zone that takes this kind alone; a save records what lies in it
## (ScenePersistence.MOD_ZONE_GROUP). A mod's model goes in as Model before this is ready.
class_name SystemCard
extends XRToolsPickable

## The save type, the spawn token and the group its place takes.
@export_enum("hyperscan_card", "arcadia_overlay") var kind := "hyperscan_card"

const SIZES := {
	"hyperscan_card": Vector3(0.0622, 0.0884, 0.0008),
	"arcadia_overlay": Vector3(0.0572, 0.0742, 0.00075),
}
const HINT_HEIGHT := 0.08
## Lying on the keys an overlay is taken by its top edge: a pointer over the rest finds the keys.
const EDGE := 0.007


func _ready() -> void:
	_build()
	super._ready()
	add_to_group("spawned")
	add_to_group(kind)
	HeldHint.attach(self, true, HINT_HEIGHT)
	picked_up.connect(_on_taken)
	dropped.connect(_on_taken)
	_fit_pointer(false)


func save_type() -> String:
	return kind


## A place for `kind` named `zone_name` under `parent`, `at` where the card's middle lies.
static func seat_on(parent: Node3D, zone_name: String, card_kind: String, at: Transform3D) -> XRToolsSnapZone:
	var zone := CoverSlots.make_zone(zone_name, card_kind, 0.05, parent)
	zone.add_to_group(ScenePersistence.MOD_ZONE_GROUP)
	zone.transform = at
	return zone


func is_seated() -> bool:
	return get_picked_up_by() is XRToolsSnapZone


func _on_taken(_what: Variant) -> void:
	_fit_pointer(is_seated() and kind == "arcadia_overlay")


func _fit_pointer(edge: bool) -> void:
	var shape := get_node_or_null("PointerArea/CollisionShape3D") as CollisionShape3D
	if shape == null:
		return
	var size: Vector3 = SIZES[kind]
	var box := BoxShape3D.new()
	box.size = Vector3(size.x, EDGE if edge else size.y, 0.004 if edge else 0.012)
	shape.shape = box
	shape.position = Vector3(0.0, (size.y - EDGE) * 0.5 if edge else 0.0, 0.0)


func _build() -> void:
	var model := get_node_or_null("Model") as Node3D
	if model == null or model.get_child_count() > 0:
		return
	var size: Vector3 = SIZES[kind] / StandInSolids.MM
	var s := StandInSolids.new()
	if kind == "hyperscan_card":
		s.slab(StandInSolids.paint(Color8(226, 224, 218), 0.75), ConnectorShapes.rrect(size.x, size.y, 3.0, 3), -size.z * 0.5, size.z * 0.5)
		s.slab(StandInSolids.paint(Color8(120, 14, 26), 0.55), ConnectorShapes.rrect(size.x - 3.0, size.y - 3.0, 2.0, 3), -size.z * 0.5 - 0.05, size.z * 0.5 + 0.05)
		s.commit(model, "Card")
		StandInSolids.words(model, "HyperScan", Vector3(0.0, 0.0, size.z * 0.5 + 0.1), 6.0, Color8(230, 230, 228), Basis.IDENTITY)
		return
	# Twelve round holes' worth of rings: the overlay frames the keys under it.
	var card := StandInSolids.paint(Color8(214, 206, 184), 0.6)
	s.slab(card, ConnectorShapes.rrect(size.x, size.y, 1.5, 2), -size.z * 0.5, size.z * 0.5)
	var ink := StandInSolids.paint(Color8(40, 36, 34), 0.6)
	for row in 4:
		for col in 3:
			var at := Vector2(-15.0 + 15.0 * col, 21.26 - 15.04 * row)
			s.ring(ink, ConnectorShapes.circle(6.3, 16, at), ConnectorShapes.circle(5.7, 16, at), at, size.z * 0.5, size.z * 0.5 + 0.06)
	s.commit(model, "Card")
