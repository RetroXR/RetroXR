## The N-Gages' own headset, a primitive stand-in: two earbuds on short cords to an answer button, and one cord from
## that to a right-angle 2.5 mm plug (docs/dev/ngage.md). A WornHeadset, so it plays, wears and saves as the RETRO XR
## headphones do; its plug fits only a phone's headset socket.
##
## Nothing here hangs or swings: the buds and their short cords are drawn in one of two layouts, lying in a bundle or
## worn, one bud in each ear with the button hanging under the chin. The body's origin is the button's middle lying,
## and the middle of the head's ear axis worn. The button is not worked: no phone core reads one.
class_name Earphones
extends WornHeadset

## The ears' middle on the camera's frame, as Headphones': 9 cm behind the eyes, 2 cm under them.
const WORN_OFFSET := Transform3D(Basis(), Vector3(0.0, -0.02, 0.09))
## The button's half length, along its own Y.
const BUTTON_HALF := 0.0208
const CORD_R := 0.0008
const CORD_STEPS := 14
const CORD_SIDES := 5
## Where a bud's cord leaves it, in the bud's frame (its +Z the ear side, its stem down -Y).
const BUD_EXIT := Vector3(0.0, -0.0225, -0.0062)
## The two layouts, in the body's frame.
const _LYING := {
	"BudL": Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)), Vector3(-0.022, 0.0, -0.1)),
	"BudR": Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)), Vector3(0.022, 0.0, -0.115)),
	"Button": Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)), Vector3.ZERO),
}
const _WORN := {
	"BudL": Transform3D(Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0)), Vector3(-0.078, 0.0, 0.0)),
	"BudR": Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)), Vector3(0.078, 0.0, 0.0)),
	"Button": Transform3D(Basis(), Vector3(0.0, -0.27, -0.06)),
}

@onready var _model: Node3D = $Body/Model
@onready var _bud_cords: MeshInstance3D = $Body/Model/BudCords


func _init() -> void:
	log_tag = "Earphones"
	cord_colors = PackedColorArray([Color(0.06, 0.06, 0.065)])


func _ready() -> void:
	super._ready()
	_body.display_name = "N-Gage Headset"
	for plug: RcaPlug in _end_plugs(End.B):
		plug.set("display_name", "N-Gage Headset")
	_lay_out()
	print("[Earphones] %s: ready" % name)


func _layout() -> Dictionary:
	return _WORN if worn else _LYING


func _ear_points() -> PackedVector3Array:
	var at := _layout()
	return PackedVector3Array([(at["BudL"] as Transform3D).origin, (at["BudR"] as Transform3D).origin])


func _worn_offset() -> Transform3D:
	return WORN_OFFSET


func _on_worn_changed() -> void:
	_lay_out()


## Put every part where this layout has it: the drawn ones, their boxes on the body and its PointerArea, the short
## cords, and the hidden jack the long cord starts from.
func _lay_out() -> void:
	var at := _layout()
	for part: String in at:
		var pose: Transform3D = at[part]
		(_model.get_node(part) as Node3D).transform = pose
		for owner_path: String in [part + "Shape", "PointerArea/" + part + "Shape"]:
			var shape := _body.get_node_or_null(owner_path) as CollisionShape3D
			if shape == null:
				push_warning("[Earphones] %s: no %s" % [name, owner_path])
				continue
			# A bud's stem hangs below its middle.
			shape.transform = pose * Transform3D(Basis(), Vector3.ZERO if part == "Button" else Vector3(0, -0.0075, 0))
	var button: Transform3D = at["Button"]
	var top := button * Vector3(0, BUTTON_HALF, 0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for bud: String in ["BudL", "BudR"]:
		var pose: Transform3D = at[bud]
		var from := pose * BUD_EXIT
		_cord(st, from, from - pose.basis.y * 0.03, top + button.basis.y * 0.03, top)
	_bud_cords.mesh = st.commit()
	# A socket's +Z is its mouth, the way the cord leaves: out of the button's lower end.
	var down := -button.basis.y
	var side := button.basis.x
	_line_in.transform = Transform3D(Basis(side, down.cross(side), down), button * Vector3(0, -BUTTON_HALF, 0))


## A tube along the cubic a, b, c, d.
static func _cord(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var rings: Array[PackedVector3Array] = []
	var outs: Array[PackedVector3Array] = []
	for i in CORD_STEPS + 1:
		var t := float(i) / CORD_STEPS
		var at := a.bezier_interpolate(b, c, d, t)
		var along := a.bezier_derivative(b, c, d, t).normalized()
		var side := along.cross(Vector3.BACK if absf(along.z) < 0.7 else Vector3.RIGHT).normalized()
		var up := side.cross(along)
		var ring := PackedVector3Array()
		var out := PackedVector3Array()
		for k in CORD_SIDES:
			var n := side * cos(TAU * k / CORD_SIDES) + up * sin(TAU * k / CORD_SIDES)
			ring.append(at + n * CORD_R)
			out.append(n)
		rings.append(ring)
		outs.append(out)
	for i in CORD_STEPS:
		for k in CORD_SIDES:
			var j := (k + 1) % CORD_SIDES
			for v: Vector2i in [Vector2i(i, k), Vector2i(i + 1, j), Vector2i(i + 1, k),
					Vector2i(i, k), Vector2i(i, j), Vector2i(i + 1, j)]:
				st.set_normal(outs[v.x][v.y])
				st.add_vertex(rings[v.x][v.y])
