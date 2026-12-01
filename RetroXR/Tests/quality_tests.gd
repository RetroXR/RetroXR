## quality_tests — the GRAPHICS tab's decisions in QualityManager, with no headset.
##
##   "$godot" --headless --path RetroXR res://Tests/quality_tests.tscn
##   "$godot" --headless --path RetroXR res://Tests/quality_tests.tscn -- --only=persist
##
## What a preset drives and what it never touches, that moving any one row makes
## the preset Custom, the clamps on every setter and on a hand-edited prefs file,
## which headset a model string names (3S before 3), where each device starts and
## that a saved file outranks that start, what an unsupported setting stands down
## to, and how a light and an Environment are configured from the tier.
##
## Pure decisions run on a FRESH QualityManager that never enters the tree (its
## _ready would read the player's prefs and push them at the viewport). Setters
## need the tree, so those run on the live autoload, whose fields and
## Engine.max_fps are put back afterwards. Both write the player's real
## user://graphics_prefs.json, which is snapshotted and restored byte for byte.
##
## Not covered: anything that needs OpenXR initialised (eye buffer, refresh rate,
## foveation) beyond "not offered on a desktop", and how a tier looks.
extends "res://Tests/test_suite.gd"

const QM := preload("res://Scripts/Rendering/quality_manager.gd")

## The live autoload's fields this suite moves, put back as found.
const LIVE_FIELDS := ["msaa_3d", "post_aa", "preset", "shadow_quality", "ao_quality",
	"frame_cap", "auto_adjust", "glow_enabled", "screen_lights_enabled",
	"device", "path_tracing", "pt_bounces", "pt_samples", "upscaler", "render_scale"]

var _only := ""
var _live: Node = null
var _saved_file: Variant = null
var _saved_live := {}
var _saved_max_fps := 0


func _ready() -> void:
	suite_tag = "quality"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			_only = arg.substr("--only=".length())
	get_tree().create_timer(60.0).timeout.connect(func() -> void:
		print("[quality] TIMEOUT")
		_restore()
		get_tree().quit(1))

	_live = get_node_or_null("/root/QualityManager")
	_ok(_live != null, "setup/the QualityManager autoload is running")
	if _live == null:
		_finish()
		return
	_snapshot()

	_group_presets()
	_group_custom()
	_group_clamps()
	_group_persist()
	_group_device()
	_group_effective()
	_group_lights()
	_group_foveation()
	_group_auto()
	_group_governor_line()
	_group_up()
	await _group_rtx()
	await _group_decals()

	_restore()
	_finish()


## Group filter on the check's own name, as the other suites do it.
func _wanted(what: String) -> bool:
	return _only.is_empty() or what.begins_with(_only)


func _fresh() -> Node:
	return QM.new()


func _snapshot() -> void:
	_saved_file = _snapshot_file(QM.PREFS_PATH)
	for key: String in LIVE_FIELDS:
		_saved_live[key] = _live.get(key)
	_saved_max_fps = Engine.max_fps


func _restore() -> void:
	if _live == null or _saved_live.is_empty():
		return
	for key: String in _saved_live:
		_live.set(key, _saved_live[key])
	_live.apply_msaa()
	_live.apply_post_aa()
	_live.apply_shadow_quality()
	_live.apply_ao_quality()
	_live.apply_path_tracing()
	Engine.max_fps = _saved_max_fps
	_restore_file(QM.PREFS_PATH, _saved_file)
	_saved_live.clear()


# ── presets/ ─────────────────────────────────────────────────────────────────

func _group_presets() -> void:
	for level: int in [QM.Preset.LOW, QM.Preset.MEDIUM, QM.Preset.HIGH]:
		var qm := _fresh()
		qm.render_scale = 1.3
		qm.eye_buffer_scale = 1.6
		qm.apply_preset(level, false)
		var row: Dictionary = QM.PRESETS[level]
		var tier: String = QM.Preset.keys()[level]
		_eq(qm.preset, level, "presets/%s is the preset it was asked for" % tier)
		_ok(qm.msaa_3d == row["msaa"] and qm.post_aa == row["post_aa"]
				and qm.shadow_quality == row["shadows"],
			"presets/%s drives MSAA, post AA and shadows to its row" % tier,
			"msaa %d post %d shadows %d" % [qm.msaa_3d, qm.post_aa, qm.shadow_quality])
		# AO is Forward+ only, so a preset must not switch on what the backend ignores.
		var want_ao: int = row["ao"] if qm.supports_post_effects() else QM.AOQuality.OFF
		_eq(qm.ao_quality, want_ao, "presets/%s sets AO only where the backend has it" % tier)
		_ok(qm.render_scale == 1.3 and qm.eye_buffer_scale == 1.6,
			"presets/%s never moves render scale or the eye buffer" % tier)
		qm.free()

	# CUSTOM has no row: it names the state, and changes nothing.
	var custom := _fresh()
	custom.apply_preset(QM.Preset.HIGH, false)
	custom.apply_preset(QM.Preset.CUSTOM, false)
	_ok(custom.preset == QM.Preset.CUSTOM and custom.shadow_quality == QM.ShadowQuality.HIGH
			and custom.msaa_3d == QM.PRESETS[QM.Preset.HIGH]["msaa"],
		"presets/Custom is a name for the rows as they stand, not a tier of its own")
	custom.free()


# ── custom/ — any row off its preset makes the preset Custom ─────────────────

