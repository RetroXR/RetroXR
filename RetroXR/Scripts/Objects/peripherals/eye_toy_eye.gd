## EyeToyEye — the EyeToy's lens, as a camera in the room (a CameraEye).
##
## At the glass of the lens, looking where the head points. It films while its
## EyeToy's plug is in a PlayStation 2 that is on and whose core has started its
## camera, which the PS2 cores do when the game opens the EyeToy (the OV519's
## first picture asked for), and stop when it closes it.
##
## A core has ONE camera interface, so of two EyeToys in one console only the
## lower socket's films (EyeToy.feeds_camera).
class_name EyeToyEye
extends CameraEye

## This node's basis under the head, by COLUMNS: the lens looks along the head's
## +Z and a Camera3D along its own -Z, so the camera is the head turned half
## round: its right is the head's -X, which is the right of someone standing
## behind the camera. Set from here and not in a scene, where a basis is read by
## rows.
const LENS_BASIS := Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1))

## Top to bottom, in degrees. An ESTIMATE: Sony's 56 degrees (the figure the
## PlayStation Eye's "same as the EyeToy" setting gives) taken as the DIAGONAL of
## a 4:3 picture, which is 35.4 top to bottom.
const FOV_DEGREES := 35.4

var _camera_body: EyeToy = null


func _ready() -> void:
	basis = LENS_BASIS
	super._ready()


func _has_body() -> bool:
	var node := get_parent()
	while node != null:
		if node is EyeToy:
			_camera_body = node as EyeToy
			return true
		node = node.get_parent()
	return false


func _machine() -> Object:
	if _camera_body == null or not _camera_body.feeds_camera():
		return null
	var machine: Object = _camera_body.host
	if machine == null or not machine.has_method("get_libretro_node"):
		return null
	return machine


func lens_fov() -> float:
	return FOV_DEGREES


## Whether the lens is filming for a core right now.
func is_filming() -> bool:
	return _feeding != null
