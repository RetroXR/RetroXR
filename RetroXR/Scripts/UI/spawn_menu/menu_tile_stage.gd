## MenuTileStage — the game itself, in a little box set into its tile.
##
## A tile's picture is a picture OF a 3D thing, lying flat on the panel. In a
## headset the panel is a real surface a meter away, and the tile can be a real
## recess in it: a shallow box let INTO the panel, a few centimeters deep, with
## the cartridge or the case standing inside at about its true size. Move your
## head and you see round it and down the box's walls. The one being pointed at
## comes forward out of its box and turns.
##
## The recess is made of two halves that meet at the tile's edge:
##   - in the menu's 2D picture, the tile's art is replaced by a HOLE: a rect
##     that writes nothing, alpha included, so the panel is see-through there;
##   - behind the panel, exactly behind that hole, an open box (five walls) and
##     the thing inside it.
## So the tile's own frame clips the thing, the way a window does, and whatever
## the menu draws over a tile afterwards (a page, a card) covers its box too.
##
## That is a handful of small meshes on screen: drawing them is nothing to a
## Quest. What costs is BUILDING one, and MenuThumbBaker already builds each to
## take its picture, so it hands the thing over here instead of freeing it
## (`taker`); for a game whose picture was saved on an earlier run the stage
## asks for the thing alone. One at a time, at the baker's pace.
##
## A tile partly out of the list's window keeps its thing and its box: at rest
## both stand behind the panel's face, seen only through the tile's hole, which
## the list clips at its edge, and the panel's backdrop is solid (MenuShell), so
## nothing behind it shows past the edge. A cut tile is not lifted when pointed at
## and does not turn to another color, the two that come out of the panel. Until
## its thing has been built a tile shows its baked picture.
##
## Things here are scenery: frozen, in no group, with no collision (the laser
## passes through them to the tile behind) and their scripts stopped. They are
## children of the panel, so they move, turn and curve with it for free, and
## they are placed again only when the list scrolls or resizes.
class_name MenuTileStage
extends Node3D

## How deep a tile's box goes into the panel, and how far out of it the thing
## pointed at comes (its middle, past the panel's face).
const DEPTH := 0.075
## A box is dug deeper for a thing that needs it, as far as this: a console
## lying tipped toward the eye is as deep as it is wide, and held to the
## shallow box it filled a third of its tile.
const MAX_DEPTH := 0.20
## How fast a pointed-at thing turns, in radians a second.
const SPIN_RATE := 1.4
const LIFT := 0.03
## The share of its box a thing may fill, across and in depth.
const FILL := 0.88
const FILL_DEPTH := 0.80
## Things kept built that NO tile stands for any more (scrolled away): what a
## tile on the page stands for is always kept, however many that is (_trim_own).
const KEEP := 30
## Its own render layer, so the stage's light falls on these and nothing else.
const LIGHT_LAYER := 1 << 11
## How a thing is turned to face out of the panel, by kind, before its tilt.
const FACING := {
	"cartridge": Vector3.ZERO,
	MenuThumbBaker.CARTRIDGE_DOWN: Vector3(0.0, 0.0, 180.0),
	"case": Vector3.ZERO,
	"disc": Vector3(90.0, 0.0, 0.0),
	# Anything else the menu spawns lies as it would on a table, and most of it
	# is flat (a console, a pad, a card): tipped toward the eye, so its top is
	# what is seen and not its front edge.
	"thing": Vector3(42.0, 0.0, 0.0),
	# A cable's ends stand up already (MenuThumbBaker.pose_cable).
	"cable": Vector3(8.0, 0.0, 0.0),
}
const TILT := Vector3(-8.0, -20.0, 0.0)
## A spawned thing this tall (meters) stands on the floor and has a front, however deep it is.
const FLOOR_TALL := 1.0

var _host: XRToolsViewport2DIn3D = null
## What scrolls: a VirtualRowList of game tiles, or a spawn tab's column.
var _list: Control = null
## Things are let go when the list is out of sight (a spawn tab that is not the
## one showing): a console is too much to keep built for a tab nobody is on.
var drop_when_hidden := false
var _baker: MenuThumbBaker = null
## key -> {thing, kind, box}, most recently wanted last.
var _things: Dictionary = {}
## tile (Control) -> {key, hole (Control), art (CanvasItem)}.
var _tiles: Dictionary = {}
## key -> the box behind its tile's hole.
var _cubbies: Dictionary = {}
var _cubby_mesh: ArrayMesh = null
## One for every stage, made with the menu (prepare_shared): the first box behind a
## tile set this material, and setting it compiled its shader on this thread, 28 ms
## of a Quest frame in the middle of a page filling (Perfetto, 2026-11-28).
static var _cubby_material: ShaderMaterial = null
## A probe's switch: every thing is placed as ever but never drawn, to tell its
## drawing's cost from the rest (DevTools/perf/menu_tiles_probe).
static var debug_hide_things := false


## Make what every stage shares, and its shader, now: when the menu is built, not
## when the first thing stands in its box.
static func prepare_shared() -> void:
	if _cubby_material != null:
		return
	var began := Time.get_ticks_usec()
	# A lit display case: the walls' colors, a lamp's pool, shaded corners.
	_cubby_material = ShaderMaterial.new()
	_cubby_material.shader = preload("res://Shaders/menu_tile_box.gdshader")
	# Asking for its RID makes its shader (BaseMaterial3D._update_shader).
	_cubby_material.get_rid()
	_prepare_scenery()
	print("[TileStage] the boxes' material made in %.1f ms" % ((Time.get_ticks_usec() - began) / 1000.0))
var _light: OmniLight3D = null
## The key being pointed at, how far its lift has got (0..1) and its turn.
var _hover_key := ""
var _lifts: Dictionary = {}
## key -> how far its thing has turned since it was pointed at. Each its own:
## it was ONE angle for the whole stage, growing for as long as anything was
## pointed at, so the next thing pointed at swung through all of it on its way
## up (a chair spinning five times before it settled into a slow turn).
var _spins: Dictionary = {}
var _poll := 0.0
## Anything that covers the list hides every thing: set by the tiles' owner.
var covered: Callable = Callable()
## The deepest any box here may go, 0 for no limit past MAX_DEPTH: a stage on a
## card has only the gap between the card and the menu behind it, and a box dug
## past that ran into the menu (a thing too deep is made smaller instead).
var depth_cap := 0.0


static func enabled() -> bool:
	return MenuThumbBaker.enabled()


static func key_of(rom_path: String, as_case: bool) -> String:
	return "%s|%s" % [rom_path, as_case]


func setup(host: XRToolsViewport2DIn3D, list: Control, baker: MenuThumbBaker) -> void:
	_host = host
	_list = list
	_baker = baker
	if not _baker.put_off_done.is_connected(place):
		_baker.put_off_done.connect(place)
	baker.add_taker(_take)
	# Not a room prop (PropLighting): the things here are lit by their own light.
	set_meta(PropLighting.META_SKIP, true)
	# Not dressed with the menu: these stand behind it and show flat while it is on top.
	set_meta(MenuOnTop.SKIP, true)
	add_to_group(MenuOnTop.GROUP)
	# Placed from the menu layout, never moved by a
	# physics tick: nothing here is eased between ticks. With it on, every part
	# of every thing was the interpolation's to keep (SceneTreeFTI), and the
	# frames after a 20-part console arrived spent 7 ms there on a Quest.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_light = OmniLight3D.new()
	_light.name = "TileLight"
	_light.shadow_enabled = false
	_light.omni_range = 2.2
	_light.light_energy = 1.3
	_light.light_cull_mask = LIGHT_LAYER
	_light.position = Vector3(0.0, 0.25, 0.75)
	_light.visible = false
	add_child(_light)
	var scroll := _scroll()
	if scroll != null:
		scroll.get_v_scroll_bar().value_changed.connect(func(_v: float) -> void:
			if is_instance_valid(_baker):
				_baker.note_scroll())
		# ScrollContainer moves its content during its queued layout pass.
		# Place the meshes after that layout, while the scene tree can still
		# deliver their transform changes to the renderer for this frame.
		scroll.sort_children.connect(_after_scroll_layout, CONNECT_DEFERRED)
	list.resized.connect(place)
	# The stage is the PANEL's child, not the menu's: a menu built again in
	# place (another theme) would leave it standing with nothing behind it.
	list.tree_exited.connect(func() -> void: _leave_with_list.call_deferred())
	list.visibility_changed.connect(place)
	var curve := host.get_node_or_null("CurvedPanel") as CurvedPanel
	if curve != null:
		curve.curve_changed.connect(place)
	print("[TileStage] live 3D on tiles: every thing on a page kept, and up to %d scrolled away" % KEEP)


func _after_scroll_layout() -> void:
	if is_instance_valid(_list) and _list.is_visible_in_tree():
		place()


## Over KEEP: the oldest things NO TILE STANDS FOR are let go. Never one a tile
## on the page wants: with the panel pulled out to eight tiles by six, 48 stood
## for a budget of 30, so the thirty-first to arrive put out the oldest (the top
## row), whose tile asked for it again at once, which put out the next: the top
## rows flickered between their thing and their flat picture for as long as the
## page was open. What is on the page is what is kept, however much that is.
func _trim_own() -> int:
	var over := _things.size() - KEEP
	if over <= 0:
		return 0
	var wanted := {}
	for tile: Control in _live_tiles():
		wanted[str((_tiles[tile] as Dictionary).get("key", ""))] = true
	var gone := 0
	for old: String in _things.keys():
		if gone >= over:
			break
		if wanted.has(old):
			continue
		_let_go(old)
		gone += 1
	if gone < over and not _said_over:
		_said_over = true
		print("[TileStage] %d things stand for the %d tiles on the page, over the %d kept: none is let go"
			% [_things.size(), wanted.size(), KEEP])
	return gone


