## The old arcade behind the Starlight Arcade's STAFF ONLY door, photographed. Windowed, never --headless:
##   godot --path RetroXR --rendering-method mobile --resolution 1280x720 --position 20,20 \
##     res://DevTools/room/starlight_backroom_probe.tscn -- --out=<dir> [--state=normal|party|bright|house]
## Builds the real set and the back room where StarlightArcadeScene.tscn stands it (read off the packed scene, so a
## moved door or room shows here), then shoots: `shut` (the control: the door latched, nothing behind it drawn),
## `ajar` (the bar pushed, the door at its 30 degrees, from the room) and `peek` (close up at the gap).
extends Node3D

const ROOM_SCENE := "res://Scenes/StarlightArcadeScene.tscn"
const SET_SCENE := "res://Scenes/Objects/room/starlight_set.tscn"
const BACKROOM_SCENE := "res://Scenes/Objects/room/old_arcade_backroom.tscn"

## name: [eye, look at, fov, door degrees]
const SHOTS := {
	"shut": [Vector3(-3.2, 1.6, -1.6), Vector3(-4.6, 1.2, -4.6), 60.0, 0.0],
	"ajar": [Vector3(-3.2, 1.6, -1.6), Vector3(-4.6, 1.2, -4.6), 60.0, 30.0],
	# The leaf hangs on the left jamb and swings away: the wedge it opens is looked through from the left,
	# toward the right. `peek` from a step back, `gap` with a head at the gap, as a headset puts it.
	"peek": [Vector3(-5.2, 1.6, -3.6), Vector3(-3.2, 1.4, -8.0), 70.0, 30.0],
	"gap": [Vector3(-4.45, 1.6, -4.3), Vector3(-2.8, 1.3, -8.5), 90.0, 30.0],
}

var _out := ""
var _state := "normal"


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--state="):
			_state = a.trim_prefix("--state=")
	if _out.is_empty():
		_out = ProjectSettings.globalize_path("user://starlight_backroom_probe")
	DirAccess.make_dir_recursive_absolute(_out)
	get_tree().create_timer(60.0).timeout.connect(func() -> void:
		print("[probe] timed out"); get_tree().quit(1))
	_run.call_deferred()


func _run() -> void:
	LoadingOverlay.suspend()
	var set_node := (load(SET_SCENE) as PackedScene).instantiate() as Node3D
	set_node.name = "Set"
	add_child(set_node)
	var back := (load(BACKROOM_SCENE) as PackedScene).instantiate() as Node3D
	back.name = "OldArcade"
	back.set("door_path", NodePath("../Set/ExitDoor"))
	back.transform = _authored("OldArcade", "transform") as Transform3D
	add_child(back)
	var cam := Camera3D.new()
	add_child(cam)
	cam.current = true
	for i in 10:
		await get_tree().process_frame
	set_node.call("set_state_name", _state)
	var door := set_node.get_node_or_null("ExitDoor")
	if door == null:
		print("[probe] FAIL no ExitDoor")
		get_tree().quit(1)
		return
	var shown := {}
	for shot: String in SHOTS:
		var s: Array = SHOTS[shot]
		var deg := float(s[3])
		if deg > 0.0:
			door.call("open_to", deg, false)
		else:
			door.call("close", false)
		cam.fov = float(s[2])
		cam.look_at_from_position(s[0], s[1], Vector3.UP)
		for i in 20:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var path := _out.path_join("%s_%s.png" % [shot, _state])
		img.save_png(path)
		shown[shot] = back.visible
		print("[probe] %s: door %.1f deg, old arcade %s -> %s" % [shot, float(door.call("get_angle_deg")),
			"shown" if back.visible else "hidden", path])
	var ok: bool = not shown["shut"] and shown["ajar"] and shown["peek"] and shown["gap"]
	print("[probe] %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _authored(node_name: String, prop: String) -> Variant:
	var state := (load(ROOM_SCENE) as PackedScene).get_state()
	for i in state.get_node_count():
		if state.get_node_name(i) != node_name:
			continue
		for p in state.get_node_property_count(i):
			if state.get_node_property_name(i, p) == prop:
				return state.get_node_property_value(i, p)
	return null