func _group_custom() -> void:
	var rows := {
		"MSAA": func() -> void: _live.set_msaa(Viewport.MSAA_2X),
		"post AA": func() -> void: _live.set_post_aa(QM.PostAA.FXAA),
		"shadows": func() -> void: _live.set_shadow_quality(QM.ShadowQuality.LOW),
		"AO": func() -> void: _live.set_ao_quality(QM.AOQuality.LOW),
		"glow": func() -> void: _live.set_glow_enabled(false),
		"screen lights": func() -> void: _live.set_screen_lights_enabled(false),
	}
	for label: String in rows:
		_live.apply_preset(QM.Preset.HIGH, false)
		(rows[label] as Callable).call()
		_eq(_live.preset, QM.Preset.CUSTOM, "custom/moving %s makes the preset Custom" % label)

	# The control: the automatic adjuster is not a quality row, so it leaves the preset alone.
	_live.apply_preset(QM.Preset.HIGH, false)
	_live.set_auto_adjust(true)
	_eq(_live.preset, QM.Preset.HIGH, "custom/auto adjust is not a quality row and keeps the preset")
	_live.set_auto_adjust(false)


# ── clamps/ — every setter keeps its value in range ──────────────────────────

func _group_clamps() -> void:
	_live.set_shadow_quality(17)
	_eq(_live.shadow_quality, QM.ShadowQuality.HIGH, "clamps/a shadow tier past HIGH is HIGH")
	_live.set_msaa(-1)
	_eq(_live.msaa_3d, Viewport.MSAA_DISABLED, "clamps/MSAA below off is off")
	# Under no XR runtime the cap is Engine.max_fps itself.
	_live.set_frame_cap(60)
	_eq(Engine.max_fps, 60, "clamps/a frame cap is the engine's max_fps off a headset")
	_live.set_frame_cap(-30)
	_ok(_live.frame_cap == 0 and Engine.max_fps == 0, "clamps/a negative frame cap is uncapped")


# ── persist/ — the prefs file, both ways ─────────────────────────────────────

func _group_persist() -> void:
	# A preset and one row moved off it, saved by the live manager and read back
	# by a fresh one: the row, the rest of the preset, and that it is Custom.
	_live.apply_preset(QM.Preset.MEDIUM, false)
	_live.set_shadow_quality(QM.ShadowQuality.HIGH)
	var back := _fresh()
	back.load_prefs()
	_ok(back.preset == QM.Preset.CUSTOM and back.shadow_quality == QM.ShadowQuality.HIGH
			and back.msaa_3d == QM.PRESETS[QM.Preset.MEDIUM]["msaa"]
			and back.post_aa == QM.PRESETS[QM.Preset.MEDIUM]["post_aa"],
		"persist/a preset with one row moved comes back Custom, the row and the rest kept",
		"preset %d shadows %d msaa %d post %d" % [back.preset, back.shadow_quality,
			back.msaa_3d, back.post_aa])
	# A file on disk outranks the device's starting point for ever after.
	back.device = QM.Device.QUEST_2
	back.eye_buffer_scale = 1.6
	back.apply_device_defaults()
	_eq(back.eye_buffer_scale, 1.6, "persist/with a prefs file the device default stands aside")
	back.free()

	# A hand-edited file: every value out of range, and a bool that is a string.
	var f := FileAccess.open(QM.PREFS_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({
		"msaa_3d": 99, "post_aa": 7, "preset": 42, "shadow_quality": -3, "ao_quality": 9,
		"frame_cap": -30, "zoom": 50.0, "render_scale": 9.0, "eye_buffer_scale": 9.0,
		"display_rate": -5.0, "cpu_level": 10, "gpu_level": -10, "foveation_level": 12,
		"auto_adjust": 0,
		"glow_enabled": "yes", "screen_lights_enabled": 0,
	}))
	f.close()
	var odd := _fresh()
	var glow_default: bool = odd.glow_enabled
	var lights_default: bool = odd.screen_lights_enabled
	odd.load_prefs()
	_ok(odd.msaa_3d == Viewport.MSAA_8X and odd.post_aa == QM.PostAA.SMAA
			and odd.preset == QM.Preset.CUSTOM and odd.shadow_quality == QM.ShadowQuality.OFF
			and odd.ao_quality == QM.AOQuality.HIGH,
		"persist/an out-of-range tier loads clamped into range",
		"msaa %d post %d preset %d shadows %d ao %d" % [odd.msaa_3d, odd.post_aa, odd.preset,
			odd.shadow_quality, odd.ao_quality])
	_ok(odd.frame_cap == 0 and odd.zoom == QM.ZOOM_MAX and odd.display_rate == 0.0
			and odd.eye_buffer_scale == QM.EYE_BUFFER_SCALE_MAX,
		"persist/so do the frame cap, zoom, refresh rate and eye buffer")
	_eq(odd.foveation_level, QM.Foveation.MAX, "persist/and the foveation level")
	# Forced to 1.0 off Forward+, so a desktop value synced to a headset cannot
	# bring the broken scaling path back with it.
	var want_scale: float = QM.RENDER_SCALE_MAX if odd.supports_post_effects() else 1.0
	_eq(odd.render_scale, want_scale, "persist/render scale is clamped on Forward+ and 1.0 elsewhere")
	_ok(odd.glow_enabled == glow_default and odd.screen_lights_enabled == lights_default and not odd.auto_adjust,
		"persist/a switch that is not a bool in the file keeps its default")
	odd.free()

	# No file at all: nothing is loaded, and the device default is where it starts.
	_restore_file(QM.PREFS_PATH, null)
	var first := _fresh()
	first.load_prefs()
	first.device = QM.Device.QUEST_2
	first.apply_device_defaults()
	_eq(first.eye_buffer_scale, 1.0, "persist/a first launch takes the device's starting eye buffer")
	first.free()


