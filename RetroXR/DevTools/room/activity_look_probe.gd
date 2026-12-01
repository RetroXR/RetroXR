## How background activity LOOKS on the menu: the status line along its bottom
## edge, the Activity page and its button, with jobs that are made up here (no
## server, no download). Windowed only, on the menu's real quad.
##
##   "$godot" --path RetroXR --resolution 1280x900 --position 20,20 \
##       res://DevTools/room/activity_look_probe.tscn -- --out=<dir>
##
## `--theme=classic` wears another theme (in memory only); `--size=1600x1100` or
## `4000x2600` is the panel's own pixel size, its smallest and largest.
## `--page=<id>` opens that page first (the default is the page the menu opens
## on; `activity` is the Activity page).
##
## Writes idle.png (nothing going on), busy.png (three downloads, a sync and a
## scrape), note.png and failed_note.png (a notice over them), failed.png (all
## ended, one failure nobody has looked at) and prints what the line says.
extends Node3D

const VIEWPORT_2D_IN_3D := preload("res://addons/godot-xr-tools/objects/viewport_2d_in_3d.tscn")
const SPAWN_MENU := preload("res://Scenes/UI/spawn_menu.tscn")

var _out := "user://activity_look"
var _size := Vector2(2200, 1800)
var _page := ""


func _ready() -> void:
	AppPrefs.menu_theme = ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--theme="):
			AppPrefs.menu_theme = a.trim_prefix("--theme=")
		elif a.begins_with("--page="):
			_page = a.trim_prefix("--page=")
		elif a.begins_with("--size="):
			var parts := a.trim_prefix("--size=").split("x")
			_size = Vector2(float(parts[0]), float(parts[1]))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	get_tree().create_timer(90.0).timeout.connect(func() -> void:
		print("[activity] TIMEOUT")
		get_tree().quit(1))
	await get_tree().process_frame
	for owner: Variant in LoadingOverlay.owners():
		LoadingOverlay.end(owner)

	var camera := Camera3D.new()
	camera.position = Vector3(0, 0, 0.83)
	camera.fov = 60.0
	add_child(camera)
	camera.make_current()

	var panel := VIEWPORT_2D_IN_3D.instantiate() as XRToolsViewport2DIn3D
	panel.name = "SpawnMenuViewport"
	panel.screen_size = Vector2(1.1, 1.1 * _size.y / _size.x)
	panel.viewport_size = _size
	panel.unshaded = true
	panel.transparent = XRToolsViewport2DIn3D.TransparancyMode.TRANSPARENT
	panel.update_mode = XRToolsViewport2DIn3D.UpdateMode.UPDATE_ALWAYS
	panel.scene = SPAWN_MENU
	add_child(panel)
	await _settle(90)
	var menu := panel.get_scene_instance() as Control
	if not _page.is_empty():
		menu.call("show_page", _page)
		await _settle(20)

	await _shoot("idle", menu)

	Activity.begin("romm:dl:1", "download", "Air Combat (USA)", {"group": "romm:dl", "progress": 0.42,
		"detail": "Downloading · 310 MB of 740 MB", "figure": "42%", "cancel": func() -> void: pass})
	Activity.begin("romm:dl:2", "download", "Crash Team Racing", {"group": "romm:dl", "progress": 0.10,
		"detail": "Downloading · 60 MB of 600 MB", "figure": "10%", "cancel": func() -> void: pass})
	Activity.queue("romm:dl:3", "download", "Final Fantasy VIII (Disc 2)", {"group": "romm:dl",
		"detail": "Waiting · 680 MB", "cancel": func() -> void: pass})
	Activity.begin("romm:sync:psx", "sync", "Syncing PlayStation", {"group": "romm:sync", "progress": 0.09,
		"figure": "1,000 / 10,716", "cancel": func() -> void: pass})
	Activity.begin("scrape", "scrape", "Scraping", {"progress": 0.3, "figure": "12 / 40",
		"detail": "3 running, 2 failed", "cancel": func() -> void: pass})
	await _shoot("busy", menu)

	# The Scraping job opened to its Details: each game and its files, then what waits.
	Activity.set_parts("scrape", SpawnMenu2D.scrape_parts([
		{"rom": "C:/roms/psx/Spyro the Dragon (USA).chd", "systemid": "psx", "stage": ScrapeQueue.STAGE_MEDIA,
			"files": {"wheel": ScrapeQueue.FILE_DONE, "label": ScrapeQueue.FILE_DONE, "manual": ScrapeQueue.FILE_LOADING,
				"box_back": ScrapeQueue.FILE_WAITING, "box_side": ScrapeQueue.FILE_WAITING, "box_front": ScrapeQueue.FILE_WAITING}},
		{"rom": "C:/roms/psx/Tekken 3 (USA).chd", "systemid": "psx", "stage": ScrapeQueue.STAGE_ASKING, "files": {}},
		{"rom": "C:/roms/psx/Wipeout XL (USA).chd", "systemid": "psx", "stage": ScrapeQueue.STAGE_READING, "files": {}},
	], 25, ["C:/roms/psx/Crash Bandicoot (USA).chd", "C:/roms/psx/Gran Turismo (USA).chd", "C:/roms/psx/Parasite Eve (USA).chd"]))
	# The page brings itself up to date a frame later: the button is there then.
	await _settle(3)
	var view := menu.find_child("ActivityView", true, false)
	if view != null:
		for btn: Button in view.find_children("*", "Button", true, false):
			if btn.text == "Details":
				btn.pressed.emit()
	await _shoot("scrape_details", menu)

	Activity.note("Drop Item From Hand First")
	await _shoot("note", menu)
	Activity.note("Could not delete Spyro the Dragon", ActivityLog.Tone.FAILED)
	await _shoot("failed_note", menu)
	Activity.clear_note("")

	Activity.done("romm:dl:1", "downloaded")
	Activity.done("romm:dl:2", "downloaded")
	Activity.fail("romm:dl:3", "connection lost")
	Activity.done("romm:sync:psx", "12 new games")
	Activity.done("scrape", "38 games scraped, 2 failed")
	await _shoot("failed", menu)
	get_tree().quit(0)


func _shoot(shot: String, menu: Control) -> void:
	await _settle(12)
	await RenderingServer.frame_post_draw
	var err := get_viewport().get_texture().get_image().save_png(_out.path_join(shot + ".png"))
	var line := menu.get("_status_line") as MenuStatusLine
	print("[activity] %s.png %s: the line says '%s'" % [shot, error_string(err),
		str(line.said()["text"]) if line != null else "(no status line)"])


func _settle(frames: int) -> void:
	for i in frames:
		await get_tree().process_frame
