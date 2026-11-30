## A console whose controller sockets are USB-A (a PlayStation 3's, an Xbox 360's),
## for the suites. Named by path in a model row (pad_lead_tests).
extends RetroSystemModelDefault


func get_controller_connector() -> String:
	return "usb_a"
