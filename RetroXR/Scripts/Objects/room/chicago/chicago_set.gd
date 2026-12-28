## The Chicago high-rise (room "chicago"): everything but the player, the wall switches and the outlets, so the
## Godot demo in RetroXR-models (rooms/chicago/godot_demo) runs the same scene the game does. It must keep running
## with no game around it: what it reaches for of the game's (VRSlidingDoor, VRDoor, the interior door's model) is
## looked up by path, never by class.
##
## It loads the GLB, puts each material on its shader by name (m_<key>), and builds the environment, the lights
## that light spawned props, the reflection probe, the colliders, the sliding balcony door and the storm from
## imported-assets/chicago_tower/room_data.json, which RetroXR-models rooms/chicago/make_scenes.py writes from the
## Blender build.
##
## It is two rooms, the living room and the bedroom behind its door, over one balcony. The bedroom has its own lightmap
## (dark, and its lamps on), its own switch (chicago_bedroom) and its own closet. WHAT IS NOT SEEN IS NOT DRAWN: with
## the bedroom's door shut, the room the player is not in is hidden, and everything standing in it with it
## (_update_rooms). Only this player's picture changes: a machine in the hidden room runs on, and is heard.
##
## The living room's shell is unshaded with its light baked in four states: the two wall switches (the room's lamps, the
## balcony's light) pick one through the groups chicago_room and chicago_balcony (chicago_lamp_group.gd), and
## set_room/set_balcony do the same here. The city outside is one render projected onto proxies of itself; the
## snow near the glass is real flakes in boxes, moved in their shader by a wind this script gusts.
##
## On a desktop the room is LIT as well (`dynamic`, never on a Quest): its lamps are real lights where the bake's lamps
## hang (the six cans, the balcony's downlight; DESKTOP_RIG), casting shadows as the game's Shadows setting allows, and
## the shell takes the shadows of whatever the player brings (baked_surface_shadowed / baked_snow_shadowed, the
## Starlight Arcade's arrangement: every lamp has a negative twin that reaches the shell alone). Its light stays the
## bake's, so the room looks as it does on a Quest wherever nothing stands in a lamp's way.
extends Node3D

const ROOT := "res://imported-assets/chicago_tower/"
const SHADERS := "res://Shaders/chicago/"
const BAKED := ["floor", "wall", "ceiling", "trim", "concrete", "kitchen", "snow"]
## The bedroom's: each on the living room's texture (its name past the prefix) and the bedroom's lightmap.
const BAKED_BED := ["bed_floor", "bed_wall", "bed_ceiling", "bed_trim"]
## The game's Room Options (set_room_option): option -> the material it is about.
const OPTION_SURFACES := {
	"living_walls": "wall", "living_floor": "floor", "living_ceiling": "ceiling",
	"bed_walls": "bed_wall", "bed_floor": "bed_floor", "bed_ceiling": "bed_ceiling",
}
## Each room's own meshes in the GLB: hidden with it. The rest (the balcony, the storm, the city) is always drawn.
const LIVING_PARTS := ["floor", "wall", "ceiling", "trim", "kitchen", "glow_room", "glass"]
const BED_PARTS := ["bed_floor", "bed_wall", "bed_ceiling", "bed_trim", "glow_bed", "bed_glass"]
## The room scene's own nodes beside this one that stand in one room or the other, hidden as what the player brings is.
const FIXTURES := ["SwitchPlate", "BedroomSwitch"]
## What a cabinet door or a drawer is to the physics: Pickable, as furniture's are. What the player carries meets it and
## the player's own body does not, so an open door never pins anyone against the counter.
const KITCHEN_LAYER := 1 << 2
## The box a hand takes a drawer in, across its front: along the slide, up, across.
const KITCHEN_DRAWER_BOX := Vector3(0.05, 0.12, 0.34)
## The bedroom's door counts as open past this, or whenever its latch is off.
const DOOR_SHOW_DEG := 0.25
## What of the living room's shell sees the bedroom's doorway, and takes its lamps' light through it (_apply_spill).
const SPILL_PARTS := ["floor", "wall", "ceiling", "trim", "kitchen"]
## How clear the doorway must be for the lamps to reach through it on a headset's props. Their volume is one light state or
## another, never a fade.
const DOORWAY_PROPS := 0.5
## How often, in seconds, what has been carried or put down since is looked at again while a room is hidden.
const ROOMS_POLL := 0.5
## The blended layers, back to front: the storm and the city's lights, the rail's glass, the window. All BELOW 0, the
## priority of everything else that blends: at 1 and 2 the window drew after whatever stood in the room in front of
## it and does not write depth, and its frost lay over the spawn menu.
const PRIORITY_STORM := -3
const PRIORITY_RAIL_GLASS := -2
const PRIORITY_GLASS := -1
## The game's sliding door, looked up by path: the models repo's demo has no game scripts. There the leaf slides
## on this script's own stand-in (set_door, toggle_door).
const SLIDING_DOOR := "res://Scripts/Objects/room/vr_sliding_door.gd"
const HINGED_DOOR := "res://Scripts/Objects/room/vr_door.gd"
## The game's room-sound volume, by path for the same reason.
const AMBIENCE := "res://Scripts/Audio/room_ambience.gd"
## The render layer the shell adds on a desktop, which only the lamps' negative twins reach (_build_lights). The
## Starlight Arcade's, free in the game (it uses 1 << 9, 15, 18 and 20); the two rooms are never loaded together.
const SHADOW_LAYER := 1 << 17
## Every light of the desktop's rig and its twin has this light_specular, and the shell's light() counts only a light
## that does (shadowed.gdshaderinc's ROOM_TAG is twice it): a TV's glow on the wall must not be read as a lamp.
const ROOM_LIGHT_SPECULAR := 0.37
## How the night's light on a headset's props thins out in a dark room: over this many metres from the glass, to this
## share. Set against the dark lightmaps: at one level everywhere, a pale sofa at the back shone beside a black wall.
const NIGHT_REACH := 1.5
const NIGHT_FLOOR := 0.2
## The bedroom's lamps' tag: a lamp of one room, through the wall, is nothing to the other's shell.
const BED_LIGHT_SPECULAR := 0.43
## The desktop's lamps, where the bake's hang (RetroXR-models rooms/chicago: params.py CANS, CAN_WATTS, BED_CANS, BALC_LIGHTS,
## build_room.py build_lights; Godot's frame, x, z, -y of Blender's). The data's `lights` are the Quest's, two omnis
## that only light props; these stand where the light comes from, so a shadow falls the way the bake's do.
## pos, way it shines, half angle, range, energy, color (linear), group. Energies set against the Quest's lights on
## a prop in the middle of the room and the switch plate (docs/dev/chicago-high-rise.md, "Lit on a desktop").
const DESKTOP_RIG := [
	[Vector3(-2.3, 2.72, 1.3), Vector3(-0.5736, -0.8192, 0.0), 46.0, 6.0, 2.99, [1.0, 0.8, 0.58], "room"],
	[Vector3(0.0, 2.72, 1.3), Vector3.DOWN, 55.0, 6.0, 1.69, [1.0, 0.8, 0.58], "room"],
	[Vector3(2.3, 2.72, 1.3), Vector3(0.5736, -0.8192, 0.0), 46.0, 6.0, 2.99, [1.0, 0.8, 0.58], "room"],
	[Vector3(-2.3, 2.72, -1.3), Vector3(-0.5736, -0.8192, 0.0), 46.0, 6.0, 2.99, [1.0, 0.8, 0.58], "room"],
	[Vector3(0.0, 2.72, -1.3), Vector3(0.0, -0.8829, -0.4695), 55.0, 6.0, 2.08, [1.0, 0.8, 0.58], "room"],
	[Vector3(2.3, 2.72, -1.3), Vector3(0.5736, -0.8192, 0.0), 46.0, 6.0, 2.99, [1.0, 0.8, 0.58], "room"],
	[Vector3(0.4, 2.85, 3.85), Vector3.DOWN, 75.0, 4.5, 1.4, [1.0, 0.86, 0.66], "balcony"],
	[Vector3(5.65, 2.85, 3.85), Vector3.DOWN, 75.0, 4.5, 1.4, [1.0, 0.86, 0.66], "balcony"],
	[Vector3(4.75, 2.72, 1.3), Vector3(-0.5736, -0.8192, 0.0), 46.0, 6.0, 1.84, [1.0, 0.8, 0.58], "bed"],
	[Vector3(6.55, 2.72, 1.3), Vector3(0.5736, -0.8192, 0.0), 46.0, 6.0, 2.64, [1.0, 0.8, 0.58], "bed"],
	[Vector3(5.65, 2.72, -0.5), Vector3.DOWN, 55.0, 6.0, 1.49, [1.0, 0.8, 0.58], "bed"],
]
## Godot's spot cone falloff for the rig, and shadowed.gdshaderinc's copy of it.
const RIG_CONE_ATTENUATION := 1.0
## How much darker the props' ambient is on a desktop, where the lamps cast: at the Quest's level a prop's own
## shadows were washed out.
const DESKTOP_AMBIENT := 0.85
## How much of the baked light a fully blocked lamp takes from the shell (the rest is bounce): the floor's and the
## walls', and the balcony's snow, which its lamp lights nearly all directly.
const SHADOW_STRENGTH := {"surface": 0.85, "snow": 0.9}
## Path traced (NVIDIA's engine fork, the game's Path Tracing switch): how the shell's surfaces take the light. Paint
## and plaster are rough; the floor and the trim keep a little sheen, so a lamp and the city show in them.
const PT_ROUGHNESS := {"floor": 0.55, "wall": 0.9, "ceiling": 0.92, "trim": 0.45, "concrete": 0.85, "kitchen": 0.5}
## Path traced: how bright a lamp's lens is against the bake's level for it (pt_glow): the balcony's 7 comes out 1.3,
## about what the raster lens tonemaps to. At 0.6 the rail's lenses bloomed into white blobs (the tracer's output is not
## tonemapped by the room's AgX); the room's light is the Light3D's either way.
const PT_LENS_GAIN := 0.18
## Path traced: the shaders that tonemap themselves in the raster room hand on the scene's own light instead (material:
## shader), and the Environment's curve maps the lot. Without one the tracer's walls clipped to cream under every lamp.
## Filmic, not the raster room's AgX: AgX washes a pure blue or red out, and the televisions here show games.
const PT_LINEAR := {"outside_bg": "outside_bg", "outside_fg": "outside_fg", "home_wall": "baked_picture",
	"home_balc": "baked_vertex", "glass": "glass_frost", "bed_glass": "glass_frost", "rail_glass": "rail_glass"}
