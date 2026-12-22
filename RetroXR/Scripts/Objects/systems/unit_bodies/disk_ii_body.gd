## DiskIIBody -- the Apple Disk II (A2M0003) floppy drive, built (UnitBody).
##
## At its real 155.6 x 95.6 x 219 mm, laid out from RetroXR-models apple/apple2/disk-drive
## (params.py; the GLB frame: Y up from the table, +Z the front): the beige steel cover on
## its four feet with nine vent slots a side, the black front with the disk's slot across
## it, the printed plate below and its red IN USE lamp (ActivityLED), and the inset back
## plate with the ribbon coming out at its top (CordExit, where the lead leaves along -Z).
## The rainbow apple is not drawn.
##
## The door (DoorPivot) is drawn OPEN, as every body's is: a quarter turn up about its pins
## and 10.8 back, level under the cover's top with its lip out in front. Closed it hangs
## over the slot (apple2_disk2.gd's lever_closed_deg and lever_closed_move). A seated disk's place
## is DiskAnchor, on the spindle: label up, the head window in along -Z.
class_name DiskIIBody
extends UnitBody

const TOP := 95.6
const FOOT := 5.0
const HALF_W := 77.8
const FRONT := 109.5
const BACK := -109.5
## The door's opening, and the slot either side of it.
const DOOR_X := Vector2(-20.1, 20.0)
const PIN := Vector3(0.0, 76.8, 98.2)
const SLIDE := 10.8


func _build() -> void:
	offset_mm = Vector3(0.0, -TOP * 0.5, 0.0)
	var cover := [SOLID, Color8(197, 193, 174)]
	var black := [SOLID, Color8(27, 25, 24)]
	var plate := [GLOSS, Color8(20, 20, 21)]
	var cavity := [CAVITY, Color8(5, 5, 5)]
	var metal := [METAL, Color8(170, 170, 168)]
	var rubber := [SOLID, Color8(30, 30, 30)]

	# The cover: a box on its feet, its front left open round the bezel.
	var plan := UnitBody.rrect(-HALF_W, HALF_W, BACK, FRONT, [0.0, 0.0, 0.0, 0.0], 1)
	loft(cover, plan, [Vector2(FOOT, 0.0), Vector2(TOP - 2.9, 0.0), Vector2(TOP - 0.85, 0.85), Vector2(TOP, 2.9)],
		func(mid: Vector2, _a: float, _b: float) -> bool: return mid.y > FRONT - 0.5)
	for at: Vector2 in [Vector2(-39.0, 73.8), Vector2(39.0, 73.8), Vector2(-39.0, -81.2), Vector2(39.0, -81.2)]:
		box(rubber, Vector3(at.x - 9.0, 0.0, at.y - 9.0), Vector3(at.x + 9.0, FOOT, at.y + 9.0), ["+y"])
	# Nine vent slots a side, each from the side over the edge onto the top.
	for i in 9:
		var z := FRONT - 112.0 - 10.16 * float(i)
		for s: float in [-1.0, 1.0]:
			var x := HALF_W * s
			face_x(cavity, x + 0.03 * s, 64.6, TOP - 2.9, z - 1.65, z + 1.65, s)
			top(cavity, minf(x - 2.9 * s, x - 14.5 * s), maxf(x - 2.9 * s, x - 14.5 * s), z - 1.65, z + 1.65, TOP + 0.03)

	# The front: the black bezel, 3.5 inside the cover's edge, round the door's opening and
	# the slot; the band round the slot a little proud.
	var fz := FRONT - 3.5
	var slot := Vector2(55.1, 58.4)
	var opening := Vector2(25.4, 86.6)
	for r: Array in [[-75.7, DOOR_X.x, slot.y, 93.5], [DOOR_X.y, 75.7, slot.y, 93.5], [DOOR_X.x, DOOR_X.y, opening.y, 93.5],
			[-75.7, DOOR_X.x, 7.1, slot.x], [DOOR_X.y, 75.7, 7.1, slot.x], [DOOR_X.x, DOOR_X.y, 7.1, opening.x]]:
		box(black, Vector3(r[0], r[2], FRONT - 14.0), Vector3(r[1], r[3], fz), ["-z"])
	for s: float in [-1.0, 1.0]:
		var x0 := minf(20.1 * s, 74.6 * s)
		var x1 := maxf(20.1 * s, 74.6 * s)
		box(black, Vector3(x0, slot.y, fz - 1.0), Vector3(x1, 64.2, fz + 1.5), ["-z"])
		box(black, Vector3(x0, 49.4, fz - 1.0), Vector3(x1, slot.x, fz + 1.5), ["-z"])
	# The cover's edge round the bezel.
	for r: Array in [[-HALF_W, -75.7, FOOT, 92.7], [75.7, HALF_W, FOOT, 92.7], [-75.7, 75.7, FOOT, 7.1], [-75.7, 75.7, 93.5, 94.7]]:
		box(cover, Vector3(r[0], r[2], FRONT - 14.0), Vector3(r[1], r[3], FRONT), ["-z"])
	# Behind the slot: the drive's dark inside, the finger recess's sloping floor, the clamp.
	box(cavity, Vector3(-75.0, 40.0, FRONT - 60.0), Vector3(75.0, 93.0, FRONT - 59.0), ["-z"])
	# Its slot's own walls, dark too.
	for x: Vector2 in [Vector2(-75.6, DOOR_X.x), Vector2(DOOR_X.y, 75.6)]:
		top(cavity, x.x, x.y, FRONT - 59.0, fz + 1.4, slot.x + 0.03)
		top(cavity, x.x, x.y, FRONT - 59.0, fz + 1.4, slot.y - 0.03, Vector3.DOWN)
	for s: float in [-1.0, 1.0]:
		face_x(cavity, 75.65 * s, 40.0, 93.0, FRONT - 59.0, fz - 0.2, -s)
	top(black, DOOR_X.x, DOOR_X.y, fz - 5.0, fz, opening.x)
	quad(black, Vector3(DOOR_X.x, opening.x, fz - 5.0), Vector3(DOOR_X.y, opening.x, fz - 5.0), Vector3(DOOR_X.y, slot.x, fz - 23.5),
		Vector3(DOOR_X.x, slot.x, fz - 23.5), Vector3(0.0, 0.5, 0.87))
	tube([SOLID, Color8(222, 216, 196)], Vector3(0.0, 66.0, fz - 77.0), Vector3.DOWN, 17.0, 7.0, 16)
	for x: float in [-23.8, 23.8]:
		box(metal, Vector3(x - 2.2, 54.6, fz - 9.0), Vector3(x + 2.2, 58.4, fz - 5.0), ["-z"])
	# The printed plate, its words left to the model, and the lamp's hole.
	box(plate, Vector3(-75.2, 7.6, fz), Vector3(75.2, 49.2, fz + 0.35), ["-z"])
	var lamp_at := Vector3(-44.8, 29.8, fz)
	tube(black, lamp_at, Vector3.BACK, 3.75, 0.5, 14)
	node("Body", "", Vector3.ZERO, Quaternion.IDENTITY, true)

	_back(cover, cavity)
	node("Rear", "", Vector3.ZERO, Quaternion.IDENTITY, true)

	tube([UnitBody.lamp(Color8(128, 18, 20)), Color.WHITE], lamp_at, Vector3.BACK, 2.5, 0.8, 12)
	node("ActivityLED", "", Vector3.ZERO, Quaternion.IDENTITY, true)

	_door(black, metal)
	node("DiskAnchor", "", Vector3(0.0, 56.75, fz - 77.0), Quaternion(0.0, 0.70711, 0.70711, 0.0))
	node("CordExit", "", Vector3(-49.2, 85.0, BACK - 4.0), Quaternion(0.0, 1.0, 0.0, 0.0))


