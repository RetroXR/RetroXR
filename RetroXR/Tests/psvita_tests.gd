## psvita_tests — the PlayStation Vita (vita3k): that it is a machine in every table,
## that the core it runs is RetroXR's build, and that its two touch surfaces reach
## the pointers they should.
##
## No core and no headset. touch/ drives the stand-in's own HandheldTouchPads and
## its trigger-on-the-back through a recording host (the RetroSystem's
## feed_touch_point) and real XRController3Ds placed in the room, whose triggers
## are set through the model's trigger_override (a controller's own reading comes
## from its tracker). Every surface is touched off its middle, right of and above
## it as seen from the FRONT, so a mirrored or flipped one reads on the wrong side.
##
##   "$godot" --headless --path RetroXR res://Tests/psvita_tests.tscn
extends "res://Tests/test_suite.gd"

## Cases in this file, NOT counting the guard below -- it is checked before it
## has recorded itself. Bump when adding.
const EXPECTED_CASES := 55

const MODEL_SCENE := "res://Scenes/Objects/system_models/psvita_primitive.tscn"

var _dir := ""


## The RetroSystem the pads feed, and what holds the Vita: VrHold reads a
## pickable's `_grab_driver`, whose primary/secondary each carry a `controller`.
class FakeHost extends Node3D:
	var is_powered_on := true
	var _grab_driver: Object = null
	## port -> index -> {uv, pressed}: each pointer's latest state.
	var pointers: Dictionary = {}
	var feeds := 0

	func feed_touch_point(port: int, index: int, uv: Vector2, pressed: bool) -> void:
		feeds += 1
		if not pointers.has(port):
			pointers[port] = {}
		pointers[port][index] = {"uv": uv, "pressed": pressed}

	func down(port: int, index: int) -> bool:
		return pointers.has(port) and (pointers[port] as Dictionary).has(index) \
			and bool(pointers[port][index]["pressed"])

	func uv(port: int, index: int) -> Vector2:
		return pointers[port][index]["uv"] if down(port, index) or (pointers.has(port) and (pointers[port] as Dictionary).has(index)) else Vector2(-1, -1)


class FakeGrab extends RefCounted:
	var controller: XRController3D = null


class FakeDriver extends RefCounted:
	var primary: FakeGrab = null
	var secondary: FakeGrab = null


func _ready() -> void:
	suite_tag = "psvita"
	get_tree().create_timer(30.0).timeout.connect(func() -> void:
		push_error("[psvita] TIMEOUT")
		get_tree().quit(1))
	_dir = OS.get_user_data_dir().path_join("__psvita_selftest")
	_remove_tree(_dir)
	DirAccess.make_dir_recursive_absolute(_dir)

	_group_tables()
	_group_info()
	_group_sources()
	_group_options()
	await _group_touch()
	_group_folders()

	_eq(_case_count(), EXPECTED_CASES, "suite/every case ran")
	_remove_tree(_dir)
	_finish()


# ── tables/ ───────────────────────────────────────────────────────────────────

