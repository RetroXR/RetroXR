## RoomFurnishings and the Furnishings page behind a room card's button: what a furnishing layout holds, what applying one leaves alone,
## and where the player's things end up when what they stood on goes. A scratch mod room, so its files are in a folder of
## their own (user://furnishings/t.furnish%3Aroom) and nothing of the player's is read or written.
##   godot --headless --path RetroXR res://Tests/room_furnishings_tests.tscn [-- --only=<group>]
extends "res://Tests/test_suite.gd"

const ROOM := "t.furnish:room"
const OWNER := "t.furnish"
const PICTURE := "res://imported-assets/room_layouts/bedroom_90s/90s_bedroom_rug.jpg"

var _only := ""
var _root: Node3D = null


class StubNM extends Node:
	var host := true
	func is_active() -> bool: return true
	func is_host() -> bool: return host
	func is_client() -> bool: return not host


func _group(what: String) -> bool:
	return _only.is_empty() or _only == what


func _ready() -> void:
	suite_tag = "furnishings"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.trim_prefix("--only=")
	get_tree().create_timer(110.0).timeout.connect(func() -> void:
		push_error("[furnishings] TIMEOUT")
		_clean()
		get_tree().quit(1))
	RoomCatalog.register_mod_room(ROOM, {"path": "res://Scenes/BedroomScene.tscn", "menu_title": "Scratch"}, OWNER)
	_clean_files()
	# The root takes no children while this suite is still entering the tree.
	await get_tree().process_frame
	if _group("kinds"):
		await _kinds()
	if _group("store"):
		await _store()
	if _group("swap"):
		await _swap()
	if _group("floor"):
		await _floor()
	if _group("drawer"):
		await _drawer()
	if _group("back"):
		await _back()
	if _group("ready"):
		await _ready_made()
	if _group("refused"):
		await _refused()
	if _group("page"):
		await _page()
	_clean()
	_finish()


func _clean_files() -> void:
	var dir := RoomFurnishings.new(ROOM).slot_dir()
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


func _clean() -> void:
	ScenePersistence.flush_pending_writes()
	_clean_files()
	RoomLayouts.drop_mod(OWNER)
	RoomCatalog.drop_mod(OWNER)


# ── the scratch room ──────────────────────────────────────────────────────────

