## The Chicago High-Rise, the room "chicago" (RetroXR-models rooms/chicago). The real set is built (its GLB, its
## shaders, its doors); the room scene is read as text and as a packed scene, because its PlayerRig would hang a
## headless run.
##   godot --headless --path RetroXR res://Tests/chicago_room_tests.tscn [-- --only=<group>]
extends "res://Tests/test_suite.gd"

const ROOM_SCENE := "res://Scenes/ChicagoHighRiseScene.tscn"
const SET_SCENE := "res://Scenes/Objects/room/chicago_set.tscn"
const DATA := "res://imported-assets/chicago_tower/room_data.json"
const BAKED := ["floor", "wall", "ceiling", "trim", "concrete", "snow"]

var _only := ""


func _wanted(what: String) -> bool:
	return _only.is_empty() or what.begins_with(_only)


func _ready() -> void:
	suite_tag = "chicago"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.trim_prefix("--only=")
	get_tree().create_timer(120.0).timeout.connect(func() -> void:
		push_error("[chicago] TIMEOUT")
		get_tree().quit(1))
	_catalog()
	_room_scene()
	await _the_set()
	await _lit()
	await _path_traced()
	_finish()


# --- catalog/ -------------------------------------------------------------------

func _catalog() -> void:
	if not _wanted("catalog/"):
		return
	_eq(RoomCatalog.path_of("chicago"), ROOM_SCENE, "catalog/the room is in the catalog")
	_eq(RoomCatalog.title_of("chicago"), "CHICAGO HIGH-RISE", "catalog/loading title")
	_eq(RoomCatalog.menu_title_of("chicago"), "Chicago High-Rise", "catalog/menu title")
	_ok(RoomCatalog.has_slots("chicago"), "catalog/keeps slots")
	_ok(not RoomCatalog.is_mod_room("chicago"), "catalog/a shipped room, not a mod's")
	_ok(ResourceLoader.exists(ROOM_SCENE), "catalog/the scene is there")
	_ok(ResourceLoader.exists(RoomCatalog.thumbnail_of("chicago")), "catalog/its card has a picture")
	_eq(ScenePersistence.new("chicago").slot_dir(), "user://scenes/chicago", "catalog/its slots' folder")
	# the SCENE tab builds the shipped rooms' cards by hand: this one is among them, and opens its slot grid
	var view := SpawnMenuSceneView.create()
	add_child(view)
	var card: Button = null
	for c: Node in view._rooms_grid.get_children():
		for l: Node in c.find_children("*", "Label", true, false):
			if c is Button and (l as Label).text == "Chicago High-Rise":
				card = c
	_ok(card != null, "catalog/the SCENE tab has its card")
	if card != null:
		card.pressed.emit()
		_ok(view._slot_room == "chicago" and view._states_panel.visible, "catalog/the card opens the room's slot grid")
	view.queue_free()


# --- scene/ ---------------------------------------------------------------------

## A property the room scene gives one of its nodes, read off the packed scene without instancing it.
func _authored(node_name: String, prop: String) -> Variant:
	var state := (load(ROOM_SCENE) as PackedScene).get_state()
	for i in state.get_node_count():
		if state.get_node_name(i) != node_name:
			continue
		for p in state.get_node_property_count(i):
			if state.get_node_property_name(i, p) == prop:
				return state.get_node_property_value(i, p)
	return null


func _room_scene() -> void:
	if not _wanted("scene/"):
		return
	var src := FileAccess.get_file_as_string(ROOM_SCENE)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	_ok(src.contains('scene_id = "chicago"'), "scene/its root says which room it is")
	_eq(str(data.get("room_id", "")), "chicago", "scene/and so does its data")
	# A save names a plug's socket by Outlets/<name>/TopPort: the five outlets keep their names.
	for i in 5:
		_ok(src.contains('[node name="Outlet%d" parent="Outlets" instance=' % i), "scene/outlet %d keeps its name" % i)
	_ok(src.contains('group = &"chicago_room"') and src.contains('group = &"chicago_balcony"'),
		"scene/the two switch gangs drive the set's groups")
	var rig := _authored("PlayerRig", "transform") as Transform3D
	var spawn: Array = data["spawn"]
	_ok(rig.origin.distance_to(Vector3(spawn[0], spawn[1], spawn[2])) < 0.001, "scene/the player stands at the spawn")
	_ok(rig.basis.z.dot(Vector3.BACK) < -0.99, "scene/...facing the glass", str(rig.basis.z))
	var plate := _authored("SwitchPlate", "transform") as Transform3D
	_ok(absf(plate.origin.z + 3.0) < 0.001 and plate.basis.z.dot(Vector3.BACK) > 0.99, "scene/the switch plate is on the back wall, facing the room",
		str(plate.origin))


