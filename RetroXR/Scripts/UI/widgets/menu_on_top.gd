## MenuOnTop — an open menu is never covered by the room.
##
## The spawn menu and the object menus stand at a real place in the room, so whatever
## was nearer (a console, a cabinet, a wall) hid them and took the laser meant for
## them. While something stands between the eye and an open menu, that menu is
## drawn over the room and the laser meets it first. With nothing in the way nothing
## is changed at all: lifted tiles, hands and held things sort as they always did.
##
## How it is drawn: BaseMaterial3D's z_clip_scale, which moves only the value written
## to and tested against the DEPTH BUFFER toward the eye. Where the menu lands in each
## eye does not change, so it keeps its own distance in a headset. Not no_depth_test:
## the panel, its cards, its grip and its buttons must still sort among themselves.
##
## Each menu has a state of its own (is_on_top): one behind a wall left the spawn menu,
## with nothing in its way, flat for as long as both were open. A menu standing in FRONT
## of one that is over the room goes over it too, or the farther one would be drawn on
## it. A laser meets the nearest open menu, over the room or not. The
## lasers and an EMPTY hand get the same scale, to stay in front of the menu they work.
## A hand holding something does not: its fingers would show through what it holds.
##
## Both settings are part of a material's SHADER, and Godot frees a built-in shader with
## the last material that uses it, so every covered opening compiled them all again: 34-72 ms,
## 1.3-1.7 s the first time. A hidden copy of each kind of material, in both states, keeps them
## (_keep), and prepare() makes those copies as the menu is built, not as it opens.
##
## watch() is all a menu calls, when it is shown; one that is hidden or freed is
## dropped at the next look. Named by duck typing and meta, not by class, because the
## pointers in the addon ask this script and must not load the game's menus with it.
class_name MenuOnTop
extends Node

## Physics layer 26: only a menu's bodies, and only while menus are on top.
const LAYER := 1 << 25
## World, pickables and pointer bodies: what hides a menu, or takes its laser.
const COVER_MASK := (1 << 0) | (1 << 2) | (1 << 20)
const POINTABLE := 1 << 20
## Share of the depth range a menu keeps. At a tenth only something within about
## 5 cm of the eye is still in front of it.
const DEPTH_SCALE := 0.1
const LOOK_S := 0.1
## Clear for this long before the menus go back, so an edge case cannot flicker.
const RELEASE_S := 0.3
## The volume looked through stops this far short of the panel, so a wall the panel
## lies against is not "in front".
const SHORT_OF_PANEL := 0.01
## What a material was before, kept on the material: a button that duplicates its
## material to recolor it takes the meta along.
const WAS := &"menu_on_top_was"
## A node whose subtree is left alone (the 3D tiles' things, which go flat instead).
const SKIP := &"menu_on_top_skip"
## On a material whose two shaders are kept.
const KEPT := &"menu_on_top_kept"
## Told through on_menu_on_top(on) when any menu's state changes; `on`: some menu is over
## the room. Which one is is_on_top()'s to say.
const GROUP := &"menu_on_top_listener"

## The menus over the room: instance id -> seconds since something was last in its way.
static var _over: Dictionary = {}
static var _watched: Array[XRToolsViewport2DIn3D] = []
static var _node: MenuOnTop = null
## The kinds of material kept: _kind_of() -> true. Their hidden copies are _node's children.
static var _kept: Dictionary = {}
## Answers one more node whose bodies never count as in the way (the seat sat on).
static var ignored := Callable()

var _since_look := 0.0
## Hand meshes wearing a scaled copy of a material shared with other hands: mesh -> [slot, original].
var _hand_swaps: Dictionary = {}


## Some open menu is over the room.
static func is_engaged() -> bool:
	return not _over.is_empty()


## `panel` is, or the menu it is a card of. Another menu being so does not make it.
static func is_on_top(panel: XRToolsViewport2DIn3D) -> bool:
	if not is_instance_valid(panel) or _over.is_empty():
		return false
	var menu := _menu_of(panel)
	return menu != null and _over.has(menu.get_instance_id())


