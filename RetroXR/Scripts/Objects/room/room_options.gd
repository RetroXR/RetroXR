## RoomOptions — what the player has changed about the room being stood in: its walls' paper, its floor, what is in it.
##
## A child of the room's root, made the first time anything asks (`ensure`). It holds one value an option, only for the
## options that differ from the room as it was made, and puts them on the room. RoomOptionCatalog says what a room offers
## and RoomFinishes what a wall can wear. ScenePersistence writes the values in the slot (`"room_options"`) and a session's
## host sends them to everyone (NetEvents.EV_ROOM_OPTIONS); the Room Options page of the SCENE tab is where they are picked
## (RoomOptionsPage, through `pick`). `apply` is for what has been picked already: a slot's, or the host's.
##
## A surface's meshes wear COPIES of their materials, as a RoomLook's do: a scene file's materials outlive the room, so a
## wallpaper written into one would still be there on the next visit. They go OVER the room's look, which lifts them, paints
## and has them laid again (RoomLook.set_look).
##
## An option the room acts on itself, and any thing a mod brings, joins the group LISTENERS and answers
##
##     func set_room_option(id: String, value: Variant, finish: Dictionary) -> void
##
## `finish` is what to draw a surface with (RoomFinishes.fit), {} for the room's own and for anything but a surface. One
## that joins after the room is up asks for what it missed: `RoomOptions.tell(self)`.
##
## A wall in one of the player's own pictures keeps the room's own until that has been read (RoomTextures), and then it is
## put on.
class_name RoomOptions
extends Node

signal changed(id: String, value: Variant)

const NODE_NAME := "RoomOptions"
const LISTENERS := &"room_option_listener"
const METHOD := &"set_room_option"
## What a slot or a host may send: more than any room has, and nothing that is not a plain value.
const MAX_VALUES := 128
const MAX_TEXT := 255

var room_id := ""

## option id -> value. An id the catalog does not have (its mod is off) is kept, and written back as it came.
var _values: Dictionary = {}
## option id -> the value the room was last given. Not worked out from _values: a finish can go with its mod while it is up.
var _shown: Dictionary = {}
## What the finishes took the place of: [mesh, slot, the override it wore (null for none)], in the order they went on.
var _laid: Array = []
## A hidden or shown node -> [visible, process_mode] as the room had it.
var _switched: Dictionary = {}


func _init() -> void:
	add_to_group(RoomTextures.WAITERS)


## The room's options, null while nothing has asked for them.
static func in_room(root: Node) -> RoomOptions:
	if root == null:
		return null
	for child: Node in root.get_children():
		if child is RoomOptions and not child.is_queued_for_deletion():
			return child as RoomOptions
	return null


static func ensure(root: Node, a_room_id: String) -> RoomOptions:
	var found := in_room(root)
	if found == null:
		found = RoomOptions.new()
		found.name = NODE_NAME
		found.room_id = a_room_id
		root.add_child(found)
	return found


## Everything the room's options are now, told to a listener that came late.
static func tell(node: Node) -> void:
	var above := node.get_parent()
	while above != null:
		var options := in_room(above)
		if options != null:
			for r: Dictionary in RoomOptionCatalog.rows_for(options.room_id):
				options._tell(node, r)
			return
		above = above.get_parent()


## A value an option can have, and JSON and the wire can carry.
static func is_plain(value: Variant) -> bool:
	if value is float:
		return is_finite(value)
	return value is bool or value is int or (value is String and (value as String).length() <= MAX_TEXT)


## Whether this player may change the room: in a session it is the host's.
static func may_change(tree: SceneTree) -> bool:
	var nm := tree.root.get_node_or_null("NetworkManager")
	return nm == null or not nm.is_active() or nm.is_host()


# ── values ────────────────────────────────────────────────────────────────────

## The option as the room has it: what was picked, or the room's own where nothing was or it is not to be had.
func value(id: String) -> Variant:
	var r := RoomOptionCatalog.row(room_id, id)
	var kept: Variant = _values.get(id)
	if r.is_empty():
		return kept
	if kept == null or not RoomOptionCatalog.allows(r, kept):
		return RoomOptionCatalog.default_of(r)
	return kept


