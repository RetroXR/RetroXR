## The Chicago High-Rise, the room "chicago" (RetroXR-models rooms/chicago). The real set is built (its GLB, its
## shaders, its doors); the room scene is read as text and as a packed scene, because its PlayerRig would hang a
## headless run.
##   godot --headless --path RetroXR res://Tests/chicago_room_tests.tscn [-- --only=<group>]
extends "res://Tests/test_suite.gd"

const ROOM_SCENE := "res://Scenes/ChicagoHighRiseScene.tscn"
const SET_SCENE := "res://Scenes/Objects/room/chicago_set.tscn"
const DATA := "res://imported-assets/chicago_tower/room_data.json"
const BAKED := ["floor", "wall", "ceiling", "trim", "concrete", "kitchen", "snow"]
const BAKED_BED := ["bed_floor", "bed_wall", "bed_ceiling", "bed_trim"]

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
	await _options()
	await _rooms()
	await _doorway()
	await _night()
	await _kitchen()
	await _lit()
	await _flat()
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
	# A save names a plug's socket by Outlets/<name>/TopPort: the outlets keep their names.
	for i in 7:
		_ok(src.contains('[node name="Outlet%d" parent="Outlets" instance=' % i), "scene/outlet %d keeps its name" % i)
	_ok(src.contains('group = &"chicago_room"') and src.contains('group = &"chicago_balcony"'),
		"scene/the two switch gangs drive the set's groups")
	_ok(src.contains('group = &"chicago_bedroom"') and src.contains('parent="BedroomSwitch"'), "scene/the bedroom has a switch of its own")
	var bs := _authored("BedroomSwitch", "transform") as Transform3D
	_ok(bs.basis.z.dot(Vector3.RIGHT) > 0.99 and bs.origin.x > float(data["bedroom"]["split_x"]), "scene/...on the bedroom's side of the wall, facing into it", str(bs))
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
	var shell_mats: Dictionary = set_node.get("_mats")
	var counts := func(part: String, at: Vector3) -> bool:
		var plane: Vector4 = (shell_mats[part] as ShaderMaterial).get_shader_parameter("glow_side")
		var p := set_node.to_global(at)
		return Vector3(plane.x, plane.y, plane.z).dot(p) >= plane.w
	var living := Vector3(0.0, 1.0, 0.0)
	var bedroom := Vector3(5.65, 1.0, 0.0)
	_ok(counts.call("wall", living) and not counts.call("wall", bedroom), "set/a screen in the living room lights its walls, one in the bedroom does not")
	_ok(counts.call("bed_wall", bedroom) and not counts.call("bed_wall", living), "set/and the other way about")
	# every surface of the room's own model on one of its shaders, every texture bound
	var bare := 0
	var unbound := 0
	var draws := 0
	for n: Node in set_node.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or ["EntryDoor", "ClosetDoor", "BathDoor", "BedroomDoor"].any(func(d: String) -> bool:
				return set_node.get_node(d).is_ancestor_of(mi)):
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
			["the balcony's rail", Vector3(0.0, 1.0, 4.7)], ["the bathroom's door", Vector3(6.75, 1.0, -1.55)]]:
		_ok(reach.has_point(at[1]) and built.has_point(at[1]), "set/the props' light volume reaches %s" % at[0], str(built))
	# ...and it is told of a wall switch, and has every state the switches reach to build ahead: left to its poll
	# the doors' light trailed the walls' by up to half a second and a build
	var ahead: Array = set_node.call("prop_volume_states")
	# ...and each again with the bedroom's door open, but the two with both rooms dark (nothing comes through it)
	_eq(ahead.size(), 4 * (data["states"] as Dictionary).size() - 2, "set/a light state for the props' volume a switch state, the bedroom's and its door's with it")
	_ok(not bool(ahead[-1]["doorway"]) and bool(ahead[0]["doorway"]), "set/...the door shut built first (the last of them)")
	var keys := {}
	for st: Dictionary in ahead:
		var on_lights: Array[Light3D] = []
		on_lights.assign(st["on"])
		keys[RuntimePropVolume._key(on_lights, st["ambient"], st["zones"], st["doorway"])] = true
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
	for group: String in ["chicago_room", "chicago_balcony", "chicago_bedroom"]:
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


## A thing in a hand, as far as the set asks.
class HeldThing extends Node3D:
	func is_picked_up() -> bool:
		return true


# --- rooms/ ---------------------------------------------------------------------

