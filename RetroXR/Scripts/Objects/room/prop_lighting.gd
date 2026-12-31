## Puts the room's PROPS on the same baked volume as its shell, on a headset.
##
## `ShellLighting` did the walls; this does the consoles, the sets and the
## furniture standing in front of them. Measured on a Quest 3 at eye buffer
## x1.75 with the shell already baked, the props' pipeline was 24% of the frame
## and substituting a constant colour for it took 21.6% off the whole frame —
## by then more than the shell was still worth.
##
## WHAT IT CONVERTS to the prop shader:
##   • StandardMaterial3D / ORMMaterial3D, plus the two ShaderMaterials in
##     FLAT_SHADERS, which become a flat colour. Any other ShaderMaterial is
##     somebody's authored effect — the CRT phosphor, the screen, the outline —
##     and replacing one would be replacing the thing it was written for.
##   • The ones in BAKE_SHADERS keep their material and get the bake at the
##     end of their own fragment() (_bake_custom): pages, cords, discs, LCDs.
##   • Opaque and plainly sampled only. A see-through surface, and one whose
##     texture is point-sampled or does not repeat, keeps its material and is
##     drawn as an override is (below).
##   • An override keeps its material too, since its scripts may hold it, but
##     the renderer draws it with the prop shader (see _unlight).
##   • Nothing on the exterior layer. The volume is fitted to the room's inside,
##     and the street is nowhere near it.
##   • ControllerArt owns the unshaded materials used for its grab fade.
## Room lights stay in the tree as inputs to the bake but leave the renderer.
## This also covers custom materials and swaps that the converter never sees.
##
## The prop's own albedo, normal and emission maps are carried across, so a
## console still looks like that console. What it gives up is per-light
## specular and shadow, neither of which the mobile backend was giving it.
class_name PropLighting
extends Node

const PROP_SHADER := "res://Shaders/pbr_prop_unshaded.gdshader"

## Authored ShaderMaterials that DO get replaced on a headset, and with what.
## These are the two Godot-lit fragment shaders left in the arcade once the
## shell and the StandardMaterial props are baked - the table's and the storage
## box's `pbr_surface` (`shell` off, so ShellLighting leaves it) and the
## television's plastic - and on a Quest 3 a lit, textured, normal-mapped
## surface is the most expensive thing a fragment can be. The value names the
## uniform the colour comes from.
##
## `pbr_surface` keeps its maps (`_surface_shader()`, the prop shader's
## SURFACE_UV variant, which tiles by position as the desktop does): what the
## 2026-09-09 flat colour saved (App 20.51 -> 19.45 ms facing the table) was
## Godot's light loop, and a baked prop with an albedo and a normal map is what
## every other piece of furniture on a headset already draws. The plastic has
## no map and stays a flat colour.
const FLAT_SHADERS := {
	"res://Shaders/pbr_surface.gdshader": "tint",
	"res://Shaders/tv_plastic.gdshader": "plastic_color",
}
const SURFACE_SHADER := "res://Shaders/pbr_surface.gdshader"

## Lit shaders of our own that stay on their object. With the room's lights out of the renderer only the ambient
## reached them, and a magazine stayed dark with the lamp on (0.20.0-beta.1).
const BAKE_SHADERS: Array[String] = [
	"res://Shaders/paper.gdshader",
	"res://Shaders/page.gdshader",
	"res://Shaders/page_edge.gdshader",
	"res://Shaders/spine.gdshader",
	"res://Shaders/cable.gdshader",
	"res://Shaders/connector.gdshader",
	"res://Shaders/disc.gdshader",
	"res://Shaders/blind_slat.gdshader",
	"res://Shaders/gb_printer_paper.gdshader",
	"res://Shaders/case_clear_plastic.gdshader",
	"res://Shaders/cassette_clear_plastic.gdshader",
	"res://Shaders/cartridge_clear_plastic_surface.gdshader",
	"res://Shaders/cartridge_flake_plastic.gdshader",
	"res://Shaders/cartridge_frosted_interior.gdshader",
	"res://Shaders/gameboy_lcd_lit.gdshader",
	"res://Shaders/game_and_watch_lcd_lit.gdshader",
	"res://Shaders/screen_area_lit.gdshader",
	"res://Shaders/screen_pixel_aa_lit.gdshader",
	"res://Shaders/segment_lcd_lit.gdshader",
]

## On a node: nothing under it is a prop. The spawn menu's tile stage and its
## picture stage are, by the tree, inside the room (the player rig is a room's
## child), and every thing standing on a tile had its materials swapped for the
## prop shader as it arrived: on a Quest a late frame for each, the tiles lit by
## the room's volume instead of their own light, and the copies the menu saves of
## them carrying the prop shader (MenuThumbBaker.make_twin).
const META_SKIP := &"_prop_lighting_skip"

## On a MeshInstance3D: the surfaces whose OVERRIDE its owner offers for the bake (`offer`). An override is
## otherwise the object's own and left alone (its scripts may keep it and change it); one that is painted once and
## only ever repainted by the code that offers it can be translated like a mesh material. The cartridges' plain
## shell colours (CartridgeColor) were half the lit surfaces left in a measured bedroom (2026-12-09).
const META_ADOPT := &"_prop_lighting_adopt"

## On a material whose metallic and roughness maps hold each part's own values exactly, one texel a part (ArcadeJoin).
const META_FINISH := &"finish_map"
## On a material made here in the place of an owner's.
const META_MADE := &"_prop_lighting_made"

## The PropLighting converting the room now, for `offer`. Null off a headset (no ShellLighting).
static var _active: PropLighting = null


## Whether a room is being converted now, so what a script keeps on its object is not drawn as authored (_unlight).
static func converting() -> bool:
	return _active != null and is_instance_valid(_active)


## Offer surface `surface` of `mi` for the bake: its override, a BaseMaterial3D, is translated as a mesh material
## would be, now if the room is being converted and the mesh is in it, else when the mesh is converted. Call it
## again after every repaint: the translation is redone from the override as it is then.
static func offer(mi: MeshInstance3D, surface: int) -> void:
	if mi == null:
		return
	var list: Array = mi.get_meta(META_ADOPT, [])
	if not list.has(surface):
		list.append(surface)
		mi.set_meta(META_ADOPT, list)
	var active := _active
	if active != null and is_instance_valid(active) and is_instance_valid(active._room) \
			and active._room.is_ancestor_of(mi) and not skipped(mi) and mi.layers & active.layers != 0:
		# That surface ONLY. Converting the whole mesh here put its other, not yet painted shell surfaces on the
		# bake in the middle of CartridgeColor's paint loop, which then read the prop shader as their source and
		# failed (`resource_name` on Nil, a cartridge left half painted: 2026-12-09, on the headset).
		active._adopt(mi, surface)


