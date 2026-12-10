## DatasetteBody -- the Commodore 1530 (C2N) Datasette, built (UnitBody).
##
## The beige recorder at its real 195 x 151 x 49 mm, laid out from RetroXR-models
## commodore/c64/datasette (params.py; the GLB frame: Y up from the table, +Z the key
## side): the case with its rolled ends and back and the two bumpers either side of the
## key bank; the off-white key well and its six brown piano keys (EJECT is the unit's
## EjectButton, pressed down); the cassette door, hinged at its back (LidPivot), over the
## bay with its two reel spindles (CassetteAnchor, where a seated cassette's middle goes);
## the counter with its reset button; the SAVE lamp; the cord's grommet (CableAnchor).
##
## Two editions: the C64-era unit (the white printed plate with the dark band and seven
## bars, a smoked door with a blue-gray rim, two plaques at the right) and the VIC-20-era
## one (`vic`: a brushed-aluminum plate round a smaller aluminum-faced door, the SAVE lamp
## on the plate above RECORD, one plaque for the counter, the grommet near the middle).
class_name DatasetteBody
extends UnitBody

const KEY_X: Array[float] = [-60.5, -42.0, -23.4, -4.9, 13.7, 32.3]
## The key bank's well across the front: x, and its back (z) under the plate's edge.
const WELL_X := Vector2(-77.0, 48.8)
const WELL_BACK := 48.8
const POCKET_X := Vector2(-70.3, 42.1)
const TOP := 49.0

var vic := false


func _init(vic20: bool) -> void:
	vic = vic20


