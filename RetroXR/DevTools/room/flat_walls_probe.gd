## The three rooms with Shadows at Medium, and at Off with the walls lit (before 2026-12-24) and baked (since): photographed
## and timed in ONE process, switched live as the GRAPHICS tab does. Windowed, never --headless:
##   godot --path RetroXR --resolution 1920x1080 --position 20,20 res://DevTools/room/flat_walls_probe.tscn \
##     -- --room=chicago|arcade|bedroom --out=<dir> [--gpu-index is Godot's own flag, before the --]
## The player's prefs are not written. A room is built without its PlayerRig, with a table and a Genesis in it.
extends Node3D

const TABLE := "res://imported-assets/furniture/living-room/coffee_table_midcentury_mobile.glb"
const GENESIS := "res://imported-assets/consoles/genesis/genesis_console.glb"
const FRAMES := 200
## room: scene, where the table stands, cameras (eye, look at)
const ROOMS := {
	"chicago": ["res://Scenes/Objects/room/chicago_set.tscn", Vector3(-0.4, 0, 0.4),
		[[Vector3(1.6, 1.6, 1.6), Vector3(-1.0, 0.7, -0.8)]]],
	"arcade": ["res://Scenes/Objects/room/starlight_set.tscn", Vector3(0, 0, 0),
		[[Vector3(2.2, 1.6, 2.2), Vector3(-0.6, 0.6, -0.6)]]],
	"bedroom": ["res://Scenes/BedroomScene.tscn", Vector3(0.1, 0, 0.1),
		[[Vector3(-2.25, 1.95, 1.95), Vector3(1.4, 0.55, -1.5)], [Vector3(1.9, 1.6, -1.6), Vector3(-1.6, 0.9, 1.4)]]],
}

var _qm: Node
var _cam: Camera3D


func _ready() -> void:
	get_tree().create_timer(150.0).timeout.connect(func() -> void:
		print("[probe] TIMEOUT"); get_tree().quit(1))
	_run.call_deferred()


func _run() -> void:
	var which := "chicago"
	var out := ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--room="):
			which = a.trim_prefix("--room=")
		elif a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	LoadingOverlay.suspend()
	_qm = get_node("/root/QualityManager")
	_shadows(QualityManager.ShadowQuality.MEDIUM)
	var row: Array = ROOMS[which]
	var room := (load(row[0]) as PackedScene).instantiate() as Node3D
	var rig := room.get_node_or_null("PlayerRig")
	if rig != null:
		room.remove_child(rig)
		rig.free()
	add_child(room)
	var table := (load(TABLE) as PackedScene).instantiate() as Node3D
	add_child(table)
	table.position = row[1]
	var gen := (load(GENESIS) as PackedScene).instantiate() as Node3D
	add_child(gen)
	gen.position = row[1] + Vector3.UP * 0.45
	_cam = Camera3D.new()
	_cam.near = 0.03
	_cam.fov = 72.0
	add_child(_cam)
	_cam.current = true
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	_qm.call("adjust_lights")
	print("[probe] %s on %s" % [which, RenderingServer.get_video_adapter_name()])
	await get_tree().create_timer(2.0).timeout
	# medium twice: the first pass warms the shaders, and the last says a live switch comes all the way back
	for arm: String in ["warm", "medium", "off_lit", "off_baked", "off_lit2", "off_baked2", "medium2"]:
		_shadows(QualityManager.ShadowQuality.MEDIUM if arm in ["warm", "medium", "medium2"] else QualityManager.ShadowQuality.OFF)
		if arm.begins_with("off_lit"):
			_qm.set("_baked_walls_told", false)
			_qm.emit_signal("baked_walls_changed", false)
		await get_tree().create_timer(0.6).timeout
		for c in row[2].size():
			_cam.look_at_from_position(row[2][c][0], row[2][c][1], Vector3.UP)
			await _time("%s %s cam%d" % [which, arm, c])
			if out != "" and arm != "warm":
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("%s/%s_%s_%d.png" % [out, which, arm, c])
	print("[probe] done")
	get_tree().quit(0)


## The setting without its save.
func _shadows(level: int) -> void:
	_qm.set("shadow_quality", level)
	_qm.call("apply_shadow_quality")


func _time(what: String) -> void:
	for i in 30:
		await get_tree().process_frame
	var times: Array[float] = []
	var t0 := Time.get_ticks_msec()
	while times.size() < FRAMES and Time.get_ticks_msec() - t0 < 4000:
		await get_tree().process_frame
		times.append(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()))
	times.sort()
	print("[probe] %s: GPU median %.3f ms, p90 %.3f (%d frames)" % [what, times[times.size() / 2], times[times.size() * 9 / 10], times.size()])