## With the door between them shut, the room the player is not in is not drawn, nor what stands in it.
## What the player can change here (RoomOptionCatalog "chicago"), on the real set: it puts the finishes on itself.
func _options() -> void:
	if not _wanted("options/"):
		return
	var room := Node3D.new()
	add_child(room)
	var set_node := (load(SET_SCENE) as PackedScene).instantiate() as Node3D
	set_node.name = "Set"
	set_node.set("force_dynamic", "off")
	room.add_child(set_node)
	for i in 3:
		await get_tree().process_frame
	var mats: Dictionary = set_node.get("_mats")
	var surfaces: Array = []
	for r: Dictionary in RoomOptionCatalog.rows_for("chicago"):
		if r["type"] == "surface":
			surfaces.append(r["id"])
	_eq(surfaces, (set_node.get("OPTION_SURFACES") as Dictionary).keys(), "options/the set acts on each surface the room lists")
	var tex := func(part: String) -> Texture2D: return (mats[part] as ShaderMaterial).get_shader_parameter("albedo_tex")
	var own := {}
	for part: String in ["wall", "floor", "ceiling", "bed_wall", "bed_floor", "bed_ceiling"]:
		own[part] = tex.call(part)
	var options := RoomOptions.ensure(room, "chicago")
	options.pick("bed_walls", "paper_stripes")
	_eq(tex.call("bed_wall"), RoomFinishes.fit("paper_stripes", Color.WHITE)["texture"], "options/the bedroom's walls are papered")
	_eq(tex.call("wall"), own["wall"], "options/and the living room's are not")
	var tile: Vector2 = (mats["bed_wall"] as ShaderMaterial).get_shader_parameter("finish_tile")
	_ok(tile.is_equal_approx(Vector2.ONE * 0.6), "options/at the paper's own size", str(tile))
	options.pick("living_walls", "paint_forest")
	_ok(tex.call("wall") == own["wall"] and (mats["wall"] as ShaderMaterial).get_shader_parameter("tint")
		== RoomFinishes.fit("paint_forest", Color(0.865, 0.854, 0.832))["tint"], "options/paint is over the room's own wall")
	_eq((mats["wall"] as ShaderMaterial).get_shader_parameter("finish_tile"), Vector2.ZERO, "options/which lies as it did")
	options.pick("living_floor", "boards_walnut")
	var flakes := (set_node.get("_model") as Node).find_children("flakes_*", "", true, false)
	# The ones that blow in at the balcony door are black while it is shut, and stood in front of a TV as black streaks.
	var blown := (set_node.get("_model") as Node).find_child("flakes_door", true, false) as Node3D
	for opened: float in [0.0, 0.4, 0.0]:
		set_node.set("door_open", opened)
		set_node.set("_door_target", opened)
		set_node.call("_process", 0.0)
		_ok(blown != null and blown.visible == (opened > 0.0), "options/flakes blow in only at an open door (%.1f)" % opened)
	options.pick("snowfall", false)
	_ok(flakes.size() == 4 and flakes.all(func(n: Node) -> bool: return not (n as Node3D).visible), "options/no snow falls", str(flakes.size()))
	var deaf: Array = []
	for part: String in own:
		for u: String in ["tint", "finish_tile"]:
			if not (mats[part] as ShaderMaterial).shader.get_shader_uniform_list().any(func(d: Dictionary) -> bool: return d["name"] == u):
				deaf.append([part, u])
	_eq(deaf, [], "options/the shader of every surface draws them")
	options.reset()
	for part: String in own:
		var m := mats[part] as ShaderMaterial
		# null: nobody has touched it, and the shader's default is the room's own.
		_ok(m.get_shader_parameter("albedo_tex") == own[part] and m.get_shader_parameter("tint") in [null, Color.WHITE]
			and m.get_shader_parameter("finish_tile") in [null, Vector2.ZERO], "options/%s is the room's own again" % part)
	_ok(flakes.all(func(n: Node) -> bool: return (n as Node3D).visible == (n != blown)), "options/and it snows, outside")
	room.queue_free()
	await get_tree().process_frame


