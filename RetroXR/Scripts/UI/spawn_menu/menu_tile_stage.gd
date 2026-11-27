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
## A box goes back further than the panel is thick, so one whose tile is only
## partly inside the list would show past the list's edge from the side. A tile
## gets its box only while its picture is wholly inside the list; at the edge,
## and until its thing has been built, it shows its baked picture, which is the
## same thing from the same side.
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
const LIFT := 0.03
## The share of its box a thing may fill, across and in depth.
const FILL := 0.88
const FILL_DEPTH := 0.80
## Things kept built: a screenful and a row either side.
const KEEP := 30
## Its own render layer, so the stage's light falls on these and nothing else.
const LIGHT_LAYER := 1 << 11
## How a thing is turned to face out of the panel, by kind, before its tilt.
const FACING := {
	"cartridge": Vector3.ZERO,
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
var _cubby_material: StandardMaterial3D = null
var _light: OmniLight3D = null
## The key being pointed at, how far its lift has got (0..1) and its turn.
var _hover_key := ""
var _lifts: Dictionary = {}
var _spin := 0.0
var _poll := 0.0
## Anything that covers the list hides every thing: set by the tiles' owner.
var covered: Callable = Callable()


static func enabled() -> bool:
	return MenuThumbBaker.enabled()


static func key_of(rom_path: String, as_case: bool) -> String:
	return "%s|%s" % [rom_path, as_case]


func setup(host: XRToolsViewport2DIn3D, list: Control, baker: MenuThumbBaker) -> void:
	_host = host
	_list = list
	_baker = baker
	baker.add_taker(_take)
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
	# The stage is the PANEL's child, not the menu's: a menu built again in
	# place (another theme) would leave it standing with nothing behind it.
	list.tree_exited.connect(func() -> void: _leave_with_list.call_deferred())
	list.visibility_changed.connect(place)
	var curve := host.get_node_or_null("CurvedPanel") as CurvedPanel
	if curve != null:
		curve.curve_changed.connect(place)
	print("[TileStage] live 3D on tiles: up to %d things kept" % KEEP)


func _drop_all() -> void:
	for key: String in _things:
		var thing := (_things[key] as Dictionary)["thing"] as Node3D
		if is_instance_valid(thing):
			thing.queue_free()
		var cubby := _cubbies.get(key) as Node3D
		if is_instance_valid(cubby):
			cubby.queue_free()
	print("[TileStage] %d things let go: their list is out of sight" % _things.size())
	_things.clear()
	_cubbies.clear()
	_lifts.clear()
	_hover_key = ""
	for tile: Control in _tiles:
		if is_instance_valid(tile):
			var want: Dictionary = _tiles[tile]
			(want["art"] as CanvasItem).visible = true
			(want["hole"] as Control).visible = false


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
		return
	var key := key_of(rom_path, as_case)
	_tiles[tile] = {"key": key, "hole": hole, "art": art}
	if _things.has(key):
		# Wanted again: to the young end.
		var held: Dictionary = _things[key]
		_things.erase(key)
		_things[key] = held
	else:
		_baker.request_thing(systemid, rom_path, label, as_case)
	place.call_deferred()


## The same for a tile that stands for a spawn token (a console, a pad, a
## cable). Its thing is asked for only once the tile is in view: a tab is every
## thing it offers, and they are not all built for the few on screen.
func assign_token(tile: Control, hole: Control, art: CanvasItem, token: String) -> void:
	if token.is_empty():
		_tiles.erase(tile)
		art.visible = true
		hole.visible = false
		return
	_tiles[tile] = {"key": key_of("token:" + token, false), "hole": hole, "art": art, "token": token}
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
			var cubby := _cubbies.get(old) as Node3D
			if is_instance_valid(cubby):
				cubby.queue_free()
			_cubbies.erase(old)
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
	if hidden and drop_when_hidden and not _things.is_empty():
		_drop_all()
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
		var hole := want["hole"] as Control
		var key := str(want["key"])
		var held: Dictionary = _things.get(key, {})
		var thing := held.get("thing") as Node3D
		var at := hole.get_global_transform()
		var rect := Rect2(at.origin, hole.size * at.get_scale())
		var in_view := not hidden and tile.is_visible_in_tree() and clip.encloses(rect)
		# A token's thing is built the first time its tile is in view.
		if in_view and not is_instance_valid(thing) and want.has("token"):
			_baker.request_token_thing(str(want["token"]))
		var show := in_view and is_instance_valid(thing) and not standing.has(key)
		art.visible = not show
		hole.visible = show
		if not show:
			continue
		standing[key] = true
		# Standing is being wanted: to the young end, so what is let go first is
		# what has been off screen longest.
		_things.erase(key)
		_things[key] = held
		_stand(thing, held, key, rect, vp, screen, m_per_px, curve)
	for key: String in _things:
		var thing := (_things[key] as Dictionary)["thing"] as Node3D
		if is_instance_valid(thing):
			thing.visible = standing.has(key)
		var cubby := _cubbies.get(key) as Node3D
		if is_instance_valid(cubby):
			cubby.visible = standing.has(key)
	_light.visible = not standing.is_empty()
	if standing.is_empty():
		_hover_key = ""


func _stand(thing: Node3D, held: Dictionary, key: String, rect: Rect2, vp: Vector2, screen: Vector2,
		m_per_px: float, curve: CurvedPanel) -> void:
	var box: AABB = held["box"]
	var lift := float(_lifts.get(key, 0.0))
	var facing: Vector3 = FACING.get(str(held["kind"]), Vector3.ZERO)
	# A thing that stands up (a light gun, a bottle of a console) is seen from
	# its side already: tipping it toward the eye shows the top of a thin edge.
	if str(held["kind"]) == "thing" and box.size.y > box.size.z:
		facing = Vector3(8.0, 0.0, 0.0)
	# And one that is thin from the front (a light gun, held as it is aimed)
	# is turned to show its side.
	if str(held["kind"]) == "thing" and box.size.x < box.size.z * 0.5 and box.size.x < box.size.y:
		facing = Vector3(4.0, -62.0, 0.0)
	var turn := Basis.from_euler(Vector3(deg_to_rad(TILT.x), deg_to_rad(TILT.y) + _spin * lift, 0.0)) \
		* Basis.from_euler(Vector3(deg_to_rad(facing.x), deg_to_rad(facing.y), deg_to_rad(facing.z)))
	# The box as it stands once turned: what has to fit its tile's recess,
	# across, up and in depth.
	var low := Vector3.INF
	var high := -Vector3.INF
	for i in 8:
		var corner := turn * (box.get_endpoint(i) - box.get_center())
		low = low.min(corner)
		high = high.max(corner)
	var span := high - low
	var wide := rect.size.x * m_per_px
	var tall := rect.size.y * m_per_px
	# Fitted to the tile's face first; the box is then as deep as that needs,
	# and only a thing too deep even for the deepest box is made smaller.
	# A thing lying tipped comes toward the eye as well as across the tile, and
	# what is nearer is drawn larger: it is given a little more room.
	var fill := FILL if str(held["kind"]) != "thing" else FILL * 0.88
	var fit := minf(wide * fill / maxf(span.x, 0.0001), tall * fill / maxf(span.y, 0.0001))
	# Only a spawned thing gets the deeper box. A game's case or cartridge is
	# thin, fits the shallow one, and is held to it: turned as it is while
	# pointed at, a case let grow to its face came out of its tile twice the size.
	var deepest := MAX_DEPTH if str(held["kind"]) in ["thing", "cable"] else DEPTH
	var depth := clampf(span.z * fit / FILL_DEPTH, DEPTH, deepest)
	fit = minf(fit, depth * FILL_DEPTH / maxf(span.z, 0.0001))
	fit *= 1.0 + 0.12 * lift
	var center_px := rect.get_center()
	var flat := Vector2((center_px.x / vp.x - 0.5) * screen.x, -(center_px.y / vp.y - 0.5) * screen.y)
	# In the middle of its box; pointed at, it comes forward out of it.
	# Just behind the tile's face, not in the middle of a deep box: seen from
	# in front of the panel's middle, a thing far back in a box off to one
	# side slides toward the middle and is cut off by its own tile's frame.
	var out := lerpf(-(span.z * fit * 0.5 + 0.006), LIFT, lift)
	var pose := curve.surface_pose(flat.x, flat.y, out) if curve != null \
		else Transform3D(Basis.IDENTITY, Vector3(flat.x, flat.y, out))
	var basis := pose.basis * turn.scaled(Vector3.ONE * fit)
	thing.transform = Transform3D(basis, pose.origin - basis * box.get_center())

	# Its box: the mouth exactly behind the tile's hole, the back DEPTH further in.
	var mouth := curve.surface_pose(flat.x, flat.y, 0.0) if curve != null \
		else Transform3D(Basis.IDENTITY, Vector3(flat.x, flat.y, 0.0))
	var cubby := _cubby_for(key)
	cubby.transform = Transform3D(mouth.basis.scaled(Vector3(wide, tall, depth)), mouth.origin)


## The box behind one tile, made the first time its thing stands.
func _cubby_for(key: String) -> MeshInstance3D:
	var cubby := _cubbies.get(key) as MeshInstance3D
	if is_instance_valid(cubby):
		return cubby
	if _cubby_mesh == null:
		_cubby_mesh = _make_cubby_mesh()
		_cubby_material = StandardMaterial3D.new()
		_cubby_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_cubby_material.vertex_color_use_as_albedo = true
		_cubby_material.cull_mode = BaseMaterial3D.CULL_DISABLED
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
static func _make_cubby_mesh() -> ArrayMesh:
	var lip := MenuTheme.color(&"tile")
	var deep := MenuTheme.color(&"bg").darkened(0.45)
	deep.a = 1.0
	lip.a = 1.0
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	var quad := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3, ca: Color, cb: Color,
			cc: Color, cd: Color) -> void:
		for item: Array in [[a, ca], [b, cb], [c, cc], [a, ca], [c, cc], [d, cd]]:
			verts.append(item[0])
			colors.append(item[1])
	var l := -0.5
	var r := 0.5
	var t := 0.5
	var b := -0.5
	# Back, then left, right, top and bottom walls (mouth edge first).
	quad.call(Vector3(l, b, -1), Vector3(r, b, -1), Vector3(r, t, -1), Vector3(l, t, -1), deep, deep, deep, deep)
	quad.call(Vector3(l, b, 0), Vector3(l, b, -1), Vector3(l, t, -1), Vector3(l, t, 0), lip, deep, deep, lip)
	quad.call(Vector3(r, b, 0), Vector3(r, b, -1), Vector3(r, t, -1), Vector3(r, t, 0), lip, deep, deep, lip)
	quad.call(Vector3(l, t, 0), Vector3(l, t, -1), Vector3(r, t, -1), Vector3(r, t, 0), lip, deep, deep, lip)
	quad.call(Vector3(l, b, 0), Vector3(l, b, -1), Vector3(r, b, -1), Vector3(r, b, 0), lip, deep, deep, lip)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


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
