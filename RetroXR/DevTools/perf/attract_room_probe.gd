## What a room of cabinets in attract costs with so many of their videos playing: the Starlight Arcade as a launch boots it,
## `n` real cabinets with a board each in front of the player, and one leg for each number of videos ("Attract Videos
## at Once"). attract_scale_probe is the videos alone, with no room and no cabinet drawn.
##
## On a Quest: export the preset "Quest stutter probe" with `run/main_scene.stutterprobe` set to this scene for the export
## only. Snaps in its files folder as roms/arcade/media/video/<set>.mp4, an empty roms/arcade/<set>.zip beside each, and the
## arguments one a line in user://attractroom.cfg. The GPU's figures are the runtime's own (logcat, VrApi), read between a
## leg's two lines. On a desktop, windowed, with APPDATA and USERPROFILE of a scratch folder: it only tries the probe itself.
##
##   --n=24          cabinets, in rows of eight, every one before the player's eyes
##   --legs=0,3,8,16,24,3   videos at once, in this order: name one twice to see how far a run drifts
##                   a number with "p" after it is drawn part by part (ArcadeJoin off), the control leg of the joined ones
##                   and with "s" after it nobody asks what stands before a screen (ArcadeAttract.ask_covered off)
##                   and with "r" the room is not ranked at all while it measures
##                   and with "t" the player's back is to them all: they play for their sound alone (ArcadeAttract.HEARD of them),
##                   without a picture once --settle is past ArcadeAttract.LINGER_MSEC
##   --scripts       after the legs, what every script's frame costs (QualityManager's `profile_scripts`)
##   --heard         and the player turned away until a video plays for its sound alone, then back: when its picture returns
##   --close         and the player at the nearest glass: how often its headset layer is drawn, on each picture and on every frame
##   --lean          and the player at the nearest glass leaning in and out: how often its layer is made again, on show and as if played
##   --stand         and the player stands still at the nearest glass for 12 s: is the hole its picture shows through drawn all along?
##   --model=<id>    what cabinets (xenu.aerocity:cabinet with its mod in the mods folder); the Morphing one without
##   --wall          and something solid before the nearest four that play: they give their places to others, and what asking costs
##   --turn          and half the cabinets put behind the player, who turns round and back: which decoders the videos get, and how
##                   soon; once as it is, once with paused players keeping theirs (the control)
##   --look=<dir>    and pictures of the cabinets joined and part by part, with how far they differ (windowed)
##   --seconds=8     measured per leg, after `--settle=5`
## Lines: `[attractroom] leg <k> begins`, `[attractroom] leg <k>: ...`: frames, the late ones, the app's CPU, and each video's
## own pictures a second (its slowest too: a decoder that cannot keep up shows there first). Exit 0, 2 on the safety timer.
extends Node

const Common := preload("res://DevTools/perf/arcade_perf_common.gd")
const CFG := "user://attractroom.cfg"
const ROOM := "arcade"

var _driver := false
var _n := 24
var _legs := PackedStringArray(["0", "3", "8", "16", "24", "3"])
var _seconds := 8.0
var _settle := 5.0
var _scripts := false
var _look := ""
var _heard := false
var _close := false
var _lean := false
var _stand := false
var _model := "arcade_cabinet_generic"
var _wall := false
var _turn := false
var _no_rank := false
var _away := false      # the last leg had the player's back to the cabinets
var _cabinets: Array[RetroSystem] = []


