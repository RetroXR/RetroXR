## QualityManager — Autoload singleton that adapts visual quality per platform
## and owns the user-facing graphics settings from the menu's GRAPHICS tab
## (render scale, MSAA, shadows, ambient occlusion), persisted to
## user://graphics_prefs.json.
##
## Each room authors its own Environment for its own look — the arcade's neon
## haze is not the bedroom's lamplight — so the settings here are layered onto
## whatever Environment the current scene brought, never swapped for one.
extends Node

const PREFS_PATH := "user://graphics_prefs.json"
const VRS_PROBE_EXTERNAL_CFG := "/sdcard/Android/data/com.xenu.retroxr/files/vrsprobe.cfg"


## Shadow tiers offered in the GRAPHICS tab. OFF is the original look: no light
## in the room casts a shadow at all.
enum ShadowQuality { OFF, LOW, MEDIUM, HIGH }

## Screen-space ambient occlusion tiers. Forward+ only — see supports_post_effects().
enum AOQuality { OFF, LOW, HIGH }

## Post-process edge smoothing, which catches what MSAA cannot: MSAA only samples
## geometry edges, so the procedural carpet, wood and neon shaders alias straight
## through it. TAA would cover the same ground but is not offered — it is inert on
## the mobile backend (measured: 0.004 mean pixel change against 0.493 for SMAA)
## and its history buffer smears under head motion.
enum PostAA { OFF, FXAA, SMAA }

## Fixed foveated rendering: the eye buffer's edges are shaded at a fraction of
## the centre's rate, which is nearly free detail to give up on a lens that
## over-samples the periphery anyway. Where it works it pays for the eye-buffer
## scale outright (12.92 ms / 71 fps against 17.04 / 56 at x1.229, Quest 3).
##
## The edges are shaded by the headset's own density map (XR_FB_foveation, the
## renderer taking it through VRS_XR). RetroXR made its own map once (VRS_TEXTURE,
## "Godot" on the Graphics page); on a Quest 3 it put fully black frames on screen,
## about one in three (screen captures 5 of 15 black with it, 0 of 30 without,
## 2026-11-29), and it was removed on 2026-12-05 (performance.md).
enum Foveation { OFF, LOW, MEDIUM, HIGH, MAX }

## Physics steps one rendered frame may owe. Physics ticks at 90 Hz against a
## 72 Hz display, so a frame that overruns owes several steps, paying them makes
## it longer still, and at the engine default of 8 the debt never clears: every
## 88-98 ms frame measured on a Quest 3 with a core running carried 8 steps
## (2026-08-15, walking a fixed circle, Duck Hunt on fceumm). At 2 the worst
## frame fell from 98 to 32 ms and the frame rate rose from 67 to 71; the many
## small clips this trades for are what the sleep and interpolation hide.
const MAX_PHYSICS_STEPS := 2

## What a first launch starts these four rows at, a headset and a desktop. The device's own row
## (DEVICE_DEFAULTS) comes after it and a saved file outranks both. The Graphics page had Low, Medium
## and High presets over these rows until 2026-12-24; a "preset" in an older file is ignored.
const STARTS_HEADSET := {
	"msaa": Viewport.MSAA_4X, "post_aa": PostAA.OFF,
	"shadows": ShadowQuality.OFF, "ao": AOQuality.OFF,
}
const STARTS_DESKTOP := {
	"msaa": Viewport.MSAA_4X, "post_aa": PostAA.SMAA,
	"shadows": ShadowQuality.MEDIUM, "ao": AOQuality.LOW,
}

## Positional shadow atlas edge, soft-shadow filter and depth precision per tier.
## The directional atlas gets twice the edge — it covers the whole room in one
## map where the positional atlas is subdivided between lights.
const SHADOW_TIERS := {
	ShadowQuality.OFF: {
		# Nothing casts at this tier, so an atlas would be VRAM reserved to go
		# unread — hand the smallest one back instead of leaving a tier's worth
		# allocated after switching down.
		"atlas": 256,
		"filter": RenderingServer.SHADOW_QUALITY_HARD,
		"bits16": true,
	},
	ShadowQuality.LOW: {
		"atlas": 1024,
		"filter": RenderingServer.SHADOW_QUALITY_HARD,
		"bits16": true,
	},
	ShadowQuality.MEDIUM: {
		"atlas": 2048,
		"filter": RenderingServer.SHADOW_QUALITY_SOFT_LOW,
		"bits16": true,
	},
	ShadowQuality.HIGH: {
		"atlas": 4096,
		"filter": RenderingServer.SHADOW_QUALITY_SOFT_HIGH,
		"bits16": false,
	},
}

## Each quadrant of the positional shadow atlas holds 16 shadows (apply_shadow_quality says why they are all alike).
const UNIFORM_SHADOW_QUADRANT := Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_16

## Half-resolution AO is the whole difference between the two tiers in cost.
const AO_TIERS := {
	AOQuality.LOW:  {"quality": RenderingServer.ENV_SSAO_QUALITY_LOW,  "half_size": true},
	AOQuality.HIGH: {"quality": RenderingServer.ENV_SSAO_QUALITY_HIGH, "half_size": false},
}

## Below 1.0 the 3D pass renders small and is upscaled into the full-size (eye)
## buffer; above 1.0 it supersamples.
## 0.33 is DLSS's Ultra Performance, offered only while DLSS scales (render_scale_options()).
const RENDER_SCALE_MIN := 0.33
## NVIDIA's own modes, as the Render Scale row offers them while DLSS scales the view. DLAA is DLSS at
## native resolution: anti-aliasing only, and as high as DLSS goes.
const DLSS_MODES := [["Ultra Perf 33%", 0.33], ["Performance 50%", 0.5], ["Balanced 58%", 0.58],
	["Quality 67%", 0.667], ["DLAA 100%", 1.0]]
const SCALE_STEPS := [["50%", 0.5], ["70%", 0.7], ["85%", 0.85], ["100%", 1.0], ["125%", 1.25], ["150%", 1.5]]
const RENDER_SCALE_MAX := 1.5

## Multiplier on the OpenXR runtime's recommended eye-buffer size — the headset's
## counterpart to render scale, and on Quest the only resolution knob there is
## (see supports_render_scale).
##
## x1.0 is NOT "native": OpenXR's recommendedImageRect is a performance
## recommendation, not the display size. Meta ships Quest 3 with recommended
## 1680x1760 per eye against a 2064x2208 panel — about 80% linear, on purpose.
## Unity's default eye texture is the same recommended size; Quest titles that
## look sharper have raised it themselves.
##
## Nor is the shortfall a flat 1.23x upscale of the finished image: the compositor
## warps a rectilinear eye buffer through the lens distortion, which over-samples
## the periphery and under-samples the CENTRE, so the runtime sizes the
## recommendation to land ~1:1 in the middle. The missing detail is therefore
## concentrated exactly where you look, which is why raising this is worth real
## frame time — and why foveation is its natural partner (spend the pixels in the
## centre, drop the ones wasted at the edges).
##
## The frame time is real. Measured on a Quest 3 (arcade scene, 72 Hz = 13.9 ms):
##
##   1680x1760 (x1.0)      13.55 ms  68 fps
##   2065x2163 (x1.229)    17.04 ms  56 fps
##
## Fixed foveation pays for it outright: 12.92 ms / 71 fps at x1.229 in the same
## room. The generated VRS texture below is intended to recover that saving
## without enabling the runtime-owned XR_FB profile that lost the Vulkan device.
const EYE_BUFFER_SCALE_MIN := 0.7
const EYE_BUFFER_SCALE_MAX := 2.0
## The same for the screens games and videos play on, which are drawn on headset layers of
## their own (ScreenLayer): 0 draws them in the room with everything else.
const SCREEN_BUFFER_SCALE_MIN := 1.0
const SCREEN_BUFFER_SCALE_MAX := 2.5
const SCREEN_BUFFER_SCALE_DEFAULT := 2.0
## Where a saved rate does not say otherwise. The headset takes the rate a heavy
## room can hold: at 120 Hz the 8.3 ms budget goes over on both CPU and GPU, and a
## missed frame is reprojected and repeated, so the higher rate buys stale frames
## rather than smoothness. A PCVR runtime drives a display whose rate it already
## knows, so it takes the highest one offered.
const DISPLAY_RATE_HEADSET := 72.0
## Where Eye Buffer starts: about the Quest 3 panel's edge over the runtime's
## recommendation, 2064/1680 = 1.229. It is NOT the ceiling, and the old claim here that past the panel the
## extra pixels are "resolved away by the compositor" was wrong — supersampling
## above panel resolution still suppresses the aliasing that minified content
## (a core's picture across the room) shows. RetroGameDevVR ships 1.75-2.0.
##
## STALE, and left here with its provenance because it is worth knowing why.
## Measured 2026-08-26 19:51 in the bedroom, MSAA 4x, foveation HIGH, static
## head, no core running:
##
##   scale  per eye      72 Hz   120 Hz    120 Hz, foveation OFF
##   1.00   1680x1760     72      120       120
##   1.25   2100x2200     72      120       105
##   1.50   2520x2640     72      105        78
##   1.75   2940x3080     72       85        58
##   2.00   3360x3520     72       68        43
##
## The room it describes no longer exists. `Polish bedroom exterior` landed at
## 22:12 the SAME EVENING, two hours and twenty-one minutes later, and put a
## street outside the window: four houses, a tree row and nine shrubs. Measured
## 2026-09-01 on a Quest 3 at x1.75, that street is 7.9 ms — the houses 1.15,
## the trees 2.44, and the shrubs 4.27, because alpha-tested foliage is paid for
## in overdraw on a tiler rather than in triangles.
##
## So the ladder was never re-measured against the room that shipped. What holds
## 72 Hz today, with the shell and the props both on the baked volume and the
## redundant lights retired:
##
##   scale  per eye      72 Hz
##   1.00   1680x1760     72   (8.5 ms)
##   1.25   2100x2200     72   (11.6 ms)
##   1.40   2352x2464     64   (13.4 ms)
##   1.75   2940x3080     42   (19.4 ms)
##
## x1.75 is out of reach and it is the ROOM, not one subsystem: with the shell
## baked, the props baked, the lights retired and the ENTIRE street hidden, it
## still measures 14.5 ms / 56 fps against a budget of about 12.3. What is left
## at that point is the shell and the machines being rasterised at 18.1 Mpixel a
## frame, and the only thing that reduces that is foveation.
##
## Foveation DOES reproduce, and the 2026-09-01 claim that it returned nothing
## on any path was wrong: measured 2026-09-08 with cold launches, MSAA off on
## both arms and the Adreno profiler layer off, the arcade at x1.75 goes 24.8 ms
## OFF to 16.5 ms HIGH, and to 11.9 ms / 69 fps at the MAX tier. (The 09-01
## sweep ran with `ovrgpuprofiler -e` left armed by a RenderDoc launch, and its
## OFF arm kept MSAA while its ON arm did not.) What is left at MAX is a ~1 ms
## shortfall against a locked 72 once the compositor's 2.2 ms timewarp is
## counted on the same GPU.
const EYE_BUFFER_DEFAULT := 1.25

## Which headset is running this, resolved once by detect_device(). Every measured
## constant above was taken on a Quest 3, and applying them unchanged to a Quest 2
## is what this exists to stop: a Quest 2 rendered 1.229x, i.e. 51% more
## pixels than its own runtime asked for, on an Adreno 650 at 525 MHz.
enum Device { UNKNOWN, QUEST_2, QUEST_3, QUEST_3S, DESKTOP }

## Per-device starting points.
## UNKNOWN takes the conservative row on purpose: an unrecognised headset is far
## likelier to be weak than strong, and guessing high is the bug this fixes.
## An optional "msaa" (a Viewport.MSAA_*) overrides STARTS_HEADSET's 4x: every Quest named
## here starts at 2x (the Quest 2 since 2026-12-27). The Quest 3 and 3S's eye buffer was
## 1.75x (2026-11-18) for the sake of the pictures across the room; those have headset
## layers of their own now (ScreenLayer), so the room itself is drawn at 1.25x, 2.0-2.3 ms
## of GPU a frame less (2026-12-24, performance.md "Screens on layers of their own").
## An optional "glow" sets the starting glow switch. Every headset row starts it OFF (2026-11-18): it is
## the only full-frame post-process the mobile backend still runs. UNKNOWN is a
## headset too, as only a desktop build is DESKTOP.
const DEVICE_DEFAULTS := {
	Device.QUEST_2: {"eye_buffer_scale": 1.0, "msaa": Viewport.MSAA_2X, "glow": false},
	Device.UNKNOWN: {"eye_buffer_scale": 1.0, "glow": false},
	Device.QUEST_3: {"eye_buffer_scale": EYE_BUFFER_DEFAULT, "msaa": Viewport.MSAA_2X,
			"glow": false},
	Device.QUEST_3S: {"eye_buffer_scale": EYE_BUFFER_DEFAULT, "msaa": Viewport.MSAA_2X,
			"glow": false},
	Device.DESKTOP: {"eye_buffer_scale": EYE_BUFFER_DEFAULT},
}

## Frames between tiny GPU-blurred regional samples for TV/handheld glow.
## Six is 12 Hz at the Quest baseline of 72 Hz: responsive after the blur, while
## avoiding a separate canvas draw for every active screen on every eye frame.
var screen_light_interval: int = 6

## Viewport.MSAA_* level applied to the root (XR) viewport.
var msaa_3d: int = Viewport.MSAA_2X
var post_aa: PostAA = PostAA.OFF
var shadow_quality: ShadowQuality = ShadowQuality.OFF
var ao_quality: AOQuality = AOQuality.OFF
var render_scale: float = 1.0
var eye_buffer_scale: float = EYE_BUFFER_DEFAULT
var screen_buffer_scale: float = SCREEN_BUFFER_SCALE_DEFAULT
## Requested XR display refresh rate. 0 means the platform default above.
var display_rate: float = 0.0
## Whether the quality governor (quality_governor.gd) may step a room's quality down to hold the display rate.
var auto_adjust: bool = false
var foveation_level: Foveation = Foveation.HIGH
## Whether foveation follows the player's gaze where the headset can (EyeTrackedFoveation).
var foveation_eye_tracked: bool = true
var _gaze_said := false
var _awaiting_room := false
## Whether the eye images in use were made while Meta's level was above zero: only then do they carry the
## headset's density maps. They are made at the first frame (after the first apply_foveation) and again at every
## eye buffer resize.
var _meta_images := false
var _foveation_applied := false
## Whether the viewport reads the headset's density map (VRS_XR on a live XR interface).
var _foveation_live: bool = false
## XR_FB subsampled eye images: a tile the density map shades coarsely is also STORED coarsely. About 3 ms
## of GPU a frame in the bedroom on a Quest 3 (bedroom-probe.md). Used wherever they can be (_wants_subsampled).
## vrsprobe.cfg "subsampled": false switches them off for a test.
var _subsampled_allowed: bool = true
## Engine glow. The rooms author it; this is the switch that can take it away,
## because it is the only full-frame post-process the mobile backend still runs
## and it is what reads the eye buffer back.
var glow_enabled: bool = true
## The light a screen throws into the room (ScreenCastLight): three spotlights
## per lit screen, reaching metres, shaded per pixel on everything they reach.
## On a Quest 3 that put lit consoles and sets at 2-5 GPU clocks a fragment
## against 0.2 for baked ones, so the mobile renderer starts without it; the
## desktop keeps it. _ready sets the platform default before the saved
## preference is read, so a player's choice on either wins.
var screen_lights_enabled: bool = true
## Which tube stage the televisions and packed-screen panels draw with. True installs the mobile tier
## (crt_effect_mobile.gdshader: unshaded, opaque, no halation/grain/wear) in
## place of the lit full-featured stage, including VHS, static and packed-screen
## callers. The mobile renderer starts
## fast; a saved preference on either platform wins, the same way the screen
## lights do. Read at material creation by RetroTV.crt_shader(), so a change
## reaches sets spawned afterwards.
var crt_fast: bool = false