## The material surface `i` of `mi` was given by its owner, whatever is drawn in its place here.
static func authored(mi: MeshInstance3D, i: int) -> Material:
	if mi.material_override != null:
		return mi.material_override
	var worn := mi.get_active_material(i)
	# An owner puts its own over the translation (a cabinet's glass goes from its dark material to its picture).
	if not converting() or worn == null or not worn.has_meta(META_MADE):
		return worn
	var record: Dictionary = _active._converted_meshes.get(mi.get_instance_id(), {})
	if record.is_empty() or not (record["surfaces"] as Array).has(i):
		return worn
	return (record["originals"] as Dictionary).get(i, mi.mesh.surface_get_material(i))


## Tell the bake that `mi` was given ANOTHER MESH while it stands in the room. Its overrides were translated from the
## materials of the mesh it had as it came in, and an override outlives the mesh under it: the new mesh was drawn in the
## old one's picture. An arcade coin slot's fingertip coin comes in as the RETRO XR token and is handed a quarter when a
## quarter unit is seated behind it, and on a headset the quarter wore the token's face (the owner, 2026-12-11; a desk
## has no bake, so nothing showed there). Call it after every `mi.mesh = ...` on a mesh that may already be in a room.
static func mesh_changed(mi: MeshInstance3D) -> void:
	var active := _active
	if mi == null or active == null or not is_instance_valid(active):
		return
	active._remesh(mi)


## Tell the bake that `g`, which may already be in a room, was given another material its owner keeps.
static func material_changed(g: GeometryInstance3D) -> void:
	var active := _active
	if g == null or active == null or not is_instance_valid(active) or not is_instance_valid(active._room) \
			or not g.is_inside_tree() or not active._room.is_ancestor_of(g) or skipped(g):
		return
	active._light_kept(g)


func _remesh(mi: MeshInstance3D) -> void:
	var id := mi.get_instance_id()
	_release_unlit(id)
	if _pending.has(id) or not _converted_meshes.has(id):
		# not converted yet (it will be, from the mesh it has by then), or never ours to convert
		if not _pending.has(id) and is_instance_valid(_room) and mi.is_inside_tree() and _room.is_ancestor_of(mi):
			_prepare_geometry(mi)
		return
	# What the bake put on comes off whatever the new mesh's surface count (_restore reads the mesh for that), then the
	# new mesh is translated as an arriving one is.
	var record: Dictionary = _converted_meshes[id]
	var originals: Dictionary = record.get("originals", {})
	for surface in mi.get_surface_override_material_count():
		var mat := mi.get_surface_override_material(surface) as ShaderMaterial
		if mat != null and mat.shader != null and _is_ours(mat.shader):
			mi.set_surface_override_material(surface, originals.get(surface, null))
	_converted_meshes.erase(id)
	if is_instance_valid(_room) and mi.is_inside_tree() and _room.is_ancestor_of(mi):
		_prepare_geometry(mi)
	print("[PropLighting] %s was given another mesh: translated again from its materials" % mi.get_path())


## Whether `node` is under a node marked META_SKIP (itself included).
static func skipped(node: Node) -> bool:
	var at := node
	while at != null:
		if at.has_meta(META_SKIP):
			return true
		at = at.get_parent()
	return false


## Room to convert. Empty means this node's parent.
@export var room_path: NodePath

## Render layers the baked volume covers — the interior.
@export_flags_3d_render var layers: int = 1

## ShellLighting in the same room, which owns the volume this borrows.
@export var shell_lighting_path: NodePath

## Only authored overrides whose owners never repaint them. The same material
## can cover many meshes, so translate it once and retain the original on each.
@export var static_bake_materials: Array[StandardMaterial3D] = []

## Probe switch: `vrsprobe.cfg` "no_flat" leaves the FLAT_SHADERS materials
## on their authored shaders, so one build can measure both arms.
static var flatten_enabled: bool = true

var _converted: int = 0
## Source materials translated as metal (scalar metallic > 0), for the start line.
var _metals: int = 0
var _room: Node3D
var _shader: Shader
var _volume: Dictionary = {}
# Weak values let despawning release materials and their textures immediately.
var _materials: Dictionary = {}
var _converted_meshes: Dictionary = {}
var _pending: Dictionary = {}
var _flush_queued := false
var _room_lights := {}
var _unlit := {}
var _unlit_users := {}
## Kept materials no geometry in the room wears any more, by key, until _settle_leaving has seen which of them
## outlived their object.
var _leaving := {}


func _init() -> void:
	process_priority = 1000


func _ready() -> void:
	set_process(is_instance_valid(_room))
	if not ShellLighting.active():
		return
	var room := get_node_or_null(room_path) as Node3D
	if room == null:
		room = get_parent() as Node3D
	if room == null:
		return
	var shell := get_node_or_null(shell_lighting_path) as ShellLighting
	if shell == null:
		var found := room.find_children("*", "ShellLighting", true, false)
		if found.is_empty():
			return
		shell = found[0] as ShellLighting
	# Deferred: ShellLighting loads the volume in its own _ready, and node order
	# inside a scene is not something to depend on for this.
	await get_tree().process_frame
	var volume := shell.volume_for_props()
	if volume.is_empty():
		return
	var shader: Shader = load(PROP_SHADER)
	if shader == null:
		return
	_vertex_enabled = shell.gi_bake.begins_with("bedroom") and OS.get_cmdline_user_args().has("--vertex-props")
	_start(room, shader, volume)
	shell.bake_volume_changed.connect(_on_volume_changed)
	print("[PropLighting] %d prop material(s) on the bake in %s, %d metal" % [_converted, room.name, _metals])


func _start(room: Node3D, shader: Shader, volume: Dictionary) -> void:
	_active = self
	_room = room
	_shader = shader
	_volume = volume
	get_tree().node_added.connect(_on_node_added)
	get_tree().node_removed.connect(_on_node_removed)
	for light in room.find_children("*", "Light3D", true, false):
		_retire_light(light as Light3D)
	for node in room.find_children("*", "GeometryInstance3D", true, false):
		_prepare_geometry(node as GeometryInstance3D)
	set_process(true)
	var states := [0, 0, 0]
	for entry: Dictionary in _unlit.values():
		states[entry.state] += 1
	print("[PropLighting] %d room light instances detached; kept materials: %d on the bake, %d unshaded, %d emissive" %
		[_room_lights.size(), states[LIVE], states[UNSHADED], states[NATIVE]])


## The bake reads Light3D visibility, energy and masks. Keep those intact for
## switches and RuntimePropVolume, but remove the renderer instance from this
## world. Even a mod that swaps shaders after spawning cannot pick up a light.
func _retire_light(light: Light3D) -> void:
	if light.get_world_3d() != _room.get_world_3d() or skipped(light):
		return
	RenderingServer.instance_set_scenario(light.get_instance(), RID())
	_room_lights[light.get_instance_id()] = weakref(light)


