## Swaps a room's shell materials to the unshaded variant on a headset, and
## feeds them the room's real lights.
##
## On mobile VR, and on a desktop whose Shadows setting is off (`desktop_bake`), live.
## Any other desktop keeps Godot's lighting on the shell: the whole trade here is
## buying fragment cost back by giving up shadows, probes and clustering, and a
## desktop GPU that can cast shadows is not short of any of them. See
## `pbr_surface_unshaded.gdshader` for the measurement that motivates it.
##
## WHAT IT OWNS. Only the shell materials' own light uniforms. It never writes a
## Light3D — it reads them, every one of them, and so a switch flipped, a cord
## pulled, a TV turned on or the time lever dragged all still reach the walls
## through their ordinary owner. That is the whole reason this is a light LOOP
## rather than authored constants.
class_name ShellLighting
extends Node

## The bound volume changed, because the wall switch was flipped. PropLighting
## listens so the machines and the furniture go dark with the walls rather than
## staying lit in a room whose light was just switched off.
signal bake_volume_changed(volume: Dictionary)

## Every shell shader, and the unshaded twin it is swapped to on a headset.
##
## A map rather than one pair because a room's shell is not one material: the
## bedroom's walls, floor and ceiling all wear `pbr_surface`, and the arcade's
## floor and ceiling are two procedural shaders that could not be one - a neon
## carpet pattern and a tile grid are not a texture set. What they share is the
## contract, not the paint: each twin reads the same baked volume through
## `shell_gi.gdshaderinc` and takes the same uniforms from this node.
const SHELL_SHADERS := {
	"res://Shaders/pbr_surface.gdshader": "res://Shaders/pbr_surface_unshaded.gdshader",
	"res://Shaders/arcade_carpet.gdshader": "res://Shaders/arcade_carpet_unshaded.gdshader",
	"res://Shaders/ceiling_tiles.gdshader": "res://Shaders/ceiling_tiles_unshaded.gdshader",
}

## Slots in the shader. Past this the lights are ranked and the tail dropped.
const MAX_LIGHTS := 4

## Room to convert and light. Empty means this node's parent, which is what a
## room scene wants.
@export var room_path: NodePath

## How often the light uniforms are refreshed, in seconds. The room's lights
## change on a human action — a switch, a cord, a lever — never per frame, and
## the one exception (the TV's screen-cast light) already updates on a six-frame
## cadence of its own. 10 Hz is under the rate any of those reads as stepped at
## and costs a few dozen uniform writes.
@export var update_interval: float = 0.1

## WorldEnvironment whose ambient this shell follows. Empty means the room is
## searched for one. Godot's own ambient never reaches an unshaded fragment, so
## without this the blinds and the time lever would still move every light in
## the room and leave the walls' base level fixed.
@export var world_env_path: NodePath

## How much darker the downward half of the hemispheric ambient is than the
## upward half. Godot's ambient is one flat colour, which leaves a normal map
## dead wherever no lamp reaches; splitting it costs one mix and keeps the
## plaster's relief readable there.
@export_range(0.0, 1.0) var ambient_floor_ratio: float = 0.45

## Basename of this room's baked irradiance volumes under `res://Scenes/baked`,
## as written by `DevTools/room/bake_shell_gi.gd`. Empty, or a bake that is not on
## disk, leaves every material on the analytic loop — which is what a room
## without a bake wants, and is why this is not an error.
@export var gi_bake: String = ""

## Render layer the bake covers. The volume is fitted to the room's INTERIOR;
## the ground, road and kerbs outside the window are on layer 2, sit far outside
## it, and keep the analytic loop.
@export_flags_3d_render var gi_layers: int = 1

## Whether a desktop with its shadows off puts this room's shell on the bake (QualityManager.baked_walls). The props
## keep Godot's lights there, so the shell-only lights stay for them. Off for whatever MAKES the bake.
@export var desktop_bake: bool = true

const BAKE_DIR := "res://Scenes/baked"

