## What R.O.B. makes of the screen, one emulated frame at a time.
##
## The game talks to R.O.B. through the picture: one bit per vertical sync, a
## black screen a 0 and a bright one a 1 (the official games flash $2A green).
## A command is 13 bits, 0 0 0 1 0 1 w 1 x 1 y 1 z, and wxyz says what to do
## (nesdev wiki "R.O.B."). Fed each frame's mean brightness (libretro-godot's
## FrameLuma, 0..1, negative = not read), feed() answers a command the frame
## one completes, else NONE.
class_name RobDecoder
extends RefCounted

enum { NONE = -1, UP1, UP2, DOWN1, DOWN2, LEFT, RIGHT, CLOSE, OPEN, LED_ON, RESET }

## wxyz -> command (nesdev wiki R.O.B.; the other six do nothing).
const NIBBLES := {
	0b0101: UP2, 0b1100: UP1, 0b0010: DOWN1, 0b1101: DOWN2,
	0b0100: LEFT, 0b1000: RIGHT, 0b0110: CLOSE, 0b1010: OPEN,
	0b1001: LED_ON, 0b0001: RESET,
}
const NAMES := ["up1", "up2", "down1", "down2", "left", "right", "close", "open", "led_on", "reset"]

## A 0 is a BLACK screen, a 1 any lit one. Measured on fceumm (rob_flash_probe,
## docs/dev/rob.md): Gyromite blanks the screen for a command's 13 frames, each 0
## pure black (mean luma 0.00) and each 1 its $2A green (0.64), between ordinary
## screens (0.17); its TEST mode's aiming stream alternates black with a dim
## 0.13. So no single brightness splits a 1 from a 0: black does. Gameplay never
## shows the three black frames a command starts with, so it cannot fake one.
const BLACK_MAX := 0.03
const LIT_MIN := 0.08
## The fixed bits: 0 0 0 1 0 1 _ 1 _ 1 _ 1 _, oldest first.
const FRAME_BITS := 13

var _bits := 0
var _count := 0
## How many 0/1 changes the last frames held: a steady 25-30 Hz stream is the
## games' "aim me" signal, which makes the LED blink.
var _last_bit := 0
var _edges: Array[int] = []
var _frame := 0


static func command_name(c: int) -> String:
	return NAMES[c] if c >= 0 and c < NAMES.size() else "none"


func reset() -> void:
	_bits = 0
	_count = 0
	_edges.clear()
	_frame = 0


func feed(luma: float) -> int:
	_frame += 1
	# Unread (negative) and the band between hold the last bit.
	var bit := _last_bit
	if luma >= 0.0 and luma <= BLACK_MAX:
		bit = 0
	elif luma >= LIT_MIN:
		bit = 1
	if bit != _last_bit:
		_edges.append(_frame)
	_last_bit = bit
	while not _edges.is_empty() and _edges[0] < _frame - 30:
		_edges.pop_front()
	_bits = ((_bits << 1) | bit) & ((1 << FRAME_BITS) - 1)
	_count = mini(_count + 1, FRAME_BITS)
	if _count < FRAME_BITS:
		return NONE
	var c := decode_frame(_bits)
	if c != NONE:
		# A frame is used once: the next command starts from nothing.
		_bits = 0
		_count = 0
	return c


## The command in a 13-bit frame (oldest bit highest), or NONE.
static func decode_frame(bits: int) -> int:
	# Fixed: 000101 at the top, a 1 at bit positions 8, 10 and 12 (1-based from
	# the oldest), i.e. bits 5, 3 and 1 from the newest (0-based).
	if (bits >> 7) != 0b000101:
		return NONE
	if (bits >> 5) & 1 != 1 or (bits >> 3) & 1 != 1 or (bits >> 1) & 1 != 1:
		return NONE
	var w := (bits >> 6) & 1
	var x := (bits >> 4) & 1
	var y := (bits >> 2) & 1
	var z := bits & 1
	return int(NIBBLES.get((w << 3) | (x << 2) | (y << 1) | z, NONE))


## True while the screen flashes steadily (at least 20 light/dark changes in the
## last 30 frames): the games' signal for aiming R.O.B.'s head.
func is_aim_stream() -> bool:
	return _edges.size() >= 20
