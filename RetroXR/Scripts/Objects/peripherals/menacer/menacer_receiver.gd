## MenacerReceiver — the Menacer's infrared receiver (1658-50), a primitive
## stand-in. From The Liberator's photographs (docs/dev/menacer.md): a black box
## about 90 x 72 x 22 mm, a round disc raised on its top, a dark window across its
## front, its back rounded where the cord leaves, four rubber feet. It goes in the
## Genesis's control port 2 and sits on top of the television, its window toward
## the player.
##
## It is the Super Scope receiver's arrangement on another console (IrGunReceiver,
## the two receivers' shared base: not SuperScopeReceiver, or a mod dressing the
## Super Scope's receiver would dress this one too): its cord's plug is a light gun to the
## socket (device type 4), announced by NAME and STRICTLY. Genesis Plus GX lists
## "MD Menacer" on its second port only, so a receiver in port 1 is told NONE and
## says so. It decides nothing: the gun (Menacer) pairs with the nearest seated
## receiver and sends its state down this port while the infrared reaches it.
## Its frame: the origin under the middle of the box on what it stands on, +Y up,
## the window on the -Z face, the cord out of +Z (SuperScopeReceiver's).
class_name MenacerReceiver
extends IrGunReceiver


const GROUP_MENACER := "menacer_receiver"
const SAVE_TYPE_MENACER := "menacer_receiver"

## The body, without its disc and feet, and the disc's middle behind the box's
## middle (the RetroXR-models build: 90 wide, 72 deep, 22 tall, the disc 68 across
## 12.5 behind the middle, 3 tall).
const BODY := Vector3(0.090, 0.022, 0.072)
const FOOT := 0.0012
const DISC_R := 0.034
const DISC_Z := 0.0125
const DISC_H := 0.003
const MENACER_WINDOW := Vector2(0.082, 0.014)

const BODY_COLOR := Color(0.09, 0.09, 0.1)
const PANE := Color(0.05, 0.05, 0.06)


func _init() -> void:
	device_names = PackedStringArray(["menacer"])
	systemid = "genesis"
	plug_mesh_path = ""
	log_tag = "MenacerRx"


func save_type() -> String:
	return SAVE_TYPE_MENACER


func _own_group() -> StringName:
	return GROUP_MENACER


func _gun_group() -> StringName:
	return Menacer.GROUP


func _gun_label() -> String:
	return "Menacer"


## The middle of the window, in world space.
func lens_point() -> Vector3:
	return global_transform * Vector3(0.0, FOOT + BODY.y * 0.45, -BODY.z * 0.5)


func _build() -> void:
	var body := _mat(BODY_COLOR, 0.45)
	_box("Body", BODY, Vector3(0.0, FOOT + BODY.y * 0.5, 0.0), body)
	# the back rounded where the disc's circle runs down it
	var lobe := MeshInstance3D.new()
	lobe.name = "Lobe"
	var cyl := CylinderMesh.new()
	cyl.top_radius = DISC_R
	cyl.bottom_radius = DISC_R
	cyl.height = BODY.y + DISC_H
	cyl.radial_segments = 32
	lobe.mesh = cyl
	lobe.material_override = body
	add_child(lobe)
	lobe.position = Vector3(0.0, FOOT + (BODY.y + DISC_H) * 0.5, DISC_Z)
	_box("Window", Vector3(MENACER_WINDOW.x, MENACER_WINDOW.y, 0.0016),
		Vector3(0.0, FOOT + BODY.y * 0.45, -BODY.z * 0.5 - 0.0005), _mat(PANE, 0.08))
	_cord_exit = Node3D.new()
	_cord_exit.name = "CordExit"
	add_child(_cord_exit)
	# The rope leaves along its node's -Z: turned half round, it leaves out of the back.
	_cord_exit.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, FOOT + 0.007, DISC_Z + DISC_R))
	var col := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col != null:
		var box := BoxShape3D.new()
		box.size = Vector3(BODY.x, BODY.y + DISC_H + FOOT, DISC_Z + DISC_R + BODY.z * 0.5)
		col.shape = box
		col.position = Vector3(0.0, box.size.y * 0.5, (DISC_Z + DISC_R - BODY.z * 0.5) * 0.5)
