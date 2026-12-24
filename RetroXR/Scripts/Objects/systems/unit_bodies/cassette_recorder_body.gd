## CassetteRecorderBody -- a plain portable cassette recorder of about 1980, built (UnitBody).
##
## No particular maker's: the flat "shoebox" a ZX81 or a Spectrum loaded from, 145 x 48 x 235
## mm. Y up from the table, +Z the key side: six piano keys across the front (EJECT is the
## right one, the unit's EjectButton, pressed down), the cassette's door behind them hinged at
## its back (LidPivot) over the bay with its two spindles (CassetteAnchor, where a seated
## cassette's middle goes), the speaker's slots over the back half, a tape counter, and the
## lead out of its back (CableAnchor).
class_name CassetteRecorderBody
extends UnitBody

const TOP := 48.0
const HALF_W := 72.5
const HALF_D := 117.5
const BAY := [-54.0, 54.0, 10.0, 80.0]
const KEYS_Z := Vector2(86.0, 110.0)


func _build() -> void:
	offset_mm = Vector3(0.0, -TOP * 0.5, 0.0)
	var case_c := [SOLID, Color8(46, 47, 50)]
	var deck := [GLOSS, Color8(30, 30, 32)]
	var trim := [METAL, Color8(176, 178, 180)]
	var black := [GLOSS, Color8(16, 16, 18)]
	var mech := [SOLID, Color8(96, 96, 98)]
	var cavity := [CAVITY, Color8(5, 5, 5)]
	var plan := UnitBody.rrect(-HALF_W, HALF_W, -HALF_D, HALF_D, [8.0, 8.0, 8.0, 8.0], 4)
	loft(case_c, plan, [Vector2(0.0, 2.0), Vector2(2.0, 0.0), Vector2(TOP - 3.0, 0.0), Vector2(TOP - 0.8, 0.8), Vector2(TOP, 3.0)],
		Callable(), true, true, [UnitBody.rect(BAY[0], BAY[1], BAY[2], BAY[3]), UnitBody.rect(-62.0, 62.0, KEYS_Z.x, KEYS_Z.y)])
	# The bay: its walls, the mechanism's floor, the spindles.
	var floor_y := 28.0
	_well(deck, BAY[0], BAY[1], BAY[2], BAY[3], floor_y)
	top(mech, BAY[0], BAY[1], BAY[2], BAY[3], floor_y)
	for x: float in [-21.2, 21.2]:
		tube(black, Vector3(x, floor_y, 42.1), Vector3.UP, 7.0, 1.0, 12)
		tube(black, Vector3(x, floor_y, 42.1), Vector3.UP, 3.6, 13.0, 8)
	# The key bank's well, and the keys.
	_well(black, -62.0, 62.0, KEYS_Z.x, KEYS_Z.y, 36.0)
	top(cavity, -62.0, 62.0, KEYS_Z.x, KEYS_Z.y, 36.0)
	for i in 5:
		_key(i)
	# The speaker's slots, the maker's strip, the counter.
	for i in 14:
		var z := -104.0 + 6.4 * float(i)
		top(cavity, -52.0, 20.0, z - 1.4, z + 1.4, TOP + 0.03)
	box(trim, Vector3(-62.0, TOP - 0.2, -6.0), Vector3(62.0, TOP + 0.4, 2.0), ["-y"])
	box(black, Vector3(32.0, TOP - 0.2, -40.0), Vector3(58.0, TOP + 0.5, -24.0), ["-y"])
	top([SOLID, Color8(226, 226, 220)], 36.0, 50.0, -35.0, -29.0, TOP + 0.53)
	tube(black, Vector3(47.0, TOP, -70.0), Vector3.UP, 9.0, 3.0, 20)
	# The lead's grommet on the back wall.
	tube(black, Vector3(-40.0, 20.0, -HALF_D), Vector3.FORWARD, 4.5, 2.0, 12)
	node("Body", "", Vector3.ZERO, Quaternion.IDENTITY, true)
	_at = Vector3(_key_x(5), TOP, 98.0)
	_key(5)
	node("EjectButton", "", _at, Quaternion.IDENTITY, true)

	# The door: a rim round a clear window, hinged at its back.
	var pivot := Vector3(0.0, 46.5, float(BAY[2]) + 0.5)
	_at = pivot
	var x0 := float(BAY[0]) + 0.6
	var x1 := float(BAY[1]) - 0.6
	var z0 := float(BAY[2]) + 0.6
	var z1 := float(BAY[3]) - 0.6
	var y0 := 44.5
	var y1 := TOP - 0.2
	box(deck, Vector3(x0, y0, z0), Vector3(x1, y1, 24.0))
	box(deck, Vector3(x0, y0, 60.0), Vector3(x1, y1, z1))
	box(deck, Vector3(x0, y0, 24.0), Vector3(-36.0, y1, 60.0), ["-z", "+z"])
	box(deck, Vector3(36.0, y0, 24.0), Vector3(x1, y1, 60.0), ["-z", "+z"])
	box([GLASS, Color(0.05, 0.05, 0.06, 0.28)], Vector3(-36.0, y1 - 1.4, 24.0), Vector3(36.0, y1 - 0.5, 60.0), ["-x", "+x", "-z", "+z"])
	node("LidPivot", "", pivot)
	node("Lid", "LidPivot", pivot, Quaternion.IDENTITY, true)
	_at = Vector3.ZERO
	node("CassetteAnchor", "", Vector3(0.0, 36.0, 44.6), Quaternion(-0.70711, 0.0, 0.0, 0.70711))
	node("CableAnchor", "", Vector3(-40.0, 20.0, -HALF_D - 2.0))


static func _key_x(i: int) -> float:
	return -51.0 + 20.4 * float(i)


func _key(i: int) -> void:
	var x := _key_x(i)
	var paint := [SOLID, Color8(150, 40, 36)] if i == 0 else [SOLID, Color8(200, 201, 200)]
	box(paint, Vector3(x - 9.4, 38.0, KEYS_Z.x + 1.0), Vector3(x + 9.4, 47.0, 95.0), ["-y", "+z"])
	box(paint, Vector3(x - 9.4, 38.0, 95.0), Vector3(x + 9.4, 50.5, KEYS_Z.y - 1.0), ["-y"])


## The four walls of a rectangular well, from the top down to `y0`.
func _well(paint: Array, x0: float, x1: float, z0: float, z1: float, y0: float) -> void:
	face(paint, x0, x1, y0, TOP, z0)
	face(paint, x0, x1, y0, TOP, z1, Vector3.FORWARD)
	quad(paint, Vector3(x0, y0, z0), Vector3(x0, TOP, z0), Vector3(x0, TOP, z1), Vector3(x0, y0, z1), Vector3.RIGHT)
	quad(paint, Vector3(x1, y0, z0), Vector3(x1, TOP, z0), Vector3(x1, TOP, z1), Vector3(x1, y0, z1), Vector3.LEFT)