const PT_TONEMAP_WHITE := 3.0
## Path traced: the lamps against the raster rig's energies, which make up for the light that never bounces; how wide a
## can's lens is (m), so its shadows have soft edges; and its cone's falloff, softer than the bake's painted scallop.
const PT_LAMP_GAIN := 0.7
const PT_LAMP_SIZE := 0.06
const PT_CONE_ATTENUATION := 0.6
## Path traced: the night's light through the glass comes off the whole lit storm, so its shadows are this wide (degrees).
const PT_NIGHT_ANGLE := 10.0
## Path traced: the storm's glow on the balcony's snow (pt_snow `night`), linear: its fog's color, brighter.
const PT_NIGHT := Vector3(0.11, 0.128, 0.185)
## What stays out of the traced shadows: the pictures and the storm outside (the night's light comes through them),
## the glass, and a lamp's own lens, which a lamp sits in.
const PT_NO_CAST := ["outside_bg", "outside_fg", "home_wall", "home_balc", "city_lights", "glass", "rail_glass",
	"glow_room", "glow_balcony", "glow_bed", "bed_glass"]

## The light state to start in when nothing switches it (the demo); the game's switches set it at once.
@export var start_state: String = ""
## How far open the balcony door starts, 0 shut .. 1 open, when nothing has saved it (a probe, the demo).
@export var start_door: float = 0.0
## Whether the room is lit for real (the desktop's way): "" decides by platform, "on"/"off" force it (a probe, a test,
## the demo).
@export var force_dynamic: String = ""
## Whether the shell is drawn for NVIDIA's path tracer: "" follows the game's Path Tracing (QualityManager), "on"/"off"
## force it (a probe, a test, the demo).
@export var force_path_traced: String = ""

var data: Dictionary = {}
var room_on := true
var balcony_on := false
var bed_on := true
var state := "room"
## Which rooms are drawn: both, unless the door between them is shut and the player is in one of them.
var living_shown := true
var bed_shown := true
## 0 shut .. 1 open, whoever moves the leaf.
var door_open := 0.0
## Lit for real: a desktop's lamps cast and the shell takes their shadows. A Quest keeps the unshaded shell and the
## shadowless lights it was measured with.
var dynamic := false
## Path traced (desktop only, so always with `dynamic`): the shell is its own albedo and the tracer lights it from the
## desktop's lamps, which cast; nothing of the bake is kept and the twins are off (_apply_path_traced).
var path_traced := false
## The shell from its bake alone, as the Quest's: the game's Shadows are off, so its lit half could only ever find
## nothing in shadow. The lamps still light what the player brings; their twins and the divider go (_apply_path_traced).
var flat_shell := false

var _mats: Dictionary = {}
var _lights: Array[Light3D] = []
var _env: Environment = null
var _probe: ReflectionProbe = null
var _model: Node3D = null
var _flakes: Array[ShaderMaterial] = []
## The flakes that blow in at the balcony door: drawn only while it is open. Null until the room has its model.
var _door_flakes: Node3D = null
var _snowfall := true
var _gusty: Array = []
var _drift := Vector3.ZERO
var _wind := Vector3.ZERO
var _t := 0.0
var _door: Node3D = null
var _leaf: Node3D = null
var _leaf_body: AnimatableBody3D = null
var _door_target := 0.0
var _wind_in: AudioStreamPlayer = null
var _wind_out: AudioStreamPlayer = null
var _glass_z := 3.0
var _split_x := INF
var _bed_door: Node3D = null
## How much of the bedroom's doorway its leaf leaves clear, 0 to 1.
var _doorway := 0.0
var _spilling := false
var _bed_probe: ReflectionProbe = null
## What each room is made of: the GLB's parts, the doors that are one room's alone.
var _living_nodes: Array[Node3D] = []
var _bed_nodes: Array[Node3D] = []
## What this script has hidden with a room, by instance id, and the bodies it is judged by.
var _hidden: Dictionary = {}
var _bodies: Dictionary = {}
var _rooms_poll := 0.0
var _side := ""
var _divider: Array[MeshInstance3D] = []


func _ready() -> void:
	data = JSON.parse_string(FileAccess.get_file_as_string(ROOT + "room_data.json"))
	_glass_z = float(data["glass_z"])
	_split_x = float(data["bedroom"]["split_x"])
	_wind = _v3(data["wind"])
	add_to_group(&"prop_volume_bounds")
	add_to_group(&"room_option_listener")
	dynamic = pick_dynamic(force_dynamic, OS.has_feature("android"))
	path_traced = dynamic and pick_path_traced(force_path_traced, _qm_path_traced())
	flat_shell = _pick_flat()
	print("[chicago] lighting: %s" % ("path traced, the shell its own albedo and the lamps the light" if path_traced
		else "the shell baked (Shadows off), the lamps light what stands in the room" if flat_shell
		else "dynamic, the lamps cast and the shell takes their shadows" if dynamic
		else "baked, the shell unshaded (the Quest's)"))
	_model = (load(ROOT + data["glb"]) as PackedScene).instantiate()
	add_child(_model)
	_build_materials()
	_apply_materials(_model)
	_build_environment()
	_build_lights()
	_build_probe()
	_build_colliders()
	_build_audio()
	_build_door()
	_build_hinged_doors()
	_build_bed_leaves()
	_build_kitchen()
	_build_divider()
	_gather_rooms()
	if start_door > 0.0:
		set_door(start_door)
	var start: String = start_state if start_state != "" else str(data["default_state"])
	var sw: Array = data["states"][start]
	room_on = bool(sw[0])
	balcony_on = bool(sw[1])
	_apply_path_traced()
	_apply_state()
	var qm := get_node_or_null("/root/QualityManager")
	if force_path_traced == "" and qm != null and qm.has_signal("path_tracing_changed"):
		qm.connect("path_tracing_changed", _on_path_tracing_changed)
	if force_dynamic == "" and qm != null and qm.has_signal("baked_walls_changed"):
		qm.connect("baked_walls_changed", _on_baked_walls_changed)


## Lit for real only off a Quest: Android (the Quest's Mobile renderer, the frame time it was measured at) keeps the
## baked room untouched. `force` is "on" / "off" to choose, "" to decide by platform.
static func pick_dynamic(force: String, android: bool) -> bool:
	if force != "":
		return force == "on"
	return not android


## Path traced when the game runs its path tracer (`qm_says`), or as forced: "on" / "off", "" to follow the game.
static func pick_path_traced(force: String, qm_says: bool) -> bool:
	if force != "":
		return force == "on"
	return qm_says


## Asked by name, so the set still runs in the demo and on an engine that has no path tracer.
func _qm_path_traced() -> bool:
	var qm := get_node_or_null("/root/QualityManager")
	return qm != null and qm.has_method("effective_path_tracing") and bool(qm.call("effective_path_tracing"))


## Whether the game wants the shell from its bake alone; a forced room (a probe, a test) keeps what it was forced to.
func _pick_flat() -> bool:
	var qm := get_node_or_null("/root/QualityManager")
	return dynamic and not path_traced and force_dynamic == "" and qm != null and qm.has_method("baked_walls") \
		and bool(qm.call("baked_walls"))


## Live, as the Shadows setting moves (and as the path tracer comes and goes, which this hears of first).
func _on_baked_walls_changed(on: bool) -> void:
	var want := dynamic and on
	if want == flat_shell:
		return
	flat_shell = want
	if on:
		path_traced = false
	_apply_path_traced()
	_apply_state()


