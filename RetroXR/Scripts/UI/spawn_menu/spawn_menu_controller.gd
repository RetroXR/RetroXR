## SpawnMenuController — manages the VR spawn panel.
## Attach as a Node3D in the scene (child of Root).
## Child "SpawnMenuViewport" must be an XRToolsViewport2DIn3D instance
## with "scene" set to spawn_menu.tscn.
##
## Toggle with the left stick click, or a Steam Frame's View button.
extends Node3D

const SYSTEM_SCENE          := preload("res://Scenes/Objects/system.tscn")
const EXPANSION_SCENE       := preload("res://Scenes/Objects/expansion.tscn")
const TV_SCENE              := preload("res://Scenes/Objects/tv.tscn")
const CART_SCENE            := preload("res://Scenes/Objects/media/cartridge.tscn")
const DISC_SCENE            := preload("res://Scenes/Objects/media/disc.tscn")
const UMD_DISC_SCENE        := preload("res://Scenes/Objects/media/umd_disc.tscn")
const V_DISC_SCENE          := preload("res://Scenes/Objects/media/v_disc.tscn")
const BOOK_SCENE            := preload("res://Scenes/Objects/media/pdf_book.tscn")
const GAME_CASE_SCENE       := preload("res://Scenes/Objects/media/game_case.tscn")
const POSTER_SCENE := preload("res://Scenes/Objects/media/poster.tscn")
const FIGURE_SCENE := preload("res://Scenes/Objects/media/toy_figure.tscn")
const RETRO_CONTROLLER_SCENE := preload("res://Scenes/Objects/controllers/retro_controller.tscn")
# Stand-in Virtual Boy pad: carries the console POWER switch, like the real one.
const VB_CONTROLLER_SCENE   := preload("res://Scenes/Objects/controllers/vb/vb_controller.tscn")
# The NES pad: wears the console's own connector on its cable (plug_mesh_path).
const NES_CONTROLLER_SCENE  := preload("res://Scenes/Objects/controllers/nes/nes_controller.tscn")
const A2600_JOYSTICK_SCENE  := preload("res://Scenes/Objects/controllers/atari/atari_2600_cx40.tscn")
const A2600_PADDLES_SCENE   := preload("res://Scenes/Objects/controllers/atari/atari_2600_cx30.tscn")
const PS1_CONTROLLER_SCENE  := preload("res://Scenes/Objects/controllers/playstation/ps1_controller.tscn")
const PS1_DUALSHOCK_SCENE   := preload("res://Scenes/Objects/controllers/playstation/ps1_dualshock.tscn")
const RETRO_MOUSE_SCENE     := preload("res://Scenes/Objects/peripherals/retro_mouse.tscn")
# The Super NES Mouse: its own shell and connector, and it fits only a SNES.
const SNES_MOUSE_SCENE      := preload("res://Scenes/Objects/peripherals/snes_mouse.tscn")
const N64_MOUSE_SCENE       := preload("res://Scenes/Objects/peripherals/n64_mouse.tscn")
const C1351_MOUSE_SCENE     := preload("res://Scenes/Objects/peripherals/c1351_mouse.tscn")
const AMIGA500_MOUSE_SCENE  := preload("res://Scenes/Objects/peripherals/amiga500_mouse.tscn")
const AMIGA1000_MOUSE_SCENE := preload("res://Scenes/Objects/peripherals/amiga1000_mouse.tscn")
const ATARI_ST_MOUSE_SCENE  := preload("res://Scenes/Objects/peripherals/atari_st_mouse.tscn")
const MSX_MOUSE_SCENE       := preload("res://Scenes/Objects/peripherals/msx_mouse.tscn")
const PC98_MOUSE_SCENE      := preload("res://Scenes/Objects/peripherals/pc98_mouse.tscn")
const CONSOLE_KEYBOARD_SCENE := preload("res://Scenes/Objects/peripherals/console_keyboard.tscn")
const SEGA_ACTIVATOR_SCENE := preload("res://Scenes/Objects/controllers/sega_activator.tscn")
const CONSOLE_TAP_SCENE := preload("res://Scenes/Objects/controllers/console_tap.tscn")
const MARACAS_SCENE := preload("res://Scenes/Objects/controllers/dreamcast_maracas.tscn")
const CONSOLE_MOUSE_SCENE   := preload("res://Scenes/Objects/peripherals/console_mouse.tscn")
const FMTOWNS_MOUSE_SCENE   := preload("res://Scenes/Objects/peripherals/fmtowns_mouse.tscn")
const DUALSHOCK4_SCENE      := preload("res://Scenes/Objects/controllers/playstation/dualshock4.tscn")
const FMTOWNS_PAD_SCENE     := preload("res://Scenes/Objects/controllers/fujitsu/fmtowns_pad.tscn")
const X68000_MOUSE_SCENE    := preload("res://Scenes/Objects/peripherals/x68000_mouse.tscn")
const SONY_JS55_SCENE       := preload("res://Scenes/Objects/controllers/sony/sony_js55.tscn")
const AMSOFT_JY2_SCENE      := preload("res://Scenes/Objects/controllers/amstrad/amsoft_jy2.tscn")
const HYPERSCAN_PAD_SCENE   := preload("res://Scenes/Objects/controllers/mattel/hyperscan_controller.tscn")
const SUPER_ACAN_PAD_SCENE  := preload("res://Scenes/Objects/controllers/funtech/super_acan_controller.tscn")
const LOOPY_PAD_SCENE       := preload("res://Scenes/Objects/controllers/casio/loopy_controller.tscn")
const VFLASH_PAD_SCENE      := preload("res://Scenes/Objects/controllers/vtech/vflash_controller.tscn")
const GAMETANK_PAD_SCENE    := preload("res://Scenes/Objects/controllers/clydeware/gametank_controller.tscn")
## The CD-i's controllers and mice, by spawn token.
const CDI_SCENES := {
	"cdi_touchpad": preload("res://Scenes/Objects/controllers/philips/cdi_touchpad.tscn"),
	"cdi_paddle": preload("res://Scenes/Objects/controllers/philips/cdi_paddle.tscn"),
	"cdi_gamepad": preload("res://Scenes/Objects/controllers/philips/cdi_gamepad.tscn"),
	"cdi_commander": preload("res://Scenes/Objects/controllers/philips/cdi_commander.tscn"),
	"cdi_thumbstick": preload("res://Scenes/Objects/controllers/philips/cdi_thumbstick.tscn"),
	"cdi_mouse": preload("res://Scenes/Objects/peripherals/cdi_mouse.tscn"),
	"cdi_sony_mouse": preload("res://Scenes/Objects/peripherals/cdi_sony_mouse.tscn"),
	"cdi_trackball": preload("res://Scenes/Objects/peripherals/cdi_trackball.tscn"),
	"cdi_roller": preload("res://Scenes/Objects/peripherals/cdi_roller.tscn"),
}
const VECTREX_PANEL_SCENE   := preload("res://Scenes/Objects/controllers/gce/vectrex_control_panel.tscn")
const VECTREX_PEN_SCENE     := preload("res://Scenes/Objects/peripherals/vectrex/vectrex_light_pen.tscn")
const VECTREX_IMAGER_SCENE  := preload("res://Scenes/Objects/peripherals/vectrex/vectrex_imager.tscn")
const RETRO_MULTITAP_SCENE  := preload("res://Scenes/Objects/controllers/retro_multitap.tscn")
# The two four-player adapters, offered on the NES's and the Famicom's cards.
const NES_FOUR_SCORE_SCENE  := preload("res://Scenes/Objects/controllers/nes/nes_four_score.tscn")
const FAMICOM_FOUR_PLAYERS_SCENE := preload("res://Scenes/Objects/controllers/famicom/famicom_four_players_adaptor.tscn")
const NES_SATELLITE_SCENE   := preload("res://Scenes/Objects/controllers/nes/nes_satellite.tscn")
const NES_SATELLITE_RX_SCENE := preload("res://Scenes/Objects/controllers/nes/nes_satellite_receiver.tscn")
const PS_MULTITAP_SCENE     := preload("res://Scenes/Objects/controllers/playstation/ps_multitap.tscn")
const PS2_MULTITAP_SCENE    := preload("res://Scenes/Objects/controllers/playstation/ps2_multitap.tscn")
# A wireless receiver for one real gamepad — plugged into a port instead of held.
const PAD_RECEIVER_SCENE    := preload("res://Scenes/Objects/controllers/pad_receiver.tscn")
const CONSOLE_STAND_SCENE   := preload("res://Scenes/Objects/stands/console_stand.tscn")
const PC_PART_SCENE         := preload("res://Scenes/Objects/pc/pc_part.tscn")
# The same dongle for the real keyboard and mouse. VR only — see spawn_view.
const KEYBOARD_RECEIVER_SCENE := preload("res://Scenes/Objects/controllers/keyboard_receiver.tscn")
const MOUSE_RECEIVER_SCENE    := preload("res://Scenes/Objects/controllers/mouse_receiver.tscn")
const LIGHT_GUN_SCENE       := preload("res://Scenes/Objects/peripherals/light_gun.tscn")
const N64_PAD_SCENE         := preload("res://Scenes/Objects/controllers/n64/n64_controller.tscn")
const DK_BONGOS_SCENE       := preload("res://Scenes/Objects/controllers/gamecube/dk_bongos.tscn")
# The pak shelf spawns a Controller Pak beside the memory cards, so this one
# scene is reached by _card_scene_for. The other two paks need no const here:
# they are rows in ScenePersistence.PLAIN_SCENES and spawn from that table.
const CONTROLLER_PAK_SCENE  := preload("res://Scenes/Objects/controllers/n64/controller_pak.tscn")
const MEMCARD_SCENE         := preload("res://Scenes/Objects/media/memory_card.tscn")
const GC_MEMCARD_SCENE      := preload("res://Scenes/Objects/media/gc_memory_card.tscn")
const PS2_MEMCARD_SCENE     := preload("res://Scenes/Objects/media/ps2_memory_card.tscn")
const VMU_SCENE             := preload("res://Scenes/Objects/controllers/dreamcast/vmu_card.tscn")
const XBOX_MU_SCENE         := preload("res://Scenes/Objects/controllers/xbox/xbox_mu.tscn")
const TAPE_SCENE            := preload("res://Scenes/Objects/media/vcr_tape.tscn")
const DVD_DISC_SCENE        := preload("res://Scenes/Objects/media/dvd_disc.tscn")
const AUDIO_DISC_SCENE      := preload("res://Scenes/Objects/media/audio_disc.tscn")
const AUDIO_CASSETTE_SCENE  := preload("res://Scenes/Objects/media/audio_cassette.tscn")
const VINYL_RECORD_SCENE    := preload("res://Scenes/Objects/media/vinyl_record.tscn")

@onready var _viewport_node: XRToolsViewport2DIn3D = $SpawnMenuViewport

## Action name waiting for a key/mouse press during desktop rebinding ("" = none).
var _rebinding_action: String = ""

## RetroPad target waiting for a joypad press during GAME CONTROLLER rebinding ("" = none).
var _pad_rebinding_target: String = ""

## Set to true by VRInputMapper while a system is being controlled, so the
## spawn menu toggle doesn't fire during gameplay.
var disabled: bool = false: set = _set_disabled

func _set_disabled(value: bool) -> void:
	# A held thing says so again on every change of its hands. Saying it twice must not
	# close a menu that View was held to open over it (_tick_view_button).
	if disabled and value:
		return
	disabled = value
	_apply_menu_locomotion_blocks(false, false)
	if disabled:
		_hide_menu()

var _camera:      XRCamera3D    = null
var _left_ctrl:   XRController3D = null
var _right_ctrl:  XRController3D = null
var _desktop_pointer: XRToolsDesktopFunctionPointer = null
var _menu_connected := false
var _connect_retry_count: int = 0

# Scroll state — driven by whichever stick whose controller points at the menu
var _smoothed_scroll_y: float = 0.0
## The Field of View slider's value (OPTIONS); the camera shows it divided by the zoom.
var _fov_base := 75.0  # AppPrefs.desktop_fov, applied in _deferred_setup

## How far in front of the camera the menu stands, before any zoom.
const MENU_DISTANCE := 0.9
## What is left between a menu pushed out by the zoom and the wall behind it.
const MENU_WALL_GAP := 0.2
## The room's own walls and furniture: layer 1, "World".
const MENU_WORLD_MASK := 1
## What a seated player's menu keeps clear of as well: the pickables (a cabinet is one) and the pointable boxes.
const MENU_SEATED_MASK := 4 | (1 << 20)
## How near a seated player's menu may come to them, metres.
const MENU_SEATED_MIN := 0.45

const _SCROLL_SPEED    := 700.0   # pixels per second at full tilt
const _SCROLL_DEADZONE := 0.25    # stick Y dead zone (0..1)
const _SCROLL_MIN_PX   := 1.5     # discard sub-pixel nudges
const _SMOOTH_FACTOR   := 4.0     # low-pass weight; lower = smoother

# Grab constants
const _GRIP_THRESHOLD := 0.3
const _DEPTH_SPEED    := 0.8    # m/s at full stick
const _DEPTH_MIN      := 0.3    # min distance from camera
const _DEPTH_MAX      := 2.5    # max distance from camera
const _RESIZE_SPEED   := 0.4    # screen_size m/s at full stick
const _SIZE_MIN       := Vector2(0.55, 0.45)   # half the shipped 1.1 x 0.9
const _SIZE_MAX       := Vector2(2.2, 1.8)     # double it

# Grab state
var _grab_active: bool = false
var _grab_ctrl: XRController3D = null
var _grab_distance: float = 0.0  # distance along pointer ray
## Each hand's grip last frame (controller -> held): the menu is taken on a press, never by a grip held from before.
var _grip_was: Dictionary = {}

## The "press this for the menu" popup. Lives on the player — by the left hand
## in VR, in the corner of the view on desktop — not on any spawned object.
## One instance, so its use count accumulates instead of resetting per spawn.
var _menu_hint: HeldHint = null
## Seconds after setup before it opens, so it lands on a settled room and a
## tracked hand rather than during the fade-in.
const STARTUP_HINT_DELAY := 2.0
## The first-time welcome page while it is up (WelcomePanel), else null.
var _welcome: WelcomePanel = null
## Whether this launch has decided about the welcome page: once per process,
## however many rooms follow.
var _welcome_offered := false
## The startup "Menu" hint came due while the welcome page was pending or up, and
## waits for it: the page says the same thing, and two popups at once is how
## neither gets read.
var _hint_waits_for_welcome := false

var _locomotion_manager: LocomotionManager = null
var _move_turn: Node = null
var _move_direct: Node = null
var _desktop_move_direct: Node = null
var _player_body: XRToolsPlayerBody = null
var _perf_hud: PerfHud = null
## Host-side notifications that reach the player with the menu closed.
var _hud_toasts: HudToasts = null
var _net_notifier: NetHudNotifier = null

# World scale (below 1.0 = player feels smaller / room feels bigger). Applied at
# startup from AppPrefs.world_scale and tunable from OPTIONS > General.
var _world_scale := 1.0
var _base_eye_height := 1.65   # desktop XRCamera3D rest eye height; cached at setup

# FunctionPointer nodes for hit-testing
var _left_pointer:  XRToolsFunctionPointer = null
var _right_pointer: XRToolsFunctionPointer = null


func _ready() -> void:
	_viewport_node.visible = false
	# Shown, the desktop pointer is the menu's: a real mouse bound to a machine lets go meanwhile.
	_viewport_node.add_to_group(PhysicalMouse.MENU_GROUP)
	# The seat sat on is round the player, not in front of the menu.
	MenuOnTop.ignored = func() -> Node: return Seat.current
	# (The layer-1 strip that used to live here is now XRToolsViewport2DIn3D's
	# DEFAULT_LAYER, so every panel gets it and not just this one.)
	var sm := get_node_or_null("/root/SceneManager")
	if sm != null:
		sm.scene_changed.connect(_on_scene_changed)
		sm.scene_ready.connect(_on_scene_ready)
	call_deferred("_deferred_setup")


func _exit_tree() -> void:
	_apply_menu_locomotion_blocks(false, false)


func _deferred_setup() -> void:
	# Find XRCamera3D
	var cams := get_tree().root.find_children("*", "XRCamera3D", true, false)
	if not cams.is_empty():
		_camera = cams[0] as XRCamera3D
	if _camera:
		_desktop_pointer = _camera.get_node_or_null("FunctionDesktopPointer") as XRToolsDesktopFunctionPointer
		# Cache the un-scaled desktop eye height, then apply the saved world scale
		# and field of view.
		_base_eye_height = _camera.transform.origin.y
		_apply_world_scale(AppPrefs.world_scale)
		_fov_base = AppPrefs.desktop_fov
		_apply_desktop_fov()
		_build_hud_toasts()

	# Find left and right XRController3D in a single pass
	for node: Node in XrControllers.all(get_tree()):
		var ctrl := node as XRController3D
		if ctrl.tracker == &"left_hand":
			_left_ctrl = ctrl
			_left_ctrl.button_pressed.connect(_on_controller_button)
			_left_ctrl.button_pressed.connect(_on_turn_button.bind(true))
		elif ctrl.tracker == &"right_hand":
			_right_ctrl = ctrl
			_right_ctrl.button_pressed.connect(_on_turn_button.bind(false))
		if _left_ctrl and _right_ctrl:
			break

	_locomotion_manager = get_tree().root.find_child("LocomotionManager", true, false) as LocomotionManager
	_move_turn = get_tree().root.find_child("MovementTurn", true, false)
	_move_direct = get_tree().root.find_child("MovementDirect", true, false)
	_desktop_move_direct = get_tree().root.find_child("MovementDesktopDirect", true, false)
	_player_body = get_tree().root.find_child("PlayerBody", true, false) as XRToolsPlayerBody
	_apply_saved_comfort()

	# FunctionPointer nodes (one per controller) for hit-testing
	for node: Node in get_tree().root.find_children("*", "XRToolsFunctionPointer", true, false):
		var ptr := node as XRToolsFunctionPointer
		var parent_ctrl := ptr.get_parent() as XRController3D
		if parent_ctrl:
			if parent_ctrl.tracker == &"left_hand":
				_left_pointer = ptr
			elif parent_ctrl.tracker == &"right_hand":
				_right_pointer = ptr

	# Give the SubViewport one frame to instantiate the 2D scene
	await get_tree().process_frame
	_connect_menu_signals()

	# The bootstrap hint. Every other hint can wait to be provoked by something
	# the player did, but this one cannot: opening the menu is how you spawn
	# anything at all, so teaching it on a spawn is teaching it to somebody who
	# has already worked it out. A beat first, so it does not open underneath
	# the room's own fade-in — and, in VR, so the hand it pins to is being
	# tracked rather than parked at the rig origin.
	await get_tree().create_timer(STARTUP_HINT_DELAY).timeout
	if _welcome_holds_hint():
		_hint_waits_for_welcome = true
		return
	_show_menu_hint()