var _said_over := false


## Free what is held under `key` (the thing and its box) and forget it.
func _let_go(key: String) -> void:
	var thing := (_things.get(key, {}) as Dictionary).get("thing") as Node3D
	if is_instance_valid(thing):
		thing.queue_free()
	var cubby := _cubbies.get(key) as Node3D
	if is_instance_valid(cubby):
		cubby.queue_free()
	_cubbies.erase(key)
	_things.erase(key)
	_lifts.erase(key)
	_spins.erase(key)
	_depths.erase(key)
	_dug.erase(key)
	_grows.erase(key)
	_regrow.erase(key)


func _drop_all() -> void:
	print("[TileStage] %d things let go: their list is out of sight and the menu holds too many" % _things.size())
	for key: String in _things.keys():
		_let_go(key)
	_hover_key = ""
	for tile: Control in _live_tiles():
		var want: Dictionary = _tiles[tile]
		(want["art"] as CanvasItem).visible = true
		(want["hole"] as Control).visible = false


## Put away now with all it holds, its list staying (a card emptied to be filled
## again): what it stood is not kept for the next time.
func put_away() -> void:
	print("[TileStage] %s put away with %d things" % [name, _things.size()])
	if _baker != null and is_instance_valid(_baker):
		_baker.remove_taker(_take)
	queue_free()


func _leave_with_list() -> void:
	if is_instance_valid(_list) and _list.is_inside_tree():
		return
	print("[TileStage] its list is gone: put away")
	if _baker != null and is_instance_valid(_baker):
		_baker.remove_taker(_take)
	queue_free()


func _scroll() -> ScrollContainer:
	var node: Node = _list.get_parent() if is_instance_valid(_list) else null
	while node != null:
		if node is ScrollContainer:
			return node
		node = node.get_parent()
	return null


## This tile now stands for this game: `hole` is the tile's window into its
## box (shown while the thing is in it) and `art` the flat picture shown
## otherwise. An empty rom path clears the tile.
func assign(tile: Control, hole: Control, art: CanvasItem, systemid: String, rom_path: String,
		label: String, as_case: bool) -> void:
	if rom_path.is_empty():
		_tiles.erase(tile)
		art.visible = true
		hole.visible = false
		_mark_making(hole, false)
		_hide_backdrop(art)
		return
	var key := key_of(rom_path, as_case)
	_tiles[tile] = {"key": key, "hole": hole, "art": art, "rom": rom_path, "systemid": systemid,
		"label": label, "as_case": as_case}
	if _things.has(key):
		# Wanted again: to the young end.
		var held: Dictionary = _things[key]
		_things.erase(key)
		_things[key] = held
	else:
		_baker.request_thing(systemid, rom_path, label, as_case)
	place.call_deferred()


## Let go of what this stage holds for `rom_name` (a file name or a path): its art
## changed (a scrape landed a label), and the cartridge it holds still wears the old
## one; the next placing asks for it again, built with the new.
func forget_rom(rom_name: String) -> void:
	var file := rom_name.get_file()
	var gone := 0
	for key: String in _things.keys():
		if str(key).get_slice("|", 0).get_file() != file:
			continue
		_let_go(key)
		gone += 1
	if gone > 0:
		print("[TileStage] %s's art changed: %d held thing(s) let go, made again" % [file, gone])
		for tile: Control in _tiles:
			var want: Dictionary = _tiles[tile]
			if str(want.get("key", "")).get_slice("|", 0).get_file() == file and want.has("rom"):
				_baker.request_thing(str(want["systemid"]), str(want["rom"]), str(want["label"]), bool(want["as_case"]))
		place.call_deferred()


## The mark a tile wears on its flat picture while its thing is being made:
## "3D" on a dark disc, in a ring going round, in the middle of the picture. A
## tile whose thing is NOT coming now (put off to a loading screen on a
## headset, or it failed) wears none: the ring means "wait a moment", and that
## would not be true.
const MAKING_MARK := "Making"
const MAKING_SIZE := 38.0


func _is_making(want: Dictionary) -> bool:
	if not is_instance_valid(_baker):
		return false
	if want.has("token"):
		return _baker.is_making_token(str(want["token"]))
	if want.has("rom"):
		return _baker.is_making_thing(str(want["systemid"]), str(want["rom"]), bool(want["as_case"]))
	return false


## `hole` is the tile's window; the mark is laid over the picture it is in.
func _mark_making(hole: Control, on: bool) -> void:
	var picture := hole.get_parent() as Control if is_instance_valid(hole) else null
	if picture == null:
		return
	var mark := picture.get_node_or_null(MAKING_MARK) as Control
	if not on:
		if mark != null and mark.visible:
			(mark.get_node("Ring") as ProgressRing).show_progress(-1.0, false)
			mark.visible = false
		return
	if mark == null:
		mark = _build_making_mark()
		picture.add_child(mark)
	var ring := mark.get_node("Ring") as ProgressRing
	if not mark.visible or not ring.unknown:
		mark.visible = true
		ring.show_progress(-1.0, true)


static func _build_making_mark() -> Control:
	var mark := Panel.new()
	mark.name = MAKING_MARK
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.anchor_left = 0.5
	mark.anchor_right = 0.5
	mark.anchor_top = 0.5
	mark.anchor_bottom = 0.5
	mark.offset_left = -MAKING_SIZE * 0.5
	mark.offset_right = MAKING_SIZE * 0.5
	mark.offset_top = -MAKING_SIZE * 0.5
	mark.offset_bottom = MAKING_SIZE * 0.5
	# A disc, so the letters read over any picture.
	mark.add_theme_stylebox_override("panel",
		MenuStyle.rounded(Color(MenuTheme.color(&"bg"), 0.82), int(MAKING_SIZE * 0.5)))
	var word := Label.new()
	word.name = "Word"
	word.text = "3D"
	word.add_theme_font_size_override("font_size", 13)
	word.add_theme_color_override("font_color", MenuTheme.color(&"text"))
	word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	word.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	word.mouse_filter = Control.MOUSE_FILTER_IGNORE
	word.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mark.add_child(word)
	var ring := ProgressRing.new()
	ring.name = "Ring"
	ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Just inside the disc's edge.
	ring.grow = -3.0
	ring.thickness = 2.5
	ring.fill = MenuTheme.color(&"text")
	ring.track = Color(MenuTheme.color(&"text"), 0.18)
	mark.add_child(ring)
	return mark


## The same for a tile that stands for a spawn token (a console, a pad, a
## cable). Its thing is asked for only once the tile is in view: a tab is every
## thing it offers, and they are not all built for the few on screen.
func assign_token(tile: Control, hole: Control, art: CanvasItem, token: String) -> void:
	if token.is_empty():
		_tiles.erase(tile)
		art.visible = true
		hole.visible = false
		_mark_making(hole, false)
		_hide_backdrop(art)
		return
	_tiles[tile] = {"key": key_of("token:" + token, false), "hole": hole, "art": art, "token": token}
	place.call_deferred()


## How long one thing takes to leave a box as the next comes in, in seconds.
const TURN_TIME := 0.22


## This tile now stands for another token (the same thing in its next color),
## and says so as a carousel does: what stood in the box goes out through one
## side as the new one comes in from the other, each small at its wall and full
## size in the middle, as things on a turntable seen from the front. Neither
## ever passes a wall: the panel is not quite opaque, and a thing behind it
## beside its tile showed through as a ghost. `dir` +1 brings the new one in
## from the right. The old one stays where it is until the new one has been
## built, so the box is never empty.
func turn_to(tile: Control, token: String, dir: int) -> void:
	if not _tiles.has(tile) or token.is_empty():
		return
	var want: Dictionary = _tiles[tile]
	var old_key := str(want["key"])
	var key := key_of("token:" + token, false)
	if key == old_key:
		return
	# Turned again before the last turn finished: what is leaving now is what
	# was arriving, if it got here; otherwise what is still standing.
	if not want.has("leaving") or _things.has(old_key):
		want["leaving"] = old_key
	# The same tile in another color is the same little world: the next box
	# coming in is dressed as the one going out.
	_scene_of[key] = _scene_index(old_key)
	want["key"] = key
	want["token"] = token
	want["slide"] = 0.0
	want["dir"] = 1.0 if dir >= 0 else -1.0
	if _hover_key == old_key:
		_hover_key = key
		_lifts[key] = float(_lifts.get(old_key, 0.0))
	_wake()
	place.call_deferred()


## How long a pressed tile's thing may wait to be taken (a cold model is seconds
## in loading), how long its empty box waits for the next one, and how long that
## one takes to grow into it.
const PRESS_KEPT_MS := 10000
const REGROW_KEPT_MS := 4000
const GROW_TIME := 0.28

## The stage whose tile was pressed last, with the key it stood for and when.
static var _pressed_stage: MenuTileStage = null
static var _pressed_key := ""
static var _pressed_ms := 0
static var _pressed_tile: Control = null
## Whether the press makes the very thing its tile shows. A disc game's tile
## shows its case and a plain press makes the disc: then the case stays in its
## box and a copy of the disc is what leaves the tile.
static var _pressed_same := true
## key -> how far its thing has grown into its box (0..1); only a thing that
## follows one taken out of the box grows in, every other stands at once.
var _grows: Dictionary = {}
## key -> when its thing was taken out (ms): the box stays open and empty for
## the next one, which grows in.
var _regrow: Dictionary = {}


