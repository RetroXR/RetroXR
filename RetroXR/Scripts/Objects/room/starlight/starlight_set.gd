## The Starlight Arcade's room: everything but the player, the wall switches and the back room, so the Godot
## demo in RetroXR-models (rooms/arcade/godot_demo, which stages this script at the same res:// path) runs the
## same set the game does. It was the xenu.starlightarcade mod until it became the game's arcade (2026-12-01).
##
## It loads the tier's GLB (Quest: mobile, desktop: high), puts each material on its shader by name, and
## builds the environment, the lights that light spawned props, the reflection probe, the colliders and the
## room's sound from room_data.json, which RetroXR-models' rooms/arcade/make_scenes.py writes from the Blender build. The room shell is
## unshaded with its light baked in four states; the two wall switches pick one through the groups
## starlight_spots and starlight_house (starlight_lamp_group.gd), and set_spots/set_house do the same here.
extends Node3D

## The room's data and assets; its shaders are SHADERS. Both are copied in by make_scenes.py.
const ROOT := "res://imported-assets/starlight_arcade/"
const SHADERS := "res://Shaders/starlight/"
const BAKED := ["carpet", "wall", "ceiling", "trim", "details"]
## The render layer the room shell adds on a desktop, which only the lights' shadow twins reach (_build_lights).
## Free in the game: it uses 1 << 9 (screens), 15, 18 and 20.
const SHADOW_LAYER := 1 << 17
## The old arcade's render layer behind the STAFF ONLY door (old_arcade_backroom.gd): lit by its own lamps
## only, so none of these reach it.
const BACKROOM_LAYER := 1 << 13

## The game's Room Options (set_room_option): option -> the material it is about.
const OPTION_SURFACES := {"walls": "wall", "floor": "carpet", "ceiling": "ceiling"}
## What a coat of paint goes on here, where a surface's own texture has a pattern that would show through it (the walls'
## racing stripes) or is too dark to tint (the ceiling's black tiles): [texture, the meters one tile of it covers, 0 for
## one drawn to lie as the room's own does]. RoomOptionCatalog's `base` is its average color.
const UNDERCOAT := {
	"wall": ["res://imported-assets/chicago_tower/tex/wall.png", 2.0],
	"ceiling": ["res://imported-assets/room_finishes/ceiling_tile.jpg", 0.0],
}
## The rubber base along the foot of the walls, meters (rooms/arcade/params.py BASE_H): the walls' own texture has it
## painted in, and under a finish the shader draws it (cove.gdshaderinc).
const COVE := 0.1
## The black board the big neon sign is mounted on, a box in the trim's mesh (rooms/arcade/build_room.py build_signs,
## "main"). Under a finish it wears the walls' (_dress_sign_board).
const SIGN_BOARD := AABB(Vector3(-1.98, 1.2512, -4.5), Vector3(3.96, 1.6576, 0.025))
## pt_surface's, for the room's own surfaces.
const PT_ROUGHNESS := 0.9
## The option that switches one of room_data.json's sounds -> its name there.
const OPTION_SOUNDS := {"rain": "rain", "neon_buzz": "neon_buzz"}

## "" picks by quality: the game's ModQuality where it exists, else Android means mobile.
@export var force_tier: String = ""
## The light state to start in when nothing switches it (the demo); the game's switches set it at once.
@export var start_state: String = ""
## Whether the room's lights cast shadows: on a desktop, through the game's Shadows setting. "" decides by
## platform; "on"/"off" force it (the demo).
@export var force_shadows: String = ""

var data: Dictionary = {}
var tier := "mobile"
var shadows := false
## The game's Path Tracing is running (NVIDIA's engine fork): the shell is lit for real, not baked (_build_materials).
var path_traced := false
## The shell from its bake alone, as the Quest's: the game's Shadows are off, so its lit half could only ever find
## nothing in shadow. The lights still light what stands in the room; their twins go.
var flat_shell := false
var spots_on := true
var house_on := false
var state := "normal"

