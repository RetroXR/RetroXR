## AnchoredBody -- a console's or a pad's stand-in, built the way UnitBody builds a unit.
##
## The nodes and empties carry the names of the matching RetroXR-models item's GLB, in its
## frame (millimeters, Y up from the table, +Z the front), so one script places the sockets
## and moves the parts of either (RetroSystemModelAnchored). Its root is "Primitive", never
## "Shell": that name says a mod's model is on.
class_name AnchoredBody
extends UnitBody

const STEEL := [METAL, Color8(176, 176, 170)]
const DARK := [SOLID, Color8(22, 22, 22)]
const HOLE := [CAVITY, Color8(5, 5, 5)]


## A new body of `kind`, its meshes built once by `builder` and shared.
static func raise(kind: String, builder: UnitBody) -> Node3D:
	if not _specs.has(kind):
		builder._build()
		_specs[kind] = {"offset": builder.offset_mm, "nodes": builder._nodes}
	var root := instantiate(kind)
	root.name = "Primitive"
	return root


## Where a ConnectorShapes socket draws: its mouth at `mouth` (mm), its face along `out`.
func socket_sink(mouth: Vector3, out: Vector3, insulator := Color8(22, 22, 22)) -> ConnectorShapes.Sink:
	var paint := {"metal": STEEL, "core": DARK, "cavity": HOLE, "insulator": [SOLID, insulator]}
	var tools := {}
	var colors := {}
	for role: String in paint:
		tools[role] = _st(paint[role])
		colors[role] = (paint[role] as Array)[1]
	var turn := Basis(Vector3.UP, PI) if out.z < -0.5 else Basis.IDENTITY
	return ConnectorShapes.Sink.new(tools, _xf * Transform3D(turn, (mouth - _at) * MM), colors)


## A phono jack on the back, its tip at `tip` and `proud` out of the panel.
func phono(tip: Vector3, proud: float, color: Color) -> void:
	ConnectorShapes.rca_jack(socket_sink(tip, Vector3.FORWARD, color), proud)


## A male DE-9 on the front, its wide side up, its shell's mouth at `mouth`.
func de9(mouth: Vector3, proud: float) -> void:
	ConnectorShapes.dsub_socket(socket_sink(mouth, Vector3.BACK), "E", true, -proud, false)


## A barrel jack on the back: a black block `size` with its bore, its mouth's middle at `mouth`.
func barrel_jack(mouth: Vector3, size: Vector3) -> void:
	box(DARK, mouth - Vector3(size.x * 0.5, size.y * 0.5, 0.0), mouth + Vector3(size.x * 0.5, size.y * 0.5, size.z))
	_disc(HOLE, mouth - Vector3(0.0, 0.0, 0.05), 3.0)
	tube(STEEL, mouth + Vector3(0.0, 0.0, 0.5), Vector3.FORWARD, 1.0, 0.7, 8)


## A flat disc facing -Z.
func _disc(paint: Array, at: Vector3, r: float, segs := 14) -> void:
	var n := Vector3.FORWARD
	for i in segs:
		var a := TAU * float(i) / segs
		var b := TAU * float(i + 1) / segs
		tri(paint, at, at + Vector3(cos(a), sin(a), 0.0) * r, at + Vector3(cos(b), sin(b), 0.0) * r, n, n, n, n)


## A round button under a pivot at `at` (its press point), standing from `y0` to `y1`.
func round_cap(part: String, at: Vector3, r: float, y0: float, y1: float, paint: Array) -> void:
	node(part + "Pivot", "", at)
	_at = at
	tube(paint, Vector3(at.x, y0, at.z), Vector3.UP, r, y1 - y0, 14)
	node(part, part + "Pivot", at, Quaternion.IDENTITY, true)
	_at = Vector3.ZERO


## A box cap under a pivot at `at`, turned `yaw` degrees about Y.
func box_cap(part: String, pivot: String, at: Vector3, lo: Vector3, hi: Vector3, paint: Array, yaw := 0.0) -> void:
	node(pivot, "", at)
	_at = at
	_xf = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), Vector3.ZERO)
	box(paint, lo, hi)
	_xf = Transform3D.IDENTITY
	node(part, pivot, at, Quaternion.IDENTITY, true)
	_at = Vector3.ZERO


## A cross under DPadPivot: two bars and their hub, standing from `y0` to `y1`.
func cross(at: Vector3, across: float, arm: float, y0: float, y1: float, paint: Array) -> void:
	node("DPadPivot", "", at)
	_at = at
	var h := across * 0.5
	var a := arm * 0.5
	box(paint, Vector3(at.x - h, y0, at.z - a), Vector3(at.x + h, y1, at.z + a))
	box(paint, Vector3(at.x - a, y0, at.z - h), Vector3(at.x + a, y1, at.z - a), ["+z"])
	box(paint, Vector3(at.x - a, y0, at.z + a), Vector3(at.x + a, y1, at.z + h), ["-z"])
	node("DPad", "DPadPivot", at, Quaternion.IDENTITY, true)
	_at = Vector3.ZERO
