## TV — pickable television with a screen surface and a composite video input port.
class_name RetroTV
extends XRToolsPickable




const CRT_SHADER := preload("res://Shaders/crt_effect.gdshader")
const VCR_SHADER := preload("res://Shaders/vcr_effect.gdshader")
# Dual-screen handhelds mirror one channel of their composite framebuffer onto
# the TV through this shader; the CRT stage chains inside it like the VCR's.
const WINDOW_SHADER := preload("res://Shaders/screen_window.gdshader")
# Analog snow, shown by the built-in tuner for every failure. Named here too
# because TvOsd.route and TvDisplay.update_crt both have to recognise it.
const STATIC_SHADER := preload("res://Shaders/tv_static.gdshader")
const GLASS_WEAR_TEXTURE := preload("res://Textures/TV/crt_glass_wear.png")
# The mobile tier of CRT_SHADER: same uniforms, unshaded and opaque, with the
# halation, grain, notch, wear and lit glass dropped. Handed out by crt_shader()
# when QualityManager.crt_fast is set, which is the mobile renderer's default.
const CRT_MOBILE_SHADER := preload("res://Shaders/crt_effect_mobile.gdshader")
const WINDOW_MOBILE_SHADER := preload("res://Shaders/screen_window_mobile.gdshader")
const VCR_MOBILE_SHADER := preload("res://Shaders/vcr_effect_mobile.gdshader")
const STATIC_MOBILE_SHADER := preload("res://Shaders/tv_static_mobile.gdshader")


## The stock CRT wrapper for this session's renderer. Every place that INSTALLS
## the stock shader goes through here; every place that RECOGNISES it uses
## is_crt_shader, so a set built on one tier is still a CRT set on the other.
static func crt_shader() -> Shader:
	return CRT_MOBILE_SHADER if QualityManager.crt_fast else CRT_SHADER


static func is_crt_shader(shader: Shader) -> bool:
	return shader == CRT_SHADER or shader == CRT_MOBILE_SHADER

## Built-in source stages use the same tier as the ordinary CRT wrapper.
## Custom shaders pass through unchanged. Recognition accepts both tiers so
## OSD/stereo/light routing also works for materials created before a tier change.
static func window_shader() -> Shader:
	return WINDOW_MOBILE_SHADER if QualityManager.crt_fast else WINDOW_SHADER


static func static_shader() -> Shader:
	return STATIC_MOBILE_SHADER if QualityManager.crt_fast else STATIC_SHADER


static func stage_shader(shader: Shader) -> Shader:
	if shader == WINDOW_SHADER or shader == WINDOW_MOBILE_SHADER:
		return window_shader()
	if shader == VCR_SHADER or shader == VCR_MOBILE_SHADER:
		return VCR_MOBILE_SHADER if QualityManager.crt_fast else VCR_SHADER
	if shader == STATIC_SHADER or shader == STATIC_MOBILE_SHADER:
		return static_shader()
	return shader


static func is_window_shader(shader: Shader) -> bool:
	return shader == WINDOW_SHADER or shader == WINDOW_MOBILE_SHADER


static func is_static_shader(shader: Shader) -> bool:
	return shader == STATIC_SHADER or shader == STATIC_MOBILE_SHADER


static func is_display_shader(shader: Shader) -> bool:
	return is_crt_shader(shader) or is_window_shader(shader) or is_static_shader(shader) \
		or shader == VCR_SHADER or shader == VCR_MOBILE_SHADER


## Which input the set is showing. COMPOSITE_1..4 are the physical sockets on the
## back — a console, VCR or DVD deck on a composite lead — TV is the built-in tuner
## (see tv_tuner.gd) fed by channels.json, and RF is the aerial socket, which is how
## a console reaches a set through an RF switch (see rf_switch.gd).
##
## The composite inputs come FIRST and are contiguous, so a composite input's index
## is its own Source value and every per-input array is indexed by it directly. TV
## and RF are appended for the same reason: appending leaves that identity alone.
##
## TV is a RETIRED input. It was the built-in tuner's, back when a set had broadcast
## channels with nothing plugged into it; those now arrive down the aerial socket
## from an Antenna and share RF's one dial with the RF switch's CH3 and CH4 (see
## rf_dial). The slot stays because the VALUE is on disk and on the wire — saves and
## EV_TV_SOURCE carry the int, and RF and VGA sit after it — but SOURCE never stops
## on it, set_source turns it into RF, and its entry in the per-input arrays below
## is an empty one kept only so they stay indexable by Source throughout.
##
## Named Source, not Input: `Input` is a native Godot singleton and an enum of
## that name shadows it, which fails to parse.
## HDMI (7), SVIDEO (8), COMPONENT (9) and SCART (10) were appended 2026-11-21.
##
## Since then these are the ids of each kind's FIRST input, not a list of what a set
## has: a set declares its inputs (TvInputKinds, RetroTVShell.input_layout) and has
## exactly those, and a second of a kind (HDMI 2) gets an id past this enum
## (TvInputKinds.id_for). Append only: the ints are on disk and on the wire.
## RGB_DE9 (15) and RGB_DIN (16), Commodore's analog RGB monitor inputs (the Amiga 1080's
## and the 1084S's), were appended 2026-12-15; ATARI_ST (18), the ST monitors', 2026-12-24;
## AMSTRAD_CPC (19), the CPC's, 2026-12-26; PC98_RGB (20), the PC-9801's, 2026-12-27;
## X68000 (21), Sharp's, 2026-12-27; FMTOWNS_RGB (22), Fujitsu's, 2026-12-27.
enum Source { COMPOSITE_1, COMPOSITE_2, COMPOSITE_3, COMPOSITE_4, TV, RF, VGA, HDMI,
	SVIDEO, COMPONENT, SCART, DVI, DISPLAYPORT, DTERMINAL, JP21, RGB_DE9, RGB_DIN, LUMA_CHROMA,
	ATARI_ST, AMSTRAD_CPC, PC98_RGB, X68000, FMTOWNS_RGB }

## The most composite inputs a set has, phono groups and built-in decks together: the
## ids Composite 1-4 own (TvDecks files a deck on the next one past the phono groups).
const COMPOSITE_INPUTS := 4

## The OSD names of the Source ids, by id. What the set SHOWS comes from source_name
## (TvInputKinds.osd_name, which also names an HDMI 2); this table stays for the
## readers that walk the legacy ids.
const SOURCE_NAMES := ["COMPOSITE 1", "COMPOSITE 2", "COMPOSITE 3", "COMPOSITE 4",
	"TV", "RF", "VGA", "HDMI", "S-VIDEO", "COMPONENT", "SCART", "DVI", "DISPLAYPORT", "D-TERMINAL", "RGB21",
	"RGB", "RGB", "LUMA/CHROMA", "MONITOR", "MONITOR", "MONITOR", "RGB", "MONITOR"]

## The channels an RF modulator can put a console on, and what the set has to be
## tuned to for it to appear: 3 and 4 are the slide on the back of an NES, 1 and 2
## the one on the back of a Famicom (Japanese VHF 1 and 2 — this set is the only
## television in the world that gets both, because it is the only one that has ever
## had both machines plugged into it). Always on the dial, aerial or no aerial.
const RF_CHANNELS := [1, 2, 3, 4]
## Where a set that has never been tuned is standing: the NES's own default, and
## what every set was on before there was anything else to be on.
const RF_DEFAULT_CHANNEL := 3



## A layout to build in place of the cabinet's (TvInputKinds "Layouts"); empty, the
## default, uses the cabinet's. Set before the set enters the tree. A test seam, and a
## way for code that spawns a set to give it a back panel of its own.
var input_layout_override: Array = []

## CRT display filter (curvature, scanlines, aperture mask). Applied to
## whatever source is showing — a system's game or the VCR's video.
@export var crt_enabled: bool = true

## Which cabinet to wear. Empty = the original box body authored in tv.tscn, and
## TvFit.load_shell() then only adds the headphone jack — the arcade's TV
## must otherwise render bit-identically to before this system existed.
@export var tv_model: String = ""

## Cabinet variants. A shell supplies geometry plus Marker3D seats; every
## functional node stays on this TV. See Scripts/Objects/tv/tv_shell.gd.
const _SHELL_SCENES := {
	"crt_plain":   "res://Scenes/Objects/tv_models/crt_plain.tscn",
	"retroxr_crt": "res://Scenes/Objects/tv_models/retroxr_crt.tscn",
	"retroxr_crt27": "res://Scenes/Objects/tv_models/retroxr_crt27.tscn",      # its big brother, for the corner stand
	# Commodore's Amiga monitors (2026-12-15), primitive stand-ins at the RetroXR-models
	# items' sizes (CommodoreMonitorShell); a mod gives either its model in place
	# (override_shipped_shell). Ids persisted (tv_model), final.
	"cbm_1080":    "res://Scenes/Objects/tv_models/cbm_1080.tscn",
	"cbm_1084s":   "res://Scenes/Objects/tv_models/cbm_1084s.tscn",
	"cbm_1942":    "res://Scenes/Objects/tv_models/cbm_1942.tscn",   # 2026-12-27, the Amiga 1200's
	# Atari's two for the ST (2026-12-24), the same way.
	"atari_sm124":  "res://Scenes/Objects/tv_models/atari_sm124.tscn",
	"atari_sc1224": "res://Scenes/Objects/tv_models/atari_sc1224.tscn",
	# Sony's for its MSX computers (2026-12-25), the same way.
	"sony_kx14cp1": "res://Scenes/Objects/tv_models/sony_kx14cp1.tscn",
	# Amstrad's two for the CPC (2026-12-26), the same way.
	"amstrad_gt65": "res://Scenes/Objects/tv_models/amstrad_gt65.tscn",
	"amstrad_ctm644": "res://Scenes/Objects/tv_models/amstrad_ctm644.tscn",
	# NEC's for the PC-9801 (2026-12-27), the same way.
	"nec_kd854n": "res://Scenes/Objects/tv_models/nec_kd854n.tscn",
	# Sharp's for the X68000 (2026-12-27), the same way.
	"sharp_cz600de": "res://Scenes/Objects/tv_models/sharp_cz600de.tscn",
	# Fujitsu's for the FM TOWNS (2026-12-27), the same way.
	"fmtowns_monitor": "res://Scenes/Objects/tv_models/fmtowns_monitor.tscn",
}

## The shipped cabinets' labels, for the spawn menu and a set's own menu.
const SHELL_LABELS := {"cbm_1080": "Amiga 1080 Monitor", "cbm_1084s": "Commodore 1084S Monitor",
	"cbm_1942": "Commodore 1942 Monitor",
	"atari_sm124": "Atari SM124 Monitor", "atari_sc1224": "Atari SC1224 Monitor",
	"sony_kx14cp1": "Sony KX-14CP1 Monitor",
	"amstrad_gt65": "Amstrad GT65 Monitor", "amstrad_ctm644": "Amstrad CTM644 Monitor",
	"nec_kd854n": "NEC PC-KD854n Monitor",
	"sharp_cz600de": "Sharp CZ-600DE Monitor",
	"fmtowns_monitor": "FM TOWNS 14-inch Monitor"}

## One-time aliases for scene records written while the removed imported shells
## existed. The old television becomes the stock set; the old VGA monitor becomes
## the retained primitive VGA monitor so its connector and source remain valid.
## Cabinets contributed by mods: shell_id -> {scene, label, owner}.
##
## Consulted BEFORE _SHELL_SCENES so a mod cabinet is reachable by the same
## "tv:<shell>" spawn token as a shipped one, and so tv_model round-trips through
## a save unchanged. A saved tv_model naming a mod that has gone falls through to
## the stock body, the way an unknown model_id falls through to a platform's
## default — nothing here needs to know the mod is missing.
static var _mod_shells: Dictionary = {}