## What was picked and cannot be had now (a wallpaper whose mod is off), or null.
func missing(id: String) -> Variant:
	var r := RoomOptionCatalog.row(room_id, id)
	var kept: Variant = _values.get(id)
	return kept if kept != null and not r.is_empty() and not RoomOptionCatalog.allows(r, kept) else null


## Every value that is not the room's own, for a slot or for the other players.
func values() -> Dictionary:
	return _values.duplicate()


## The player's pick: put on the room, and sent to everyone in a session. Only its host has one to make.
func pick(id: String, to: Variant) -> void:
	var want := values()
	want[id] = to
	_pick(want, style())


## Another of the room's looks (RoomLook): its walls and floor are the look's own again, what is in the room stays.
func pick_style(id: String) -> void:
	var want := values()
	for r: Dictionary in RoomOptionCatalog.rows_for(room_id):
		if r["type"] == "surface":
			want.erase(r["id"])
	_pick(want, id)


## The room as it was made, in every way.
func reset() -> void:
	_pick({}, "")


## A style and a set of values at once (RoomFurnishings), sent to everyone as a pick is.
func put_on(want: Dictionary, to_style: String) -> void:
	_pick(want, to_style)


func _pick(want: Dictionary, to_style: String) -> void:
	if not may_change(get_tree()):
		print("[RoomOptions] not changed: in a session the room is the host's")
		return
	var look := room_look()
	if look != null:
		look.set_look(to_style)
	apply(want)
	var nm := get_tree().root.get_node_or_null("NetworkManager")
	if nm != null:
		nm.report_event(NetEvents.Event.EV_ROOM_OPTIONS, {"room": room_id, "look": style(), "values": values()})


## The room's looks, null for a room with none.
func room_look() -> RoomLook:
	for child: Node in get_parent().get_children():
		if child is RoomLook:
			return child as RoomLook
	return null


func style() -> String:
	var look := room_look()
	return look.look if look != null else ""


## Make the room this and nothing else: an option `want` does not name goes back to the room's own.
func apply(want: Variant) -> void:
	var next := _sane(want)
	var ids := {}
	for id: String in _shown:
		ids[id] = true
	for id: String in next:
		ids[id] = true
	_values = next
	var moved: Array[Dictionary] = []
	for id: String in ids:
		var r := RoomOptionCatalog.row(room_id, id)
		if r.is_empty():
			print("[RoomOptions] '%s' is no option of %s here (its mod is off?): kept, not applied" % [id, room_id])
			continue
		if missing(id) != null:
			print("[RoomOptions] %s: '%s' is not here (its mod is off?): the room keeps its own" % [id, str(missing(id))])
		if RoomOptionCatalog.same(_shown.get(id, RoomOptionCatalog.default_of(r)), value(id)):
			continue
		_shown[id] = value(id)
		moved.append(r)
	_show(moved)
	for r: Dictionary in moved:
		var id := str(r["id"])
		print("[RoomOptions] %s: %s = %s" % [room_id, id, str(value(id))])
		changed.emit(id, value(id))


## Put some of the options on the room as they are now.
func _show(some: Array[Dictionary]) -> void:
	if some.any(func(r: Dictionary) -> bool: return r["type"] == "surface" and r.has("meshes")):
		_repaint()
	for r: Dictionary in some:
		if r.has("nodes") and r["type"] == "switch":
			_switch(r)
		for node: Node in get_tree().get_nodes_in_group(LISTENERS):
			if get_parent().is_ancestor_of(node):
				_tell(node, r)


## One of the player's own pictures has been read: whatever is to wear it can.
func room_texture_ready(finish_id: String) -> void:
	var worn: Array[Dictionary] = []
	for r: Dictionary in RoomOptionCatalog.rows_for(room_id):
		if r["type"] == "surface" and str(value(str(r["id"]))) == finish_id:
			worn.append(r)
	_show(worn)