func _group_tables() -> void:
	var info := SystemInfo.for_system("psvita")
	_ok(info != null, "tables/there is a descriptor")
	_eq(int(info.media_type) if info != null else -1, int(SystemInfo.MediaType.CARTRIDGE), "tables/a game card, not a disc")
	_ok(info != null and info.folder_content, "tables/and a game can be a FOLDER")
	_ok(not MediaDimensions.is_disc_system("psvita"), "tables/it takes cards")
	_eq(MediaDimensions.cart_size("psvita"), Vector3(0.022, 0.030, 0.002), "tables/a Vita card is 22 x 30 x 2 mm")
	_eq(ScreenscraperSystems.get_systemeid("psvita"), 62, "tables/ScreenScraper's PS Vita is 62")
	_eq(RommPlatforms.systemid_for({"slug": "psvita", "fs_slug": "psvita"}), "psvita", "tables/RomM's psvita slug")
	_eq(RommPlatforms.systemid_for({"slug": "playstation-vita", "fs_slug": "playstation-vita"}), "psvita",
		"tables/and its long name")
	_ok("psvita" in RaConsoles.UNSUPPORTED, "tables/RetroAchievements has no Vita console")
	_eq(CoreRecommendations.core_for("psvita"), "vita3k", "tables/the recommended core is vita3k")
	_eq(SystemIds.canonical("playstation_vita"), "psvita", "tables/libretro's id reads as ES-DE's")
	_eq(SystemMakers.maker_of("psvita"), "sony", "tables/a Sony machine")
	_ok(SystemModelRegistry.platform_is_handheld("psvita"), "tables/a handheld")
	_eq(SystemModelRegistry.platform_of("psvita_primitive"), "psvita", "tables/whose stand-in is psvita_primitive")
	_ok(bool(PowerProfiles.for_machine("psvita_primitive", "psvita").get("internal", false)),
		"tables/its battery is built in, so it is always powered")


# ── info/ ─────────────────────────────────────────────────────────────────────

func _group_info() -> void:
	var entry := CoreInfoDatabase.shared().get_by_core_name("vita3k")
	_eq(str(entry.get("systemid", "")), "psvita", "info/the overlay names the systemid psvita")
	_ok(str(entry.get("corename", "")).contains("retroXR"), "info/and is RetroXR's build's", str(entry.get("corename", "")))
	var exts := CoreInfoDatabase.extensions_for_systemid("psvita")
	for ext: String in ["vpk", "zip", "pkg", "bin"]:
		_ok(ext in exts, "info/a .%s is offered to the Vita" % ext)
	var fw := FirmwareRequirements.for_core("vita3k")
	_eq(fw.size(), 3, "info/three firmware packages")
	var paths := PackedStringArray()
	for row: Dictionary in fw:
		paths.append(str(row["path"]))
	_eq(paths, PackedStringArray(["vita3k/firmware.pup", "vita3k/preinst.pup", "vita3k/font.pup"]),
		"info/each in the core's own folder")
	_ok(not bool(fw[0]["optional"]) and not bool(fw[1]["optional"]) and bool(fw[2]["optional"]),
		"info/the firmware and preinst required, the fonts not")
	# Vita3K appends /vita3k to the system directory it is handed (system/vita3k/),
	# so its folder is system/vita3k/vita3k/: the xemu trap the other way round.
	_ok(FirmwareRequirements.destination("vita3k", paths[0]).replace("\\", "/").ends_with("system/vita3k/vita3k/firmware.pup"),
		"info/which is system/vita3k/vita3k/, where the core looks",
		FirmwareRequirements.destination("vita3k", paths[0]))


# ── sources/ ──────────────────────────────────────────────────────────────────

func _group_sources() -> void:
	_eq(CoreSources.branch_of("vita3k"), "retroxr", "sources/vita3k is built from a branch")
	_ok(CoreSources.is_released("vita3k"), "sources/which has a release")
	_ok(CoreSources.version_of("vita3k").begins_with("retroxr-vita3k-libretro-v"),
		"sources/named the way every fork's tag is", CoreSources.version_of("vita3k"))
	_eq(CoreSources.source_url("vita3k"), "https://github.com/RetroXR/vita3k-libretro/tree/" + CoreSources.version_of("vita3k"),
		"sources/so its source is the tag")
	_ok(not CoreSources.is_hidden_on("vita3k", "Android"), "sources/offered on the Quest")
	# The buildbot HAS a vita3k (its rear touchpad is L2 only), and ours replaces it.
	var mgr := CoreDownloadManager.new()
	var listing: Array[Dictionary] = [
		{"core_name": "vecx", "filename": "vecx_libretro.dll.zip", "remote_date": "2026-01-01 00:00"},
		{"core_name": "vita3k", "filename": "vita3k_libretro.dll.zip", "remote_date": "2026-11-30 00:00"},
	]
	var applied := mgr._apply_own_sources(listing)
	var rows := 0
	var row: Dictionary = {}
	for e: Dictionary in applied:
		if str(e["core_name"]) == "vita3k":
			rows += 1
			row = e
	_eq(rows, 1, "sources/one vita3k row, not the buildbot's and ours")
	if CoreSources.has("vita3k"):
		_ok(str(row.get("source", "")) == "retroxr" and str(row.get("remote_date", "")) == CoreSources.version_of("vita3k"),
			"sources/and it is ours", str(row))
	else:
		_ok(str(row.get("source", "")) != "retroxr", "sources/and it is ours", str(row))
	mgr.free()