## Shipped cabinets a mod dresses in place: shell_id -> {scene, owner}
## (ModApi.override_tv_shell). Consulted after _mod_shells and before _SHELL_SCENES.
static var _shell_overrides: Dictionary = {}


## Returns "" on success.
static func register_mod_shell(shell_id: String, scene_path: String, label: String,
		owner_id: String) -> String:
	if _SHELL_SCENES.has(shell_id):
		return "'%s' is a shipped cabinet" % shell_id
	if _mod_shells.has(shell_id):
		return "'%s' is already registered by mod '%s'" % [shell_id,
			_mod_shells[shell_id].get("owner", "?")]
	if not ResourceLoader.exists(scene_path):
		return "scene does not exist: %s" % scene_path
	_mod_shells[shell_id] = {"scene": scene_path, "label": label, "owner": owner_id}
	return ""


## Returns "" on success. A shipped cabinet only, one mod at a time.
static func override_shipped_shell(shell_id: String, scene_path: String, owner_id: String) -> String:
	if not _SHELL_SCENES.has(shell_id):
		return "'%s' is not a shipped cabinet" % shell_id
	if _shell_overrides.has(shell_id) and str(_shell_overrides[shell_id].get("owner", "")) != owner_id:
		return "'%s' is already dressed by mod '%s'" % [shell_id, _shell_overrides[shell_id].get("owner", "?")]
	if not ResourceLoader.exists(scene_path):
		return "scene does not exist: %s" % scene_path
	_shell_overrides[shell_id] = {"scene": scene_path, "owner": owner_id}
	print("[TV] cabinet %s wears %s (mod %s)" % [shell_id, scene_path, owner_id])
	return ""


static func _mod_shell_path(shell_id: String) -> String:
	return str((_mod_shells.get(shell_id, {}) as Dictionary).get("scene", ""))


## The scene a cabinet id wears: a mod's first, then a mod's dressing of a shipped one,
## then the shipped one, "" for none. TvFit.load_shell builds the shell from it.
static func shell_scene_path(shell_id: String) -> String:
	var path := _mod_shell_path(shell_id)
	if path.is_empty():
		path = str((_shell_overrides.get(shell_id, {}) as Dictionary).get("scene", ""))
	if path.is_empty():
		path = str(_SHELL_SCENES.get(shell_id, ""))
	return path


## The mod dressing a shipped cabinet, or "".
static func shell_override_owner(shell_id: String) -> String:
	return str((_shell_overrides.get(shell_id, {}) as Dictionary).get("owner", ""))


## Every mod cabinet, as {id, label}, for the spawn menu.
static func mod_shells() -> Array:
	var out: Array = []
	for shell_id: String in _mod_shells:
		out.append({"id": shell_id, "label": str(_mod_shells[shell_id].get("label", shell_id))})
	return out


static func drop_mod_shells(owner_id: String) -> void:
	for shell_id: String in _mod_shells.keys():
		if _mod_shells[shell_id].get("owner", "") == owner_id:
			_mod_shells.erase(shell_id)
	for shell_id: String in _shell_overrides.keys():
		if _shell_overrides[shell_id].get("owner", "") == owner_id:
			_shell_overrides.erase(shell_id)
			print("[TV] cabinet %s is the stand-in again (mod %s withdrawn)" % [shell_id, owner_id])



# What is on the glass: the CRT stage, the phosphor trail, the stereo window, the
# aspect fit and the paint guard — see tv_display.gd.
var _display: TvDisplay = null

# Seating this set's nodes onto a shell — see tv_fit.gd.
var _fit: TvFit = null

@onready var _screen_mesh: MeshInstance3D = $ScreenMesh
@onready var _tube_collar: MeshInstance3D = $TubeCollar
@onready var _ambilight: ScreenCastLight = $Ambilight
@onready var _mute_btn: VRButton = $MuteButton
@onready var _audio_mode_btn: VRButton = $AudioModeButton
@onready var _vol_down_btn: VRButton = $VolumeDownButton
@onready var _vol_up_btn: VRButton = $VolumeUpButton
@onready var _tv_toggle_btn: VRButton = $TVToggleButton
@onready var _crt_btn: VRButton = $CRTButton
@onready var _source_btn: VRButton = $SourceButton
@onready var _ch_down_btn: VRButton = $ChannelDownButton
@onready var _ch_up_btn: VRButton = $ChannelUpButton
@onready var _audio_out_btn: VRButton = $AudioOutButton
@onready var _stereo_btn: VRButton = $StereoButton
@onready var _aspect_btn: VRButton = $AspectButton
@onready var _speaker_l: Marker3D = get_node_or_null("SpeakerL")
@onready var _speaker_r: Marker3D = get_node_or_null("SpeakerR")
@onready var _osd_label: Label3D = $ScreenMesh/OSDLabel
@onready var _vol_osd_label: Label3D = $ScreenMesh/VolumeOSDLabel
@onready var _osd_viewport: SubViewport = $OSDViewport
@onready var _osd_text_2d: Label = $OSDViewport/OSDText
@onready var _vol_osd_text_2d: Label = $OSDViewport/VolOSDText
@onready var _options_panel: TVOptionsPanel = $TVOptionsPanel


# Stereo wrapper for full-frame side-by-side sources (Virtual Boy): a
# screen_window material (left-eye window + eye_shift, CRT chained inside) that
# stays installed regardless of the CRT toggle, so the per-eye split never
# depends on the tube filter.

## Stereo presentation for stereo sources (the 3D bezel button, visible only
## while one is connected). The int values are on disk ("stereo_mode"), on the wire
## (EV_TV_STEREO) and in the window shaders' `stereo_mode` uniform, and they index
## STEREO_MODE_NAMES: never renumber.
enum StereoMode { BOTH = 0, LEFT_EYE = 1, RIGHT_EYE = 2 }

var stereo_mode: StereoMode = StereoMode.BOTH

## Picture shape. A CRT is a 4:3 tube, so that is the resting state and the one
## every source used to get by default — the frame was simply stretched to the
## glass, which squashed anything widescreen. Pressing the button shows the
## picture at 16:9 instead, letterboxed into the same tube.
##
## Deliberately a toggle between two fixed shapes rather than a mode cycle
## following what the core reports: which of the two a game wants is a thing the
## player can see, and a set of this era had exactly this button.
var widescreen: bool = false

## Every set in the room, so a thing that watches the screen (R.O.B.) finds them
## without walking the tree.
const GROUP := &"retro_tv"

const ASPECT_4_3 := 4.0 / 3.0
const ASPECT_16_9 := 16.0 / 9.0
const STEREO_MODE_NAMES := ["3D: STEREO", "3D: LEFT EYE", "3D: RIGHT EYE"]

## The set's speaker switch, in the OSD's own voice (it shouts).
const AUDIO_MODE_NAMES := ["STEREO", "MONO LEFT", "MONO RIGHT"]
## STEREO, MONO_LEFT (the left channel from both speakers) or MONO_RIGHT (the right
## from both). The int values are on disk and the wire (EV_TV_AUDIO_MODE) and index
## AUDIO_MODE_NAMES, which is why this is the emitter's own enum and not a copy.
var audio_mode: SpatialAudioEmitter.ChannelMode = SpatialAudioEmitter.ChannelMode.STEREO

## Where the set sends its sound.
##
## TV_SPEAKERS is the baffle pair, and cabled cabinets are then silent — so the key
## really is a switch rather than an enable. STEREO sends the front pair out to their
## cabinets and nothing to the centre, sub or surrounds. SURROUND runs the matrix
## decoder and places all six.
enum AudioOut { TV_SPEAKERS, STEREO, SURROUND }

## Indexed by object_sync and by the save file, so short and stable.
const AUDIO_OUT_NAMES := ["TV SPEAKERS", "STEREO OUT", "SURROUND"]

## What the OSD says, which is not the same list. The SURROUND position names the
## FORMAT, because a game's own options menu says "Dolby Surround" or "Pro Logic II"
## and there is otherwise no way for a player to tell that this is the switch that
## decodes it. Referential use of the name; nothing here claims certification.
const AUDIO_OUT_OSD := ["TV SPEAKERS", "STEREO OUT", "SURROUND — DOLBY PRO LOGIC II"]

## What SURROUND says instead when the spatial audio SDK is off. See
## TvAudio.audio_out_osd.
const AUDIO_OUT_NEEDS_SPATIAL := "SURROUND NEEDS SPATIAL AUDIO"

## Said beside STEREO OUT or SURROUND when no speaker is plugged into the back, which
## leaves the set silent. See TvAudio.audio_out_osd.
const AUDIO_OUT_NO_SPEAKERS := "NO SPEAKERS CONNECTED"

## What each bezel cap is called in the log. The names the player reads on the set,
## not the node names.
const _BUTTON_LOG_NAMES := {
	"TVToggleButton": "POWER", "SourceButton": "SOURCE",
	"ChannelDownButton": "CH-", "ChannelUpButton": "CH+",
	"VolumeDownButton": "VOL-", "VolumeUpButton": "VOL+", "MuteButton": "MUTE",
	"AudioModeButton": "SPEAKER SWITCH", "CRTButton": "CRT", "AspectButton": "ASPECT",
	"AudioOutButton": "AUDIO OUTPUT", "StereoButton": "3D",
}

var audio_out: int = 0

# Phosphor persistence ping-pong (Shaders/phosphor_decay.gdshader). A viewport
# can't sample itself, so one renders while the other is read as "last frame".
@onready var _phosphor_a: SubViewport = $PhosphorA
@onready var _phosphor_b: SubViewport = $PhosphorB

# Tube face size in metres, read off the mesh in _ready. The phosphor pitch is a
# physical property of the glass, so the triad count is derived from this times
# scale_factor rather than being a fixed number of triads per UV.
var _screen_size_m := Vector2(0.35, 0.25)



# The corner banner and the volume bar — see tv_osd.gd.
var _osd: TvOsd = null

# Volume, mute and the speaker switch — see tv_audio.gd.
var _audio: TvAudio = null

# The back panel: its sockets, their legends, and which host is on which input —
# see tv_panel.gd.
var _panel: TvPanel = null
# The VCR or DVD player built into a combination set's cabinet — see tv_decks.gd.
var _decks: TvDecks = null
var _tv_enabled: bool = true
## What the set runs on: its own mains cord, out of its model's PowerCordExit as a
## deck's is (ApplianceMains.hook_up, docs/dev/power.md; it had a C8 inlet until
## 2026-11-01).
## _tv_enabled is the POWER switch, which latches as an old set's push-push switch
## does; the picture and the sound need the switch AND the supply (is_on).
var _power: PowerInput = null

# Selected input and the built-in tuner. The tuner is created on first use rather
# than in _ready — the first time the RF dial lands on one of an aerial's channels —
# because most sets in a scene never leave the composite inputs, and an idle one
# should cost nothing (no VlcPlayer).
var current_source: Source = Source.COMPOSITE_1
## The input a set just spawned starts on, or -1 for its cabinet's (RetroTVShell.default_source). Set before it enters
## the tree; from then on current_source is what is saved.
var start_source := -1
var _tuner: TVTuner = null
# Whether the RF dial is standing on one of the aerial's channels rather than on
# CH3/CH4. WHICH one is the tuner's own current_index — see rf_air_index.
var _on_air := false
# A broadcast channel a save or a peer asked for before there was an aerial to tune
# it on. A restore applies state in pass 1 and seats plugs in pass 2, so the aerial
# always arrives second; on_aerial_changed picks this up.
var _pending_air_index := -1