## Live: each material keeps its parameters and changes only its shader, the twins come and go, and the shell casts
## while traced so a prop behind a wall is in its shadow (the bake used to be that shadow).
func _on_path_tracing_changed(on: bool) -> void:
	var want := dynamic and on
	if want == path_traced:
		return
	if on and not dynamic:
		print("[chicago] path tracing on, but this room is baked (not dynamic): it keeps its bake")
		return
	path_traced = want
	_apply_path_traced()
	_apply_state()


## The shaders, the shell's shadows and the lamps' for the way the room is drawn now: path traced or not.
func _apply_path_traced() -> void:
	for part: String in BAKED + BAKED_BED:
		var m := _mats[part] as ShaderMaterial
		var want := _shader(_shell_shader(part))
		if m.shader != want:
			m.shader = want
	for part: String in ["glow_room", "glow_balcony", "glow_bed"]:
		var g := _mats[part] as ShaderMaterial
		var want := _shader("pt_glow" if path_traced else "glow")
		if g.shader != want:
			g.shader = want
	for key: String in PT_LINEAR:
		var o := _mats[key] as ShaderMaterial
		var want := _scene_linear(PT_LINEAR[key]) if path_traced else _shader(PT_LINEAR[key])
		if o.shader != want:
			o.shader = want
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC if path_traced else Environment.TONE_MAPPER_LINEAR
	_env.tonemap_white = PT_TONEMAP_WHITE if path_traced else 1.0
	var casting := 0
	for node: Node in find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi in _divider:
			continue
		var cast := path_traced and _casts_when_traced(mi)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		casting += 1 if cast else 0
	var qm := get_node_or_null("/root/QualityManager")
	for l: Light3D in _lights:
		if l.has_meta("twin"):
			continue
		# traced, every lamp casts whatever the game's Shadows setting says: a tracer's shadow costs no shadow map,
		# and a shadowless lamp would light the balcony through the wall. The night's light too, through the glass.
		if l.get_meta("group") == "always":
			if path_traced:
				l.remove_from_group("no_shadow")
			else:
				l.add_to_group("no_shadow")
		if path_traced:
			l.shadow_enabled = true
		elif qm != null and qm.has_method("configure_light"):
			qm.call("configure_light", l)
		else:
			l.shadow_enabled = l.has_meta("casts")
		_shape_lamp(l)
	for mi in _divider:
		mi.visible = not (path_traced or flat_shell)        # traced, the walls themselves cast; flat, nothing does
	print("[chicago] path traced %s: shell on %s, %d meshes cast, twins %s" % ["on" if path_traced else "off",
		_shell_shader("floor"), casting,
		"off" if path_traced or flat_shell else "on" if dynamic else "none"])


## A lamp as the tracer wants it (a source with a size, a softer cone, no make-up for missing bounces), or as the rig has it.
## Sized only while traced: a sized light's shadow map would turn to the rasterizer's slow soft filter.
func _shape_lamp(l: Light3D) -> void:
	if l is DirectionalLight3D:
		l.light_angular_distance = PT_NIGHT_ANGLE if path_traced else 0.0
		return
	if not l.has_meta("casts"):
		return
	l.light_size = PT_LAMP_SIZE if path_traced else 0.0
	l.light_energy = float(l.get_meta("casts")) * (PT_LAMP_GAIN if path_traced else 1.0)
	(l as SpotLight3D).spot_angle_attenuation = PT_CONE_ATTENUATION if path_traced else RIG_CONE_ATTENUATION


## A room shader with its own curve left out (tonemap.gdshaderinc), made the first time the room is traced.
static var _linear_shaders: Dictionary = {}

func _scene_linear(shader_name: String) -> Shader:
	if not _linear_shaders.has(shader_name):
		var s := Shader.new()
		s.code = "#define ROOM_SCENE_LINEAR\n" + _shader(shader_name).code
		_linear_shaders[shader_name] = s
	return _linear_shaders[shader_name]


func _shell_shader(part: String) -> String:
	if part == "snow":
		return "pt_snow" if path_traced else "baked_snow_shadowed" if dynamic and not flat_shell else "baked_snow"
	return "pt_surface" if path_traced else "baked_surface_shadowed" if dynamic and not flat_shell else "baked_surface"


## A mesh casts in the traced room unless it is a picture of the outside, glass, the storm or a lamp's own lens.
func _casts_when_traced(mi: MeshInstance3D) -> bool:
	if mi.name.begins_with("flakes_") or mi.name == "city_lights":
		return false
	if mi.mesh == null:
		return false
	for i in mi.mesh.get_surface_count():
		var m := mi.mesh.surface_get_material(i)
		var key := m.resource_name.trim_prefix("m_") if m != null else ""
		if key in PT_NO_CAST:
			return false
	return true


func _tex(rel: String) -> Texture2D:
	return load(ROOT + rel) as Texture2D


func _shader(shader_name: String) -> Shader:
	return load(SHADERS + shader_name + ".gdshader") as Shader


## A light's color. The data holds linear values (what the bake's lamps are); a Godot Color is sRGB. Handed over
## as they were, the room's warm lamps came out orange and its night blue on everything Godot lights itself: the
## wall switches, the outlets, the doors, whatever the player brings.
static func _color(a: Array) -> Color:
	return Color(float(a[0]), float(a[1]), float(a[2])).linear_to_srgb()


