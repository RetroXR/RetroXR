## Disk1581Body -- the Commodore 1581 3.5-inch disk drive, built (UnitBody).
##
## The drive at its real 140 x 63 x 230 mm, laid out from RetroXR-models
## commodore/c128/disk-drive-1581 (MEASUREMENTS.md; the GLB frame: Y up from the table, +Z the
## front, the front face at z 115): the cover over the tray, the tray drafting in to the plinth
## on four small feet, the seam at 37.2, the eight grooves across the top near the back. In
## front: the dark opening with the 3.5-inch slot, the recessed lamp panel (POWER red,
## DRIVE green: DriveLED, the one the unit lights), the channel down the middle, the name
## plate and the EJECT button (EjectPivot/EjectButton, pressed 2 straight in; there is no
## lever). At the back: the SERIAL, INTERFACE and POWER DINs (SerialAnchor, where the cord
## leaves; InterfaceAnchor; PowerAnchor), the rocker (PowerSwitchPivot) and the two DEVICE
## switches (DeviceSwitch1Pivot, DeviceSwitch2Pivot). A seated disk's place is DiskAnchor,
## the GLB's own transform (label up, shutter first along -Z).
class_name Disk1581Body
extends UnitBody

const TOP := 63.0
const FRONT := 115.0
const BACK := -115.0


