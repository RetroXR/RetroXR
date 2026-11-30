## MenuStatusLine — what is going on, said in the menu's own bottom edge.
##
## One line, always in the same place and always the same height, under the page:
##   - while background jobs run (Activity), their summary ("3 downloads · 42%
##     Scraping · 12 / 40") and a hairline along the bottom that fills with them;
##   - a note (Activity.note) in its tone's color for its few seconds, then the
##     summary again;
##   - nothing at all when there is nothing to say.
## It is part of the menu's frame, not a quad in front of it: it covers no page
## and is not gone before it is read, and pressing it opens the Activity page,
## where every job is with its cancel and retry.
##
## It hears the Activity record's signals and redraws on those alone; it has a
## _process only while a note with a time is up, to take it down.
class_name MenuStatusLine
extends Button

const HEIGHT := 34
const TEXT_PT := 17
const GLYPH_PT := 18
const HAIRLINE := 3.0

## Asked for when it is pressed: the menu shows the Activity page.
signal open_requested

var _log: ActivityLog = null
var _icon: Label = null
var _text: Label = null
var _count: Label = null
## What the hairline shows: -1 nothing, else 0..1.
var _fraction := -1.0
var _fill := Color.WHITE


## The glyph and color a note's tone is said with.
static func tone_look(tone: int) -> Array:
	match tone:
		ActivityLog.Tone.BUSY:
			return [MenuIcons.BUSY, MenuTheme.color(&"download")]
		ActivityLog.Tone.DONE:
			return [MenuIcons.CHECK, MenuTheme.color(&"ok_text")]
		ActivityLog.Tone.WARN:
			return [MenuIcons.ERROR, MenuTheme.color(&"warn")]
		ActivityLog.Tone.FAILED:
			return [MenuIcons.ERROR, MenuTheme.color(&"bad")]
	return [MenuIcons.DOT, MenuTheme.color(&"text_soft")]


func _init() -> void:
	name = "StatusLine"
	flat = true
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(0, HEIGHT)
	clip_contents = true
	tooltip_text = "What is running in the background. Press for the Activity page."
	# No fill of its own in any state: it is a line in the frame, not a button on it.
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_bottom = -HAIRLINE - 2.0
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	_icon = Label.new()
	_icon.add_theme_font_override("font", MenuIcons.symbols())
	_icon.add_theme_font_size_override("font_size", GLYPH_PT)
	_icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_icon)
	_text = Label.new()
	_text.add_theme_font_size_override("font_size", TEXT_PT)
	_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_text.clip_text = true
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_text)
	# Failures nobody has looked at yet, at the right, while the line says
	# something else.
	_count = Label.new()
	_count.add_theme_font_size_override("font_size", TEXT_PT)
	_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_count)
	pressed.connect(func() -> void: open_requested.emit())
	set_process(false)


## Show `log` (the Activity autoload; a suite gives its own).
func watch(log: ActivityLog) -> void:
	_log = log
	# Methods, never lambdas: the record outlives this line (the menu is built
	# again on a theme change), and a method's connection goes with its object.
	log.summary_changed.connect(refresh)
	log.noted.connect(_on_noted)
	log.note_cleared.connect(_on_note_cleared)
	refresh()


func _on_noted(_note: Dictionary) -> void:
	refresh()


func _on_note_cleared(_key: String) -> void:
	refresh()


func _process(_delta: float) -> void:
	# Only while a note with a time is up: to see it out.
	if _log == null or _log.current_note().is_empty():
		refresh()


## What the line says now: `{text, glyph, color, fraction, failures}`.
func said() -> Dictionary:
	if _log == null:
		return {"text": "", "glyph": 0, "color": Color.WHITE, "fraction": -1.0, "failures": 0}
	var now := _log.summary()
	var note := _log.current_note()
	var failures := int(now["unseen"])
	if not note.is_empty():
		var look := tone_look(int(note["tone"]))
		return {"text": str(note["text"]), "glyph": int(look[0]), "color": look[1] as Color,
			"fraction": float(now["progress"]) if int(now["live"]) > 0 else -1.0, "failures": failures}
	if int(now["live"]) > 0:
		return {"text": str(now["text"]), "glyph": MenuIcons.BUSY, "color": MenuTheme.color(&"text_soft"),
			"fraction": float(now["progress"]), "failures": failures}
	if failures > 0:
		return {"text": "%d failed. Press to see what." % failures if failures > 1 else "1 failed. Press to see what.",
			"glyph": MenuIcons.ERROR, "color": MenuTheme.color(&"bad"), "fraction": -1.0, "failures": 0}
	return {"text": "", "glyph": 0, "color": MenuTheme.color(&"text_soft"), "fraction": -1.0, "failures": 0}


func refresh() -> void:
	var now := said()
	var color: Color = now["color"]
	_text.text = str(now["text"])
	_text.add_theme_color_override("font_color", color)
	_icon.text = String.chr(int(now["glyph"])) if int(now["glyph"]) != 0 else ""
	_icon.add_theme_color_override("font_color", color)
	var failures := int(now["failures"])
	_count.text = "%s %d failed" % [String.chr(MenuIcons.ERROR), failures] if failures > 0 else ""
	_count.add_theme_font_override("font", MenuIcons.symbols())
	_count.add_theme_color_override("font_color", MenuTheme.color(&"bad"))
	_fraction = float(now["fraction"])
	_fill = MenuTheme.color(&"progress_fill")
	# A note with a time needs taking down when it is up.
	var note := _log.current_note() if _log != null else {}
	set_process(not note.is_empty() and int(note["until_ms"]) > 0)
	queue_redraw()


func _draw() -> void:
	if _log == null or int(_log.summary()["live"]) == 0:
		return
	var track := Rect2(0.0, size.y - HAIRLINE, size.x, HAIRLINE)
	draw_rect(track, MenuTheme.color(&"progress_track"))
	if _fraction >= 0.0:
		draw_rect(Rect2(track.position, Vector2(track.size.x * clampf(_fraction, 0.0, 1.0), HAIRLINE)), _fill)
