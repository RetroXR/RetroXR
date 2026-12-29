## ConsoleController -- the console makers' own special controllers: Sega's arcade stick, Twin Stick, fishing rod and
## Race Controller for the Dreamcast, its Mission Sticks for the Saturn and Sports Pad and paddle for the Master System;
## the PC Engine's six-button pads; the Jaguar's ProController; and Atari's driving controller, Trak-Ball and keypads.
## The Saturn's Arcade Racers and the ColecoVision's Super Action Controller, steering wheel (ColecoWheel) and Roller
## Controller (ColecoRoller) too.
##
## `kind` (set before _ready) picks the row of KINDS: which part of the model is which input, by its core's own map, and
## what a hand can take hold of (ControlHandles). docs/dev/console-controllers.md.
##
## A mod dresses one through ModApi.dress(&"ConsoleController", ...) and returns unless `kind` is its own: it puts its
## model under Model, and every part is found by its name there. The stand-in has the same names
## (Tools/gen/make_console_controllers.py).
class_name ConsoleController
extends AnimatedController

const MM := 0.001
## The spawn token: this + a kind.
const SPAWN_PREFIX := "console_controller:"
const MODEL := "res://imported-assets/peripherals/console_controllers/%s.glb"
const CORD := Color8(52, 52, 54)

const _A := ControllerBindings.JOYPAD_A
const _B := ControllerBindings.JOYPAD_B
const _X := ControllerBindings.JOYPAD_X
const _Y := ControllerBindings.JOYPAD_Y
const _L := ControllerBindings.JOYPAD_L
const _R := ControllerBindings.JOYPAD_R
const _L2 := ControllerBindings.JOYPAD_L2
const _R2 := ControllerBindings.JOYPAD_R2
const _L3 := ControllerBindings.JOYPAD_L3
const _R3 := ControllerBindings.JOYPAD_R3
const _SEL := ControllerBindings.JOYPAD_SELECT
const _START := ControllerBindings.JOYPAD_START
const _UP := ControllerBindings.JOYPAD_UP
const _DOWN := ControllerBindings.JOYPAD_DOWN
const _DPAD := (1 << _UP) | (1 << _DOWN) | (1 << ControllerBindings.JOYPAD_LEFT) | (1 << ControllerBindings.JOYPAD_RIGHT)
const RETROPAD := 0xFFFF
## The first bit above the RetroPad's: a key the core reads off the keyboard.
const KEY_SHIFT := 16

const _DC_PLUG := [22.0, 11.5, 11.0]
const _SATURN_PLUG := [24.0, 8.0, 12.0]
const _MISSION_LEFT := Vector3(-0.30517, 0.0, -0.9523)
const _MISSION_THUMB := Vector3(-0.195, -0.769, -0.609)

const _MISSION := {
	"systemid": "saturn", "devices": ["mission stick"], "plug": _SATURN_PLUG, "left": "stick", "right": "throttle",
	"box": [-168, 168, 0, 44, -135, 124], "top": 200, "mass": 0.9,
	"buttons": {"ButtonA": [_B, 2.0], "ButtonB": [_A, 2.0], "ButtonC": [_R, 2.0], "ButtonX": [_Y, 2.0], "ButtonY": [_X, 2.0],
		"ButtonZ": [_L, 2.0], "ButtonL": [_L2, 1.5], "ButtonR": [_R2, 1.5], "ButtonStart": [_START, 0.9, Vector3(0, -0.977, 0.215)],
		"StickTrigger": [_B, 2.0, Vector3(0.305, 0.02, 0.952)], "StickB": [_A, 1.2, _MISSION_THUMB], "StickC": [_R, 1.2, _MISSION_THUMB]},
	"handles": [{"node": "Stick", "kind": "stick", "to": "left", "deg": 18.0, "forward": _MISSION_LEFT, "squeeze": true,
		"at": [Vector3(0, 60, 0), Vector3(-6, 150, -20)], "fingers": {"trigger": _B, "ax_button": _A, "by_button": _R}, "thumb": "throttle"}],
	"slides": [{"node": "SliderA", "arc": [-1.4, 1.1], "turbo": _B}, {"node": "SliderB", "arc": [-0.2, 2.2], "turbo": _A},
		{"node": "SliderC", "arc": [0.0, 2.5], "turbo": _R}, {"node": "SliderX", "arc": [-1.9, 0.6], "turbo": _Y},
		{"node": "SliderY", "arc": [-0.1, 2.3], "turbo": _X}, {"node": "SliderZ", "arc": [-0.6, 1.8], "turbo": _L},
		{"node": "SliderL", "arc": [0.0, 1.7], "turbo": _L2}, {"node": "SliderR", "arc": [0.0, 1.5], "turbo": _R2},
		{"node": "SliderSPEED", "arc": [0.0, 21.7], "speed": true}],
}
const _PCE_BUTTONS := {"ButtonI": [_A, 1.5], "ButtonII": [_B, 1.5], "ButtonIII": [_Y, 1.5], "ButtonIV": [_X, 1.5], "ButtonV": [_L, 1.5],
	"ButtonVI": [_R, 1.5], "Select": [_SEL, 1.0], "Run": [_START, 1.0]}
const _KEYPAD_BUTTONS := {"Key1": [16, 1.0], "Key2": [17, 1.0], "Key3": [18, 1.0], "Key4": [19, 1.0], "Key5": [20, 1.0], "Key6": [21, 1.0],
	"Key7": [22, 1.0], "Key8": [23, 1.0], "Key9": [24, 1.0], "KeyStar": [25, 1.0], "Key0": [26, 1.0], "KeyPound": [27, 1.0]}
## Stella's keys for the left and the right port, in that order.
const _KEYPAD_CODES := [[49, 50, 51, 113, 119, 101, 97, 115, 100, 122, 120, 99], [56, 57, 48, 105, 111, 112, 107, 108, 59, 44, 46, 47]]
const _KEYPAD := {"systemid": "atari2600", "devices": ["keyboard"], "plug": "de9", "left": "none", "buttons": _KEYPAD_BUTTONS, "codes": _KEYPAD_CODES}
const _SPORTS := {"systemid": "mastersystem", "devices": ["sports pad"], "plug": "de9", "left": "ball", "ball": "speed",
	"buttons": {"Button1": [_B, 1.2], "Button2": [_A, 1.2]}, "handles": [{"node": "Ball", "kind": "ball"}], "mass": 0.7}

const _RACER_LEFT := Vector3(-0.0652, -0.5813, -0.8111)
const _RACER := {
	"systemid": "saturn", "devices": ["arcade racer"], "plug": _SATURN_PLUG, "left": "wheel",
	"box": [-117, 117, 0, 129, -134, 97], "top": 262, "mass": 1.6,
	"buttons": {"ButtonA": [_B, 1.6, Vector3(0.0635, -0.5734, -0.8168)], "ButtonB": [_A, 1.6, Vector3(0.0735, -0.6361, -0.7681)],
		"ButtonC": [_R, 1.6, Vector3(0.0652, -0.5813, -0.8111)], "ButtonX": [_Y, 1.6, Vector3(-0.0635, -0.5734, -0.8168)],
		"ButtonY": [_X, 1.6, Vector3(-0.0735, -0.6361, -0.7681)], "ButtonZ": [_L, 1.6, _RACER_LEFT],
		"ButtonStart": [_START, 1.0, Vector3(0, -0.5403, -0.8415)],
		"PaddleL": [_L2, 2.4, Vector3(0, 0.5403, 0.8415)], "PaddleR": [_R2, 2.4, Vector3(0, 0.5403, 0.8415)]},
	"handles": [{"node": "Wheel", "kind": "wheel", "axis": Vector3(0, 0.5735, 0.8192), "deg": 60.0, "ring": 122.0, "squeeze": true,
		"fingers_left": {"trigger": _L2, "ax_button": _Y, "by_button": _X}, "fingers_right": {"trigger": _R2, "ax_button": _B, "by_button": _A}}],
}
const _SAC_TRIGGER := Vector3(-0.2924, -0.1186, 0.9489)
const _SAC_KEY := Vector3(0, -0.9923, -0.124)
const _ROLLER_BUTTON := Vector3(0, -0.9936, -0.1127)

