## SvideoPort — a 4-pin mini-DIN S-Video (Y/C) socket: a set's S-VIDEO IN.
##
## A video socket, as VgaPort and HdmiPort are: one connector, one signal for the
## routing (VIDEO), though it is two wires inside, luma and chroma kept apart, which
## is the whole difference it makes (TvSignal: no notch, so no lost detail). No
## sound: an S-Video lead carries its audio on a white and a red phono beside it,
## into the L and R jacks of the same input.
##
## The socket is RetroXR-models generic/svideo-socket (common/minidin.py's 4-pin), the
## plug generic/svideo-plug; a 6-pin PS/2 or any other mini-DIN is another connector
## and is refused here, as an S-Video plug is refused by them.
class_name SvideoPort
extends RcaPort

const CONNECTOR := "svideo_plug"


func _init() -> void:
	connector = CONNECTOR


func _own_connector() -> String:
	return CONNECTOR


func _ready() -> void:
	super._ready()
	channel = RcaPort.Channel.VIDEO


## The picture on cord 0, as every S-Video lead's mini-DIN carries it; and its two halves
## on MultiAvPort's luma and chroma cords, which is what an S-Video to phono adapter
## splits it into (SvideoRcaAdapter, AvGraph's cord map), so a console's bare S-VIDEO
## OUT reaches a Commodore 1702's LUMA and CHROMA as the Multi Out's lead does.
func channel_for(cord: int) -> Channel:
	if cord == MultiAvPort.CORD_Y:
		return Channel.VIDEO_Y
	if cord == MultiAvPort.CORD_C:
		return Channel.VIDEO_C
	return channel