func _ready() -> void:
	if not _driver:
		AppPrefs.show_welcome = false
		AppPrefs.arcade_attract_mode = true
		SceneManager.last_room_id = ROOM
		SceneManager.active_slots[ROOM] = "clean"
		var driver := Node.new()
		driver.name = "AttractRoomProbe"
		driver.set_script(get_script())
		driver.set("_driver", true)
		get_tree().root.add_child.call_deferred(driver)
		get_tree().change_scene_to_file.call_deferred("res://Scenes/BootScene.tscn")
		return
	var args := OS.get_cmdline_user_args()
	if FileAccess.file_exists(CFG):
		args.append_array(FileAccess.get_file_as_string(CFG).split("\n", false))
	for a in args:
		var kv := a.trim_prefix("--").split("=")
		match kv[0]:
			"n": _n = int(kv[1])
			"legs": _legs = kv[1].split(",", false)
			"seconds": _seconds = float(kv[1])
			"settle": _settle = float(kv[1])
			"scripts": _scripts = true
			"look": _look = kv[1]
			"heard": _heard = true
			"close": _close = true
			"lean": _lean = true
			"stand": _stand = true
			"model": _model = kv[1]
			"wall": _wall = true
			"turn": _turn = true
	get_tree().create_timer(180.0 + _legs.size() * (_seconds + _settle)).timeout.connect(func() -> void:
		print("[attractroom] gave up")
		get_tree().quit(2))
	await _run()
	print("[attractroom] done")
	get_tree().quit(0)


func _run() -> void:
	while not SceneManager.is_scene_content_ready(SceneManager.current_scene_id):
		await get_tree().process_frame
	if SceneManager.current_scene_id != ROOM:
		SceneManager.change_scene(ROOM)
		while not SceneManager.is_scene_content_ready(ROOM):
			await get_tree().process_frame
	await get_tree().create_timer(3.0).timeout
	var roms := PackedStringArray()
	var dir := RomLibrary.rom_dir_for_system("arcade")
	for f in DirAccess.get_files_at(dir.path_join("media/video")):
		roms.append(dir.path_join(f.get_basename() + ".zip"))
	if roms.is_empty():
		print("[attractroom] no snaps under ", dir)
		return
	ArcadeAttract.videos_override = 0
	var eye := _level_the_player()
	print("[attractroom] %s, %s, xr %s, %d snaps, player at %s" % [SceneManager.current_scene_id,
		RenderingServer.get_video_adapter_name(), get_tree().root.use_xr, roms.size(), eye.origin])
	var room := get_tree().current_scene
	for i in _n:
		var sys := Common.spawn_cabinet(room, 0, 1, _model, "", "")
		var row := int(i / 8)
		var at := Vector3((i % 8 - 3.5) * 1.0 * (1.0 + row * 0.35), 0.0, -(2.6 + row * 1.7))
		sys.global_transform = Transform3D(eye.basis, Vector3(eye.origin.x, 0.0, eye.origin.z) + eye.basis * at)
		# The farther rows stand higher, as in a stand: none is behind another.
		sys.global_position.y = row * 0.9
		await Common.seat_board(room, sys, roms[i % roms.size()])
		(sys.get_model() as RetroSystemModelArcadeCabinet).set_lid_angle_deg(0.0)
		sys.power_on()
		_cabinets.append(sys)
	await get_tree().create_timer(6.0).timeout
	print("[attractroom] %d cabinets stand, %d in attract" % [_cabinets.size(),
		_cabinets.filter(func(s: RetroSystem) -> bool: return s.attracting).size()])
	for leg in _legs:
		ArcadeJoin.enabled = not leg.ends_with("p")
		ArcadeAttract.ask_covered = not leg.ends_with("s")
		_no_rank = leg.ends_with("r")
		await _measure(int(leg), leg.ends_with("t"))
	ArcadeAttract.ask_covered = true
	_no_rank = false
	if _scripts:
		_time_insides()
		await get_tree().root.get_node(^"QualityManager").call("_probe_profile_scripts", 60)
	if _heard:
		await _turn_away()
	if _close:
		await _close_up()
	if _lean:
		await _lean_in_and_out()
	if _stand:
		await _stand_still()
	if _wall:
		await _stand_before()
	if _turn:
		await _turn_round()
	if not _look.is_empty():
		await _compare()