## Group naming the lights the two bakes differ by. Their state chooses which
## volume is bound.
const SWITCHED_GROUP := "ceiling_light"

## Lights that exist only to fake shell lighting, and which a bake makes
## redundant. The bedroom's "Dusk" is a directional fill standing in for sky
## light indoors, and "FloorBounce" is a fake bounce under the ceiling globe -
## both were authored because nothing was lighting the walls. The volume carries
## both now, and every light left in the room costs the PROPS: measured on a
## Quest 3 at eye buffer 1.75x, the room's lights are 5.8 ms of a 24.9 ms frame.
##
## Only dropped where a bake is actually bound, so a desktop and any room
## without one keep them.
const SHELL_ONLY_GROUP := "shell_only_light"

var _materials: Array[ShaderMaterial] = []
var _baked_surfaces: Array[ShaderMaterial] = []
var _baked_shader: Shader
var _full_shader: Shader
## Render layer mask each material's meshes were found on, parallel to
## `_materials`. A light only reaches a material whose layers its cull mask
## covers — that split is what keeps the street's sun off the bedroom's walls
## and the bedroom's lamp off the street.
var _layers: PackedInt32Array = PackedInt32Array()
## World-space bounds of the meshes wearing each material, parallel to
## `_materials`. A material is shared by every wall in the room, so there is no
## single point to measure a light's distance from — but there IS a box, and the
## nearest point on it is what decides whether a light reaches the material at
## all. Without this the ranking is by raw energy, and the street lamp outside
## (3.6 energy, 16 m away, 14 m range) takes the top slot in the bedroom while
## contributing nothing, pushing a lamp that IS lighting the wall out of the
## budget. That is not hypothetical: it is what the first run did.
var _bounds: Array[AABB] = []
var _room: Node3D
## Every Light3D under the room, walked once and kept. _refresh reads it ten
## times a second, and walking an eight-machine arcade for it each time cost
## 9 ms a refresh on a Quest 3 - a dropped frame every tenth frame. Lights come
## and go with spawned objects, so the tree's add/remove signals mark the list
## stale and the next refresh rewalks.
var _lights: Array[Light3D] = []
var _lights_stale := true
var _elapsed: float = 0.0
## {"on": {"irr": ImageTexture3D, "dir": ImageTexture3D}, "off": {...}}
var _volumes: Dictionary = {}
var _gi_min: Vector3
var _gi_size: Vector3
## Which volume is currently bound, so a rebind only happens when it changes.
var _gi_state: String = ""
## The ambient the volume was baked under, linear colour times energy, from the
## bake's `gi_ambient`. Zero for a bake that predates it, which keeps the volume
## at exactly its baked level.
var _gi_ambient: Vector3 = Vector3.ZERO
## How much of the "on" volume is the "off" one, per channel, room mean. The
## "off" volume is all daylight; the rest of "on" is the ceiling light, which the
## time lever does not move.
var _gi_share: Vector3 = Vector3.ZERO
## Daylight scale the volume is drawn at, so the time lever and the blinds reach
## the walls. The bake is taken at one moment - the authored dusk, blinds as
## authored - and without this the bedroom with its light off read as dusk at
## midnight and with the blinds shut. See _daylight_tint.
var _gi_tint: Vector3 = Vector3.ONE


const OFF_CFG := "/sdcard/Android/data/com.xenu.retroxr/files/shellshaded.cfg"


## Mobile VR is the only place this trade is worth making.
##
## `--shell-unshaded` forces it on anywhere, which is how the headset path gets
## LOOKED at: the whole point of this shader is how the room reads, and a
## desktop render of the desktop path cannot show a regression in it. Same shape
## as the other on-device QA hooks in this project.
##
## `shellshaded.cfg` in the external files dir forces it back OFF on a headset,
## so ONE build measures both arms of a before/after sweep. Two builds would
## have to be compared across two installs and two sessions, which is a worse
## measurement of a difference this size. Unlike vrsprobe.cfg this is NOT
## deleted as it is read: an adb-pushed file lands owned by `shell` and the app
## cannot remove it, so a self-deleting probe would log a failure every launch
## and stay wedged on anyway. Remove it over adb when the sweep is done.
static func active() -> bool:
	if OS.get_cmdline_user_args().has("--shell-unshaded"):
		return true
	if OS.get_name() != "Android":
		# Use the platform feature, independent of the renderer selected on PC.
		return OS.has_feature("mobile")
	if FileAccess.file_exists(OFF_CFG):
		print("[ShellLighting] shellshaded.cfg present - staying on Godot lighting")
		return false
	return true


