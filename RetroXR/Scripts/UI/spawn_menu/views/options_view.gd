## SpawnMenuOptionsView — the menu's OPTIONS tab: comfort settings, the on/off
## switches, and the RomM / ScreenScraper server setup.
##
## Unlike the other tabs this one is a control surface over services the menu
## owns, so it is handed them by setup() rather than reaching for them. What it
## cannot do itself it asks for by signal; the comfort rows all report upward,
## because applying them means touching the XR rig.
class_name SpawnMenuOptionsView
extends VBoxContainer

## The active sub-tab's scroll changed — the menu drives thumbstick scrolling
## from this, the same way the CORES view reports its own sub-tabs.
signal scroll_changed(scroll: ScrollContainer)
## Another menu theme was picked: the menu is to be built again with it.
signal menu_theme_picked(theme_id: String)

signal turn_style_changed(value: String)
signal snap_angle_changed(degrees: float)
signal walk_speed_changed(speed: float)
signal height_offset_changed(offset: float)
signal fov_changed(degrees: float)
signal zoom_changed(factor: float)
signal world_scale_changed(scale: float)
signal auto_save_changed(enabled: bool)
## A performance HUD switch moved. Carries nothing: the controller re-reads
## AppPrefs, so five switches and a mount are one signal rather than six.
signal hud_changed
signal aim_crosshair_changed(enabled: bool)
## True to aim a teleport with the left stick, false to slide with it.
signal locomotion_mode_changed(teleport: bool)
## Whether the sticks keep working while passthrough is on. Only the passthrough
## room can act on it, so the controller hands it to whatever room is standing.
signal passthrough_locomotion_changed(enabled: bool)
signal passthrough_occlusion_changed(enabled: bool)
signal passthrough_spatial_changed(enabled: bool)
signal room_setup_requested
signal passthrough_room_mesh_changed(enabled: bool)
signal xr_display_mode_changed(mode: int)
signal controller_hands_changed(enabled: bool)
## The system filter was toggled — the CORES download list is built from it.
signal system_filter_changed
## Ask the menu to re-read the RomM platform list. It owns the result, because
## the cartridge browser reads it too.
signal romm_platforms_requested
## The "Enable RomM library" switch moved, either way.
signal romm_enabled_changed

# Services, injected by setup(). Named exactly as the menu names them so the
# rows below read the same as they did when they lived there.
var romm_config: RommConfig = null
var romm_client: RommClient = null
var romm_catalog: RommCatalog = null
var romm_cache: RommCacheManifest = null
var romm_art: RommArtCache = null
var scraper_config: ScraperConfig = null
var _scrape_queue: ScrapeQueue = null
var _scrape_threads_label: Label = null
var web_server: WebFileServer = null
var _server_toggle: VRToggle = null
## Read here like its siblings; this one was fetched off the menu at the point
## of use instead, which is the drift the others avoid.
var romm_downloader: RommDownloader = null

## The menu, for the two things this view reads rather than owns: the RomM
## platform map (shared with the cartridge browser) and the toast stack. Typed
## as Node, not SpawnMenu2D — the two classes would otherwise name each other,
## which GDScript resolves badly.
var _menu: Node = null

var _server_address_label: Label = null
var _romm_status_label: Label = null
var _storage_usage_label: Label = null
## The Storage page's SPACE USED list and CACHES rows (kind -> {size: Label,
## button: Button}), filled in by a scan the player asks for (_measure_storage).
var _space_used_box: VBoxContainer = null
var _cache_rows: Dictionary = {}
var _storage_measuring := false
var _storage_measure_again := false
## The measure's own thread: never the worker pool (see _measure_storage).
var _storage_thread: Thread = null
## Measures started by this view, for the log and storage_caches_tests.
var _storage_measures := 0
## The Storage page's Scan now button: nothing is measured until it is pressed.
var _storage_scan_btn: Button = null
## The scan's job on the Activity page.
const STORAGE_SCAN_KEY := "storage:scan"
var _cache_total := 0
## The Storage page's last scan and which categories are ticked. Held rather than
## rescanned on confirm, so what gets deleted is what was shown.
var _cleanup_panel: VBoxContainer = null
var _cleanup_found: Dictionary = {}
var _cleanup_selected: Dictionary = {}
## Both the scan and the removal run off the main thread — see the note above
## _on_cleanup_scan_pressed. One at a time, and joined before the view goes.
var _cleanup_thread: Thread = null
var _cleanup_busy := false
var _cleanup_scan_btn: Button = null
## [Control, Callable] pairs: passthrough rows and what each needs of the headset.
var _support_rows: Array = []
## "Sync all now" doubles as "Stop syncing" while anything is running.
var _romm_sync_btn: Button = null
## Entries are {sid: String, full: bool}. One queue for the whole app: a second
## caller reaching straight for sync_platform while a sync runs would have its
## request dropped, not deferred.
var _romm_sync_queue: Array[Dictionary] = []

var _tabs: TabContainer = null
## OPTIONS > General > Show Welcome Page at Start, kept to follow the page's own
## "Don't Show Again".
var _welcome_toggle: VRToggle = null
var _pages: Array[ScrollContainer] = []
## Each page's column of rows, in tab order: what MenuSettingGrid lays out.
var _page_boxes: Array[VBoxContainer] = []
## The Console Names dropdown, reselected when the outlet region moves an unpicked one.
var _region_names_drop: VRDropdown = null
## The Player Name field, whose placeholder shows the automatic name.
var _player_name_edit: LineEdit = null

# Kept so a pairing (typed or scanned) can show its result in the fields the
# player is looking at, rather than waiting for the view to be rebuilt.
var _romm_scheme_note: Label = null
var _romm_url_edit: LineEdit = null
var _romm_token_edit: LineEdit = null
var _romm_pass_edit: LineEdit = null
var _qr_overlay: QrScanOverlay = null
var _last_scan_frame: int = -1

const SCAN_BTN_WIDTH := 64

## Width of the build plate's field-name column, so the values sit in a column.
const PLATE_FIELD_W := 120

# Only one sign-in method applies at a time, so the other one's rows are hidden
# rather than left there to be filled in and quietly ignored.
var _romm_mode_drop: VRDropdown = null
var _romm_token_rows: Array[Control] = []
var _romm_basic_rows: Array[Control] = []

# RetroAchievements. Same hide-the-unused-method idiom as RomM above.
var _ra_mode_drop: VRDropdown = null
var _ra_password_rows: Array[Control] = []
var _ra_token_rows: Array[Control] = []
var _ra_user_edit: LineEdit = null
var _ra_password_edit: LineEdit = null
var _ra_token_edit: LineEdit = null
var _ra_status_label: Label = null
var _ra_signin_btn: Button = null
var _ra_last_signin_frame: int = -1

# The DEBUG page's audio queue depth. Held so the field can be rewritten with
# what the mixer actually took, which is how its clamp becomes visible.
var _audio_buffer_edit: LineEdit = null
var _audio_buffer_hint: Label = null


## Tabs that share one chip where the theme draws tabs as a single row: the
## servers the game connects to (RomM's games and saves, Kavita's and Komga's
## books), each still its own page under it. Titles as `_page` names them.
const TAB_GROUPS := {
	"Connectors": ["RomM", "Kavita", "Komga", "Jellyfin", "Subsonic"],
}


static func create(menu: Node) -> SpawnMenuOptionsView:
	var v := SpawnMenuOptionsView.new()
	v._menu = menu
	v.romm_config    = menu.romm_config
	v.romm_client    = menu.romm_client
	v.romm_catalog   = menu.romm_catalog
	v.romm_cache     = menu.romm_cache
	v.romm_art       = menu.romm_art
	v.scraper_config = menu.scraper_config
	v._scrape_queue = menu.scrape_queue
	v.web_server     = menu.web_server
	v.romm_downloader = menu.romm_downloader
	v._build()
	return v


## SceneManager is an autoload, but every caller in the project guards the
## lookup rather than naming the global, so this does too.
static func _scene_manager() -> Node:
	return Engine.get_main_loop().root.get_node_or_null("SceneManager")


## The Height Offset row, so a change made elsewhere (the [ and ] keys) shows on it.
var _height_slider: HSlider = null
var _height_label: Label = null


## Shows a height offset set outside the slider, without echoing it back.
func show_height_offset(offset: float) -> void:
	if is_instance_valid(_height_slider):
		_height_slider.set_value_no_signal(offset)
	if is_instance_valid(_height_label):
		_height_label.text = "%+.2f m" % offset
	_sync_view_apply()


## The View sliders that wait for Apply, each [slider, display, applied, commit]:
## display(v) writes its value label, applied() reads what is in effect, commit(v)
## puts v in effect.
var _view_rows: Array = []
var _view_apply: Button = null


func _view_row(slider: HSlider, display: Callable, applied: Callable, commit: Callable) -> void:
	_view_rows.append([slider, display, applied, commit])
	slider.value_changed.connect(func(v: float) -> void:
		display.call(v)
		_sync_view_apply())


## The rows whose slider is off what is in effect (by more than half a step: a
## [ / ] glide leaves the height between steps). A pinned slider is never pending.
func _view_pending() -> Array:
	var out: Array = []
	for row: Array in _view_rows:
		var slider := row[0] as HSlider
		if is_instance_valid(slider) and slider.editable \
				and absf(slider.value - float((row[2] as Callable).call())) > slider.step * 0.5 + 0.0001:
			out.append(row)
	return out


func _sync_view_apply() -> void:
	if is_instance_valid(_view_apply):
		_view_apply.disabled = _view_pending().is_empty()


func _apply_view_rows() -> void:
	for row: Array in _view_pending():
		(row[3] as Callable).call((row[0] as HSlider).value)
	_sync_view_apply()


## Back to what is in effect: a move left unapplied is not shown as the setting
## the next time the page is opened.
func _revert_view_rows() -> void:
	for row: Array in _view_pending():
		var v := float((row[2] as Callable).call())
		(row[0] as HSlider).set_value_no_signal(v)
		(row[1] as Callable).call(v)
	_sync_view_apply()


func _platforms() -> Dictionary:
	return _menu.romm_platforms() if _menu else {}


func _unmapped() -> Array:
	return _menu.romm_unmapped() if _menu else []


func _build() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL

	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL

	_build_general_options(_page("General"))
	var systems_page := _page("Systems")
	_build_region_names_option(systems_page)
	_build_core_identity_options(systems_page)
	_build_system_filter_options(systems_page)
	_build_storage_options(_page("Storage"))
	if OS.get_name() == "Android":
		_build_file_server_options(_page("File Server"))
	_build_romm_options(_page("RomM", MenuIcons.romm_mark()))
	_build_kavita_options(_page("Kavita", MenuIcons.kavita_mark()))
	_build_komga_options(_page("Komga", MenuIcons.komga_mark()))
	# No logo on these two: their licences are not ones this project can ship (CLAUDE.md, "Tools").
	_build_jellyfin_options(_page("Jellyfin", MenuIcons.jellyfin_mark()))
	_build_subsonic_options(_page("Subsonic", MenuIcons.navidrome_mark()))
	_build_scraper_options(_page("Scraper"))
	_build_retroachievements_options(_page("RetroAchievements"))
	_build_debug_options(_page("Debug"))
	for box: VBoxContainer in _page_boxes:
		MenuSettingGrid.arrange(box)

	_tabs.tab_changed.connect(func(_i: int) -> void: scroll_changed.emit(active_scroll()))
	# A mod may add a tab of its own here (ModApi.register_menu_page).
	MenuPageCatalog.add_tabs("options", _tabs, null)
	add_child(TabStrip.wrap(_tabs, TAB_GROUPS))

	# What the headset can do is known only once its session is up: asked again
	# whenever the page comes into view.
	visibility_changed.connect(func() -> void:
		if is_visible_in_tree():
			_refresh_support_rows()
			_revert_view_rows())
	_refresh_support_rows.call_deferred()


## The menu's own look: the shipped themes, then every one a mod registered.
## The menu is BUILT from its theme, so a pick is applied by building the menu
## again (the room is reloaded round it, as it is for a mod).
func _build_menu_theme_option(vbox: VBoxContainer) -> void:
	var items: Array = []
	for theme_id: String in MenuThemeCatalog.ids():
		items.append([MenuThemeCatalog.label_of(theme_id), theme_id])
	var drop := VRDropdown.create("Menu Theme", items, MenuTheme.active_id(), 1,
		Vector2(300, 52), MenuStyle.MENU_NAME_SIZE)
	drop.name = "MenuThemePick"
	vbox.add_child(drop)
	vbox.add_child(MenuStyle.hint("How the menu looks. Pick one, then press Apply Theme: the menu "
		+ "closes and comes back in it. Mods can add themes."))
	# Picking is not applying: rebuilding the menu under the pointer that just
	# chose from a list is a surprise. The choice is saved at once (it is the
	# next launch's theme either way) and Apply shows only while it differs
	# from what the menu is wearing.
	var apply := Button.new()
	apply.name = "ApplyTheme"
	apply.text = "Apply Theme"
	apply.theme_type_variation = &"PrimaryButton"
	apply.focus_mode = Control.FOCUS_NONE
	apply.custom_minimum_size = Vector2(0, 52)
	apply.add_theme_font_size_override("font_size", MenuStyle.MENU_NAME_SIZE)
	apply.visible = false
	vbox.add_child(apply)
	drop.item_selected.connect(func(id: Variant) -> void:
		var theme_id := str(id)
		# "" keeps a fresh install on whatever the default becomes.
		AppPrefs.set_menu_theme("" if theme_id == MenuThemeTokens.DEFAULT_ID else theme_id)
		apply.visible = theme_id != MenuTheme.active_id())
	apply.pressed.connect(func() -> void:
		var wanted := AppPrefs.menu_theme if not AppPrefs.menu_theme.is_empty() else MenuThemeTokens.DEFAULT_ID
		print("[MenuTheme] apply pressed: %s (wearing %s)" % [wanted, MenuTheme.active_id()])
		menu_theme_picked.emit(wanted))


## A row (or its hint) shown only where `supported` says this headset can do it.
func _support_row(row: Control, supported: Callable) -> void:
	_support_rows.append([row, supported])


func _refresh_support_rows() -> void:
	for entry: Array in _support_rows:
		var row := entry[0] as Control
		if is_instance_valid(row):
			row.visible = bool((entry[1] as Callable).call())


## A setting's row: its name in the bright TITLE at the menu's size, filling the
## row, and nothing yet on the right. `subtitle` puts a dimmer line under the name.
## `supported` makes it a _support_row.
func _option_row(vbox: VBoxContainer, text: String, height := 68, subtitle := "",
		supported := Callable()) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.custom_minimum_size = Vector2(0, height)
	MenuSettingGrid.mark(row)
	vbox.add_child(row)
	if supported.is_valid():
		_support_row(row, supported)
	var title := MenuStyle.label(text, MenuStyle.MENU_NAME_SIZE, MenuStyle.COLOR_TITLE)
	if subtitle.is_empty():
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(title)
		return row
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	col.add_child(title)
	# Wrapped to the menu's width: on one line a long subtitle (Enable Power
	# Simulation's) set the row's least width, and a narrow menu cut its right side off.
	var note := MenuStyle.label(subtitle, 16, MenuStyle.COLOR_LICENSE)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x = 1
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(note)
	return row


## The welcome page at start (WelcomePanel): on by default, off from the page's own
## "Don't Show Again", back on here. The page can switch it with this tab already
## built, so the switch follows AppPrefs.show_welcome_changed (setting it re-enters
## set_show_welcome, which does nothing when nothing changed).
func _build_welcome_option(vbox: VBoxContainer) -> VRToggle:
	var on_toggled := func(on: bool) -> void:
		if not AppPrefs.set_show_welcome(on):
			push_warning("[Options] could not save Show Welcome Page at Start = %s" % on)
	_welcome_toggle = _toggle_row(vbox, "Show Welcome Page at Start", AppPrefs.show_welcome,
		on_toggled, Callable(), 68, "What to do and what not to; also from ABOUT, any time")
	if not AppPrefs.show_welcome_changed.is_connected(_on_show_welcome_changed):
		AppPrefs.show_welcome_changed.connect(_on_show_welcome_changed)
	# An open menu drawn over what stands in front of it (default on). No signal:
	# MenuOnTop reads AppPrefs at every look.
	_toggle_row(vbox, "Keep Menus in Front", AppPrefs.menus_on_top, func(on: bool) -> void:
		AppPrefs.menus_on_top = on
		AppPrefs.save_prefs()
		print("[Options] Keep Menus in Front = %s" % on),
		Callable(), 68, "Objects and walls never cover an open menu")
	return _welcome_toggle


var _cases_toggle: VRToggle = null


func _on_show_welcome_changed(on: bool) -> void:
	if is_instance_valid(_welcome_toggle) and _welcome_toggle.button_pressed != on:
		_welcome_toggle.button_pressed = on


## An on/off setting: _option_row with a VRToggle on the right that starts at
## `initial_on` and calls `on_toggled(on)` -- which saves the setting and says so,
## each row in its own way. Returns the switch.
func _toggle_row(vbox: VBoxContainer, text: String, initial_on: bool, on_toggled: Callable,
		supported := Callable(), height := 68, subtitle := "") -> VRToggle:
	var toggle := VRToggle.create(initial_on, on_toggled)
	_option_row(vbox, text, height, subtitle, supported).add_child(toggle)
	return toggle


## A scrolling sub-tab. The TabContainer titles each tab after its child, so the
## node name IS the tab label; the icon has to be set separately.
func _page(title: String, icon: Texture2D = null) -> VBoxContainer:
	var page := MenuStyle.vscroll()
	page.name = title
	var vbox := MenuStyle.vbox(14)
	page.add_child(vbox)
	_tabs.add_child(page)
	_pages.append(page)
	_page_boxes.append(vbox)
	if icon != null:
		_tabs.set_tab_icon(_tabs.get_tab_count() - 1, icon)
	return vbox


## The scroll the thumbstick should drive, i.e. whichever sub-tab is showing.
func active_scroll() -> ScrollContainer:
	if _tabs == null or _pages.is_empty():
		return null
	return _pages[clampi(_tabs.current_tab, 0, _pages.size() - 1)]


## Seconds below a minute read as seconds; past that, minutes with the odd half.
func _interval_text(seconds: float) -> String:
	if seconds < 60.0:
		return "%d s" % int(seconds)
	var mins := seconds / 60.0
	return "%d min" % int(mins) if is_equal_approx(mins, floorf(mins)) else "%.1f min" % mins


func _build_general_options(vbox: VBoxContainer) -> void:
	_build_comfort_options(vbox)
	_build_audio_and_movement_options(vbox)
	_build_hud_options(vbox)


