## RetroSystemModelMegaDuck -- the Mega Duck (Welback, 1993; the Cougar Boy is the same machine): 160 x 144, four AA cells.
##
## The shell is MegaDuckShellBody's; everything on it is RetroSystemModelShellHandheld's. Sizes and places are RetroXR-models
## welback/mega-duck/console's (README.md: photographs, no unit measured). The way the power switch slides is not known.
##
## The keys go to the core (sameduck) as an ordinary pad's: the four direction buttons, A, B, SELECT and START.
class_name RetroSystemModelMegaDuck
extends RetroSystemModelShellHandheld


func _init() -> void:
	cart_size = MediaDimensions.cart_size("megaduck")
	_reflective_lcd = true


func spec() -> Dictionary:
	var front := PackedVector2Array([Vector2(-31.0, -69.2), Vector2(31.0, -69.2), Vector2(41.5, -64.6), Vector2(48.0, -55.0),
		Vector2(49.8, 52.0), Vector2(49.6, 72.0), Vector2(41.0, 81.6), Vector2(-41.0, 81.6), Vector2(-49.6, 72.0),
		Vector2(-49.8, 52.0), Vector2(-48.0, -55.0), Vector2(-41.5, -64.6)])
	var body := [["Case", front, -6.8, 14.2], ["Case", quad(-48.0, -29.4, -58.0, 78.0), -17.8, -6.8], ["Case", quad(29.4, 48.0, -58.0, 78.0), -17.8, -6.8],
		["Case", quad(-29.4, 29.4, -70.5, -62.0), -17.0, -6.8], ["Case", quad(-29.4, 29.4, -5.0, 29.0), -17.8, -6.8],
		["Case", quad(-29.4, 29.4, 29.0, 58.5), -17.8, -15.3]]
	return {
		"body": "mega_duck",
		"presses": [["ButtonA", ControllerBindings.JOYPAD_A, 1.2], ["ButtonB", ControllerBindings.JOYPAD_B, 1.2],
			["Select", ControllerBindings.JOYPAD_SELECT, 0.8], ["Start", ControllerBindings.JOYPAD_START, 0.8],
			["PadUp", ControllerBindings.JOYPAD_UP, 1.2], ["PadDown", ControllerBindings.JOYPAD_DOWN, 1.2],
			["PadLeft", ControllerBindings.JOYPAD_LEFT, 1.2], ["PadRight", ControllerBindings.JOYPAD_RIGHT, 1.2]],
		# 160 x 144 across the whole width of the window; the real picture's place in it was not measured.
		"picture": [49.2, 44.28], "panel": Color8(44, 58, 38),
		"power": {"way": 1.0, "travel": 2.6, "out": 3.0, "on": true},
		"volume": ["VolumeWheel", 1.0, 7.9], "contrast": ["ContrastWheel", -1.0, 7.9],
		"cart": [31.45, 0.35], "opens": 58.5,
		"covers": {"BatteryDoor": ["megaduck_battery_cover", Vector3.FORWARD], "ExtCover": ["megaduck_ext_cover", Vector3.RIGHT]},
		"jacks": {"DCPort": Vector3.LEFT},
		"pieces": body, "pointer": body,
		"cable": ["Case", Vector3(38.0, 81.8, -3.0), Vector3.UP], "grip": [48.5, -30.0],
	}
