## FdsRamAdapterPrimitive -- the Famicom Disk System's RAM Adapter (HVC-023), as a stand-in shell.
##
## Worn by the `fds_ram_adapter` unit as its `shell` (ExpansionCatalog), so RetroExpansion fits it
## to the row's `size` (1:1: these are its true bounds). Built in code: a handful of boxes and one
## cylinder, which a .tscn would only restate.
##
## Every figure is the RetroXR-models model's (nintendo/nes/ram-adapter params.py: Nintendo's
## published 122 x 111.5 x 22.0, 52.5 with the leg, and photographs), in THAT model's frame, so the
## detailed model can replace this shell without a constant here moving: +X right as seen from the
## front, +Y up from the leg's tip, +Z out of the front; z = 0 the middle of the leg's thickness.
##
##   the body       122 x 22 x 110, its underside 30.5 up: it lies over the Famicom's deck
##   the leg        the Famicom cartridge's lower end, 93 x 30.5 x 16.5, under the body, 52.4 behind
##                  its front face: what goes into the slot
##   the band       five dark grooves across the top, and the glossy plate at the right of them
##   the back       the expansion port's frame (x -5 to 54, standing 1.5 proud) and the cord's ribbed
##                  boot at x -40.5, on the parting line 8 above the underside
##
## The markers carry the model's names: SlotAnchor (where a Famicom cartridge's middle would be,
## 35.35 up the leg), CableAnchor (the cord's end in the boot, along -Z) and ExpansionAnchor (the
## port's mouth). Simplified, as a stand-in is: square corners (the real ones round 3), no shutter,
## no screws, no lettering, and the underside's label and molded panel are not drawn.
class_name FdsRamAdapterPrimitive
extends Node3D

const MM := 0.001

const WIDTH := 122.0
## The body's front and back faces along z (110 deep), and the expansion frame behind the back.
const FRONT_Z := 52.4
const BACK_Z := -57.6
const FRAME_Z := -59.1
## The body's underside and top, up from the leg's tip.
const BODY_BOTTOM := 30.5
const TOP := 52.5
## The leg: 93 across, 16.5 thick, from the tip to the body.
const LEG := Vector2(93.0, 16.5)
## The five grooves: 2 wide at a 4 pitch, the first 35 in front of the back face, 0.8 deep.
const GROOVES := 5
const GROOVE_W := 2.0
const GROOVE_PITCH := 4.0
const GROOVE_FROM_BACK := 35.0
const GROOVE_DEPTH := 0.8
## The plate between the outer grooves, at the right.
const PLATE_X := Vector2(10.8, 51.8)
## The expansion port's frame on the back face.
const FRAME_X := Vector2(-5.0, 54.0)
const FRAME_Y := Vector2(BODY_BOTTOM + 1.5, TOP - 1.5)
## The cord's boot: its axis on the parting line, 10 long, 9 across at the back face.
const BOOT_X := -40.5
const BOOT_Y := 38.5
const BOOT_LEN := 8.5
const BOOT_R := Vector2(4.5, 3.4)
## A Famicom cartridge's middle, up the leg (the Famicom cartridge is 70.7 long).
const SLOT_Y := 35.35

const CASE := Color(0.075, 0.075, 0.08)
const GLOSS := Color(0.035, 0.035, 0.04)
const GROOVE := Color(0.02, 0.02, 0.022)
const MOUTH := Color(0.01, 0.01, 0.012)


func _ready() -> void:
	var case := _mat(CASE, 0.55)
	# The body, and the leg under it.
	_box("Body", Vector3(-WIDTH * 0.5, BODY_BOTTOM, BACK_Z), Vector3(WIDTH * 0.5, TOP, FRONT_Z), case)
	_box("Leg", Vector3(-LEG.x * 0.5, 0.0, -LEG.y * 0.5), Vector3(LEG.x * 0.5, BODY_BOTTOM, LEG.y * 0.5), case)
	# The leg's mouth, dark: the card edge is inside it.
	_box("LegMouth", Vector3(-LEG.x * 0.5 + 3.5, -0.05, -LEG.y * 0.5 + 2.7),
		Vector3(LEG.x * 0.5 - 3.5, 0.6, LEG.y * 0.5 - 2.7), _mat(MOUTH, 0.9))
	# The band: five grooves across the top, drawn as dark inlays standing a hair proud.
	var groove := _mat(GROOVE, 0.8)
	for i in GROOVES:
		var z0 := BACK_Z + GROOVE_FROM_BACK - i * GROOVE_PITCH
		var x := Vector2(-WIDTH * 0.5, WIDTH * 0.5)
		# The inner three stop at the plate.
		_box("Groove%d" % i, Vector3(x.x, TOP - GROOVE_DEPTH, z0 - GROOVE_W),
			Vector3(PLATE_X.x if i > 0 and i < GROOVES - 1 else x.y, TOP + 0.01, z0), groove)
	_box("Plate", Vector3(PLATE_X.x, TOP - GROOVE_DEPTH, BACK_Z + GROOVE_FROM_BACK - (GROOVES - 1) * GROOVE_PITCH),
		Vector3(PLATE_X.y, TOP + 0.01, BACK_Z + GROOVE_FROM_BACK - GROOVE_W), _mat(GLOSS, 0.2))
	# The back: the expansion port's frame, its window dark.
	_box("ExpansionFrame", Vector3(FRAME_X.x, FRAME_Y.x, FRAME_Z), Vector3(FRAME_X.y, FRAME_Y.y, BACK_Z), case)
	_box("ExpansionWindow", Vector3(FRAME_X.x + 4.0, FRAME_Y.x + 3.0, FRAME_Z - 0.05),
		Vector3(FRAME_X.x + 24.0, FRAME_Y.y - 3.0, FRAME_Z + 0.5), _mat(MOUTH, 0.9))
	# The cord's boot, tapering off the back face.
	var boot := MeshInstance3D.new()
	boot.name = "CordBoot"
	var cyl := CylinderMesh.new()
	cyl.bottom_radius = BOOT_R.x * MM
	cyl.top_radius = BOOT_R.y * MM
	cyl.height = (BACK_Z - FRAME_Z + BOOT_LEN) * MM
	cyl.radial_segments = 16
	cyl.rings = 1
	boot.mesh = cyl
	boot.material_override = case
	# The cylinder's +Y turned to -Z, the way the cord leaves.
	boot.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5),
		Vector3(BOOT_X, BOOT_Y, BACK_Z - cyl.height / MM * 0.5) * MM)
	add_child(boot)
	_marker("SlotAnchor", Vector3(0.0, SLOT_Y, 0.0))
	_marker("CableAnchor", Vector3(BOOT_X, BOOT_Y, FRAME_Z - BOOT_LEN))
	_marker("ExpansionAnchor", Vector3(41.3, 40.25, FRAME_Z))


func _box(node_name: String, lo: Vector3, hi: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = (hi - lo) * MM
	mi.mesh = bm
	mi.material_override = mat
	mi.position = (lo + hi) * 0.5 * MM
	add_child(mi)


func _marker(node_name: String, at_mm: Vector3) -> void:
	var m := Marker3D.new()
	m.name = node_name
	m.position = at_mm * MM
	add_child(m)


static func _mat(c: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m
