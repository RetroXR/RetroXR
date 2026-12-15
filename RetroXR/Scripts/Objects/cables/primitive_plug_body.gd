## A lead's plug drawn in primitives, at the sizes of the RetroXR-models item it stands
## in for: the Commodore RGB monitor cables' three ends (2026-12-15).
##
##   db23_female  the Amiga end, a female DB-23 in a light gray overmold with two
##                thumbscrews (commodore/amiga/rgb-plug: 53.27 x 15.5 x 47.67 overall,
##                the socket shell 35.61 x 7.90 standing 6.17 off a 50.27 x 12.50
##                flange, the cord's cut face 41.47 behind the origin)
##   de9_female   the Amiga 1080's end, a female DE-9 in the same molding drawn in to
##                the DE-9's 30.8 mm flange (no item: the DE-9 shell from the D-sub
##                standard, the hood an ESTIMATE in the DB-23's style)
##   din6_male    CABLE 1084's monitor end, a male 6-pin DIN (the 64's A/V plug's
##                body at c128_av_cable.tscn's sizes, its key channel DOWN: the 1084's
##                LIN. RGB socket has its key down)
##
## The plug frame is every lead's: the connector on +Z, the cord leaving -Z, the
## origin where the plug stops against the socket (a D-sub's flange face, which the
## male shell's rim meets; a DIN's front face). Wide side / key: +Y up (DIN: the key
## channel along -Y). Built in _ready, which runs before the plug's own; the plug's
## CordExit is the lead scene's marker. Nothing is loaded.
class_name PrimitivePlugBody
extends Node3D

const MM := 0.001
const HOOD_GRAY := Color8(176, 174, 166)
const NICKEL := Color8(200, 200, 204)
const INSERT := Color8(30, 30, 30)
const DIN_BODY := Color8(181, 173, 158)

@export_enum("db23_female", "de9_female", "din6_male") var form: String = "db23_female":
	set(v):
		form = v
		if is_inside_tree() or get_child_count() > 0:
			_build()

var _built := ""


func _ready() -> void:
	_build()


func _build() -> void:
	if _built == form:
		return
	for c in get_children():
		c.free()
	_built = form
	match form:
		"db23_female":
			_dsub(35.61, 50.27, 53.27, 26.0, 41.47)
		"de9_female":
			_dsub(16.92, 30.81, 33.0, 22.0, 36.0)
		"din6_male":
			_din()


func _mat(col: Color, metal := 0.0, rough := 0.6) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metal
	m.roughness = rough
	return m


func _box(part: String, size_mm: Vector3, at_mm: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = part
	var mesh := BoxMesh.new()
	mesh.size = size_mm * MM
	mesh.material = mat
	mi.mesh = mesh
	mi.position = at_mm * MM
	add_child(mi)
	return mi


## A cylinder along Z from z0 to z1 (mm).
func _tube(part: String, r_mm: float, z0: float, z1: float, at_xy: Vector2, mat: Material, sides := 20) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = part
	var mesh := CylinderMesh.new()
	mesh.top_radius = r_mm * MM
	mesh.bottom_radius = r_mm * MM
	mesh.height = absf(z1 - z0) * MM
	mesh.radial_segments = sides
	mesh.rings = 1
	mesh.material = mat
	mi.mesh = mesh
	mi.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(at_xy.x, at_xy.y, (z0 + z1) * 0.5) * MM)
	add_child(mi)
	return mi


## A female D-sub: its shell (`d_w` across) standing 6.17 off the flange (`flange_w`),
## the black insert just inside it, the overmold (`hood_w` across, `hood_len` long)
## with two thumbscrews, and the ringed relief back to the cord's face at `cord_z`.
func _dsub(d_w: float, flange_w: float, hood_w: float, hood_len: float, cord_z: float) -> void:
	var metal := _mat(NICKEL, 0.85, 0.3)
	var hood := _mat(HOOD_GRAY, 0.0, 0.68)
	_box("Shell", Vector3(d_w, 7.9, 6.17), Vector3(0, 0, 3.085), metal)
	_box("Insert", Vector3(d_w - 1.4, 6.3, 0.4), Vector3(0, 0, 6.0), _mat(INSERT, 0.0, 0.8))
	_box("Flange", Vector3(flange_w, 12.5, 0.6), Vector3(0, 0, -0.3), metal)
	_box("Hood", Vector3(hood_w, 15.5, hood_len), Vector3(0, 0, -0.6 - hood_len * 0.5), hood)
	var screw_x := (flange_w * 0.5) - 3.3
	for side in [-1.0, 1.0]:
		_tube("Screw%s" % ("Left" if side < 0 else "Right"), 2.6, -0.6, -9.0, Vector2(side * screw_x, 0), hood, 12)
	var relief_z0 := -0.6 - hood_len
	_tube("Relief", 4.2, relief_z0, -cord_z, Vector2.ZERO, hood)


## A male 6-pin DIN: the body 18.5 across and 50 long behind its front face, the nickel
## skirt 13.2 across 9.5 into the socket, the key channel along its BOTTOM.
func _din() -> void:
	var body := _mat(DIN_BODY, 0.0, 0.6)
	_tube("Body", 9.25, 0.0, -50.0, Vector2.ZERO, body, 24)
	_tube("Relief", 6.1, -50.0, -71.35, Vector2.ZERO, body, 16)
	_tube("Skirt", 6.6, 0.0, 9.5, Vector2.ZERO, _mat(NICKEL, 0.85, 0.35), 24)
	_tube("Insert", 6.1, 8.0, 8.4, Vector2.ZERO, _mat(INSERT, 0.0, 0.8), 24)
	_box("Key", Vector3(1.4, 0.4, 9.3), Vector3(0, -6.6, 4.75), _mat(INSERT, 0.0, 0.8))