var _mats: Dictionary = {}
var _lights: Array[Light3D] = []
var _audio: Array[AudioStreamPlayer3D] = []
## The sounds the player has switched off, by name (OPTION_SOUNDS).
var _silenced: Dictionary = {}
var _env: Environment = null
var _probe: ReflectionProbe = null
var _model: Node3D = null
## The trim, once the sign's board is a surface of its own in it.
var _sign_board: MeshInstance3D = null
var _hands: Dictionary = {}
var _flicker: GeometryInstance3D = null
var _blink: GeometryInstance3D = null
var _flicker_t := 0.0
var _flicker_on := true
var _house_seq := 0
var _clock_t := 0.0


func _ready() -> void:
	add_to_group(&"room_option_listener")
	data = JSON.parse_string(FileAccess.get_file_as_string(ROOT + "room_data.json"))
	tier = _pick_tier()
	shadows = _pick_shadows()
	path_traced = _pick_path_traced()
	flat_shell = _pick_flat()
	_model = (load(ROOT + data["tiers"][tier]["glb"]) as PackedScene).instantiate()
	add_child(_model)
	_build_materials()
	_apply_materials(_model)
	_build_environment()
	_build_lights()
	_build_probe()
	_build_colliders()
	_build_audio()
	_find_animated()
	_build_doors()
	var start: String = start_state if start_state != "" else str(data["default_state"])
	var sw: Array = data["states"][start]
	spots_on = bool(sw[0])
	house_on = bool(sw[1])
	_apply_state()
	var qm := get_node_or_null("/root/QualityManager")
	if qm != null and qm.has_signal("path_tracing_changed"):
		qm.connect("path_tracing_changed", _on_path_tracing_changed)
	if force_shadows == "" and qm != null and qm.has_signal("baked_walls_changed"):
		qm.connect("baked_walls_changed", _on_baked_walls_changed)


func _pick_tier() -> String:
	if force_tier != "":
		return force_tier
	for c: Dictionary in ProjectSettings.get_global_class_list():
		if c.get("class", "") == &"ModQuality":
			var mq: GDScript = load(c["path"])
			return str(mq.call("pick", {"low": "mobile", "medium": "high", "high": "high"}))
	return "mobile" if OS.has_feature("android") else "high"


## Desktop only: a Quest keeps the unshaded shell and shadowless lights it was measured with.
func _pick_shadows() -> bool:
	if force_shadows != "":
		return force_shadows == "on"
	var qm := get_node_or_null("/root/QualityManager")
	if qm != null and qm.has_method("is_desktop"):
		return bool(qm.call("is_desktop"))
	return not OS.has_feature("android")


## Asked by name, so the set still runs in the demo (and on an engine) that has no path tracer.
func _pick_path_traced() -> bool:
	var qm := get_node_or_null("/root/QualityManager")
	return qm != null and qm.has_method("effective_path_tracing") and bool(qm.call("effective_path_tracing"))


## Whether the game wants the shell from its bake alone; a room with its shadows forced keeps them.
func _pick_flat() -> bool:
	var qm := get_node_or_null("/root/QualityManager")
	return shadows and not path_traced and force_shadows == "" and qm != null and qm.has_method("baked_walls") \
		and bool(qm.call("baked_walls"))


## Live, as the Shadows setting moves (and as the path tracer comes and goes, which this hears of first).
func _on_baked_walls_changed(on: bool) -> void:
	var want := shadows and on
	if want == flat_shell:
		return
	flat_shell = want
	if on and path_traced:
		_on_path_tracing_changed(false)
	for part: String in BAKED:
		(_mats[part] as ShaderMaterial).shader = _shader(_shell_shader())
	_apply_state()
	print("[starlight] shell on %s, its lights' twins %s" % [_shell_shader(), "off" if flat_shell or path_traced else "on"])


## Live: a material keeps its parameters and changes only its shader, the twins come and go, and the shell
## casts so the props behind it are in its shadow (the bake used to be that shadow).
func _on_path_tracing_changed(on: bool) -> void:
	if on == path_traced:
		return
	path_traced = on
	for part: String in BAKED:
		(_mats[part] as ShaderMaterial).shader = _shader(_shell_shader())
	# emissive is unshaded, which a tracer shades as paint: the neon and the lenses become real emitters.
	(_mats["emissive"] as ShaderMaterial).shader = _shader("pt_emissive" if path_traced else "emissive")
	_apply_shell_casting(_model)
	_apply_state()
	print("[starlight] path tracing %s: shell %s, %d twins %s" % ["on" if on else "off", _shell_shader(),
		_lights.filter(func(l: Light3D) -> bool: return l.has_meta("twin")).size(), "hidden" if on else "back"])