## What a slot or a peer sent, less anything no option could hold and anything that is only the room's own.
func _sane(want: Variant) -> Dictionary:
	var out := {}
	if not want is Dictionary:
		return out
	for id: Variant in want:
		if out.size() >= MAX_VALUES:
			print("[RoomOptions] more than %d values: the rest are dropped" % MAX_VALUES)
			break
		var to: Variant = want[id]
		if not id is String or (id as String).is_empty() or (id as String).length() > MAX_TEXT or not is_plain(to):
			print("[RoomOptions] dropped a value no option could have (%s)" % str(id).left(MAX_TEXT))
			continue
		var r := RoomOptionCatalog.row(room_id, id)
		if not r.is_empty():
			# JSON has no whole numbers: a choice of 2 comes back as 2.0. Kept as the room wrote it.
			for choice: Array in r.get("choices", []):
				if RoomOptionCatalog.same(choice[1], to):
					to = choice[1]
			if RoomOptionCatalog.same(to, RoomOptionCatalog.default_of(r)):
				continue
		out[id] = to
	return out


func _finish_of(r: Dictionary) -> Dictionary:
	if r["type"] != "surface":
		return {}
	var id := str(value(str(r["id"])))
	var finish := {} if id.is_empty() else RoomFinishes.fit(id, r.get("base", Color.WHITE))
	if not finish.is_empty():
		finish["flat"] = r["of"] != "wall"
	return finish


func _tell(node: Node, r: Dictionary) -> void:
	if node.has_method(METHOD):
		node.call(METHOD, str(r["id"]), value(str(r["id"])), _finish_of(r))
	else:
		push_warning("[RoomOptions] %s is in '%s' and has no %s()" % [node.name, LISTENERS, METHOD])


# ── things that are there or not ──────────────────────────────────────────────

func _switch(r: Dictionary) -> void:
	var on := bool(value(str(r["id"])))
	var own := on == bool(RoomOptionCatalog.default_of(r))
	for path: String in r["nodes"]:
		var node := get_parent().get_node_or_null(path)
		if node == null:
			push_warning("[RoomOptions] %s: nothing at '%s'" % [r["id"], path])
			continue
		if not _switched.has(node):
			_switched[node] = [node.get("visible"), node.process_mode]
		var authored: Array = _switched[node]
		if "visible" in node:
			node.set("visible", authored[0] if own else on)
		# Disabled takes its colliders out of the room as well: a hidden lever could still be grabbed.
		node.process_mode = authored[1] if own else (Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED)


# ── surfaces ──────────────────────────────────────────────────────────────────

## Take the finishes off and put on the ones the room has now. The shell's materials are the bake's while it is on one
## (a headset, a desktop with Shadows off), so there the shell is taken off it first and put back after.
func _repaint() -> void:
	var again := func() -> void:
		lift()
		lay()
	var shell := _shell()
	if shell == null:
		again.call()
	else:
		shell.change_bake(shell.gi_bake, again)


func _shell() -> ShellLighting:
	for child: Node in get_parent().get_children():
		if child is ShellLighting:
			return child as ShellLighting
	var found := get_parent().find_children("*", "ShellLighting", true, false)
	return null if found.is_empty() else found[0] as ShellLighting


## Every mesh back in what it wore under its finish.
func lift() -> void:
	for i in range(_laid.size() - 1, -1, -1):
		var mi: Variant = _laid[i][0]
		if is_instance_valid(mi):
			(mi as MeshInstance3D).set_surface_override_material(_laid[i][1], _laid[i][2])
	_laid.clear()