## Turning, field of view, standing height and world scale - what a player
## reaches for when the room does not fit them.
func _build_comfort_options(vbox: VBoxContainer) -> void:
	vbox.add_child(MenuStyle.spacer(10))
	MenuStyle.section(vbox, "View")

	if MenuStyle.is_vr_mode():
		# Turn Style option (XR only)
		var turn_opt := VRDropdown.create("Turn Style",
			[["SNAP", "SNAP"], ["SMOOTH", "SMOOTH"]],
			"SMOOTH" if AppPrefs.turn_smooth else "SNAP",
			1, Vector2(220, 56), MenuStyle.MENU_NAME_SIZE)
		turn_opt.item_selected.connect(func(id: Variant) -> void:
			AppPrefs.turn_smooth = str(id) == "SMOOTH"
			AppPrefs.save_prefs()
			turn_style_changed.emit(str(id))
		)
		vbox.add_child(turn_opt)

		# Snap Turn Angle option (XR only)
		var sa_opt := VRDropdown.create("Snap Angle",
			[["30°", 30.0], ["45°", 45.0], ["60°", 60.0]], AppPrefs.snap_turn_angle,
			1, Vector2(140, 56), MenuStyle.MENU_NAME_SIZE)
		sa_opt.item_selected.connect(func(id: Variant) -> void:
			AppPrefs.snap_turn_angle = float(id)
			AppPrefs.save_prefs()
			snap_angle_changed.emit(float(id))
		)
		vbox.add_child(sa_opt)

		vbox.add_child(HSeparator.new())
	else:
		# FOV slider (desktop only)
		var fov_row := MenuStyle.menu_slider_row(vbox, "Field of View",
			AppPrefs.DESKTOP_FOV_MIN, AppPrefs.DESKTOP_FOV_MAX, 1.0, 60)
		var fov_slider: HSlider = fov_row[0]
		var fov_val: Label = fov_row[1]
		fov_slider.value = AppPrefs.desktop_fov
		fov_val.text = "%d°" % int(AppPrefs.desktop_fov)

		_view_row(fov_slider,
			func(v: float) -> void: fov_val.text = "%d°" % int(v),
			func() -> float: return AppPrefs.desktop_fov,
			func(v: float) -> void:
				AppPrefs.desktop_fov = v
				AppPrefs.save_prefs()
				fov_changed.emit(v))

		# Zoom (desktop only): 1.00x is the Field of View above exactly; more shows
		# everything closer. Saved by QualityManager.
		var zoom_row := MenuStyle.menu_slider_row(vbox, "Zoom",
			QualityManager.ZOOM_MIN, QualityManager.ZOOM_MAX, 0.05, 70)
		var zoom_slider: HSlider = zoom_row[0]
		var zoom_val: Label = zoom_row[1]
		zoom_slider.value = QualityManager.zoom
		zoom_val.text = "%.2f×" % QualityManager.zoom
		_view_row(zoom_slider,
			func(v: float) -> void: zoom_val.text = "%.2f×" % v,
			func() -> float: return QualityManager.zoom,
			func(v: float) -> void: zoom_changed.emit(v))

		# Mouse sensitivity (desktop only): how far the view turns per pixel of
		# mouse-look. Saved; read by the turn provider on every motion event.
		var ms_row := MenuStyle.menu_slider_row(vbox, "Mouse Sensitivity",
			AppPrefs.MOUSE_SENSITIVITY_MIN, AppPrefs.MOUSE_SENSITIVITY_MAX, 0.05, 70)
		var ms_slider: HSlider = ms_row[0]
		var ms_val: Label = ms_row[1]
		ms_slider.value = AppPrefs.mouse_sensitivity
		ms_val.text = "%.2f×" % AppPrefs.mouse_sensitivity
		ms_slider.value_changed.connect(func(v: float) -> void:
			ms_val.text = "%.2f×" % v
			AppPrefs.mouse_sensitivity = v
			AppPrefs.save_prefs()
		)

		# Left drag on a held object turns it (desktop only). Read at each press.
		_toggle_row(vbox, "Left-Drag Turns Held Object", AppPrefs.left_drag_turn, func(on: bool) -> void:
			AppPrefs.left_drag_turn = on
			AppPrefs.save_prefs()
		)

		vbox.add_child(HSeparator.new())

	# Height Offset slider
	var ho_row := MenuStyle.menu_slider_row(vbox, "Height Offset",
		AppPrefs.HEIGHT_OFFSET_MIN, AppPrefs.HEIGHT_OFFSET_MAX, 0.01, 80)
	var ho_slider: HSlider = ho_row[0]
	var ho_val: Label = ho_row[1]
	ho_slider.value = AppPrefs.height_offset
	ho_val.text = "%+.2f m" % AppPrefs.height_offset
	ho_slider.add_theme_constant_override("grabber_offset", 0)

	_height_slider = ho_slider
	_height_label = ho_val
	_view_row(ho_slider,
		func(v: float) -> void: ho_val.text = "%+.2f m" % v,
		func() -> float: return AppPrefs.height_offset,
		func(v: float) -> void:
			AppPrefs.height_offset = v
			AppPrefs.save_prefs()
			height_offset_changed.emit(v))

	vbox.add_child(HSeparator.new())

	# World Scale slider — below 1.0 makes you feel smaller and the room bigger.
	# XR only, like Turn Style above: on desktop it only moves the eye height,
	# which is what the Height Offset slider already does more directly.
	if MenuStyle.is_vr_mode():
		# Read from AppPrefs rather than XRServer.world_scale: this view is built
		# before the controller's deferred setup applies it, and passthrough pins 1.0.
		var ws_row := MenuStyle.menu_slider_row(vbox, "World Scale",
			AppPrefs.WORLD_SCALE_MIN, AppPrefs.WORLD_SCALE_MAX, 0.05, 80)
		var ws_slider: HSlider = ws_row[0]
		var ws_val: Label = ws_row[1]
		ws_slider.value = AppPrefs.world_scale
		ws_val.text = "%.2f×" % ws_slider.value

		_view_row(ws_slider,
			func(v: float) -> void: ws_val.text = "%.2f×" % v,
			func() -> float: return AppPrefs.world_scale,
			func(v: float) -> void:
				AppPrefs.world_scale = v
				AppPrefs.save_prefs()
				world_scale_changed.emit(v))

		# Passthrough pins the scale to 1.0 so the virtual room stays registered
		# with the real one. Shown as such rather than left live and inert; set
		# without the signal, which would save 1.0 over the player's own scale.
		var sm_ws := _scene_manager()
		if sm_ws and sm_ws.current_scene_id == "passthrough":
			ws_slider.set_value_no_signal(1.0)
			ws_slider.editable = false
			ws_val.text = "1.00× (passthrough)"

		# Inside the guard too, or hiding the slider leaves two rules stacked.
		vbox.add_child(HSeparator.new())

	# The sliders above only show a value; Apply puts them on the view.
	var apply := Button.new()
	apply.name = "ApplyView"
	apply.text = "Apply"
	apply.theme_type_variation = &"PrimaryButton"
	apply.focus_mode = Control.FOCUS_NONE
	apply.custom_minimum_size = Vector2(0, 52)
	apply.add_theme_font_size_override("font_size", MenuStyle.MENU_NAME_SIZE)
	apply.disabled = true
	MenuSettingGrid.mark(apply)
	apply.pressed.connect(_apply_view_rows)
	vbox.add_child(apply)
	vbox.add_child(MenuStyle.hint(("Height Offset and World Scale" if MenuStyle.is_vr_mode()
		else "Field of View, Zoom and Height Offset") + " change when you press Apply."))
	_view_apply = apply
	vbox.add_child(HSeparator.new())

	MenuStyle.section(vbox, "Saving")
	# Auto-save scene on switch option
	# Named for when it fires now that there is a second auto-save below it: on its
	# own, "Auto-save Scene" reads as though it covers both.
	_toggle_row(vbox, "Auto-save on Room Change", AppPrefs.auto_save_scene, func(on: bool) -> void:
		AppPrefs.auto_save_scene = on
		AppPrefs.save_prefs()
		auto_save_changed.emit(on)
	)

	vbox.add_child(HSeparator.new())

	# Periodic auto-save, and how often. Only the two furnishable rooms keep slots,
	# so this does nothing in a room without them — the same as the switch above,
	# and not worth a second explanation in the row.
	# Its switch goes on last, once the interval row below it exists to dim.
	var ap_row := _option_row(vbox, "Auto-save Periodically")

	var ai_row := MenuStyle.menu_slider_row(vbox, "Auto-save Interval", AppPrefs.AUTOSAVE_INTERVAL_MIN, AppPrefs.AUTOSAVE_INTERVAL_MAX, 15.0, 80)
	var ai_slider: HSlider = ai_row[0]
	var ai_val: Label = ai_row[1]
	var ai_lbl: Label = ai_row[2]
	ai_slider.value = AppPrefs.autosave_interval
	ai_val.text = _interval_text(ai_slider.value)
	ai_slider.add_theme_constant_override("grabber_offset", 0)

	ai_slider.value_changed.connect(func(v: float) -> void:
		ai_val.text = _interval_text(v)
		AppPrefs.autosave_interval = v
		AppPrefs.save_prefs()
	)

	# The interval means nothing with the switch off, so it reads as switched off
	# too rather than sitting there live and ignored.
	var ap_apply := func(on: bool) -> void:
		ai_slider.editable = on
		var dim: Color = MenuStyle.COLOR_TITLE if on else MenuStyle.COLOR_LICENSE
		ai_lbl.add_theme_color_override("font_color", dim)
	ap_apply.call(AppPrefs.autosave_periodic)

	ap_row.add_child(VRToggle.create(AppPrefs.autosave_periodic, func(on: bool) -> void:
		AppPrefs.autosave_periodic = on
		AppPrefs.save_prefs()
		ap_apply.call(on)
	))


## The spatial-audio backend and how the player moves. Two unrelated
## settings that share one separated block on the page; kept together
## rather than cut mid-block to make the names tidier.
## What to CALL an audio input in the list. The stored value is always the full
## name AudioServer knows it by -- this is the label only.
##
## Windows names an input after its driver and then repeats itself: "Microphone
## (HD Pro Webcam C920)", "Headset Microphone (Oculus Virtual Audio Device)".
## The words outside the brackets are the same on nearly every row and the part
## that identifies the hardware is inside them, so a list of those names is a
## column of the word "Microphone" with the useful half pushed off the panel.
##
## The bracketed part is preferred, and only when it is unambiguous: two inputs
## that would shorten to the same label both keep their full names, because a
## menu with two identical rows is worse than a wide one.
static func _input_label(device: String, all_inputs: PackedStringArray) -> String:
	var short := _input_label_short(device)
	if short == device:
		return device
	for other: String in all_inputs:
		if other != device and _input_label_short(other) == short:
			return device
	return short


static func _input_label_short(device: String) -> String:
	var open_at := device.find("(")
	if open_at < 0 or not device.ends_with(")"):
		return device
	var inner := device.substr(open_at + 1, device.length() - open_at - 2).strip_edges()
	return inner if not inner.is_empty() else device


func _build_audio_and_movement_options(vbox: VBoxContainer) -> void:
	vbox.add_child(HSeparator.new())
	MenuStyle.section(vbox, "Audio")

	# Spatial audio backend. Desktop only: in a headset the SDK's binaural
	# rendering is simply right, and offering the swap there would only be a way
	# to make it worse. On a desk it is a real choice -- over speakers the HRTF
	# fights the room, and a surround rig gets no centre channel from a renderer
	# that produces two channels by design.
	# Installed, not available: is_available() answers false while the SDK is
	# switched off, so gating on it hid this switch the moment it was turned off.
	if QualityManager.is_desktop() and SpatialAudioListener.sdk_installed():
		# Applied straight away for everything in the room. A system that is
		# already switched on keeps the backend it booted with; see
		# SpatialAudioListener.set_sdk_enabled.
		_toggle_row(vbox, "Meta XR Spatial Audio", AppPrefs.spatial_audio_sdk, func(on: bool) -> void:
			AppPrefs.spatial_audio_sdk = on
			AppPrefs.save_prefs()
			SpatialAudioListener.set_sdk_enabled(on)
		)

		vbox.add_child(HSeparator.new())

	_toggle_row(vbox, "Microphone", AppPrefs.microphone_enabled, func(on: bool) -> void:
		AppPrefs.microphone_enabled = on
		AppPrefs.save_prefs()
		if on and OS.get_name() == "Android" \
				and not ("android.permission.RECORD_AUDIO" in OS.get_granted_permissions()):
			OS.request_permission("android.permission.RECORD_AUDIO")
	)

	# Which microphone, when the machine has more than one. Built from what the
	# platform is offering AS THE PAGE OPENS: a microphone plugged in since last
	# time appears the next time this page is opened, and the list is not watched,
	# because nothing here is on screen while a player is round the back of their
	# PC. Android offers one entry and the row simply reads Default there.
	#
	# The NAME is stored, never the index — an index means a different microphone
	# the moment one is unplugged.
	var inputs: PackedStringArray = AudioServer.get_input_device_list()
	var mic_items: Array = [["Default", ""]]
	for dev_name: String in inputs:
		if dev_name != Microphone.DEFAULT_DEVICE:
			mic_items.append([_input_label(dev_name, inputs), dev_name])
	var saved_mic: String = AppPrefs.microphone_device
	# A saved microphone that is not plugged in right now KEEPS its row and keeps
	# the selection, so this says what the player chose rather than quietly
	# reading Default and throwing the setting away the moment they touch it.
	if not saved_mic.is_empty() and not (saved_mic in inputs):
		mic_items.append(["%s (not connected)" % _input_label(saved_mic, inputs), saved_mic])
	var mic_drop := VRDropdown.create("Input", mic_items, saved_mic,
		1, Vector2(340, 52), MenuStyle.MENU_NAME_SIZE)
	mic_drop.item_selected.connect(func(id: Variant) -> void:
		AppPrefs.microphone_device = str(id)
		AppPrefs.save_prefs()
	)
	vbox.add_child(mic_drop)

	_build_subtitle_options(vbox)

	vbox.add_child(HSeparator.new())
	MenuStyle.section(vbox, "Movement")

	# Walking Speed (both): the stick's and the keys' top speed.
	var walk_row := MenuStyle.menu_slider_row(vbox, "Walking Speed",
		AppPrefs.WALK_SPEED_MIN, AppPrefs.WALK_SPEED_MAX, 0.1, 110)
	var walk_slider: HSlider = walk_row[0]
	var walk_val: Label = walk_row[1]
	walk_slider.value = AppPrefs.walk_speed
	walk_val.text = "%.1f m/s" % AppPrefs.walk_speed
	walk_slider.value_changed.connect(func(v: float) -> void:
		walk_val.text = "%.1f m/s" % v
		AppPrefs.walk_speed = v
		AppPrefs.save_prefs()
		walk_speed_changed.emit(v)
	)

	# A headset's choice: at a desk the keys walk and there is no teleport arc.
	if not MenuStyle.is_vr_mode():
		return
	# Movement style. Both verbs are on the left stick and only one can be live,
	# so this is a choice, not a switch — hence a dropdown rather than a toggle.
	# VRDropdown, never OptionButton: every Viewport2Din3D click fires twice.
	var move_drop := VRDropdown.create("Movement",
		[["Slide", "slide"], ["Teleport", "teleport"]],
		"teleport" if AppPrefs.locomotion_teleport else "slide",
		2, Vector2(220, 52), MenuStyle.MENU_NAME_SIZE)
	move_drop.item_selected.connect(func(id: Variant) -> void:
		AppPrefs.locomotion_teleport = str(id) == "teleport"
		AppPrefs.save_prefs()
		locomotion_mode_changed.emit(AppPrefs.locomotion_teleport)
	)
	vbox.add_child(move_drop)


## The font and size of text subtitles, on every player.
func _build_subtitle_options(vbox: VBoxContainer) -> void:
	vbox.add_child(HSeparator.new())
	MenuStyle.section(vbox, "Subtitles")
	var font_id := AppPrefs.subtitle_font if SubtitleStyle.has_font(AppPrefs.subtitle_font) else SubtitleStyle.DEFAULT_FONT
	var font_drop := VRDropdown.create("Subtitle Font", SubtitleStyle.font_items(), font_id,
		1, Vector2(260, 52), MenuStyle.MENU_NAME_SIZE)
	font_drop.item_selected.connect(func(id: Variant) -> void:
		AppPrefs.set_subtitle_style(str(id), AppPrefs.subtitle_size)
	)
	vbox.add_child(font_drop)
	var size_drop := VRDropdown.create("Subtitle Size", SubtitleStyle.size_items(AppPrefs.subtitle_size),
		AppPrefs.subtitle_size, 2, Vector2(260, 52), MenuStyle.MENU_NAME_SIZE)
	size_drop.item_selected.connect(func(id: Variant) -> void:
		AppPrefs.set_subtitle_style(AppPrefs.subtitle_font, int(id))
	)
	vbox.add_child(size_drop)
	for drop: Control in [font_drop, size_drop]:
		_explain(drop, "From the next video you start. A DVD's own subtitles are pictures and keep their look.")


## What is drawn over the world: the light-gun crosshair, held-device
## hints, and which of the hands and controllers are shown.
func _build_hud_options(vbox: VBoxContainer) -> void:
	vbox.add_child(HSeparator.new())
	MenuStyle.section(vbox, "Interface")

	# Whether that movement still works in passthrough. XR only, like Turn Style:
	# passthrough is not reachable outside a headset. Each passthrough row is shown
	# only where this headset can do it (PassthroughSupport). The answer comes from
	# the OpenXR session, up well after this page is built, so the rows are asked
	# again every time the page is shown (_refresh_support_rows), never just here.
	if MenuStyle.is_vr_mode():
		_toggle_row(vbox, "Move in Passthrough", AppPrefs.passthrough_locomotion,
			func(on: bool) -> void:
				AppPrefs.passthrough_locomotion = on
				AppPrefs.save_prefs()
				passthrough_locomotion_changed.emit(on)
		, PassthroughSupport.passthrough)

		# Plain passthrough, or passthrough that reads the room (RealRoom): things
		# rest on the real furniture, Meta's depth for the Game Boy Camera and for
		# occlusion. On by default; on, the spatial-data consent is asked for the
		# first time passthrough comes up.
		_toggle_row(vbox, "Use Room Data in Passthrough", AppPrefs.passthrough_spatial,
			func(on: bool) -> void:
				AppPrefs.passthrough_spatial = on
				AppPrefs.save_prefs()
				passthrough_spatial_changed.emit(on)
		, PassthroughSupport.room_data)

		# What things rest on: the flat furniture boxes (off), or the Quest 3's
		# scanned mesh of every surface (on). RealRoom._settle_kinds.
		_toggle_row(vbox, "Detailed Room Mesh", AppPrefs.passthrough_room_mesh,
			func(on: bool) -> void:
				AppPrefs.passthrough_room_mesh = on
				AppPrefs.save_prefs()
				passthrough_room_mesh_changed.emit(on)
		, PassthroughSupport.room_mesh)

		# Meta's Space Setup, opened from here (RealRoom.request_room_setup): the
		# room is read again when the player comes back. Works from the
		# passthrough room; anywhere else the menu says where to go.
		var scan_row := _option_row(vbox, "Room Scan", 68, "", PassthroughSupport.room_data)

		var room_btn := Button.new()
		room_btn.text = "Set Up Room"
		room_btn.add_theme_font_size_override("font_size", 20)
		room_btn.custom_minimum_size = Vector2(200, 48)
		room_btn.focus_mode = Control.FOCUS_NONE
		room_btn.tooltip_text = "Open the Quest's Space Setup to scan this room"
		room_btn.pressed.connect(func() -> void: room_setup_requested.emit())
		scan_row.add_child(room_btn)

		# Whether the real room hides what is behind it (RealRoom's occlusion,
		# from Meta's depth). Inert where there is no depth, or with room data
		# off, for Move's reason.
		_toggle_row(vbox, "Real Objects Hide Virtual", AppPrefs.passthrough_occlusion,
			func(on: bool) -> void:
				AppPrefs.passthrough_occlusion = on
				AppPrefs.save_prefs()
				passthrough_occlusion_changed.emit(on)
		, PassthroughSupport.depth)

		# How a core's camera subviewport (the Game Boy Camera's lens) finds the
		# real room in passthrough (GbCameraEye.uses_depth).
		var cam_drop := VRDropdown.create("Libretro Camera Passthrough Subviewport",
			[["Fixed 1.5 m", "sphere"], ["Depth (real surfaces)", "depth"]],
			AppPrefs.libretro_camera_backdrop,
			1, Vector2(300, 56), MenuStyle.MENU_NAME_SIZE)
		cam_drop.item_selected.connect(func(id: Variant) -> void:
			AppPrefs.libretro_camera_backdrop = str(id)
			AppPrefs.save_prefs())
		vbox.add_child(cam_drop)
		_support_row(cam_drop, PassthroughSupport.camera)
		var cam_hint := MenuStyle.hint(
			"In passthrough a camera cartridge sees the headset camera's view where its "
			+ "lens points. Fixed 1.5 m takes everything to be 1.5 m away; Depth finds "
			+ "the real surfaces with Meta's depth (Quest 3, room data on).")
		vbox.add_child(cam_hint)
		_support_row(cam_hint, PassthroughSupport.camera)

		_toggle_row(vbox, "Passthrough in Focus Mode", AppPrefs.focus_passthrough,
			func(on: bool) -> void:
				AppPrefs.focus_passthrough = on
				AppPrefs.save_prefs()
		, PassthroughSupport.passthrough)

		var fpt_hint := MenuStyle.hint("Point your right hand at a TV or handheld and press the "
			+ "right stick to play it on a floating screen with the room hidden. On, your real "
			+ "surroundings show around the screen instead of black.")
		vbox.add_child(fpt_hint)
		_support_row(fpt_hint, PassthroughSupport.passthrough)

		vbox.add_child(HSeparator.new())

	# Light Gun crosshair option
	_toggle_row(vbox, "Light Gun Crosshair", AppPrefs.aim_crosshair, func(on: bool) -> void:
		AppPrefs.aim_crosshair = on
		AppPrefs.save_prefs()
		aim_crosshair_changed.emit(on)
	)

	vbox.add_child(HSeparator.new())

	# Hint popups over held devices (drop combo, Scroll Lock capture)
	# No signal: HeldHint reads AppPrefs when the object is picked up, so nothing
	# has to be told. Clearing the counts is what makes re-enabling visible —
	# without it anyone already past HeldHint.LEARNED_AFTER sees no change.
	_toggle_row(vbox, "Held Device Hints", AppPrefs.show_hints, func(on: bool) -> void:
		AppPrefs.show_hints = on
		if on:
			AppPrefs.hint_uses.clear()
		AppPrefs.save_prefs()
	)
	_build_welcome_option(vbox)
	_build_menu_theme_option(vbox)
	MenuStyle.section(vbox, "Room")
	# Every case by itself on SPAWN > Objects (SpawnCatalog.case_rows). Off by default.
	var cases_toggled := func(on: bool) -> void:
		if not AppPrefs.set_cases_in_objects(on):
			push_warning("[Options] could not save Cases in the Objects List = %s" % on)
	_cases_toggle = _toggle_row(vbox, "Cases in the Objects List", AppPrefs.cases_in_objects,
		cases_toggled, Callable(), 68, "Every jewel and poly case, empty, on SPAWN > Objects")

	vbox.add_child(HSeparator.new())

	# Which region's wall outlets the room has. Every row on both desktop and VR:
	# the plates are in the room either way.
	# Each led by its outlet's Nerd Font glyph, so the selector shows the region's
	# socket on its left and the list shows each one's (the dropdown's buttons draw
	# in the symbols font).
	var regions: Array = []
	for id: String in MainsRegions.ids():
		regions.append(["%s  %s" % [String.chr(MainsRegions.glyph_of(id)), MainsRegions.label_of(id)], id])
	var region_drop := VRDropdown.create("Outlet Region", regions,
		MainsRegions.resolve(AppPrefs.mains_region), 1, Vector2(340, 52), MenuStyle.MENU_NAME_SIZE)
	region_drop.item_selected.connect(func(id: Variant) -> void:
		# AppPrefs says so itself: the room and any mod listen there.
		AppPrefs.set_mains_region(str(id))
	)
	vbox.add_child(region_drop)
	# On, a device switches on only when a live supply reaches it (MainsPower): a
	# cord into the wall or a strip in it, an AC adapter, cells in every bay.
	# Switching it on cuts whatever is running unplugged, so the row says so.
	_toggle_row(vbox, "Enable Power Simulation", AppPrefs.power_simulation,
		func(on: bool) -> void:
			AppPrefs.set_power_simulation(on),
		Callable(), 84,
		"On: devices need power: plug them in, put cells in (turning this on switches off anything running unplugged). Off: everything powers as if plugged in.")
	vbox.add_child(HSeparator.new())

	MenuStyle.section(vbox, "Hands and Controllers")
	# Physical XR device presentation. The mode updates the live rig; without
	# runtime hand joints a hand is posed from the controller's touch sensors, and
	# without controller art the controller modes are grayed out and draw as Hands.
	if MenuStyle.is_vr_mode():
		var display_drop := VRDropdown.create("XR Display", [
			["Controllers", AppPrefs.XRDisplayMode.CONTROLLERS],
			["Hands", AppPrefs.XRDisplayMode.HANDS],
			["Controllers + Hands", AppPrefs.XRDisplayMode.BOTH],
		], ControllerArt.display_mode(), 1, Vector2(300, 52), MenuStyle.MENU_NAME_SIZE)
		display_drop.item_selected.connect(func(id: Variant) -> void:
			AppPrefs.xr_display_mode = int(id) as AppPrefs.XRDisplayMode
			AppPrefs.save_prefs()
			xr_display_mode_changed.emit(AppPrefs.xr_display_mode)
		)
		_sync_display_drop(display_drop)
		ControllerArt.listen(_sync_display_drop.bind(display_drop))
		vbox.add_child(display_drop)
		vbox.add_child(HSeparator.new())

	# Authored wrap-around hands on virtual peripherals (default off). This is
	# intentionally independent of the native Capsense display mode above.
	_toggle_row(vbox, "Hands on Game Controllers", AppPrefs.controller_hands, func(on: bool) -> void:
		AppPrefs.controller_hands = on
		AppPrefs.save_prefs()
		controller_hands_changed.emit(on)
	)

	# Pressing a pad's or handheld's own buttons with a fingertip (default on).
	# No signal: ControlPoke reads AppPrefs every frame.
	_toggle_row(vbox, "Press Controller Buttons by Touch", AppPrefs.poke_controls, func(on: bool) -> void:
		AppPrefs.poke_controls = on
		AppPrefs.save_prefs()
	)

	if MenuStyle.is_vr_mode():
		# Shaped haptics against the plain pulse (default on). Read at every effect.
		_toggle_row(vbox, "Detailed Controller Vibration", AppPrefs.detailed_haptics, func(on: bool) -> void:
			AppPrefs.detailed_haptics = on
			AppPrefs.save_prefs()
		)
		_stylus_rows(vbox)

	# The blue outline on an object held in a VR hand (default off).
	_toggle_row(vbox, "Outline Held Objects", AppPrefs.held_outline, func(on: bool) -> void:
		AppPrefs.set_held_outline(on)
	)