## This tile was pressed to spawn something: what flies out of the menu to the
## object once it has been made (take_pressed) is the tile's own thing when the
## press makes what the tile shows (`same`), and a copy of the object otherwise.
func note_press(tile: Control, same := true) -> void:
	var key := str((_tiles.get(tile, {}) as Dictionary).get("key", ""))
	if key.is_empty():
		return
	_pressed_stage = self
	_pressed_key = key
	_pressed_tile = tile
	_pressed_same = same
	_pressed_ms = Time.get_ticks_msec()


## The press came to nothing (a full hand): its thing stays in its box.
static func forget_press(only_tile: Control = null) -> void:
	if only_tile != null and _pressed_tile != only_tile:
		return
	_pressed_stage = null
	_pressed_tile = null
	_pressed_key = ""


## What leaves the tile that was just pressed for `made`, the object the press
## made, out of the tree, with where it starts in the room: `{thing, at}`.
## The thing standing in the tile, taken out of its box (which stays, open and
## empty, for the next one to grow into); or, where the tile shows something
## else or nothing stands in it, a copy of `made` at the tile's size on its
## face. {} when there is no tile to leave (none pressed, or out of view).
static func take_pressed(made: Node3D = null) -> Dictionary:
	var stage := _pressed_stage
	var key := _pressed_key
	var tile := _pressed_tile
	var same := _pressed_same
	var age := Time.get_ticks_msec() - _pressed_ms
	forget_press()
	if not is_instance_valid(stage) or key.is_empty() or age > PRESS_KEPT_MS:
		return {}
	var out := stage._give_up(key) if same else {}
	if out.is_empty() and is_instance_valid(made) and is_instance_valid(tile):
		out = stage._copy_from_tile(tile, made)
	return out


