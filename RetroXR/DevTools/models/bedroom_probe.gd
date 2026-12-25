## Visual-evaluation probe for the 90s bedroom. Stills, a flythrough, or both.
##
## Lives here rather than being written fresh each time because the framings below
## took several rounds each to settle, and because a render that does not match
## what ships is worse than no render. Two things it gets right that a throwaway
## probe kept getting wrong:
##
##  * The fan globe is forced to the energy QualityManager actually applies
##    (0.8 desktop / 0.6 Quest). The scene AUTHORS 1.2, and _adjust_lights has not
##    run yet this early, so a naive probe renders the room brighter than any
##    player will ever see it.
##  * `own_world_3d = false` with the scene added under this node, or anything
##    that parents itself to the scene root renders into the wrong world.
##
## Run it windowed, NOT headless — `--headless` uses the dummy renderer and hands
## back a blank image:
##
##     "$godot" --path RetroXR --resolution 320x240 --position 20,20 \
##         res://DevTools/models/bedroom_probe.tscn -- --mode=flythrough
##
## `--mode=timesweep` walks the TimeOfDay lever from morning to night: one still per
## keyframe from three framings, then a continuous clip of the room changing under a
## held camera, with the lever's own arm driven from the same t so the ball is seen
## sweeping its arc. `--sweep-frames=N` sets the clip length.
##
## `--pt=on` runs the game's path tracer (NVIDIA's engine fork with its Streamline DLLs, an RTX card), as the GRAPHICS
## tab's switch does but without saving the player's prefs. The tracer and its DLSS denoiser run on the ROOT viewport
## only (QualityManager keeps every SubViewport raster), so the camera renders there and the window is the still: run
## it at `--resolution 1000x750`. Each still waits until the tracer says its frames are final (_wait_ready). `--out=<dir>`
## writes somewhere other than `out_dir`.
##
## Modes: stills (default), flythrough, both, timesweep. PNGs land in `out_dir`; delete it
## when finished. `--lights-off` flips the wall switches first; `--empty-room` drops
## the PlayerRig so the saved slot is not restored, which is how to judge the baked
## shell lighting (with `--shell-unshaded`) without furniture hiding the corners. Encode a flythrough with imageio at 24 fps:
##
##     iio.get_writer("tour.mp4", fps=24, codec="libx264", pixelformat="yuv420p",
##                    macro_block_size=1, output_params=["-crf","24"])
##
## CRF 24 is worth specifying — imageio's default quality put an 11 s clip at
## 21 MB, and CRF 24 gives 2 MB with no visible difference at this size.
extends Node3D

enum Mode { STILLS, FLYTHROUGH, BOTH, TIMESWEEP }

const SCENE := preload("res://Scenes/BedroomScene.tscn")

@export var mode: Mode = Mode.STILLS
@export var out_dir: String = "res://probe_out"
@export var still_size := Vector2i(1000, 750)
@export var video_size := Vector2i(960, 640)

## Ceiling-light energy to render at. QualityManager forces 0.8 on desktop and
## 0.6 on Quest over whatever the scene authors, so 0.6 is the honest worst case.
@export var globe_energy: float = 0.6