func _build() -> void:
	offset_mm = Vector3(0.0, -TOP * 0.5, 0.0)
	var case_c := [SOLID, Color8(186, 180, 160)]
	var surround := [SOLID, Color8(228, 226, 216)]
	var black := [GLOSS, Color8(18, 18, 20)]
	var cavity := [CAVITY, Color8(6, 6, 6)]
	var seam := [SOLID, Color8(120, 114, 98)]
	var walls := [SOLID, Color8(46, 44, 42)]
	var mech := [SOLID, Color8(152, 152, 145) if vic else Color8(184, 176, 156)]
	var plaque := [SOLID, Color8(196, 191, 173)]

	# The case: R13 in plan, its top edge rolled over at the ends and the back.
	var plan := UnitBody.rrect(-97.5, 97.5, -75.5, 75.5, [13.0, 13.0, 13.0, 13.0], 4, [WELL_X.y, WELL_X.x])
	var rings := [Vector2(0.0, 0.0), Vector2(6.0, 0.0), Vector2(33.0, 0.0), Vector2(41.0, 1.6),
		Vector2(46.9, 6.0), Vector2(TOP, 12.0)]
	var rebate := UnitBody.rect(-68.5, 39.8, -53.5, 15.5) if vic else UnitBody.rect(-74.4, 47.5, -62.6, 15.4)
	var in_well := func(mid: Vector2, y0: float, _y1: float) -> bool:
		return mid.y > 70.0 and mid.x > WELL_X.x and mid.x < WELL_X.y and y0 >= 6.0
	loft(case_c, plan, rings, in_well, true, true,
		[UnitBody.rect(WELL_X.x, WELL_X.y, WELL_BACK, 90.0), rebate])
	# The base band's joint, a hairline all round.
	loft(seam, plan, [Vector2(5.7, -0.08), Vector2(6.3, -0.08)],
		func(mid: Vector2, _a: float, _b: float) -> bool: return mid.y > 70.0 and mid.x > WELL_X.x and mid.x < WELL_X.y,
		false, false)

	# The key well: the off-white posts and sill, unlit black inside.
	box(surround, Vector3(WELL_X.x, 6.0, WELL_BACK), Vector3(POCKET_X.x, TOP, 75.5), ["+x", "-z"])
	box(surround, Vector3(POCKET_X.y, 6.0, WELL_BACK), Vector3(WELL_X.y, TOP, 75.5), ["-x", "-z"])
	box(surround, Vector3(POCKET_X.x, 6.0, 70.5), Vector3(POCKET_X.y, 17.0, 75.5), ["-x", "+x"])
	face(cavity, POCKET_X.x, POCKET_X.y, 7.0, TOP, WELL_BACK + 0.01)
	top(cavity, POCKET_X.x, POCKET_X.y, WELL_BACK, 70.5, 7.0)
	quad(cavity, Vector3(POCKET_X.x, 7.0, WELL_BACK), Vector3(POCKET_X.x, TOP, WELL_BACK),
		Vector3(POCKET_X.x, TOP, 75.5), Vector3(POCKET_X.x, 7.0, 75.5), Vector3.RIGHT)
	quad(cavity, Vector3(POCKET_X.y, 7.0, WELL_BACK), Vector3(POCKET_X.y, TOP, WELL_BACK),
		Vector3(POCKET_X.y, TOP, 75.5), Vector3(POCKET_X.y, 7.0, 75.5), Vector3.LEFT)

	# The bay under the door: its rebate's walls, the mechanism's floor, the spindles.
	var r0: Vector2 = rebate[0]
	var r1: Vector2 = rebate[2]
	var floor_y := 28.0
	var lip := 44.0
	for part: Array in [[walls, floor_y, lip], [surround, lip, TOP]]:
		var p: Array = part[0]
		var y0: float = part[1]
		var y1: float = part[2]
		face(p, r0.x, r1.x, y0, y1, r0.y)
		face(p, r0.x, r1.x, y0, y1, r1.y, Vector3.FORWARD)
		quad(p, Vector3(r0.x, y0, r0.y), Vector3(r0.x, y1, r0.y), Vector3(r0.x, y1, r1.y), Vector3(r0.x, y0, r1.y), Vector3.RIGHT)
		quad(p, Vector3(r1.x, y0, r0.y), Vector3(r1.x, y1, r0.y), Vector3(r1.x, y1, r1.y), Vector3(r1.x, y0, r1.y), Vector3.LEFT)
	top(mech, r0.x, r1.x, r0.y, r1.y, floor_y)
	for hub_x: float in [-35.6, 6.8]:
		tube(black, Vector3(hub_x, floor_y, -23.5), Vector3.UP, 7.5, 1.0, 12)
		tube(black, Vector3(hub_x, floor_y, -23.5), Vector3.UP, 3.6, 15.5, 8)
	box(black, Vector3(-30.0, floor_y, 11.5), Vector3(-18.0, 40.0, 13.0))
	box([METAL, Color8(150, 150, 148)], Vector3(-26.9, floor_y, -30.0), Vector3(-1.9, floor_y + 0.3, -12.0), ["-y"])

	if vic:
		_vic_deck(surround, black, plaque)
	else:
		_c64_deck(black, plaque)

	# The cord's rubber grommet on the back wall.
	var gx := -5.0 if vic else 27.0
	tube(black, Vector3(gx, 18.0, -75.5), Vector3.FORWARD, 5.5, 1.5, 12)
	face(cavity, gx - 2.5, gx + 2.5, 15.5, 20.5, -77.02, Vector3.FORWARD)

	# The five keys that stay with the body; EJECT is its own node.
	var key := [GLOSS, Color8(92, 77, 64) if vic else Color8(42, 26, 14)]
	var key_face := [SOLID, Color8(80, 67, 56) if vic else Color8(26, 25, 25)]
	var grip := [SOLID, Color8(118, 106, 95) if vic else Color8(28, 18, 10)]
	for i in 5:
		_key(KEY_X[i], key, key_face, grip)
	node("Body", "", Vector3.ZERO, Quaternion.IDENTITY, true)
	_at = Vector3(KEY_X[5], 48.3, 59.9)
	_key(KEY_X[5], key, key_face, grip)
	node("EjectButton", "", _at, Quaternion.IDENTITY, true)
	_at = Vector3.ZERO

	_lid()

	# Where the game puts things: a seated cassette's middle (side A up, its head edge
	# toward the keys), and the cord's cut end in the grommet, leaving along -Z.
	node("CassetteAnchor", "", Vector3(-14.4, 36.0, -20.6), Quaternion(-0.70711, 0.0, 0.0, 0.70711))
	node("CableAnchor", "", Vector3(gx, 18.0, -76.4))