## `panel` has just been shown and placed. Looked at now, so its first frame is right.
static func watch(panel: XRToolsViewport2DIn3D) -> void:
	if panel == null or not panel.is_inside_tree():
		return
	_make_node(panel.get_tree())
	if not _watched.has(panel):
		_watched.append(panel)
	_node.set_physics_process(true)
	_node._look(0.0)


static func _make_node(tree: SceneTree) -> void:
	if is_instance_valid(_node):
		return
	_kept.clear()
	_node = MenuOnTop.new()
	_node.name = "MenuOnTop"
	# The root may be busy adding children (a menu shown from a _ready).
	tree.root.add_child.call_deferred(_node)


## `panel` is built and not shown yet: have the shaders it needs over the room, and the
## hands' and lasers', compiled now. A kind of material met later is kept from then on.
static func prepare(panel: XRToolsViewport2DIn3D) -> void:
	if panel == null or not panel.is_inside_tree():
		return
	_make_node(panel.get_tree())
	var had := _kept.size()
	_keep_all(panel, true)
	var camera := panel.get_viewport().get_camera_3d()
	if camera != null and camera.get_parent() is XROrigin3D:
		for child: Node in camera.get_parent().get_children():
			if child is XRNode3D and not child is XRCamera3D:
				_keep_all(child, false)
	print("[MenuOnTop] shaders of %d kinds of material kept ready (%d new) for %s" % [
		_kept.size(), _kept.size() - had, panel.name])


## A card has just been shown on a menu: dress it now, not at the next look.
static func refresh() -> void:
	if is_engaged() and is_instance_valid(_node):
		_node._dress_all()


## The mask a pointer casts with along `from` -> `to`: the menus' own while they are on
## top and the ray meets one, else `normal`.
static func pointer_mask(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, normal: int,
		areas := false) -> int:
	return LAYER if not menu_hit(space, from, to, areas).is_empty() else normal


## Where the ray meets a menu that is on top, or {}.
static func menu_hit(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, areas := true) -> Dictionary:
	if not is_engaged() or space == null:
		return {}
	var query := PhysicsRayQueryParameters3D.create(from, to, LAYER)
	query.collide_with_areas = areas
	return space.intersect_ray(query)


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _exit_tree() -> void:
	_set_over({}, "")
	_watched.clear()
	_kept.clear()


func _physics_process(delta: float) -> void:
	_since_look += delta
	if _since_look < LOOK_S:
		return
	_look(_since_look)


func _look(elapsed: float) -> void:
	_since_look = 0.0
	_prune()
	if _watched.is_empty():
		_set_over({}, "no menu open")
		set_physics_process(false)
		return
	if not AppPrefs.menus_on_top:
		_set_over({}, "switched off in Options")
		return
	var over: Dictionary = {}
	var why := PackedStringArray()
	# Every menu looked at: which are covered, and which menus stand in front of which.
	var in_front: Dictionary = {}
	var queue: Array[XRToolsViewport2DIn3D] = []
	for panel: XRToolsViewport2DIn3D in _watched:
		var way := _in_the_way(panel, panel.get_viewport().get_camera_3d())
		in_front[panel] = way["menus"]
		var cover := way["cover"] as Node3D
		if cover != null:
			over[panel.get_instance_id()] = 0.0
			queue.append(panel)
			if not is_on_top(panel):
				why.append("%s stands in front of %s" % [cover.get_path(), panel.get_parent().name])
	while not queue.is_empty():
		var panel: XRToolsViewport2DIn3D = queue.pop_back()
		for nearer: XRToolsViewport2DIn3D in in_front[panel]:
			if over.has(nearer.get_instance_id()):
				continue
			over[nearer.get_instance_id()] = 0.0
			queue.append(nearer)
			if not is_on_top(nearer):
				why.append("%s stands in front of %s, which is over the room" % [
					nearer.get_parent().name, panel.get_parent().name])
	# One whose way has just cleared stays a moment. It holds no other one up.
	for panel: XRToolsViewport2DIn3D in _watched:
		var id := panel.get_instance_id()
		if not _over.has(id) or over.has(id):
			continue
		var clear_for: float = _over[id] + elapsed
		if clear_for < RELEASE_S:
			over[id] = clear_for
		else:
			why.append("nothing in the way of %s" % panel.get_parent().name)
	_set_over(over, "; ".join(why))


