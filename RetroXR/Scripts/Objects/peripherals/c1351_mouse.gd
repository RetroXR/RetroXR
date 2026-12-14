## C1351Mouse -- Commodore's 1351 mouse, for the Commodore 64 and 128's CONTROL PORTs.
##
## Everything that makes a mouse a mouse (the sticky surface, the deltas, the cord, the port
## handshake, the settings panel) is RetroMouse's. What the 1351 does differently:
##
##   * it has TWO buttons: left is the joystick's fire line, right the POT line; no middle;
##   * it plugs into the Atari DE-9 port (systemid "c64": Connectors.CONTROLLER_PORTS makes
##     that "de9_controller", the port the 64 and the 128 both have), so it is offered on
##     both cards and fits both;
##   * VICE reads a 1351 only when the core is told one is on a port, and reads it on the
##     core's FIRST libretro port whichever CONTROL PORT it is in: the machine pins
##     `vice_joyport_type` "3" (Mouse (1351)) and `vice_joyport` to the port it is plugged
##     into (ForcedCoreOptions.vice_mouse, from RetroSystem.c1351_port), and this mouse
##     reports on libretro port 0 (_report_port).
##
## Its shell is primitive boxes at the real mouse's sizes (RetroXR-models
## commodore/c128/mouse-1351: 66.7 x 25.4 x 125.9 mm, the cord leaving the -Z end): a mod
## dresses it through ModApi.dress(&"C1351Mouse", ...), replacing MouseVisual/Model, moving
## MouseVisual/CableAttachPoint to its CordExit and setting `plug_mesh_path`, exactly as
## xenu.snesmouse dresses the SNES mouse. Its buttons are found by name (LeftButton,
## RightButton) anywhere under MouseVisual.
##
## Its plug, with no mod's model (plug_mesh_path ""), is built here (plug_shape): the
## molded female DE-9 at RetroXR-models commodore/c128/mouse-1351-plug's sizes, the
## plastic D wide side up going into the CONTROL PORT along +Z, its front block and
## collar, the gray hood and the ringed strain relief. What it fits is the DE-9 CONTROL
## PORT and nothing else (systemid "c64" -> Connectors "de9_controller", the plug's
## connector; SystemPorts.accepts_plug refuses it in any other console's port).
class_name C1351Mouse
extends RetroMouse

## The libretro port VICE reads a mouse on: the one its `vice_joyport` CONTROL PORT is
## driven by (libretro-mapper.c: libretro port 0 drives the selected port).
const VICE_MOUSE_PORT := 0


## The plug's colors: the light gray of the D and its front block (the mouse's), the gray
## hood and relief, the holes' dark.
const PLUG_LIGHT := Color8(196, 196, 190)
const PLUG_HOOD := Color8(150, 150, 145)
const PLUG_HOLE := Color(0.03, 0.03, 0.035)


## The built plug on the cord when no model names one (a mod's plug_mesh_path wins).
func _dress_plug(plug: ControllerPlug) -> void:
	if not plug_mesh_path.is_empty():
		super(plug)
		return
	var shape := plug_shape()
	plug.set_plug_shape(shape["mesh"], shape["exit"])


