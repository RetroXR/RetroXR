## VirtualRowList — a scrolling list whose cost is O(visible rows), not O(rows).
##
## The existing ROM list builds one HBoxContainer per ROM (spawn_menu.gd
## _populate_cartridges_detail). That is fine for 30 NES files and fatal for a
## server library of 10k+. This keeps a small pool of row Controls, repositions
## them as the view scrolls, and re-binds their contents — so 100,000 rows cost
## the same as 20.
##
## Place it as the direct child of a ScrollContainer:
##
##   var list := VirtualRowList.new()
##   list.row_height = 100
##   list.set_row_builder(func() -> Control: return _make_blank_row())
##   list.set_row_binder(func(row: Control, i: int) -> void: _fill_row(row, i))
##   scroll.add_child(list)
##   list.set_row_count(catalog.count())
##
## With `columns` above 1 it is a GRID of the same thing: `row_height` is a
## line's height, each line holds that many items side by side with `gap`
## between them, and everything that speaks of an index (the binder, the count,
## rebind_index, scroll_to_index, visible_indices) still means an ITEM. A list
## of tiles is this with four columns; nothing else about it differs.
class_name VirtualRowList
extends Control

## The window of bound rows moved: different rows are on screen than before.
## For dropping work queued on behalf of rows that have scrolled away.
signal window_moved


## Uniform height of every row, in pixels.
@export var row_height: int = 100:
	set(value):
		row_height = maxi(1, value)
		_update_extent()
		_relayout(true)

## Extra rows kept above and below the viewport so a fast scroll doesn't show
## blanks before the next re-bind lands.
@export var overscan: int = 3

## Items to a line. 1 is a list.
var columns: int = 1:
	set(value):
		value = maxi(1, value)
		if value == columns:
			return
		columns = value
		_first_bound = -1
		_update_extent()
		# Every row moves; a row is bound again only where its slot holds another item now.
		_relayout(false, true)

## Space between items, across and down. The last line keeps its gap below it,
## so `row_height` is an item's height plus `gap.y`.
var gap: Vector2 = Vector2.ZERO:
	set(value):
		gap = value
		_relayout(false, true)

var _count: int = 0
var _builder: Callable = Callable()
var _binder: Callable = Callable()

var _scroll: ScrollContainer = null
var _pool: Array[Control] = []
## First row index of the bound window; -1 forces a full re-bind.
var _first_bound: int = -1
## The row index each pool slot is bound to, -1 for none. Row i lives in slot
## i % pool size, so a one-row scroll hands ONE slot to the row coming into view
## and every other slot keeps the row it already shows. Binding all of them on
## every step was the scroll's cost: a bind parses the row's JSON and asks the
## art caches, and a Quest re-bound fourteen of them per row scrolled.
var _slot_index: PackedInt32Array = PackedInt32Array()


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clip_contents = false
	_attach_scroll()
	resized.connect(func() -> void: _relayout(false, true))
	_relayout(true)


## Walk up for the nearest ScrollContainer — the list is usually nested inside a
## VBox that also holds a search box, not parented directly to the scroll.
func _attach_scroll() -> void:
	var node: Node = get_parent()
	while node != null:
		if node is ScrollContainer:
			_scroll = node
			break
		node = node.get_parent()
	if _scroll == null:
		return
	var bar := _scroll.get_v_scroll_bar()
	if bar != null and not bar.value_changed.is_connected(_on_scroll):
		bar.value_changed.connect(_on_scroll)


## The ScrollContainer's content root — its first non-scrollbar child.
func _content_root() -> Control:
	if _scroll == null:
		return null
	for c: Node in _scroll.get_children():
		if c is ScrollBar:
			continue
		if c is Control:
			return c
	return null


## Y position of this list within the scrolled content, so anything stacked
## above it (a search box, a header) doesn't offset every row by its height.
##
## Measured against the content root rather than the ScrollContainer, because
## both move together when scrolling — making this value scroll-INDEPENDENT.
## Deriving it from the viewport instead was subtly wrong: value_changed fires
## before the container re-lays-out its child, so global_position was still the
## pre-scroll one and the computed offset cancelled the scroll out entirely,
## leaving the list convinced it was still at row 0.
func _content_offset() -> float:
	var root := _content_root()
	if root == null:
		return 0.0
	return global_position.y - root.global_position.y


# ── Public API ────────────────────────────────────────────────────────────────

## func() -> Control — allocates one blank row. Called at most pool-size times.
func set_row_builder(cb: Callable) -> void:
	_builder = cb
	_discard_pool()
	_relayout(true)


## func(row: Control, index: int) -> void — fills an existing row for `index`.
## Must handle being called repeatedly on the same Control with different
## indices; disconnect/reconnect any signals it wires up.
func set_row_binder(cb: Callable) -> void:
	_binder = cb
	_relayout(true)


func set_row_count(n: int) -> void:
	_count = maxi(0, n)
	_first_bound = -1
	_update_extent()
	_relayout(true)


func get_row_count() -> int:
	return _count


## Re-run the binder for every visible row, keeping scroll position — for when
## the underlying data changed (a download finished, the cache was evicted).
func rebind_visible() -> void:
	_relayout(true)


## Re-bind one row, if it is on screen. Binding is not cheap, so anything that
## changes a single row (download progress) must not rebind the whole window.
## The row showing `index` now, or null when it is not on screen.
func row_for_index(index: int) -> Control:
	var n := _pool.size()
	if _first_bound < 0 or n == 0 or index < _first_bound or index >= _first_bound + n:
		return null
	var slot := index % n
	return _pool[slot] if _pool[slot].visible and _slot_index[slot] == index else null