## name, camera position, look-at target, fov.
## 30 deg is Quest angular density at 750 px tall (25 px/degree), for judging how
## large a detail reads in the headset. The wide values here are for surveying
## layout — at 30 deg a 5 m room fills the frame three times over.
const STILLS: Array = [
	["overview", Vector3(-2.25, 1.95, 1.95), Vector3(1.40, 0.55, -1.50), 82.0],
	["bed", Vector3(0.15, 1.45, 0.35), Vector3(2.10, 0.85, -1.60), 62.0],
	["desk", Vector3(-0.40, 1.30, -0.75), Vector3(-1.50, 0.85, -1.80), 55.0],
	["window", Vector3(-0.10, 1.45, -0.30), Vector3(-1.00, 1.40, -2.10), 62.0],
	# The ceiling fan's housing and glass globe from below, close.
	["ceiling_fan", Vector3(0.80, 1.55, 0.80), Vector3(0.0, 2.30, 0.0), 32.0],
	# The blind's slats close and from below, for judging their crown, rounded ends and ladder strings.
	# The street from the room's far side, steep through the window: where its proxies' parallax shows.
	["window_side", Vector3(1.20, 1.25, -0.60), Vector3(-1.10, 1.45, -2.60), 50.0],
	["blind_close", Vector3(-0.55, 1.20, -1.55), Vector3(-1.35, 1.55, -2.20), 40.0],
	# The street far to the left and to the right, from beside the glass: the ends of its ground.
	["street_left", Vector3(-0.35, 1.45, -1.95), Vector3(-6.0, 1.10, -4.40), 62.0],
	["street_right", Vector3(-1.45, 1.45, -1.95), Vector3(4.2, 1.10, -4.40), 62.0],
	# SunDust: toward the window from inside the room, and across the beam from beside it.
	["dust", Vector3(-1.10, 1.35, 1.30), Vector3(-0.95, 1.05, -2.10), 62.0],
	["dust_side", Vector3(1.10, 1.35, -0.50), Vector3(-1.30, 0.85, -0.60), 62.0],
	["tv_corner", Vector3(0.10, 1.60, 0.05), Vector3(2.00, 0.75, 1.60), 58.0],
	["bookcases", Vector3(-0.55, 1.05, -0.35), Vector3(-2.40, 0.35, -1.30), 55.0],
	["wardrobe", Vector3(-1.40, 1.60, -0.60), Vector3(0.55, 1.20, 2.10), 66.0],
	["switch", Vector3(-1.90, 1.45, 1.35), Vector3(-2.60, 1.20, 0.55), 55.0],
	# The closet's VRDoor, from the bed side: hinge on the left, swinging toward you.
	["closet", Vector3(-0.55, 1.50, 0.45), Vector3(-1.55, 1.00, 2.30), 62.0],
	# The closet door's knob, close: framed off the live DoorKnob in _do_stills (the
	# positions here are ignored), for judging its metal against `--shell-unshaded`.
	["closet_knob", Vector3.ZERO, Vector3.ZERO, 30.0],
]

# --- Flythrough ------------------------------------------------------------
# Radius 1.0 about (0.05, 0) was sized against a player-capsule sweep of the
# room: it clears the chair collider band at z -1.51..-1.14, the bed at
# x >= 0.971 and the wardrobe at z >= 1.443. The radius eases up from zero so the
# camera leaves the centre without a jump, and the spin ends facing +X, which is
# the circle's opening tangent, so the two phases join with no visible cut.
const EYE := 1.6
const CENTRE := Vector3(0.05, EYE, 0.0)
const RADIUS := 1.0
const SPIN_FRAMES := 96          # 4 s at 24 fps
const WALK_FRAMES := 168         # 7 s

var _sv: SubViewport = null
var _pt := false
var _cam: Camera3D = null
var _n := 0


func _ready() -> void:
	get_tree().create_timer(900.0).timeout.connect(func() -> void:
		print("[probe] TIMEOUT"); get_tree().quit(1))
	_run()


func _resolve_mode() -> Mode:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--mode="):
			match arg.split("=")[1]:
				"stills": return Mode.STILLS
				"flythrough": return Mode.FLYTHROUGH
				"both": return Mode.BOTH
				"timesweep": return Mode.TIMESWEEP
	return mode