## The 1351's DE-9 plug (mouse-1351-plug MEASUREMENTS.md, mm there) in ControllerPlug's
## frame: the origin on the lip's face, which lands on the port's rim; the D 6 out along
## +Z, wide side (+Y) up; the cord leaving the relief's end along -Z. {mesh, exit}.
static func plug_shape() -> Dictionary:
	var mm := 0.001
	var light := SurfaceTool.new()
	light.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hood := SurfaceTool.new()
	hood.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hole := SurfaceTool.new()
	hole.begin(Mesh.PRIMITIVE_TRIANGLES)
	# The D: 16.33 across its wide (top) side, 7.90 high, its sides 10 degrees off upright.
	var top_w := 16.33 * mm
	var dh := 7.9 * mm
	var bottom_w := top_w - 2.0 * dh * tan(deg_to_rad(10.0))
	var d := PackedVector2Array([Vector2(-top_w * 0.5, dh * 0.5), Vector2(top_w * 0.5, dh * 0.5),
		Vector2(bottom_w * 0.5, -dh * 0.5), Vector2(-bottom_w * 0.5, -dh * 0.5)])
	var nose := SurfaceTool.new()
	nose.begin(Mesh.PRIMITIVE_TRIANGLES)
	_prism(nose, d, 0.0, 6.0 * mm)
	light.append_from(nose.commit(), 0, Transform3D.IDENTITY)
	# Nine holes on its face: five over four, 2.77 apart, 2.84 between the rows.
	for i in 9:
		var row := 0 if i < 5 else 1
		var col := float(i) - 2.0 if row == 0 else float(i - 5) - 1.5
		var at := Vector3(col * 2.77 * mm, (1.42 if row == 0 else -1.42) * mm, 6.0 * mm + 0.0001)
		_disc(hole, at, 0.62 * mm)
	# The collar round the D's root (18.0 x 9.6) and the light front block (the hood's
	# width, 0.6 behind the lip) out to the hood's front edge 2.4 behind.
	_box(light, Vector3(18.0 * mm, 9.6 * mm, 0.6 * mm), Vector3(0, 0, -0.3 * mm))
	_box(light, Vector3(23.6 * mm, 11.4 * mm, 1.8 * mm), Vector3(0.5 * mm, 0, -1.5 * mm))
	# The hood: 24 x 13, its middle 0.5 toward +X, back to 23.8 behind the lip.
	_box(hood, Vector3(24.0 * mm, 13.0 * mm, 21.4 * mm), Vector3(0.5 * mm, 0, -(2.4 + 10.7) * mm))
	# The grip's seven flutes on top, dark lines across.
	for i in 7:
		_box(hole, Vector3(14.0 * mm, 0.2 * mm, 0.9 * mm), Vector3(0.5 * mm, 6.55 * mm, -(6.6 + 2.03 * i) * mm))
	# The strain relief: a boss 9 across and 3 long, then easing to 7.2 over 7.5, ringed.
	_tube(hood, Vector3(0, 0, -23.8 * mm), 4.5 * mm, 4.5 * mm, 3.0 * mm)
	_tube(hood, Vector3(0, 0, -26.8 * mm), 4.3 * mm, 3.6 * mm, 7.5 * mm)
	for i in 4:
		_tube(hood, Vector3(0, 0, -(27.6 + 1.7 * i) * mm), 4.5 * mm - 0.25 * mm * i, 4.5 * mm - 0.25 * mm * i, 0.6 * mm)
	var mesh := ArrayMesh.new()
	for pair: Array in [[light, PLUG_LIGHT], [hood, PLUG_HOOD], [hole, PLUG_HOLE]]:
		var st := pair[0] as SurfaceTool
		st.commit(mesh)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = pair[1]
		mat.roughness = 0.6
		mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
	return {"mesh": mesh, "exit": Transform3D(Basis.IDENTITY, Vector3(0, 0, -33.65 * mm))}


## A face of `st`'s facing `n`, a then b then c (Godot's front faces wind clockwise).
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	if (b - a).cross(c - a).dot(n) > 0.0:
		var t := b
		b = c
		c = t
	for v: Vector3 in [a, b, c]:
		st.set_normal(n)
		st.add_vertex(v)


