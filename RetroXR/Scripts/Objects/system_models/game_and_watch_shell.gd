## GameAndWatchShell — the stand-in body of a Game & Watch, built from its GameAndWatchUnits row: boxes and rods at the
## sizes of RetroXR-models' measured shells, in each unit's own colors, with no print on them.
##
## The tree is a detailed shell's, node for node (docs/dev/game-and-watch.md), so RetroSystemModelGameAndWatch works
## either: a pivot for each thing that moves, its mesh under it at no offset. Everything of one node is one mesh with a
## surface for each color, made once for a unit and shared by every copy of it.
class_name GameAndWatchShell
extends RefCounted

const MM := 0.001
## A panel with nothing on it.
const LCD_OFF := {"wide-screen": Color(0.60, 0.65, 0.58), "multi-screen": Color(0.60, 0.65, 0.58),
	"panorama": Color(0.05, 0.05, 0.06), "table-top": Color(0.05, 0.05, 0.06)}
const ROD_SIDES := 20

static var _made: Dictionary = {}        # game name -> {node name: Mesh}


## The shell of `row`, its nodes in the shell's frame (+X the player's right, +Y the top edge, +Z out of the face).
static func build(row: Dictionary) -> Node3D:
	var key := str(row["game"])
	if not _made.has(key):
		_made[key] = _meshes(row)
	var meshes: Dictionary = _made[key]
	var root := Node3D.new()
	root.name = "Shell"
	var pivots := {"": root}
	for p: Array in row["pivots"]:           # a parent before what is on it
		var pivot := Node3D.new()
		pivot.name = p[0]
		pivot.position = _v(p[1])
		(pivots[p[2]] as Node3D).add_child(pivot)
		pivots[p[0]] = pivot
	for node_name: String in meshes:
		var mi := MeshInstance3D.new()
		mi.name = node_name
		mi.mesh = meshes[node_name]
		(pivots[_parent_of(node_name, row)] as Node3D).add_child(mi)
	return root


static func _parent_of(node_name: String, row: Dictionary) -> String:
	if (row["pictures"] as Dictionary).has(node_name):
		return row["pictures"][node_name][3]
	return str(row["on"].get(node_name, ""))


static func _meshes(row: Dictionary) -> Dictionary:
	var out := {}
	var colors: Dictionary = row["colors"]
	var paints := {}
	for c: String in colors:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color8(colors[c][0], colors[c][1], colors[c][2])
		m.roughness = 0.35 if c == "steel" else 0.55
		m.metallic = 0.7 if c == "steel" else 0.0
		paints[c] = m
	var shapes: Dictionary = row["shapes"]
	for node_name: String in shapes:
		var by_color := {}
		for shape: Array in shapes[node_name]:
			if not by_color.has(shape[1]):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				by_color[shape[1]] = st
			_add(by_color[shape[1]], shape)
		var mesh: ArrayMesh = null
		for c: String in by_color:
			mesh = (by_color[c] as SurfaceTool).commit(mesh)
			mesh.surface_set_material(mesh.get_surface_count() - 1, paints[c])
		out[node_name] = mesh
	var off := StandardMaterial3D.new()
	off.albedo_color = LCD_OFF[row["family"]]
	off.roughness = 0.2
	for screen: String in row["pictures"]:
		var at: Array = row["pictures"][screen]
		var panel := _picture(_v(at[0]), _v(at[1]), _v(at[2]))
		panel.surface_set_material(0, off)
		out[screen] = panel
	return out


## One shape into the surface of its color. ["box", color, middle, size, lean] and ["rod", color, middle, [radius, height], axis]
## are drawn as they say; ["cut", color, middle, size, [x, y, width, height, depth]] is a box with a pocket in its back.
## Lean is a turn about X, degrees.
static func _add(st: SurfaceTool, shape: Array) -> void:
	var middle := _v(shape[2])
	match str(shape[0]):
		"box":
			var box := BoxMesh.new()
			box.size = _v(shape[3])
			st.append_from(box, 0, Transform3D(Basis(Vector3.RIGHT, deg_to_rad(float(shape[4]))), middle))
		"rod":
			var rod := CylinderMesh.new()
			rod.top_radius = float(shape[3][0]) * MM
			rod.bottom_radius = rod.top_radius
			rod.height = float(shape[3][1]) * MM
			rod.radial_segments = ROD_SIDES
			rod.rings = 1
			var turn := Basis.IDENTITY                       # a rod stands along Y
			if str(shape[4]) == "x":
				turn = Basis(Vector3.BACK, PI * 0.5)
			elif str(shape[4]) == "z":
				turn = Basis(Vector3.RIGHT, PI * 0.5)
			st.append_from(rod, 0, Transform3D(turn, middle))
		"cut":
			# BatteryBay cuts the -Y face of a box; the back here is -Z.
			var size := _v(shape[3])
			var hole: Array = shape[4]
			var at := Vector2(float(hole[0]) * MM - middle.x, float(hole[1]) * MM - middle.y)
			var wide := Vector2(float(hole[2]), float(hole[3])) * MM
			var lay := Basis(Vector3.RIGHT, PI * 0.5)        # the box's -Y is the back, its +Z the shell's -Y
			var holes: Array[Rect2] = [Rect2(Vector2(at.x, -at.y - wide.y), wide)]
			var body := BatteryBay.pocketed_box(Vector3(size.x, size.z, size.y), holes, float(hole[4]) * MM, null)
			# Indexed, as the boxes and rods are: of a surface with both kinds only the indexed part is drawn.
			var indexed := SurfaceTool.new()
			indexed.create_from(body, 0)
			indexed.index()
			st.append_from(indexed.commit(), 0, Transform3D(lay, middle))


## A panel, `right` and `down` the picture's own width and height. Drawn from both sides: a lid's panel is looked at from
## its other side once the lid is up.
static func _picture(middle: Vector3, right: Vector3, down: Vector3) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var out := right.cross(-down).normalized()
	for side: float in [1.0, -1.0]:
		var corners := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]
		if side < 0.0:
			corners.reverse()
		for uv: Vector2 in corners:
			st.set_normal(out * side)
			st.set_uv(uv)
			st.add_vertex(middle + right * (uv.x - 0.5) + down * (uv.y - 0.5) + out * side * 0.00005)
	return st.commit()


static func _v(at: Array) -> Vector3:
	return Vector3(at[0], at[1], at[2]) * MM
