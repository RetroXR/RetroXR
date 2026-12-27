## SupervisionShellBody -- the Watara Supervision, built (UnitBody): the 9205, a screen half and a control half on a rubber
## neck, and the flat GB-2000, one upright case with four round direction buttons.
##
## From RetroXR-models watara/supervision/console (params.py, README.md; no unit of either was measured: photographs' cameras
## solved together, the flat one from one photograph and its design patent). The nodes have the names its GLBs have.
class_name SupervisionShellBody
extends HandheldShellBody

const TEAL := [GLOSS, Color8(48, 196, 168)]
const BEZEL := [GLOSS, Color8(12, 13, 14)]
const LCD := Color8(104, 116, 44)
const RUBBER := [GLOSS, Color8(26, 26, 28)]
const PIVOT := Vector3(0.0, -58.25, -3.0)

var _flat := false


func _init(flat := false) -> void:
	_flat = flat


func _build() -> void:
	if _flat:
		_build_flat()
	else:
		_build_bend()


func _build_bend() -> void:
	var shell := [SOLID, Color8(150, 149, 143)]
	# The control half: a face over the battery bay, which is open at the back.
	var plan := rrect(-53.9, 53.9, -152.7, -64.9, [40.0, 40.0, 2.8, 2.8], 7)
	extrude(shell, plan, -4.4, 11.9)
	slab_round(shell, plan, Rect2(-29.6, -139.1, 59.2, 57.6), -19.0, -4.4)
	for at: Vector2 in [Vector2(31.0, -119.5), Vector2(27.9, -122.5), Vector2(24.9, -125.6)]:
		face(HOLE, at.x - 7.75, at.x + 7.75, at.y - 0.65, at.y + 0.65, 11.93)
	phones(Vector3(0.0, 0.0, 0.0), -152.7)
	node("Base", "", Vector3.ZERO, Quaternion.IDENTITY, true)
	cover("BatteryDoor", "", Vector3(0.0, -141.1, -19.9), Vector3(-30.8, -141.1, -20.9), Vector3(30.8, -74.3, -19.05), shell)
	aa_cells(Vector3(0.0, -110.3, -11.85), 14.7, 3.25)
	node("PhonesPort", "", Vector3(0.0, -152.75, 0.0))
	part("DPad", "", Vector3(-22.9, -99.2, 11.9), func() -> void:
		box(BLACK, Vector3(-37.8, -102.4, 10.7), Vector3(-8.0, -96.0, 14.9), ["-z"])
		box(BLACK, Vector3(-26.1, -114.1, 10.7), Vector3(-19.7, -84.3, 14.9), ["-z"]))
	_buttons(Vector3(32.4, -94.2, 11.9), Vector3(12.3, -105.5, 11.9), 7.2, 3.0, Vector3(2.2, -77.95, 11.9), Vector3(22.6, -78.2, 11.9), 12.6)

	# The neck: five folds between the halves, each turned its share of the bend.
	node("HeadPivot", "", PIVOT)
	for k in 5:
		var y := PIVOT.y + (k - 2) * 2.65
		var fold := 0.35 * (k % 2)
		node("Neck%dPivot" % (k + 1), "", PIVOT)
		_at = PIVOT
		box(RUBBER, Vector3(-46.0 + fold, y - 1.9, -15.2 + fold), Vector3(46.0 - fold, y + 1.9, 9.3 - fold))
		node("Neck%d" % (k + 1), "Neck%dPivot" % (k + 1), PIVOT, Quaternion.IDENTITY, true)

	# The screen half.
	_at = PIVOT
	var head := rrect(-61.1, 61.1, -51.6, 50.6, [9.8, 9.8, 9.8, 9.8], 4)
	var window := Rect2(-31.4, -31.2, 62.0, 62.1)
	_case(shell, head, window, 6.4, 13.0, -9.1, -19.1, Vector2(-7.6, 50.6),
		[Rect2(51.0, -21.1, 12.0, 15.4)], [Rect2(-63.0, -21.1, 12.0, 15.3)], Vector2(-6.7, -0.2), Vector2(-7.3, 0.7))
	_bezel(Rect2(-50.8, -40.2, 101.6, 80.4), window, 6.4, 12.95)
	dc_mouth(Vector3(-61.1, 25.2, -1.3), 2.8, Vector2(22.1, -6.1), Vector2(28.3, 1.8))
	face(HOLE, -30.1, -22.8, 50.62, 50.62, -2.0)
	top(HOLE, -30.1, -22.8, -4.5, -0.8, 50.62)
	# COMM: a black shroud behind its cover.
	box(MATTE, Vector3(61.0, 5.6, -12.0), Vector3(61.15, 26.5, -1.1))
	tube(named_lamp(Color8(176, 172, 164)), Vector3(37.7, -3.8, 12.5), Vector3.BACK, 0.9, 0.55, 8)
	_at = Vector3.ZERO
	node("Head", "HeadPivot", PIVOT, Quaternion.IDENTITY, true)
	screen("HeadPivot", Vector3(-0.4, -0.15, 6.45), 61.2, 60.8, LCD)
	node("CartAnchor", "HeadPivot", Vector3(0.0, -7.7, -12.3), HALF_TURN)
	node("CommPort", "HeadPivot", Vector3(58.6, 16.05, -6.55))
	node("DCPort", "HeadPivot", Vector3(-60.9, 25.2, -1.3))
	cover("CommCover", "HeadPivot", Vector3(61.1, 16.05, -6.55), Vector3(61.15, 5.0, -13.0), Vector3(62.2, 27.1, -0.1), shell)
	part("PowerSwitch", "HeadPivot", Vector3(-27.98, 50.6, -2.65), func() -> void:
		box(MATTE, Vector3(-29.98, 48.4, -4.4), Vector3(-25.98, 52.3, -0.95), ["-y"]))
	wheel("VolumeWheel", "HeadPivot", Vector3(51.5, -13.45, -2.15), 9.0, 3.6)
	wheel("ContrastWheel", "HeadPivot", Vector3(-52.8, -13.45, -4.55), 7.7, 2.6)
	for side: Array in [["KickstandL", -46.3], ["KickstandR", 46.3]]:
		var at := Vector3(side[1], -8.0, -19.6)
		part(side[0], "HeadPivot", at, func() -> void: box(shell, at + Vector3(-4.3, -28.0, -1.1), at + Vector3(4.3, 1.4, 1.1)))