# --- set/ -----------------------------------------------------------------------

func _the_set() -> void:
	if not _wanted("set/"):
		return
	var room := Node3D.new()
	room.name = "Room"
	add_child(room)
	var set_node := (load(SET_SCENE) as PackedScene).instantiate() as Node3D
	set_node.name = "Set"
	# the Quest's way, baked and unshaded, whatever machine runs the suite (lit/ checks the desktop's)
	set_node.set("force_dynamic", "off")
	room.add_child(set_node)
	for i in 3:
		await get_tree().process_frame
	var data: Dictionary = set_node.get("data")
	_ok(not data.is_empty(), "set/it read its data")
	_ok(not bool(set_node.get("dynamic")), "set/forced off it is the baked room")
	# every surface of the room's own model on one of its shaders, every texture bound
	var bare := 0
	var unbound := 0
	var draws := 0
	for n: Node in set_node.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or set_node.get_node("EntryDoor").is_ancestor_of(mi) or set_node.get_node("ClosetDoor").is_ancestor_of(mi):
			continue
		for i in mi.mesh.get_surface_count():
			draws += 1
			var m := mi.get_surface_override_material(i) as ShaderMaterial
			if m == null or m.shader == null:
				bare += 1
				continue
			for u: Dictionary in m.shader.get_shader_uniform_list():
				if int(u["type"]) == TYPE_OBJECT and m.get_shader_parameter(u["name"]) == null:
					unbound += 1
	_eq(bare, 0, "set/every surface of the room is on its shader")
	_eq(unbound, 0, "set/every texture is bound")
	_ok(draws <= int(data["budget"]["draws"]), "set/within its draw budget", "%d of %d" % [draws, data["budget"]["draws"]])
	_eq(set_node.get_node("Colliders").get_child_count(), (data["colliders"] as Array).size(), "set/its colliders")
	# the balcony's table and chair hold what is put on them and do not stop the player (whose body skips Pickable)
	var props := set_node.get_node_or_null("PropColliders") as StaticBody3D
	_ok(props != null and props.get_child_count() == 2 and props.collision_layer == 1 << 2, "set/the table and chair are on the Pickable layer alone")
	_ok(props != null and (props.collision_layer & 1019) == 0, "set/...which the player's body (mask 1019) does not meet")
	# on a headset the props' light is a volume built over the room: it reaches the walls, where the doors and the
	# switch plate are (over the lamps alone it was a strip down the middle, and they drew dark gray)
	var reach: AABB = set_node.call("prop_volume_bounds")
	var vol := RuntimePropVolume.new()
	vol.room = room
	vol.set_process(false)
	var no_lights: Array[Light3D] = []
	room.add_child(vol)
	var built: AABB = vol.call("_room_bounds", no_lights)
	vol.queue_free()
	for at: Array in [["the switch plate", Vector3(-3.31, 1.2, -2.99)], ["the closet door", Vector3(2.3, 1.0, -3.07)],
			["the balcony's rail", Vector3(0.0, 1.0, 4.7)]]:
		_ok(reach.has_point(at[1]) and built.has_point(at[1]), "set/the props' light volume reaches %s" % at[0], str(built))
	# ...and it is told of a wall switch, and has every state the switches reach to build ahead: left to its poll
	# the doors' light trailed the walls' by up to half a second and a build
	var ahead: Array = set_node.call("prop_volume_states")
	_eq(ahead.size(), (data["states"] as Dictionary).size(), "set/a light state for the props' volume a switch state")
	var keys := {}
	for st: Dictionary in ahead:
		var on_lights: Array[Light3D] = []
		on_lights.assign(st["on"])
		keys[RuntimePropVolume._key(on_lights, st["ambient"])] = true
		_eq((st["on"] as Array).size() + (st["off"] as Array).size(), (data["lights"] as Array).size(), "set/...each naming every lamp, on or off")
	_eq(keys.size(), ahead.size(), "set/...and no two alike")
	_ok(RuntimePropVolume.new().has_method("refresh"), "set/the volume takes a switch's word at once")
	# what blends, back to front, all before anything standing in the room: the window's frost lay over the spawn menu
	var blended: Dictionary = set_node.get("_mats")
	var glass_p := (blended["glass"] as ShaderMaterial).render_priority
	var rail_p := (blended["rail_glass"] as ShaderMaterial).render_priority
	var storm_p := (blended["city_lights"] as ShaderMaterial).render_priority
	var flakes_ok := true
	for fm: ShaderMaterial in set_node.get("_flakes"):
		flakes_ok = flakes_ok and fm.render_priority == storm_p
	_ok(storm_p < rail_p and rail_p < glass_p and glass_p < 0 and flakes_ok, "set/the storm, the rail's glass, the window, all drawn before the room's own",
		"%d %d %d" % [storm_p, rail_p, glass_p])
	# the lights for what the player brings: linear in the data, sRGB Colors here
	var lamp := set_node.get_child(0)
	for n: Node in set_node.get_children():
		if n is OmniLight3D:
			lamp = n
			break
	var lamp_color := Color(float(data["lights"][0]["color"][0]), float(data["lights"][0]["color"][1]), float(data["lights"][0]["color"][2])).linear_to_srgb()
	_ok(lamp is OmniLight3D and (lamp as OmniLight3D).light_color.is_equal_approx(lamp_color), "set/a lamp's color is the data's linear color as sRGB")
	var lights := 0
	for n: Node in set_node.get_children():
		if n is Light3D:
			lights += 1
	_eq(lights, (data["lights"] as Array).size(), "set/its lights for what the player brings")
	_ok(set_node.get_node_or_null("ReflectionProbe") != null, "set/a reflection probe")

	# the switch groups: each gang's lamps, each state its own lightmap and range
	var mats: Dictionary = set_node.get("_mats")
	_eq(str(set_node.get("state")), "room", "set/it starts with the room's lamps on")
	for group: String in ["chicago_room", "chicago_balcony"]:
		_eq(get_tree().get_nodes_in_group(group).size(), 1, "set/one member in %s" % group)
	get_tree().call_group("chicago_room", "set_lit", false)
	_eq(str(set_node.get("state")), "off", "set/the room gang off: dark")
	get_tree().call_group("chicago_balcony", "set_lit", true)
	_eq(str(set_node.get("state")), "balcony", "set/the balcony gang on: its light alone")
	for s: String in data["states"]:
		set_node.call("set_state_name", s)
		var want: Texture2D = load("res://imported-assets/chicago_tower/" + str(data["lightmaps"][s]))
		var wrong := 0
		for part: String in BAKED:
			var m := mats[part] as ShaderMaterial
			if m.get_shader_parameter("light_tex") != want \
					or not is_equal_approx(float(m.get_shader_parameter("light_range")), float(data["lightmap_range"][s])):
				wrong += 1
		_eq(wrong, 0, "set/%s puts its lightmap and range on every baked surface" % s)
	_eq((set_node.get("_flakes") as Array).size(), (data["flakes"] as Dictionary).size(), "set/a material a box of flakes")

	# the balcony door: the game's sliding door, the room's own leaf, heard by the room
	var door := set_node.get_node_or_null("BalconyDoor") as VRSlidingDoor
	_ok(door != null and door.is_room_door(), "door/the balcony door is a VRSlidingDoor, a room's")
	if door != null:
		var leaf := door.get_node("Leaf") as Node3D
		_eq(leaf.find_children("*", "MeshInstance3D", true, false).size(), 2, "door/its leaf is the model's frame and glass")
		_ok(is_equal_approx(door.travel, float(data["door"]["travel"])), "door/it slides the room's travel")
		var at := leaf.global_position
		door.slide_to(1.0, false)
		for i in 20:
			await get_tree().physics_frame
		await get_tree().process_frame
		_ok(absf((leaf.global_position - at).x + door.travel) < 0.005, "door/open, the leaf stands its travel to the south",
			str(leaf.global_position - at))
		_ok(is_equal_approx(float(set_node.get("door_open")), 1.0), "door/the room hears it: door_open is 1")

	# the back wall: the entry hangs shut, the closet's door opens
	_ok(set_node.get_node("EntryDoor").find_children("*", "MeshInstance3D", true, false).size() > 0, "doors/the entry wears the game's door")
	var closet := set_node.get_node_or_null("ClosetDoor") as VRDoor
	_ok(closet != null and closet.is_room_door() and closet.is_latched(), "doors/the closet door is a VRDoor, a room's, latched")
	if closet != null:
		closet.open_to(90.0, false)
		await get_tree().process_frame
		_ok(closet.is_open(), "doors/it opens")

	# both are saved beside each other, by their paths in the room
	var recs := ScenePersistence.new()._collect_doors(room)
	var by_path := {}
	for r: Dictionary in recs:
		by_path[str(r["path"])] = r
	_ok(by_path.has("Set/BalconyDoor") and is_equal_approx(float(by_path["Set/BalconyDoor"].get("open", 0.0)), 1.0),
		"save/the balcony door is recorded open", str(by_path.keys()))
	_ok(by_path.has("Set/ClosetDoor") and float(by_path["Set/ClosetDoor"].get("deg", 0.0)) > 80.0, "save/and the closet door, swung")
	room.queue_free()
	await get_tree().process_frame