func _body(node_name: String, size: Vector3, at: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = size
	body.add_child(shape)
	_root.add_child(body)
	body.position = at


func _new_room() -> void:
	_clean_files()
	if _root != null:
		ScenePersistence.new(ROOM).clear_scene(_root)
		await _ticks(5)
		_root.free()
	_root = Node3D.new()
	_root.name = "Room"
	get_tree().root.add_child(_root)
	get_tree().current_scene = _root
	_body("Floor", Vector3(8, 0.2, 8), Vector3(0, -0.1, 0))
	_body("Wall", Vector3(8, 3, 0.2), Vector3(0, 1.5, -4.1))


func _put(type: String, at: Vector3, more: Dictionary = {}) -> Node3D:
	var entry := {"id": 0, "type": type, "position": [at.x, at.y, at.z], "rotation": [0.0, 0.0, 0.0]}
	entry.merge(more, true)
	return ScenePersistence.new(ROOM).instantiate_objects(_root, [entry]).get(0) as Node3D


func _ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _of(type: Variant) -> Array:
	return get_tree().get_nodes_in_group("spawned").filter(func(n: Node) -> bool:
		return is_instance_of(n, type) and not n.is_queued_for_deletion())


# ── groups ────────────────────────────────────────────────────────────────────

## Every piece of furniture there is, and the classes agree with the types.
func _kinds() -> void:
	await _new_room()
	var tokens: Array = SpawnCatalog.FURNITURE.map(func(r: Array) -> String: return r[1])
	tokens.append_array(ScenePersistence.BEDROOM_DECOR_IDS)
	tokens.append_array(ScenePersistence.DECOR_FURNITURE_IDS)
	tokens.append_array(["poster", "robot_gamer"])
	for token: String in tokens:
		var node := _put(token, Vector3(0, 0.5, 0))
		_ok(node != null and RoomFurnishings.is_furnishing(node), "kinds/%s is a furnishing" % token)
		_ok(RoomFurnishings.is_furnishing_type(token), "kinds/%s is one by its type" % token)
		if node != null:
			node.free()
	for token: String in ["tv", "vcr_player", "boombox_red", "loudspeaker", "trash_can"]:
		var node := _put(token, Vector3(0, 0.5, 0))
		_ok(node != null and not RoomFurnishings.is_furnishing(node), "kinds/%s is not" % token)
		_ok(not RoomFurnishings.is_furnishing_type(token), "kinds/%s is not by its type" % token)
		if node != null:
			node.free()
	_eq(SpawnCatalog.register_mod_spawnable("t.furnish:throne", {"label": "Throne", "tab": "furniture"}, OWNER), "",
		"kinds/a mod's furniture registers")
	SpawnCatalog.register_mod_spawnable("t.furnish:gadget", {"label": "Gadget"}, OWNER)
	var prop := Node3D.new()
	prop.set_meta(ScenePersistence.MOD_TYPE_META, "t.furnish:throne")
	_ok(RoomFurnishings.is_furnishing(prop) and RoomFurnishings.is_furnishing_type("t.furnish:throne"),
		"kinds/a mod's furniture is a furnishing")
	prop.set_meta(ScenePersistence.MOD_TYPE_META, "t.furnish:gadget")
	_ok(not RoomFurnishings.is_furnishing(prop), "kinds/a mod's gadget is not")
	prop.free()
	SpawnCatalog.drop_mod(OWNER)


func _store() -> void:
	await _new_room()
	_put("table", Vector3.ZERO, {"locked": true})
	_put("vcr_player", Vector3(2, 0.1, 0))
	_put("poster", Vector3(0, 1.5, -3.99), {"image_path": PICTURE, "stuck": true})
	await _ticks(20)
	var store := RoomFurnishings.new(ROOM)
	var id := store.create_new_slot(_root, "One")
	var doc := JsonStore.read_dict(store.slot_dir().path_join(id + ".json"))
	var types: Array = (doc["objects"] as Array).map(func(o: Dictionary) -> String: return o["type"])
	types.sort()
	_eq(types, ["poster", "table"], "store/a layout holds the furnishings and no gear")
	_ok((doc["objects"] as Array).any(func(o: Dictionary) -> bool: return o["type"] == "table" and o.get("locked", false)),
		"store/a locked piece is saved locked")
	_ok(not doc.has("switches") and not doc.has("time_of_day"), "store/and not the room's switches or its hour")
	_ok(store.slot_dir().begins_with("user://furnishings/"), "store/in a place of its own")
	_eq(store.get_slots().map(func(s: Dictionary) -> String: return s["name"]), ["One"], "store/and is listed")
	_ok(not ScenePersistence.new(ROOM).get_slots().any(func(s: Dictionary) -> bool: return s["id"] == id),
		"store/but not among the room's saves")
	_ok(store.rename_slot(id, "Two"), "store/renames")
	_eq(str(store.get_slots()[0]["name"]), "Two", "store/to the new name")
	_ok(store.delete_slot(id) and store.get_slots().is_empty(), "store/deletes")


## The same kind of piece in the new layout: what stood on the old one stands on the new one, and what stood on that too.
func _swap() -> void:
	await _new_room()
	var store := RoomFurnishings.new(ROOM)
	var table := _put("table", Vector3(2, 0, 1), {"rotation": [0.0, 90.0, 0.0]})
	await _ticks(10)
	var id := store.create_new_slot(_root, "Moved")
	table.free()
	table = _put("table", Vector3.ZERO)
	var vcr := _put("vcr_player", Vector3(0.1, 1.2, 0))
	await _ticks(90)
	var box := _put("dvd_player", vcr.global_position + Vector3(0, 0.12, 0))
	var bystander := _put("vcr_player", Vector3(-3, 0.1, -3))
	await _ticks(120)
	var rel := table.global_transform.affine_inverse() * vcr.global_position
	var on_top := vcr.global_transform.affine_inverse() * box.global_position
	var aside := bystander.global_position
	_ok(rel.y > 0.3, "swap/the deck stands on the table to begin with", str(rel))
	_ok(on_top.y > 0.04 and absf(on_top.x) < 0.1, "swap/and the player on the deck", str(on_top))
	_ok(await store.apply(_root, id), "swap/applies")
	await _ticks(60)
	_eq(_of(Table).size(), 1, "swap/one table again")
	var now := _of(Table)[0] as Node3D
	_ok(now != table and now.global_position.distance_to(Vector3(2, 0, 1)) < 0.05, "swap/the layout's", str(now.global_position))
	_ok(is_instance_valid(vcr) and is_instance_valid(box), "swap/the gear was not rebuilt")
	var got := now.global_transform.affine_inverse() * vcr.global_position
	_ok(got.distance_to(rel) < 0.03, "swap/the deck is at its place on the new table", "%s, was %s" % [got, rel])
	var top_now := vcr.global_transform.affine_inverse() * box.global_position
	_ok(top_now.distance_to(on_top) < 0.02, "swap/with what stood on it", "%s, was %s" % [top_now, on_top])
	_ok(bystander.global_position.distance_to(aside) < 0.03, "swap/what stood elsewhere did not move")
	_ok(vcr.get("gravity_scale") == 1.0 and (vcr as RigidBody3D).collision_mask != 0, "swap/and has its weight back")
	_ok(not ScenePersistence.swapping, "swap/saves are written again")


## No such piece in the new layout: on the clear floor, not in the air, not through the wall, not inside a new piece.
func _floor() -> void:
	await _new_room()
	var store := RoomFurnishings.new(ROOM)
	var bed := _put("bed_wooden", Vector3(0, 0, -2))
	await _ticks(10)
	var id := store.create_new_slot(_root, "Bed")
	bed.free()
	_put("table", Vector3(0, 0, -2))
	var vcr := _put("vcr_player", Vector3(0, 1.2, -2)) as RigidBody3D
	var loose := _put("dvd_player", Vector3(0.6, 0.1, -1.6)) as RigidBody3D
	await _ticks(120)
	_ok(vcr.global_position.y > 0.3, "floor/the deck stands on the table to begin with", str(vcr.global_position))
	_ok(await store.apply(_root, id), "floor/applies")
	await _ticks(90)
	_eq(_of(Table).size(), 0, "floor/the table is gone")
	for body: RigidBody3D in [vcr, loose]:
		var at := RoomFurnishings._bounds(body)
		_ok(absf(at.position.y) < 0.03, "floor/%s is on the floor" % body.name, str(at))
		_ok(at.position.z > -4.0 and body.global_position.length() < 5.0, "floor/%s is in the room" % body.name, str(at))
		var inside := RoomFurnishings._in_box(body.get_world_3d().direct_space_state,
			AABB(at.position + at.size * 0.1 + Vector3.UP * 0.02, at.size * 0.8), [body])
		_eq(inside, [] as Array[Node3D], "floor/%s is inside nothing" % body.name)


func _drawer() -> void:
	await _new_room()
	var store := RoomFurnishings.new(ROOM)
	var stand := _put("nightstand", Vector3.ZERO) as Node3D
	var speaker_stand := _put("speaker_stand_100", Vector3(-2, 0, 0)) as SpeakerStand
	var speaker := _put("loudspeaker", Vector3(-2, 1.2, 0)) as Loudspeaker
	await _ticks(10)
	speaker_stand.restore_seat(speaker)
	await _ticks(20)
	_ok(speaker_stand.seated_speaker() == speaker, "drawer/the speaker is on its stand to begin with")
	var inside := stand.get_node("DrawerBody") as Node3D
	var remote := _put("tv_remote", inside.global_position + Vector3(0, 0.03, 0)) as Node3D
	await _ticks(60)
	var id := store.create_new_slot(_root, "Same")
	var rel := inside.global_transform.affine_inverse() * remote.global_position
	_ok(await store.apply(_root, id), "drawer/applies")
	await _ticks(60)
	var stands := _of(Nightstand)
	_ok(stands.size() == 1 and stands[0] != stand, "drawer/the nightstand is a new one")
	var got := ((stands[0] as Node).get_node("DrawerBody") as Node3D).global_transform.affine_inverse() * remote.global_position
	_ok(got.distance_to(rel) < 0.03, "drawer/the remote is at its place in the new one's", "%s, was %s" % [got, rel])
	var new_stand := _of(SpeakerStand)
	_ok(new_stand.size() == 1 and (new_stand[0] as SpeakerStand).seated_speaker() == speaker,
		"drawer/the speaker is on the new stand")


func _back() -> void:
	await _new_room()
	var store := RoomFurnishings.new(ROOM)
	_ok(not store.has_before(), "back/nothing to put back before the first apply")
	var empty := store.create_new_slot(_root, "Empty")
	_put("table", Vector3(1, 0, 0))
	var vcr := _put("vcr_player", Vector3(1, 1.2, 0))
	await _ticks(120)
	var was := vcr.global_position
	_ok(await store.apply(_root, empty), "back/an empty layout applies")
	await _ticks(60)
	_ok(_of(Table).is_empty() and vcr.global_position.y < 0.2, "back/the table is gone, the deck on the floor")
	_ok(store.has_before(), "back/and the furnishings from before are kept")
	_ok(not store.get_slots().any(func(s: Dictionary) -> bool: return s["id"] == RoomFurnishings.BEFORE), "back/out of the list")
	_ok(await store.apply(_root, RoomFurnishings.BEFORE), "back/they are put back")
	await _ticks(60)
	_ok(_of(Table).size() == 1 and vcr.global_position.distance_to(was) < 0.03, "back/with the deck where it stood",
		"%s, was %s" % [vcr.global_position, was])


## A shipped layout: its furnishings, and a television only for a room that has none.
func _ready_made() -> void:
	await _new_room()
	var path := str(RoomLayouts.row("bedroom_90s")["path"])
	_eq(RoomLayouts.register_mod_layout("t.furnish:90s", {"room": ROOM, "name": "90s", "path": path}, OWNER), "", "ready/registers")
	var store := RoomFurnishings.new(ROOM)
	var slot := RoomLayouts.slot_of("t.furnish:90s")
	_eq(str(store.get_slots()[0]["id"]), slot, "ready/is listed")
	_ok(not store.delete_slot(slot) and not store.save_slot(_root, slot), "ready/is not to be written or deleted")
	var tv := _put("tv", Vector3(3, 0.3, 3))
	await _ticks(20)
	var want := store._read_layout(_root, slot)
	var types: Array = (want["objects"] as Array).map(func(o: Dictionary) -> String: return o["type"])
	_ok("bed_wooden" in types and not "tv" in types, "ready/a room with a television gets no second one")
	_ok("boombox_red" in types, "ready/but the boomboxes, having none")
	tv.free()
	want = store._read_layout(_root, slot)
	_ok((want["objects"] as Array).any(func(o: Dictionary) -> bool: return o["type"] == "tv"), "ready/a room without one gets it")
	_ok(await store.apply(_root, slot), "ready/applies")
	_eq([_of(RetroTV).size(), _of(Boombox).size()], [1, 3], "ready/with the television and boomboxes in the room")
	_ok(await store.apply(_root, RoomFurnishings.BEFORE), "ready/put back")
	await _ticks(10)
	_eq([_of(RetroTV).size(), _of(Boombox).size(), _of(Seat).size()], [0, 0, 0], "ready/takes them away again")
	RoomLayouts.drop_mod(OWNER)


func _refused() -> void:
	await _new_room()
	var store := RoomFurnishings.new(ROOM)
	var table := _put("table", Vector3.ZERO)
	await _ticks(5)
	var id := store.create_new_slot(_root, "Table")
	var file := FileAccess.open(store.slot_dir().path_join("deadbeef.json"), FileAccess.WRITE)
	file.store_string("{ not json")
	file.close()
	_ok(not await store.apply(_root, "deadbeef"), "refused/a broken file")
	_ok(not await store.apply(_root, "layout:t.gone:den"), "refused/a layout whose mod is gone")
	ScenePersistence.swapping = true
	_ok(not await store.apply(_root, id), "refused/a second swap during one")
	_ok(not store.save_slot(_root, id), "refused/a save of the half-furnished room")
	ScenePersistence.swapping = false
	_ok(is_instance_valid(table) and table.is_inside_tree() and not table.is_queued_for_deletion(), "refused/and the room is as it was")
	var tree := get_tree()
	var real := tree.root.get_node_or_null("NetworkManager")
	if real != null:
		real.name = "RealNetworkManager"
	var nm := StubNM.new()
	nm.name = "NetworkManager"
	nm.host = false
	tree.root.add_child(nm)
	_ok(not await store.apply(_root, id), "refused/a visitor in somebody's room")
	tree.root.remove_child(nm)
	nm.free()
	if real != null:
		real.name = "NetworkManager"
	_ok(is_instance_valid(table), "refused/and the visitor's room is as it was")


func _page() -> void:
	await _new_room()
	var table := _put("table", Vector3.ZERO)
	await _ticks(5)
	RoomCatalog.register_mod_room("t.furnish:bare", {"path": "res://Scenes/BedroomScene.tscn", "menu_title": "Bare",
		"has_slots": false}, OWNER)
	for theme_id: String in [MenuThemeTokens.DARK_ID, MenuThemeTokens.CLASSIC_ID]:
		MenuTheme.use(theme_id)
		var view := SpawnMenuSceneView.create()
		_root.add_child(view)
		var page := view.furnishings_page()
		page.root_override = _root
		page.room_override = ROOM
		view.show_rooms()
		_ok(not view._furnishings_buttons.has("t.furnish:bare") and view._mod_room_cards.has("t.furnish:bare"),
			"page/%s: a room without saves has no button" % theme_id)
		var button := view._furnishings_buttons.get(ROOM) as Button
		_ok(button != null and button.get_parent() == view._mod_room_cards[ROOM], "page/%s: a room with saves has one on its card" % theme_id)
		button.pressed.emit()
		_ok(view._furnishings_panel.visible and not view._rooms_panel.visible and not view._states_panel.visible,
			"page/%s: it opens the room's furnishings" % theme_id)
		_eq(view._furnishings_title.text, "Scratch Furnishings", "page/%s: under the room's name" % theme_id)
		_ok(view.active_scroll() == page.active_scroll(), "page/%s: the stick scrolls it" % theme_id)
		_ok(page.save_button().visible, "page/%s: the room stood in can be saved" % theme_id)
		view.show_furnishings("bedroom")
		_ok(not page.save_button().visible and (page.buttons["layout:bedroom_90s"]["Apply"] as Button).disabled,
			"page/%s: another room's can only be looked at" % theme_id)
		view.show_rooms()
		_ok(view._rooms_panel.visible and not view._furnishings_panel.visible, "page/%s: Back is the rooms" % theme_id)
		view.queue_free()
	MenuTheme.use(MenuThemeTokens.DEFAULT_ID)

	var store := RoomFurnishings.new(ROOM)
	var page := FurnishingsPage.create()
	page.root_override = _root
	page.room_override = ROOM
	_root.add_child(page)
	page.open(ROOM)
	_ok(not page.back_button().visible, "page/nothing to put back yet")
	page.save_button().pressed.emit()
	_eq(store.get_slots().map(func(s: Dictionary) -> String: return s["name"]), ["Furnishings 1"], "page/Save Current adds one")
	var id := str(store.get_slots()[0]["id"])
	(page.buttons[id]["Rename"] as Button).pressed.emit()
	page._edit.text = "Den"
	page._edit.text_submitted.emit("Den")
	await get_tree().process_frame
	_eq(str(store.get_slots()[0]["name"]), "Den", "page/Rename renames")
	(page.buttons[id]["Apply"] as Button).pressed.emit()
	for i in 600:
		if not ScenePersistence.swapping:
			break
		await get_tree().physics_frame
	await _ticks(2)
	_ok(not is_instance_valid(table) and _of(Table).size() == 1, "page/Apply swaps the furnishings")
	_ok(page.back_button().visible, "page/and now they can be put back")
	(page.buttons[id]["Delete"] as Button).pressed.emit()
	_eq(store.get_slots().size(), 1, "page/one press on Delete only asks")
	(page.buttons[id]["Delete"] as Button).pressed.emit()
	_eq(store.get_slots().size(), 0, "page/the second deletes")
