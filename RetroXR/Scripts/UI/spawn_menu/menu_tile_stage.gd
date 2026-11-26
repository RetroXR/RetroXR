## MenuTileStage — the game itself standing in front of its tile, in the room.
##
## A tile's picture is a picture OF a 3D thing, lying flat on the panel. In a
## headset the panel is a real surface a meter away, and the thing can simply
## be there: the cartridge or the case, at about its true size, a couple of
## centimeters off the tile, with real depth from each eye. The one being
## pointed at lifts toward the hand and turns.
##
## That is a handful of small meshes on screen: drawing them is nothing to a
## Quest. What costs is BUILDING one, and MenuThumbBaker already builds each to
## take its picture, so it hands the thing over here instead of freeing it
## (`taker`); for a game whose picture was saved on an earlier run the stage
## asks for the thing alone. One at a time, at the baker's pace.
##
## A thing stands in the room, so the list cannot clip it. It is therefore
## shown only where its tile's picture is wholly inside the list; at the list's
## edge, behind a page or a card that opened over the list, and until the thing
## has been built, the tile shows its baked picture, which is the same thing
## from the same side. The swap is the picture gaining depth.
##
## Things here are scenery: frozen, in no group, with no collision (the laser
## passes through them to the tile behind) and their scripts stopped. They are
## children of the panel, so they move, turn and curve with it for free, and
## they are placed again only when the list scrolls or resizes.
class_name MenuTileStage
extends Node3D

## How far off the panel a thing's back stands, and how far the one pointed at
## comes forward.
const STAND_OFF := 0.006
const LIFT := 0.035
## The share of its tile's picture a thing may fill.
const FILL := 0.86
## Things kept built: a screenful and a row either side.
const KEEP := 30
## Its own render layer, so the stage's light falls on these and nothing else.
const LIGHT_LAYER := 1 << 11
## How a thing is turned to face out of the panel, by kind, before its tilt.
const FACING := {
	"cartridge": Vector3.ZERO,
	"case": Vector3.ZERO,
	"disc": Vector3(90.0, 0.0, 0.0),
}
const TILT := Vector3(-8.0, -20.0, 0.0)

var _host: XRToolsViewport2DIn3D = null
var _list: VirtualRowList = null
var _baker: MenuThumbBaker = null
## key -> {thing, kind, box}, most recently wanted last.
var _things: Dictionary = {}
## tile (Control) -> {key, picture (Control), art (CanvasItem)}.
var _tiles: Dictionary = {}
var _light: OmniLight3D = null
## The key being pointed at, how far its lift has got (0..1) and its turn.
var _hover_key := ""
var _lifts: Dictionary = {}
var _spin := 0.0
var _poll := 0.0
## Anything that covers the list hides every thing: set by the tiles' owner.
var covered: Callable = Callable()


static func enabled() -> bool:
	return AppPrefs.menu_live_3d and MenuThumbBaker.enabled()


static func key_of(rom_path: String, as_case: bool) -> String:
	return "%s|%s" % [rom_path, as_case]


func setup(host: XRToolsViewport2DIn3D, list: VirtualRowList, baker: MenuThumbBaker) -> void:
	_host = host
	_list = list
	_baker = baker
	baker.taker = _take
	_light = OmniLight3D.new()
	_light.name = "TileLight"
	_light.shadow_enabled = false
	_light.omni_range = 2.2
	_light.light_energy = 1.3
	_light.light_cull_mask = LIGHT_LAYER
	_light.position = Vector3(0.0, 0.25, 0.75)
	_light.visible = false
	add_child(_light)
	var bar := _scroll().get_v_scroll_bar() if _scroll() != null else null
	if bar != null:
		bar.value_changed.connect(func(_v: float) -> void: place())
	list.resized.connect(place)
	list.visibility_changed.connect(place)
	var curve := host.get_node_or_null("CurvedPanel") as CurvedPanel
	if curve != null:
		curve.curve_changed.connect(place)
	print("[TileStage] live 3D on tiles: up to %d things kept" % KEEP)


func _scroll() -> ScrollContainer:
	var node: Node = _list.get_parent() if is_instance_valid(_list) else null
	while node != null:
		if node is ScrollContainer:
			return node
		node = node.get_parent()
	return null


## This tile now stands for this game: `picture` is where the thing goes and
## `art` what is hidden while it is there. An empty rom path clears the tile.
func assign(tile: Control, picture: Control, art: CanvasItem, systemid: String, rom_path: String,
		label: String, as_case: bool, inset_right := 0.0) -> void:
	if rom_path.is_empty():
		_tiles.erase(tile)
		art.visible = true
		return
	var key := key_of(rom_path, as_case)
	_tiles[tile] = {"key": key, "picture": picture, "art": art, "inset": inset_right}
	if _things.has(key):
		# Wanted again: to the young end.
		var held: Dictionary = _things[key]
		_things.erase(key)
		_things[key] = held
	else:
		_baker.request_thing(systemid, rom_path, label, as_case)
	place.call_deferred()


