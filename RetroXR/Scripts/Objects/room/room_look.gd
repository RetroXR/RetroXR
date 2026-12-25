## RoomLook — another paint job for a room: its walls, its ceiling light and the bake that goes with them, standing
## beside the room as it was made and never instead of it.
##
## A save slot or a layout names one (`"look"`, ScenePersistence) and the room wears it for as long as that slot stands;
## a slot that names none, and Clean Room, have the room as authored. Nothing of the room's scene file is written: the
## meshes wear COPIES of its materials, since those belong to the scene file and outlive the room (the next visit would
## find them painted).
##
## Paint is a tint over the same plaster and carpet, so a look brings no texture. Its light is baked for the headset as
## the room's own is, under the look's id (docs/dev/room-layouts.md has the two commands).
class_name RoomLook
extends Node

## look id -> what it changes. Ids are PERSISTED in slots, and name the look's bake: never rename one.
##   paint   a mesh -> the tint of the material it wears, on every mesh that wears it
##   own     a mesh -> a tint for that mesh alone
##   lights  a light -> its color
##   name    what the Room Options page calls it
const LOOKS := {
	# The 90s bedroom with one slate-blue wall behind the bed, the others off-white, and a whiter ceiling light.
	"bedroom_blue": {
		"name": "Blue Bedroom",
		"paint": {
			"Room/WestWallN": Color(0.87, 0.84, 0.79),
			"Room/Ceiling": Color(0.94, 0.93, 0.9),
			"Floor/MeshInstance3D": Color(0.87, 0.89, 0.93),
		},
		"own": {"Room/EastWall": Color(0.37, 0.48, 0.63)},
		"lights": {
			"FanGlobeLight": Color(1.0, 0.95, 0.88),
			"FanGlobeLight/FloorBounce": Color(1.0, 0.95, 0.88),
		},
	},
}

@export var shell_lighting_path: NodePath

## The look the room wears now, "" for the room as authored.
var look := ""

var _authored_bake := ""
## What the look took the place of: mesh -> its material, light -> its color.
var _materials: Dictionary = {}
var _colors: Dictionary = {}


func _init() -> void:
	add_to_group(ScenePersistence.LOOK_GROUP)


## Dress the room, or undress it with "". A look this build does not have (a slot from a newer one) is the authored room.
func set_look(id: String) -> void:
	if not id.is_empty() and not LOOKS.has(id):
		print("[RoomLook] '%s' is not a look this version has: the room stays as authored" % id)
		id = ""
	if id == look:
		return
	var shell := get_node_or_null(shell_lighting_path) as ShellLighting
	if shell == null:
		_dress(id)
	else:
		if look.is_empty():
			_authored_bake = shell.gi_bake
		shell.change_bake(_authored_bake if id.is_empty() else id, _dress.bind(id))
	print("[RoomLook] '%s' -> '%s': %d meshes and %d lights changed" % [look, id, _materials.size(), _colors.size()])
	look = id


## The look, under whatever the player has put on the walls (RoomOptions): that comes off first and goes back on last,
## or the look would take a wallpaper for the room's own plaster and tint it.
func _dress(id: String) -> void:
	var options := RoomOptions.in_room(get_parent())
	if options != null:
		options.lift()
	_repaint(id)
	if options != null:
		options.lay()


func _repaint(id: String) -> void:
	for mi: MeshInstance3D in _materials:
		if is_instance_valid(mi):
			mi.set_surface_override_material(0, _materials[mi])
	for light: Light3D in _colors:
		if is_instance_valid(light):
			light.light_color = _colors[light]
	_materials.clear()
	_colors.clear()
	if id.is_empty():
		return
	var spec: Dictionary = LOOKS[id]
	var room := get_parent()
	var alone: Dictionary = {}
	for path: String in spec["own"]:
		alone[_worn(room, path)] = spec["own"][path]
	var copies: Dictionary = {}
	for path: String in spec["paint"]:
		var mi := _worn(room, path)
		if mi != null:
			copies[mi.get_surface_override_material(0)] = _tinted(mi, spec["paint"][path])
	for node: Node in room.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.get_surface_override_material_count() == 0:
			continue
		var worn := mi.get_surface_override_material(0)
		if alone.has(mi):
			_materials[mi] = worn
			mi.set_surface_override_material(0, _tinted(mi, alone[mi]))
		elif worn != null and copies.has(worn):
			_materials[mi] = worn
			mi.set_surface_override_material(0, copies[worn])
	for path: String in spec["lights"]:
		var light := room.get_node_or_null(path) as Light3D
		if light == null:
			push_warning("[RoomLook] '%s': no light at '%s'" % [id, path])
			continue
		_colors[light] = light.light_color
		light.light_color = spec["lights"][path]


func _worn(room: Node, path: String) -> MeshInstance3D:
	var mi := room.get_node_or_null(path) as MeshInstance3D
	if mi == null or mi.get_surface_override_material_count() == 0 \
			or not mi.get_surface_override_material(0) is ShaderMaterial:
		push_warning("[RoomLook] no painted mesh at '%s'" % path)
		return null
	return mi


static func _tinted(mi: MeshInstance3D, tint: Color) -> ShaderMaterial:
	var copy := mi.get_surface_override_material(0).duplicate() as ShaderMaterial
	copy.set_shader_parameter("tint", tint)
	return copy
