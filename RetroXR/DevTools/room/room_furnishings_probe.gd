## room_furnishings_probe -- the real bedroom with one furnishing layout on it, then another, a deck standing on the desk
## through both; and the menu page they are picked on.
##
## WINDOWED, and in a scratch home, since it saves furnishings (APPDATA, LOCALAPPDATA and USERPROFILE elsewhere):
##
##     "$godot" --path RetroXR --xr-mode off --resolution 640x360 --position 20,20 \
##         res://DevTools/room/room_furnishings_probe.tscn -- --out=<folder>
extends Node

const MENU := preload("res://Scenes/UI/spawn_menu.tscn")
const ROOM := "bedroom"

var _out := "user://room_furnishings_probe"
var _vp: SubViewport = null


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
	get_tree().create_timer(150.0).timeout.connect(func() -> void:
		print("[furnprobe] TIMEOUT")
		get_tree().quit(1))
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _still(called: String) -> void:
	await _frames(40)
	_vp.get_texture().get_image().save_png("%s/%s.png" % [_out, called])


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(_out)
	AppPrefs.show_welcome = false
	SceneManager.auto_save_on_switch = false
	SceneManager.current_scene_id = ROOM
	SceneManager.active_slots[ROOM] = RoomLayouts.slot_of("bedroom_90s")
	get_tree().current_scene = null
	get_tree().change_scene_to_file(RoomCatalog.path_of(ROOM))
	while not SceneManager.is_scene_content_ready(ROOM):
		await get_tree().process_frame
	await _frames(90)
	var root := get_tree().current_scene
	_vp = SubViewport.new()
	_vp.size = Vector2i(1200, 800)
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.world_3d = get_tree().root.world_3d
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_tree().root.add_child(_vp)
	var cam := Camera3D.new()
	cam.fov = 74.0
	_vp.add_child(cam)
	cam.look_at_from_position(Vector3(-2.3, 1.75, -1.9), Vector3(1.7, 0.95, 1.5))
	var eye := Camera3D.new()
	root.add_child(eye)
	eye.global_transform = cam.global_transform
	eye.make_current()

	# A deck of the player's on the chest: it has to stand on the other layout's too.
	var chest: Node3D = null
	for n: Node in get_tree().get_nodes_in_group("spawned"):
		if str(n.get("scene_file_path")).ends_with("mission_chest.tscn"):
			chest = n
	var vcr: Node3D = ScenePersistence.new(ROOM).instantiate_objects(root, [{"id": 0, "type": "vcr_player",
		"position": [chest.global_position.x, chest.global_position.y + 1.5, chest.global_position.z],
		"rotation": [0.0, rad_to_deg(chest.global_rotation.y), 0.0]}]).get(0)
	await _frames(120)
	print("[furnprobe] deck at %s, chest at %s" % [vcr.global_position, chest.global_position])
	await _still("1_before")

	var store := RoomFurnishings.new(ROOM)
	var mine := store.create_new_slot(root, "My Furnishings")
	print("[furnprobe] picture: %s" % await SceneThumbnail.capture(store.thumbnail_path(mine)))
	print("[furnprobe] applied: %s" % await store.apply(root, RoomLayouts.slot_of("bedroom_90s_blue")))
	await _frames(90)
	print("[furnprobe] deck at %s" % vcr.global_position)
	await _still("2_applied")
	print("[furnprobe] put back: %s" % await store.apply(root, RoomFurnishings.BEFORE))
	await _frames(90)
	print("[furnprobe] deck at %s" % vcr.global_position)
	await _still("3_put_back")
	_vp.queue_free()

	var vp := SubViewport.new()
	vp.size = Vector2i(2200, 1600)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_tree().root.add_child(vp)
	var menu := MENU.instantiate() as Control
	vp.add_child(menu)
	await _frames(60)
	menu.call("_on_nav_pressed", "scene") if menu.has_method("_on_nav_pressed") else menu.call("_show_scene_view")
	var view: SpawnMenuSceneView = menu.get("_scene_view")
	await _frames(60)
	vp.get_texture().get_image().save_png("%s/4_rooms.png" % _out)
	(view._furnishings_buttons[ROOM] as Button).pressed.emit()
	await _frames(60)
	vp.get_texture().get_image().save_png("%s/5_furnishings.png" % _out)
	print("[furnprobe] done")
	get_tree().quit(0)