func _shell_shader() -> String:
	if path_traced:
		return "pt_surface"
	return "baked_surface_shadowed" if shadows and not flat_shell else "baked_surface"


func _apply_shell_casting(root: Node) -> void:
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if path_traced 			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _tex(rel: String) -> Texture2D:
	return load(ROOT + rel) as Texture2D


# ── materials ─────────────────────────────────────────────────────────────────

func _shader(shader_name: String) -> Shader:
	return load(SHADERS + shader_name + ".gdshader") as Shader


func _build_materials() -> void:
	var t: Dictionary = data["tiers"][tier]
	var ex: Dictionary = data["exposure"]
	var lr: float = data["light_range"]
	for part: String in BAKED:
		var m := ShaderMaterial.new()
		m.shader = _shader(_shell_shader())
		m.set_shader_parameter("albedo_tex", _tex(t["tex"][part]))
		m.set_shader_parameter("light_range", lr)
		m.set_shader_parameter("glow", float(data["glow"].get(part, 0.0)))
		m.set_shader_parameter("exposure", float(ex["baked"]))
		# pt_surface only: how bright the bake's own lamps (white, and white in the bake) shine when traced.
		m.set_shader_parameter("lamp_gain", float(data.get("pt", {}).get("lamp_gain", 0.0)))
		# and how much of its baked light it keeps: none, the tracer lights the room (the bake is the Quest's).
		m.set_shader_parameter("bake_fill", float(data.get("pt", {}).get("bake_fill", 0.0)))
		_mats[part] = m
	var em := ShaderMaterial.new()
	em.shader = _shader("pt_emissive" if path_traced else "emissive")
	em.set_shader_parameter("exposure", float(ex["emissive"]))
	_mats["emissive"] = em
	var world_to_local := Projection(global_transform.affine_inverse())
	var pr: Dictionary = data["projection"]
	for part: String in ["outside_bg", "outside_fg"]:
		var m := ShaderMaterial.new()
		m.shader = _shader("outside_projected")
		m.set_shader_parameter("pano", _tex(t[part]))
		m.set_shader_parameter("streak_tex", _tex(t["tex"]["streaks"]))
		m.set_shader_parameter("to_local", world_to_local)
		m.set_shader_parameter("proj_p", _v3(pr["p"]))
		m.set_shader_parameter("range_rad", Vector4(pr["range_rad"][0], pr["range_rad"][1], pr["range_rad"][2], pr["range_rad"][3]))
		m.set_shader_parameter("light_range", lr)
		m.set_shader_parameter("exposure", float(ex["outside"]))
		_mats[part] = m
	# the parked cars and the walkway's facades: baked, not projected, so they hold up from anywhere (path traced too)
	if t.has("outside_baked"):
		var cm := ShaderMaterial.new()
		cm.shader = _shader("outside_baked")
		cm.set_shader_parameter("baked", _tex(t["outside_baked"]))
		cm.set_shader_parameter("streak_tex", _tex(t["tex"]["streaks"]))
		cm.set_shader_parameter("to_local", world_to_local)
		cm.set_shader_parameter("proj_p", _v3(pr["p"]))
		cm.set_shader_parameter("range_rad", Vector4(pr["range_rad"][0], pr["range_rad"][1], pr["range_rad"][2], pr["range_rad"][3]))
		cm.set_shader_parameter("light_range", lr)
		cm.set_shader_parameter("exposure", float(ex["outside"]))
		_mats["outside_baked"] = cm
	var gl := ShaderMaterial.new()
	gl.shader = _shader("glass_rain")
	# Below 0, the priority of everything else that blends: at 1 the glass drew after whatever stood in the room in
	# front of it and writes no depth (the spawn menu), and its rain lay over that.
	gl.render_priority = -1
	var rf: Dictionary = data["reflect"]
	gl.set_shader_parameter("decal_tex", _tex(t["tex"]["glass"]))
	gl.set_shader_parameter("rain_tex", _tex(t["tex"]["rain"]))
	gl.set_shader_parameter("streak_tex", _tex(t["tex"]["streaks"]))
	gl.set_shader_parameter("to_local", world_to_local)
	gl.set_shader_parameter("box_min", _v3(rf["box_min"]))
	gl.set_shader_parameter("box_max", _v3(rf["box_max"]))
	gl.set_shader_parameter("reflect_q", _v3(rf["q"]))
	gl.set_shader_parameter("light_range", lr)
	gl.set_shader_parameter("exposure", float(ex["glass"]))
	_mats["glass"] = gl
	var an := ShaderMaterial.new()
	an.shader = _shader("outside_anim")
	an.set_shader_parameter("exposure", float(ex["outside"]))
	_mats["outside_anim"] = an