func _rooms() -> void:
	if not _wanted("rooms/"):
		return
	var script: GDScript = load("res://Scripts/Objects/room/chicago/chicago_set.gd")
	for c: Array in [["living", false, [true, false]], ["bed", false, [false, true]], ["out", false, [true, true]],
			["living", true, [true, true]], ["bed", true, [true, true]]]:
		_eq(Array(script.call("rooms_shown", c[0], c[1])), c[2], "rooms/eye %s, door %s" % [c[0], "open" if c[1] else "shut"])
	var room := Node3D.new()
	room.name = "Room"
	add_child(room)
	var set_node := (load(SET_SCENE) as PackedScene).instantiate() as Node3D
	set_node.name = "Set"
	set_node.set("force_dynamic", "on")
	room.add_child(set_node)
	var cam := Camera3D.new()
	room.add_child(cam)
	cam.make_current()
	# what the player brought: one thing a room, one on the balcony, one hidden for a reason of its own, and a cord
	# lying in the bedroom with its plug in the living room; and the room scene's own bedroom switch
	var things := {}
	for t: Array in [["sofa", Vector3(0, 0, 0)], ["bed", Vector3(6, 0, -0.5)], ["snowman", Vector3(6, 0, 4)],
			["secret", Vector3(6, 0, 0)], ["cord", Vector3(5, 0, 0)]]:
		var n := Node3D.new()
		n.name = t[0]
		n.add_to_group("spawned")
		room.add_child(n)
		n.position = t[1]
		things[t[0]] = n
	(things["secret"] as Node3D).visible = false
	var held := HeldThing.new()
	held.add_to_group("spawned")
	room.add_child(held)
	held.position = Vector3(6, 0, 0.5)
	things["held"] = held
	var plug := RigidBody3D.new()
	plug.freeze = true
	(things["cord"] as Node3D).add_child(plug)
	plug.global_position = Vector3(1, 0, 0)
	var sw := Node3D.new()
	sw.name = "BedroomSwitch"
	room.add_child(sw)
	sw.position = Vector3(3.75, 1.2, -0.1)
	cam.position = Vector3(0, 1.5, 0)
	await get_tree().process_frame
	await get_tree().process_frame
	var shown := func(n: String) -> bool: return (things[n] as Node3D).visible
	var part := func(n: String) -> bool: return (set_node.find_child(n, true, false) as Node3D).is_visible_in_tree()
	var door := set_node.get_node_or_null("BedroomDoor") as VRDoor
	_ok(door != null and door.is_room_door() and door.is_latched(), "rooms/the bedroom has a door, a room's, latched")
	for n: String in ["BedroomClosetLeft", "BedroomClosetRight"]:
		_ok(set_node.get_node_or_null(n) is VRSlidingDoor, "rooms/%s slides" % n)
	_ok(part.call("floor") and not part.call("bed_floor") and not part.call("bed_glass") and not part.call("BathDoor")
		and not part.call("bed_leaf_a"), "rooms/in the living room, door shut: the bedroom is not drawn")
	_ok(part.call("KitchenFridgeDoor") and part.call("kitchen"), "rooms/...the kitchen is")
	_ok(part.call("concrete") and part.call("outside_bg") and door.is_visible_in_tree(), "rooms/...the balcony, the city and the door are")
	_ok(shown.call("sofa") and not shown.call("bed") and not sw.visible, "rooms/...and what stands in the bedroom went with it, its switch too")
	_ok(shown.call("snowman"), "rooms/what is on the balcony is drawn")
	_ok(shown.call("cord"), "rooms/a cord with an end in this room is drawn")
	_ok(shown.call("held"), "rooms/a thing in a hand is drawn, wherever its origin is")
	var lit := {}
	for n: Node in set_node.get_children():
		if n is SpotLight3D and (n as Light3D).visible:
			lit[str(n.get_meta("group"))] = true
	_ok(lit.has("room") and not lit.has("bed"), "rooms/the hidden room's lamps are off", str(lit.keys()))
	_eq(_holes_by_the_door(set_node, -1.0), 0, "rooms/no gap in the living room's floor at the shut door")
	# carried through: put down in the bedroom since, it goes at the next look
	(things["sofa"] as Node3D).position = Vector3(6, 0, 1)
	set_node.call("_hide_things")
	_ok(not shown.call("sofa"), "rooms/a thing moved into the hidden room is hidden")
	(things["sofa"] as Node3D).position = Vector3.ZERO
	set_node.call("_hide_things")
	_ok(shown.call("sofa"), "rooms/...and shown again back in this one")
	door.open_to(40.0, false)
	for i in 3:
		await get_tree().process_frame
	_ok(part.call("bed_floor") and part.call("floor") and shown.call("bed") and sw.visible, "rooms/the door open: both are drawn")
	_ok(not shown.call("secret"), "rooms/what was hidden for its own reason stays hidden")
	# into the bedroom, and the leaf against the closet's wall, not the glass's
	var tip := door.global_transform.affine_inverse() * Vector3(4.3, 1.0, -1.0)
	_ok(tip.z > 0.0, "rooms/the door's swing side is the bedroom's", str(tip))
	door.close(false)
	cam.position = Vector3(6, 1.5, 0)
	for i in 3:
		await get_tree().process_frame
	_ok(part.call("bed_floor") and not part.call("floor") and not part.call("glass") and not part.call("EntryDoor")
		and not part.call("KitchenFridgeDoor") and not part.call("KitchenDrawerLeft")
		and shown.call("bed") and not shown.call("sofa"), "rooms/in the bedroom, door shut: the living room is not drawn")
	_eq(_holes_by_the_door(set_node, 1.0), 0, "rooms/no gap in the bedroom's floor at the shut door")
	var env: Environment = set_node.get("_env")
	var amb := env.ambient_light_energy
	get_tree().call_group("chicago_bedroom", "set_lit", false)
	_ok(env.ambient_light_energy < amb * 0.5, "rooms/its switch darkens what stands in it", "%.3f -> %.3f" % [amb, env.ambient_light_energy])
	var data: Dictionary = set_node.get("data")
	var mats: Dictionary = set_node.get("_mats")
	_eq((mats["bed_floor"] as ShaderMaterial).get_shader_parameter("light_tex"), load("res://imported-assets/chicago_tower/lightmaps/bed_off.png"), "rooms/...and its walls")
	_eq(str(set_node.get("state")), str(data["default_state"]), "rooms/...and leaves the living room's lamps alone")
	cam.position = Vector3(3, 1.5, 4)
	for i in 3:
		await get_tree().process_frame
	_ok(part.call("bed_floor") and part.call("floor"), "rooms/on the balcony both are drawn")
	# a headset's props: a lamp stops at the wall, and each room has its own ambient
	var lamp := OmniLight3D.new()
	lamp.omni_range = 20.0
	lamp.set_meta("prop_box", AABB(Vector3(-50, -50, -50), Vector3(50, 100, 100)))
	room.add_child(lamp)
	var lamps: Array[Light3D] = [lamp]
	var out := RuntimePropVolume.compute(RuntimePropVolume._snapshot(lamps), AABB(Vector3(-1, 0, 0), Vector3(2, 1, 1)), Vector3i(2, 1, 1),
		Vector3(0.1, 0.1, 0.1), [{"box": AABB(Vector3(0, -5, -5), Vector3(10, 10, 10)), "ambient": Vector3(0.3, 0.3, 0.3)}])
	var irr: PackedByteArray = out[0]
	_ok(irr.decode_half(0) > 0.3 and absf(irr.decode_half(8) - 0.3) < 0.01, "rooms/the props' volume: a lamp stops at the wall, the ambient is the room's",
		"%.2f %.2f" % [irr.decode_half(0), irr.decode_half(8)])
	room.queue_free()
	await get_tree().process_frame


