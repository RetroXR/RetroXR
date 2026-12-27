## X68000MonitorIn -- ANALOG RGB on the Sharp X68000's monitor (the CZ-600D): a MultiAvPort built as an
## input, as AmstradMonitorIn is. Picture only: the computer's sound is its own loudspeaker's.
class_name X68000MonitorIn
extends MultiAvPort

const CONNECTOR := "x68000_rgb_plug"


func _init() -> void:
	connector = CONNECTOR
	input = true


func _own_connector() -> String:
	return CONNECTOR