## box: the body, x x y y z z, mm; top: the pointer's box's height. plug: ConsoleMouse._own_plug's insert, "de9" or [] (the
## PC Engine's). left, right: what a thumbstick is here. buttons: part -> [bit, travel in mm, the way in]. codes: per port,
## the keys the core reads for the bits from KEY_SHIFT up. alias: a hand's bit -> this controller's. handles: ControlHandles;
## `fingers`: the squeezing hand's own buttons. slides: a switch; `built`: the model is drawn with it on; `places`: it has
## more than two. scene: its own, for a class of its own. axes: a bit from KEY_SHIFT up that is an analog axis in full.
## spinner: what gearcoleco calls it, and its pulses for a turn of `node` or a `meter` of the ball: estimated, no figure found.
const KINDS := {
	"dc_arcade_stick": {"label": "Dreamcast Arcade Stick (HKT-7300)", "systemid": "dreamcast", "devices": ["arcade stick", "ascii stick"],
		"plug": _DC_PLUG, "left": "dpad", "box": [-149, 149, -2, 55, 0, 223], "top": 105, "mass": 1.4,
		"buttons": {"ButtonA": [_B, 2.0], "ButtonB": [_A, 2.0], "ButtonC": [_R, 2.0], "ButtonX": [_Y, 2.0], "ButtonY": [_X, 2.0], "ButtonZ": [_L, 2.0],
			"ButtonStart": [_START, 0.8, Vector3(0, -0.97, 0.243)]},
		"alias": {_L2: _L, _R2: _R}, "disk": ["DustDisk", 22.9],
		"handles": [{"node": "Stick", "kind": "stick", "to": "dpad", "deg": 9.0, "at": [Vector3(0, 40, 0), Vector3(0, 66, 0)]}]},
	"dc_twin_stick": {"label": "Dreamcast Twin Stick (HKT-7500)", "systemid": "dreamcast", "devices": ["twin stick"],
		"plug": _DC_PLUG, "left": "stick", "right": "stick", "box": [-148, 148, -2, 64, -148, 74], "top": 195, "mass": 1.5,
		"buttons": {"ButtonStart": [_START, 1.4, Vector3(0, -0.996, -0.091)], "ButtonPause": [_SEL, 0.6, Vector3(0, -0.996, -0.091)],
			"ThumbL": [_L, 1.0, Vector3(0, -0.921, -0.391)], "ThumbR": [_R, 1.0, Vector3(0, -0.921, -0.391)],
			"TriggerL": [_L2, 1.6, Vector3(0, 0, 1)], "TriggerR": [_R2, 1.6, Vector3(0, 0, 1)]},
		"handles": [{"node": "StickL", "kind": "stick", "to": "left", "deg": 8.0, "squeeze": true, "at": [Vector3(0, 50, 0), Vector3(0, 130, -8)],
				"fingers": {"trigger": _L2, "ax_button": _L, "by_button": _L}},
			{"node": "StickR", "kind": "stick", "to": "right", "deg": 8.0, "squeeze": true, "at": [Vector3(0, 50, 0), Vector3(0, 130, -8)],
				"fingers": {"trigger": _R2, "ax_button": _R, "by_button": _R}}]},
	"dc_fishing": {"label": "Dreamcast Fishing Controller (HKT-8700)", "systemid": "dreamcast", "devices": ["fishing"],
		"plug": _DC_PLUG, "out": Vector3.BACK, "left": "stick", "motion": true, "reel": true, "box": [-38, 40, -59, 14, -101, 167], "top": 20, "mass": 0.35,
		"buttons": {"ButtonA": [_B, 1.2], "ButtonB": [_A, 1.2], "ButtonX": [_Y, 1.2], "ButtonY": [_X, 1.2], "ButtonStart": [_START, 1.2, Vector3(0, -0.984, 0.177)]},
		"handles": [{"node": "Stick", "kind": "stick", "to": "left", "deg": 10.0, "at": [Vector3(0, 13, 0), Vector3(0, 25, 0)]},
			{"node": "Crank", "kind": "crank", "axis": Vector3.RIGHT, "at": [Vector3(22, -8, -33), Vector3(22, 8, 33)]}]},
	"dc_race": {"label": "Dreamcast Race Controller (HKT-7400)", "systemid": "dreamcast", "devices": ["race controller", "racing"],
		"plug": _DC_PLUG, "left": "wheel", "levers": true, "box": [-163, 175, -3, 138, -15, 230], "top": 258, "mass": 1.6,
		"buttons": {"ButtonA": [_B, 1.0, Vector3(0.415, -0.59, -0.692)], "ButtonB": [_A, 1.0, Vector3(-0.415, -0.59, -0.692)],
			"ButtonPlus": [_UP, 1.0, Vector3(0.343, -0.513, -0.787)], "ButtonMinus": [_DOWN, 1.0, Vector3(-0.343, -0.513, -0.787)],
			"ButtonStart": [_START, 1.0, Vector3(0, -0.97, -0.244)]},
		"alias": {_X: _UP, _Y: _DOWN, _L: _DOWN, _R: _UP},
		"handles": [{"node": "Wheel", "kind": "wheel", "axis": Vector3.BACK, "deg": 90.0, "ring": 105.0, "squeeze": true,
			"fingers_left": {"trigger": _L2, "ax_button": _A, "by_button": _DOWN}, "fingers_right": {"trigger": _R2, "ax_button": _B, "by_button": _UP}}]},
	"saturn_mission_us": {"label": "Mission Stick (MK-80104)", "of": _MISSION},
	"saturn_mission_jp": {"label": "Mission Stick (HSS-0114, Japan)", "of": _MISSION},
	"pce_avenue6": {"label": "Avenue Pad 6", "systemid": "tg16", "devices": [], "plug": [], "left": "dpad", "dpad": ["DPad", 5.0],
		"box": [-77, 77, 0, 22, -87, 0], "top": 25, "mass": 0.12, "buttons": _PCE_BUTTONS,
		"slides": [{"node": "TurboI", "to": Vector3(0, 0, 2.9), "built": true, "turbo": _A}, {"node": "TurboII", "to": Vector3(0, 0, -2.9), "turbo": _B},
			{"node": "Slow", "to": Vector3(0, 0, 2.9), "built": true, "repeat": _START}, {"node": "Mode", "to": Vector3(0, 0, -2.9), "six": true}]},
	"pce_arcade6": {"label": "Arcade Pad 6 (PCE-TP1)", "systemid": "tg16", "devices": [], "plug": [], "left": "dpad", "dpad": ["DPad", 5.0],
		"box": [-85, 85, 0, 33, -31, 49], "top": 36, "mass": 0.15, "buttons": _PCE_BUTTONS,
		"slides": [{"node": "TurboI", "to": Vector3(4.3, 0, 0), "turbo": _A}, {"node": "TurboII", "to": Vector3(4.3, 0, 0), "turbo": _B},
			{"node": "TurboIII", "to": Vector3(4.3, 0, 0), "turbo": _Y}, {"node": "TurboIV", "to": Vector3(4.3, 0, 0), "turbo": _X},
			{"node": "TurboV", "to": Vector3(4.3, 0, 0), "turbo": _L}, {"node": "TurboVI", "to": Vector3(4.3, 0, 0), "turbo": _R},
			{"node": "Mode", "to": Vector3(-4.3, 0, 0), "six": true, "start": true}]},
	"jaguar_pro": {"label": "Jaguar ProController", "systemid": "atarijaguar", "devices": [], "plug": "de9", "left": "dpad", "dpad": ["DPad", 6.0],
		"box": [-83, 83, 0, 40, -73, 64], "top": 43, "mass": 0.25,
		"buttons": {"ButtonA": [_A, 1.3, Vector3(0, -0.975, 0.223)], "ButtonB": [_B, 1.3, Vector3(0, -0.975, 0.223)], "ButtonC": [_Y, 1.3, Vector3(0, -0.975, 0.223)],
			"ButtonX": [18, 1.3, Vector3(0, -0.975, 0.223)], "ButtonY": [17, 1.3, Vector3(0, -0.975, 0.223)], "ButtonZ": [16, 1.3, Vector3(0, -0.975, 0.223)],
			"ButtonPause": [_SEL, 1.0, Vector3(0, -0.975, 0.223)], "ButtonOption": [_START, 1.0, Vector3(0, -0.975, 0.223)],
			"ButtonL": [_R2, 0.8, Vector3(0.366, 0.119, 0.923)], "ButtonR": [_R3, 0.8, Vector3(-0.366, 0.119, 0.923)],
			"Key0": [_X, 0.7], "Key1": [_L, 0.7], "Key2": [_R, 0.7], "Key3": [_L2, 0.7], "Key4": [_R2, 0.7], "Key5": [_L3, 0.7], "Key6": [_R3, 0.7],
			"Key7": [16, 0.7], "Key8": [17, 0.7], "Key9": [18, 0.7], "KeyStar": [19, 0.7], "KeyHash": [20, 0.7]},
		"codes": [[55, 56, 57, 45, 61], [117, 105, 111, 91, 93]],
		"alias": {_X: 18, _L2: 16, _R2: 17, _L: _R2, _R: _R3}},
	"sms_sports_us": {"label": "Sports Pad (3040)", "of": _SPORTS, "box": [-102, 102, -1, 55, -88, 62], "top": 70,
		"slides": [{"node": "ControlSwitch", "to": Vector3(4, 0, 0), "ball": true, "start": true, "off": "2 button"},
			{"node": "ActionSwitch", "to": Vector3(4, 0, 0)}]},
	"sms_sports_jp": {"label": "Sports Pad (SP-500, Japan)", "of": _SPORTS, "box": [-85, 85, -1, 46, -78, 52], "top": 60},
	"sms_paddle": {"label": "Paddle Control (HPD-200)", "systemid": "mastersystem", "devices": ["paddle control"], "plug": "de9", "out": Vector3.RIGHT,
		"left": "knob", "box": [-59, 69, 0, 20, -24, 24], "top": 36, "mass": 0.15,
		"buttons": {"FaceButton": [_B, 1.2], "EdgeButton": [_B, 1.0, Vector3(0, 0, 1)]}, "alias": {_A: _B, _R2: _B, _L2: _B},
		"handles": [{"node": "Knob", "kind": "knob", "axis": Vector3.UP, "deg": 150.0, "radius": 15.0}]},
	"a2600_driving": {"label": "Driving Controller (CX20)", "systemid": "atari2600", "devices": ["driving"], "plug": "de9",
		"left": "spin", "box": [-31, 31, 0, 40, -74, 54], "top": 66, "mass": 0.18,
		"buttons": {"Button": [_B, 1.5, Vector3(1, 0, 0)]}, "alias": {_A: _B, _R2: _B, _L2: _B},
		"handles": [{"node": "Knob", "kind": "knob", "axis": Vector3.UP, "radius": 22.0}]},
	"a2600_trakball": {"label": "Trak-Ball (CX22)", "systemid": "atari2600", "devices": ["trakball"], "plug": "de9",
		"left": "ball", "ball": "mouse", "box": [-136, 136, 0, 69, -111, 83], "top": 84, "mass": 0.9,
		"buttons": {"LeftButton": [_B, 1.5, Vector3(0.264, -0.965, 0)], "RightButton": [_B, 1.5, Vector3(-0.264, -0.965, 0)]}, "alias": {_A: _B},
		"slides": [{"node": "ModeSwitch", "to": Vector3(0, 0, -5), "ball": true, "start": true, "off": "joystick"}], "handles": [{"node": "Ball", "kind": "ball"}]},
	"a2600_keypad": {"label": "Keyboard Controller (CX50)", "of": _KEYPAD, "box": [-38, 44, 0, 20, -110, 49], "top": 23, "mass": 0.15},
	"a2600_kids": {"label": "Kid's Controller (CX23)", "of": _KEYPAD, "box": [-93, 58, 0, 31, -122, 69], "top": 34, "mass": 0.3},
	"saturn_racer_us": {"label": "Arcade Racer (80107)", "of": _RACER},
	"saturn_racer_hss0115": {"label": "Arcade Racer (HSS-0115, Japan)", "of": _RACER},
	"saturn_racer_hss0141": {"label": "Arcade Racer (HSS-0141, Japan)", "of": _RACER},
	"coleco_super_action": {"label": "Super Action Controller (2491)", "systemid": "colecovision", "devices": [], "plug": "de9", "left": "dpad", "right": "roller",
		"box": [-49, 49, 0, 173, -76, 96], "top": 217, "mass": 0.5,
		"spinner": {"core": "Super Action Controller", "node": "Roller", "turn": 24.0},
		"buttons": {"Trigger1": [_B, 2.4, _SAC_TRIGGER], "Trigger2": [_A, 2.4, _SAC_TRIGGER], "Trigger3": [18, 2.4, _SAC_TRIGGER], "Trigger4": [19, 2.4, _SAC_TRIGGER],
			"Key1": [_Y, 0.8, _SAC_KEY], "Key2": [_X, 0.8, _SAC_KEY], "Key3": [_L, 0.8, _SAC_KEY], "Key4": [_R, 0.8, _SAC_KEY], "Key5": [_L2, 0.8, _SAC_KEY],
			"Key6": [_R2, 0.8, _SAC_KEY], "Key7": [_L3, 0.8, _SAC_KEY], "Key8": [_R3, 0.8, _SAC_KEY], "Key9": [16, 0.8, _SAC_KEY], "Key10": [_START, 0.8, _SAC_KEY],
			"Key11": [17, 0.8, _SAC_KEY], "Key12": [_SEL, 0.8, _SAC_KEY]},
		"axes": {16: "aly", 17: "alx", 18: "ary", 19: "arx"}, "typed": {"Key10": KEY_MINUS, "Key11": KEY_0, "Key12": KEY_EQUAL},
		"alias": {_L2: _B, _R2: _A, _L: 18, _R: 19},
		"handles": [{"node": "Stick", "kind": "stick", "to": "dpad", "deg": 8.0, "at": [Vector3(0, 20, 0), Vector3(0, 48, 0)]},
			{"node": "Roller", "kind": "roller", "axis": Vector3(0, -0.124, 0.9923), "radius": 14.4}]},
	"coleco_wheel": {"label": "Expansion Module #2 (2413)", "scene": "coleco_wheel", "systemid": "colecovision", "devices": [], "plug": "de9", "left": "turn",
		"box": [-140, 140, 0, 106, -178, 13], "top": 160, "mass": 1.3,
		"spinner": {"core": "Wheel Controller", "node": "Wheel", "turn": 96.0},
		"buttons": {}, "bits": 1 << _B, "alias": {_A: _B, _R2: _B, _L2: _B},
		"handles": [{"node": "Wheel", "kind": "wheel", "axis": Vector3(0, 0.9253, 0.3794), "ring": 82.0, "squeeze": true, "fingers": {"trigger": _B}}]},
	"coleco_roller": {"label": "Roller Controller (2492)", "scene": "coleco_roller", "systemid": "colecovision", "devices": [], "plug": "de9", "left": "ball", "ball": "spinner",
		"cord": "ConsoleCordExit", "box": [-165, 165, 0, 79, -206, 2], "top": 90, "mass": 1.2,
		"spinner": {"core": "Roller Controller", "meter": 500.0},
		"buttons": {"Button1": [_B, 1.5, _ROLLER_BUTTON], "Button2": [_A, 1.5, _ROLLER_BUTTON], "Button3": [17, 1.5, _ROLLER_BUTTON], "Button4": [16, 1.5, _ROLLER_BUTTON]},
		"alias": {_L2: _B, _R2: _A, _X: 16, _Y: 17}, "handles": [{"node": "Ball", "kind": "ball"}],
		"slides": [{"node": "Switch", "to": Vector3(-6.2, 0, 0), "places": 3}]},
}