## How a hand holds a stylus: what the holding hand's stick last set (HeldToolTurn), live while it turns, and set here too.
func _stylus_rows(vbox: VBoxContainer) -> void:
	# Read every frame (HeldToolHand), so a change takes at once.
	var hide := _toggle_row(vbox, "Hide Hand Holding a Stylus", AppPrefs.stylus_hide_hand, func(on: bool) -> void:
		AppPrefs.stylus_hide_hand = on
		AppPrefs.save_prefs()
	)
	var tilt_row := MenuStyle.menu_slider_row(vbox, "Stylus Tilt", AppPrefs.STYLUS_TILT_MIN, AppPrefs.STYLUS_TILT_MAX, 1.0, 110)
	var turn_row := MenuStyle.menu_slider_row(vbox, "Stylus Turn", -AppPrefs.STYLUS_TURN_MAX, AppPrefs.STYLUS_TURN_MAX, 1.0, 110)
	var tilt: HSlider = tilt_row[0]
	var turn: HSlider = turn_row[0]
	# It stops listening when the page is gone. Not on tree_exiting: laying the page out moves every row into its
	# group, which leaves the tree and enters it again, and the figures stopped following the stick for good.
	var me: Array[Callable] = []
	var show_hold := func(tilt_now: float, turn_now: float) -> void:
		if not is_instance_valid(tilt) or not is_instance_valid(turn):
			AppPrefs.stylus_hold_changed.disconnect(me[0])
			return
		tilt.set_value_no_signal(tilt_now)
		turn.set_value_no_signal(turn_now)
		(tilt_row[1] as Label).text = "%d°" % roundi(tilt_now)
		(turn_row[1] as Label).text = "%d°" % roundi(turn_now)
	show_hold.call(AppPrefs.stylus_tilt, AppPrefs.stylus_turn)
	me.append(show_hold)
	AppPrefs.stylus_hold_changed.connect(show_hold)
	tilt.value_changed.connect(func(v: float) -> void:
		AppPrefs.set_stylus_hold(v, AppPrefs.stylus_turn)
		AppPrefs.save_prefs())
	turn.value_changed.connect(func(v: float) -> void:
		AppPrefs.set_stylus_hold(AppPrefs.stylus_tilt, v)
		AppPrefs.save_prefs())
	var reset := MenuStyle.row_button("Reset", MenuStyle.MENU_NAME_SIZE, 130, 48, false)
	reset.pressed.connect(func() -> void:
		AppPrefs.set_stylus_hold(AppPrefs.STYLUS_TILT_DEFAULT, AppPrefs.STYLUS_TURN_DEFAULT)
		AppPrefs.save_prefs())
	var reset_row := _option_row(vbox, "Stylus Hold")
	reset_row.add_child(reset)
	_explain(hide.get_parent() as Control, "Holding a stylus or the Pico's pen, your hand is drawn round it like a pencil. Lift your "
		+ "finger off the trigger to poke with it. On, no hand is drawn, and only the stylus pokes.")
	_explain((tilt_row[2] as Label).get_parent() as Control, "How far a held stylus tips forward. While you hold one, push that hand's stick "
		+ "up or down to tip it; it stays where you leave it.")
	_explain((turn_row[2] as Label).get_parent() as Control, "How far a held stylus points to the side, mirrored in the left hand. While you "
		+ "hold one, push that hand's stick left or right to turn it.")
	_explain(reset_row, "Holds a stylus as it was to begin with, like a pencil.")


## The DEBUG sub-tab: which build this is, the overlays that draw over the room,
## and the graphics API a core is offered.
##
## What separates these from General is that none of them change how the app
## behaves for someone playing it — they are ways of looking at it, and two of
## them are worth nothing without the build identity at the top of the page to
## quote alongside what they showed.
func _build_debug_options(vbox: VBoxContainer) -> void:
	vbox.add_child(MenuStyle.spacer(10))
	_build_plate(vbox)
	vbox.add_child(MenuStyle.spacer(4))

	vbox.add_child(MenuStyle.header("PERFORMANCE HUD", 20))

	# A switch per section rather than one for the lot: they answer different
	# questions, and a section that is off is never sampled, so leaving the
	# expensive ones out has a real cost attached to it.
	MenuStyle.menu_switch_row(vbox, "Frame rate and timing", PerfHud.show_frame) \
		.toggled.connect(func(on: bool) -> void:
			PerfHud.show_frame = on
			hud_changed.emit())
	MenuStyle.menu_switch_row(vbox, "Memory", PerfHud.show_memory) \
		.toggled.connect(func(on: bool) -> void:
			PerfHud.show_memory = on
			hud_changed.emit())
	MenuStyle.menu_switch_row(vbox, "Scene load", PerfHud.show_scene) \
		.toggled.connect(func(on: bool) -> void:
			PerfHud.show_scene = on
			hud_changed.emit())
	MenuStyle.menu_switch_row(vbox, "Emulation", PerfHud.show_emulation) \
		.toggled.connect(func(on: bool) -> void:
			PerfHud.show_emulation = on
			hud_changed.emit())

	# XR only. On a monitor the HUD is a panel in the corner of the window, so
	# there is nowhere for it to be mounted and nothing to choose between.
	if MenuStyle.is_vr_mode():
		var mount := VRDropdown.create("Mount",
			[["In view", "head"], ["Left wrist", "wrist"]],
			"wrist" if PerfHud.wrist_mount else "head",
			1, Vector2(220, 56), MenuStyle.MENU_NAME_SIZE)
		mount.item_selected.connect(func(id: Variant) -> void:
			PerfHud.wrist_mount = str(id) == "wrist"
			hud_changed.emit())
		vbox.add_child(mount)
		vbox.add_child(MenuStyle.hint(
			"On the wrist it reads when you turn your left hand over, like a watch."))
	vbox.add_child(MenuStyle.hint(
		"Not saved: the HUD is off again next launch, like the overlay below."))

	vbox.add_child(HSeparator.new())
	vbox.add_child(MenuStyle.header("MEMORY", 20))

	# Saved, unlike everything else on this page: ScenePersistence reads it ONCE at boot
	# (start_scene_mode), so it is an A/B across launches, read off the HUD's Memory section.
	_toggle_row(vbox, "Load Objects in Background", AppPrefs.background_object_load,
		func(on: bool) -> void:
			AppPrefs.background_object_load = on
			AppPrefs.save_prefs()
			print("[Options] Load Objects in Background %s: takes effect at the next launch (running %s)"
				% ["on" if on else "off", "on" if ScenePersistence.loads_in_background() else "off"]),
		Callable(), 84,
		"Restart required. On: an object loads in the background the first time it is spawned, which uses "
		+ "less memory, and it appears a moment later. Off: every object loads at startup and stays loaded. "
		+ "This launch: %s." % ("on" if ScenePersistence.loads_in_background() else "off"))

	vbox.add_child(HSeparator.new())
	vbox.add_child(MenuStyle.header("OVERLAYS", 20))

	# Collision shapes. Deliberately NOT persisted: it is a look at the room, not
	# a setting, and one left on across a restart reads as a rendering bug.
	_toggle_row(vbox, "Collision Shapes", CollisionDebug.is_enabled(), func(on: bool) -> void:
		CollisionDebug.set_enabled(self, on)
	)

	# What the passthrough room made of the real one (RealRoomSurface): furniture
	# blue, floor and walls green, the scanned mesh orange, faint where nothing
	# rests on it. Not persisted, for the collision overlay's reason.
	MenuStyle.menu_switch_row(vbox, "Real Room Surfaces", RealRoomSurface.debug_visible) \
		.toggled.connect(func(on: bool) -> void:
			RealRoomSurface.set_debug_visible(get_tree(), on))
	vbox.add_child(MenuStyle.hint(
		"In passthrough with room data on: furniture blue, floor and walls green, "
		+ "the scanned mesh orange. Faint where things don't rest on it."))

	vbox.add_child(HSeparator.new())
	vbox.add_child(MenuStyle.header("CABLES", 20))

	MenuStyle.menu_switch_row(vbox, "Rope tuning on Tab", RopeTuning.enabled) 		.toggled.connect(func(on: bool) -> void:
			RopeTuning.enabled = on)
	vbox.add_child(MenuStyle.hint(
		"Not saved. Point at a cable's plug and press Tab: its menu gets sliders "
		+ "for the rope's stiffness, and Copy puts the values on the clipboard "
		+ "as .tscn lines."))

	vbox.add_child(HSeparator.new())
	vbox.add_child(MenuStyle.header("NETPLAY", 20))

	# The allowlist refuses to start an unvetted core rather than risk a silent
	# desync, which also forecloses its own evidence: a core cannot be shown
	# deterministic if nothing may run it. This is how one gets measured.
	MenuStyle.menu_switch_row(vbox, "Allow unvetted cores",
		NetplayCores.debug_allow_unverified) \
		.toggled.connect(func(on: bool) -> void:
			NetplayCores.debug_allow_unverified = on)
	vbox.add_child(MenuStyle.hint(
		"Not saved. Every machine will offer netplay, including cores never "
		+ "checked for determinism — expect desyncs. A late join still refuses "
		+ "an unvetted core, because a state that will not restore proves nothing."))

	_build_audio_buffer_row(vbox)


## The queue depth every producer pushes towards — the dominant term in the whole
## audio latency budget, and a straight trade against underruns: the queue has to
## survive the longest main-thread stall this device suffers, so the value that
## holds on a desktop crackles on a headset dropping frames.
##
## Set in FRAMES, which is what the mixer stores and what its limits are cut to.
## Milliseconds are the derived figure: the same 2048-frame queue is 43 ms on a
## desktop and 46 on a Quest, which mixes at 44.1 kHz whatever project.godot asks
## for, so a duration typed here would mean a different queue on each.
##
## Not persisted, like everything else on this page. It is a measurement you take
## with the HUD's underrun row open, not a preference, and one that came back
## after a restart would read as an audio bug rather than a setting.
func _build_audio_buffer_row(vbox: VBoxContainer) -> void:
	var mx: Object = _meta_audio()
	if mx == null:
		return

	vbox.add_child(HSeparator.new())
	vbox.add_child(MenuStyle.header("SPATIAL AUDIO", 20))

	_audio_buffer_edit = _add_options_text_field(vbox, "Buffer (frames)",
		str(_audio_buffer_frames(mx)),
		func(text: String) -> void: _apply_audio_buffer(text),
		false, true)

	_audio_buffer_hint = MenuStyle.hint("")
	vbox.add_child(_audio_buffer_hint)
	_refresh_audio_buffer_row()


func _apply_audio_buffer(text: String) -> void:
	var mx: Object = _meta_audio()
	if mx == null:
		return
	var frames := text.strip_edges().to_int()
	if frames > 0:
		# The mixer takes milliseconds and converts back by truncation, so a
		# frame count handed over exactly can land one frame low. Half a frame of
		# slack is far larger than the float error and far smaller than the step.
		mx.call("set_target_latency_ms", (frames + 0.5) * 1000.0 / AudioServer.get_mix_rate())
		# Every underrun counted so far was counted against the old depth, so
		# leaving the total standing would make the HUD's row describe a queue
		# that is no longer running.
		mx.call("reset_underrun_count")
	# Unparseable or out of range: the field is rewritten from the mixer below,
	# so what the player is left looking at is what actually took effect.
	_refresh_audio_buffer_row()


func _refresh_audio_buffer_row() -> void:
	var mx: Object = _meta_audio()
	if mx == null:
		return
	var frames := _audio_buffer_frames(mx)

	if is_instance_valid(_audio_buffer_edit):
		_audio_buffer_edit.text = str(frames)
	if is_instance_valid(_audio_buffer_hint):
		_audio_buffer_hint.text = (
			"Now %d frames — %.0f ms at %s kHz. Default 2048. Lower is tighter but "
			% [frames, float(mx.call("get_target_latency_ms")),
				_khz(AudioServer.get_mix_rate())]
			+ "underruns sooner, and a value the ring cannot hold snaps back. "
			+ "Not saved.")


## What the mixer is actually holding, in frames. It reports milliseconds, but
## the value behind them is a whole frame count, so this rounds rather than
## truncating — the conversion cannot land between two frames.
func _audio_buffer_frames(mx: Object) -> int:
	return roundi(float(mx.call("get_target_latency_ms")) * AudioServer.get_mix_rate() / 1000.0)


static func _khz(rate: float) -> String:
	return ("%.1f" % (rate / 1000.0)).trim_suffix(".0")


## The mixer, or null where there is none to tune: the extension ships on Windows
## and Android only, and reports itself unavailable when the desktop switch has
## handed spatial audio back to Godot's own panner.
func _meta_audio() -> Object:
	if not Engine.has_singleton("MetaXRAudio"):
		return null
	var mx: Object = Engine.get_singleton("MetaXRAudio")
	if mx == null or not bool(mx.call("is_available")):
		return null
	return mx


## The build plate at the top of DEBUG.
##
## The headline is `git describe` verbatim, because that one string answers all
## three questions at once — nearest tag, distance past it, commit — and is the
## thing worth reading out loud. The rows under it break the same value back
## apart so a report can quote one field instead of a compound one, and add the
## two things a description cannot carry: when the build was made and what it
## was made for.
func _build_plate(vbox: VBoxContainer) -> void:
	var plate := PanelContainer.new()
	var style := MenuStyle.rounded(MenuStyle.COLOR_NAV_INACTIVE, 8)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 14
	style.content_margin_bottom = 14
	plate.add_theme_stylebox_override("panel", style)
	vbox.add_child(plate)

	var col := MenuStyle.vbox(8)
	plate.add_child(col)

	var head := MenuStyle.hbox(10)
	col.add_child(head)

	var desc := MenuStyle.label(BuildInfo.describe(), 28, MenuStyle.COLOR_TITLE)
	desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	desc.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(desc)

	# A chip rather than a row: it is a warning about the line beside it, not
	# another field. A dirty build's hash does not describe what is running.
	if BuildInfo.is_dirty():
		head.add_child(_plate_chip("UNCOMMITTED", MenuStyle.COLOR_BTN_UPD))

	col.add_child(HSeparator.new())

	var when := BuildInfo.commit_date()
	_plate_row(col, "Commit", BuildInfo.commit_hash()
		+ ("" if when.is_empty() else "   " + BuildInfo.short_date(when)))

	var tag := BuildInfo.tag()
	if tag.is_empty():
		_plate_row(col, "Tag", "none in this repository")
	else:
		var since := BuildInfo.commits_since_tag()
		var distance := "this commit" if since == 0 \
			else "+%d commit%s" % [since, "" if since == 1 else "s"]
		_plate_row(col, "Tag", "%s   %s" % [tag, distance])

	var built := BuildInfo.built_at()
	_plate_row(col, "Built", "%s UTC" % built if not built.is_empty()
		else "not an export — running from source")

	_plate_row(col, "Target", BuildInfo.target_line())


## One field of the plate: a fixed-width name so the values line up into a
## column, and a value that wraps rather than running under the scroll bar.
func _plate_row(col: VBoxContainer, field: String, value: String) -> void:
	var row := MenuStyle.hbox(12)
	col.add_child(row)

	var name_lbl := MenuStyle.label(field, 16, MenuStyle.COLOR_DESC)
	name_lbl.custom_minimum_size = Vector2(PLATE_FIELD_W, 0)
	name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(name_lbl)

	var value_lbl := MenuStyle.label(value, 18, MenuStyle.COLOR_LICENSE)
	value_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(value_lbl)


func _plate_chip(text: String, color: Color) -> Control:
	var chip := PanelContainer.new()
	var style := MenuStyle.rounded(color, 6)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	chip.add_theme_stylebox_override("panel", style)
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chip.add_child(MenuStyle.label(text, 16, MenuStyle.COLOR_TITLE))
	return chip


# ── Storage ───────────────────────────────────────────────────────────────────
#
# Where everything lives, what it costs, and what nothing claims any more.
#
# On its own page rather than under BIOS / Extras, where this started: that tab
# is built from the cores you have installed, so it lists no page at all for a
# system without one, and a sweep that spans ROM artwork, library rows and save
# folders has nothing to do with any single core. It is also not RomM's — the
# leftovers it finds include ScreenScraper art and core settings — so it sits
# beside the RomM page rather than inside it.