func _connect_menu_signals() -> void:
	if _menu_connected:
		return
	var vp := _viewport_node.get_node_or_null("Viewport") as SubViewport
	# The views have to be built, not just the menu node present: the
	# connections below reach through menu.spawn_view() and friends, so a menu
	# that exists but has not run _build_ui yet would hand back null. Waiting on
	# the node alone was enough when every signal was re-declared on the menu
	# itself, and is not any more.
	if not vp or vp.get_child_count() == 0 \
			or (vp.get_child(0) as SpawnMenu2D) == null \
			or (vp.get_child(0) as SpawnMenu2D).spawn_view() == null:
		if _connect_retry_count >= 30:
			push_error("[SpawnMenuController] menu scene failed to load after 30 frames")
			return
		_connect_retry_count += 1
		await get_tree().process_frame
		_connect_menu_signals()
		return
	var spawn_menu := vp.get_child(0) as SpawnMenu2D
	if not spawn_menu:
		return
	_wire_menu(spawn_menu)
	_menu_connected = true
	await _after_first_wire()


## Everything the controller hears from the menu. Run once for the menu the rig
## came with and again for each one built in its place (_rebuild_menu).
func _wire_menu(spawn_menu: SpawnMenu2D) -> void:
	_menu_signature = _menu_mod_signature()
	# With its list panel built, or that one's shaders are made as the menu opens.
	DropdownPanel.shared_on(_viewport_node).prewarm()
	MenuOnTop.prepare(_viewport_node)
	spawn_menu.spawn_view().spawn_requested.connect(func(token: String) -> void:
		_on_spawn_requested(token))
	spawn_menu.spawn_view().spawn_stack_requested.connect(_on_spawn_stack_requested)
	# A tile's picture of a spawnable is of the thing this builds.
	spawn_menu.spawn_view().set_token_builder(build_for_picture)
	# A R.O.B. set's tile says when it will go onto a robot standing near (RobSets.spawn's
	# test), and only while that robot has room for the whole set (RobSets.fits_on).
	spawn_menu.spawn_view().set_rob_near(func(token: String) -> bool:
		return is_inside_tree() and get_tree().current_scene != null \
			and RobSets.fits_on(token, RobSets.nearest_rob(get_tree().current_scene, spawn_spot(global_transform, false))))
	spawn_menu.close_requested.connect(_hide_menu)
	spawn_menu.spawn_cartridge_requested.connect(_on_spawn_cartridge_requested)
	spawn_menu.spawn_view().spawn_manual_requested.connect(_on_spawn_manual_requested)
	spawn_menu.spawn_view().spawn_server_book_requested.connect(_on_spawn_server_book_requested)
	spawn_menu.spawn_view().spawn_key_requested.connect(_on_spawn_key_requested)
	spawn_menu.spawn_view().spawn_case_requested.connect(_on_spawn_case_requested)
	spawn_menu.spawn_view().spawn_poster_requested.connect(_on_spawn_poster_requested)
	spawn_menu.spawn_view().spawn_video_requested.connect(_on_spawn_video_requested)
	spawn_menu.spawn_view().spawn_dvd_requested.connect(_on_spawn_dvd_requested)
	spawn_menu.spawn_view().spawn_cd_requested.connect(_on_spawn_cd_requested)
	spawn_menu.spawn_view().spawn_media_case_requested.connect(_on_spawn_media_case_requested)
	spawn_menu.spawn_view().spawn_media_set_requested.connect(_on_spawn_media_set_requested)
	spawn_menu.spawn_view().spawn_cassette_requested.connect(_on_spawn_cassette_requested)
	spawn_menu.spawn_view().spawn_record_requested.connect(_on_spawn_record_requested)
	spawn_menu.options_view().turn_style_changed.connect(_on_turn_style_changed)
	spawn_menu.scene_change_requested.connect(_on_scene_change_requested)
	spawn_menu.scene_slot_load_requested.connect(_on_slot_load)
	spawn_menu.scene_slot_save_requested.connect(_on_slot_save)
	spawn_menu.scene_slot_delete_requested.connect(_on_slot_delete)
	spawn_menu.scene_slot_create_requested.connect(_on_slot_create)
	spawn_menu.scene_slot_rename_requested.connect(_on_slot_rename)
	spawn_menu.scene_pictures_shown.connect(_refresh_room_picture)
	spawn_menu.mods_apply_requested.connect(_on_mods_apply_requested)
	spawn_menu.welcome_requested.connect(_on_welcome_requested)
	spawn_menu.theme_apply_requested.connect(_on_theme_apply_requested)
	spawn_menu.options_view().auto_save_changed.connect(_on_auto_save_changed)
	spawn_menu.options_view().hud_changed.connect(_on_hud_changed)
	spawn_menu.options_view().aim_crosshair_changed.connect(_on_aim_crosshair_changed)
	spawn_menu.options_view().locomotion_mode_changed.connect(_on_locomotion_mode_changed)
	spawn_menu.options_view().passthrough_locomotion_changed.connect(_on_passthrough_locomotion_changed)
	spawn_menu.options_view().passthrough_occlusion_changed.connect(_on_passthrough_occlusion_changed)
	spawn_menu.options_view().passthrough_spatial_changed.connect(_on_passthrough_spatial_changed)
	spawn_menu.options_view().room_setup_requested.connect(_on_room_setup_requested)
	spawn_menu.options_view().passthrough_room_mesh_changed.connect(_on_passthrough_room_mesh_changed)
	spawn_menu.options_view().xr_display_mode_changed.connect(_on_xr_display_mode_changed)
	spawn_menu.options_view().controller_hands_changed.connect(_on_controller_hands_changed)
	if not AppPrefs.mains_region_changed.is_connected(_on_mains_region_changed):
		AppPrefs.mains_region_changed.connect(_on_mains_region_changed)
	spawn_menu.options_view().snap_angle_changed.connect(_on_snap_angle_changed)
	spawn_menu.options_view().walk_speed_changed.connect(_on_walk_speed_changed)
	spawn_menu.options_view().height_offset_changed.connect(_on_height_offset_changed)
	spawn_menu.options_view().fov_changed.connect(_on_fov_changed)
	spawn_menu.options_view().zoom_changed.connect(_on_zoom_changed)
	spawn_menu.options_view().world_scale_changed.connect(_on_world_scale_changed)
	spawn_menu.controller_bindings_changed.connect(_on_controller_bindings_changed)
	spawn_menu.rebind_started.connect(_on_rebind_started)
	spawn_menu.pad_rebind_started.connect(_on_pad_rebind_started)


## What a mod adds to the MENU ITSELF: its pages and its themes. The menu is
## built with these, so when they change it is built again.
var _menu_signature := ""


static func _menu_mod_signature() -> String:
	return "%s|%s" % [",".join(MenuPageCatalog.ids()), ",".join(MenuThemeCatalog.ids())]


## Build the menu again in place: another theme, or mods that add or take away
## pages. The rig, the room and everything in it are left alone; only the 2D
## scene on the panel is swapped, and wired as the first one was. Open, it comes
## back open on `page`.
func _rebuild_menu(page := "options") -> void:
	var was_open := _viewport_node.visible
	if was_open:
		_hide_menu()
	print("[SpawnMenu] rebuilding the menu (theme %s)" % (AppPrefs.menu_theme if not AppPrefs.menu_theme.is_empty() else "default"))
	# Setting the panel's scene frees the old menu and builds a new one.
	_viewport_node.set_scene(_viewport_node.scene)
	var spawn_menu: SpawnMenu2D = null
	for _i in 30:
		await get_tree().process_frame
		spawn_menu = _get_menu()
		if spawn_menu != null and spawn_menu.spawn_view() != null:
			break
	if spawn_menu == null or spawn_menu.spawn_view() == null:
		push_error("[SpawnMenu] the rebuilt menu did not come up in 30 frames")
		return
	_wire_menu(spawn_menu)
	print("[SpawnMenu] menu rebuilt with %s" % MenuTheme.active_id())
	if was_open:
		_show_menu()
		spawn_menu.show_page(page)


func _after_first_wire() -> void:
	# Persisted OPTIONS switches that need the rig or the scene tree, so they
	# can't be applied in AppPrefs._ready() the way the static-backed ones are.
	_on_auto_save_changed(AppPrefs.auto_save_scene)
	_on_aim_crosshair_changed(AppPrefs.aim_crosshair)
	_on_xr_display_mode_changed(AppPrefs.xr_display_mode)
	# No initial call for the performance HUD: it is not persisted, so it is off
	# at every launch and the node is built by the first switch that asks for it.

	# Auto-load the room's last active slot on startup, then publish the same
	# post-restore boundary used after later room transitions.
	var sm := get_node_or_null("/root/SceneManager")
	if sm != null:
		var room: String = sm.current_scene_id
		await _autoload_slot(room)
		await get_tree().process_frame
		sm.notify_scene_content_ready(room)
	_offer_welcome()


## Every room change closes the menu, whoever started it: the Rooms tab, a slot
## loaded from another room's grid, the host's change in a session, a mods reload.
## The rig is carried across, so a menu left open stayed standing at its old world
## position, which in the new room is anywhere.
func _on_scene_changed(scene_id: String) -> void:
	if is_instance_valid(_welcome):
		_welcome.put_away("the room changed to %s" % scene_id)
		_welcome = null
		_release_held_hint()
	if not _viewport_node.visible:
		return
	print("[SpawnMenu] room changing to %s: closing the menu" % scene_id)
	_hide_menu()


## The rig is carried from room to room, so _deferred_setup and
## _connect_menu_signals never run a second time — everything here that depends
## on WHICH room we are in has to be re-applied when a new one is ready.
func _on_scene_ready(scene_id: String) -> void:
	_apply_world_scale(_world_scale)
	await _autoload_slot(scene_id)
	# SceneManager keeps the transition claimed while emitting scene_ready so
	# callbacks cannot re-enter it. Publish content readiness on the next frame,
	# after that claim is released.
	await get_tree().process_frame
	var sm := get_node_or_null("/root/SceneManager")
	if sm != null:
		sm.notify_scene_content_ready(scene_id)


## Whichever loading owner is waiting on this restore. Boot and a room change
## both come through _autoload_slot, and only one of them is ever registered; a
## slot loaded into the room already standing brings its own (_on_slot_load).
func _on_restore_progress(done: int, total: int) -> void:
	if not has_node("/root/LoadingOverlay"):
		return
	var text := "RESTORING OBJECTS  %d / %d" % [done, total]
	var fraction := float(done) / float(maxi(total, 1))
	for phase_owner: StringName in [&"transition", &"boot_restore", SLOT_LOAD_OWNER]:
		LoadingOverlay.set_phase(phase_owner, text, fraction)


func _autoload_slot(room: String) -> void:
	var sm := get_node_or_null("/root/SceneManager")
	if sm == null or sm.current_scene_id != room:
		return
	# The host's snapshot is authoritative. Loading this machine's own slot first
	# would briefly build a different world and can race the incoming snapshot.
	if has_node("/root/NetworkManager") and NetworkManager.is_client():
		return
	# A reload or a restart carried this room across as it stood (SceneManager.
	# carry_room). Before the slot rooms check: a room with no slots is carried too.
	if sm.take_carry(room) and get_tree().current_scene != null:
		var carried := ScenePersistence.new(room)
		carried.restore_progress.connect(_on_restore_progress)
		if await carried.load_carry_async(get_tree().current_scene):
			return
		# One that would not load falls through to the slot, as if there were none.
	if not sm.room_has_slots(room):
		return
	var slot: String = sm.active_slot(room)
	if slot != "clean" and get_tree().current_scene != null:
		var persistence := ScenePersistence.new(room)
		persistence.restore_progress.connect(_on_restore_progress)
		await persistence.load_slot_async(get_tree().current_scene, slot)


# ── Rebinding ─────────────────────────────────────────────────────────────────

func _on_rebind_started(action: String) -> void:
	_rebinding_action = action


func _on_pad_rebind_started(target: String) -> void:
	_pad_rebinding_target = target
	# Suspend live polling so the capture press can't drive a running game.
	GamepadBindings.suspend_polling = true


func _finish_pad_rebind(target: String, binding: String) -> void:
	_pad_rebinding_target = ""
	GamepadBindings.suspend_polling = false
	var spawn_menu := _get_menu()
	if spawn_menu:
		spawn_menu.on_pad_rebind_complete(target, binding)


# ── Button handler ────────────────────────────────────────────────────────────

func _unhandled_input(event: InputEvent) -> void:
	# Desktop: Q and E turn the tile under the crosshair to its previous / next
	# color. Only then are they the menu's; a held poster's are its own.
	var turn_key := event as InputEventKey
	if turn_key != null and turn_key.pressed and not turn_key.echo and _viewport_node.visible \
			and (turn_key.physical_keycode == KEY_Q or turn_key.physical_keycode == KEY_E):
		if _turn_pointed_tile(1 if turn_key.physical_keycode == KEY_E else -1):
			get_viewport().set_input_as_handled()
			return
	# Gamepad rebinding: capture the next joypad button / axis push.
	if _pad_rebinding_target != "":
		var target := _pad_rebinding_target
		# Escape (keyboard) cancels.
		if event is InputEventKey and (event as InputEventKey).pressed \
				and (event as InputEventKey).physical_keycode == KEY_ESCAPE:
			_finish_pad_rebind(target, "")
			get_viewport().set_input_as_handled()
			return
		var binding := ""
		if event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed:
			binding = GamepadBindings.encode_event(event)
		elif event is InputEventJoypadMotion \
				and absf((event as InputEventJoypadMotion).axis_value) > 0.6:
			binding = GamepadBindings.encode_event(event)
		if binding != "":
			_finish_pad_rebind(target, binding)
			get_viewport().set_input_as_handled()
		return

	# Desktop key rebinding: capture the next key or mouse button press.
	if _rebinding_action != "":
		var is_key   := event is InputEventKey
		var is_mouse := event is InputEventMouseButton
		if not (is_key or is_mouse):
			return
		# Only act on press, not release.
		if is_key   and not (event as InputEventKey).pressed:          return
		if is_mouse and not (event as InputEventMouseButton).pressed:   return
		var action := _rebinding_action
		_rebinding_action = ""
		var cancelled := is_key \
			and (event as InputEventKey).physical_keycode == KEY_ESCAPE
		if not cancelled:
			InputMap.action_erase_events(action)
			InputMap.action_add_event(action, event)
		var spawn_menu := _get_menu()
		if spawn_menu:
			spawn_menu.on_rebind_complete(action, null if cancelled else event)
		get_viewport().set_input_as_handled()
		return

	# Desktop: Tab toggles the spawn menu (or core options when pointing at a system)
	if event.is_action_pressed("desktop_spawn_menu"):
		if not get_viewport().use_xr:
			# The desktop InteractionResolver only reports interactable targets
			# (buttons/pickables), not a system/VCR's plain PointerArea body, so
			# raycast the pointable layer straight down the camera's aim instead.
			var host := _raycast_options_host()
			if host:
				HeldHint.note_on(host, &"options_point")
				_open_options_for(host)
				get_viewport().set_input_as_handled()
				return
		if not disabled:
			_note_menu_verb_used()
			_toggle_menu()
		get_viewport().set_input_as_handled()
		return

	# [ lowers the height offset, ] raises it, gliding for as long as the key is held
	# (_tick_height_key). The OS's own key repeat is swallowed: it would stutter.
	for dir: int in [-1, 1]:
		var action: StringName = HEIGHT_KEY_ACTIONS[dir < 0]
		if event.is_action(action):
			if event.is_action_pressed(action) and _height_key_dir != dir:
				_height_key_dir = dir
				print("[SpawnMenu] height offset key %s held from %+.2f m"
					% ["down" if dir < 0 else "up", AppPrefs.height_offset])
			get_viewport().set_input_as_handled()
			return

	# Desktop: the scroll wheel scrolls the panel under the reticle and nothing
	# else: the spawn menu, an options panel, or a card standing in front of the
	# menu (a held tile's colors). Aimed at no panel, it scrolls nothing (it used
	# to fall back to the open menu, which also took the wheel from the card in
	# front of it). No object held -- pickup's push/pull has the wheel then.
	if event is InputEventMouseButton:
		var mbe := event as InputEventMouseButton
		var scroll_px := 0.0
		if mbe.button_index == MOUSE_BUTTON_WHEEL_UP:
			scroll_px = -_SCROLL_SPEED * 0.016
		elif mbe.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			scroll_px =  _SCROLL_SPEED * 0.016
		if scroll_px != 0.0:
			# While a desktop hand is holding an object the wheel is its push/pull
			# (desktop_pickup). Bail WITHOUT consuming so that handler still gets
			# it — otherwise, with the spawn menu open, the menu ate the wheel and
			# the held object couldn't be pulled closer. (This is the "pickup
			# consumes the wheel first while holding" the comment above assumes,
			# which tree order does not actually guarantee.)
			if not get_viewport().use_xr and _grabber_busy(_spawn_grabber()):
				return
			var ui := _raycast_scrollable_ui()
			if ui:
				_scroll_ui(ui, scroll_px)
				get_viewport().set_input_as_handled()