## One piano key at x `c`: the brown cap (a lip 6 tall at the front, a lower tier over its
## last 5), the face under it running down into the well, the ribbed grip patch.
func _key(c: float, key: Array, key_face: Array, grip: Array) -> void:
	var hw := 8.75
	box(key, Vector3(c - hw, 42.3, 54.3), Vector3(c + hw, 48.3, 70.5))
	box(key, Vector3(c - hw, 42.3, 49.3), Vector3(c + hw, 46.7, 54.3), ["+z"])
	box(key_face, Vector3(c - hw, 16.0, 49.3), Vector3(c + hw, 42.3, 69.9), ["+y"])
	box(grip, Vector3(c - 6.0, 48.3, 62.8), Vector3(c + 6.0, 48.55, 68.8), ["-y"])


## The C64-era deck: the white printed plate in front of the door with its dark band
## and seven bars, the COUNTER plaque with its window and reset button, the SAVE plaque
## and its red lamp.
func _c64_deck(black: Array, plaque: Array) -> void:
	var white := [SOLID, Color8(238, 238, 234)]
	var band := [SOLID, Color8(40, 40, 43)]
	box(white, Vector3(-75.7, TOP - 0.2, 15.4), Vector3(WELL_X.y, TOP + 0.2, WELL_BACK), ["-y"])
	box(band, Vector3(-74.4, TOP + 0.2, 18.0), Vector3(10.4, TOP + 0.25, 38.5), ["-y"])
	var x := 11.5
	for i in 7:
		var w := 3.6 - 2.7 * i / 6.0
		box(band, Vector3(x, TOP + 0.2, 15.4), Vector3(x + w, TOP + 0.25, 40.2), ["-y"])
		x += w + (2.3 + 2.1 * i / 5.0 if i < 6 else 0.0)
	# The key legends' symbols, a dot or a triangle over each key, are too small to draw.
	box(plaque, Vector3(50.0, TOP - 0.2, 0.8), Vector3(79.5, TOP + 0.4, 17.4), ["-y"])
	box(black, Vector3(52.6, TOP + 0.4, 4.1), Vector3(68.0, TOP + 0.45, 10.8), ["-y"])
	box(black, Vector3(71.1, TOP, 4.1), Vector3(77.0, TOP + 3.0, 11.5), ["-y"])
	box(plaque, Vector3(50.0, TOP - 0.2, 23.1), Vector3(79.5, TOP + 0.4, 33.4), ["-y"])
	tube([GLOSS, Color8(176, 16, 12)], Vector3(57.2, TOP + 0.4, 28.2), Vector3.UP, 1.5, 1.1, 8)


## The VIC-20-era deck: one brushed-aluminum sheet over the deck round the door, the
## SAVE lamp in a cream ring on it above RECORD, one plain plaque for the counter (white
## wheels) and its reset button.
func _vic_deck(surround: Array, black: Array, plaque: Array) -> void:
	var sheet := [METAL, Color8(186, 187, 182)]
	var x0 := -76.0
	var x1 := 49.5
	var z0 := -61.0
	var z1 := WELL_BACK
	for r: Array in [[x0, x1, z0, -53.5], [x0, x1, 15.5, z1], [x0, -68.5, -53.5, 15.5], [39.8, x1, -53.5, 15.5]]:
		box(sheet, Vector3(r[0], TOP - 0.2, r[2]), Vector3(r[1], TOP + 0.2, r[3]), ["-y"])
	tube(surround, Vector3(-59.0, TOP + 0.2, 26.0), Vector3.UP, 2.4, 0.3, 10)
	tube([GLOSS, Color8(176, 16, 12)], Vector3(-59.0, TOP + 0.5, 26.0), Vector3.UP, 1.5, 0.9, 8)
	box(plaque, Vector3(51.5, TOP - 0.2, 0.8), Vector3(79.5, TOP + 0.4, 18.5), ["-y"])
	box([SOLID, Color8(236, 236, 230)], Vector3(53.5, TOP + 0.4, 7.5), Vector3(63.3, TOP + 0.45, 11.0), ["-y"])
	box(black, Vector3(69.0, TOP, 4.6), Vector3(72.6, TOP + 3.0, 10.8), ["-y"])


