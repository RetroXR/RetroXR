## ProgressRing — a small ring that fills with how far something has got.
##
## Drawn round whatever it is laid over (a rail button's glyph, a tile's
## corner): a dim track and an arc from twelve o'clock, clockwise. A job that
## cannot say how far it is shows a short arc going round. It takes no pointer
## and draws nothing at all when it has nothing to show.
class_name ProgressRing
extends Control

## How long one turn of the "cannot say how far" arc takes, in seconds.
const TURN_SECONDS := 1.4

## -1 shows nothing; 0..1 the ring filled that far.
var fraction := -1.0:
	set(value):
		if is_equal_approx(value, fraction):
			return
		fraction = value
		queue_redraw()
## Under way with no figure to show: an arc going round.
var unknown := false:
	set(value):
		if value == unknown:
			return
		unknown = value
		set_process(value)
		queue_redraw()
var thickness := 3.0
## How far outside its own rect the ring is drawn: laid over a glyph, it goes
## round the glyph.
var grow := 4.0
var fill := Color.WHITE
var track := Color(1, 1, 1, 0.15)

var _turn := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)


func _process(delta: float) -> void:
	_turn = fmod(_turn + delta / TURN_SECONDS, 1.0)
	queue_redraw()


## Show `how_far` (0..1), an arc going round for a negative one while `busy`,
## or nothing.
func show_progress(how_far: float, busy: bool) -> void:
	unknown = busy and how_far < 0.0
	fraction = clampf(how_far, 0.0, 1.0) if busy and how_far >= 0.0 else -1.0


func _draw() -> void:
	if fraction < 0.0 and not unknown:
		return
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.5 + grow
	draw_arc(center, radius, 0.0, TAU, 48, track, thickness, true)
	var from := -PI * 0.5
	if unknown:
		from += _turn * TAU
		draw_arc(center, radius, from, from + TAU * 0.25, 16, fill, thickness, true)
	elif fraction > 0.0:
		draw_arc(center, radius, from, from + TAU * fraction, 48, fill, thickness, true)