func lay() -> void:
	for r: Dictionary in RoomOptionCatalog.rows_for(room_id):
		if r["type"] != "surface" or not r.has("meshes"):
			continue
		var finish := _finish_of(r)
		if finish.is_empty():
			continue
		var slot := int(r.get("slot", 0))
		# One copy a material, not one a mesh: the wall round a window is four meshes in one paint.
		var copies := {}
		for path: String in r["meshes"]:
			var mi := get_parent().get_node_or_null(path) as MeshInstance3D
			if mi == null or mi.mesh == null or slot >= mi.get_surface_override_material_count():
				push_warning("[RoomOptions] %s: no mesh with a material %d at '%s'" % [r["id"], slot, path])
				continue
			var worn := mi.get_active_material(slot)
			if not copies.has(worn):
				copies[worn] = dress(worn, finish, r.get("sense", Vector2.ONE))
			if copies[worn] == null:
				push_warning("[RoomOptions] %s: '%s' wears nothing that can take a finish" % [r["id"], path])
				continue
			_laid.append([mi, slot, mi.get_surface_override_material(slot)])
			mi.set_surface_override_material(slot, copies[worn])


## A copy of `worn` with a finish on it, or null for a material that has nowhere to put one.
##
## `sense` is which way the texture runs, for the room shaders that lay it out by world position: x is -1 on a wall where
## the world's axis runs to the left as seen from inside, and y is -1 to have the picture the right way up. (1, 1) is how
## the room's own plaster is laid, which has no up.
static func dress(worn: Material, finish: Dictionary, sense: Vector2) -> Material:
	if worn is ShaderMaterial:
		return _dress_shader(worn as ShaderMaterial, finish, sense)
	if worn is BaseMaterial3D:
		return _dress_standard(worn as BaseMaterial3D, finish)
	if worn == null:
		return _dress_standard(StandardMaterial3D.new(), finish)
	return null


## The uniforms are the shell shaders' own (pbr_surface_common.gdshaderinc). A mod's shader takes a finish by having the
## same ones: `tint` for paint, `albedo_tex` for a texture, and as many of the others as it draws.
static func _dress_shader(worn: ShaderMaterial, finish: Dictionary, sense: Vector2) -> ShaderMaterial:
	if worn.shader == null:
		return null
	var has := {}
	for u: Dictionary in worn.shader.get_shader_uniform_list():
		has[str(u["name"])] = true
	var textured := finish["texture"] != null
	if not has.has("albedo_tex" if textured else "tint"):
		return null
	var mat := worn.duplicate() as ShaderMaterial
	mat.set_shader_parameter("tint", finish["tint"])
	if not textured:
		return mat
	var tile: Vector2 = finish["tile"]
	for pair: Array in [
			["albedo_tex", finish["texture"]], ["normal_tex", finish["normal"]],
			["roughness_tex", finish["roughness_tex"]], ["ao_tex", finish["ao"]],
			["ao_enabled", finish["ao"] != null], ["roughness_scale", finish["roughness"]],
			["tiles_per_metre", 1.0 / tile.x], ["uv_sense", sense * Vector2(1.0, tile.x / tile.y)],
			["swap_uv", false], ["uv_offset", Vector2.ZERO],
			["paint_over", 0.0], ["normal_strength", 1.0]]:
		if has.has(pair[0]):
			mat.set_shader_parameter(pair[0], pair[1])
	return mat


## A Godot material: the texture is laid out by world position, so a mod's walls need no UVs made for it.
static func _dress_standard(worn: BaseMaterial3D, finish: Dictionary) -> BaseMaterial3D:
	var mat := worn.duplicate() as BaseMaterial3D
	mat.albedo_color = finish["tint"]
	if finish["texture"] == null:
		return mat
	mat.albedo_texture = finish["texture"]
	mat.normal_enabled = finish["normal"] != null
	mat.normal_texture = finish["normal"]
	mat.roughness = finish["roughness"]
	mat.roughness_texture = finish["roughness_tex"]
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	# Up the picture is up a wall, and along Z on a floor.
	var tile: Vector2 = finish["tile"]
	var flat: bool = finish.get("flat", false)
	mat.uv1_scale = Vector3(1.0 / tile.x, 1.0 / (tile.x if flat else tile.y), 1.0 / (tile.y if flat else tile.x))
	mat.uv1_offset = Vector3.ZERO
	return mat