func _apply_materials(root: Node) -> void:
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i)
			var key := m.resource_name if m != null else ""
			if _mats.has(key):
				mi.set_surface_override_material(i, _mats[key])
			else:
				push_warning("[starlight] %s: no shader for material '%s'" % [mi.name, key])
		# the shell's light is baked, so it casts nothing (path traced it does: _apply_shell_casting); on a
		# desktop it receives the props' shadows
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if path_traced 			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if shadows:
			mi.layers |= SHADOW_LAYER


# ── environment, lights, probe, colliders, sound ──────────────────────────────

func _build_environment() -> void:
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(0.004, 0.004, 0.008)
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_BG
	# Linear: the room's shaders tonemap themselves (shaders/tonemap.gdshaderinc says why), so what reaches
	# the Environment is already display-ready and at or under 1. The props the player brings are lit by
	# Godot and see this too.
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
	for d: Dictionary in data["lights"]:
		_add_light(d, false)
		if shadows:
			_add_light(d, true)


## One of the lights that light the props (the shell's light is baked). With shadows on, the light casts (as
## far as the game's Shadows setting allows) and `twin` is its shadowless negative double, reaching only the
## shell: on the shell the two cancel except where the light is blocked, which is all baked_surface_shadowed
## draws.
func _add_light(d: Dictionary, twin: bool) -> void:
	var l: Light3D
	match str(d["type"]):
		"spot":
			var s := SpotLight3D.new()
			s.spot_range = float(d["range"])
			s.spot_angle = float(d["angle"])
			s.spot_angle_attenuation = 1.6
			l = s
		"omni":
			var o := OmniLight3D.new()
			o.omni_range = float(d["range"])
			l = o
		_:
			l = DirectionalLight3D.new()
	l.light_color = Color(d["color"][0], d["color"][1], d["color"][2])
	l.light_energy = float(d["energy"])
	l.light_specular = 0.0 if twin else 0.4
	l.shadow_enabled = shadows and not twin
	l.light_cull_mask &= ~BACKROOM_LAYER
	l.set_meta("group", d["group"])
	if twin:
		l.light_negative = true
		l.light_cull_mask = SHADOW_LAYER
		# A path tracer honours no cull mask: a negative light there darkens the whole room.
		l.set_meta("twin", true)
	else:
		l.set_meta("casts", shadows)
	# QualityManager.configure_light runs as the light enters the tree: it keeps a no_shadow light
	# shadowless, and gives a no_shadow_mobile one the player's Shadows setting
	l.add_to_group("no_shadow_mobile" if shadows and not twin else "no_shadow")
	add_child(l)
	if d.has("pos"):
		l.position = _v3(d["pos"])
	var dir := _v3(d["dir"]) if d.has("dir") else Vector3.DOWN
	var up := Vector3.FORWARD if absf(dir.normalized().dot(Vector3.UP)) > 0.95 else Vector3.UP
	l.basis = Basis.looking_at(dir, up)
	_lights.append(l)


func _build_probe() -> void:
	var p: Dictionary = data["probe"]
	_probe = ReflectionProbe.new()
	_probe.name = "ReflectionProbe"
	_probe.size = _v3(p["size"])
	_probe.position = _v3(p["center"])
	_probe.origin_offset = _v3(p["origin"]) - _v3(p["center"])
	_probe.box_projection = true
	_probe.interior = true
	_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	_probe.intensity = 0.8
	add_child(_probe)