## Looks down at the floor by the shut bedroom door from `side` (-1 the living room, 1 the bedroom), standing and
## crouched, and counts the looks that meet nothing drawn: through each of those the player sees the city, 37 floors
## down. The leaf clears the floor by 13 mm, so a low look goes on under it.
func _holes_by_the_door(set_node: Node3D, side: float) -> int:
	var door := set_node.get_node("BedroomDoor") as Node3D
	var solid: Array = []
	for n: Node in set_node.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.is_visible_in_tree() and mi.mesh != null and (door.is_ancestor_of(mi) or mi.name in ["floor", "wall", "trim", "bed_floor", "bed_wall", "bed_trim"]):
			solid.append([mi.global_transform.affine_inverse(), mi.mesh.generate_triangle_mesh()])
	_ok(solid.size() >= 4, "rooms/...the floor, the walls and the door are there to look at", str(solid.size()))
	var at := door.global_position
	var holes := 0
	for eye: Vector3 in [Vector3(side * 0.6, 1.6, 0.0), Vector3(side * 1.2, 0.3, 0.1)]:
		for i in 85:
			var to := Vector3(side * (0.12 - 0.005 * i), 0.0, 0.03)
			var from := at + eye
			var end := from + (at + to - from) * 1.2
			var met := false
			for m: Array in solid:
				var inv: Transform3D = m[0]
				if not (m[1] as TriangleMesh).intersect_segment(inv * from, inv * end).is_empty():
					met = true
					break
			if not met:
				holes += 1
	return holes


# --- doorway/ -------------------------------------------------------------------

## Counts what the set tells a headset's props.
class VolumeStub extends Node:
	var told := 0
	func refresh() -> void:
		told += 1


## The light through the bedroom's open door: each room's lamps on the other room's shell, as far as the door is open,
## and on what stands there.
func _doorway() -> void:
	if not _wanted("doorway/"):
		return
	var script: GDScript = load("res://Scripts/Objects/room/chicago/chicago_set.gd")
	var clear := func(deg: float) -> float: return float(script.call("doorway_clear", deg))
	_ok(clear.call(0.0) == 0.0 and is_equal_approx(clear.call(90.0), 1.0) and is_equal_approx(clear.call(105.0), 1.0),
		"doorway/shut it is closed, square to the wall and past it wide open")
	_ok(clear.call(20.0) < clear.call(45.0) and clear.call(45.0) < clear.call(70.0), "doorway/...and the gap grows between")
	var living: Array = script.get_script_constant_map()["SPILL_PARTS"]
	for mode: String in ["off", "on"]:
		var room := Node3D.new()
		room.name = "Room"
		add_child(room)
		var stub := VolumeStub.new()
		stub.name = "RuntimePropVolume"
		room.add_child(stub)
		var set_node := (load(SET_SCENE) as PackedScene).instantiate() as Node3D
		set_node.name = "Set"
		set_node.set("force_dynamic", mode)
		room.add_child(set_node)
		await get_tree().process_frame
		var mats: Dictionary = set_node.get("_mats")
		var bd: Dictionary = set_node.get("data")["bedroom"]
		var full := {"living": float(bd["spill_range"]["light"]), "bed": float(bd["spill_range"]["bed"])}
		_ok(full["living"] > 0.0 and full["bed"] > 0.0, "doorway/%s: both maps have a range" % mode)
		# what reaches a room's shell, the same on every part of it (-1: they differ)
		var spill := func(which: String) -> float:
			var parts: Array = living if which == "living" else BAKED_BED
			var v := float((mats[parts[0]] as ShaderMaterial).get_shader_parameter("spill"))
			for p: String in parts:
				if not is_equal_approx(float((mats[p] as ShaderMaterial).get_shader_parameter("spill")), v):
					return -1.0
			return v
		var on_shader := 0
		var wrong_map := 0
		for p: String in living + BAKED_BED:
			var m := mats[p] as ShaderMaterial
			on_shader += 1 if m.shader.get_shader_uniform_list().any(func(u: Dictionary) -> bool: return u["name"] == "spill") else 0
			var want: Texture2D = load("res://imported-assets/chicago_tower/" + str(bd["spill"]["bed" if p in BAKED_BED else "light"]))
			wrong_map += 0 if m.get_shader_parameter("spill_tex") == want else 1
		_eq(on_shader, living.size() + BAKED_BED.size(), "doorway/%s: every surface that sees the door takes light through it" % mode)
		_eq(wrong_map, 0, "doorway/%s: ...from its own atlas's map" % mode)
		var door := set_node.get_node("BedroomDoor") as VRDoor
		set_node.call("set_state_name", "room")
		set_node.call("set_bedroom", false)
		await get_tree().process_frame
		_ok(spill.call("bed") == 0.0 and spill.call("living") == 0.0, "doorway/%s: the door shut, nothing comes through" % mode)
		var dark := _luma(set_node.call("prop_volume_zones")[0]["ambient"])
		var told := stub.told
		door.open_to(45.0, false)
		await get_tree().process_frame
		await get_tree().process_frame
		var half: float = spill.call("bed")
		_ok(half > 0.0 and half < full["bed"] * 0.6, "doorway/%s: half open, some of it" % mode, "%.3f of %.3f" % [half, full["bed"]])
		_eq(stub.told, told, "doorway/%s: ...the props' volume is left alone" % mode)
		door.open_to(105.0, false)
		await get_tree().process_frame
		await get_tree().process_frame
		_ok(is_equal_approx(spill.call("bed"), full["bed"]), "doorway/%s: wide open, the living room's lamps are on the bedroom's shell" % mode)
		_eq(spill.call("living"), 0.0, "doorway/%s: ...and the dark bedroom sends nothing back" % mode)
		_eq(stub.told, told + 1, "doorway/%s: ...and the props' volume is told, once" % mode)
		_ok(_luma(set_node.call("prop_volume_zones")[0]["ambient"]) > dark * 1.2, "doorway/%s: ...and what stands in the bedroom is less dark" % mode)
		set_node.call("set_bedroom", true)
		_ok(is_equal_approx(spill.call("living"), full["living"]), "doorway/%s: the bedroom's switch reaches the living room" % mode)
		set_node.call("set_state_name", "off")
		_ok(spill.call("bed") == 0.0 and is_equal_approx(spill.call("living"), full["living"]), "doorway/%s: the living room's off: the bedroom's light alone" % mode)
		set_node.call("set_bedroom", false)
		_ok(spill.call("bed") == 0.0 and spill.call("living") == 0.0, "doorway/%s: both off, nothing" % mode)
		set_node.call("set_state_name", "room")
		if mode == "off":
			_through_the_door(set_node)
		door.close(false)
		await get_tree().process_frame
		await get_tree().process_frame
		_ok(spill.call("bed") == 0.0, "doorway/%s: shut again, nothing" % mode)
		_ok(is_equal_approx(_luma(set_node.call("prop_volume_zones")[0]["ambient"]), dark), "doorway/%s: ...and the bedroom as dark as it was" % mode)
		room.queue_free()
		await get_tree().process_frame