func _build_storage_options(vbox: VBoxContainer) -> void:
	vbox.add_child(MenuStyle.spacer(10))
	vbox.add_child(MenuStyle.header("WHERE THINGS LIVE", 20))
	_add_storage_path(vbox, "ROMs", RomLibrary.default_roms_root())
	_add_storage_path(vbox, "Cores and saves", CoreDownloadManager.default_core_root())
	_add_storage_path(vbox, "Books", RomLibrary.default_books_root())
	_add_storage_path(vbox, "Videos", RomLibrary.default_videos_root())
	if DataPaths.can_configure():
		var move_row := MenuStyle.hbox(10)
		var move_btn := Button.new()
		move_btn.text = "Change data folder…"
		move_btn.custom_minimum_size = Vector2(280, 52)
		move_btn.pressed.connect(func() -> void: DataRootDialog.open(get_tree().root))
		move_row.add_child(move_btn)
		vbox.add_child(move_row)
		_explain(move_row, "Choose a folder, optionally move your existing files, then restart RetroXR.")
	var disks_row := MenuStyle.hbox(10)
	var disks_btn := Button.new()
	disks_btn.text = "PC disk images…"
	disks_btn.custom_minimum_size = Vector2(280, 52)
	disks_btn.pressed.connect(_open_pc_disk_images)
	disks_row.add_child(disks_btn)
	vbox.add_child(disks_row)
	_explain(disks_row, "Every hard-disk image of your PCs, which disk holds it, and a way to remove the ones you do not want any more. "
		+ "An image nothing holds can be given to a disk from that disk's own menu.")
	_storage_usage_label = MenuStyle.label("", 15, MenuStyle.COLOR_DESC)
	_storage_usage_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_storage_usage_label)
	_refresh_storage_usage()

	vbox.add_child(MenuStyle.spacer(16))
	vbox.add_child(MenuStyle.header("SPACE USED", 20))
	# Measured only when asked: a walk of every scraped picture and video takes
	# minutes for a big library on a Quest. v0.17.0 measured as the menu was built
	# at boot, under the boot curtain, and a 200 GB data folder kept it up for
	# 41 minutes (2026-12-06).
	var scan_storage_row := MenuStyle.hbox(10)
	_storage_scan_btn = Button.new()
	_storage_scan_btn.text = "%s  Scan now" % String.chr(MenuIcons.SCRAPE)
	_storage_scan_btn.add_theme_font_override("font", MenuIcons.symbols())
	_storage_scan_btn.add_theme_font_size_override("font_size", 17)
	_storage_scan_btn.custom_minimum_size = Vector2(280, 52)
	_storage_scan_btn.pressed.connect(_measure_storage)
	scan_storage_row.add_child(_storage_scan_btn)
	vbox.add_child(scan_storage_row)
	_explain(scan_storage_row, "Measures how much space your data and each cache below take. A big "
		+ "library can take minutes; it runs in the background and shows on the Activity page.")
	_space_used_box = VBoxContainer.new()
	_space_used_box.add_theme_constant_override("separation", 2)
	_space_used_box.add_child(MenuStyle.label("Not scanned yet.", 15, MenuStyle.COLOR_DESC))
	vbox.add_child(_space_used_box)

	vbox.add_child(MenuStyle.spacer(16))
	vbox.add_child(MenuStyle.header("MENU TILES", 20))
	var tiles_saved := MenuStyle.label("Saved on this device: counting...", 15, MenuStyle.COLOR_DESC)
	var count_tiles := func() -> void:
		BackgroundTask.start(func() -> void:
			var sizes: Dictionary = MenuThumbBaker.saved_sizes()
			SpawnMenuGraphicsView._say_saved.call_deferred(tiles_saved, sizes), false, "menu tiles saved sizes")
	var kept_edit := _add_options_text_field(vbox, "3D tiles kept", str(AppPrefs.tile_copies_kept),
		func(text: String) -> void:
			var asked := text.strip_edges()
			if asked.is_empty():
				return
			var kept := clampi(asked.to_int(), AppPrefs.TILE_COPIES_LEAST, AppPrefs.TILE_COPIES_MOST)
			if kept == AppPrefs.tile_copies_kept:
				return
			AppPrefs.tile_copies_kept = kept
			AppPrefs.save_prefs()
			print("[Storage] 3D tiles kept: %d (asked %s)" % [kept, asked])
			# Fewer than are there: the oldest go now, and the line says what is left.
			MenuThumbBaker.trim_twins(func(_gone: int) -> void: count_tiles.call()),
		false, true)
	_explain(kept_edit.get_parent() as Control, "The 3D object on each tile is saved the first time it is built, "
		+ "so the next time it only has to be read. This is how many are kept (%d to %d); past it the oldest "
		% [AppPrefs.TILE_COPIES_LEAST, AppPrefs.TILE_COPIES_MOST]
		+ "are deleted and built again when their tiles are next seen.")

	# Asks twice: what goes is only rebuilt, but each one rebuilt is a stutter.
	var clear_row := MenuStyle.hbox(10)
	var clear_btn := Button.new()
	clear_btn.text = "Clear saved 3D tiles"
	clear_btn.custom_minimum_size = Vector2(280, 52)
	var armed := [false]
	clear_btn.pressed.connect(func() -> void:
		if not armed[0]:
			armed[0] = true
			clear_btn.text = "Press again to clear"
			get_tree().create_timer(4.0).timeout.connect(func() -> void:
				if is_instance_valid(clear_btn) and armed[0]:
					armed[0] = false
					clear_btn.text = "Clear saved 3D tiles")
			return
		armed[0] = false
		clear_btn.disabled = true
		clear_btn.text = "Clearing..."
		print("[Storage] clearing the saved 3D tiles")
		MenuThumbBaker.clear_twins(func(gone: int) -> void:
			if not is_instance_valid(clear_btn):
				return
			clear_btn.disabled = false
			clear_btn.text = "Clear saved 3D tiles"
			Activity.note("Cleared %d saved 3D tile%s" % [gone, "" if gone == 1 else "s"], ActivityLog.Tone.DONE)
			count_tiles.call()))
	clear_row.add_child(clear_btn)
	tiles_saved.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# One line, never wrapped: small wrapped print in a row is moved to the hint
	# bar by the layout (MenuSettingGrid._floor_labels), and this is the row's figure.
	tiles_saved.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tiles_saved.clip_text = true
	tiles_saved.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	clear_row.add_child(tiles_saved)
	vbox.add_child(clear_row)
	_explain(clear_row, "Deletes every 3D tile this device has saved, to get the space back. The ones that "
		+ "come with the game are kept. Each is built and saved again the next time its tile is on screen, "
		+ "with a short stutter for each one.")
	count_tiles.call()

	vbox.add_child(MenuStyle.spacer(16))
	vbox.add_child(MenuStyle.header("CACHES", 20))
	_cache_rows.clear()
	for kind: String in StorageCaches.ORDER:
		_add_cache_row(vbox, kind)

	vbox.add_child(MenuStyle.spacer(16))
	vbox.add_child(MenuStyle.header("CLEAN UP", 20))

	var scan_row := MenuStyle.hbox(10)
	_cleanup_scan_btn = Button.new()
	_cleanup_scan_btn.text = "%s  Scan for leftovers" % String.chr(MenuIcons.SCRAPE)
	_cleanup_scan_btn.add_theme_font_override("font", MenuIcons.symbols())
	_cleanup_scan_btn.add_theme_font_size_override("font_size", 17)
	_cleanup_scan_btn.custom_minimum_size = Vector2(280, 52)
	_cleanup_scan_btn.pressed.connect(_on_cleanup_scan_pressed)
	scan_row.add_child(_cleanup_scan_btn)
	var pad := Control.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scan_row.add_child(pad)
	vbox.add_child(scan_row)
	_explain(scan_row, "Finds artwork, settings and library entries left behind by games and cores you "
		+ "removed. Nothing is deleted until you choose it.")

	_cleanup_panel = VBoxContainer.new()
	_cleanup_panel.add_theme_constant_override("separation", 4)
	vbox.add_child(_cleanup_panel)


## What a Storage row does, said in the bar at the foot of the page while the
## row is pointed at (MenuHintBar) and in a desktop tooltip, not under the row.
func _explain(row: Control, text: String) -> void:
	MenuHintBar.describe(row, text)
	row.tooltip_text = text


func _add_storage_path(vbox: VBoxContainer, label_text: String, path: String) -> void:
	var row := MenuStyle.hbox(10)
	var name_lbl := MenuStyle.label(label_text, 16, MenuStyle.COLOR_TITLE)
	name_lbl.custom_minimum_size = Vector2(220, 0)
	row.add_child(name_lbl)
	var path_lbl := MenuStyle.label(path, 15, MenuStyle.COLOR_LICENSE)
	path_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	path_lbl.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	row.add_child(path_lbl)
	vbox.add_child(row)


## One cache: its name, what it takes, and a Clear that asks twice. Everything
## in a cache is made again by itself, but each thing made again is a wait, and
## the shader cache's is a slow launch.
func _add_cache_row(vbox: VBoxContainer, kind: String) -> void:
	var row := MenuStyle.hbox(10)
	var name_lbl := MenuStyle.label(str(StorageCaches.LABELS[kind]), 16, MenuStyle.COLOR_TITLE)
	name_lbl.custom_minimum_size = Vector2(380, 0)
	name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(name_lbl)
	# One line, never wrapped, as the 3D tiles' figure: a wrapped small label is
	# moved to the hint bar by MenuSettingGrid._floor_labels.
	var size_lbl := MenuStyle.label("not scanned", 15, MenuStyle.COLOR_DESC)
	size_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	size_lbl.clip_text = true
	size_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(size_lbl)
	var btn := Button.new()
	btn.text = "Clear"
	btn.custom_minimum_size = Vector2(180, 52)
	# Clearing needs no scan first (it asks twice); a scan that finds the cache
	# empty switches it off.
	var armed := [false]
	btn.pressed.connect(func() -> void:
		var why := StorageCaches.busy_reason(kind, get_tree())
		if not why.is_empty():
			Activity.note("%s: %s" % [StorageCaches.LABELS[kind], why], ActivityLog.Tone.FAILED,
				ActivityLog.NOTE_FAIL_SECONDS, "storage")
			return
		if not armed[0]:
			armed[0] = true
			btn.text = "Press again"
			get_tree().create_timer(4.0).timeout.connect(func() -> void:
				if is_instance_valid(btn) and armed[0]:
					armed[0] = false
					btn.text = "Clear")
			return
		armed[0] = false
		btn.disabled = true
		btn.text = "Clearing..."
		var keep := StorageCaches.keep_for(kind, get_tree())
		print("[Storage] clearing %s (%d folders kept: in use)" % [kind, keep.size()])
		var me: WeakRef = weakref(self)
		BackgroundTask.start(func() -> void:
			var res := StorageCaches.clear(kind, keep)
			SpawnMenuOptionsView._cache_cleared.call_deferred(me, kind, res), false, "storage clear " + kind))
	row.add_child(btn)
	vbox.add_child(row)
	_explain(row, str(StorageCaches.EXPLAIN[kind]))
	_cache_rows[kind] = {"size": size_lbl, "button": btn}


static func _cache_cleared(me: WeakRef, kind: String, res: Dictionary) -> void:
	var removed := int(res["removed"])
	var text := "Cleared %s: %s" % [str(StorageCaches.LABELS[kind]).to_lower(), ByteSize.human(int(res["freed"]))]
	if int(res["kept"]) > 0 or int(res["failed"]) > 0:
		text += ", %d in use kept" % (int(res["kept"]) + int(res["failed"]))
	Activity.note(text if removed > 0 else "%s: nothing to clear" % StorageCaches.LABELS[kind], ActivityLog.Tone.DONE)
	var view := me.get_ref() as SpawnMenuOptionsView
	if kind == StorageCaches.MENU_PICTURES:
		var loop := Engine.get_main_loop() as SceneTree
		MenuThumbBaker.forget_saved_pictures(loop)
	if view != null and is_instance_valid(view):
		var row: Dictionary = view._cache_rows.get(kind, {})
		if not row.is_empty() and is_instance_valid(row["button"]):
			(row["button"] as Button).text = "Clear"
		# Said here, not measured again: a scan walks everything, which is the
		# player's to ask for (Scan now).
		if not row.is_empty() and is_instance_valid(row["size"]):
			(row["size"] as Label).text = "cleared, %s freed" % ByteSize.human(int(res["freed"]))


## Measure every cache, then the SPACE USED list: the caches first, a few
## seconds; the player's data walks every scraped picture and save and is the
## long one (minutes over a Quest's shared storage, for a big library). A press
## while one is out asks for one more after it.
##
## On a THREAD OF ITS OWN, never the worker pool: a low-priority pool task gets
## one thread on a Quest, the same one every threaded resource load waits for,
## so a long walk there held up the room's loads and anything spawned meanwhile.
func _measure_storage() -> void:
	if _storage_measuring:
		_storage_measure_again = true
		return
	_storage_measuring = true
	_storage_measures += 1
	_join_storage_thread()
	StorageCaches.stop_walks = false
	if is_instance_valid(_storage_scan_btn):
		_storage_scan_btn.disabled = true
		_storage_scan_btn.text = "%s  Scanning..." % String.chr(MenuIcons.SCRAPE)
	Activity.begin(STORAGE_SCAN_KEY, "scan", "Measuring storage", {"detail": "Caches", "progress": 0.0,
		"cancel": func() -> void:
			print("[Storage] scan cancelled from the Activity page")
			StorageCaches.stop_walks = true})
	var me: WeakRef = weakref(self)
	_storage_thread = Thread.new()
	_storage_thread.start(func() -> void:
		var began := Time.get_ticks_msec()
		var caches := StorageCaches.measure_all()
		SpawnMenuOptionsView._caches_measured.call_deferred(me, caches, Time.get_ticks_msec() - began)
		began = Time.get_ticks_msec()
		var used := StorageCaches.space_used(func(what: String, done: int, parts: int) -> void:
			SpawnMenuOptionsView._scan_says.call_deferred(what, 0.1 + 0.9 * float(done) / float(maxi(parts, 1))))
		SpawnMenuOptionsView._space_measured.call_deferred(me, used, Time.get_ticks_msec() - began,
			StorageCaches.stop_walks),
		Thread.PRIORITY_LOW)
	print("[Storage] measuring caches and space used on a thread of its own (#%d)" % _storage_measures)


## Main thread: where the scan has got to, on its Activity job.
static func _scan_says(what: String, progress: float) -> void:
	Activity.update(STORAGE_SCAN_KEY, progress, what)


## Waits for the measure's thread to end; told to stop first when `stop`, so a
## view going away does not wait out a whole walk.
func _join_storage_thread(stop := false) -> void:
	if _storage_thread == null:
		return
	if stop and _storage_thread.is_alive():
		StorageCaches.stop_walks = true
		print("[Storage] measure stopped: the view is going away")
	if _storage_thread.is_started():
		_storage_thread.wait_to_finish()
	_storage_thread = null


static func _caches_measured(me: WeakRef, caches: Dictionary, msec: int) -> void:
	var view := me.get_ref() as SpawnMenuOptionsView
	if view == null or not is_instance_valid(view):
		return
	var total := 0
	var summary := PackedStringArray()
	for kind: String in caches:
		var c: Dictionary = caches[kind]
		total += int(c["bytes"])
		summary.append("%s %s" % [kind, ByteSize.human(int(c["bytes"]))])
		var row: Dictionary = view._cache_rows.get(kind, {})
		if row.is_empty() or not is_instance_valid(row["size"]):
			continue
		var n := int(c["files"])
		(row["size"] as Label).text = "empty" if n == 0 else "%s, %d file%s" % [ByteSize.human(int(c["bytes"])), n, "" if n == 1 else "s"]
		var btn := row["button"] as Button
		if btn.text == "Clear" or btn.text == "Clearing...":
			btn.text = "Clear"
			btn.disabled = n == 0
	view._cache_total = total
	print("[Storage] caches measured in %d ms: %s" % [msec, ", ".join(summary)])


static func _space_measured(me: WeakRef, used: Array, msec: int, stopped := false) -> void:
	# The job ends whatever became of the view: it is the player's record.
	if stopped:
		print("[Storage] scan stopped after %d ms: nothing shown" % msec)
		Activity.cancelled(STORAGE_SCAN_KEY)
	else:
		var total := 0
		for pair: Array in used:
			total += int(pair[1])
		Activity.done(STORAGE_SCAN_KEY, "%s of your data, in %.0f s" % [ByteSize.human(total), msec / 1000.0])
	StorageCaches.stop_walks = false
	var view := me.get_ref() as SpawnMenuOptionsView
	if view == null or not is_instance_valid(view):
		return
	view._storage_measuring = false
	view._join_storage_thread()
	if is_instance_valid(view._storage_scan_btn):
		view._storage_scan_btn.disabled = false
		view._storage_scan_btn.text = "%s  Scan now" % String.chr(MenuIcons.SCRAPE)
	if stopped:
		view._storage_measure_again = false
		if is_instance_valid(view._space_used_box):
			for child: Node in view._space_used_box.get_children():
				child.queue_free()
			view._space_used_box.add_child(MenuStyle.label("Scan stopped.", 15, MenuStyle.COLOR_DESC))
		return
	if is_instance_valid(view._space_used_box):
		for child: Node in view._space_used_box.get_children():
			child.queue_free()
		var rows: Array = used.duplicate()
		if view.romm_cache != null:
			rows.insert(4, ["Downloaded games (RomM)", view.romm_cache.total_bytes()])
		rows.append(["Caches (below)", view._cache_total])
		var summary := PackedStringArray()
		for pair: Array in rows:
			var line := MenuStyle.hbox(10)
			var name_lbl := MenuStyle.label(str(pair[0]), 16, MenuStyle.COLOR_TITLE)
			name_lbl.custom_minimum_size = Vector2(380, 0)
			line.add_child(name_lbl)
			line.add_child(MenuStyle.label(ByteSize.human(int(pair[1])), 15, MenuStyle.COLOR_DESC))
			view._space_used_box.add_child(line)
			summary.append("%s %s" % [pair[0], ByteSize.human(int(pair[1]))])
		print("[Storage] space used measured in %d ms: %s" % [msec, ", ".join(summary)])
	if view._storage_measure_again:
		view._storage_measure_again = false
		view._measure_storage()


func _refresh_storage_usage() -> void:
	if not is_instance_valid(_storage_usage_label):
		return
	var parts: Array[String] = []
	if romm_cache != null and romm_config != null:
		parts.append("%s of downloaded games cached, %.0f GB budget"
			% [ByteSize.human(romm_cache.total_bytes()), romm_config.cache_budget_gb])
	var cores := 0
	var dir := DirAccess.open(CoreDownloadManager.default_cores_dir())
	if dir != null:
		dir.list_dir_begin()
		var fname := dir.get_next()
		while fname != "":
			if not dir.current_is_dir() \
					and not CoreDownloadManager.core_name_from_lib_filename(fname).is_empty():
				cores += 1
			fname = dir.get_next()
		dir.list_dir_end()
	parts.append("%d core%s installed" % [cores, "" if cores == 1 else "s"])
	_storage_usage_label.text = " · ".join(PackedStringArray(parts))


# Both halves run on a worker thread, and both must.
#
# Measured on a 72-system library: the scan is ~160 ms, which is fourteen dropped
# frames at 90 Hz — a visible judder in a headset, not a pause. Removing is far
# worse: the same library offered 3,164 files to unlink, and that is seconds.
#
# StorageCleanup is static and shares nothing — each call builds its own
# GamelistManager and RommCacheManifest — so the worker touches no state the main
# thread can see. Results come back through call_deferred, and only the main
# thread ever builds a Control.

func _exit_tree() -> void:
	# A Thread freed while running prints "destroyed without its completion having
	# been realized" and leaves the worker writing into a freed view.
	_join_cleanup_thread()
	_join_storage_thread(true)


func _join_cleanup_thread() -> void:
	if _cleanup_thread != null:
		if _cleanup_thread.is_started():
			_cleanup_thread.wait_to_finish()
		_cleanup_thread = null


## Scan and render. Idempotent — pressing it again rescans, which is what you
## want after removing a core.
func _on_cleanup_scan_pressed() -> void:
	if _cleanup_panel == null or _cleanup_busy:
		return
	# A live transfer's .part is indistinguishable from an abandoned one, and the
	# sweep would offer to delete the download in progress.
	var dl: Object = romm_downloader
	if dl != null and dl.is_busy():
		Activity.note("Finish the download first — a running transfer looks like leftovers", ActivityLog.Tone.FAILED, ActivityLog.NOTE_FAIL_SECONDS, "cleanup")
		return

	_set_cleanup_busy(true)
	_show_cleanup_status("Looking through your library…")
	_join_cleanup_thread()
	_cleanup_thread = Thread.new()
	_cleanup_thread.start(_cleanup_scan_worker)


func _cleanup_scan_worker() -> void:
	_on_cleanup_scanned.call_deferred(StorageCleanup.scan())


func _on_cleanup_scanned(found: Dictionary) -> void:
	_set_cleanup_busy(false)
	_cleanup_found = found
	_cleanup_selected.clear()
	# Everything safe starts ticked; saves never do. The user came here to clean
	# up, so the safe set is the default — but nothing irreversible is opted in
	# on their behalf.
	for kind: String in StorageCleanup.DEFAULT_SELECTED:
		if _cleanup_found.has(kind):
			_cleanup_selected[kind] = true
	_rebuild_cleanup_panel()


## A one-line placeholder in the results area while a worker runs, so the page
## says what is happening rather than looking inert.
func _set_cleanup_busy(busy: bool) -> void:
	_cleanup_busy = busy
	if is_instance_valid(_cleanup_scan_btn):
		_cleanup_scan_btn.disabled = busy


func _show_cleanup_status(text: String) -> void:
	if not is_instance_valid(_cleanup_panel):
		return
	for c in _cleanup_panel.get_children():
		c.queue_free()
	var lbl := MenuStyle.label("%s  %s" % [String.chr(MenuIcons.BUSY), text],
		16, MenuIcons.TINT_BUSY)
	lbl.add_theme_font_override("font", MenuIcons.symbols())
	_cleanup_panel.add_child(lbl)


func _rebuild_cleanup_panel() -> void:
	for c in _cleanup_panel.get_children():
		c.queue_free()

	if _cleanup_found.is_empty():
		_cleanup_panel.add_child(MenuStyle.label(
			"Nothing to clean up — everything on disk is in use.", 16, MenuIcons.TINT_OK))
		return

	# A VRCheck, not a CheckBox and not a VRToggle. These rows are a selection out
	# of a list, which is what a tickbox means; an ON/OFF switch reads as a
	# setting that persists. Godot's own CheckBox is unusable here twice over: its
	# ~16 px indicator is a few faint pixels at panel distance, and it defaults to
	# ACTION_MODE_BUTTON_PRESS while every click inside a Viewport2DIn3D arrives
	# as TWO presses — each tap flipped it twice and left it where it started.
	for kind: String in _cleanup_found:
		var entry: Dictionary = _cleanup_found[kind]
		var is_saves := kind == StorageCleanup.SAVES

		var row := MenuStyle.hbox(10)
		row.custom_minimum_size = Vector2(0, 62)

		var lbl := MenuStyle.label("%s  —  %d item%s" % [str(entry["label"]),
			int(entry["count"]), "" if int(entry["count"]) == 1 else "s"], 18,
			# Saves read differently from the rest, and the colour is the only
			# warning that survives being skim-read.
			MenuIcons.TINT_WARN if is_saves else MenuStyle.COLOR_TITLE)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if is_saves:
			lbl.tooltip_text = "Game progress. Once deleted it cannot be downloaded again."
		row.add_child(lbl)

		var size_lbl := MenuStyle.label(
			String.humanize_size(int(entry["bytes"])), 16, MenuIcons.TINT_MUTED)
		size_lbl.custom_minimum_size = Vector2(130, 0)
		size_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		size_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(size_lbl)

		row.add_child(VRCheck.create(bool(_cleanup_selected.get(kind, false)),
			func(on: bool) -> void: _cleanup_selected[kind] = on))

		# The scrollbar is 40 px and drawn over the content, so without this the
		# switch sits underneath it — the same gutter every other list here keeps.
		var gutter := Control.new()
		gutter.custom_minimum_size = Vector2(44, 0)
		gutter.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(gutter)

		_cleanup_panel.add_child(row)

	var actions := MenuStyle.hbox(10)
	actions.custom_minimum_size = Vector2(0, 56)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(spacer)

	var close := Button.new()
	close.text = "Close"
	close.custom_minimum_size = Vector2(140, 50)
	close.add_theme_font_size_override("font_size", 17)
	close.pressed.connect(func() -> void:
		_cleanup_found.clear()
		_cleanup_selected.clear()
		_rebuild_cleanup_panel()
		for c in _cleanup_panel.get_children():
			c.queue_free())
	actions.add_child(close)

	var go := Button.new()
	go.add_theme_font_override("font", MenuIcons.symbols())
	go.add_theme_font_size_override("font_size", 17)
	go.custom_minimum_size = Vector2(230, 50)
	go.text = "%s  Delete selected" % String.chr(MenuIcons.DELETE_FOREVER)
	go.add_theme_color_override("font_color", MenuIcons.TINT_DELETE)
	go.pressed.connect(_on_cleanup_confirm)
	actions.add_child(go)

	var act_gutter := Control.new()
	act_gutter.custom_minimum_size = Vector2(44, 0)
	act_gutter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	actions.add_child(act_gutter)

	_cleanup_panel.add_child(actions)