func _build_colliders() -> void:
	var body := StaticBody3D.new()
	body.name = "Colliders"
	body.collision_layer = 1
	body.collision_mask = 0
	body.add_to_group("poster_flat")
	add_child(body)
	for c: Array in data["colliders"]:
		var cs := CollisionShape3D.new()
		cs.name = str(c[0])
		var box := BoxShape3D.new()
		box.size = _v3(c[2])
		cs.shape = box
		cs.position = _v3(c[1])
		body.add_child(cs)


func _build_audio() -> void:
	for d: Dictionary in data["audio"]:
		var a := AudioStreamPlayer3D.new()
		a.stream = load(ROOT + "audio/" + str(d["name"]) + ".wav")
		a.volume_db = float(d["db"])
		a.max_distance = float(d["range"])
		a.unit_size = 2.0
		a.position = _v3(d["pos"])
		a.set_meta("group", d["group"])
		a.set_meta("sound", str(d["name"]))
		RoomAmbience.adopt(a)
		add_child(a)
		_audio.append(a)


# ── the light state ───────────────────────────────────────────────────────────

## The Spots gang. Also what lamp_group.gd calls.
func set_spots(on: bool) -> void:
	spots_on = on
	_apply_state()


## The House gang: the fluorescents, which stutter on.
func set_house(on: bool) -> void:
	var was := house_on
	house_on = on
	_house_seq += 1
	if on and not was and is_inside_tree():
		_stutter_on(_house_seq)
	else:
		_apply_state()


## By name, for the demo and the probe: party, normal, bright or house.
func set_state_name(s: String) -> void:
	var sw: Array = data["states"][s]
	spots_on = bool(sw[0])
	house_on = bool(sw[1])
	_apply_state()


func _stutter_on(seq: int) -> void:
	# a starter's tick: on, off, on, off, on and staying on, over about half a second
	for step: Array in [[true, 0.06], [false, 0.09], [true, 0.05], [false, 0.16], [true, 0.04], [false, 0.08]]:
		if seq != _house_seq:
			return
		house_on = step[0]
		_apply_state()
		await get_tree().create_timer(step[1]).timeout
	if seq == _house_seq:
		house_on = true
		_apply_state()


func _state_for(spots: bool, house: bool) -> String:
	for s: String in data["states"]:
		var sw: Array = data["states"][s]
		if bool(sw[0]) == spots and bool(sw[1]) == house:
			return s
	return str(data["default_state"])


func _apply_state() -> void:
	state = _state_for(spots_on, house_on)
	var t: Dictionary = data["tiers"][tier]
	var lm := _tex(t["lightmaps"][state])
	for part: String in BAKED:
		(_mats[part] as ShaderMaterial).set_shader_parameter("light_tex", lm)
	var pal := PackedVector3Array()
	for c: Array in data["palette"][state]:
		pal.append(Vector3(c[0], c[1], c[2]))
	var em := _mats["emissive"] as ShaderMaterial
	em.set_shader_parameter("palette", pal)
	# pt_emissive's copy, one uniform a slot: a path tracer does not fill uniform arrays.
	for i in pal.size():
		em.set_shader_parameter("palette%d" % i, pal[i])
	var gl := _mats["glass"] as ShaderMaterial
	gl.set_shader_parameter("reflect_tex", _tex(t["reflect"][state]))
	gl.set_shader_parameter("decal_light", float(data["decal_light"][state]))
	var amb: Array = data["ambient"][state]
	_env.ambient_light_color = Color(amb[0][0], amb[0][1], amb[0][2])
	_env.ambient_light_energy = float(amb[1])
	var on := {"spots": spots_on, "house": house_on, "always": true}
	for l: Light3D in _lights:
		l.visible = on[str(l.get_meta("group"))] and not ((path_traced or flat_shell) and l.has_meta("twin"))
	for a: AudioStreamPlayer3D in _audio:
		var want: bool = on[str(a.get_meta("group"))] and not _silenced.has(str(a.get_meta("sound")))
		if want and not a.playing:
			a.play()
		elif not want and a.playing:
			a.stop()
	if shadows and not flat_shell:
		_push_shadow_lights()
	_recapture()


## The probe is UPDATE_ONCE, and toggling the mode asks for one more capture.
func _recapture() -> void:
	if _probe != null:
		_probe.update_mode = ReflectionProbe.UPDATE_ALWAYS
		_probe.set_deferred("update_mode", ReflectionProbe.UPDATE_ONCE)