func _run() -> void:
	var m: Mode = _resolve_mode()
	_pt = OS.get_cmdline_user_args().has("--pt=on")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.get_slice("=", 1)
	if not OS.get_cmdline_user_args().has("--bake-maps"):
		var mkdir := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
		if mkdir != OK:
			push_error("Cannot create %s: %s" % [out_dir, error_string(mkdir)])
			get_tree().quit(1)
			return
	if _pt and not _start_path_tracer():
		get_tree().quit(1)
		return
	var room := SCENE.instantiate()
	if OS.get_cmdline_user_args().has("--bake-maps"):
		var bake_name := "bedroom"
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--look="):
				bake_name = arg.get_slice("=", 1)
		var err: Error = load("res://DevTools/room/bake_bedroom_maps.gd").new().bake(room, bake_name)
		room.free()
		print("[probe] bedroom maps: ", error_string(err))
		get_tree().quit(err)
		return
	# `--empty-room` renders the room as authored. The rig's spawn menu restores
	# the last save slot, whose objects stand in front of exactly the walls and
	# corners a lighting change has to be judged on.
	if OS.get_cmdline_user_args().has("--empty-room"):
		var rig := room.get_node_or_null("PlayerRig")
		if rig != null:
			room.remove_child(rig)
			rig.free()
	add_child(room)

	_sv = SubViewport.new()
	_sv.size = still_size if m == Mode.STILLS else video_size
	# false, so anything parenting itself to the scene root shares this world.
	_sv.own_world_3d = false
	_sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_sv)
	_cam = Camera3D.new()
	_cam.near = 0.05
	if _pt:
		# the root viewport: the only one the tracer and its denoiser run on
		add_child(_cam)
	else:
		_sv.add_child(_cam)
	_cam.current = true          # make_current() does NOT work in a SubViewport
	# `--lights-off` flips the wall switch before anything is framed. The room has
	# two baked lighting states and only one of them is reachable by default, so
	# without this half of the bake can never be looked at.
	for i in 30:
		await get_tree().process_frame
	# The loading panel is welded to the RIG's camera, not this one, so while a
	# slot restores it floats in the room as a black box across half the stills.
	# Waited out, then suspended: with `--empty-room` nothing is left to announce
	# the room's content ready, so the overlay would never end on its own.
	var waited := 0
	while LoadingOverlay.is_active() and waited < 600:
		await get_tree().process_frame
		waited += 1
	if LoadingOverlay.is_active():
		print("[probe] loading overlay still up after %d frames (%s) - hiding it"
			% [waited, ", ".join(LoadingOverlay.owners().map(func(o): return str(o)))])
	LoadingOverlay.suspend()
	await get_tree().create_timer(0.5).timeout
	if OS.get_cmdline_user_args().has("--lights-off"):
		# Flip the SWITCH, not the light. `visible` on a ceiling fixture belongs to
		# LightSwitch, which reasserts it from its own state - setting the light
		# directly is overwritten a frame later, and the room renders lit while
		# the log says it was turned off.
		var hit := 0
		for node in get_tree().get_root().find_children("*", "LightSwitch", true, false):
			(node as LightSwitch).set_lights_on(false)
			hit += 1
		# Counted, not announced: printing "off" whether or not a switch was found
		# is a check that cannot fail, and it passed for a run that turned nothing
		# off at all.
		var lit := 0
		for node in get_tree().get_nodes_in_group("ceiling_light"):
			if (node as Light3D).visible:
				lit += 1
		print("[probe] light switches turned off: %d, ceiling lights still visible: %d"
			% [hit, lit])
		# ShellLighting rebinds the baked volume on its own 10 Hz refresh, so the
		# first two stills otherwise land on the lit volume under a dark switch.
		await get_tree().create_timer(0.3).timeout


	# `--door=<deg>` stands every VRDoor in the room that far open (0 = shut and
	# latched), through the same restore path a save takes.
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--door="):
			var deg := float(arg.get_slice("=", 1))
			for door in get_tree().get_nodes_in_group(VRDoor.GROUP):
				(door as VRDoor).apply_state(deg, deg <= 0.0)
				print("[probe] door %s -> %.1f deg (latched %s)" % [door.name,
					(door as VRDoor).get_angle_deg(), (door as VRDoor).is_latched()])
			await get_tree().create_timer(0.2).timeout

	var globe := get_tree().root.find_child("FanGlobeLight", true, false) as OmniLight3D
	if globe != null:
		globe.light_energy = globe_energy

	if m == Mode.STILLS or m == Mode.BOTH:
		await _do_stills()
	if m == Mode.FLYTHROUGH or m == Mode.BOTH:
		await _do_flythrough()
	if m == Mode.TIMESWEEP:
		await _do_timesweep()
	print("[probe] done -> %s" % out_dir)
	get_tree().quit(0)


