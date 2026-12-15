## The Amiga 1080's RGB INPUT, a male DE-9 on its back: the Amiga's analog RGB, by the
## Amiga 1080 cable (a female DE-9 here, a female DB-23 at the computer). A monitor
## input (TvInputKinds "rgb_de9"), picture only; the sound comes in on AUDIO.
## No jack is drawn here: the monitor's shell draws its DE-9.
class_name Cbm1080RgbPort
extends RcaPort

const CONNECTOR := "cbm1080_rgb_plug"


func _init() -> void:
	connector = CONNECTOR


func _own_connector() -> String:
	return CONNECTOR


func _ready() -> void:
	super._ready()
	channel = RcaPort.Channel.VIDEO
