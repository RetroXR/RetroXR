## room_options_probe -- how a room looks with its Room Options changed: the real room, entered as the game enters it,
## with wallpapers, paints and floors put on it, and the page they are picked on.
##
## WINDOWED, and in a scratch home (it enters a real room: APPDATA, LOCALAPPDATA and USERPROFILE elsewhere, --xr-mode off):
##
##     "$godot" --path RetroXR --xr-mode off --resolution 640x360 --position 20,20 \
##         res://DevTools/room/room_options_probe.tscn -- --out=<folder> \
##         --set=wall_far:paper_plaid,floor:boards_oak --set=style:bedroom_blue,wall_far:brick_red --page
##
## Each `--set` is one room, from its own look: stills of it from the room's two corners. `style` is the room's look, a
## switch is `:on` or `:off`. `--room=chicago`; `--layout=<id>` stands a furnished layout in it. `--page` adds the page.
## `--shell-unshaded` with `--rendering-method mobile` is the headset's walls, and in the high-rise and the arcade `--baked`.
extends Node

## room -> [name, from, to, field of view].
const CAMERAS := {
	"bedroom": [["a", Vector3(2.35, 1.75, 1.95), Vector3(-1.7, 0.95, -1.5), 74.0], ["b", Vector3(-2.3, 1.75, -1.9), Vector3(1.7, 0.95, 1.5), 74.0]],
	"arcade": [["back", Vector3(4.9, 1.7, 3.6), Vector3(-2.6, 1.0, -3.4), 76.0], ["front", Vector3(-4.9, 1.7, -3.4), Vector3(2.4, 1.1, 3.6), 76.0],
		["sign", Vector3(1.3, 1.6, -0.9), Vector3(-0.1, 1.95, -4.5), 66.0]],
	"chicago": [["living", Vector3(2.7, 1.75, 2.6), Vector3(-2.6, 0.9, -2.4), 72.0], ["bedroom", Vector3(6.9, 1.75, 2.6), Vector3(3.9, 0.9, -1.6), 72.0]],
}
const MENU := preload("res://Scenes/UI/spawn_menu.tscn")

var _room := "bedroom"
var _layout := ""
var _out := "user://room_options_probe"
var _sets: Array[String] = []
var _page := false


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--room="):
			_room = a.trim_prefix("--room=")
		elif a.begins_with("--layout="):
			_layout = a.trim_prefix("--layout=")
		elif a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--set="):
			_sets.append(a.trim_prefix("--set="))
		elif a == "--page":
			_page = true
		elif a == "--baked":
			get_tree().node_added.connect(func(n: Node) -> void:
				if n.name == &"Set" and "force_dynamic" in n:
					n.set("force_dynamic", "off")
				elif n.name == &"Set" and "force_shadows" in n:
					n.set("force_shadows", "off")
					n.set("force_tier", "mobile"))
	get_tree().create_timer(150.0).timeout.connect(func() -> void:
		print("[optprobe] TIMEOUT")
		get_tree().quit(1))
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	AppPrefs.show_welcome = false
	SceneManager.auto_save_on_switch = false
	SceneManager.current_scene_id = _room
	SceneManager.active_slots[_room] = "clean" if _layout.is_empty() else RoomLayouts.slot_of(_layout)
	get_tree().current_scene = null
	get_tree().change_scene_to_file(RoomCatalog.path_of(_room))
	while not SceneManager.is_scene_content_ready(_room):
		await get_tree().process_frame
	await _frames(120)
	var root := get_tree().current_scene
	var options := RoomOptions.ensure(root, _room)
	# The high-rise draws the room its player is in: this camera is the player's.
	var player := Camera3D.new()
	root.add_child(player)
	player.make_current()
	var eyes: Array = []
	for view: Array in CAMERAS[_room]:
		var vp := SubViewport.new()
		vp.size = Vector2i(1200, 800)
		vp.msaa_3d = Viewport.MSAA_4X
		vp.world_3d = get_tree().root.world_3d
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		get_tree().root.add_child(vp)
		var cam := Camera3D.new()
		cam.fov = view[3]
		vp.add_child(cam)
		cam.look_at_from_position(view[1], view[2])
		eyes.append([view[0], vp])
	for i in _sets.size():
		var style := ""
		var values := {}
		for pair: String in _sets[i].split(",", false):
			var at := pair.find(":")
			var to := pair.substr(at + 1)
			if pair.substr(0, at) == "style":
				style = to
			else:
				values[pair.substr(0, at)] = (to == "on") if to in ["on", "off"] else to
		options.pick_style(style)
		options.apply(values)
		await _frames(50)
		for eye: Array in eyes:
			player.global_transform = (eye[1] as SubViewport).get_camera_3d().global_transform
			await _frames(30)
			(eye[1] as SubViewport).get_texture().get_image().save_png("%s/%s_%d_%s.png" % [_out, _room, i, eye[0]])
		print("[optprobe] %d: style '%s' %s" % [i, style, values])
	for eye: Array in eyes:
		(eye[1] as SubViewport).queue_free()
	if _page:
		await _shoot_page(root)
	get_tree().quit(0)


func _shoot_page(root: Node) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(2200, 1800)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_tree().root.add_child(vp)
	var menu := MENU.instantiate() as Control
	vp.add_child(menu)
	await _frames(60)
	var view: SpawnMenuSceneView = menu.get("_scene_view")
	view.options_page().root_override = root
	view.options_page().room_override = _room
	menu.call("_on_nav_pressed", "scene") if menu.has_method("_on_nav_pressed") else menu.call("_show_scene_view")
	view._tabs.current_tab = SpawnMenuSceneView.OPTIONS_TAB
	await _frames(40)
	vp.get_texture().get_image().save_png("%s/%s_page.png" % [_out, _room])
	for control: Control in [view.options_page().control_of("wall_far"), view.options_page().control_of("living_walls"),
			view.options_page().control_of("floor") if _room == "arcade" else null]:
		if control is VRDropdown:
			(control as VRDropdown)._on_toggle_pressed()
			await _frames(20)
			vp.get_texture().get_image().save_png("%s/%s_list.png" % [_out, _room])
	print("[optprobe] page: %s" % view.active_scroll())