## NVIDIA's path tracer and DLSS, which exist only in NVIDIA's engine fork
## (github.com/NVIDIA-RTX/godot, `nvidia-pt-dlss`), on Forward+ with an RTX card.
## Stock Godot has neither, so every property and constant of theirs is reached
## by NAME (set()/ClassDB), never written out: this file must still parse on the
## stock 4.7.2 that ships, where the rows below are simply not offered. Flat
## desktop only: neither knows about a second eye (no multiview in either), so a
## PCVR session stands them down as it does Render Scale.
var path_tracing: bool = false
var pt_bounces: int = 3
var pt_samples: int = 1
## What scales the 3D pass up to the display (GRAPHICS > Upscaler). OFF draws it at the display's resolution
## (Render Scale below 100% is held at 100%; above it still supersamples); FSR is FSR 1, the default; DLSS
## needs NVIDIA's engine and an RTX card. Saved as an int: append only.
enum Upscaler { OFF, FSR, DLSS }
var upscaler: Upscaler = Upscaler.FSR
const PT_BOUNCES_MAX := 8
const PT_SAMPLES_MAX := 4
## Streamline.StreamlineCapabilityType.STREAMLINE_CAPABILITY_DLSS, by value: the
## enum is not there to name on a stock engine.
const _STREAMLINE_CAPABILITY_DLSS := 0
## ..._DLSS_RR, the path tracer's denoiser.
const _STREAMLINE_CAPABILITY_DLSS_RR := 2
## Whether the room is path traced now, on every change of the switch. A room whose light is BAKED (a mod's
## pre-lit shell) must draw itself unbaked under the tracer, or every wall is a lamp and the frame goes white;
## it reads effective_path_tracing() as it builds and listens here after.
signal path_tracing_changed(on: bool)

## A lamp's real size (m) in this meta gives it soft shadows and a highlight its own shape under the path tracer, and only
## there: the rasterizer would turn a sized light's shadow map to its slow soft filter (configure_light).
const TRACED_SIZE_META := &"traced_size"
## Whether a desktop draws the rooms' walls, floors and ceilings from their bake alone (baked_walls()), on every change.
## Always told BEFORE path_tracing_changed, so a room that hears both answers the second from a settled first.
signal baked_walls_changed(on: bool)
var _baked_walls_told := false
## Desktop window state. Empty resolution means "leave the window where it is".
var window_mode: String = ""
var resolution: String = ""
## The most frames a second the desktop room is drawn at; 0 is no cap beyond the
## display's vsync. The consoles run on their own threads, so a lower cap is CPU
## and GPU handed to them: two cabled PlayStation 2s in a heavy scene share the
## fast cores with the room (ps2-ilink.md). Never applied under a headset, whose
## runtime paces the frames (apply_frame_cap).
var frame_cap: int = 0
const FRAME_CAPS: Array[int] = [0, 30, 60, 90, 120, 144]
## The desktop camera's zoom: 1 is the Field of View as set, higher shows everything
## that much closer (DesktopWindow.zoomed_fov). Saved; never applied in a headset. The
## desktop starts at 1x, the Field of View as set (a 2x start was too cramped, 2026-10-22).
const ZOOM_MIN := 1.0
const ZOOM_MAX := 4.0
const ZOOM_DEFAULT := 1.0
var zoom: float = ZOOM_DEFAULT
var _zoom_save_token := 0

var _desktop: bool
## Resolved by detect_device(), which cannot run in _ready(): XR_META_headset_id
## only answers once the OpenXR instance exists, and this autoload is built before
## the XR rig. xr_init.gd calls it.
var device: Device = Device.UNKNOWN
## Whether a prefs file was on disk at boot. A device default is a first-launch
## starting point, never an override of something the player chose.
var _had_prefs_file: bool = false


func _ready() -> void:
	_desktop = OS.get_name() != "Android"
	Engine.max_physics_steps_per_frame = MAX_PHYSICS_STEPS
	_read_vrs_overrides()
	# Per-second pacing of every running machine, for a lag measured in the room.
	if OS.has_environment("XENU_PACE_TRACE"):
		add_child(load("res://Scripts/Objects/systems/pace_trace.gd").new())
	# What keeps redrawing the cached spot/omni shadow maps (performance.md, "What dirties the shadows").
	if OS.has_environment("XENU_SHADOW_DIRTY_PROBE"):
		add_child(load("res://Scripts/Objects/systems/shadow_dirty_probe.gd").new())
	# A [Memory] line whenever Godot's memory moves by 8 MiB (performance.md, "Memory census").
	add_child(MemoryWatch.new())
	# The old full-frame readback needed a 30-frame Quest throttle. The new path
	# transfers only an older, completed 12x8 pass, so both renderers use this cadence.
	screen_light_interval = 6
	# Before load_prefs, so what was saved wins; applied below, once, with it.
	set_starting_quality(STARTS_DESKTOP if _desktop else STARTS_HEADSET)
	screen_lights_enabled = RenderingServer.get_current_rendering_method() != "mobile"
	crt_fast = RenderingServer.get_current_rendering_method() == "mobile"
	load_prefs()
	# load_prefs restores the saved foveation, which would undo a boot override.
	_read_vrs_overrides()
	ScreenCastLight.compile_glow(screen_lights_enabled)   # before a room loads the shaders
	adjust_lights()
	apply_render_scale()
	RenderingServer.global_shader_parameter_set(&"path_traced", effective_path_tracing())
	_sync_pt_decals()
	_sync_pt_hold.call_deferred()   # LoadingOverlay enters the tree after this
	apply_msaa()
	apply_post_aa()
	apply_forced_quality()
	apply_shadow_quality()
	apply_ao_quality()
	# apply_foveation() is not called here: xr_init.gd calls it once the OpenXR
	# instance exists, after the eye buffer is applied, so the swapchain and the
	# VRS texture are built once at the right size. It IS honoured at boot.
	# Lights and each room's WorldEnvironment arrive with every scene load, and
	# lights also with every spawned TV or handheld, so both are configured as
	# they enter the tree rather than swept for.
	get_tree().node_added.connect(_on_node_added)
	get_tree().on_request_permissions_result.connect(_on_permission_answered)
	if not _desktop and RenderingServer.get_current_rendering_method() == "mobile" and QUALITY_GOVERNOR.enabled:
		_governor = QUALITY_GOVERNOR.new()
		_governor.name = "QualityGovernor"
		_governor.set("qm", self)
		_governor.set("on", auto_adjust)
		add_child(_governor)
		print("[QualityManager] automatic quality %s" % ("on" if auto_adjust else "off (the player's setting)"))
	if _is_forward_plus() and DisplayServer.get_name() != "headless":
		# One shadow draw per object instead of one per part (ShadowMerge). Forward+ only: the Quest's props
		# are on a baked volume and cast nothing. Not headless: nothing is drawn (and a suite makes its own).
		var merge := ShadowMerge.new()
		merge.name = "ShadowMerge"
		add_child(merge)
	if not _desktop:
		# A sleeping cord's support check looks at a rotating quarter of the cord each poll on a headset (the rope's
		# sleep/ cases: a table taken away still wakes it in 42 ticks); a desktop keeps every particle (stride 1).
		VerletRope.set_sleep_poll_stride(4)
	_log_state()
	_run_vrs_probe()


## Read the VRS overrides BEFORE anything applies foveation.
##
## The whole sweep so far set foveation part way into a session, which is what
## `vrsprobe.cfg` is for — and an XR runtime normally wants its foveation
## requested when the swapchain is CREATED. Applying it later can be quietly
## ignored, which would look exactly like the inert result measured: a level
## that reports live and changes no frame time. This reads the same file at the
## top of _ready so the boot path can be measured too, and leaves the file in
## place for _run_vrs_probe to consume as usual.
func _read_vrs_overrides() -> void:
	var path := _vrs_probe_cfg_path()
	if path.is_empty():
		return
	var cfg := JsonStore.read_dict(path, "QualityManager")
	if cfg.is_empty():
		return
	if cfg.has("subsampled"):
		_subsampled_allowed = bool(cfg["subsampled"])
	if cfg.has("no_governor"):
		QUALITY_GOVERNOR.enabled = not bool(cfg["no_governor"])
		print("[VRSProbe] quality governor %s" % ("on" if QUALITY_GOVERNOR.enabled else "off"))
	if cfg.has("opaque_near_first"):
		# The patched engine draws opaque surfaces near first (docs/patches/godot-4.7.2/godot-4.7.2-opaque-near-first.patch); false is the
		# control arm. Read by the engine every frame, so it takes effect at once.
		ProjectSettings.set_setting("rendering/renderer/mobile/opaque_near_first", bool(cfg["opaque_near_first"]))
		print("[VRSProbe] opaque near first %s" % bool(cfg["opaque_near_first"]))
	if cfg.has("physics_hz"):
		physics_hz_override = maxi(int(cfg["physics_hz"]), 0)
		print("[VRSProbe] physics rate override %d Hz" % physics_hz_override)
	if cfg.has("no_shadow_merge"):
		ShadowMerge.enabled = not bool(cfg["no_shadow_merge"])
		print("[VRSProbe] shadow merge %s" % ("off" if bool(cfg["no_shadow_merge"]) else "on"))
	if cfg.has("no_loading_card_layer"):
		LoadingCardLayer.enabled = not bool(cfg["no_loading_card_layer"])
		print("[VRSProbe] loading card on a layer of its own %s" % ("on" if LoadingCardLayer.enabled else "off"))
	if cfg.has("no_runtime_volume"):
		runtime_volume_enabled = not bool(cfg["no_runtime_volume"])
		print("[VRSProbe] runtime prop volume %s" % ("on" if runtime_volume_enabled else "off"))
	if cfg.has("detail_cull_k"):
		detail_cull_k = maxf(float(cfg["detail_cull_k"]), 0.0)
		detail_cull_enabled = detail_cull_k > 0.0
		print("[VRSProbe] detail cull k %.1f" % detail_cull_k)
	if cfg.has("no_flat"):
		PropLighting.flatten_enabled = not bool(cfg["no_flat"])
		print("[VRSProbe] flat prop shaders %s" % ("off" if bool(cfg["no_flat"]) else "on"))
	if cfg.has("boot_scene"):
		# Boot straight into a named scene, so a bare room can be measured on the
		# same build, the same headset and the same eye buffer as the real one.
		# Without that, "the room is the cost" is an attribution nobody checked.
		_probe_boot_scene(String(cfg["boot_scene"]))
	if cfg.has("boot_glow"):
		# Glow is what keeps the mobile renderer off its one-pass path (a separate
		# post pass), and that is what the engine means by "rendering features in
		# use" when it refuses subsampled images. Set, never saved.
		glow_enabled = bool(cfg["boot_glow"])
		print("[VRSProbe] glow %s for this run" % ("on" if glow_enabled else "off"))
	if cfg.has("boot_eye_buffer"):
		# The swapchain is made at this size from the first frame. "eye_buffer"
		# resizes mid-session, and at 1.75x that reallocation got the app killed
		# for memory (lmkd) before a single frame at the new size.
		eye_buffer_scale = clampf(float(cfg["boot_eye_buffer"]), EYE_BUFFER_SCALE_MIN, EYE_BUFFER_SCALE_MAX)
		print("[VRSProbe] eye buffer x%.3f for this run" % eye_buffer_scale)
	if cfg.has("boot_msaa"):
		msaa_3d = clampi(int(cfg["boot_msaa"]), Viewport.MSAA_DISABLED, Viewport.MSAA_8X)
		print("[VRSProbe] msaa %d for this run" % msaa_3d)
	if cfg.has("boot_foveation"):
		foveation_level = clampi(int(cfg["boot_foveation"]),
			Foveation.OFF, Foveation.MAX) as Foveation
	print("[VRSProbe] boot overrides: foveation %d" % int(foveation_level))


## The probe cfg to read, user:// first, or "" when there is none (the normal
## case, so it is silent). A cfg that exists but cannot be read or parsed is
## NOT silent: JsonStore warns under QualityManager, because the only person who
## writes one is someone on adb waiting for the probe to arm, and a quiet return
## looked exactly like a build that ignores the file.
func _vrs_probe_cfg_path() -> String:
	if FileAccess.file_exists("user://vrsprobe.cfg"):
		return "user://vrsprobe.cfg"
	if FileAccess.file_exists(VRS_PROBE_EXTERNAL_CFG):
		return VRS_PROBE_EXTERNAL_CFG
	return ""


func _probe_boot_scene(path: String) -> void:
	if not ResourceLoader.exists(path):
		push_error("[VRSProbe] boot_scene %s does not exist" % path)
		return
	print("[VRSProbe] boot_scene -> %s" % path)
	get_tree().change_scene_to_file.call_deferred(path)


## On-device QA hook: a
## `vrsprobe.cfg` applies a Foveation level and/or Eye Buffer scale part way
## into a session, so the mid-session path can be exercised over adb with
## nobody in the headset to work the graphics menu.
##
## `{"after": 400, "foveation": 3, "eye_buffer": 2.0}` — `after` in frames,
## the other two optional. Taken from the external files dir as well as
## user://, because a release build cannot be reached by `adb run-as`. The cfg
## is deleted as it is read, so a crashed run cannot wedge the next launch.
func _run_vrs_probe() -> void:
	var path := _vrs_probe_cfg_path()
	if path.is_empty():
		return
	var cfg := JsonStore.read_dict(path, "QualityManager")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if cfg.is_empty():
		print("[VRSProbe] %s held nothing to apply, removed it" % path)
		return
	# Seconds rather than frames when asked for: under RenderDoc injection the
	# warm runs at a fraction of a frame a second, so a frame count fires long
	# after the capture it was meant to precede.
	if cfg.has("after_sec"):
		var secs := float(cfg["after_sec"])
		print("[VRSProbe] armed: %s, in %.1f s" % [JSON.stringify(cfg), secs])
		await get_tree().create_timer(secs).timeout
	else:
		var after: int = int(cfg.get("after", 400))
		print("[VRSProbe] armed: %s, in %d frames" % [JSON.stringify(cfg), after])
		for i in after:
			await get_tree().process_frame
	# The welcome page stands in front of the player at every launch, and nobody is in the headset to press Done:
	# every probe run of 2026-12-09 measured the room with a 1.1 m opaque page (and its menu clip) in front of it.
	# Put away, NOT marked seen (WelcomePanel.put_away), so the player's setting is untouched. "keep_welcome": true
	# leaves it up.
	if not bool(cfg.get("keep_welcome", false)):
		for node in get_tree().root.find_children("*", "Node3D", true, false):
			if node is WelcomePanel:
				(node as WelcomePanel).put_away("vrsprobe")
				print("[VRSProbe] welcome page put away for the measurement")
	if cfg.has("eye_buffer"):
		print("[VRSProbe] eye_buffer -> %.2f" % float(cfg["eye_buffer"]))
		# Applied, never saved: a probe value that outlives the run is a graphics
		# setting the player never chose. That is how a x1.75 ladder rung was still
		# the eye buffer a week later, at 26 fps.
		eye_buffer_scale = clampf(float(cfg["eye_buffer"]), EYE_BUFFER_SCALE_MIN, EYE_BUFFER_SCALE_MAX)
		apply_eye_buffer_scale()
	if cfg.has("msaa"):
		var m := int(cfg["msaa"])
		print("[VRSProbe] msaa -> %d" % m)
		get_tree().root.msaa_3d = m as Viewport.MSAA
	if bool(cfg.get("fov_pattern", false)) or cfg.has("fov_load"):
		_probe_foveation_pattern(int(cfg.get("fov_load", 0)))
	if bool(cfg.get("haptics", false)):
		await _probe_haptics()
	if cfg.has("power_on"):
		# Switch on the room's machine of this systemid (its media already in it)
		# and log its core's frame rate each second, so a core's cost in the ROOM
		# can be measured with nobody in the headset.
		_probe_power_on(str(cfg["power_on"]))
		if cfg.has("power_on_settle_sec"):
			await get_tree().create_timer(float(cfg["power_on_settle_sec"])).timeout
			print("[VRSProbe] power_on: settled, the rest runs now")
	if cfg.has("hide"):
		# Probe knob for the "what would you cut from the room" question: hide a
		# named subtree and measure what it was costing, rather than reasoning
		# about it from a draw list.
		for want in cfg["hide"]:
			var hit := 0
			for node in get_tree().root.find_children("*", "Node3D", true, false):
				if node.name == String(want):
					(node as Node3D).visible = false
					hit += 1
			print("[VRSProbe] hide '%s' -> %d node(s)" % [want, hit])
	if cfg.has("hide_groups"):
		# Spawned hardware is not named in any scene file - it is restored at run
		# time and only findable by its group. Without this a "bare room" still
		# has every console and television in it, which is the opposite of the
		# thing being measured.
		for g in cfg["hide_groups"]:
			var hit := 0
			for node in get_tree().get_nodes_in_group(String(g)):
				if node is Node3D:
					(node as Node3D).visible = false
					hit += 1
			print("[VRSProbe] hide group '%s' -> %d node(s)" % [g, hit])
	if cfg.has("hide_scenes"):
		# Spawned duplicates carry generated names, so a kind can only be
		# addressed by the scene it was instanced from - the same key the
		# bisect below buckets by.
		for want in cfg["hide_scenes"]:
			var hit := 0
			for node in get_tree().get_nodes_in_group("spawned"):
				if node is Node3D and node.scene_file_path == String(want):
					(node as Node3D).visible = false
					hit += 1
			print("[VRSProbe] hide_scenes '%s' -> %d node(s)" % [want, hit])
	if cfg.has("filter_sweep"):
		# Cycle the compositor's layer filters a few seconds apart so screencaps
		# of ONE head pose can be compared: (sharpen, supersample) as the plugin
		# enums, 0 off / 1 normal / 2 quality.
		var ext: Object = Engine.get_singleton("OpenXRFbCompositionLayerSettingsExtension")
		if ext != null:
			for pair in [[1, 0], [2, 0], [1, 2], [1, 1], [0, 0], [1, 0]]:
				ext.call("set_projection_layer_sharpening_mode", int(pair[0]))
				ext.call("set_projection_layer_supersampling_mode", int(pair[1]))
				print("[VRSProbe] filter -> sharpen %d supersample %d" % [int(pair[0]), int(pair[1])])
				await get_tree().create_timer(float(cfg["filter_sweep"])).timeout
	if cfg.has("origin_yaw"):
		# Turn the player's origin in place, so a headset resting on a desk can
		# be pointed at the part of the room being measured. Degrees, relative.
		var origin := get_tree().root.find_child("XROrigin3D", true, false) as Node3D
		if origin != null:
			origin.rotate_y(deg_to_rad(float(cfg["origin_yaw"])))
			print("[VRSProbe] origin_yaw -> %.0f" % float(cfg["origin_yaw"]))
	if cfg.has("yaw_sweep"):
		# Same thing on a timer: every step turns by the given degrees and logs
		# it, so screencaps can find the heading that frames the target.
		var origin := get_tree().root.find_child("XROrigin3D", true, false) as Node3D
		if origin != null:
			for i in 8:
				await get_tree().create_timer(6.0).timeout
				origin.rotate_y(deg_to_rad(float(cfg["yaw_sweep"])))
				print("[VRSProbe] yaw step %d" % (i + 1))
	if cfg.has("max_lights"):
		_probe_cap_lights(int(cfg["max_lights"]))
	if cfg.has("frame_synthesis"):
		# XR_EXT_frame_synthesis (SpaceWarp): the app renders at half rate and the runtime synthesises the rest.
		var fs: Object = Engine.get_singleton("OpenXRFrameSynthesisExtension") if Engine.has_singleton("OpenXRFrameSynthesisExtension") else null
		var available: bool = fs != null and bool(fs.call("is_available"))
		print("[VRSProbe] frame synthesis available=%s" % available)
		if available:
			fs.set("enabled", bool(cfg["frame_synthesis"]))
			print("[VRSProbe] frame synthesis enabled=%s" % fs.call("is_enabled"))
	if cfg.has("foveation"):
		print("[VRSProbe] foveation -> %d" % int(cfg["foveation"]))
		foveation_level = clampi(int(cfg["foveation"]), Foveation.OFF, Foveation.MAX) as Foveation \
			if supports_foveation() else Foveation.OFF
		apply_foveation()
	print("[VRSProbe] applied, foveation_live=%s" % foveation_live())
	if bool(cfg.get("profile_transfers", false)):
		_probe_profile_transfers = true
	if cfg.has("profile_scripts"):
		_probe_profile_scripts(maxi(int(cfg["profile_scripts"]), 1))
	if cfg.has("sweep"):
		await _probe_sweep(cfg["sweep"] as Array, maxi(int(cfg.get("frames", 90)), 30))
	if cfg.has("bisect_scenes"):
		await _probe_bisect_scenes(maxi(int(cfg["bisect_scenes"]), 30))
	if cfg.has("bisect_children"):
		await _probe_bisect_children(String(cfg["bisect_children"]), int(cfg.get("frames", 60)))
	if cfg.has("report") or _probe_profile_transfers:
		_probe_report(maxi(int(cfg.get("report", 72)), 1))