# ── options/ ──────────────────────────────────────────────────────────────────

func _group_options() -> void:
	var pins := ForcedCoreOptions.all("vita3k", "psvita", "", [], "", [], "")
	_eq(str(pins.get("vita3k_rear_touch", "")), "pointer_port2", "options/the rear pad is port 2's pointer")
	_eq(str(pins.get("vita3k_pstv_mode", "")), "disabled", "options/and a handheld is not a PS TV")
	_ok(not ForcedCoreOptions.all("ppsspp", "psp", "", [], "", [], "").has("vita3k_rear_touch"),
		"options/another core is not told")


# ── touch/ ────────────────────────────────────────────────────────────────────

func _group_touch() -> void:
	var host := FakeHost.new()
	add_child(host)
	var model := (load(MODEL_SCENE) as PackedScene).instantiate() as RetroSystemModelPSVita
	host.add_child(model)
	await get_tree().process_frame
	model.configure_handheld_controls(host)
	var front := model.get_node("FrontTouch") as HandheldTouchPad
	var rear := model.get_node("RearTouch") as HandheldTouchPad
	_ok(front.host == host and rear.host == host, "touch/both surfaces feed the machine")

	# The screen, right of and above its middle.
	front.send_local(front.index, Vector2(0.02, -0.01), true)
	var u := host.uv(0, 0)
	_ok(host.down(0, 0) and u.x > 0.5 and u.y < 0.5, "touch/the screen is port 0 index 0, right reads right", str(u))
	front.send_local(front.index, Vector2(0.02, -0.01), false)
	_ok(not host.down(0, 0), "touch/and lifts")

	# The back, right of and above its middle as seen from the FRONT.
	var on_back := model.global_transform * (rear.position + Vector3(0.02, 0.0, -0.01))
	rear.send_local(rear.index, rear.clamped_local(on_back), true)
	u = host.uv(1, 2)
	_ok(host.down(1, 2) and u.x > 0.5 and u.y < 0.5,
		"touch/the rear pad is port 1, a fingertip index 2, in the front's orientation", str(u))
	rear.send_local(rear.index, Vector2.ZERO, false)

	# Held in two hands: each trigger is a finger on the back.
	var left := _controller(&"left_hand", Vector3(-1, 3, 0))
	var right := _controller(&"right_hand", Vector3(1, 3, 0))
	var driver := FakeDriver.new()
	driver.primary = FakeGrab.new()
	driver.primary.controller = left
	driver.secondary = FakeGrab.new()
	driver.secondary.controller = right
	host._grab_driver = driver
	_ok(model.is_holding_hand(left) and model.is_holding_hand(right), "touch/both hands hold it")
	_ok(not front._tip_on(model.global_transform * front.position, 0.01, 0.0) or front._holding(left),
		"touch/and a holding hand is passed over by the screen")

	model.trigger_override = {left.get_instance_id(): 0.9, right.get_instance_id(): 0.0}
	model._process_rear_triggers()
	_ok(host.down(1, 0) and host.uv(1, 0).x < 0.5, "touch/the left trigger puts a finger on the pad's left, index 0", str(host.uv(1, 0)))
	_ok(not host.down(1, 1), "touch/the right hand's is still up")
	model.trigger_override[right.get_instance_id()] = 0.9
	model._process_rear_triggers()
	_ok(host.down(1, 0) and host.down(1, 1) and host.uv(1, 1).x > 0.5, "touch/both fingers at once, the right on the right, index 1")

	# A swipe: the hand moves 20 mm to the device's right while the finger is down.
	var before := host.uv(1, 0)
	left.global_position += model.global_transform.basis.x * 0.02
	await get_tree().process_frame   # PokeTip caches a tip per frame
	model._process_rear_triggers()
	_ok(host.uv(1, 0).x > before.x + 0.1, "touch/the finger follows the hand across the pad", "%s -> %s" % [before, host.uv(1, 0)])

	# Between the two thresholds a finger stays where it is.
	model.trigger_override[left.get_instance_id()] = 0.5
	model._process_rear_triggers()
	_ok(host.down(1, 0), "touch/a trigger eased off part-way keeps the finger down")
	model.trigger_override[left.get_instance_id()] = 0.2
	model._process_rear_triggers()
	_ok(not host.down(1, 0) and host.down(1, 1), "touch/let go, the left finger lifts and the right stays")

	# The right hand lets go of the Vita with its trigger still held.
	driver.secondary = null
	model._process_rear_triggers()
	_ok(not host.down(1, 1), "touch/a hand that lets go of the Vita lifts its finger")

	# Switched off with a finger down: nothing is left pressed.
	model.trigger_override[left.get_instance_id()] = 0.9
	model._process_rear_triggers()
	_ok(host.down(1, 0), "touch/(a finger down again)")
	model.on_power_off()
	_ok(not host.down(1, 0), "touch/switching off lifts every finger")

	_ok((model.get_unsupported_button_mask() >> ControllerBindings.JOYPAD_L2) & 1 == 1
		and (model.get_unsupported_button_mask() >> ControllerBindings.JOYPAD_R2) & 1 == 1,
		"touch/the triggers send the core no L2/R2")
	var methods := PackedStringArray()
	for m: Dictionary in (load("res://Scripts/Objects/systems/system.gd") as Script).get_script_method_list():
		methods.append(str(m["name"]))
	_ok("feed_touch_point" in methods, "touch/RetroSystem takes a touch per port and index")
	host.queue_free()