func _on_cleanup_confirm() -> void:
	if _cleanup_busy:
		return
	var kinds: Array = []
	for kind: String in _cleanup_selected:
		if bool(_cleanup_selected[kind]):
			kinds.append(kind)
	if kinds.is_empty():
		Activity.note("Nothing selected", ActivityLog.Tone.FAILED, ActivityLog.NOTE_SECONDS, "cleanup")
		return

	var total := 0
	for kind: String in kinds:
		total += int((_cleanup_found[kind] as Dictionary)["count"])

	_set_cleanup_busy(true)
	_show_cleanup_status("Removing %d item%s…" % [total, "" if total == 1 else "s"])
	# The findings are handed to the worker by value so a repaint on this side
	# cannot mutate what is being deleted halfway through.
	var snapshot := _cleanup_found.duplicate(true)
	_join_cleanup_thread()
	_cleanup_thread = Thread.new()
	_cleanup_thread.start(_cleanup_remove_worker.bind(snapshot, kinds))


func _cleanup_remove_worker(found: Dictionary, kinds: Array) -> void:
	var res := StorageCleanup.remove(found, kinds)
	# Rescanned on the worker too, rather than assuming: a category may have been
	# partly undeletable, and the panel would otherwise claim work it did not do.
	res["found"] = StorageCleanup.scan()
	_on_cleanup_removed.call_deferred(res)


func _on_cleanup_removed(res: Dictionary) -> void:
	_set_cleanup_busy(false)
	Activity.note("Removed %d item%s, freed %s" % [int(res["removed"]),
			"" if int(res["removed"]) == 1 else "s",
			String.humanize_size(int(res["freed"]))], ActivityLog.Tone.DONE, ActivityLog.NOTE_SECONDS, "cleanup")

	_cleanup_found = res.get("found", {}) as Dictionary
	_cleanup_selected.clear()
	for kind: String in StorageCleanup.DEFAULT_SELECTED:
		if _cleanup_found.has(kind):
			_cleanup_selected[kind] = true
	_rebuild_cleanup_panel()
	_refresh_storage_usage()


## Which region's console names the tiles wear. Folders and search are not
## affected: every regional folder name still merges into its tile, and every
## regional name still finds it.
func _build_region_names_option(vbox: VBoxContainer) -> void:
	MenuStyle.section(vbox, "Names and Language")
	vbox.add_child(MenuStyle.spacer(10))
	var drop := VRDropdown.create("Console Names", _region_names_items(),
		_region_names_shown(), 1, Vector2(340, 52), MenuStyle.MENU_NAME_SIZE)
	drop.item_selected.connect(func(id: Variant) -> void:
		AppPrefs.set_region_names(str(id)))
	# Not picked yet, the dropdown shows the outlet region's answer, so it moves
	# with the Outlet Region dropdown until the player picks here. A method rather
	# than a lambda: the autoload outlives this view, and a method connection goes
	# away when the view does.
	_region_names_drop = drop
	AppPrefs.mains_region_changed.connect(_on_mains_for_region_names)
	vbox.add_child(drop)
	vbox.add_child(MenuStyle.hint(
		"Genesis or Mega Drive, TurboGrafx-16 or PC Engine. Also the cartridge a game with no known region gets. Starts from your outlet region."))


## The dropdown's rows, each with its flag; Original has no region to fly.
##
## REGIONS rows are [id, label] and a VRDropdown row is [label, id]. Passed
## through unswapped, the list read "us" / "eu" / "jp" and a pick sent "USA",
## which set_region_names refuses -- the dropdown did nothing at all.
func _region_names_items() -> Array:
	var items: Array = []
	for r: Array in RegionalNames.REGIONS:
		var id: String = r[0]
		var label: String = r[1]
		if RegionalNames.LABELS.has(id):
			label = "%s  %s" % [MenuIcons.region_flag(id), label]
		items.append([label, id])
	return items


## The row the dropdown shows selected: the pick, else the outlet region's.
func _region_names_shown() -> String:
	var pick := AppPrefs.region_names
	return pick if not pick.is_empty() else RegionalNames.outlet_region()


func _on_mains_for_region_names(_region: String) -> void:
	if is_instance_valid(_region_names_drop):
		_region_names_drop.select_id(_region_names_shown())


## What the emulators are told: the player's name and language. Both start
## automatic and say what that resolves to.
func _build_core_identity_options(vbox: VBoxContainer) -> void:
	vbox.add_child(MenuStyle.spacer(10))
	var system_label := CoreLanguage.label(CoreLanguage.for_locale(OS.get_locale()))
	var items: Array = [["Automatic (%s)" % system_label, "auto"]]
	for row: Array in CoreLanguage.LANGUAGES:
		items.append([str(row[1]), str(row[0])])
	var current := AppPrefs.core_language if not AppPrefs.core_language.is_empty() else "auto"
	var drop := VRDropdown.create("Emulator Language", items, current, 3,
		Vector2(340, 52), MenuStyle.MENU_NAME_SIZE)
	drop.item_selected.connect(func(id: Variant) -> void:
		AppPrefs.set_core_language("" if str(id) == "auto" else str(id)))
	vbox.add_child(drop)
	vbox.add_child(MenuStyle.hint(
		"The system language a console starts in where it has one (GameCube, Wii, PSP, DS, Dreamcast), and the language of core options that are translated. Takes effect the next time a console is switched on."))

	vbox.add_child(MenuStyle.spacer(10))
	_player_name_edit = _add_options_text_field(vbox, "Player Name", AppPrefs.player_name,
		func(text: String) -> void:
			AppPrefs.set_player_name(text)
			if is_instance_valid(_player_name_edit):
				_player_name_edit.text = AppPrefs.player_name)
	_player_name_edit.max_length = 32
	# A name and its field: a setting, so its small print goes on the hint bar.
	MenuSettingGrid.mark(_player_name_edit.get_parent())
	_refresh_player_name_placeholder()
	if RA.is_available():
		RA.login_changed.connect(_on_ra_login_for_player_name)
	vbox.add_child(MenuStyle.hint(
		"The name emulators are given: a PSP's nickname, a DS's owner name, a netplay handle. Left empty it is your RetroAchievements name, else your computer's login name, else \"Player\" (shown in the field)."))


func _refresh_player_name_placeholder() -> void:
	if is_instance_valid(_player_name_edit):
		_player_name_edit.placeholder_text = AppPrefs.auto_player_name()


func _on_ra_login_for_player_name(_logged_in: bool, _display: String, _error: String) -> void:
	_refresh_player_name_placeholder()


## System Filter option — off shows the media players, test core and
## single-game cores that SystemFilter keeps out of the Download grid.
func _build_system_filter_options(vbox: VBoxContainer) -> void:
	MenuStyle.section(vbox, "Systems Shown")
	vbox.add_child(MenuStyle.spacer(10))

	_toggle_row(vbox, "Libretro System Filter", AppPrefs.system_filter, func(on: bool) -> void:
		AppPrefs.system_filter = on
		AppPrefs.save_prefs()
		system_filter_changed.emit()
	, Callable(), 68, "Hide %d non-console systems" % SystemFilter.hidden_ids().size())

	_build_bios_boot_override(vbox)
	_build_arcade_attract(vbox)
	_build_arcade_pedal(vbox)
	_build_arcade_motion(vbox)


## The switch that makes a switched-on arcade cabinet show its game instead of running it.
func _build_arcade_attract(vbox: VBoxContainer) -> void:
	MenuStyle.section(vbox, "Arcade")
	vbox.add_child(MenuStyle.spacer(10))

	_toggle_row(vbox, "Arcade Attract Mode", AppPrefs.arcade_attract_mode, func(on: bool) -> void:
		AppPrefs.arcade_attract_mode = on
		# Every cabinet's power button is a switch or a start button by this option.
		get_tree().call_group("spawned", "refresh_power_switch")
		AppPrefs.save_prefs()
	, Callable(), 68,
		"Cabinets, when turned on, show their game's video instead of starting the core until a coin or controller is used.")

	vbox.add_child(MenuStyle.spacer(10))
	_limit_field(vbox, "Attract Videos at Once", AppPrefs.arcade_attract_videos, 0, func(count: int) -> void:
		AppPrefs.arcade_attract_videos = count
		print("[Attract] videos at once: %d (-1 = no limit)" % count)
		AppPrefs.save_prefs())
	_limit_field(vbox, "Attract Video Distance (meters)", AppPrefs.arcade_attract_range, 1, func(meters: int) -> void:
		AppPrefs.arcade_attract_range = meters
		print("[Attract] videos play within %d m (-1 = no limit)" % meters)
		AppPrefs.save_prefs())
	vbox.add_child(MenuStyle.hint(
		"The cabinets nearest to where you look play their video, the others show a picture of the game. 0 videos is pictures only. Choose fewer videos, or a shorter distance, if a room full of cabinets runs slowly."))


## A whole number the player types, `least` or more, with a No Limit button beside it (AppPrefs.ATTRACT_NO_LIMIT, an empty
## field that says so). The field is rewritten with what took effect.
func _limit_field(vbox: VBoxContainer, label: String, value: int, least: int, applied: Callable) -> LineEdit:
	var edit := _add_options_text_field(vbox, label, limit_text(value), func(_text: String) -> void: pass, false, true)
	edit.placeholder_text = "No limit"
	var held: Array[int] = [value]
	var take := func(text: String) -> void:
		var typed := parse_limit(text, least)
		edit.text = limit_text(typed)
		if typed != held[0]:
			held[0] = typed
			applied.call(typed)
	edit.text_submitted.connect(take)
	edit.focus_exited.connect(func() -> void: take.call(edit.text))
	var none := MenuStyle.row_button("No Limit", MenuStyle.MENU_VALUE_SIZE, 150, 48, false)
	none.pressed.connect(func() -> void: take.call(""))
	edit.get_parent().add_child(none)
	return edit


static func limit_text(value: int) -> String:
	return "" if value == AppPrefs.ATTRACT_NO_LIMIT else str(value)


## What was typed: an empty field, or no number at all, is no limit.
static func parse_limit(text: String, least: int) -> int:
	var t := text.strip_edges()
	return clampi(t.to_int(), least, AppPrefs.ATTRACT_MOST) if t.is_valid_int() else AppPrefs.ATTRACT_NO_LIMIT


## How a gun game's foot pedal is worked in a headset, which reads no feet (AppPrefs.arcade_pedal_mode). You are
## out of cover while you hold the gun; the gun hand's A or X and the pedal key take cover in every mode.
func _build_arcade_pedal(vbox: VBoxContainer) -> void:
	vbox.add_child(MenuStyle.spacer(10))
	# VRDropdown, never OptionButton: every Viewport2Din3D click fires twice.
	var drop := VRDropdown.create("Gun Game Pedal", [
			["A or X only", AppPrefs.PEDAL_BUTTON],
			["Also the other hand's trigger", AppPrefs.PEDAL_FREE_HAND],
			["Also by ducking", AppPrefs.PEDAL_DUCK],
		], AppPrefs.arcade_pedal_mode, 1, Vector2(340, 52), MenuStyle.MENU_NAME_SIZE)
	drop.item_selected.connect(func(id: Variant) -> void:
		AppPrefs.arcade_pedal_mode = str(id)
		AppPrefs.save_prefs()
	)
	vbox.add_child(drop)
	vbox.add_child(MenuStyle.hint(
		"Time Crisis and its kin: holding the gun you are out of cover. A or X (Space, or RB on a pad) always takes cover; this picks what else does."))


## Whether a sit-down cabinet on a moving base moves (AppPrefs.arcade_motion): After Burner's deluxe, Out Run's, Power Drift's, Space Harrier's. Its seat and
## cabin tilt a few degrees with the stick or the wheel, and the player in the seat goes with them.
func _build_arcade_motion(vbox: VBoxContainer) -> void:
	vbox.add_child(MenuStyle.spacer(10))
	var drop := VRDropdown.create("Cabinet Motion", [
			["Automatic", AppPrefs.MOTION_AUTO],
			["Always", AppPrefs.MOTION_ON],
			["Never", AppPrefs.MOTION_OFF],
		], AppPrefs.arcade_motion, 1, Vector2(340, 52), MenuStyle.MENU_NAME_SIZE)
	drop.item_selected.connect(func(id: Variant) -> void:
		AppPrefs.arcade_motion = str(id)
		AppPrefs.save_prefs()
	)
	vbox.add_child(drop)
	vbox.add_child(MenuStyle.hint(
		"Cockpits that were on a moving base tilt a few degrees with the stick or the wheel, and take you with them. Automatic is on at a desk and off in a headset."))


## The switch that hands the BIOS-boot core options back to the player.
##
## Nothing to emit: the pins are re-read when a machine powers on and when an
## options list is populated, so an open panel does not need telling.
func _build_bios_boot_override(vbox: VBoxContainer) -> void:
	MenuStyle.section(vbox, "BIOS")
	vbox.add_child(MenuStyle.spacer(10))

	_toggle_row(vbox, "Override BIOS Boot Options", AppPrefs.bios_boot_override, func(on: bool) -> void:
		AppPrefs.bios_boot_override = on
		AppPrefs.save_prefs()
	, Callable(), 68, "Let the core options that play a machine's boot screen be changed")


## Android / Quest only — the tab is not built on desktop at all.
func _build_file_server_options(vbox: VBoxContainer) -> void:
	vbox.add_child(MenuStyle.spacer(10))

	# The switch IS the server: it reads whether it is listening and is never saved,
	# so every launch starts with it off (a saved ON once showed a server that a room
	# change had stopped). A start that fails flips it back off.
	var running := web_server != null and web_server.is_running()
	_server_toggle = _toggle_row(vbox, "Web File Manager", running, func(on: bool) -> void:
		if web_server == null:
			push_warning("[Options] Web File Manager switch with no server (not Android?)")
			return
		if on and not web_server.start():
			push_warning("[Options] Web File Manager failed to start; switch back off")
			_server_toggle.set_deferred("button_pressed", false)
			return
		if not on:
			web_server.stop()
		print("[Options] Web File Manager %s" % ("on" if on else "off"))
		_server_address_label.visible = on
	)

	_server_address_label = Label.new()
	_server_address_label.add_theme_font_size_override("font_size", 16)
	_server_address_label.add_theme_color_override("font_color", MenuStyle.COLOR_DESC)
	# Both: the LAN address for a phone or PC, and localhost for the headset's own
	# browser, which a player in the headset reaches without another device.
	_server_address_label.text = WebFileServer.address_text(scraper_config.ensure_web_server_pin())
	_server_address_label.visible = running
	vbox.add_child(_server_address_label)
	if web_server != null and not web_server.running_changed.is_connected(_sync_server_controls):
		web_server.running_changed.connect(_sync_server_controls)


func _sync_server_controls(running: bool) -> void:
	if is_instance_valid(_server_toggle):
		_server_toggle.set_state_no_signal(running)
	if is_instance_valid(_server_address_label):
		_server_address_label.visible = running


## ScreenScraper.fr credentials and scrape preferences.
func _build_scraper_options(vbox: VBoxContainer) -> void:
	# For now every option here is ScreenScraper's: one group, under its name.
	MenuStyle.section(vbox, "ScreenScraper.fr")
	vbox.add_child(MenuStyle.spacer(10))

	# User credentials
	_add_options_text_field(vbox, "Username (ssid)", scraper_config.ssid, func(text: String):
		scraper_config.ssid = text
		scraper_config.save_config()
		_refresh_scrape_threads()
	)
	_add_options_text_field(vbox, "Password", scraper_config.sspassword, func(text: String):
		scraper_config.sspassword = text
		scraper_config.save_config()
		_refresh_scrape_threads()
	, true)

	# How many scrapes run at once is the account's to say, so the number is
	# shown: it is the one visible sign that signing in changed anything.
	var threads_row := HBoxContainer.new()
	threads_row.add_theme_constant_override("separation", 10)
	threads_row.custom_minimum_size = Vector2(0, 40)
	vbox.add_child(threads_row)
	_scrape_threads_label = MenuStyle.label("Scrape threads: 1", MenuStyle.MENU_VALUE_SIZE, MenuStyle.COLOR_LICENSE)
	threads_row.add_child(_scrape_threads_label)
	if _scrape_queue != null:
		_scrape_threads_label.text = "Scrape threads: %d" % _scrape_queue.thread_count()
		if not _scrape_queue.threads_changed.is_connected(_on_scrape_threads_changed):
			_scrape_queue.threads_changed.connect(_on_scrape_threads_changed)

	# Off by default: a queued batch would otherwise stop at a popup after
	# every game. On, each result is shown before anything is written.
	_toggle_row(vbox, "Approve scrapes before saving", scraper_config.approve_scrapes, func(on: bool) -> void:
		scraper_config.approve_scrapes = on
		scraper_config.save_config()
	, Callable(), 56)

	# Scrape games that arrive without being browsed to (RomM downloads,
	# netplay matches). Works signed out too, on the anonymous allowance.
	_toggle_row(vbox, "Auto-scrape downloaded games", scraper_config.auto_scrape, func(on: bool) -> void:
		scraper_config.auto_scrape = on
		scraper_config.save_config()
	, Callable(), 56)

	# Region and language priorities: tick any, order with the arrows. First
	# match wins in ScreenscraperClient, so the order is the setting.
	var regions := VRPriorityDropdown.create("Region Priority",
		_priority_items(ScraperConfig.REGIONS), scraper_config.region_priorities)
	regions.order_changed.connect(func(order: Array[String]) -> void:
		scraper_config.region_priorities = order
		scraper_config.save_config()
	)
	vbox.add_child(regions)

	var languages := VRPriorityDropdown.create("Language Priority",
		_priority_items(ScraperConfig.LANGUAGES), scraper_config.language_priorities)
	languages.order_changed.connect(func(order: Array[String]) -> void:
		scraper_config.language_priorities = order
		scraper_config.save_config()
	)
	vbox.add_child(languages)


## A ScraperConfig catalogue ([code, name, flag key]) as VRPriorityDropdown
## items ([code, name, glyph]). ScreenScraper's own "ss" region has no flag, so
## it takes the scrape glyph.
static func _priority_items(table: Array) -> Array:
	var out: Array = []
	for entry: Array in table:
		var glyph := MenuIcons.region_flag(str(entry[2]))
		if glyph.is_empty():
			glyph = String.chr(MenuIcons.SCRAPE)
		out.append([entry[0], entry[1], glyph])
	return out

func _on_scrape_threads_changed(threads: int) -> void:
	if is_instance_valid(_scrape_threads_label):
		_scrape_threads_label.text = "Scrape threads: %d" % threads


## Credentials changed: ask the account again, and reflect the answer.
func _refresh_scrape_threads() -> void:
	if _scrape_queue != null:
		_scrape_queue.refresh_threads()


## Show or hide the unencrypted-connection note under the URL field.
func _refresh_romm_scheme_note() -> void:
	if not is_instance_valid(_romm_scheme_note):
		return
	var plain := not romm_config.is_encrypted()
	_romm_scheme_note.visible = plain
	if plain:
		_romm_scheme_note.text = "! Unencrypted (http). Your sign-in is sent in the clear."


## Persist the RomM config AND hand it to the sync layer.
##
## RommSaveSync.setup() has existed since that layer landed and nothing ever
## called it, so a server, a token or a switch changed here stayed invisible to
## it until the app was restarted — the sync thread went on using the config it
## read at boot. Every write in this tab goes through here now.
func _save_romm_config() -> void:
	romm_config.save_config()
	SaveSync.setup(romm_config)
	# BOTH sync layers, or the one that was added second inherits exactly the
	# bug this helper exists to fix: StateSync would go on using the config it
	# read at boot, so a server set up during the session would leave the States
	# tab reporting "on this device" for every row until the app restarted.
	StateSync.setup(romm_config)