# --- lit/ -----------------------------------------------------------------------

## The desktop lights the room for real; a Quest (Android) keeps the baked, unshaded room it was measured with.
func _lit() -> void:
	if not _wanted("lit/"):
		return
	var script: GDScript = load("res://Scripts/Objects/room/chicago/chicago_set.gd")
	var consts := script.get_script_constant_map()
	var shadow_layer := int(consts["SHADOW_LAYER"])
	var rig: Array = consts["DESKTOP_RIG"]
	_ok(not bool(script.call("pick_dynamic", "", true)), "lit/Android (the Quest) stays baked")
	_ok(bool(script.call("pick_dynamic", "", false)), "lit/a desktop is lit for real")
	_ok(not bool(script.call("pick_dynamic", "off", false)) and bool(script.call("pick_dynamic", "on", true)), "lit/...unless forced")
	for mode: String in ["off", "on"]:
		var room := Node3D.new()
		room.name = "Room"
		add_child(room)
		var set_node := (load(SET_SCENE) as PackedScene).instantiate() as Node3D
		set_node.name = "Set"
		set_node.set("force_dynamic", mode)
		room.add_child(set_node)
		await get_tree().process_frame
		var mats: Dictionary = set_node.get("_mats")
		var lit := mode == "on"
		var shaders := 0
		for part: String in BAKED:
			var path := (mats[part] as ShaderMaterial).shader.resource_path
			if path.ends_with("_shadowed.gdshader") == lit:
				shaders += 1
		_eq(shaders, BAKED.size(), "lit/%s: every baked surface on the %s shader" % [mode, "shadowed" if lit else "unshaded"])
		var casting := 0
		var twins := 0
		var tagged := 0
		for n: Node in set_node.get_children():
			if n is Light3D:
				var l := n as Light3D
				if l.has_meta("twin"):
					twins += 1
					if l.light_negative and l.light_cull_mask == shadow_layer:
						tagged += 1
				elif l.shadow_enabled:
					casting += 1
		if lit:
			_eq(casting, rig.size(), "lit/on: a casting lamp where each of the bake's hangs")
			_eq(twins, rig.size(), "lit/on: each with a negative twin")
			_eq(tagged, rig.size(), "lit/on: ...that reaches the shell alone")
			var mi := set_node.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
			_ok(mi.layers & shadow_layer != 0, "lit/on: the shell is on the twins' layer")
			# the shell's copy of the lamps follows the switches: dark, no lamp counts
			set_node.call("set_state_name", "off")
			var lum: PackedFloat32Array = (mats["floor"] as ShaderMaterial).get_shader_parameter("light_lum")
			var any := 0
			for v in lum:
				any += 1 if v > 0.0 else 0
			_eq(any, 0, "lit/on: switched off, the shell counts no lamp")
			set_node.call("set_state_name", "both")
			lum = (mats["floor"] as ShaderMaterial).get_shader_parameter("light_lum")
			any = 0
			for v in lum:
				any += 1 if v > 0.0 else 0
			_eq(any, rig.size(), "lit/on: both gangs on, it counts every lamp")
		else:
			_eq(twins, 0, "lit/off: no twins")
			_eq(casting, 0, "lit/off: no light casts (the Quest's lights)")
		room.queue_free()
		await get_tree().process_frame


