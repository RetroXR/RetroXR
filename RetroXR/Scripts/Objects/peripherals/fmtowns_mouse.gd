## FmTownsMouse -- Fujitsu's FMT-MO103, the FM TOWNS' two-button mouse, for either PAD & MOUSE port.
##
## Pc98Mouse's arrangement (two buttons, a DE-9, its ports and nothing else -- systemid "fmtowns" ->
## Connectors "fmtowns_controller"). The machine tells Geartowns which of its two ports has the mouse
## (RetroSystemModelFmTowns20F.mouse_device_port). One mouse at a time: the core reads one.
##
## Its shell is built here at RetroXR-models fujitsu/fmtowns/mouse's sizes: an egg 59.4 x 27.5 x 99 mm,
## highest under the palm, the two keys its nose. A mod dresses it through ModApi.dress(&"FmTownsMouse",
## ...), replacing MouseVisual/Model (keys by name: LeftButton, RightButton).
class_name FmTownsMouse
extends C1351Mouse

const CASE := Color8(109, 112, 105)
const KEYS := Color8(120, 122, 115)
const CORD := Color8(50, 51, 51)
const MM := 0.001
## The shell over its length: [z, half width, height], from the palm's end to the keys.
const BODY := [[49.6, 10.0, 6.0], [47.0, 17.0, 12.5], [41.0, 22.5, 18.5], [30.0, 26.5, 24.0], [14.0, 29.0, 27.2],
	[0.0, 29.7, 27.5], [-15.8, 29.2, 26.2]]
const NOSE := [[-16.4, 29.1, 26.0], [-30.0, 26.8, 23.2], [-40.0, 22.5, 18.4], [-46.0, 17.5, 12.6], [-49.5, 10.0, 6.0]]


func _ready() -> void:
	_build_shell()
	super._ready()


## A mod's plug (plug_mesh_path) wins; else the built one.
func _dress_plug(plug: ControllerPlug) -> void:
	_cable_rope.rope_color = CORD
	if not plug_mesh_path.is_empty():
		super(plug)
		return
	var shape := ConnectorShapes.fmtowns_pad_plug()
	plug.set_plug_shape(shape["mesh"], shape["exit"])


## No VICE options to re-pin: the machine tells the core itself.
func _tell_host(_system: Node) -> void:
	pass


## A slice of the egg at a row: from the table on one side over the top to the other, `x0` to `x1` of its
## half width.
static func _ring(row: Array, x0: float, x1: float) -> Array[Vector3]:
	var out: Array[Vector3] = [Vector3(x0 * float(row[1]), 0.8, float(row[0])) * MM]
	for i in 9:
		var x := lerpf(x0, x1, float(i) / 8.0)
		out.append(Vector3(x * float(row[1]), 0.8 + (float(row[2]) - 0.8) * pow(1.0 - pow(absf(x), 2.8), 0.42), float(row[0])) * MM)
	out.append(Vector3(x1 * float(row[1]), 0.8, float(row[0])) * MM)
	return out


static func _skin(rows: Array, x0: float, x1: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mid := Vector3((x0 + x1) * 14.0, 8.0, (float(rows[0][0]) + float(rows[-1][0])) * 0.5) * MM
	for i in rows.size() - 1:
		var a := _ring(rows[i], x0, x1)
		var b := _ring(rows[i + 1], x0, x1)
		for j in a.size():
			var k := (j + 1) % a.size()
			AmigaMouse._face(st, [a[j], b[j], b[k], a[k]], mid)
	for row: Array in [rows[0], rows[-1]]:
		var end := _ring(row, x0, x1)
		for j in range(1, end.size() - 1):
			AmigaMouse._face(st, [end[0], end[j], end[j + 1], end[j + 1]], mid)
	return st.commit()


func _build_shell() -> void:
	var model := get_node_or_null("MouseVisual/Model") as Node3D
	var body := get_node_or_null("MouseVisual/Model/Body") as MeshInstance3D
	if model == null or body == null or not (body.mesh is BoxMesh):
		return          # a mod's shell is in place, or the scene is not the stand-in's
	body.mesh = _skin(BODY, -1.0, 1.0)
	body.position = Vector3.ZERO
	body.set_surface_override_material(0, AtariStMouse._paint(CASE, 0.5))
	for pair: Array in [["LeftButton", -1.0, 0.105], ["RightButton", 0.135, 1.0]]:
		var key := model.get_node_or_null(str(pair[0])) as MeshInstance3D
		if key == null:
			continue
		key.mesh = _skin(NOSE, pair[1], pair[2])
		key.transform = Transform3D.IDENTITY
		key.set_surface_override_material(0, AtariStMouse._paint(KEYS, 0.45))
	var ball := MeshInstance3D.new()
	ball.name = "Ball"
	var sphere := SphereMesh.new()
	sphere.radius = 11.0 * MM
	sphere.height = 22.0 * MM
	sphere.radial_segments = 16
	sphere.rings = 8
	ball.mesh = sphere
	ball.set_surface_override_material(0, AtariStMouse._paint(Color8(58, 60, 62), 0.6))
	model.add_child(ball)
	ball.position = Vector3(0.0, 11.0, 4.0) * MM
	print("[FmTownsMouse] %s: the FMT-MO103's shell built" % name)
