## The card picture of a ready-made layout (RoomLayouts), and a look at one from anywhere in its room.
##
## Boots the layout's room as the game does, loads the layout by its slot id and draws it with SceneThumbnail, the
## code a saved slot's own picture comes from. Windowed, in a scratch home (it enters a real room, which autosaves):
##
##     "$godot" --path RetroXR --resolution 640x360 --position 20,20 res://DevTools/room/room_layout_probe.tscn -- \
##         --layout=bedroom_90s --from=-1.6,1.6,1.4 --at=0.8,0.8,-1.2 --out=C:/somewhere/card.png
extends Node

var _args := {}


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		var parts := a.trim_prefix("--").split("=", true, 1)
		_args[parts[0]] = parts[1] if parts.size() > 1 else ""
	_run.call_deferred()


func _vec(key: String, fallback: Vector3) -> Vector3:
	var n := str(_args.get(key, "")).split_floats(",")
	return Vector3(n[0], n[1], n[2]) if n.size() == 3 else fallback


func _run() -> void:
	var tree := get_tree()
	var slot := RoomLayouts.slot_of(str(_args.get("layout", "bedroom_90s")))
	var row := RoomLayouts.row(slot.trim_prefix(RoomLayouts.SLOT_PREFIX))
	if row.is_empty():
		print("[layout_probe] no such layout: %s" % slot)
		tree.quit(1)
		return
	AppPrefs.show_welcome = false
	SceneManager.auto_save_on_switch = false
	SceneManager.current_scene_id = str(row["room"])
	SceneManager.active_slots[row["room"]] = slot
	# The change of scene frees the current one, which is this node.
	tree.current_scene = null
	tree.change_scene_to_file(RoomCatalog.path_of(row["room"]))
	var waited := Time.get_ticks_msec()
	while not SceneManager.is_scene_content_ready(row["room"]):
		if Time.get_ticks_msec() - waited > 90000:
			print("[layout_probe] the room was never ready")
			tree.quit(1)
			return
		await tree.process_frame
	# The lamps, the streamed textures and what was set down all settle.
	for i in 240:
		await tree.process_frame
	print("[layout_probe] %d objects stand in %s" % [tree.get_nodes_in_group("spawned").size(), row["room"]])
	var cam := Camera3D.new()
	tree.current_scene.add_child(cam)
	cam.global_position = _vec("from", Vector3(0.0, 1.6, 1.5))
	cam.look_at(_vec("at", Vector3(0.0, 1.0, -1.0)))
	cam.current = true
	for i in 60:
		await tree.process_frame
	# The "Menu" hint a launch puts up is no part of the room.
	for n: Node in tree.root.find_children("*", "Node3D", true, false):
		if n is HeldHint:
			(n as Node3D).visible = false
	var ok := await SceneThumbnail.capture(str(_args.get("out", "user://layout.png")), true)
	print("[layout_probe] picture: %s" % ok)
	tree.quit(0 if ok else 1)
