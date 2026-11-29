## UsbCPort — a USB Type-C receptacle, as on phones, handhelds and small boards; either way up. A data socket: nothing in the room reads what runs down it
## yet, so it is a plain Port, for a mod's device to stand where its own socket is. RetroXR-models generic/usb-c-socket.
class_name UsbCPort
extends Port

const CONNECTOR := "usb_c"


func _init() -> void:
	connector = CONNECTOR


func _own_connector() -> String:
	return CONNECTOR