## Before the nearest glass, 0.6 m off and still. The rendering server says what it draws: a hole that is hidden there says visible.
func _stand_still() -> void:
	ArcadeAttract.videos_override = 4
	var level := _level_the_player()
	await get_tree().create_timer(1.0).timeout
	var nearest: MeshInstance3D = null
	for sys in _cabinets:
		var m := (sys.get_model() as Node).call("get_builtin_screen") as MeshInstance3D
		if nearest == null or m.global_position.distance_to(level.origin) < nearest.global_position.distance_to(level.origin):
			nearest = m
	var origin := get_viewport().get_camera_3d().get_parent() as Node3D
	var glass := nearest.global_transform * nearest.get_aabb().get_center()
	var out := ((level.origin - glass) * Vector3(1, 0, 1)).normalized()
	var drawn := 0
	var gone := 0
	var none := 0
	var was := ""
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 12000:
		origin.global_position += glass + out * 0.6 + Vector3(0, 0.1, 0) - get_viewport().get_camera_3d().global_position
		await get_tree().process_frame
		var now := "no layer"
		for s in ScreenLayer._node._slots:
			if s.offer.mesh == nearest and s.hole.visible:
				var box: AABB = (s.hole.global_transform * s.hole.get_aabb()).grow(0.01)
				now = "drawn" if RenderingServer.instances_cull_aabb(box, nearest.get_world_3d().scenario).has(s.hole.get_instance_id()) else "HIDDEN"
		drawn += int(now == "drawn")
		gone += int(now == "HIDDEN")
		none += int(now == "no layer")
		if now != was:
			was = now
			print("[attractroom] stand %.1f s: the hole is %s" % [(Time.get_ticks_msec() - t0) / 1000.0, now])
	print("[attractroom] stand: %d frames with the hole drawn, %d with it HIDDEN (no picture), %d without a layer" % [drawn, gone, none])


## Before the nearest glass, 0.3 to 1.1 m off and back, twice: once as a picture on show, once as a game being played.
func _lean_in_and_out() -> void:
	ArcadeAttract.videos_override = 4
	var level := _level_the_player()
	await get_tree().create_timer(3.0).timeout
	var nearest: MeshInstance3D = null
	for sys in _cabinets:
		var m := sys.find_child("CabinetScreen", true, false) as MeshInstance3D
		if nearest == null or m.global_position.distance_to(level.origin) < nearest.global_position.distance_to(level.origin):
			nearest = m
	var offer: ScreenLayer.Offer = ScreenLayer._offers.filter(func(o: ScreenLayer.Offer) -> bool: return o.mesh == nearest)[0]
	var was := offer.played
	var origin := get_viewport().get_camera_3d().get_parent() as Node3D
	var glass := nearest.global_transform * nearest.get_aabb().get_center()
	for play in [false, true]:
		offer.played = func() -> bool: return play
		var seen := {}
		var gaps := 0
		var late := 0
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 12000:
			var away := 0.7 - 0.4 * cos((Time.get_ticks_msec() - t0) / 6000.0 * TAU)
			var eye := get_viewport().get_camera_3d().global_position
			var out := (level.origin - glass) * Vector3(1, 0, 1)
			origin.global_position += glass + out.normalized() * away + Vector3(0, 0.1, 0) - eye
			var at := Time.get_ticks_usec()
			await get_tree().process_frame
			late += int(Time.get_ticks_usec() - at > 20000)
			if Time.get_ticks_msec() - t0 < 1500:
				seen.clear()
				continue
			var holes := 0
			for s in ScreenLayer._node._slots:
				if s.offer == offer:
					seen[s.view.get_instance_id()] = s.view.size
					holes += int(s.hole.visible)
			gaps += int(holes == 0)
		print("[attractroom] lean (%s): %d layers in 10 s, sizes %s, %d frames without one, %d late" % [
			"played" if play else "on show", seen.size(), seen.values(), gaps, late])
	offer.played = was


## The same view with the cabinets joined and part by part, under the light this room has here.
func _compare() -> void:
	ArcadeAttract.videos_override = 0
	var shots: Array[Image] = []
	for on in [true, false]:
		ArcadeJoin.enabled = on
		await get_tree().create_timer(8.0).timeout
		get_tree().paused = true
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		shots.append(get_viewport().get_texture().get_image())
		get_tree().paused = false
		shots[-1].save_png("%s/room_%s.png" % [_look, "joined" if on else "parts"])
	var over := 0
	for y in shots[0].get_height():
		for x in shots[0].get_width():
			var a := shots[0].get_pixel(x, y)
			var b := shots[1].get_pixel(x, y)
			over += int(maxf(absf(a.r - b.r), maxf(absf(a.g - b.g), absf(a.b - b.b))) > 8.0 / 255.0)
	print("[attractroom] look: %d of %d pixels differ by more than 8 of 255" % [over, shots[0].get_width() * shots[0].get_height()])