func _do_stills() -> void:
	# `--stills=a,b` renders only those framings.
	var only := PackedStringArray()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--stills="):
			only = arg.get_slice("=", 1).split(",")
	# `--door-sweep=N`: the `closet` framing N times as its door turns 0 -> 95 deg,
	# saved closet_000.png on, for an mp4 of the swing.
	var sweep := 0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--door-sweep="):
			sweep = int(arg.get_slice("=", 1))
	# `--clip=N`: N frames of each framing from a still camera, for what moves by itself (the dust). Run it with
	# `--fixed-fps 48`: a frame is saved every second one, so the clip plays at 24.
	# `--time=0..1` sets the time of day first, `--blinds=<drop>,<tilt>` the blinds.
	var clip := 0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--clip="):
			clip = int(arg.get_slice("=", 1))
		elif arg.begins_with("--time="):
			var tod := get_tree().root.find_child("TimeOfDay", true, false) as TimeOfDay
			tod.apply_now(float(arg.get_slice("=", 1)))
			await _outside_follows()
		elif arg.begins_with("--blinds="):
			var at := arg.get_slice("=", 1).split_floats(",")
			(get_tree().root.find_child("Blinds", true, false) as WindowBlinds).apply_state(at[0], at[1])
	for shot in STILLS:
		if not only.is_empty() and not only.has(shot[0]):
			continue
		if sweep > 1 and shot[0] == "closet":
			_cam.fov = shot[3]
			_cam.global_position = shot[1]
			_cam.look_at(shot[2], Vector3.UP)
			for k in sweep:
				var deg := 95.0 * k / float(sweep - 1)
				for door in get_tree().get_nodes_in_group(VRDoor.GROUP):
					(door as VRDoor).apply_state(deg, k == 0)
				await _save("%s/closet_%03d.png" % [out_dir, k])
			print("[probe] door sweep: %d frames" % sweep)
			continue
		_cam.fov = shot[3]
		_cam.global_position = shot[1]
		_cam.look_at(shot[2], Vector3.UP)
		if shot[0] == "closet_knob":
			var knobs := get_tree().root.find_children("*", "DoorKnob", true, false)
			if knobs.is_empty():
				print("[probe] closet_knob: no DoorKnob in the room")
				continue
			var at: Vector3 = (knobs[0] as Node3D).global_position
			_cam.global_position = at + Vector3(0.25, 0.12, -0.32)
			_cam.look_at(at, Vector3.UP)
		if clip > 0:
			for i in clip:
				await _save("%s/%s_%04d.png" % [out_dir, shot[0], i])
			print("[probe] clip %s: %d frames" % [shot[0], clip])
			continue
		if OS.get_cmdline_user_args().has("--bench"):
			var vp := _sv.get_viewport_rid()
			RenderingServer.viewport_set_measure_render_time(vp, true)
			var times: Array[float] = []
			for frame in 150:
				await RenderingServer.frame_post_draw
				if frame >= 30:
					times.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
			times.sort()
			print("[probe] %s %s GPU median %.3f ms p90 %.3f ms" % [shot[0], _sv.size, times[60], times[108]])
		await _save("%s/%s.png" % [out_dir, shot[0]])
		print("[probe] still %s" % shot[0])


