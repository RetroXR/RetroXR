## AmigaMouse -- Commodore's Amiga "tank" mouse, in the Amiga's CONTROL PORTs.
##
## The 1351's arrangement (C1351Mouse: two buttons, the molded DE-9 female plug, the
## DE-9 port and nothing else -- systemid "amiga" -> Connectors "de9_controller"), for
## PUAE:
##
##   * PUAE reads a mouse on libretro port 0 as the Amiga's port 1 (the mouse port) and on
##     libretro port 1 as its port 2, the second only with `puae_physicalmouse` "double"
##     (libretro-uae mapper.c, read 2026-12-14). So this mouse reports on the port of the
##     CONTROL PORT it is in (_report_port), and the machine pins "double" while it is in
##     port 2 (ForcedCoreOptions.puae_machine, RetroSystem.refresh_amiga_mouse_option).
##   * A mouse is no port DEVICE on PUAE (its port's device is the joystick's): the Amiga
##     models say mouse_claims_port false, so plugging it in does not take a joystick's
##     port away.
##
## Two editions, the same shell (RetroXR-models commodore/amiga/mouse: 68.6 x 34.6 x
## 119.4 mm, the cord leaving the -Z end, two keys on top toward it): "a1000" (the A1000's,
## with a sliding ball plate, case 214/209/196) and "a500" (the A500's, a turning ring,
## 214/210/198). Its shell is primitives built here (_build_shell) at those sizes; a mod
## dresses it through ModApi.dress(&"AmigaMouse", ...) as the 1351 is dressed, replacing
## MouseVisual/Model (keys found by name: LeftButton, RightButton).
class_name AmigaMouse
extends C1351Mouse

## Which mouse: "a500" or "a1000". Saved.
@export var edition := "a500"

const EDITIONS := {
	"a500": {"case": Color8(214, 210, 198), "keys": Color8(188, 185, 174)},
	"a1000": {"case": Color8(214, 209, 196), "keys": Color8(188, 184, 172)},
}
const RELIEF := Color8(160, 155, 143)


func _ready() -> void:
	_build_shell()
	super._ready()


## The plug's model, its edition's (RetroXR-models commodore/amiga/mouse-plug's clean chain:
## the A500's straight ribbed hood, the A1000's right-angle block and neck), in ControllerPlug's
## frame as the built one is.
const PLUG_MODELS := {
	"a500": "res://imported-assets/connectors/amiga_mouse_plug/amiga_mouse_plug_a500.glb",
	"a1000": "res://imported-assets/connectors/amiga_mouse_plug/amiga_mouse_plug_a1000.glb",
}


## The plug: a model the mouse names (a mod's plug_mesh_path) wins; else the edition's
## shipped model; else, with neither, the built one (ConnectorShapes.amiga_mouse_plug).
func _dress_plug(plug: ControllerPlug) -> void:
	if not plug_mesh_path.is_empty():
		super(plug)
		return
	var model := str(PLUG_MODELS.get(edition, ""))
	if not model.is_empty() and ResourceLoader.exists(model):
		plug.set_plug_mesh(model)
		return
	print("[Mouse] %s: no %s plug model, the built DE-9 instead" % [name, edition])
	var shape := ConnectorShapes.amiga_mouse_plug(edition)
	plug.set_plug_shape(shape["mesh"], shape["exit"])