# ── The helpers, and how they reach each other ────────────────────────────────
#
# RetroTV composes five helpers and each needs one or two of the others. They
# used to reach through the host's own fields by name, which meant every helper
# knew where RetroTV keeps its siblings. These accessors are that seam.

## The shell body this set is wearing, or null for the stock cabinet. Built and
## owned by TvFit; forwarded because callers ask the set, not its layout pass.
func shell() -> RetroTVShell:
	return _fit.shell() if _fit != null else null


## The front-panel buttons more than one helper touches — the layout pass places
## them, and the audio and display helpers light them. The whole row, in order,
## is bezel_buttons().
func mute_btn() -> VRButton:
	return _mute_btn


func audio_mode_btn() -> VRButton:
	return _audio_mode_btn


func audio_out_btn() -> VRButton:
	return _audio_out_btn


func stereo_btn() -> VRButton:
	return _stereo_btn


## The bezel caps in the order they are laid out, reading left to right and then
## down. The everyday controls of the set fill the first row; the picture and
## sound MODES — the ones you set once and leave — go on the second. TvFit walks a
## shell's button row with it.
##
## 3D comes LAST on purpose. It is the one cap that comes and goes (only a
## stereo source has anything for it to switch), and a hidden button still owns
## its slot — anywhere else in the order it leaves a hole in the middle of the
## row that reads as a missing control. At the end it simply is not there.
##
## Mute and the speaker switch used to sit outside this list, so a shell moved
## nine caps onto its marker and left those two wherever the stock cabinet had
## put them. One list now, and both paths read it.
func bezel_buttons() -> Array[Node3D]:
	return [
		_tv_toggle_btn, _source_btn, _ch_down_btn, _ch_up_btn,
		_vol_down_btn, _vol_up_btn, _mute_btn,
		_audio_mode_btn, _crt_btn, _aspect_btn,
		_audio_out_btn, _stereo_btn,
	]


## The collar behind the glass. TvFit seats it on the shell's screen seat with
## the glass itself.
func tube_collar() -> MeshInstance3D:
	return _tube_collar


## The SpeakerL / SpeakerR markers where the set's own sound radiates from, or null
## on a scene predating them. TvFit seats or computes them and reads them back for
## speaker_positions().
func speaker_l_marker() -> Marker3D:
	return _speaker_l


func speaker_r_marker() -> Marker3D:
	return _speaker_r


## Composite 1's video socket, or null on a set with none (the computer monitor). It is
## named from outside this script: a console's captive lead restores into it
## (system.gd::_snap_cable_to_tv), netplay names it, and the save file names it.
func composite_port() -> XRToolsSnapZone:
	return _panel.video_port(Source.COMPOSITE_1)


## The aerial socket, Source.RF's one hole, or null on a set with none.
func rf_port() -> XRToolsSnapZone:
	return _panel.video_port(Source.RF)


## The phosphor ping-pong pair, A and B. TvDisplay alternates which one renders.
func phosphor_a() -> SubViewport:
	return _phosphor_a


func phosphor_b() -> SubViewport:
	return _phosphor_b


## The glass. Named rather than reached for: the helpers paint it, measure it and
## hang the OSD off it, and none of them should know the field it is kept in.
func screen_mesh() -> MeshInstance3D:
	return _screen_mesh


## Picture size in metres, remeasured whenever the screen is resized.
func screen_size_m() -> Vector2:
	return _screen_size_m


## The light this set throws into the room.
func ambilight() -> ScreenCastLight:
	return _ambilight


## The first VGA socket — present only on a monitor, so callers check it for null.
func vga_port() -> VgaPort:
	return _panel.video_port(Source.VGA) as VgaPort


## The first HDMI socket, or null on a set with none.
func hdmi_port() -> HdmiPort:
	return _panel.video_port(Source.HDMI) as HdmiPort


## The first S-Video socket, or null on a set with none.
func svideo_port() -> SvideoPort:
	return _panel.video_port(Source.SVIDEO) as SvideoPort


## The first SCART socket, or null on a set with none.
func scart_port() -> ScartPort:
	return _panel.video_port(Source.SCART) as ScartPort


## The component input's Y jack (its picture), or null on a set with none.
func component_y_port() -> RcaPort:
	return _panel.video_port(Source.COMPONENT)


## Its two color jacks, Pb then Pr; empty on a set with none. `input` names another
## component input (TvInputKinds.id_for("component", 2)).
func component_color_ports(input: int = Source.COMPONENT) -> Array[RcaPort]:
	var out: Array[RcaPort] = []
	if input < 0 or input >= _panel._av_ports.size():
		return out
	var group: Array = _panel._av_ports[input]
	for i in range(3, group.size()):
		out.append(group[i] as RcaPort)
	return out


func display() -> TvDisplay:
	return _display


func panel() -> TvPanel:
	return _panel


## The decks built into this cabinet. Always there; empty on a set without any.
func decks() -> TvDecks:
	return _decks


func osd() -> TvOsd:
	return _osd


func audio() -> TvAudio:
	return _audio


## The built-in tuner, or null while the dial has never stood on a broadcast channel
## — it is created on first use, so a set that never leaves the composite inputs
## costs nothing. Callers must expect null.
func tuner() -> TVTuner:
	return _tuner


## The aerial this set's coax socket reaches — directly, or through the ANT socket
## of an RF switch — or null.
func aerial() -> Antenna:
	return _panel.aerial()


## Which of the aerial's channels the dial is on, as an index into its list, or -1
## while it stands on CH3/CH4 (or there is no aerial at all).
##
## Read off the tuner rather than kept here: discovery re-sorts the list under a
## tuned channel and the tuner follows the STATION (TVTuner._on_lineup_changed), so
## a copy of the index would go on naming whatever slid into the old slot.
var rf_air_index: int:
	get:
		return _tuner.current_index if _on_air and _tuner != null else -1


## True while the glass belongs to the tuner: RF selected, and the dial on one of
## the aerial's channels. Everything that used to ask "is the TV input selected"
## asks this.
func showing_broadcast() -> bool:
	return current_source == Source.RF and rf_air_index >= 0


## Whether the set is on: switched on, and with power. Read by the display and
## audio helpers to decide whether to paint or to make a sound.
func is_on() -> bool:
	return _tv_enabled and (_power == null or _power.is_live())


## Whether its POWER switch is in, power or not (the menu's switch shows this).
func is_switched_on() -> bool:
	return _tv_enabled


## The set's intake, for its menu's Power section.
func power_input() -> PowerInput:
	return _power


## Put the set's own cord away (plugged in out of sight) or bring it back: the
## System tab's Show Power Cord, and a peer's EV_MAINS_CORD_HIDDEN.
## The Plain Monitor (a computer monitor, `crt_plain`), as opposed to a television.
func is_monitor() -> bool:
	# A cabinet with an IEC inlet says so (RetroTVShell.takes_kettle_lead: the Amiga 1080
	# and a mod's Commodore 1902; its PowerCordExit is the inlet's place); the 1084S has a
	# cord of its own.
	if tv_model == "crt_plain" or tv_model == "crt_monitor":
		return true
	var cabinet := shell()
	return cabinet != null and cabinet.takes_kettle_lead()


func set_mains_cord_hidden(on: bool) -> void:
	var cord: CaptiveMainsCord = _power.captive as CaptiveMainsCord if _power != null else null
	if cord == null or cord.hidden == on:
		return
	cord.set_hidden(on)
	NetworkManager.report_event(NetEvents.Event.EV_MAINS_CORD_HIDDEN, {"obj": self, "hidden": on})


## The supply came or went under the set. With its switch in, that is the set
## coming on or going dark, as pulling an old set's plug does.
func _on_mains_changed(_live: bool) -> void:
	if not _tv_enabled:
		return
	if is_on():
		_display.play_power_on_anim()
		show_osd_timed("POWER", 3.0)
	else:
		_display.stop_power_on_anim()
		hide_osd()
		_osd.clear_volume()
	print("[TV] %s: %s" % [name, "power came back: the set comes on" if is_on()
		else "lost its power: the set goes dark"])
	_sync_tuner()
	_audio.apply_volume()


## Which of the RF switch's two channels the dial last stood on — 3 or 4. A console
## fed through an RF switch only appears when this matches the channel its own switch
## is set to; anything else is static, as it would be. While the dial is on one of
## the aerial's channels instead (see rf_air_index) this is where it comes back to.
var rf_channel: int = RF_DEFAULT_CHANNEL
# Snow for an untuned aerial channel; see TvDisplay.rf_static.

# Mute: silences the connected device's audio without changing the volume. A sticky
# "MUTE" OSD stays up until mute is toggled off or a volume key is pressed.

# Uniform display scale of the whole TV (1.0 = default set size). Adjusted from
# the TV options panel and persisted per-scene. Applied to the RigidBody root so
# the screen, bezel, buttons and cable port all scale together.
const MIN_SCALE := 0.2
const MAX_SCALE := 5.0
var scale_factor: float = 1.0
# Everything that follows from changing it — see tv_resize.gd.
var _resize: TvResize = null


## The component that resizes this set (see TvResize), for the suites that
## measure what a resize does to the room.
func resizer() -> TvResize:
	return _resize

# The "no signal" blue — shared by the screen texture and the ambilight tint.
const BLUE_SCREEN_COLOR := Color(0.0, 0.05, 0.65)
const STATIC_LIGHT_COLOR := Color(0.42, 0.44, 0.46)


## The helpers are built HERE and not in _ready, because _ready applies the
## authored size and wears the shell on its way past, and would find a null.
func _init() -> void:
	RemoteTarget.join(self)
	add_to_group(GROUP)
	_resize = TvResize.new()
	_resize.name = "TvResize"
	add_child(_resize)
	_resize.setup(self)
	_fit = TvFit.new()
	_fit.name = "TvFit"
	add_child(_fit)
	_fit.setup(self)
	_osd = TvOsd.new()
	_osd.name = "TvOsd"
	add_child(_osd)
	# Its setup is the one that cannot happen here: it is handed this set's OSD
	# nodes, and those are @onready, so at _init they are all still null. See
	# _ready, which calls it once they exist.
	_audio = TvAudio.new()
	_audio.name = "TvAudio"
	add_child(_audio)
	_audio.setup(self)
	_panel = TvPanel.new()
	_panel.name = "TvPanel"
	add_child(_panel)
	_panel.setup(self)
	_display = TvDisplay.new()
	_display.name = "TvDisplay"
	add_child(_display)
	_display.setup(self)
	_decks = TvDecks.new()
	_decks.name = "TvDecks"
	add_child(_decks)
	_decks.setup(self)