## A copy of `made` (its meshes alone) standing on `tile`'s face at the tile's
## size: what leaves a tile whose own thing is not what the press made.
func _copy_from_tile(tile: Control, made: Node3D) -> Dictionary:
	var want: Dictionary = _tiles.get(tile, {})
	var hole := want.get("hole") as Control
	if hole == null or not is_instance_valid(_host) or not tile.is_visible_in_tree() or _hidden():
		print("[TileStage] %s: its tile is out of sight, nothing flies out" % made.name)
		return {}
	var copy := MenuThumbBaker.make_twin(made)
	if copy == null:
		print("[TileStage] %s draws nothing to copy, nothing flies out" % made.name)
		return {}
	for part: Node in copy.get_children():
		if part is GeometryInstance3D:
			(part as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var box := MenuThumbBaker.visual_box(copy)
	var at := hole.get_global_transform()
	var rect := Rect2(at.origin, hole.size * at.get_scale())
	var m_per_px := _host.screen_size.x / maxf(_host.viewport_size.x, 1.0)
	var flat := _flat_of(rect, _host.viewport_size, _host.screen_size)
	var fit := minf(rect.size.x, rect.size.y) * m_per_px * FILL 		/ maxf(maxf(box.size.x, box.size.y), maxf(box.size.z, 0.0001))
	var curve := _host.get_node_or_null("CurvedPanel") as CurvedPanel
	# Just proud of the panel's face, turned as the tile's things are; a thing
	# that lies flat (a disc) is stood up to face out of it, not shown edge on.
	var faced := Basis.IDENTITY
	if box.size.y < box.size.z and box.size.y < box.size.x:
		faced = Basis.from_euler(Vector3(deg_to_rad(90.0), 0.0, 0.0))
	var pose := curve.surface_pose(flat.x, flat.y, 0.01) if curve != null 		else Transform3D(Basis.IDENTITY, Vector3(flat.x, flat.y, 0.01))
	var basis := (pose.basis * Basis.from_euler(Vector3(deg_to_rad(TILT.x), deg_to_rad(TILT.y), 0.0)) * faced) 		.scaled_local(Vector3.ONE * fit)
	print("[TileStage] %s is not what its tile shows: a copy of it leaves the tile, x%.2f its size" % [made.name, fit])
	return {"thing": copy, "at": _host.global_transform * Transform3D(basis, pose.origin - basis * box.get_center())}


func _give_up(key: String) -> Dictionary:
	var thing := (_things.get(key, {}) as Dictionary).get("thing") as Node3D
	if not is_instance_valid(thing) or not thing.is_inside_tree() or not thing.visible:
		print("[TileStage] %s was pressed with no thing standing: nothing to fly out" % key)
		return {}
	var at := thing.global_transform
	# Out with its sockets holding on: what flies out of the tile is the thing as it stands, a prebuilt PC whole.
	var seats := MenuThumbBaker.keep_seats(thing)
	remove_child(thing)
	MenuThumbBaker.give_back_seats(seats)
	_things.erase(key)
	_lifts.erase(key)
	_spins.erase(key)
	if _hover_key == key:
		_hover_key = ""
	_regrow[key] = Time.get_ticks_msec()
	print("[TileStage] %s left its box for the room; the next one grows in" % key)
	_wake()
	place.call_deferred()
	return {"thing": thing, "at": at}


## Nothing here is pointed at any more: what was lifted goes back into its box.
## A card opened in front of the panel says so: the held tile's thing, lifted
## toward the eye, stood among the card's own boxes behind its holes.
func clear_hover() -> void:
	if _hover_key.is_empty():
		return
	print("[TileStage] %s: %s no longer pointed at" % [name, _hover_key])
	_hover_key = ""
	_wake()


func hover(tile: Control, on: bool) -> void:
	var key := str((_tiles.get(tile, {}) as Dictionary).get("key", ""))
	if on:
		_hover_key = key
	elif _hover_key == key:
		_hover_key = ""
	_wake()


## The tiles that still exist, the freed ones forgotten first.
##
## A page's tiles are freed whenever the page is filled again (a system's own
## page, each time one is opened), and a freed tile cannot even be NAMED as a
## Control: `for tile: Control in _tiles` raised on the first one and dropped
## the rest of whatever was looping, which was place(). Nothing was stood in
## its box again and every tile stayed a flat picture, from the first time the
## player went back and opened something else.
func _live_tiles() -> Array[Control]:
	var out: Array[Control] = []
	for entry: Variant in _tiles.keys():
		if is_instance_valid(entry) and not (entry as Node).is_queued_for_deletion():
			out.append(entry as Control)
		else:
			_tiles.erase(entry)
	return out


## The baker built a thing: take it if a tile still wants it.
func _take(job: Dictionary, thing: Node3D) -> bool:
	var key := key_of(str(job["rom_path"]), bool(job["as_case"]))
	var wanted := false
	for tile: Control in _live_tiles():
		wanted = wanted or str((_tiles[tile] as Dictionary)["key"]) == key
	if not wanted or _things.has(key) or not is_instance_valid(_host):
		return false
	# A stage whose list is out of sight would take the thing and let it go in
	# the same breath (drop_when_hidden). The same thing is on several pages (an
	# adapter is on its console's page AND the Power tab), the baker offers it
	# to each stage in turn, and the hidden one came first: taken, dropped,
	# asked for again by the page that was showing, built again, for ever. That
	# page never got its thing, and the log filled with the building of it.
	if drop_when_hidden and _hidden():
		return false
	# A copy comes readied off the main thread (MenuThumbBaker.ready_copy): its
	# parts already on the light layer with no shadow, and its box measured.
	var readied := thing.has_meta(MenuThumbBaker.META_COPY)
	var cost := MenuFrameCosts.begin()
	if not readied:
		_strip(thing)
	MenuFrameCosts.end("take strip", cost)
	thing.visible = false
	cost = MenuFrameCosts.begin()
	add_child(thing)
	MenuFrameCosts.end("take enter", cost)
	cost = MenuFrameCosts.begin()
	if _regrow.has(key):
		_regrow.erase(key)
		# Grown out of sight, it stands whole when the menu opens.
		if is_visible_in_tree():
			_grows[key] = 0.0
			_wake()
	_things[key] = {"thing": thing, "kind": str(job.get("kind", "cartridge")),
		"box": thing.get_meta(MenuThumbBaker.META_COPY_BOX) as AABB if readied else MenuThumbBaker.visual_box(thing)}
	MenuFrameCosts.end("take box", cost)
	_trim_own()
	# Stood in its box on the NEXT frame, not this one: this frame has made it
	# enter the tree, and on a Quest the frames here have about a millisecond to
	# spare (menu_tiles_probe, 2026-11-28); placing it and its first draw go to the
	# frame after.
	_place_next_frame()
	return true


func _place_next_frame() -> void:
	if _placing_next:
		return
	_placing_next = true
	await get_tree().process_frame
	_placing_next = false
	if is_inside_tree():
		place()


var _placing_next := false


## Scenery: nothing can touch it, and the laser goes through it to the tile.
func _strip(thing: Node3D) -> void:
	var nodes: Array[Node] = [thing]
	nodes.append_array(thing.find_children("*", "", true, false))
	for node: Node in nodes:
		var solid := node as CollisionObject3D
		if solid != null:
			solid.collision_layer = 0
			solid.collision_mask = 0
			solid.input_ray_pickable = false
		# A cord, and whatever hangs on the far end of it. A rope draws itself in
		# the WORLD's frame, not its thing's (as does anything set top_level), so
		# on a tile it was a black line from the thing to wherever the rope
		# thought it was: loose cords drawn right across the menu.
		var placed := node as Node3D
		if placed != null and node != thing and (node.is_class("VerletRope") or placed.top_level):
			placed.visible = false
		# A held thing's tooltip (a captive pad's "Drop" over the Intellivision): never on a tile.
		if node is HeldHint:
			(node as HeldHint).visible = false
			node.process_mode = Node.PROCESS_MODE_DISABLED
		var drawn := node as VisualInstance3D
		if drawn != null:
			drawn.layers |= LIGHT_LAYER
		var mesh := node as GeometryInstance3D
		if mesh != null:
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## True while nothing may stand on the list: it is hidden, or something is over it.
func _hidden() -> bool:
	return not _hidden_reason().is_empty()


## Stand every thing in front of its tile, or put it away and show the picture.
func place() -> void:
	if not is_instance_valid(_host) or not is_inside_tree():
		return
	var began := Time.get_ticks_usec()
	_place()
	MenuFrameCosts.end("stage place", began if MenuFrameCosts.on else 0)
	var ms := (Time.get_ticks_usec() - began) / 1000.0
	stat_places += 1
	stat_place_ms += ms
	stat_place_worst_ms = maxf(stat_place_worst_ms, ms)


## How often things were placed and what it cost, for a probe to read and zero.
static var stat_places := 0
static var stat_place_ms := 0.0
static var stat_place_worst_ms := 0.0


## While this stage holds things and none of them stands: why, by count (a
## headset showed none of them, with the things built, handed over and held, and
## no line said why). Looked at every 2 s, SAID only when it changes: the same
## line every 2 s for as long as a page is off screen buried the log (2026-12-05).
## Things standing again clears it, so the next time none stands is said again.
var _why_at := 0
var _why_said := ""


func _say_why(hidden: bool, clip: Rect2) -> void:
	if _things.is_empty() or Time.get_ticks_msec() < _why_at:
		return
	_why_at = Time.get_ticks_msec() + 2000
	var tiles := 0
	var unseen := 0
	var clipped := 0
	var no_thing := 0
	var drawn := 0
	var sample := ""
	for tile: Control in _live_tiles():
		tiles += 1
		var want: Dictionary = _tiles[tile]
		var hole := want["hole"] as Control
		var thing := (_things.get(str(want["key"]), {}) as Dictionary).get("thing") as Node3D
		var at := hole.get_global_transform()
		var rect := Rect2(at.origin, hole.size * at.get_scale())
		if not tile.is_visible_in_tree():
			unseen += 1
		elif not clip.encloses(rect):
			clipped += 1
			if sample.is_empty():
				sample = "%s in %s" % [rect, clip]
		elif not is_instance_valid(thing):
			no_thing += 1
		elif thing.visible:
			drawn += 1
	if drawn > 0:
		_why_said = ""
		return
	var why := "%d things held, none standing: hidden %s (%s), %d tiles: %d not visible, %d outside the list's window%s, %d with no thing" % [
		_things.size(), hidden, _hidden_reason(), tiles, unseen, clipped,
		(" (" + sample + ")") if not sample.is_empty() else "", no_thing]
	if why == _why_said:
		return
	_why_said = why
	print("[TileStage] %s: %s" % [name, why])


## Why the things are hidden, or "" when they are not.
func _hidden_reason() -> String:
	if not is_instance_valid(_list):
		return "no list"
	if not _list.is_visible_in_tree():
		return "list not visible"
	# The menu is drawn over something nearer than itself; what stands behind its
	# holes is not, so through them that something would be seen.
	if MenuOnTop.is_on_top(_host):
		return "this menu is drawn over the room"
	if not enabled():
		return "live 3D off"
	# From behind the panel there is no tile to look through, only the things
	# themselves hanging in the air behind a menu that faces the other way.
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera != null and is_instance_valid(_host) and _host.to_local(camera.global_position).z < 0.0:
		return "the camera is behind the panel"
	if covered.is_valid() and bool(covered.call()):
		return "covered"
	return ""


## A page out of sight is flat either way: placing every one of them was 4 ms of each covered opening.
func on_menu_on_top(_on: bool) -> void:
	if is_instance_valid(_list) and _list.is_visible_in_tree():
		place()


func _place() -> void:
	var hidden := _hidden()
	# A page out of sight keeps its things, hidden: coming back to it is then
	# nothing, where building them again was a late frame for each. There is no
	# budget across pages: there was one (40 on a Quest, 90 on a desk), which
	# let the pages out of sight go whenever the page in front held that many.
	var scroll := _scroll()
	# The list's own window, in the panel's pixels: origin and size both through
	# its transform (the menu is drawn at twice its logical size).
	var clip := Rect2()
	if scroll != null:
		var window := scroll.get_global_transform()
		clip = Rect2(window.origin, scroll.size * window.get_scale())
	var curve := _host.get_node_or_null("CurvedPanel") as CurvedPanel
	var vp := _host.viewport_size
	var screen := _host.screen_size
	var m_per_px := screen.x / maxf(vp.x, 1.0)
	_say_why(hidden, clip)
	var standing := {}
	var missing := 0
	# The keys whose own box is the one behind their tile (a thing leaving a
	# tile stands in the box of the one arriving).
	var boxed := {}
	for tile: Control in _live_tiles():
		var want: Dictionary = _tiles[tile]
		var art := want["art"] as CanvasItem
		var hole := want["hole"] as Control
		var key := str(want["key"])
		var held: Dictionary = _things.get(key, {})
		var thing := held.get("thing") as Node3D
		var at := hole.get_global_transform()
		var rect := Rect2(at.origin, hole.size * at.get_scale())
		# A tile partly out of the list's window keeps its thing: at rest a thing
		# stands wholly BEHIND the panel's face, seen only through its tile's hole,
		# and the list clips the hole at its edge, so the panel itself hides the
		# rest. What would come out past the edge is what comes forward out of
		# the panel: the lift when it is pointed at and the turn to another color.
		# A cut tile does neither (2026-11-29; before, it showed its flat art).
		var whole := clip.encloses(rect)
		var in_view := not hidden and tile.is_visible_in_tree() and clip.intersects(rect)
		# But only where the panel goes on past the cut by as much as the box is deep:
		# there the solid panel hides what is behind it. At the bottom the list runs
		# to the panel's own edge, and a cut tile's box and its cable hung out under
		# the menu, seen from above (Quest, 2026-11-29); there it shows its picture.
		if in_view and not whole and not _hidden_by_panel(key, rect, clip, vp, m_per_px, held):
			in_view = false
		if not whole:
			_lifts[key] = 0.0
		# A tile in view with no thing asks for it, every placing: an ask put off
		# (nothing built in front of the player) or let go is then asked again
		# once it can be met, not only when the tile is filled. A token's thing is
		# asked for only from here, the first time its tile is in view.
		if in_view and not is_instance_valid(thing):
			missing += 1
			if want.has("token"):
				_baker.request_token_thing(str(want["token"]))
			elif want.has("rom"):
				_baker.request_thing(str(want["systemid"]), str(want["rom"]), str(want["label"]), bool(want["as_case"]))
		# Its thing is being made: the flat picture says so until it stands.
		_mark_making(hole, in_view and not is_instance_valid(thing) and _is_making(want))
		# Mid turn (turn_to): the one leaving and the one arriving, side by side.
		var leaving := str(want.get("leaving", ""))
		var old_held: Dictionary = _things.get(leaving, {}) if not leaving.is_empty() else {}
		var old_thing := old_held.get("thing") as Node3D
		if not leaving.is_empty() and (not is_instance_valid(old_thing) or not whole):
			want.erase("leaving")
			leaving = ""
		if not leaving.is_empty() and not standing.has(leaving):
			var arrived := is_instance_valid(thing) and not standing.has(key)
			# Quick away and eased to rest: it starts at once and settles.
			var slide := 1.0 - pow(1.0 - clampf(float(want.get("slide", 0.0)), 0.0, 1.0), 2.5) if arrived else 0.0
			var dir := float(want.get("dir", 1.0))
			art.visible = false
			hole.visible = true
			standing[leaving] = true
			_stand(old_thing, old_held, leaving, rect, vp, screen, m_per_px, curve,
				-dir, not arrived, slide)
			if arrived:
				standing[key] = true
				boxed[key] = true
				_things.erase(key)
				_things[key] = held
				_stand(thing, held, key, rect, vp, screen, m_per_px, curve,
					dir, true, 1.0 - slide)
			else:
				boxed[leaving] = true
			continue
		var show := in_view and is_instance_valid(thing) and not standing.has(key)
		# Its thing has just flown out into the room: the box stays open and
		# empty until the next one arrives, not back to the flat picture and out
		# of it again. Not for ever: a thing that cannot be made here never comes.
		var waiting := in_view and not is_instance_valid(thing) and _regrow.has(key) 			and _dug.has(key) and is_instance_valid(_cubbies.get(key))
		if waiting and Time.get_ticks_msec() - int(_regrow[key]) > REGROW_KEPT_MS:
			print("[TileStage] %s: nothing came for its empty box in %d ms, back to its picture" % [key, REGROW_KEPT_MS])
			_let_go(key)
			waiting = false
		art.visible = not (show or waiting)
		hole.visible = show or waiting
		if waiting:
			boxed[key] = true
			_dig(key, _flat_of(rect, vp, screen), rect.size.x * m_per_px, rect.size.y * m_per_px,
				float(_dug[key]), curve)
		if not show:
			continue
		standing[key] = true
		boxed[key] = true
		# Standing is being wanted: to the young end, so what is let go first is
		# what has been off screen longest.
		_things.erase(key)
		_things[key] = held
		_stand(thing, held, key, rect, vp, screen, m_per_px, curve)
	for key: String in _things:
		var thing := (_things[key] as Dictionary)["thing"] as Node3D
		if is_instance_valid(thing):
			thing.visible = standing.has(key) and not debug_hide_things
	_dress_backdrops()
	# Every box, an empty one waiting for its next thing among them.
	for key: String in _cubbies:
		var cubby := _cubbies[key] as Node3D
		if is_instance_valid(cubby):
			cubby.visible = boxed.has(key)
	_light.visible = not standing.is_empty()
	if standing.is_empty():
		_hover_key = ""
	# Tiles in view still waiting: placed again in a second, so a thing that
	# arrives or becomes buildable is taken up without anyone touching the menu.
	if missing > 0:
		_retry_soon()


func _retry_soon() -> void:
	if _retrying:
		return
	_retrying = true
	await get_tree().create_timer(1.0).timeout
	_retrying = false
	if is_inside_tree():
		place()


var _retrying := false


## A turn's carousel: `ring` is how far round the thing has gone from the
## middle of its box (0) to the wall on `to_side` (1), as on a turntable seen from
## the front: sideways, back into the box and smaller as it goes, and gone in
## the last of it. `with_box` is false for a thing standing in another's box.
func _stand(thing: Node3D, held: Dictionary, key: String, rect: Rect2, vp: Vector2, screen: Vector2,
		m_per_px: float, curve: CurvedPanel, to_side := 0.0, with_box := true, ring := 0.0) -> void:
	var cost := MenuFrameCosts.begin()
	_stand_now(thing, held, key, rect, vp, screen, m_per_px, curve, to_side, with_box, ring)
	MenuFrameCosts.end("stand " + str(held.get("kind", "")), cost)


func _stand_now(thing: Node3D, held: Dictionary, key: String, rect: Rect2, vp: Vector2, screen: Vector2,
		m_per_px: float, curve: CurvedPanel, to_side := 0.0, with_box := true, ring := 0.0) -> void:
	var box: AABB = held["box"]
	var lift := float(_lifts.get(key, 0.0)) * (1.0 - ring)
	var shift := to_side * sin(ring * PI * 0.5) * 0.40
	var share := lerpf(1.0, 0.3, ring) * (1.0 - smoothstep(0.8, 1.0, ring))
	# Growing into a box another just left: from nothing, quick and eased to rest.
	if _grows.has(key):
		share *= 1.0 - pow(1.0 - clampf(float(_grows[key]), 0.0, 1.0), 3.0)
	var fitted := rest_fit(box, str(held["kind"]), rect.size.x * m_per_px, rect.size.y * m_per_px, depth_cap)
	var faced: Basis = fitted["faced"]
	var span: Vector3 = fitted["span"]
	var fit := float(fitted["fit"])
	var depth := float(fitted["depth"])
	var wide := rect.size.x * m_per_px
	var tall := rect.size.y * m_per_px
	var turn := Basis.from_euler(Vector3(deg_to_rad(TILT.x), deg_to_rad(TILT.y) + _turn_of(key) * lift, 0.0)) * faced
	fit *= 1.0 + 0.12 * lift
	var flat := _flat_of(rect, vp, screen)
	# In the middle of its box; pointed at, it comes forward out of it.
	# Just behind the tile's face, not in the middle of a deep box: seen from
	# in front of the panel's middle, a thing far back in a box off to one
	# side slides toward the middle and is cut off by its own tile's frame.
	var out := lerpf(-(span.z * fit * 0.5 + 0.006), LIFT, lift)
	out -= (1.0 - cos(ring * PI * 0.5)) * depth * 0.55
	var along := flat.x + shift * wide
	var pose := curve.surface_pose(along, flat.y, out) if curve != null \
		else Transform3D(Basis.IDENTITY, Vector3(along, flat.y, out))
	var basis := pose.basis * turn.scaled(Vector3.ONE * fit * maxf(share, 0.001))
	thing.transform = Transform3D(basis, pose.origin - basis * box.get_center())
	if not with_box:
		return

	_dig(key, flat, wide, tall, depth, curve)


## Where a tile's middle is on the panel, in meters from the panel's own.
static func _flat_of(rect: Rect2, vp: Vector2, screen: Vector2) -> Vector2:
	var center_px := rect.get_center()
	return Vector2((center_px.x / vp.x - 0.5) * screen.x, -(center_px.y / vp.y - 0.5) * screen.y)


## How a thing of `kind` whose meshes fill `box` stands in a tile `wide` by
## `tall` (meters) AT REST: `{faced, span, fit, depth}`: how it is turned to
## face out, how much room it takes as it stands, how much it is scaled, and
## how deep its box is dug. `cap` > 0 is the deepest a box may go (depth_cap).
static func rest_fit(box: AABB, kind: String, wide: float, tall: float, cap := 0.0) -> Dictionary:
	var facing: Vector3 = FACING.get(kind, Vector3.ZERO)
	# A thing that stands up (a light gun, a bottle of a console) is seen from
	# its side already: tipping it toward the eye shows the top of a thin edge.
	if kind == "thing" and box.size.y > box.size.z:
		facing = Vector3(8.0, 0.0, 0.0)
	# And one that is thin from the front (a light gun, held as it is aimed)
	# is turned to show its side.
	if kind == "thing" and box.size.x < box.size.z * 0.5 and box.size.x < box.size.y:
		facing = Vector3(4.0, -62.0, 0.0)
		# But not a cabinet with a seat or a bike before it, whose side is a bare panel:
		# from the front and a little round, so what stands before it is seen as well.
		if box.size.y > FLOOR_TALL:
			facing = Vector3(8.0, -18.0, 0.0)
	var faced := Basis.from_euler(Vector3(deg_to_rad(facing.x), deg_to_rad(facing.y), deg_to_rad(facing.z)))
	# The thing as it stands AT REST: what has to fit its tile's recess,
	# across, up and in depth. Measured as it stands while it turns, the box
	# was dug to a new depth every frame it was pointed at, and the thing
	# swelled and shrank with it: the box seemed to change shape under it.
	var rest := Basis.from_euler(Vector3(deg_to_rad(TILT.x), deg_to_rad(TILT.y), 0.0)) * faced
	var low := Vector3.INF
	var high := -Vector3.INF
	for i in 8:
		var corner := rest * (box.get_endpoint(i) - box.get_center())
		low = low.min(corner)
		high = high.max(corner)
	var span := high - low
	# Fitted to the tile's face first; the box is then as deep as that needs,
	# and only a thing too deep even for the deepest box is made smaller.
	# A thing lying tipped comes toward the eye as well as across the tile, and
	# what is nearer is drawn larger: it is given a little more room.
	var fill := FILL if not (kind in ["thing", "cable"]) else FILL * 0.88
	var fit := minf(wide * fill / maxf(span.x, 0.0001), tall * fill / maxf(span.y, 0.0001))
	# Only a spawned thing gets the deeper box. A game's case or cartridge is
	# thin, fits the shallow one, and is held to it: turned as it is while
	# pointed at, a case let grow to its face came out of its tile twice the size.
	var deepest := MAX_DEPTH if kind in ["thing", "cable"] else DEPTH
	var shallowest := DEPTH
	if cap > 0.0:
		deepest = minf(deepest, cap)
		shallowest = minf(shallowest, cap)
	var depth := clampf(span.z * fit / FILL_DEPTH, shallowest, deepest)
	fit = minf(fit, depth * FILL_DEPTH / maxf(span.z, 0.0001))
	return {"faced": faced, "span": span, "fit": fit, "depth": depth}


## key -> how deep its box was dug for the thing that stood in it, before what a
## bent panel adds: what an empty box is dug to again while it waits.
var _dug: Dictionary = {}


## `key`'s box behind its tile: the mouth exactly behind the tile's hole, the back
## `depth` further in.
func _dig(key: String, flat: Vector2, wide: float, tall: float, depth: float, curve: CurvedPanel) -> void:
	_dug[key] = depth
	var mouth := curve.surface_pose(flat.x, flat.y, 0.0) if curve != null \
		else Transform3D(Basis.IDENTITY, Vector3(flat.x, flat.y, 0.0))
	# On a panel that bends round the player, the hole's left and right edges
	# stand a little nearer than its middle, and a box whose flat mouth met the
	# surface at its middle left a slit at each side with the room in it. The
	# box is brought forward to meet the surface at the EDGES of its hole (and
	# is that much deeper); between them its mouth is open, so nothing shows.
	var forward := 0.0
	if curve != null:
		for side: float in [-0.5, 0.5]:
			var edge := curve.surface_pose(flat.x + wide * side, flat.y, 0.0).origin
			forward = maxf(forward, (edge - mouth.origin).dot(mouth.basis.z))
	# Past the thing, the room its little world stands in (_dress).
	var margin := _scenery_margin(depth)
	_depths[key] = depth + forward + margin
	_backs[key] = Vector4(depth + forward, margin, wide, tall)
	# Never past the panel's own edge: the part of a cut tile's box that would
	# be there is behind the list's solid surround anyway, and past the edge it
	# was a gray block hanging under the menu.
	var half := _host.screen_size * 0.5 if is_instance_valid(_host) else Vector2(INF, INF)
	var left := maxf(flat.x - wide * 0.5, -half.x)
	var right := minf(flat.x + wide * 0.5, half.x)
	var bottom := maxf(flat.y - tall * 0.5, -half.y)
	var top := minf(flat.y + tall * 0.5, half.y)
	if right - left < wide - 0.0001 or top - bottom < tall - 0.0001:
		wide = maxf(right - left, 0.001)
		tall = maxf(top - bottom, 0.001)
		flat = Vector2((left + right) * 0.5, (bottom + top) * 0.5)
		mouth = curve.surface_pose(flat.x, flat.y, 0.0) if curve != null \
			else Transform3D(Basis.IDENTITY, Vector3(flat.x, flat.y, 0.0))
	var cubby := _cubby_for(key)
	# Sized along the box's OWN axes. Basis.scaled() scales along the panel's,
	# and a box turned to face in (a bent panel, off to one side) came out
	# sheared and narrower than its hole: a slit of the room down one edge.
	cubby.transform = Transform3D(mouth.basis * Basis.from_scale(Vector3(wide, tall, depth + forward + margin)),
		mouth.origin + mouth.basis.z * forward)
	_dress(key, cubby, wide, tall, depth + forward, margin)


## How deep each held thing's box is (m), as it was last stood: what a cut tile's
## panel has to reach past the cut to hide.
var _depths: Dictionary = {}
## key -> (the thing's depth from the mouth, the room past it, the box's width and
## height), as it was last dug (m): where a cameo's card goes.
var _backs: Dictionary = {}


## How far the eye is taken to have moved toward a cut edge before the things
## are placed again (they are placed on a scroll and four times a second): a
## head that drops a hand's width must not see under the panel to a box.
const EYE_SLACK := 0.15


## Whether what a cut tile keeps out of sight STAYS out of sight: nothing can
## clip a thing in the room at the list's edge, so the panel has to hide it.
##
## It asked only that the panel reach past the list's edge by the box's depth,
## which at the bottom (the list runs to within a status line of the panel's
## edge) it never does: every tile the bottom edge cut, by however little, went
## back to its flat picture. What matters is where the EYE is.
func _hidden_by_panel(key: String, rect: Rect2, clip: Rect2, vp: Vector2, m_per_px: float,
		held: Dictionary = {}) -> bool:
	var per_px := maxf(m_per_px, 0.000001)
	var depth_px := float(_depths.get(key, MAX_DEPTH)) / per_px
	# Where the THING stands in its tile: it is smaller than the tile (a brick in
	# the middle of its box), and it is the thing that must not reach past the
	# panel's edge; the box is cut to the edge (_dig). A tile whose thing has not
	# been made yet is taken at half its size, so that it is asked for at all.
	var body := Rect2(rect.get_center() - rect.size * 0.25, rect.size * 0.5)
	if held.has("box"):
		var fitted := rest_fit(held["box"], str(held.get("kind", "")), rect.size.x * per_px, rect.size.y * per_px, depth_cap)
		var took := Vector2((fitted["span"] as Vector3).x, (fitted["span"] as Vector3).y) * float(fitted["fit"]) / per_px
		body = Rect2(rect.get_center() - took * 0.5, took)
		depth_px = float(fitted["depth"]) / per_px
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera == null or not is_instance_valid(_host):
		return cut_hidden(rect, clip, vp, depth_px, Vector3.INF, 0.0, body)
	# The eye in the panel's own pixels: x right, y DOWN, z out toward the viewer.
	var eye := _host.to_local(camera.global_position)
	var screen := _host.screen_size
	var eye_px := Vector3((eye.x / maxf(screen.x, 0.0001) + 0.5) * vp.x,
		(0.5 - eye.y / maxf(screen.y, 0.0001)) * vp.y, eye.z / maxf(m_per_px, 0.000001))
	return cut_hidden(rect, clip, vp, depth_px, eye_px, EYE_SLACK / per_px, body)


## The rule, in the panel's pixels (`eye` INF when there is no camera to ask).
## On each side the list cuts the tile:
##   - the THING (`body`, where it stands in the tile; the whole tile when not
##     given) must not reach past the PANEL's own edge there: it would stand out
##     past the menu. The box is cut to that edge (_dig);
##   - and its far corner (`depth` behind the panel, at the nearer of the
##     body's edge and the panel's) must not be seen past the panel's edge from
##     the eye, moved `slack` toward that side. From an eye on the panel's side
##     of that edge it never is; with no eye to ask, the panel must reach past
##     the body by the depth.
static func cut_hidden(rect: Rect2, clip: Rect2, vp: Vector2, depth: float, eye: Vector3, slack: float,
		body: Rect2 = Rect2()) -> bool:
	if not body.has_area():
		body = rect
	# [is it cut here, the body's edge, the panel's edge, the eye along that axis,
	#  +1 when "past the edge" is the larger number]
	var sides := [
		[rect.position.y < clip.position.y, body.position.y, 0.0, eye.y - slack, -1.0],
		[rect.end.y > clip.end.y, body.end.y, vp.y, eye.y + slack, 1.0],
		[rect.position.x < clip.position.x, body.position.x, 0.0, eye.x - slack, -1.0],
		[rect.end.x > clip.end.x, body.end.x, vp.x, eye.x + slack, 1.0],
	]
	for side: Array in sides:
		if not bool(side[0]):
			continue
		var tile_edge := float(side[1])
		var panel_edge := float(side[2])
		var way := float(side[4])
		if (tile_edge - panel_edge) * way > 0.0:
			return false
		if not eye.is_finite() or eye.z <= 0.0:
			if (panel_edge - tile_edge) * way < depth:
				return false
			continue
		# Where the sight line to the box's far corner crosses the panel's face.
		var eye_at := float(side[3])
		var crosses := eye_at + (tile_edge - eye_at) * eye.z / (eye.z + depth)
		if (crosses - panel_edge) * way > 0.0:
			return false
	return true


## The box behind one tile, made the first time its thing stands.
func _cubby_for(key: String) -> MeshInstance3D:
	var cubby := _cubbies.get(key) as MeshInstance3D
	if is_instance_valid(cubby):
		return cubby
	if _cubby_mesh == null:
		_cubby_mesh = _make_cubby_mesh()
	prepare_shared()
	cubby = MeshInstance3D.new()
	cubby.name = "Cubby"
	cubby.mesh = _cubby_mesh
	cubby.material_override = _cubby_material
	cubby.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(cubby)
	_cubbies[key] = cubby
	return cubby


## An open box one unit wide and tall and one deep, its mouth on z = 0 and its
## back at z = -1: four walls and a back, no front. Colored by vertex, the
## walls from the tile's own color at the mouth down to near black at the back,
## which is what makes a flat-shaded box read as deep.
static func _make_cubby_mesh(sky_deep := Color(0, 0, 0, 0), ground_deep := Color(0, 0, 0, 0)) -> ArrayMesh:
	var lip := MenuTheme.color(&"tile")
	var deep := MenuTheme.color(&"bg").darkened(0.45)
	deep.a = 1.0
	lip.a = 1.0
	# A box with a little world in it (_cubby_mesh_for): its walls go down into
	# the world's sky above and its ground below, not into the dark.
	var up := sky_deep if sky_deep.a > 0.0 else deep
	var down := ground_deep if ground_deep.a > 0.0 else deep
	up.a = 1.0
	down.a = 1.0
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	# Into the box: the shader tells the walls apart by it.
	var normals := PackedVector3Array()
	# What each wall faces: the box's middle, until the collar is added.
	var aim := {"at": Vector3(0.0, 0.0, -0.5)}
	var quad := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3, ca: Color, cb: Color,
			cc: Color, cd: Color) -> void:
		var middle: Vector3 = aim["at"]
		# Each triangle is wound to face INTO the box, so that with back faces
		# culled a wall is drawn from inside and not at all from outside. Drawn
		# from both sides, the box stood out behind the panel as a gray block
		# to anyone who looked at the menu from the side or from behind.
		for tri: Array in [[[a, ca], [b, cb], [c, cc]], [[a, ca], [c, cc], [d, cd]]]:
			var p0: Vector3 = tri[0][0]
			var p1: Vector3 = tri[1][0]
			var p2: Vector3 = tri[2][0]
			# Godot's front face is the clockwise one: the side the
			# counterclockwise normal points AWAY from.
			if (p1 - p0).cross(p2 - p0).dot(middle - p0) > 0.0:
				tri = [tri[0], tri[2], tri[1]]
			var inward := (p1 - p0).cross(p2 - p0).normalized()
			if inward.dot(middle - p0) < 0.0:
				inward = -inward
			for item: Array in tri:
				verts.append(item[0])
				colors.append(item[1])
				normals.append(inward)
	var l := -0.5
	var r := 0.5
	var t := 0.5
	var b := -0.5
	# Back, then left, right, top and bottom walls (mouth edge first).
	quad.call(Vector3(l, b, -1), Vector3(r, b, -1), Vector3(r, t, -1), Vector3(l, t, -1), down, down, up, up)
	quad.call(Vector3(l, b, 0), Vector3(l, b, -1), Vector3(l, t, -1), Vector3(l, t, 0), lip, down, up, lip)
	quad.call(Vector3(r, b, 0), Vector3(r, b, -1), Vector3(r, t, -1), Vector3(r, t, 0), lip, down, up, lip)
	quad.call(Vector3(l, t, 0), Vector3(l, t, -1), Vector3(r, t, -1), Vector3(r, t, 0), lip, up, up, lip)
	quad.call(Vector3(l, b, 0), Vector3(l, b, -1), Vector3(r, b, -1), Vector3(r, b, 0), lip, down, down, lip)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## How far `key`'s thing is turned, as the nearest way round: let go of, it
