## AtariStMouse -- Atari's STM1 mouse, for the 520ST's port 0.
##
## The 1351's arrangement (C1351Mouse: two buttons, the molded DE-9 female plug, the DE-9 port and
## nothing else -- systemid "atarist" -> Connectors "de9_controller"), for hatari, which has one
## mouse, on libretro port 0: this mouse reports there whichever port it is in (_report_port).
## It is no port device there (RetroSystemModelAtari520ST.mouse_claims_port). The ST's port 0 is
## the mouse's or a joystick's, and the machine tells hatari which (RetroSystem.refresh_atari_ports).
##
## Its shell is primitives built here (_build_shell) at RetroXR-models atari/520st/mouse's sizes:
## 61 x 34.8 x 98.7 mm, a ridge at the button seam, the two buttons the whole top forward of it, the
## cord leaving the -Z end. A mod dresses it through ModApi.dress(&"AtariStMouse", ...) as the 1351
## is dressed, replacing MouseVisual/Model (keys found by name: LeftButton, RightButton).
class_name AtariStMouse
extends C1351Mouse

const CASE := Color8(184, 182, 171)
const KEYS := Color8(192, 190, 179)
const RELIEF := Color8(150, 148, 138)
const CORD := Color8(170, 160, 138)

const MM := 0.001
## The shell from the side, [z, y] in mm from the palm's end to the cord's: the parting line the
## sides rise to, and the top's edge inside the shoulders. The seam is the second of each.
const PARTING := [Vector2(49.0, 12.4), Vector2(-10.6, 28.6), Vector2(-49.7, 19.3)]
const TOP := [Vector2(47.1, 17.1), Vector2(-10.6, 34.0), Vector2(-47.8, 28.4)]
const HALF := 30.5
const TOP_HALF := 25.0
## How far the shell stops under the buttons' tops.
const KEY_H := 2.6


func _ready() -> void:
	_build_shell()
	super._ready()


## A mod's plug (plug_mesh_path) wins; else the built one.
func _dress_plug(plug: ControllerPlug) -> void:
	if not plug_mesh_path.is_empty():
		super(plug)
		return
	var shape := ConnectorShapes.atari_st_mouse_plug()
	plug.set_plug_shape(shape["mesh"], shape["exit"])
	_cable_rope.rope_color = CORD


func _build_shell() -> void:
	var model := get_node_or_null("MouseVisual/Model") as Node3D
	var body := get_node_or_null("MouseVisual/Model/Body") as MeshInstance3D
	if model == null or body == null or not (body.mesh is BoxMesh):
		return          # a mod's shell is in place, or the scene is not the stand-in's
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mid := Vector3(0.0, 14.0, 0.0) * MM
	# The shell's top edge, stepped down at the seam where the buttons lie over it.
	var under: Array[Vector2] = [TOP[0], TOP[1], TOP[1] - Vector2(0.0, KEY_H), TOP[2] - Vector2(0.0, KEY_H)]
	var side: Array[Vector2] = [PARTING[0], PARTING[1], PARTING[1], PARTING[2]]
	for sx: float in [-1.0, 1.0]:
		var low := func(p: Vector2) -> Vector3: return Vector3(sx * HALF, 0.5, p.x) * MM
		var out := func(p: Vector2) -> Vector3: return Vector3(sx * HALF, p.y, p.x) * MM
		var in_ := func(p: Vector2) -> Vector3: return Vector3(sx * TOP_HALF, p.y, p.x) * MM
		for i in 3:
			if i != 1:
				AmigaMouse._face(st, [low.call(side[i]), low.call(side[i + 1]), out.call(side[i + 1]), out.call(side[i])], mid)
				AmigaMouse._face(st, [out.call(side[i]), out.call(side[i + 1]), in_.call(under[i + 1]), in_.call(under[i])], mid)
	var across := func(a: Vector2, b: Vector2, wa: float, wb: float) -> void:
		AmigaMouse._face(st, [Vector3(-wa, a.y, a.x) * MM, Vector3(wa, a.y, a.x) * MM, Vector3(wb, b.y, b.x) * MM, Vector3(-wb, b.y, b.x) * MM], mid)
	for i in 3:
		across.call(under[i], under[i + 1], TOP_HALF, TOP_HALF)
	for i: int in [0, 2]:
		across.call(PARTING[i], under[i + 1] if i == 2 else under[0], HALF, TOP_HALF)
		across.call(Vector2(PARTING[i].x, 0.5), PARTING[i], HALF, HALF)
	across.call(Vector2(PARTING[0].x, 0.5), Vector2(PARTING[2].x, 0.5), HALF, HALF)
	body.mesh = st.commit()
	body.position = Vector3.ZERO
	body.set_surface_override_material(0, _paint(CASE, 0.55))
	# The buttons, lying down the slope from the seam: each its own node, its origin its middle.
	var fall := TOP[1] - TOP[2]
	var lie := Basis(Vector3.RIGHT, -atan2(fall.y, fall.x))
	for pair: Array in [["LeftButton", -1.0], ["RightButton", 1.0]]:
		var key := model.get_node_or_null(str(pair[0])) as MeshInstance3D
		if key == null:
			continue
		var box := BoxMesh.new()
		box.size = Vector3(TOP_HALF - 0.4, KEY_H, fall.length() - 0.8) * MM
		key.mesh = box
		key.set_surface_override_material(0, _paint(KEYS, 0.5))
		var at := (TOP[1] + TOP[2]) * 0.5
		key.transform = Transform3D(lie, Vector3(float(pair[1]) * (TOP_HALF * 0.5 + 0.1), at.y - KEY_H * 0.5, at.x) * MM)
	# The strain relief out of the cord end.
	var relief := MeshInstance3D.new()
	relief.name = "StrainRelief"
	var tube := CylinderMesh.new()
	tube.top_radius = 2.6 * MM
	tube.bottom_radius = 4.0 * MM
	tube.height = 15.6 * MM
	tube.radial_segments = 12
	relief.mesh = tube
	relief.set_surface_override_material(0, _paint(RELIEF, 0.7))
	model.add_child(relief)
	relief.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0.0, 9.3, -57.0) * MM)
	print("[AtariStMouse] %s: the STM1's shell built" % name)


static func _paint(color: Color, rough: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = rough
	return mat