func _build() -> void:
	# The GLB's bounds run z -115.3 .. 117.5 (the eject button stands proud): centred on that.
	offset_mm = Vector3(0.0, -TOP * 0.5, -1.1)
	var case_c := [SOLID, Color8(212, 207, 194)]
	var shade := [SOLID, Color8(190, 185, 172)]
	var groove := [SOLID, Color8(172, 168, 156)]
	var seam := [SOLID, Color8(92, 88, 80)]
	var black := [SOLID, Color8(22, 22, 22)]
	var cavity := [CAVITY, Color8(6, 6, 6)]
	var plate := [METAL, Color8(176, 176, 172)]

	# The tray drafting in from the seam to the plinth's foot (square-cornered, so its
	# insets stay a plan), the cover straight above it, its top edges rolled.
	loft(case_c, UnitBody.rect(-70.0, 70.0, BACK, FRONT),
		[Vector2(1.5, 12.4), Vector2(13.1, 9.4), Vector2(16.0, 1.8), Vector2(37.2, 0.0)], Callable(), true, false)
	var plan := UnitBody.rrect(-70.0, 70.0, BACK, FRONT, [3.0, 3.0, 3.0, 3.0], 2)
	loft(case_c, plan, [Vector2(37.2, 0.0), Vector2(61.0, 0.0), Vector2(62.4, 0.8), Vector2(TOP, 2.5)],
		Callable(), false, true)
	loft(seam, plan, [Vector2(36.6, -0.06), Vector2(37.8, -0.06)],
		func(mid: Vector2, _a: float, _b: float) -> bool: return mid.y > FRONT - 1.0, false, false)
	for at: Vector2 in [Vector2(-32.0, 106.0), Vector2(29.0, 106.0), Vector2(-46.0, -100.0), Vector2(46.0, -100.0)]:
		tube(black, Vector3(at.x, 0.0, at.y), Vector3.UP, 4.5, 1.5, 10)
	# The top's eight grooves, the rearmost 12 from the back.
	for i in 8:
		var z := BACK + 12.0 + 3.2 * i
		top(groove, -70.0, 70.0, z - 0.8, z + 0.8, TOP + 0.02)

	# The front: the dark opening and the slot through the mechanism's bezel in it.
	var fz := FRONT + 0.02
	face(black, -41.3, 54.9, 40.5, 48.4, fz)
	face(cavity, -40.2, 53.8, 41.7, 46.3, fz + 0.02)
	# The lamp panel left of it and the strip right of it, recessed; the channel; the plate.
	face(shade, -70.0, -41.3, 41.7, 48.4, fz)
	face(shade, 54.9, 70.0, 40.5, 48.4, fz)
	face(shade, -11.5, 19.2, 9.0, 40.5, fz)
	box(plate, Vector3(-61.4, 17.0, FRONT - 0.1), Vector3(-20.1, 26.3, FRONT + 0.3), ["-z"])
	# The C= frame (its mark not drawn) and the eject button's well.
	face(shade, -61.0, -54.4, 28.4, 35.5, fz)
	face(cavity, 37.5, 55.5, 27.15, 33.85, fz + 0.01)
	node("Body", "", Vector3.ZERO, Quaternion.IDENTITY, true)

	_back(black, cavity, plate)
	node("Rear", "", Vector3.ZERO, Quaternion.IDENTITY, true)

	# EJECT: a rounded bar 16.8 x 5.4 standing 2.5 out of its well.
	var eject := Vector3(46.5, 30.5, FRONT)
	_at = eject
	var cap := [GLOSS, Color8(200, 195, 182)]
	box(cap, eject + Vector3(-5.7, -2.7, -1.0), eject + Vector3(5.7, 2.7, 2.5))
	for s: float in [-1.0, 1.0]:
		tube(cap, eject + Vector3(5.7 * s, 0.0, -1.0), Vector3.BACK, 2.7, 3.5, 10)
	node("EjectPivot", "", eject)
	node("EjectButton", "EjectPivot", eject, Quaternion.IDENTITY, true)
	_at = Vector3.ZERO

	# The lamps: POWER red over DRIVE green, each a lens 5 x 1.4 in its window.
	box([UnitBody.lamp(Color8(130, 24, 20)), Color.WHITE], Vector3(-60.25, 46.5, FRONT - 0.6), Vector3(-55.25, 47.9, FRONT), ["-z"])
	node("PowerLED", "", Vector3.ZERO, Quaternion.IDENTITY, true)
	box([UnitBody.lamp(Color8(30, 120, 40)), Color.WHITE], Vector3(-60.25, 42.9, FRONT - 0.6), Vector3(-55.25, 44.3, FRONT), ["-z"])
	node("DriveLED", "", Vector3.ZERO, Quaternion.IDENTITY, true)

	# The rocker, drawn off, and the DEVICE switches' two sliders, both up (device 8).
	var rocker := Vector3(-45.85, 14.5, -111.0)
	_at = rocker
	box([GLOSS, Color8(22, 22, 22)], rocker + Vector3(-6.3, -5.4, -4.0), rocker + Vector3(6.3, 5.4, -2.0))
	node("PowerSwitchPivot", "", rocker)
	node("PowerSwitch", "PowerSwitchPivot", rocker, Quaternion.IDENTITY, true)
	for pair: Array in [["DeviceSwitch1", Vector3(-9.9, 14.6, -113.4)], ["DeviceSwitch2", Vector3(-12.7, 14.6, -113.4)]]:
		var at: Vector3 = pair[1]
		_at = at
		box([SOLID, Color8(232, 232, 228)], at + Vector3(-0.75, -1.1, -1.6), at + Vector3(0.75, 1.1, 0.0))
		node(str(pair[0]) + "Pivot", "", at)
		node(str(pair[0]), str(pair[0]) + "Pivot", at, Quaternion.IDENTITY, true)
	_at = Vector3.ZERO

	# A seated disk's middle and the three DINs' mouths (SERIAL and INTERFACE as drawn, UnitBody.serial_din).
	node("DiskAnchor", "", Vector3(6.8, 44.0, 56.0), Quaternion(-0.70711, 0.0, 0.0, 0.70711))
	node("SerialAnchor", "", Vector3(43.6, 17.9, BACK - 0.3 - SERIAL_DIN_PROUD))
	node("InterfaceAnchor", "", Vector3(21.5, 17.9, BACK - 0.3 - SERIAL_DIN_PROUD))
	node("PowerAnchor", "", Vector3(-26.8, 17.9, -114.0))


## The back: the three DINs in their black rings, the rocker's well and the DEVICE window.
func _back(black: Array, cavity: Array, metal: Array) -> void:
	var back := BACK
	for sx: float in [43.6, 21.5, -26.8]:
		tube(black, Vector3(sx, 17.9, back), Vector3.FORWARD, 8.8, 0.3, 14)
		if sx > 0.0:
			# SERIAL and INTERFACE: the two serial-bus DINs (UnitBody.serial_din).
			serial_din(sx, 17.9, back - 0.3)
			continue
		tube(metal, Vector3(sx, 17.9, back - 0.3), Vector3.FORWARD, 7.0, 0.05, 14)
		face(cavity, sx - 4.0, sx + 4.0, 14.0, 21.8, back - 0.4, Vector3.FORWARD)
	face(cavity, -52.7, -39.0, 8.4, 20.6, back - 0.02, Vector3.FORWARD)
	face(black, -14.2, -8.4, 8.7, 17.5, back - 0.02, Vector3.FORWARD)