# ── device/ — which headset a string names, and where each starts ────────────

func _group_device() -> void:
	var probe := _fresh()
	var names := {
		"Oculus Quest 3S": QM.Device.QUEST_3S,
		"quest3s": QM.Device.QUEST_3S,
		"Meta Quest 3": QM.Device.QUEST_3,
		"Adreno (TM) 740": QM.Device.QUEST_3,
		"Quest 2": QM.Device.QUEST_2,
		"Adreno (TM) 650": QM.Device.QUEST_2,
		"GenericDevice": QM.Device.UNKNOWN,
		"": QM.Device.UNKNOWN,
		# What XR_META_headset_id really answers on a Quest 2: a per-device UUID.
		"3f2a1c9e-5b7d-4e2a-9c1f-8d6e4b2a7c10": QM.Device.UNKNOWN,
	}
	for id: String in names:
		_eq(probe.device_from_id(id), names[id], "device/'%s' names %s" % [id,
			QM.Device.keys()[names[id]]])
	probe.free()

	var starts := {
		QM.Device.QUEST_2: 1.0, QM.Device.UNKNOWN: 1.0,
		QM.Device.QUEST_3: 1.75, QM.Device.QUEST_3S: 1.75,
		QM.Device.DESKTOP: QM.EYE_BUFFER_PANEL,
	}
	# The Quest 3 and 3S move MSAA off their preset's 4x; everyone else keeps what is set.
	var msaa_starts := {QM.Device.QUEST_3: Viewport.MSAA_2X, QM.Device.QUEST_3S: Viewport.MSAA_2X}
	for dev: int in starts:
		var qm := _fresh()
		qm.eye_buffer_scale = 1.9
		qm.msaa_3d = Viewport.MSAA_4X
		qm.preset = QM.Preset.LOW
		qm.glow_enabled = true
		qm.device = dev
		qm.apply_device_defaults()
		# Every headset starts with glow OFF; only the desktop keeps it.
		var want_glow := dev == QM.Device.DESKTOP
		_ok(qm.glow_enabled == want_glow,
			"device/%s starts with glow %s" % [QM.Device.keys()[dev],
				"on" if want_glow else "off"],
			"got glow %s" % qm.glow_enabled)
		_ok(is_equal_approx(qm.eye_buffer_scale, starts[dev]),
			"device/%s starts at eye buffer x%.3f" % [QM.Device.keys()[dev], starts[dev]],
			"got x%.3f" % qm.eye_buffer_scale)
		var want_msaa: int = msaa_starts.get(dev, Viewport.MSAA_4X)
		var want_preset: int = QM.Preset.CUSTOM if msaa_starts.has(dev) else QM.Preset.LOW
		_ok(qm.msaa_3d == want_msaa and qm.preset == want_preset,
			"device/%s starts at MSAA %d, preset %s" % [QM.Device.keys()[dev], want_msaa,
				QM.Preset.keys()[want_preset]],
			"got MSAA %d preset %d" % [qm.msaa_3d, qm.preset])
		qm.free()

	if _live.is_desktop():
		_eq(_live.detect_device(), QM.Device.DESKTOP, "device/a desktop run is the desktop")


# ── effective/ — what an unsupported setting stands down to ──────────────────

func _group_effective() -> void:
	var qm := _fresh()
	qm.post_aa = QM.PostAA.SMAA
	_eq(qm.effective_post_aa(), QM.PostAA.SMAA if qm.supports_smaa() else QM.PostAA.FXAA,
		"effective/SMAA stands down to FXAA, not to nothing, where it cannot run")
	qm.post_aa = QM.PostAA.FXAA
	_eq(qm.effective_post_aa(), QM.PostAA.FXAA, "effective/FXAA is FXAA everywhere")
	qm.post_aa = QM.PostAA.OFF
	_eq(qm.effective_post_aa(), QM.PostAA.OFF, "effective/and off is off")
	qm.render_scale = 1.3
	_eq(qm.effective_render_scale(), 1.3 if qm.supports_render_scale() else 1.0,
		"effective/render scale is 1.0 wherever scaling the 3D pass is unsafe")
	_eq(qm.render_scale, 1.3, "effective/and the stored preference is left alone")
	qm.foveation_level = QM.Foveation.OFF
	_eq(qm.stencil_safe(), qm.supports_post_effects(),
		"effective/stencil materials only on Forward+ with foveation off")
	qm.foveation_level = QM.Foveation.HIGH
	_ok(not qm.stencil_safe(), "effective/and never under foveation")
	qm.shadow_quality = QM.ShadowQuality.OFF
	_ok(not qm.shadows_enabled(), "effective/shadow tier OFF casts nothing")
	qm.shadow_quality = QM.ShadowQuality.LOW
	_ok(qm.shadows_enabled(), "effective/and LOW casts")
	qm.free()

	if _live.is_desktop():
		_ok(not _live.supports_eye_buffer_scale() and not _live.supports_auto_adjust()
				and not _live.supports_foveation(),
			"effective/a desktop offers no eye buffer, auto adjust or foveation")


# ── auto/ — the player's switch on the quality governor ───────────────────────