# --- night/ ---------------------------------------------------------------------

## A headset's props in a dark room: the night's light thins out from the glass. At one level everywhere, pale furniture at
## the back shone beside walls baked nearly black.
func _night() -> void:
	if not _wanted("night/"):
		return
	var room := Node3D.new()
	add_child(room)
	var set_node: Node3D = load(SET_SCENE).instantiate()
	set_node.set("force_dynamic", "off")
	room.add_child(set_node)
	await get_tree().process_frame
	var ambient: Dictionary = (set_node.get("data") as Dictionary)["ambient"]
	var at := func(p: Vector3) -> float:
		var lights: Array[Light3D] = []
		for l: Light3D in set_node.get("_lights"):
			if l.visible and not l.light_negative:
				lights.append(l)
		var base: Vector3 = set_node.call("_living_ambient", set_node.get("state"), set_node.get("bed_on"), 0.0)
		var out := RuntimePropVolume.compute(RuntimePropVolume._snapshot(lights), AABB(p - Vector3.ONE * 0.05, Vector3.ONE * 0.1),
			Vector3i.ONE, base, set_node.call("prop_volume_zones"))
		var irr: PackedByteArray = out[0]
		return _luma(Vector3(irr.decode_half(0), irr.decode_half(2), irr.decode_half(4)))
	var rooms := {"living": [Vector3(0, 0.5, 2.9), Vector3(0, 0.5, -2.0)], "bed": [Vector3(5.6, 0.5, 2.9), Vector3(5.6, 0.5, -2.0)]}
	set_node.call("set_state_name", "off")
	set_node.call("set_bedroom", false)
	for which: String in rooms:
		var near: float = at.call(rooms[which][0])
		var far: float = at.call(rooms[which][1])
		_ok(near > 0.03 and near < 0.04, "night/%s: by the glass, the data's night" % which, "%.4f" % near)
		_ok(far > 0.0 and far < 0.0132, "night/%s: at the back no brighter than a middling wall there" % which, "%.4f" % far)
	_ok(at.call(Vector3(0, 0.5, 4.0)) > 0.03, "night/on the balcony all of it")
	# One room lit: the other's dark is its own, and the lit one has no falloff.
	set_node.call("set_bedroom", true)
	_ok(at.call(rooms["living"][1]) < 0.0132 and at.call(rooms["bed"][1]) > 0.1, "night/the bedroom lit, the living room dark")
	_ok(not (set_node.call("prop_volume_zones")[0] as Dictionary).has("night"), "night/...and a lit room is as it was")
	set_node.call("set_state_name", "room")
	_eq((set_node.call("prop_volume_zones") as Array).size(), 1, "night/the living room lit: its ambient everywhere, as before")
	_ok(at.call(rooms["living"][1]) > _luma(set_node.call("_linear_ambient", ambient["room"])), "night/...and its lamps")
	room.queue_free()
	await get_tree().process_frame


## A headset's props: the living room's lamps light what they see through the opening, and nothing beside it.
func _through_the_door(set_node: Node3D) -> void:
	var lamps: Array[Light3D] = []
	for n: Node in set_node.get_children():
		if n is OmniLight3D and str(n.get_meta("group")) == "room":
			lamps.append(n)
	var at := func(p: Vector3, open: bool) -> float:
		var out := RuntimePropVolume.compute(RuntimePropVolume._snapshot(lamps, open), AABB(p - Vector3.ONE * 0.05, Vector3.ONE * 0.1), Vector3i.ONE, Vector3.ZERO)
		return (out[0] as PackedByteArray).decode_half(0)
	var by_door := Vector3(4.3, 0.55, -0.975)
	var by_wall := Vector3(4.3, 0.55, 1.5)
	_ok(at.call(by_door, true) > 0.02 and at.call(by_door, false) == 0.0, "doorway/a thing by the open door has the lamps' light, shut none",
		"%.3f" % at.call(by_door, true))
	_eq(at.call(by_wall, true), 0.0, "doorway/...one behind the wall has none either way")
	_door_sides(set_node, lamps)
	_ok(at.call(Vector3(0, 1, 0), true) == at.call(Vector3(0, 1, 0), false), "doorway/...and their own room is as it was")
	_ok(RuntimePropVolume._key(lamps, Vector3.ZERO, [], true) != RuntimePropVolume._key(lamps, Vector3.ZERO, [], false),
		"doorway/the door open is a light state of its own")
	var none: Array[Light3D] = []
	_eq(RuntimePropVolume._key(none, Vector3.ZERO, [], true), RuntimePropVolume._key(none, Vector3.ZERO, [], false), "doorway/...but not with those lamps off")