# --- pt/ ------------------------------------------------------------------------

## Under NVIDIA's path tracer the shell is its own albedo and the desktop's lamps light it and cast; nothing baked is
## drawn, the negative twins (a raster trick a tracer does not honour) are off, and the pictures of the outside, the
## glass and the lenses cast nothing. Switched live, both ways, as QualityManager.path_tracing_changed does.
func _path_traced() -> void:
	if not _wanted("pt/"):
		return
	var script: GDScript = load("res://Scripts/Objects/room/chicago/chicago_set.gd")
	var rig: Array = script.get_script_constant_map()["DESKTOP_RIG"]
	_ok(bool(script.call("pick_path_traced", "", true)) and not bool(script.call("pick_path_traced", "", false)),
		"pt/follows the game's Path Tracing")
	_ok(not bool(script.call("pick_path_traced", "off", true)) and bool(script.call("pick_path_traced", "on", false)),
		"pt/...unless forced")
	var room := Node3D.new()
	room.name = "Room"
	add_child(room)
	var set_node := (load(SET_SCENE) as PackedScene).instantiate() as Node3D
	set_node.name = "Set"
	set_node.set("force_dynamic", "on")
	set_node.set("force_path_traced", "on")
	room.add_child(set_node)
	await get_tree().process_frame
	_ok(bool(set_node.get("path_traced")), "pt/on: the set is path traced")
	_check_traced(set_node, rig, true)
	set_node.call("_on_path_tracing_changed", false)
	_ok(not bool(set_node.get("path_traced")), "pt/live off: back to the desktop's raster room")
	_check_traced(set_node, rig, false)
	set_node.call("_on_path_tracing_changed", true)
	_check_traced(set_node, rig, true)
	room.queue_free()
	await get_tree().process_frame
	# a baked room (the Quest's) never goes traced, whatever the game says
	room = Node3D.new()
	room.name = "Room"
	add_child(room)
	set_node = (load(SET_SCENE) as PackedScene).instantiate() as Node3D
	set_node.name = "Set"
	set_node.set("force_dynamic", "off")
	set_node.set("force_path_traced", "on")
	room.add_child(set_node)
	await get_tree().process_frame
	_ok(not bool(set_node.get("path_traced")), "pt/a baked room is never path traced")
	room.queue_free()
	await get_tree().process_frame