func _build_flat() -> void:
	var shell := [SOLID, Color8(110, 109, 105)]
	var plan := rrect(-47.9, 47.9, -116.6, 51.0, [12.0, 12.0, 3.9, 3.9], 4)
	var window := Rect2(-31.0, -31.1, 62.0, 62.1)
	var bay := Rect2(-29.6, -109.0, 59.2, 57.6)
	# The lower half's back is a frame round the bay; the slot is in the upper half's.
	var low := less(plan, [Rect2(-60.0, -45.0, 120.0, 120.0)])
	var high := less(plan, [Rect2(-60.0, -130.0, 120.0, 85.0)])
	slab_round(shell, low, bay, -18.0, -3.4)
	extrude(shell, low, -3.4, 12.7)
	_case(shell, high, window, 8.5, 12.7, -8.0, -18.0, Vector2(-6.7, 51.0),
		[Rect2(38.0, -19.3, 12.0, 16.6)], [Rect2(-50.0, -19.3, 12.0, 16.6)], Vector2(-7.6, -0.2), Vector2(-7.6, -0.2))
	_bezel(Rect2(-41.65, -38.7, 83.3, 77.4), window, 8.5, 12.73)
	for at: Vector2 in [Vector2(30.1, -92.8), Vector2(28.1, -96.7), Vector2(25.9, -100.2)]:
		face(HOLE, at.x - 7.75, at.x + 7.75, at.y - 0.65, at.y + 0.65, 12.73)
	# The finger grooves on both sides.
	for i in 11:
		var y := -43.8 - 4.09 * i
		for s: float in [-1.0, 1.0]:
			quad([SOLID, Color8(72, 71, 68)], Vector3(s * 47.93, y - 1.05, -10.0), Vector3(s * 47.93, y + 1.05, -10.0), Vector3(s * 47.93, y + 1.05, 9.0), Vector3(s * 47.93, y - 1.05, 9.0), Vector3(s, 0, 0))
	phones(Vector3(-2.05, 0.0, 4.0), -116.6)
	dc_mouth(Vector3(-47.9, 26.4, -1.2), 2.8, Vector2(23.5, -5.6), Vector2(29.3, 1.4))
	top(HOLE, -31.9, -23.8, -5.4, -0.6, 51.02)
	tube(named_lamp(Color8(176, 172, 164)), Vector3(30.0, 43.8, 12.4), Vector3.BACK, 1.1, 0.5, 8)
	node("Base", "", Vector3.ZERO, Quaternion.IDENTITY, true)
	screen("", Vector3(0.0, -0.05, 8.55), 60.8, 60.9, LCD)
	cover("BatteryDoor", "", Vector3(0.0, -110.6, -19.4), Vector3(-30.6, -110.6, -20.4), Vector3(30.6, -43.8, -18.05), shell)
	aa_cells(Vector3(0.0, -80.2, -10.85), 14.7, 3.25)
	node("PhonesPort", "", Vector3(-2.05, -116.65, 4.0))
	node("CartAnchor", "", Vector3(0.0, -6.8, -11.2), HALF_TURN)
	node("DCPort", "", Vector3(-47.7, 26.4, -1.2))
	for pad: Array in [["PadUp", -23.6, -63.3], ["PadDown", -23.6, -83.6], ["PadLeft", -33.7, -73.3], ["PadRight", -13.2, -73.2]]:
		round_button(pad[0], "", Vector3(pad[1], pad[2], 12.7), 4.2, 2.8, BLACK)
	_buttons(Vector3(32.2, -66.2, 12.7), Vector3(12.8, -77.7, 12.7), 6.9, 2.4, Vector3(2.7, -49.0, 12.7), Vector3(22.8, -48.8, 12.7), 12.0)
	part("PowerSwitch", "", Vector3(-30.28, 51.0, -3.0), func() -> void:
		box(MATTE, Vector3(-31.78, 48.8, -5.25), Vector3(-28.78, 52.2, -0.75), ["-y"]))
	wheel("VolumeWheel", "", Vector3(38.3, -11.0, -3.9), 9.0, 3.6)
	wheel("ContrastWheel", "", Vector3(-38.3, -11.0, -2.9), 9.0, 2.6)