func _ready() -> void:
	# Its weight, once the cabinet (and any shell's own collision pieces) is in.
	update_mass.call_deferred()
	# The OSD's nodes are @onready, so this is the first moment they exist. Every
	# other helper takes only `self` and is set up in _init; this one is handed
	# five nodes, and doing it there left them null for the life of the set —
	# route() then threw on every frame of every TV, which is invisible off-device.
	_osd.setup(self, _osd_label, _vol_osd_label, _osd_viewport,
		_osd_text_2d, _vol_osd_text_2d)
	# Off its own cast lights' layer; see ScreenCastLight.SCREEN_LAYER.
	ScreenCastLight.mark_screen(_screen_mesh)
	ScreenLayer.offer(_screen_mesh, ScreenLayer.NEAR_SET, func() -> bool: return is_on() and _display.glass_settled(), _display.glass_stamp)
	super._ready()
	# The speaker outputs, before the shell is worn, which re-seats them.
	_panel.collect_outputs()
	# Before anything reads the screen mesh or the buttons — _screen_size_m below
	# is derived from ScreenMesh, and a shell may have moved and rescaled it.
	_fit.load_shell()
	# The inputs this set declares (its cabinet's layout, or the stock body's), built
	# now the shell is worn and before anything reads a socket. A mod's shell that
	# re-seats sockets by name does it on `ready`, after this.
	_panel.build_inputs(_fit.input_layout())
	# After the shell, so each legend is printed round wherever its group ended up.
	_panel.disable_absent_inputs()
	_panel.print_legends()
	# The set's mains INLET (a C8: the figure-eight cord goes in), where its cabinet's
	# cord would leave (PowerCordExit) or on the back of it. Before the decks: a deck
	# built in runs off the set's supply.
	# A computer monitor takes a kettle lead in a C14 inlet, as real ones do; a set has a
	# cord of its own.
	if is_monitor():
		_power = ApplianceMains.hook_up_inlet(self, shell() if shell() != null else self, "c14")
	else:
		_power = ApplianceMains.hook_up(self, shell() if shell() != null else self)
	_power.power_changed.connect(_on_mains_changed)
	# After the phono inputs are settled, because a built-in deck takes the first
	# composite input past them.
	_decks.build()
	# What it was spawned for (a 1084S off the C64's card: LUMA/CHROMA), else the input its cabinet was made for (the
	# Amiga monitors: RGB).
	var first := start_source if start_source >= 0 else shell().default_source() if shell() != null else -1
	if first >= 0 and _source_available(first):
		current_source = first as Source
	# The set defaults to Composite 1 and a cabinet need not have it, so land on one
	# it does before anything reads current_source.
	if not _source_available(current_source):
		current_source = _first_available_source()
	# A built-in deck was given its level as it arrived, against whatever input the
	# set had then; tell it again now the input is settled.
	if not _decks.decks().is_empty():
		_audio.apply_volume()
	# TV = power: it runs the power-on animation and flashes POWER on the OSD.
	TransportGlyphs.label_buttons(self, {
		"MuteButton": "mute", "AudioModeButton": "audio_stereo",
		"VolumeDownButton": "vol_down", "VolumeUpButton": "vol_up",
		"TVToggleButton": "power", "CRTButton": "crt", "StereoButton": "stereo",
		"SourceButton": "source",
		"ChannelDownButton": "ch_down", "ChannelUpButton": "ch_up",
	}, TransportGlyphs.TV_SIZE)
	# Every input's picture socket announces its plug on that input's id.
	# A socket two inputs share (a 1084S's CVBS) is connected once, under the first; the
	# panel files it on whichever of them it feeds now.
	var connected: Array = []
	for id: int in _panel.input_ids():
		var video := _panel.video_port(id)
		if video == null or connected.has(video):
			continue
		connected.append(video)
		video.has_picked_up.connect(_panel.on_plug_snapped.bind(id))
		video.has_dropped.connect(_panel.on_plug_released.bind(id))
	# The aerial socket, for what may be on the far end of whatever sits in it. An
	# Antenna seated here tells the set itself, but an RF switch with an aerial
	# already in its ANT socket does not — its cord has one end seated and resolves
	# to nothing — so the socket is asked directly. Deferred: the zone fires before
	# picked_up_object is the thing a reader would find.
	for rf: RcaPort in _panel.aerial_sockets():
		rf.has_picked_up.connect(func(_what: Node3D) -> void:
			on_aerial_changed.call_deferred())
		rf.has_dropped.connect(func() -> void:
			on_aerial_changed.call_deferred())
	# Every press is logged, and connected FIRST so the line lands ahead of whatever
	# the button then does — signals call in connection order. A press the set
	# ignored and a press that never arrived look the same from the room.
	for btn: VRButton in [_tv_toggle_btn, _source_btn, _ch_down_btn, _ch_up_btn,
			_vol_down_btn, _vol_up_btn, _mute_btn, _audio_mode_btn, _crt_btn,
			_aspect_btn, _audio_out_btn, _stereo_btn]:
		btn.button_pressed.connect(_log_press.bind(btn.name))
	_mute_btn.button_pressed.connect(_audio.on_mute_toggle)
	_audio_mode_btn.button_pressed.connect(_audio.on_mode_toggle)
	_vol_down_btn.button_pressed.connect(_audio.on_volume_down)
	_vol_up_btn.button_pressed.connect(_audio.on_volume_up)
	_tv_toggle_btn.button_pressed.connect(_on_tv_toggle)
	_crt_btn.button_pressed.connect(_on_crt_toggle)
	_audio_out_btn.button_pressed.connect(_audio.on_audio_out_toggle)
	_stereo_btn.button_pressed.connect(_on_stereo_toggle)
	_aspect_btn.button_pressed.connect(toggle_aspect)
	_source_btn.button_pressed.connect(cycle_source)
	_ch_down_btn.button_pressed.connect(_on_channel_down)
	_ch_up_btn.button_pressed.connect(_on_channel_up)
	_vol_down_btn.set_color(Color(0.1, 0.3, 0.9))   # blue
	_vol_up_btn.set_color(Color(0.0, 0.9, 0.9))     # cyan
	_tv_toggle_btn.set_color(Color(0.0, 1.0, 0.0) if _tv_enabled
		else Color(1.0, 0.1, 0.1))
	_audio.update_mute_button()
	_audio.update_mode_button()
	_audio.update_audio_out_button()
	# Hidden until a stereo source is connected (see TvDisplay.update_stereo_button).
	# VRButton._ready adds the pointable layer — strip it while hidden so the
	# invisible button can't eat pokes or laser clicks (deferred: our _ready
	# runs before the child button's).
	_stereo_btn.set_process(false)
	_stereo_btn.set_deferred("collision_layer", 0)
	_update_crt_button_color()
	_update_stereo_button_color()
	# The aspect cap prints its own state and tv.tscn authors it blank, so without
	# this the picture-shape key on the bezel is an unlabelled button until the
	# first press.
	_update_aspect_button()

	# Keep the chosen display size across pickups: xr-tools' grab driver is a
	# RemoteTransform3D that copies scale (forcing us back to 1x while held), so
	# disable its scale copy on grab and reassert our scale on drop.
	grabbed.connect(_on_tv_grabbed)
	dropped.connect(_on_tv_dropped)
	_resize.apply()
	_float_lock = FloatLock.attach(self, ignore_gravity)

	# Blue is the ON-with-no-signal look. The authored dark material only covers
	# the instant before the first process tick; OFF gets its own black texture in
	# the same glass shader as every live source, so reflections do not disappear
	# when the phosphors go dark.
	if _screen_mesh.mesh != null:
		var aabb := _screen_mesh.mesh.get_aabb()
		# get_aabb() is the MESH's own extent and ignores the node scale, which a
		# shell uses to size its tube (ScreenSeat carries the scale). Without this
		# a 90s cabinet reports the stock 0.35 x 0.25 screen and every consumer of
		# _screen_size_m — aspect fitting, OSD sizing — is wrong by that factor.
		var screen_scale := _screen_mesh.scale
		if aabb.size.x > 0.0 and aabb.size.y > 0.0:
			_screen_size_m = Vector2(aabb.size.x * screen_scale.x, aabb.size.y * screen_scale.y)
	if _ambilight:
		_ambilight.configure_screen(_screen_size_m * scale_factor, scale_factor)

	# Now the fitted tube's size is known. A shell that moved it without saying
	# where its speakers went gets them computed; everything else keeps the
	# markers exactly as authored.
	_fit.place_default_speakers()

	# The blue no-signal screen and the powered-off black.
	_display.build_states()
	_display.refresh_signal()






## The power state the display half of _process last ran for (-1 = never). The
## half runs every frame while the set is on and once more after it goes off, so
## the off frame still paints the dark glass, unlights it and douses the ambilight.
var _display_ran_powered: int = -1


func _process(_delta: float) -> void:
	if _guide_open() and not is_on():
		_osd.close_guide()
	var powered := 1 if _tv_enabled else 0
	var run_display := _tv_enabled or _display_ran_powered != powered
	if run_display:
		_display_ran_powered = powered
		_display.update_screen_source()
		_display.update_crt()
		_display.refresh_crt_derived()
		_display.update_phosphor()
		_osd.route()
	# Ungated: the 3D key follows the SOURCE, which can stop being stereo while
	# the set is off.
	_display.update_stereo_button()
	_resize.revalidate_park()

	# The tuner's sound comes out of this cabinet's own speakers, aimed the way
	# the tube points — a set heard from behind is muted by its own box.
	if _tuner != null and _tuner.is_active():
		_tuner.emit_through(self)

	# Grab-driver churn (second-hand grab, hand swap, desktop re-hold) recreates
	# the RemoteTransform3D with scale copying re-enabled, which stomps the TV
	# back to 1x — e.g. rotating a held TV with the other hand. Keep our chosen
	# size authoritative for the whole hold.
	if is_picked_up():
		_lock_grab_scale()
		if not scale.is_equal_approx(Vector3.ONE * scale_factor):
			scale = Vector3.ONE * scale_factor

	# An off set only has an ambilight to douse, and only while one is showing.
	if run_display or (_ambilight != null and _ambilight.visible):
		_display.tick_ambilight()




func set_crt_enabled(on: bool) -> void:
	crt_enabled = on
	_update_crt_button_color()
	NetworkManager.report_event(NetEvents.Event.EV_TV_CRT, {"tv": self, "on": on})


func _on_crt_toggle() -> void:
	set_crt_enabled(not crt_enabled)


func _update_crt_button_color() -> void:
	if _crt_btn:
		_crt_btn.set_color(Color(1.0, 0.6, 0.1) if crt_enabled else Color(0.35, 0.35, 0.35))


## Cycle the stereo presentation: STEREO → LEFT → RIGHT → … (3D bezel button).
## TvDisplay.update_crt pushes the mode onto whichever shader is showing the source.
## Takes an int because the wire and the options panel hand one over; it is a
## StereoMode value, clamped here.
func set_stereo_mode(mode: int) -> void:
	stereo_mode = clampi(mode, StereoMode.BOTH, StereoMode.RIGHT_EYE) as StereoMode
	_update_stereo_button_color()
	show_osd_timed(STEREO_MODE_NAMES[stereo_mode], 2.0)
	NetworkManager.report_event(NetEvents.Event.EV_TV_STEREO,
		{"tv": self, "mode": stereo_mode})


func _on_stereo_toggle() -> void:
	set_stereo_mode(next_stereo_mode())


## The 3D key's next position, BOTH → LEFT_EYE → RIGHT_EYE → BOTH. The bezel key
## and the remote's both step through here.
func next_stereo_mode() -> StereoMode:
	return ((stereo_mode + 1) % StereoMode.size()) as StereoMode


# ── Picture shape (4:3 / 16:9) ────────────────────────────────────────────────

## The bezel button and the remote's, and what a save restores through.
func toggle_aspect() -> void:
	set_widescreen(not widescreen)


func set_widescreen(on: bool) -> void:
	widescreen = on
	_display.apply_aspect()
	_update_aspect_button()
	show_osd_timed("16:9" if widescreen else "4:3", 1.5)
	NetworkManager.report_event(NetEvents.Event.EV_TV_ASPECT,
		{"tv": self, "on": widescreen})




func _update_aspect_button() -> void:
	if _aspect_btn == null:
		return
	var lbl := _aspect_btn.get_node_or_null("ButtonLabel") as Label3D
	if lbl:
		lbl.text = "16:9" if widescreen else "4:3"


func _update_stereo_button_color() -> void:
	if _stereo_btn:
		# Magenta = per-eye stereo; dimmer purple flavors for single-eye modes.
		match stereo_mode:
			StereoMode.BOTH: _stereo_btn.set_color(Color(1.0, 0.2, 1.0))
			StereoMode.LEFT_EYE: _stereo_btn.set_color(Color(0.55, 0.35, 0.75))
			StereoMode.RIGHT_EYE: _stereo_btn.set_color(Color(0.35, 0.35, 0.75))
	_update_stereo_button_glyph()




