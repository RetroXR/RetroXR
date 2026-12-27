## RetroSystemModelSuperACan -- Funtech's Super A'Can (UMCF-001, Taiwan 1995), a stand-in at
## the sizes of RetroXR-models funtech/super-acan/console (docs/dev/supracan.md).
##
## POWER is a slide, back for ON. EJECT lifts the cartridge out. The slot's sprung door turns
## down into the machine as a cartridge goes in. Two DE-9s in the front, a picture and two
## sound jacks and an 8.5 V DC jack in the back. The bay in its right side takes nothing here.
class_name RetroSystemModelSuperACan
extends RetroSystemModelAnchored

const DOOR_OPEN_DEG := 88.0

var _door_rest := Transform3D.IDENTITY
var _door_down := false


func _init() -> void:
	name = "SuperACanModel"
	log_tag = "SuperACan"
	body_mm = [Vector3(-110.2, 0.0, -115.7), Vector3(110.2, 66.0, 118.2)]
	port_marks = ["ControllerPort1", "ControllerPort2"]
	jack_marks = [[RcaPort.Channel.VIDEO, "VideoOut"], [RcaPort.Channel.AUDIO_L, "AudioLeft"], [RcaPort.Channel.AUDIO_R, "AudioRight"]]
	dc_mark = "DCIn"
	seat = Transform3D(Basis.IDENTITY, Vector3(0.0, 72.2, -39.4))
	power_how = Power.SLIDE
	power_part = "PowerSlider"
	power_way = Vector3.FORWARD
	power_throw = 4.0
	reset_part = "ResetButton"
	reset_throw = 2.0
	eject_part = "EjectButton"
	eject_throw = 3.0
	lamp_part = "PowerLamp"
	lamp_material = "SACC_Lamp"


func _build_case() -> Node3D:
	return SuperACanBody.make(SuperACanBody.CONSOLE)


func _ready() -> void:
	super()
	var door := part("SlotDoorPivot")
	if door != null:
		_door_rest = door.transform


func play_cartridge_insert(_cartridge: Node3D, _slot: Node3D) -> void:
	_swing_door(true)


func play_cartridge_eject(_cartridge: Node3D, _slot: Node3D) -> void:
	_swing_door(false)


func door_is_down() -> bool:
	return _door_down


func _swing_door(down: bool) -> void:
	var door := part("SlotDoorPivot")
	if door == null or down == _door_down:
		return
	_door_down = down
	var turn := Basis(Vector3.RIGHT, deg_to_rad(DOOR_OPEN_DEG) if down else 0.0)
	create_tween().tween_property(door, "transform", Transform3D(_door_rest.basis * turn, _door_rest.origin), 0.12)
