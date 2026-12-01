## SpawnMenuActivityView — the menu's ACTIVITY page: everything going on in the
## background, with what can be done about it.
##
## Three groups, read from the Activity record (ActivityLog):
##   RUNNING          each job with its bar and figure, and Cancel where whoever
##                    started it gave one. More than ActivityLog.FOLD_PAST of one
##                    group are one row ("10 downloads"), opened to see them.
##   NEEDS ATTENTION  what failed, with why, Retry where there is one, Dismiss.
##                    Kept until retried or dismissed: a toast was gone in six
##                    seconds, seen or not.
##   FINISHED         what ended well this session; Clear finished empties it.
##
## A job that only MOVED is patched where it stands (its bar, its words); the
## rows are built again only when their SHAPE changes: a job began or ended, a
## group folded. A download says where it is many times a second, and building
## a list on each would be the main thread's whole frame.
class_name SpawnMenuActivityView
extends ScrollContainer

const TITLE_PT := 22
const DETAIL_PT := 17
const HEADER_PT := 16
const ROW_GAP := 6

var _log: ActivityLog = null
var _column: VBoxContainer = null
## Which rows stand, as text: the same again means nothing is built.
var _shape := ""
## key (a job's, or "fold:<group>") -> {bar, detail, figure, title}.
var _rows: Dictionary = {}
## Groups the player has opened out to their jobs, and jobs opened out to their
## parts (ActivityLog.set_parts), by job key.
var _opened: Dictionary = {}
var _owed := false


static func create(log: ActivityLog) -> SpawnMenuActivityView:
	var view := SpawnMenuActivityView.new()
	view._log = log
	view._build()
	return view


func _build() -> void:
	name = "ActivityView"
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	MenuStyle.fat_vscroll_bar(self)
	_column = MenuStyle.vbox(ROW_GAP)
	_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(_column)
	# Methods, never lambdas: the record outlives this page.
	_log.job_changed.connect(_on_job_changed)
	_log.job_removed.connect(_on_job_removed)
	visibility_changed.connect(_on_shown)
	_rebuild()


## Looked at: the failures are seen, and the button's badge goes back to plain.
func _on_shown() -> void:
	if is_visible_in_tree():
		_refresh()
		_log.mark_seen()


func _on_job_changed(_key: String) -> void:
	_refresh_soon()


func _on_job_removed(_key: String) -> void:
	_refresh_soon()


## Once a frame, however many jobs spoke in it; and not at all out of sight
## (the page is brought up to date when it is shown).
func _refresh_soon() -> void:
	if _owed or not is_visible_in_tree():
		return
	_owed = true
	_refresh.call_deferred()


func _refresh() -> void:
	_owed = false
	if _shape_now() != _shape:
		_rebuild()
	else:
		_patch()
	if is_visible_in_tree():
		_log.mark_seen()


## The rows as they should stand: the live ones (folded or not), then the
## failed, then the finished, newest first.
func _layout() -> Dictionary:
	var live: Array = []
	for row: Dictionary in _log.live_rows():
		if bool(row.get("folded", false)) and _opened.has(row["group"]):
			live.append(row)
			for job: Dictionary in row["jobs"]:
				live.append(job)
				live.append_array(_part_rows(job))
		else:
			live.append(row)
			if not bool(row.get("folded", false)):
				live.append_array(_part_rows(row))
	var failed: Array = []
	var finished: Array = []
	for job: Dictionary in _log.jobs():
		match int(job["state"]):
			ActivityLog.State.FAILED:
				failed.push_front(job)
			ActivityLog.State.DONE:
				finished.push_front(job)
	return {"live": live, "failed": failed, "finished": finished}


## A job's parts as rows under it, while the player has it opened out.
func _part_rows(job: Dictionary) -> Array:
	var key := str(job["key"])
	if not _opened.has("job:" + key):
		return []
	var rows: Array = []
	for i in (job.get("parts", []) as Array).size():
		rows.append({"part": true, "key": "part:%s:%d" % [key, i], "job": key, "index": i})
	return rows