## A convex outline in (x, y) drawn out along Z from z0 to z1.
static func _prism(st: SurfaceTool, outline: PackedVector2Array, z0: float, z1: float) -> void:
	var count := outline.size()
	for i in count:
		var a := outline[i]
		var b := outline[(i + 1) % count]
		var e := b - a
		var n := Vector3(e.y, -e.x, 0.0).normalized()
		var mid := (a + b) * 0.5
		if n.dot(Vector3(mid.x, mid.y, 0.0)) < 0.0:
			n = -n
		_tri(st, Vector3(a.x, a.y, z0), Vector3(b.x, b.y, z0), Vector3(b.x, b.y, z1), n)
		_tri(st, Vector3(a.x, a.y, z0), Vector3(b.x, b.y, z1), Vector3(a.x, a.y, z1), n)
	for i in range(1, count - 1):
		_tri(st, Vector3(outline[0].x, outline[0].y, z1), Vector3(outline[i].x, outline[i].y, z1),
			Vector3(outline[i + 1].x, outline[i + 1].y, z1), Vector3.BACK)
		_tri(st, Vector3(outline[0].x, outline[0].y, z0), Vector3(outline[i].x, outline[i].y, z0),
			Vector3(outline[i + 1].x, outline[i + 1].y, z0), Vector3.FORWARD)


static func _box(st: SurfaceTool, size: Vector3, at: Vector3) -> void:
	var m := BoxMesh.new()
	m.size = size
	st.append_from(m, 0, Transform3D(Basis.IDENTITY, at))


## A round post from `start` back along -Z, radius r0 at its start and r1 at its end.
static func _tube(st: SurfaceTool, start: Vector3, r0: float, r1: float, length: float) -> void:
	var m := CylinderMesh.new()
	# Standing along +Y with its top at +Y; R_x(-90) lays the top along -Z.
	m.top_radius = r1
	m.bottom_radius = r0
	m.height = length
	m.radial_segments = 16
	m.rings = 1
	st.append_from(m, 0, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), start + Vector3(0, 0, -length * 0.5)))


## A flat disc facing +Z at `at`.
static func _disc(st: SurfaceTool, at: Vector3, r: float) -> void:
	var m := CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r
	m.height = 0.0002
	m.radial_segments = 10
	m.rings = 1
	st.append_from(m, 0, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), at))


## The control port it is plugged into on its computer (0 = CONTROL PORT 1), or -1.
func control_port() -> int:
	return get_port_index()


## Plugged in or pulled, the machine re-pins VICE's joyport options (deferred: the port's
## record of what is in it is written around this call).
func on_plugged_in(system: RetroSystem, port_index: int) -> void:
	super(system, port_index)
	_tell_host(system)


func on_unplugged() -> void:
	var was := _connected_system
	super()
	_tell_host(was)


func _tell_host(system: Node) -> void:
	if is_instance_valid(system) and system.has_method("refresh_vice_mouse_option"):
		system.call_deferred("refresh_vice_mouse_option")


## Two buttons: nothing to press for a middle one.
func _poll_buttons() -> int:
	return super._poll_buttons() & ~MOUSE_BTN_MIDDLE


## The deltas and buttons go to libretro port 0 whichever CONTROL PORT it is in (the core
## drives the selected port from there). RetroMouse's own report is replaced: the same
## arithmetic, the one port changed.
func _process(_delta: float) -> void:
	var buttons := _poll_buttons()
	_click_haptics(buttons)
	_animate_buttons(buttons)
	if _connected_system == null or _port_index < 0:
		return
	var move := _accum * sensitivity + _carry
	_accum = Vector2.ZERO
	var dx := int(move.x)
	var dy := int(move.y)
	_carry = move - Vector2(dx, dy)
	var port := _report_port()
	if NetworkManager.netplay_route(_connected_system, port,
			{"btn": buttons, "alx": dx, "aly": dy, "arx": 0, "ary": 0, "drain": true}):
		_last_buttons = buttons
		return
	if dx != 0 or dy != 0 or buttons != _last_buttons:
		_connected_system.get_libretro_node().SetMouseState(port, dx, dy, buttons)
		_last_buttons = buttons


## The libretro port this mouse's moves are reported on.
func _report_port() -> int:
	return VICE_MOUSE_PORT