## Both eyes gets the 3D symbol; a single eye gets an eye leaning to the side it
## is showing, so the cap says which one without a word on it.
func _update_stereo_button_glyph() -> void:
	match stereo_mode:
		StereoMode.BOTH:
			TransportGlyphs.set_glyph(self, "StereoButton", "stereo", TransportGlyphs.TV_SIZE)
		StereoMode.LEFT_EYE:
			TransportGlyphs.set_glyph(self, "StereoButton", "eye", TransportGlyphs.TV_SIZE, -1.0)
		StereoMode.RIGHT_EYE:
			TransportGlyphs.set_glyph(self, "StereoButton", "eye", TransportGlyphs.TV_SIZE, 1.0)




## Where a stereo source's left and right come out, in that order. See tv_fit.gd;
## speaker_pair.gd and the spatial emitters call this by name.
##
## Answered BY MODE, which is what makes AUDIO OUTPUT a property of the set rather
## than of one machine: on TV SPEAKERS it is the set's own pair, and on STEREO OUT or
## SURROUND it is where the external FL and FR go, so a deck and the tuner, which do
## not decode, still come out of the speakers the set is switched to.
##
## The headphone jack comes before all of it: a lead in it to a pair of powered
## speakers cuts the set's own and sends the sound there, whatever AUDIO OUTPUT
## says, as plugging into a set's jack does.
func get_speaker_positions() -> PackedVector3Array:
	var phones := _panel.phones_sink()
	if phones != null:
		return phones.get_speaker_positions()
	if is_sound_external():
		return _fit.external_pair()
	return _fit.speaker_positions()


## True while the set sends its sound to external speakers. The set is then silent,
## and nothing should be aimed along its screen normal: sound leaving speakers
## scattered round a room does not leave the way the picture does.
func is_sound_external() -> bool:
	return audio_out != AudioOut.TV_SPEAKERS or _panel.phones_sink() != null


## The pair of powered speakers this set's headphone jack is cabled to, or null.
## The distance law's reference of what this set's sound plays through: its headphone jack's sink's own (a pair of
## headphones) or -1, the source's own. Read every frame by the machines and decks it shows.
func get_audio_unit_size() -> float:
	var phones := _panel.phones_sink()
	if phones != null and phones.has_method("get_audio_unit_size"):
		return float(phones.call("get_audio_unit_size"))
	return -1.0


func phones_sink() -> Node3D:
	return _panel.phones_sink()


## Called by the speakers on the headphone jack when their own knob moves: their
## level is the second volume in the chain, after the set's.
func on_line_out_level_changed() -> void:
	_audio.apply_volume()


## Whether any speaker output reaches a speaker. Without one, STEREO OUT and SURROUND
## are silent, as a real set switched to external speakers with none plugged in is.
##
## Through an amplifier, the amplifier's own: its speakers are the ones playing.
func has_cabled_speakers() -> bool:
	var amp := surround_decoder()
	if amp != null:
		return amp.has_cabled_speakers()
	return _fit.has_cabled_speakers()


## The surround amplifier this set's sound is going through, or null.
##
## STEREO OUT only, which is the set's line out: the front pair carries the plain
## stereo, and an amplifier on it decodes that as it would any other line source.
## On SURROUND the set decodes for itself and its FL and FR carry decoded fronts —
## an amplifier fed those passes them to its own front pair, which is what
## SpeakerRig already does with it, rather than decoding a decode.
func surround_decoder() -> Node3D:
	if audio_out != AudioOut.STEREO or _panel.phones_sink() != null:
		return null
	return _fit.decoder()


## World positions for the six decoded channels, FL, FR, C, LFE, SL, SR. A channel
## with no speaker of its own folds onto the speakers that are plugged in, never onto
## the set; get_surround_gains() carries the level that goes with each, 0 when there
## is nowhere to go.
##
## Through an amplifier these are the amplifier's: its six outputs are where the
## decode lands.
func get_surround_positions() -> PackedVector3Array:
	var amp := surround_decoder()
	if amp != null:
		return amp.get_surround_positions()
	return _fit.surround_positions()


func get_surround_gains() -> PackedFloat32Array:
	var amp := surround_decoder()
	if amp != null:
		return amp.get_surround_gains()
	return _fit.surround_gains()


## Which of the six speakers each channel lands on, same order: one index for a
## speaker, two for the phantom point between a pair, none when nothing is plugged
## in. The positions above say WHERE in the room; this says WHICH speaker, which is
## what a layout that is not this room's -- the one around a player's head, or the
## speakers wired to their PC -- has to be told.
func get_surround_targets() -> Array:
	var amp := surround_decoder()
	if amp != null:
		return amp.get_surround_targets()
	return _fit.surround_targets()


## Which way the picture faces. Sound leaves a set the same way it does, so
## anything giving these speakers a directivity aims them along this. Normalised,
## unlike the offsets above, because it is a direction rather than a distance.
func get_screen_normal() -> Vector3:
	return global_transform.basis.z.normalized()


## The set's own up, to go with get_screen_normal when a pose is wanted.
func get_screen_up() -> Vector3:
	return global_transform.basis.y.normalized()


# ── On-screen display ──────────────────────────────────────────────────────────
# The three names below stay on the set because the DVD and VCR call them on
# whatever they are cabled to without checking what it is, and speaker_pair.gd
# implements the same three to absorb that. See tv_osd.gd.

## Show a persistent OSD message (stays until replaced or hidden).
func show_osd(text: String) -> void:
	_osd.show_text(text)


## Show an OSD message that auto-hides after `seconds` (unless superseded).
func show_osd_timed(text: String, seconds: float) -> void:
	_osd.show_text_timed(text, seconds)


## Clear the OSD.
func hide_osd() -> void:
	_osd.clear()


# ── Back panel ─────────────────────────────────────────────────────────────────
# The seven names below stay on the set because a cabled device calls them on
# whatever it is joined to. rca_port.gd reaches on_av_topology_changed through
# has_method(), so the set has to answer it itself. See tv_panel.gd.

## Snaps a captive cable plug into one of this TV's video sockets (used by save/load
## and netplay to restore connections). Defaults to Composite 1, which is where a
## caller that has no opinion — and every save written before there were four — means.
func accept_plug_restore(plug: CablePlug, input: Source = Source.COMPOSITE_1) -> void:
	_panel.accept_plug_restore(plug, input)


## Drop whatever captive lead is in one input's video socket.
func release_input(input: Source = Source.COMPOSITE_1) -> void:
	_panel.release_input(input)


## The L and R sockets of one composite input, in that order.
func audio_ports(input: int) -> Array:
	return _panel.audio_ports(input)


## Which socket ANYWHERE on this set is holding `plug` — audio as well as video.
func socket_holding(plug: Node3D) -> XRToolsSnapZone:
	return _panel.socket_holding(plug)


## Which video socket is holding `plug`, or null.
func port_holding(plug: Node3D) -> XRToolsSnapZone:
	return _panel.port_holding(plug)


## Which INPUT is holding `plug`, for a host writing itself to a save file.
func input_holding(plug: Node3D) -> int:
	return _panel.input_holding(plug)


## Called by a deck that has worked out it is feeding this set through a composite
## lead.
func on_av_source_found(source: Node3D) -> void:
	_panel.source_found(source)


## Called by that deck when the last cord between the two is pulled.
func on_av_source_lost(source: Node3D) -> void:
	_panel.source_lost(source)


## A set is a sink for its inputs, and every routing decision there is the source's.
## But its speaker outputs make it a SOURCE, so it has its own wiring to re-read when
## a plug moves — which cabinet is on which channel.
func on_av_topology_changed(_links: Array) -> void:
	var phones_was := _panel.phones_sink()
	_panel.on_av_topology_changed()
	var phones_now := _panel.phones_sink()
	if phones_now != phones_was:
		# The speakers on the jack are this set's sink: they learn who to push their
		# knob at, and the machines on the set stop decoding surround, since the jack
		# is a stereo pair whatever AUDIO OUTPUT is on.
		if is_instance_valid(phones_was) and phones_was.has_method("on_av_source_lost"):
			phones_was.on_av_source_lost(self)
		if phones_now != null and phones_now.has_method("on_av_source_found"):
			phones_now.on_av_source_found(self)
		_audio.apply_audio_out()
		print("[RetroTV] %s: headphone jack -> %s" % [name,
			String(phones_now.name) if phones_now != null else "<none>, own speakers"])
	# A component input's color follows its Pb/Pr cords (TvSignal).
	_display.refresh_signal()
	# An amplifier cabled onto the front pair, or pulled off it, changes what every
	# machine on this set should be decoding.
	_audio.refresh_decoder()
	# Plugging the first speaker in, or pulling the last, is what lifts or brings
	# back the silence of STEREO OUT and SURROUND, and volume is not per-frame.
	_audio.apply_volume()


## Called by the amplifier this set feeds when its own state moved: its switch, its
## volume, or the speakers on its back. Each changes what the set pushes.
func on_decoder_changed() -> void:
	_audio.refresh_decoder()
	_audio.apply_volume()


## A machine whose sound has just moved onto this set, having already been a sink of
## its picture — see SystemAvPorts.apply_feed. The set was skipping it while its
## sound was elsewhere (TvAudio.carries_sound), so it is brought onto the set's
## level, speaker switch and decode now.
func on_audio_source_routed(_source: Node3D) -> void:
	_audio.apply_volume()
	_audio.apply_channel_mode()
	_audio.apply_audio_out()


# Remote-control entry points (TVRemote): identical to pressing the bezel
# buttons, so the volume label / power button color stay in sync.

func remote_power_toggle() -> void:
	# No power, no receiver: the remote's beam reaches nothing.
	if _power != null and not _power.is_live():
		print("[TV] %s: the remote's POWER reached a set with no power" % name)
		return
	_on_tv_toggle()


func remote_volume_up() -> void:
	_audio.on_volume_up()


func remote_volume_down() -> void:
	_audio.on_volume_down()


func remote_mute_toggle() -> void:
	_audio.on_mute_toggle()


func _log_press(button_name: StringName) -> void:
	print("[RetroTV] %s: pressed %s" % [name,
		_BUTTON_LOG_NAMES.get(String(button_name), String(button_name))])


func remote_source_cycle() -> void:
	cycle_source()


## Step the audio route, skipping a position that would sound the same as the one
## it is on — the same rule the bezel key follows, because it is the same call.
func remote_audio_out_cycle() -> void:
	_audio.on_audio_out_toggle()


func remote_channel_up() -> void:
	if _tv_enabled and current_source == Source.RF:
		_step_rf_dial(true)


func remote_channel_down() -> void:
	if _tv_enabled and current_source == Source.RF:
		_step_rf_dial(false)


## Whether the CH keys have anywhere to go: the aerial input is selected and its
## dial has more than one stop. It always has two — CH3 and CH4 — on a set with the
## socket at all, so in practice this is "is RF selected"; asked of the dial anyway
## so the remote greys its keys off the same list the keys step through.
func can_change_channel() -> bool:
	return current_source == Source.RF and rf_dial().size() > 1


# ── What the remote shows and does on a set (RemoteTarget) ────────────────────