## A face button of a controller that is pointing at the menu: the tile it
## points at turns to its next color (primary, A / X) or the one before
## (secondary, B / Y). Nothing when it points at no such tile.
func _on_turn_button(action_name: String, left: bool) -> void:
	if action_name != "ax_button" and action_name != "by_button":
		return
	if not _viewport_node.visible or not _pointer_over_menu(_left_pointer if left else _right_pointer):
		return
	_turn_pointed_tile(1 if action_name == "ax_button" else -1)


func _turn_pointed_tile(dir: int) -> bool:
	var menu := _get_menu()
	if menu == null or menu.spawn_view() == null:
		return false
	return menu.spawn_view().turn_pointed_tile(dir)


func _on_controller_button(action_name: String) -> void:
	if action_name == "primary_click":
		# Disabled means the left stick click is a held device's button (a TV
		# remote's OK, a pad's SELECT) or a game's: it opens no menu at all. The
		# object-menu branch used to run first, so a remote aimed at a set, with
		# the left ray still on it, opened the set's menu on every OK.
		if disabled:
			print("[SpawnMenu] left stick click: menu verb disabled (a held device owns it)")
			return
		_menu_verb()


## Open the menu of what the left hand points at, or else the spawn menu.
func _menu_verb() -> void:
	var host := _get_pointed_options_host(_left_pointer)
	if host:
		HeldHint.note_on(host, &"options_point")
		_open_options_for(host)
		return
	_note_menu_verb_used()
	_toggle_menu()


var _view_since := -1
var _view_spent := false

## A Steam Frame's View button, the menu verb as well as the stick click. With the
## left hand free it acts at once. With something in it a tap is the game's, so it is
## HELD, and then it is the spawn menu's even over a held pad: the one way to it
## without putting the pad down.
func _tick_view_button(now_ms: int) -> void:
	if not FrameController.is_frame(_left_ctrl) \
			or not _left_ctrl.is_button_pressed(FrameController.VIEW_ACTION):
		_view_since = -1
		_view_spent = false
		return
	if _view_since < 0:
		_view_since = now_ms
		if not disabled:
			_view_spent = true
			print("[SpawnMenu] View pressed, left hand free: menu verb")
			_menu_verb()
	elif not _view_spent and now_ms - _view_since >= FrameController.HOLD_MS:
		_view_spent = true
		print("[SpawnMenu] View held over a held device: menu toggled")
		_note_menu_verb_used()
		_toggle_menu()


## Open (or close) whatever menu this object has. An object that grew its own
## settings panel owns the verb; everything else gets the generic one, which
## carries the lock row and nothing more.
func _open_options_for(host: Node3D) -> void:
	if host.has_method("toggle_options_ui"):
		host.toggle_options_ui(_camera)
	else:
		ObjectOptionsPanel.toggle_for(host, _camera)


## Count one use of the menu verb, so its row eventually retires.
func _note_menu_verb_used() -> void:
	if is_instance_valid(_menu_hint):
		_menu_hint.note_used(&"menu_open")


# ── Scroll driving ────────────────────────────────────────────────────────────

func _process(delta: float) -> void:
	var cost := MenuFrameCosts.begin()
	_tick_view_button(Time.get_ticks_msec())
	_process_menu(delta)
	MenuFrameCosts.end("controller", cost)


func _process_menu(delta: float) -> void:
	_tick_height_key(delta)
	var menu_visible: bool = _viewport_node.visible

	# When menu is closed, handle core options panel scroll instead.
	# VRInputMapper owns locomotion nodes when disabled — only touch them here
	# if a pointer is actually aimed at a core options panel.
	if not menu_visible:
		_note_grips()
		_process_core_options_scroll(delta)
		return

	# Determine which pointers are currently aimed at the menu panel
	var right_over: bool = _pointer_over_menu(_right_pointer)
	var left_over:  bool = _pointer_over_menu(_left_pointer)

	# Remember which hand STARTS a trigger press while its laser is on the
	# menu — UI buttons emit `pressed` on trigger RELEASE, so by the time a
	# spawn handler runs the clicking hand's trigger already reads up, and
	# with both lasers on the menu the spawn used to fall back to the wrong
	# hand (left click -> right hand).
	_track_menu_press(_left_ctrl, left_over)
	_track_menu_press(_right_ctrl, right_over)

	# Process grab (start, sustain, or end)
	_process_grab(delta, right_over, left_over)
	if _grab_active:
		_apply_menu_locomotion_blocks(_grab_ctrl == _left_ctrl, _grab_ctrl == _right_ctrl)
		return

	_apply_menu_locomotion_blocks(left_over, right_over)

	if not (right_over or left_over):
		# Menu is open but neither laser is on it — a floating options panel
		# (system/TV/VCR/…) may still be under a pointer, so let it scroll.
		_process_core_options_scroll(delta)
		return

	# Combine stick inputs — whichever controller(s) are pointing contribute
	var raw_y: float = 0.0
	if right_over and _right_ctrl:
		raw_y += _right_ctrl.get_vector2("primary").y
	if left_over and _left_ctrl:
		raw_y += _left_ctrl.get_vector2("primary").y
	raw_y = clampf(raw_y, -1.0, 1.0)

	var pixels := _compute_scroll_pixels(delta, raw_y)
	if pixels != 0.0:
		# The panel the stick's laser is on: the menu, or a card standing in front
		# of it (a held tile's colors), which is the menu's child and so counted as
		# "over the menu" above, but scrolls its own rows, not the menu's.
		var ui := _pointer_scrollable_ui(_right_pointer if right_over else _left_pointer)
		if ui:
			_scroll_ui(ui, pixels)


## Drive stick scroll on any visible options panel whose viewport a pointer is over.
func _process_core_options_scroll(delta: float) -> void:
	var right_vp := _find_core_options_viewport(_right_pointer)
	var left_vp  := _find_core_options_viewport(_left_pointer)

	if disabled:
		_apply_menu_locomotion_blocks(false, false)
	else:
		_apply_menu_locomotion_blocks(left_vp != null, right_vp != null)

	if not right_vp and not left_vp:
		_smoothed_scroll_y = 0.0
		return

	var any_vp := right_vp if right_vp else left_vp

	var raw_y: float = 0.0
	if right_vp and _right_ctrl:
		raw_y += _right_ctrl.get_vector2("primary").y
	if left_vp and _left_ctrl:
		raw_y += _left_ctrl.get_vector2("primary").y
	raw_y = clampf(raw_y, -1.0, 1.0)

	var pixels := _compute_scroll_pixels(delta, raw_y)
	if pixels != 0.0:
		var opts_ui := _get_scrollable_ui(any_vp)
		if opts_ui:
			_scroll_ui(opts_ui, pixels)


## Shared scroll-pixel calculation used by both menu and core-options scroll paths.
## Updates _smoothed_scroll_y and returns the pixel delta (0.0 if below threshold).
func _compute_scroll_pixels(delta: float, raw_y: float) -> float:
	_smoothed_scroll_y = lerpf(_smoothed_scroll_y, raw_y, clampf(_SMOOTH_FACTOR * delta, 0.0, 1.0))
	if abs(_smoothed_scroll_y) < _SCROLL_DEADZONE:
		return 0.0
	var t: float = (abs(_smoothed_scroll_y) - _SCROLL_DEADZONE) / (1.0 - _SCROLL_DEADZONE)
	var pixels := -_smoothed_scroll_y * t * _SCROLL_SPEED * delta
	return 0.0 if abs(pixels) < _SCROLL_MIN_PX else pixels


## Returns the RetroSystem the pointer is aimed at, or null if not pointing at one.
## Each RetroSystem has a PointerArea (StaticBody3D on layer 21) that the pointer
## raycast can hit. We walk up from last_target looking for a RetroSystem ancestor.
## We return null early if we encounter an XRToolsViewport2DIn3D, so clicking on
## the spawn menu or core options panel is never misread as a system click.
func _get_pointed_options_host(pointer: XRToolsFunctionPointer) -> Node3D:
	if not pointer:
		return null
	var tgt: Node3D = pointer.last_target
	if not tgt:
		return null
	# A pointer inside a panel's viewport is a UI click, never an object's; else anything with a menu of its own, or
	# any pickable (a lock is a verb every pickable has).
	return InteractionResolver.options_host_of(tgt)


## The object the reticle is aimed at whose menu Tab opens, or null (InteractionResolver.options_host: world,
## pickables and pointer bodies in one nearest-hit walk, so a piece of furniture's case, drawer fronts and doors
## count, not only its pulls, and a wall stops it).
func _raycast_options_host() -> Node3D:
	if not is_instance_valid(_camera):
		return null
	var space := _camera.get_world_3d().direct_space_state
	var from := _camera.global_position
	var to := from - _camera.global_transform.basis.z * 10.0
	var host := InteractionResolver.options_host(space, from, to)
	if host == null:
		print("[SpawnMenu] Tab: nothing with a menu along the aim; the spawn menu instead")
	else:
		print("[SpawnMenu] Tab: the menu of %s" % host.name)
	return host


## Returns true if pointer's last_target is a node inside the spawn menu viewport.
func _pointer_over_menu(pointer: XRToolsFunctionPointer) -> bool:
	if not pointer:
		return false
	var tgt: Node3D = pointer.last_target
	if not tgt:
		return false
	var node: Node = tgt
	while node:
		if node == _viewport_node:
			return true
		node = node.get_parent()
	return false


## Returns the XRToolsViewport2DIn3D of an options panel the pointer is currently
## aimed at (any panel whose 2D UI exposes scroll_active — system, VCR, TV,
## cartridge, book, …), or null. The spawn menu has its own scroll path.
func _find_core_options_viewport(pointer: XRToolsFunctionPointer) -> XRToolsViewport2DIn3D:
	if not pointer:
		return null
	var tgt: Node3D = pointer.last_target
	if not tgt:
		return null
	var node: Node = tgt
	while node:
		if node is XRToolsViewport2DIn3D:
			if node == _viewport_node:
				return null
			if _get_scrollable_ui(node as XRToolsViewport2DIn3D):
				return node as XRToolsViewport2DIn3D
			return null
		node = node.get_parent()
	return null


## Get the scrollable options UI from a panel viewport node — the 2D root of any
## panel that exposes scroll_active(pixels) (CoreOptions2D, TVOptions2D,
## SpawnMenu2D, SpawnOptionsCard, …), or of a popout list with a ScrollContainer
## of its own (a dropdown's, the priority list's). Null if the viewport is hidden
## or its UI can't scroll.
func _get_scrollable_ui(viewport_node: XRToolsViewport2DIn3D) -> Control:
	if not viewport_node.is_visible_in_tree():
		return null
	var vp := viewport_node.get_node_or_null("Viewport") as SubViewport
	if vp and vp.get_child_count() > 0:
		var ui := vp.get_child(0)
		if ui is Control and (ui.has_method("scroll_active") or _own_scroll(ui as Control) != null):
			return ui as Control
	return null


## Scroll a UI found by _get_scrollable_ui: its own scroll_active, else the list
## it holds.
func _scroll_ui(ui: Control, pixels: float) -> void:
	if ui.has_method("scroll_active"):
		ui.scroll_active(pixels)
		return
	var scroll := _own_scroll(ui)
	if scroll != null:
		scroll.scroll_vertical += int(pixels)


## A popout's visible vertical list, for one with no scroll_active.
static func _own_scroll(ui: Control) -> ScrollContainer:
	for node: Node in ui.find_children("*", "ScrollContainer", true, false):
		var scroll := node as ScrollContainer
		if scroll.is_visible_in_tree() and scroll.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
			return scroll
	return null


## The scrollable UI of the panel a laser is on (the menu, a card in front of it,
## an options panel), or null.
func _pointer_scrollable_ui(pointer: XRToolsFunctionPointer) -> Control:
	if not pointer or not pointer.last_target:
		return null
	var node: Node = pointer.last_target
	while node:
		if node is XRToolsViewport2DIn3D:
			return _get_scrollable_ui(node as XRToolsViewport2DIn3D)
		node = node.get_parent()
	return null


## Desktop wheel support: raycast the pointable layer (21) straight down the
## camera's aim and return the scrollable 2D UI of whatever panel viewport the
## reticle is over (spawn menu included), or null.
func _raycast_scrollable_ui() -> Control:
	if not is_instance_valid(_camera):
		return null
	var space := _camera.get_world_3d().direct_space_state
	var from := _camera.global_position
	var to := from - _camera.global_transform.basis.z * 10.0
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collision_mask = MenuOnTop.pointer_mask(space, from, to, 1 << 20, true)   # 21: pointable
	q.collide_with_areas = true
	q.collide_with_bodies = true
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return null
	var node: Node = hit["collider"] as Node3D
	while node:
		if node is XRToolsViewport2DIn3D:
			return _get_scrollable_ui(node as XRToolsViewport2DIn3D)
		node = node.get_parent()
	return null


func _apply_menu_locomotion_blocks(left_blocked: bool, right_blocked: bool) -> void:
	if not _locomotion_manager:
		return
	_locomotion_manager.set_block(&"spawn_menu_left", LocomotionManager.CHANNEL_LEFT, left_blocked and not disabled)
	_locomotion_manager.set_block(&"spawn_menu_right", LocomotionManager.CHANNEL_RIGHT, right_blocked and not disabled)


func _get_menu() -> SpawnMenu2D:
	var vp := _viewport_node.get_node_or_null("Viewport") as SubViewport
	if vp and vp.get_child_count() > 0:
		var m := vp.get_child(0)
		if m is SpawnMenu2D:
			return m as SpawnMenu2D
	return null


## The menu, for a panel that borrows what it owns (the RomM downloader, say).
## Null until its scene has loaded.
func menu() -> SpawnMenu2D:
	return _get_menu()


# ── Visibility ────────────────────────────────────────────────────────────────

func _toggle_menu() -> void:
	if _viewport_node.visible:
		_hide_menu()
	else:
		_show_menu()


## Where the menu stands in front of the player. A desktop camera that is zoomed sees
## everything bigger, so the menu is put further off by the zoom's factor
## (DesktopWindow.menu_distance_factor) -- but never into a wall: the ray out to it is
## cut short of the first thing in the world, and the menu never comes nearer than usual.
##
## SEATED (2026-10-29), the menu DOES come nearer: a seated player cannot step back (Seat holds the walking), and
## the menu always stood 0.9 m ahead whatever was there, so one sitting in front of a cabinet (a seat is for that)
## had the menu opened INSIDE it, behind its glass and its pointer boxes, with no way to move it. Now the ray
## out to it takes the pickables and the pointable boxes too, and the menu stops MENU_WALL_GAP short of the first of
## them, no nearer than MENU_SEATED_MIN. The player's own seat and the menu are left out of the ray.
func _menu_distance(forward: Vector3) -> float:
	if _camera == null:
		return MENU_DISTANCE
	var seated := Seat.current != null
	var want := MENU_DISTANCE
	if not get_viewport().use_xr:
		want = MENU_DISTANCE * DesktopWindow.menu_distance_factor(QualityManager.zoom)
	if want <= MENU_DISTANCE and not seated:
		return MENU_DISTANCE
	var from := _camera.global_position
	var query := PhysicsRayQueryParameters3D.create(from, from + forward * (want + MENU_WALL_GAP),
		MENU_WORLD_MASK | (MENU_SEATED_MASK if seated else 0))
	if seated:
		query.collide_with_areas = true
		var own: Array[RID] = []
		for holder: Node in [self, Seat.current]:
			if is_instance_valid(holder):
				for body: Node in holder.find_children("*", "CollisionObject3D", true, false):
					own.append((body as CollisionObject3D).get_rid())
		query.exclude = own
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return want if seated else maxf(want, MENU_DISTANCE)
	var room := from.distance_to(hit["position"] as Vector3) - MENU_WALL_GAP
	if seated:
		var out := clampf(minf(want, room), MENU_SEATED_MIN, want)
		if out < want - 0.01:
			print("[Menu] seated: %s stands %.2f m ahead, so the menu opens at %.2f m, not %.2f" % [
				str((hit["collider"] as Node).get_path()), from.distance_to(hit["position"] as Vector3), out, want])
		return out
	return maxf(minf(want, room), MENU_DISTANCE)


func _show_menu() -> void:
	# The menu opens where the welcome page stands. Opening it is what the page's
	# first line teaches, so the hint it was holding back has nothing left to say.
	if is_instance_valid(_welcome):
		_welcome.put_away("the menu was opened")
		_welcome = null
		_hint_waits_for_welcome = false
	if _camera:
		var forward := -_camera.global_transform.basis.z
		forward.y = 0.0
		if forward.length_squared() < 0.001:
			forward = Vector3.FORWARD
		forward = forward.normalized()
		var distance := _menu_distance(forward)
		global_position = _camera.global_position + forward * distance \
			+ Vector3(0, -0.05 * distance / MENU_DISTANCE, 0)
		# look_at makes -Z face the camera; rotate 180° so +Z (the UV face) faces the player
		look_at(_camera.global_position, Vector3.UP)
		rotate_object_local(Vector3.UP, PI)
		# This is a teleport, not motion — clear the interpolation history so the
		# menu doesn't visibly slide from its previous transform (very noticeable
		# on the first open, where it starts at the scene-default position) with
		# common/physics_interpolation enabled.
		reset_physics_interpolation()
	_viewport_node.visible = true
	MenuOnTop.watch(_viewport_node)
	# The menu Control itself is always visible; it's this 3D node that gets
	# toggled. Tell the menu so it can flush notifications that happened while
	# it was hidden and do its cheap library change-check.
	var spawn_menu := _get_menu()
	if spawn_menu:
		spawn_menu.on_menu_shown()
	# The menu carries its own toast stack and is directly in front of the
	# player; two stacks saying the same thing is worse than one saying it once.
	if _hud_toasts != null:
		_hud_toasts.set_muted(true)


