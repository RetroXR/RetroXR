## PreCoreScreen — a picture a machine shows BEFORE its core starts: lines of text on a black screen, typed out, then held.
##
## The PC's POST (PcPost): RetroSystem.power_on runs it between the checks and the start of the core, and get_video_texture()
## hands this screen's texture to every set that is sent the machine's picture until it is done. It draws through its own
## SubViewport, redrawn ONLY when a line is added (UPDATE_ONCE, never UPDATE_ALWAYS: a headless run hangs on that), in DejaVu Sans
## Mono, white on black, 80 columns by 25 rows.
class_name PreCoreScreen
extends Node

signal finished

## The startup menu's own page (docs/dev/pc.md, "The startup menu"): after the typed lines a screen of its own asks which way the machine
## starts, and waits for a number, Up/Down + Enter, or the timer, whose end is the default choice.
const MENU_TITLE := "RetroXR Startup Menu"
const MENU_RULE := "===================================="
const MENU_TIMEOUT := 30.0
const MENU_MAX_ITEMS := 9
## Libretro key codes (RetroKeyboard.RK): the digits are ASCII, the keypad's 1-9 are 257-265.
const _KEY_RETURN := 13
const _KEY_KP_ENTER := 271
const _KEY_UP := 273
const _KEY_DOWN := 274
const _KEY_ONE := 49
const _KEY_KP_ONE := 257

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
# the startup menu: intro lines, the items, the default, the time it waits, and where it is now
var _menu_intro: Array[String] = []
var _menu_items: Array[String] = []
var _menu_default := 0
var _menu_timeout := MENU_TIMEOUT
var _menu_open := false
var _menu_sel := 0
var _menu_left := 0.0
var _choice := -1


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


## Ask a question once the typed lines are held: `intro` says what the machine found, `items` are the ways to go on (at most nine: they
## are picked by number), `default_index` is taken when `timeout` seconds pass with no answer. Call right after start(); `finished` then comes
## when it is answered, and choice() says which (-1: the machine was switched off meanwhile).
func start_menu(intro: Array[String], items: Array[String], default_index: int, timeout := MENU_TIMEOUT) -> void:
	_menu_intro = intro.duplicate()
	_menu_items = items.slice(0, MENU_MAX_ITEMS)
	if items.size() > MENU_MAX_ITEMS:
		push_warning("[PreCoreScreen] the startup menu offers %d of %d ways to start: the rest are not listed" % [_menu_items.size(), items.size()])
	_menu_default = clampi(default_index, 0, maxi(_menu_items.size() - 1, 0))
	_menu_timeout = maxf(timeout, 1.0)
	_menu_open = false
	_menu_sel = _menu_default
	_choice = -1
	print("[PreCoreScreen] a startup menu follows: %d items, default %d, %.0f s" % [_menu_items.size(), _menu_default + 1, _menu_timeout])


func menu_open() -> bool:
	return _menu_open and not _done


## Which item was taken (0-based), -1 while it is not answered or after a switch-off.
func choice() -> int:
	return _choice


func menu_selected() -> int:
	return _menu_sel


func menu_seconds_left() -> int:
	return int(ceil(_menu_left))


## The page the menu draws, one row each (the item rows start at menu_first_item_row()).
func menu_rows() -> Array[String]:
	var rows: Array[String] = [MENU_TITLE, MENU_RULE, ""]
	for line in _menu_intro:
		rows.append(line)
	rows.append("What do you want to do?")
	rows.append("")
	for i in _menu_items.size():
		rows.append("   %d. %s" % [i + 1, _menu_items[i]])
	rows.append("")
	rows.append("Enter a choice: %d" % (_menu_sel + 1))
	rows.append("")
	rows.append("Up/Down and Enter, or a number. Time remaining: %d s" % menu_seconds_left())
	return rows


func menu_first_item_row() -> int:
	return 3 + _menu_intro.size() + 2


