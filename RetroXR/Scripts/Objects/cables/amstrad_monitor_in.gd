## AmstradMonitorIn -- the socket an Amstrad CPC monitor (the GT65, the CTM644) takes its lead's
## picture plug in: a MultiAvPort built as an input, as AtariStMonitorIn is. Picture only: neither
## monitor has a loudspeaker and the CPC sends no sound.
##
## On the real monitors the lead is fixed at this end; here it is loose (amstrad_monitor_cable).
class_name AmstradMonitorIn
extends MultiAvPort

const CONNECTOR := "amstrad_monitor_plug"


func _init() -> void:
	connector = CONNECTOR
	input = true


func _own_connector() -> String:
	return CONNECTOR
