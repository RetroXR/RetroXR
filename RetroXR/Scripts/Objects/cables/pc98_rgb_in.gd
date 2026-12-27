## Pc98RgbIn -- the socket a PC-9801 monitor (the NEC PC-KD854n) takes its analog RGB lead in: a
## MultiAvPort built as an input, as AtariStMonitorIn is. Picture only: the monitor has no loudspeaker.
##
## On the real monitor the lead is fixed at this end; here it is loose (pc98_rgb_cable).
class_name Pc98RgbIn
extends MultiAvPort

const CONNECTOR := "pc98_rgb_plug"


func _init() -> void:
	connector = CONNECTOR
	input = true


func _own_connector() -> String:
	return CONNECTOR
