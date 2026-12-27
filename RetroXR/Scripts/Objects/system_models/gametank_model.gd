## RetroSystemModelGameTank -- Clydeware's GameTank, a stand-in at the sizes of RetroXR-models
## clydeware/gametank/console (docs/dev/gametank.md).
##
## POWER is a square key that stays down while the machine runs, its cap the lamp; RESET is
## its twin. Two DE-9s in the front take a Genesis pad as well as its own. A yellow picture
## jack and one sound jack in the back, beside a 6 V DC jack and the expansion connector.
class_name RetroSystemModelGameTank
extends RetroSystemModelAnchored

const GENESIS := "genesis"


func _init() -> void:
	name = "GameTankModel"
	log_tag = "GameTank"
	body_mm = [Vector3(-102.9, 0.0, -90.0), Vector3(102.9, 43.0, 83.3)]
	port_marks = ["Port1Anchor", "Port2Anchor"]
	jack_marks = [[RcaPort.Channel.VIDEO, "VideoAnchor"], [RcaPort.Channel.AUDIO_L, "AudioAnchor"]]
	dc_mark = "DcJackAnchor"
	seat = Transform3D(Basis.IDENTITY, Vector3(0.0, 40.83, -33.825))
	power_how = Power.LATCH
	power_part = "Button_Power"
	power_throw = 2.0
	reset_part = "Button_Reset"
	reset_throw = 2.0
	lamp_part = "PowerLamp"


func _build_case() -> Node3D:
	return GameTankBody.make(GameTankBody.CONSOLE)


func _ready() -> void:
	super()
	# The lamp is under POWER's cap and goes down with it.
	var lamp := part("PowerLamp")
	var cap := part("Button_Power")
	if lamp != null and cap != null and lamp.get_parent() != cap:
		lamp.owner = null
		lamp.reparent(cap)


func configure_controller_ports(port_zones: Array) -> void:
	super(port_zones)
	var host := get_parent()
	if host != null and host.has_method("set_input_filter"):
		for i in 2:
			host.set_input_filter(i, self)


## A Genesis pad sends its A and C where the Genesis core reads them (RetroPad Y and A). The
## GameTank core reads A and C the other way about, so a Genesis pad's two change places and
## each key is the GameTank's key of the same letter. Every other pad goes through as it is.
func filter_port_input(port: int, pad: Dictionary) -> Dictionary:
	var host := get_parent()
	var holder: Node = host.port_holder(port) if host != null and host.has_method("port_holder") else null
	if holder == null or str(holder.get("systemid")) != GENESIS:
		return pad
	var out := pad.duplicate()
	out["btn"] = genesis_keys(int(pad.get("btn", 0)))
	return out


static func genesis_keys(btn: int) -> int:
	var a := 1 << ControllerBindings.JOYPAD_A
	var y := 1 << ControllerBindings.JOYPAD_Y
	return (btn & ~(a | y)) | (y if btn & a else 0) | (a if btn & y else 0)