func _prune() -> void:
	var kept: Array[XRToolsViewport2DIn3D] = []
	# Through a Variant: a freed panel cannot be read into a typed local.
	for entry: Variant in _watched:
		if not is_instance_valid(entry):
			continue
		var panel := entry as XRToolsViewport2DIn3D
		if panel.is_inside_tree() and panel.is_visible_in_tree():
			kept.append(panel)
		else:
			_dress(panel, false, false)
	_watched = kept


func _set_over(over: Dictionary, why: String) -> void:
	var changed := over.size() != _over.size() or not over.has_all(_over.keys())
	var was := is_engaged()
	_over = over
	if was or is_engaged():
		_dress_all()
	if not changed:
		return
	var names := PackedStringArray()
	for panel: XRToolsViewport2DIn3D in _open():
		if is_on_top(panel):
			names.append(panel.get_parent().name)
	print("[MenuOnTop] %s: %s" % ["over the room (%s)" % ", ".join(names) if is_engaged() else "back in the room",
		why if not why.is_empty() else "a menu closed"])
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null:
		tree.call_group(GROUP, &"on_menu_on_top", is_engaged())


## The watched menus that are still there.
static func _open() -> Array[XRToolsViewport2DIn3D]:
	var out: Array[XRToolsViewport2DIn3D] = []
	for entry: Variant in _watched:
		if is_instance_valid(entry):
			out.append(entry as XRToolsViewport2DIn3D)
	return out


# ── What is in the way ────────────────────────────────────────────────────────

## The first body between `camera` and the panel, or null.
static func cover_of(panel: XRToolsViewport2DIn3D, camera: Camera3D) -> Node3D:
	return _in_the_way(panel, camera)["cover"]


## What stands between `camera` and the panel: "cover", the first body of the room or
## null, and "menus", the other open menus.
static func _in_the_way(panel: XRToolsViewport2DIn3D, camera: Camera3D) -> Dictionary:
	var menus: Array[XRToolsViewport2DIn3D] = []
	var out := {"cover": null, "menus": menus}
	if camera == null or not panel.is_inside_tree():
		return out
	var space := panel.get_world_3d().direct_space_state
	if space == null:
		return out
	var eye := camera.global_position
	var points := PackedVector3Array([Vector3.ZERO])
	var half := panel.screen_size * 0.5
	var curve := panel.get_node_or_null("CurvedPanel")
	for x: float in [-half.x, 0.0, half.x]:
		for y: float in [-half.y, half.y]:
			var at := Vector3(x, y, 0.0)
			if curve != null and curve.has_method("surface_pose"):
				at = (curve.call("surface_pose", x, y, 0.0) as Transform3D).origin
			var ray := panel.global_transform * at - eye
			points.append(ray * maxf(0.0, 1.0 - SHORT_OF_PANEL / maxf(ray.length(), 0.001)))
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, eye)
	query.collision_mask = COVER_MASK
	query.collide_with_areas = false
	var extra: Variant = ignored.call() if ignored.is_valid() else null
	for hit: Dictionary in space.intersect_shape(query, 64):
		var body := hit["collider"] as Node3D
		if body == null:
			continue
		var menu := _menu_of(body)
		if menu != null:
			if menu != panel and not menus.has(menu) and body.is_visible_in_tree():
				menus.append(menu)
		elif out["cover"] == null and _counts(body, extra as Node if is_instance_valid(extra) else null):
			out["cover"] = body
	return out


## The open menu `body` is a part of (its page, a card, a grip), or null.
static func _menu_of(body: Node) -> XRToolsViewport2DIn3D:
	var node := body
	while node != null:
		if node is XRToolsViewport2DIn3D and _watched.has(node):
			return node as XRToolsViewport2DIn3D
		node = node.get_parent()
	return null


## Not a menu, not the player, not what the player holds, not hidden, not the seat.
static func _counts(body: Node3D, extra: Node) -> bool:
	if not body.is_visible_in_tree():
		return false
	var node: Node = body
	while node != null:
		if node == extra or node is XRToolsViewport2DIn3D or node is XROrigin3D:
			return false
		if node is XRToolsPickable and (node as XRToolsPickable).is_picked_up():
			var by: Variant = (node as XRToolsPickable).get_picked_up_by()
			# Seated in a socket is part of the room; in a hand it is the player's to move.
			if is_instance_valid(by) and not by is XRToolsSnapZone:
				return false
		node = node.get_parent()
	return true