static func _row_key(row: Dictionary) -> String:
	return "fold:" + str(row["group"]) if bool(row.get("folded", false)) else str(row["key"])


func _shape_now() -> String:
	var layout := _layout()
	var parts: PackedStringArray = []
	for part: String in ["live", "failed", "finished"]:
		parts.append(part)
		for row: Dictionary in layout[part]:
			# A job that came to have parts (or lost them) gains or loses its Details.
			var has_parts := not (row.get("parts", []) as Array).is_empty()
			parts.append("%s:%s%s" % [_row_key(row), row.get("state", row.get("total", "")), "+p" if has_parts else ""])
	return "|".join(parts)


func _rebuild() -> void:
	_shape = _shape_now()
	_rows.clear()
	for child: Node in _column.get_children():
		_column.remove_child(child)
		child.queue_free()
	var layout := _layout()
	var live: Array = layout["live"]
	var failed: Array = layout["failed"]
	var finished: Array = layout["finished"]
	if live.is_empty() and failed.is_empty() and finished.is_empty():
		var empty := MenuStyle.label("Nothing is running in the background.\nDownloads, RomM syncs and scraping show here, "
			+ "with what finished and what failed.", DETAIL_PT, MenuTheme.color(&"text_dim"))
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.custom_minimum_size.x = 1
		_column.add_child(empty)
		return
	if not live.is_empty():
		# Jobs, not the parts opened out under them.
		_header("RUNNING", live.filter(func(r: Dictionary) -> bool: return not bool(r.get("part", false))).size())
		for row: Dictionary in live:
			if bool(row.get("part", false)):
				_column.add_child(_part_row(row))
			else:
				_column.add_child(_fold_row(row) if bool(row.get("folded", false)) else _job_row(row))
	if not failed.is_empty():
		_header("NEEDS ATTENTION", failed.size())
		for job: Dictionary in failed:
			_column.add_child(_job_row(job))
	if not finished.is_empty():
		var clear := _header("FINISHED", finished.size())
		var btn := _action("Clear finished", &"QuietButton")
		btn.pressed.connect(_log.clear_finished)
		clear.add_child(btn)
		for job: Dictionary in finished:
			_column.add_child(_job_row(job))
	_patch()


func _header(text: String, count: int) -> HBoxContainer:
	var row := MenuStyle.hbox(8)
	row.custom_minimum_size.y = 40
	var label := MenuStyle.label("%s (%d)" % [text, count], HEADER_PT, MenuTheme.color(&"text_dim"))
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	label.size_flags_vertical = Control.SIZE_FILL
	row.add_child(label)
	_column.add_child(row)
	return row


## The glyph and color a job is shown with, by its kind and state.
static func job_look(job: Dictionary) -> Array:
	match int(job.get("state", ActivityLog.State.RUNNING)):
		ActivityLog.State.FAILED:
			return [MenuIcons.ERROR, MenuTheme.color(&"bad")]
		ActivityLog.State.DONE:
			return [MenuIcons.CHECK, MenuTheme.color(&"ok_text")]
		ActivityLog.State.QUEUED:
			return [MenuIcons.PAUSED, MenuTheme.color(&"pending")]
	var glyph := MenuIcons.BUSY
	match str(job.get("kind", "")):
		"sync":
			glyph = MenuIcons.RETRY
		"scrape":
			glyph = MenuIcons.SCRAPE
		"upload":
			glyph = MenuIcons.UPLOAD
	return [glyph, MenuTheme.color(&"download")]


func _action(text: String, variation: StringName) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.theme_type_variation = variation
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", DETAIL_PT)
	btn.custom_minimum_size = Vector2(96, 44)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return btn