## The set's cells on the remote's grid.
func remote_layout() -> Array:
	if _guide_open():
		# Start the grid cursor on the navigation ring when the guide opens.
		return [
			{"id": "up", "text": "↑", "col": 1, "row": 1},
			{"id": "left", "text": "←", "col": 0, "row": 2},
			{"id": "ok", "text": "OK", "col": 1, "row": 2},
			{"id": "right", "text": "→", "col": 2, "row": 2},
			{"id": "down", "text": "↓", "col": 1, "row": 3},
			{"id": "menu", "text": "EXIT GUIDE", "col": 0, "row": 4, "span": 3},
			{"id": "power", "glyph": "power", "col": 0, "row": 0, "span": 3},
		]
	var cells: Array = [
		{"id": "power", "glyph": "power", "col": 0, "row": 0, "span": 3},
		# SOURCE sits directly under power, the way it does on a real handset:
		# it is a whole-set control, not part of the volume cluster.
		{"id": "source", "glyph": "source", "col": 0, "row": 1, "span": 3},
		{"id": "vol_down", "glyph": "vol_down", "col": 0, "row": 2},
		{"id": "mute", "glyph": "mute", "col": 1, "row": 2},
		{"id": "vol_up", "glyph": "vol_up", "col": 2, "row": 2},
		# The channel keys are always on the handset and grey out when the set is not
		# on the tuner (remote_cell_enabled). They used to be ADDED only while the tuner
		# was selected, and the grid is rebuilt on a change of LAYOUT KEY alone — so
		# switching input with the remote still aimed at the same set left the keys
		# missing until you looked away and back.
		{"id": "menu", "text": "GUIDE", "col": 1, "row": 3},
		{"id": "ch_down", "glyph": "ch_down", "col": 0, "row": 3},
		{"id": "ch_up", "glyph": "ch_up", "col": 2, "row": 3},
		# The speaker switch always; 3D only while there is something 3D to switch,
		# which is how the set's own bezel key behaves. Both print the mode they are
		# IN (remote_cell_face), so the key reads as a state rather than a label.
		# Picture shape rides with them: also a state key, also always available.
		{"id": "audio_mode", "glyph": _remote_audio_glyph(), "col": 0, "row": 4},
	]
	if has_stereo_source():
		cells.append({"id": "stereo3d", "glyph": _remote_stereo_glyph(), "col": 1, "row": 4})
	cells.append({"id": "aspect", "text": _remote_aspect_text(), "col": 2, "row": 4})
	# Where the sound goes, on a row of its own. One FIXED glyph: which position it is
	# in is reported by the OSD and by the bezel cap's colour.
	cells.append({"id": "audio_out", "glyph": "audio_out", "col": 0, "row": 5})
	return cells


## The 3D key comes and goes with 3D content, which can start or stop while the
## remote stays aimed at the same set.
func remote_layout_key() -> Variant:
	if _guide_open():
		return "guide"
	return has_stereo_source()


## Where the remote aims on this set: its shell's IrReceiver window, in world space,
## or null (the cabinet's middle) on a cabinet that names none.
func remote_receiver() -> Variant:
	var s := shell()
	if s == null:
		return null
	var seat: Variant = s.ir_receiver_seat()
	if seat == null:
		return null
	return s.global_transform * (seat as Transform3D)


func _guide_open() -> bool:
	return _osd != null and _osd.guide != null and _osd.guide.visible


func _guide_key(id: String) -> void:
	if not is_on() or aerial() == null:
		_osd.close_guide()
		return
	var guide := _osd.guide
	if id == "menu":
		if guide.visible:
			_osd.close_guide()
			return
		guide.refresh(_aerial_channels(), maxi(0, rf_air_index))
		guide.show()
	elif not guide.visible:
		return
	elif id == "ok":
		if not _aerial_channels().is_empty():
			_osd.close_guide()
			set_channel_index(guide.selected)
		return
	else:
		match id:
			"up": guide.move_by(-1)
			"down": guide.move_by(1)
			"left": guide.move_by(-guide.PAGE_SIZE)
			"right": guide.move_by(guide.PAGE_SIZE)
	_osd.update_guide()


func remote_cell_enabled(id: String) -> bool:
	if id == "menu":
		return is_on() and aerial() != null
	if id == "ok":
		return _guide_open() and not _aerial_channels().is_empty()
	if id == "ch_up" or id == "ch_down":
		return can_change_channel()
	return true


## State keys print the mode they are IN, as the bezel caps do; power and mute are
## tinted while on.
func remote_cell_face(id: String) -> Dictionary:
	match id:
		"power":
			return {"tint": RemoteTarget.TINT_ON} if is_on() else {}
		"mute":
			return {"tint": RemoteTarget.TINT_ALERT} if is_muted() else {}
		"audio_mode":
			return {"glyph": _remote_audio_glyph(), "lean": _remote_side(audio_mode)}
		"stereo3d":
			return {"glyph": _remote_stereo_glyph(), "lean": _remote_side(stereo_mode)}
		"aspect":
			return {"text": _remote_aspect_text()}
	return {}


## Every face a state key can wear: toggling it changes what it says and not how
## big it says it ("4:3" alone fits at 22 and "16:9" at 17).
func remote_cell_faces(id: String) -> Array:
	match id:
		"audio_mode": return [{"glyph": "audio_stereo"}, {"glyph": "audio_mono"}]
		"stereo3d":   return [{"glyph": "stereo"}, {"glyph": "eye"}]
		"aspect":     return [{"text": "16:9"}, {"text": "4:3"}]
	return []


func remote_activate(id: String) -> void:
	# The same line the bezel prints, so a key pressed from across the room
	# shows up in the log beside one pressed on the set.
	print("[TVRemote] %s: pressed %s" % [name, id])
	match id:
		"menu", "up", "down", "left", "right", "ok": _guide_key(id)
		"power": remote_power_toggle()
		"vol_up": remote_volume_up()
		"vol_down": remote_volume_down()
		"mute": remote_mute_toggle()
		"audio_mode": set_audio_mode(next_audio_mode())
		# Not a modulo: the set skips a position that would sound identical to the
		# one it is on.
		"audio_out": remote_audio_out_cycle()
		"stereo3d": set_stereo_mode(next_stereo_mode())
		"aspect": toggle_aspect()
		"source": remote_source_cycle()
		"ch_up": remote_channel_up()
		"ch_down": remote_channel_down()
		_: print("[TVRemote] %s: %s is no key of a set's" % [name, id])


func _remote_audio_glyph() -> String:
	return "audio_stereo" if audio_mode == SpatialAudioEmitter.ChannelMode.STEREO else "audio_mono"


func _remote_stereo_glyph() -> String:
	return "stereo" if stereo_mode == StereoMode.BOTH else "eye"


## The shape the set is showing NOW, in the words its own bezel cap prints
## (_update_aspect_button): two picture-shape controls with different faces is one
## control too many to learn.
func _remote_aspect_text() -> String:
	return "16:9" if widescreen else "4:3"


## -1 leans left, +1 right, 0 centred — which channel, or which eye. Takes either
## switch: SpatialAudioEmitter.ChannelMode and StereoMode both put the left at 1 and
## the right at 2.
func _remote_side(mode: int) -> float:
	if mode == 1:
		return -1.0
	return 1.0 if mode == 2 else 0.0


# Bezel channel keys. Unlike the remote's — which only light once the aerial input
# is selected, because the SOURCE key is right beside them — these are moulded into
# the cabinet and are always there. A physical CH key that does nothing on the
# wrong input would just read as broken, so pressing one selects the aerial input
# first, exactly as a real set does.

func _on_channel_up() -> void:
	_select_tv_then(true)


func _on_channel_down() -> void:
	_select_tv_then(false)


func _select_tv_then(up: bool) -> void:
	if not _tv_enabled:
		return
	if current_source == Source.RF:
		_step_rf_dial(up)
		return
	# A cabinet with no coax hole has no channels to go to, and set_source would
	# answer by falling back to its first input — a CH key that changes the INPUT.
	if not _source_available(Source.RF):
		return
	# set_source comes back on whatever the dial was last standing on, so the press
	# that switched inputs is not also a channel step -- pressing CH+ from the
	# component input lands you on the aerial input, not one past where it was.
	set_source(Source.RF)


# ── The RF dial ───────────────────────────────────────────────────────────────
# One aerial socket, one dial. Two things can be on the far end of it — an RF
# switch putting a console on CH3 or CH4, and an Antenna bringing in whatever it
# receives — and with the aerial in the switch's ANT socket it is both at once. They
# are not two inputs: a real set has one tuner, and you find the console by going
# to channel 3.

## Every stop the CH keys can land on, in the order they step through them.
##
## {"kind": "rf", "ch": n} for each of RF_CHANNELS, which are always there, and
## {"kind": "air", "index": i} for each of the aerial's, i being an index into its
## list. Merged NUMERICALLY by TVLineup.number_key — 1, 2, 2.1, 3, 4, 4.1, 10.2 —
## the way the numbers on a real dial fall; a console channel sorts ahead of a
## broadcast one wearing the same number.
func rf_dial() -> Array[Dictionary]:
	var stops: Array[Dictionary] = []
	for ch: int in RF_CHANNELS:
		stops.append({"kind": "rf", "ch": ch, "key": float(ch) * 1000.0, "rank": 0})
	var air := _aerial_channels()
	for i in air.size():
		stops.append({"kind": "air", "index": i, "rank": 1,
			"key": TVLineup.number_key(str(air[i].get("number", "")))})
	stops.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["key"] != b["key"]:
			return a["key"] < b["key"]
		if a["rank"] != b["rank"]:
			return a["rank"] < b["rank"]
		return int(a.get("index", 0)) < int(b.get("index", 0)))
	return stops


## What the aerial receives, or nothing when there is no aerial. Asking is what
## makes a freshly seated one go and look — see Antenna.lineup.
func _aerial_channels() -> Array[Dictionary]:
	var antenna := aerial()
	if antenna == null:
		return [] as Array[Dictionary]
	return antenna.lineup().channels


## Where the dial is standing, as an index into `stops`.
func _dial_position(stops: Array[Dictionary]) -> int:
	var air := rf_air_index
	for i in stops.size():
		var stop := stops[i]
		if air >= 0:
			if stop["kind"] == "air" and int(stop["index"]) == air:
				return i
		elif stop["kind"] == "rf" and int(stop["ch"]) == rf_channel:
			return i
	return 0


func _step_rf_dial(up: bool) -> void:
	_pending_air_index = -1
	var stops := rf_dial()
	if stops.is_empty():
		return
	var n := stops.size()
	var stop := stops[(_dial_position(stops) + (1 if up else n - 1)) % n]
	if stop["kind"] == "air":
		_tune_air(int(stop["index"]))
	else:
		rf_channel = int(stop["ch"])
		_leave_air()
	_audio.apply_volume()
	show_osd_timed(_source_banner(), 2.0)
	_report_channel_state()


## Put the dial on one of the aerial's channels. With no aerial, or a list that has
## not arrived yet, the ask is remembered instead — see _pending_air_index.
func _tune_air(index: int) -> void:
	var air := _aerial_channels()
	if index < 0 or air.is_empty():
		_pending_air_index = index
		return
	_pending_air_index = -1
	_on_air = true
	_ensure_tuner().tune(clampi(index, 0, air.size() - 1))
	_sync_tuner()


## Bring the dial back to CH3/CH4: the tuner stops and the socket's host, if there
## is one, may have the glass again.
func _leave_air() -> void:
	_on_air = false
	_sync_tuner()


## The tuner plays exactly while the glass is its own.
func _sync_tuner() -> void:
	if _tuner != null:
		_tuner.set_active(_tv_enabled and showing_broadcast())


## The aerial on the far end of the coax socket arrived, left, or changed.
##
## Called by an Antenna when its connector moves — into this set, into or out of
## the ANT socket of a switch that is plugged into this set — and by this set's own
## socket, for a switch arriving with an aerial already in it.
func on_aerial_changed() -> void:
	var antenna := aerial()
	var lineup: TVLineup = antenna.lineup() if antenna != null else null
	if lineup != null and not lineup.channels_changed.is_connected(_on_air_channels_changed):
		lineup.channels_changed.connect(_on_air_channels_changed)
	if _tuner != null:
		_tuner.set_lineup(lineup)
	_on_air_channels_changed()