## Stands in for QualityManager under a governor: it records the levers pulled.
class FakeQuality extends Node:
	var eye_buffer_scale := 1.75
	var msaa_3d := 1
	var foveation_level := 2
	var cull := -1.0
	var eye := -1.0
	var msaa_restored := 0
	func set_runtime_detail_cull(k: float) -> void: cull = k
	func set_runtime_eye_ceiling(c: float) -> void: eye = c
	func apply_msaa() -> void: msaa_restored += 1
	func effective_display_rate() -> float: return 72.0


func _group_auto() -> void:
	var first := _fresh()
	_ok(not first.auto_adjust, "auto/off by default")
	first.free()
	_live.set_auto_adjust(true)
	var back := _fresh()
	back.load_prefs()
	_ok(back.auto_adjust, "auto/switched on, it is saved on")
	back.free()
	_live.set_auto_adjust(false)
	_ok(not JsonStore.read_dict(QM.PREFS_PATH, "quality").has("cpu_level"),
		"auto/the retired performance levels are no longer written")

	var gov_script := QM.QUALITY_GOVERNOR
	gov_script.curtain_up = 0
	# The old per-room levels file is deleted, once, at the first room.
	var old_levels: Variant = _snapshot_file(gov_script.OLD_LEVELS_PATH)
	JsonStore.write_dict(gov_script.OLD_LEVELS_PATH, {"quality_tests_room": 6}, "quality")
	gov_script._old_memory_gone = false
	var fake := FakeQuality.new()
	var gov: Node = gov_script.new()
	gov.set("qm", fake)
	gov.set("on", false)
	gov.set("gpu_ms_test", 0.0)
	add_child(fake)
	add_child(gov)
	gov.set_process(false)
	gov.call("room_entered", "quality_tests_room")
	_ok(not FileAccess.file_exists(gov_script.OLD_LEVELS_PATH), "auto/the old per-room levels file is deleted")
	_ok(fake.cull < 0.0 and fake.eye < 0.0 and int(gov.get("_level")) == 0, "auto/a room starts at the player's settings")
	gov.set("_armed", true)
	for i in 40:
		gov.call("_process", 0.5)
	_ok(fake.cull < 0.0 and int(gov.get("_level")) == 0, "auto/off, a room at 2 fps is left alone")
	gov.call("set_on", true)
	_ok(int(gov.get("_level")) == 0 and fake.cull < 0.0, "auto/switched on, it starts from the player's settings too")
	for i in 40:
		gov.call("_process", 0.5)
	_ok(int(gov.get("_level")) > 0, "auto/and a slow room steps down (the control)")
	gov.call("set_on", false)
	_ok(fake.cull == -1.0 and fake.eye == -1.0 and fake.msaa_restored == 1 and int(gov.get("_level")) == 0,
		"auto/switched off, the player's own settings come back at once")
	gov.call("room_entered", "quality_tests_room_2")
	_ok(int(gov.get("_level")) == 0, "auto/the next room starts from the player's settings: nothing is remembered")
	fake.eye_buffer_scale = 2.0
	gov.call("set_on", true)

	# Behind a loading curtain nothing is judged, however slow; it counts once the curtain is down.
	gov_script.curtain_up = 1
	gov.set("_armed", true)
	gov.set("_wait", 0.0)
	for i in 40:
		gov.call("_process", 0.5)
	_ok(int(gov.get("_level")) == 0 and str((gov.call("status") as Dictionary)["state"]) == "loading",
		"auto/behind a loading curtain a slow room is not stepped down", "level %d" % int(gov.get("_level")))
	gov_script.curtain_up = 0
	for i in 40:
		gov.call("_process", 0.5)
	_ok(int(gov.get("_level")) > 0, "auto/with the curtain down it is (the control)")
	var st: Dictionary = gov.call("status")
	_ok(int(st["level"]) == int(gov.get("_level")) and float(st["fps"]) > 0.0 and float(st["eye_set"]) == 2.0,
		"auto/its live state says the step, the frame rate and the player's eye buffer", str(st))
	# Asked for real (no switch), the governor finds the LoadingOverlay autoload by name.
	gov_script.curtain_up = -1
	LoadingOverlay.begin(&"quality_tests_curtain", "test")
	_ok(bool(gov_script._curtain()), "auto/it sees a real loading curtain")
	LoadingOverlay.end(&"quality_tests_curtain")
	gov.free()
	fake.free()
	_restore_file(gov_script.OLD_LEVELS_PATH, old_levels)
	gov_script._old_memory_gone = true
	_live.apply_msaa()


# ── up/ — the governor steps back up once the GPU has room ────────────────────