func hover(tile: Control, on: bool) -> void:
	var key := str((_tiles.get(tile, {}) as Dictionary).get("key", ""))
	if on:
		_hover_key = key
	elif _hover_key == key:
		_hover_key = ""
	set_process(true)


## The baker built a thing: take it if a tile still wants it.
func _take(job: Dictionary, thing: Node3D) -> bool:
	var key := key_of(str(job["rom_path"]), bool(job["as_case"]))
	var wanted := false
	for tile: Control in _tiles:
		wanted = wanted or str((_tiles[tile] as Dictionary)["key"]) == key
	if not wanted or _things.has(key) or not is_instance_valid(_host):
		return false
	_strip(thing)
	thing.visible = false
	add_child(thing)
	_things[key] = {"thing": thing, "kind": str(job.get("kind", "cartridge")),
		"box": MenuThumbBaker.visual_box(thing)}
	var over := _things.size() - KEEP
	if over > 0:
		for old: String in _things.keys().slice(0, over):
			var gone := (_things[old] as Dictionary)["thing"] as Node3D
			if is_instance_valid(gone):
				gone.queue_free()
			_things.erase(old)
			_lifts.erase(old)
	place()
	return true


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
		var drawn := node as VisualInstance3D
		if drawn != null:
			drawn.layers |= LIGHT_LAYER
		var mesh := node as GeometryInstance3D
		if mesh != null:
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## True while nothing may stand on the list: it is hidden, or something is over it.
func _hidden() -> bool:
	if not is_instance_valid(_list) or not _list.is_visible_in_tree() or not enabled():
		return true
	return covered.is_valid() and bool(covered.call())


## Stand every thing in front of its tile, or put it away and show the picture.
func place() -> void:
	if not is_instance_valid(_host) or not is_inside_tree():
		return
	var hidden := _hidden()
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
	var standing := {}
	for tile: Control in _tiles.keys():
		if not is_instance_valid(tile):
			_tiles.erase(tile)
			continue
		var want: Dictionary = _tiles[tile]
		var art := want["art"] as CanvasItem
		var picture := want["picture"] as Control
		var key := str(want["key"])
		var held: Dictionary = _things.get(key, {})
		var thing := held.get("thing") as Node3D
		var at := picture.get_global_transform()
		var rect := Rect2(at.origin, picture.size * at.get_scale())
		var show := not hidden and is_instance_valid(thing) and tile.is_visible_in_tree() \
			and clip.encloses(rect) and not standing.has(key)
		# The picture's right edge is the tile's column of buttons: the thing
		# stands in what is left, so it never hides one.
		rect.size.x -= float(want["inset"]) * at.get_scale().x
		art.visible = not show
		if not show:
			continue
		standing[key] = true
		_stand(thing, held, key, rect, vp, screen, m_per_px, curve)
	for key: String in _things:
		var thing := (_things[key] as Dictionary)["thing"] as Node3D
		if is_instance_valid(thing):
			thing.visible = standing.has(key)
	_light.visible = not standing.is_empty()
	if standing.is_empty():
		_hover_key = ""


func _stand(thing: Node3D, held: Dictionary, key: String, rect: Rect2, vp: Vector2, screen: Vector2,
		m_per_px: float, curve: CurvedPanel) -> void:
	var box: AABB = held["box"]
	var lift := float(_lifts.get(key, 0.0))
	var facing: Vector3 = FACING.get(str(held["kind"]), Vector3.ZERO)
	var turn := Basis.from_euler(Vector3(deg_to_rad(TILT.x), deg_to_rad(TILT.y) + _spin * lift, 0.0)) \
		* Basis.from_euler(Vector3(deg_to_rad(facing.x), deg_to_rad(facing.y), deg_to_rad(facing.z)))
	# The box as it stands once turned: what has to fit the tile's picture.
	var low := Vector3.INF
	var high := -Vector3.INF
	for i in 8:
		var corner := turn * (box.get_endpoint(i) - box.get_center())
		low = low.min(corner)
		high = high.max(corner)
	var span := high - low
	var fit := minf(rect.size.x * m_per_px * FILL / maxf(span.x, 0.0001),
		rect.size.y * m_per_px * FILL / maxf(span.y, 0.0001)) * (1.0 + 0.18 * lift)
	var center_px := rect.get_center()
	var flat := Vector2((center_px.x / vp.x - 0.5) * screen.x, -(center_px.y / vp.y - 0.5) * screen.y)
	var out := STAND_OFF + span.z * 0.5 * fit + LIFT * lift
	var pose := curve.surface_pose(flat.x, flat.y, out) if curve != null \
		else Transform3D(Basis.IDENTITY, Vector3(flat.x, flat.y, out))
	var basis := pose.basis * turn.scaled(Vector3.ONE * fit)
	thing.transform = Transform3D(basis, pose.origin - basis * box.get_center())


func _process(delta: float) -> void:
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
	if not _hover_key.is_empty():
		_spin += delta * 1.4
		moving = true
	elif not moving:
		_spin = 0.0
	if moving or _poll >= 0.25:
		_poll = 0.0
		place()