## The aerial's list moved: discovery answered, the panel refreshed it, or the
## aerial itself came or went.
func _on_air_channels_changed() -> void:
	var air := _aerial_channels()
	if _guide_open():
		if aerial() == null:
			_osd.close_guide()
		else:
			_osd.guide.refresh(air)
			_osd.update_guide()
	if _pending_air_index >= 0 and not air.is_empty():
		_tune_air(_pending_air_index)
	elif _on_air and rf_air_index < 0:
		# The channel under the dial is gone — the lead was pulled, or the list
		# emptied. Back to the switch's channel, which is snow or the console.
		_leave_air()
	if current_source != Source.RF:
		return
	_audio.apply_volume()
	show_osd_timed(_source_banner(), 2.0)


## Options-panel channel selection uses the same replicated state as the bezel
## and remote buttons instead of mutating the tuner behind ObjectSync's back.
## `index` is into the aerial's list, which is what its panel shows.
func set_channel_index(index: int) -> void:
	if current_source != Source.RF:
		set_source(Source.RF)
	_tune_air(index)
	_audio.apply_volume()
	show_osd_timed(_source_banner(), 2.0)
	_report_channel_state()


func _report_channel_state() -> void:
	NetworkManager.report_event(NetEvents.Event.EV_TV_CHANNEL, {
		"tv": self,
		"source": current_source,
		"rf": rf_channel,
		"index": rf_air_index,
	})


## Apply one explicit channel state. Sending the result rather than only UP/DOWN
## makes the operation self-healing if a peer joined with a stale dial.
##
## `index` is the broadcast channel, or -1 for "on CH3/CH4". It names a slot in the
## SENDER's list: every peer's aerial finds its own tuner, so two players on
## different networks agree that the set is on a broadcast channel and not on which.
func net_set_channel_state(source: Source, rf: int, index: int) -> void:
	set_source(source)
	rf_channel = rf if RF_CHANNELS.has(rf) else RF_DEFAULT_CHANNEL
	if current_source == Source.RF:
		if index >= 0:
			_tune_air(index)
		else:
			_pending_air_index = -1
			_leave_air()
	_audio.apply_volume()
	show_osd_timed(_source_banner(), 2.0)


# ── Input selection (SOURCE) ──────────────────────────────────────────────────

## Step to the next input, wrapping. The SOURCE key on the bezel and the remote.
##
## Composite inputs this cabinet has no sockets for are stepped straight past: the
## cycle is a tour of what you can actually plug something into, and stopping on an
## input with no socket would read as the key being broken.
func cycle_source() -> void:
	var order := available_sources()
	if order.is_empty():
		return
	var at := order.find(int(current_source))
	set_source(order[(at + 1) % order.size()] as Source)


## Every input this set can be on, in SOURCE's order (by id): the inputs it declares,
## and a deck built into it, which sits on a composite id with no socket of its own.
func available_sources() -> Array[int]:
	var out := _panel.input_ids()
	for i in COMPOSITE_INPUTS:
		if not out.has(i) and _panel.builtin_deck(i) != null:
			out.append(i)
	out.sort()
	return out


## Whether this cabinet can show a given input at all: whether it declares it, or has
## a deck built in on it. The retired TV input is on no cabinet — see Source.
func _source_available(source: int) -> bool:
	return _panel.has_input(source) or _panel.builtin_deck(source) != null


## The first input this cabinet has, for a set asked to show one it does not.
##
## Id order, so every set with a phono row lands on Composite 1, which is what it
## always did, and a computer monitor lands on the DE-15 that is its only socket. A
## cabinet with no input at all lands on Composite 1, the value every field holds.
func _first_available_source() -> Source:
	var order := available_sources()
	return (order[0] if not order.is_empty() else Source.COMPOSITE_1) as Source


## Select an input. Idempotent, so panels can call it freely.
func set_source(source: Source) -> void:
	# The retired tuner input. A save or a peer from before the aerial still says
	# it, and what it meant — "show me broadcast television" — now lives on RF.
	if source == Source.TV:
		source = Source.RF
	# An input this cabinet's layout has since moved (a 1702's rear was Composite 2 and
	# is LUMA/CHROMA now): a save or an older peer names it by its old number.
	if _panel != null:
		source = _panel.moved_input(source) as Source
	# A cabinet without the socket cannot show that input. Fall back to the first it
	# DOES have rather than to Composite 1 — that used to be safe because every
	# cabinet carried at least one phono input, and the computer monitor carries
	# none, so the old fallback sent it to an input that is not there.
	if not _source_available(source):
		source = _first_available_source()
	if source == current_source:
		return
	current_source = source

	# Nothing to hand over, and nothing to clear first: the set reads the new
	# input's picture on the next frame, or paints its own no-signal. What stood
	# here blanked the glass BEFORE the incoming host could take it, because a host
	# installed its material once and anything painted afterwards was the last word
	# — "switch to the input the console is on and the picture disappears, until you
	# pull its plug and put it back in the same socket".

	# A jack this input shares with another (a 1084S's CVBS, LUMA at LCA) feeds this one
	# now, and what is cabled to it is filed here.
	_panel.select_shared(current_source)
	# Sound still has to be told: only the picture is pulled. Without this the input
	# you just left goes on being heard.
	_audio.apply_volume()
	# And what the new input's cable does to the picture (TvSignal).
	_display.refresh_signal()

	# The dial keeps its place while another input is showing, so coming back to RF
	# comes back to the channel that was on; the tuner only plays while it is.
	_sync_tuner()

	show_osd_timed(_source_banner(), 2.0)
	NetworkManager.report_event(NetEvents.Event.EV_TV_SOURCE,
		{"tv": self, "source": current_source})


func _source_banner() -> String:
	if showing_broadcast():
		var banner := _tuner.status_banner()
		if not banner.is_empty():
			# A fault is already a sentence ("NO SIGNAL / KXYZ"); a channel is a number
			# and wants the same "CH" the switch's two get.
			if not _tuner.error_text().is_empty():
				return "RF  %s" % banner
			return "RF  CH %s" % banner
	if current_source == Source.RF:
		# The channel is half the state on this input, so it belongs in the banner —
		# and NO SIGNAL is the difference between "nothing is plugged in" and "you
		# are on the wrong one of two channels", which the static alone cannot say.
		return "RF  CH %d%s" % [rf_channel, "" if _panel.rf_tuned() else "  NO SIGNAL"]
	return source_name(current_source)


## What SOURCE calls an input on THIS set: the deck's own name for an input a
## built-in deck is on ("VCR", "DVD"), TvInputKinds.osd_name for every other.
func source_name(source: int) -> String:
	var deck_label := _decks.label_for(source) if _decks != null else ""
	if not deck_label.is_empty():
		return deck_label
	return _panel.osd_name(source) if _panel != null else TvInputKinds.osd_name(source)


## A socket name a save or an older peer gives that this set has moved, or "" (TvPanel).
func moved_socket(socket_name: String) -> String:
	return _panel.moved_socket(socket_name) if _panel != null else ""


## Which input a machine's picture (or failing that, its sound) arrives on, or -1.
## Read by the machine's own menu, which says which input of which set it is on.
func input_for_device(dev: Node3D) -> int:
	return _panel._input_for_device(dev)


## What is plugged into an input, in words, or "" for nothing. The menu prints it
## beside each input's name, which is the one place a player can see every input's
## lead at once without walking round the back of the set.
##
## A deck built into the cabinet is already named by source_name ("VCR"), so it
## says where it is rather than its name a second time. The aerial input names the
## Antenna as well as any console on it, because both can be on that one hole
## through an RF switch, and says NO SIGNAL when the console's channel switch is on
## the other channel — the reason a lead that is plainly in shows nothing.
func input_device_label(source: int) -> String:
	if _panel.builtin_deck(source) != null:
		return "Built in"
	var parts: PackedStringArray = []
	if source == Source.RF and _panel.aerial() != null:
		parts.append("Antenna")
	var host := _panel.host_on(source)
	if host != null:
		parts.append(_device_name(host))
	var text := " + ".join(parts)
	if source == Source.RF and host != null and not _panel.rf_tuned():
		text += " (NO SIGNAL)"
	return text


## A host's name as the player knows it. A console carries its own (the nameplate,
## with whatever is bolted to it); the decks are named by kind.
static func _device_name(host: Node3D) -> String:
	if host is RetroSystem:
		return (host as RetroSystem).display_name_for_toast()
	if host is VCRPlayer:
		return "VCR"
	if host is DVDPlayer:
		return "DVD player"
	if host.has_method("display_name"):
		return str(host.call("display_name"))
	return String(host.name).capitalize()


## Everything the set's menu shows on its Controls tab, in one Dictionary: the menu
## is fed this and asks the set to change things through the same calls as its bezel
## caps and the remote. Compared whole by the panel to notice a change made anywhere
## else (a cap, the remote, a peer, a lead), so it holds values, never nodes.
func menu_state() -> Dictionary:
	var inputs: Array = []
	for i: int in available_sources():
		inputs.append({"source": i, "name": source_name(i),
			"device": input_device_label(i),
			"wiring": Array(_panel.miswired(i))})
	return {
		"on": _tv_enabled,
		"volume": _audio.volume(),
		"muted": _audio.is_muted(),
		"source": current_source,
		"inputs": inputs,
		"can_change_channel": can_change_channel(),
		"channel_text": _source_banner() if current_source == Source.RF else "",
		"widescreen": widescreen,
		"has_stereo": has_stereo_source(),
		"stereo_mode": stereo_mode,
		"audio_mode": audio_mode,
		"audio_out": audio_out,
		"audio_out_options": Array(_audio.audio_out_options()),
		"crt": crt_enabled,
	}


## POWER to a position rather than a press, for the menu's switch. A no-op when the
## set is already there, so a switch that is re-populated cannot toggle it.
func set_power(on: bool) -> void:
	if on != _tv_enabled:
		_on_tv_toggle()


## The tuner is built on first use — a set that never leaves COMPONENT should not
## pay for a VlcPlayer instance. What it can tune is the aerial's, handed over here
## and again whenever the aerial changes (on_aerial_changed).
func _ensure_tuner() -> TVTuner:
	if _tuner == null:
		_tuner = TVTuner.new()
		_tuner.name = "TVTuner"
		_tuner.status_changed.connect(_on_tuner_status)
		# The tuner re-emits the aerial's channels_changed once it has followed the
		# station to its new slot (or lost it). The set listens to the aerial as
		# well, for a channel asked for before any tuner exists, but signals call in
		# connection order and that one can land while the tuner's index is stale.
		_tuner.channels_changed.connect(_on_air_channels_changed)
		add_child(_tuner)
		_tuner.set_volume(_audio.tuner_volume())
		_tuner.set_channel_mode(audio_mode)
	if _tuner.lineup() == null:
		var antenna := aerial()
		if antenna != null:
			_tuner.set_lineup(antenna.lineup())
	return _tuner


func _on_tuner_status(banner: String) -> void:
	if not showing_broadcast():
		return
	if banner.is_empty():
		hide_osd()
	elif _tuner and not _tuner.error_text().is_empty():
		# A fault stays up: it is the only explanation for what is on the glass.
		show_osd(banner)
	else:
		show_osd_timed(banner, 3.0)


## The tuner, built if this is the first ask -- which is why it is not called
## get_: it can spin up a VlcPlayer. has_channels() is the question to ask when
## you only want to know.
func ensure_tuner() -> TVTuner:
	return _ensure_tuner()