# ── Dressing ──────────────────────────────────────────────────────────────────

func _dress_all() -> void:
	for panel: XRToolsViewport2DIn3D in _open():
		_dress(panel, is_on_top(panel), is_engaged())
	_dress_hands(is_engaged())


## Every mesh and body of a menu, its cards, grips and bin with it. Its page (a
## SubViewport) is not in the room. `on`: drawn over the room. `aimed`: on the menus' own
## layer, which every open menu is while one is over the room, or a laser would go through
## a nearer menu to that one.
static func _dress(node: Node, on: bool, aimed: bool) -> void:
	if node is SubViewport or node.has_meta(SKIP):
		return
	if node is MeshInstance3D:
		for material: BaseMaterial3D in _materials_of(node as MeshInstance3D):
			if on:
				_keep(node as MeshInstance3D, material, true)
			_scale(material, on, true)
	elif node is CollisionObject3D:
		var body := node as CollisionObject3D
		var layer := body.collision_layer
		layer = layer | LAYER if aimed and layer & POINTABLE else layer & ~LAYER
		if layer != body.collision_layer:
			body.collision_layer = layer
	for child: Node in node.get_children():
		_dress(child, on, aimed)


static func _materials_of(mesh: MeshInstance3D) -> Array[BaseMaterial3D]:
	var out: Array[BaseMaterial3D] = []
	if mesh.material_override != null:
		if mesh.material_override is BaseMaterial3D:
			out.append(mesh.material_override)
		return out
	for i in mesh.get_surface_override_material_count():
		var material := mesh.get_surface_override_material(i) as BaseMaterial3D
		if material != null:
			out.append(material)
	return out


## `solid`: writes its depth though it is see-through, or glass nearer than the menu,
## drawn after it, would blend over it.
static func _scale(material: BaseMaterial3D, on: bool, solid: bool) -> void:
	if on:
		if material.has_meta(WAS):
			return
		material.set_meta(WAS, [material.use_z_clip_scale, material.z_clip_scale, material.depth_draw_mode])
		material.use_z_clip_scale = true
		material.z_clip_scale = DEPTH_SCALE
		if solid:
			material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
	elif material.has_meta(WAS):
		var was: Array = material.get_meta(WAS)
		material.remove_meta(WAS)
		material.use_z_clip_scale = was[0]
		material.z_clip_scale = was[1]
		material.depth_draw_mode = was[2]


# ── Keeping the shaders ───────────────────────────────────────────────────────

static func _keep_all(node: Node, solid: bool) -> void:
	if node is SubViewport or node is XRToolsPickable or node.has_meta(SKIP):
		return
	if node is MeshInstance3D:
		for material: BaseMaterial3D in _materials_of(node as MeshInstance3D):
			_keep(node as MeshInstance3D, material, solid)
	if node is XRToolsFunctionPointer:
		var pointer := node as XRToolsFunctionPointer
		var laser := pointer.get_node_or_null("Laser") as MeshInstance3D
		for material: BaseMaterial3D in [pointer.laser_material, pointer.laser_hit_material]:
			if material != null and laser != null:
				_keep(laser, material, false)
	for child: Node in node.get_children():
		_keep_all(child, solid)


## Hold the shaders `material` uses in the room and over it, and have them compiled for
## `mesh`'s kind of mesh. Hidden is enough: the engine compiles for an instance as it is
## given its material, drawn or not.
static func _keep(mesh: MeshInstance3D, material: BaseMaterial3D, solid: bool) -> void:
	if material.has_meta(KEPT) or material.has_meta(WAS) or mesh.mesh == null or not is_instance_valid(_node):
		return
	material.set_meta(KEPT, true)
	var kind := _kind_of(mesh.mesh, material, solid)
	if _kept.has(kind):
		return
	_kept[kind] = true
	for on: bool in [false, true]:
		var copy := material.duplicate() as BaseMaterial3D
		# A page's picture is its SubViewport's, which this must not hold on to.
		copy.albedo_texture = null
		if on:
			_scale(copy, true, solid)
		var holder := MeshInstance3D.new()
		holder.mesh = mesh.mesh
		holder.material_override = copy
		holder.visible = false
		_node.add_child(holder)