static func _v3(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


# ── materials ─────────────────────────────────────────────────────────────────

func _build_materials() -> void:
	var tex: Dictionary = data["tex"]
	var ex: Dictionary = data["exposure"]
	var lr: float = data["light_range"]
	var world_to_local := Projection(global_transform.affine_inverse())
	for part: String in BAKED + BAKED_BED:
		var of := part.trim_prefix("bed_")
		var m := ShaderMaterial.new()
		m.shader = _shader(_shell_shader(part))
		m.set_shader_parameter("albedo_tex", _tex(tex[of]))
		m.set_shader_parameter("roughness", float(PT_ROUGHNESS.get(of, 0.85)))
		m.set_shader_parameter("exposure", float(ex["baked"]))
		if dynamic:
			m.set_shader_parameter("shadow_strength", float(SHADOW_STRENGTH["surface"]))
			m.set_shader_parameter("cone_attenuation", RIG_CONE_ATTENUATION)
			m.set_shader_parameter("room_tag", 2.0 * (BED_LIGHT_SPECULAR if part in BAKED_BED else ROOM_LIGHT_SPECULAR))
		m.set_shader_parameter("spill_tex", _tex(data["bedroom"]["spill"]["bed" if part in BAKED_BED else "light"]))
		if part != "concrete" and part != "snow":
			m.set_shader_parameter("glow_side", _side_plane(part in BAKED_BED))
		_mats[part] = m
	# the snow: the same baked light, turned by a scanned surface's relief
	var sn: Dictionary = data["snow"]
	var snow := _mats["snow"] as ShaderMaterial
	snow.shader = _shader(_shell_shader("snow"))
	if dynamic:
		snow.set_shader_parameter("shadow_strength", float(SHADOW_STRENGTH["snow"]))
	snow.set_shader_parameter("relief_tex", _tex(tex["snow_relief"]))
	snow.set_shader_parameter("tile", float(sn["tile"]))
	snow.set_shader_parameter("relief", float(sn["relief"]))
	snow.set_shader_parameter("sparkle", float(sn["sparkle"]))
	snow.set_shader_parameter("lamp_pos", _v3(sn["lamp_pos"][0]))
	snow.set_shader_parameter("lamp_pos2", _v3(sn["lamp_pos"][1]))
	snow.set_shader_parameter("lamp_color", _v3(sn["lamp_color"]))
	snow.set_shader_parameter("room_dir", _v3(sn["room_dir"]))
	snow.set_shader_parameter("sky", float(sn["sky"]))
	snow.set_shader_parameter("night", PT_NIGHT)
	for part: String in ["glow_room", "glow_balcony", "glow_bed"]:
		var m := ShaderMaterial.new()
		m.shader = _shader("pt_glow" if path_traced else "glow")
		m.set_shader_parameter("color", _v3((data["bedroom"]["glow"] if part == "glow_bed" else data["glow"][part])["color"]))
		m.set_shader_parameter("emit_gain", PT_LENS_GAIN)
		_mats[part] = m
	var hw := ShaderMaterial.new()
	hw.shader = _shader("baked_picture")
	hw.set_shader_parameter("baked", _tex(data["home_wall"]))
	hw.set_shader_parameter("light_range", lr)
	hw.set_shader_parameter("exposure", float(ex["outside"]))
	_mats["home_wall"] = hw
	var hb := ShaderMaterial.new()
	hb.shader = _shader("baked_vertex")
	hb.set_shader_parameter("light_range", lr)
	hb.set_shader_parameter("exposure", float(ex["outside"]))
	_mats["home_balc"] = hb
	# the city: one render on two proxies, the storm drawn over both
	var pr: Dictionary = data["projection"]
	var st: Dictionary = data["storm"]
	for part: String in ["outside_bg", "outside_fg"]:
		var m := ShaderMaterial.new()
		m.shader = _shader(part)
		m.set_shader_parameter("pano", _tex(data[part]))
		m.set_shader_parameter("flake_tex", _tex(tex["flakes"]))
		m.set_shader_parameter("to_local", world_to_local)
		m.set_shader_parameter("proj_p", _v3(pr["p"]))
		m.set_shader_parameter("range_rad", Vector4(pr["range_rad"][0], pr["range_rad"][1], pr["range_rad"][2], pr["range_rad"][3]))
		m.set_shader_parameter("light_range", lr)
		m.set_shader_parameter("exposure", float(ex["outside"]))
		m.set_shader_parameter("fog_color", _v3(st["fog_color"]))
		m.set_shader_parameter("squall", float(st["squall"]))
		m.set_shader_parameter("snow", float(st["far_snow"]))
		_mats[part] = m
	var fr: Array = data["fg_rect"]
	(_mats["outside_fg"] as ShaderMaterial).set_shader_parameter("rect", Vector4(fr[0], fr[1], fr[2], fr[3]))
	(_mats["outside_fg"] as ShaderMaterial).set_shader_parameter("pano_px", Vector2(data["fg_px"][0], data["fg_px"][1]))
	var cl := ShaderMaterial.new()
	cl.shader = _shader("city_lights")
	cl.render_priority = PRIORITY_STORM
	cl.set_shader_parameter("proj_p", _v3(pr["p"]))
	cl.set_shader_parameter("fog", float(st["density"]))
	cl.set_shader_parameter("exposure", float(ex["lights"]))
	cl.set_shader_parameter("noise_tex", _tex(tex["flakes"]))
	cl.set_shader_parameter("steam_color", _v3(st["fog_color"]) * 1.6)
	cl.set_shader_parameter("plane_path", float(data["planes"]["path"]))
	cl.set_shader_parameter("plane_speed", float(data["planes"]["speed"]))
	_mats["city_lights"] = cl
	# the glass: drawn after the rail's glass and the storm behind it, before anything in the room
	_mats["glass"] = _glass_material(data["reflect"], world_to_local)
	_mats["bed_glass"] = _glass_material(data["bedroom"]["reflect"], world_to_local)
	var rg := ShaderMaterial.new()
	rg.shader = _shader("rail_glass")
	rg.render_priority = PRIORITY_RAIL_GLASS
	rg.set_shader_parameter("frost_tex", _tex(tex["frost"]))
	rg.set_shader_parameter("to_local", world_to_local)
	rg.set_shader_parameter("exposure", float(ex["glass"]))
	_mats["rail_glass"] = rg
	# the storm near the glass
	for key: String in data["flakes"]:
		var f: Dictionary = data["flakes"][key]
		var m := ShaderMaterial.new()
		m.shader = _shader("snow_flakes")
		m.render_priority = PRIORITY_STORM
		m.set_shader_parameter("box_min", _v3(f["min"]))
		m.set_shader_parameter("box_size", _v3(f["size"]))
		m.set_shader_parameter("flake", float(f["flake"]))
		m.set_shader_parameter("gain", float(f["gain"]))
		m.set_shader_parameter("near_fade", Vector2(f["near_fade"][0], f["near_fade"][1]))
		m.set_shader_parameter("fade_m", float(f.get("fade", minf(0.8, float(f["size"][0]) * 0.12))))
		m.set_shader_parameter("shutter", float(f.get("shutter", 0.011)))
		m.set_shader_parameter("turbulence", float(f.get("turbulence", 0.18)))
		if f.has("gust"):
			# what only the gusts lift (the spindrift off the rail): its brightness follows the wind
			_gusty.append([m, float(f["gain"]), float(f["gust"])])
		m.set_shader_parameter("color", _v3(st["flake_color"]))
		m.set_shader_parameter("lamp_pos", _v3(st["lamp_pos"][0]))
		m.set_shader_parameter("lamp_pos2", _v3(st["lamp_pos"][1]))
		m.set_shader_parameter("glass_z", _glass_z)
		m.set_shader_parameter("inside", 1.0 if key == "door" else 0.0)
		_mats["flakes_" + key] = m
		_flakes.append(m)


## A room's window: its frost, and the room reflected in it (`rf`: where the reflection was rendered from, and the box
## it stands on).
## The wall between the two rooms as screen_glow_wall.gdshaderinc wants it, facing the bedroom or the living room.
func _side_plane(bed: bool) -> Vector4:
	var n := global_basis.x.normalized() * (1.0 if bed else -1.0)
	return Vector4(n.x, n.y, n.z, n.dot(to_global(Vector3(_split_x, 0.0, 0.0))))


func _glass_material(rf: Dictionary, world_to_local: Projection) -> ShaderMaterial:
	var gl := ShaderMaterial.new()
	gl.shader = _shader("glass_frost")
	gl.render_priority = PRIORITY_GLASS
	gl.set_shader_parameter("frost_tex", _tex(data["tex"]["frost"]))
	gl.set_shader_parameter("to_local", world_to_local)
	gl.set_shader_parameter("box_min", _v3(rf["box_min"]))
	gl.set_shader_parameter("box_max", _v3(rf["box_max"]))
	gl.set_shader_parameter("reflect_q", _v3(rf["q"]))
	gl.set_shader_parameter("light_range", float(data["light_range"]))
	gl.set_shader_parameter("exposure", float(data["exposure"]["glass"]))
	gl.set_shader_parameter("sill", float(data["glass_span"][0]))
	gl.set_shader_parameter("head", float(data["glass_span"][1]))
	return gl


## What the player has changed about the room (the game's RoomOptions, by its group and this method's name; the demo has
## none). `finish` is a surface's: {tint, texture, tile, roughness, ...}, {} for the room's own. The materials are this
## visit's own, so nothing has to be copied. The light in the bake, and the room in its windows' reflection, stay those of
## the walls it was baked with.
func set_room_option(id: String, value: Variant, finish: Dictionary) -> void:
	if id == "snowfall":
		_snowfall = bool(value)
		for key: String in data["flakes"]:
			var flakes := _model.find_child("flakes_" + key, true, false) as Node3D
			if flakes != null:
				flakes.visible = _snowfall and (key != "door" or door_open > 0.0)
		return
	if not OPTION_SURFACES.has(id):
		return
	var part := str(OPTION_SURFACES[id])
	var of := part.trim_prefix("bed_")
	var own := finish.get("texture") == null
	var m := _mats[part] as ShaderMaterial
	m.set_shader_parameter("albedo_tex", _tex(data["tex"][of]) if own else finish["texture"] as Texture2D)
	m.set_shader_parameter("finish_tile", Vector2.ZERO if own else finish["tile"] as Vector2)
	m.set_shader_parameter("tint", finish.get("tint", Color.WHITE))
	m.set_shader_parameter("roughness", float(PT_ROUGHNESS.get(of, 0.85)) if own else float(finish["roughness"]))
	# what shines in the room shows its new walls
	_recapture(_probe, living_shown)
	_recapture(_bed_probe, bed_shown)


func _apply_materials(root: Node) -> void:
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i)
			var key := m.resource_name.trim_prefix("m_") if m != null else ""
			if _mats.has(key):
				mi.set_surface_override_material(i, _mats[key])
			else:
				push_warning("[chicago] %s: no shader for material '%s'" % [mi.name, key])
		# the shell's light is baked, so it casts nothing; on a desktop it takes the props' shadows (its twins' layer)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if dynamic:
			mi.layers |= SHADOW_LAYER
		# what the shaders move themselves must never be culled by where the mesh says it is
		if mi.name.begins_with("flakes_") or mi.name == "city_lights":
			mi.extra_cull_margin = 16384.0


# ── environment, lights, probe, colliders ─────────────────────────────────────

func _build_environment() -> void:
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	var fog := _v3(data["storm"]["fog_color"])
	_env.background_color = Color(fog.x, fog.y, fog.z) * 0.6
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_BG
	# Linear: the room's shaders tonemap themselves (shaders/tonemap.gdshaderinc says why), so what reaches the
	# Environment is already display-ready. The props the player brings are lit by Godot and see this too.
	_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_env.tonemap_exposure = float(data["exposure"].get("tonemap", 1.0))
	_env.glow_enabled = true
	_env.glow_intensity = 0.45
	_env.glow_strength = 0.9
	_env.glow_bloom = 0.0
	_env.glow_hdr_threshold = 0.55
	we.environment = _env
	add_child(we)


func _build_lights() -> void:
	if dynamic:
		_build_desktop_lights()
		return
	for d: Dictionary in data["lights"]:
		var l: Light3D
		match str(d["type"]):
			"omni":
				var o := OmniLight3D.new()
				o.omni_range = float(d["range"])
				l = o
			_:
				l = DirectionalLight3D.new()
		l.light_color = _color(d["color"])
		l.light_energy = float(d["energy"])
		l.light_specular = 0.4
		l.shadow_enabled = false
		l.set_meta("group", d["group"])
		var stops := _stops_at(str(d["group"]))
		if stops.has_volume():
			l.set_meta("prop_box", global_transform * stops)
			var way: Array = data["bedroom"]["doorway"]
			l.set_meta("prop_doorway", global_transform * AABB(_v3(way[0]) - _v3(way[1]) * 0.5, _v3(way[1])))
		l.add_to_group("no_shadow")
		add_child(l)
		if d.has("pos"):
			l.position = _v3(d["pos"])
		if d.has("dir"):
			var dir := _v3(d["dir"])
			l.basis = Basis.looking_at(dir, Vector3.FORWARD if absf(dir.normalized().dot(Vector3.UP)) > 0.95 else Vector3.UP)
		_lights.append(l)


