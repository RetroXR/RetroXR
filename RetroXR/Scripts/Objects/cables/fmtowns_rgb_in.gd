## FmTownsRgbIn -- the socket the FM TOWNS' monitor takes its analog RGB lead in: a
## MultiAvPort built as an input, as AtariStMonitorIn is. Picture only: the monitor has no loudspeaker.
##
## On the real monitor the lead is fixed at this end; here it is loose (fmtowns_rgb_cable).
class_name FmTownsRgbIn
extends MultiAvPort

const CONNECTOR := "fmtowns_rgb_plug"


func _init() -> void:
	connector = CONNECTOR
	input = true


func _own_connector() -> String:
	return CONNECTOR
