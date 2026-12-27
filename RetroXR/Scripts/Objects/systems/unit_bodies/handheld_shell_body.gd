## HandheldShellBody -- what the built handheld shells share (UnitBody): a flat-faced case drawn as slabs across the
## screen's axis, with its window, its bay and its slot left open, and the round, long and wheel-shaped controls on it.
##
## The frame is the matching RetroXR-models GLB's: millimeters, +X the player's right, +Y the top edge, +Z out of the
## screen. RetroSystemModelShellHandheld lays it on its back.
class_name HandheldShellBody
extends UnitBody

const CELL_UP := Quaternion(-0.70710678, 0.0, 0.0, 0.70710678)     # + end to the top edge, out of the back
const CELL_DOWN := Quaternion(0.0, -0.70710678, 0.70710678, 0.0)   # + end to the bottom edge
const HALF_TURN := Quaternion(0.0, -1.0, 0.0, 0.0)                 # a cartridge's label to the back
const BLACK := [GLOSS, Color8(24, 24, 26)]
const MATTE := [SOLID, Color8(40, 40, 42)]
const HOLE := [CAVITY, Color8(4, 4, 4)]
const STEEL := [METAL, Color8(196, 194, 186)]


## `section` less each of `cuts` (Rect2s that reach its edge).
static func less(section: PackedVector2Array, cuts: Array) -> PackedVector2Array:
	var out := section
	for c: Rect2 in cuts:
		out = notched(out, c.position.x, c.end.x, c.position.y, c.end.y)
	return out


## A slab of `section` from z0 to z1 with a rectangular opening right through it.
func slab_round(paint: Array, section: PackedVector2Array, hole: Rect2, z0: float, z1: float) -> void:
	const FAR := 1000.0
	for part: Array in [[-FAR, hole.position.x, -FAR, FAR], [hole.end.x, FAR, -FAR, FAR],
			[hole.position.x, hole.end.x, -FAR, hole.position.y], [hole.position.x, hole.end.x, hole.end.y, FAR]]:
		for piece: PackedVector2Array in Geometry2D.intersect_polygons(section, rect(part[0], part[1], part[2], part[3])):
			extrude(paint, piece, z0, z1)


## A control on its own pivot: "<name>Pivot" at `at`, its mesh `<name>` drawn by `draw`.
func part(part_name: String, parent: String, at: Vector3, draw: Callable) -> void:
	node(part_name + "Pivot", parent, at)
	_at = at
	draw.call()
	node(part_name, part_name + "Pivot", at, Quaternion.IDENTITY, true)
	_at = Vector3.ZERO


## A round button standing `proud` of the face it is in.
func round_button(part_name: String, parent: String, at: Vector3, r: float, proud: float, paint: Array) -> void:
	part(part_name, parent, at, func() -> void: tube(paint, at - Vector3(0, 0, 1.3), Vector3.BACK, r, proud + 1.3, 14))


## A box of a button, `w` by `h`.
func bar_button(part_name: String, parent: String, at: Vector3, w: float, h: float, proud: float, paint: Array) -> void:
	part(part_name, parent, at, func() -> void:
		box(paint, at + Vector3(-w * 0.5, -h * 0.5, -1.3), at + Vector3(w * 0.5, h * 0.5, proud), ["-z"]))


## A thumbwheel about Z, `t` thick, with a mark on its rim so its turn is seen.
func wheel(part_name: String, parent: String, at: Vector3, r: float, t: float) -> void:
	part(part_name, parent, at, func() -> void:
		tube(MATTE, at, Vector3.BACK, r, t * 0.5, 20)
		tube(MATTE, at, Vector3.FORWARD, r, t * 0.5, 20)
		for i in 4:
			var a := TAU * i / 4.0
			tube([SOLID, Color8(92, 92, 96)], at + Vector3(cos(a), sin(a), 0) * (r - 0.75) - Vector3(0, 0, t * 0.5 + 0.02), Vector3.BACK, 0.8, t + 0.04, 6))


## A bay's four AA cells, side by side, turned about in turn; the first has its + end down.
func aa_cells(middle: Vector3, pitch: float, shift: float) -> void:
	for i in 4:
		var down := i % 2 == 0
		node("BatteryAA%d" % (i + 1), "", middle + Vector3((i - 1.5) * pitch, -shift if down else shift, 0.0), CELL_DOWN if down else CELL_UP)


## A loose cover's plate under its own pivot.
func cover(part_name: String, parent: String, at: Vector3, lo: Vector3, hi: Vector3, paint: Array) -> void:
	part(part_name, parent, at, func() -> void: box(paint, lo, hi))


## The 3.5 mm jack: a bright ring round a dark mouth in the lower end.
func phones(at: Vector3, end_y: float) -> void:
	tube(STEEL, Vector3(at.x, end_y + 1.0, at.z), Vector3.DOWN, 3.2, 1.25, 12)
	tube(HOLE, Vector3(at.x, end_y + 1.0, at.z), Vector3.DOWN, 1.85, 1.3, 10)


## A barrel jack's mouth in the left side: a black block, a dark hole and its pin.
func dc_mouth(at: Vector3, r: float, lo: Vector2, hi: Vector2) -> void:
	box(MATTE, Vector3(at.x - 0.25, lo.x, lo.y), Vector3(at.x + 1.0, hi.x, hi.y), ["+x"])
	tube(HOLE, at + Vector3(1.0, 0, 0), Vector3.LEFT, r, 1.3, 12)
	tube(STEEL, at + Vector3(1.0, 0, 0), Vector3.LEFT, 0.65, 1.4, 6)


## A screen's picture, on the panel's face: one quad, its texture upright.
func screen(parent: String, middle: Vector3, w: float, h: float, color: Color) -> void:
	face([SOLID, color], middle.x - w * 0.5, middle.x + w * 0.5, middle.y - h * 0.5, middle.y + h * 0.5, middle.z)
	node("Screen", parent, Vector3.ZERO, Quaternion.IDENTITY, true)


## The lamp's own material, named as the models name theirs (RetroSystemModelShellHandheld lights it).
static func named_lamp(color: Color) -> Array:
	var m := UnitBody.lamp(color)
	m.resource_name = "Built_Lamp"
	return [m, Color.WHITE]