## The headset may lie on a desk: the origin is turned until its eye is level, 1.6 m up, and stays there.
func _level_the_player() -> Transform3D:
	var cam := get_viewport().get_camera_3d()
	var origin := cam.get_parent() as Node3D
	for body in get_tree().root.find_children("*", "XRToolsPlayerBody", true, false):
		body.set("enabled", false)
	var ahead := -cam.global_basis.z
	ahead.y = 0.0
	var level := Transform3D(Basis.looking_at(ahead.normalized() if ahead.length() > 0.1 else Vector3.FORWARD), cam.global_position)
	level.origin.y = 1.6
	origin.global_transform = level * cam.transform.orthonormalized().affine_inverse()
	return level


func _attracts() -> Array[ArcadeAttract]:
	var out: Array[ArcadeAttract] = []
	for sys in _cabinets:
		for a in sys.find_children("*", "ArcadeAttract", true, false):
			out.append(a as ArcadeAttract)
	return out


func _measure(cap: int, away := false) -> void:
	ArcadeAttract.videos_override = cap
	_level_the_player()
	if away != _away:
		_away = away
		var cam := get_viewport().get_camera_3d()
		var at := Transform3D(Basis.IDENTITY, cam.global_position)
		var origin := cam.get_parent() as Node3D
		origin.global_transform = at * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO) * at.affine_inverse() * origin.global_transform
	await get_tree().create_timer(_settle).timeout
	print("[attractroom] leg %d begins" % cap)
	var before := {}
	for a in _attracts():
		if a.is_video_playing():
			before[a] = int(a._vlc.get_frame_count())
	var cpu := _cpu()
	var t0 := Time.get_ticks_usec()
	var last := t0
	var frames := PackedFloat32Array()
	var ranked := 0
	var ranked_late := 0
	var rank := ArcadeAttract._rank_msec
	while Time.get_ticks_usec() - t0 < _seconds * 1.0e6:
		if _no_rank:
			ArcadeAttract._rank_msec = Time.get_ticks_msec() + 1000
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		frames.append((now - last) / 1000.0)
		if not _no_rank and ArcadeAttract._rank_msec != rank:
			rank = ArcadeAttract._rank_msec
			ranked += 1
			ranked_late += int(frames[-1] > 20.0)
		last = now
	print("[attractroom] %d rankings, %d of them in a late frame" % [ranked, ranked_late])
	_time_ranking()
	var took := (Time.get_ticks_usec() - t0) / 1.0e6
	var cores := (_cpu() - cpu) / took
	var rates := PackedFloat32Array()
	var chromas := {}
	for a: ArcadeAttract in before:
		if a.is_video_playing():
			rates.append((int(a._vlc.get_frame_count()) - int(before[a])) / took)
			var by := str(a._vlc.get_decoded_chroma())
			chromas[by] = int(chromas.get(by, 0)) + 1
	rates.sort()
	var sum := 0.0
	for r in rates:
		sum += r
	frames.sort()
	var late := 0
	for ms in frames:
		late += int(ms > 20.0)
	ArcadeAttract._rank_msec = -100000
	var t1 := Time.get_ticks_usec()
	ArcadeAttract._rank_room(get_tree())
	print("[attractroom] one ranking, %s: %d us" % ["sight asked" if ArcadeAttract.ask_covered else "no sight", Time.get_ticks_usec() - t1])
	print("[attractroom] leg %d (%s): %.1f frames/s, 95%% within %.1f ms, %d late of %d, worst %.0f ms, %.2f cores, %d play (%s), pictures/s %.1f, slowest %.1f, %d draws" % [
		cap, "joined" if ArcadeJoin.enabled else "part by part", frames.size() / took, frames[int(frames.size() * 0.95)], late, frames.size(), frames[-1], cores, rates.size(), chromas,
		sum / maxi(rates.size(), 1), rates[0] if not rates.is_empty() else 0.0,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])