func _prepare_geometry(g: GeometryInstance3D) -> void:
	if skipped(g) or g.get_world_3d() != _room.get_world_3d():
		return
	if (g.layers & (layers | ScreenCastLight.SCREEN_LAYER)) == 0:
		return
	if g is MeshInstance3D:
		_convert(g)
	_light_kept(g)


func _light_kept(g: GeometryInstance3D) -> void:
	_bake_worn(g)
	# A script may keep its material, compare it or repaint it, so the object
	# stays on the surface and only its light changes (_unlight).
	if g.material_override != null:
		_unlight(g, g.material_override)
	elif g is MeshInstance3D and g.mesh != null:
		for i in g.mesh.get_surface_count():
			_unlight(g, g.get_active_material(i))
	elif g is MultiMeshInstance3D and g.multimesh != null and g.multimesh.mesh != null:
		for i in g.multimesh.mesh.get_surface_count():
			_unlight(g, g.multimesh.mesh.surface_get_material(i))


## Kept ShaderMaterials drawn by their shader's baked variant: instance id -> weakref.
var _custom: Dictionary = {}
## BAKE_SHADERS path -> its baked variant, or null where it could not be built.
static var _bake_variants: Dictionary = {}


func _bake_worn(g: GeometryInstance3D) -> void:
	if g.material_override != null:
		_bake_custom(g.material_override as ShaderMaterial)
	elif g is MeshInstance3D and g.mesh != null:
		for i in g.mesh.get_surface_count():
			_bake_custom(g.get_active_material(i) as ShaderMaterial)
	elif g is MultiMeshInstance3D and g.multimesh != null and g.multimesh.mesh != null:
		for i in g.multimesh.mesh.get_surface_count():
			_bake_custom(g.multimesh.mesh.surface_get_material(i) as ShaderMaterial)


## Only the renderer's shader changes: the scripts go on holding, comparing and setting their own material.
func _bake_custom(mat: ShaderMaterial) -> void:
	if mat == null or mat.shader == null or _custom.has(mat.get_instance_id()):
		return
	var variant := _bake_variant(mat.shader)
	if variant == null:
		return
	_custom[mat.get_instance_id()] = weakref(mat)
	RenderingServer.material_set_shader(mat.get_rid(), variant.get_rid())
	_set_live_volume(mat.get_rid(), _volume)


## `shader` unshaded, with its own ALBEDO lit from the volume as the last thing fragment() does.
static func _bake_variant(shader: Shader) -> Shader:
	var path := shader.resource_path
	if not BAKE_SHADERS.has(path):
		return null
	if not _bake_variants.has(path):
		var code := baked_code(shader.code)
		if code.is_empty():
			push_warning("[PropLighting] no baked variant of %s: it stays dark on a headset" % path)
			_bake_variants[path] = null
		else:
			var variant := Shader.new()
			variant.code = code
			_bake_variants[path] = variant
	return _bake_variants[path]


static func baked_code(code: String) -> String:
	const TYPE := "shader_type spatial;"
	var at := code.find("void fragment()")
	if at < 0 or not code.contains(TYPE):
		return ""
	var end := _closing_brace(code, code.find("{", at))
	if end < 0:
		return ""
	var normal := "NORMAL"
	if code.contains("NORMAL_MAP ="):
		normal = "rb_bumped"
	var lit := NL + "	{" + NL
	if normal == "rb_bumped":
		lit += "		vec2 rb_xy = (NORMAL_MAP.xy * 2.0 - 1.0) * NORMAL_MAP_DEPTH;" + NL
		lit += "		vec3 rb_bumped = normalize(TANGENT * rb_xy.x + BINORMAL * rb_xy.y + NORMAL * sqrt(max(1.0 - dot(rb_xy, rb_xy), 0.01)));" + NL
	lit += "		ALBEDO = rb_lit(ALBEDO, (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, normalize(mat3(INV_VIEW_MATRIX) * %s)," % normal + NL
	lit += "			normalize(mat3(INV_VIEW_MATRIX) * VIEW), %s, ROUGHNESS, %s, %s)%s;" % [
		"METALLIC" if code.contains("METALLIC =") else "0.0",
		"SPECULAR" if code.contains("SPECULAR =") else "0.5",
		"BACKLIGHT" if code.contains("BACKLIGHT =") else "vec3(0.0)",
		" + EMISSION" if code.contains("EMISSION") else ""] + NL + "	}" + NL
	var out := code.substr(0, at) + "#include \"res://Shaders/room_bake.gdshaderinc\"" + NL + NL \
		+ code.substr(at, end - at) + lit + code.substr(end)
	var mode := RegEx.create_from_string("(?m)^render_mode\\s+")
	if mode.search(out) != null:
		return mode.sub(out, "render_mode unshaded, ")
	return out.replace(TYPE, TYPE + NL + "render_mode unshaded;")


## Where the brace opened at `from` closes, comments passed over. -1 if it does not.
static func _closing_brace(code: String, from: int) -> int:
	var depth := 0
	var i := from
	while i >= 0 and i < code.length():
		var c := code[i]
		if c == "/" and code.substr(i, 2) == "//":
			i = code.find(NL, i)
			continue
		if c == "{":
			depth += 1
		elif c == "}":
			depth -= 1
			if depth == 0:
				return i
		i += 1
	return -1


## A turned page's material goes with its leaf: forget it.
func _prune_custom() -> void:
	for key: int in _custom.keys():
		if _custom[key].get_ref() == null:
			_custom.erase(key)


## How a material its owner keeps is drawn now that no light reaches it.
enum { NATIVE, UNSHADED, LIVE }

## Seconds between looks at every feature of the kept materials. Emission alone is looked at each frame (_process).
const RECHECK_SECONDS := 0.25
var _recheck_in := RECHECK_SECONDS


## Take a material that stays on its surface off Godot's lights. LIVE where the prop shader can draw it: an opaque
## override left merely unshaded showed its raw colour, and a light gray plug glowed white in a dim room
## (2026-12-21). A lit lamp keeps its own shader for its glow; what the prop shader cannot draw is unshaded.
func _unlight(g: GeometryInstance3D, material: Material) -> void:
	var base := material as BaseMaterial3D
	if base == null:
		return
	var key := base.get_instance_id()
	if not _unlit.has(key):
		if base.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
			return
		_unlit[key] = {"source": weakref(base), "mode": base.shading_mode, "users": 0, "state": NATIVE, "look": -1, "glow": false}
		_draw_native(base, _unlit[key])
	var id := g.get_instance_id()
	if not _unlit_users.has(id):
		_unlit_users[id] = []
	if not _unlit_users[id].has(key):
		_unlit_users[id].append(key)
		_unlit[key].users += 1