func _ready() -> void:
	var headset := active()
	if not headset and not (desktop_bake and QualityManager.is_desktop()):
		set_process(false)
		return
	_room = get_node_or_null(room_path) as Node3D
	if _room == null:
		_room = get_parent() as Node3D
	if _room == null:
		set_process(false)
		return
	get_tree().node_added.connect(_on_tree_changed)
	get_tree().node_removed.connect(_on_tree_changed)
	if headset:
		_enter(true)
		return
	set_process(false)
	QualityManager.baked_walls_changed.connect(_on_baked_walls_changed)
	if QualityManager.baked_walls():
		_on_baked_walls_changed(true)


## A desktop's Shadows setting moved. Only a room with a whole bake goes: the four-light loop the others would fall
## back to on a headset is no better than the lights a desktop already has.
func _on_baked_walls_changed(on: bool) -> void:
	if on == _on_bake:
		return
	if not on:
		_leave()
		return
	if _volumes.is_empty():
		_load_bake()
	if _volumes.is_empty():
		print("[ShellLighting] %s has no bake: its walls stay lit with Shadows off" % _room.name)
		return
	_enter(false)


## Whether the shell is on its unshaded shaders now.
var _on_bake := false
## The shader each of `_materials` came from, for _leave.
var _sources: Array[Shader] = []


## The shell's materials belong to the room's scene file and outlive the room: left on the bake, the next visit would
## find no shell to convert, and a lit room its walls unlit.
func _exit_tree() -> void:
	if _on_bake and not active():
		_leave()


## Back to Godot's lights, as the room was authored.
func _leave() -> void:
	use_bedroom_maps(false)
	for i in _materials.size():
		_materials[i].shader = _sources[i]
	print("[ShellLighting] %d shell material(s) back on Godot's lights in %s" % [_materials.size(), _room.name])
	_materials.clear()
	_sources.clear()
	_layers.clear()
	_bounds.clear()
	_baked_surfaces.clear()
	_gi_state = ""
	_on_bake = false
	set_process(false)


func _enter(headset: bool) -> void:
	_on_bake = true
	if _volumes.is_empty():
		_load_bake()
	_convert()
	_specialize_bedroom()
	# Logged for the same reason QualityManager logs its resolved state: on a
	# headset the only evidence this path is live is the frame time, and a
	# measurement whose mechanism cannot be seen is not a measurement.
	print("[ShellLighting] %d shell material(s) unshaded in %s, bake %s"
		% [_materials.size(), _room.name,
			"'%s'" % gi_bake if not _volumes.is_empty() else "none"])
	if _materials.is_empty():
		set_process(false)
		return
	if headset:
		_retire_shell_lights()
	_refresh()
	set_process(true)
	# `--bedroom-volume` keeps the walls on the volume, for a before/after picture.
	if not OS.get_cmdline_user_args().has("--bedroom-volume"):
		use_bedroom_maps(true)


## Onto another bake, for a room that changes its paint and lights (RoomLook), or its paint alone, on the bake it has
## (RoomOptions). `repaint` swaps the materials and is called while the shell wears its own shaders, so the new ones are
## converted as a room's own are.
func change_bake(bake: String, repaint: Callable) -> void:
	var was_on := _on_bake
	if was_on:
		_leave()
	repaint.call()
	if bake != gi_bake:
		gi_bake = bake
		_volumes = {}
		_maps = {}
	_mapped_materials.clear()
	_mapped_meshes.clear()
	if not was_on:
		return
	if _volumes.is_empty():
		_load_bake()
	if _volumes.is_empty() and not active():
		print("[ShellLighting] no bake '%s': the walls stay lit with Shadows off" % bake)
		return
	_enter(active())