func _controller(tracker: StringName, at: Vector3) -> XRController3D:
	var c := XRController3D.new()
	c.tracker = tracker
	add_child(c)
	c.global_position = at
	return c


# ── folders/ ──────────────────────────────────────────────────────────────────

func _group_folders() -> void:
	# A game dumped as a folder: eboot.bin at its top, sce_sys/ beside it.
	var game := _dir.path_join("Gravity Rush (USA)")
	DirAccess.make_dir_recursive_absolute(game.path_join("sce_sys"))
	_write(game.path_join("eboot.bin"))
	_write(game.path_join("sce_sys/param.sfo"))
	var rows := RomLibrary._scan_content_folders(_dir, ["Gravity Rush (USA)"] as Array[String],
		["vpk", "zip", "pkg", "bin"] as Array[String], [] as Array[String])
	_eq(rows.size(), 1, "folders/one game a folder")
	_ok(rows.size() == 1 and str(rows[0]["path"]).ends_with("eboot.bin"), "folders/handed to the core as its eboot.bin")
	_eq(RomLibrary.content_stem(game.path_join("eboot.bin")), "Gravity Rush (USA)", "folders/known by its folder's name")


func _write(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("x")
	f.close()


func _remove_tree(path: String) -> void:
	var d := DirAccess.open(path)
	if d == null:
		return
	d.include_hidden = true
	for f in d.get_files():
		d.remove(f)
	for sub in d.get_directories():
		_remove_tree(path.path_join(sub))
	DirAccess.remove_absolute(path)
