## X68000Mouse -- the Sharp X68000's own mouse, for the MOUSE socket at the computer's foot
## (a 5-pin mini-DIN: Connectors.ACCESSORY_PORTS). The two on the real keyboard are not built.
##
## A 1351's two buttons, and its deltas on libretro port 0 whatever that port is said to hold: px68k
## reads the mouse there beside JOYSTICK 1, so the core is told of no device (the port is "silent").
## The real one turns over into a trackball; here it is a mouse.
##
## Its shell is built here at RetroXR-models sharp/x68000/mouse's sizes: 73 x 32 x 106 mm, a flat
## straight-sided body round at the palm, a dome over it, two keys at the cord's end. A mod dresses it
## through ModApi.dress(&"X68000Mouse", ...) as the 1351 is dressed, replacing MouseVisual/Model (keys
## by name: LeftButton, RightButton).
class_name X68000Mouse
extends C1351Mouse

const CASE := Color8(124, 127, 125)
const KEYS := Color8(133, 130, 128)
const SEAM := Color8(40, 41, 41)
const CORD := Color8(96, 97, 96)

## What its plug is (Connectors.of): not the JOYSTICK ports' DE-9, which its systemid would say.
var connector := "x68000_mouse_plug"

const MM := 0.001
## The body: its half width (the round tail's radius), its deck, its front and the tail's middle.
const HALF := 36.5
const DECK := 16.3
const FRONT := -69.3
## The dome over the palm: its radius and its top.
const DOME_R := 36.0
const DOME_TOP := 32.0
const KEY_AT := Vector3(17.2, 15.3, -53.6)
const KEY_SIZE := Vector3(33.0, 4.2, 29.0)


func _ready() -> void:
	_build_shell()
	super._ready()


## A mod's plug (plug_mesh_path) wins; else the built one.
func _dress_plug(plug: ControllerPlug) -> void:
	_cable_rope.rope_color = CORD
	if not plug_mesh_path.is_empty():
		super(plug)
		return
	var shape := ConnectorShapes.plug_mesh("x68000_mouse_plug")
	plug.set_plug_shape(shape["mesh"], shape["exit"])


## No VICE options to re-pin.
func _tell_host(_system: Node) -> void:
	pass


func _build_shell() -> void:
	var model := get_node_or_null("MouseVisual/Model") as Node3D
	var body := get_node_or_null("MouseVisual/Model/Body") as MeshInstance3D
	if model == null or body == null or not (body.mesh is BoxMesh):
		return          # a mod's shell is in place, or the scene is not the stand-in's
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mid := Vector3(0.0, 9.0, -10.0) * MM
	# The outline seen from above, at a height and drawn in by `ease`.
	var ring := func(y: float, ease_in: float) -> Array[Vector3]:
		var out: Array[Vector3] = []
		var r := HALF - ease_in
		for i in 25:
			var a := PI * float(i) / 24.0
			out.append(Vector3(r * cos(a), y, r * sin(a)) * MM)
		for x: float in [-1.0, 1.0]:
			out.append(Vector3(x * r, y, FRONT + ease_in) * MM)
		return out
	var rings: Array = [ring.call(0.8, 1.2), ring.call(2.0, 0.0), ring.call(DECK - 1.4, 0.0), ring.call(DECK, 1.4)]
	for i in rings.size() - 1:
		_skin(st, rings[i], rings[i + 1], mid)
	_lid(st, rings[0], mid)
	_lid(st, rings[-1], mid)
	# The dome, an eighth of a turn at a time.
	var dome: Array = []
	for i in 7:
		var t := PI * 0.5 * float(i) / 6.0
		var round_ := func() -> Array[Vector3]:
			var out: Array[Vector3] = []
			for j in 40:
				var a := TAU * float(j) / 40.0
				var r := maxf(DOME_R * pow(cos(t), 0.55), 0.05)
				out.append(Vector3(r * cos(a), DECK - 0.4 + (DOME_TOP - DECK + 0.4) * sin(t), r * sin(a)) * MM)
			return out
		dome.append(round_.call())
	for i in dome.size() - 1:
		_skin(st, dome[i], dome[i + 1], Vector3(0.0, DECK - 6.0, 0.0) * MM)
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
		key.set_surface_override_material(0, AtariStMouse._paint(KEYS, 0.5))
		key.transform = Transform3D(Basis(), Vector3(float(pair[1]) * KEY_AT.x, KEY_AT.y, KEY_AT.z) * MM)
	# The joints: between the keys, behind them, round the dome's foot.
	_part(model, "KeySeam", Vector3(1.0, 0.4, 29.6), Vector3(0.0, DECK + 0.1, KEY_AT.z), SEAM)
	_part(model, "KeyJoint", Vector3(HALF * 2.0 - 3.0, 0.4, 0.7), Vector3(0.0, DECK + 0.1, KEY_AT.z + KEY_SIZE.z * 0.5 + 0.5), SEAM)
	var ball := MeshInstance3D.new()
	ball.name = "Ball"
	var sphere := SphereMesh.new()
	sphere.radius = 12.0 * MM
	sphere.height = 24.0 * MM
	sphere.radial_segments = 16
	sphere.rings = 8
	ball.mesh = sphere
	ball.set_surface_override_material(0, AtariStMouse._paint(Color8(70, 70, 72), 0.8))
	model.add_child(ball)
	ball.position = Vector3(0.0, 12.1, 0.0) * MM
	_part(model, "StrainRelief", Vector3(5.6, 4.6, 7.0), Vector3(0.0, 3.9, FRONT - 3.0), CORD)
	print("[X68000Mouse] %s: the shell built" % name)


static func _skin(st: SurfaceTool, a: Array[Vector3], b: Array[Vector3], mid: Vector3) -> void:
	for j in a.size():
		var k := (j + 1) % a.size()
		AmigaMouse._face(st, [a[j], b[j], b[k], a[k]], mid)


static func _lid(st: SurfaceTool, ring: Array[Vector3], mid: Vector3) -> void:
	for j in range(1, ring.size() - 1):
		AmigaMouse._face(st, [ring[0], ring[j], ring[j + 1], ring[j + 1]], mid)


static func _part(model: Node3D, part: String, size: Vector3, at: Vector3, color: Color) -> void:
	MsxMouse._part(model, part, size, at, color)
