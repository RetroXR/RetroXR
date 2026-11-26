## menu_look_probe — how every page of the spawn menu LOOKS, in one pass.
##
## The before/after record for a restyle: the real menu at its real size in a
## viewport of its own, each top-level page shown in turn and, on a page that
## hosts sub-tabs, each of those. One PNG a page, at the menu's logical size.
##
## WINDOWED (headless draws nothing):
##
##     "$godot" --path RetroXR --resolution 640x480 --position 20,20 \
##         res://DevTools/room/menu_look_probe.tscn -- --out=/tmp/menu_look
##
## `--size=1600x1100` is the panel's size in viewport pixels, which the player
## can drag from 1600x1100 to 4000x2600 (CurvedPanel): a layout is not checked
## until it has been seen at both ends. `--only=SPAWN,OPTIONS` keeps it to some pages; `--theme=<id>` shows a menu
## theme other than the player's (not saved). It presses nothing but navigation.
## The pages are the machine's own: its systems, its games, its mods.
extends Node

const MENU := preload("res://Scenes/UI/spawn_menu.tscn")
var _size := Vector2i(2200, 1800)

var _out := "user://menu_look_probe"
var _only := PackedStringArray()
var _sub: SubViewport = null
var _menu: Control = null
var _shots := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--only="):
			_only = a.trim_prefix("--only=").to_upper().split(",", false)
		elif a.begins_with("--size="):
			var parts := a.trim_prefix("--size=").split("x")
			if parts.size() == 2:
				_size = Vector2i(int(parts[0]), int(parts[1]))
		elif a.begins_with("--theme="):
			_set_theme(a.trim_prefix("--theme="))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	get_tree().create_timer(300.0).timeout.connect(func() -> void:
		print("[lookprobe] TIMEOUT")
		get_tree().quit(1))

	_sub = SubViewport.new()
	_sub.size = _size
	_sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_sub.transparent_bg = false
	add_child(_sub)
	_menu = MENU.instantiate() as Control
	_sub.add_child(_menu)
	await _settle(90)

	for page: Dictionary in _pages():
		var label := str(page["label"])
		if not _only.is_empty() and not _only.has(label.to_upper()):
			continue
		(page["button"] as BaseButton).pressed.emit()
		await _settle(40)
		var tabs := _visible_tabs()
		if tabs == null:
			await _shoot(label)
			continue
		for i in tabs.get_tab_count():
			if tabs.is_tab_hidden(i):
				continue
			tabs.current_tab = i
			await _settle(30)
			await _shoot("%s_%s" % [label, tabs.get_tab_title(i)])
	print("[lookprobe] wrote %d stills to %s" % [_shots, ProjectSettings.globalize_path(_out)])
	get_tree().quit(0)


## A theme for this run only. Asked for by name, so the probe still loads on a
## build from before menu themes.
func _set_theme(theme_id: String) -> void:
	var script: Script = load("res://Scripts/UI/theme/menu_theme.gd") \
		if ResourceLoader.exists("res://Scripts/UI/theme/menu_theme.gd") else null
	if script == null or not script.has_method("use"):
		print("[lookprobe] no menu themes in this build; --theme ignored")
		return
	script.call("use", theme_id)
	print("[lookprobe] theme: ", theme_id)


## The menu's top-level pages, in the order it shows them: {label, button}.
## Asked of the menu where it can say (`nav_pages`), else read off its nav bar.
func _pages() -> Array:
	if _menu.has_method("nav_pages"):
		return _menu.call("nav_pages")
	var out: Array = []
	for name: String in ["SPAWN", "SCENE", "NET", "MODS", "CORES", "CONTROLS",
			"GRAPHICS", "OPTIONS", "ABOUT"]:
		for node: Node in _menu.find_children("*", "Button", true, false):
			var b := node as Button
			if b.text == name and b.is_visible_in_tree():
				out.append({"label": name, "button": b})
				break
	return out


## The outermost TabContainer on screen, or null for a page with no sub-tabs.
func _visible_tabs() -> TabContainer:
	for node: Node in _menu.find_children("*", "TabContainer", true, false):
		var t := node as TabContainer
		if t.is_visible_in_tree():
			return t
	return null


func _shoot(shot: String) -> void:
	await RenderingServer.frame_post_draw
	var img := _sub.get_texture().get_image()
	# At the menu's logical size (its ui_scale is 2), which is what it is laid out in.
	@warning_ignore("integer_division")
	img.resize(_size.x / 2, _size.y / 2, Image.INTERPOLATE_LANCZOS)
	var file := "%02d_%s.png" % [_shots, shot.to_lower().replace(" ", "_").replace("/", "")]
	var err := img.save_png(_out.path_join(file))
	if err != OK:
		print("[lookprobe] could not write %s (%s)" % [file, error_string(err)])
		return
	_shots += 1
	print("[lookprobe] ", file)


func _settle(frames: int) -> void:
	for i in frames:
		await get_tree().process_frame