## Every shaped effect on both controllers, then the two motors swept from the big
## one to the small one, and whether the headset's runtime took each. How they feel
## is a hand's to say.
func _probe_haptics() -> void:
	var driver := Haptics.driver()
	var effects := {"cartridge": HapticEffect.cartridge_insert(), "arcade_press": HapticEffect.arcade_press(),
		"arcade_release": HapticEffect.arcade_release(), "knob_detent": HapticEffect.knob_detent(),
		"knob_end": HapticEffect.knob_end()}
	for hand: StringName in HapticDriver.HANDS:
		print("[VRSProbe] haptics %s: available=%s detailed=%s" % [hand, driver.available(hand), Haptics.detailed()])
		for what: String in effects:
			print("[VRSProbe] haptics %s %s taken=%s" % [hand, what, driver.play(hand, effects[what])])
			await get_tree().create_timer(0.8).timeout
	var motors := MotorRumbleEvent.new()
	motors.indefinite = true
	XRToolsRumbleManager.add(&"vrsprobe", motors, HapticDriver.HANDS.keys())
	var held := 0
	for i in 180:
		motors.weak = i / 179.0
		motors.strong = 1.0 - motors.weak
		motors.magnitude = XRToolsRumbleManager.combine_magnitudes(motors.weak, motors.strong)
		await get_tree().process_frame
		if driver.streaming(&"left_hand") and driver.streaming(&"right_hand"):
			held += 1
	XRToolsRumbleManager.clear(&"vrsprobe")
	print("[VRSProbe] haptics rumble: streamed on both hands for %d of 180 frames" % held)


func _probe_power_on(systemid: String) -> void:
	var host: RetroSystem = null
	for n: Node in get_tree().root.find_children("*", "Node3D", true, false):
		if n is RetroSystem and str((n as RetroSystem).systemid) == systemid:
			host = n as RetroSystem
			break
	if host == null:
		print("[VRSProbe] power_on: no %s in the room" % systemid)
		return
	print("[VRSProbe] power_on: %s %s" % [systemid, host.get_path()])
	host.power_on()
	var lib: Node = null
	var last := -1
	while is_inside_tree() and is_instance_valid(host):
		await get_tree().create_timer(1.0).timeout
		if lib == null or not is_instance_valid(lib):
			var found := host.find_children("*", "Libretro", true, false)
			lib = found[0] if not found.is_empty() else null
		if lib == null or not lib.has_method("GetFrameCount"):
			print("[VRSProbe] core %s: no Libretro node yet" % systemid)
			continue
		var frames := int(lib.call("GetFrameCount"))
		if last >= 0:
			print("[VRSProbe] core %s frames=%d godot_fps=%d physics: active=%d pairs=%d islands=%d" % [
				systemid, frames - last, Engine.get_frames_per_second(),
				Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS),
				Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS),
				Performance.get_monitor(Performance.PHYSICS_3D_ISLAND_COUNT)])
		last = frames


## One level down from _probe_bisect_scenes: every spawned node instanced from
## `scene` has its direct children bucketed by name, and each bucket is hidden
## across all of them in turn. Before that, a census of the first one — every
## MeshInstance3D under it with its surface count and how each material blends,
## because an alpha-tested surface costs a tiler far more than an opaque one.
func _probe_bisect_children(scene: String, frames: int) -> void:
	var rid := get_tree().root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	var hosts: Array[Node3D] = []
	for node: Node in get_tree().get_nodes_in_group("spawned"):
		if node is Node3D and node.scene_file_path.get_file().get_basename() == scene:
			hosts.append(node as Node3D)
	if hosts.is_empty():
		print("[VRSProbe] bisect_children: no spawned '%s'" % scene)
		return
	print("[VRSProbe] census of %s (%d hosts):" % [hosts[0].name, hosts.size()])
	var meshes: int = 0
	var surfaces: int = 0
	for mi: Node in hosts[0].find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or not m.is_visible_in_tree():
			continue
		meshes += 1
		var modes: Array = []
		for s in m.mesh.get_surface_count():
			surfaces += 1
			var mat: Material = m.get_active_material(s)
			var mode := "?"
			if mat is BaseMaterial3D:
				mode = "T%d" % int((mat as BaseMaterial3D).transparency)
			elif mat is ShaderMaterial:
				mode = "shader"
			modes.append(mode)
		print("[VRSProbe]   %-40s %2d surf  %s" % [
			str(hosts[0].get_path_to(m)).right(40), m.mesh.get_surface_count(), " ".join(modes)])
	print("[VRSProbe]   %d visible meshes, %d surfaces" % [meshes, surfaces])
	var buckets: Dictionary = {}
	for host in hosts:
		for child: Node in host.get_children():
			if child is Node3D:
				if not buckets.has(child.name):
					buckets[child.name] = []
				(buckets[child.name] as Array).append(child)
	var baseline := await _probe_average_gpu(rid, frames)
	print("[VRSProbe] children baseline gpu %.2f ms, %d buckets" % [baseline, buckets.size()])
	var keys: Array = buckets.keys()
	keys.sort()
	for key: String in keys:
		var nodes: Array = buckets[key]
		var was: Array = []
		for n: Node3D in nodes:
			was.append(n.visible)
			n.visible = false
		var hidden := await _probe_average_gpu(rid, frames)
		for i in nodes.size():
			(nodes[i] as Node3D).visible = was[i]
		print("[VRSProbe]   without %-24s x%-2d  gpu %.2f ms  saves %.2f ms" % [
			key, nodes.size(), hidden, baseline - hidden])


## What each KIND of spawned object costs the eye viewport, in one run: the
## spawned nodes are bucketed by the scene they were instanced from, every
## bucket is hidden in turn for `frames` frames, and the root viewport's
## measured GPU time is printed against the unhidden baseline. A negative
## saving is noise; the frame count is what averages it out.
func _probe_bisect_scenes(frames: int) -> void:
	var rid := get_tree().root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	var buckets: Dictionary = {}
	for node: Node in get_tree().get_nodes_in_group("spawned"):
		if node is Node3D and not node.scene_file_path.is_empty():
			var key := node.scene_file_path.get_file().get_basename()
			if not buckets.has(key):
				buckets[key] = []
			(buckets[key] as Array).append(node)
	var baseline := await _probe_average_gpu(rid, frames)
	print("[VRSProbe] bisect baseline gpu %.2f ms over %d frames, %d kinds" % [baseline, frames, buckets.size()])
	var keys: Array = buckets.keys()
	keys.sort()
	for key: String in keys:
		var nodes: Array = buckets[key]
		for n: Node3D in nodes:
			n.visible = false
		var hidden := await _probe_average_gpu(rid, frames)
		for n: Node3D in nodes:
			n.visible = true
		print("[VRSProbe]   without %-22s x%-2d  gpu %.2f ms  saves %.2f ms" % [
			key, nodes.size(), hidden, baseline - hidden])


## Several what-ifs in ONE run, each measured against the same baseline and then undone, because the
## headset lies on a desk and a relaunch points it somewhere else: `"sweep": [{"label": "no set",
## "hide": ["Set"], "hide_groups": ["spawned"], "max_lights": 0, "msaa": 0, "lights_off": true, "hide_class": ["ReflectionProbe"],
## "debug_draw": 1}, ...]` (debug_draw 1 = unshaded: what the props would cost on a baked shader).
## `"prop_tangents": true` puts the props on the shader that reads tangents for the step (PropLighting's
## NO_NORMAL_MAP variant off), so "saves" is negative by what the variant saves. `"tonemap": 0` sets every
## WorldEnvironment's tonemapper (Environment.ToneMapper) for the step: the per-fragment tonemap's price.
## `"hide_shader": ["street_layer.gdshader", "StandardMaterial3D:1", "runtime"]` hides every geometry drawing
## with one of them (a file name, a BaseMaterial3D by shading mode, or a shader built in code).
## `"subsampled": true` rebuilds the eye images as subsampled ones for the step (false: as plain ones). `"sharpen": 0` sets the compositor's sharpening (0 off, 1 normal,
## 2 quality, the project's). `"bedroom_volume": true` puts the bedroom's walls back on the volume.
## `"foveation": 0` sets the foveation level for the step. `"kept_unshaded": true` draws the materials scripts keep in
## their flat color (PropLighting.use_kept_bake).
## `lights_off` hides every Light3D; `max_lights` keeps the N strongest. The baseline is re-measured
## between steps, so a drift (heat, a settling room) shows instead of being read as a saving.
func _probe_sweep(steps: Array, frames: int) -> void:
	var root := get_tree().root
	var rid := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	for step: Variant in steps:
		var s: Dictionary = step if step is Dictionary else {}
		var baseline := await _probe_average_gpu(rid, frames)
		var hidden: Array[Node3D] = []
		var hide_node := func(n: Node3D) -> void:
			if n.visible:
				n.visible = false
				hidden.append(n)
		for want: Variant in s.get("hide", []):
			for node in root.find_children(String(want), "Node3D", true, false):
				hide_node.call(node)
		for g: Variant in s.get("hide_groups", []):
			for node in get_tree().get_nodes_in_group(String(g)):
				if node is Node3D:
					hide_node.call(node)
		if s.has("hide_small") or s.has("hide_far"):
			# By size or by distance rather than by kind: many small draws vs few big ones.
			var cam := root.get_camera_3d()
			var small := float(s.get("hide_small", 0.0))
			var far := float(s.get("hide_far", 0.0))
			for gi: Node in root.find_children("*", "GeometryInstance3D", true, false):
				var g := gi as GeometryInstance3D
				if not g.is_visible_in_tree():
					continue
				var box := g.global_transform * g.get_aabb()
				if (small > 0.0 and box.size.length() < small) or (far > 0.0 and cam != null 						and box.get_center().distance_to(cam.global_position) > far):
					hide_node.call(g)
		# By what draws it: every visible geometry with a surface on one of the named shaders (file name, or
		# "StandardMaterial3D:<shading mode>", or "runtime" for a shader built in code, PropLighting's variants).
		var shader_names: Array = s.get("hide_shader", [])
		if not shader_names.is_empty():
			for gi: Node in root.find_children("*", "GeometryInstance3D", true, false):
				var g := gi as GeometryInstance3D
				if g.is_visible_in_tree() and _probe_draws_with(g, shader_names):
					hide_node.call(g)
		for c: Variant in s.get("hide_class", []):
			for node in root.find_children("*", String(c), true, false):
				hide_node.call(node)
		if bool(s.get("shading_census", false)):
			_probe_shading_census()
		if s.has("detail_cull_k"):
			var k := float(s["detail_cull_k"])
			for gi in root.find_children("*", "GeometryInstance3D", true, false):
				_detail_cull(gi as GeometryInstance3D, k)
		var lod_was := root.mesh_lod_threshold
		if s.has("lod_threshold"):
			root.mesh_lod_threshold = float(s["lod_threshold"])
		var draw_was := root.debug_draw
		if s.has("debug_draw"):
			root.debug_draw = int(s["debug_draw"]) as Viewport.DebugDraw
		var lights: Array[Light3D] = []
		for node in root.find_children("*", "Light3D", true, false):
			if (node as Light3D).is_visible_in_tree():
				lights.append(node as Light3D)
		if bool(s.get("lights_off", false)) or s.has("max_lights"):
			lights.sort_custom(func(a: Light3D, b: Light3D) -> bool: return a.light_energy > b.light_energy)
			for i in range(0 if bool(s.get("lights_off", false)) else int(s["max_lights"]), lights.size()):
				hide_node.call(lights[i])
		var msaa_was := root.msaa_3d
		if s.has("msaa"):
			root.msaa_3d = int(s["msaa"]) as Viewport.MSAA
		var scale_was := eye_buffer_scale
		if s.has("eye_buffer"):
			eye_buffer_scale = clampf(float(s["eye_buffer"]), EYE_BUFFER_SCALE_MIN, EYE_BUFFER_SCALE_MAX)
			apply_eye_buffer_scale()
		# Restore the two transparent window draws for a paired mobile comparison.
		var exteriors: Array[Node] = []
		if s.get("separate_glass", false):
			for node in root.find_children("Exterior", "Node3D", true, false):
				if node.has_method("use_combined_glass"):
					node.call("use_combined_glass", false)
					exteriors.append(node)
		var lighting_steps := {}
		var volume_shells: Array[Node] = []
		if s.has("bedroom_volume") or s.has("vertex_props") or s.has("realtime_trim") or s.has("full_shell"):
			for node in root.find_children("*", "Node", true, false):
				if node is ShellLighting and s.get("full_shell", false):
					lighting_steps[node] = "use_full_shell"
				if node is ShellLighting and s.get("bedroom_volume", false):
					node.call("use_bedroom_maps", false)
					volume_shells.append(node)
				if node is PropLighting and s.get("vertex_props", false):
					lighting_steps[node] = "use_vertex_props"
				if node is PropLighting and s.get("realtime_trim", false):
					lighting_steps[node] = "use_realtime_trim"
			for node: Node in lighting_steps:
				node.call(lighting_steps[node], true)
		# The prop shader's tangent-free variant off for this step (performance.md, "without tangents").
		var tangent_props: Array[Node] = []
		if bool(s.get("prop_tangents", false)):
			for node in root.find_children("*", "Node", true, false):
				if node is PropLighting:
					tangent_props.append(node)
					node.call("use_tangent_variant", false)
		# The environment's tonemapper for the step (an Environment.ToneMapper int): drawing straight to the target,
		# every fragment runs it, overdrawn ones included, so 0 (Linear) prices the curve per fragment.
		var tonemaps: Dictionary = {}
		if s.has("tonemap"):
			for we in root.find_children("*", "WorldEnvironment", true, false):
				var env := (we as WorldEnvironment).environment
				if env != null:
					tonemaps[env] = env.tonemap_mode
					env.tonemap_mode = int(s["tonemap"]) as Environment.ToneMapper
		var xr := XRServer.find_interface("OpenXR")
		var remade := s.has("subsampled") and xr != null and xr.is_initialized()
		if remade:
			await _probe_subsampled(xr, bool(s["subsampled"]))
		if s.has("sharpen"):
			_probe_sharpen(int(s["sharpen"]))
		var foveation_was := foveation_level
		if s.has("foveation"):
			# Never set_foveation_level(): it saves the preferences, with every boot override in them.
			foveation_level = clampi(int(s["foveation"]), Foveation.OFF, Foveation.MAX) as Foveation
			apply_foveation()
			await get_tree().create_timer(2.0).timeout
			print("[VRSProbe] foveation asked %d, level %d, live %s" % [int(s["foveation"]), int(foveation_level), foveation_live()])
		var kept: Array[Node] = []
		if bool(s.get("kept_unshaded", false)):
			for node in root.find_children("*", "Node", true, false):
				if node is PropLighting:
					kept.append(node)
					node.call("use_kept_bake", false)
		var pso0 := _probe_pso_counts()
		var measured := await _probe_average_gpu(rid, frames)
		var pso1 := _probe_pso_counts()
		print("[VRSProbe] pipelines compiled during the step (canvas/mesh/surface/draw/specialization): %s -> %s" % [pso0, pso1])
		var draws := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		var prims := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		if s.has("foveation"):
			foveation_level = foveation_was
			apply_foveation()
			await get_tree().create_timer(2.0).timeout
		for node in kept:
			if is_instance_valid(node):
				node.call("use_kept_bake", true)
		if remade:
			await _probe_subsampled(xr, _wants_subsampled())
		if s.has("sharpen"):
			_probe_sharpen(int(ProjectSettings.get_setting(PROBE_SHARPENING_SETTING, 0)))
		for n in hidden:
			if is_instance_valid(n):
				n.visible = true
		for node in exteriors:
			if is_instance_valid(node):
				node.call("use_combined_glass", true)
		for node in volume_shells:
			if is_instance_valid(node):
				node.call("use_bedroom_maps", true)
		for node: Node in lighting_steps:
			if is_instance_valid(node):
				node.call(lighting_steps[node], false)
		for node in tangent_props:
			if is_instance_valid(node):
				node.call("use_tangent_variant", true)
		for env: Environment in tonemaps:
			env.tonemap_mode = tonemaps[env]
		root.msaa_3d = msaa_was
		root.debug_draw = draw_was
		root.mesh_lod_threshold = lod_was
		if s.has("detail_cull_k"):
			for gi in root.find_children("*", "GeometryInstance3D", true, false):
				if gi.has_meta(&"_detail_cull"):
					_detail_cull(gi as GeometryInstance3D, detail_cull_k)
		if s.has("eye_buffer"):
			eye_buffer_scale = scale_was
			apply_eye_buffer_scale()
		print("[VRSProbe] sweep %-28s gpu %6.2f ms (baseline %6.2f, saves %6.2f)  hid %d  lights %d  draws %d  prims %d" % [
			str(s.get("label", "?")), measured, baseline, baseline - measured, hidden.size(), lights.size(), draws, prims])