## What a thumbstick turns a knob at, rad/s; and rolls a ball at, m/s.
const KNOB_RATE := 5.0
const SPIN_RATE := 6.0
const BALL_RATE := 0.45
const WHEEL_RATE := 5.0
const ROLLER_RATE := 8.0
## The most pulses a spinner owes, and gives in one of the core's frames.
const PULSES_OWED := 40.0
const PULSES_MOST := 12
## The ball's surface speed that reads as a full lean, and the least that is a direction in joystick mode, m/s.
const BALL_FULL := 0.6
const BALL_STEP := 0.05
## The Trak-Ball's counts for a meter of its surface.
const BALL_COUNTS := 4000.0
## The driving controller: Stella steps its two-bit code once in 256 of its own counts and takes 7 to 64 a frame.
const SPIN_COUNTS := 16.0 * 256.0 / TAU
const SPIN_LEAST := 7.0
const SPIN_MOST := 64.0
const CORE_FRAME := 1.0 / 60.0
## The reel's full output, rad/s of the crank. The rod's own sensor is full at 10 G; a hand with nothing on the line
## swings less, so this is.
const REEL_FULL := 14.0
const MOTION_FULL := 6.0
const THROTTLE_RATE := 1.4
const THROTTLE_DEG := 8.0
const LEVER_DEG := 6.0
const TURBO_HZ := 15.0
const SPEED_HZ := Vector2(5.0, 25.0)
const PULSE := 0.12