## One key of the machine's own keyboard (libretro code, pressed): a number takes that item, Up/Down move, Enter takes the marked one.
## True when the menu used it.
func menu_key(code: int) -> bool:
	if not menu_open():
		return false
	if code >= _KEY_ONE and code < _KEY_ONE + _menu_items.size():
		_pick(code - _KEY_ONE)
	elif code >= _KEY_KP_ONE and code < _KEY_KP_ONE + _menu_items.size():
		_pick(code - _KEY_KP_ONE)
	elif code == _KEY_UP:
		menu_move(-1)
	elif code == _KEY_DOWN:
		menu_move(1)
	elif code == _KEY_RETURN or code == _KEY_KP_ENTER:
		_pick(_menu_sel)
	else:
		return false
	return true


func menu_move(step: int) -> void:
	if not menu_open():
		return
	_menu_sel = posmod(_menu_sel + step, _menu_items.size())
	_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not menu_open() or not event.is_pressed() or event is InputEventKey and (event as InputEventKey).echo:
		return
	if event.is_action_pressed("ui_up"):
		menu_move(-1)
	elif event.is_action_pressed("ui_down"):
		menu_move(1)
	elif event.is_action_pressed("ui_accept"):
		_pick(_menu_sel)
	else:
		return
	get_viewport().set_input_as_handled()


func _pick(index: int) -> void:
	if _done:
		return
	_menu_sel = clampi(index, 0, _menu_items.size() - 1)
	_choice = _menu_sel
	print("[PreCoreScreen] startup menu: item %d taken (%s), %.0f s were left" % [_choice + 1, _menu_items[_choice], _menu_left])
	_redraw()
	_complete()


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
	_menu_open = false
	_choice = -1
	_redraw()
	_complete()


func _process(delta: float) -> void:
	if _done:
		return
	_elapsed += delta
	if _menu_open:
		var before := menu_seconds_left()
		_menu_left -= delta
		if _menu_left <= 0.0:
			print("[PreCoreScreen] startup menu: nobody answered, item %d is taken" % (_menu_default + 1))
			_pick(_menu_default)
		elif menu_seconds_left() != before:
			_redraw()
		return
	var want := mini(_lines.size(), int(_elapsed / _step) + 1)
	if want != _shown:
		_shown = want
		_redraw()
	if _hold >= 0.0 and _shown >= _lines.size() and _elapsed >= float(_lines.size()) * _step + _hold:
		if not _menu_items.is_empty():
			_menu_open = true
			_menu_left = _menu_timeout
			print("[PreCoreScreen] the startup menu is up (%d items)" % _menu_items.size())
			_redraw()
			return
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
	if _menu_open:
		_draw_menu()
		return
	if _logo != null:
		_canvas.draw_texture_rect(_logo, logo_rect(), false)
	var all := display_rows()
	var rows := (SIZE.y - TOP_MARGIN) / LINE_HEIGHT
	var first := maxi(0, all.size() - rows)
	for i in range(first, all.size()):
		var y := float(TOP_MARGIN + (i - first) * LINE_HEIGHT) + float(FONT_SIZE) * 0.85
		_canvas.draw_string(_font, Vector2(8, y), all[i], HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, Color(0.86, 0.86, 0.86))


func _draw_menu() -> void:
	var rows := menu_rows()
	var marked := menu_first_item_row() + _menu_sel
	for i in rows.size():
		var y := float(TOP_MARGIN + i * LINE_HEIGHT)
		var color := Color(0.86, 0.86, 0.86)
		if i == marked:
			_canvas.draw_rect(Rect2(Vector2(4, y), Vector2(float(SIZE.x) - 8.0, float(LINE_HEIGHT))), Color(0.86, 0.86, 0.86))
			color = Color.BLACK
		_canvas.draw_string(_font, Vector2(8, y + float(FONT_SIZE) * 0.85), rows[i], HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, color)