## What a ranking asks of every cabinet, by part, and what a playing one's frame costs.
func _time_ranking() -> void:
	var all := _attracts()
	var out := {}
	for what: String in ["_speaker_position", "_screen_in_view", "_facing", "_screen_transform", "_is_covered"]:
		var t0 := Time.get_ticks_usec()
		for a in all:
			a.call(what)
		out[what] = Time.get_ticks_usec() - t0
	var t1 := Time.get_ticks_usec()
	var n := 0
	ArcadeAttract._rank_msec = Time.get_ticks_msec()
	for a in all:
		if a.is_video_playing():
			a._process(0.01)
			n += 1
	print("[attractroom] us for all %d: %s; a frame of the %d that play %d" % [all.size(), out, n, Time.get_ticks_usec() - t1])


## The process's CPU seconds, where /proc says them.
func _cpu() -> float:
	var f := FileAccess.open("/proc/self/stat", FileAccess.READ)
	if f == null:
		return 0.0
	var stat := f.get_line()
	var w := stat.substr(stat.rfind(")") + 2).split(" ")
	return (int(w[11]) + int(w[12])) / 100.0


## What a look at each cabinet's insides costs, by part.
func _time_insides() -> void:
	var all := get_tree().root.find_children("*", "ArcadeInsides", true, false)
	var us := {}
	var done := 0
	var hidden := 0
	var box := 0.0
	for it: ArcadeInsides in all:
		done += int(it._done)
		hidden += it._hidden.size()
		box = maxf(box, it._box.get_longest_axis_size())
		var t9 := Time.get_ticks_usec()
		it._look = 0.0
		it._process(0.01)
		us["one look"] = int(us.get("one look", 0)) + Time.get_ticks_usec() - t9
		for what: String in ["_has_moved", "_eye_inside", "_watch", "_within"]:
			var t0 := Time.get_ticks_usec()
			it.call(what)
			us[what] = int(us.get(what, 0)) + Time.get_ticks_usec() - t0
		var t1 := Time.get_ticks_usec()
		it._join._at_rest(false)
		us["join at rest"] = int(us.get("join at rest", 0)) + Time.get_ticks_usec() - t1
	var by := {}
	for sys in _cabinets:
		var model := sys.get_model() as RetroSystemModelArcadeCabinet
		for m: Node in model.get("_modules"):
			var t0 := Time.get_ticks_usec()
			m.call("tick", 0.01)
			var file := (m.get_script() as Script).resource_path.get_file()
			by[file] = int(by.get(file, 0)) + Time.get_ticks_usec() - t0
		for what: String in ["_poll_hookup"]:
			var t0 := Time.get_ticks_usec()
			model.call(what)
			by[what] = int(by.get(what, 0)) + Time.get_ticks_usec() - t0
		var input := model.arcade_input()
		var t2 := Time.get_ticks_usec()
		input.call("_step_hands", 0.01)
		by["input hands"] = int(by.get("input hands", 0)) + Time.get_ticks_usec() - t2
		t2 = Time.get_ticks_usec()
		input.call("_watch_for_use")
		by["input use"] = int(by.get("input use", 0)) + Time.get_ticks_usec() - t2
	print("[attractroom] modules, us for one tick of all: %s" % by)
	print("[attractroom] insides of %d cabinets (%d done, %d parts hidden, longest %.2f m), us for all: %s" % [all.size(), done, hidden, box, us])