## A mesh no longer wears its kept materials. One nothing else wears is given back to Godot's lights, but not here:
## the mesh is usually on its way out of memory, its materials with it, and giving one back BUILDS a shader (an
## unshaded one nobody ever sees, to make the engine bind its own again). A console taken away did that for every
## material it kept; where the shaders were not in the cache yet the render thread waited for each to be compiled, and
## the main thread for it: 4.7 s of frozen picture on a Quest 3 (2026-12-22). The next frame knows which are left.
func _release_unlit(id: int) -> void:
	for key in _unlit_users.get(id, []):
		_unlit[key].users -= 1
		if _unlit[key].users <= 0:
			_leaving[key] = true
	_unlit_users.erase(id)


## Give back the materials that are still there without their object; forget the ones that went with it.
func _settle_leaving() -> void:
	if _leaving.is_empty():
		return
	var gone := 0
	var given := 0
	for key: int in _leaving:
		var entry: Dictionary = _unlit.get(key, {})
		# Worn again since: something took it before it was given back.
		if entry.is_empty() or entry.users > 0:
			continue
		var base := entry.source.get_ref() as BaseMaterial3D
		if base == null:
			gone += 1
		else:
			_give_back(base, entry)
			given += 1
		_unlit.erase(key)
	_leaving.clear()
	if given > 0:
		print("[PropLighting] %d kept materials outlived their object and are back on Godot's lights; %d went with theirs"
			% [given, gone])


func _give_back(base: BaseMaterial3D, entry: Dictionary) -> void:
	if entry.state == LIVE:
		# The engine only puts its own shader back when a feature changes, so change one and flush it.
		base.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		base.get_rid()
	if base.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		base.shading_mode = entry.mode
		base.get_rid()


## The features scripts switch on a material they keep, as one number. Changing any makes the engine bind its own
## shader again, which undoes LIVE.
static func _look(base: BaseMaterial3D) -> int:
	return int(base.emission_enabled) | int(base.normal_enabled) << 1 | base.transparency << 2 | base.cull_mode << 5 \
		| int(base.vertex_color_use_as_albedo) << 7 | int(base.vertex_color_is_srgb) << 8 \
		| base.texture_filter << 9 | int(base.texture_repeat) << 12 | base.depth_draw_mode << 13 | base.blend_mode << 15


## Probe switch (sweep step `"kept_unshaded": true`): false draws kept materials in their flat color, to price the bake.
var kept_bake := true


func use_kept_bake(enabled: bool) -> void:
	kept_bake = enabled
	var moved := 0
	for entry: Dictionary in _unlit.values():
		var base := entry.source.get_ref() as BaseMaterial3D
		var was: int = entry.state
		if base != null and was != NATIVE:
			_draw_native(base, entry)
			moved += int(entry.state != was)
	print("[PropLighting] kept materials on the bake %s, %d moved" % [enabled, moved])


func _draw_native(base: BaseMaterial3D, entry: Dictionary) -> void:
	entry.look = _look(base)
	entry.glow = base.emission_enabled
	if base.emission_enabled:
		entry.state = NATIVE
	elif kept_bake and _drawable(base):
		entry.state = LIVE
	else:
		entry.state = UNSHADED
	base.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if entry.state == UNSHADED else entry.mode
	# get_rid() flushes the engine's own queued shader change, which would otherwise land on top of ours.
	var rid := base.get_rid()
	if entry.state != LIVE:
		return
	RenderingServer.material_set_shader(rid, _live_shader(base).get_rid())
	var orm := base is ORMMaterial3D and (base as ORMMaterial3D).orm_texture != null
	var metal_mapped := orm or base.metallic_texture != null
	var rough_mapped := orm or base.roughness_texture != null
	RenderingServer.material_set_param(rid, "metallic_share", 0.0 if metal_mapped and not _finish_mapped(base) else 1.0)
	RenderingServer.material_set_param(rid, "roughness_share",
		1.0 if _finish_mapped(base) else MAPPED_ROUGHNESS if rough_mapped and (metal_mapped or base.metallic <= 0.0) else 1.0)
	_set_live_volume(rid, _volume)


## A feature switch is not announced by the engine (no signal), and a lamp switched off again would stay on Godot's
## lighting with no lights: black. Colours, textures and energies need none of this, they arrive by themselves.
## Emission is looked at every frame, after the scripts have run: a lamp that blinked on and off between two slower
## looks left its lens black.
func _process(delta: float) -> void:
	_settle_leaving()
	if _active == self:
		var camera := get_viewport().get_camera_3d()
		ScreenCastLight.publish(_room, camera.global_position if camera != null else Vector3.ZERO)
	_recheck_in -= delta
	var full := _recheck_in <= 0.0
	if full:
		_recheck_in = RECHECK_SECONDS
		_prune_custom()
	_recheck_native(full)


## A lamp that lights shows within this many frames; a room of cabinets has some hundreds of kept materials to ask.
const GLOW_ROUNDS := 4
var _glow_round := 0


func _recheck_native(full := true) -> void:
	var keys := _unlit.keys()
	_glow_round = (_glow_round + 1) % GLOW_ROUNDS
	for at in range(0 if full else _glow_round, keys.size(), 1 if full else GLOW_ROUNDS):
		var entry: Dictionary = _unlit[keys[at]]
		var base := entry.source.get_ref() as BaseMaterial3D
		if base != null and (base.emission_enabled != entry.glow or (full and _look(base) != entry.look)):
			_draw_native(base, entry)


func _set_live_volume(rid: RID, volume: Dictionary) -> void:
	for param: String in ["irr", "dir"]:
		var tex := volume[param] as Texture3D
		RenderingServer.material_set_param(rid, "gi_" + param, tex.get_rid() if tex != null else null)
	RenderingServer.material_set_param(rid, "gi_min", volume["min"])
	RenderingServer.material_set_param(rid, "gi_size", volume["size"])
	RenderingServer.material_set_param(rid, "gi_tint", volume.get("tint", Vector3.ONE))
	RenderingServer.material_set_param(rid, "gi_unbounded", bool(volume.get("unbounded", false)))
	RenderingServer.material_set_param(rid, "gi_ahead", float(volume.get("ahead", 0.0)))


## The prop shader reading a StandardMaterial3D's own parameters (the shader's note on NATIVE_PARAMS), by variant.
var _live_shaders: Dictionary = {}


func _live_shader(base: BaseMaterial3D) -> Shader:
	var from := _shader_for(base)
	if base.normal_texture == null or not base.normal_enabled:
		from = _without_normal_map(from)
	var key := [from.get_instance_id(), base.texture_filter, base.texture_repeat, base.transparency,
		base.depth_draw_mode if base.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED else 0, _finish_mapped(base)]
	if not _live_shaders.has(key):
		var head := "shader_type spatial;"
		var shader := Shader.new()
		shader.code = head + NL + "#define NATIVE_PARAMS" + (NL + "#define FINISH_MAP" if _finish_mapped(base) else "") + _see_through(_sampled(from.code, base), base).substr(head.length())
		_live_shaders[key] = shader
		print("[PropLighting] prop shader for kept materials built (%d so far)" % _live_shaders.size())
	return _live_shaders[key]