## What picks a material's shader: its switches and choices, not its numbers and colors.
static func _kind_of(mesh: Mesh, material: BaseMaterial3D, solid: bool) -> int:
	var parts: Array = [solid, mesh.get_class()]
	for property: Dictionary in material.get_property_list():
		if int(property["usage"]) & PROPERTY_USAGE_STORAGE and property["type"] in [TYPE_BOOL, TYPE_INT]:
			parts.append(material.get(property["name"]))
	if mesh is ArrayMesh:
		for i in mesh.get_surface_count():
			parts.append((mesh as ArrayMesh).surface_get_format(i))
	return parts.hash()


# ── The player's hands and lasers ─────────────────────────────────────────────

func _dress_hands(on: bool) -> void:
	if not is_inside_tree():
		return
	var camera := get_viewport().get_camera_3d()
	var origin := camera.get_parent() if camera != null else null
	if not origin is XROrigin3D:
		if not on:
			_unswap_hands(null)
		return
	for child: Node in origin.get_children():
		if not child is XRNode3D or child is XRCamera3D:
			continue
		var controller := child as XRController3D
		if controller == null and "controller_path" in child:
			controller = child.get_node_or_null(child.get("controller_path")) as XRController3D
		var pointer := child.get_node_or_null("FunctionPointer") as XRToolsFunctionPointer
		if pointer != null:
			for material: BaseMaterial3D in [pointer.laser_material, pointer.laser_hit_material]:
				if material != null:
					_scale(material, on, false)
		if on and not _holds(controller):
			_dress_hand(child, true)
		else:
			_dress_hand(child, false)
			_unswap_hands(child)


static func _holds(controller: XRController3D) -> bool:
	if controller == null:
		return false
	for child: Node in controller.get_children():
		if child is XRToolsFunctionPickup:
			var pickup := child as XRToolsFunctionPickup
			return is_instance_valid(pickup.picked_up_object) or pickup.is_ray_grabbing()
	return false


func _dress_hand(node: Node, on: bool) -> void:
	if node is XRToolsFunctionPointer or node is XRToolsPickable or node is SubViewport:
		return
	if node is MeshInstance3D:
		var mesh := node as MeshInstance3D
		if mesh.material_override != null:
			_dress_hand_slot(mesh, -1, mesh.material_override as BaseMaterial3D, on)
		else:
			for i in mesh.get_surface_override_material_count():
				_dress_hand_slot(mesh, i, mesh.get_surface_override_material(i) as BaseMaterial3D, on)
	for child: Node in node.get_children():
		_dress_hand(child, on)


## A material loaded from a file is worn by the other hand, and by the hand drawn on a
## held pad, too: this mesh gets a copy. One of the hand's own is scaled as it is.
func _dress_hand_slot(mesh: MeshInstance3D, slot: int, material: BaseMaterial3D, on: bool) -> void:
	if material == null:
		return
	if on:
		_keep(mesh, material, false)
	if material.resource_path.is_empty():
		if not _hand_swaps.has([mesh, slot]):
			_scale(material, on, false)
	elif on:
		var copy := material.duplicate() as BaseMaterial3D
		_scale(copy, true, false)
		_hand_swaps[[mesh, slot]] = [material, copy]
		_wear(mesh, slot, copy)


## Give the shared materials back to the meshes under `root` (all of them for null).
func _unswap_hands(root: Node) -> void:
	for key: Array in _hand_swaps.keys():
		var entry: Variant = key[0]
		if is_instance_valid(entry):
			var mesh := entry as MeshInstance3D
			if root != null and not root.is_ancestor_of(mesh):
				continue
			var swap: Array = _hand_swaps[key]
			var worn := mesh.material_override if int(key[1]) < 0 else mesh.get_surface_override_material(key[1])
			# Changed by its owner meanwhile: theirs stays.
			if worn == swap[1]:
				_wear(mesh, key[1], swap[0])
		_hand_swaps.erase(key)


static func _wear(mesh: MeshInstance3D, slot: int, material: Material) -> void:
	if slot < 0:
		mesh.material_override = material
	else:
		mesh.set_surface_override_material(slot, material)