func _group_up() -> void:
	var gov_script := QM.QUALITY_GOVERNOR
	gov_script.curtain_up = 0
	var fake := FakeQuality.new()
	var gov: Node = gov_script.new()
	gov.set("qm", fake)
	add_child(fake)
	add_child(gov)
	gov.set_process(false)
	gov.set("_room_id", "quality_tests_up")
	gov.set("_armed", true)
	# A heavy core ran: four steps down, the eye buffer at 0.8.
	for i in 4:
		gov.call("_step", 30.0, 72.0)
	_ok(int(gov.get("_level")) == 4 and fake.eye == 0.8, "up/four steps down: eye 0.8", "eye %s" % fake.eye)
	var run := func(seconds: float) -> void:
		for i in int(seconds * 72.0):
			gov.call("_process", 1.0 / 72.0)
	gov.set("_wait", 0.0)
	# 12 ms: undoing eye 0.8 -> 0.9 costs (0.9/0.8)^2 = 1.27, 15.2 ms, past 75% of 13.9.
	gov.set("gpu_ms_test", 12.0)
	run.call(30.0)
	_ok(int(gov.get("_level")) == 4, "up/72 fps with a busy GPU keeps the step", "level %d" % int(gov.get("_level")))
	# No reading at all (a headless run, a GPU timer that says nothing): never up.
	gov.set("gpu_ms_test", 0.0)
	run.call(30.0)
	_ok(int(gov.get("_level")) == 4, "up/no GPU reading, no step up")
	# The core is off: 6 ms, 7.6 with the step undone.
	gov.set("gpu_ms_test", 6.0)
	gov.set("_frames", 0)
	gov.set("_elapsed", 0.0)
	run.call(11.0)
	_ok(int(gov.get("_level")) == 4, "up/not before three steady windows")
	run.call(4.0)
	_ok(int(gov.get("_level")) == 3 and fake.eye == 0.9 and fake.cull == 60.0,
		"up/with room on the GPU, one step back up: eye 0.9 again, the cull of the steps still taken",
		"level %d eye %s cull %s" % [int(gov.get("_level")), fake.eye, fake.cull])
	run.call(120.0)
	_ok(int(gov.get("_level")) == 2 and fake.eye == 0.9,
		"up/but not past what the GPU can pay for: 0.9x back to 1.75x is 3.8x the pixels, 22.7 ms",
		"level %d eye %s" % [int(gov.get("_level")), fake.eye])
	gov.set("gpu_ms_test", 2.0)
	run.call(120.0)
	_ok(int(gov.get("_level")) == 0 and fake.eye == -1.0 and fake.cull == -1.0,
		"up/with room for it, on to the player's settings", "level %d" % int(gov.get("_level")))
	_ok(str(SpawnMenuGraphicsView.governor_line(gov.call("status"))).contains("GPU 2.0 ms"),
		"up/the Graphics line says the GPU time", SpawnMenuGraphicsView.governor_line(gov.call("status")))
	# Slow again right after a step up: down, and the next step up waits twice as long.
	gov.call("_step", 30.0, 72.0)
	gov.set("_up_need", 3)
	gov.call("_step_up", 1.0, 10.0)
	for i in 40:
		gov.call("_process", 0.5)
	_ok(int(gov.get("_up_need")) == 6,
		"up/a step down soon after a step up doubles the steady windows wanted", "%d" % int(gov.get("_up_need")))
	gov.free()
	fake.free()
	_live.apply_msaa()


## The line under the switch on the Graphics page.
func _group_governor_line() -> void:
	var line := func(st: Dictionary) -> String: return SpawnMenuGraphicsView.governor_line(st)
	_ok(str(line.call({})).is_empty(), "line/no governor (a desk): nothing")
	_ok(str(line.call({"on": false})).contains("off"), "line/off says so")
	_ok(str(line.call({"on": true, "state": "loading"})).contains("loading screen"), "line/behind a curtain says it waits")
	_ok(str(line.call({"on": true, "state": "watching", "level": 0, "fps": 72.0, "rate": 72.0})) 			== "Now: your settings in full. 72 fps of 72.", "line/at step 0, the player's settings in full",
		str(line.call({"on": true, "state": "watching", "level": 0, "fps": 72.0, "rate": 72.0})))
	var low := str(line.call({"on": true, "state": "lowest", "level": 6, "steps": 6, "fps": 70.0, "rate": 72.0,
		"eye": 0.8, "eye_set": 2.0, "msaa": 0, "msaa_set": 1, "cull": 40.0}))
	_ok(low.contains("step 6 of 6") and low.contains("0.80× (yours 2.00×)") and low.contains("Off (yours 2×)")
			and low.contains("70 fps of 72"), "line/a lowered room names each thing lowered, and the player's own", low)


# ── foveation/ — the density map's shape ─────────────────────────────────────

## The map as a Quest 3 gets it: the lens centre is 62% across and 40% down the
## left eye (NDC 0.2425, 0.1932, logged on device 2026-11-13). The old map measured
## against half the buffer's short side, so the bottom edge was far coarser than
## the top and the nose side; these hold every edge to the same rate.
func _group_foveation() -> void:
	var focus := Vector2(0.2425, 0.1932)
	var centre := Vector2((focus.x + 1.0) * 0.5, (1.0 - focus.y) * 0.5)
	var edges := {"top": Vector2(centre.x, 0.0), "bottom": Vector2(centre.x, 1.0),
		"temple": Vector2(0.0, centre.y), "nose": Vector2(1.0, centre.y)}
	var previous := {}
	for level: int in [QM.Foveation.LOW, QM.Foveation.MEDIUM, QM.Foveation.HIGH, QM.Foveation.MAX]:
		var tier: Dictionary = QM.FOVEATION_TIERS[level]
		var r: float = tier["min_radius"]
		var s: float = tier["strength"]
		_eq(QM.foveation_coarseness(centre, focus, r, s), 0.0,
			"foveation/level %d is full rate at the lens centre" % level)
		var at_edge: float = QM.foveation_coarseness(edges["bottom"], focus, r, s)
		_ok(at_edge > 0.0, "foveation/level %d is coarser at the edge" % level)
		for side: String in edges:
			var here: float = QM.foveation_coarseness(edges[side], focus, r, s)
			_ok(is_equal_approx(here, at_edge),
				"foveation/level %d: the %s edge is as coarse as the bottom one (%.3f, %.3f)"
					% [level, side, here, at_edge])
			var near: Vector2 = centre.lerp(edges[side], 0.25)
			if level != QM.Foveation.MAX:
				_eq(QM.foveation_coarseness(near, focus, r, s), 0.0,
					"foveation/level %d: a quarter of the way to the %s edge is full rate" % [level, side])
			var half: Vector2 = centre.lerp(edges[side], 0.5)
			var mid: float = QM.foveation_coarseness(half, focus, r, s)
			_ok(mid >= float(previous.get(side, 0.0)),
				"foveation/level %d is no finer than the level below, toward the %s" % [level, side])
			previous[side] = mid
		_ok(QM.foveation_coarseness(Vector2(0.0, 1.0), focus, r, s) >= at_edge,
			"foveation/level %d: a corner is at least as coarse as an edge" % level)
	# A placeholder focus far outside the buffer must not divide by nothing.
	var wild: float = QM.foveation_coarseness(Vector2(0.5, 0.5), Vector2(3.0, -3.0), 33.0, 1.0)
	_ok(wild >= 0.0 and wild <= 1.0, "foveation/a focus outside the buffer still gives a rate")