func _buttons(a: Vector3, b: Vector3, r: float, proud: float, select: Vector3, start: Vector3, w: float) -> void:
	round_button("ButtonA", "", a, r, proud, TEAL)
	round_button("ButtonB", "", b, r, proud, TEAL)
	bar_button("Select", "", select, w, 3.4, 2.4, BLACK)
	bar_button("Start", "", start, w, 3.4, 2.4, BLACK)


## The half with the screen in its face and the cartridge's channel in its back: the window's frame, a plain layer with the
## two wheels' openings in it, and the back with the channel, open behind and at the top (`slot` its foot and mouth).
func _case(shell: Array, plan: PackedVector2Array, window: Rect2, glass: float, front: float, floor_z: float, back: float,
		slot: Vector2, right: Array, left: Array, right_z: Vector2, left_z: Vector2) -> void:
	slab_round(shell, plan, window, glass, front)
	var stops := [floor_z, right_z.x, right_z.y, left_z.x, left_z.y, glass]
	stops.sort()
	for i in stops.size() - 1:
		var a: float = stops[i]
		var b: float = stops[i + 1]
		if b - a < 0.01:
			continue
		var mid := (a + b) * 0.5
		var cuts := []
		if mid > right_z.x and mid < right_z.y:
			cuts.append_array(right)
		if mid > left_z.x and mid < left_z.y:
			cuts.append_array(left)
		extrude(shell, less(plan, cuts), a, b)
	extrude(shell, less(plan, [Rect2(-28.95, slot.x, 57.9, slot.y - slot.x + 1.0)]), back, floor_z)
	# The connector at the channel's foot.
	box(BLACK, Vector3(-27.6, slot.x, back + 3.0), Vector3(27.6, slot.x + 1.0, floor_z - 0.2), ["-y"])
	for i in 10:
		face([METAL, Color8(198, 160, 92)], -23.6 + i * 5.08, -22.2 + i * 5.08, slot.x + 1.05, slot.x + 5.0, floor_z - 0.03, Vector3.FORWARD)


## The black plate round the window, just proud of the face it is let into, and the window's walls.
func _bezel(plate: Rect2, window: Rect2, glass: float, front: float) -> void:
	slab_round(BEZEL, rrect(plate.position.x, plate.end.x, plate.position.y, plate.end.y, [5.0, 5.0, 5.0, 5.0], 3), window, front - 0.5, front + 0.12)
	face([SOLID, LCD], window.position.x, window.end.x, window.position.y, window.end.y, glass + 0.01)