func _hide_menu() -> void:
	_end_grab()
	_viewport_node.visible = false
	var spawn_menu := _get_menu()
	if spawn_menu:
		spawn_menu.on_menu_hidden()
	if _hud_toasts != null:
		_hud_toasts.set_muted(false)
	_smoothed_scroll_y = 0.0
	_apply_menu_locomotion_blocks(false, false)


# ── Grab / Move / Resize ──────────────────────────────────────────────────────

func _process_grab(delta: float, right_over: bool, left_over: bool) -> void:
	if _grab_active:
		# Check grip still held
		if _grab_ctrl.get_float("grip") < _GRIP_THRESHOLD:
			_end_grab()
			return
		_update_grab_position()
		var stick := _grab_ctrl.get_vector2("primary")
		_process_grab_depth(delta, stick.y)
		_process_grab_resize(delta, stick.x)
	else:
		# Try to start grab — right controller first, then left
		if right_over and _right_ctrl:
			_try_start_grab(_right_ctrl, _right_pointer, true)
		if not _grab_active and left_over and _left_ctrl:
			_try_start_grab(_left_ctrl, _left_pointer, true)
	_note_grips()


## Each hand's grip as it was this frame, the menu open or not: a grab of the menu
## starts on a PRESS, and a grip held since before the menu opened is not one.
func _note_grips() -> void:
	for ctrl: XRController3D in [_right_ctrl, _left_ctrl]:
		if ctrl != null:
			_grip_was[ctrl] = ctrl.get_float("grip") >= _GRIP_THRESHOLD


func _try_start_grab(ctrl: XRController3D, _pointer: XRToolsFunctionPointer, over_menu: bool) -> void:
	if not over_menu:
		return
	if ctrl.get_float("grip") < _GRIP_THRESHOLD:
		return
	# Only a grip pressed while pointing at the menu takes it. Started by a grip
	# that was HELD, a hand carrying a console grabbed the menu the moment its ray
	# swept across it, and dragged the menu off with the console (2026-11-29).
	if bool(_grip_was.get(ctrl, false)):
		return
	# Nor from a hand that holds something, or is pulling something in by its ray.
	for child in ctrl.get_children():
		if child is XRToolsFunctionPickup and (child.is_ray_grabbing()
				or is_instance_valid((child as XRToolsFunctionPickup).picked_up_object)):
			print("[SpawnMenu] grip pressed over the menu by a hand holding %s: the menu is not taken" % (
				(child as XRToolsFunctionPickup).picked_up_object.name if is_instance_valid(
					(child as XRToolsFunctionPickup).picked_up_object) else "a ray grab"))
			return
	_grab_active = true
	_grab_ctrl = ctrl
	_grab_distance = ctrl.global_position.distance_to(global_position)
	_smoothed_scroll_y = 0.0


func _end_grab() -> void:
	_grab_active = false
	_grab_ctrl = null
	_grab_distance = 0.0


func _update_grab_position() -> void:
	# Place menu along controller's pointing direction at the stored distance
	var ray_dir := -_grab_ctrl.global_transform.basis.z
	global_position = _grab_ctrl.global_position + ray_dir * _grab_distance
	if _camera:
		look_at(_camera.global_position, Vector3.UP)
		rotate_object_local(Vector3.UP, PI)


func _process_grab_depth(delta: float, stick_y: float) -> void:
	if abs(stick_y) < _SCROLL_DEADZONE:
		return
	# Stick up (positive Y) pushes menu further along the ray
	var change := stick_y * _DEPTH_SPEED * delta
	_grab_distance = clampf(_grab_distance + change, _DEPTH_MIN, _DEPTH_MAX)


func _process_grab_resize(delta: float, stick_x: float) -> void:
	if abs(stick_x) < _SCROLL_DEADZONE:
		return
	var current_size: Vector2 = _viewport_node.screen_size
	if current_size.x <= 0.0 or current_size.y <= 0.0:
		return
	# The panel's own aspect, read live. This is pure magnification — screen_size
	# moves and viewport_size does not — so the ratio has to be whatever the pixel
	# grid is currently drawn at, or the texture is stretched against it. A
	# declared ratio cannot be right in any case: the corner grip adds page in one
	# axis, so the aspect is the player's to set.
	var aspect := current_size.x / current_size.y
	var change := stick_x * _RESIZE_SPEED * delta
	var new_w := clampf(current_size.x + change * aspect, _SIZE_MIN.x, _SIZE_MAX.x)
	# The height limits, carried back through the aspect so they bound the same
	# single number and the ratio survives either clamp.
	new_w = clampf(new_w, _SIZE_MIN.y * aspect, _SIZE_MAX.y * aspect)
	CurvedPanel.set_screen_size(_viewport_node, Vector2(new_w, new_w / aspect))


# ── Spawning ──────────────────────────────────────────────────────────────────

# The hand that most recently STARTED a trigger press with its laser on the
# menu (sampled per frame in _process) — the authoritative "who clicked".
var _menu_press_ctrl: XRController3D = null
var _menu_press_ms := 0
var _trigger_was_down: Dictionary = {}


## Rising-edge sampler: record the hand the moment its trigger goes down while
## pointing at the menu. UI buttons fire on RELEASE, so this is captured
## frames before any spawn handler runs.
func _track_menu_press(ctrl: XRController3D, over_menu: bool) -> void:
	if ctrl == null:
		return
	var down := ctrl.is_button_pressed("trigger_click")
	var was: bool = _trigger_was_down.get(ctrl.tracker, false)
	_trigger_was_down[ctrl.tracker] = down
	if down and not was and over_menu:
		_menu_press_ctrl = ctrl
		_menu_press_ms = Time.get_ticks_msec()


## The "hand" that clicked the spawn button: the hand whose trigger press on
## the menu was recorded last (VR), or the DesktopPickup in desktop mode.
## Null when it can't be determined.
func _spawn_grabber() -> Node:
	if not get_viewport().use_xr:
		var pivot := get_tree().get_first_node_in_group("desktop_hand")
		if pivot != null and pivot.has_method("owner_pickup"):
			return pivot.owner_pickup()
		return null
	return _spawn_grabber_xr()


func _spawn_grabber_xr() -> Node:
	# The recorded press-on-menu is the click that fired this spawn (UI
	# buttons emit on release, so live trigger state can't be trusted here).
	if is_instance_valid(_menu_press_ctrl) \
			and Time.get_ticks_msec() - _menu_press_ms < 1500:
		return XRToolsFunctionPickup.find_instance(_menu_press_ctrl)
	# Fallbacks: a hand still holding its trigger, then whoever points at the
	# menu.
	for ctrl: XRController3D in [_left_ctrl, _right_ctrl]:
		if ctrl and ctrl.is_button_pressed("trigger_click"):
			return XRToolsFunctionPickup.find_instance(ctrl)
	for ptr: XRToolsFunctionPointer in [_right_pointer, _left_pointer]:
		if ptr and _pointer_over_menu(ptr):
			var ctrl := ptr.get_parent() as XRController3D
			if ctrl:
				return XRToolsFunctionPickup.find_instance(ctrl)
	return null


## True when that hand already holds something.
func _grabber_busy(grabber: Node) -> bool:
	if grabber is XRToolsFunctionPickup:
		return is_instance_valid((grabber as XRToolsFunctionPickup).picked_up_object)
	if grabber != null and grabber.has_method("is_holding"):
		return grabber.is_holding()
	return false


## Put a freshly spawned pickable into that hand.
func _give_to_grabber(grabber: Node, obj: XRToolsPickable, spawned_at: Vector3 = Vector3.INF) -> void:
	if grabber is XRToolsFunctionPickup:
		# In the hand already, not by the menu: a hand takes a thing with no grab point by flying it in from where it is,
		# and a spawn came in 0.5 m in front of the menu (the owner, 2026-11-13: "it should just spawn right on the
		# pointer"). The desktop hand does the same in DesktopPickup.grab_spawned.
		var hand := grabber as Node3D
		obj.global_position = hand.global_position
		if obj.is_inside_tree():
			PhysicsServer3D.body_set_state(obj.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, obj.global_transform)
		obj.reset_physics_interpolation()
		(grabber as XRToolsFunctionPickup)._pick_up_object(obj)
	elif grabber != null and grabber.has_method("grab_spawned"):
		grabber.grab_spawned(obj, spawned_at)


## The physical card object for a family. Each family's card is a different
## shape, so each has its own scene; an unknown family falls back to the
## PlayStation's, because a card that will not spawn at all is worse than one
## that looks wrong.
func _card_scene_for(family: String) -> PackedScene:
	match family:
		"gamecube": return GC_MEMCARD_SCENE
		"playstation2": return PS2_MEMCARD_SCENE
		# Shelved like a memory card, and deliberately not one: a Controller Pak
		# plugs into a CONTROLLER, so it is an N64Pak rather than a MemoryCard and
		# every caller here reaches it by property name instead of by class.
		"controller_pak": return CONTROLLER_PAK_SCENE
		# Same again for the Dreamcast: a VMU seats in a CONTROLLER, so it is a
		# VmuCard rather than a MemoryCard and is reached by property name.
		"vmu":      return VMU_SCENE
		# And the Xbox's Memory Unit, a controller's card as well.
		"xbox_mu":  return XBOX_MU_SCENE
		_:          return MEMCARD_SCENE


## Add obj to the scene, place it in front of the menu (SPAWN_IN_FRONT, on the
## player's side of it), then hand it to whichever hand clicked the spawn button.
## What stood in the pressed tile flies out to it (SpawnFlight). A full hand
## blocks the spawn ("Drop Item From Hand First" in the menu's status bar).
## The color the row being spawned was asked for in, for _place_spawned to give
## to what it places. Empty for a row spawned as it comes.
var _spawn_variant := ""


## Wait until what flew out of the menu to `obj` has reached it (at once when
## nothing is flying). What goes INTO a thing is made after this: a case's discs
## made while the case was still undrawn hung in the air where it was going.
func _landed(obj: Node) -> void:
	var flight := SpawnFlight.to(obj)
	if flight != null:
		await flight.landed


## How far in front of the menu, toward the player, a spawned thing starts.
const SPAWN_IN_FRONT := 0.3
## How far past the menu a thing that stands on the floor is put.
const SPAWN_FLOOR_PAST := 1.3


## Where a spawned thing starts, for a menu at `menu` (its +Z faces the player):
## in front of it, or for a thing that stands on the floor, a stride past it.
static func spawn_spot(menu: Transform3D, on_floor: bool) -> Vector3:
	var toward := menu.basis.z
	toward.y = 0.0
	toward = toward.normalized() if toward.length_squared() > 0.001 else Vector3.BACK
	return menu.origin + toward * (-SPAWN_FLOOR_PAST if on_floor else SPAWN_IN_FRONT)


## `on_floor_only`: the thing stands on the floor and is never handed over (a cabinet in simple mode), so a full
## hand does not stop it.
## A coin's row pressed on its "5" or "10" (SpawnMenuSpawnView.spawn_stack_requested): the coin as its row spawns it, the
## top of a stack of that many in the hand (ArcadeCoinStack).
func _on_spawn_stack_requested(token: String, count: int) -> void:
	_spawn_stack = count
	await _on_spawn_requested(token)
	_spawn_stack = 0


## How many coins the next coin placed is the top of (0: just itself).
var _spawn_stack := 0


func _place_spawned(obj: Node3D, type: String, on_floor_only := false) -> void:
	var stack := _spawn_stack
	_spawn_stack = 0
	var grabber := _spawn_grabber()
	if grabber != null and _grabber_busy(grabber) and not on_floor_only:
		obj.queue_free()
		MenuTileStage.forget_press()
		var spawn_menu := _get_menu()
		if spawn_menu:
			Activity.note("Drop Item From Hand First")
		return
	# Before it enters the room: a mod dresses a thing as it does.
	if not _spawn_variant.is_empty():
		SystemModelRegistry.set_variant_of(obj, _spawn_variant)
		_spawn_variant = ""
	get_tree().current_scene.add_child(obj)
	obj.add_to_group("spawned")
	print("[Spawn] spawned %s (%s)" % [obj.name, type])
	# A thing too big to hold stands on the floor a stride away instead of being handed to
	# a hand (an arcade cabinet is 1.8 m tall and weighs what it weighs).
	var on_floor: bool = obj.has_method("spawns_on_floor") and bool(obj.call("spawns_on_floor"))
	# The menu's +Z is the side the player reads. This was `-basis.z * 0.5`, which
	# is half a meter BEHIND the panel: a thing no hand took appeared back there.
	obj.global_position = spawn_spot(global_transform, on_floor)
	if on_floor:
		obj.global_position.y = _floor_y()
	# Face the player. Nothing set the basis before this, so every object came
	# out on its scene-default heading wherever it was spawned. Yaw only: the
	# turn is about UP, so a console can never spawn pitched or rolled.
	#
	# The bare atan2 puts the object's +Z along `away`, which points its -Z at
	# the player — backwards, because these models front on +Z like the menu
	# panel does, not on Godot's -Z. The extra PI turns them round.
	if not get_viewport().use_xr:
		var eye := global_position
		if is_instance_valid(_camera):
			eye = _camera.global_position
		var away := obj.global_position - eye
		away.y = 0.0
		if away.length_squared() < 0.001:
			away = -global_transform.basis.z
		obj.global_rotation = Vector3(0.0, atan2(away.x, away.z) + PI, 0.0)
	# In a multiplayer session the host registers + broadcasts; a client's
	# local copy is converted into a spawn request the host executes (the copy
	# is freed, so a client can't receive it in hand — it spawns placed).
	NetworkManager.on_local_spawn(obj)
	# The rest of a stack of coins, under this one (after its design is on it and it is the room's; not on a netplay
	# client, whose copy has just gone: the host's coin comes alone).
	if stack > 1 and obj is ArcadeToken and is_instance_valid(obj) and not obj.is_queued_for_deletion():
		ArcadeCoinStack.attach(obj as ArcadeToken, stack)
		print("[Spawn] a stack of %d %s" % [stack, (obj as ArcadeToken).coin_key()])
	# Hand it over — except on a netplay client, whose local copy was just
	# queue_freed by on_local_spawn (the host mints the real one, placed).
	# A lead-type thing (a travel adapter, a power strip, an AC adapter: a Node3D
	# holding its pickable parts) says which part a hand takes; it used to be left
	# standing by the menu instead.
	var held: XRToolsPickable = null
	if is_instance_valid(obj):
		if obj is XRToolsPickable:
			held = obj as XRToolsPickable
		elif obj.has_method("spawn_hold_target"):
			held = obj.call("spawn_hold_target") as XRToolsPickable
	# Where the part a hand takes stands in the thing AS IT WAS MADE, before the
	# hand moves it: what flies out of the tile is a copy of the whole thing, and
	# it is flown so that this part of it meets the part in the hand.
	var held_rest := Transform3D.IDENTITY
	var spawned_at := obj.global_position if is_instance_valid(obj) else Vector3.INF
	if is_instance_valid(held) and held != obj and held.is_inside_tree():
		held_rest = obj.global_transform.affine_inverse() * held.global_transform
	if grabber != null and not NetworkManager.is_client() and not on_floor and held != null \
			and is_instance_valid(held):
		if held != obj:
			print("[Spawn] %s: handing over its %s" % [obj.name, held.name])
		_give_to_grabber(grabber, held, spawned_at)
		if held != obj:
			_trail_under_hand(obj, held, grabber)

	if is_instance_valid(obj):
		# What stood in the tile that was pressed leaves its box for the object.
		var left := MenuTileStage.take_pressed(obj)
		if not left.is_empty():
			SpawnFlight.start(left["thing"] as Node3D, left["at"] as Transform3D, obj,
				held if is_instance_valid(held) else null, held_rest)
		_teach_verbs(obj)
	else:
		MenuTileStage.forget_press()


## How far under the hand the rest of a lead starts, and how far above whatever is
## under the hand when that is nearer; and how far apart several ends hang.
const TRAIL_DROP := 0.3
const TRAIL_CLEAR := 0.03
const TRAIL_SPREAD := 0.04