## The Kavita server the Books tab browses, signed in with an Auth Key (Kavita's
## Preferences > Clients) or by a username and password that are exchanged for the
## account's key once and never kept. Pasting the OPDS URL from that page into the
## URL or key field fills in both.
func _build_kavita_options(vbox: VBoxContainer) -> void:
	vbox.add_child(MenuStyle.spacer(10))
	var cfg := KavitaConfig.new()
	cfg.load_config()

	MenuStyle.menu_switch_row(vbox, "Enable Kavita library", cfg.enabled,
			"Browse and download books from Kavita on the Books tab") \
		.toggled.connect(func(on: bool) -> void:
			cfg.enabled = on
			cfg.save_config()
			print("[Kavita] enabled -> %s" % on))

	MenuStyle.menu_switch_row(vbox, "Send progress to the server", cfg.send_progress,
			"Tell Kavita which page you are on, so its Continue Reading list follows") \
		.toggled.connect(func(on: bool) -> void:
			cfg.send_progress = on
			cfg.save_config()
			print("[Kavita] send progress -> %s" % on))

	MenuStyle.menu_switch_row(vbox, "Show on the Posters tab", cfg.posters_enabled,
			"Hang series and book covers from Kavita on the Posters tab") \
		.toggled.connect(func(on: bool) -> void:
			cfg.posters_enabled = on
			cfg.save_config()
			print("[Kavita] posters tab -> %s" % on))

	MenuStyle.menu_switch_row(vbox, "Resume from the server", cfg.resume_from_server,
			"A book left part-way opens at that page the first time you open it") \
		.toggled.connect(func(on: bool) -> void:
			cfg.resume_from_server = on
			cfg.save_config()
			print("[Kavita] resume from server -> %s" % on))

	# Lambdas capture locals by VALUE when made, so the two fields go in a
	# dictionary the handlers share, filled in once both exist.
	var ui := {}
	var note := MenuStyle.label("", 15, MenuStyle.COLOR_BTN_UPD)
	var refresh_note := func() -> void:
		note.visible = not cfg.is_encrypted()
		note.text = "! Unencrypted (http). Your Auth Key, and a password you sign in with, are sent in the clear."
	# A pasted OPDS URL holds the server AND the key: fill both, whichever field
	# it went into.
	var take_opds := func(text: String) -> bool:
		if not cfg.apply_opds_url(text):
			return false
		(ui.url as LineEdit).text = cfg.base_url
		(ui.key as LineEdit).text = cfg.auth_key
		cfg.save_config()
		refresh_note.call()
		Activity.note("Server and Auth Key read from the OPDS URL", ActivityLog.Tone.DONE, ActivityLog.NOTE_SECONDS, "kavita:conn")
		return true

	ui.url = _add_options_text_field(vbox, "Server or OPDS URL", cfg.base_url,
		func(text: String) -> void:
			if take_opds.call(text):
				return
			cfg.base_url = KavitaConfig.normalize_url(text)
			(ui.url as LineEdit).text = cfg.base_url
			cfg.save_config()
			refresh_note.call())
	vbox.add_child(note)
	refresh_note.call()

	# VRDropdown, never OptionButton: every Viewport2Din3D click fires twice.
	var mode_drop := VRDropdown.create("Sign in with",
		[["Auth Key", KavitaConfig.AUTH_KEY], ["Username + password", KavitaConfig.AUTH_PASSWORD]],
		cfg.auth_mode, 1, Vector2(300, 56), MenuStyle.MENU_NAME_SIZE)
	vbox.add_child(mode_drop)

	ui.key = _add_options_text_field(vbox, "Auth Key", cfg.auth_key,
		func(text: String) -> void:
			if take_opds.call(text):
				return
			cfg.auth_key = text.strip_edges()
			cfg.save_config()
	, true)

	ui.user = _add_options_text_field(vbox, "Username", cfg.username,
		func(text: String) -> void:
			cfg.username = text.strip_edges()
			cfg.save_config())
	# Never written anywhere: handed to KavitaClient.sign_in once and cleared.
	ui.password = _add_options_text_field(vbox, "Password", "", func(_text: String) -> void: pass, true)

	var signin_btn := Button.new()
	signin_btn.text = "  Sign in  "
	signin_btn.custom_minimum_size = Vector2(0, 56)
	signin_btn.add_theme_font_size_override("font_size", 18)
	var last_press := {"frame": -1}
	signin_btn.pressed.connect(func() -> void:
		# Signing in is not idempotent, and a Viewport2Din3D click arrives twice.
		if last_press.frame == Engine.get_process_frames():
			return
		last_press.frame = Engine.get_process_frames()
		var user := (ui.user as LineEdit).text.strip_edges()
		var password := (ui.password as LineEdit).text
		(ui.password as LineEdit).text = ""
		Activity.note("Signing in to Kavita…", ActivityLog.Tone.BUSY, 0.0, "kavita:conn")
		var res: Dictionary = await KavitaClient.sign_in(self, cfg, user, password)
		if res.ok:
			cfg.save_config()
			(ui.key as LineEdit).text = cfg.auth_key
			Activity.note("Signed in to Kavita as %s; its Auth Key is saved" % res.user, ActivityLog.Tone.DONE,
				ActivityLog.NOTE_SECONDS, "kavita:conn")
		else:
			Activity.note(str(res.error), ActivityLog.Tone.FAILED, ActivityLog.NOTE_FAIL_SECONDS, "kavita:conn"))
	vbox.add_child(signin_btn)

	# The key row for a pasted key; username, password and Sign in otherwise. A
	# key fetched by signing in still works from the key row afterwards.
	var show_mode := func() -> void:
		var by_password := cfg.auth_mode == KavitaConfig.AUTH_PASSWORD
		(ui.key as LineEdit).get_parent().visible = not by_password
		(ui.user as LineEdit).get_parent().visible = by_password
		(ui.password as LineEdit).get_parent().visible = by_password
		signin_btn.visible = by_password
	mode_drop.item_selected.connect(func(id: Variant) -> void:
		cfg.auth_mode = str(id)
		cfg.save_config()
		print("[Kavita] sign in with -> %s" % cfg.auth_mode)
		show_mode.call())
	show_mode.call()

	vbox.add_child(MenuStyle.hint("In Kavita: Preferences > Clients. Copy an Auth Key, or the "
		+ "OPDS URL (it ends in the key), or sign in once with your username and password: "
		+ "only the Auth Key that gives is kept. The account needs download permission."))

	# Downloaded books past this go, least recently used first (KavitaCache).
	var usage := MenuStyle.label("", 15, MenuStyle.COLOR_DESC)
	var show_usage := func() -> void:
		usage.text = "Downloaded books and covers use %s of %s" % [ByteSize.human(KavitaCache.usage_bytes()),
			ByteSize.human(cfg.cache_budget_bytes())]
	_add_options_text_field(vbox, "Download budget (GB)", str(cfg.cache_budget_gb),
		func(text: String) -> void:
			var v := text.strip_edges().to_float()
			if v > 0.0:
				cfg.cache_budget_gb = v
				cfg.save_config()
				KavitaCache.evict(KavitaCache.dir_for(cfg), cfg.cache_budget_bytes(), KavitaCache.open_book_paths(self))
				show_usage.call())
	vbox.add_child(usage)
	show_usage.call()

	var test_btn := Button.new()
	test_btn.text = "  Test connection  "
	test_btn.custom_minimum_size = Vector2(0, 56)
	test_btn.add_theme_font_size_override("font_size", 18)
	test_btn.pressed.connect(func() -> void:
		Activity.note("Contacting Kavita…", ActivityLog.Tone.BUSY, 0.0, "kavita:conn")
		var res: Dictionary = await KavitaClient.test_connection(self, cfg)
		print("[Kavita] test connection: %s" % res.summary)
		Activity.note(str(res.summary), ActivityLog.Tone.DONE if res.ok else ActivityLog.Tone.FAILED,
			MenuToasts.DWELL_OK if res.ok else MenuToasts.DWELL_FAIL, "kavita:conn"))
	vbox.add_child(test_btn)


## Komga's section, KavitaConfig's arrangement: the server, an API key (pasted, or
## made by signing in once), a download budget and a test.
func _build_komga_options(vbox: VBoxContainer) -> void:
	vbox.add_child(MenuStyle.spacer(10))
	var cfg := KomgaConfig.new()
	cfg.load_config()

	MenuStyle.menu_switch_row(vbox, "Enable Komga library", cfg.enabled,
			"Browse and download books from Komga on the Books tab") \
		.toggled.connect(func(on: bool) -> void:
			cfg.enabled = on
			cfg.save_config()
			print("[Komga] enabled -> %s" % on))

	MenuStyle.menu_switch_row(vbox, "Send progress to the server", cfg.send_progress,
			"Tell Komga which page you are on, so its read progress follows") \
		.toggled.connect(func(on: bool) -> void:
			cfg.send_progress = on
			cfg.save_config()
			print("[Komga] send progress -> %s" % on))

	MenuStyle.menu_switch_row(vbox, "Show on the Posters tab", cfg.posters_enabled,
			"Hang series and book covers from Komga on the Posters tab") \
		.toggled.connect(func(on: bool) -> void:
			cfg.posters_enabled = on
			cfg.save_config()
			print("[Komga] posters tab -> %s" % on))

	MenuStyle.menu_switch_row(vbox, "Resume from the server", cfg.resume_from_server,
			"A book left part-way opens at that page the first time you open it") \
		.toggled.connect(func(on: bool) -> void:
			cfg.resume_from_server = on
			cfg.save_config()
			print("[Komga] resume from server -> %s" % on))

	# Lambdas capture locals by VALUE when made, so the fields go in a dictionary
	# the handlers share, filled in once they exist.
	var ui := {}
	var note := MenuStyle.label("", 15, MenuStyle.COLOR_BTN_UPD)
	var refresh_note := func() -> void:
		note.visible = not cfg.is_encrypted()
		note.text = "! Unencrypted (http). Your API key, and a password you sign in with, are sent in the clear."

	ui.url = _add_options_text_field(vbox, "Server URL", cfg.base_url,
		func(text: String) -> void:
			cfg.base_url = KomgaConfig.normalize_url(text)
			(ui.url as LineEdit).text = cfg.base_url
			cfg.save_config()
			refresh_note.call())
	vbox.add_child(note)
	refresh_note.call()

	# VRDropdown, never OptionButton: every Viewport2Din3D click fires twice.
	var mode_drop := VRDropdown.create("Sign in with",
		[["API Key", KomgaConfig.AUTH_KEY], ["Username + password", KomgaConfig.AUTH_PASSWORD]],
		cfg.auth_mode, 1, Vector2(300, 56), MenuStyle.MENU_NAME_SIZE)
	vbox.add_child(mode_drop)

	ui.key = _add_options_text_field(vbox, "API Key", cfg.auth_key,
		func(text: String) -> void:
			cfg.auth_key = text.strip_edges()
			cfg.save_config()
	, true)

	ui.user = _add_options_text_field(vbox, "Username", cfg.username,
		func(text: String) -> void:
			cfg.username = text.strip_edges()
			cfg.save_config())
	# Never written anywhere: handed to KomgaClient.sign_in once and cleared.
	ui.password = _add_options_text_field(vbox, "Password", "", func(_text: String) -> void: pass, true)

	var signin_btn := Button.new()
	signin_btn.text = "  Sign in  "
	signin_btn.custom_minimum_size = Vector2(0, 56)
	signin_btn.add_theme_font_size_override("font_size", 18)
	var last_press := {"frame": -1}
	signin_btn.pressed.connect(func() -> void:
		# Signing in makes a key on the server, and a Viewport2Din3D click arrives twice.
		if last_press.frame == Engine.get_process_frames():
			return
		last_press.frame = Engine.get_process_frames()
		var user := (ui.user as LineEdit).text.strip_edges()
		var password := (ui.password as LineEdit).text
		(ui.password as LineEdit).text = ""
		Activity.note("Signing in to Komga…", ActivityLog.Tone.BUSY, 0.0, "komga:conn")
		var res: Dictionary = await KomgaClient.sign_in(self, cfg, user, password)
		if res.ok:
			cfg.save_config()
			(ui.key as LineEdit).text = cfg.auth_key
			Activity.note("Signed in to Komga as %s; a new API key is saved" % res.user, ActivityLog.Tone.DONE,
				ActivityLog.NOTE_SECONDS, "komga:conn")
		else:
			Activity.note(str(res.error), ActivityLog.Tone.FAILED, ActivityLog.NOTE_FAIL_SECONDS, "komga:conn"))
	vbox.add_child(signin_btn)

	# The key row for a pasted key; username, password and Sign in otherwise. A
	# key made by signing in still works from the key row afterwards.
	var show_mode := func() -> void:
		var by_password := cfg.auth_mode == KomgaConfig.AUTH_PASSWORD
		(ui.key as LineEdit).get_parent().visible = not by_password
		(ui.user as LineEdit).get_parent().visible = by_password
		(ui.password as LineEdit).get_parent().visible = by_password
		signin_btn.visible = by_password
	mode_drop.item_selected.connect(func(id: Variant) -> void:
		cfg.auth_mode = str(id)
		cfg.save_config()
		print("[Komga] sign in with -> %s" % cfg.auth_mode)
		show_mode.call())
	show_mode.call()

	vbox.add_child(MenuStyle.hint("In Komga: your account page > API Keys. Copy a key, or sign in once "
		+ "with your username and password: only a new API key named RetroXR is kept, and you can "
		+ "revoke it in Komga. The account needs the file download and page streaming roles."))

	# Downloaded books past this go, least recently used first (KavitaCache).
	var usage := MenuStyle.label("", 15, MenuStyle.COLOR_DESC)
	var show_usage := func() -> void:
		usage.text = "Downloaded books and covers use %s of %s" % [
			ByteSize.human(KavitaCache.usage_bytes(true, KomgaConfig.CACHE_ROOT)),
			ByteSize.human(cfg.cache_budget_bytes())]
	_add_options_text_field(vbox, "Download budget (GB)", str(cfg.cache_budget_gb),
		func(text: String) -> void:
			var v := text.strip_edges().to_float()
			if v > 0.0:
				cfg.cache_budget_gb = v
				cfg.save_config()
				KavitaCache.evict(cfg.cache_dir(), cfg.cache_budget_bytes(), KavitaCache.open_book_paths(self))
				show_usage.call())
	vbox.add_child(usage)
	show_usage.call()

	var test_btn := Button.new()
	test_btn.text = "  Test connection  "
	test_btn.custom_minimum_size = Vector2(0, 56)
	test_btn.add_theme_font_size_override("font_size", 18)
	test_btn.pressed.connect(func() -> void:
		Activity.note("Contacting Komga…", ActivityLog.Tone.BUSY, 0.0, "komga:conn")
		var res: Dictionary = await KomgaClient.test_connection(self, cfg)
		print("[Komga] test connection: %s" % res.summary)
		Activity.note(str(res.summary), ActivityLog.Tone.DONE if res.ok else ActivityLog.Tone.FAILED,
			MenuToasts.DWELL_OK if res.ok else MenuToasts.DWELL_FAIL, "komga:conn"))
	vbox.add_child(test_btn)


## Jellyfin: films, series and music spawned as VHS tapes, DVDs, cassettes and CDs.
## A username and password make an access token once and only the token is kept
## (JellyfinClient.sign_in); a key made in Jellyfin's dashboard may be pasted instead.
func _build_jellyfin_options(vbox: VBoxContainer) -> void:
	vbox.add_child(MenuStyle.spacer(10))
	var cfg := JellyfinConfig.new()
	cfg.load_config()
	# Every change is saved at once and the decks that play from the server read it again.
	var save := func() -> void:
		cfg.save_config()
		RemoteMedia.forget_configs()

	MenuStyle.menu_switch_row(vbox, "Enable Jellyfin", cfg.enabled,
			"Spawn films, series and music from Jellyfin as VHS tapes, DVDs, cassettes and CDs") \
		.toggled.connect(func(on: bool) -> void:
			cfg.enabled = on
			save.call()
			print("[Jellyfin] enabled -> %s" % on))

	MenuStyle.menu_switch_row(vbox, "Send progress to the server", cfg.send_progress,
			"Tell Jellyfin what you watch and where you stopped, so Continue Watching and Played follow") \
		.toggled.connect(func(on: bool) -> void:
			cfg.send_progress = on
			save.call()
			print("[Jellyfin] send progress -> %s" % on))

	MenuStyle.menu_switch_row(vbox, "Show on the Posters tab", cfg.posters_enabled,
			"Hang posters and backdrops from Jellyfin on the Posters tab") \
		.toggled.connect(func(on: bool) -> void:
			cfg.posters_enabled = on
			cfg.save_config()
			print("[Jellyfin] posters tab -> %s" % on))

	MenuStyle.menu_switch_row(vbox, "Resume from the server", cfg.resume_from_server,
			"A film or episode left part-way starts from where you stopped") \
		.toggled.connect(func(on: bool) -> void:
			cfg.resume_from_server = on
			save.call()
			print("[Jellyfin] resume from server -> %s" % on))

	var ui := {}
	var note := MenuStyle.label("", 15, MenuStyle.COLOR_BTN_UPD)
	var refresh_note := func() -> void:
		note.visible = not cfg.is_encrypted()
		note.text = "! Unencrypted (http). Your token, and a password you sign in with, are sent in the clear."
	ui.url = _add_options_text_field(vbox, "Server URL", cfg.base_url,
		func(text: String) -> void:
			cfg.base_url = JellyfinConfig.normalize_url(text)
			(ui.url as LineEdit).text = cfg.base_url
			save.call()
			refresh_note.call())
	vbox.add_child(note)
	refresh_note.call()

	var mode_drop := VRDropdown.create("Sign in with",
		[["Username + password", JellyfinConfig.AUTH_PASSWORD], ["Quick Connect", JellyfinConfig.AUTH_QUICK],
			["API Key", JellyfinConfig.AUTH_KEY]],
		cfg.auth_mode, 1, Vector2(300, 56), MenuStyle.MENU_NAME_SIZE)
	vbox.add_child(mode_drop)

	ui.key = _add_options_text_field(vbox, "API Key", cfg.access_token,
		func(text: String) -> void:
			cfg.access_token = text.strip_edges()
			# The account is looked up again for a different key.
			cfg.user_id = ""
			save.call()
	, true)
	ui.user = _add_options_text_field(vbox, "Username", cfg.username,
		func(text: String) -> void:
			cfg.username = text.strip_edges()
			save.call())
	# Never written anywhere: handed to JellyfinClient.sign_in once and cleared.
	ui.password = _add_options_text_field(vbox, "Password", "", func(_text: String) -> void: pass, true)

	var signin_btn := Button.new()
	signin_btn.text = "  Sign in  "
	signin_btn.custom_minimum_size = Vector2(0, 56)
	signin_btn.add_theme_font_size_override("font_size", 18)
	var last_press := {"frame": -1}
	signin_btn.pressed.connect(func() -> void:
		# A Viewport2Din3D click arrives twice, and each sign-in is a session on the server.
		if last_press.frame == Engine.get_process_frames():
			return
		last_press.frame = Engine.get_process_frames()
		var user := (ui.user as LineEdit).text.strip_edges()
		var password := (ui.password as LineEdit).text
		(ui.password as LineEdit).text = ""
		Activity.note("Signing in to Jellyfin…", ActivityLog.Tone.BUSY, 0.0, "jellyfin:conn")
		var res: Dictionary = await JellyfinClient.sign_in(self, cfg, user, password)
		if res.ok:
			save.call()
			(ui.key as LineEdit).text = cfg.access_token
			Activity.note("Signed in to Jellyfin as %s" % res.user, ActivityLog.Tone.DONE,
				ActivityLog.NOTE_SECONDS, "jellyfin:conn")
		else:
			Activity.note(str(res.error), ActivityLog.Tone.FAILED, ActivityLog.NOTE_FAIL_SECONDS, "jellyfin:conn"))
	vbox.add_child(signin_btn)

	# Quick Connect: no password. The server makes a code, shown here, which the player enters in
	# Jellyfin on a device already signed in (profile > Quick Connect); the token then comes back.
	var quick_code := MenuStyle.label("", 30, MenuStyle.COLOR_BTN_UPD)
	quick_code.name = "QuickConnectCode"
	quick_code.visible = false
	var quick_btn := Button.new()
	quick_btn.name = "QuickConnect"
	quick_btn.text = "  Get a Quick Connect code  "
	quick_btn.custom_minimum_size = Vector2(0, 56)
	quick_btn.add_theme_font_size_override("font_size", 18)
	var quick := {"frame": -1, "running": false}
	quick_btn.pressed.connect(func() -> void:
		if quick.frame == Engine.get_process_frames():
			return
		quick.frame = Engine.get_process_frames()
		# A second press while waiting gives up on that code.
		if quick.running:
			quick.running = false
			return
		quick.running = true
		quick_btn.text = "  Cancel  "
		Activity.note("Asking Jellyfin for a Quick Connect code…", ActivityLog.Tone.BUSY, 0.0, "jellyfin:conn")
		var res: Dictionary = await JellyfinClient.quick_connect(self, cfg,
			func(code: String) -> void:
				quick_code.text = "Code  %s" % code
				quick_code.visible = true
				print("[Jellyfin] Quick Connect code shown on the page")
				Activity.note("Quick Connect code %s: enter it in Jellyfin (your profile > Quick Connect)" % code,
					ActivityLog.Tone.BUSY, 0.0, "jellyfin:conn"),
			3.0, 300.0, func() -> bool: return not quick.running)
		quick.running = false
		quick_code.visible = false
		quick_btn.text = "  Get a Quick Connect code  "
		if res.ok:
			save.call()
			(ui.key as LineEdit).text = cfg.access_token
			(ui.user as LineEdit).text = cfg.username
			Activity.note("Signed in to Jellyfin as %s" % res.user, ActivityLog.Tone.DONE,
				ActivityLog.NOTE_SECONDS, "jellyfin:conn")
		elif res.get("cancelled", false):
			Activity.note("Quick Connect cancelled", ActivityLog.Tone.DONE, ActivityLog.NOTE_SECONDS, "jellyfin:conn")
		else:
			Activity.note(str(res.error), ActivityLog.Tone.FAILED, ActivityLog.NOTE_FAIL_SECONDS, "jellyfin:conn"))
	vbox.add_child(quick_btn)
	vbox.add_child(quick_code)

	var show_mode := func() -> void:
		var by_password := cfg.auth_mode == JellyfinConfig.AUTH_PASSWORD
		var by_quick := cfg.auth_mode == JellyfinConfig.AUTH_QUICK
		(ui.key as LineEdit).get_parent().visible = cfg.auth_mode == JellyfinConfig.AUTH_KEY
		(ui.user as LineEdit).get_parent().visible = not by_quick
		(ui.password as LineEdit).get_parent().visible = by_password
		signin_btn.visible = by_password
		quick_btn.visible = by_quick
		if not by_quick:
			quick_code.visible = false
	mode_drop.item_selected.connect(func(id: Variant) -> void:
		cfg.auth_mode = str(id)
		save.call()
		print("[Jellyfin] sign in with -> %s" % cfg.auth_mode)
		show_mode.call())
	show_mode.call()

	var quality_drop := VRDropdown.create("Film quality",
		[["As stored", JellyfinConfig.QUALITY_DIRECT], ["1080p", JellyfinConfig.QUALITY_1080], ["720p", JellyfinConfig.QUALITY_720]],
		cfg.quality, 1, Vector2(300, 56), MenuStyle.MENU_NAME_SIZE)
	quality_drop.item_selected.connect(func(id: Variant) -> void:
		cfg.quality = str(id)
		save.call()
		print("[Jellyfin] film quality -> %s" % cfg.quality))
	vbox.add_child(quality_drop)

	vbox.add_child(MenuStyle.hint("Sign in once with your username and password: only an access token is kept "
		+ "(it shows in Jellyfin's Devices as RetroXR, where you can revoke it). With Quick Connect nothing is "
		+ "typed here: press the button, then enter the code it shows in Jellyfin on a device that is already "
		+ "signed in (your profile > Quick Connect); the server must have Quick Connect switched on. Or make an API key in Jellyfin's "
		+ "dashboard and paste it with your username. A film plays from the server as it is stored; choose "
		+ "1080p or 720p to have Jellyfin convert it for a slower link or a headset that cannot decode it."))

	var test_btn := Button.new()
	test_btn.text = "  Test connection  "
	test_btn.custom_minimum_size = Vector2(0, 56)
	test_btn.add_theme_font_size_override("font_size", 18)
	test_btn.pressed.connect(func() -> void:
		Activity.note("Contacting Jellyfin…", ActivityLog.Tone.BUSY, 0.0, "jellyfin:conn")
		var res: Dictionary = await JellyfinClient.test_connection(self, cfg)
		# A pasted key finds its account while testing.
		save.call()
		print("[Jellyfin] test connection: %s" % res.summary)
		Activity.note(str(res.summary), ActivityLog.Tone.DONE if res.ok else ActivityLog.Tone.FAILED,
			MenuToasts.DWELL_OK if res.ok else MenuToasts.DWELL_FAIL, "jellyfin:conn"))
	vbox.add_child(test_btn)