## baked_surface_shadowed's own copy of the lit lights, for the unblocked total it divides the shadows by.
func _push_shadow_lights() -> void:
	var pos := PackedVector4Array()
	var dir := PackedVector4Array()
	var lum := PackedFloat32Array()
	for l: Light3D in _lights:
		if not l.has_meta("casts"):
			continue
		var fwd := -l.global_basis.z.normalized()
		var luma := l.light_color.r * 0.2126 + l.light_color.g * 0.7152 + l.light_color.b * 0.0722
		lum.append(luma * l.light_energy if l.visible else 0.0)
		if l is SpotLight3D:
			var s := l as SpotLight3D
			pos.append(Vector4(s.global_position.x, s.global_position.y, s.global_position.z, 1.0 / s.spot_range))
			dir.append(Vector4(fwd.x, fwd.y, fwd.z, cos(deg_to_rad(s.spot_angle))))
		elif l is OmniLight3D:
			var o := l as OmniLight3D
			pos.append(Vector4(o.global_position.x, o.global_position.y, o.global_position.z, 1.0 / o.omni_range))
			dir.append(Vector4(fwd.x, fwd.y, fwd.z, -2.0))
		else:
			pos.append(Vector4.ZERO)
			dir.append(Vector4(fwd.x, fwd.y, fwd.z, -2.0))
	for part: String in BAKED:
		var m := _mats[part] as ShaderMaterial
		m.set_shader_parameter("light_count", lum.size())
		m.set_shader_parameter("light_pos", pos)
		m.set_shader_parameter("light_dir", dir)
		m.set_shader_parameter("light_lum", lum)


# ── the player's changes ──────────────────────────────────────────────────────

## What the player has changed about the room (the game's RoomOptions, by its group and this method's name; the demo has
## none). `finish` is a surface's: {tint, texture, tile, glow, roughness, ...}, {} for the room's own. The materials are
## this visit's own, so nothing has to be copied. The light in the bake, and the room in the storefront glass's
## reflection, stay those of the surfaces it was baked with.
func set_room_option(id: String, value: Variant, finish: Dictionary) -> void:
	if OPTION_SOUNDS.has(id):
		if bool(value):
			_silenced.erase(OPTION_SOUNDS[id])
		else:
			_silenced[OPTION_SOUNDS[id]] = true
		if id == "rain":
			_set_rain(bool(value))
		_apply_state()
	elif OPTION_SURFACES.has(id):
		_dress(str(OPTION_SURFACES[id]), finish)
		# what shines in the room shows its new walls
		_recapture()


## The lot is as wet as it was baked; what falls on it, and what is on the glass, stops.
func _set_rain(on: bool) -> void:
	for part: String in ["glass", "outside_bg", "outside_fg", "outside_baked"]:
		if _mats.has(part):
			# null: back to the shader's own
			(_mats[part] as ShaderMaterial).set_shader_parameter("rain", null if on else 0.0)


func _dress(part: String, finish: Dictionary) -> void:
	var m := _mats[part] as ShaderMaterial
	var own := finish.is_empty()
	var texture := finish.get("texture") as Texture2D
	var tile: Vector2 = finish.get("tile", Vector2.ZERO)
	if texture == null and not own and UNDERCOAT.has(part):
		texture = load(UNDERCOAT[part][0]) as Texture2D
		tile = Vector2.ONE * float(UNDERCOAT[part][1])
	elif texture == null:
		texture = _tex(data["tiers"][tier]["tex"][part])
		tile = Vector2.ZERO
	m.set_shader_parameter("albedo_tex", texture)
	m.set_shader_parameter("finish_tile", tile)
	m.set_shader_parameter("tint", finish.get("tint", Color.WHITE))
	m.set_shader_parameter("cove", COVE if part == "wall" and not own else 0.0)
	# A texture's alpha is what glows under the blacklights only where it was drawn as that. Any other's is 1 all over.
	m.set_shader_parameter("glow", float(data["glow"].get(part, 0.0)) if own or finish.get("glow", false) else 0.0)
	# pt_surface only
	m.set_shader_parameter("roughness", PT_ROUGHNESS if own else float(finish["roughness"]))
	if part == "wall":
		_dress_sign_board(not own)


