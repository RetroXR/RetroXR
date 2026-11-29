## menu_typing_probe — the keyboard after the menu is hidden with a text field in focus.
##
## In the real bedroom on a desk: opens the spawn menu, clicks into the Systems filter,
## hides the menu (by `--hide=tab`, the Tab key as the player presses it, or
## `--hide=close`, the controller's own hide), then presses W. Says where the W went
## (the filter's text) and whether walking is still blocked for typing.
## WINDOWED (a menu that draws nothing has no focus to give):
##
##     "$godot" --path RetroXR --resolution 960x600 --position 20,20 \
##         res://DevTools/room/menu_typing_probe.tscn -- --hide=tab
extends Node

const SCENE := preload("res://Scenes/BedroomScene.tscn")

var _how := "tab"


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--hide="):
			_how = a.trim_prefix("--hide=")
	get_tree().create_timer(120.0).timeout.connect(func() -> void:
		print("[typeprobe] TIMEOUT")
		get_tree().quit(1))
	AppPrefs.show_welcome = false
	add_child(SCENE.instantiate())
	var ctrl: Node3D = null
	for i in 600:
		await get_tree().process_frame
		ctrl = _controller()
		if ctrl != null and not LoadingOverlay.is_active() and i > 120:
			break
	if ctrl == null:
		print("[typeprobe] FAIL no menu controller")
		get_tree().quit(1)
		return
	ctrl.call("_show_menu")
	await _frames(30)
	var vp := ctrl.get("_viewport_node") as XRToolsViewport2DIn3D
	var menu := vp.get_scene_instance() as Control
	var field: LineEdit = null
	for node: Node in menu.find_children("*", "LineEdit", true, false):
		var e := node as LineEdit
		if e.is_visible_in_tree() and "ilter" in e.placeholder_text:
			field = e
	if field == null:
		print("[typeprobe] FAIL no filter field")
		get_tree().quit(1)
		return
	field.grab_focus()
	await _frames(5)
	var loco := get_tree().root.find_child("LocomotionManager", true, false) as LocomotionManager
	print("[typeprobe] focused: %s, walking blocked: %s" % [field.has_focus(), loco.is_blocked(LocomotionManager.CHANNEL_DESKTOP_MOVE)])
	await _key(KEY_S, "s")
	print("[typeprobe] typed into the open menu: '%s'" % field.text)

	if _how == "tab":
		await _key(KEY_TAB, "")
	else:
		ctrl.call("_hide_menu")
	await _frames(10)
	print("[typeprobe] hidden by %s: menu visible %s, field focused %s, focus owner %s, walking blocked %s" % [
		_how, vp.visible, field.has_focus(), vp.get_node("Viewport").gui_get_focus_owner(),
		loco.is_blocked(LocomotionManager.CHANNEL_DESKTOP_MOVE)])
	var before := field.text
	await _key(KEY_W, "w")
	print("[typeprobe] after W with the menu hidden: field '%s' (was '%s'), walking blocked %s" % [field.text,
		before, loco.is_blocked(LocomotionManager.CHANNEL_DESKTOP_MOVE)])
	var leaked := field.text != before or loco.is_blocked(LocomotionManager.CHANNEL_DESKTOP_MOVE)
	print("[typeprobe] %s" % ("LEAK: the hidden menu still takes the keyboard" if leaked else "OK: the keyboard is the room's again"))
	get_tree().quit(1 if leaked else 0)


func _key(code: Key, ch: String) -> void:
	for down: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.unicode = ch.unicode_at(0) if not ch.is_empty() and down else 0
		ev.pressed = down
		Input.parse_input_event(ev)
		await _frames(3)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _controller() -> Node3D:
	for n: Node in get_tree().root.find_children("*", "Node3D", true, false):
		var sc: Script = n.get_script()
		if sc != null and sc.resource_path.ends_with("spawn_menu_controller.gd"):
			return n as Node3D
	return null