## The bedroom, in whichever of its looks: its walls have lightmaps and a shader of their own.
func _is_bedroom() -> bool:
	return gi_bake.begins_with("bedroom")


var _maps := {}
var _mapped_materials := {}
var _mapped_meshes := {}
var _maps_on := false


## The bedroom's shell on its 2D lightmaps: the volume and the contact shading projected onto the flat faces
## (bake_bedroom_maps.gd), one 2D read for two 3D ones. It gives up the plaster's normal map. A mesh that no longer
## matches its bake, or a missing file, keeps the volume.
func use_bedroom_maps(enabled: bool) -> void:
	if not _is_bedroom() or _gi_state.is_empty() or enabled == _maps_on:
		return
	# The meshes, not the maps: a room repainted on the bake it has keeps its two pictures and has every mesh to match again.
	if _mapped_meshes.is_empty():
		var file := "%s/%s_maps.res" % [BAKE_DIR, gi_bake]
		var data: Resource = load(file) if ResourceLoader.exists(file) else null
		if data == null:
			push_warning("[ShellLighting] no %s: the walls stay on the volume" % file)
			return
		var meshes: Dictionary = data.get_meta("meshes")
		for path: NodePath in meshes:
			var mi := _room.get_node_or_null(path) as MeshInstance3D
			var entry: Array = meshes[path]
			if mi == null or mi.mesh == null or mi.mesh.get_aabb() != entry[2]:
				print("[ShellLighting] %s is not the mesh that was baked: it stays on the volume" % path)
				continue
			var relative := _room.global_transform.affine_inverse() * mi.global_transform
			var mat := mi.get_surface_override_material(0) as ShaderMaterial
			if not relative.is_equal_approx(entry[1]) or not _materials.has(mat):
				print("[ShellLighting] %s has moved or changed material since the bake: it stays on the volume" % path)
				continue
			if not _mapped_materials.has(mat):
				var mapped := mat.duplicate() as ShaderMaterial
				mapped.shader = load("res://Shaders/bedroom_lightmap.gdshader")
				_mapped_materials[mat] = mapped
			_mapped_meshes[mi] = [mi.mesh, entry[0], mat]
		if _maps.is_empty():
			for state in ["on", "off"]:
				_maps[state] = ImageTexture.create_from_image(data.get_meta(state))
	_maps_on = enabled
	_update_maps()
	for mi: MeshInstance3D in _mapped_meshes:
		var pair: Array = _mapped_meshes[mi]
		mi.mesh = pair[1] if enabled else pair[0]
		mi.set_surface_override_material(0, _mapped_materials[pair[2]] if enabled else pair[2])
	print("[ShellLighting] bedroom maps %s, %d meshes" % [enabled, _mapped_meshes.size()])


func _update_maps() -> void:
	if _maps_on:
		for mat: ShaderMaterial in _mapped_materials.values():
			mat.set_shader_parameter("lightmap", _maps[_gi_state])
			mat.set_shader_parameter("gi_tint", _gi_tint)


## The currently bound volume, for PropLighting to share.
##
## Handed out rather than reloaded so both readers hold the same textures - the
## volume is 400 KB and there is no reason for two copies of it on a headset.
## Empty when this room has no bake, which is PropLighting's signal to leave
## every prop on Godot's lighting.
func volume_for_props() -> Dictionary:
	if _volumes.is_empty():
		return {}
	var state := _gi_state if not _gi_state.is_empty() else _switch_state()
	var pair: Dictionary = _volumes[state]
	return {"irr": pair["irr"], "dir": pair["dir"], "min": _gi_min, "size": _gi_size,
		"tint": _gi_tint}