## A finish goes over the big sign's board with the rest of the wall: it is laid by place, so the pattern runs on across
## it, and the board has the neon's glow in its own part of the lightmap. The room's own walls leave it black.
func _dress_sign_board(papered: bool) -> void:
	if _sign_board == null and papered:
		_split_sign_board()
	if _sign_board != null:
		_sign_board.set_surface_override_material(1, _mats["wall" if papered else "trim"])


## Take the board's triangles out of the trim into a second surface. Only once a finish asks for it: the room's own
## walls need no second draw.
func _split_sign_board() -> void:
	var trim := _model.find_child("trim", true, false) as MeshInstance3D
	if trim == null:
		push_warning("[starlight] no trim mesh: the sign's board stays black")
		return
	var arrays := trim.mesh.surface_get_arrays(0)
	var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var box := SIGN_BOARD.grow(0.002)
	var rest := PackedInt32Array()
	var board := PackedInt32Array()
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for t in range(0, index.size(), 3):
		var tri := index.slice(t, t + 3)
		if box.has_point(at[tri[0]]) and box.has_point(at[tri[1]]) and box.has_point(at[tri[2]]):
			board.append_array(tri)
		else:
			rest.append_array(tri)
	if board.is_empty():
		push_warning("[starlight] the sign's board is not where SIGN_BOARD says: it stays black")
		return
	var mesh := ArrayMesh.new()
	for part: PackedInt32Array in [rest, board]:
		arrays[Mesh.ARRAY_INDEX] = part
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	trim.mesh = mesh
	trim.set_surface_override_material(0, _mats["trim"])
	_sign_board = trim
	print("[starlight] the sign's board is a surface of its own: %d of the trim's %d triangles" % [board.size() / 3, index.size() / 3])


# ── what moves ────────────────────────────────────────────────────────────────

func _find_animated() -> void:
	for n: String in ["clock_hour", "clock_minute"]:
		var node := _model.find_child(n, true, false) as Node3D
		if node != null:
			_hands[n] = [node, node.basis]
	_flicker = _model.find_child("anim_flicker", true, false) as GeometryInstance3D
	_blink = _model.find_child("anim_blink", true, false) as GeometryInstance3D


func _process(delta: float) -> void:
	_clock_t -= delta
	if _clock_t <= 0.0:
		_clock_t = 1.0
		_set_clock()
	if _flicker != null:
		_flicker_t -= delta
		if _flicker_t <= 0.0:
			# a failing transformer: mostly lit, then a burst of stutter
			_flicker_on = not _flicker_on if randf() < 0.55 else _flicker_on
			_flicker_t = randf_range(0.03, 0.12) if randf() < 0.7 else randf_range(0.8, 3.5)
			_flicker.set_instance_shader_parameter("lit", 1.0 if _flicker_on else 0.08)
	if _blink != null:
		var on := fmod(Time.get_ticks_msec() / 1000.0, 1.6) < 1.0
		_blink.set_instance_shader_parameter("lit", 1.0 if on else 0.0)


func _set_clock() -> void:
	if _hands.is_empty():
		return
	var t := Time.get_time_dict_from_system()
	var minute := float(t["minute"]) + float(t["second"]) / 60.0
	var hour := fmod(float(t["hour"]), 12.0) + minute / 60.0
	var axis := _v3(data["clock"]["normal"]).normalized()
	for n: String in _hands:
		var a: float = (hour / 12.0 if n == "clock_hour" else minute / 60.0) * TAU
		var node: Node3D = _hands[n][0]
		node.basis = Basis(axis, -a) * (_hands[n][1] as Basis)       # clockwise, seen from the front