## Where a room's lamps reach on what the player brings (RuntimePropVolume's `prop_box`): their own side of the wall
## between the two rooms. The balcony's and the night's come in through the glass of both: no box.
func _stops_at(group: String) -> AABB:
	match group:
		"room":
			return AABB(Vector3(_split_x - 50.0, -50.0, -50.0), Vector3(50.0, 100.0, 100.0))
		"bed":
			return AABB(Vector3(_split_x, -50.0, -50.0), Vector3(50.0, 100.0, 100.0))
	return AABB()


## The desktop's lamps (DESKTOP_RIG), each casting and with its negative twin; the data's lights that are neither the
## room's nor the balcony's (the night through the glass, faint and shadowless) as the Quest has them.
func _build_desktop_lights() -> void:
	for r: Array in DESKTOP_RIG:
		_add_rig_light(r, false)
		_add_rig_light(r, true)
	for d: Dictionary in data["lights"]:
		if str(d["group"]) != "always":
			continue
		var l := DirectionalLight3D.new()
		l.light_color = _color(d["color"])
		l.light_energy = float(d["energy"])
		l.light_specular = 0.4
		l.shadow_enabled = false
		l.set_meta("group", d["group"])
		l.add_to_group("no_shadow")
		add_child(l)
		var dir := _v3(d["dir"])
		l.basis = Basis.looking_at(dir, Vector3.FORWARD if absf(dir.normalized().dot(Vector3.UP)) > 0.95 else Vector3.UP)
		_lights.append(l)
	print("[chicago] desktop lamps: %d casting, each with its twin on the shell" % DESKTOP_RIG.size())


## One lamp of the desktop's rig. It casts as far as the game's Shadows setting allows (QualityManager.configure_light
## gives a no_shadow_mobile light that setting); `twin` is its shadowless negative double, reaching only the shell, so
## that on the shell the two cancel except where the lamp is blocked.
func _add_rig_light(r: Array, twin: bool) -> void:
	var s := SpotLight3D.new()
	s.name = ("Twin%d" if twin else "Lamp%d") % _lights.filter(func(l: Light3D) -> bool: return l.has_meta("twin") == twin).size()
	s.spot_angle = float(r[2])
	s.spot_range = float(r[3])
	s.spot_angle_attenuation = RIG_CONE_ATTENUATION
	s.light_energy = float(r[4])
	s.light_color = _color(r[5])
	s.light_specular = BED_LIGHT_SPECULAR if r[6] == "bed" else ROOM_LIGHT_SPECULAR
	s.shadow_enabled = not twin
	s.set_meta("group", r[6])
	if twin:
		s.light_negative = true
		s.light_cull_mask = SHADOW_LAYER
		s.set_meta("twin", true)
		s.add_to_group("no_shadow")
	else:
		s.set_meta("casts", s.light_energy)        # the rig's own energy: the tracer's is a share of it (_shape_lamp)
		s.add_to_group("no_shadow_mobile")
	add_child(s)
	s.position = r[0]
	var dir: Vector3 = r[1]
	s.basis = Basis.looking_at(dir, Vector3.FORWARD if absf(dir.normalized().dot(Vector3.UP)) > 0.95 else Vector3.UP)
	_lights.append(s)


func _build_probe() -> void:
	_probe = _room_probe("ReflectionProbe", data["probe"])
	_bed_probe = _room_probe("BedroomProbe", data["bedroom"]["probe"])


func _room_probe(probe_name: String, p: Dictionary) -> ReflectionProbe:
	var probe := ReflectionProbe.new()
	probe.name = probe_name
	probe.size = _v3(p["size"])
	probe.position = _v3(p["center"])
	probe.origin_offset = _v3(p["origin"]) - _v3(p["center"])
	probe.box_projection = true
	probe.interior = true
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.intensity = 0.8
	add_child(probe)
	return probe


## The probes are UPDATE_ONCE, and toggling the mode asks for one more capture. One whose room is hidden would take a
## picture of nothing: it waits for the room to be shown (_show_rooms).
func _recapture(probe: ReflectionProbe, shown: bool) -> void:
	if probe == null:
		return
	probe.set_meta("stale", not shown)
	if shown:
		probe.update_mode = ReflectionProbe.UPDATE_ALWAYS
		probe.set_deferred("update_mode", ReflectionProbe.UPDATE_ONCE)


func _build_colliders() -> void:
	var body := _collider_body("Colliders", 1, data["colliders"])
	body.add_to_group("poster_flat")
	# The balcony's table and chair: on the Pickable layer alone, which what the player carries meets and the
	# player's own body does not. A console stands on the table; the player walks through it.
	_collider_body("PropColliders", 1 << 2, data.get("prop_colliders", []))


## How far the room reaches (RuntimePropVolume.BOUNDS_GROUP): its colliders' span, the balcony with it. On a
## headset what Godot would light (the doors, the switch plate, what the player brings) takes its light from a volume
## built over this.
func prop_volume_bounds() -> AABB:
	var box := AABB()
	var first := true
	for c: Array in data.get("colliders", []):
		var b := AABB(_v3(c[1]) - _v3(c[2]) * 0.5, _v3(c[2]))
		box = b if first else box.merge(b)
		first = false
	return global_transform * box


## Every light state the wall switches reach, for the run-time prop volume to build ahead (it asks the nodes of its
## BOUNDS_GROUP): which of this set's lights are on and off in it, whether the bedroom's doorway is clear, and its ambient,
## linear. Built from the last to the first: with the door shut before with it open.
func prop_volume_states() -> Array:
	return _volume_states(true) + _volume_states(false)


func _volume_states(clear: bool) -> Array:
	var out: Array = []
	for s: String in data["states"]:
		var sw: Array = data["states"][s]
		for bed: bool in [true, false]:
			if clear and not bed and not bool(sw[0]):
				continue        # both rooms dark: nothing to come through
			var lit := {"room": bool(sw[0]), "balcony": bool(sw[1]), "bed": bed, "always": true}
			var on: Array[Light3D] = []
			var off: Array[Light3D] = []
			for l: Light3D in _lights:
				if lit[str(l.get_meta("group"))]:
					on.append(l)
				else:
					off.append(l)
			var way := 1.0 if clear else 0.0
			out.append({"on": on, "off": off, "ambient": _living_ambient(s, bed, way), "zones": _zones_for(s, bed, bool(sw[0]), way),
				"doorway": clear})
	return out


## Whether a lamp reaches through the bedroom's doorway on a headset's props (RuntimePropVolume).
func prop_volume_doorway() -> bool:
	return _doorway >= DOORWAY_PROPS


## A room's ambient, linear, with what the other room's lamps add through a doorway this clear: its share of what the
## room's own lamps would (measured off the bake, `spill_share`).
func _living_ambient(s: String, bed: bool, way: float) -> Vector3:
	var amb: Dictionary = data["ambient"]
	var out := _linear_ambient(amb[s])
	if bed and way > 0.0:
		out += (_linear_ambient(amb["room"]) - _linear_ambient(amb["off"])) * float(data["bedroom"]["spill_share"]["light"]) * way
	return out


func _bed_ambient(bed: bool, room: bool, way: float) -> Vector3:
	var amb: Dictionary = data["bedroom"]["ambient"]
	var out := _linear_ambient(amb["bed" if bed else "off"])
	if room and way > 0.0:
		out += (_linear_ambient(amb["bed"]) - _linear_ambient(amb["off"])) * float(data["bedroom"]["spill_share"]["bed"]) * way
	return out


static func _linear_ambient(amb: Array) -> Vector3:
	return _v3(amb[0]) * float(amb[1])


## For RuntimePropVolume: the bedroom's own ambient (what its switch gives it, whatever the living room's says), and
## the living room's while it is dark.
func prop_volume_zones() -> Array:
	return _zones_for(state, bed_on, room_on, _volume_way())


func _zones_for(s: String, bed: bool, room: bool, way: float) -> Array:
	var out := _bed_zone(bed, room, way)
	if s == "off":
		var hi := Vector3(_split_x, 50.0, _glass_z)
		var lo := Vector3(_split_x - 50.0, -50.0, -50.0)
		out.append({"box": global_transform * AABB(lo, hi - lo), "ambient": _living_ambient(s, bed, way),
			"night": _night(data["ambient"]["off"])})
	return out


## In a dark room the only light is the night's, and it thins out with the way from the glass (RuntimePropVolume's
## `night`). The data's level is the one beside the glass.
func _night(amb: Array) -> Dictionary:
	var glass := Plane(-global_basis.z.normalized(), to_global(Vector3(0.0, 0.0, _glass_z)))
	return {"ambient": _linear_ambient(amb), "glass": glass, "reach": NIGHT_REACH, "floor": NIGHT_FLOOR}


