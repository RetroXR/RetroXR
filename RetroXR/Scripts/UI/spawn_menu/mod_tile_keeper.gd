## ModTileKeeper — keeps a page's tiles from one redraw to the next, and puts the
## inside of one together only when it is about to be seen.
##
## The MODS tab threw every tile away and made them all again for any change: with
## 50 mods installed, one more was 50 rows remade, 100-150 ms on a desk and half a
## second on a Quest, in the frame the download landed. Here a page says what it
## wants shown (lay), each tile with a signature of everything drawn on it, and
## only the ones whose signature changed are made; the rest are the same nodes.
##
## A tile starts as its shell, a control of the right size with nothing in it, so
## the page scrolls and lays out as if all of them were there. Its inside is made
## when it comes within MARGIN of the view, in the same layout pass that placed it,
## so it is never drawn empty. Outside a scene tree (a suite) there is no view to
## judge by, and every tile is made at once.
class_name ModTileKeeper
extends RefCounted

## How far past the view, in the panel's pixels, a tile is made.
const MARGIN := 160.0

var _box: Container = null
var _scroll: ScrollContainer = null
## key -> [signature, tile].
var _have: Dictionary = {}
## Tiles with nothing in them yet -> the Callable that fills one, given the tile.
var _empty: Dictionary = {}
## The box has not placed its newest tiles yet: they all still sit at its corner.
var _unplaced := false
## Tiles made and insides put together since the page was built, for a suite.
var made := 0
var filled := 0


## `box` holds the tiles and nothing else; `scroll` is the page it scrolls in.
func _init(box: Container, scroll: ScrollContainer) -> void:
	_box = box
	_scroll = scroll
	# A container says sort_children once its children are where they go, parents
	# before children, so the last of these to speak sees the finished page. The
	# scroll container moves its page the same way.
	box.sort_children.connect(func() -> void:
		_unplaced = false
		fill_in_view())
	if scroll != null:
		scroll.sort_children.connect(fill_in_view)
		for child: Node in scroll.get_children():
			if child is Container:
				(child as Container).sort_children.connect(fill_in_view)


## What one tile is: `sig` everything it draws or acts on, `shell` makes the empty
## control, `fill` (given that control) puts its inside in.
static func want(key: String, sig: Variant, shell: Callable, fill: Callable) -> Dictionary:
	return {"key": key, "sig": hash(sig), "shell": shell, "fill": fill}


## Show exactly `wanted`, in that order. Returns how many tiles had to be made.
func lay(wanted: Array[Dictionary]) -> int:
	var before := made
	var keep := {}
	for w: Dictionary in wanted:
		keep[w["key"]] = true
	for key: String in _have.keys():
		if not keep.has(key):
			_drop(key)
	# Anything else in the box: the blank tiles shown while a page is awaited.
	var ours := {}
	for entry: Array in _have.values():
		ours[entry[1]] = true
	for child: Node in _box.get_children():
		if not ours.has(child):
			_box.remove_child(child)
			child.queue_free()
	for i in wanted.size():
		_put(wanted[i], i)
	fill_in_view()
	return made - before


## Make the one tile again if what it shows has changed, where it stands.
func put(w: Dictionary) -> void:
	if not _have.has(w["key"]):
		return
	_put(w, (_have[w["key"]][1] as Node).get_index())
	fill_in_view()


func box() -> Container:
	return _box


func has(key: String) -> bool:
	return _have.has(key)


## The tile shown for `key`, null for none.
func tile(key: String) -> Control:
	return _have[key][1] if _have.has(key) else null


func clear() -> void:
	lay([] as Array[Dictionary])


func _put(w: Dictionary, at: int) -> void:
	var key := str(w["key"])
	if _have.has(key):
		if int(_have[key][0]) == int(w["sig"]):
			var here := _have[key][1] as Control
			if here.get_index() != at:
				_box.move_child(here, at)
			return
		_drop(key)
	var made_now: Control = (w["shell"] as Callable).call()
	made += 1
	_have[key] = [int(w["sig"]), made_now]
	_empty[made_now] = w["fill"]
	_unplaced = true
	_box.add_child(made_now)
	if made_now.get_index() != at:
		_box.move_child(made_now, at)


func _drop(key: String) -> void:
	var gone := _have[key][1] as Control
	_have.erase(key)
	_empty.erase(gone)
	_box.remove_child(gone)
	gone.queue_free()


## Put the inside in every empty tile that is in view, or about to be.
func fill_in_view() -> void:
	if _empty.is_empty():
		return
	var all := _scroll == null or not _box.is_inside_tree()
	if not all and (_unplaced or not _box.is_visible_in_tree()):
		return
	var view := Rect2()
	if not all:
		view = _scroll.get_global_rect().grow_individual(0.0, MARGIN, 0.0, MARGIN)
	for shell: Control in _empty.keys():
		if not all and not view.intersects(shell.get_global_rect()):
			continue
		var fill: Callable = _empty[shell]
		_empty.erase(shell)
		fill.call(shell)
		filled += 1
		if _box is ModTileGrid:
			(_box as ModTileGrid).fit_tile(shell)