## Maps that hold each part's own metal and roughness, one texel a part (ArcadeJoin): read, where a model's are not.
static func _finish_mapped(base: BaseMaterial3D) -> bool:
	return base.has_meta(META_FINISH)


## How the prop shader's maps are sampled, and what a kept material's own filter and repeat are in the same words.
const MAPS_SAMPLED := "filter_linear_mipmap;"
const FILTER_HINTS := {
	BaseMaterial3D.TEXTURE_FILTER_NEAREST: "filter_nearest",
	BaseMaterial3D.TEXTURE_FILTER_LINEAR: "filter_linear",
	BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS: "filter_nearest_mipmap",
	BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS: "filter_linear_mipmap",
	BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC: "filter_nearest_mipmap_anisotropic",
	BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC: "filter_linear_mipmap_anisotropic",
}


## The prop shader's `code` reading its maps as `base` does: point-sampled for a palette or pixel art, not repeating for
## a sticker. Such a material used to be left unshaded, and glowed in a dark room: a merged model's plain colors are
## one point-sampled palette, so a cable's purple clips and a console's feet stayed lit with the lamps out (2026-12-25).
func _sampled(code: String, base: BaseMaterial3D) -> String:
	if base.texture_filter == BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS and base.texture_repeat:
		return code
	if not code.contains(MAPS_SAMPLED):
		push_warning("[PropLighting] the prop shader changed: a kept material's texture is sampled as any other's")
		return code
	return code.replace(MAPS_SAMPLED,
		"%s, %s;" % [FILTER_HINTS[base.texture_filter], "repeat_enable" if base.texture_repeat else "repeat_disable"])


## The prop shader's `code` for a see-through `base`: its alpha, and the depth it writes, as its own shader has them.
## Left unshaded, a cabinet's glass doors were two white panels in a dark room (2026-12-25).
func _see_through(code: String, base: BaseMaterial3D) -> String:
	if base.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
		return code
	var head := "shader_type spatial;"
	var depth := "depth_draw_opaque"
	if base.depth_draw_mode == BaseMaterial3D.DEPTH_DRAW_ALWAYS:
		depth = "depth_draw_always"
	elif base.depth_draw_mode == BaseMaterial3D.DEPTH_DRAW_DISABLED:
		depth = "depth_draw_never"
	if base.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS:
		depth += ", depth_prepass_alpha"
	var defines := NL + "#define SEE_THROUGH"
	if base.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
		defines += NL + "#define ALPHA_CUT"
	return head + defines + code.substr(head.length()).replace("blend_mix, depth_draw_opaque", "blend_mix, " + depth)


## Whether `material` is a kept one drawn from the bake: its own shading mode still reads as lit.
static func is_live(material: Material) -> bool:
	if material == null or _active == null or not is_instance_valid(_active):
		return false
	var entry: Dictionary = _active._unlit.get(material.get_instance_id(), {})
	return not entry.is_empty() and entry.state == LIVE


## The probe temporarily restores only the exact overrides this node replaced.
func use_realtime_trim(enabled: bool) -> void:
	if static_bake_materials.is_empty():
		return
	var moved := 0
	for record: Dictionary in _converted_meshes.values():
		var mi := record["mesh"].get_ref() as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for i: int in record["originals"]:
			var src := record["originals"][i] as StandardMaterial3D
			if src == null or not static_bake_materials.has(src) or i >= mi.mesh.get_surface_count():
				continue
			var current := mi.get_surface_override_material(i)
			if enabled and current is ShaderMaterial and _is_ours(current.shader):
				mi.set_surface_override_material(i, src)
			elif not enabled and current == src:
				mi.set_surface_override_material(i, _shared_material(src))
			else:
				continue
			moved += 1
	print("[PropLighting] real-time trim %s on %d surfaces" % [enabled, moved])


func _on_node_added(node: Node) -> void:
	if not (node is GeometryInstance3D or node is Light3D) or not is_instance_valid(_room) or not _room.is_ancestor_of(node):
		return
	if node is Light3D:
		_retire_light(node)
	elif not skipped(node):
		_pending[node.get_instance_id()] = weakref(node)
		if not _flush_queued:
			_flush_queued = true
			_flush_pending.call_deferred()


# node_added precedes _ready. Wait until model setup has installed its screen,
# LED and button overrides; async models are covered when their children arrive.
func _flush_pending() -> void:
	_flush_queued = false
	var pending := _pending
	_pending = {}
	for ref: WeakRef in pending.values():
		var g := ref.get_ref() as GeometryInstance3D
		if is_instance_valid(g) and g.is_inside_tree() and _room.is_ancestor_of(g):
			_prepare_geometry(g)


func _on_node_removed(node: Node) -> void:
	var id := node.get_instance_id()
	_room_lights.erase(id)
	_release_unlit(id)
	_pending.erase(id)
	if not _converted_meshes.has(id):
		return
	_restore(id)
	# Removal is an event, not a per-frame scene traversal.
	for key in _materials.keys():
		if _materials[key].get_ref() == null:
			_materials.erase(key)


func _restore(id: int) -> void:
	if not _converted_meshes.has(id):
		return
	var record: Dictionary = _converted_meshes[id]
	var mi := (record["mesh"] as WeakRef).get_ref() as MeshInstance3D
	if is_instance_valid(mi) and mi.mesh != null:
		for surface: int in record["surfaces"]:
			if surface >= mi.mesh.get_surface_count():
				continue
			var mat := mi.get_surface_override_material(surface) as ShaderMaterial
			if mat != null and mat.shader != null and _is_ours(mat.shader):
				var originals: Dictionary = record.get("originals", {})
				mi.set_surface_override_material(surface, originals.get(surface, null))
	_converted_meshes.erase(id)


## Whether `shader` is one PropLighting put on: the prop shader or any variant built from it. A variant left off
## this list strands its props on the bake when they leave the room (prop_lighting_tests caught the NO_NORMAL_MAP one).
func _is_ours(shader: Shader) -> bool:
	return shader == _shader or shader == _surface or shader == _double or _no_normal.values().has(shader) \
		or _colored.values().has(shader) or shader == _vertex_shader