## The doorway as a headset's props know it: clear or not.
func _volume_way() -> float:
	return 1.0 if prop_volume_doorway() else 0.0


func _bed_zone(on: bool, room: bool, way: float) -> Array:
	var b: Dictionary = data["bedroom"]
	var lo := Vector3(_split_x, -1.0, _v3(b["min"]).z - 1.0)
	var hi := Vector3(_v3(b["max"]).x + 1.0, _v3(b["max"]).y + 1.0, _glass_z)
	var zone := {"box": global_transform * AABB(lo, hi - lo), "ambient": _bed_ambient(on, room, way)}
	if not on:
		zone["night"] = _night(b["ambient"]["off"])
	return [zone]


func _collider_body(body_name: String, layer: int, boxes: Array) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = body_name
	body.collision_layer = layer
	body.collision_mask = 0
	add_child(body)
	for c: Array in boxes:
		var cs := CollisionShape3D.new()
		cs.name = str(c[0])
		var box := BoxShape3D.new()
		box.size = _v3(c[2])
		cs.shape = box
		cs.position = _v3(c[1])
		body.add_child(cs)
	return body


func _build_audio() -> void:
	_wind_in = _wind_player("wind_inside")
	_wind_out = _wind_player("wind_outside")


func _wind_player(file: String) -> AudioStreamPlayer:
	var path := ROOT + "audio/" + file + ".wav"
	if not ResourceLoader.exists(path):
		return null
	var a := AudioStreamPlayer.new()
	a.name = file.to_pascal_case()
	a.stream = load(path)
	a.volume_db = -60.0
	if ResourceLoader.exists(AMBIENCE):
		(load(AMBIENCE) as Script).call("adopt", a)
	add_child(a)
	a.play()
	return a


# ── the balcony door ──────────────────────────────────────────────────────────

## The leaf's GLB meshes go under one `Leaf`, which slides: the game's VRSlidingDoor (hand and pointer, saved with
## the room, shared in netplay), or in the demo this script's own stand-in.
func _build_door() -> void:
	var d: Dictionary = data["door"]
	var center := _v3(d["center"])
	var leaf := Node3D.new()
	leaf.name = "Leaf"
	var meshes: Array[MeshInstance3D] = []
	for part: String in ["door_leaf", "door_glass"]:
		var mi := _model.find_child(part, true, false) as MeshInstance3D
		if mi != null:
			meshes.append(mi)
	if ResourceLoader.exists(SLIDING_DOOR):
		_door = (load(SLIDING_DOOR) as Script).new() as Node3D
		_door.set("slide_axis", _v3(d["axis"]))
		_door.set("travel", float(d["travel"]))
		_door.set("leaf_size", _v3(d["size"]))
		_door.set("handle_offset", _v3(d["handle"]) - center)
		_door.set("log_name", "chicago balcony")
	else:
		_door = Node3D.new()
		_leaf_body = AnimatableBody3D.new()
		_leaf_body.name = "LeafBody"
		_leaf_body.collision_layer = 1
		_leaf_body.collision_mask = 0
		_leaf_body.sync_to_physics = false
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = _v3(d["size"])
		cs.shape = box
		_leaf_body.add_child(cs)
		leaf.add_child(_leaf_body)
	_door.name = "BalconyDoor"
	_door.position = center
	_door.add_child(leaf)
	add_child(_door)
	_leaf = leaf
	for mi in meshes:
		var world := mi.global_transform
		mi.get_parent().remove_child(mi)
		leaf.add_child(mi)
		mi.global_transform = world
	if _door.has_signal("moved"):
		_door.connect("moved", _on_door_moved)
		print("[chicago] the balcony door is the game's sliding door")
	else:
		print("[chicago] no VRSlidingDoor here (the demo): the leaf slides on the room's own stand-in")


## The back wall's two doors are the game's own interior door (RetroXR-models rooms/door), hung in openings cut to
## its size: the entry's stands shut for good (a mesh, nothing more), the closet's is a VRDoor: its knob turns, it
## swings into the room, it is saved and shared. The demo has neither the model nor VRDoor and leaves the openings
## as the room built them: a plain slab at the entry, the closet standing open.
func _build_hinged_doors() -> void:
	if not data.has("hinged_doors"):
		return
	var hd: Dictionary = data["hinged_doors"]
	var model_path := str(hd["model"])
	if not ResourceLoader.exists(model_path):
		print("[chicago] no interior door model here (the demo): the back wall's doors stay as built")
		return
	var scene := load(model_path) as PackedScene
	var entry := scene.instantiate() as Node3D
	entry.name = "EntryDoor"
	entry.position = _v3(hd["entry"])
	add_child(entry)
	_no_shadows(entry)
	# the bathroom's, in the bedroom's back wall: shut for good too
	var bath := scene.instantiate() as Node3D
	bath.name = "BathDoor"
	bath.position = _v3(hd["bath"])
	add_child(bath)
	_no_shadows(bath)
	if not ResourceLoader.exists(HINGED_DOOR):
		return
	_hang_door("ClosetDoor", scene, _v3(hd["closet"]), 0.0, "chicago closet")
	# the model's front is its +Z: turned to face the bedroom, which it swings into, against the closet's wall
	_bed_door = _hang_door("BedroomDoor", scene, _v3(hd["bedroom"]), 90.0, "chicago bedroom")
	print("[chicago] the entry's and the bathroom's doors hang shut; the closet's and the bedroom's open")


## The game's interior door on its own hinge (a VRDoor): the opening's bottom middle, and the way it faces.
func _hang_door(node_name: String, scene: PackedScene, at: Vector3, yaw_deg: float, log_name: String) -> Node3D:
	var closet := (load(HINGED_DOOR) as Script).new() as Node3D
	closet.name = node_name
	closet.position = at
	closet.rotation.y = deg_to_rad(yaw_deg)
	closet.set("open_deg", 105.0)
	closet.set("log_name", log_name)
	closet.set("model", NodePath("Model/Door"))
	closet.set("leaf_surfaces", PackedStringArray(["Door_Leaf"]))
	closet.set("knob_surfaces", PackedStringArray(["Lockset"]))
	closet.set("leaf_hardware_surfaces", PackedStringArray(["Hinge_Leaf"]))
	closet.set("pin_surfaces", PackedStringArray(["Hinge_Pin"]))
	var model := scene.instantiate() as Node3D
	model.name = "Model"
	closet.add_child(model)
	add_child(closet)
	_no_shadows(closet)
	return closet


## The bedroom closet's two sliding leaves: each the GLB's mesh on a VRSlidingDoor of its own (the demo leaves them
## where the model stands them, shut).
func _build_bed_leaves() -> void:
	if not ResourceLoader.exists(SLIDING_DOOR):
		return
	var leaves: Dictionary = data["bedroom"]["leaves"]
	for part: String in leaves:
		var d: Dictionary = leaves[part]
		var mi := _model.find_child(part, true, false) as MeshInstance3D
		if mi == null:
			push_warning("[chicago] no %s in the model: the bedroom's closet has a leaf short" % part)
			continue
		var door := (load(SLIDING_DOOR) as Script).new() as Node3D
		door.name = "BedroomClosetLeft" if part == "bed_leaf_a" else "BedroomClosetRight"
		door.position = _v3(d["center"])
		door.set("slide_axis", _v3(d["axis"]))
		door.set("travel", float(d["travel"]))
		door.set("leaf_size", _v3(d["size"]))
		door.set("handle_offset", _v3(d["handle"]) - _v3(d["center"]))
		door.set("log_name", "chicago bedroom closet " + ("left" if part == "bed_leaf_a" else "right"))
		var leaf := Node3D.new()
		leaf.name = "Leaf"
		door.add_child(leaf)
		add_child(door)
		var world := mi.global_transform
		mi.get_parent().remove_child(mi)
		leaf.add_child(mi)
		mi.global_transform = world


