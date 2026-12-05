## GbCameraEye — the Game Boy Camera's lens, as a camera in the room.
##
## A node just outside the glass of the cartridge's ball (GbCameraShell.BODY),
## looking the way the lens does. While the cartridge is in a running machine
## whose core has STARTED its camera, the room is drawn from here into a small
## viewport and each picture is handed to that core (Libretro.PushCameraFrame),
## which is what the game shows in its viewfinder and photographs.
##
## The peripheral asks its machine, as GcMicrophone does: a cartridge holds no
## reference to what it is seated in, and RetroSystem has no signal for a core
## starting. So every frame it asks "am I in a machine's own slot, is it on, has
## its core started a camera", which is three calls when the answer is no.
##
## It does not film for as long as the cartridge is in: only while the core says
## its camera is started (Libretro.IsCameraActive). But mGBA starts it as the
## game loads and stops it as the game unloads, and the interface has no way to
## say "a photograph is being asked for", so in practice the room is drawn a
## second time for as long as a Game Boy Camera is switched on, viewfinder or
## album. Hence the rate, and the viewport's settings.
##
## What it films, how often and how it reads the picture back are CameraEye's,
## which the EyeToy's lens shares.
##
## The lens looks the way its body's aperture is bored. The game's stand-in's goes
## straight out of the ball; the real one's is raised 7.8 degrees above square to
## the axle (the laser scan of nintendo/gb/camera), which a body says in
## tilt_degrees.
##
## Passthrough (the real room in the picture) is CameraEye's too.
class_name GbCameraEye
extends CameraEye

## This node's basis under KnobPivot, by COLUMNS. The lens is the pivot's -Y and
## a Camera3D looks along its own -Z, so the camera's Z is the pivot's Y. Its up
## is the pivot's Z, which is the axle and so the cartridge's +Y however the ball
## is turned. Set from here and not in the scene, where a basis is read by rows.
const LENS_BASIS := Basis(Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0))

## Top to bottom, in degrees. An ESTIMATE: Nintendo published no angle and no
## source found gives the focal length. One write-up (thephotoforum's Game Boy
## Camera retrospective) measured the sensor at 3.6 mm and suspected the lens of
## being a 35 mm-equivalent 35, about 4.1 mm; the game reads 112 rows of 123.
const FOV_DEGREES := 43.0

## How far the lens looks up from square to the axle, toward the axle's top: the
## real aperture's 7.8, the stand-in's 0.
@export var tilt_degrees := 0.0

var _cartridge: RetroCartridge = null


func _ready() -> void:
	basis = Basis(Vector3.RIGHT, deg_to_rad(-tilt_degrees)) * LENS_BASIS
	super._ready()


## A body with no cartridge round it is a model on show and films nothing.
func _has_body() -> bool:
	_cartridge = _find_cartridge()
	return _cartridge != null


func _machine() -> Object:
	return _seated_machine()


func lens_fov() -> float:
	return FOV_DEGREES


## Its OWN slot only. A Super Game Boy's bay and a Transfer Pak's hold a Game Boy
## cartridge too, under parents that run no core of their own.
func _seated_machine() -> Object:
	if _cartridge == null or not _cartridge.is_picked_up():
		return null
	var zone := _cartridge.get_picked_up_by() as XRToolsSnapZone
	if zone == null:
		return null
	var machine := zone.get_parent()
	if machine == null or not machine.has_method("get_libretro_node") \
			or not machine.has_method("get_snapped_cartridge") \
			or machine.get_snapped_cartridge() != _cartridge:
		return null
	return machine


func _find_cartridge() -> RetroCartridge:
	var node := get_parent()
	while node != null:
		if node is RetroCartridge:
			return node as RetroCartridge
		node = node.get_parent()
	return null