const PROBE_SHARPENING_SETTING := "xr/openxr/extensions/meta/composition_layer_settings/main_projection_layer/filtering/sharpening_mode"


## The engine remakes the eye images on the next frame; give that time to finish before timing it.
func _probe_subsampled(xr: XRInterface, on: bool) -> void:
	xr.set("foveation_with_subsampled_images", on)
	await get_tree().create_timer(2.0).timeout
	print("[VRSProbe] subsampled asked %s, interface says %s, glow %s, foveation %d" % [
		on, xr.get("foveation_with_subsampled_images"), glow_enabled, int(foveation_level)])


func _probe_sharpen(mode: int) -> void:
	var ext: Object = Engine.get_singleton("OpenXRFbCompositionLayerSettingsExtension") \
		if Engine.has_singleton("OpenXRFbCompositionLayerSettingsExtension") else null
	if ext == null:
		print("[VRSProbe] sharpen %d refused: no composition layer settings extension" % mode)
		return
	ext.call("set_projection_layer_sharpening_mode", mode)
	print("[VRSProbe] sharpen -> %d" % mode)


## Whether `g` draws any surface with one of `names` (the sweep's "hide_shader").
func _probe_draws_with(g: GeometryInstance3D, names: Array) -> bool:
	var mats: Array[Material] = [g.material_override]
	if g is MeshInstance3D and (g as MeshInstance3D).mesh != null:
		var mi := g as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			mats.append(mi.get_active_material(i))
	elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh != null:
		var mesh := (g as MultiMeshInstance3D).multimesh.mesh
		if mesh != null:
			for i in mesh.get_surface_count():
				mats.append(mesh.surface_get_material(i))
	for m in mats:
		var key := ""
		if PropLighting.is_live(m):
			key = "runtime"
		elif m is BaseMaterial3D:
			key = "StandardMaterial3D:%d" % int((m as BaseMaterial3D).shading_mode)
		elif m is ShaderMaterial and (m as ShaderMaterial).shader != null:
			var path := (m as ShaderMaterial).shader.resource_path
			key = "runtime" if path.is_empty() else path.get_file()
		if not key.is_empty() and names.has(key):
			return true
	return false


## What the visible geometry is actually drawn with: material class and shading mode, by count.
func _probe_shading_census() -> void:
	var counts: Dictionary = {}
	var lit_entries := 0
	var lit_nodes := {}
	for gi: Node in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var g := gi as GeometryInstance3D
		if not g.is_visible_in_tree():
			continue
		var mats: Array[Material] = [g.material_override]
		if g is MeshInstance3D and (g as MeshInstance3D).mesh != null:
			var mi := g as MeshInstance3D
			for i in mi.mesh.get_surface_count():
				mats.append(mi.get_active_material(i))
		for m in mats:
			if m == null:
				continue
			var key := m.get_class()
			if PropLighting.is_live(m):
				key += " on the bake"
			elif m is BaseMaterial3D:
				key += " shading %d" % int((m as BaseMaterial3D).shading_mode)
				if m.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED:
					lit_entries += 1
					lit_nodes[g] = true
			elif m is ShaderMaterial and (m as ShaderMaterial).shader != null:
				key += " " + (m as ShaderMaterial).shader.resource_path.get_file()
			counts[key] = int(counts.get(key, 0)) + 1
	print("[VRSProbe] native lit entries %d on %d nodes" % [lit_entries, lit_nodes.size()])
	for g: GeometryInstance3D in lit_nodes:
		print("[VRSProbe] native lit node %s" % g.get_path())
	var keys := counts.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return counts[a] > counts[b])
	for k: String in keys.slice(0, 16):
		print("[VRSProbe] census %5d  %s" % [counts[k], k])
	# Why the lit StandardMaterial3Ds were not put on the prop shader: each of PropLighting._supported's rules.
	var why: Dictionary = {}
	var seen: Dictionary = {}
	for gi: Node in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		var mi := gi as MeshInstance3D
		if not mi.is_visible_in_tree() or mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i) as BaseMaterial3D
			if m == null or m.shading_mode != BaseMaterial3D.SHADING_MODE_PER_PIXEL or PropLighting.is_live(m) \
					or seen.has(m.get_instance_id()):
				continue
			seen[m.get_instance_id()] = true
			var r: Array[String] = []
			if mi.material_override != null: r.append("material_override")
			if not (mi.layers & 1): r.append("layer")
			if m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: r.append("transparency")
			if m.cull_mode != BaseMaterial3D.CULL_BACK: r.append("cull")
			if m.no_depth_test: r.append("no_depth_test")
			if m.depth_draw_mode != BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY: r.append("depth_draw")
			if m.texture_filter != BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS: r.append("filter")
			if not m.texture_repeat: r.append("repeat")
			if m.uv1_triplanar or m.uv2_triplanar: r.append("triplanar")
			if m.vertex_color_use_as_albedo: r.append("vertex_color")
			if m.emission_enabled: r.append("emission")
			if m.grow: r.append("grow")
			if m.proximity_fade_enabled or m.distance_fade_mode != BaseMaterial3D.DISTANCE_FADE_DISABLED: r.append("fade")
			if m.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED: r.append("billboard")
			if m.next_pass != null: r.append("next_pass")
			if mi.get_surface_override_material(i) != null: r.append("surface_override")
			var key := "+".join(r) if not r.is_empty() else "(none: should have converted)"
			why[key] = int(why.get(key, 0)) + 1
	var wk := why.keys()
	wk.sort_custom(func(a: String, b: String) -> bool: return why[a] > why[b])
	for k: String in wk.slice(0, 14):
		print("[VRSProbe] unconverted %5d distinct material(s): %s" % [why[k], k])


func _probe_pso_counts() -> Array[int]:
	return [int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS)),
		int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH)),
		int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE)),
		int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW)),
		int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION))]


## The sweep's GPU reads, summed on the render thread (`_probe_read_gpu`).
var _probe_gpu_sum := 0.0
var _probe_gpu_n := 0


func _probe_average_gpu(rid: RID, frames: int) -> float:
	# The first frames after a visibility change still carry the old picture.
	for i in 10:
		await get_tree().process_frame
	# Read on the render thread, as QualityGovernor does: from here the call waits for it every frame
	# ("causing RenderingServer synchronizations on every frame"), thousands of warnings a sweep on a Quest and
	# a stall in the very frames being measured.
	_probe_gpu_sum = 0.0
	_probe_gpu_n = 0
	for i in frames:
		await get_tree().process_frame
		RenderingServer.call_on_render_thread(_probe_read_gpu.bind(rid))
	# The last reads queued run within a frame or two.
	for i in 3:
		await get_tree().process_frame
	return _probe_gpu_sum / float(maxi(_probe_gpu_n, 1))


func _probe_read_gpu(rid: RID) -> void:
	_probe_gpu_sum += RenderingServer.viewport_get_measured_render_time_gpu(rid)
	_probe_gpu_n += 1


## Where the process step goes, by script. The engine's own script profiler
## needs the editor's debugger on the other end of a socket, which a headset on
## a desk does not have, so this times an EXTRA call of every processing node's
## `_process` / `_physics_process` and adds it up per script — the callbacks run
## twice for the sampled frames, which is fine for a measurement and wrong for
## anything else. Reads as a table of total ms over `frames` frames, worst first.
func _probe_profile_scripts(frames: int) -> void:
	var totals: Dictionary = {}
	var counts: Dictionary = {}
	for f in frames:
		await get_tree().process_frame
		var delta := get_process_delta_time()    # a longer one makes all that keeps time look dear
		for node: Node in get_tree().root.find_children("*", "", true, false):
			var script: Script = node.get_script()
			if script == null:
				continue
			var key := script.resource_path
			for method: StringName in [&"_process", &"_physics_process"]:
				var wants: bool = node.is_processing() if method == &"_process" \
					else node.is_physics_processing()
				if not wants or not node.has_method(method):
					continue
				var t0 := Time.get_ticks_usec()
				node.call(method, delta)
				var dt := Time.get_ticks_usec() - t0
				var k := "%s %s" % [key, method]
				totals[k] = int(totals.get(k, 0)) + dt
				if f == 0:
					counts[k] = int(counts.get(k, 0)) + 1
	var rows: Array = totals.keys()
	rows.sort_custom(func(a: String, b: String) -> bool: return totals[a] > totals[b])
	var total := 0
	var nodes := 0
	for k: String in rows:
		total += int(totals[k])
		nodes += int(counts.get(k, 0))
	print("[VRSProbe] script profile over %d frames: %.2f ms a frame in %d callbacks of %d scripts (ms per frame, nodes):" % [
		frames, float(total) / 1000.0 / float(frames), nodes, rows.size()])
	for i in mini(rows.size(), 45):
		var k: String = rows[i]
		print("[VRSProbe]   %6.2f ms  x%-3d  %s" % [
			float(totals[k]) / 1000.0 / float(frames), int(counts.get(k, 0)), k])


var _probe_profile_transfers := false
var _probe_transfer_previous: Dictionary = {}


## Sample native counters without invoking frame callbacks a second time.
## Totals are CPU wall times; readback wait/copy are subsets of total.
func _probe_report_transfers() -> void:
	var live: Dictionary = {}
	for lib: Node in get_tree().root.find_children("*", "Libretro", true, false):
		if not lib.has_method("SetVideoTransferProfiling"):
			continue
		live[lib.get_instance_id()] = true
		lib.call("SetVideoTransferProfiling", true)
		var stats: Dictionary = lib.call("GetVideoTransferStats")
		if not stats.has("readback_total") or not stats.has("texture_update"):
			continue
		var previous: Dictionary = _probe_transfer_previous.get(lib.get_instance_id(), {})
		_probe_transfer_previous[lib.get_instance_id()] = stats
		if previous.is_empty():
			continue
		var stages: Array[String] = ["readback_total", "readback_wait", "readback_copy", "texture_update"]
		var reads := int(stats["readback_total"]["calls"]) - int(previous["readback_total"]["calls"])
		var uploads := int(stats["texture_update"]["calls"]) - int(previous["texture_update"]["calls"])
		if reads == 0 and uploads == 0:
			continue
		var times: Array[float] = []
		for stage: String in stages:
			var count := uploads if stage == "texture_update" else reads
			times.append((float(stats[stage]["total_ms"]) - float(previous[stage]["total_ms"])) / maxf(float(count), 1.0))
		print("[VRSProbe] transfer %s reads %d uploads %d avg-ms total %.3f wait %.3f copy %.3f update %.3f" % [
			lib.get_path(), reads, uploads, times[0], times[1], times[2], times[3]])
	for id: int in _probe_transfer_previous.keys():
		if not live.has(id):
			_probe_transfer_previous.erase(id)


