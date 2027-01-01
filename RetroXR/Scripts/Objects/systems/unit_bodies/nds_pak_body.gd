## NdsPakBody -- the DS's two cartridges for SLOT-2, built (UnitBody): the Rumble Pak and the Memory Expansion Pak.
##
## Laid out from RetroXR-models nintendo/ds/common/slot2.py (its NTR shell; the GLB frame: +Y up from the connector's
## edge, +Z out of the label): the 57.1 x 7.4 body the slot takes, a head 60 wide over it with a ridge to pull it by, and
## the label. No lettering: a zigzag for the one that shakes, a chip for the one that is memory.
class_name NdsPakBody
extends UnitBody

const LABEL_Z := 3.73
const ICON_Z := 3.76

var _rumble := false


func _init(rumble: bool) -> void:
	_rumble = rumble


func _build() -> void:
	# Centered on the GLB's bounds (x -30..30, y 0..34.5, z -3.7..5.6).
	offset_mm = Vector3(0.0, -17.25, -0.95)
	var shell := [SOLID, Color8(34, 34, 36)]
	var ink := [SOLID, Color8(40, 42, 48)]
	var gold := [METAL, Color8(214, 172, 92)]
	box(shell, Vector3(-28.55, 0.0, -3.7), Vector3(28.55, 27.6, 3.7), ["+y"])
	box(shell, Vector3(-30.0, 27.6, -3.7), Vector3(30.0, 34.5, 3.7))
	box(shell, Vector3(-24.5, 30.8, 3.7), Vector3(24.5, 33.3, 5.6), ["-z"])
	face([SOLID, Color8(196, 198, 202)] if _rumble else [SOLID, Color8(226, 227, 229)], -25.1, 25.1, 3.8, 26.2, LABEL_Z)
	if _rumble:
		for i in 6:
			var x := -12.0 + i * 4.0
			var up := i % 2 == 0
			var a := Vector3(x, 11.0 if up else 19.0, ICON_Z)
			var b := Vector3(x + 4.0, 19.0 if up else 11.0, ICON_Z)
			quad(ink, a, a + Vector3(1.6, 0.0, 0.0), b + Vector3(1.6, 0.0, 0.0), b, Vector3.BACK)
	else:
		face(ink, -8.0, 8.0, 9.5, 20.5, ICON_Z)
		for i in 5:
			for y: float in [7.3, 20.5]:
				face(ink, -7.2 + i * 3.2, -5.6 + i * 3.2, y, y + 2.2, ICON_Z)
	# The connector's mouth in the edge, and its contacts.
	quad([CAVITY, Color8(4, 4, 4)], Vector3(-25.0, -0.03, -1.6), Vector3(25.0, -0.03, -1.6), Vector3(25.0, -0.03, 1.6),
		Vector3(-25.0, -0.03, 1.6), Vector3.DOWN)
	quad(gold, Vector3(-23.5, -0.06, -0.5), Vector3(23.5, -0.06, -0.5), Vector3(23.5, -0.06, 0.1), Vector3(-23.5, -0.06, 0.1),
		Vector3.DOWN)
	node("Body", "", Vector3.ZERO, Quaternion.IDENTITY, true)