## The shut door on a headset, the living room lit: its bedroom side is dark. The volume's texels are thicker than the wall,
## so read at the surface both sides had the lit room's light (the control), and each reads a texel in front of itself.
func _door_sides(set_node: Node3D, lamps: Array[Light3D]) -> void:
	var door := set_node.get_node("BedroomDoor") as Node3D
	var mid := door.global_position + Vector3(0.0, 1.0, 0.0)
	var glow := 0.0
	var dark := 0.0
	var lit := INF
	# where the texels fall against the wall is the room's bounds' affair: a texel's worth of offsets, not one
	for i in 6:
		var bounds := AABB(Vector3(-4.0 + i * 0.05, 0.0, -3.0), Vector3(12.0, 2.7, 6.0))
		var dims := Vector3i((bounds.size / RuntimePropVolume.TEXEL).ceil())
		var out := RuntimePropVolume.compute(RuntimePropVolume._snapshot(lamps, false), bounds, dims, Vector3.ZERO)
		var ahead := RuntimePropVolume.reads_ahead(bounds.size, dims)
		var read := func(p: Vector3) -> float:      # the sampler's blend, across the wall
			var u := (p - bounds.position) / bounds.size * Vector3(dims) - Vector3.ONE * 0.5
			var x := floori(u.x)
			var row := roundi(u.y) * dims.x + roundi(u.z) * dims.x * dims.y
			var a := (out[0] as PackedByteArray).decode_half((row + x) * 8)
			return lerpf(a, (out[0] as PackedByteArray).decode_half((row + x + 1) * 8), u.x - x)
		glow = maxf(glow, read.call(mid + Vector3(0.02, 0, 0)))
		dark = maxf(dark, read.call(mid + Vector3(0.02 + ahead, 0, 0)))
		lit = minf(lit, read.call(mid - Vector3(0.02 + ahead, 0, 0)))
	_ok(glow > 0.02, "doorway/read at its surface, the shut door's dark side glows (the control)", "%.3f" % glow)
	_ok(dark < 0.001, "doorway/...read a texel in front of it, it is dark", "%.3f" % dark)
	_ok(lit > 0.02, "doorway/...and the lit side is lit", "%.3f" % lit)


static func _luma(c: Vector3) -> float:
	return c.x * 0.2126 + c.y * 0.7152 + c.z * 0.0722


# --- kitchen/ -------------------------------------------------------------------

## A saved room names these: never rename one.
const KITCHEN := ["BaseDoor1", "BaseDoor2", "BaseDoor3", "BaseDoor4", "DrawerLeft", "DrawerRight", "WallDoor1", "WallDoor2",
	"WallDoor3", "WallDoor4", "HoodDoor1", "HoodDoor2", "FridgeDoor", "FreezerDoor"]


## Something to put away: a 6 cm block, its middle `at`.
func _block(room: Node3D, at: Vector3) -> RigidBody3D:
	var b := RigidBody3D.new()
	b.collision_layer = 1 << 2
	b.collision_mask = 1 | 1 << 2
	b.mass = 0.3
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3.ONE * 0.06
	cs.shape = box
	b.add_child(cs)
	room.add_child(b)
	b.global_position = at
	return b