## Whether an aerial reaches this set AND has a channel list — without building a
## tuner, and without being the reason an aerial goes looking for one.
func has_channels() -> bool:
	var antenna := aerial()
	if antenna == null:
		return false
	var lineup := antenna.lineup_if_built()
	return lineup != null and not lineup.channels.is_empty()


func get_source() -> Source:
	return current_source


## Complete user-facing control state for save files and netplay snapshots.
func get_control_state() -> Dictionary:
	return {
		"enabled": _tv_enabled,
		"volume": _audio.volume(),
		"muted": _audio.is_muted(),
		"widescreen": widescreen,
		"source": current_source,
		"rf_channel": rf_channel,
		# The broadcast channel the dial is on, or -1 for CH3/CH4. The key predates
		# the aerial, when it was the built-in tuner's index; it means the same thing.
		"channel_index": rf_air_index,
		"audio_mode": audio_mode,
		"audio_out": audio_out,
	}


## Restore after the TV is in the tree, so buttons, materials, audio routes and
## the optional tuner all receive the state rather than only its backing fields.
func restore_control_state(state: Dictionary) -> void:
	_audio.restore(float(state.get("volume", _audio.volume())),
		bool(state.get("muted", _audio.is_muted())))
	_tv_enabled = bool(state.get("enabled", _tv_enabled))
	MainsPower.changed(get_tree() if is_inside_tree() else null)
	widescreen = bool(state.get("widescreen", widescreen))
	audio_mode = clamp_channel_mode(int(state.get("audio_mode", audio_mode)))
	# Onto a position this cabinet has: a save made on a set with all six outputs
	# can come back on one with two.
	audio_out = _audio.nearest_audio_out(clampi(int(state.get("audio_out", audio_out)), 0,
		AUDIO_OUT_NAMES.size() - 1))
	rf_channel = int(state.get("rf_channel", rf_channel))
	if not RF_CHANNELS.has(rf_channel):
		rf_channel = RF_DEFAULT_CHANNEL
	var saved_source := int(state.get("source", current_source))
	set_source(saved_source)
	# A broadcast channel cannot be tuned yet: the aerial is a separate object whose
	# plug is seated in the restore's SECOND pass, after this. Remember it, and
	# on_aerial_changed tunes it when the lead lands. A save from before the aerial
	# says Source.TV here, and with no aerial in that room the ask simply waits —
	# the set comes back on RF showing snow until one is plugged in.
	var index := int(state.get("channel_index", -1))
	_on_air = false
	_pending_air_index = -1
	if index >= 0 and (saved_source == Source.TV or saved_source == Source.RF):
		_tune_air(index)
	_tv_toggle_btn.set_color(Color(0.0, 1.0, 0.0) if _tv_enabled
		else Color(1.0, 0.1, 0.1))
	_audio.update_mute_button()
	_audio.update_mode_button()
	_audio.apply_audio_out()
	_audio.update_audio_out_button()
	_update_aspect_button()
	_display.apply_aspect()
	_sync_tuner()
	_audio.apply_channel_mode()
	_audio.apply_volume()


# ── Options panel / display scale ────────────────────────────────────────────────

## Toggle the floating TV settings panel. Called by SpawnMenuController when the
## menu button is pressed while pointing at this TV (mirrors PDFBook/VCRPlayer).
func toggle_options_ui(camera: Node3D) -> void:
	if _options_panel == null:
		return
	if _options_panel.visible:
		_options_panel.hide_panel()
	else:
		_options_panel.show_for(self, camera)


## Current display scale (1.0 = default). Read by the TV options panel.
func get_scale_factor() -> float:
	return scale_factor




## Set the TV's uniform display scale, clamped to [MIN_SCALE, MAX_SCALE].
##
## The clamp is the whole of this set's contribution; what a size CHANGE then
## costs the room — pinning the base, carrying whatever was standing on top,
## parking a set jammed against a wall — lives in TvResize.
## A CRT's weight per cubic metre of its cabinet's box (a Commodore 1084S is about 11.5 kg
## in 36 x 33 x 38 cm; a 20-inch set about 14 kg), and the range a set may weigh: the
## body used to keep Godot's 1 kg whatever its size (architecture.md "Loose objects").
const CRT_DENSITY := 230.0
const MASS_MIN := 2.0
const MASS_MAX := 80.0


## The set's real mass: its collision box (every piece, TvResize.body_box) at its size,
## grown as the cube of scale_factor. Re-asked on a resize and once the cabinet is worn.
func update_mass() -> void:
	if _resize == null:
		return
	var box := _resize.body_box()
	var volume := box.size.x * box.size.y * box.size.z * pow(scale_factor, 3.0)
	var kg := clampf(volume * CRT_DENSITY, MASS_MIN, MASS_MAX)
	if absf(kg - mass) < 0.01:
		return
	mass = kg
	print("[TV] %s: weighs %.1f kg (%s mm at %.2fx)" % [name, kg,
		(box.size * 1000.0).snapped(Vector3.ONE), scale_factor])


func set_tv_scale(factor: float) -> void:
	scale_factor = clampf(factor, MIN_SCALE, MAX_SCALE)
	_resize.apply()
	update_mass()
	if _ambilight:
		_ambilight.configure_screen(_screen_size_m * scale_factor, scale_factor)


func _on_tv_grabbed(_pickable: Node3D, _by: Node3D) -> void:
	# Picking the set up ends the park. XRToolsPickable has already snapshotted
	# freeze into restore_freeze by the time `grabbed` fires and its release_mode is
	# ORIGINAL, so it would restore OUR freeze on release and leave the set hanging
	# wherever it was let go — correct the snapshot, not just the flag.
	if _resize.clear_park():
		restore_freeze = false
	# The grab driver is created during the grab; stop it copying scale so the
	# TV keeps its size while held (deferred so the driver exists first).
	call_deferred("_lock_grab_scale")


func _lock_grab_scale() -> void:
	if _grab_driver != null and "update_scale" in _grab_driver:
		_grab_driver.update_scale = false


func _on_tv_dropped(_pickable: Node3D) -> void:
	# Safety net: reassert our scale in case the release disturbed it.
	_resize.apply()


## True when audio is muted (used by the remote's MUTE cell tint).
func is_muted() -> bool:
	return _audio.is_muted()


## Current loudness, 0.0-1.0. Owned by TvAudio; read here for the OSD and saves.
func volume() -> float:
	return _audio.volume()


## Cycle the speaker switch. Stays on the set because object_sync replays it by
## name on a peer and the remote's own key calls it. See tv_audio.gd.
## Takes an int because the wire and the options panel hand one over; it is a
## SpatialAudioEmitter.ChannelMode value, clamped here.
func set_audio_mode(mode: int) -> void:
	_audio.set_mode(clamp_channel_mode(mode))


## An int off the disk, the wire or a menu, onto the speaker switch's three positions.
static func clamp_channel_mode(mode: int) -> SpatialAudioEmitter.ChannelMode:
	return clampi(mode, SpatialAudioEmitter.ChannelMode.STEREO,
		SpatialAudioEmitter.ChannelMode.MONO_RIGHT) as SpatialAudioEmitter.ChannelMode


## The speaker switch's next position, STEREO → MONO_LEFT → MONO_RIGHT → STEREO.
## The bezel key and the remote's both step through here.
func next_audio_mode() -> SpatialAudioEmitter.ChannelMode:
	return ((audio_mode + 1) % SpatialAudioEmitter.ChannelMode.size()) 		as SpatialAudioEmitter.ChannelMode


## Choose where the sound goes. On the set rather than on TvAudio for the same
## reason: object_sync replays it by name on a peer, and the remote calls it.
func set_audio_out(mode: int) -> void:
	_audio.set_audio_out(mode)


# _apply_screen_enable is gone with the push. Telling every host whether it was
# the one showing — in two passes, in an order that mattered, latched on the host's
# side so a machine that was off still heard it — was the whole cost of hosts
# painting. The set reads the selected input's picture, or paints its own blank.


## Which socket input is selected, or -1 while the tuner is showing.
##
## RF is past the composite block but it is still an input with a host on it, and a
## bound of COMPOSITE_INPUTS would hide that host from _selected_system — which is
## what owns the volume keys and the power button. It stops being one while the dial
## is on a broadcast channel: the console is still on the wire, on CH3, and the set
## is not watching it.
func selected_input() -> int:
	return -1 if showing_broadcast() else current_source





## The connected console's channel switch moved. Repaint, because the same switch
## position decides whether there is a picture at all and this is the only thing
## that tells the set it changed.
func on_rf_channel_changed() -> void:
	if current_source != Source.RF:
		return
	_audio.apply_volume()
	show_osd_timed(_source_banner(), 2.0)






func _on_tv_toggle() -> void:
	_tv_enabled = not _tv_enabled
	_tv_toggle_btn.set_color(Color(0.0, 1.0, 0.0) if _tv_enabled else Color(1.0, 0.1, 0.1))
	if _tv_enabled and not is_on():
		# The switch is in, and nothing happens: the set has no power (its cord).
		print("[TV] %s: switched on with no power -- %s" % [name, _power.why_not() if _power != null else "?"])
	elif _tv_enabled:
		_display.play_power_on_anim()
		# Coming back on while muted keeps the sticky MUTE indicator, otherwise
		# show the usual POWER flash.
		if _audio.is_muted():
			show_osd("MUTE")
		else:
			show_osd_timed("POWER", 3.0)
	else:
		_display.stop_power_on_anim()
		hide_osd()
		_osd.clear_volume()
	# Powering back on must not un-mute a composite input while the set is showing
	# the tuner (or another input) -- it would start repainting the screen underneath.
	_sync_tuner()
	_audio.apply_volume()
	NetworkManager.report_event(NetEvents.Event.EV_TV_POWER, {"tv": self})
	# A machine can run off the set (an Amstrad monitor's 5 V).
	MainsPower.changed(get_tree() if is_inside_tree() else null)


## Ignore-gravity: the device floats where it is put instead of falling. Restored
## from a save through this flag, which FloatLock reads once at _ready.
var ignore_gravity: bool = false
var _float_lock: FloatLock = null


func get_ignore_gravity() -> bool:
	return _float_lock != null and _float_lock.enabled


func set_ignore_gravity(on: bool) -> void:
	ignore_gravity = on
	if _float_lock != null:
		_float_lock.set_enabled(on)


# ── The glass ──────────────────────────────────────────────────────────────────
# The names below stay on the set because they are its public face: the options
# panel and scene_persistence drive the CRT sliders, and the C++ video handler and
# both decks ask for the screen and the paint guard. See tv_display.gd.

## Returns the screen MeshInstance3D so Libretro can render onto it.
func get_screen_mesh() -> MeshInstance3D:
	return _display.get_screen_mesh()


## Whether `who` is allowed to put a material on the glass right now.
func can_paint(who: Object) -> bool:
	return _display.can_paint(who)


## Take the glass, if the guard allows it.
func paint_screen(who: Object, mat: Material) -> bool:
	return _display.paint_screen(who, mat)


## Give the glass back. Only the current owner may.
func release_screen(who: Object) -> void:
	_display.release_screen(who)


## One CRT authoring value.
func set_crt_param(pname: String, value: Variant) -> void:
	_display.set_crt_param(pname, value)


## Every CRT authoring value, for the options panel and the save file.
func get_crt_params() -> Dictionary:
	return _display.get_crt_params()


func set_crt_params(values: Dictionary) -> void:
	_display.set_crt_params(values)


## Initial cabinet tuning; restored values and player edits always win.
func set_crt_defaults(values: Dictionary) -> void:
	_display.set_crt_defaults(values)


## True when the showing source is handing over a side-by-side stereo frame.
func has_stereo_source() -> bool:
	return _display.has_stereo_source()