## The kitchenette's cabinet doors, two drawers, fridge and freezer: each the GLB's own mesh on a VRDoor with no knob
## and no latch, or on a VRSlidingDoor with a tray behind it. Room doors, so saved and shared by their names, which are
## `Kitchen` and the mesh's. The insides are the model's, their boards in `colliders`. (The demo leaves it all shut.)
func _build_kitchen() -> void:
	var rows: Dictionary = data.get("kitchen", {})
	if not ResourceLoader.exists(SLIDING_DOOR) or not ResourceLoader.exists(HINGED_DOOR):
		return
	for part: String in rows:
		var d: Dictionary = rows[part]
		var mi := _model.find_child(part, true, false) as MeshInstance3D
		if mi == null:
			push_warning("[chicago] no %s in the model: the kitchen has a front short" % part)
			continue
		var c := _v3(d["center"])
		var s := _v3(d["size"])
		var door: Node3D
		if str(d["kind"]) == "drawer":
			door = (load(SLIDING_DOOR) as Script).new() as Node3D
			door.position = c
			door.set("slide_axis", _v3(d["axis"]))
			door.set("travel", float(d["travel"]))
			door.set("leaf_size", s)
			door.set("handle_offset", _v3(d["handle"]) - c)
			door.set("handle_box", KITCHEN_DRAWER_BOX)
			door.set("slide_seconds", 0.6)
			var inner := _v3(d["inner_size"])
			door.set("tray", AABB(_v3(d["inner_center"]) - c - inner * 0.5, inner))
		else:
			door = (load(HINGED_DOOR) as Script).new() as Node3D
			door.position = Vector3(c.x, c.y - s.y * 0.5, c.z)
			door.set("hinge_side", 1 if str(d["side"]) == "left" else 0)   # NEGATIVE_X, POSITIVE_X
			door.set("swing", 0)
			door.set("open_deg", float(d["open_deg"]))
			door.set("desktop_open_deg", float(d["open_deg"]))
			door.set("opener", 2)       # NONE
			door.set("latching", false)
			door.set("latched_at_start", false)
			door.set("width", s.x)
			door.set("height", s.y)
			door.set("thickness", s.z)
			door.set("bottom_gap", 0.0)
		door.name = "Kitchen" + part
		door.set("log_name", "chicago kitchen " + part)
		var leaf := Node3D.new()
		leaf.name = "Leaf"
		door.add_child(leaf)
		# the mesh is modeled where it stands, shut: hung before the door enters the tree, which builds its rig round it
		var at := mi.global_transform
		mi.get_parent().remove_child(mi)
		leaf.add_child(mi)
		mi.transform = (global_transform * door.transform).affine_inverse() * at
		add_child(door)
		for b: Node in door.find_children("LeafBody", "AnimatableBody3D", true, false):
			(b as AnimatableBody3D).collision_layer = KITCHEN_LAYER
	print("[chicago] the kitchen opens: %d doors and drawers" % rows.size())


## The wall between the rooms, for the desktop's lamps alone: the shell casts nothing (its shadows are baked), so what
## the player brings to one room was lit by the other's lamps. Seen by no camera; the doorway is left open in it.
func _build_divider() -> void:
	if not dynamic:
		return
	for b: Array in data["bedroom"]["divider"]:
		var mi := MeshInstance3D.new()
		mi.name = "Divider%d" % _divider.size()
		var box := BoxMesh.new()
		box.size = _v3(b[1])
		mi.mesh = box
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		add_child(mi)
		mi.position = _v3(b[0])
		_divider.append(mi)


# ── the room nobody is in ─────────────────────────────────────────────────────

func _gather_rooms() -> void:
	for part: String in LIVING_PARTS:
		_living_nodes.append(_model.find_child(part, true, false) as Node3D)
	for part: String in BED_PARTS:
		_bed_nodes.append(_model.find_child(part, true, false) as Node3D)
	for n: String in ["BalconyDoor", "EntryDoor", "ClosetDoor"]:
		_living_nodes.append(get_node_or_null(n) as Node3D)
	for part: String in data.get("kitchen", {}):
		var front := get_node_or_null("Kitchen" + part) as Node3D
		_living_nodes.append(front if front != null else _model.find_child(part, true, false) as Node3D)
	for n: String in ["BathDoor", "BedroomClosetLeft", "BedroomClosetRight"]:
		_bed_nodes.append(get_node_or_null(n) as Node3D)
	_living_nodes = _living_nodes.filter(func(n: Node3D) -> bool: return n != null)
	_bed_nodes = _bed_nodes.filter(func(n: Node3D) -> bool: return n != null)


## Which room a point of the set's frame is in: "living", "bed", or "out" (the balcony, which sees into both).
func side_of(p: Vector3) -> String:
	if p.z > _glass_z:
		return "out"
	return "bed" if p.x > _split_x else "living"


## Which rooms are drawn for an eye on `side`: [living, bed]. The two windows are in one plane, so neither room sees
## into the other through them: the door is all there is between them.
static func rooms_shown(side: String, door_open: bool) -> Array[bool]:
	return [door_open or side != "bed", door_open or side != "living"]


func _bed_door_open() -> bool:
	if _bed_door == null:
		return true         # the demo's opening stands empty
	return float(_bed_door.call("get_angle_deg")) > DOOR_SHOW_DEG or not bool(_bed_door.call("is_latched"))


## How much of a doorway a leaf at this angle leaves clear: what its edge no longer covers, seen straight on.
static func doorway_clear(degrees: float) -> float:
	return 1.0 - cos(deg_to_rad(clampf(degrees, 0.0, 90.0)))


## The bedroom's door as it moves: the light through it grows with the gap.
func _follow_bed_door() -> void:
	var clear := 1.0        # the demo's opening stands empty
	if _bed_door != null:
		clear = doorway_clear(float(_bed_door.call("get_angle_deg"))) if _bed_door_open() else 0.0
	if is_equal_approx(clear, _doorway):
		return
	var was := prop_volume_doorway()
	_doorway = clear
	_apply_spill()
	_apply_ambient()
	if prop_volume_doorway() != was:
		_refresh_volume()


## Each room's lamps on the OTHER room's shell, through the door: baked alone, added as far as the door is open.
func _apply_spill() -> void:
	var bd: Dictionary = data["bedroom"]
	for e: Array in [[SPILL_PARTS, "light", bed_on], [BAKED_BED, "bed", room_on]]:
		var level := float(bd["spill_range"][e[1]]) * _doorway if e[2] else 0.0
		for part: String in e[0]:
			(_mats[part] as ShaderMaterial).set_shader_parameter("spill", level)
	var now := _doorway > 0.0 and (room_on or bed_on)
	if now != _spilling:
		_spilling = now
		print("[chicago] light through the bedroom's door: %s" % ("none" if not now else "into the bedroom" if not bed_on
			else "into the living room" if not room_on else "both ways"))