## Turn off the lights the bake has replaced.
##
## `visible`, not `light_energy`: energy on several of these belongs to
## TimeOfDay and WindowBlinds, which go on writing it, and a value this node
## zeroed would be overwritten by its real owner a frame later.
func _retire_shell_lights() -> void:
	if _volumes.is_empty():
		return
	var retired := 0
	for light in _room_lights():
		if light.is_in_group(SHELL_ONLY_GROUP):
			light.visible = false
			retired += 1
	if retired > 0:
		print("[ShellLighting] retired %d shell-only light(s)" % retired)


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed < update_interval:
		return
	_elapsed = 0.0
	_refresh()


## Read the baked volumes off disk and rebuild them into 3D textures.
##
## They are stored as flat `Image` resources, dims.z slices of dims.y rows
## stacked into one tall image, because an ImageTexture3D drops its source
## images once uploaded and therefore cannot be serialised — ResourceSaver
## writes an empty texture and reports success. The grid's frame rides on the
## image as resource metadata.
func _load_bake() -> void:
	if gi_bake.is_empty():
		return
	var dims := Vector3i.ZERO
	var means := {}
	var loaded := {}
	for state in ["on", "off"]:
		var pair: Dictionary = {}
		for kind in ["irr", "dir"]:
			var path := "%s/%s_gi_%s_%s.res" % [BAKE_DIR, gi_bake, state, kind]
			if not ResourceLoader.exists(path):
				return
			var img: Image = load(path) as Image
			if img == null or not img.has_meta("gi_dims"):
				push_warning("[ShellLighting] %s is not a baked volume" % path)
				return
			dims = img.get_meta("gi_dims")
			_gi_min = img.get_meta("gi_min")
			_gi_size = img.get_meta("gi_size")
			pair[kind] = _volume(img, dims)
			if kind == "irr":
				means[state] = _mean(img)
				if img.has_meta("gi_ambient"):
					_gi_ambient = img.get_meta("gi_ambient")
		loaded[state] = pair
	# A partial bake cannot follow the wall switch. Leave the fallback active.
	_volumes = loaded
	var on: Vector3 = means["on"]
	var off: Vector3 = means["off"]
	_gi_share = Vector3(
		clampf(off.x / maxf(on.x, 0.0001), 0.0, 1.0),
		clampf(off.y / maxf(on.y, 0.0001), 0.0, 1.0),
		clampf(off.z / maxf(on.z, 0.0001), 0.0, 1.0))


## Mean colour of a flat volume, every third texel. It only sets one ratio, and
## the room is loading while it runs.
func _mean(img: Image) -> Vector3:
	var sum := Vector3.ZERO
	var n := 0
	for y in range(0, img.get_height(), 3):
		for x in range(0, img.get_width(), 3):
			var c := img.get_pixel(x, y)
			sum += Vector3(c.r, c.g, c.b)
			n += 1
	return sum / maxf(n, 1)


## The daylight scale for the volume in `state`, from the live ambient against
## the baked one.
##
## The ambient is the one daylight value both the blinds and the time lever
## write, so its ratio stands in for the window's sun and the street lamp as
## well. Per channel, so night tints the room blue rather than only dimming its
## dusk orange. The "on" volume is scaled only in its daylight share - the
## ceiling light is the same at every hour.
func _daylight_tint(state: String, sky: Vector3, energy: float) -> Vector3:
	if _gi_ambient == Vector3.ZERO:
		return Vector3.ONE
	var now := sky * energy
	var ratio := Vector3(
		now.x / maxf(_gi_ambient.x, 0.0001),
		now.y / maxf(_gi_ambient.y, 0.0001),
		now.z / maxf(_gi_ambient.z, 0.0001)).clamp(Vector3.ZERO, Vector3(4, 4, 4))
	if state == "off":
		return ratio
	return Vector3.ONE - _gi_share * (Vector3.ONE - ratio)


func _volume(img: Image, dims: Vector3i) -> ImageTexture3D:
	var slices: Array[Image] = []
	for z in dims.z:
		slices.append(img.get_region(Rect2i(0, z * dims.y, dims.x, dims.y)))
	var tex := ImageTexture3D.new()
	tex.create(img.get_format(), dims.x, dims.y, dims.z, false, slices)
	return tex