## Print the frame's cost split every `every` frames, for the rest of the
## session. The perf HUD measures the same things and paints them in the
## headset; over adb, with nobody wearing it, logcat is the only readout. GPU
## and render-CPU are the root viewport's measured times, the counts are the
## whole frame's, so a cost that does not move with the eye buffer can be told
## apart from one that does.
func _probe_report(every: int) -> void:
	var root := get_tree().root
	while is_inside_tree():
		# Every viewport alive right now, the root first. Measurement is off by
		# default and a SubViewport can be born between reports, so re-arm each time.
		var viewports: Array[Viewport] = [root]
		for vp: Node in root.find_children("*", "SubViewport", true, false):
			viewports.append(vp as Viewport)
		for vp in viewports:
			RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
		for i in every:
			await get_tree().process_frame
		if _probe_profile_transfers:
			_probe_report_transfers()
		var rid := root.get_viewport_rid()
		# The LIVE eye size, not the one XRInit logged at boot: with the runtime's
		# dynamic resolution on, this is what shrinks under load.
		var xr := XRServer.find_interface("OpenXR")
		var eye: Vector2 = xr.get_render_target_size() if xr != null else Vector2.ZERO
		print("[VRSProbe] eye %dx%d" % [int(eye.x), int(eye.y)])
		print("[VRSProbe] gpu %.2f ms  render-cpu %.2f ms  process %.2f ms  physics %.2f ms  draws %d  prims %d  objects %d  subviewports %d" % [
			RenderingServer.viewport_get_measured_render_time_gpu(rid),
			RenderingServer.viewport_get_measured_render_time_cpu(rid),
			float(Performance.get_monitor(Performance.TIME_PROCESS)) * 1000.0,
			float(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0,
			int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
			viewports.size() - 1])
		var rows: Array = []
		for vp in viewports.slice(1):
			if not is_instance_valid(vp):
				continue
			var sv := vp as SubViewport
			rows.append([RenderingServer.viewport_get_measured_render_time_gpu(sv.get_viewport_rid()),
				RenderingServer.viewport_get_measured_render_time_cpu(sv.get_viewport_rid()), sv])
		rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		for i in mini(rows.size(), 12):
			var sv: SubViewport = rows[i][2]
			print("[VRSProbe]   sub gpu %5.2f ms  cpu %5.2f ms  %4dx%-4d  mode %d  %s" % [
				rows[i][0], rows[i][1], sv.size.x, sv.size.y,
				int(sv.render_target_update_mode), sv.get_path()])


## Hide all but the `keep` strongest Light3Ds in the tree. A probe knob only:
## the shell is lit by a baked volume now, so the room's real lights exist for
## the PROPS, and how much those lights cost is worth measuring before any of
## them is authored away.
func _probe_cap_lights(keep: int) -> void:
	var lights: Array[Light3D] = []
	for node in get_tree().root.find_children("*", "Light3D", true, false):
		var l := node as Light3D
		if l.is_visible_in_tree() and l.light_energy > 0.0:
			lights.append(l)
	lights.sort_custom(func(a: Light3D, b: Light3D) -> bool:
		return a.light_energy > b.light_energy)
	var hidden := 0
	for i in range(keep, lights.size()):
		lights[i].visible = false
		hidden += 1
	print("[VRSProbe] max_lights %d - kept %d, hid %d" % [keep, mini(keep, lights.size()), hidden])


## Report what the settings actually resolved to, so a wrong renderer string or a
## stale pref is visible in logcat instead of only in the headset — the same
## reason xr_init logs its eye buffer.
func _log_state() -> void:
	var root := get_tree().root
	print(("QualityManager: renderer '%s', scale %.2f (mode %d), msaa %d, post_aa %d, "
		+ "shadows %d, ao %d, atlas %d") % [
		RenderingServer.get_current_rendering_method(), root.scaling_3d_scale,
		root.scaling_3d_mode, root.msaa_3d, root.screen_space_aa,
		effective_shadow_quality(), ao_quality, root.positional_shadow_atlas_size])
	# Which thread draws: project.godot sets Godot's experimental SEPARATE render
	# thread on Windows (thread_model.windows=2; 2026-11-07, 8.5-9.6 -> 5.1 ms a
	# frame in the Starlight Arcade). A crash report needs to say which one ran.
	print("QualityManager: rendering on %s" % (
		"the main thread" if RenderingServer.is_on_render_thread() else "a separate render thread"))
	_log_rtx("boot")


## Screen-space effects (SSAO here, plus SSIL/SSR/volumetric fog if they are
## ever added) are Forward+ only. Android renders with the mobile backend, where
## setting them is silently a no-op — measured, not assumed.
func supports_post_effects() -> bool:
	return _is_forward_plus()


## SMAA's pass is not multiview-aware. On a stereo viewport it asks for a
## single-layer framebuffer against the two-layer eye buffer, `framebuffer_create`
## returns null, and every bind and draw on that list is dropped — the headset
## renders black at ~20 errors a frame ("Layers of our texture doesn't match view
## count for this framebuffer"). Measured over Link (Oculus runtime 1.206.0,
## Forward+): SMAA floods, FXAA and OFF are clean, and SMAA in the same build
## under `--xr-mode off` is clean too, so the trigger is the view count and not
## the runtime. Quest never showed it because the mobile backend ignores SMAA
## and a headset starts with edge smoothing off.
##
## Asked of the interface rather than `get_viewport().use_xr`: this is an autoload,
## so it runs before xr_init.gd sets that flag, while OpenXR is already initialised
## by then (the engine brings it up during startup).
func supports_smaa() -> bool:
	var xr := XRServer.find_interface("OpenXR")
	return xr == null or not xr.is_initialized()


## Not on a headset of its own (a Quest). SMAA cannot run there, and FXAA tears the picture: 3 tears a second over three
## minutes in the runtime's own count and up to 28, against next to none without it, with the GPU only 79% busy. The
## panels seem to stand at a slant, so a tear reads as a diagonal seam with the last picture behind it as the head moves
## (Quest 3, 2026-12-25; performance.md, "FXAA tears"). MSAA stays.
func supports_post_aa() -> bool:
	return _desktop


func _is_forward_plus() -> bool:
	return RenderingServer.get_current_rendering_method() == "forward_plus"


func is_desktop() -> bool:
	return _desktop


## Public, and platform-explicit, because this autoload is ready BEFORE any room
## scene exists — the boot call below reaches no light in the room a player
## actually walks into, only whatever is in the boot scene. `bake_shell_gi.gd`
## calls it against the room it has just instantiated, and passes `false`: a bake
## runs on a desktop but is FOR a headset, and one that skipped this would encode
## the energies the scene authors (0.8 / 1.5) rather than the ones a Quest
## applies (0.6 / 0.5), then ship them in a .res nothing reads back.
func adjust_lights(desktop: bool = _desktop) -> void:
	# Ceiling lights — dimmer for arcade feel, extra dim on Quest
	var ceil_energy := 0.8 if desktop else 0.6
	for light in get_tree().get_nodes_in_group("ceiling_light"):
		if light is Light3D:
			light.light_energy = ceil_energy

	# Neon sign lights — reduced on Quest
	var neon_energy := 1.5 if desktop else 0.5
	for light in get_tree().get_nodes_in_group("neon_light"):
		if light is Light3D:
			light.light_energy = neon_energy


# ── Graphics settings ─────────────────────────────────────────────────────────

## Scaling the 3D pass at all breaks the mobile backend's XR viewport, in both
## directions and for both upscalers. Measured on a Quest 3: 0.5x logs
## `!draw_list.active` ~177 times a frame (510,724 in 40 s, against 0 at 1.0x),
## and 1.5x renders the scene into a corner of the eye buffer with stale frame
## data filling the rest. Neither shows up on a desktop SubViewport under the
## same backend, so only the headset catches it. The knob is therefore not
## offered there — 1.0 is the only safe value, and the way to spend resolution
## on that headset is the eye-buffer multiplier in xr_init.gd instead.
##
## Forward+ breaks the same way on a stereo viewport, and it is the defect
## supports_smaa() describes reached by another row. Any scaling pass — FSR below
## 1.0, or bilinear with FXAA/SMAA above it — sends the tonemapper to an
## intermediate texture wrapped by FramebufferCacheRD::get_cache(), which asks for
## a single-view framebuffer against the two-layer eye buffer
## (renderer_scene_render_rd.cpp, 4.7.2). The tonemap and the final copy both fail
## every frame with "Layers of our texture doesn't match view count for this
## framebuffer", so nothing reaches the swapchain: chosen mid-session the headset
## holds its last frame while the audio plays on, and the next launch is black.
## Measured 2026-09-18 over SteamVR 2.17.10 at 1.5x with FXAA, 2520 failures in
## the session. Asked of the interface for supports_smaa()'s reason.
func supports_render_scale() -> bool:
	if not _is_forward_plus():
		return false
	var xr := XRServer.find_interface("OpenXR")
	return xr == null or not xr.is_initialized()


func set_render_scale(scale: float) -> void:
	if not supports_render_scale():
		return
	render_scale = clampf(scale, RENDER_SCALE_MIN, RENDER_SCALE_MAX)
	apply_render_scale()
	save_prefs()


## What `render_scale` resolves to in this session. The stored preference is left
## alone for effective_post_aa()'s reason: flat and PCVR play share one prefs
## file, and a headset session must not strip the flat one's setting out of it.
func effective_render_scale() -> float:
	if not supports_render_scale():
		return 1.0
	# No upscaler: never below the display's own resolution.
	return maxf(render_scale, 1.0) if upscaler == Upscaler.OFF else render_scale


func apply_render_scale() -> void:
	var root := get_tree().root
	var scale := effective_render_scale()
	_sync_outline_view()
	if effective_dlss():
		# DLSS has no supersampling: above 1.0 the engine falls back to a bilinear
		# downsample, so 1.0 (DLAA, anti-aliasing at native) is as high as it goes.
		root.scaling_3d_mode = ClassDB.class_get_integer_constant(&"Viewport",
			&"SCALING_3D_MODE_DLSS") as Viewport.Scaling3DMode
		root.scaling_3d_scale = minf(scale, 1.0)
		return
	root.scaling_3d_scale = scale
	if upscaler == Upscaler.OFF:
		root.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		return
	# FSR1 is a spatial upscaler, so it has none of the temporal ghosting that
	# rules FSR2 out for a head-tracked view. At 1.0 and above it would only cost
	# a pass for nothing, so bilinear takes over there.
	root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if scale < 1.0 \
		else Viewport.SCALING_3D_MODE_BILINEAR


# ── NVIDIA path tracing and DLSS (desktop, NVIDIA's engine only) ─────────────

func _engine_has_path_tracer() -> bool:
	return ClassDB.class_has_method(&"Environment", &"set_pathtracing_enabled")


func _engine_has_dlss() -> bool:
	return ClassDB.class_has_integer_constant(&"Viewport", &"SCALING_3D_MODE_DLSS")


## Whether Streamline found a card and driver that run DLSS. Its DLLs sit beside
## the executable; without them the engine still builds the mode, and draws a
## frame nothing upscales.
func _streamline_has_dlss() -> bool:
	return _streamline_can(_STREAMLINE_CAPABILITY_DLSS)


func _streamline_can(capability: int) -> bool:
	if not Engine.has_singleton(&"Streamline"):
		return false
	return bool(Engine.get_singleton(&"Streamline").call(&"get_capability", capability))


func supports_dlss() -> bool:
	return supports_render_scale() and _engine_has_dlss() and _streamline_has_dlss()


## Hardware ray tracing alone is not enough: the tracer's denoiser is DLSS Ray Reconstruction, NVIDIA's
## alone, and without it every frame is raw one-sample noise. An AMD or Intel card traces rays but would
## only ever show that, so the switch is offered where Streamline reports Ray Reconstruction too.
func supports_path_tracing() -> bool:
	if not supports_render_scale() or not _engine_has_path_tracer():
		return false
	var rd := RenderingServer.get_rendering_device()
	return rd != null and rd.has_feature(ClassDB.class_get_integer_constant(
		&"RenderingDevice", &"SUPPORTS_RAYTRACING_PIPELINE") as RenderingDevice.Features) \
		and supports_dlss() and _streamline_can(_STREAMLINE_CAPABILITY_DLSS_RR)


func effective_path_tracing() -> bool:
	return path_tracing and supports_path_tracing()


## DLSS when asked for, and ALWAYS under the path tracer: its denoiser is DLSS Ray Reconstruction, which
## runs only inside the DLSS pass. Path traced without it, every frame is the raw one-sample-a-pixel grain, in
## a dim room black noise everywhere (measured; a player hit it with Upscaler Off, 2026-11-12). So OFF under
## the tracer means "no upscaling", not "no denoiser": DLSS at 100% (DLAA), effective_render_scale()'s hold.
func effective_dlss() -> bool:
	if not supports_dlss():
		return false
	return upscaler == Upscaler.DLSS or effective_path_tracing()


## The Render Scale row's choices now: DLSS's own modes while DLSS scales the view on the player's say
## (upscaler DLSS, or FSR under the tracer, which brings DLSS), the plain steps otherwise. OFF keeps the
## plain steps: nothing below 100% applies to it.
func render_scale_options() -> Array:
	if effective_dlss() and upscaler != Upscaler.OFF:
		return DLSS_MODES
	return SCALE_STEPS


## The option of `options` nearest the saved scale, so the row always shows one of its own values.
static func nearest_scale_option(options: Array, scale: float) -> float:
	var best: float = options[0][1]
	for o: Array in options:
		if absf(float(o[1]) - scale) < absf(best - scale):
			best = float(o[1])
	return best


## What is scaling the picture now: DLSS where it is in effect (the path tracer brings it, at 100% under
## OFF), else the choice, with DLSS standing down to FSR where it cannot run. For the HUD; the Upscaler
## row shows the CHOICE (chosen_upscaler()).
func effective_upscaler() -> Upscaler:
	if effective_dlss():
		return Upscaler.DLSS
	return Upscaler.FSR if upscaler == Upscaler.DLSS else upscaler


## The player's choice as the row can show it: DLSS stands down to FSR where it cannot run.
func chosen_upscaler() -> Upscaler:
	return Upscaler.FSR if upscaler == Upscaler.DLSS and not supports_dlss() else upscaler


func set_upscaler(choice: int) -> void:
	upscaler = clampi(choice, Upscaler.OFF, Upscaler.DLSS) as Upscaler
	apply_render_scale()
	_log_rtx("upscaler %s" % Upscaler.keys()[upscaler])
	save_prefs()


func set_path_tracing(on: bool) -> void:
	var was := effective_path_tracing()
	path_tracing = on
	apply_path_tracing()
	_log_rtx("path tracing %s" % ("on" if on else "off"))
	save_prefs()
	_tell_baked_walls()
	if effective_path_tracing() != was:
		path_tracing_changed.emit(effective_path_tracing())
		_sync_pt_hold()
		if _pt_hold != null and effective_path_tracing():
			_pt_hold.hold()


func set_pt_bounces(count: int) -> void:
	pt_bounces = clampi(count, 0, PT_BOUNCES_MAX)
	apply_path_tracing()
	save_prefs()


func set_pt_samples(count: int) -> void:
	pt_samples = clampi(count, 1, PT_SAMPLES_MAX)
	apply_path_tracing()
	save_prefs()


## The room's Environment carries the switch, and the root viewport the DLSS
## pass that denoises it, so both move together.
func apply_path_tracing() -> void:
	# For shaders whose vertex() does what the tracer's capture cannot keep (paper.gdshader's UV).
	RenderingServer.global_shader_parameter_set(&"path_traced", effective_path_tracing())
	for node in get_tree().root.find_children("*", "WorldEnvironment", true, false):
		configure_environment(node as WorldEnvironment)
	_sync_pt_decals()
	for node in get_tree().get_nodes_in_group(ShellLighting.SHELL_ONLY_GROUP):
		if node is Light3D:
			_sync_fake_bounce_light(node as Light3D)
	for node in get_tree().root.find_children("*", "Light3D", true, false):
		configure_light(node as Light3D)
	apply_screen_lights()
	apply_render_scale()
	apply_msaa()


## Lights that only fake the bounce a rasteriser cannot do (ShellLighting.SHELL_ONLY_GROUP: the bedroom's Dusk fill and
## the globe's FloorBounce). They cast nothing, so under the path tracer, which bounces for real, they shone through the
## walls on top of it; off while it runs, as the headset's bake retires them. `visible` and not energy (TimeOfDay owns
## Dusk's energy), and only a light this hid is shown again, so ShellLighting's retirement is never undone. True when
## it changed the light.
func _sync_fake_bounce_light(light: Light3D) -> bool:
	if not light.is_in_group(ShellLighting.SHELL_ONLY_GROUP):
		return false
	if effective_path_tracing():
		if light.visible:
			light.visible = false
			light.set_meta(&"pt_hidden", true)
			print("[Quality] fake bounce light %s off: the path tracer bounces for real" % light.name)
			return true
	elif light.has_meta(&"pt_hidden"):
		light.remove_meta(&"pt_hidden")
		light.visible = true
		print("[Quality] fake bounce light %s back on" % light.name)
		return true
	return false


## Printed decals drawn as alpha scissor while the tracer runs, or RR smears their text (PathTracedDecals).
var _pt_decals: PathTracedDecals = null

func _sync_pt_decals() -> void:
	if _pt_decals == null:
		if not effective_path_tracing():
			return
		_pt_decals = PathTracedDecals.new()
		_pt_decals.name = "PathTracedDecals"
		add_child(_pt_decals)
	_pt_decals.set_active(effective_path_tracing())


## The loading card stays up while the tracer leaves surfaces out (PathTracerHold): made when the tracer first runs,
## gone when it is switched off.
var _pt_hold: PathTracerHold = null

func _sync_pt_hold() -> void:
	if not effective_path_tracing():
		if _pt_hold != null:
			_pt_hold.queue_free()
			_pt_hold = null
		return
	if _pt_hold != null:
		return
	var overlay := get_node_or_null(^"/root/LoadingOverlay")
	if overlay == null or not PathTracerHold.engine_can_say():
		push_warning("[PathTracer] the loading card cannot wait for the traced surfaces (overlay %s, engine reports %s)"
			% [overlay != null, PathTracerHold.engine_can_say()])
		return
	_pt_hold = PathTracerHold.new()
	_pt_hold.name = "PathTracerHold"
	_pt_hold.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_pt_hold)
	_pt_hold.watch(overlay)


