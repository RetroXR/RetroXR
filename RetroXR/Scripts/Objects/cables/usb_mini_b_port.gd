## UsbMiniBPort — a USB Mini-B receptacle, as on cameras, controllers and older handhelds; its wide side (+Y) up. A data socket: nothing in the room reads what runs down it
## yet, so it is a plain Port, for a mod's device to stand where its own socket is. RetroXR-models generic/usb-mini-b-socket.
class_name UsbMiniBPort
extends Port

const CONNECTOR := "usb_mini_b"


func _init() -> void:
	connector = CONNECTOR


func _own_connector() -> String:
	return CONNECTOR