func _kitchen() -> void:
	if not _wanted("kitchen/"):
		return
	var room := Node3D.new()
	room.name = "Room"
	add_child(room)
	var set_node := (load(SET_SCENE) as PackedScene).instantiate() as Node3D
	set_node.name = "Set"
	set_node.set("force_dynamic", "off")
	room.add_child(set_node)
	for i in 3:
		await get_tree().process_frame
	var rows: Dictionary = (set_node.get("data") as Dictionary)["kitchen"]
	_eq(rows.keys(), KITCHEN, "kitchen/its fronts keep their names")
	var space := set_node.get_world_3d().direct_space_state
	for part: String in KITCHEN:
		var d: Dictionary = rows[part]
		var node := set_node.get_node_or_null("Kitchen" + part) as Node3D
		_ok(node != null and bool(node.call("is_room_door")), "kitchen/%s is a room's door" % part)
		var c := Vector3(d["center"][0], d["center"][1], d["center"][2])
		var mi := node.find_child(part, true, false) as MeshInstance3D
		var seen := mi.global_transform * mi.get_aabb()
		_ok(absf(seen.get_center().x - c.x) < 0.02 and absf(seen.get_center().y - c.y) < 0.02, "kitchen/...its mesh where the model has it, shut",
			str(seen.get_center() - c))
		var body := node.find_child("LeafBody", true, false) as AnimatableBody3D
		_eq(body.collision_layer & 1019, 0, "kitchen/...and the player's body passes it")
		if node is VRDoor:
			(node as VRDoor).open_to(float(d["open_deg"]), false)
		else:
			(node as VRSlidingDoor).slide_to(1.0, false)
		await get_tree().physics_frame
		await get_tree().physics_frame
		var out := (mi.global_transform * mi.get_aabb()).end.z
		_ok(out > seen.end.z + 0.15, "kitchen/%s opens into the room" % part, "%.3f -> %.3f" % [seen.end.z, out])
		if node is VRDoor:
			var swung := (mi.global_transform * mi.get_aabb()).get_center().x - c.x
			_ok(swung < -0.05 if str(d["side"]) == "left" else swung > 0.05, "kitchen/...on its own hinge side", "%.3f" % swung)
			# behind it is a cupboard, not a block: nothing for 20 cm in from the front, at the opening's middle
			var from := Vector3(c.x, c.y + 0.06, c.z + 0.05)
			var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, 0, -0.25), 1)
			_ok(space.intersect_ray(q).is_empty(), "kitchen/...onto an open inside")
	# saved with the room, and put back
	var recs := ScenePersistence.new()._collect_doors(room)
	var mine := recs.filter(func(r: Dictionary) -> bool: return str(r["path"]).begins_with("Set/Kitchen"))
	_eq(mine.size(), KITCHEN.size(), "kitchen/each is in the save")
	var fridge := set_node.get_node("KitchenFridgeDoor") as VRDoor
	var drawer := set_node.get_node("KitchenDrawerLeft") as VRSlidingDoor
	fridge.close(false)
	drawer.slide_to(0.0, false)
	ScenePersistence.new()._restore_doors(room, mine)
	_ok(fridge.get_angle_deg() > 100.0 and drawer.get_open_fraction() > 0.99, "kitchen/...and comes back open",
		"%.0f deg, %.2f" % [fridge.get_angle_deg(), drawer.get_open_fraction()])
	# things stay where they are put: a wall cabinet's shelf, the fridge's, the counter, and in the drawer
	var wall: Array = rows["WallDoor2"]["center"]
	var cold: Array = rows["FridgeDoor"]["center"]
	var inner: Array = rows["DrawerLeft"]["inner_center"]
	var things := {
		"a wall cabinet's shelf": [_block(room, Vector3(wall[0], 1.82, wall[2] - 0.12)), 1.79],
		"a fridge shelf": [_block(room, Vector3(cold[0], 0.90, cold[2] - 0.30)), 0.87],
		"the base's shelf": [_block(room, Vector3(rows["BaseDoor3"]["center"][0], 0.46, wall[2] - 0.05)), 0.43],
	}
	var held := _block(room, Vector3(inner[0], float(inner[1]) + 0.01, float(inner[2]) + float(rows["DrawerLeft"]["travel"])))
	for i in 60:
		await get_tree().physics_frame
	for what: String in things:
		var b := things[what][0] as RigidBody3D
		_ok(absf(b.global_position.y - float(things[what][1])) < 0.01, "kitchen/a thing stands on %s" % what, str(b.global_position))
	var rode := held.global_position
	for i in 45:
		drawer.slide_to(1.0 - (i + 1) / 45.0, false)
		await get_tree().physics_frame
	for i in 20:
		await get_tree().physics_frame
	_ok(absf(held.global_position.z - rode.z + drawer.travel) < 0.05 and absf(held.global_position.y - rode.y) < 0.01,
		"kitchen/a thing in the drawer goes in with it", str(held.global_position - rode))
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
		for part: String in BAKED + BAKED_BED:
			var path := (mats[part] as ShaderMaterial).shader.resource_path
			if path.ends_with("_shadowed.gdshader") == lit:
				shaders += 1
		_eq(shaders, BAKED.size() + BAKED_BED.size(), "lit/%s: every baked surface on the %s shader" % [mode, "shadowed" if lit else "unshaded"])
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
			var bed_rig := rig.filter(func(r: Array) -> bool: return r[6] == "bed").size()
			_eq(any, rig.size() - bed_rig, "lit/on: both gangs on, it counts every lamp but the bedroom's")
			_ok(lum.size() <= 8, "lit/on: ...within the shader's eight", str(lum.size()))
			lum = (mats["bed_floor"] as ShaderMaterial).get_shader_parameter("light_lum")
			_eq(lum.size(), bed_rig, "lit/on: the bedroom's shell counts its own alone")
			# a lamp through the wall is nothing to the other room's shell: each reads its own lamps' tag
			var tags := {}
			for n: Node in set_node.get_children():
				if n is SpotLight3D:
					var g := "bed" if str(n.get_meta("group")) == "bed" else "living"
					tags[g] = tags.get(g, []) + [snappedf(2.0 * (n as SpotLight3D).light_specular, 0.001)]
			for e: Array in [["living", "floor"], ["bed", "bed_floor"]]:
				var tag := snappedf(float((mats[e[1]] as ShaderMaterial).get_shader_parameter("room_tag")), 0.001)
				_ok((tags[e[0]] as Array).all(func(v: float) -> bool: return v == tag), "lit/on: the %s shell reads its lamps' tag" % e[0])
			_ok(absf(float(tags["bed"][0]) - float(tags["living"][0])) > 0.02, "lit/on: ...and the two are apart")
			var walls := 0
			for n: Node in set_node.get_children():
				if n is MeshInstance3D and (n as MeshInstance3D).cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
					walls += 1
			_eq(walls, 3, "lit/on: the wall between the rooms casts, round its doorway, and is not drawn")
		else:
			_eq(twins, 0, "lit/off: no twins")
			_eq(casting, 0, "lit/off: no light casts (the Quest's lights)")
		room.queue_free()
		await get_tree().process_frame


# --- flat/ ----------------------------------------------------------------------