# ── lights/ — a light and an Environment from the tier ───────────────────────

func _group_lights() -> void:
	# Every tier lays the positional atlas out in one slot size: Godot 4.7.2 redraws, every frame, the shadow of a light
	# that wants a slot of another size and finds none (QualityManager.apply_shadow_quality; performance.md, "What
	# redraws the shadows"). _restore puts the player's own tier back.
	var root := get_tree().root
	var keep_tier: int = _live.shadow_quality
	var uniform := true
	for tier: int in [QM.ShadowQuality.LOW, QM.ShadowQuality.MEDIUM, QM.ShadowQuality.HIGH]:
		_live.shadow_quality = tier as QM.ShadowQuality
		_live.apply_shadow_quality()
		for q in 4:
			uniform = uniform and root.get_positional_shadow_atlas_quadrant_subdiv(q) == QM.UNIFORM_SHADOW_QUADRANT
	_live.shadow_quality = keep_tier as QM.ShadowQuality
	_live.apply_shadow_quality()
	_ok(uniform, "lights/every tier gives all four atlas quadrants 16 shadows (no light can want another size)")
	# A fresh instance never ran _ready, so it answers as a headset does
	# (_desktop false); the live one on this run is the desktop.
	var headset := _fresh()
	headset.shadow_quality = QM.ShadowQuality.MEDIUM
	var omni := OmniLight3D.new()
	headset.configure_light(omni)
	_ok(omni.shadow_enabled, "lights/a light casts at a tier with shadows")
	var opted := OmniLight3D.new()
	opted.add_to_group("no_shadow")
	opted.shadow_enabled = true
	headset.configure_light(opted)
	_ok(not opted.shadow_enabled, "lights/a no_shadow light never casts")
	var mobile_only := OmniLight3D.new()
	mobile_only.add_to_group("no_shadow_mobile")
	headset.configure_light(mobile_only)
	_ok(not mobile_only.shadow_enabled, "lights/a no_shadow_mobile light is dark on a headset")
	if _live.is_desktop():
		var keep: int = _live.shadow_quality
		_live.shadow_quality = QM.ShadowQuality.MEDIUM
		_live.configure_light(mobile_only)
		_ok(mobile_only.shadow_enabled, "lights/and casts on the desktop")
		_live.shadow_quality = keep

	var sun := DirectionalLight3D.new()
	headset.configure_light(sun)
	_eq(sun.directional_shadow_mode, DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS,
		"lights/the sun takes four splits above LOW")
	headset.shadow_quality = QM.ShadowQuality.LOW
	headset.configure_light(sun)
	_eq(sun.directional_shadow_mode, DirectionalLight3D.SHADOW_ORTHOGONAL,
		"lights/and one orthogonal map at LOW")
	headset.shadow_quality = QM.ShadowQuality.OFF
	headset.configure_light(sun)
	_ok(not sun.shadow_enabled, "lights/and none at OFF")

	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.glow_enabled = true
	headset.glow_enabled = false
	headset.ao_quality = QM.AOQuality.HIGH
	headset.configure_environment(we)
	_ok(not we.environment.glow_enabled, "lights/the glow switch reaches the room's Environment")
	_eq(we.environment.ssao_enabled, headset.supports_post_effects(),
		"lights/AO is switched on only where the backend draws it")
	headset.ao_quality = QM.AOQuality.OFF
	headset.configure_environment(we)
	_ok(not we.environment.ssao_enabled, "lights/and off at OFF")

	for n: Node in [omni, opted, mobile_only, sun, we]:
		n.free()
	headset.free()


# ── rtx/ — NVIDIA's path tracer and DLSS: offered only where they run ────────
# The suite runs on the stock engine, which has neither, so the checks there are
# that nothing is offered, a saved choice stands down, and the room is left
# exactly as it was. On NVIDIA's fork with an RTX card the same checks expect
# what that engine reports instead, so the group holds on both.