## settles back through half a turn at most, never unwinds every turn it made.
func _turn_of(key: String) -> float:
	return wrapf(float(_spins.get(key, 0.0)), -PI, PI)


## Closing the menu hides the panel in the ROOM; its list stays "visible" in the
## panel's own SubViewport, so nothing the list says can tell. The stage is the
## panel's child and is told. Shut, it does nothing a frame: six stages polling
## every tile four times a second were in the slowest frames of a room nobody had
## opened the menu in (Quest, 2026-12-23). What is still to be built is still
## asked for meanwhile (_retry_soon), so a menu opens on things already standing.
func _ready() -> void:
	set_process(is_visible_in_tree())


func _notification(what: int) -> void:
	if what != NOTIFICATION_VISIBILITY_CHANGED or not is_inside_tree():
		return
	var shown := is_visible_in_tree()
	if shown == is_processing():
		return
	set_process(shown)
	if shown:
		# Whatever changed meanwhile is stood on the first frame, not at the next poll.
		_poll = 0.25
	else:
		_settle()


## Run a frame's step, if there is anyone to see it.
func _wake() -> void:
	if is_visible_in_tree():
		set_process(true)


## Going out of sight in the middle of something: every thing back at rest in its
## box, or the menu opened again on one still hanging out of its tile.
func _settle() -> void:
	var moved := not _hover_key.is_empty() or not _grows.is_empty()
	for key: String in _lifts:
		moved = moved or not is_zero_approx(float(_lifts[key]))
	_hover_key = ""
	_lifts.clear()
	_spins.clear()
	_grows.clear()
	if is_instance_valid(_cameo):
		_cameo.queue_free()
	if _cameo_owner == self:
		_cameo_over()
	if moved:
		place()