## Shadows off on a desktop: the shell is drawn from its bake alone, the lamps stay for what stands in the room, live.
func _flat() -> void:
	if not _wanted("flat/"):
		return
	var qm := get_node("/root/QualityManager")
	var was: int = qm.get("shadow_quality")
	qm.set("shadow_quality", 2)
	qm.call("apply_shadow_quality")
	var room := Node3D.new()
	room.name = "Room"
	add_child(room)
	var set_node := (load(SET_SCENE) as PackedScene).instantiate() as Node3D
	set_node.name = "Set"
	room.add_child(set_node)
	await get_tree().process_frame
	_check_flat(set_node, false, "Shadows on")
	qm.set("shadow_quality", 0)
	qm.call("apply_shadow_quality")
	_check_flat(set_node, true, "Shadows off, live")
	set_node.call("set_state_name", "off")
	set_node.call("set_state_name", "both")
	_check_flat(set_node, true, "...and after the switches are thrown")
	qm.set("shadow_quality", 2)
	qm.call("apply_shadow_quality")
	_check_flat(set_node, false, "Shadows back on")
	room.queue_free()
	await get_tree().process_frame
	qm.set("shadow_quality", 0)
	qm.call("apply_shadow_quality")
	room = Node3D.new()
	room.name = "Room"
	add_child(room)
	set_node = (load(SET_SCENE) as PackedScene).instantiate() as Node3D
	set_node.name = "Set"
	room.add_child(set_node)
	await get_tree().process_frame
	_check_flat(set_node, true, "a room entered with Shadows off")
	room.queue_free()
	await get_tree().process_frame
	qm.set("shadow_quality", was)
	qm.call("apply_shadow_quality")


func _check_flat(set_node: Node3D, flat: bool, when: String) -> void:
	var mats: Dictionary = set_node.get("_mats")
	var lit := 0
	for part: String in BAKED + BAKED_BED:
		lit += 1 if (mats[part] as ShaderMaterial).shader.resource_path.ends_with("_shadowed.gdshader") else 0
	_eq(lit, 0 if flat else BAKED.size() + BAKED_BED.size(), "flat/%s: baked surfaces on the lit shader" % when)
	var twins := 0
	var lamps := 0
	var walls := 0
	for n: Node in set_node.get_children():
		if n is Light3D and (n as Light3D).visible:
			if n.has_meta("twin"):
				twins += 1
			elif n.has_meta("casts"):
				lamps += 1
		elif n is MeshInstance3D and n.name.begins_with("Divider") and (n as MeshInstance3D).visible:
			walls += 1
	_ok((twins == 0) == flat, "flat/%s: the twins are %s" % [when, "off" if flat else "on"], str(twins))
	_ok(lamps > 0, "flat/%s: the lamps still light what stands in the room" % when)
	_eq(walls, 0 if flat else 3, "flat/%s: the wall that only casts" % when)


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
	for part: String in BAKED + BAKED_BED:
		var path := (mats[part] as ShaderMaterial).shader.resource_path.get_file()
		var want := ("pt_snow" if part == "snow" else "pt_surface") if traced \
			else ("baked_snow_shadowed" if part == "snow" else "baked_surface_shadowed")
		right += 1 if path == want + ".gdshader" else 0
	_eq(right, BAKED.size() + BAKED_BED.size(), "pt/%s: every baked surface on its %s shader" % [tag, "traced" if traced else "shadowed"])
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
	# one curve for the whole picture: the Environment's while traced, each room shader's own in the raster room
	var env: Environment = set_node.get("_env")
	_eq(env.tonemap_mode, Environment.TONE_MAPPER_FILMIC if traced else Environment.TONE_MAPPER_LINEAR, "pt/%s: the picture's curve" % tag)
	for key: String in ["outside_bg", "outside_fg", "home_wall", "home_balc", "glass", "bed_glass", "rail_glass"]:
		var code := (mats[key] as ShaderMaterial).shader.code
		_eq(code.begins_with("#define ROOM_SCENE_LINEAR"), traced, "pt/%s: %s is %s" % [tag, key, "the scene's own light" if traced else "on its own curve"])
		_ok("tonemap.gdshaderinc" in code, "pt/%s: %s reads the shared curve" % [tag, key])
	# the lamps: a source with a size and no make-up for the light that never bounces, or the rig as it was
	var energies: Array = []
	for r: Array in rig:
		energies.append(snappedf(float(r[4]) * (0.7 if traced else 1.0), 0.001))
	var found: Array = []
	for n: Node in set_node.get_children():
		if n is SpotLight3D and n.has_meta("casts"):
			found.append(snappedf((n as SpotLight3D).light_energy, 0.001))
			_ok(((n as SpotLight3D).light_size > 0.0) == traced and ((n as SpotLight3D).spot_angle_attenuation < 1.0) == traced,
				"pt/%s: lamp %s is %s" % [tag, n.name, "a lens with a soft cone" if traced else "the rig's point"])
	energies.sort()
	found.sort()
	_eq(found, energies, "pt/%s: the lamps' energies" % tag)
	# named here, not asked of the set: the outside's pictures, the storm, the glass and the lenses (the night's light
	# comes in through them, and a lamp sits in its lens)
	var outside := ["outside_bg", "outside_fg", "home_wall", "home_balc", "city_lights", "glass", "door_glass",
		"rail_glass", "glow_room", "glow_balcony", "glow_bed", "bed_glass", "flakes_door", "flakes_drift", "flakes_mid", "flakes_near"]
	var shell_casts := 0
	var outside_casts := 0
	var outside_seen := 0
	for mi: Node in set_node.find_children("*", "MeshInstance3D", true, false):
		var on := (mi as MeshInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if str(mi.name) in outside:
			outside_seen += 1
			outside_casts += 1 if on else 0
		elif str(mi.name) in BAKED + BAKED_BED:
			shell_casts += 1 if on else 0
	_eq(outside_seen, outside.size(), "pt/%s: every outside mesh found" % tag)
	_eq(shell_casts, BAKED.size() + BAKED_BED.size() if traced else 0, "pt/%s: the shell %s" % [tag, "casts" if traced else "casts nothing (its shadows are baked)"])
	_eq(outside_casts, 0, "pt/%s: the outside, the glass and the lenses never cast" % tag)