func _configure_path_tracing(env: Environment) -> void:
	if not _engine_has_path_tracer():
		return
	var on := effective_path_tracing()
	env.set(&"pathtracing_enabled", on)
	if on:
		env.set(&"pathtracing_max_bounces", pt_bounces)
		env.set(&"pathtracing_samples_per_pixel", pt_samples)


## A render-to-texture view sharing the room's World3D (the Game Boy Camera's
## lens, a thumbnail) would otherwise run a whole path-traced frame of its own
## for a picture a few hundred pixels across, without the DLSS pass to denoise it.
func _keep_raster(viewport: SubViewport) -> void:
	if &"use_pathtracing" in viewport:
		viewport.set(&"use_pathtracing", false)


## While DLSS (temporal) is on, the outlines are drawn after the 3D view instead of inside it, or they
## trail behind the object as the player moves (OutlineOverlayView has why).
var _outline_view: Node = null

func _sync_outline_view() -> void:
	var want := effective_dlss()
	if want and not is_instance_valid(_outline_view):
		_outline_view = OutlineOverlayView.new()
		get_tree().root.add_child.call_deferred(_outline_view)
	elif not want and is_instance_valid(_outline_view):
		_outline_view.queue_free()
		_outline_view = null


func _log_rtx(what: String) -> void:
	var root := get_tree().root
	print("[Quality] %s: path tracer %s (engine %s, on %s, %d bounces, %d spp), DLSS %s (engine %s, card %s, ray reconstruction %s, on %s), mode %d scale %.2f, msaa %d" % [
		what, "supported" if supports_path_tracing() else "unsupported",
		_engine_has_path_tracer(), effective_path_tracing(), pt_bounces, pt_samples,
		"supported" if supports_dlss() else "unsupported", _engine_has_dlss(),
		_streamline_has_dlss(), _streamline_can(_STREAMLINE_CAPABILITY_DLSS_RR), effective_dlss(), root.scaling_3d_mode,
		root.scaling_3d_scale, root.msaa_3d])


## Whether the eye-buffer knob means anything in this session. PCVR is left out
## on purpose: those runtimes size and supersample their own swapchains (SteamVR's
## per-application resolution slider, Link's render resolution), which is where a
## PCVR player raises it — the render-scale row cannot do that job on a stereo
## viewport, see supports_render_scale().
##
## Asked of the interface rather than get_viewport().use_xr for the same reason
## supports_smaa() is — this autoload runs before xr_init.gd sets that flag,
## while OpenXR is already initialised by then.
func supports_eye_buffer_scale() -> bool:
	if _desktop:
		return false
	var xr := XRServer.find_interface("OpenXR")
	return xr != null and xr.is_initialized()


func set_eye_buffer_scale(scale: float) -> void:
	eye_buffer_scale = clampf(scale, EYE_BUFFER_SCALE_MIN, EYE_BUFFER_SCALE_MAX)
	apply_eye_buffer_scale()
	save_prefs()


## ScreenLayer reads it each frame and makes its layers again at the new size.
func set_screen_buffer_scale(scale: float) -> void:
	screen_buffer_scale = screen_buffer_in_range(scale)
	print("[QualityManager] screen eye buffer %s" % ("off: screens are drawn in the room"
		if screen_buffer_scale == 0.0 else "x%.2f" % screen_buffer_scale))
	save_prefs()


static func screen_buffer_in_range(scale: float) -> float:
	return 0.0 if scale <= 0.0 else clampf(scale, SCREEN_BUFFER_SCALE_MIN, SCREEN_BUFFER_SCALE_MAX)


## Resolve which headset this is, once, and cache it in `device`.
##
## Called from xr_init.gd rather than _ready(): XR_META_headset_id is an OpenXR
## extension, so it only answers after the instance exists, and this autoload is
## built before the XR rig. Safe to call more than once — later calls re-resolve.
##
## Three sources, tried until one MAPS to a device — not until one merely answers.
## That distinction is load-bearing and was measured, not assumed: on a Quest 2
## the headset-id extension returns a per-device UUID, a perfectly non-empty
## string naming no model. Stopping at the first non-empty answer therefore left
## every headset UNKNOWN, which looks correct on a Quest 2 (the same eye buffer)
## and silently demotes a Quest 3 to the conservative eye buffer.
##
## OS.get_model_name() reports "Quest 2" here and is what actually resolves it;
## the adapter name is last because Adreno 650 vs 740 still separates the two
## where neither of the others answers, e.g. a non-Meta runtime.
func detect_device() -> Device:
	if _desktop:
		device = Device.DESKTOP
		return device
	device = Device.UNKNOWN
	for id: String in [_headset_id_ext(), OS.get_model_name(),
			RenderingServer.get_video_adapter_name()]:
		var mapped := device_from_id(id)
		print("[QualityManager] headset source '%s' -> device %d" % [id, mapped])
		if mapped != Device.UNKNOWN:
			device = mapped
			break
	return device


## The XR_META_headset_id string, or "" when the extension is off or absent.
## Measured on a Quest 2 (Horizon OS build 52242990024200150) this returns a
## per-device UUID rather than a model name, so it is a source like any other and
## the caller must not stop merely because it answered.
func _headset_id_ext() -> String:
	if not Engine.has_singleton("OpenXRMetaHeadsetIDExtension"):
		return ""
	var ext: Object = Engine.get_singleton("OpenXRMetaHeadsetIDExtension")
	if ext == null or not ext.has_method("get_headset_id"):
		return ""
	return str(ext.get_headset_id())


## Map one identifying string to a device, or UNKNOWN when it names none.
## 3S is tested before 3 because "quest 3s" contains "quest 3".
func device_from_id(raw: String) -> Device:
	var id := raw.to_lower()
	if id.is_empty() or id == "genericdevice":
		return Device.UNKNOWN
	if id.contains("quest 3s") or id.contains("quest3s"):
		return Device.QUEST_3S
	if id.contains("quest 3") or id.contains("quest3") or id.contains("adreno (tm) 740"):
		return Device.QUEST_3
	if id.contains("quest 2") or id.contains("quest2") or id.contains("adreno (tm) 650"):
		return Device.QUEST_2
	return Device.UNKNOWN


## Write down the headset's heat warnings (HeatLog). Called once OpenXR is up.
func listen_for_heat(xr: Object) -> void:
	var heat := HeatLog.new()
	heat.name = "HeatLog"
	heat.qm = self
	if heat.listen(xr):
		add_child(heat)
	else:
		heat.free()


## Apply this device's own starting points, over the headset's or the desktop's.
##
## Does nothing once a prefs file exists: a device default decides where a player
## STARTS, and the row they later chose in the GRAPHICS tab outranks it for ever.
## Call after detect_device() and before apply_eye_buffer_scale(), so the launch
## allocates its swapchain once at the right size.
func apply_device_defaults() -> void:
	if _had_prefs_file:
		return
	if not DEVICE_DEFAULTS.has(device):
		return
	var row: Dictionary = DEVICE_DEFAULTS[device]
	eye_buffer_scale = clampf(float(row["eye_buffer_scale"]),
		EYE_BUFFER_SCALE_MIN, EYE_BUFFER_SCALE_MAX)
	print("[QualityManager] device default eye buffer x%.3f" % eye_buffer_scale)
	if row.has("msaa"):
		msaa_3d = clampi(int(row["msaa"]), Viewport.MSAA_DISABLED, Viewport.MSAA_8X)
		if is_inside_tree():
			apply_msaa()
		print("[QualityManager] device default MSAA %d" % msaa_3d)
	if row.has("glow"):
		glow_enabled = bool(row["glow"])
		if is_inside_tree():
			apply_ao_quality()
		print("[QualityManager] device default glow %s" % ("on" if glow_enabled else "off"))


## Resize the eye buffer, at startup or mid-session.
##
## Mid-session is supported by the engine: the property setter hands the value to
## the rendering thread, and OpenXRAPI::pre_render compares the recommended size
## against the live swapchain every frame, freeing and rebuilding both swapchains
## when they differ (openxr_api.cpp, Godot 4.7). That reallocation is why the menu
## offers steps rather than a dragged slider — one hitch per selection instead of
## one per frame of the drag.
##
## xr_init.gd calls this before `use_xr = true`, so a launch allocates once at the
## saved size rather than building the recommended swapchain and rebuilding it on
## the first frame.
func apply_eye_buffer_scale() -> void:
	if not supports_eye_buffer_scale():
		return
	_resize_eye_buffer(eye_buffer_scale)


## The rates this runtime will accept, straight from xrEnumerateDisplayRefreshRatesFB.
## Never a fixed list: a Quest enumerates 120 Hz only once it has been enabled in
## the headset's own display settings, and a runtime without the extension returns
## nothing at all — asking for a rate outside the list is refused.
func available_display_rates() -> Array:
	var xr := XRServer.find_interface("OpenXR")
	if xr == null or not xr.is_initialized():
		return []
	var rates: Array = xr.call("get_available_display_refresh_rates")
	return rates


func supports_display_rate() -> bool:
	return available_display_rates().size() > 1


## The rate that will actually be asked for: the saved one, or the platform
## default, snapped to the nearest the runtime offers so the menu row can tick it.
func effective_display_rate() -> float:
	var rates := available_display_rates()
	if rates.is_empty():
		return 0.0
	var target := display_rate
	if target <= 0.0:
		target = DISPLAY_RATE_HEADSET
		if _desktop:
			target = float(rates.max())
	var best: float = rates[0]
	for rate: float in rates:
		if absf(rate - target) < absf(best - target):
			best = rate
	return best


func set_display_rate(rate: float) -> void:
	display_rate = maxf(rate, 0.0)
	apply_display_rate()
	save_prefs()


## Ask the runtime for a refresh rate, at startup or mid-session.
##
## Mid-session is what the extension is for: the call is a bare
## xrRequestDisplayRefreshRateFB on the running session, which is legal at any
## point in it and tears nothing down. A refused rate only logs.
##
## There is no separate frame-rate target to keep in step — xr_init.gd disables
## vsync and the runtime paces frames through xrWaitFrame, so this IS the target.
## On a headset Engine.physics_ticks_per_second follows it (`_match_physics_rate`); on desktop it stays at the
## project's 90 Hz, where the rope oracles are measured.
func apply_display_rate() -> void:
	var best := effective_display_rate()
	if best <= 0.0:
		return
	var xr := XRServer.find_interface("OpenXR")
	xr.call("set_display_refresh_rate", best)
	print("[QualityManager] display refresh rate %s Hz (available: %s)" % [
		best, available_display_rates()])
	_match_physics_rate(best)


## `vrsprobe.cfg` "physics_hz": N ticks physics at N instead (90 is the control arm: the old behaviour).
var physics_hz_override := 0

## A headset ticks physics once per displayed frame. At the project's 90 Hz under a 72 Hz display every fourth
## frame ran TWO physics ticks (Jolt, every cord, every grab driver and physics script twice), a periodic spike
## that held the Starlight Arcade at 68-71 fps with the GPU at 88% (2026-11-13, performance.md). The rope steps
## with the delta it is given (slice = delta / substeps), so a longer tick is a longer step, not a stiffer one.
## Desktop is left at 90: its rates vary and the bit-exact rope oracles are measured there.
func _match_physics_rate(display_hz: float) -> void:
	if _desktop:
		return
	var hz := physics_hz_override if physics_hz_override > 0 else int(round(display_hz))
	if hz <= 0 or Engine.physics_ticks_per_second == hz:
		return
	print("[QualityManager] physics rate %d -> %d Hz (display %s Hz)" % [
		Engine.physics_ticks_per_second, hz, display_hz])
	Engine.physics_ticks_per_second = hz


## Whether this session has a quality governor to switch: a headset on the mobile renderer.
## The governor's live state (quality_governor.gd status()), or {} where there is none.
func governor_status() -> Dictionary:
	return _governor.call("status") if _governor != null else {}


func supports_auto_adjust() -> bool:
	return _governor != null


## Takes effect at once: off gives the room the player's own settings back, on starts again from the step the room
## settled at last time.
func set_auto_adjust(on: bool) -> void:
	auto_adjust = on
	if _governor != null:
		_governor.call("set_on", on)
	save_prefs()


## A headset on Vulkan with a live OpenXR interface. Whether the runtime gave the eye images density maps
## is its own to say (see _apply_meta_foveation).
func supports_foveation() -> bool:
	if _desktop or not ClassDB.class_exists("XRVRS"):
		return false
	var xr := XRServer.find_interface("OpenXR")
	return xr != null and xr.is_initialized() \
		and RenderingServer.get_rendering_device() != null


## Whether a stencil-based material may be drawn this session.
##
## Never on the mobile renderer, and that is a crash guard rather than a taste
## call: with a VRS attachment bound, one draw of the outline_mask/outline stencil
## pair loses the Vulkan device inside a second on a Quest 3 (a fault in the
## opaque pass, five runs out of five in DevTools/perf/vrs_dynres_repro, never once
## with VRS off or with the pair swapped for the hull). Gating on the foveation
## level alone left a hole: a highlight built while foveation was OFF kept its
## stencil pair, and switching foveation on later - the GRAPHICS tab, a probe -
## drew it under VRS on the next hover. So on mobile the answer does not depend
## on when the highlight was built. The highlight overlays ask this and take the
## stencil-free outline_hull instead; see that shader for the trade.
func stencil_safe() -> bool:
	return _is_forward_plus() and foveation_level == Foveation.OFF


## Takes effect on the current root viewport without changing the XR swapchain.
func set_foveation_level(level: int) -> void:
	foveation_level = clampi(level, Foveation.OFF, Foveation.MAX) as Foveation \
		if supports_foveation() else Foveation.OFF
	apply_foveation()
	save_prefs()


func set_foveation_eye_tracked(on: bool) -> void:
	foveation_eye_tracked = on
	if on:
		EyeTrackedFoveation.ask_again()
	apply_foveation()
	save_prefs()


## Foveation is applied while the game starts, too early for a consent dialog
## (EyeTrackedFoveation.room_is_up): apply it again once the player can see the room.
func _ask_for_eyes_in_the_room() -> void:
	if _awaiting_room:
		return
	_awaiting_room = true
	var scenes := get_node_or_null("/root/SceneManager")
	if scenes == null:
		push_warning("[Foveation] no SceneManager: the player is not asked for eye tracking")
		return
	await scenes.scene_content_ready
	var overlay := get_node_or_null("/root/LoadingOverlay")
	if overlay != null and overlay.is_active():
		await overlay.overlay_hidden
	EyeTrackedFoveation.room_is_up = true
	apply_foveation()


## The player answered a consent dialog: eye tracking may be allowed now.
func _on_permission_answered(permission: String, granted: bool) -> void:
	if permission == EyeTrackedFoveation.PERMISSION:
		print("[Foveation] the player %s eye tracking" % ("allowed" if granted else "refused"))
		apply_foveation()


## Whether the headset really gives a gaze: allowed and on, it still has none while the
## player has eye tracking paused in the system.
func _say_gaze_soon(xr: XRInterface) -> void:
	if _gaze_said:
		return
	_gaze_said = true
	await get_tree().create_timer(5.0).timeout
	print("[Foveation] the headset %s a gaze" % ("gives" if xr.call(&"is_foveation_eye_tracked_valid") else "does not give"))


## The headset's own foveation: Meta's level on the interface, VRS_XR on the root viewport.
func apply_foveation() -> void:
	var xr := XRServer.find_interface("OpenXR")
	var root := get_tree().root
	if xr != null and xr.is_initialized():
		xr.set("foveation_dynamic", false)
		# The level never drops to zero, foveation off included (the renderer then just does not read the map):
		# eye images made at zero have no density maps, and a resize remakes them at the level of the moment,
		# which would leave the next "on" with nothing to read.
		xr.set("foveation_level", _meta_level())
		if EyeTrackedFoveation.apply(xr, foveation_eye_tracked, foveation_level != Foveation.OFF):
			_say_gaze_soon(xr)
		elif EyeTrackedFoveation.supported(xr) and not EyeTrackedFoveation.room_is_up:
			_ask_for_eyes_in_the_room()
		# After the level: the interface answers "off" while its level is zero.
		_apply_subsampled(xr)
	if not _foveation_applied:
		_meta_images = true
	_foveation_applied = true
	# MSAA stays on under foveation (see apply_msaa()).
	apply_msaa()
	if foveation_level == Foveation.OFF or not supports_foveation():
		root.vrs_mode = Viewport.VRS_DISABLED
		RenderingServer.viewport_set_vrs_texture(root.get_viewport_rid(), RID())
		_foveation_live = false
		return
	_apply_meta_foveation(xr)