func _process(delta: float) -> void:
	var cost := MenuFrameCosts.begin()
	_process_stage(delta)
	MenuFrameCosts.end("stage process", cost)


func _process_stage(delta: float) -> void:
	# Something opening over the list has no signal of its own to hear.
	_poll += delta
	var moving := false
	for key: String in _things:
		var goal := 1.0 if key == _hover_key else 0.0
		var lift := float(_lifts.get(key, 0.0))
		if is_equal_approx(lift, goal):
			continue
		_lifts[key] = move_toward(lift, goal, delta * 5.0)
		moving = true
	for key: String in _grows.keys():
		_grows[key] = float(_grows[key]) + delta / GROW_TIME
		if float(_grows[key]) >= 1.0:
			_grows.erase(key)
		moving = true
	# A turn in progress: it runs once the arriving thing has been built.
	for tile: Control in _live_tiles():
		var want: Dictionary = _tiles[tile]
		if not want.has("leaving"):
			continue
		if _things.has(str(want["key"])):
			want["slide"] = float(want.get("slide", 0.0)) + delta / TURN_TIME
			if float(want["slide"]) >= 1.0:
				want.erase("leaving")
		moving = true
	if not _hover_key.is_empty():
		_spins[_hover_key] = float(_spins.get(_hover_key, 0.0)) + delta * SPIN_RATE
		moving = true
	# Back in its box, a thing starts from rest the next time.
	for key: String in _spins.keys():
		if key != _hover_key and is_zero_approx(float(_lifts.get(key, 0.0))):
			_spins.erase(key)
	if moving or _poll >= 0.25:
		_poll = 0.0
		place()
	_run_cameo()


