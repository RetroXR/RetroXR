## The Commodore 1084S's LIN. RGB input, a female 6-pin DIN on its back, its key down:
## the Amiga's analog RGB, by CABLE 1084 (6 TO 23), a male 6-pin DIN here and a female
## DB-23 at the computer. A monitor input (TvInputKinds "rgb_din6"), picture only; the
## sound comes in on AUDIO L / R. No jack is drawn here: the monitor's shell draws it.
class_name Cbm1084RgbPort
extends RcaPort

const CONNECTOR := "cbm1084_rgb_plug"


func _init() -> void:
	connector = CONNECTOR


func _own_connector() -> String:
	return CONNECTOR


func _ready() -> void:
	super._ready()
	channel = RcaPort.Channel.VIDEO
