## CompactFloppyShell -- Amstrad's 3-inch compact floppy disc, built.
##
## Sizes from RetroXR-models amstrad/cpc/disc-cf2 (params.py; the origin in the middle of the case,
## +Y the edge that goes into the drive first, +Z side A): a rigid black case 80 x 100 x 5 mm with the
## head window, the hub and the index window on both faces, white because the shutter and the hub
## behind them are, the notch and the two locating holes of the leading edge, each side's white
## write-protect piece at its own left corner, and side B's paper label with its fold round the rear
## edge. Side A's label is RetroCartridge's own (LABEL, LABEL_AT), which the game's art goes on.
##
## Drawn with UnitBody's tools, once, and shared by every disc. The openings are plates a hair proud
## of the faces, as the 5.25-inch disk's are.
class_name CompactFloppyShell
extends RefCounted

const HALF := Vector3(40.0, 50.0, 2.5)
## Side A's label, in meters: 71.5 x 33.1 mm, from the rear edge up.
const LABEL := Vector3(0.0715, 0.0331, 0.0002)
const LABEL_AT := Vector3(0.0, -0.03335, 0.0026)
const PAPER := Color8(233, 232, 226)

const CASE := Color8(44, 45, 49)
const WHITE := Color8(240, 242, 241)
const HUB := Color8(222, 220, 212)
const DARK := Color8(20, 20, 22)
## The write-protect piece's slot, and the notch beside it, on the leading edge (side A).
const PROTECT := Vector2(-35.1, -30.95)
const NOTCH := Vector2(-23.7, -20.35)
const PROUD := 0.05

static var _mesh: ArrayMesh = null


## The disc's body, less side A's label: a new node over the one shared mesh.
static func build() -> MeshInstance3D:
	if _mesh == null:
		_mesh = _draw()
		print("[Media] built the 3-inch disc's case")
	var out := MeshInstance3D.new()
	out.name = "CompactFloppyShell"
	out.mesh = _mesh
	return out


static func _draw() -> ArrayMesh:
	var b := UnitBody.new()
	var case := [UnitBody.SOLID, CASE]
	var gloss := [UnitBody.GLOSS, DARK]
	var white := [UnitBody.SOLID, WHITE]
	b.extrude(case, _outline(0.0), -HALF.z + 0.25, HALF.z - 0.25)
	for side: float in [-1.0, 1.0]:
		var z := side * HALF.z
		b.extrude(case, _outline(0.25), minf(z, z - side * 0.25), maxf(z, z - side * 0.25))
		var out := Vector3(0.0, 0.0, side)
		# Side B is side A turned over about Y, so its left is -X's right.
		_window(b, gloss, 0.0, 45.9, 21.55, 6.0, z, out, 0.5)
		_window(b, white, 0.0, 45.5, 21.95, 5.6, z, out, 1.0)
		_round(b, gloss, Vector2(0.0, 7.0), 9.6, z, out, 0.5)
		_round(b, [UnitBody.SOLID, HUB], Vector2(0.0, 7.0), 9.2, z, out, 1.0)
		_round(b, [UnitBody.SOLID, HUB.darkened(0.12)], Vector2(0.0, 7.0), 7.9, z, out, 1.5)
		_round(b, [UnitBody.SOLID, HUB], Vector2(0.0, 7.0), 6.95, z, out, 2.0)
		_round(b, gloss, Vector2(0.0, 7.0), 3.6, z, out, 2.5)
		_round(b, gloss, Vector2(0.0, -7.35), 4.05, z, out, 0.5)
		_round(b, [UnitBody.SOLID, Color8(112, 111, 115)], Vector2(0.0, -7.35), 2.05, z, out, 1.0)
		_round(b, gloss, Vector2(-25.05, 42.2), 2.5, z, out, 1.0)
		_round(b, gloss, Vector2(25.1, 42.2), 1.98, z, out, 1.0)
		# This side's write-protect piece, and the other's hole beside the far corner.
		var x0 := PROTECT.x if side > 0.0 else -PROTECT.y
		b.box(white, Vector3(x0, HALF.y - 6.7, minf(z - side * 1.6, z + side * PROUD)),
			Vector3(x0 + PROTECT.y - PROTECT.x, HALF.y + 0.06, maxf(z - side * 1.6, z + side * PROUD)))
		_round(b, white, Vector2(33.0 * side, 47.05), 1.55, z, out, 1.0)
		_arrow(b, gloss, -33.05 * side, z, out)
		# The groove down each long edge.
		for x: float in [-HALF.x, HALF.x]:
			var e := x + signf(x) * PROUD
			b.quad(gloss, Vector3(e, -41.0, -1.35), Vector3(e, 46.0, -1.35), Vector3(e, 46.0, 1.35), Vector3(e, -41.0, 1.35),
				Vector3(signf(x), 0.0, 0.0))
	# Side B's label and the fold that joins the two round the rear edge.
	var paper := [UnitBody.SOLID, PAPER]
	b.face(paper, -35.75, 35.75, -49.9, -16.8, -HALF.z - PROUD, Vector3.FORWARD)
	b.top(paper, -35.75, 35.75, -HALF.z + 0.1, HALF.z - 0.1, -HALF.y - PROUD, Vector3.DOWN)
	return b._flush()


## The case's outline pushed in by `inset`: rounded corners, 2.9 in front and 3.3 behind, and the
## notch of the leading edge.
static func _outline(inset: float) -> PackedVector2Array:
	var pts := UnitBody.rrect(-HALF.x + inset, HALF.x - inset, -HALF.y + inset, HALF.y - inset,
		[3.3, 3.3, 2.9, 2.9], 5)
	return UnitBody.notched(pts, NOTCH.x, NOTCH.y, HALF.y - 3.05, HALF.y + 1.0)


## A round plate `step` hairs proud of the face at depth `z`.
static func _round(b: UnitBody, paint: Array, at: Vector2, r: float, z: float, out: Vector3, step: float) -> void:
	var p := Vector3(at.x, at.y, z + out.z * step * PROUD)
	var segs := 32 if r > 3.0 else 14
	for i in segs:
		var a := TAU * float(i) / segs
		var c := TAU * float(i + 1) / segs
		b.tri(paint, p, p + Vector3(cos(a), sin(a), 0.0) * r, p + Vector3(cos(c), sin(c), 0.0) * r, out, out, out, out)


## A slot with round ends, `hw` half wide, from `top` down to `foot`.
static func _window(b: UnitBody, paint: Array, x: float, top: float, foot: float, hw: float, z: float, out: Vector3,
		step: float) -> void:
	b.face(paint, x - hw, x + hw, foot + hw, top - hw, z + out.z * step * PROUD, out)
	_round(b, paint, Vector2(x, foot + hw), hw, z, out, step)
	_round(b, paint, Vector2(x, top - hw), hw, z, out, step)


## The sunk arrow under a write-protect slot, pointing at it.
static func _arrow(b: UnitBody, paint: Array, x: float, z: float, out: Vector3) -> void:
	var at := z + out.z * PROUD
	b.tri(paint, Vector3(x, 42.35, at), Vector3(x - 3.3, 40.05, at), Vector3(x + 3.3, 40.05, at), out, out, out, out)
	b.face(paint, x - 2.1, x + 2.1, 37.05, 40.05, at, out)
