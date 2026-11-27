## PointerHover — hover for the pointers a panel's viewport cannot see.
##
## A Viewport2Din3D makes ONE pointer the viewport's mouse (the addon body's
## `_mouse`); every other pointer goes in as touch, and Godot's GUI never hovers
## on touch. With a laser on each hand, only the mouse laser's tile lit.
##
## For each extra pointer this runs the hit test the engine's gui_find_control
## runs, and sends the Controls under it what a real mouse would: MOUSE_ENTER
## and mouse_entered, MOUSE_EXIT and mouse_exited, along the same ancestor chain
## (_gui_update_mouse_over: up through PASS parents, stopping at STOP or a top
## level). A Control stays lit while ANY pointer is on it:
##
##   - a pointer leaving does not exit a Control another pointer, or the real
##     mouse, is still on;
##   - the real mouse leaving a Control an extra pointer is on gets the engine's
##     exit, so sync_mouse() answers it with an enter again.
##
##   var hover := PointerHover.new(viewport)
##   hover.move(pointer, at)   # an extra pointer moved to `at` (viewport px)
##   hover.release(pointer)    # it left, or it became the mouse
##   hover.sync_mouse()        # after every event pushed for the mouse
class_name PointerHover
extends RefCounted

var _viewport: Viewport = null
## pointer instance id -> the instance ids of the Controls it entered, root-most
## first (the engine's mouse_over_hierarchy order).
var _chains: Dictionary = {}
## The real mouse's chain at the last sync_mouse.
var _mouse_chain: Array = []
## The viewport's gui roots, kept between moves. Finding them walks EVERY node
## under the viewport: the spawn menu holds ~3400, which cost ~6 ms a call on a
## desktop CPU — several times that on a Quest, and a move arrives every frame
## for every extra laser, so a second laser on the menu dropped the frame rate.
## Rebuilt only after a root enters or leaves this viewport (flipping a live
## Control's top_level later than the next move does not rebuild it; nothing in
## the menus does that).
var _roots: Array[Control] = []
var _roots_dirty := true
var _watching := false
## The roots' instance ids, and the Controls that entered this viewport since they
## were collected: a node arriving or leaving throws the roots away only when it is
## (or became, by the next move) a root itself. The spawn menu's tiles build their
## 3D things in a viewport inside this one (MenuThumbBaker), one a second while a
## page fills, and every one of them threw the roots away, so the next move walked
## all 3,600 nodes again: 20 ms of a Quest frame, once a second (Perfetto,
## 2026-11-28). A tile's own Controls are under the grid's, never roots.
var _root_ids: Dictionary = {}
var _added: Array[int] = []
## How many times the roots were collected (a suite reads it).
var rebuilds := 0


func _init(viewport: Viewport) -> void:
	_viewport = viewport


## An extra pointer is at `at`, in the viewport's pixels.
func move(pointer: Object, at: Vector2) -> void:
	_set_chain(pointer.get_instance_id(), chain_of(_find_control_cached(at)))


## find_control over the cached roots.
func _find_control_cached(at: Vector2) -> Control:
	if not is_instance_valid(_viewport):
		return null
	if not _watching and _viewport.is_inside_tree():
		var tree := _viewport.get_tree()
		tree.node_added.connect(_on_added)
		tree.node_removed.connect(_on_removed)
		_watching = true
	if not _roots_dirty:
		for id: int in _added:
			var c := instance_from_id(id) as Control
			if c != null and c.is_inside_tree() and c.get_viewport() == _viewport and is_root(c):
				_roots_dirty = true
				break
	_added.clear()
	if _roots_dirty or not _watching:
		_roots.clear()
		_collect_roots(_viewport, _roots)
		_root_ids.clear()
		for root: Control in _roots:
			_root_ids[root.get_instance_id()] = true
		rebuilds += 1
		_roots_dirty = not _watching
	return _find_in_roots(_roots, at)


func _on_added(node: Node) -> void:
	if not _roots_dirty and node is Control and is_instance_valid(_viewport) and _viewport.is_ancestor_of(node):
		_added.append(node.get_instance_id())


func _on_removed(node: Node) -> void:
	if not _roots_dirty and _root_ids.has(node.get_instance_id()):
		_roots_dirty = true


## Whether `control` is a gui root as _collect_roots finds them: top level, or
## with no Control for a parent.
static func is_root(control: Control) -> bool:
	return control.top_level or not (control.get_parent() is Control)


## An extra pointer is gone from the panel, or is the mouse now.
func release(pointer: Object) -> void:
	var key := pointer.get_instance_id()
	if _chains.has(key):
		_set_chain(key, [])
		_chains.erase(key)