func _exit_tree() -> void:
	if _active == self:
		_active = null
		ScreenCastLight.publish(null)
	if get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)
	if get_tree().node_removed.is_connected(_on_node_removed):
		get_tree().node_removed.disconnect(_on_node_removed)
	for id: int in _converted_meshes.keys():
		_restore(id)
	for ref: WeakRef in _room_lights.values():
		var light := ref.get_ref() as Light3D
		if is_instance_valid(light) and light.is_inside_tree():
			RenderingServer.instance_set_scenario(light.get_instance(), light.get_world_3d().scenario)
	_room_lights.clear()
	for id in _unlit_users.keys():
		_release_unlit(id)
	for ref: WeakRef in _custom.values():
		var mat := ref.get_ref() as ShaderMaterial
		if mat != null and mat.shader != null:
			RenderingServer.material_set_shader(mat.get_rid(), mat.shader.get_rid())
	_custom.clear()
	# The room is over: no next frame of this node's to wait for.
	_settle_leaving()
	_pending.clear()
	_materials.clear()


## Follow the wall switch and the daylight, so the machines darken with the walls.
func _on_volume_changed(volume: Dictionary) -> void:
	if volume.is_empty():
		return
	_volume = volume
	for id in _materials.keys():
		var mat := _materials[id].get_ref() as ShaderMaterial
		if mat == null:
			_materials.erase(id)
		else:
			_set_volume(mat, volume)
	for entry: Dictionary in _unlit.values():
		var base := entry.source.get_ref() as BaseMaterial3D
		if base != null and entry.state == LIVE:
			_set_live_volume(base.get_rid(), volume)
	for ref: WeakRef in _custom.values():
		var mat := ref.get_ref() as ShaderMaterial
		if mat != null:
			_set_live_volume(mat.get_rid(), volume)


func _convert(mi: MeshInstance3D) -> void:
	if mi.layers & layers == 0 or skipped(mi):
		return
	if _in_controller_art(mi):
		return
	if mi.mesh == null or mi.material_override != null:
		return
	var surfaces: Array[int] = []
	for i in mi.mesh.get_surface_count():
		# Overrides belong to the object: its scripts may retain the material or
		# cast it back to StandardMaterial3D to update LEDs, screens and buttons.
		# Never replace an authored ShaderMaterial by falling back to its mesh -
		# except the two in FLAT_SHADERS, which are replaced AS overrides and
		# put back on restore.
		var override := mi.get_surface_override_material(i)
		if _adopt(mi, i):
			continue
		if override != null:
			var flat: ShaderMaterial
			if override is StandardMaterial3D and static_bake_materials.has(override) and _supported(override, true):
				flat = _shared_material(override)
			else:
				flat = _flatten(override as ShaderMaterial)
			if flat == null:
				continue
			mi.set_surface_override_material(i, flat)
			surfaces.append(i)
			_converted += 1
			var mid := mi.get_instance_id()
			if not _converted_meshes.has(mid):
				_converted_meshes[mid] = {"mesh": weakref(mi), "surfaces": [] as Array[int], "originals": {}}
			(_converted_meshes[mid]["originals"] as Dictionary)[i] = override
			continue
		var src := mi.mesh.surface_get_material(i) as BaseMaterial3D
		if not _supported(src):
			continue
		mi.set_surface_override_material(i, _shared_material(src))
		surfaces.append(i)
		_converted += 1
	if not surfaces.is_empty():
		var mesh_id := mi.get_instance_id()
		if _converted_meshes.has(mesh_id):
			_converted_meshes[mesh_id]["surfaces"].append_array(surfaces)
		else:
			_converted_meshes[mesh_id] = {"mesh": weakref(mi), "surfaces": surfaces, "originals": {}}


func _shared_material(src: BaseMaterial3D) -> ShaderMaterial:
	var id := src.get_instance_id()
	var mat: ShaderMaterial = _materials[id].get_ref() if _materials.has(id) else null
	if mat == null:
		mat = _translate(src, _shader_for(src), _volume)
		_materials[id] = weakref(mat)
	return mat


## Surface `i` of `mi`, when its override is one its owner offered (META_ADOPT): translated afresh each time,
## since a repaint changes the same material in place, and the override kept to put back. False when it is not
## an offered, supported BaseMaterial3D (an override already translated included).
func _adopt(mi: MeshInstance3D, i: int) -> bool:
	if mi.mesh == null or i >= mi.mesh.get_surface_count():
		return false
	var painted := mi.get_surface_override_material(i) as BaseMaterial3D
	if painted == null or not (mi.get_meta(META_ADOPT, []) as Array).has(i) or not _supported(painted):
		return false
	var adopted := _translate(painted, _shader_for(painted), _volume)
	_materials[painted.get_instance_id()] = weakref(adopted)
	mi.set_surface_override_material(i, adopted)
	_converted += 1
	var id := mi.get_instance_id()
	if not _converted_meshes.has(id):
		_converted_meshes[id] = {"mesh": weakref(mi), "surfaces": [] as Array[int], "originals": {}}
	var record: Dictionary = _converted_meshes[id]
	(record["originals"] as Dictionary)[i] = painted
	if not (record["surfaces"] as Array).has(i):
		(record["surfaces"] as Array).append(i)
	return true


## Whether the prop shader can take the material's place altogether: what it can draw, less what only a kept
## material's own variant does (_live_shader). In particular, changing a pixel-art texture's filter would
## sacrifice sharpness, and a script may fade a see-through one.
func _supported(src: BaseMaterial3D, constant_emission := false) -> bool:
	return _drawable(src, constant_emission) and not _finish_mapped(src) and src.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED \
		and src.texture_filter == BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS and src.texture_repeat


## Whether some variant of the prop shader draws this material as its own shader would but for the light. What none
## does (a hashed or additive see-through, triplanar maps, a second pass) is left unshaded.
func _drawable(src: BaseMaterial3D, constant_emission := false) -> bool:
	if src == null:
		return false
	var opaque := src.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED
	return (opaque or (src.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA_HASH
			and src.blend_mode == BaseMaterial3D.BLEND_MODE_MIX)) \
		and (src.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL or _unlit.has(src.get_instance_id())) \
		and src.cull_mode != BaseMaterial3D.CULL_FRONT and not src.no_depth_test \
		and (not opaque or src.depth_draw_mode == BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY) \
		and not src.uv1_triplanar and not src.uv2_triplanar \
		and (constant_emission or not src.emission_enabled) \
		and not src.grow and not src.proximity_fade_enabled \
		and src.distance_fade_mode == BaseMaterial3D.DISTANCE_FADE_DISABLED \
		and src.billboard_mode == BaseMaterial3D.BILLBOARD_DISABLED and src.next_pass == null