# ── The little world behind the thing ─────────────────────────────────────────
## Each box is dug past its thing by a margin, and in that margin stands a scene
## (Tools/art/gen_tile_scenes.py): a park in spring, a farm, a lighthouse at dusk,
## in four to six flat layers, each a card across the box at its own depth. A
## head that moves sees round them as it sees round the thing: parallax, real.
## Every card is behind the thing's deepest point at rest, so nothing of the
## scene can come in front of it. The cards are the box's children, so a card
## 1 by 1 at the box's z = -f fills the box across at that depth, and goes, bends
## and is freed with it. They move by the shader's TIME alone: nothing here steps
## them.

const TileScenes := preload("res://Scripts/UI/spawn_menu/tile_scene_variants.gd")
const LAYER_SHADER := preload("res://Shaders/tile_scene_layer.gdshader")
const SceneBackdrop := preload("res://Scripts/UI/spawn_menu/tile_scene_backdrop.gd")
## How far past the thing's depth a box goes for its scene, and the clear air
## between the thing's deepest point and the nearest card.
const SCENERY_MARGIN := 0.045
const SCENERY_GAP := 0.004
## The fewest meters a card layer needs: a stage with less (a card's shallow
## depth_cap) shows the plain box.
const SCENERY_LEAST := 0.012

## "scene/layer" -> its material, shared by every tile showing that scene.
static var _layer_materials: Dictionary = {}
static var _card_mesh: QuadMesh = null
## scene index (-1 the plain box) -> the box's mesh, its walls in that world's colors.
static var _cubby_meshes: Dictionary = {}
## key -> the scene its box shows, once settled (turn_to passes it on).
var _scene_of: Dictionary = {}


## Off: in the menu the worlds pulled the eye from the things (2026-12-07). The art,
## its generator and all of this are kept for another try; a probe turns it on.
const SCENERY_SHIPPED := false
static var scenery_forced := false


static func scenery_on() -> bool:
	return (SCENERY_SHIPPED or scenery_forced) and AppPrefs.menu_tile_scenery \
		and not TileScenes.ALL.is_empty()


static func _prepare_scenery() -> void:
	if _card_mesh != null:
		return
	_card_mesh = QuadMesh.new()
	# A hair over the box's width, so no seam opens at a wall.
	_card_mesh.size = Vector2(1.002, 1.002)
	# The shader made with the menu, as the boxes' is (prepare_shared).
	var warm := ShaderMaterial.new()
	warm.shader = LAYER_SHADER
	warm.get_rid()


## Which scene a key's box shows: picked by the key, so the same tile shows the
## same world every time the menu is opened, and settled once picked.
func _scene_index(key: String) -> int:
	if _scene_of.has(key):
		return int(_scene_of[key])
	var count := TileScenes.ALL.size()
	var index := posmod(key.hash(), count) if count > 0 else -1
	_scene_of[key] = index
	return index


func _scenery_margin(depth: float) -> float:
	if not scenery_on():
		# Room only for the robot gamer's card (_run_cameo), behind the thing.
		var room := CAMEO_MARGIN
		if depth_cap > 0.0:
			room = clampf(depth_cap - depth, 0.0, CAMEO_MARGIN)
		return room if room >= CAMEO_MARGIN * 0.5 else 0.0
	if depth_cap > 0.0:
		var room := clampf(depth_cap - depth, 0.0, SCENERY_MARGIN)
		return room if room >= SCENERY_LEAST else 0.0
	return SCENERY_MARGIN


## The part of a scene's square a tile `aspect` wide for its height shows: all of
## its height when it is narrower than square, all of its width and the bottom
## (the ground, where things happen) when it is wider.
static func crop_for(aspect: float) -> Vector4:
	aspect = maxf(aspect, 0.05)
	if aspect >= 1.0:
		return Vector4(0.0, 1.0 - 1.0 / aspect, 1.0, 1.0 / aspect)
	return Vector4(0.5 - aspect * 0.5, 0.0, aspect, 1.0)


static func _layer_material(scene: int, layer: Dictionary) -> ShaderMaterial:
	var id := "%d/%s" % [scene, layer["name"]]
	var made := _layer_materials.get(id) as ShaderMaterial
	if made != null:
		return made
	made = ShaderMaterial.new()
	made.shader = LAYER_SHADER
	made.set_shader_parameter(&"sheet", load(str(layer["sheet"])))
	made.set_shader_parameter(&"frames", int(layer["frames"]))
	made.set_shader_parameter(&"cycle_s", float(layer["cycle_s"]))
	made.set_shader_parameter(&"loop_s", TileScenes.LOOP_S)
	made.set_shader_parameter(&"cell", Vector2i(TileScenes.SIZE, TileScenes.SIZE))
	made.set_shader_parameter(&"rows", layer["rows"])
	made.set_shader_parameter(&"scroll", layer["scroll"])
	_layer_materials[id] = made
	return made


## Where a card `layer_depth` (0 the back wall, 1 nearest) stands, as a share of
## the box's whole depth: between the thing's deepest point (`front` meters in)
## and the back wall (`front + margin`).
static func card_z(layer_depth: float, front: float, margin: float) -> float:
	var total := front + margin
	var z := front + SCENERY_GAP + (margin - SCENERY_GAP) * (1.0 - layer_depth)
	return -minf(z, total - 0.0005) / maxf(total, 0.0001)


## Stand `key`'s scene in its box, `front` meters of it the thing's and `margin`
## more for the scene; or take it away (scenery off, no room).
func _dress(key: String, cubby: MeshInstance3D, wide: float, tall: float, front: float, margin: float) -> void:
	var holder := cubby.get_node_or_null("Scenery") as Node3D
	# The room past the thing is dug for the cameo's card too (CAMEO_MARGIN): a world
	# only when the scenery is on.
	var scene := _scene_index(key) if margin > 0.0 and scenery_on() else -1
	var mesh := _cubby_mesh_for(scene)
	if cubby.mesh != mesh:
		cubby.mesh = mesh
	if scene < 0:
		if holder != null:
			holder.visible = false
		return
	if holder != null and int(holder.get_meta(&"scene", -1)) != scene:
		holder.free()
		holder = null
	if holder == null:
		holder = _build_scenery(scene)
		cubby.add_child(holder)
	holder.visible = true
	var crop := crop_for(wide / maxf(tall, 0.0001))
	var at := Vector3(front, margin, crop.w * 7.0 + crop.z * 13.0 + crop.x)
	if holder.get_meta(&"at", Vector3.INF) == at:
		return
	holder.set_meta(&"at", at)
	holder.set_meta(&"front", front)
	holder.set_meta(&"margin", margin)
	holder.set_meta(&"crop", crop)
	holder.set_meta(&"wide", wide)
	holder.set_meta(&"tall", tall)
	for card: Node in holder.get_children():
		var shown := card as MeshInstance3D
		if shown == null or not shown.has_meta(&"depth"):
			continue
		shown.position = Vector3(0.0, 0.0, card_z(float(shown.get_meta(&"depth")), front, margin))
		shown.set_instance_shader_parameter(&"crop", crop)