## The cassette door, hinged on its back edge (LidPivot): its rim round a cassette-shaped
## window (the back edge lower at the ends, the front edge higher), light ribbed strips at
## the window's ends, and the clear pane over it.
func _lid() -> void:
	var pivot := Vector3(-14.3, 47.0, -53.0) if vic else Vector3(-13.5, 47.0, -62.0)
	_at = pivot
	var rim := [METAL, Color8(186, 187, 182)] if vic else [SOLID, Color8(144, 150, 158)]
	var strip := [SOLID, Color8(112, 114, 118)] if vic else [SOLID, Color8(196, 198, 202)]
	var pane := [GLASS, Color(0.04, 0.04, 0.04, 0.18)] if vic else [GLASS, Color8(62, 56, 48, 56)]
	# lid x0, x1, z0, z1; window x0, x1, z0, z1; back steps (inset, depth); front steps (inset, depth)
	var lid := [-68.0, 39.3, -53.0, 15.0] if vic else [-73.9, 47.0, -61.6, 14.9]
	var win := [-59.5, 30.4, -43.5, 1.2] if vic else [-66.7, 40.3, -47.5, 1.3]
	var back_step := Vector2(21.0, 4.5) if vic else Vector2(16.0, 7.0)
	var front_step := Vector2(14.0, 4.0) if vic else Vector2(15.0, 4.5)
	var y0 := 45.0
	var y1 := 48.0
	box(rim, Vector3(lid[0], y0, lid[2]), Vector3(lid[1], y1, win[2]))
	box(rim, Vector3(lid[0], y0, win[3]), Vector3(lid[1], y1, lid[3]))
	box(rim, Vector3(lid[0], y0, win[2]), Vector3(win[0], y1, win[3]), ["-z", "+z"])
	box(rim, Vector3(win[1], y0, win[2]), Vector3(lid[1], y1, win[3]), ["-z", "+z"])
	for side: Array in [[win[0], win[0] + back_step.x], [win[1] - back_step.x, win[1]]]:
		box(rim, Vector3(side[0], y0 + 1.5, win[2]), Vector3(side[1], y1, win[2] + back_step.y), ["-z"])
	for side: Array in [[win[0], win[0] + front_step.x], [win[1] - front_step.x, win[1]]]:
		box(rim, Vector3(side[0], y0 + 1.5, win[3] - front_step.y), Vector3(side[1], y1, win[3]), ["+z"])
	box(strip, Vector3(win[0], y1 - 0.8, win[2] + back_step.y), Vector3(win[0] + 5.0, y1 - 0.1, win[3] - front_step.y))
	box(strip, Vector3(win[1] - 5.0, y1 - 0.8, win[2] + back_step.y), Vector3(win[1], y1 - 0.1, win[3] - front_step.y))
	if vic:
		# The orange AUTO STOP film under the window, between the hubs.
		box([SOLID, Color8(214, 143, 0)], Vector3(-22.0, y1 - 1.6, -22.0), Vector3(2.5, y1 - 1.4, -5.0))
	box(pane, Vector3(win[0], y1 - 1.2, win[2]), Vector3(win[1], y1 - 0.3, win[3]), ["-x", "+x", "-z", "+z"])
	node("LidPivot", "", pivot)
	node("Lid", "LidPivot", pivot, Quaternion.IDENTITY, true)
	_at = Vector3.ZERO