## Subsonic-API servers (Navidrome, Airsonic, gonic): songs, albums and playlists
## spawned as cassettes and CDs. The password makes a salt and a token once and only
## those are kept (SubsonicClient.sign_in).
func _build_subsonic_options(vbox: VBoxContainer) -> void:
	vbox.add_child(MenuStyle.spacer(10))
	var cfg := SubsonicConfig.new()
	cfg.load_config()
	var save := func() -> void:
		cfg.save_config()
		RemoteMedia.forget_configs()

	MenuStyle.menu_switch_row(vbox, "Enable Subsonic / Navidrome", cfg.enabled,
			"Spawn songs, albums and playlists from a Subsonic-API server as cassettes and CDs") \
		.toggled.connect(func(on: bool) -> void:
			cfg.enabled = on
			save.call()
			print("[Subsonic] enabled -> %s" % on))

	MenuStyle.menu_switch_row(vbox, "Send progress to the server", cfg.send_progress,
			"Tell the server which song is playing and scrobble the ones you played") \
		.toggled.connect(func(on: bool) -> void:
			cfg.send_progress = on
			save.call()
			print("[Subsonic] send progress -> %s" % on))

	MenuStyle.menu_switch_row(vbox, "Show on the Posters tab", cfg.posters_enabled,
			"Hang album covers from Subsonic / Navidrome on the Posters tab") \
		.toggled.connect(func(on: bool) -> void:
			cfg.posters_enabled = on
			cfg.save_config()
			print("[Subsonic] posters tab -> %s" % on))

	var ui := {}
	var note := MenuStyle.label("", 15, MenuStyle.COLOR_BTN_UPD)
	var refresh_note := func() -> void:
		note.visible = not cfg.is_encrypted()
		note.text = "! Unencrypted (http). Songs are asked for with your sign-in token in the address, in the clear."
	ui.url = _add_options_text_field(vbox, "Server URL", cfg.base_url,
		func(text: String) -> void:
			cfg.base_url = SubsonicConfig.normalize_url(text)
			(ui.url as LineEdit).text = cfg.base_url
			save.call()
			refresh_note.call())
	vbox.add_child(note)
	refresh_note.call()

	ui.user = _add_options_text_field(vbox, "Username", cfg.username,
		func(text: String) -> void:
			cfg.username = text.strip_edges()
			save.call())
	# Never written anywhere: handed to SubsonicClient.sign_in once and cleared.
	ui.password = _add_options_text_field(vbox, "Password", "", func(_text: String) -> void: pass, true)
	var signed_in := MenuStyle.label("", 15, MenuStyle.COLOR_DESC)
	var show_state := func() -> void:
		signed_in.text = ("Signed in as %s" % cfg.username) if not cfg.token.is_empty() else "Not signed in"
	var signin_btn := Button.new()
	signin_btn.text = "  Sign in  "
	signin_btn.custom_minimum_size = Vector2(0, 56)
	signin_btn.add_theme_font_size_override("font_size", 18)
	var last_press := {"frame": -1}
	signin_btn.pressed.connect(func() -> void:
		if last_press.frame == Engine.get_process_frames():
			return
		last_press.frame = Engine.get_process_frames()
		var user := (ui.user as LineEdit).text.strip_edges()
		var password := (ui.password as LineEdit).text
		(ui.password as LineEdit).text = ""
		Activity.note("Signing in to Subsonic…", ActivityLog.Tone.BUSY, 0.0, "subsonic:conn")
		var res: Dictionary = await SubsonicClient.sign_in(self, cfg, user, password)
		if res.ok:
			save.call()
			show_state.call()
			Activity.note("Signed in to the server as %s" % res.user, ActivityLog.Tone.DONE,
				ActivityLog.NOTE_SECONDS, "subsonic:conn")
		else:
			Activity.note(str(res.error), ActivityLog.Tone.FAILED, ActivityLog.NOTE_FAIL_SECONDS, "subsonic:conn"))
	vbox.add_child(signin_btn)
	vbox.add_child(signed_in)
	show_state.call()

	var rate_drop := VRDropdown.create("Stream quality",
		[["As stored", "0"], ["320 kbit/s", "320"], ["192 kbit/s", "192"], ["128 kbit/s", "128"]],
		str(cfg.max_bitrate), 1, Vector2(300, 56), MenuStyle.MENU_NAME_SIZE)
	rate_drop.item_selected.connect(func(id: Variant) -> void:
		cfg.max_bitrate = int(str(id))
		save.call()
		print("[Subsonic] stream bitrate cap -> %d" % cfg.max_bitrate))
	vbox.add_child(rate_drop)

	vbox.add_child(MenuStyle.hint("Sign in once with your username and password: a salt and a token are kept "
		+ "(the way the Subsonic API signs a request), never the password. Navidrome, Airsonic and gonic work. "
		+ "A song plays from the server as it is stored; choose a bitrate to have the server convert it."))

	var test_btn := Button.new()
	test_btn.text = "  Test connection  "
	test_btn.custom_minimum_size = Vector2(0, 56)
	test_btn.add_theme_font_size_override("font_size", 18)
	test_btn.pressed.connect(func() -> void:
		Activity.note("Contacting the server…", ActivityLog.Tone.BUSY, 0.0, "subsonic:conn")
		var res: Dictionary = await SubsonicClient.test_connection(self, cfg)
		print("[Subsonic] test connection: %s" % res.summary)
		Activity.note(str(res.summary), ActivityLog.Tone.DONE if res.ok else ActivityLog.Tone.FAILED,
			MenuToasts.DWELL_OK if res.ok else MenuToasts.DWELL_FAIL, "subsonic:conn"))
	vbox.add_child(test_btn)


## RomM server connection and sync settings. The sub-tab carries the name and
## the logo, so there is no in-body header here.
func _build_romm_options(vbox: VBoxContainer) -> void:
	vbox.add_child(MenuStyle.spacer(10))

	MenuStyle.menu_switch_row(vbox, "Enable RomM library", romm_config.enabled) \
		.toggled.connect(func(on: bool) -> void:
			romm_config.enabled = on
			_save_romm_config()
			romm_enabled_changed.emit())

	MenuStyle.menu_switch_row(vbox, "Back up saves and states", romm_config.backup_enabled,
			"Upload battery saves and save states to RomM as they are written") \
		.toggled.connect(func(on: bool) -> void:
			romm_config.backup_enabled = on
			_save_romm_config())

	MenuStyle.menu_switch_row(vbox, "Show on the Posters tab", romm_config.posters_enabled,
			"Hang a game's cover from RomM on the Posters tab") \
		.toggled.connect(func(on: bool) -> void:
			romm_config.posters_enabled = on
			_save_romm_config()
			print("[RomM] posters tab -> %s" % on))

	_romm_url_edit = _add_options_text_field(vbox, "Server URL", romm_config.base_url,
		func(text: String) -> void:
			romm_config.base_url = RommConfig.normalize_url(text)
			_save_romm_config()
			_refresh_romm_scheme_note()
			if romm_art != null:
				romm_art.setup(romm_config.base_url)
	)

	# A plain-http server is a legitimate choice on a home LAN, so this says what
	# is happening rather than refusing it — but it must SAY it, because basic
	# sign-in puts the account password in every request header.
	_romm_scheme_note = MenuStyle.label("", 15, MenuStyle.COLOR_BTN_UPD)
	vbox.add_child(_romm_scheme_note)
	_refresh_romm_scheme_note()

	# On this row rather than the API token: the QR carries the server address
	# too, and this row stays visible in both sign-in modes. Quest 3/3S only —
	# everywhere else the row looks exactly as it always has.
	if QrScanner.is_available():
		var scan_btn := Button.new()
		scan_btn.text = String.chr(MenuIcons.SCAN_QR)
		scan_btn.add_theme_font_override("font", MenuIcons.symbols())
		scan_btn.add_theme_font_size_override("font_size", 26)
		scan_btn.add_theme_color_override("font_color", MenuIcons.TINT_DOWNLOAD)
		scan_btn.custom_minimum_size = Vector2(SCAN_BTN_WIDTH, 48)
		scan_btn.focus_mode = Control.FOCUS_NONE
		scan_btn.tooltip_text = "Scan RomM pairing QR"
		scan_btn.pressed.connect(_on_scan_qr_pressed)

		var url_row := _romm_url_edit.get_parent()
		url_row.add_child(scan_btn)
		# Index 1: after the label, before the field. The label absorbs the
		# slack, so the field keeps its width and its right edge still lines up
		# with every other row.
		url_row.move_child(scan_btn, 1)

	# VRDropdown, never OptionButton — every Viewport2Din3D click fires twice.
	_romm_mode_drop = VRDropdown.create("Sign in with",
		[["API token", RommConfig.AUTH_TOKEN],
		 ["Username + password", RommConfig.AUTH_BASIC]],
		romm_config.auth_mode, 1, Vector2(300, 56), MenuStyle.MENU_NAME_SIZE)
	_romm_mode_drop.item_selected.connect(func(id: Variant) -> void:
		romm_config.auth_mode = str(id)
		_save_romm_config()
		_apply_romm_auth_rows()
	)
	vbox.add_child(_romm_mode_drop)

	_romm_token_edit = _add_options_text_field(vbox, "API token", romm_config.token,
		func(text: String) -> void:
			romm_config.token = text.strip_edges()
			# A different credential carries a different grant, so what the server
			# said about the old one is now worth nothing.
			romm_config.set_scopes(PackedStringArray())
			_save_romm_config()
	, true)

	var user_edit := _add_options_text_field(vbox, "Username", romm_config.username,
		func(text: String) -> void:
			romm_config.username = text.strip_edges()
			romm_config.set_scopes(PackedStringArray())
			_save_romm_config()
	)

	var pass_edit := _add_options_text_field(vbox, "Password", romm_config.password,
		func(text: String) -> void:
			romm_config.password = text
			romm_config.set_scopes(PackedStringArray())
			_save_romm_config()
	, true)
	_romm_pass_edit = pass_edit

	# The way off the password, without anyone reading a 68-character token off
	# one screen and typing it into another. RomM mints it, this stores it, and
	# the password is dropped on the way past -- see _on_romm_convert_pressed.
	var convert_row := HBoxContainer.new()
	convert_row.custom_minimum_size = Vector2(0, 56)
	vbox.add_child(convert_row)
	var convert_btn := Button.new()
	convert_btn.text = "  Convert to a token  "
	convert_btn.custom_minimum_size = Vector2(0, 56)
	convert_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	convert_btn.add_theme_font_size_override("font_size", 18)
	convert_btn.tooltip_text = ("Swap this password for a scoped token RomM can "
		+ "revoke. The password is not kept on this device once it works.")
	convert_btn.pressed.connect(_on_romm_convert_pressed)
	convert_row.add_child(convert_btn)

	# Device pairing: type a short code instead of a 68-character token in VR.
	# The code is alphanumeric and dashed (RomM issues e.g. MXWT-SDZE), so it is
	# not length- or digit-checked here — the server is the authority on format.
	var pair_edit := _add_options_text_field(vbox, "Pair code", "", func(text: String) -> void:
		var code := text.strip_edges()
		if code.is_empty():
			return
		if code.length() > RommPairUrl.MAX_CODE_LEN:
			Activity.note("That doesn't look like a pair code", ActivityLog.Tone.FAILED, ActivityLog.NOTE_FAIL_SECONDS, "romm:conn")
			return
		_apply_pair_code(code)
	)

	# Pairing yields a token, so it belongs with the token method.
	_romm_token_rows = [_romm_token_edit.get_parent(), pair_edit.get_parent()]
	_romm_basic_rows = [user_edit.get_parent(), pass_edit.get_parent(), convert_row]
	_apply_romm_auth_rows()

	_add_options_text_field(vbox, "Cache budget (GB)", str(romm_config.cache_budget_gb),
		func(text: String) -> void:
			var v := text.strip_edges().to_float()
			if v > 0.0:
				romm_config.cache_budget_gb = v
				_save_romm_config()
				update_romm_status_label()
	)

	# Actions
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	vbox.add_child(actions)

	var test_btn := Button.new()
	test_btn.text = "  Test connection  "
	test_btn.custom_minimum_size = Vector2(0, 56)
	test_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	test_btn.add_theme_font_size_override("font_size", 18)
	test_btn.pressed.connect(func() -> void:
		Activity.note("Contacting RomM…", ActivityLog.Tone.BUSY, 0.0, "romm:conn")
		romm_client.test_connection(func(ok: bool, summary: String) -> void:
			Activity.note(summary, ActivityLog.Tone.DONE if ok else ActivityLog.Tone.FAILED, MenuToasts.DWELL_OK if ok else MenuToasts.DWELL_FAIL, "romm:conn")
			if ok:
				romm_platforms_requested.emit()
		)
	)
	actions.add_child(test_btn)

	var sync_btn := Button.new()
	sync_btn.custom_minimum_size = Vector2(0, 56)
	sync_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sync_btn.add_theme_font_size_override("font_size", 18)
	sync_btn.pressed.connect(func() -> void:
		# Scopes are editable on the server with nothing to tell this device, so
		# both deliberate "talk to RomM" buttons re-read them. Fire and forget:
		# the sync must not wait on it, and the status label repaints when the
		# answer lands.
		if romm_client != null:
			romm_client.fetch_scopes()
		_on_romm_sync_all_pressed()
	)
	actions.add_child(sync_btn)
	_romm_sync_btn = sync_btn
	_update_romm_sync_btn()

	if not romm_client.scopes_refreshed.is_connected(_on_romm_scopes_refreshed):
		romm_client.scopes_refreshed.connect(_on_romm_scopes_refreshed)

	_romm_status_label = Label.new()
	_romm_status_label.add_theme_font_size_override("font_size", 16)
	_romm_status_label.add_theme_color_override("font_color", MenuStyle.COLOR_DESC)
	_romm_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_romm_status_label)
	update_romm_status_label()

	vbox.add_child(HSeparator.new())


func _on_romm_scopes_refreshed(_scopes: PackedStringArray) -> void:
	update_romm_status_label()


## Show only the rows the selected sign-in method uses.
func _apply_romm_auth_rows() -> void:
	var token_mode := romm_config.auth_mode == RommConfig.AUTH_TOKEN
	for row in _romm_token_rows:
		if is_instance_valid(row):
			row.visible = token_mode
	for row in _romm_basic_rows:
		if is_instance_valid(row):
			row.visible = not token_mode


## Exchange a pairing code for a scoped token. Shared by the typed field and the
## QR scanner, so both report the same way and both refresh the token field.
func _apply_pair_code(code: String) -> void:
	Activity.note("Pairing with RomM…", ActivityLog.Tone.BUSY, 0.0, "romm:conn")
	romm_client.pair_with_code(code, func(ok: bool, token: String, err: String) -> void:
		if not ok:
			Activity.note(err, ActivityLog.Tone.FAILED, ActivityLog.NOTE_FAIL_SECONDS, "romm:conn")
			return
		var where := romm_config.base_url.trim_prefix("http://").trim_prefix("https://")
		_adopt_romm_token(token,
			"Paired with RomM" if where.is_empty() else "Paired with RomM at %s" % where)
	)


## Swap the configured username and password for a scoped token RomM can revoke,
## and stop keeping the password on the device.
##
## The button exists because the alternative is reading a 68-character token off
## a browser and typing it into a headset. Nobody does that twice. Here the
## token is never shown to be copied: the server mints it and it goes straight
## into the config.
func _on_romm_convert_pressed() -> void:
	if romm_config.username.is_empty() or romm_config.password.is_empty():
		Activity.note("Fill in the username and password first", ActivityLog.Tone.FAILED, ActivityLog.NOTE_FAIL_SECONDS, "romm:conn")
		return
	Activity.note("Asking RomM for a token…", ActivityLog.Tone.BUSY, 0.0, "romm:conn")
	romm_client.mint_token_from_basic(func(ok: bool, token: String, err: String) -> void:
		if not ok:
			Activity.note(err, ActivityLog.Tone.FAILED, ActivityLog.NOTE_FAIL_SECONDS, "romm:conn")
			return
		if token.is_empty():
			Activity.note("RomM returned no token", ActivityLog.Tone.FAILED, ActivityLog.NOTE_FAIL_SECONDS, "romm:conn")
			return
		# Only now, and only on success: a cleared password with no working token
		# would lock the player out of their own server with nothing to retry
		# from. The field is blanked too, or the next focus_exited writes it back.
		romm_config.password = ""
		if is_instance_valid(_romm_pass_edit):
			_romm_pass_edit.text = ""
		_adopt_romm_token(token, "Using a token now — password not kept on this device")
	)


## Adopt a freshly issued token as the credential: store it, switch the sign-in
## method to match, and tell the rest of the app.
##
## Shared by pairing and by the convert button so they cannot drift, and it must
## go through _save_romm_config rather than config.save_config. SaveSync and
## StateSync each hold their OWN RommConfig, read at boot — writing the file
## alone leaves both consulting a config with no token in it, so the save-backup
## buttons stay hidden until the app is restarted. That was live on the pairing
## path before this was factored out.
func _adopt_romm_token(token: String, ok_message: String) -> void:
	romm_config.auth_mode = RommConfig.AUTH_TOKEN
	romm_config.token = token
	romm_config.enabled = true
	# A different credential carries a different grant, so the old answer is void.
	romm_config.set_scopes(PackedStringArray())
	_save_romm_config()
	romm_client.fetch_scopes()
	if _romm_token_edit != null:
		_romm_token_edit.text = token
	# Adopting a token switches the method, so the dropdown and rows follow it.
	if is_instance_valid(_romm_mode_drop):
		_romm_mode_drop.select_id(RommConfig.AUTH_TOKEN)
	_apply_romm_auth_rows()
	Activity.note(ok_message, ActivityLog.Tone.DONE, ActivityLog.NOTE_SECONDS, "romm:conn")
	romm_platforms_requested.emit()


var _pc_images_dialog: PcDiskImagesDialog = null
var _last_pc_images_frame := -1


