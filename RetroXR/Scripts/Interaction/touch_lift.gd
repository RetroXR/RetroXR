## TouchLift — the desktop's way off a touch surface. A mouse cannot rise off the glass, so while `desktop_touch_lift`
## (Alt) is held the reticle passes over a touch screen or pad without touching it: a press is not taken, a touch
## already down lets go where it last was (not where the reticle is now), and the Pico's pad does not follow it. The
## touch stays up until the next press, so Alt can be let go of with the button still down. Fingertips in a headset
## are not affected: they lift by moving.
class_name TouchLift
extends RefCounted

const ACTION := &"desktop_touch_lift"


static func held() -> bool:
	return InputMap.has_action(ACTION) and Input.is_action_pressed(ACTION)
