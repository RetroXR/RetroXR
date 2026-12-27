## SupervisionTvLinkAdaptorBody -- the TV-Link's connection cartridge, built (UnitBody): it goes in the Supervision's slot in
## a game card's place, and its cable to the base's back.
##
## From RetroXR-models watara/supervision/tv-link-adaptor (params.py): the game card's own case, 56.8 wide, 59 long over the
## board edge's 6, in the GLB's frame (the edge down, the label's face +Z).
class_name SupervisionTvLinkAdaptorBody
extends HandheldShellBody


func _build() -> void:
	offset_mm = Vector3(0.0, -26.5, -2.2)
	var paint := [SOLID, Color8(214, 210, 201)]
	extrude(paint, rrect(-28.42, 28.42, 0.0, 59.0, [1.0, 1.0, 3.0, 3.0], 3), -3.1, 4.5)
	# The grip's raised end, and the cable's housing.
	extrude(paint, rrect(-28.42, 28.42, 41.0, 59.0, [2.0, 2.0, 3.0, 3.0], 3), 4.5, 7.5)
	tube(MATTE, Vector3(0.6, 58.0, 2.2), Vector3.UP, 2.6, 1.0, 10)
	box([SOLID, Color8(40, 86, 58)], Vector3(-26.5, -6.0, -0.8), Vector3(26.5, 0.0, 0.8))
	for i in 20:
		for s: float in [-1.0, 1.0]:
			face([METAL, Color8(198, 160, 92)], -24.9 + i * 2.54, -23.4 + i * 2.54, -5.6, -0.2, s * 0.83, Vector3(0, 0, s))
	node("Adaptor", "", Vector3.ZERO, Quaternion.IDENTITY, true)
	node("EdgeAnchor", "", Vector3(0.0, -6.0, 0.0))
	# The cord leaves along this one's -Z, up out of the console's top end.
	node("LeadExit", "", Vector3(0.6, 59.0, 2.2), Quaternion(Vector3.RIGHT, PI * 0.5))
