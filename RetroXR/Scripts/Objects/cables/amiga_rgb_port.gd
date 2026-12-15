## The Amiga's RGB socket (a male DB-23 on the back of the A500 and the A1000) as a lead
## socket: the analog RGB picture out, to a Commodore 1080 or 1084 monitor by its own
## cable (Amiga 1080 cable, CABLE 1084). Picture only: the sound leaves on the
## computer's own AUDIO L / R phonos.
##
## The same connector the A520 sits on (unit socket "amiga_rgb"): one or the other.
## SystemAvPorts.build_rgb_out builds it at the model's rgb_out_jack() and shares the
## socket with the unit's (SystemAvPorts.share_socket). No jack is drawn here: the
## computer's shell draws its DB-23.
class_name AmigaRgbPort
extends RcaPort

const CONNECTOR := "amiga_rgb_plug"


func _init() -> void:
	connector = CONNECTOR


## What an export's scene conversion can undo of _init (Port._own_connector).
func _own_connector() -> String:
	return CONNECTOR


func _ready() -> void:
	super._ready()
	channel = RcaPort.Channel.VIDEO