## One allowlisted ShaderMaterial on the prop shader: `pbr_surface` with its
## maps on the SURFACE_UV variant, the plastic as a flat colour. Null for
## anything else, which is how _convert knows to leave an override alone.
## Cached by the source's instance id like the StandardMaterial path, so every
## table leg wearing the apron material shares one stand-in.
func _flatten(src: ShaderMaterial) -> ShaderMaterial:
	if not flatten_enabled or src == null or src.shader == null 			or not FLAT_SHADERS.has(src.shader.resource_path):
		return null
	var id := src.get_instance_id()
	var cached: ShaderMaterial = _materials[id].get_ref() if _materials.has(id) else null
	if cached != null:
		return cached
	var colour_param: String = FLAT_SHADERS[src.shader.resource_path]
	var colour: Color = src.get_shader_parameter(colour_param)
	var out := ShaderMaterial.new()
	out.set_meta(META_MADE, true)
	out.render_priority = src.render_priority
	out.set_shader_parameter("uv1_scale", Vector3.ONE)
	out.set_shader_parameter("uv1_offset", Vector3.ZERO)
	out.set_shader_parameter("albedo_color", colour)
	out.set_shader_parameter("has_albedo_tex", false)
	out.set_shader_parameter("has_normal_tex", false)
	out.shader = _shader
	if src.shader.resource_path == SURFACE_SHADER:
		_carry_surface(src, out)
	if not bool(out.get_shader_parameter("has_normal_tex")):
		out.shader = _without_normal_map(out.shader)
	out.set_shader_parameter("has_emission_tex", false)
	out.set_shader_parameter("emission_color", Vector3.ZERO)
	out.set_shader_parameter("emission_energy", 0.0)
	_set_volume(out, _volume)
	_materials[id] = weakref(out)
	return out


## `pbr_surface`'s maps and its position-picked UV onto `out`, on the
## SURFACE_UV variant. Roughness is not carried: the prop shader reads it only
## for a metal, and this wood and cardboard are not one.
func _carry_surface(src: ShaderMaterial, out: ShaderMaterial) -> void:
	var shader := _surface_shader()
	if shader == null:
		return
	out.shader = shader
	var albedo := src.get_shader_parameter("albedo_tex") as Texture2D
	var normal := src.get_shader_parameter("normal_tex") as Texture2D
	out.set_shader_parameter("has_albedo_tex", albedo != null)
	if albedo != null:
		out.set_shader_parameter("albedo_tex", albedo)
	out.set_shader_parameter("has_normal_tex", normal != null)
	if normal != null:
		out.set_shader_parameter("normal_tex", normal)
	for param: String in ["tiles_per_metre", "object_space", "swap_uv", "uv_offset", "paint_over"]:
		var value: Variant = src.get_shader_parameter(param)
		if value != null:
			out.set_shader_parameter(param, value)
	var strength: Variant = src.get_shader_parameter("normal_strength")
	out.set_shader_parameter("normal_scale", strength if strength != null else 1.0)


## The prop shader with SURFACE_UV defined, built once from its own code.
var _surface: Shader


func _surface_shader() -> Shader:
	if _surface == null:
		var code := _shader.code
		var head := "shader_type spatial;"
		if not code.begins_with(head) or not code.contains("#ifdef SURFACE_UV"):
			push_warning("[PropLighting] the prop shader has no SURFACE_UV variant: pbr_surface props stay flat")
			return null
		_surface = Shader.new()
		_surface.code = head + NL + "#define SURFACE_UV" + code.substr(head.length())
		print("[PropLighting] textured pbr_surface prop shader built")
	return _surface


## One StandardMaterial3D, as the unshaded equivalent.
##
## Shared by instance id, so two props wearing the same source material end up
## wearing one replacement and can still batch — the same reason
## bedroom_exterior.gd caches its toned materials.
## The prop shader drawn from both faces, with the normal turned toward the viewer on a back face: a GLB's
## double-sided material (`cull_mode` DISABLED). Those were left on Godot's lighting -- 834 of the 1,100-odd lit
## materials still drawn in the Starlight Arcade on a Quest 3 (2026-11-13), and lit materials were most of its frame.
var _double: Shader


## The prop shader, or the variant of it `src` needs, before the one without tangents.
func _shader_for(src: BaseMaterial3D) -> Shader:
	var shader := _shader if src.cull_mode == BaseMaterial3D.CULL_BACK else _double_sided()
	return _vertex_colored(shader, src.vertex_color_is_srgb) if src.vertex_color_use_as_albedo else shader


## Variants that multiply by the mesh's vertex colors (the shader's note on VERTEX_COLOR), by [base shader's id, sRGB].
var _colored: Dictionary = {}


func _vertex_colored(shader: Shader, srgb: bool) -> Shader:
	var key := [shader.get_instance_id(), srgb]
	if not _colored.has(key):
		var head := "shader_type spatial;"
		var variant := Shader.new()
		variant.code = head + NL + "#define VERTEX_COLOR" + (NL + "#define VERTEX_COLOR_SRGB" if srgb else "") \
			+ shader.code.substr(head.length())
		_colored[key] = variant
		print("[PropLighting] prop shader with vertex colors built (%d so far)" % _colored.size())
	return _colored[key]


func _double_sided() -> Shader:
	if _double == null:
		var code := _shader.code
		if not code.contains("cull_back") or not code.contains("vec3 n = normalize(v_world_normal);"):
			push_warning("[PropLighting] the prop shader changed: double-sided materials stay single-sided")
			return _shader
		code = code.replace("cull_back", "cull_disabled")
		code = code.replace("vec3 n = normalize(v_world_normal);",
			"vec3 n = normalize(v_world_normal);" + NL + TAB + "if (!FRONT_FACING) {" + NL + TAB + TAB + "n = -n;" + NL + TAB + "}")
		_double = Shader.new()
		_double.code = code
		print("[PropLighting] double-sided prop shader built")
	return _double


const NL := "\n"
const TAB := "\t"


## `shader` (the prop shader or one of its variants) with NO_NORMAL_MAP defined, built once each: no tangents in
## its vertex stage (the shader's note on the define). For every surface with no normal map.
var _no_normal: Dictionary = {}
## Each variant's base shader, for the probe's switch below.
var _base_of: Dictionary = {}
var _vertex_enabled := false
var _vertex_shader: Shader


func _vertex_variant() -> Shader:
	if _vertex_shader == null:
		_vertex_shader = Shader.new()
		_vertex_shader.code = _without_normal_map(_shader).code.replace("#define NO_NORMAL_MAP",
			"#define NO_NORMAL_MAP\n#define VERTEX_GI")
	return _vertex_shader


func use_vertex_props(enabled: bool) -> void:
	if _shader == null:
		return
	_vertex_enabled = enabled
	var base := _without_normal_map(_shader)
	var moved := 0
	for ref: WeakRef in _materials.values():
		var mat := ref.get_ref() as ShaderMaterial
		if mat == null:
			continue
		if enabled and mat.shader == base and not float(mat.get_shader_parameter("metallic")):
			mat.shader = _vertex_variant()
		elif not enabled and _vertex_shader != null and mat.shader == _vertex_shader:
			mat.shader = base
		else:
			continue
		moved += 1
	print("[PropLighting] vertex GI %s, %d materials" % [enabled, moved])