## Subsampled images need foveation and no glow: glow reads the eye image back in a pass of its own, and the engine
## then refuses them with a warning. Asking only when they can be had keeps the switch and what is drawn the same.
func _wants_subsampled() -> bool:
	return _subsampled_allowed and supports_foveation() and subsampled_fits(glow_enabled, foveation_level)


static func subsampled_fits(glow: bool, level: int) -> bool:
	return not glow and level != Foveation.OFF


## The engine remakes the eye images on the next frame when this changes.
func _apply_subsampled(xr: XRInterface) -> void:
	var want := _wants_subsampled()
	if bool(xr.get("foveation_with_subsampled_images")) == want:
		return
	xr.set("foveation_with_subsampled_images", want)
	print("[QualityManager] subsampled eye images %s (glow %s, foveation %d), the headset says %s" % [
		"on" if want else "off", glow_enabled, int(foveation_level), xr.get("foveation_with_subsampled_images")])


## Meta's level for ours: it has three (low, medium, high), so MAX is its high, and OFF its low (apply_foveation).
func _meta_level() -> int:
	return clampi(int(foveation_level), 1, 3)


## Meta's foveation: the renderer reads the headset's density map for the eye image it draws into (VRS_XR).
func _apply_meta_foveation(xr: XRInterface) -> void:
	var root := get_tree().root
	RenderingServer.viewport_set_vrs_texture(root.get_viewport_rid(), RID())
	root.vrs_mode = Viewport.VRS_XR
	_foveation_live = xr != null and xr.is_initialized()
	# Whether the runtime really gave the eye images density maps is the runtime's to say: logcat's
	# SwapChain_Vulkan_Foveated "Imported foveation resources" (yes) or "chain has no foveation images" (no).
	print("[QualityManager] Meta foveation: level %d (Meta %d), eye images %s" % [int(foveation_level),
		_meta_level(), "made at a Meta level above zero" if _meta_images else
		"made at Meta level zero: no density maps until the next eye buffer resize or launch"])


## `vrsprobe.cfg` "fov_pattern": true covers the whole view with one random colour
## a FRAGMENT. Where the density map shades one fragment for a block of pixels the
## block comes out one colour, so a screen capture measures the rate the GPU really
## used in every part of each eye (Tools/perf/fov_pattern_map.py reads it) - the
## level asked for says only what was ASKED for. Probe only, never saved.
##
## "fov_load": N makes every one of those fragments N sines dearer, which turns any
## room into a fragment-bound one: with it, foveation off against MAX says whether
## the density map saves SHADING at all, apart from what this room has to save.
func _probe_foveation_pattern(load: int = 0) -> void:
	var shader := Shader.new()
	shader.code = """shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, skip_vertex_transform, blend_mix;
void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }
uniform int load = 0;
void fragment() {
	float acc = fract(FRAGCOORD.x * 0.37 + FRAGCOORD.y * 0.11);
	for (int i = 0; i < load; i++) { acc = sin(acc * 1.7 + float(i)) * 0.5 + 0.5; }
	uvec2 p = uvec2(FRAGCOORD.xy) + uvec2(uint(acc * 0.001));
	uint n = p.x * 1973u + p.y * 9277u + 26699u;
	n = (n ^ (n >> 13u)) * 1274126177u;
	n = n ^ (n >> 16u);
	ALBEDO = vec3(float(n & 255u), float((n >> 8u) & 255u), float((n >> 16u) & 255u)) / 255.0;
	ALPHA = 1.0;
}"""
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("load", load)
	material.render_priority = RenderingServer.MATERIAL_RENDER_PRIORITY_MAX
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	quad.material = material
	var mesh := MeshInstance3D.new()
	mesh.name = "FoveationPattern"
	mesh.mesh = quad
	mesh.extra_cull_margin = 16384.0
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_tree().root.add_child(mesh)
	print("[VRSProbe] foveation pattern on: one colour a fragment over the whole view, load %d" % load)


## Whether the root viewport reads the headset's density map.
func foveation_live() -> bool:
	return foveation_level != Foveation.OFF and _foveation_live \
		and get_tree().root.vrs_mode == Viewport.VRS_XR


## Window mode and resolution were the only GRAPHICS rows that reset every launch,
## which read as a bug sitting next to rows that do persist. Headsets have no
## desktop window to restore, so this is desktop-only.
func set_window_state(mode: String, res: String) -> void:
	if not mode.is_empty():
		window_mode = mode
	if not res.is_empty():
		resolution = res
	save_prefs()


## Desktop only, and only once the room knows it is not in a headset (xr_init.gd
## calls it): bring back the saved window mode and size, then keep saving whatever
## the player does to the window. Idempotent -- every room load calls it.
func begin_window_tracking() -> void:
	if not _desktop:
		return
	DesktopWindow.restore()
	if DesktopWindow.instance == null:
		var tracker := DesktopWindow.new()
		tracker.name = "DesktopWindow"
		add_child(tracker)


## Remembered, but written once the slider has been still for a moment: dragging it
## is dozens of values a second.
func set_zoom(value: float) -> void:
	zoom = clampf(value, ZOOM_MIN, ZOOM_MAX)
	_zoom_save_token += 1
	var mine := _zoom_save_token
	get_tree().create_timer(0.5).timeout.connect(func() -> void:
		if mine == _zoom_save_token:
			save_prefs())


func set_frame_cap(fps: int) -> void:
	frame_cap = maxi(fps, 0)
	apply_frame_cap()
	save_prefs()


## Engine.max_fps, on the desktop only. Under OpenXR the runtime paces every
## frame and a cap below its rate would drop frames the headset then has to
## reproject, so a headset session always runs uncapped, whatever was saved.
## Applied when the menu restores the desktop window, which is the first moment
## the room knows which of the two it is.
## The OpenXR test is written out rather than asked of MenuStyle: this autoload
## compiles before the UI classes, and naming one here made a dependency cycle
## that left half the project's classes unresolvable at boot.
func apply_frame_cap() -> void:
	var xr := XRServer.find_interface("OpenXR")
	Engine.max_fps = 0 if xr != null and xr.is_initialized() else frame_cap


func set_msaa(mode: int) -> void:
	msaa_3d = clampi(mode, Viewport.MSAA_DISABLED, Viewport.MSAA_8X)
	apply_msaa()
	save_prefs()


## Off while path tracing, whatever is saved. The tracer writes its one-sample
## image straight to the internal texture and the fork skips the colour MSAA
## resolve for it, but its raster overlay (every alpha-pass material: a TV's
## picture, the hover outline) still draws into the MULTISAMPLED buffer, which is
## then never resolved: all of it vanished (measured 2026-11-12, MSAA 4x vs off).
## Nothing is lost: a traced image has no MSAA to give, and DLSS anti-aliases.
func effective_msaa() -> Viewport.MSAA:
	if effective_path_tracing():
		return Viewport.MSAA_DISABLED
	return msaa_3d as Viewport.MSAA


## The patched engine repaints the density map itself after a render-buffer
## rebuild (see docs/dev/engine-patches.md and docs/patches/godot-4.7.2/godot-4.7.2-vrs-update-rearm.patch); the
## stock 4.7.2 left it blank after an MSAA change, 28.1 ms instead of 13.2.
##
## The project setting follows the window, because the ENGINE reads it, not the
## window: a mesh's pipelines are made as it LOADS (on the loading thread, so a
## worker's and not a frame's), for the sample count in
## `rendering/anti_aliasing/quality/msaa_3d`, read every frame
## (RenderForwardClustered / RenderForwardMobile
## `_update_global_pipeline_data_requirements_from_project`). project.godot says
## 2x; a player on 4x had every one of those made for a framebuffer nothing
## draws to, and made AGAIN at the thing's first draw, on the render thread,
## with this thread waiting for it. Eight menu tiles' copies, the same eight
## each way, twice: 54 pipelines made at first draw and a 68-69 ms frame, 16 and
## 18-19 ms with the setting right (DevTools, 2026-12-05; performance.md). Set
## in memory, never saved. The governor's own step down in a room does NOT move
## it (quality_governor.gd): a change re-makes every pipeline of every surface
## in the scene, which is not measured on a headset in the middle of a room.
func apply_msaa() -> void:
	var root := get_tree().root
	root.msaa_3d = effective_msaa()
	var told := int(ProjectSettings.get_setting(MSAA_SETTING, -1))
	if told != int(root.msaa_3d):
		ProjectSettings.set_setting(MSAA_SETTING, int(root.msaa_3d))
		print("[QualityManager] MSAA %d: pipelines made at load are for this level now (the engine was told %d)" % [
			int(root.msaa_3d), told])


const MSAA_SETTING := "rendering/anti_aliasing/quality/msaa_3d"


func set_post_aa(mode: int) -> void:
	post_aa = clampi(mode, PostAA.OFF, PostAA.SMAA) as PostAA
	apply_post_aa()
	save_prefs()


## What `post_aa` resolves to in this session. SMAA stands down to FXAA rather
## than to nothing where it cannot run: the carpet, wood and neon are shader
## aliasing, which MSAA does not touch at all. A Quest has neither (supports_post_aa).
##
## The stored preference is left alone, deliberately. A desktop install runs both
## flat and over PCVR out of the same user:// prefs file, so writing the fallback
## back would let one headset session strip SMAA from flat play as well.
func effective_post_aa() -> PostAA:
	if not supports_post_aa():
		return PostAA.OFF
	if post_aa == PostAA.SMAA and not supports_smaa():
		return PostAA.FXAA
	return post_aa


func apply_post_aa() -> void:
	var root := get_tree().root
	if post_aa != PostAA.OFF and not supports_post_aa():
		print("[QualityManager] edge smoothing %s is saved but stays off: it tears a headset's picture" % PostAA.keys()[post_aa])
	match effective_post_aa():
		PostAA.FXAA:
			root.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
		PostAA.SMAA:
			root.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA
		_:
			root.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED


## Settings with a strictly correct answer, so they are applied rather than asked
## about. Debanding is a dither pass costing almost nothing, and this room is
## mostly the dark gradients that band; anisotropic filtering sharpens floors at
## grazing angles, which is most of what a room-scale scene is looked at through.
func apply_forced_quality() -> void:
	var root := get_tree().root
	root.use_debanding = true
	# 4x, not 8x: anisotropy is texture bandwidth, the one thing an Adreno is
	# always short of, and at 8x the arcade's floor and walls paid for taps that
	# a 1680-wide eye buffer cannot show.
	root.anisotropic_filtering_level = Viewport.ANISOTROPY_4X


## Set the rows a first launch starts at (STARTS_*). It only sets them: _ready applies
## them once the saved file has been read, and nothing is written here.
func set_starting_quality(starts: Dictionary) -> void:
	msaa_3d = starts["msaa"]
	post_aa = starts["post_aa"]
	shadow_quality = starts["shadows"]
	# AO is Forward+ only; never start with what the backend ignores.
	ao_quality = starts["ao"] if supports_post_effects() else AOQuality.OFF


func shadows_enabled() -> bool:
	return effective_shadow_quality() != ShadowQuality.OFF


## Whether the Shadows setting is offered: never on a standalone headset. Its rooms and what stands in them are lit from
## a bake, with every room light out of the renderer (PropLighting._retire_light), so a tier above Off drew no shadow
## there and only held the atlas's memory (up to 4096 square, and twice that for a sun).
func supports_shadows() -> bool:
	return _desktop


## The tier in use. A tier saved on a headset before the setting left it there is kept in the file and not used.
func effective_shadow_quality() -> ShadowQuality:
	return shadow_quality if supports_shadows() else ShadowQuality.OFF


## A desktop with Shadows off draws the rooms' shells as a headset does, from the baked light with no light loop: nothing
## casts, so all the lit shell worked out was that nothing is in shadow. What stands in the room keeps the room's lamps.
## False on a headset, whose rooms decide by platform, and under the path tracer, which wants no bake.
func baked_walls() -> bool:
	return _desktop and not shadows_enabled() and not effective_path_tracing()


func _tell_baked_walls() -> void:
	var on := baked_walls()
	if on == _baked_walls_told:
		return
	_baked_walls_told = on
	print("[Quality] walls %s (shadows %s, path tracing %s)" % ["from their bake alone" if on else "lit",
		ShadowQuality.keys()[effective_shadow_quality()], "on" if effective_path_tracing() else "off"])
	baked_walls_changed.emit(on)


func set_shadow_quality(level: int) -> void:
	shadow_quality = clampi(level, ShadowQuality.OFF, ShadowQuality.HIGH) as ShadowQuality
	apply_shadow_quality()
	save_prefs()


## Push the current tier at the renderer, then at every Light3D already in the
## tree. Lights added later are caught by _on_node_added.
func apply_shadow_quality() -> void:
	var tier: Dictionary = SHADOW_TIERS[effective_shadow_quality()]
	var atlas: int = tier["atlas"]
	var bits16: bool = tier["bits16"]

	var root := get_tree().root
	root.positional_shadow_atlas_size = atlas
	root.positional_shadow_atlas_16_bits = bits16
	# Every quadrant the same: 64 equal slots (atlas/8 a side). Godot 4.7.2's LightStorage::shadow_atlas_update_light
	# has a light whose slot is not the size its coverage wants, and that finds no other, redraw its shadow EVERY frame
	# once anything dirties it (it skips storing its version); with the default 4/4/16/64 quadrants the Starlight
	# Arcade's 18 lights redrew ~3,000 shadow draws a frame with nothing moving. With one size there is no other size to
	# want (performance.md, "What redraws the shadows"). The cost: no light's shadow is bigger than atlas/8.
	for q in 4:
		root.set_positional_shadow_atlas_quadrant_subdiv(q, UNIFORM_SHADOW_QUADRANT)
	RenderingServer.directional_shadow_atlas_set_size(atlas * 2, bits16)
	RenderingServer.directional_soft_shadow_filter_set_quality(tier["filter"])
	RenderingServer.positional_soft_shadow_filter_set_quality(tier["filter"])

	for node in root.find_children("*", "Light3D", true, false):
		configure_light(node as Light3D)
	_tell_baked_walls()


## Apply the current shadow tier to one light, so a spawned TV or handheld
## matches the room it was spawned into.
##
## Lights in "no_shadow" always opt out; "no_shadow_mobile" only opts out on
## Android. The bedroom's fan globe uses the latter: GlowMesh excludes its glass
## and bulb from shadow casting so the desktop light can illuminate the room
## and cast furniture shadows without being blocked by its own fixture.
func configure_light(light: Light3D) -> void:
	if light == null:
		return
	if light.has_meta(TRACED_SIZE_META):
		light.light_size = float(light.get_meta(TRACED_SIZE_META)) if effective_path_tracing() else 0.0
	if light.is_in_group("no_shadow") or (not _desktop and light.is_in_group("no_shadow_mobile")):
		light.shadow_enabled = false
		return
	# Traced, every lamp casts whatever the Shadows setting says: a traced shadow costs no map, and that setting is hidden.
	light.shadow_enabled = shadows_enabled() or effective_path_tracing()
	if light is DirectionalLight3D and light.shadow_enabled:
		# One orthogonal split covers the whole room from a single map; four
		# splits spend most of their resolution near the camera, which is what
		# the higher tiers are paying for.
		var dir_light := light as DirectionalLight3D
		dir_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL \
			if effective_shadow_quality() == ShadowQuality.LOW \
			else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS


func set_ao_quality(level: int) -> void:
	ao_quality = clampi(level, AOQuality.OFF, AOQuality.HIGH) as AOQuality
	apply_ao_quality()
	save_prefs()


## Layer the AO setting onto the current room's authored Environment. The room
## keeps its own sky, glow and ambient — only the SSAO block is ours.
func apply_ao_quality() -> void:
	if AO_TIERS.has(ao_quality):
		var tier: Dictionary = AO_TIERS[ao_quality]
		RenderingServer.environment_set_ssao_quality(tier["quality"], tier["half_size"],
			0.5, 2, 50.0, 300.0)
	for node in get_tree().root.find_children("*", "WorldEnvironment", true, false):
		configure_environment(node as WorldEnvironment)