func _do_flythrough() -> void:
	_sv.size = video_size
	_cam.fov = 70.0
	for i in 4:
		await get_tree().process_frame

	# Spin in place. 90..450 deg, so it starts AND ends facing +X.
	for f in SPIN_FRAMES:
		var a: float = deg_to_rad(90.0 + 360.0 * float(f) / float(SPIN_FRAMES))
		_cam.global_position = CENTRE
		_cam.look_at(CENTRE + Vector3(sin(a), 0.0, cos(a)), Vector3.UP)
		await _frame()

	# Walk the circle, facing the direction of travel.
	for f in WALK_FRAMES:
		var t: float = float(f) / float(WALK_FRAMES)
		var phi: float = TAU * t
		var r: float = RADIUS * smoothstep(0.0, 0.28, t)
		var pos: Vector3 = CENTRE + Vector3(sin(phi), 0.0, cos(phi)) * r
		_cam.global_position = pos
		_cam.look_at(pos + Vector3(cos(phi), 0.0, -sin(phi)), Vector3.UP)
		await _frame()
	print("[probe] flythrough: %d frames" % _n)


# --- Time-of-day sweep --------------------------------------------------------
# Framings chosen for what each one proves: `overview` for the room as a whole,
# `window` for the beam, the sky and the street outside (where the change is
# largest), and `switch` for the lever, which is on that wall.
const SWEEP_SHOTS: Array = [
	["overview", Vector3(-2.25, 1.95, 1.95), Vector3(1.40, 0.55, -1.50), 82.0],
	["window", Vector3(-0.10, 1.45, -0.30), Vector3(-1.00, 1.40, -2.10), 62.0],
	# The ceiling fan's housing and glass globe from below, close.
	["ceiling_fan", Vector3(0.80, 1.55, 0.80), Vector3(0.0, 2.30, 0.0), 32.0],
	# The blind's slats close and from below, for judging their crown, rounded ends and ladder strings.
	# The street from the room's far side, steep through the window: where its proxies' parallax shows.
	["window_side", Vector3(1.20, 1.25, -0.60), Vector3(-1.10, 1.45, -2.60), 50.0],
	["blind_close", Vector3(-0.55, 1.20, -1.55), Vector3(-1.35, 1.55, -2.20), 40.0],
	# Near head-on, deliberately. The ball stands 22 mm proud of the plate the tick
	# glyphs are printed on, so an oblique view projects it over whichever glyph it
	# is nearest and reads as an overlap that is not there. A player working this
	# lever is facing the wall.
	["lever", Vector3(-1.82, 1.24, 0.34), Vector3(-2.60, 1.21, 0.26), 40.0],
]

## Keyframe times, and what each is called in the filename.
const SWEEP_KEYS: Array = [
	[0.00, "morning"], [0.25, "midday"], [0.50, "afternoon"],
	[0.75, "dusk"], [1.00, "night"],
]


func _do_timesweep() -> void:
	var tod: TimeOfDay = get_tree().root.find_child("TimeOfDay", true, false) as TimeOfDay
	if tod == null:
		print("[probe] no TimeOfDay in the scene"); return
	var lever: VRLever = get_tree().root.find_child("Lever", true, false) as VRLever
	# The lever must NOT be left driving time from here: apply_now bypasses the
	# throttle, which a 240-frame render wants, and set_value would fight it.
	if lever != null:
		lever.value_changed.disconnect(tod.set_time)

	_sv.size = still_size
	for shot in SWEEP_SHOTS:
		_cam.fov = shot[3]
		_cam.global_position = shot[1]
		_cam.look_at(shot[2], Vector3.UP)
		for key in SWEEP_KEYS:
			tod.apply_now(key[0])
			if lever != null:
				lever.set_value_no_signal(key[0])
			# The sky is INCREMENTAL, so its radiance map needs a few frames to
			# converge. A still taken on the next frame shows the previous key's
			# reflections.
			for i in 12:
				await get_tree().process_frame
			await _save("%s/t_%s_%s.png" % [out_dir, shot[0], key[1]])
			print("[probe] still %s %s" % [shot[0], key[1]])

	var frames: int = _sweep_frames()
	_sv.size = video_size
	for shot in SWEEP_SHOTS:
		_cam.fov = shot[3]
		_cam.global_position = shot[1]
		_cam.look_at(shot[2], Vector3.UP)
		_n = 0
		for f in frames:
			var t: float = float(f) / float(frames - 1)
			tod.apply_now(t)
			if lever != null:
				lever.set_value_no_signal(t)
			await _save("%s/sweep_%s_%04d.png" % [out_dir, shot[0], _n])
			if _n % 40 == 0:
				print("[probe] sweep %s frame %d/%d" % [shot[0], _n, frames])
			_n += 1
	print("[probe] timesweep: %d frames per framing" % frames)