## Whether any extra pointer is on `control` — what the tests read, since a
## BaseButton's is_hovered() only says that SOMETHING is.
func is_held(control: Control) -> bool:
	return _held(control.get_instance_id())


## Re-enter what the engine just exited: a Control the real mouse left that an
## extra pointer is still on.
func sync_mouse() -> void:
	var now := chain_of(_viewport.gui_get_hovered_control())
	for id: int in _mouse_chain:
		if not now.has(id) and _held(id):
			_enter(id)
	_mouse_chain = now


func _set_chain(key: int, chain: Array) -> void:
	var old: Array = _chains.get(key, [])
	_chains[key] = chain
	var mouse := chain_of(_viewport.gui_get_hovered_control())
	# Children first on the way out, parents first on the way in, as the engine.
	for i in range(old.size() - 1, -1, -1):
		var id: int = old[i]
		if not chain.has(id) and not mouse.has(id) and not _held(id):
			_exit(id)
	for id: int in chain:
		if not old.has(id) and not mouse.has(id) and not _held(id, key):
			_enter(id)


## Whether a pointer other than `except` has `id` in its chain.
func _held(id: int, except: int = 0) -> bool:
	for key: int in _chains:
		if key != except and (_chains[key] as Array).has(id):
			return true
	return false


func _enter(id: int) -> void:
	var c := instance_from_id(id) as Control
	if c != null and c.is_inside_tree():
		c.notification(Control.NOTIFICATION_MOUSE_ENTER)
		c.mouse_entered.emit()


func _exit(id: int) -> void:
	var c := instance_from_id(id) as Control
	if c != null and c.is_inside_tree():
		c.notification(Control.NOTIFICATION_MOUSE_EXIT)
		c.mouse_exited.emit()


## The Controls a mouse over `over` is in, root-most first, as instance ids.
static func chain_of(over: Control) -> Array:
	var ids: Array = []
	var node: Node = over
	while node is CanvasItem:
		var c := node as Control
		if c != null:
			var filter := c.get_mouse_filter_with_override()
			if filter != Control.MOUSE_FILTER_IGNORE:
				ids.push_front(c.get_instance_id())
			if filter == Control.MOUSE_FILTER_STOP:
				break
		if (node as CanvasItem).top_level:
			break
		node = node.get_parent()
	return ids


## The Control a mouse at `at` would be over, or null: Viewport.gui_find_control,
## which the engine does not expose. Roots are tried last-drawn first.
static func find_control(viewport: Viewport, at: Vector2) -> Control:
	var roots: Array[Control] = []
	_collect_roots(viewport, roots)
	return _find_in_roots(roots, at)


static func _find_in_roots(roots: Array[Control], at: Vector2) -> Control:
	for i in range(roots.size() - 1, -1, -1):
		var root := roots[i]
		if is_instance_valid(root) and root.is_visible_in_tree():
			var hit := _find_at(root, at)
			if hit != null:
				return hit
	return null


## A gui root is a Control whose parent is not one, or a top-level Control.
## Embedded windows and nested viewports are their own GUI, so they are skipped.
static func _collect_roots(node: Node, out: Array[Control]) -> void:
	for child in node.get_children():
		if child is Viewport:
			continue
		var c := child as Control
		if c != null and (not (node is Control) or c.top_level):
			out.append(c)
		_collect_roots(child, out)


## _gui_find_control_at_pos: children last-drawn first, then the node itself.
## One shortcut the engine does not take — a Container's children are laid out
## inside it, so a point outside a Container skips its subtree.
static func _find_at(node: CanvasItem, at: Vector2) -> Control:
	if not node.visible:
		return null
	var c := node as Control
	var inside := c != null and _has_point(c, c.get_global_transform_with_canvas().affine_inverse() * at)
	if c == null or inside or not (c.clip_contents or c is Container):
		for i in range(node.get_child_count() - 1, -1, -1):
			var child := node.get_child(i) as CanvasItem
			if child == null or child.top_level:
				continue
			var hit := _find_at(child, at)
			if hit != null:
				return hit
	if c == null or c.get_mouse_filter_with_override() == Control.MOUSE_FILTER_IGNORE:
		return null
	return c if inside else null


## Control.has_point, which scripts cannot call: the control's own rect, or its
## `_has_point` where a script shapes it.
static func _has_point(control: Control, local: Vector2) -> bool:
	if control.has_method("_has_point"):
		return control.call("_has_point", local)
	return Rect2(Vector2.ZERO, control.size).has_point(local)