func _turn_away() -> void:
	ArcadeAttract.videos_override = 8
	ArcadeJoin.enabled = true
	_level_the_player()
	await get_tree().create_timer(5.0).timeout
	var cam := get_viewport().get_camera_3d()
	var origin := cam.get_parent() as Node3D
	var turn := func() -> void:
		var about := cam.global_position
		origin.global_transform = Transform3D(Basis(Vector3.UP, PI), about - Basis(Vector3.UP, PI) * about) * origin.global_transform
	turn.call()
	await get_tree().create_timer(12.0).timeout
	var only := _attracts().filter(func(a: ArcadeAttract) -> bool: return a._vlc != null and a._sound_only)
	var held := _attracts().filter(func(a: ArcadeAttract) -> bool: return a._vlc != null)
	print("[attractroom] turned away: %d players, %d for their sound alone" % [held.size(), only.size()])
	var were := {}
	for a: ArcadeAttract in only:
		were[a] = [int(a._vlc.get_frame_count()), a._vlc.get_time() if a._vlc.has_method("get_time") else 0]
	await get_tree().create_timer(1.0).timeout
	for a: ArcadeAttract in only:
		print("[attractroom]   %s: %d pictures in a second out of sight" % [a._video_path.get_file(), int(a._vlc.get_frame_count()) - int(were[a][0])])
	turn.call()
	var t0 := Time.get_ticks_msec()
	var back := {}
	while Time.get_ticks_msec() - t0 < 6000 and back.size() < only.size():
		await get_tree().process_frame
		for a: ArcadeAttract in only:
			if not back.has(a) and a._vlc != null and int(a._vlc.get_frame_count()) > int(were[a][0]) + 1:
				back[a] = Time.get_ticks_msec() - t0
	for a: ArcadeAttract in only:
		print("[attractroom]   %s: its picture runs again %s ms after the turn, %s" % [a._video_path.get_file(), back.get(a, "NOT within 6000"), a._vlc.get_decoded_chroma() if a._vlc != null else "no player"])


func _stand_before() -> void:
	ArcadeAttract.videos_override = mini(8, _n / 2)
	var eye := _level_the_player().origin
	await get_tree().create_timer(5.0).timeout
	var playing := _attracts().filter(func(a: ArcadeAttract) -> bool: return a.is_video_playing())
	playing.sort_custom(func(a: ArcadeAttract, b: ArcadeAttract) -> bool: return a.distance_to(eye) < b.distance_to(eye))
	var hidden: Array = playing.slice(0, 4)
	var bodies: Array[Node] = []
	for a: ArcadeAttract in hidden:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		var shape := CollisionShape3D.new()
		var ball := SphereShape3D.new()
		ball.radius = 0.3
		shape.shape = ball
		body.add_child(shape)
		add_child(body)
		var glass := a._screen_transform().origin
		body.global_position = glass + (eye - glass).normalized() * 0.9
		bodies.append(body)
	await get_tree().create_timer(4.0).timeout
	var still := hidden.filter(func(a: ArcadeAttract) -> bool: return a.is_video_playing()).size()
	var now := _attracts().filter(func(a: ArcadeAttract) -> bool: return a.is_video_playing()).size()
	var every := _attracts()
	var t0 := Time.get_ticks_usec()
	var covered := every.filter(func(a: ArcadeAttract) -> bool: return a._is_covered()).size()
	var took := Time.get_ticks_usec() - t0
	print("[attractroom] wall: %d of the %d behind something still play, %d play in all (%d before); %d are covered, asking all %d took %d us" % [
		still, hidden.size(), now, playing.size(), covered, every.size(), took])
	for b in bodies:
		b.queue_free()