func _sweep_frames() -> int:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sweep-frames="):
			return maxi(2, int(arg.split("=")[1]))
	return 240


func _frame() -> void:
	await _save("%s/f_%04d.png" % [out_dir, _n])
	if _n % 40 == 0:
		print("[probe] frame %d" % _n)
	_n += 1


## The street loads another time of day's pictures in the background and shows the old ones until then: wait for them,
## or every `--time` photographs the time the room booted with.
func _outside_follows() -> void:
	var ext := get_tree().root.find_child("Exterior", true, false)
	if ext == null:
		print("[probe] no Exterior: the outside is not waited for")
		return
	var t0 := Time.get_ticks_msec()
	while not (ext.get("_pending") as Dictionary).is_empty() and Time.get_ticks_msec() - t0 < 15000:
		await get_tree().process_frame
	print("[probe] the outside followed the time in %d ms, %d files still to come" % [Time.get_ticks_msec() - t0, (ext.get("_pending") as Dictionary).size()])


func _save(path: String) -> void:
	if _pt:
		# Ray Reconstruction is temporal: let a jumped camera settle, then wait out any surface still compiling
		for j in 45:
			await get_tree().process_frame
		await _wait_ready(path.get_file())
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(path)
		return
	for j in 2:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	_sv.get_texture().get_image().save_png(path)


## The GRAPHICS tab's Path Tracing switch, without its save. False (and why) where the engine or the card cannot.
func _start_path_tracer() -> bool:
	var qm := get_node_or_null("/root/QualityManager")
	if qm == null or not qm.has_method("supports_path_tracing") or not bool(qm.call("supports_path_tracing")):
		print("[probe] FAIL: no path tracing here (NVIDIA's engine fork, its Streamline DLLs beside it, an RTX card)")
		return false
	qm.set("path_tracing", true)
	qm.call("apply_path_tracing")
	qm.call("apply_render_scale")
	get_tree().root.msaa_3d = qm.call("effective_msaa")
	qm.emit_signal("path_tracing_changed", true)
	print("[probe] path tracer on: bounces %s, samples %s, DLSS %s" % [qm.get("pt_bounces"), qm.get("pt_samples"),
		qm.call("effective_dlss")])
	return true


## A surface is left out of the traced frame until its hit shader has compiled (docs/dev/nvidia-rtx.md, problem 10).
func _wait_ready(what: String) -> void:
	if not RenderingServer.has_method(&"get_rendering_not_ready_reasons"):
		return
	var t0 := Time.get_ticks_msec()
	var first := int(RenderingServer.call(&"get_rendering_not_ready_reasons"))
	var reasons := first
	while reasons != 0 and Time.get_ticks_msec() - t0 < 90000:
		await RenderingServer.frame_post_draw
		reasons = int(RenderingServer.call(&"get_rendering_not_ready_reasons"))
	if first != 0:
		print("[probe] %s: waited %d ms for the tracer (not ready 0x%x, now 0x%x)" % [what, Time.get_ticks_msec() - t0, first, reasons])
		for i in 30:
			await get_tree().process_frame