@export var kind := "dc_arcade_stick"

## The names its core lists it by (SystemPorts.core_device_id).
var device_names := PackedStringArray()
## A Dreamcast controller whose model has no VmuSeat has no slot (VmuPort.hosts_slots).
var no_vmu_slots := false
## Slide node -> on; the Mission Stick's SPEED is 0..1. Saved.
var switches := {}
## What went to the core last: the pad, "l2" and "r2" 0..1, "keys". For the suite.
var last_sent := {}

var _spec := {}
var _own := 0
var _stand_in := false
var _handles: ControlHandles
var _by_node := {}          # the model's name -> Handle
var _slides := {}
var _levers: Array[Dictionary] = []
var _disk := {}
var _throttle_part := {}
var _throttle := 0.0
var _l2 := 0.0
var _r2 := 0.0
var _lean := Vector2.ZERO
var _lean_r := Vector2.ZERO
var _motion := MotionSampler.new()
var _owed := 0.0
var _since := 0.0
var _count := Vector2.ZERO
var _keys_down := 0
var _keys_port := 0
var _core_six := false
var _core_on := false
var _pulse := 0.0
var _blocked := {}


static func kinds() -> Array:
	return KINDS.keys()


static func spec_of(of_kind: String) -> Dictionary:
	var row: Dictionary = (KINDS[of_kind] as Dictionary).duplicate()
	if row.has("of"):
		row.merge(row["of"] as Dictionary)
	return row


## A new one, before _ready.
static func make(of_kind: String) -> ConsoleController:
	var scene := str((KINDS.get(of_kind, {}) as Dictionary).get("scene", "console_controller"))
	var pad := (load("res://Scenes/Objects/controllers/%s.tscn" % scene) as PackedScene).instantiate() as ConsoleController
	pad.kind = of_kind
	return pad


static func model_of(of_kind: String) -> String:
	return MODEL % of_kind


func spec() -> Dictionary:
	return _spec


func label() -> String:
	return str(KINDS[kind]["label"])


# ── Building ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	if not KINDS.has(kind):
		push_warning("[ConsoleController] no kind %s: the arcade stick instead" % kind)
		kind = "dc_arcade_stick"
	_spec = spec_of(kind)
	systemid = str(_spec["systemid"])
	device_names = PackedStringArray(_spec["devices"])
	mass = float(_spec.get("mass", 0.3))
	_build()
	_handles = ControlHandles.new(self)
	super._ready()
	_poke.busy = func(hand: Node3D) -> bool: return _handles.held_by(hand) != null
	_build_slides()


## A part of the model by the model's own name for it: its pivot where it has one.
func _part(stem: String) -> Node3D:
	var model := get_node("Model")
	var pivot := model.find_child(stem + "Pivot", true, false) as Node3D
	return pivot if pivot != null else model.find_child(stem, true, false) as Node3D


## Where a node of the model stands on this one.
func _frame_of(node: Node3D) -> Transform3D:
	var out := Transform3D.IDENTITY
	while node != null and node != self:
		out = node.transform * out
		node = node.get_parent() as Node3D
	return out


