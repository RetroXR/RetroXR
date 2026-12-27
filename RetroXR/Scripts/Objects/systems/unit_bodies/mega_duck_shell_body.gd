## MegaDuckShellBody -- the Mega Duck (Welback, 1993; the Cougar Boy is the same shell), built (UnitBody).
##
## From RetroXR-models welback/mega-duck/console (params.py, README.md: six photographs' cameras solved together, scaled by
## the published window; no unit was measured). The nodes have the names its GLB has.
class_name MegaDuckShellBody
extends HandheldShellBody

const SHELL := [SOLID, Color8(231, 230, 226)]
const TEAL := [GLOSS, Color8(98, 188, 185)]
const SLATE := [GLOSS, Color8(67, 77, 84)]
const LENS := [GLOSS, Color8(56, 64, 79)]
const LCD := Color8(44, 58, 38)


func _build() -> void:
	# A waisted outline, 99.7 at its widest and 153.3 long.
	var half := [Vector2(0, -71.2), Vector2(15.8, -70.7), Vector2(31.0, -69.2), Vector2(41.5, -64.6), Vector2(48.0, -55.0),
		Vector2(49.0, -35.0), Vector2(47.6, -5.0), Vector2(48.6, 23.0), Vector2(49.8, 52.0), Vector2(49.6, 72.0), Vector2(47.0, 79.0),
		Vector2(41.0, 81.6), Vector2(0, 82.0)]
	var plan := PackedVector2Array(half)
	for i in range(half.size() - 2, 0, -1):
		plan.append(Vector2(-(half[i] as Vector2).x, (half[i] as Vector2).y))
	var window := Rect2(-24.65, 13.8, 49.3, 46.25)
	slab_round(SHELL, plan, window, 9.8, 14.2)
	extrude(SHELL, plan, 3.1, 9.8)
	extrude(SHELL, less(plan, [Rect2(38.0, 14.0, 14.0, 18.3), Rect2(-52.0, 14.0, 14.0, 18.3)]), -3.7, 3.1)
	extrude(SHELL, plan, -6.8, -3.7)
	# The back: the bay below, the cartridge's channel above, open behind from y 58.5 and roofed below that.
	var low := less(plan, [Rect2(-60.0, 0.0, 120.0, 100.0)])
	var high := less(plan, [Rect2(-60.0, -100.0, 120.0, 100.0)])
	slab_round(SHELL, low, Rect2(-29.35, -62.0, 58.7, 57.0), -17.0, -6.8)
	var channel := Rect2(-27.4, 29.9, 54.8, 60.0)
	extrude(SHELL, less(high, [channel]), -15.3, -6.8)
	extrude(SHELL, less(high, [Rect2(-27.4, 58.5, 54.8, 30.0)]), -17.8, -15.3)
	box(BLACK, Vector3(-26.0, 29.9, -14.9), Vector3(26.0, 30.9, -6.9), ["-y"])
	face([SOLID, Color8(120, 105, 92)], -26.5, 26.5, 31.0, 57.8, -6.83, Vector3.FORWARD)
	# The face: the lens round the window, the disc under the direction buttons, the trough, the speaker.
	slab_round(LENS, rrect(-37.3, 37.3, 5.6, 68.5, [12.0, 12.0, 7.0, 7.0], 4), window, 13.6, 14.35)
	face([SOLID, LCD], -24.65, 24.65, 13.8, 60.05, 9.81)
	tube(TEAL, Vector3(-23.55, -19.1, 13.0), Vector3.BACK, 11.45, 1.25, 20)
	for i in 3:
		var at := Vector2(9.2 + 9.5 * i, -55.3 + 0.9 * i)
		extrude([SOLID, Color8(120, 120, 118)], PackedVector2Array([at + Vector2(4.3, 5.2), at + Vector2(2.1, 6.3), at + Vector2(-4.3, -5.2), at + Vector2(-2.1, -6.3)]), 14.0, 14.24)
	tube(named_lamp(Color8(196, 58, 66)), Vector3(34.06, 37.0, 14.0), Vector3.BACK, 1.1, 0.5, 8)
	phones(Vector3(-9.9, 0.0, 3.8), -70.8)
	dc_mouth(Vector3(-49.6, 59.5, -0.6), 1.9, Vector2(54.3, -3.0), Vector2(62.3, 1.8))
	box(MATTE, Vector3(49.5, 52.2, -3.1), Vector3(49.9, 63.2, 2.6))
	top(HOLE, -35.6, -25.2, -3.0, 3.0, 82.02)
	node("Case", "", Vector3.ZERO, Quaternion.IDENTITY, true)
	screen("", Vector3(0.0, 36.925, 9.85), 49.3, 46.2, LCD)
	cover("BatteryDoor", "", Vector3(0.0, -63.5, -17.0), Vector3(-29.8, -63.5, -18.0), Vector3(29.8, 1.9, -17.05), SHELL)
	cover("ExtCover", "", Vector3(48.463, 57.65, -0.25), Vector3(49.95, 50.65, -4.05), Vector3(50.6, 64.55, 3.55), SHELL)
	aa_cells(Vector3(0.0, -33.5, -7.65), 14.6, 2.95)
	node("PhonesPort", "", Vector3(-9.9, -70.8, 3.8))
	node("CartAnchor", "", Vector3(0.0, 22.5, -10.45), HALF_TURN)
	node("ExtPort", "", Vector3(47.763, 57.65, -0.25))
	node("DCPort", "", Vector3(-49.7, 59.5, -0.6))
	for pad: Array in [["PadUp", -23.55, -9.225, 6.0, 10.0], ["PadDown", -23.55, -28.975, 6.0, 10.0],
			["PadLeft", -33.425, -19.1, 10.0, 6.0], ["PadRight", -13.675, -19.1, 10.0, 6.0]]:
		bar_button(pad[0], "", Vector3(pad[1], pad[2], 14.2), pad[3], pad[4], 2.0, TEAL)
	round_button("ButtonA", "", Vector3(31.5, -10.55, 14.2), 6.5, 2.6, TEAL)
	round_button("ButtonB", "", Vector3(11.95, -13.05, 14.2), 6.5, 2.6, TEAL)
	bar_button("Select", "", Vector3(11.925, -33.558, 14.2), 14.7, 2.6, 0.6, SLATE)
	bar_button("Start", "", Vector3(31.0, -31.4562, 14.2), 14.6, 2.6, 0.6, SLATE)
	part("PowerSwitch", "", Vector3(-29.0, 81.6, 0.1), func() -> void:
		tube(SLATE, Vector3(-29.0, 78.5, 0.1), Vector3.UP, 3.4, 6.6, 12))
	wheel("VolumeWheel", "", Vector3(41.0, 23.25, 0.2), 7.9, 2.8)
	wheel("ContrastWheel", "", Vector3(-41.0, 23.25, 0.2), 7.9, 2.8)
