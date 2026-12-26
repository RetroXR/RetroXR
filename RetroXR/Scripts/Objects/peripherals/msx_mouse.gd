## MsxMouse -- Sony's MOS-1 mouse, for the MSX's two controller ports.
##
## The STM1's arrangement (AtariStMouse: two buttons, the molded DE-9, the DE-9 port and nothing
## else -- systemid "msx" -> Connectors "de9_controller"). It reports on the port it is in.
##
## blueMSX as it ships reads no mouse (MsxCoreLimits.reads_mouse): the parts move and nothing
## reaches the game. The machine says so on a card when one is plugged in or the core comes up
## (RetroSystem.warn_msx_mouse). A core build that lists a mouse gets it with nothing changed here:
## SystemPorts announces the listed device, and the moves are sent already.
##
## Its shell is built here at RetroXR-models sony/msx/mouse's sizes: 64 x 34.8 x 107.2 mm, a dome
## falling to the two buttons at the cord's end. A mod dresses it through ModApi.dress(&"MsxMouse",
## ...) as the 1351 is dressed, replacing MouseVisual/Model (keys by name: LeftButton, RightButton).
class_name MsxMouse
extends C1351Mouse

const CASE := Color8(30, 31, 34)
const KEYS := Color8(38, 39, 43)
const CORD := Color8(26, 26, 28)
const PLATE := Color8(16, 16, 17)

const MM := 0.001
## The shell over its length: [z, half width, height], from the palm's end to the cord's.
const SECTIONS := [[49.2, 17.0, 14.0], [46.0, 24.0, 21.0], [36.0, 30.5, 29.5], [20.0, 32.0, 34.0], [4.0, 32.0, 34.8],
	[-12.0, 31.0, 32.0], [-28.0, 28.5, 26.5], [-40.0, 25.0, 22.4], [-47.0, 22.0, 18.5], [-49.0, 20.5, 10.0]]
## The top's outline across, [part of the half width, part of the height].
const ACROSS := [[1.0, 0.0], [1.0, 0.34], [0.92, 0.68], [0.68, 0.9], [0.34, 0.985], [0.0, 1.0]]
## The buttons: their middle, and how they fall toward the cord and to their own side. Most of a
## button's height is in the shell.
const KEY_AT := Vector3(9.3, 22.6, -36.0)
const KEY_SIZE := Vector3(17.6, 5.0, 23.0)
const KEY_FALL := 0.4
const KEY_ROLL := 0.13


func _ready() -> void:
	_build_shell()
	super._ready()


## A mod's plug (plug_mesh_path) wins; else the built one.
func _dress_plug(plug: ControllerPlug) -> void:
	if not plug_mesh_path.is_empty():
		super(plug)
		return
	var shape := ConnectorShapes.sony_msx_plug("mouse")
	plug.set_plug_shape(shape["mesh"], shape["exit"])
	_cable_rope.rope_color = CORD


## The port it is in: the MSX reads a mouse in either.
func _report_port() -> int:
	return _port_index


## No VICE options to re-pin: the machine is asked whether its core reads a mouse at all.
func _tell_host(system: Node) -> void:
	if is_instance_valid(system) and system.has_method("warn_msx_mouse"):
		system.call_deferred("warn_msx_mouse")


func _build_shell() -> void:
	var model := get_node_or_null("MouseVisual/Model") as Node3D
	var body := get_node_or_null("MouseVisual/Model/Body") as MeshInstance3D
	if model == null or body == null or not (body.mesh is BoxMesh):
		return          # a mod's shell is in place, or the scene is not the stand-in's
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mid := Vector3(0.0, 12.0, 0.0) * MM
	var ring := func(row: Array) -> Array[Vector3]:
		var out: Array[Vector3] = []
		for side: float in [1.0, -1.0]:
			for i in ACROSS.size():
				var a: Array = ACROSS[i if side > 0.0 else ACROSS.size() - 1 - i]
				if side < 0.0 and i == 0:
					continue
				out.append(Vector3(side * float(row[1]) * float(a[0]), maxf(0.8, float(row[2]) * float(a[1])), row[0]) * MM)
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
	body.set_surface_override_material(0, AtariStMouse._paint(CASE, 0.4))
	for pair: Array in [["LeftButton", -1.0], ["RightButton", 1.0]]:
		var key := model.get_node_or_null(str(pair[0])) as MeshInstance3D
		if key == null:
			continue
		var box := BoxMesh.new()
		box.size = KEY_SIZE * MM
		key.mesh = box
		key.set_surface_override_material(0, AtariStMouse._paint(KEYS, 0.45))
		var lie := Basis(Vector3.BACK, -float(pair[1]) * KEY_ROLL) * Basis(Vector3.RIGHT, -KEY_FALL)
		key.transform = Transform3D(lie, Vector3(float(pair[1]) * KEY_AT.x, KEY_AT.y, KEY_AT.z) * MM)
	_part(model, "NamePlate", Vector3(28.0, 5.5, 1.0), Vector3(0.0, 10.4, 49.2), PLATE)
	var ball := MeshInstance3D.new()
	ball.name = "Ball"
	var sphere := SphereMesh.new()
	sphere.radius = 7.0 * MM
	sphere.height = 14.0 * MM
	sphere.radial_segments = 12
	sphere.rings = 6
	ball.mesh = sphere
	ball.set_surface_override_material(0, AtariStMouse._paint(Color8(70, 70, 72), 0.8))
	model.add_child(ball)
	ball.position = Vector3(0.0, 6.9, 7.75) * MM
	_part(model, "StrainRelief", Vector3(8.0, 5.6, 9.0), Vector3(0.0, 6.1, -53.0), CORD)
	print("[MsxMouse] %s: the MOS-1's shell built" % name)


static func _part(model: Node3D, part: String, size: Vector3, at: Vector3, color: Color) -> void:
	var mi := MeshInstance3D.new()
	mi.name = part
	var box := BoxMesh.new()
	box.size = size * MM
	mi.mesh = box
	mi.set_surface_override_material(0, AtariStMouse._paint(color, 0.5))
	model.add_child(mi)
	mi.position = at * MM