## Which baked state the room is in right now, from the wall switch.
func _switch_state() -> String:
	for light in _room_lights():
		if light.is_in_group(SWITCHED_GROUP) and light.is_visible_in_tree() \
				and light.light_energy > 0.0:
			return "on"
	return "off"


## Find every shell material under the room and put it on the unshaded shader.
##
## A material is opted in by its own `shell` uniform rather than by a group on
## the meshes: the material is what the decision is about, and a room's shell is
## thirty-odd MeshInstance3D nodes sharing seven of them. A prop that happens to
## use the same shader — the table, the storage box — leaves `shell` false and
## keeps the real lighting, which is right: a prop is small on screen, so it was
## never part of the cost, and it wants the shadows.
func _convert() -> void:
	var seen: Dictionary = {}
	for node in _room.find_children("*", "GeometryInstance3D", true, false):
		var gi := node as GeometryInstance3D
		for mat in _materials_of(gi):
			var id := mat.get_instance_id()
			if seen.has(id):
				# Shared between meshes on different layers — take the union, so
				# a light reaching either one reaches the material.
				var at: int = seen[id]
				_layers[at] = _layers[at] | gi.layers
				_bounds[at] = _bounds[at].merge(_world_aabb(gi))
				continue
			if not _is_shell(mat):
				continue
			var unshaded: Shader = load(SHELL_SHADERS[mat.shader.resource_path])
			if unshaded == null:
				continue
			_sources.append(mat.shader)
			mat.shader = unshaded
			seen[id] = _materials.size()
			_materials.append(mat)
			_layers.append(gi.layers)
			_bounds.append(_world_aabb(gi))


## Wait for _convert to union the layers of all users of a shared material.
## Keep the general shader for other rooms and surfaces outside the bake.
func _specialize_bedroom() -> void:
	if not _is_bedroom() or not _volumes.has("on") or not _volumes.has("off"):
		return
	for i in _materials.size():
		var mat := _materials[i]
		if (_layers[i] & gi_layers) == 0 or mat.shader.resource_path != SHELL_SHADERS["res://Shaders/pbr_surface.gdshader"]:
			continue
		if _baked_shader == null:
			_full_shader = mat.shader
			_baked_shader = Shader.new()
			_baked_shader.code = _full_shader.code.replace("shader_type spatial;", "shader_type spatial;\n#define BAKED_SHELL")
		_baked_surfaces.append(mat)
		mat.shader = _baked_shader


## Paired headset probe. Both versions use the same bound GI textures.
func use_full_shell(enabled: bool) -> void:
	for mat in _baked_surfaces:
		mat.shader = _full_shader if enabled else _baked_shader
	print("[ShellLighting] full shader %s on %d materials" % [enabled, _baked_surfaces.size()])


func _world_aabb(gi: GeometryInstance3D) -> AABB:
	return gi.global_transform * gi.get_aabb()


func _materials_of(gi: GeometryInstance3D) -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = []
	var over := gi.material_override as ShaderMaterial
	if over != null:
		out.append(over)
	var mi := gi as MeshInstance3D
	if mi == null or mi.mesh == null:
		return out
	for i in mi.mesh.get_surface_count():
		var mat := mi.get_surface_override_material(i) as ShaderMaterial
		if mat == null:
			mat = mi.mesh.surface_get_material(i) as ShaderMaterial
		if mat != null:
			out.append(mat)
	return out


func _is_shell(mat: ShaderMaterial) -> bool:
	if mat.shader == null or not SHELL_SHADERS.has(mat.shader.resource_path):
		return false
	return mat.get_shader_parameter("shell") == true