## The rest of a lead handed over by one part (its other plugs, its body): hung
## just under the hand, resting on whatever is under it if that is nearer, so
## nothing starts out by the menu -- where it began at its scene's offset, up to
## 0.75 m from the held plug, could start inside a table or a wall and be pushed
## out of it, through the floor. Its rope is laid the frame after the spawn
## (CompositeCable, PowerCord), so it is laid round these places.
func _trail_under_hand(obj: Node3D, held: XRToolsPickable, grabber: Node) -> void:
	# The hand is where the held part is: a headset's hand, and on a desk the
	# place on the crosshair ray the part was just put (the desktop "hand" itself
	# is at the camera, and the rest hung under the player's eyes).
	var hand := (grabber as Node3D).global_position if grabber is XRToolsFunctionPickup else held.global_position
	var parts: Array[XRToolsPickable] = []
	for n in obj.find_children("*", "XRToolsPickable", true, false):
		var part := n as XRToolsPickable
		if part != held and not held.is_ancestor_of(part) and not part.is_ancestor_of(held):
			parts.append(part)
	if parts.is_empty():
		return
	var down := TRAIL_DROP
	var query := PhysicsRayQueryParameters3D.create(hand, hand + Vector3.DOWN * (TRAIL_DROP + TRAIL_CLEAR), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		down = maxf(hand.y - (hit["position"] as Vector3).y - TRAIL_CLEAR, 0.0)
	var across := global_transform.basis.x
	across.y = 0.0
	across = across.normalized() if across.length_squared() > 0.001 else Vector3.RIGHT
	for i in parts.size():
		var part := parts[i]
		part.global_position = hand + Vector3.DOWN * down \
			+ across * (float(i) - float(parts.size() - 1) * 0.5) * TRAIL_SPREAD
		if part is RigidBody3D:
			(part as RigidBody3D).linear_velocity = Vector3.ZERO
			(part as RigidBody3D).angular_velocity = Vector3.ZERO
	print("[Spawn] %s: %d other part(s) hung %.2f m under the hand%s" % [obj.name, parts.size(), down,
		" (resting on %s)" % (hit["collider"] as Node).name if not hit.is_empty() else ""])


## The floor under the player: the XR origin's height, or the world's zero when the
## camera is not under one.
func _floor_y() -> float:
	var cam := get_viewport().get_camera_3d()
	var node: Node = cam.get_parent() if cam != null else null
	while node != null:
		if node is XROrigin3D:
			return (node as XROrigin3D).global_position.y
		node = node.get_parent()
	return 0.0


## Both verbs on the left thumbstick (Tab on desktop), taught on the object the
## player just made: how to get the menu back, and — for anything with an
## options panel — that pointing at it opens that panel.
##
## Declared here rather than in each object's own script because it is one
## funnel and they are the same two rows every time. HeldHint counts uses and
## stops showing a row once it is learned, so this is not a permanent tax on
## every spawn.
func _teach_verbs(obj: Node3D) -> void:
	var has_options: bool = obj.has_method("toggle_options_ui") or obj is XRToolsPickable
	if not has_options:
		return
	var hint := HeldHint.for_node(obj)
	if hint == null:
		return
	hint.add_row(&"options_point", HeldHint.PLATFORM_BOTH,
		["quest_stick_l_press"] if _is_vr_runtime() else ["keyboard_tab_outline"],
		"Point and press {g} for options", HeldHint.WHEN_PLACED, true)

	# Over the object itself, clear of its own geometry — a TV or a console is
	# far taller than the hand-sized default offset, and the popup would open
	# inside it.
	hint.fit_above()

	# In hand: its own hint shows on the grab, and these rows ride along. Left
	# standing: show now, and again each time it is put down, which is when
	# "point at it" first means anything.
	if obj is XRToolsPickable:
		var pickable := obj as XRToolsPickable
		if not pickable.dropped.is_connected(_on_taught_object_dropped):
			pickable.dropped.connect(_on_taught_object_dropped)
		if not pickable.is_picked_up():
			hint.show_unheld()
	else:
		hint.show_unheld()


## Where the menu is, taught on the player rather than on the thing they just
## made — it is not that object's verb, and following the object put it on a
## console across the room. Pinned by the left hand in VR, which is the hand the
## button is on, and parked in the lower right of the view on desktop.
##
## One instance, reused: the row retires after HeldHint.LEARNED_AFTER uses, and
## a fresh popup per spawn would never accumulate the count.
func _show_menu_hint() -> void:
	var vr := _is_vr_runtime()
	var host: Node3D = (_left_ctrl as Node3D) if vr else (_camera as Node3D)
	if not is_instance_valid(host):
		return
	if not is_instance_valid(_menu_hint):
		_menu_hint = HeldHint.for_node(host)
		if _menu_hint == null:
			return
		_menu_hint.add_row(&"menu_open", HeldHint.PLATFORM_BOTH,
			(["xbox_button_view_outline"] if FrameController.is_frame(_left_ctrl) else ["quest_stick_l_press"]) if vr else ["keyboard_tab_outline"], "Menu",
			HeldHint.WHEN_PLACED)
		# Just above and ahead of the hand. On desktop, the lower-right corner of
		# the view: measured at 78% across and 80% down at the default 75 deg
		# FOV, where the first guess sat at 63/65 — in view, but the middle of
		# the screen rather than out of the way.
		_menu_hint.pin_to_host(
			Vector3(0.0, 0.10, -0.06) if vr else Vector3(0.72, -0.44, -0.95))
	_menu_hint.show_unheld()


# ── Welcome page ──────────────────────────────────────────────────────────────

## The welcome page (WelcomePanel), once per launch, once the room is ready and the
## loading curtain is down: in front of a player who can see it and act on it. Every
## launch while OPTIONS > General > Show Welcome Page at Start is on.
func _offer_welcome() -> void:
	if _welcome_offered:
		return
	_welcome_offered = true
	if not WelcomePanel.due():
		print("[Welcome] not shown: switched off (OPTIONS > General > Show Welcome Page at Start)")
		_release_held_hint()
		return
	# Nobody to read it, and a page's SubViewport has no business in a headless run.
	if DisplayServer.get_name() == "headless":
		print("[Welcome] not shown: headless")
		_release_held_hint()
		return
	var overlay := get_node_or_null("/root/LoadingOverlay")
	if overlay != null and overlay.is_active():
		print("[Welcome] due; waiting for the loading curtain")
		await overlay.overlay_hidden
	_show_welcome()
	if not is_instance_valid(_welcome):
		_release_held_hint()


## Stand the welcome page where the menu would open, replacing one already up.
func _show_welcome() -> void:
	if not is_instance_valid(_camera):
		push_warning("[Welcome] no camera to stand the page in front of; not shown")
		return
	if is_instance_valid(_welcome):
		_welcome.put_away("shown again")
	var forward := -_camera.global_transform.basis.z
	forward.y = 0.0
	if forward.length_squared() < 0.001:
		forward = Vector3.FORWARD
	forward = forward.normalized()
	_welcome = WelcomePanel.new()
	_welcome.name = "WelcomePanel"
	add_child(_welcome)
	_welcome.dismissed.connect(_on_welcome_dismissed)
	_welcome.show_in_front_of(_camera, forward, _menu_distance(forward),
		_controller_art(_left_ctrl), _controller_art(_right_ctrl))


## A hand's runtime controller model (ControllerModel's "ModelArt"), for the
## welcome page to show; null off a headset.
func _controller_art(ctrl: XRController3D) -> ControllerArt:
	if not is_instance_valid(ctrl):
		return null
	return ctrl.get_node_or_null("ModelArt") as ControllerArt


func _on_welcome_dismissed() -> void:
	_welcome = null
	_release_held_hint()


## ABOUT's "Show the welcome page again": put the menu away and stand the page
## where it was, whether or not it has been seen.
func _on_welcome_requested() -> void:
	print("[Welcome] asked for again from ABOUT")
	_hide_menu()
	_show_welcome()


## Whether the startup hint should wait: the page is up, or this launch has yet
## to decide about a page that is due.
func _welcome_holds_hint() -> bool:
	return is_instance_valid(_welcome) or (not _welcome_offered and WelcomePanel.due())


## Show the startup hint the welcome page held back, if it did.
func _release_held_hint() -> void:
	if not _hint_waits_for_welcome:
		return
	_hint_waits_for_welcome = false
	_show_menu_hint()


## Re-measure on every drop, not just at spawn: a console's lid can be open, a
## cartridge can be seated in a slot, and the silhouette that the popup has to
## clear is whatever it is now.
func _on_taught_object_dropped(pickable: Variant) -> void:
	var node := pickable as Node3D
	if not is_instance_valid(node):
		return
	var hint := node.get_node_or_null("HeldHint") as HeldHint
	if hint == null:
		return
	hint.fit_above()
	hint.show_unheld.call_deferred()


func _is_vr_runtime() -> bool:
	var xr := XRServer.find_interface("OpenXR")
	return xr != null and xr.is_initialized()


## `capture` takes the thing instead of the room: func(obj: Node3D, type: String).
## It is how a picture of a spawnable is made (build_for_picture): the SAME code
## builds it, so the picture is of what a press would give, and nothing is
## placed, announced to a session or handed to a hand.
func _on_spawn_requested(raw: String, capture: Callable = Callable()) -> void:
	# One of the player's own media, named by its file (MediaTokens): not a row
	# of the catalog, so not SpawnCatalog's to read.
	if MediaTokens.is_token(raw):
		await _spawn_medium(raw, capture)
		return
	# SpawnCatalog reads every prefixed token back (it writes them): this only
	# instantiates. A row asked for in one of its colors ("as:<variant>:...")
	# spawns as its own token, and _place_spawned gives the thing its color.
	var parsed := SpawnCatalog.parse_token(raw)
	# Kept on the call, not only on the controller: a picture's build waits on
	# model loads, and a real spawn made meanwhile must not get its color.
	var variant: String = parsed["variant"]
	if not capture.is_valid():
		_spawn_variant = variant
	var type: String = parsed["token"]
	var obj: Node3D
	# A PocketStation holding a card off the PlayStation's shelf: the card's id set
	# before it enters the tree, as a saved card comes back (TokenKind.MEMCARD).
	if raw.begins_with(SpawnMenuSpawnView.POCKETSTATION_CARD):
		var card_id := raw.substr(SpawnMenuSpawnView.POCKETSTATION_CARD.length())
		await ScenePersistence.acquire_scene(ScenePersistence.POCKETSTATION_SCENE)
		if not is_inside_tree() and not capture.is_valid():
			return
		var unit := ScenePersistence.load_scene(ScenePersistence.POCKETSTATION_SCENE).instantiate() as Node3D
		unit.set("family", SpawnMenuSpawnView.POCKETSTATION_FAMILY)
		unit.set("card_id", card_id)
		unit.set("card_label", card_id)
		print("[Spawn] a PocketStation holding card %s" % card_id)
		_deliver(capture, variant, unit, SpawnMenuSpawnView.POCKETSTATION_TOKEN)
		return
	match parsed["kind"]:
		SpawnCatalog.TokenKind.MODEL:
			var model_id: String = parsed["model_id"]
			# The row is the authority on which platform it belongs to, so the model and
			# the core cannot disagree. Only the placeholder — which belongs to no
			# platform — falls back to the systemid carried in the token.
			var platform := SystemModelRegistry.platform_of(model_id)
			var systemid: String = platform if not platform.is_empty() else String(parsed["systemid"])
			# Everything its build reads, off the main thread first (SpawnAssets): its shell's
			# GLB, which may still be warming this early in the session, its script, and the
			# units it comes with. Once held this never suspends.
			await SpawnAssets.acquire_system(model_id, systemid, type)
			# Gone while the model loaded. (A picture's build is not placed in the
			# room, so it does not need the controller to be in one.)
			if not is_inside_tree() and not capture.is_valid():
				return
			var sys := SYSTEM_SCENE.instantiate() as RetroSystem
			sys.systemid = systemid
			sys.model_id = model_id
			sys.model_variant = parsed["model_variant"]
			# The card's "Empty PC Tower" row is the case with nothing in it; the prebuilt PCs are rows of their own
			# (TokenKind.PC_PRESET). A PC spawned with no model named (a game's machine) is still a whole one.
			if SystemModelRegistry.current_id(model_id, systemid) == "pc_modular":
				sys.set_meta(RetroSystemModelPCModular.PRESET_META, "bare")
			_give_default_pc(sys)
			_deliver(capture, variant, sys, type)
			return
		# A machine that bolts onto a console.
		SpawnCatalog.TokenKind.EXPANSION:
			await SpawnAssets.acquire(SpawnAssets.of_expansion(parsed["expansion_id"], variant), type)
			if not is_inside_tree() and not capture.is_valid():
				return
			var unit := EXPANSION_SCENE.instantiate() as RetroExpansion
			unit.expansion_id = parsed["expansion_id"]
			_deliver(capture, variant, unit, type)
			return
		# What the hold sub-menu asked a lead to be: a key of RcaJack.PLUG_COLORS
		# for its plugs, and a length in metres. Both are set before the lead
		# enters the tree, which is when it tints its plugs and cuts its cord.
		SpawnCatalog.TokenKind.SPEAKER_CABLE:
			await ScenePersistence.acquire_type("speaker_cable")
			if not is_inside_tree() and not capture.is_valid():
				return
			var lead := ScenePersistence.instantiate("speaker_cable") as CompositeCable
			if lead != null:
				lead.plug_color_id = StringName(parsed["color"])
				if parsed["has_length"]:
					lead.cord_length = parsed["length"]
				_deliver(capture, variant, lead, "speaker_cable")
			return
		# A mains extension cable, cut to the length its row asked for before it
		# enters the tree (ExtensionCable._ready lays the rope).
		SpawnCatalog.TokenKind.EXTENSION_CABLE:
			await ScenePersistence.acquire_type("extension_cable")
			if not is_inside_tree() and not capture.is_valid():
				return
			var ext := ScenePersistence.instantiate("extension_cable") as ExtensionCable
			if ext != null:
				ext.cord_length = parsed["length"]
				_deliver(capture, variant, ext, "extension_cable")
			return
		# Bring an EXISTING card back into the room rather than minting a blank
		# one. The id is the card's filename, so the object lands already
		# pointing at the saves it left behind.
		SpawnCatalog.TokenKind.MEMCARD:
			var family: String = parsed["family"]
			var card_id: String = parsed["card_id"]
			# Memory that is a unit -- a Backup RAM Cartridge -- comes back as that
			# unit, its id set before it enters the tree the way a restore sets it.
			var memory_unit := ExpansionCatalog.unit_for_memory(family)
			if not memory_unit.is_empty():
				var held := EXPANSION_SCENE.instantiate() as RetroExpansion
				held.expansion_id = memory_unit
				held.card_id = card_id
				held.card_label = card_id
				_deliver(capture, variant, held, "expansion:%s" % memory_unit)
				return
			# By property rather than by class: this shelf serves both a MemoryCard
			# and an N64 ControllerPak, which share these three fields and no ancestor.
			var card := _card_scene_for(family).instantiate() as Node3D
			card.set("family", family)
			card.set("card_id", card_id)
			card.set("card_label", card_id)
			_deliver(capture, variant, card, "%s_memory_card" % family)
			return
		# A new blank card of that family.
		SpawnCatalog.TokenKind.BLANK_MEMCARD:
			var family: String = parsed["family"]
			var memory_unit := ExpansionCatalog.unit_for_memory(family)
			if not memory_unit.is_empty():
				var fresh := EXPANSION_SCENE.instantiate() as RetroExpansion
				fresh.expansion_id = memory_unit
				_deliver(capture, variant, fresh, "expansion:%s" % memory_unit)
				return
			var card := _card_scene_for(family).instantiate() as Node3D
			card.set("family", family)
			_deliver(capture, variant, card, type)
			return
		# A case by itself, empty (SPAWN > Objects, with the option on). Its models off the main thread first, as a
		# game's case has them.
		SpawnCatalog.TokenKind.CASE:
			var family: String = parsed["family"]
			var case_variant: String = parsed["case_variant"]
			if GameCaseModel.variant_contract(family, case_variant).is_empty():
				push_warning("[Spawn] no %s case '%s'" % [family, case_variant])
				return
			for path in GameCaseModel.model_paths(family, case_variant):
				await ModelWarmer.acquire(path)
			if not is_inside_tree():
				return
			var empty_case := GAME_CASE_SCENE.instantiate() as RetroGameCase
			empty_case.case_family = family
			empty_case.case_variant = case_variant
			_deliver(capture, variant, empty_case, "game_case")
			return
		# A receiver for one physical gamepad. The pad is set BEFORE _place_spawned
		# for the same reason the set's shell is: that call is what adds the child,
		# and the receiver prints its pad's name on its own case from _ready.
		SpawnCatalog.TokenKind.PAD_RECEIVER:
			var rx := PAD_RECEIVER_SCENE.instantiate() as PadReceiver
			rx.pad_guid = parsed["guid"]
			rx.pad_ordinal = parsed["ordinal"]
			var live := GamepadBindings.resolve_device(rx.pad_guid, rx.pad_ordinal)
			if live >= 0:
				rx.pad_name = str(GamepadBindings.identify_device(live)["name"])
			_deliver(capture, variant, rx, "pad_receiver")
			return
		# A set wearing a cabinet variant. Assigned BEFORE _place_spawned, which
		# is what calls add_child: RetroTV loads its shell from _ready, so a
		# tv_model set afterwards arrives too late and the set comes out as the
		# stock black box.
		SpawnCatalog.TokenKind.TV_SHELL:
			await SpawnAssets.acquire_tv(RetroTV.shell_scene_path(parsed["shell"]))
			if not is_inside_tree() and not capture.is_valid():
				return
			var shelled := TV_SCENE.instantiate() as RetroTV
			shelled.tv_model = parsed["shell"]
			shelled.start_source = parsed["input"]
			_deliver(capture, variant, shelled, "tv")
			return
		# A console stand. Its id BEFORE _place_spawned, which adds the child: the
		# stand builds its parts and its mount from the id in _ready.
		SpawnCatalog.TokenKind.CONSOLE_STAND:
			var stand := CONSOLE_STAND_SCENE.instantiate() as ConsoleStand
			stand.stand_id = parsed["stand_id"]
			_deliver(capture, variant, stand, "console_stand")
			return
		# A new formatted floppy: the image is written into the system's ROM folder (never over a file) and spawned as that disk.
		SpawnCatalog.TokenKind.PC_BLANK_FLOPPY:
			# Asked for its PICTURE (a tile, or its standing model): a disk of the same shape from the scratch folder. Writing one
			# into the ROM folder and putting it in the player's hand, as this once did on every menu open, is for a real spawn only.
			if capture.is_valid():
				var shown := BlankFloppy.picture_file(parsed["floppy"])
				if shown.is_empty():
					return
				await _on_spawn_cartridge_requested(shown, shown.get_file().get_basename(), parsed["systemid"], {}, capture)
				return
			var blank := BlankFloppy.create_in(BlankFloppy.folder_for(parsed["systemid"]), parsed["floppy"])
			if blank.is_empty():
				Activity.note("Could Not Write The Floppy Image")
				return
			await _on_spawn_cartridge_requested(blank, blank.get_file().get_basename(), parsed["systemid"])
			return
		# A prebuilt PC: the modular tower, told which preset to seat once it is in the room (its model does that).
		SpawnCatalog.TokenKind.PC_PRESET:
			var pc := SYSTEM_SCENE.instantiate() as RetroSystem
			pc.systemid = parsed["systemid"]
			pc.model_id = "pc_modular"
			pc.set_meta(RetroSystemModelPCModular.PRESET_META, parsed["preset"])
			_deliver(capture, variant, pc, "system")
			return
		# The PC Building Manual: a PDF the game writes into user://manuals/ the first time, spawned as a book.
		SpawnCatalog.TokenKind.PC_MANUAL:
			var manual_path := PcManual.ensure_file()
			if manual_path.is_empty():
				Activity.note("Could Not Write The Manual")
				return
			var manual := BOOK_SCENE.instantiate() as PDFBook
			manual.pdf_path = manual_path
			_deliver(capture, variant, manual, "book")
			return
		# A part of a PC: its id BEFORE it enters the tree, where it builds its body from it.
		SpawnCatalog.TokenKind.PC_PART:
			var pc_part := PC_PART_SCENE.instantiate() as PcPart
			pc_part.part_id = parsed["part_id"]
			_deliver(capture, variant, pc_part, "pc_part")
			return
		# An AC adapter, its id and its region's model BEFORE it enters the tree: it
		# builds its body, its plugs and its cords from them in _ready.
		SpawnCatalog.TokenKind.POWER_BRICK:
			await ScenePersistence.acquire_type("power_brick")
			if not is_inside_tree() and not capture.is_valid():
				return
			var brick := ScenePersistence.instantiate("power_brick") as PowerBrick
			brick.brick_id = parsed["brick_id"]
			brick.variant = parsed["variant"]
			_deliver(capture, variant, brick, "power_brick")
			return
		# A mod prop. The token IS the registered persistence type, so the thing that
		# spawns and the thing that is saved cannot drift apart — the scene and the
		# metadata stamp both come from ScenePersistence's own registry.
		SpawnCatalog.TokenKind.MOD:
			var mod_type: String = parsed["mod_type"]
			# A real one only: a tile's picture is of any mod object there is, and what is read here is kept.
			if not capture.is_valid():
				await SpawnAssets.acquire(SpawnAssets.of_mod_object(mod_type), type)
				if not is_inside_tree():
					return
			var prop := ScenePersistence._instantiate_mod_object(mod_type)
			if prop == null:
				push_warning("[mods] cannot spawn '%s' — no such registered object" % mod_type)
				return
			_deliver(capture, variant, prop, type)
			return
	# These tokens are the SAME strings ScenePersistence keys its restore table
	# by, on purpose. A new object needs a row there as well, or it spawns and
	# then vanishes on the next load; see the note on PLAIN_SCENES for the third
	# site (net_events.gd) that goes with them.
	match type:
		# The Family Computer Robot: R.O.B. in its colors, chosen before _ready builds it.
		"famicom_robot":
			await ScenePersistence.acquire_type(NesRob.SAVE_TYPE)
			obj = ScenePersistence.instantiate(NesRob.SAVE_TYPE)
			(obj as NesRob).variant = "hvc"
			_deliver(capture, variant, obj, NesRob.SAVE_TYPE)
			return
		# A whole set: nothing for a hand, every piece onto the nearest robot.
		"rob_gyro_set", "rob_block_set", "rob_gyro_set_hvc", "rob_block_set_hvc":
			# One piece, asked for by holding the set's tile: to the hand, as any
			# single thing comes (its id is the row's variant, not a color to stamp).
			var single := RobSets.piece_for(type, variant)
			if single != null:
				_spawn_variant = ""
				print("[Spawn] %s: the %s alone" % [type, variant])
				_deliver(capture, "", single, single.save_type())
				return
			if capture.is_valid():
				capture.call(RobSets.picture_piece(type), type)
				return
			var toward := global_transform.basis.z
			toward.y = 0.0
			var yaw := atan2(toward.x, toward.z) + PI if toward.length_squared() > 0.001 else 0.0
			var spot := Transform3D(Basis(Vector3.UP, yaw), spawn_spot(global_transform, false))
			for piece: RobPiece in RobSets.spawn(type, get_tree().current_scene, spot):
				NetworkManager.on_local_spawn(piece)
			return
		"tv":
			obj = TV_SCENE.instantiate() as Node3D
		"cartridge":
			obj = CART_SCENE.instantiate() as Node3D
		"memory_card":
			obj = MEMCARD_SCENE.instantiate() as Node3D
		"retro_controller":
			obj = RETRO_CONTROLLER_SCENE.instantiate() as Node3D
		"vb_controller":
			obj = VB_CONTROLLER_SCENE.instantiate() as Node3D
		"nes_controller":
			obj = NES_CONTROLLER_SCENE.instantiate() as Node3D
		"atari_2600_cx40":
			obj = A2600_JOYSTICK_SCENE.instantiate() as Node3D
		"atari_2600_cx30":
			obj = A2600_PADDLES_SCENE.instantiate() as Node3D
		"ps1_controller":
			obj = PS1_CONTROLLER_SCENE.instantiate() as Node3D
		"ps1_dualshock":
			obj = PS1_DUALSHOCK_SCENE.instantiate() as Node3D
		"retro_mouse":
			obj = RETRO_MOUSE_SCENE.instantiate() as Node3D
		"snes_mouse":
			obj = SNES_MOUSE_SCENE.instantiate() as Node3D
		"n64_mouse":
			obj = N64_MOUSE_SCENE.instantiate() as Node3D
		"c1351_mouse":
			obj = C1351_MOUSE_SCENE.instantiate() as Node3D
		"amiga500_mouse":
			obj = AMIGA500_MOUSE_SCENE.instantiate() as Node3D
		"amiga1000_mouse":
			obj = AMIGA1000_MOUSE_SCENE.instantiate() as Node3D
		"atari_st_mouse":
			obj = ATARI_ST_MOUSE_SCENE.instantiate() as Node3D
		"sony_mos1":
			obj = MSX_MOUSE_SCENE.instantiate() as Node3D
		"pc98_mouse":
			obj = PC98_MOUSE_SCENE.instantiate() as Node3D
		# A console maker's own mouse (ConsoleMouse): "console_mouse:<kind>".
		var mouse when mouse.begins_with(ConsoleMouse.SPAWN_PREFIX):
			obj = CONSOLE_MOUSE_SCENE.instantiate() as Node3D
			(obj as ConsoleMouse).kind = type.substr(ConsoleMouse.SPAWN_PREFIX.length())
		var board when board.begins_with(ConsoleKeyboard.SPAWN_PREFIX):
			obj = CONSOLE_KEYBOARD_SCENE.instantiate() as Node3D
			(obj as ConsoleKeyboard).kind = type.substr(ConsoleKeyboard.SPAWN_PREFIX.length())
		# A console maker's own special controller (ConsoleController): "console_controller:<kind>".
		var pad when pad.begins_with(ConsoleController.SPAWN_PREFIX):
			var pad_kind := type.substr(ConsoleController.SPAWN_PREFIX.length())
			if not capture.is_valid():
				await SpawnAssets.acquire([ConsoleController.model_of(pad_kind)], type)
				if not is_inside_tree():
					return
			obj = ConsoleController.make(pad_kind)
		# A console maker's multitap (ConsoleTap): "console_tap:<kind>".
		var tap when tap.begins_with(ConsoleTap.SPAWN_PREFIX):
			var tap_kind := type.substr(ConsoleTap.SPAWN_PREFIX.length())
			if not capture.is_valid():
				await SpawnAssets.acquire([ConsoleTap.model_of(tap_kind)], type)
				if not is_inside_tree():
					return
			obj = CONSOLE_TAP_SCENE.instantiate() as Node3D
			(obj as ConsoleTap).kind = tap_kind
		"sega_activator":
			if not capture.is_valid():
				await SpawnAssets.acquire([SegaActivator.MODEL], type)
				if not is_inside_tree():
					return
			obj = SEGA_ACTIVATOR_SCENE.instantiate() as Node3D
		"dreamcast_maracas":
			if not capture.is_valid():
				await SpawnAssets.acquire(DreamcastMaracas.models(), type)
				if not is_inside_tree():
					return
			obj = MARACAS_SCENE.instantiate() as Node3D
		"fmtowns_mouse":
			obj = FMTOWNS_MOUSE_SCENE.instantiate() as Node3D
		"dualshock4":
			obj = DUALSHOCK4_SCENE.instantiate() as Node3D
		"fmtowns_pad":
			obj = FMTOWNS_PAD_SCENE.instantiate() as Node3D
		"x68000_mouse":
			obj = X68000_MOUSE_SCENE.instantiate() as Node3D
		"sony_js55":
			obj = SONY_JS55_SCENE.instantiate() as Node3D
		"amsoft_jy2":
			obj = AMSOFT_JY2_SCENE.instantiate() as Node3D
		"hyperscan_controller":
			obj = HYPERSCAN_PAD_SCENE.instantiate() as Node3D
		"supracan_controller":
			obj = SUPER_ACAN_PAD_SCENE.instantiate() as Node3D
		"cdi_touchpad", "cdi_paddle", "cdi_gamepad", "cdi_commander", "cdi_thumbstick", \
		"cdi_mouse", "cdi_sony_mouse", "cdi_trackball", "cdi_roller":
			obj = (CDI_SCENES[type] as PackedScene).instantiate() as Node3D
		"vflash_controller":
			obj = VFLASH_PAD_SCENE.instantiate() as Node3D
		"loopy_controller":
			obj = LOOPY_PAD_SCENE.instantiate() as Node3D
		"gametank_controller":
			obj = GAMETANK_PAD_SCENE.instantiate() as Node3D
		"vectrex_control_panel":
			obj = VECTREX_PANEL_SCENE.instantiate() as Node3D
		"vectrex_light_pen":
			obj = VECTREX_PEN_SCENE.instantiate() as Node3D
		"vectrex_imager":
			obj = VECTREX_IMAGER_SCENE.instantiate() as Node3D
		"retro_multitap":
			obj = RETRO_MULTITAP_SCENE.instantiate() as Node3D
		"nes_four_score":
			obj = NES_FOUR_SCORE_SCENE.instantiate() as Node3D
		"famicom_four_players_adaptor":
			obj = FAMICOM_FOUR_PLAYERS_SCENE.instantiate() as Node3D
		"nes_satellite":
			obj = NES_SATELLITE_SCENE.instantiate() as Node3D
		"nes_satellite_receiver":
			obj = NES_SATELLITE_RX_SCENE.instantiate() as Node3D
		"ps_multitap":
			obj = PS_MULTITAP_SCENE.instantiate() as Node3D
		"ps2_multitap":
			obj = PS2_MULTITAP_SCENE.instantiate() as Node3D
		# The N64 pad. Its three paks are not here: they seat in a CONTROLLER
		# rather than a console, carry no port to pick, and reach the room as
		# PLAIN_SCENES rows through the ScenePersistence fallback below.
		"n64_controller":
			obj = N64_PAD_SCENE.instantiate() as Node3D
		"dk_bongos":
			obj = DK_BONGOS_SCENE.instantiate() as Node3D
		"keyboard_receiver":
			obj = KEYBOARD_RECEIVER_SCENE.instantiate() as Node3D
		"mouse_receiver":
			obj = MOUSE_RECEIVER_SCENE.instantiate() as Node3D
		"light_gun":
			obj = LIGHT_GUN_SCENE.instantiate() as Node3D
		# A cabinet's coins (ArcadeCoins): the RETRO XR token, a quarter, a 100 yen coin; the row's variant is the design.
		"arcade_token":
			obj = ArcadeToken.build()
		"coin_us_quarter":
			obj = ArcadeToken.build(ArcadeCoins.US_QUARTER)
		"coin_jp_100yen":
			obj = ArcadeToken.build(ArcadeCoins.JP_100_YEN)
		# A mod's coin (ModApi.add_coin): "coin:<kind>".
		var coin when coin.begins_with(ArcadeCoins.MOD_SPAWN_PREFIX):
			obj = ArcadeToken.build(type.substr(ArcadeCoins.MOD_SPAWN_PREFIX.length()))
		# A coin entry unit (ArcadeCoinEntry): "coin_entry:<kind>", the game's coins' and the mods'.
		var unit when unit.begins_with(ArcadeCoinEntry.SPAWN_PREFIX):
			obj = ArcadeCoinEntry.build(type.substr(ArcadeCoinEntry.SPAWN_PREFIX.length()))
		# Something to carry coins in (ArcadeCoinBucket): "coin_bucket:cup", "coin_bucket:pail"; the row's variant is what it holds.
		var bucket when bucket.begins_with(ArcadeCoinBucket.SPAWN_PREFIX):
			obj = ArcadeCoinBucket.build(type.substr(ArcadeCoinBucket.SPAWN_PREFIX.length()))
		_:
			# Everything ScenePersistence can restore is spawned from that same
			# table, so a new prop is one row there rather than a row and an arm. With the
			# background load on, its scene loads on a loader thread first (the room keeps drawing).
			await ScenePersistence.acquire_type(type)
			if not is_inside_tree() and not capture.is_valid():
				return
			obj = ScenePersistence.instantiate(type)
			if obj == null:
				# Any other type is treated as a bare systemid (default model).
				await SpawnAssets.acquire_system("", type, type)
				if not is_inside_tree() and not capture.is_valid():
					return
				var sys := SYSTEM_SCENE.instantiate() as RetroSystem
				sys.systemid = type
				_give_default_pc(sys)
				obj = sys
	if obj:
		_deliver(capture, variant, obj, type)


## A PC spawned bare is a whole one: the prebuilt PC of its card with a hard disk (a disk with no system boots a floppy or a disc
## directly; with a system and a game archive the startup menu asks, docs/dev/pc.md), not an empty case.
func _give_default_pc(sys: RetroSystem) -> void:
	if SystemIds.hardware_id(sys.systemid) != "dos" or sys.has_meta(RetroSystemModelPCModular.PRESET_META):
		return
	sys.systemid = SystemIds.systemid_for_folder(sys.systemid)
	sys.model_id = SystemModelRegistry.current_id(sys.model_id, sys.systemid)
	if not (sys.model_id.is_empty() or sys.model_id == "pc_modular"):
		return
	sys.set_meta(RetroSystemModelPCModular.PRESET_META, PcPresets.default_for(sys.systemid))


## Where a built thing goes: the room, or whoever asked for it instead.
func _deliver(capture: Callable, variant: String, obj: Node3D, type: String) -> void:
	if not capture.is_valid():
		_place_spawned(obj, type)
		return
	if obj == null:
		return
	if not variant.is_empty():
		SystemModelRegistry.set_variant_of(obj, variant)
	capture.call(obj, type)


## What a spawn token gives, built and NOT placed: for MenuThumbBaker, which
## takes its picture. Null for a token that builds nothing. The caller owns it.
func build_for_picture(token: String) -> Node3D:
	# Simple mode's game tile: the cabinet the game spawns as, not its board.
	if token.begins_with(CabinetAssembly.PICTURE):
		return await CabinetAssembly.build_picture(SYSTEM_SCENE, token)
	var box: Array = []
	await _on_spawn_requested(token, func(obj: Node3D, _type: String) -> void: box.append(obj))
	return box[0] as Node3D if not box.is_empty() else null


func _on_spawn_cartridge_requested(rom_path: String, game_label: String, systemid := "",
		options := {}, capture: Callable = Callable()) -> void:
	# Simple mode: the game in its cabinet, put together (CabinetAssembly), not its bare board.
	if AppPrefs.arcade_simple and CabinetAssembly.applies(systemid) and not rom_path.is_empty() \
			and not NetworkManager.is_client():
		await _spawn_cabinet_with_game(rom_path, systemid)
		return
	# A game that is a machine of its own (a Game & Watch): that machine, with the game in it (OwnGame).
	var machine := SystemModelRegistry.machine_for_game(systemid, rom_path)
	if not machine.is_empty():
		var token := SpawnCatalog.spawn_token(systemid, {"kind": "system", "model_id": machine})
		var made: Array = []
		await _on_spawn_requested(token, func(obj: Node3D, _type: String) -> void: made.append(obj))
		if made.is_empty():
			return
		if not is_inside_tree():
			(made[0] as Node3D).free()
			return
		(made[0] as Node3D).set_meta(OwnGame.WANTED, rom_path)
		print("[SpawnMenu] %s spawns as %s" % [rom_path.get_file(), machine])
		_place_spawned(made[0] as Node3D, "system")
		return
	# A figure's dump (an amiibo, a Skylander, ...) is a figure for its reader or base, not a cartridge.
	if FigureShelves.handles(systemid):
		var fig := FIGURE_SCENE.instantiate() as ToyFigure
		fig.systemid = systemid
		fig.rom_path = rom_path
		_place_spawned(fig, ToyFigure.KIND)
		return
	# The BS-X shell is not a bare cartridge, it is THE BS-X cartridge -- a shell
	# with a well in its roof that a memory pack goes into. Spawning it as a plain
	# cart gave a slab with nowhere to put a pack, so the one object the whole
	# Satellaview stack is built around could not be assembled from the library.
	#
	# Told by the file's header (BsxPack.kind_of): a pack can be a .sfc too.
	# A Super Game Boy is the same shape of problem and gets the same answer: its
	# dump is an ordinary Super Famicom .sfc filed in the snes folder among hundreds
	# of games, so what separates it from them is its internal header. ExpansionCatalog reads that, which also
	# settles which of the two adapters it is -- both Rev 1 and Rev 2 are an SGB1,
	# and only the 1998 cartridge is the other machine.
	#
	# Asked FIRST, so a dump the player can see in their library wins over the
	# copy installed as firmware. That is the one they chose, and the one whose
	# region and revision they can check by looking.
	if not rom_path.is_empty():
		var adapter := ExpansionCatalog.adapter_for_rom(rom_path)
		if not adapter.is_empty():
			# The dump's market is the unit's: a Japanese dump is the Japanese unit.
			var market_shell := ExpansionCatalog.variant_for_rom(adapter, rom_path)
			await SpawnAssets.acquire(SpawnAssets.of_expansion(adapter, market_shell), adapter)
			if not is_inside_tree():
				return
			var unit := EXPANSION_SCENE.instantiate() as RetroExpansion
			unit.expansion_id = adapter
			unit.rom_path = rom_path
			if not market_shell.is_empty():
				SystemModelRegistry.set_variant_of(unit, market_shell)
			print("[SpawnMenu] %s spawns as %s, shell %s" % [rom_path.get_file(), adapter,
				market_shell if not market_shell.is_empty() else "as it comes"])
			_place_spawned(unit, "expansion:%s" % adapter)
			return
	var bsx_kind := BsxPack.kind_of(rom_path) if systemid == "satellaview" else ""
	# Converted to run without the BS-X, so it is a Super Famicom cartridge.
	if bsx_kind == BsxPack.KIND_GAME:
		systemid = "snes"
	if bsx_kind == BsxPack.KIND_SHELL:
		await SpawnAssets.acquire(SpawnAssets.of_expansion("bsx_cart"), "bsx_cart")
		if not is_inside_tree():
			return
		var bsx := EXPANSION_SCENE.instantiate() as RetroExpansion
		bsx.expansion_id = "bsx_cart"
		bsx.rom_path = rom_path
		_place_spawned(bsx, "expansion:bsx_cart")
		return
	# Disc-based systems get a RetroDisc (same contract, disc-shaped body).
	# Two are in a caddy, each a subclass with its scene: the PSP's UMD and the V.Flash's V.Disc.
	# An arcade game's CHD is a disc too, though its board (the zip) is not: it goes in the CD-ROM bay
	# under the JAMMA bay.
	# A NAOMI GD-ROM game is its disc (for the drive) and its key chip (for the DIMM board): NaomiGdRom.
	# One rule with the tile's picture (SpawnForm), which asked only the system and so drew a board for a CHD.
	var arcade_disc := SpawnForm.is_arcade_disc(systemid, rom_path)
	var is_disc := SpawnForm.is_disc(systemid, rom_path)
	var disc_scene := UMD_DISC_SCENE if systemid == "psp" else (V_DISC_SCENE if systemid == "vflash" else DISC_SCENE)
	# The body GLB comes in on the loader threads before the cartridge is built:
	# RetroCartridge loads it synchronously in _ready, and a cold one froze the
	# headset for the length of the load. Free once it is held.
	var body := "" if arcade_disc else RetroCartridge.body_model_for(systemid, rom_path,
		str(options.get("body_region", "")), StringName(str(options.get("shell_preset", ""))))
	if not body.is_empty() and ResourceLoader.exists(body):
		await ModelWarmer.acquire(body)
	# And the PAL rear sticker a Super Famicom-shaped cartridge wears, likewise.
	var sticker := SnesCartShell.rear_sticker_file(body, systemid, rom_path)
	if not sticker.is_empty():
		await ModelWarmer.acquire(sticker)
	var cart := (disc_scene if is_disc else CART_SCENE).instantiate() as RetroCartridge
	cart.rom_path = rom_path
	cart.game_label = game_label
	cart.systemid = systemid
	# What the hold sub-menu forced; empty for a plain click.
	cart.shell_preset = StringName(str(options.get("shell_preset", "")))
	cart.shell_color = str(options.get("shell_color", ""))
	cart.shell_flake = bool(options.get("shell_flake", false))
	cart.body_region = str(options.get("body_region", ""))
	# Its medium, from the file (MediaForm): a C64 .crt a cartridge, a .tap a cassette.
	cart.media_kind = MediaForm.kind_for(systemid, rom_path)
	if MediaForm.has_rows(systemid):
		print("[Media] %s spawns as a %s (%s)" % [rom_path.get_file(), cart.media_kind, systemid])
	# A GD-ROM game spawns as its disc; its key chip has its own button on the game's row (_on_spawn_key_requested).
	_deliver(capture, "", cart, "disc" if is_disc else "cartridge")


## Simple mode: the cabinet built for the game, or the Morphing cabinet in the game's form, or for a NAOMI game the
## candy cabinet picked, on the floor a stride past the menu with the game and everything it needs in it, switched
## off. Nothing of it is seen until it is put together.
func _spawn_cabinet_with_game(rom_path: String, systemid: String) -> void:
	var sys := CabinetAssembly.make_cabinet(SYSTEM_SCENE, systemid, rom_path)
	await SpawnAssets.acquire_system(sys.model_id, sys.systemid, sys.model_id)
	await CabinetAssembly.warm(systemid, rom_path)
	if not is_inside_tree():
		sys.free()
		return
	print("[SimpleSpawn] %s spawns in %s" % [rom_path.get_file(), sys.model_id])
	# The tile's board does not fly out: the cabinet appears whole.
	MenuTileStage.forget_press()
	sys.visible = false
	_place_spawned(sys, "system", true)
	if not is_instance_valid(sys) or not sys.is_inside_tree():
		return
	var missing := await CabinetAssembly.assemble(sys, systemid, rom_path)
	if not missing.is_empty():
		Activity.note("The cabinet still needs %s" % ", ".join(PackedStringArray(missing)))


## A NAOMI GD-ROM game's key chip (the chip button on its row), into the hand like anything spawned.
func _on_spawn_key_requested(rom_path: String) -> void:
	var key := (load("res://Scenes/Objects/peripherals/naomi_key.tscn") as PackedScene).instantiate() as NaomiKey
	key.rom_path = rom_path
	_place_spawned(key, "peripheral")


## A disc game in the case it was sold in (the case button left of its title): GameCase picks the case from the
## game's market, its discs and its box-texture's shape; the case comes with every disc on its hub and the manual
## under the lid.
func _on_spawn_case_requested(rom_path: String, game_label: String, systemid: String) -> void:
	# Every disc the game shipped on has its seat; the ones not on this device stay empty.
	var discs := GameCase.disc_slots(rom_path, GameCase.disc_total_of(systemid, rom_path))
	# Its art: the three panels its scrape took, joined for the case picked below; else the one wrap.
	var panels := RetroGameCase.box_panel_paths(systemid, rom_path)
	var art := RetroGameCase.box_art_path(systemid, rom_path)
	var img: Image = null
	if panels.is_empty() and not art.is_empty():
		img = await RetroGameCase.decode_image(get_tree(), art)
	var size := Vector2i(img.get_width(), img.get_height()) if img != null else RetroGameCase.box_size(systemid, rom_path)
	var pick := GameCase.pick(systemid, GameCase.market_of(systemid, rom_path), discs.size(), size,
		GameCase.release_of(systemid, rom_path))
	# Its model files off the main thread, beside the art's decode: a plain load() of them when the case entered
	# the room froze a headset (the owner, 2026-11-23).
	var models := GameCaseModel.model_paths(str(pick["family"]), str(pick["variant"]))
	ModelWarmer.prefetch(Array(models))
	if not panels.is_empty():
		img = await RetroGameCase.decode_panels(get_tree(), panels, str(pick["variant"]), str(pick["family"]))
		if img == null and not art.is_empty():
			img = await RetroGameCase.decode_image(get_tree(), art)
	for path in models:
		await ModelWarmer.acquire(path)
	var c := GAME_CASE_SCENE.instantiate() as RetroGameCase
	c.rom_path = rom_path
	c.game_label = game_label
	c.systemid = systemid
	c.case_family = str(pick["family"])
	c.case_variant = str(pick["variant"])
	c.case_color = str(pick["color"])
	c.box_image = img
	_place_spawned(c, "game_case")
	await _landed(c)
	if is_instance_valid(c) and c.is_inside_tree() and not c.is_queued_for_deletion():
		c.spawn_contents_over_frames(discs)


## One of the player's media (`token` is MediaTokens'), made and put in the room,
## or handed to `capture` instead (a tile's picture, MenuThumbBaker). The eight
## signals the Media tab's rows speak all end here, so a row and a tile make the
## same thing.
func _spawn_medium(token: String, capture: Callable = Callable()) -> void:
	var parsed := MediaTokens.parse(token)
	if parsed.is_empty():
		print("[Spawn] %s is not a medium this build knows: nothing made" % token)
		return
	var kind := str(parsed[0])
	var path := str(parsed[1])
	var label := path.get_file().get_basename()
	var case_kind := MediaTokens.bare_of(kind)
	if not case_kind.is_empty():
		await _spawn_media_case(case_kind, path, capture)
		return
	var obj: Node3D = null
	var type := ""
	match kind:
		MediaTokens.BOOK:
			var book := BOOK_SCENE.instantiate() as PDFBook
			book.pdf_path = path
			obj = book
			type = "book"
		MediaTokens.POSTER:
			var poster := POSTER_SCENE.instantiate() as Poster
			poster.image_path = path
			obj = poster
			type = "poster"
		MediaTokens.VIDEO:
			var tape := TAPE_SCENE.instantiate() as VCRTape
			tape.video_path = path
			tape.video_label = label
			obj = tape
			type = "tape"
		MediaTokens.DVD:
			var disc := DVD_DISC_SCENE.instantiate() as DVDDisc
			disc.dvd_path = path
			disc.dvd_label = label
			obj = disc
			type = "dvd_disc"
		MediaTokens.CD:
			var cd := AUDIO_DISC_SCENE.instantiate() as AudioDisc
			cd.album_path = path
			cd.album_label = label
			obj = cd
			type = "audio_disc"
		MediaTokens.CASSETTE:
			var cassette := AUDIO_CASSETTE_SCENE.instantiate() as AudioCassette
			cassette.album_path = path
			cassette.album_label = label
			obj = cassette
			type = "audio_cassette"
		MediaTokens.RECORD:
			var lp := VINYL_RECORD_SCENE.instantiate() as VinylRecord
			lp.album_path = path
			lp.album_label = label
			obj = lp
			type = "vinyl_record"
	if obj != null:
		_deliver(capture, "", obj, type)


## A music CD in its jewel case, or a DVD in its keep case, the disc on the hub. The case's paper is the player's
## own pictures beside the album or the DVD, RetroXR's for whatever is missing (MediaCaseArt). For a picture
## (`capture`) the case is made closed and empty, as a game's case is.
##
## A boxed set (`set_paths`, in order: a season of DVDs, an album of two CDs) takes the case with a seat for
## each (MediaSets) and is named for the set; its art is the first disc's (all of a set wear the same).
func _spawn_media_case(kind: String, media_path: String, capture: Callable = Callable(),
		set_paths := PackedStringArray(), set_label := "") -> void:
	if not MediaCaseArt.is_kind(kind) or media_path.is_empty():
		return
	var family := MediaCaseArt.family_of(kind)
	var variant := MediaCaseArt.variant_of(kind)
	var label := media_path.get_file().get_basename()        # as the bare disc is named
	if set_paths.size() > 1:
		var boxed := MediaSets.case_for(kind, set_paths.size())
		if not boxed.is_empty():
			family = str(boxed.family)
			variant = str(boxed.variant)
			label = set_label if not set_label.is_empty() else label
			print("[SpawnMenu] boxed set '%s': %d discs in the %s %s case" % [label, set_paths.size(), family, variant])
	var models := GameCaseModel.model_paths(family, variant)
	ModelWarmer.prefetch(Array(models))
	var img := await MediaCaseArt.decode(self, kind, media_path, label, family, variant)
	for path in models:
		await ModelWarmer.acquire(path)
	var c := GAME_CASE_SCENE.instantiate() as RetroGameCase
	c.media_kind = kind
	c.media_path = media_path
	c.game_label = label
	c.case_family = family
	c.case_variant = variant
	c.box_image = img
	if capture.is_valid():
		c.for_picture = true
		_deliver(capture, "", c, "game_case")
		return
	_place_spawned(c, "game_case")
	await _landed(c)
	if is_instance_valid(c) and c.is_inside_tree() and not c.is_queued_for_deletion():
		c.spawn_contents_over_frames(set_paths if set_paths.size() > 1 else PackedStringArray([media_path]))


func _on_spawn_manual_requested(pdf_path: String) -> void:
	_spawn_medium(MediaTokens.make(MediaTokens.BOOK, pdf_path))


## A book from Kavita or Komga: a downloaded file or a kavita://chapter/<id> or
## komga://book/<id> stream, and whether its server reads it right to left (Kavita's
## reading profile or Manga library, Komga's series setting).
func _on_spawn_server_book_requested(pdf_path: String, right_to_left: bool) -> void:
	var book := BOOK_SCENE.instantiate() as PDFBook
	# Set before the path, so the first load is already the right way round.
	if right_to_left:
		book.reading_direction = PDFBook.ReadingDirection.RIGHT_TO_LEFT
		print("[SpawnMenu] server book reads right to left: %s" % pdf_path.get_file())
	book.pdf_path = pdf_path
	_place_spawned(book, "book")


func _on_spawn_poster_requested(image_path: String) -> void:
	_spawn_medium(MediaTokens.make(MediaTokens.POSTER, image_path))


func _on_spawn_video_requested(video_path: String) -> void:
	_spawn_medium(MediaTokens.make(MediaTokens.VIDEO, video_path))


func _on_spawn_dvd_requested(dvd_path: String) -> void:
	_spawn_medium(MediaTokens.make(MediaTokens.DVD, dvd_path))


func _on_spawn_media_case_requested(kind: String, media_path: String) -> void:
	_spawn_media_case(kind, media_path)


func _on_spawn_media_set_requested(kind: String, media_paths: PackedStringArray, label: String) -> void:
	if media_paths.is_empty():
		return
	_spawn_media_case(kind, media_paths[0], Callable(), media_paths, label)


func _on_spawn_cd_requested(album_path: String) -> void:
	_spawn_medium(MediaTokens.make(MediaTokens.CD, album_path))


func _on_spawn_cassette_requested(album_path: String) -> void:
	_spawn_medium(MediaTokens.make(MediaTokens.CASSETTE, album_path))


func _on_spawn_record_requested(album_path: String) -> void:
	_spawn_medium(MediaTokens.make(MediaTokens.RECORD, album_path))


## The comfort rows the player saved (OPTIONS > General), put on the rig once it is
## found. The rig is carried between rooms, so once is enough.
func _apply_saved_comfort() -> void:
	_on_turn_style_changed("SMOOTH" if AppPrefs.turn_smooth else "SNAP")
	_on_snap_angle_changed(AppPrefs.snap_turn_angle)
	_on_walk_speed_changed(AppPrefs.walk_speed)
	_on_height_offset_changed(AppPrefs.height_offset)
	print("[SpawnMenu] comfort applied: turn %s, snap %d deg, walk %.1f m/s, height %+.2f m, world scale %.2f, fov %d (turn=%s body=%s)"
		% ["smooth" if AppPrefs.turn_smooth else "snap", int(AppPrefs.snap_turn_angle), AppPrefs.walk_speed,
			AppPrefs.height_offset, AppPrefs.world_scale, int(AppPrefs.desktop_fov),
			_move_turn != null, _player_body != null])


func _on_turn_style_changed(value: String) -> void:
	if not _move_turn:
		return
	# XRToolsMovementTurn.TurnMode: SNAP = 1, SMOOTH = 2
	_move_turn.set("turn_mode", 1 if value == "SNAP" else 2)


func _on_snap_angle_changed(degrees: float) -> void:
	if _move_turn:
		_move_turn.set("step_turn_angle", degrees)


## MovementDesktopWalk restores the speed it saw when its key went down; the slider
## only moves with the menu open, so the two do not overlap.
func _on_walk_speed_changed(speed: float) -> void:
	for mover: Node in [_move_direct, _desktop_move_direct]:
		if mover:
			mover.set("max_speed", speed)


func _on_height_offset_changed(offset: float) -> void:
	if _player_body:
		_player_body.player_height_offset = offset


## How fast a held [ or ] moves the height offset, in metres a second.
const HEIGHT_KEY_RATE := 0.5
## The actions for lowering (true) and raising (false) the height offset.
const HEIGHT_KEY_ACTIONS := {true: &"desktop_height_down", false: &"desktop_height_up"}
## -1 while [ is held, +1 while ] is, else 0.
var _height_key_dir := 0


## A held [ / ] glides the height offset through the Height Offset slider's own path
## (pref, rig, and the slider if the menu is built); the pref is written once, on release.
## The press is taken from _unhandled_input, so a text field being typed in keeps it.
func _tick_height_key(delta: float) -> void:
	if _height_key_dir == 0:
		return
	if not Input.is_action_pressed(HEIGHT_KEY_ACTIONS[_height_key_dir < 0]):
		_height_key_dir = 0
		AppPrefs.save_prefs()
		print("[SpawnMenu] height offset %+.2f m from the keyboard, saved (body=%s)"
			% [AppPrefs.height_offset, _player_body != null])
		return
	var offset := clampf(AppPrefs.height_offset + _height_key_dir * HEIGHT_KEY_RATE * delta,
		AppPrefs.HEIGHT_OFFSET_MIN, AppPrefs.HEIGHT_OFFSET_MAX)
	if offset == AppPrefs.height_offset:
		return
	AppPrefs.height_offset = offset
	_on_height_offset_changed(offset)
	var spawn_menu := _get_menu()
	if spawn_menu and spawn_menu.options_view():
		spawn_menu.options_view().show_height_offset(offset)


func _on_fov_changed(degrees: float) -> void:
	_fov_base = degrees
	_apply_desktop_fov()


func _on_zoom_changed(factor: float) -> void:
	QualityManager.set_zoom(factor)
	_apply_desktop_fov()


## The desktop camera's field of view: the slider's, brought in by the zoom. A headset
## has neither -- its field of view is the lenses' -- so it is left alone there.
func _apply_desktop_fov() -> void:
	if _camera == null or get_viewport().use_xr:
		return
	_camera.fov = DesktopWindow.zoomed_fov(_fov_base, QualityManager.zoom)


func _on_world_scale_changed(factor: float) -> void:
	_apply_world_scale(factor)


## Apply the world scale to both play modes. VR scales the tracked eye height +
## IPD natively via XRServer.world_scale (so the room towers over you). Desktop
## has a fixed camera that world_scale does NOT move, so scale its rest eye height
## directly — in VR the HMD overwrites the camera transform each frame, so setting
## it there is harmless.
##
## Passthrough is the exception and is pinned to 1.0. world_scale multiplies the
## tracked head position, so at 0.8 one real metre of walking advances the virtual
## viewpoint only 0.8 m while the real room slides past at a full metre. The two
## disagree by 20% of every step, which reads as the objects on the floor
## drifting along with you. Registration with a room you can see is only possible
## at 1:1.
func _apply_world_scale(factor: float) -> void:
	_world_scale = factor
	XRServer.world_scale = 1.0 if _in_passthrough() else factor
	if _camera:
		_camera.transform.origin.y = _base_eye_height * XRServer.world_scale


## The scene id is claimed before the transition starts, so this is already true
## by the time the rig's deferred setup runs — unlike the interface's blend mode,
## which PassthroughInit only sets afterwards.
func _in_passthrough() -> bool:
	var sm := get_node_or_null("/root/SceneManager")
	return sm != null and sm.current_scene_id == "passthrough"


## Slide vs teleport. LocomotionManager owns the exclusivity — both verbs sit on
## the left stick, so enabling one has to disable the other.
func _on_locomotion_mode_changed(teleport: bool) -> void:
	if _locomotion_manager:
		_locomotion_manager.set_teleport_mode(teleport)


## Whether the sticks work in passthrough. The block belongs to the passthrough
## room — it is the thing that knows passthrough actually came up — so the switch
## is handed to whatever room is standing and every other room ignores it. Nothing
## to do on entering passthrough later: PassthroughInit reads the pref itself.
func _on_passthrough_locomotion_changed(_enabled: bool) -> void:
	var scene := get_tree().current_scene
	if scene != null and scene.has_method("refresh_locomotion"):
		scene.call("refresh_locomotion")


## Whether the real room hides what is behind it: handed to the standing room for
## the locomotion switch's reason. PassthroughInit's RealRoom reads the pref itself
## when passthrough comes up.
func _on_passthrough_occlusion_changed(_enabled: bool) -> void:
	var scene := get_tree().current_scene
	if scene != null and scene.has_method("refresh_occlusion"):
		scene.call("refresh_occlusion")


## Plain passthrough or the room read too: handed to the standing room as the
## two switches above.
func _on_passthrough_spatial_changed(_enabled: bool) -> void:
	var scene := get_tree().current_scene
	if scene != null and scene.has_method("refresh_spatial"):
		scene.call("refresh_spatial")


## Flat furniture or the scanned mesh: handed to the standing room, as above.
func _on_passthrough_room_mesh_changed(_enabled: bool) -> void:
	var scene := get_tree().current_scene
	if scene != null and scene.has_method("refresh_room_shape"):
		scene.call("refresh_room_shape")


## Space Setup, from the OPTIONS button. The passthrough room is the one with a
## RealRoom to open it and read the room again after; anywhere else the player
## is told to go there. What cannot be done is said in the menu.
func _on_room_setup_requested() -> void:
	var scene := get_tree().current_scene
	var why := "Go to the passthrough room to set up your room."
	if scene != null and scene.has_method("request_room_setup"):
		why = str(scene.call("request_room_setup"))
	var spawn_menu := _get_menu()
	if not why.is_empty() and spawn_menu != null:
		Activity.note(why, ActivityLog.Tone.INFO, 4.0)


func _on_aim_crosshair_changed(enabled: bool) -> void:
	# Anything that paints a dot where it is aiming follows this switch — the ray
	# gun and the Wii Remote both do, and for the same reason. This is only the
	# live half: each reads AppPrefs.aim_crosshair itself as it enters the room.
	for node in get_tree().get_nodes_in_group("spawned"):
		if "show_laser_dot" in node:
			node.set("show_laser_dot", enabled)


func _on_xr_display_mode_changed(_mode: int) -> void:
	for ctrl: XRController3D in [_left_ctrl, _right_ctrl]:
		if is_instance_valid(ctrl) and ctrl.has_method("refresh_xr_display_mode"):
			ctrl.call("refresh_xr_display_mode")


## Every plate and strip in the room swaps its receptacles, and every travel
## adapter its prongs, with what was plugged in kept in (MainsSplice); the menu
## re-sorts its Power tab so the region's own cords come first. Nothing to apply
## at startup: each reads AppPrefs.mains_region as it enters the tree.
func _on_mains_region_changed(region: String) -> void:
	MainsSplice.change_region(get_tree(), region)
	var spawn_menu := _get_menu()
	if spawn_menu != null:
		spawn_menu.spawn_view().refresh_power_tab()


func _on_controller_hands_changed(_enabled: bool) -> void:
	# ControllerModel.draw_hands is AppPrefs.controller_hands' own (its setter).
	# Only the device hand follows this switch — the controller art fades on any
	# grab either way, so forcing it visible here would pop it back mid-hold.
	for ctrl in XrControllers.all(get_tree()):
		if ctrl is ControllerModel:
			ctrl.refresh_device_hand()


func _on_controller_bindings_changed() -> void:
	for node in get_tree().get_nodes_in_group(ControllerBindings.CONSUMER_GROUP):
		node.call("reload_bindings")


## The host's notification HUD. Built once, alongside PerfHud and for the same
## reasons: this node already owns the camera and the player-mounted UI, and the
## rig's lifetime is the right one.
##
## It stays empty and invisible for anyone who never hosts, so it costs a
## viewport and nothing else until something actually happens.
func _build_hud_toasts() -> void:
	if _hud_toasts != null or _camera == null:
		return
	_hud_toasts = HudToasts.create(_camera)
	_camera.add_child(_hud_toasts)
	_net_notifier = NetHudNotifier.new()
	_net_notifier.name = "NetHudNotifier"
	add_child(_net_notifier)
	_net_notifier.setup(NetworkManager, _hud_toasts.stack())
	Activity.job_changed.connect(_say_outcome_on_hud)
	_watch_updates()


## The HUD's word that a newer release is out, so a player who never opens the menu
## still hears it; the menu's banner is where they answer. The service announces
## once per run, so a room change that rebuilds this node asks it again instead.
func _watch_updates() -> void:
	var svc := get_node_or_null("/root/AppUpdate") as AppUpdateService
	if svc == null:
		return
	if not svc.announced.is_connected(_announce_update):
		svc.announced.connect(_announce_update)
	if svc.state == AppUpdateService.State.AVAILABLE and svc.wants_attention():
		_announce_update()


## With the menu closed there is no status line to read: a background job that
## ends then (a download, a sync, a scrape) says so once on the HUD. Only how it
## ended; nothing is shown while it runs, and nothing at all with the menu open,
## where the status line and the Activity page have it.
func _say_outcome_on_hud(key: String) -> void:
	if _hud_toasts == null or _viewport_node.visible:
		return
	var job := Activity.job(key)
	var state := int(job.get("state", -1))
	if state != ActivityLog.State.DONE and state != ActivityLog.State.FAILED:
		return
	var failed := state == ActivityLog.State.FAILED
	var detail := str(job["detail"])
	_hud_toasts.stack().notify("activity:" + key, String.chr(MenuIcons.ERROR if failed else MenuIcons.CHECK),
		str(job["title"]) + ((": " + detail) if not detail.is_empty() else ""), -1.0,
		MenuToasts.DWELL_FAIL if failed else MenuToasts.DWELL_INFO)
	print("[SpawnMenu] menu closed: %s said on the HUD (%s)" % [key, "failed" if failed else "done"])


func _announce_update() -> void:
	var svc := get_node_or_null("/root/AppUpdate") as AppUpdateService
	if svc == null or _hud_toasts == null:
		return
	_hud_toasts.stack().notify("update:available", "⬆️",
		"RetroXR %s is available — open the menu to update." % svc.available_version(),
		-1.0, 10.0)


## The performance HUD. Built on first use — every section can be off, and most
## sessions never turn one on — and told to re-read AppPrefs after that.
func _on_hud_changed() -> void:
	if _perf_hud == null:
		if _camera == null:
			return
		_perf_hud = PerfHud.new()
		_perf_hud.name = "PerfHud"
		_camera.add_child(_perf_hud)
		_perf_hud.setup(_camera, _left_ctrl)
		return
	_perf_hud.apply_settings()


# ── Scene management ──────────────────────────────────────────────────────────

func _on_scene_change_requested(scene_id: String) -> void:
	var sm := get_node_or_null("/root/SceneManager")
	if not sm:
		return
	_hide_menu()
	sm.change_scene(scene_id)


## The MODS tab's Apply button. A restart quits at the end of this frame; a live
## apply rebuilds this room and mounts the new mods between the old room and the
## new one (SceneManager.reload_room), so the menu closes as for a room change.
func _on_mods_apply_requested(restart: bool) -> void:
	var sm := get_node_or_null("/root/SceneManager")
	if sm == null:
		return
	var why: String = sm.restart_app() if restart else sm.reload_room(_apply_mods_live)
	if not why.is_empty():
		var spawn_menu := _get_menu()
		if spawn_menu != null:
			Activity.note(why, ActivityLog.Tone.FAILED, ActivityLog.NOTE_FAIL_SECONDS, "mods:apply")
		return
	if not restart:
		_hide_menu()


## Apply Theme was pressed. The menu is built from its theme, so it is built
## again, in place. (It was the room that was reloaded at first, which did
## nothing: the rig, and the menu on it, are carried across a reload.) Not while
## something the menu owns is still coming down.
func _on_theme_apply_requested() -> void:
	var spawn_menu := _get_menu()
	if spawn_menu == null:
		return
	var why: String = spawn_menu.busy_reason()
	if not why.is_empty():
		print("[MenuTheme] not applied yet: %s" % why)
		Activity.note("%s The new theme shows after that, or at the next start." % why, ActivityLog.Tone.BUSY, ActivityLog.NOTE_FAIL_SECONDS, "theme:apply")
		return
	_rebuild_menu("options")


## Runs between the rooms. A mod that mounted and failed to register is said out
## loud: its page has the reason, but nobody is looking at the page now.
func _apply_mods_live() -> void:
	_apply_mods_and_report()
	# A mod that adds or takes away a menu page or theme: the menu is built
	# with those, so it is built again once the room is back.
	if _menu_mod_signature() != _menu_signature:
		print("[SpawnMenu] the mods changed the menu's pages or themes")
		_rebuild_menu.call_deferred("mods")


func _apply_mods_and_report() -> void:
	for rec: ModRecord in Mods.apply_live():
		# LOADED, or switched off / removed on purpose (unloaded live).
		if rec.status == ModRecord.Status.LOADED or (rec.unloaded and not rec.loaded):
			continue
		var msg := "%s did not load: %s" % [rec.manifest.name, rec.reason]
		if _hud_toasts != null:
			_hud_toasts.stack().notify("mods:failed:" + rec.id, "❌", msg, -1.0,
				MenuToasts.DWELL_FAIL)
		else:
			push_warning("[mods] " + msg)


## Load a slot belonging to `room_id` — the room whose grid the player is looking
## at, which is not always the room they are standing in.
##
## A slot is a list of world poses struck against ONE room, so loading one from
## somewhere else means travelling there first; otherwise its objects are spawned
## into whatever room is standing, over the top of that room's own. The arrival
## runs the load itself: scene_ready fires _autoload_slot, which reads exactly the
## slot claimed here.
##
## Standing in the room already, no transition runs, so nothing else puts a
## loading screen over the restore: see _on_slot_load_progress.
func _on_slot_load(slot_id: String, room_id: String) -> void:
	var sm := get_node_or_null("/root/SceneManager")
	if sm != null and sm.current_scene_id != room_id:
		sm.set_active_slot(slot_id, room_id)
		sm.change_scene(room_id)
		return
	var persistence := ScenePersistence.new(room_id)
	persistence.restore_progress.connect(_on_slot_load_progress.bind(room_id))
	_slot_loads_in_flight += 1
	var loaded := await persistence.load_slot_async(get_tree().current_scene, slot_id)
	_slot_loads_in_flight -= 1
	# Counted, not ended by whichever load returns: a second Load pressed over the
	# first stands the first down (ScenePersistence._restore_generation), and it
	# returns while the second is still building the room.
	if _slot_loads_in_flight == 0 and has_node("/root/LoadingOverlay"):
		LoadingOverlay.end(SLOT_LOAD_OWNER)
	if not loaded:
		return
	if sm:
		sm.set_active_slot(slot_id, room_id)
	var spawn_menu := _get_menu()
	if spawn_menu:
		spawn_menu.rebuild_states_grid()


## The loading screen's owner for a slot loaded into the room already standing.
const SLOT_LOAD_OWNER := &"slot_load"
var _slot_loads_in_flight := 0


## The same screen a room change ends on, for a restore that has no room change
## in front of it: the room used to be emptied and rebuilt in plain view.
##
## Raised by the restore's first report rather than by the button. That report is
## made once the room has been cleared and before anything is built into it, with
## no frame drawn in between, so the screen is up before the empty room can be
## seen — and a load that never gets that far does not flash it at nothing: Clean
## Room only clears, and a slot file that will not read leaves the room standing.
func _on_slot_load_progress(done: int, total: int, room_id: String) -> void:
	if not has_node("/root/LoadingOverlay"):
		return
	LoadingOverlay.begin(SLOT_LOAD_OWNER, "LOADING  %s" % RoomCatalog.title_of(room_id))
	_on_restore_progress(done, total)


## Only the room you are standing in can be written into a slot — anywhere else
## the current scene's contents are not what that slot describes. The view drops
## the Save buttons in that case, so this is the backstop rather than the rule.
func _on_slot_save(slot_id: String, room_id: String) -> void:
	if ScenePersistence.is_readonly_slot(slot_id) or not _in_room(room_id):
		return
	var persistence := ScenePersistence.new(room_id)
	persistence.save_slot(get_tree().current_scene, slot_id)
	_take_slot_picture(persistence.thumbnail_path(slot_id))


func _on_slot_delete(slot_id: String, room_id: String) -> void:
	if ScenePersistence.is_readonly_slot(slot_id):
		return
	var persistence := ScenePersistence.new(room_id)
	persistence.delete_slot(slot_id)
	var sm := get_node_or_null("/root/SceneManager")
	if sm and sm.active_slot(room_id) == slot_id:
		sm.set_active_slot("clean", room_id)
	var spawn_menu := _get_menu()
	if spawn_menu:
		spawn_menu.rebuild_states_grid()


func _on_slot_create(room_id: String) -> void:
	if not _in_room(room_id) or ScenePersistence.swapping:
		return
	var persistence := ScenePersistence.new(room_id)
	var user_count := persistence.get_slots().filter(func(s: Dictionary) -> bool:
		return not s.get("readonly", false)
	).size()
	var slot_name := "State %d" % (user_count + 1)
	var new_id := persistence.create_new_slot(get_tree().current_scene, slot_name)
	var sm := get_node_or_null("/root/SceneManager")
	if sm:
		sm.set_active_slot(new_id, room_id)
	var spawn_menu := _get_menu()
	if spawn_menu:
		spawn_menu.rebuild_states_grid()
	_take_slot_picture(persistence.thumbnail_path(new_id))


## The slot's picture, taken a frame after the save with the menu left out of it,
## then the cards repainted to show it.
func _take_slot_picture(path: String) -> void:
	if not await SceneThumbnail.capture(path):
		return
	var spawn_menu := _get_menu()
	if spawn_menu:
		spawn_menu.refresh_scene_pictures()


## The SCENE tab's cards came up: the active slot's picture is taken again when
## the autosave has written the slot since. Here and not at the autosave, which
## would draw the room a second time in the middle of play (SceneThumbnail).
func _refresh_room_picture() -> void:
	var path := stale_room_picture()
	if not path.is_empty():
		_take_slot_picture(path)


## The picture file of the slot this room is standing on, when it is owed one:
## empty for a readonly slot, a room still arriving, or a client in a host's.
func stale_room_picture() -> String:
	var sm := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("SceneManager")
	if sm == null or sm.is_net_client():
		return ""
	var room: String = sm.current_scene_id
	if not sm.room_has_slots(room) or not sm.is_scene_content_ready(room):
		return ""
	var slot: String = sm.active_slot(room)
	if ScenePersistence.is_readonly_slot(slot):
		return ""
	var path := ScenePersistence.new(room).thumbnail_path(slot)
	return path if SceneThumbnail.is_stale(path) else ""


## Whether the player is standing in the room a slot belongs to.
func _in_room(room_id: String) -> bool:
	var sm := get_node_or_null("/root/SceneManager")
	return sm != null and sm.is_room_ready(room_id)


func _on_slot_rename(slot_id: String, new_name: String, room_id: String) -> void:
	ScenePersistence.new(room_id).rename_slot(slot_id, new_name)
	var spawn_menu := _get_menu()
	if spawn_menu:
		spawn_menu.rebuild_states_grid()


func _on_auto_save_changed(enabled: bool) -> void:
	var sm := get_node_or_null("/root/SceneManager")
	if sm:
		sm.auto_save_on_switch = enabled