static func _v3(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


# ── the doors ─────────────────────────────────────────────────────────────────

## The game's door, looked up by path: the demo has no game scripts, and a game older than the crash bar
## has a VRDoor without one. Either way the leaves stay where the GLB stands them, shut.
const VR_DOOR := "res://Scripts/Objects/room/vr_door.gd"


## The doors open, on the game's VRDoor:
##   • the STAFF ONLY door: a crash bar pushed in lets the latch go, the same push swings the leaf out into the
##     dark (held at data.back_door.open_deg by the void's colliders anyway), and a closer brings it back shut;
##   • the front double door: two PUSH leaves, no latch, a closer each, pushed out from inside by their bars.
## The GLB's own meshes become each door's `Leaf` and `Bar` BEFORE it is built, so it makes no stand-ins (every
## mesh here has to be on the room's shaders) and they keep their baked look.
func _build_doors() -> void:
	if not ResourceLoader.exists(VR_DOOR):
		print("[Starlight] the game has no VRDoor: the doors stay shut")
		return
	var script := load(VR_DOOR) as Script
	var props := {}
	for prop: Dictionary in script.get_script_property_list():
		props[prop["name"]] = true
	if not props.has("opener") or not props.has("latching"):
		print("[Starlight] this game's VRDoor has no crash bar or push doors: the doors stay shut")
		return
	if data.has("back_door"):
		var bd: Dictionary = data["back_door"]
		_make_door(script, "ExitDoor", bd, -1, -1, true,
			["exit_door_leaf"], "exit_door_bar", 0.025, "starlight exit")
	if data.has("front_doors"):
		var i := 0
		for fd: Dictionary in data["front_doors"]:
			_make_door(script, "FrontDoor%d" % i, fd, int(fd["hinge"]), 1, false,
				fd["parts"], "front_door_%d_bar" % i, 0.006, "starlight front %d" % i)
			i += 1


## One door: `rec` is room_data's (base, size [w, h, t], bar, bar_size, open_deg), `hinge` the jamb it hangs on
## along x (-1 / +1), `swing` the way it opens along z (-1 / +1). The leaf's GLB parts are gathered under a `Leaf`.
func _make_door(script: Script, door_name: String, rec: Dictionary, hinge: int, swing: int, latching: bool,
		parts: Array, bar_node: String, bar_travel: float, log_name: String) -> void:
	var meshes: Array[MeshInstance3D] = []
	for part: Variant in parts:
		var mi := _model.find_child(str(part), true, false) as MeshInstance3D
		if mi != null:
			meshes.append(mi)
	var bar := _model.find_child(bar_node, true, false) as MeshInstance3D
	if meshes.is_empty() or bar == null:
		push_warning("[Starlight] %s: no leaf (%d of %d parts) or no bar in this build" % [door_name, meshes.size(), parts.size()])
		return
	var size: Array = rec["size"]
	var bar_size: Array = rec["bar_size"]
	var base := Vector3(rec["base"][0], rec["base"][1], rec["base"][2])
	var bar_at := Vector3(rec["bar"][0], rec["bar"][1], rec["bar"][2])
	var door := script.new() as Node3D
	door.name = door_name
	door.position = base
	door.set("hinge_side", 0 if hinge > 0 else 1)               # VRDoor.HingeSide
	door.set("swing", 0 if swing > 0 else 1)                    # VRDoor.Swing
	door.set("opener", 1)                                       # VRDoor.Opener.PUSH_BAR
	door.set("latching", latching)
	door.set("latched_at_start", latching)
	door.set("self_closing", true)
	door.set("open_deg", float(rec["open_deg"]))
	door.set("width", float(size[0]))
	door.set("height", float(size[1]))
	door.set("thickness", float(size[2]))
	door.set("bottom_gap", 0.0)
	door.set("leaf_center_z", 0.0)
	door.set("bar_height", bar_at.y - base.y)
	door.set("bar_length", float(bar_size[0]))
	door.set("bar_section", Vector2(float(bar_size[1]), float(bar_size[2])))
	door.set("bar_standoff", absf(bar_at.z - base.z) - float(size[2]) * 0.5)
	door.set("bar_travel", bar_travel)
	door.set("log_name", log_name)
	var to_door := (global_transform * Transform3D(Basis(), base)).affine_inverse()
	var leaf := Node3D.new()
	leaf.name = "Leaf"
	door.add_child(leaf)
	for mi in meshes:
		var world := mi.global_transform
		mi.get_parent().remove_child(mi)
		leaf.add_child(mi)
		mi.transform = to_door * world
	var bar_world := bar.global_transform
	bar.get_parent().remove_child(bar)
	bar.name = "Bar"
	door.add_child(bar)
	bar.transform = to_door * bar_world
	add_child(door)
	print("[Starlight] %s opens: %s, %.0f deg, a closer" % [door_name,
		"a crash bar" if latching else "a push bar, no latch", float(rec["open_deg"])])