## The tank's shell from primitives (mouse/params.py's outline, read off the review renders):
## a low band 6 high all round its 68.6 x 119.4 plan, then the body rising to a flat top 32
## up over the keys' end, a long slope down to the far end and a steep one to the cord end;
## the two keys 22 x 18 on the flat, 25 apart; the strain relief at the cord end.
func _build_shell() -> void:
	var model := get_node_or_null("MouseVisual/Model") as Node3D
	var body := get_node_or_null("MouseVisual/Model/Body") as MeshInstance3D
	if model == null or body == null or not (body.mesh is BoxMesh):
		return          # a mod's shell is in place, or the scene is not the stand-in's
	var look: Dictionary = EDITIONS.get(edition, EDITIONS["a500"])
	var mm := 0.001
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# The band: the plan, 0.5 over the table (its pads) to 6.
	_hull(st, Rect2(-34.3 * mm, -65.4 * mm, 68.6 * mm, 119.4 * mm), 0.5 * mm,
		Rect2(-34.3 * mm, -65.4 * mm, 68.6 * mm, 119.4 * mm), 6.0 * mm)
	# The body: from just inside the band to the flat top.
	_hull(st, Rect2(-33.3 * mm, -64.0 * mm, 66.6 * mm, 117.0 * mm), 6.0 * mm,
		Rect2(-27.0 * mm, -58.0 * mm, 54.0 * mm, 44.0 * mm), 32.0 * mm)
	body.mesh = st.commit()
	body.position = Vector3.ZERO
	var mat := StandardMaterial3D.new()
	mat.albedo_color = look["case"]
	mat.roughness = 0.55
	body.set_surface_override_material(0, mat)
	var key_mat := StandardMaterial3D.new()
	key_mat.albedo_color = look["keys"]
	key_mat.roughness = 0.5
	for pair: Array in [["LeftButton", -12.5], ["RightButton", 12.5]]:
		var key := model.get_node_or_null(str(pair[0])) as MeshInstance3D
		if key == null:
			continue
		var box := BoxMesh.new()
		box.size = Vector3(22.0 * mm, 2.4 * mm, 18.0 * mm)
		key.mesh = box
		key.set_surface_override_material(0, key_mat)
		key.position = Vector3(float(pair[1]) * mm, 32.4 * mm, -33.35 * mm)
	# The strain relief out of the cord end's middle, 8 up.
	var relief := MeshInstance3D.new()
	relief.name = "StrainRelief"
	var tube := CylinderMesh.new()
	tube.top_radius = 2.6 * mm
	tube.bottom_radius = 3.6 * mm
	tube.height = 5.0 * mm
	tube.radial_segments = 12
	relief.mesh = tube
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = RELIEF
	relief.set_surface_override_material(0, rmat)
	model.add_child(relief)
	relief.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 8.0 * mm, -64.0 * mm))
	print("[AmigaMouse] %s: the %s tank mouse built" % [name, edition])


## A solid between a rectangle in the XZ plane at y0 and another at y1 (x, z, width, depth).
static func _hull(st: SurfaceTool, lo: Rect2, y0: float, hi: Rect2, y1: float) -> void:
	var b: Array[Vector3] = [Vector3(lo.position.x, y0, lo.position.y), Vector3(lo.end.x, y0, lo.position.y),
		Vector3(lo.end.x, y0, lo.end.y), Vector3(lo.position.x, y0, lo.end.y)]
	var t: Array[Vector3] = [Vector3(hi.position.x, y1, hi.position.y), Vector3(hi.end.x, y1, hi.position.y),
		Vector3(hi.end.x, y1, hi.end.y), Vector3(hi.position.x, y1, hi.end.y)]
	var mid := (b[0] + b[2] + t[0] + t[2]) * 0.25
	_face(st, [t[0], t[1], t[2], t[3]], mid)
	_face(st, [b[0], b[1], b[2], b[3]], mid)
	for i in 4:
		_face(st, [b[i], b[(i + 1) % 4], t[(i + 1) % 4], t[i]], mid)


## A flat four-sided face, facing away from `inside`.
static func _face(st: SurfaceTool, q: Array, inside: Vector3) -> void:
	var a: Vector3 = q[0]
	var n := ((q[1] as Vector3) - a).cross((q[2] as Vector3) - a)
	if n.length() < 1e-12:
		n = ((q[2] as Vector3) - a).cross((q[3] as Vector3) - a)
	n = n.normalized()
	if n.dot(a - inside) < 0.0:
		n = -n
	for tri: Array in [[q[0], q[1], q[2]], [q[0], q[2], q[3]]]:
		_tri(st, tri[0], tri[1], tri[2], n)


## The libretro port PUAE reads this mouse on: its CONTROL PORT's (0 or 1).
func _report_port() -> int:
	return clampi(control_port(), 0, 1)


## Plugged in or pulled, the machine re-pins PUAE's second-port mouse option.
func _tell_host(system: Node) -> void:
	if is_instance_valid(system) and system.has_method("refresh_amiga_mouse_option"):
		system.call_deferred("refresh_amiga_mouse_option")