## The PC disk images page, over this page (the menu lives in a viewport: no native dialog). Every Viewport2Din3D click arrives twice.
func _open_pc_disk_images() -> void:
	var frame := Engine.get_process_frames()
	if frame == _last_pc_images_frame or is_instance_valid(_pc_images_dialog):
		return
	_last_pc_images_frame = frame
	var host: Control = get_parent()
	if host == null:
		return
	_pc_images_dialog = PcDiskImagesDialog.create(self)
	host.add_child(_pc_images_dialog)
	print("[Storage] PC disk images page opened")


func _on_scan_qr_pressed() -> void:
	# Opening the overlay is not idempotent and every Viewport2Din3D click
	# arrives twice.
	var frame := Engine.get_process_frames()
	if frame == _last_scan_frame:
		return
	_last_scan_frame = frame

	if is_instance_valid(_qr_overlay):
		return

	if not QrScanner.has_permission():
		QrScanner.request_permission()
		Activity.note("Allow camera access, then tap scan again", ActivityLog.Tone.BUSY, ActivityLog.NOTE_INFO_SECONDS, "romm:qr")
		return

	var host: Control = get_parent()
	if host == null:
		return

	_qr_overlay = QrScanOverlay.create(self)
	_qr_overlay.scanned.connect(_on_qr_scanned)
	host.add_child(_qr_overlay)


func _on_qr_scanned(payload: String) -> void:
	var parsed := RommPairUrl.parse(payload)
	var url := str(parsed.get("url", ""))
	var code := str(parsed.get("code", ""))

	if code.is_empty():
		Activity.note("That QR isn't a RomM pairing code", ActivityLog.Tone.FAILED, ActivityLog.NOTE_FAIL_SECONDS, "romm:qr")
		if is_instance_valid(_qr_overlay):
			_qr_overlay.set_status("Not a RomM pairing code — still looking…")
			_qr_overlay.resume()
		return

	var current := romm_config.base_url
	if not url.is_empty() and not current.is_empty() and url != current:
		if is_instance_valid(_qr_overlay):
			_qr_overlay.ask("Switch to %s?" % url,
				func() -> void: _commit_scan(url, code))
			return

	_commit_scan(url, code)


## The URL must be committed before the exchange — RommClient builds the request
## against the configured host. A failed exchange leaves the new URL in place so
## it stays visible and editable; silently restoring a stale address would be
## harder to recover from than a wrong one you can see.
##
## In memory only. A QR carries whatever address the browser that drew it was
## open at, which is regularly one the headset cannot reach (localhost, a proxy
## hostname), so a scan is a likely way to LOSE a working server. Persisting is
## left to _apply_pair_code, which saves once the exchange succeeds — the URL
## stays on screen and editable either way, and a restart recovers the address
## that was actually working.
func _commit_scan(url: String, code: String) -> void:
	if not url.is_empty():
		romm_config.base_url = url
		if _romm_url_edit != null:
			_romm_url_edit.text = url
		if romm_art != null:
			romm_art.setup(url)

	if is_instance_valid(_qr_overlay):
		_qr_overlay.close()
		_qr_overlay = null

	_apply_pair_code(code)


## Sync every mapped platform, one after another — for deliberate offline
## browsing. Normal use never needs this; platforms sync when you open them.
## The button reads "Sync all now" or "Stop syncing" depending on what is
## happening, so this is both. Called from update_romm_status_label, which the
## menu already runs on every sync transition.
func _update_romm_sync_btn() -> void:
	if not is_instance_valid(_romm_sync_btn):
		return
	var busy := romm_catalog != null and romm_catalog.is_syncing()
	if busy:
		var queued := _romm_sync_queue.size()
		_romm_sync_btn.text = "  Stop syncing  " if queued == 0 \
			else "  Stop syncing (%d queued)  " % queued
	else:
		_romm_sync_btn.text = "  Sync all now  "


func _on_romm_sync_all_pressed() -> void:
	# Stop, when there is something to stop. Everything queued goes too: this is
	# the control that queued them, and cancelling one platform only to watch the
	# next start immediately does not read as a cancel.
	if romm_catalog != null and romm_catalog.is_syncing():
		var dropped := _romm_sync_queue.size()
		# Cleared BEFORE the abort: aborting announces itself, and the SPAWN tab
		# answers that by advancing the queue. Stopping one platform only to
		# watch the next start does not read as a cancel.
		_clear_sync_queue()
		romm_catalog.abort_sync()
		if dropped > 0:
			Activity.note("%d queued platform%s dropped"
				% [dropped, "" if dropped == 1 else "s"], ActivityLog.Tone.INFO, ActivityLog.NOTE_SECONDS, "romm:sync:queue")
		update_romm_status_label()
		return

	if not romm_config.is_configured():
		Activity.note("Set a server URL and sign-in first", ActivityLog.Tone.FAILED, ActivityLog.NOTE_FAIL_SECONDS, "romm:conn")
		return
	if _platforms().is_empty():
		romm_platforms_requested.emit()
		return
	_clear_sync_queue()
	for systemid: String in _platforms():
		_romm_sync_queue.append({"sid": systemid, "full": true})
	pump_romm_sync_queue()
	_update_romm_sync_btn()


## Add platforms to the queue without disturbing what is already in it. `full`
## re-fetches every page; otherwise only the rows changed since that platform's
## recorded watermark.
##
## Public: the SPAWN tab queues deltas when the server's stats fingerprint moves,
## and the per-platform re-sync button queues one.
func queue_romm_sync(systemids: Array, full: bool) -> void:
	for sid: String in systemids:
		if not _is_queued(sid) and sid != romm_catalog.syncing_systemid():
			_romm_sync_queue.append({"sid": sid, "full": full})
	pump_romm_sync_queue()


func _is_queued(sid: String) -> bool:
	for e: Dictionary in _romm_sync_queue:
		if str(e.get("sid", "")) == sid:
			return true
	return false


## Public for the same reason: the queue advances when a sync finishes, which
## the menu hears, not this view.
##
## Loops rather than returning on a dud entry. A platform with no server id
## starts no sync, and nothing pumps the queue again except a sync FINISHING —
## so one unmapped platform used to strand every entry behind it.
func pump_romm_sync_queue() -> void:
	if not romm_catalog.is_syncing():
		while not _romm_sync_queue.is_empty():
			var entry: Dictionary = _romm_sync_queue.pop_front()
			var systemid := str(entry.get("sid", ""))
			var pid := int((_platforms().get(systemid, {}) as Dictionary).get("id", 0))
			if pid <= 0:
				print("[RommSync] %s skipped: no server platform id" % systemid)
				_forget_queued_job(systemid)
				continue
			if romm_catalog.sync_platform(systemid, pid, bool(entry.get("full", true))):
				break
	_say_queued()


## Every platform still waiting its turn is a QUEUED job on the Activity record, under the one
## that is syncing. Without it a platform asked for while another synced (Retry on a failed
## sync, the toolbar's resync, a stale platform found at menu open) went into this queue and
## nothing anywhere said so: Retry looked dead, its failed row unchanged, until the sync in
## front finished minutes later (2026-12-05). Its cancel takes it out of the queue; the sync
## starting begins the same job (RommSpawnSync), and that gives it its stop and its retry.
func _say_queued() -> void:
	if _romm_sync_queue.is_empty():
		return
	var ahead := romm_catalog.syncing_systemid() if romm_catalog != null else ""
	var wait := "Waiting for %s to finish" % _sync_label(ahead) if not ahead.is_empty() else "Waiting its turn"
	for entry: Dictionary in _romm_sync_queue:
		var systemid := str(entry.get("sid", ""))
		var key := "romm:sync:" + systemid
		var was: Dictionary = Activity.job(key)
		if int(was.get("state", -1)) == ActivityLog.State.QUEUED and str(was.get("detail", "")) == wait:
			continue
		print("[RommSync] %s queued behind %s (%d waiting)" % [systemid,
			ahead if not ahead.is_empty() else "nothing", _romm_sync_queue.size()])
		Activity.queue(key, "sync", "Syncing %s" % _sync_label(systemid), {
			"group": "romm:sync",
			"detail": wait,
			"cancel": _drop_queued_sync.bind(systemid),
		})


## A queued job's cancel: out of the queue before its turn comes.
func _drop_queued_sync(systemid: String) -> void:
	var before := _romm_sync_queue.size()
	var kept: Array[Dictionary] = []
	for entry: Dictionary in _romm_sync_queue:
		if str(entry.get("sid", "")) != systemid:
			kept.append(entry)
	_romm_sync_queue = kept
	print("[RommSync] %s taken out of the queue (%d -> %d waiting)" % [systemid, before, _romm_sync_queue.size()])
	_forget_queued_job(systemid)
	_update_romm_sync_btn()


## The queue emptied by its owner (Stop, or Sync All starting over): its waiting jobs go too.
func _clear_sync_queue() -> void:
	for entry: Dictionary in _romm_sync_queue:
		_forget_queued_job(str(entry.get("sid", "")))
	_romm_sync_queue.clear()


func _forget_queued_job(systemid: String) -> void:
	var key := "romm:sync:" + systemid
	if int(Activity.job(key).get("state", -1)) == ActivityLog.State.QUEUED:
		Activity.cancelled(key)


func _sync_label(systemid: String) -> String:
	var db: Variant = _menu.get("core_db") if _menu != null else null
	var named := str(db.call("get_systemname_for_id", systemid)) if db != null else ""
	return named if not named.is_empty() else systemid


## Public: the menu owns the RomM sync signals, and a finished sync must move
## this readout even when the OPTIONS tab is not the one on screen.
func update_romm_status_label() -> void:
	# The menu calls this on every sync transition, which is exactly when the
	# button has to flip between starting and stopping.
	_update_romm_sync_btn()
	if not is_instance_valid(_romm_status_label):
		return

	var parts: Array[String] = []
	if not romm_client.server_version.is_empty():
		parts.append("RomM %s" % romm_client.server_version)
	if not _platforms().is_empty():
		var total := 0
		for sid: String in _platforms():
			total += int((_platforms()[sid] as Dictionary).get("rom_count", 0))
		parts.append("%d games across %d platforms" % [total, _platforms().size()])
	if romm_cache != null:
		parts.append("%s cached / %.0f GB budget"
			% [ByteSize.human(romm_cache.total_bytes()), romm_config.cache_budget_gb])

	var text := " · ".join(PackedStringArray(parts)) if not parts.is_empty() \
		else "Not connected."

	if not _unmapped().is_empty():
		# Biggest first, and every one of them: "and 6 more" hid exactly the
		# platforms someone would need to name in a platform override.
		var sorted_un := _unmapped().duplicate()
		sorted_un.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return int(a.get("rom_count", 0)) > int(b.get("rom_count", 0))
		)
		var names: Array[String] = []
		for p: Dictionary in sorted_un:
			names.append("%s (%d)" % [RommPlatforms.display_name(p), int(p.get("rom_count", 0))])
		text += "\n%d unmapped: " % _unmapped().size() + ", ".join(PackedStringArray(names))

	# Only when the server actually answered. Saying nothing is right while the
	# scope set is unknown: an absent line reads as "fine", which matches the
	# permissive default in RommConfig.can_upload.
	if romm_config.knows_scopes() and not romm_config.can_upload():
		text += "\nSaves and states cannot be uploaded: this sign-in has no %s permission. Grant it on the server, then press Test connection." % RommClient.SCOPE_UPLOAD

	_romm_status_label.text = text


## Returns the LineEdit so a caller can hang a button off its row
## (edit.get_parent()) or write a value back into it.
##
## `digits` makes it a whole-number field: anything else is dropped as it is
## typed, and the headset's overlay keyboard opens on its number layout. Godot
## has no numeric LineEdit, and a SpinBox is unusable through a laser pointer at
## this size, so the restriction is the field's own.
func _add_options_text_field(parent: VBoxContainer, label_text: String,
							 initial_value: String, on_changed: Callable,
							 secret: bool = false, digits: bool = false) -> LineEdit:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.custom_minimum_size = Vector2(0, 56)
	parent.add_child(row)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.add_theme_font_size_override("font_size", MenuStyle.MENU_NAME_SIZE)
	lbl.add_theme_color_override("font_color", MenuStyle.COLOR_TITLE)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lbl)

	var edit := LineEdit.new()
	edit.text = initial_value
	edit.custom_minimum_size = Vector2(260, 48)
	edit.add_theme_font_size_override("font_size", MenuStyle.MENU_VALUE_SIZE)
	edit.secret = secret

	if digits:
		# Read by VRKeyboardFix when it raises the overlay keyboard.
		edit.set_meta("vr_kb_type", DisplayServer.KEYBOARD_TYPE_NUMBER)
		# Assigning .text does not re-emit text_changed, so this cannot recurse.
		edit.text_changed.connect(func(text: String) -> void:
			var kept := ""
			for c in text:
				if c >= "0" and c <= "9":
					kept += c
			if kept != text:
				var caret := edit.caret_column - (text.length() - kept.length())
				edit.text = kept
				edit.caret_column = maxi(0, caret)
		)

	# Keyboard dismissal is handled globally by the VRKeyboard autoload.
	edit.text_submitted.connect(func(text: String) -> void: on_changed.call(text))
	edit.focus_exited.connect(func() -> void: on_changed.call(edit.text))

	row.add_child(edit)
	return edit


func _build_retroachievements_options(vbox: VBoxContainer) -> void:
	vbox.add_child(MenuStyle.spacer(10))

	if not RA.is_available():
		vbox.add_child(MenuStyle.hint(
			"The libretro extension did not load, so achievements are unavailable."))
		return

	_toggle_row(vbox, "Enable RetroAchievements", RA.config.enabled, func(on: bool) -> void:
		RA.set_enabled(on)
		_update_ra_status()
	)

	# VRDropdown, never OptionButton — every Viewport2Din3D click fires twice.
	_ra_mode_drop = VRDropdown.create("Sign in with",
		[["Username + password", RaConfig.AUTH_PASSWORD],
		 ["Connect token", RaConfig.AUTH_TOKEN]],
		RA.config.auth_mode, 1, Vector2(300, 56), MenuStyle.MENU_NAME_SIZE)
	_ra_mode_drop.item_selected.connect(func(id: Variant) -> void:
		RA.config.auth_mode = str(id)
		RA.config.save_config()
		_apply_ra_auth_rows()
	)
	vbox.add_child(_ra_mode_drop)

	_ra_user_edit = _add_options_text_field(vbox, "Username", RA.config.username,
		func(text: String) -> void:
			RA.config.username = text.strip_edges()
			RA.config.save_config()
	)

	# Never written to disk — RaConfig has no password field. It is passed to
	# rcheevos once, exchanged for a connect token, and forgotten.
	_ra_password_edit = _add_options_text_field(vbox, "Password", "",
		func(_text: String) -> void: pass, true)

	_ra_token_edit = _add_options_text_field(vbox, "Connect token", RA.config.token,
		func(text: String) -> void:
			RA.config.token = text.strip_edges()
			RA.config.save_config()
	, true)

	_ra_password_rows = [_ra_user_edit.get_parent(), _ra_password_edit.get_parent()]
	_ra_token_rows = [_ra_token_edit.get_parent()]
	_apply_ra_auth_rows()

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	vbox.add_child(actions)

	_ra_signin_btn = Button.new()
	_ra_signin_btn.text = "  Sign in  "
	_ra_signin_btn.custom_minimum_size = Vector2(0, 56)
	_ra_signin_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ra_signin_btn.add_theme_font_size_override("font_size", 18)
	_ra_signin_btn.pressed.connect(_on_ra_signin_pressed)
	actions.add_child(_ra_signin_btn)

	var signout_btn := Button.new()
	signout_btn.text = "  Sign out  "
	signout_btn.custom_minimum_size = Vector2(0, 56)
	signout_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	signout_btn.add_theme_font_size_override("font_size", 18)
	signout_btn.pressed.connect(func() -> void:
		RA.sign_out()
		if _ra_token_edit != null:
			_ra_token_edit.text = ""
		Activity.note("Signed out of RetroAchievements", ActivityLog.Tone.DONE, ActivityLog.NOTE_SECONDS, "ra:auth")
	)
	actions.add_child(signout_btn)

	_ra_status_label = Label.new()
	_ra_status_label.add_theme_font_size_override("font_size", 16)
	_ra_status_label.add_theme_color_override("font_color", MenuStyle.COLOR_DESC)
	_ra_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_ra_status_label)

	vbox.add_child(HSeparator.new())

	_toggle_row(vbox, "Show unlock notifications", RA.config.show_notifications, func(on: bool) -> void:
		RA.config.show_notifications = on
		RA.config.save_config()
	)

	_toggle_row(vbox, "Rich presence", RA.config.rich_presence, func(on: bool) -> void:
		RA.config.rich_presence = on
		RA.config.save_config()
	)

	# No hardcore row. rc_client runs with hardcore off and there is nothing to
	# expose: RetroAchievements only grants hardcore credit to clients it has
	# approved, and until RetroXR is on that list the server records every unlock
	# as softcore whatever the client claims. The switch goes in when the approval
	# does, alongside the save-state and rollback gating the mode requires.

	# The per-game achievement list lives on the cartridge menu, not here — it is
	# a property of the game in your hand rather than of the app's settings.

	# Resolves the "Signing in…" toast. The login result is what the player is
	# waiting on, so it has to reuse the ra:auth key rather than only updating the
	# status label further down the page.
	RA.login_changed.connect(func(ok: bool, display_name: String, err: String) -> void:
		_update_ra_status()
		if ok:
			Activity.note("Signed in as %s" % display_name, ActivityLog.Tone.DONE, ActivityLog.NOTE_SECONDS, "ra:auth")
		elif not err.is_empty():
			Activity.note(err, ActivityLog.Tone.FAILED, ActivityLog.NOTE_FAIL_SECONDS, "ra:auth")
	)
	RA.game_loaded.connect(func(_ok: bool, _t: String, _n: int, _u: int, _e: String) -> void:
		_update_ra_status())
	RA.achievement_unlocked.connect(func(_id: int, _t: String, _d: String,
			_p: int, _b: Texture2D) -> void:
		_update_ra_status())

	_update_ra_status()


## Show only the rows the selected sign-in method uses.
func _apply_ra_auth_rows() -> void:
	var password_mode := RA.config.auth_mode == RaConfig.AUTH_PASSWORD
	# The username is needed by both methods, so it stays put; only the secret
	# field swaps.
	for row in _ra_password_rows:
		if is_instance_valid(row):
			row.visible = true
	if is_instance_valid(_ra_password_edit) and _ra_password_edit.get_parent() != null:
		_ra_password_edit.get_parent().visible = password_mode
	for row in _ra_token_rows:
		if is_instance_valid(row):
			row.visible = not password_mode


func _on_ra_signin_pressed() -> void:
	# Signing in is not idempotent and every Viewport2Din3D click arrives twice.
	var frame := Engine.get_process_frames()
	if frame == _ra_last_signin_frame:
		return
	_ra_last_signin_frame = frame

	var username := _ra_user_edit.text.strip_edges() if is_instance_valid(_ra_user_edit) else ""
	if username.is_empty():
		Activity.note("Enter your RetroAchievements username", ActivityLog.Tone.FAILED, ActivityLog.NOTE_FAIL_SECONDS, "ra:auth")
		return

	Activity.note("Signing in to RetroAchievements…", ActivityLog.Tone.BUSY, 0.0, "ra:auth")

	if RA.config.auth_mode == RaConfig.AUTH_TOKEN:
		var token := _ra_token_edit.text.strip_edges() if is_instance_valid(_ra_token_edit) else ""
		if token.is_empty():
			Activity.note("Enter your connect token", ActivityLog.Tone.FAILED, ActivityLog.NOTE_FAIL_SECONDS, "ra:auth")
			return
		RA.sign_in_with_token(username, token)
		return

	var password := _ra_password_edit.text if is_instance_valid(_ra_password_edit) else ""
	if password.is_empty():
		Activity.note("Enter your password", ActivityLog.Tone.FAILED, ActivityLog.NOTE_FAIL_SECONDS, "ra:auth")
		return
	RA.sign_in_with_password(username, password)
	# Cleared as soon as it is handed over; it is never stored and there is no
	# reason for it to sit in a field afterwards.
	_ra_password_edit.text = ""


func _update_ra_status() -> void:
	if not is_instance_valid(_ra_status_label):
		return

	if not RA.config.enabled:
		_ra_status_label.text = "RetroAchievements is off."
		return

	if not RA.is_logged_in():
		_ra_status_label.text = "Not signed in."
		return

	var user := RA.user_info()
	var line := "Signed in as %s — %d points (softcore)" % [
		str(user.get("display_name", RA.config.username)),
		int(user.get("score_softcore", 0)),
	]

	var game := RA.game_info()
	if not game.is_empty() and int(game.get("num_achievements", 0)) > 0:
		line += "\n%s — %d of %d unlocked" % [
			str(game.get("title", "")),
			int(game.get("num_unlocked", 0)),
			int(game.get("num_achievements", 0)),
		]
	# Refresh the token field: a password sign-in has just produced one, and this
	# is the value the player would need to sign in on another device.
	if is_instance_valid(_ra_token_edit) and _ra_token_edit.text != RA.config.token:
		_ra_token_edit.text = RA.config.token

	_ra_status_label.text = line


## Grays out the modes that need controller art once the runtime has served none,
## and shows the mode actually drawn.
func _sync_display_drop(drop: VRDropdown) -> void:
	if not is_instance_valid(drop):
		return
	var missing := ControllerArt.availability() == ControllerArt.Availability.MISSING
	drop.set_disabled_ids([AppPrefs.XRDisplayMode.CONTROLLERS, AppPrefs.XRDisplayMode.BOTH]
		if missing else [])
	drop.select_id(ControllerArt.display_mode())
