## AmigaA501Body -- the Amiga 500's A501 512K RAM expansion, built (UnitBody).
##
## The card at its real 92.6 x 14.2 x 151.3 mm, laid out from RetroXR-models
## commodore/amiga500/a501 (README's node list; the GLB frame: Y up, the receptacle's end
## +Z): a brown plastic tray with the board in it, the metal lid over it held by four clips,
## and at the +Z end the board's green edge and the black receptacle that goes onto the
## trapdoor's header (ConnectorAnchor, the card going on along +Z). It goes in lid DOWN,
## toward the trapdoor (the console's A501Seat turns it over).
class_name AmigaA501Body
extends UnitBody


func _build() -> void:
	# Centred on the GLB's bounds (x +-46.3, y 0..14.2, z -72.8..78.5).
	offset_mm = Vector3(0.0, -7.1, -2.85)
	var tray := [SOLID, Color8(147, 134, 117)]
	var lid := [METAL, Color8(174, 177, 180)]
	var board := [SOLID, Color8(30, 96, 52)]
	var black := [SOLID, Color8(20, 20, 20)]
	var cavity := [CAVITY, Color8(4, 4, 4)]

	# The tray: a floor and walls 1.5 thick, open at the receptacle's end.
	box(tray, Vector3(-46.3, 0.0, -72.8), Vector3(46.3, 1.5, 70.0))
	box(tray, Vector3(-46.3, 1.5, -72.8), Vector3(-44.8, 11.0, 70.0))
	box(tray, Vector3(44.8, 1.5, -72.8), Vector3(46.3, 11.0, 70.0))
	box(tray, Vector3(-44.8, 1.5, -72.8), Vector3(44.8, 11.0, -71.3))
	# The lid across the top and its four clips.
	box(lid, Vector3(-44.0, 11.0, -70.5), Vector3(44.0, 12.0, 70.5))
	for at: Vector2 in [Vector2(-44.5, -55.0), Vector2(44.5, -55.0), Vector2(-44.5, 50.0), Vector2(44.5, 50.0)]:
		box(tray, Vector3(at.x - 1.5, 11.0, at.y - 4.0), Vector3(at.x + 1.5, 14.2, at.y + 4.0))
	# The board's edge and the receptacle (two rows), its mouth at z 72.5.
	box(board, Vector3(-44.0, 9.0, 66.0), Vector3(44.0, 10.6, 74.0))
	box(black, Vector3(-40.0, 2.5, 66.0), Vector3(40.0, 9.0, 72.5))
	face(cavity, -38.5, 38.5, 4.0, 7.6, 72.52)
	node("Body", "", Vector3.ZERO, Quaternion.IDENTITY, true)
	node("ConnectorAnchor", "", Vector3(0.0, 6.5, 72.5))
