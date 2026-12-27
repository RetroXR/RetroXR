## Pc98Mouse -- the PC-9801's bus mouse (the PC-9871 kit's, which is Microsoft's first mouse with a NEC
## label), for the MOUSE port on the PC-9801RX2's front.
##
## MsxMouse's arrangement (two buttons, a DE-9, its port and nothing else -- systemid "pc98" ->
## Connectors "pc98_controller"). np2kai reads a mouse on the first libretro port with its
## `np2kai_inputmouse` option on, which the machine pins (ForcedCoreOptions.np2kai_machine). There is no
## middle button to send, which matters: np2kai opens its own menu on one.
##
## Its shell is built here at RetroXR-models nec/pc98/mouse's sizes: a cream wedge 57.6 x 31.8 x 92.8 mm,
## highest two thirds of the way to the cord, where it breaks and falls steeply; the two dark green keys
## stand on the fall. A mod dresses it through ModApi.dress(&"Pc98Mouse", ...), replacing
## MouseVisual/Model (keys by name: LeftButton, RightButton).
class_name Pc98Mouse
extends C1351Mouse

const CASE := Color8(213, 203, 175)
const KEYS := Color8(12, 66, 60)
const CORD := Color8(22, 22, 24)

const MM := 0.001
## The shell over its length: [z, half width at the table, height], from the palm's end to the cord's.
const SECTIONS := [[46.6, 17.0, 25.9], [44.0, 23.0, 26.2], [38.0, 27.0, 26.7], [20.0, 28.6, 28.2], [0.0, 28.4, 29.9],
	[-22.9, 26.8, 31.8], [-43.0, 24.0, 9.8], [-46.0, 23.4, 2.0]]
## How far the sides lean in over the height, and the edge along the top.
const LEAN := 0.1
const EDGE := 1.2
## The keys: their middle on the fall, their size, and how the fall leans (radians).
const KEY_AT := Vector3(9.15, 21.0, -34.6)
const KEY_SIZE := Vector3(8.3, 5.4, 13.6)
const KEY_FALL := 0.83


func _ready() -> void:
	_build_shell()
	super._ready()


## A mod's plug (plug_mesh_path) wins; else the built one.
func _dress_plug(plug: ControllerPlug) -> void:
	if not plug_mesh_path.is_empty():
		super(plug)
		return
	var shape := ConnectorShapes.pc98_mouse_plug()
	plug.set_plug_shape(shape["mesh"], shape["exit"])
	_cable_rope.rope_color = CORD


## No VICE options to re-pin: np2kai's are the machine's from the start.
func _tell_host(_system: Node) -> void:
	pass


func _build_shell() -> void:
	var model := get_node_or_null("MouseVisual/Model") as Node3D
	var body := get_node_or_null("MouseVisual/Model/Body") as MeshInstance3D
	if model == null or body == null or not (body.mesh is BoxMesh):
		return          # a mod's shell is in place, or the scene is not the stand-in's
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mid := Vector3(0.0, 9.0, 0.0) * MM
	var ring := func(row: Array) -> Array[Vector3]:
		var z := float(row[0])
		var y := float(row[2])
		var x := float(row[1]) - LEAN * y
		var out: Array[Vector3] = []
		for p: Vector2 in [Vector2(float(row[1]), 0.6), Vector2(x, y - EDGE), Vector2(x - EDGE, y), Vector2(0.0, y + 0.6),
				Vector2(EDGE - x, y), Vector2(-x, y - EDGE), Vector2(-float(row[1]), 0.6)]:
			out.append(Vector3(p.x, p.y, z) * MM)
		return out
	for i in SECTIONS.size() - 1:
		var a: Array[Vector3] = ring.call(SECTIONS[i])
		var b: Array[Vector3] = ring.call(SECTIONS[i + 1])
		for j in a.size():
			var k := (j + 1) % a.size()
			AmigaMouse._face(st, [a[j], b[j], b[k], a[k]], mid)
	for row: Array in [SECTIONS[0], SECTIONS[SECTIONS.size() - 1]]:
		var end: Array[Vector3] = ring.call(row)
		for j in range(1, end.size() - 1):
			AmigaMouse._face(st, [end[0], end[j], end[j + 1], end[j + 1]], mid)
	body.mesh = st.commit()
	body.position = Vector3.ZERO
	body.set_surface_override_material(0, AtariStMouse._paint(CASE, 0.5))
	for pair: Array in [["LeftButton", -1.0], ["RightButton", 1.0]]:
		var key := model.get_node_or_null(str(pair[0])) as MeshInstance3D
		if key == null:
			continue
		var box := BoxMesh.new()
		box.size = KEY_SIZE * MM
		key.mesh = box
		key.set_surface_override_material(0, AtariStMouse._paint(KEYS, 0.35))
		key.transform = Transform3D(Basis(Vector3.RIGHT, -KEY_FALL), Vector3(float(pair[1]) * KEY_AT.x, KEY_AT.y, KEY_AT.z) * MM)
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
	ball.position = Vector3(0.0, 11.0, 6.0) * MM
	print("[Pc98Mouse] %s: the PC-9871's shell built" % name)