func _build() -> void:
	var model := get_node("Model") as Node3D
	_stand_in = model.get_child_count() == 0
	if _stand_in:
		model.add_child((load(model_of(kind)) as PackedScene).instantiate())
	var b: Array = _spec["box"]
	var size := Vector3(b[1] - b[0], b[3] - b[2], b[5] - b[4]) * MM
	var mid := Vector3(b[0] + b[1], b[2] + b[3], b[4] + b[5]) * 0.5 * MM
	model.position = -mid
	var box := BoxShape3D.new()
	box.size = size
	(get_node("CollisionShape3D") as CollisionShape3D).shape = box
	var tall := float(_spec["top"] - b[2]) * MM
	var aim := BoxShape3D.new()
	aim.size = Vector3(size.x + 0.006, tall, size.z + 0.006)
	var aim_at := get_node("PointerArea/CollisionShape3D") as CollisionShape3D
	aim_at.shape = aim
	aim_at.position = Vector3(0.0, (tall - size.y) * 0.5, 0.0)
	for side: Array in [["HandRight", 1.0], ["HandLeft", -1.0]]:
		(get_node(str(side[0])) as Node3D).position = Vector3(float(side[1]) * (size.x * 0.5 - 0.015), 0.0, 0.0)
	var cord := model.find_child(str(_spec.get("cord", "CordExit")), true, false) as Node3D
	if cord != null:
		(get_node("CableAttachPoint") as Node3D).position = _frame_of(cord).origin
	var seat := model.find_child("VmuSeat", true, false) as Node3D
	no_vmu_slots = seat == null
	if seat != null:
		var slot := Node3D.new()
		slot.name = "VmuSeat1"
		slot.transform = _frame_of(seat)
		add_child(slot)


func _cache_meshes() -> void:
	_anim.buttons.clear()
	_own = int(_spec.get("bits", 0))
	var rows: Dictionary = _spec["buttons"]
	for stem: String in rows:
		var row: Array = rows[stem]
		_own |= 1 << int(row[0])
		var part := _part(stem)
		if part == null:
			push_warning("[ConsoleController] %s: the model has no %s" % [kind, stem])
			continue
		var way: Vector3 = row[2] if row.size() > 2 else Vector3.DOWN
		if _stand_in:
			# Its shell has no wells: a cap level with it would go under when pressed.
			part.position -= way * float(row[1]) * MM
		_anim.buttons.append({"node": part, "rest": part.transform, "bit": int(row[0]), "mask": 1 << int(row[0]), "depth": float(row[1]) * MM, "dir": way})
	if _spec["left"] == "dpad":
		_own |= _DPAD
	if _spec.has("dpad"):
		var cross := _part(str(_spec["dpad"][0]))
		if cross != null:
			_anim.dpad = {"node": cross, "rest": cross.transform, "pivot": cross.transform.origin}
	for row: Dictionary in _spec.get("handles", []):
		_add_handle(row)
	if _spec.has("disk"):
		var disk := _part(str(_spec["disk"][0]))
		if disk != null:
			_disk = {"node": disk, "rest": disk.position, "under": float(_spec["disk"][1]) * MM}
	if _spec.get("right", "") == "throttle":
		var wheel := _part("StickThrottle")
		if wheel != null:
			_throttle_part = {"node": wheel, "rest": wheel.basis}
	if _spec.has("levers"):
		for side: String in ["L", "R"]:
			var lever := _part("Lever" + side)
			if lever != null:
				_levers.append({"node": lever, "rest": lever.basis, "side": side})


func _add_handle(row: Dictionary) -> void:
	var part := _part(str(row["node"]))
	if part == null:
		push_warning("[ConsoleController] %s: the model has no %s" % [kind, row["node"]])
		return
	var h := ControlHandles.Handle.new()
	h.kind = StringName(str(row["kind"]))
	h.node = part
	h.rest = part.transform
	h.squeeze = row.get("squeeze", false)
	h.ring = float(row.get("ring", 0.0)) * MM
	h.radius = float(row.get("radius", 0.0)) * MM
	h.axis = row.get("forward", row.get("axis", Vector3.FORWARD))
	if row.has("at"):
		h.points.clear()
		for p: Vector3 in row["at"]:
			h.points.append(p * MM)
	if row.has("deg"):
		h.limit = deg_to_rad(float(row["deg"]))
		if h.kind != &"stick":
			h.low = -h.limit
			h.high = h.limit
	if h.kind == &"ball":
		h.radius = ControlPoke.box_of(part).size.x * 0.5
	_handles.handles.append(h)
	_by_node[str(row["node"])] = h


func _dpad_tilt_deg() -> float:
	return float((_spec.get("dpad", ["", DPAD_TILT_DEG]) as Array)[1])


## Every one has its cord, or its far side, at -Z.
func _dpad_pitch_sign() -> float:
	return -1.0


func _extra_poke_targets() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for lever in _levers:
		out.append(ControlPoke.button(lever["node"], _L2 if lever["side"] == "L" else _R2, Vector3.BACK))
	return out


func _add_cable_to_scene() -> void:
	super._add_cable_to_scene()
	_cable_rope.rope_color = CORD
	if _spec.has("out"):
		_cable_rope.start_exit_axis = _spec["out"]
	if not plug_mesh_path.is_empty():
		return
	var shape := C1351Mouse.plug_shape() if _spec["plug"] is String else ConsoleMouse._own_plug(_spec["plug"])
	_cable_plug.set_plug_shape(shape["mesh"], shape["exit"])
	_cable_rope.end_anchor_offset = _cable_plug.cable_anchor


# ── Slides ────────────────────────────────────────────────────────────────────

func _build_slides() -> void:
	for row: Dictionary in _spec.get("slides", []):
		var stem := str(row["node"])
		if not switches.has(stem):
			switches[stem] = 0.5 if row.has("speed") else (0.0 if row.has("places") else bool(row.get("start", false)))
		var part := _part(stem)
		var knob := ControlPoke._contact_mesh(part) if part != null else null
		if knob == null:
			push_warning("[ConsoleController] %s: the model has no %s" % [kind, stem])
			continue
		var way: Vector3
		var built := 1.0 if row.get("built", false) else 0.0
		var box := ControlPoke.box_of(part)
		if row.has("arc"):
			var arc: Array = row["arc"]
			var swing := deg_to_rad(float(arc[1]) - float(arc[0]))
			way = Vector3.DOWN.cross(box.get_center()) * swing
			built = -float(arc[0]) / (float(arc[1]) - float(arc[0]))
		else:
			way = (row["to"] as Vector3) * MM * (-1.0 if built > 0.5 else 1.0)
		var slide := VRSlider.new()
		slide.name = "Slide" + stem
		slide.axis_local = way.normalized()
		slide.travel = way.length()
		slide.steps = 0 if row.has("speed") else int(row.get("places", 2))
		slide.engage_radius = 0.008
		slide.mouse_drag = row.has("speed") or row.has("places")
		var shape := CollisionShape3D.new()
		var solid := BoxShape3D.new()
		solid.size = Vector3(0.007, 0.012, 0.007)
		shape.shape = solid
		slide.add_child(shape)
		var at := _frame_of(part) * box.get_center()
		var b: Array = _spec["box"]
		slide.position = at + way * (0.5 - built)
		# Clear of the body's own box, or the pointer meets that first.
		shape.position.y = maxf(0.0, float(b[3] - b[2]) * 0.5 * MM - slide.position.y) + 0.002
		slide.value = built
		add_child(slide)
		slide.set_knob_mesh(knob)
		slide.set_value_no_signal(float(switches[stem]))
		slide.value_changed.connect(_on_slide.bind(stem))
		_slides[stem] = slide
	_apply_ball_switch()


func _on_slide(v: float, stem: String) -> void:
	switches[stem] = v if switches[stem] is float else v > 0.5
	print("[ConsoleController] %s: %s %s" % [kind, stem, switches[stem]])
	if _slide_row("ball").get("node", "") == stem:
		_apply_ball_switch()


