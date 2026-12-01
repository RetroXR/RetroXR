## object_menu_probe — what an object's Tab menu LOOKS like, one object at a time.
##
## Puts each object down in an empty lit scene in front of a camera, opens its menu
## the way Tab does (toggle_options_ui, else ObjectOptionsPanel for one with none of
## its own), lets it lay out, and saves the window. The before/after record for
## restyling the object menus to the menu theme. WINDOWED (headless draws nothing):
##
##     "$godot" --path RetroXR --resolution 1280x900 --position 20,20 \
##         res://DevTools/room/object_menu_probe.tscn -- --out=<dir> [--only=console,card]
extends Node3D

const SUBJECTS := [
	["console", "res://Scenes/Objects/system.tscn"],
	["card", "res://Scenes/Objects/media/memory_card.tscn"],
	["cartridge", "res://Scenes/Objects/media/cartridge.tscn"],
	["tv", "res://Scenes/Objects/tv.tscn"],
	["table", "res://Scenes/Objects/furniture/table.tscn"],
]

var _out := "user://object_menu_probe"
var _only := PackedStringArray()
var _cam: Camera3D = null
var _systemid := ""
var _tab := ""


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--only="):
			_only = a.trim_prefix("--only=").split(",", false)
		elif a.begins_with("--systemid="):
			# The console is that system (its cores and their options), not a bare box.
			_systemid = a.trim_prefix("--systemid=")
		elif a.begins_with("--tab="):
			# Open the menu's tab of that title before the picture (Options, System...).
			_tab = a.trim_prefix("--tab=")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	get_tree().create_timer(180.0).timeout.connect(func() -> void:
		print("[objmenu] TIMEOUT")
		get_tree().quit(1))
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.32, 0.30, 0.28)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.8, 0.8, 0.8)
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	add_child(sun)
	_cam = Camera3D.new()
	_cam.position = Vector3(0, 1.45, 0.9)
	_cam.fov = 70
	add_child(_cam)
	_cam.make_current()
	await _frames(30)
	# No room is loaded here: the boot curtain would stand over every picture.
	for o: StringName in LoadingOverlay.owners():
		LoadingOverlay.end(o)
	await _frames(30)
	for subject: Array in SUBJECTS:
		var id := str(subject[0])
		if not _only.is_empty() and not _only.has(id):
			continue
		await _shoot(id, str(subject[1]))
	if _only.is_empty() or _only.has("hint"):
		await _shoot_hint()
	print("[objmenu] DONE")


## The help pop-up a held thing shows (HeldHint): two rows, the VR drop combo and a
## sentence with its glyph in it, built as a grab builds them.
func _shoot_hint() -> void:
	var host := Node3D.new()
	add_child(host)
	host.global_position = Vector3(0, 1.2, -0.2)
	var hint := HeldHint.attach(host, true)
	hint._build([
		[&"drop", HeldHint.PLATFORM_VR, HeldHint.VR_DROP_GLYPHS, "Drop it", HeldHint.WHEN_HELD, false],
		[&"menu", HeldHint.PLATFORM_VR, ["quest_stick_{s}_press"], "Point and press {g} for its menu", HeldHint.WHEN_ANY, false],
	], true)
	hint._show()
	_cam.look_at(Vector3(0, 1.3, -0.2))
	await _frames(8)
	await RenderingServer.frame_post_draw
	var file := ProjectSettings.globalize_path(_out).path_join("hint.png")
	get_viewport().get_texture().get_image().save_png(file)
	print("[objmenu] wrote %s" % file)
	host.queue_free()
	get_tree().quit(0)


func _shoot(id: String, path: String) -> void:
	var thing := (load(path) as PackedScene).instantiate() as Node3D
	if thing is RigidBody3D:
		(thing as RigidBody3D).freeze = true
	if not _systemid.is_empty() and "systemid" in thing:
		thing.set("systemid", _systemid)
	add_child(thing)
	thing.global_position = Vector3(0, 1.0, -0.2)
	await _frames(20)
	if thing.has_method("toggle_options_ui"):
		thing.call("toggle_options_ui", _cam)
	else:
		ObjectOptionsPanel.toggle_for(thing, _cam)
	await _frames(45)
	if not _tab.is_empty():
		var found := false
		for node: Node in get_tree().root.find_children("*", "TabContainer", true, false):
			var tabs := node as TabContainer
			for i in tabs.get_tab_count():
				if tabs.get_tab_title(i) == _tab and tabs.is_visible_in_tree():
					tabs.current_tab = i
					found = true
		print("[objmenu] %s: tab '%s' %s" % [id, _tab, "opened" if found else "NOT FOUND"])
		await _frames(60)
	_cam.look_at(Vector3(0, 1.2, -0.2))
	await _frames(10)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var file := ProjectSettings.globalize_path(_out).path_join("%s.png" % id)
	img.save_png(file)
	print("[objmenu] wrote %s" % file)
	thing.queue_free()
	await _frames(10)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