func _update_rooms(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var side := side_of(to_local(cam.global_position)) if cam != null else "out"
	var show := rooms_shown(side, _bed_door_open())
	if side != _side:
		_side = side
		if dynamic:
			_apply_ambient()
	if show[0] != living_shown or show[1] != bed_shown:
		_show_rooms(show[0], show[1])
		return
	if living_shown and bed_shown:
		return
	_rooms_poll += delta
	if _rooms_poll >= ROOMS_POLL:
		_rooms_poll = 0.0
		_hide_things()


func _show_rooms(living: bool, bed: bool) -> void:
	living_shown = living
	bed_shown = bed
	for n in _living_nodes:
		n.visible = living
	for n in _bed_nodes:
		n.visible = bed
	_bodies.clear()
	_rooms_poll = 0.0
	var hid := _hide_things()
	_apply_lamps()
	for e: Array in [[_probe, living], [_bed_probe, bed]]:
		var probe := e[0] as ReflectionProbe
		if e[1] and bool(probe.get_meta("stale", false)):
			_recapture(probe, true)
	print("[chicago] drawn: living room %s, bedroom %s; %d things hidden" % ["yes" if living else "no", "yes" if bed else "no", hid])


## What the player has brought goes with the room it stands in, the room's switches and outlets too. A thing in
## a hand is always drawn, and one that reaches into a drawn room (a cord's far plug) is drawn whole. Only what this
## hid is shown again: something hidden for a reason of its own stays so. Returns how many are hidden.
func _hide_things() -> int:
	var room := get_parent()
	if room == null:
		return 0
	var things: Array[Node3D] = []
	for n: String in FIXTURES:
		var f := room.get_node_or_null(n) as Node3D
		if f != null:
			things.append(f)
	var outlets := room.get_node_or_null("Outlets")
	if outlets != null:
		for o in outlets.get_children():
			if o is Node3D:
				things.append(o)
	for n: Node in get_tree().get_nodes_in_group(&"spawned"):
		if n is Node3D and room.is_ancestor_of(n):
			things.append(n)
	var hidden := {}
	for t in things:
		var id := t.get_instance_id()
		var hide := not _seen(t)
		if hide and (t.visible or _hidden.has(id)):
			t.visible = false
			hidden[id] = t
		elif not hide and _hidden.has(id):
			t.visible = true
	_hidden = hidden
	return hidden.size()


func _seen(t: Node3D) -> bool:
	if living_shown and bed_shown:
		return true
	if t.has_method("is_picked_up") and bool(t.call("is_picked_up")):
		return true
	var id := t.get_instance_id()
	if not _bodies.has(id):
		_bodies[id] = t.find_children("*", "RigidBody3D", true, false)
	if _point_seen(t.global_position):
		return true
	for b: Variant in _bodies[id]:
		if is_instance_valid(b) and _point_seen((b as Node3D).global_position):
			return true
	return false


func _point_seen(at: Vector3) -> bool:
	match side_of(to_local(at)):
		"living":
			return living_shown
		"bed":
			return bed_shown
	return true


func _no_shadows(root: Node) -> void:
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _on_door_moved(fraction: float) -> void:
	door_open = clampf(fraction, 0.0, 1.0)


## The stand-in's: where the leaf should be, 0 shut .. 1 open. The game's door ignores it unless asked by name.
func set_door(fraction: float) -> void:
	_door_target = clampf(fraction, 0.0, 1.0)
	if _door != null and _door.has_method("slide_to"):
		_door.call("slide_to", _door_target)


func toggle_door() -> void:
	set_door(0.0 if _door_target > 0.5 else 1.0)


# ── the light state ───────────────────────────────────────────────────────────

## The Room gang: the ceiling cans. Also what lamp_group.gd calls.
func set_room(on: bool) -> void:
	room_on = on
	_apply_state()


## The Balcony gang: the downlight in the soffit over it.
func set_balcony(on: bool) -> void:
	balcony_on = on
	_apply_state()


## The bedroom's own switch: its three cans.
func set_bedroom(on: bool) -> void:
	bed_on = on
	_apply_state()


## By name, for the demo and the probe: off, room, balcony or both.
func set_state_name(s: String) -> void:
	var sw: Array = data["states"][s]
	room_on = bool(sw[0])
	balcony_on = bool(sw[1])
	_apply_state()


func _state_for(room: bool, balcony: bool) -> String:
	for s: String in data["states"]:
		var sw: Array = data["states"][s]
		if bool(sw[0]) == room and bool(sw[1]) == balcony:
			return s
	return str(data["default_state"])


func _apply_state() -> void:
	state = _state_for(room_on, balcony_on)
	var lm := _tex(data["lightmaps"][state])
	var lr := float(data["lightmap_range"][state])
	for part: String in BAKED:
		var m := _mats[part] as ShaderMaterial
		m.set_shader_parameter("light_tex", lm)
		m.set_shader_parameter("light_range", lr)
	var bd: Dictionary = data["bedroom"]
	var bed := "bed" if bed_on else "off"
	for part: String in BAKED_BED:
		var m := _mats[part] as ShaderMaterial
		m.set_shader_parameter("light_tex", _tex(bd["lightmaps"][bed]))
		m.set_shader_parameter("light_range", float(bd["lightmap_range"][bed]))
	_apply_spill()
	(_mats["glow_bed"] as ShaderMaterial).set_shader_parameter("level", float(bd["glow"]["on" if bed_on else "off"]))
	var sn: Dictionary = data["snow"]
	(_mats["snow"] as ShaderMaterial).set_shader_parameter("lamp", float(sn["lamp"]) if balcony_on else 0.0)
	(_mats["snow"] as ShaderMaterial).set_shader_parameter("room", float(sn["room"]) if room_on else 0.0)
	var glow: Dictionary = data["glow"]
	(_mats["glow_room"] as ShaderMaterial).set_shader_parameter("level", float(glow["glow_room"]["on" if room_on else "off"]))
	(_mats["glow_balcony"] as ShaderMaterial).set_shader_parameter("level", float(glow["glow_balcony"]["on" if balcony_on else "off"]))
	var st: Dictionary = data["storm"]
	var frost := _v3(st["frost_light"][state])
	var gl := _mats["glass"] as ShaderMaterial
	gl.set_shader_parameter("reflect_tex", _tex(data["reflect_tex"][state]))
	gl.set_shader_parameter("frost_light", frost)
	(_mats["rail_glass"] as ShaderMaterial).set_shader_parameter("frost_light", frost)
	# the bedroom's window takes its frost's light from its own lamps and the balcony's
	var bg := _mats["bed_glass"] as ShaderMaterial
	bg.set_shader_parameter("reflect_tex", _tex(bd["reflect_tex"][bed]))
	bg.set_shader_parameter("frost_light", _v3(st["frost_light"][_state_for(bed_on, balcony_on)]))
	for m in _flakes:
		m.set_shader_parameter("room_light", _v3(st["room_light"]) if room_on else Vector3.ZERO)
		m.set_shader_parameter("lamp_light", _v3(st["lamp_light"]) if balcony_on else Vector3.ZERO)
	_apply_ambient()
	_apply_lamps()
	_refresh_volume()
	_recapture(_probe, living_shown)
	_recapture(_bed_probe, bed_shown)


## On a headset the doors and the switch plate take their light from a volume built off these lights: told now, it
## changes with the walls instead of at its next look (half a second) plus a build.
func _refresh_volume() -> void:
	var vol := get_parent().get_node_or_null("RuntimePropVolume") if get_parent() != null else null
	if vol != null and vol.has_method("refresh"):
		vol.call("refresh")


## The ambient on what Godot lights: the living room's, or on a desktop the bedroom's while the player is in it. (A
## headset's comes from the prop volume, which knows both rooms at once: prop_volume_zones.)
func _apply_ambient() -> void:
	var way := _doorway if dynamic else _volume_way()
	var amb := _bed_ambient(bed_on, room_on, way) if dynamic and _side == "bed" else _living_ambient(state, bed_on, way)
	var level := maxf(maxf(amb.x, amb.y), maxf(amb.z, 0.0001))
	_env.ambient_light_color = _color([amb.x / level, amb.y / level, amb.z / level])
	_env.ambient_light_energy = level * (DESKTOP_AMBIENT if dynamic else 1.0)


## Each lamp by its switch; on a desktop a hidden room's lamps are off as well (they cast, and light nothing seen). A
## headset's stay: they are what the prop volume is built from, and cost nothing there.
func _apply_lamps() -> void:
	var on := {"room": room_on and (living_shown or not dynamic), "bed": bed_on and (bed_shown or not dynamic),
		"balcony": balcony_on, "always": true}
	for l: Light3D in _lights:
		l.visible = on[str(l.get_meta("group"))] and not ((path_traced or flat_shell) and l.has_meta("twin"))
	if dynamic and not flat_shell:
		_push_shadow_lights(BAKED, false)
		_push_shadow_lights(BAKED_BED, true)


## The shell's own copy of the lamps that are lit, for the unblocked total its shadows are a fraction of.
func _push_shadow_lights(parts: Array, bed: bool) -> void:
	var pos := PackedVector4Array()
	var dir := PackedVector4Array()
	var lum := PackedFloat32Array()
	for l: Light3D in _lights:
		if not l.has_meta("casts") or (str(l.get_meta("group")) == "bed") != bed:
			continue
		var s := l as SpotLight3D
		var fwd := -s.basis.z.normalized()
		var luma := s.light_color.r * 0.2126 + s.light_color.g * 0.7152 + s.light_color.b * 0.0722
		lum.append(luma * s.light_energy if s.visible else 0.0)
		var at := global_transform * s.position
		var way := (global_basis * fwd).normalized()
		pos.append(Vector4(at.x, at.y, at.z, 1.0 / s.spot_range))
		dir.append(Vector4(way.x, way.y, way.z, cos(deg_to_rad(s.spot_angle))))
	for part: String in parts:
		var m := _mats[part] as ShaderMaterial
		m.set_shader_parameter("light_count", lum.size())
		m.set_shader_parameter("light_pos", pos)
		m.set_shader_parameter("light_dir", dir)
		m.set_shader_parameter("light_lum", lum)


# ── what moves ────────────────────────────────────────────────────────────────

func _process(delta: float) -> void:
	_t += delta
	_update_rooms(delta)
	_follow_bed_door()
	# the wind gusts: never still, now and then half again as hard
	var gust := 0.85 + 0.22 * sin(_t * 0.13) + 0.16 * sin(_t * 0.31 + 1.7) + 0.10 * sin(_t * 0.83 + 0.4)
	var vel := _wind * gust
	_drift += vel * delta
	# kept small: the shader wraps it into each box anyway, and a float loses its fractions far from zero
	_drift = Vector3(fposmod(_drift.x, 4096.0), fposmod(_drift.y, 4096.0), fposmod(_drift.z, 4096.0))
	if _door != null and not _door.has_signal("moved"):
		door_open = move_toward(door_open, _door_target, delta * 1.4)
		var d: Dictionary = data["door"]
		var eased := door_open * door_open * (3.0 - 2.0 * door_open)
		_leaf.position = _v3(d["axis"]) * float(d["travel"]) * eased
	for m in _flakes:
		m.set_shader_parameter("drift", _drift)
		m.set_shader_parameter("vel", vel)
		m.set_shader_parameter("door_open", door_open)
	if _door_flakes == null:
		_door_flakes = _model.find_child("flakes_door", true, false) as Node3D
	if _door_flakes != null and _door_flakes.visible != (_snowfall and door_open > 0.0):
		_door_flakes.visible = not _door_flakes.visible
	for e: Array in _gusty:
		(e[0] as ShaderMaterial).set_shader_parameter("gain", float(e[1]) * clampf((gust - 0.78) * float(e[2]), 0.12, 2.0))
	_mix_wind(gust)


## The storm's voice: muffled behind the glass, the whole of it out on the balcony or through the open door.
func _mix_wind(gust: float) -> void:
	if _wind_in == null and _wind_out == null:
		return
	var out := door_open * 0.7
	var cam := get_viewport().get_camera_3d()
	if cam != null and to_local(cam.global_position).z > _glass_z:
		out = 1.0
	var swell := (gust - 0.85) * 6.0
	if _wind_out != null:
		_wind_out.volume_db = lerpf(-60.0, -9.0, pow(out, 0.5)) + swell
	if _wind_in != null:
		_wind_in.volume_db = lerpf(-17.0, -30.0, out) + swell