## Push the current lights into every shell material.
func _refresh() -> void:
	var lights := _gather()
	var env := _environment()
	var sky := Vector3(0.35, 0.33, 0.30)
	var energy := 1.0
	if env != null:
		var c := env.ambient_light_color.srgb_to_linear()
		sky = Vector3(c.r, c.g, c.b)
		energy = env.ambient_light_energy
	var ground := sky * ambient_floor_ratio
	var state := _switch_state() if not _volumes.is_empty() else ""
	var rebind := state != _gi_state
	if rebind and not state.is_empty():
		print("[ShellLighting] bake state -> %s" % state)
	_gi_state = state
	var tint := _daylight_tint(state, sky, energy) if not state.is_empty() else Vector3.ONE
	var retint := rebind or tint.distance_to(_gi_tint) > 0.002
	_gi_tint = tint
	if retint and not state.is_empty():
		_update_maps()
		bake_volume_changed.emit(volume_for_props())
	for i in _materials.size():
		var mat := _materials[i]
		mat.set_shader_parameter("ambient_sky", sky)
		mat.set_shader_parameter("ambient_ground", ground)
		mat.set_shader_parameter("ambient_energy", energy)
		# A material the bake covers takes the volume and skips the loop
		# entirely. One the bake does not reach - the street outside the window -
		# keeps the loop, so it still follows the time of day.
		var baked: bool = not state.is_empty() and _layers[i] & gi_layers != 0
		if rebind or not baked:
			mat.set_shader_parameter("use_gi", baked)
		if baked:
			if retint:
				mat.set_shader_parameter("gi_tint", tint)
			if rebind:
				var pair: Dictionary = _volumes[state]
				mat.set_shader_parameter("gi_irr", pair["irr"])
				mat.set_shader_parameter("gi_dir", pair["dir"])
				mat.set_shader_parameter("gi_min", _gi_min)
				mat.set_shader_parameter("gi_size", _gi_size)
			continue
		_write(mat, _for_layer(lights, _layers[i], _bounds[i]))


## Never cached. WindowBlinds._ready() replaces WorldEnvironment.environment with
## a duplicate, so a reference taken once can be the copy that got discarded —
## the same trap time_of_day.gd documents.
func _environment() -> Environment:
	var node := get_node_or_null(world_env_path) as WorldEnvironment
	if node == null:
		var found := _room.find_children("*", "WorldEnvironment", true, false)
		if found.is_empty():
			return null
		node = found[0] as WorldEnvironment
	return node.environment if node != null else null


## Every light that is actually contributing. A hidden light, a light with no
## energy and a light whose whole subtree is hidden all read the same to a
## player, so all three are dropped here rather than written as a zero.
func _gather() -> Array[Light3D]:
	var out: Array[Light3D] = []
	for light in _room_lights():
		if not light.is_visible_in_tree() or light.light_energy <= 0.0:
			continue
		out.append(light)
	return out


func _room_lights() -> Array[Light3D]:
	if _lights_stale:
		_lights.clear()
		for node in _room.find_children("*", "Light3D", true, false):
			_lights.append(node as Light3D)
		_lights_stale = false
	return _lights


func _on_tree_changed(node: Node) -> void:
	if node is Light3D:
		_lights_stale = true


## The MAX_LIGHTS lights that put the most light on this material.
##
## Ranked by how much energy ARRIVES, not by how much the light has: a
## positional light is scored at the nearest point of the material's own bounds,
## through the same falloff the shader will use, and a light whose range does
## not reach the bounds at all scores zero and is dropped. A directional keeps
## its energy wherever it is.
func _for_layer(lights: Array[Light3D], layers: int, bounds: AABB) -> Array[Light3D]:
	var reach: Array[Light3D] = []
	var score: Dictionary = {}
	for light in lights:
		if light.light_cull_mask & layers == 0:
			continue
		var s := _arriving(light, bounds)
		if s <= 0.0:
			continue
		score[light.get_instance_id()] = s
		reach.append(light)
	reach.sort_custom(func(a: Light3D, b: Light3D) -> bool:
		return score[a.get_instance_id()] > score[b.get_instance_id()])
	if reach.size() > MAX_LIGHTS:
		reach.resize(MAX_LIGHTS)
	return reach