func set_glow_enabled(on: bool) -> void:
	glow_enabled = on
	apply_ao_quality()
	var xr := XRServer.find_interface("OpenXR")
	if xr != null and xr.is_initialized():
		_apply_subsampled(xr)
	save_prefs()


func set_screen_lights_enabled(on: bool) -> void:
	screen_lights_enabled = on
	save_prefs()
	_glow_wanted = on
	if _glow_switching:
		return
	# Off a headset no surface in view has the glow in its shader: nothing to wait for.
	if ShellLighting.active() and ScreenCastLight.glow_compiled() != on:
		_switch_glow_behind_card()
		return
	ScreenCastLight.compile_glow(on)
	apply_screen_lights()


const GLOW_OWNER := &"screen_light"
## At most this long is waited for the card to be up, and for the shaders to be built.
const GLOW_CARD_MS := 1000
const GLOW_BUILD_MS := 20000
## Built when this many frames in a row start no pipeline and none of them is a long one.
const GLOW_QUIET_FRAMES := 12
const GLOW_LONG_FRAME_MS := 100
var _glow_wanted := false
var _glow_switching := false


## Every lit surface's shader is rebuilt at once, which holds the picture: behind the loading card.
func _switch_glow_behind_card() -> void:
	_glow_switching = true
	var began := Time.get_ticks_msec()
	LoadingOverlay.begin(GLOW_OWNER, "APPLYING SCREEN LIGHT")
	LoadingOverlay.set_phase(GLOW_OWNER, "BUILDING SHADERS", 0.1)
	for i in 3:
		await get_tree().process_frame
	while not LoadingOverlay.card_settled() and Time.get_ticks_msec() - began < GLOW_CARD_MS:
		await get_tree().process_frame
	var shown := Time.get_ticks_msec()
	while ScreenCastLight.glow_compiled() != _glow_wanted:
		ScreenCastLight.compile_glow(_glow_wanted)
		LoadingOverlay.set_phase(GLOW_OWNER, "BUILDING SHADERS", 0.5)
		await _pipelines_quiet()
	apply_screen_lights()
	LoadingOverlay.set_phase(GLOW_OWNER, "BUILDING SHADERS", 1.0)
	_glow_switching = false
	LoadingOverlay.end(GLOW_OWNER)
	print("[Quality] Screen Light %s: card up in %d ms, shaders in %d ms" % ["on" if _glow_wanted else "off",
		shown - began, Time.get_ticks_msec() - shown])


func _pipelines_quiet() -> void:
	var until := Time.get_ticks_msec() + GLOW_BUILD_MS
	var before := _probe_pso_counts()
	var last := Time.get_ticks_msec()
	var quiet := 0
	while quiet < GLOW_QUIET_FRAMES and last < until:
		await get_tree().process_frame
		var now := Time.get_ticks_msec()
		var counts := _probe_pso_counts()
		quiet = quiet + 1 if counts == before and now - last < GLOW_LONG_FRAME_MS else 0
		before = counts
		last = now


## Every live ScreenCastLight re-reads the switch; a light born later reads it
## on its own first output.
func apply_screen_lights() -> void:
	if screen_lights_enabled:
		ScreenCastLight.compile_glow(true)
	get_tree().call_group(ScreenCastLight.GROUP, "refresh_output")


## How much of the ambient occlusion falls on a lamp's own light (Environment.ssao_light_affect).
const AO_LIGHT_AFFECT := 0.5


func configure_environment(world_env: WorldEnvironment) -> void:
	if world_env == null or world_env.environment == null:
		return
	var env := world_env.environment
	# Every room authors glow on and matched, so this is a straight assignment
	# rather than a remembered per-room value. The one Environment that authors
	# it off, Resources/env_quest.tres, is referenced by no scene.
	env.glow_enabled = glow_enabled
	_configure_path_tracing(env)
	env.ssao_enabled = ao_quality != AOQuality.OFF and supports_post_effects()
	if not env.ssao_enabled:
		return
	# Rooms this small want a short radius — a metre-wide sample skirt reads as
	# dirt smeared up the walls rather than contact shading under the furniture.
	env.ssao_radius = 0.6
	env.ssao_intensity = 2.0
	# Left alone it darkens AMBIENT light only, which in a room lit by its lamps is next to nothing: the bedroom lost 1
	# of 255 on average. Under the lamps' own light too it is about three times that, and what stands on a floor stands
	# ON it. The engine takes light_affect into account only with ao_channel_affect above 0
	# (scene_forward_clustered.glsl, ssao_light_affect).
	env.ssao_light_affect = AO_LIGHT_AFFECT
	env.ssao_ao_channel_affect = 1.0


func _on_node_added(node: Node) -> void:
	if node is Light3D:
		configure_light(node as Light3D)
		_sync_fake_bounce_light(node as Light3D)
	elif node is WorldEnvironment:
		configure_environment(node as WorldEnvironment)
	elif node is SubViewport:
		_keep_raster(node as SubViewport)
	elif node is Node3D and "scene_id" in node and ShellLighting.active():
		_room_prop_volume.call_deferred(node)
		if _governor != null:
			_governor.call("room_entered", str(node.get("scene_id")))
	elif node is GeometryInstance3D and detail_cull_active():
		_geometry_queue.append(node)
		if not _geometry_flush_queued:
			_geometry_flush_queued = true
			_flush_geometry.call_deferred()


## A room with no baked volume of its own (a mod room) gets one built from its lights at run time, so its props
## leave Godot's lit path as the built-in rooms' do (RuntimePropVolume). `vrsprobe.cfg` "no_runtime_volume": true
## is the control arm.
static var runtime_volume_enabled: bool = true


## Tells the cords where the player is, once a frame: a sleeping cord far from the camera polls its supports a
## quarter as often (VerletRope.set_focus; see SLEEP_ENVIRONMENT_FAR in the extension).
func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		VerletRope.set_focus(cam.global_position)


## The governor's levers (quality_governor.gd), never saved: a stronger cull for this room, or -1 for the default.
func set_runtime_detail_cull(k: float) -> void:
	detail_cull_k = DETAIL_CULL_DEFAULT if k < 0.0 else k
	if not detail_cull_active():
		return
	for gi in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		_detail_cull(gi as GeometryInstance3D, detail_cull_k)


## A ceiling on the eye buffer for this room, below the player's own scale, or -1 to give theirs back.
func set_runtime_eye_ceiling(ceiling: float) -> void:
	if not supports_eye_buffer_scale():
		return
	_resize_eye_buffer(eye_buffer_scale if ceiling < 0.0 else minf(eye_buffer_scale, ceiling))


## Set the eye buffer's size. Meta's density map comes with each eye image, so
## nothing of ours has a size to outgrow. (RetroXR's own map did, and left bound
## across a resize it made framebuffers Godot refused -- "All textures in a
## framebuffer should be the same size".)
func _resize_eye_buffer(scale: float) -> void:
	var xr := XRServer.find_interface("OpenXR")
	# Meta's density map comes with each eye image, which this remakes at Meta's level of the moment, so from
	# here on they carry it.
	if not _meta_images:
		_meta_images = true
		print("[QualityManager] eye images remade at a Meta foveation level above zero")
	xr.set("render_target_size_multiplier", scale)
	print("[QualityManager] eye buffer x%.3f" % scale)


func _room_prop_volume(room: Node3D) -> void:
	if not runtime_volume_enabled or not is_instance_valid(room) or not room.is_inside_tree():
		return
	if not RuntimePropVolume.wanted(room) or room.has_node("RuntimePropVolume"):
		return
	var v := RuntimePropVolume.new()
	v.name = "RuntimePropVolume"
	v.room = room
	room.add_child(v)
	print("[QualityManager] %s has no baked volume: building its props' light from its lights" % room.name)


# ── Small parts on a headset ──────────────────────────────────────────────────

var _geometry_queue: Array[Node] = []
var _geometry_flush_queued := false


## Small parts drawn far away, culled on the headset by their own size: a part `s` metres across stops being drawn
## beyond `s * detail_cull_k` metres (never closer than DETAIL_CULL_MIN). Measured in the Starlight Arcade
## (2026-11-13) the eye viewport's GPU time follows the DRAW count far more than pixels or triangles -- ~30-40 us
## a draw on a Quest 3, lights included -- and the draws are mostly small parts: hiding everything under 5 cm
## took 13.7 ms of 53, under 15 cm 23.6. A part already given a range by its author keeps it.
## K 150 culls a part once it is ~8 px across (1260/K on a Quest 3's eye buffer): 11.5 ms of 53, measured.
## `vrsprobe.cfg` "detail_cull_k": 0 switches it off (the control arm), any other value sets the multiplier.
## SWITCHED OFF (2026-11-29, at the player's request): parts of a model popping out with distance read as broken in
## the headset. `detail_cull_enabled` gates all of it, the governor's stronger culls included (it steps past them);
## a probe's "detail_cull_k" > 0 switches it back on.
static var detail_cull_enabled := false
const DETAIL_CULL_MIN := 1.5
const DETAIL_CULL_DEFAULT := 150.0
const QUALITY_GOVERNOR := preload("res://Scripts/Rendering/quality_governor.gd")
var _governor: Node
static var detail_cull_k: float = DETAIL_CULL_DEFAULT
var _detail_culled := 0


func detail_cull_active() -> bool:
	return detail_cull_enabled and detail_cull_k > 0.0 and not _desktop and RenderingServer.get_current_rendering_method() == "mobile"


func _detail_cull(gi: GeometryInstance3D, k: float) -> void:
	if gi.visibility_range_end > 0.0 and not gi.has_meta(&"_detail_cull"):
		return
	# Only a mesh that comes from a resource (a model, a scene's sub-resource) has its final bounds when it enters the
	# tree. A cord's tube is built by the rope AFTER that, so it was measured tiny and given the 1.5 m minimum: cords
	# vanished a couple of metres away (reported in the headset, 2026-11-13). Run-time meshes are never culled here.
	var mi := gi as MeshInstance3D
	if gi is VerletRope or mi == null or mi.mesh == null or mi.mesh.resource_path.is_empty():
		if gi.has_meta(&"_detail_cull"):
			gi.remove_meta(&"_detail_cull")
			gi.visibility_range_end = 0.0
		return
	var size :=(gi.global_transform.basis * gi.get_aabb().size).abs().length() if gi.is_inside_tree() else gi.get_aabb().size.length()
	if size <= 0.0:
		return
	if not gi.has_meta(&"_detail_cull"):
		_detail_culled += 1
	gi.set_meta(&"_detail_cull", true)
	gi.visibility_range_end = maxf(DETAIL_CULL_MIN, size * k) if k > 0.0 else 0.0
	gi.visibility_range_end_margin = 0.0 if k <= 0.0 else gi.visibility_range_end * 0.05


## Deferred to the end of the frame the nodes arrived in, so a mesh a script assigns in its own _ready is there.
func _flush_geometry() -> void:
	_geometry_flush_queued = false
	var before := _detail_culled
	for node in _geometry_queue:
		if is_instance_valid(node):
			_detail_cull(node as GeometryInstance3D, detail_cull_k)
	_geometry_queue.clear()
	if _detail_culled / 500 != before / 500:
		print("[QualityManager] detail culling: %d part(s) ranged so far (k %.0f)" % [_detail_culled, detail_cull_k])


# ── Persistence ───────────────────────────────────────────────────────────────

## Read the saved quality prefs over the defaults. Public for the same reason
## AppPrefs.load_prefs is: a suite reads a file back into a fresh instance.
func load_prefs() -> void:
	var data := JsonStore.read_dict(PREFS_PATH, "QualityManager")
	if data.is_empty():
		return
	_had_prefs_file = true
	msaa_3d = clampi(JsonStore.get_int(data, "msaa_3d", msaa_3d),
		Viewport.MSAA_DISABLED, Viewport.MSAA_8X)
	post_aa = clampi(JsonStore.get_int(data, "post_aa", post_aa), PostAA.OFF, PostAA.SMAA) as PostAA
	shadow_quality = clampi(JsonStore.get_int(data, "shadow_quality", shadow_quality),
		ShadowQuality.OFF, ShadowQuality.HIGH) as ShadowQuality
	ao_quality = clampi(JsonStore.get_int(data, "ao_quality", ao_quality),
		AOQuality.OFF, AOQuality.HIGH) as AOQuality
	window_mode = str(data.get("window_mode", window_mode))
	resolution = str(data.get("resolution", resolution))
	frame_cap = maxi(JsonStore.get_int(data, "frame_cap", frame_cap), 0)
	zoom = clampf(JsonStore.get_float(data, "zoom", zoom), ZOOM_MIN, ZOOM_MAX)
	# Forced to 1.0 on the mobile backend, so a value saved on desktop and synced
	# to a headset cannot bring the broken path back with it. On Forward+ it is
	# kept even when this session is PCVR and cannot use it:
	# effective_render_scale() is what stands it down there.
	render_scale = clampf(JsonStore.get_float(data, "render_scale", render_scale),
		RENDER_SCALE_MIN, RENDER_SCALE_MAX) if _is_forward_plus() else 1.0
	# Kept whatever the platform, unlike render_scale above: where it is not
	# supported it is inert rather than harmful, and one desktop session writing
	# the file back must not strip the headset's setting out of it.
	eye_buffer_scale = clampf(JsonStore.get_float(data, "eye_buffer_scale", eye_buffer_scale),
		EYE_BUFFER_SCALE_MIN, EYE_BUFFER_SCALE_MAX)
	screen_buffer_scale = screen_buffer_in_range(JsonStore.get_float(data, "screen_buffer_scale", screen_buffer_scale))
	# Kept as saved rather than validated here: which rates exist is the runtime's
	# to say, and effective_display_rate() snaps to the nearest it offers.
	display_rate = maxf(JsonStore.get_float(data, "display_rate", display_rate), 0.0)
	var auto: Variant = data.get("auto_adjust")
	if typeof(auto) == TYPE_BOOL:
		auto_adjust = auto
	foveation_eye_tracked = JsonStore.get_bool(data, "foveation_eye_tracked", foveation_eye_tracked)
	foveation_level = clampi(JsonStore.get_int(data, "foveation_level", foveation_level),
		Foveation.OFF, Foveation.MAX) as Foveation
	var glow: Variant = data.get("glow_enabled")
	if typeof(glow) == TYPE_BOOL:
		glow_enabled = glow
	var screen_lights: Variant = data.get("screen_lights_enabled")
	if typeof(screen_lights) == TYPE_BOOL:
		screen_lights_enabled = screen_lights
	var fast_crt: Variant = data.get("crt_fast")
	if typeof(fast_crt) == TYPE_BOOL:
		crt_fast = fast_crt
	# Kept whatever the engine: inert where it has no path tracer or DLSS, and
	# a stock build writing the file back must not strip them from it.
	var pt: Variant = data.get("path_tracing")
	if typeof(pt) == TYPE_BOOL:
		path_tracing = pt
	# The upscaler was a DLSS switch once ("dlss": true); a file from then reads as DLSS.
	if data.has("upscaler"):
		upscaler = clampi(JsonStore.get_int(data, "upscaler", upscaler), Upscaler.OFF, Upscaler.DLSS) as Upscaler
	elif typeof(data.get("dlss")) == TYPE_BOOL and data.get("dlss"):
		upscaler = Upscaler.DLSS
	pt_bounces = clampi(JsonStore.get_int(data, "pt_bounces", pt_bounces), 0, PT_BOUNCES_MAX)
	pt_samples = clampi(JsonStore.get_int(data, "pt_samples", pt_samples), 1, PT_SAMPLES_MAX)


func save_prefs() -> void:
	JsonStore.write_dict(PREFS_PATH, {
		"msaa_3d": msaa_3d,
		"post_aa": int(post_aa),
		"window_mode": window_mode,
		"resolution": resolution,
		"frame_cap": frame_cap,
		"zoom": zoom,
		"shadow_quality": int(shadow_quality),
		"ao_quality": int(ao_quality),
		"render_scale": render_scale,
		"eye_buffer_scale": eye_buffer_scale,
		"screen_buffer_scale": screen_buffer_scale,
		"display_rate": display_rate,
		"auto_adjust": auto_adjust,
		"foveation_level": int(foveation_level),
		"foveation_eye_tracked": foveation_eye_tracked,
		"glow_enabled": glow_enabled,
		"screen_lights_enabled": screen_lights_enabled,
		"crt_fast": crt_fast,
		"path_tracing": path_tracing,
		"pt_bounces": pt_bounces,
		"pt_samples": pt_samples,
		"upscaler": int(upscaler),
	}, "QualityManager")