## A rectangle on a side (+-X) face.
func face_x(paint: Array, x: float, y0: float, y1: float, z0: float, z1: float, side: float) -> void:
	quad(paint, Vector3(x, y0, z0), Vector3(x, y0, z1), Vector3(x, y1, z1), Vector3(x, y1, z0), Vector3(side, 0.0, 0.0))


## The door, drawn about its pins turned open: the flat panel and the thicker lip under it.
func _door(black: Array, metal: Array) -> void:
	_at = PIN
	_xf = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-90.0)), Vector3.ZERO)
	box(black, Vector3(-19.8, 64.2, 103.0), Vector3(19.7, 86.2, 106.0))
	box(black, Vector3(-19.8, 50.3, 101.9), Vector3(19.7, 64.2, 108.1))
	box(metal, Vector3(-11.8, 76.2, 93.8), Vector3(8.2, 77.4, 103.0), ["+z"])
	_at = Vector3.ZERO
	_xf = Transform3D.IDENTITY
	node("DoorPivot", "", PIN + Vector3(0.0, 0.0, -SLIDE), Quaternion.IDENTITY, true)


## The back: its plate, the red label, the ribbon's start.
func _back(cover: Array, cavity: Array) -> void:
	var bz := BACK
	box([SOLID, Color8(112, 36, 34)], Vector3(-HALF_W + 13.0, 19.0, bz - 0.2), Vector3(HALF_W - 53.0, 86.0, bz), ["+z"])
	box(cavity, Vector3(-65.2, 83.0, bz - 0.1), Vector3(-33.2, 92.0, bz), ["+z"])
	box([SOLID, Color8(222, 216, 196)], Vector3(-64.2, 86.0, bz - 3.0), Vector3(-34.2, 90.5, bz), ["+z"])
	box([SOLID, Color8(150, 150, 146)], Vector3(-61.9, 84.45, bz - 4.0), Vector3(-36.5, 85.55, bz), ["+z"])
	box(cover, Vector3(-HALF_W + 2.0, FOOT + 1.0, bz - 0.05), Vector3(HALF_W - 2.0, FOOT + 3.0, bz), ["+z"])