func _turn_round() -> void:
	var cap := mini(ArcadeAttract.DECODERS_ANDROID, _n / 2)
	var eye := _level_the_player().origin
	var half := Basis(Vector3.UP, PI)
	var about := Transform3D(half, eye - half * eye)
	for i in range(_n / 2, _n):
		var ahead := _cabinets[i - _n / 2].global_transform
		_cabinets[i].global_transform = about * ahead
	var origin := get_viewport().get_camera_3d().get_parent() as Node3D
	for control: bool in [false, true]:
		var what := "control" if control else "turn"
		ArcadeAttract.videos_override = 0
		await get_tree().create_timer(2.0).timeout
		ArcadeAttract.decoders_override = ArcadeAttract.NO_CAP if control else cap
		ArcadeAttract.videos_override = cap
		await get_tree().create_timer(5.0).timeout
		print("[attractroom] %s: before, %s" % [what, _who_plays()])
		for round: String in ["turned", "back"]:
			origin.global_transform = about * origin.global_transform
			var t0 := Time.get_ticks_msec()
			var all := -1
			var worst := 0
			var last := Time.get_ticks_usec()
			# The views are read once a frame: this frame's are from before the turn.
			await get_tree().process_frame
			await get_tree().process_frame
			var due := mini(cap, _attracts().filter(func(a: ArcadeAttract) -> bool: return a._screen_in_view()).size())
			while Time.get_ticks_msec() - t0 < 4000:
				await get_tree().process_frame
				var us := Time.get_ticks_usec()
				worst = maxi(worst, us - last)
				last = us
				if all < 0 and _seen_and_shown() >= due:
					all = Time.get_ticks_msec() - t0
			print("[attractroom] %s: %s, every one of %d shows a picture after %d ms, worst frame %d ms, %s" % [what, round, due, all, worst / 1000, _who_plays()])
	ArcadeAttract.decoders_override = -1


func _seen_and_shown() -> int:
	return _attracts().filter(func(a: ArcadeAttract) -> bool:
		return a.is_video_playing() and a._screen_in_view() and a._vlc.get_shown_count() > 0).size()


func _who_plays() -> String:
	var by := {}
	var paused := 0
	for a in _attracts():
		if a.is_video_playing():
			var how := str(a._vlc.get_decoded_chroma())
			by[how] = int(by.get(how, 0)) + 1
		elif a._vlc != null:
			paused += 1
	return "playing %s, %d paused" % [by, paused]


func _close_up() -> void:
	ArcadeAttract.videos_override = 8
	ArcadeJoin.enabled = true
	_level_the_player()
	await get_tree().create_timer(4.0).timeout
	var cam := get_viewport().get_camera_3d()
	var origin := cam.get_parent() as Node3D
	var near: ArcadeAttract = null
	var near_d := INF
	for a in _attracts():
		var d := a._screen_transform().origin.distance_to(cam.global_position)
		if a.is_video_playing() and d < near_d:
			near = a
			near_d = d
	if near == null:
		print("[attractroom] close: no cabinet plays")
		return
	var glass := near._screen_transform().origin
	var front := near._host.global_basis.z.normalized()
	var look := (glass - (glass + front * 0.9)).slide(Vector3.UP).normalized()
	var turn := Basis(Vector3.UP, (-cam.global_basis.z).slide(Vector3.UP).normalized().signed_angle_to(look, Vector3.UP))
	var about := cam.global_position
	origin.global_transform = Transform3D(turn, about - turn * about) * origin.global_transform
	origin.global_position += glass + front * 0.9 - cam.global_position
	await get_tree().create_timer(3.0).timeout
	for every: bool in [false, true]:
		ScreenLayer.redraw_all = every
		var slots: Array = ScreenLayer._node._slots if is_instance_valid(ScreenLayer._node) else []
		if slots.is_empty():
			print("[attractroom] close: %.2f m from %s and no screen is on a layer" % [glass.distance_to(cam.global_position), near._video_path.get_file()])
			break
		var name_of := "closeall" if every else "close"
		print("[attractroom] leg %s begins" % name_of)
		var draws := 0
		var frames := 0
		var pictures := int(near._vlc.get_frame_count())
		var until := Time.get_ticks_msec() + 5000
		while Time.get_ticks_msec() < until:
			await get_tree().process_frame
			frames += 1
			for s: ScreenLayer.Slot in slots:
				if s.view.render_target_update_mode != SubViewport.UPDATE_DISABLED:
					draws += 1
		print("[attractroom] leg %s: %d layers, drawn %.1f times a second at %.1f frames/s, %.1f pictures/s, %.2f m from %s" % [
			name_of, slots.size(), draws / 5.0, frames / 5.0, (int(near._vlc.get_frame_count()) - pictures) / 5.0,
			glass.distance_to(cam.global_position), near._video_path.get_file()])
	ScreenLayer.redraw_all = false