func set_switch(stem: String, on: Variant) -> void:
	switches[stem] = on
	if _slides.has(stem):
		(_slides[stem] as VRSlider).set_value_no_signal(float(on))
		_apply_ball_switch()


## Saved switches, before or after _ready.
func restore_switches(saved: Dictionary) -> void:
	for stem: String in saved:
		if saved[stem] is bool or saved[stem] is float:
			set_switch(stem, saved[stem])


func _slide_row(what: String) -> Dictionary:
	for row: Dictionary in _spec.get("slides", []):
		if row.has(what):
			return row
	return {}


## Whether the ball is read as a ball, and not as a joystick's four ways.
func ball_reads_as_ball() -> bool:
	var row := _slide_row("ball")
	return row.is_empty() or bool(switches.get(row["node"], true))


func _apply_ball_switch() -> void:
	var row := _slide_row("ball")
	if row.is_empty():
		return
	var names := PackedStringArray(_spec["devices"] if ball_reads_as_ball() else [row["off"]])
	if names == device_names:
		return
	device_names = names
	if is_instance_valid(_cable_plug):
		_cable_plug.device_names = names
	if is_instance_valid(_connected_system) and _port_index >= 0:
		_connected_system.reannounce_port(_port_index)


## A six-button PC Engine pad's switch: true at 6. The core starts the port so (ForcedCoreOptions.pce_pads).
func is_six_button_pad() -> bool:
	return not _slide_row("six").is_empty()


func six_buttons() -> bool:
	return bool(switches.get(_slide_row("six").get("node", ""), false))


# ── Hands ─────────────────────────────────────────────────────────────────────

func can_pick_up(by: Node3D) -> bool:
	if _handles != null and not is_picked_up() and by is XRToolsFunctionPickup and _handles.refuses_pickup(by.get_parent() as Node3D):
		return false
	return super.can_pick_up(by)


## The hands to ask instead of the rig's, for a suite or a probe.
func set_hands(hands: Array[Node3D]) -> void:
	_handles.set_controllers(hands)
	_poke.set_controllers(hands)


func _process(delta: float) -> void:
	_handles.step(delta)
	_hold_movers()
	super._process(delta)


## The thumbstick of a hand that holds a part does not walk or turn the player.
func _hold_movers() -> void:
	if _locomotion_manager == null:
		return
	for ctrl: XRController3D in [_left_vr_ctrl, _right_vr_ctrl]:
		if not is_instance_valid(ctrl):
			continue
		var on := _handles.held_by(ctrl) != null
		var side := LocomotionManager.CHANNEL_LEFT if ctrl == _left_vr_ctrl else LocomotionManager.CHANNEL_RIGHT
		if on != _blocked.get(side, false):
			_blocked[side] = on
			_locomotion_manager.set_block(_mover_block(), side, on)


func _mover_block() -> StringName:
	return StringName("console_controller_%d" % get_instance_id())


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _spec.get("motion", false):
		_motion.sample(global_transform, delta)


# ── Input ─────────────────────────────────────────────────────────────────────

## A hand's, a keyboard's or a real pad's RetroPad as this controller's own. The poked caps join after (super).
func _send_joypad(btn: int, alx: int, aly: int, arx: int, ary: int) -> void:
	var out := _map(btn, Vector2(alx, aly) / ANALOG_SCALE, Vector2(arx, ary) / ANALOG_SCALE)
	var l: Vector2 = out["l"]
	var r: Vector2 = out["r"]
	super._send_joypad(int(out["btn"]), int(l.x * ANALOG_SCALE), int(l.y * ANALOG_SCALE), int(r.x * ANALOG_SCALE), int(r.y * ANALOG_SCALE))


func _map(btn: int, l: Vector2, r: Vector2) -> Dictionary:
	var delta := get_process_delta_time()
	# A thumbstick comes folded into the D-pad as well.
	if l.length() > DPAD_THRESHOLD or r.length() > DPAD_THRESHOLD:
		btn &= ~_DPAD
	var alias: Dictionary = _spec.get("alias", {})
	if not alias.is_empty():
		var moved := btn
		for from: int in alias:
			moved &= ~(1 << from)
		for from: int in alias:
			if (btn & (1 << from)) != 0:
				moved |= 1 << int(alias[from])
		btn = moved
	btn |= _typed_keys()
	var left := str(_spec["left"])
	if left != "dpad" and left != "none":
		l = _with_dpad(btn, l)
	_l2 = _squeezed(_L2, btn)
	_r2 = _squeezed(_R2, btn)
	for row: Dictionary in _spec.get("handles", []):
		var h := _by_node.get(str(row["node"])) as ControlHandles.Handle
		if h == null or not h.held() or h.rubbed():
			continue
		btn |= _fingers(h, row, delta)
		match str(row.get("to", "")):
			"dpad", "left":
				l = h.lean
			"right":
				r = h.lean
	match left:
		"dpad":
			btn |= PadInputShared.threshold_to_dpad(Vector2(l.x, -l.y))
			_lean = _dpad_lean(btn)
			l = Vector2.ZERO
		"stick":
			_lean = l
		"wheel":
			l = Vector2(_steer(l.x, delta), 0.0)
		"knob":
			var knob: ControlHandles.Handle = _handles.handles[0]
			if not knob.held():
				knob.turn(l.x * KNOB_RATE * delta)
			l = Vector2(knob.angle / knob.limit, 0.0)
		"spin":
			l = Vector2(_spin(l.x, delta), 0.0)
		"turn":
			var free: ControlHandles.Handle = _handles.handles[0]
			if not free.held():
				free.turn(l.x * WHEEL_RATE * delta)
			l = Vector2.ZERO
		"ball":
			var ball: ControlHandles.Handle = _handles.handles[0]
			ball.roll += l * BALL_RATE * delta
			l = (ball.roll / maxf(delta, 0.001) / BALL_FULL).limit_length(1.0)
			_count += ball.roll * float((_spec.get("spinner", {}) as Dictionary).get("meter", BALL_COUNTS))
			if not ball_reads_as_ball():
				btn |= _ways(ball.roll / maxf(delta, 0.001))
				l = Vector2.ZERO
		_:
			l = Vector2.ZERO
	match str(_spec.get("right", "")):
		"stick":
			_lean_r = r
		"throttle":
			_throttle = clampf(_throttle - r.y * THROTTLE_RATE * delta, -1.0, 1.0)
			r = Vector2(0.0, _throttle)
		"roller":
			(_by_node["Roller"] as ControlHandles.Handle).turn(r.x * ROLLER_RATE * delta)
			r = Vector2.ZERO
		_:
			if not _spec.has("motion"):
				r = Vector2.ZERO
	if _spec.has("spinner"):
		var turned := _by_node.get(str(_spec["spinner"].get("node", ""))) as ControlHandles.Handle
		if turned != null:
			_count.x += turned.turned / TAU * float(_spec["spinner"]["turn"])
		_count = _count.clampf(-PULSES_OWED, PULSES_OWED)
	if _spec.has("reel"):
		var crank := _by_node.get("Crank") as ControlHandles.Handle
		if crank != null:
			if not crank.held() and _r2 > 0.0:
				crank.turn(_r2 * REEL_FULL * delta)
			_r2 = maxf(_r2, clampf(absf(crank.turned) / maxf(delta, 0.001) / REEL_FULL, 0.0, 1.0))
		r = _swing(r)
	return {"btn": btn & (_own | (_DPAD if left == "ball" and not ball_reads_as_ball() else 0)), "l": l, "r": r}


