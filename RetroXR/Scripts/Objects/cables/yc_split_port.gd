## The far side of an S-Video to phono adapter's socket: what its two phono plugs send.
##
## SvideoRcaAdapter is a lead whose end A is not a plug in a socket but a moulded body
## with a socket in it. Its own two cords leave from HERE (CompositeCable._end_port), a
## hidden OUT that stands for the signal the socket takes: cord 0 the luma, cord 1 the
## chroma. It belongs to the adapter (get_device walks to it), which is a pass-through
## (AvGraph): a lead from the console seated in the adapter's socket is spliced on through
## this port, and the adapter's cord map ({0: luma, 1: chroma} in the console socket's own
## numbering) is what makes the yellow plug carry the console's luma.
##
## Never takes a plug: disabled, no collision, hidden, and a connector no plug has.
class_name YcSplitPort
extends RcaPort

const CONNECTOR := "yc_split_through"


func _init() -> void:
	connector = CONNECTOR


func _own_connector() -> String:
	return CONNECTOR


func _ready() -> void:
	super._ready()
	direction = RcaPort.Direction.OUT
	channel = RcaPort.Channel.VIDEO_Y
	enabled = false
	collision_layer = 0
	collision_mask = 0
	visible = false


## Cord 0 is the luma (the yellow plug), cord 1 the chroma (the red).
func channel_for(cord: int) -> Channel:
	return Channel.VIDEO_C if cord == 1 else Channel.VIDEO_Y
