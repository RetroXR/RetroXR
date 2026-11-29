## UsbMicroBPort — a USB Micro-B receptacle, as on phones and small devices; its wide side (+Y) up. A data socket: nothing in the room reads what runs down it
## yet, so it is a plain Port, for a mod's device to stand where its own socket is. RetroXR-models generic/usb-micro-b-socket.
class_name UsbMicroBPort
extends Port

const CONNECTOR := "usb_micro_b"


func _init() -> void:
	connector = CONNECTOR


func _own_connector() -> String:
	return CONNECTOR