func _check_traced(set_node: Node3D, rig: Array, traced: bool) -> void:
	var tag := "on" if traced else "off"
	var mats: Dictionary = set_node.get("_mats")
	var right := 0
	for part: String in BAKED:
		var path := (mats[part] as ShaderMaterial).shader.resource_path.get_file()
		var want := ("pt_snow" if part == "snow" else "pt_surface") if traced \
			else ("baked_snow_shadowed" if part == "snow" else "baked_surface_shadowed")
		right += 1 if path == want + ".gdshader" else 0
	_eq(right, BAKED.size(), "pt/%s: every baked surface on its %s shader" % [tag, "traced" if traced else "shadowed"])
	_eq((mats["glow_room"] as ShaderMaterial).shader.resource_path.get_file(),
		"pt_glow.gdshader" if traced else "glow.gdshader", "pt/%s: the lenses' shader" % tag)
	set_node.call("set_state_name", "both")
	var lit_twins := 0
	var casting := 0
	for n: Node in set_node.get_children():
		if n is Light3D:
			var l := n as Light3D
			if l.has_meta("twin"):
				lit_twins += 1 if l.visible else 0
			elif l.has_meta("casts") and l.shadow_enabled and l.visible:
				casting += 1
	_eq(lit_twins, 0 if traced else rig.size(), "pt/%s: the negative twins %s" % [tag, "are off" if traced else "are back"])
	if traced:
		_eq(casting, rig.size(), "pt/on: every lamp casts, whatever the Shadows setting")
	# named here, not asked of the set: the outside's pictures, the storm, the glass and the lenses (the night's light
	# comes in through them, and a lamp sits in its lens)
	var outside := ["outside_bg", "outside_fg", "home_wall", "home_balc", "city_lights", "glass", "door_glass",
		"rail_glass", "glow_room", "glow_balcony", "flakes_door", "flakes_drift", "flakes_mid", "flakes_near"]
	var shell_casts := 0
	var outside_casts := 0
	var outside_seen := 0
	for mi: Node in set_node.find_children("*", "MeshInstance3D", true, false):
		var on := (mi as MeshInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if str(mi.name) in outside:
			outside_seen += 1
			outside_casts += 1 if on else 0
		elif str(mi.name) in ["floor", "wall", "ceiling", "trim", "concrete", "snow"]:
			shell_casts += 1 if on else 0
	_eq(outside_seen, outside.size(), "pt/%s: every outside mesh found" % tag)
	_eq(shell_casts, 6 if traced else 0, "pt/%s: the shell %s" % [tag, "casts" if traced else "casts nothing (its shadows are baked)"])
	_eq(outside_casts, 0, "pt/%s: the outside, the glass and the lenses never cast" % tag)