func _group_rtx() -> void:
	if not _wanted("rtx"):
		return
	var has_pt := ClassDB.class_has_method(&"Environment", &"set_pathtracing_enabled")
	var has_dlss := ClassDB.class_has_integer_constant(&"Viewport", &"SCALING_3D_MODE_DLSS")
	var qm := _fresh()
	if not has_pt:
		_ok(not qm.supports_path_tracing(), "rtx/no path tracing on an engine without one")
	if not has_dlss:
		_ok(not qm.supports_dlss(), "rtx/no DLSS on an engine without it")
	# Asked for, but standing down wherever it is not supported.
	qm.path_tracing = true
	qm.upscaler = QM.Upscaler.DLSS
	_eq(qm.effective_path_tracing(), qm.supports_path_tracing(),
		"rtx/path tracing is on only where it is supported")
	_eq(qm.effective_dlss(), qm.supports_dlss(), "rtx/DLSS is on only where it is supported")
	# The path tracer brings DLSS with it: Ray Reconstruction is its denoiser.
	qm.upscaler = QM.Upscaler.FSR
	_eq(qm.effective_dlss(), qm.supports_dlss() and qm.supports_path_tracing(),
		"rtx/path tracing turns DLSS on with it where both run")
	# MSAA stands down under the tracer (its overlay draws into an MSAA buffer the
	# fork never resolves), and only there: the saved value is never touched.
	qm.msaa_3d = Viewport.MSAA_4X
	_eq(qm.effective_msaa(), Viewport.MSAA_DISABLED if qm.supports_path_tracing() else Viewport.MSAA_4X,
		"rtx/MSAA is off exactly while path tracing runs")
	_eq(qm.msaa_3d, Viewport.MSAA_4X, "rtx/and the saved MSAA is kept")
	qm.path_tracing = false
	_eq(qm.effective_msaa(), Viewport.MSAA_4X, "rtx/path tracing off, MSAA is back")
	_ok(not qm.effective_dlss(), "rtx/with neither asked for, DLSS is off")
	# Outlines leave the 3D view exactly while a temporal upscaler runs (they trailed inside it).
	await get_tree().process_frame
	var views := get_tree().root.find_children("*", "OutlineOverlayView", false, false)
	_eq(views.size(), 1 if _live.effective_dlss() else 0,
		"rtx/the outline view is up exactly while DLSS runs")
	_eq(OutlineOverlayView.LAYER, 1 << 19, "rtx/outlines render on their own layer, 20")

	# An Environment: switched on only where the engine has the property and the
	# card runs it; on a stock engine the call leaves it alone and errors nowhere.
	var env := Environment.new()
	var we := WorldEnvironment.new()
	we.environment = env
	qm.path_tracing = true
	qm.pt_bounces = 5
	qm.configure_environment(we)
	if has_pt:
		_eq(bool(env.get(&"pathtracing_enabled")), qm.supports_path_tracing(),
			"rtx/the room's Environment is path traced exactly when it can be")
	else:
		_ok(not (&"pathtracing_enabled" in env),
			"rtx/a stock Environment has no path tracer to switch")
	# A shared-world SubViewport is held to rasterising where the engine has the switch.
	var sv := SubViewport.new()
	qm._keep_raster(sv)
	if &"use_pathtracing" in sv:
		_ok(not bool(sv.get(&"use_pathtracing")), "rtx/a render-to-texture view stays rasterised")
	sv.free()
	we.free()
	qm.free()

	# The setters clamp and save; read back by a fresh manager.
	_live.set_pt_bounces(99)
	_eq(_live.pt_bounces, QM.PT_BOUNCES_MAX, "rtx/bounces past the most are the most")
	_live.set_pt_samples(0)
	_eq(_live.pt_samples, 1, "rtx/samples below one are one")
	_live.set_path_tracing(true)
	_live.set_upscaler(QM.Upscaler.DLSS)
	var back := _fresh()
	back.load_prefs()
	_ok(back.path_tracing and back.upscaler == QM.Upscaler.DLSS and back.pt_bounces == QM.PT_BOUNCES_MAX
			and back.pt_samples == 1,
		"rtx/the choices are saved whatever the engine, so a stock build keeps them",
		"pt %s upscaler %d bounces %d spp %d" % [back.path_tracing, back.upscaler,
			back.pt_bounces, back.pt_samples])
	back.free()
	# Where DLSS cannot run, a saved choice of it leaves the root on FSR/bilinear.
	if not _live.supports_dlss():
		var mode: int = get_tree().root.scaling_3d_mode
		_ok(mode == Viewport.SCALING_3D_MODE_FSR or mode == Viewport.SCALING_3D_MODE_BILINEAR,
			"rtx/a saved DLSS choice stands down to FSR or bilinear here", "mode %d" % mode)
	_live.set_path_tracing(false)
	_live.set_upscaler(QM.Upscaler.FSR)
	# Off: no upscaler at all, never below the display's resolution, and no DLSS even path traced.
	_live.set_render_scale(0.7)
	_live.set_upscaler(QM.Upscaler.OFF)
	_eq(get_tree().root.scaling_3d_mode, Viewport.SCALING_3D_MODE_BILINEAR, "rtx/upscaler Off scales with nothing")
	_eq(get_tree().root.scaling_3d_scale, 1.0, "rtx/upscaler Off draws at the display's resolution, whatever Render Scale says")
	# Under the tracer Off still denoises: DLSS at 100% (a player saw black noise everywhere without it).
	_live.set_path_tracing(true)
	_eq(_live.effective_dlss(), _live.supports_path_tracing() and _live.supports_dlss(),
		"rtx/upscaler Off under the path tracer still runs DLSS, to denoise")
	if _live.effective_dlss():
		_eq(get_tree().root.scaling_3d_scale, 1.0, "rtx/and at 100%: Off upscales nothing")
	_live.set_path_tracing(false)
	# The Render Scale row's choices: DLSS's modes only while DLSS scales on the player's say.
	_eq(_live.render_scale_options(), QM.SCALE_STEPS, "rtx/Off offers the plain scale steps")
	_live.set_upscaler(QM.Upscaler.DLSS)
	_eq(_live.render_scale_options(), QM.DLSS_MODES if _live.supports_dlss() else QM.SCALE_STEPS,
		"rtx/DLSS offers its own modes, where it runs")
	_eq(QM.nearest_scale_option(QM.DLSS_MODES, 0.7), 0.667, "rtx/a saved 70% shows as Quality under DLSS")
	_eq(QM.nearest_scale_option(QM.DLSS_MODES, 1.5), 1.0, "rtx/a saved 150% shows as DLAA")
	_live.set_render_scale(0.2)
	_eq(_live.render_scale if _live.supports_render_scale() else 0.33, 0.33, "rtx/the scale floor is Ultra Performance's 33%")
	_live.set_upscaler(QM.Upscaler.FSR)
	_eq(get_tree().root.scaling_3d_mode, Viewport.SCALING_3D_MODE_FSR if _live.supports_render_scale() else Viewport.SCALING_3D_MODE_BILINEAR,
		"rtx/back on FSR 1 at 70%, FSR scales it again")
	var old := _fresh()
	var f2 := FileAccess.open(QM.PREFS_PATH, FileAccess.WRITE)
	f2.store_string(JSON.stringify({"dlss": true}))
	f2.close()
	old.load_prefs()
	_eq(old.upscaler, QM.Upscaler.DLSS, "rtx/a prefs file from the DLSS switch reads as the DLSS upscaler")
	old.free()
	# The signal carries the EFFECTIVE state and only on a change of it: where the tracer cannot run, the
	# switch moving says nothing, so a pre-lit room never unbakes itself for a tracer that is not there.
	var heard: Array = []
	var on_change := func(on: bool) -> void: heard.append(on)
	_live.path_tracing_changed.connect(on_change)
	_live.set_path_tracing(true)
	_live.set_path_tracing(true)
	_live.set_path_tracing(false)
	_live.path_tracing_changed.disconnect(on_change)
	_eq(heard, [true, false] if _live.supports_path_tracing() else [],
		"rtx/path_tracing_changed fires on each change of the effective state only")


