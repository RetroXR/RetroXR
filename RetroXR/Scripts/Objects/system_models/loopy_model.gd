## RetroSystemModelLoopy -- Casio's Loopy (SV-100, Japan 1995), a stand-in at the sizes of
## RetroXR-models casio/loopy/console (docs/dev/loopy.md).
##
## POWER is a slide, back for ON. EJECT lifts the cartridge out; the slot's lid turns down into the
## machine as one goes in. One port in the front takes the gamepad or the mouse. A picture and two
## sound jacks and a 24 V DC jack in the back. The printer's door, OPEN, the cutter and CONTRAST are
## for show: the core writes a printed seal as a picture in the save folder.
class_name RetroSystemModelLoopy
extends RetroSystemModelAnchored

const LID_OPEN_DEG := 88.0

var _lid_rest := Transform3D.IDENTITY
var _lid_down := false


func _init() -> void:
	name = "LoopyModel"
	log_tag = "Loopy"
	body_mm = [Vector3(-147.8, 0.0, -111.6), Vector3(147.7, 71.0, 110.3)]
	port_marks = ["ControlAnchor"]
	jack_marks = [[RcaPort.Channel.VIDEO, "VideoAnchor"], [RcaPort.Channel.AUDIO_L, "AudioLeftAnchor"], [RcaPort.Channel.AUDIO_R, "AudioRightAnchor"]]
	dc_mark = "PowerAnchor"
	# Its lower end at CartAnchor: about 38 mm of it goes in.
	seat = Transform3D(Basis.IDENTITY, Vector3(-64.92, 70.32, -43.25))
	power_how = Power.SLIDE
	power_part = "Switch_Power"
	power_way = Vector3.FORWARD
	power_throw = 3.2
	reset_part = "Button_Reset"
	reset_throw = 1.0
	eject_part = "Button_Eject"
	eject_throw = 3.0
	lamp_part = "PowerLamp"
	lamp_material = "CLS_Lamp"


func _build_case() -> Node3D:
	return LoopyBody.make(LoopyBody.CONSOLE)


func _ready() -> void:
	super()
	var lid := part("CassetteLidPivot")
	if lid != null:
		_lid_rest = lid.transform


func play_cartridge_insert(_cartridge: Node3D, _slot: Node3D) -> void:
	_swing_lid(true)


func play_cartridge_eject(_cartridge: Node3D, _slot: Node3D) -> void:
	_swing_lid(false)


func lid_is_down() -> bool:
	return _lid_down


func _swing_lid(down: bool) -> void:
	var lid := part("CassetteLidPivot")
	if lid == null or down == _lid_down:
		return
	_lid_down = down
	var turn := Basis(Vector3.RIGHT, deg_to_rad(LID_OPEN_DEG) if down else 0.0)
	create_tween().tween_property(lid, "transform", Transform3D(_lid_rest.basis * turn, _lid_rest.origin), 0.12)