## A D-pad's arms, or a keyboard's arrows, as a stick, but for the ones that are buttons here.
func _with_dpad(btn: int, l: Vector2) -> Vector2:
	var x := float((btn >> ControllerBindings.JOYPAD_RIGHT) & 1) - float((btn >> ControllerBindings.JOYPAD_LEFT) & 1)
	var y := 0.0 if (_own & (1 << _UP)) != 0 else float((btn >> _DOWN) & 1) - float((btn >> _UP) & 1)
	return Vector2(x, y).limit_length(1.0) if x != 0.0 or y != 0.0 else l


func _dpad_lean(btn: int) -> Vector2:
	return Vector2(float((btn >> ControllerBindings.JOYPAD_RIGHT) & 1) - float((btn >> ControllerBindings.JOYPAD_LEFT) & 1),
		float((btn >> _DOWN) & 1) - float((btn >> _UP) & 1)).limit_length(1.0)


## An analog trigger: how far the hand that has this bit on its trigger pulls it, else the bit in full.
func _squeezed(bit: int, btn: int) -> float:
	for ctrl: Variant in [_holding_ctrl, _get_secondary_ctrl()]:
		if not is_instance_valid(ctrl) or FrameController.is_frame(ctrl):
			continue
		_sync_button_lists()
		for entry: Array in (_left_buttons if (ctrl as XRController3D).tracker == &"left_hand" else _right_buttons):
			if entry[0] == "trigger" and int(entry[2]) == bit:
				return clampf((ctrl as XRController3D).get_float("trigger"), 0.0, 1.0)
	return float((btn >> bit) & 1)


## The squeezing hand's own buttons, as the ones on the part it holds.
func _fingers(h: ControlHandles.Handle, row: Dictionary, delta: float) -> int:
	var out := 0
	for hand: Dictionary in h.hands.values():
		var ctrl: Node3D = hand["ctrl"]
		PokeTip.engage(ctrl)   # its trigger is a button here, not the laser's press
		var map: Dictionary = row.get("fingers", {})
		if row.has("fingers_left"):
			var left := (h.frame().affine_inverse() * PokeTip.tip_of(ctrl) - h.rest.origin).rotated(h.axis, h.angle).x < 0.0
			map = row["fingers_left" if left else "fingers_right"]
		for input: String in map:
			var pull := float(ctrl.call("get_float", input))
			var bit := int(map[input])
			if _spec.has("levers") and input == "trigger":
				# The trigger that is squeezed is the lever behind that side of the wheel.
				if bit == _L2:
					_l2 = maxf(_l2, pull)
				else:
					_r2 = maxf(_r2, pull)
			elif pull > 0.5:
				out |= 1 << bit
		if row.get("thumb", "") == "throttle":
			var push: Vector2 = ctrl.call("get_vector2", "primary")
			_throttle = clampf(_throttle + push.y * THROTTLE_RATE * delta, -1.0, 1.0)
	return out


func _steer(x: float, delta: float) -> float:
	var wheel: ControlHandles.Handle = _handles.handles[0]
	if not wheel.held():
		wheel.turn((x * wheel.limit - wheel.angle) * clampf(10.0 * delta, 0.0, 1.0))
	return wheel.angle / wheel.limit


## The driving controller's wheel as the rate Stella turns its own by, so that its steps are the knob's.
func _spin(x: float, delta: float) -> float:
	var knob: ControlHandles.Handle = _handles.handles[0]
	knob.turn(x * SPIN_RATE * delta)
	_owed = clampf(_owed + knob.turned * SPIN_COUNTS, -SPIN_MOST * 8.0, SPIN_MOST * 8.0)
	_since += delta
	if _since >= CORE_FRAME:
		_since = fmod(_since, CORE_FRAME)
		var step := clampf(_owed, -SPIN_MOST, SPIN_MOST)
		if absf(step) < SPIN_LEAST:
			step = 0.0
		_owed -= step
		# Stella's own: counts = axis / 512 + 1 going right, axis / 512 going left.
		_lean.x = 0.0 if step == 0.0 else ((floorf(step) - 0.5) * 512.0 if step > 0.0 else (ceilf(step) - 0.5) * 512.0) / float(ANALOG_SCALE)
	return clampf(_lean.x, -1.0, 1.0)


func _ways(speed: Vector2) -> int:
	return 0 if speed.length() < BALL_STEP else PadInputShared.threshold_to_dpad(Vector2(speed.x, -speed.y).normalized())


## The rod's sensor: how it is swung, without gravity, X right, Y down, Z forward (into L2, its rest in the middle).
func _swing(r: Vector2) -> Vector2:
	var a := global_basis.orthonormalized().inverse() * (_motion.accel_world / MotionSampler.G - Vector3.UP) / MOTION_FULL
	_l2 = clampf(0.5 - a.z * 0.5, 0.0, 1.0)
	return (r + Vector2(a.x, -a.y)).clamp(-Vector2.ONE, Vector2.ONE)


## A keypad from a real keyboard's digits, - and =, while this has the keyboard.
func _typed_keys() -> int:
	if not (_spec.has("codes") or _spec.has("typed")) or _capture == null or not _capture.is_active():
		return 0
	var out := 0
	var rows: Dictionary = _spec["buttons"]
	for stem: String in rows:
		if stem.begins_with("Key"):
			var key := KEY_MINUS if stem == "KeyStar" else (KEY_EQUAL if stem.length() > 4 else KEY_0 + int(stem.right(1)))
			key = int((_spec.get("typed", {}) as Dictionary).get(stem, key))
			if Input.is_physical_key_pressed(key):
				out |= 1 << int(rows[stem][0])
	return out


# ── To the core ───────────────────────────────────────────────────────────────

func _deliver_joypad(pad: Dictionary) -> void:
	var btn := _with_turbo(int(pad["btn"]))
	if _spec.has("levers"):
		# A lever pulled in by a fingertip came as its bit.
		if (_cur_btn & (1 << _L2)) != 0:
			_l2 = 1.0
		if (_cur_btn & (1 << _R2)) != 0:
			_r2 = 1.0
	var analog := _spec.has("levers") or _spec.has("reel")
	if analog:
		# The bits are what a netplay port carries.
		btn = btn & ~((1 << _L2) | (1 << _R2)) | (int(_r2 > 0.5) << _R2) | (int(_spec.has("levers") and _l2 > 0.5) << _L2)
	if is_six_button_pad():
		btn = _with_mode(btn)
	if _spec.has("codes"):
		_send_keys(btn >> KEY_SHIFT)
	for bit: int in _spec.get("axes", {}):
		if (btn >> bit) & 1:
			pad[_spec["axes"][bit]] = int(ANALOG_SCALE)
	pad["btn"] = btn & RETROPAD
	last_sent = pad.duplicate()
	last_sent.merge({"l2": _l2, "r2": _r2, "keys": btn >> KEY_SHIFT})
	var lib: Variant = _connected_system.get_libretro_node()
	if analog and lib != null:
		lib.SetJoypadTriggers(_port_index, int(_l2 * ANALOG_SCALE), int(_r2 * ANALOG_SCALE))
	if _spec.get("ball", "") == "mouse" and ball_reads_as_ball():
		_deliver_ball(pad, lib)
		return
	if _spec.has("spinner"):
		_deliver_spinner(pad, lib)
		return
	super._deliver_joypad(pad)


