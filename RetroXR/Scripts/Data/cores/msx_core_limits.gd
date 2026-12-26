## MsxCoreLimits — what the MSX's hardware in the room has and its core, as it ships, does not.
##
## The one place for it. libretro's blueMSX (75de53a, 2026-12-24) takes joypads and a keyboard
## alone: its mouse code returns nothing, no key reaches CODE, and it never asks for the LED
## interface. The parts are in the room and move; a core build that learns one of these is
## switched on by its constant here and nothing else (the mouse switches itself on, by what the
## core says its ports take).
class_name MsxCoreLimits
extends RefCounted

## The RETROK code the core reads as CODE, or -1: none does (its key table says
## RETROK_UNKNOWN; only its on-screen keyboard has the key). Set it to the code a build takes.
const CODE_KEY := -1

## The core's LED numbers (the libretro LED interface) for CAPS and the drive's IN USE, or -1: it
## reports none. CAP's lamp follows the one (RetroSystemModelSonyHb75p), the HBD-50's the other
## (its row's `access_led`).
const LED_CAPS := -1
const LED_DRIVE := -1

const _DEVICE_MASK := 0xFF
const _DEVICE_MOUSE := 2


## Whether the running core reads a mouse in port `port` (from 0), by the device list it gave
## (RetroSystem's controller_info). Unlike other machines, a core that lists nothing is one that
## reads none.
static func reads_mouse(controller_info: Array, port: int) -> bool:
	return mouse_device(controller_info, port) >= 0


## The device id the core lists for a mouse in port `port`, or -1.
static func mouse_device(controller_info: Array, port: int) -> int:
	for entry: Dictionary in controller_info:
		if int(entry.get("port", -1)) != port:
			continue
		for dev: Dictionary in entry.get("controllers", []):
			if (int(dev.get("id", 0)) & _DEVICE_MASK) == _DEVICE_MOUSE:
				return int(dev.get("id", 0))
	return -1