## Energy arriving at the nearest point of `bounds`. Zero means out of range.
func _arriving(light: Light3D, bounds: AABB) -> float:
	if light is DirectionalLight3D:
		return light.light_energy
	var p := light.global_position
	var near := Vector3(
		clampf(p.x, bounds.position.x, bounds.end.x),
		clampf(p.y, bounds.position.y, bounds.end.y),
		clampf(p.z, bounds.position.z, bounds.end.z))
	var dist := p.distance_to(near)
	var spot := light as SpotLight3D
	var range_m: float = spot.spot_range if spot != null else (light as OmniLight3D).omni_range
	var falloff: float = spot.spot_attenuation if spot != null else (light as OmniLight3D).omni_attenuation
	if dist >= range_m:
		return 0.0
	# The same curve the shader uses, so the ranking agrees with the result.
	var nd := dist / range_m
	nd = nd * nd
	nd = nd * nd
	nd = maxf(1.0 - nd, 0.0)
	nd = nd * nd
	return light.light_energy * nd * pow(maxf(dist, 0.0001), -maxf(falloff, 0.0001))


func _write(mat: ShaderMaterial, lights: Array[Light3D]) -> void:
	var vecs := PackedVector4Array()
	var rgbe := PackedVector4Array()
	var axis := PackedVector4Array()
	var falloff := PackedVector4Array()
	for light in lights:
		var basis := light.global_transform.basis
		var origin := light.global_position
		if light is DirectionalLight3D:
			# A light points down its own -Z, so the direction TO it is +Z. The
			# w carries the negative that means "directional" to the shader.
			var to_light := basis.z.normalized()
			vecs.append(Vector4(to_light.x, to_light.y, to_light.z, -1.0))
			axis.append(Vector4(0.0, 0.0, 0.0, 2.0))
			# A directional reads neither, but the four arrays are indexed by the
			# same i — skipping one here shifts every later light onto the wrong
			# falloff and leaves the array a slot short.
			falloff.append(Vector4(1.0, 1.0, 0.0, 0.0))
		elif light is SpotLight3D:
			var spot := light as SpotLight3D
			var aim := -basis.z.normalized()
			vecs.append(Vector4(origin.x, origin.y, origin.z, spot.spot_range))
			axis.append(Vector4(aim.x, aim.y, aim.z, cos(deg_to_rad(spot.spot_angle))))
			falloff.append(Vector4(spot.spot_attenuation, spot.spot_angle_attenuation, 0.0, 0.0))
		else:
			var omni := light as OmniLight3D
			var range_m: float = omni.omni_range if omni != null else 1.0
			vecs.append(Vector4(origin.x, origin.y, origin.z, range_m))
			# Above 1.0, so no cone test can ever narrow an omni.
			axis.append(Vector4(0.0, 0.0, 0.0, 2.0))
			falloff.append(Vector4(
				omni.omni_attenuation if omni != null else 1.0, 1.0, 0.0, 0.0))
		# Linear, because a shader gets no sRGB conversion on a plain vec4 array —
		# `light_rgbe` cannot be `source_color`, it carries an energy in its alpha.
		# Skipping this washed every light out and was half of why the first run
		# read flat.
		var c := light.light_color.srgb_to_linear()
		rgbe.append(Vector4(c.r, c.g, c.b, light.light_energy))

	# The tail is written rather than left stale: `light_count` stops the shader
	# reading it, but a slot holding a light that was switched off an hour ago is
	# a trap for the next person to read a uniform dump.
	while vecs.size() < MAX_LIGHTS:
		vecs.append(Vector4(0.0, 0.0, 0.0, -1.0))
		rgbe.append(Vector4(0.0, 0.0, 0.0, 0.0))
		axis.append(Vector4(0.0, 0.0, 0.0, 2.0))
		falloff.append(Vector4(1.0, 1.0, 0.0, 0.0))

	mat.set_shader_parameter("light_count", lights.size())
	mat.set_shader_parameter("light_vec", vecs)
	mat.set_shader_parameter("light_rgbe", rgbe)
	mat.set_shader_parameter("light_axis", axis)
	mat.set_shader_parameter("light_falloff", falloff)