## The Trak-Ball by its counts; over netplay, whose frames have none, by its speed.
func _deliver_ball(pad: Dictionary, lib: Variant) -> void:
	pad = _connected_system.filter_port_input(_port_index, pad)
	var step := Vector2i(_count)
	_count -= Vector2(step)
	last_sent["dx"] = step.x
	last_sent["dy"] = step.y
	if NetworkManager.netplay_route(_connected_system, _port_index, pad) or lib == null:
		return
	if step != Vector2i.ZERO:
		lib.SetMouseState(_port_index, step.x, step.y, 0)
	lib.SetJoypadState(_port_index, pad["btn"], 0, 0, 0, 0)


## The pad, and the spinner's pulses as the mouse gearcoleco reads one from, on port 1 only. Over netplay, whose frames
## have no mouse, the spinner does nothing.
func _deliver_spinner(pad: Dictionary, lib: Variant) -> void:
	pad = _connected_system.filter_port_input(_port_index, pad)
	var step := _pulses(get_process_delta_time())
	if NetworkManager.netplay_route(_connected_system, _port_index, pad) or lib == null:
		return
	if step != Vector2i.ZERO and _port_index == 0:
		last_sent["dx"] = mouse_for(step.x)
		last_sent["dy"] = mouse_for(step.y)
		lib.SetMouseState(0, last_sent["dx"], last_sent["dy"], 0)
	lib.SetJoypadState(_port_index, pad["btn"], pad["alx"], pad["aly"], pad["arx"], pad["ary"])


## The whole pulses due in this frame of the core's.
func _pulses(delta: float) -> Vector2i:
	_since += delta
	if _since < CORE_FRAME:
		return Vector2i.ZERO
	_since = fmod(_since, CORE_FRAME)
	var step := Vector2i(_count).clampi(-PULSES_MOST, PULSES_MOST)
	_count -= Vector2(step)
	return step


## The mouse counts that a game counts as this many pulses. Each read of the port takes a quarter of the count from the
## core, in whole numbers, and is a pulse while that is not nothing: the BIOS's scan makes two, then its interrupt
## routine one for each it counts.
static func mouse_for(pulses: int) -> int:
	if pulses == 0:
		return 0
	var need := 0
	for i in absi(pulses) + 2:
		var n := maxi(4, need)
		while n - n / 4 < need:
			n += 1
		need = n
	return need * signi(pulses)


## What gearcoleco's "Spinner Support" is with this in port 1, "" for nothing of its (ForcedCoreOptions.coleco_spinner).
func spinner_option() -> String:
	return str((_spec.get("spinner", {}) as Dictionary).get("core", ""))


func _tell_spinner(machine: RetroSystem) -> void:
	if _spec.has("spinner") and is_instance_valid(machine):
		machine.refresh_coleco_spinner.call_deferred()


func _with_turbo(btn: int) -> int:
	var hz := TURBO_HZ
	var speed := _slide_row("speed")
	if not speed.is_empty():
		hz = lerpf(SPEED_HZ.x, SPEED_HZ.y, float(switches.get(speed["node"], 0.5)))
	var off := fmod(Time.get_ticks_msec() * 0.001 * hz, 1.0) >= 0.5
	for row: Dictionary in _spec.get("slides", []):
		if not bool(switches.get(row["node"], false)):
			continue
		if row.has("turbo") and off:
			btn &= ~(1 << int(row["turbo"]))
		elif row.has("repeat") and not off:
			btn |= 1 << int(row["repeat"])
	return btn


## The core takes a pad's 2 or 6 from an option when it starts, and from a press of L2 while it runs.
func _with_mode(btn: int) -> int:
	var on: bool = _connected_system.is_powered_on
	if on and not _core_on:
		_core_six = six_buttons()
		_pulse = 0.0
	_core_on = on
	_pulse = maxf(0.0, _pulse - get_process_delta_time())
	if on and _pulse == 0.0 and _core_six != six_buttons():
		_core_six = not _core_six
		_pulse = PULSE * 2.0
	return btn | (int(_pulse > PULSE) << _L2)


func on_plugged_in(system: RetroSystem, port_index: int) -> void:
	super.on_plugged_in(system, port_index)
	_count = Vector2.ZERO
	_owed = 0.0
	_tell_spinner(system)
	_core_on = system.is_powered_on
	if _core_on:
		_core_six = str(system.core_option_values().get("pce_default_joypad_type_p%d" % (port_index + 1), "")).begins_with("6")


func on_unplugged() -> void:
	_send_keys(0)
	_tell_spinner(_connected_system)
	super.on_unplugged()


func _send_keys(keys: int) -> void:
	if not _spec.has("codes"):
		return
	var port := clampi(_port_index, 0, 1)
	if port != _keys_port and _keys_down != 0:
		_press_codes(_keys_down, 0)
		_keys_down = 0
	_keys_port = port
	if keys != _keys_down:
		_press_codes(_keys_down, keys)
		_keys_down = keys


func _press_codes(was: int, now: int) -> void:
	var codes: Array = _spec["codes"][_keys_port]
	for i in codes.size():
		var bit := 1 << i
		if (was ^ now) & bit != 0:
			_key(int(codes[i]), (now & bit) != 0)


## As the game's keyboards send one: through netplay's schedule when a session takes it, else on port 0.
func _key(code: int, down: bool) -> void:
	if not is_instance_valid(_connected_system) or NetworkManager.netplay_queue_key(_connected_system, code, down, code):
		return
	var lib: Variant = _connected_system.get_libretro_node()
	if lib != null:
		lib.SetKeyState(0, code, down, code)


# ── Moving parts ──────────────────────────────────────────────────────────────

func _animate(delta: float) -> void:
	if not _got_input:
		_map(_cur_btn, _cur_lstick, _cur_rstick)
	super._animate(delta)
	var weight := clampf(ANIM_LERP * delta, 0.0, 1.0)
	for row: Dictionary in _spec.get("handles", []):
		var h := _by_node.get(str(row["node"])) as ControlHandles.Handle
		if h != null:
			h.pose(_lean_r if row.get("to", "") == "right" else _lean, weight)
	if not _disk.is_empty():
		var stick: ControlHandles.Handle = _handles.handles[0]
		var up := stick.node.basis.y
		(_disk["node"] as Node3D).position = (_disk["rest"] as Vector3) + Vector3(up.x, 0.0, up.z) / maxf(up.y, 0.1) * float(_disk["under"])
	if not _throttle_part.is_empty():
		var turn := Basis(Vector3(0.9523, 0.0, -0.30517), deg_to_rad(-THROTTLE_DEG * _throttle))
		(_throttle_part["node"] as Node3D).basis = turn * (_throttle_part["rest"] as Basis)
	for lever in _levers:
		var pull := _l2 if lever["side"] == "L" else _r2
		var by := deg_to_rad(LEVER_DEG * pull) * (1.0 if lever["side"] == "L" else -1.0)
		(lever["node"] as Node3D).basis = Basis(Vector3.UP, by) * (lever["rest"] as Basis)


func _exit_tree() -> void:
	_send_keys(0)
	if _handles != null:
		_handles.release_all()
	if _locomotion_manager != null and is_instance_valid(_locomotion_manager):
		_locomotion_manager.clear_owner(_mover_block())
	super._exit_tree()