static func _build_scenery(scene: int) -> Node3D:
	_prepare_scenery()
	var holder := Node3D.new()
	holder.name = "Scenery"
	holder.set_meta(&"scene", scene)
	var info: Dictionary = TileScenes.ALL[scene]
	for layer: Dictionary in info["layers"]:
		var card := MeshInstance3D.new()
		card.name = str(layer["name"])
		card.mesh = _card_mesh
		card.material_override = _layer_material(scene, layer)
		card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		card.set_meta(&"depth", float(layer["depth"]))
		holder.add_child(card)
	return holder


## The box's walls: the tile's own color at the mouth, going down into the world's
## sky above and its ground below (or near black, the plain box).
static func _cubby_mesh_for(scene: int) -> ArrayMesh:
	var made := _cubby_meshes.get(scene) as ArrayMesh
	if made != null:
		return made
	if scene < 0:
		made = _make_cubby_mesh()
	else:
		var info: Dictionary = TileScenes.ALL[scene]
		# sRGB, as the theme's colors are: the box's shader reads them so.
		var sky := (info["wall_sky"] as Color).darkened(0.35)
		var ground := (info["wall_ground"] as Color).darkened(0.35)
		made = _make_cubby_mesh(sky, ground)
	_cubby_meshes[scene] = made
	return made


# ── The robot gamer's cameo ───────────────────────────────────────────────────
## Now and then (a minute and a half to three apart, never two at once across
## every stage) the robot gamer crosses one whole tile on the page in a few
## seconds, on a jet ski, a vine, a balloon..., and is gone (TileCameo). Always
## BEHIND the thing: on a card across the back of its box, in a little room dug
## past the thing for it (CAMEO_MARGIN), or under a tile's picture. A tile whose
## thing stands is picked first: a game's picture is often its box, solid, and
## would hide it all.

const TileCameo := preload("res://Scripts/UI/spawn_menu/tile_cameo.gd")
const Cameos := preload("res://Scripts/UI/spawn_menu/tile_cameo_variants.gd")
const CAMEO_FIRST_MS := Vector2i(30000, 75000)
const CAMEO_EVERY_MS := Vector2i(90000, 180000)
## How far past the thing every box is dug, for the cameo's card (m).
const CAMEO_MARGIN := 0.012

static var _cameo_owner: MenuTileStage = null
static var _cameo_next_ms := -1
static var _cameo_pick := -1
## The cameo being read in the background (its sheet), before it plays.
static var _cameo_loading := -1
var _cameo: Node = null
## This stage's own wait after finding no whole tile: the shared time is not
## pushed back, or a stage with nothing on screen would hold off every other.
var _cameo_retry_ms := 0


## A probe's and a debug key's way in: the next cameo now, `pick` of
## tile_cameo_variants.gd's ALL (-1 any).
static func cameo_now(pick := -1) -> void:
	# One already playing, or a sheet on its way, gives way to this one.
	if is_instance_valid(_cameo_owner):
		var playing: Variant = _cameo_owner.get(&"_cameo")
		if playing is Node and is_instance_valid(playing):
			(playing as Node).queue_free()
		_cameo_owner.set(&"_cameo", null)
		_cameo_owner = null
	_cameo_loading = -1
	_cameo_next_ms = 0
	_cameo_pick = pick


func _run_cameo() -> void:
	if is_instance_valid(_cameo):
		if not (_cameo.call(&"showing") as bool):
			_cameo.queue_free()
		return
	if _cameo_owner == self:
		_cameo_over()
	var now := Time.get_ticks_msec()
	if _cameo_next_ms < 0:
		_cameo_next_ms = now + randi_range(CAMEO_FIRST_MS.x, CAMEO_FIRST_MS.y)
		return
	if now < _cameo_next_ms or now < _cameo_retry_ms or Cameos.ALL.is_empty() \
			or (is_instance_valid(_cameo_owner) and _cameo_owner != self):
		return
	# Its sheet read off the main thread first: a frame spent reading it is a stutter.
	if _cameo_loading < 0:
		_cameo_loading = _cameo_pick if _cameo_pick >= 0 else randi() % Cameos.ALL.size()
		_cameo_pick = -1
		ResourceLoader.load_threaded_request(str(Cameos.ALL[_cameo_loading]["sheet"]))
	var path := str(Cameos.ALL[_cameo_loading]["sheet"])
	var status := ResourceLoader.load_threaded_get_status(path)
	if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return
	if status != ResourceLoader.THREAD_LOAD_LOADED:
		push_warning("[TileStage] a cameo's sheet would not load: %s" % path)
		_cameo_loading = -1
		_cameo_next_ms = now + randi_range(CAMEO_EVERY_MS.x, CAMEO_EVERY_MS.y)
		return
	# A whole tile on the page: one whose thing stands, with room behind it, first.
	var boxes: Array[String] = []
	var pictures: Array[Control] = []
	var clip := Rect2()
	var scroll := _scroll()
	if scroll != null:
		var window := scroll.get_global_transform()
		clip = Rect2(window.origin, scroll.size * window.get_scale())
	for tile: Control in _live_tiles():
		var want: Dictionary = _tiles[tile]
		var hole := want["hole"] as Control
		var art := want["art"] as Control
		if not tile.is_visible_in_tree():
			continue
		var at := hole.get_global_transform()
		var rect := Rect2(at.origin, hole.size * at.get_scale())
		if scroll != null and not clip.encloses(rect):
			continue
		var key := str(want["key"])
		var cubby := _cubbies.get(key) as MeshInstance3D
		var back: Vector4 = _backs.get(key, Vector4.ZERO)
		if hole.visible and is_instance_valid(cubby) and cubby.visible and back.y > 0.0:
			boxes.append(key)
		elif art != null and art.visible:
			pictures.append(art)
	if boxes.is_empty() and pictures.is_empty():
		# Nothing whole here: another stage may have one, or this one later.
		_cameo_retry_ms = now + 2000
		return
	var info: Dictionary = Cameos.ALL[_cameo_loading]
	var sheet := ResourceLoader.load_threaded_get(path) as Texture2D
	_cameo_loading = -1
	if not boxes.is_empty():
		var key := boxes[randi() % boxes.size()]
		var back: Vector4 = _backs[key]
		var length := back.x + back.y
		# Two thirds of the way back through the room past the thing.
		var z := -(back.x + back.y * 0.67) / length
		_cameo = TileCameo.in_box(info, sheet, _cubbies[key] as Node3D, z, back.z / back.w, _card_mesh)
	else:
		_cameo = TileCameo.under(info, sheet, pictures[randi() % pictures.size()])
	if _cameo != null:
		add_child(_cameo)
		_cameo_owner = self


func _cameo_over() -> void:
	_cameo = null
	if _cameo_owner == self:
		_cameo_owner = null
	_cameo_next_ms = Time.get_ticks_msec() + randi_range(CAMEO_EVERY_MS.x, CAMEO_EVERY_MS.y)


## Under each tile's picture while the picture shows (its thing not standing yet):
## the world its box will hold, drawn flat (TileSceneBackdrop).
func _dress_backdrops() -> void:
	var on := scenery_on()
	for tile: Control in _live_tiles():
		var want: Dictionary = _tiles[tile]
		var art := want["art"] as CanvasItem
		var shown := on and art.visible and not (want["hole"] as Control).visible
		var back := _backdrop_under(art) if shown else _backdrop_of(art)
		if back == null:
			continue
		if shown:
			back.show_scene(_scene_index(str(want["key"])))
		if back.visible != shown:
			back.visible = shown


static func _backdrop_of(art: CanvasItem) -> SceneBackdrop:
	var parent := art.get_parent() if is_instance_valid(art) else null
	return parent.get_node_or_null(SceneBackdrop.NODE_NAME) as SceneBackdrop if parent != null else null


## The backdrop under `art`, made there the first time: where the picture is, and
## drawn just before it. Null when `art` is not a Control in a parent.
static func _backdrop_under(art: CanvasItem) -> SceneBackdrop:
	var picture := art as Control
	if picture == null or picture.get_parent() == null:
		return null
	var made := _backdrop_of(art)
	if made != null:
		return made
	var parent := picture.get_parent()
	made = SceneBackdrop.new()
	made.name = SceneBackdrop.NODE_NAME
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.visible = false
	made.clip_contents = true
	made.anchor_left = picture.anchor_left
	made.anchor_top = picture.anchor_top
	made.anchor_right = picture.anchor_right
	made.anchor_bottom = picture.anchor_bottom
	made.offset_left = picture.offset_left
	made.offset_top = picture.offset_top
	made.offset_right = picture.offset_right
	made.offset_bottom = picture.offset_bottom
	parent.add_child(made)
	parent.move_child(made, picture.get_index())
	return made


static func _hide_backdrop(art: CanvasItem) -> void:
	var back := _backdrop_of(art)
	if back != null:
		back.visible = false


func _exit_tree() -> void:
	if is_instance_valid(_cameo):
		_cameo.queue_free()
	if _cameo_owner == self:
		_cameo_over()