## Probe switch (`vrsprobe.cfg` sweep step `"prop_tangents": true`): false puts every material on the variant back
## on the shader that reads tangents, true undoes it, so one session measures both in the same pose. Returns the
## materials moved.
func use_tangent_variant(enabled: bool) -> int:
	var moved := 0
	for id in _materials.keys():
		var mat := _materials[id].get_ref() as ShaderMaterial
		if mat == null or mat.shader == null:
			continue
		if not enabled and _base_of.has(mat.shader.get_instance_id()):
			mat.shader = _base_of[mat.shader.get_instance_id()]
			moved += 1
		elif enabled and not bool(mat.get_shader_parameter("has_normal_tex")) and _no_normal.has(mat.shader.get_instance_id()):
			mat.shader = _no_normal[mat.shader.get_instance_id()]
			moved += 1
	print("[PropLighting] tangent-free variant %s on %d material(s)" % ["back" if enabled else "off", moved])
	return moved


func _without_normal_map(shader: Shader) -> Shader:
	var key := shader.get_instance_id()
	if _no_normal.has(key):
		return _no_normal[key]
	var code := shader.code
	var head := "shader_type spatial;"
	if not code.begins_with(head) or not code.contains("#ifndef NO_NORMAL_MAP"):
		push_warning("[PropLighting] the prop shader has no NO_NORMAL_MAP variant: unmapped props keep their tangents")
		_no_normal[key] = shader
		return shader
	var variant := Shader.new()
	variant.code = head + NL + "#define NO_NORMAL_MAP" + code.substr(head.length())
	_no_normal[key] = variant
	_base_of[variant.get_instance_id()] = shader
	print("[PropLighting] prop shader without tangents built (%d so far)" % _no_normal.size())
	return variant


func _translate(src: BaseMaterial3D, shader: Shader, volume: Dictionary) -> ShaderMaterial:
	var out := ShaderMaterial.new()
	out.set_meta(META_MADE, true)
	var normal_mapped := src.normal_texture != null and src.normal_enabled
	out.shader = shader if normal_mapped else _without_normal_map(shader)
	out.render_priority = src.render_priority
	out.set_shader_parameter("uv1_scale", src.uv1_scale)
	out.set_shader_parameter("uv1_offset", src.uv1_offset)

	var albedo := src.albedo_texture
	out.set_shader_parameter("albedo_color", src.albedo_color)
	out.set_shader_parameter("has_albedo_tex", albedo != null)
	if albedo != null:
		out.set_shader_parameter("albedo_tex", albedo)

	# A metal's colour is what it reflects; carried across or a white metal reads
	# as white paint (the closet knob on a Quest). Only the scalar: a metallic MAP
	# (an ORM model's contacts and screws among plastic) is not sampled here, so
	# such a material stays on the old diffuse look rather than going all metal.
	var mapped := src.metallic_texture != null 		or (src is ORMMaterial3D and (src as ORMMaterial3D).orm_texture != null)
	var metal: float = 0.0 if mapped else src.metallic
	out.set_shader_parameter("metallic", metal)
	out.set_shader_parameter("roughness", _roughness_of(src, metal))
	if _vertex_enabled and not normal_mapped and shader == _shader and metal == 0.0:
		out.shader = _vertex_variant()
	if metal > 0.0:
		_metals += 1

	var normal := src.normal_texture
	out.set_shader_parameter("has_normal_tex", normal_mapped)
	if normal != null:
		out.set_shader_parameter("normal_tex", normal)
		out.set_shader_parameter("normal_scale", src.normal_scale)

	# Emission is the one thing that must survive verbatim: it is every power
	# LED, every lit dial and the glow inside a lamp shade, and an unshaded
	# shader that dropped it would turn the room's switched-on machines off.
	var emitting: bool = src.emission_enabled
	out.set_shader_parameter("emission_color",
		Vector3(src.emission.r, src.emission.g, src.emission.b) if emitting else Vector3.ZERO)
	out.set_shader_parameter("emission_energy", src.emission_energy_multiplier if emitting else 0.0)
	var emission_tex := src.emission_texture
	out.set_shader_parameter("has_emission_tex", emitting and emission_tex != null)
	if emission_tex != null:
		out.set_shader_parameter("emission_tex", emission_tex)

	_set_volume(out, volume)
	return out


## The level a roughness MAP is taken to hold, which the prop shader does not
## sample. A glTF's scalar beside a map is a multiplier, 1.0 as exported, so a
## mapped plastic read as fully rough and lost all its sheen; the Genesis shell's
## map averages 0.61, its slot and labels 0.43-0.48 (measured 2026-12-07).
const MAPPED_ROUGHNESS := 0.6


## The scalar roughness the prop shader is given for `src`. A metal keeps its
## scalar as before (its look was judged against the desktop on that).
static func _roughness_of(src: BaseMaterial3D, metal: float) -> float:
	var mapped := src.roughness_texture != null \
		or (src is ORMMaterial3D and (src as ORMMaterial3D).orm_texture != null)
	if mapped and metal <= 0.0:
		return src.roughness * MAPPED_ROUGHNESS
	return src.roughness


func _set_volume(mat: ShaderMaterial, volume: Dictionary) -> void:
	mat.set_shader_parameter("gi_irr", volume["irr"])
	mat.set_shader_parameter("gi_dir", volume["dir"])
	mat.set_shader_parameter("gi_min", volume["min"])
	mat.set_shader_parameter("gi_size", volume["size"])
	mat.set_shader_parameter("gi_tint", volume.get("tint", Vector3.ONE))
	mat.set_shader_parameter("gi_unbounded", bool(volume.get("unbounded", false)))
	mat.set_shader_parameter("gi_ahead", float(volume.get("ahead", 0.0)))


## The controller art the XR runtime hands over is not a prop, and converting it
## does lasting damage rather than costing a frame. ControllerArt duplicates
## those materials and writes `albedo_color.a` on them to fade the controller out
## of a grab. Conversion would leave a ShaderMaterial behind, which is not
## a BaseMaterial3D, so the fade can never write to it again to put it right.
##
## The room walk reaches it at all because the scene root is the room here, and
## because the runtime delivers the model asynchronously — measured on a Quest 3,
## it landed 354 ms before this walk, so the ordering is not reliably either way.
##
## Scoped to ControllerArt rather than to the whole rig on purpose: the hands and
## pointers hanging off XROrigin3D are shown and hidden outright, never faded, so
## they have no alpha to freeze and go on taking the room's light as before.
func _in_controller_art(node: Node) -> bool:
	var n: Node = node
	while n != null:
		if n is ControllerArt:
			return true
		n = n.get_parent()
	return false
