## What a television showing a video costs a headset, drawing and all: the combination set of combo_tv_probe with a tape
## in its VCR, standing in front of the player on its own headset layer (ScreenLayer).
##
## On a Quest: export the preset "Quest transfer probe" with `run/main_scene.transferprobe` set to this scene for the
## export only, clips in its files folder under videos/, the arguments one a line in user://tvvideo.cfg. The figures are
## the runtime's own (logcat, VrApi: App= and GPU%), read between a leg's two lines. It runs on a desktop too, windowed,
## which only tries the probe itself.
##
##   --seconds=6    measured per leg, after two to settle
##   --only=film    the clip with this in its name
##   --away=1.2     how far the set stands, metres
##   --legs=now,behind   of:
##       now        as the game is
##       every      every frame drawn again, as it was until 2026-12-31 (ScreenLayer.redraw_all)
##       vhs        now, through the VHS filter (a tape's own; the others are a DVD's or a broadcast's picture)
##       behind     the set behind the player, playing; behindoff the same switched off, its control (an empty view costs a
##                  Quest more than one with a set in it)
##       off        the set switched off
##       hidden     no set at all, still playing
##       still      the layer's picture never drawn again: the floor
##       pictures   the layer drawn for new pictures only, from here
##       plain      no phosphor
## Lines: `[tvvideo] leg <name> begins`, `[tvvideo] leg <name>: ...`. Exit 0, 2 on the safety timer.
extends Node

const CFG := "user://tvvideo.cfg"
const TV := preload("res://Scenes/Objects/tv.tscn")
const TAPE := preload("res://Scenes/Objects/media/vcr_tape.tscn")
const SHELL := "res://Tests/fixtures/combo_tv_shell.tscn"

var _seconds := 6.0
var _only := "film_h264"
var _away := 1.2
var _legs := PackedStringArray(["now", "behind"])
var _dir := ""
var _leg := ""
## By its script: a build from before `redraw_all` runs this too.
var _layers: GDScript = ScreenLayer
var _eye: Camera3D
var _tv: RetroTV
var _deck: VCRPlayer
var _last: Texture2D
var _pictures := 0
var _drawn := 0
var _frames := 0


func _ready() -> void:
	# After ScreenLayer, which decides what is drawn.
	process_priority = 2000
	var args := OS.get_cmdline_user_args()
	if FileAccess.file_exists(CFG):
		args.append_array(FileAccess.get_file_as_string(CFG).split("\n", false))
	for a in args:
		var kv := a.trim_prefix("--").split("=")
		match kv[0]:
			"seconds": _seconds = float(kv[1])
			"only": _only = kv[1]
			"away": _away = float(kv[1])
			"legs": _legs = kv[1].split(",", false)
			"dir": _dir = kv[1]
	if _dir.is_empty():
		_dir = DataPaths.media_root().path_join("videos")
	get_tree().create_timer(30.0 + _legs.size() * (_seconds + 6.0)).timeout.connect(func() -> void:
		print("[tvvideo] gave up")
		get_tree().quit(2))
	await _run()
	print("[tvvideo] done")
	get_tree().quit(0)


func _run() -> void:
	var clip := ""
	for f in DirAccess.get_files_at(_dir):
		if f.contains(_only) and not f.ends_with(".png"):
			clip = _dir.path_join(f)
	var origin := XROrigin3D.new()
	add_child(origin)
	_eye = XRCamera3D.new()
	origin.add_child(_eye)
	_eye.current = true
	var xr := XRServer.find_interface("OpenXR")
	get_viewport().use_xr = xr != null and xr.is_initialized()
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.1, 0.1, 0.12)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.5
	add_child(env)
	await get_tree().create_timer(2.0).timeout

	RetroTV.register_mod_shell("probe:combo", SHELL, "Combo", "probe")
	_tv = TV.instantiate() as RetroTV
	_tv.tv_model = "probe:combo"
	_tv.freeze = true
	add_child(_tv)
	_stand(1.0)
	await get_tree().create_timer(0.5).timeout
	var tape := TAPE.instantiate() as VCRTape
	tape.video_path = clip
	tape.freeze = true
	add_child(tape)
	_deck = _tv.decks().deck_of_kind("vcr") as VCRPlayer
	_deck.restore_media(tape)
	_tv.set_source(RetroTV.Source.COMPOSITE_2)
	if not _tv.is_on():
		_tv.remote_power_toggle()
	await get_tree().create_timer(1.0).timeout
	_deck.play()
	print("[tvvideo] %s, xr %s, the set on %s, playing %s" % [clip.get_file(), get_viewport().use_xr, _tv.is_on(), _deck.is_playing])
	for leg in _legs:
		await _measure(leg)
	_deck.stop()


## In front of the player (1) or behind (-1), its glass toward them.
func _stand(side: float) -> void:
	var at := _eye.global_transform.orthonormalized()
	_tv.global_transform = Transform3D(at.basis, at.origin - at.basis.z * _away) if side > 0.0 \
		else Transform3D(at.basis.rotated(at.basis.y, PI), at.origin + at.basis.z * _away)
	_tv.reset_physics_interpolation()


func _measure(leg: String) -> void:
	_leg = leg
	_deck.set_vcr_effect_enabled(leg == "vhs")
	_tv.display()._crt_params["crt_persistence"] = 0.0 if leg == "plain" else 0.3
	_layers.set("redraw_all", leg == "every")
	_tv.visible = leg != "hidden"
	if _tv.is_on() == leg.ends_with("off"):
		_tv.remote_power_toggle()
	_stand(-1.0 if leg.begins_with("behind") else 1.0)
	await get_tree().create_timer(2.0).timeout
	print("[tvvideo] leg %s begins" % leg)
	_pictures = 0
	_drawn = 0
	_frames = 0
	await get_tree().create_timer(_seconds).timeout
	var slots: Array = ScreenLayer._node._slots if is_instance_valid(ScreenLayer._node) else []
	print("[tvvideo] leg %s: %.1f frames/s, %.1f pictures/s, layer %s drawn %.1f times/s" % [leg, _frames / _seconds,
		_pictures / _seconds, "%d x %d" % [slots[0].view.size.x, slots[0].view.size.y] if not slots.is_empty() else "none",
		_drawn / _seconds])


func _process(_delta: float) -> void:
	if _deck == null:
		return
	_frames += 1
	var tex := _deck.get_video_texture()
	var fresh := tex != _last
	_last = tex
	if fresh:
		_pictures += 1
	if not is_instance_valid(ScreenLayer._node):
		return
	for s: ScreenLayer.Slot in ScreenLayer._node._slots:
		if s.drawn > ScreenLayer.SETTLE_FRAMES + 2:
			match _leg:
				"still":
					s.view.render_target_update_mode = SubViewport.UPDATE_DISABLED
				"pictures":
					s.view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if fresh else SubViewport.UPDATE_DISABLED
				_:
					if _layers.get("redraw_all") == null:
						s.view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		if s.view.render_target_update_mode == SubViewport.UPDATE_ALWAYS:
			_drawn += 1