## Under the tracer a printed decal (depth pre-pass, alpha from its texture) is drawn as alpha scissor, or
## Ray Reconstruction smears its text (PathTracedDecals); switching off puts every one back as it was.
func _group_decals() -> void:
	if not _wanted("decal"):
		return
	var tex := ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_RGBA8))
	var make := func(transparency: int, textured: bool, alpha: float) -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.transparency = transparency as BaseMaterial3D.Transparency
		m.albedo_texture = tex if textured else null
		m.albedo_color = Color(1, 1, 1, alpha)
		m.alpha_scissor_threshold = 0.3
		return m
	var decal: StandardMaterial3D = make.call(BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS, true, 1.0)
	var tinted: StandardMaterial3D = make.call(BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS, true, 0.5)
	var glass: StandardMaterial3D = make.call(BaseMaterial3D.TRANSPARENCY_ALPHA, true, 1.0)
	var plain: StandardMaterial3D = make.call(BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS, false, 1.0)
	_ok(PathTracedDecals.is_decal(decal), "decal/a textured, opaque-coloured depth pre-pass material is a decal")
	_ok(not PathTracedDecals.is_decal(tinted), "decal/a see-through tint (alpha in its colour) is not")
	_ok(not PathTracedDecals.is_decal(glass), "decal/plain alpha blending (glass, screens) is not")
	_ok(not PathTracedDecals.is_decal(plain), "decal/a depth pre-pass with no texture is not")

	var mesh := BoxMesh.new()
	var shell := MeshInstance3D.new()
	shell.mesh = mesh
	shell.material_override = decal
	var other := MeshInstance3D.new()
	other.mesh = mesh
	other.material_override = tinted
	add_child(shell)
	add_child(other)
	var pt := PathTracedDecals.new()
	add_child(pt)
	pt.set_active(true)
	_eq(decal.transparency, BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR, "decal/switched on, a decal already in the tree is scissor")
	_eq(decal.alpha_scissor_threshold, PathTracedDecals.THRESHOLD, "decal/at the half-way threshold")
	_eq(tinted.transparency, BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS, "decal/a tint is left blending")
	var late_mat: StandardMaterial3D = make.call(BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS, true, 1.0)
	var late := MeshInstance3D.new()
	late.mesh = mesh
	add_child(late)
	late.set_surface_override_material(0, late_mat)
	await get_tree().process_frame
	_eq(late_mat.transparency, BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR, "decal/one spawned while on is caught, with a material set after it entered")
	pt.set_active(false)
	_eq(decal.transparency, BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS, "decal/switched off, blending again")
	_ok(is_equal_approx(decal.alpha_scissor_threshold, 0.3), "decal/with its own threshold back")
	_eq(late_mat.transparency, BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS, "decal/the late one too")
	var after: StandardMaterial3D = make.call(BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS, true, 1.0)
	var off_mesh := MeshInstance3D.new()
	off_mesh.mesh = mesh
	off_mesh.material_override = after
	add_child(off_mesh)
	await get_tree().process_frame
	_eq(after.transparency, BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS, "decal/off, a new one is left alone")
	for n: Node in [shell, other, late, off_mesh, pt]:
		n.queue_free()