func rebind_index(index: int) -> void:
	var n := _pool.size()
	if _first_bound < 0 or _binder.is_null() or n == 0:
		return
	if index < _first_bound or index >= _first_bound + n:
		return
	var slot := index % n
	if not _pool[slot].visible or _slot_index[slot] != index:
		return
	_binder.call(_pool[slot], index)


## Bring a row to the top of the viewport (used by the A–Z jump strip).
func scroll_to_index(index: int) -> void:
	if _scroll == null:
		return
	@warning_ignore("integer_division")
	var line := clampi(index, 0, maxi(0, _count - 1)) / columns
	_scroll.scroll_vertical = int(_content_offset()) + line * row_height


## Index of the first item on the line at the top of the viewport.
func first_visible_index() -> int:
	return _first_visible_line() * columns


func _first_visible_line() -> int:
	if _scroll == null:
		return 0
	var local := float(_scroll.scroll_vertical) - _content_offset()
	return maxi(0, int(floor(local / float(row_height))))


func _line_count() -> int:
	@warning_ignore("integer_division")
	return (_count + columns - 1) / columns


## Row indices currently on screen — used to cancel art fetches that scrolled
## away, so a fast scroll doesn't queue hundreds of covers nobody is looking at.
func visible_indices() -> PackedInt32Array:
	var out := PackedInt32Array()
	var n := _pool.size()
	if _first_bound < 0 or n == 0:
		return out
	for idx in range(_first_bound, _first_bound + n):
		if idx < _count and _pool[idx % n].visible:
			out.append(idx)
	return out


# ── Layout ────────────────────────────────────────────────────────────────────

func _update_extent() -> void:
	# Giving the ScrollContainer the full virtual height is what makes the
	# scrollbar behave as if every row existed.
	custom_minimum_size.y = _line_count() * row_height


func _on_scroll(_value: float) -> void:
	_relayout(false)


## `force` re-binds every row even when the window didn't move: the DATA changed (the rows
## were counted again, the binder changed, a caller asked). `placed` is geometry: the list was
## resized, or its columns or gap were set; every row is laid out again and one is bound only
## where its slot holds another item now.
##
## Geometry passes are gathered and run once, at the end of the frame, and a forced pass asked
## for before the list has a width waits for the one that gives it one. A page of 2,740 games
## used to lay itself out four times in the frame it opened (as a list of one column with no
## width, then 291 px wide, then five columns, then at its real height), building 6, 9, 45 and
## 50 rows and binding 110 for the 50 it ended with (performance.md, 2026-12-05).
func _relayout(force: bool, placed: bool = false) -> void:
	if placed and not force:
		_queue_relayout()
		return
	_lay_out(force, placed)


var _relayout_queued := false
## A forced pass that could not run yet (no width): owed to the next pass.
var _force_owed := false


func _queue_relayout() -> void:
	if _relayout_queued:
		return
	_relayout_queued = true
	_flush_relayout.call_deferred()


func _flush_relayout() -> void:
	_relayout_queued = false
	_lay_out(false, true)


func _lay_out(force: bool, placed: bool) -> void:
	var cost := MenuFrameCosts.begin()
	_lay_out_rows(force, placed)
	MenuFrameCosts.end("list layout", cost)


func _lay_out_rows(force: bool, placed: bool) -> void:
	if not is_inside_tree() or _builder.is_null() or _binder.is_null():
		return
	if size.x <= 0.0 and _count > 0:
		# Not laid out by its parent yet: there is no column to put a row in. The resize that
		# gives it a width queues the pass that does this one's work.
		_force_owed = _force_owed or force
		return
	if _force_owed:
		force = true
		_force_owed = false
	if _scroll == null:
		_attach_scroll()
		if _scroll == null:
			return

	if _count <= 0:
		_hide_all()
		_first_bound = -1
		return

	var view_h := _scroll.size.y
	var lines := _line_count()
	var visible_lines := int(ceil(view_h / float(row_height))) + overscan * 2
	visible_lines = mini(visible_lines, lines)
	# Named for the list it began as: with columns, these are ITEMS.
	var visible_rows := mini(visible_lines * columns, maxi(_count, columns))

	var first_line := clampi(_first_visible_line() - overscan, 0, maxi(0, lines - visible_lines))
	var first := first_line * columns

	if not force and not placed and first == _first_bound and _pool.size() >= visible_rows:
		return

	_ensure_pool(visible_rows)
	var n := _pool.size()
	if _slot_index.size() != n:
		# A bigger pool is a new modulus: every row's slot moved.
		_slot_index.resize(n)
		_slot_index.fill(-1)

	var width := size.x
	var cell_w := (width - gap.x * (columns - 1)) / float(columns)
	for k in n:
		var index := first + k
		var slot := index % n
		var row := _pool[slot]
		if index >= _count:
			row.visible = false
			_slot_index[slot] = -1
			continue
		row.visible = true
		@warning_ignore("integer_division")
		var line := index / columns
		row.position = Vector2((index % columns) * (cell_w + gap.x), line * row_height)
		row.size = Vector2(cell_w, row_height - gap.y)
		if force or _slot_index[slot] != index:
			_slot_index[slot] = index
			_binder.call(row, index)

	var moved := first != _first_bound
	_first_bound = first
	if moved:
		window_moved.emit()


func _ensure_pool(needed: int) -> void:
	while _pool.size() < needed:
		var row: Control = _builder.call()
		if row == null:
			return
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		add_child(row)
		_pool.append(row)


func _discard_pool() -> void:
	for row: Control in _pool:
		if is_instance_valid(row):
			row.queue_free()
	_pool.clear()
	_slot_index = PackedInt32Array()
	_first_bound = -1


func _hide_all() -> void:
	for row: Control in _pool:
		if is_instance_valid(row):
			row.visible = false
	_slot_index.fill(-1)
