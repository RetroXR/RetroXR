## AtariStMonitorIn -- the cable socket on the back of an Atari ST monitor (the SM124, the
## SC1224): picture and mono sound in one 13-pin plug, so a MultiAvPort built as an input, as
## ScartPort is.
##
## The plug is the computer's own, the same at both ends of the cable (atari_st_monitor_cable).
## On the real monitors the cable's monitor end is fixed, but for the SC1224s JVC made.
class_name AtariStMonitorIn
extends MultiAvPort

const CONNECTOR := "atari_st_monitor_plug"


func _init() -> void:
	connector = CONNECTOR
	input = true


func _own_connector() -> String:
	return CONNECTOR