## The frame every row shares: a glyph, a title over a detail line, a figure at
## the right, then its buttons; a bar under them. Returns {panel, buttons, ...}.
func _frame(key: String, glyph: int, tint: Color, indent: bool) -> Dictionary:
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"Group"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 44 if indent else 14)
	pad.add_theme_constant_override("margin_right", 12)
	pad.add_theme_constant_override("margin_top", 8)
	pad.add_theme_constant_override("margin_bottom", 8)
	panel.add_child(pad)
	var column := MenuStyle.vbox(6)
	pad.add_child(column)
	var row := MenuStyle.hbox(12)
	column.add_child(row)
	var icon := Label.new()
	icon.text = String.chr(glyph)
	icon.add_theme_font_override("font", MenuIcons.symbols())
	icon.add_theme_font_size_override("font_size", 26)
	icon.add_theme_color_override("font_color", tint)
	icon.custom_minimum_size.x = 34
	icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var words := MenuStyle.vbox(0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	var title := MenuStyle.label("", TITLE_PT, MenuTheme.color(&"text"))
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.clip_text = true
	words.add_child(title)
	var detail := MenuStyle.label("", DETAIL_PT, MenuTheme.color(&"text_dim"))
	detail.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	detail.clip_text = true
	words.add_child(detail)
	var figure := MenuStyle.label("", TITLE_PT, MenuTheme.color(&"text_soft"))
	figure.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(figure)
	var buttons := MenuStyle.hbox(6)
	row.add_child(buttons)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = 6
	bar.max_value = 1.0
	bar.step = 0.001
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(bar)
	_rows[key] = {"bar": bar, "detail": detail, "figure": figure, "title": title}
	return {"panel": panel, "buttons": buttons}


func _job_row(job: Dictionary) -> Control:
	var key := str(job["key"])
	var look := job_look(job)
	var live := ActivityLog.is_live(job)
	# One of a group that is opened out stands in from its group's row.
	var indent := live and _opened.has(job["group"]) and _folds(str(job["group"]))
	var made := _frame(key, int(look[0]), look[1] as Color, indent)
	var buttons := made["buttons"] as HBoxContainer
	var state := int(job["state"])
	# A job made of parts opens out to them (a scrape: each game and its files).
	if live and (not (job.get("parts", []) as Array).is_empty() or _opened.has("job:" + key)):
		var open := _action("Hide" if _opened.has("job:" + key) else "Details", &"QuietButton")
		open.pressed.connect(_toggle_group.bind("job:" + key))
		buttons.add_child(open)
	if live and (job["cancel"] as Callable).is_valid():
		var cancel := _action("Cancel", &"QuietButton")
		cancel.pressed.connect(_log.press.bind(key, "cancel"))
		buttons.add_child(cancel)
	if state == ActivityLog.State.FAILED:
		if (job["retry"] as Callable).is_valid():
			var retry := _action("Retry", &"InfoButton")
			retry.pressed.connect(_log.press.bind(key, "retry"))
			buttons.add_child(retry)
		var dismiss := _action("Dismiss", &"QuietButton")
		dismiss.pressed.connect(_log.dismiss.bind(key))
		buttons.add_child(dismiss)
	if state == ActivityLog.State.DONE and (job["open"] as Callable).is_valid():
		var show := _action("Show", &"QuietButton")
		show.pressed.connect(_log.press.bind(key, "open"))
		buttons.add_child(show)
	return made["panel"] as Control


## One part of an opened job: indented under it, a smaller glyph, its own bar.
func _part_row(row: Dictionary) -> Control:
	return _frame(str(row["key"]), MenuIcons.BUSY, MenuTheme.color(&"text_dim"), true)["panel"] as Control


func _folds(group: String) -> bool:
	for row: Dictionary in _log.live_rows():
		if bool(row.get("folded", false)) and str(row["group"]) == group:
			return true
	return false


func _fold_row(row: Dictionary) -> Control:
	var group := str(row["group"])
	var made := _frame("fold:" + group, MenuIcons.BUSY, MenuTheme.color(&"download"), false)
	var buttons := made["buttons"] as HBoxContainer
	var open := _action("Hide" if _opened.has(group) else "Show all", &"QuietButton")
	open.pressed.connect(_toggle_group.bind(group))
	buttons.add_child(open)
	var cancel := _action("Cancel all", &"QuietButton")
	cancel.pressed.connect(_cancel_group.bind(group))
	buttons.add_child(cancel)
	return made["panel"] as Control


func _toggle_group(group: String) -> void:
	if _opened.has(group):
		_opened.erase(group)
	else:
		_opened[group] = true
	_refresh()


## Every live job of `group` that can be stopped, stopped. Over a copy: each
## cancel takes its job off the record as it goes.
func _cancel_group(group: String) -> void:
	var keys: Array = []
	for job: Dictionary in _log.jobs():
		if ActivityLog.is_live(job) and str(job["group"]) == group:
			keys.append(str(job["key"]))
	print("[Activity] cancel all pressed on %s: %d job(s)" % [group, keys.size()])
	for key: String in keys:
		_log.press(key, "cancel")


## Write each standing row's words and bar from the record.
func _patch() -> void:
	for row: Dictionary in _log.live_rows():
		if not bool(row.get("folded", false)):
			continue
		var held: Dictionary = _rows.get("fold:" + str(row["group"]), {})
		if held.is_empty():
			continue
		var members: Array = row["jobs"]
		var waiting := members.filter(func(j: Dictionary) -> bool: return int(j["state"]) == ActivityLog.State.QUEUED).size()
		(held["title"] as Label).text = "%d %s" % [int(row["total"]), ActivityLog.KIND_WORDS.get(str(row["kind"]), "jobs")]
		(held["detail"] as Label).text = "%s%s" % [str(row["current"]),
			("  ·  %d waiting" % waiting) if waiting > 0 else ""]
		_set_bar(held, float(row["progress"]), true)
		(held["figure"] as Label).text = "%d%%" % roundi(float(row["progress"]) * 100.0) if float(row["progress"]) >= 0.0 else ""
	for job: Dictionary in _log.jobs():
		var held: Dictionary = _rows.get(str(job["key"]), {})
		if held.is_empty():
			continue
		(held["title"] as Label).text = str(job["title"])
		(held["detail"] as Label).text = str(job["detail"])
		(held["detail"] as Label).visible = not str(job["detail"]).is_empty()
		var live := ActivityLog.is_live(job)
		_patch_parts(job)
		var figure := str(job["figure"])
		if figure.is_empty() and live and float(job["progress"]) >= 0.0 and int(job["state"]) == ActivityLog.State.RUNNING:
			figure = "%d%%" % roundi(float(job["progress"]) * 100.0)
		(held["figure"] as Label).text = figure
		_set_bar(held, float(job["progress"]), live and int(job["state"]) == ActivityLog.State.RUNNING)


func _patch_parts(job: Dictionary) -> void:
	var parts: Array = job.get("parts", [])
	for i in parts.size():
		var held: Dictionary = _rows.get("part:%s:%d" % [job["key"], i], {})
		if held.is_empty():
			continue
		var part: Dictionary = parts[i]
		(held["title"] as Label).text = str(part.get("title", ""))
		(held["detail"] as Label).text = str(part.get("detail", ""))
		(held["detail"] as Label).visible = not str(part.get("detail", "")).is_empty()
		(held["figure"] as Label).text = str(part.get("figure", ""))
		var how_far := float(part.get("progress", -1.0))
		_set_bar(held, how_far, how_far >= 0.0)


func _set_bar(held: Dictionary, how_far: float, shown: bool) -> void:
	var bar := held["bar"] as ProgressBar
	bar.visible = shown
	bar.value = clampf(how_far, 0.0, 1.0) if how_far >= 0.0 else 0.0
