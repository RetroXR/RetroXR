## Windowed: a keyboard computer (a C64 in its own wedge body by default, or -- --system=vic20 on its
## stand-in), not running, and its menu's Controllers tab: the "Physical Keyboard" row and its
## Ctrl+F12 hint are there, as on a RetroKeyboard.
##   godot --path RetroXR --resolution 640x560 res://DevTools/models/wedge_keyboard_row_probe.tscn [-- --system=vic20]
## PNG: res://probe_out/wedge_keyboard_row_<system>.png (gitignored).
extends Node3D

const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const UI_SCENE := preload("res://Scenes/UI/core_options_2d.tscn")

var _failed := false


func _check(cond: bool, what: String) -> void:
	print("[wkr] %s  %s" % ["PASS" if cond else "FAIL", what])
	if not cond:
		_failed = true


func _ready() -> void:
	get_tree().create_timer(60.0).timeout.connect(func() -> void:
		print("[wkr] TIMEOUT")
		get_tree().quit(1))
	var sid := "c64"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--system="):
			sid = arg.trim_prefix("--system=")
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = sid
	sys.model_id = "c64_wedge" if sid == "c64" else str((SystemModelRegistry.rows_for(sid)[0] as Dictionary).get("id", ""))
	sys.freeze = true
	add_child(sys)
	for i in 60:
		await get_tree().process_frame
	var model := sys.get_model()
	print("[wkr] model %s, builtin keyboard %s" % [model.name if model else "none",
		str(model.builtin_keyboard()) if model else "-"])
	_check(PhysicalKeyboard.offered_for(sys), "the %s offers Physical Keyboard" % sid)
	var sv := SubViewport.new()
	sv.size = Vector2i(550, 500)
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sv)
	var ui := UI_SCENE.instantiate() as CoreOptions2D
	sv.add_child(ui)
	await get_tree().process_frame
	await get_tree().process_frame
	var snap := sys.core_options_snapshot()
	ui.populate(snap["definitions"], snap["values"], snap["controller_info"],
		sys.forced_core_options(), str(snap["unavailable"]), str(snap["core"]))
	ui.populate_keyboard(PhysicalKeyboard.offered_for(sys), PhysicalKeyboard.bound_to(sys))
	ui._tabs.current_tab = ui._controllers_tab_idx
	for f in 12:
		await get_tree().process_frame
	_check(not ui._tabs.is_tab_hidden(ui._controllers_tab_idx), "its Controllers tab is shown")
	_check(ui.find_child("PhysicalKeyboardRow", true, false) != null, "the tab has the Physical Keyboard row")
	var hint := ui.find_child("PhysicalKeyboardHint", true, false) as Label
	_check(hint != null and hint.is_visible_in_tree(), "and the Ctrl+F12 hint under it")
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://probe_out")
	sv.get_texture().get_image().save_png("res://probe_out/wedge_keyboard_row_%s.png" % sid)
	print("[wkr] RESULT=%s" % ("FAIL" if _failed else "PASS"))
	get_tree().quit(1 if _failed else 0)
