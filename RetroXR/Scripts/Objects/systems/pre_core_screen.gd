## PreCoreScreen — a picture a machine shows BEFORE its core starts: lines of text on a black screen, typed out, then held.
##
## The PC's POST (PcPost): RetroSystem.power_on runs it between the checks and the start of the core, and get_video_texture()
## hands this screen's texture to every set that is sent the machine's picture until it is done. It draws through its own
## SubViewport, redrawn ONLY when a line is added (UPDATE_ONCE, never UPDATE_ALWAYS: a headless run hangs on that), in DejaVu Sans
## Mono, white on black, 80 columns by 25 rows.
class_name PreCoreScreen
extends Node

signal finished

const SIZE := Vector2i(640, 400)
const FONT_PATH := "res://fonts/DejaVuSansMono.ttf"
const FONT_SIZE := 16
const LINE_HEIGHT := 16
## RetroXR's own take on the green-PC logo the BIOSes of the period drew in the top right corner (an arc, a star, "Retro", "PAST LOSS PREVENTER").
const LOGO_PATH := "res://Textures/pc/retro_logo.png"
const LOGO_WIDTH := 100.0
const LOGO_MARGIN := 8.0
## A set's picture loses a little of its top and sides: the text starts this far down, and the logo with it.
const TOP_MARGIN := 18
## Columns a line may take before it is wrapped onto the next (DejaVu Sans Mono 16 is ~9.6 px wide: 62 columns + the 8 px margin fit 640).
const COLUMNS := 62

var _lines: Array[String] = []
var _shown := 0
var _step := 0.12
var _hold := 1.2
var _elapsed := 0.0
var _done := false
var _viewport: SubViewport
var _canvas: Control
var _font: Font
var _logo: Texture2D


## Begin: `lines` appear one every `step` seconds, then the screen is held `hold` seconds and `finished` is emitted.
## A negative `hold` holds it for ever: it ends only through finish_now() (the machine switched off).
func start(lines: Array[String], step: float, hold: float) -> void:
	_lines = lines.duplicate()
	_step = maxf(step, 0.001)
	_hold = hold if hold < 0.0 else maxf(hold, 0.0)
	_shown = 0
	_elapsed = 0.0
	_done = false
	if _viewport == null:
		_build()
	print("[PreCoreScreen] start: %d lines, %.2f s a line, held %.1f s" % [_lines.size(), _step, _hold])
	_redraw()
	set_process(true)


func texture() -> Texture2D:
	return _viewport.get_texture() if _viewport != null else null


func lines_shown() -> int:
	return _shown


func line_count() -> int:
	return _lines.size()


func shown_lines() -> Array[String]:
	return _lines.slice(0, _shown)


func is_done() -> bool:
	return _done


## Go straight to the end (the machine was switched off or the player does not want to wait): the text is complete and held no longer.
func finish_now() -> void:
	if _done:
		return
	_shown = _lines.size()
	_redraw()
	_complete()


func _process(delta: float) -> void:
	if _done:
		return
	_elapsed += delta
	var want := mini(_lines.size(), int(_elapsed / _step) + 1)
	if want != _shown:
		_shown = want
		_redraw()
	if _hold >= 0.0 and _shown >= _lines.size() and _elapsed >= float(_lines.size()) * _step + _hold:
		_complete()


func _complete() -> void:
	_done = true
	set_process(false)
	print("[PreCoreScreen] done (%d lines)" % _shown)
	finished.emit()


func _build() -> void:
	_font = load(FONT_PATH) as Font
	if _font == null:
		push_warning("[PreCoreScreen] %s did not load: the fallback font draws the text" % FONT_PATH)
		_font = ThemeDB.fallback_font
	_logo = load(LOGO_PATH) as Texture2D
	if _logo == null:
		push_warning("[PreCoreScreen] %s did not load: the screen has no logo" % LOGO_PATH)
	_viewport = SubViewport.new()
	_viewport.name = "PostViewport"
	_viewport.size = SIZE
	_viewport.disable_3d = true
	_viewport.transparent_bg = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_viewport)
	_canvas = Control.new()
	_canvas.name = "Canvas"
	_canvas.size = Vector2(SIZE)
	_canvas.draw.connect(_on_draw)
	_viewport.add_child(_canvas)


func _redraw() -> void:
	if _canvas == null:
		return
	_canvas.queue_redraw()
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


## Where the logo is drawn: the top right corner, `LOGO_MARGIN` in (an empty rect if the picture did not load).
func logo_rect() -> Rect2:
	if _logo == null:
		return Rect2()
	var h := LOGO_WIDTH * float(_logo.get_height()) / float(_logo.get_width())
	return Rect2(Vector2(float(SIZE.x) - LOGO_MARGIN - LOGO_WIDTH, float(TOP_MARGIN)), Vector2(LOGO_WIDTH, h))


## One line broken at spaces into pieces of at most `columns` characters (a word longer than a row is cut). An empty line stays one row.
static func wrap_line(text: String, columns := COLUMNS) -> Array[String]:
	var out: Array[String] = []
	var rest := text
	while rest.length() > columns:
		var cut := rest.rfind(" ", columns)
		if cut <= 0:
			cut = columns
		out.append(rest.substr(0, cut).rstrip(" "))
		rest = rest.substr(cut).lstrip(" ")
	out.append(rest)
	return out


## The rows the shown lines take once wrapped.
func display_rows() -> Array[String]:
	var rows: Array[String] = []
	for i in _shown:
		rows.append_array(wrap_line(_lines[i]))
	return rows


func _on_draw() -> void:
	_canvas.draw_rect(Rect2(Vector2.ZERO, Vector2(SIZE)), Color.BLACK)
	if _logo != null:
		_canvas.draw_texture_rect(_logo, logo_rect(), false)
	var all := display_rows()
	var rows := (SIZE.y - TOP_MARGIN) / LINE_HEIGHT
	var first := maxi(0, all.size() - rows)
	for i in range(first, all.size()):
		var y := float(TOP_MARGIN + (i - first) * LINE_HEIGHT) + float(FONT_SIZE) * 0.85
		_canvas.draw_string(_font, Vector2(8, y), all[i], HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, Color(0.86, 0.86, 0.86))
