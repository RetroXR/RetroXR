## SpawnMenu2D — 2D Control rendered inside a SubViewport on the VR spawn panel.
## Builds its own UI programmatically so no extra tscn layout work is needed.
## Emits spawn_requested(type) when a spawn button is pressed,
## and close_requested when the ✕ button is pressed.
class_name SpawnMenu2D
extends Control

## Scale factor applied to the entire UI.  Increase this when viewport_size
## is higher than the logical design resolution so content stays the same
## apparent physical size in VR.  Default 2.0 matches viewport_size 2200×1800
## against the 1100×900 design resolution.
@export var ui_scale: float = 2.0

signal close_requested
## Emitted when the user changes a default core in the Manager tab.
signal default_core_changed(systemid: String, core_name: String)
## Emitted when the user clicks a ROM in the Cartridges tab.
signal spawn_cartridge_requested(rom_path: String, game_label: String, systemid: String,
		options: Dictionary)

## Emitted when the user clicks a room card that maps directly to a scene (e.g. passthrough).
signal scene_change_requested(scene_id: String)
## Every slot signal names its ROOM as well as its slot: each room keeps its own
## set, and the grid on screen is not always the room the player is standing in.
## Emitted when the user clicks Load on a state card.
signal scene_slot_load_requested(slot_id: String, room_id: String)
## Emitted when the user clicks Save on a state card (overwrite).
signal scene_slot_save_requested(slot_id: String, room_id: String)
## Emitted when the user clicks Delete on a state card.
signal scene_slot_delete_requested(slot_id: String, room_id: String)
## Emitted when the user clicks "Save New".
signal scene_slot_create_requested(room_id: String)
## Emitted when the user confirms a rename via the inline LineEdit.
signal scene_slot_rename_requested(slot_id: String, new_name: String, room_id: String)
## The SCENE tab's cards are up (SpawnMenuSceneView.pictures_shown).
signal scene_pictures_shown

## Emitted when the user saves controller bindings (global or per-system).
signal controller_bindings_changed
## Emitted when the user clicks a desktop rebind button. spawn_menu_controller
## captures the next key/mouse press and calls back on_rebind_complete().
signal rebind_started(action_name: String)
## Emitted when the user clicks a GAME CONTROLLER rebind button.
## spawn_menu_controller captures the next joypad press and calls back
## on_pad_rebind_complete().
signal pad_rebind_started(target: String)
## The MODS tab's Apply button: restart the app (`restart`), or load the new mods
## into the room being stood in. The controller does it, as it does a room change,
## so it can close the menu first.
signal mods_apply_requested(restart: bool)
## ABOUT's "Show the welcome page again". The controller puts the menu away and
## stands the page (WelcomePanel) where it was.
signal welcome_requested
## Apply was pressed on another menu theme: the menu is built from its theme,
## so whoever owns the menu builds it again.
signal theme_apply_requested

## Shared core info database — populated on _ready, used by Download & Manager tabs.
var core_db: CoreInfoDatabase = null

## Download manager — added as a child so HTTPRequest nodes work correctly.
var download_manager: CoreDownloadManager = null

## Core defaults persistence (core_defaults.json).
var core_defaults: CoreDefaults = null

## Scraper infrastructure
var gamelist_manager: GamelistManager = null
var scraper_client: ScreenscraperClient = null
var scraper_config: ScraperConfig = null
## Scrapes a ROM that arrived without anyone browsing for it -- a RomM download,
## or a file matched by hash to join a session.
var auto_scraper: AutoScraper = null
## The one queue every scrape goes through; runs as many at once as the
## ScreenScraper account allows.
var scrape_queue: ScrapeQueue = null

## Web file server (HTTP file manager accessible from a PC browser).
var web_server: WebFileServer = null
var _server_press_frame := -1

## RomM server integration (remote ROM library + cover art).
var romm_config: RommConfig = null
var romm_client: RommClient = null
var romm_catalog: RommCatalog = null
var romm_downloader: RommDownloader = null
var romm_cache: RommCacheManifest = null
var romm_art: RommArtCache = null
## ScreenScraper art (wheel/label/box), decoded off the main thread. Sibling of
## romm_art; needs no config, so it is built with no setup call.
var scraped_art: ScrapedArtCache = null
var romm_firmware: RommFirmware = null

## The mod browser's services (MODS tab): mod.io's catalogue, the pack
## downloader, and the tiles' preview images.
var modio_client: ModioClient = null
var mod_downloader: ModDownloader = null
var mod_art: ModArtCache = null
var mod_reviews: ModReviews = null

# ── UI state ──────────────────────────────────────────────────────────────────
var _spawn_view:    SpawnMenuSpawnView = null
var _cores_view:    SpawnMenuCoresView = null
var _controls_view: SpawnMenuControlsView = null
var _options_view:  SpawnMenuOptionsView = null
var _controls_refresh_queued := false
var _controls_platforms_stale := false
# Extracted into their own files — see Scripts/UI/spawn_menu/views/. Each owns
# its widgets and its state; this class only shows and hides them.
var _graphics_view: SpawnMenuGraphicsView = null
var _scene_view:    SpawnMenuSceneView = null
var _net_view:      SpawnMenuNetView = null
var _about_view:    SpawnMenuAboutView = null
var _mods_view:     SpawnMenuModsView = null

## The views, for a caller that wants to hear one of them directly; this class
## declares only the signals it originates itself.
##
## Safe to hold: _build_ui runs once from _ready and no view is ever rebuilt, so
## a connection made after the menu exists stays good for the session.
func spawn_view() -> SpawnMenuSpawnView:
	return _spawn_view


func options_view() -> SpawnMenuOptionsView:
	return _options_view


func scene_view() -> SpawnMenuSceneView:
	return _scene_view


func controls_view() -> SpawnMenuControlsView:
	return _controls_view


## The frame round the pages: the page list, the close button, the banner.
var _shell: MenuShell = null

## The pages, in menu order. `group` is what the player is doing there (the
## shell sets groups apart); `label` is the page's name, `short` the word a
## narrow rail has room for; `icon` a MenuIcons codepoint.
const PAGES := [
	{"id": "spawn", "label": "SPAWN", "short": "Spawn", "icon": 0xF0416, "group": "play",
		"hint": "Consoles, games and everything else for the room"},
	{"id": "scene", "label": "SCENE", "short": "Room", "icon": 0xF02DC, "group": "play",
		"hint": "Rooms, saved rooms and what is in this one"},
	{"id": "net", "label": "NET", "short": "Online", "icon": 0xF000E, "group": "play",
		"hint": "Play with other people"},
	{"id": "cores", "label": "CORES", "short": "Cores", "icon": 0xF035B, "group": "install",
		"hint": "The emulators each system runs on, and their BIOS files"},
	{"id": "mods", "label": "MODS", "short": "Mods", "icon": 0xF0431, "group": "install",
		"hint": "Browse, install and switch mods"},
	{"id": "controls", "label": "CONTROLS", "short": "Controls", "icon": 0xF0297, "group": "settings",
		"hint": "Buttons and bindings"},
	{"id": "graphics", "label": "GRAPHICS", "short": "Graphics", "icon": 0xF0379, "group": "settings",
		"hint": "Picture quality and performance"},
	{"id": "options", "label": "OPTIONS", "short": "Options", "icon": 0xF0493, "group": "settings",
		"hint": "Everything else"},
	# The two at the foot of the rail, apart from the rest (`foot`).
	{"id": "activity", "label": "ACTIVITY", "short": "Activity", "icon": 0xF0AE, "group": "about", "foot": true,
		"hint": "Downloads, syncs and scraping: what is running, what finished and what failed"},
	{"id": "about", "label": "ABOUT", "short": "About", "icon": 0xF02FC, "group": "about", "foot": true,
		"hint": "Credits, updates and the welcome page"},
]

var _page_id := ""
## Says in full what the setting being pointed at does (MenuHintBar).
var _hint_bar: MenuHintBar = null
## The pages that are settings, where the bar is shown.
const HINT_PAGES := ["options", "graphics"]

# The ScrollContainer currently in view
var _active_scroll:        ScrollContainer = null

## What is going on in the background, along the menu's bottom edge.
var _status_line: MenuStatusLine = null
var _activity_view: SpawnMenuActivityView = null


## The Activity page's button wears the record's summary: a ring of the overall
## progress and a count, red while a failure has not been looked at. A method,
## not a lambda: the record outlives this menu.
func _show_activity_summary() -> void:
	if _shell != null:
		_shell.set_activity(Activity.summary())


func _ready() -> void:
	SpawnMenuGraphicsView.restore_window_state()
	_init_core_db()
	_init_core_defaults()
	_init_download_manager()
	_init_scraper()
	_init_web_server()
	_init_romm()
	_init_mods()
	# Always ensure the roms root exists, plus dirs for any already-configured systems
	print("[SpawnMenu] roms root=", RomLibrary.default_roms_root())
	RomLibrary.ensure_roms_root()
	for sid: String in core_defaults.all_defaults():
		RomLibrary.ensure_rom_dir(sid)
	RomLibrary.ensure_books_root()
	RomLibrary.ensure_videos_root()
	RomLibrary.ensure_dvd_root()
	RomLibrary.ensure_music_root()
	RomLibrary.ensure_posters_root()
	RomLibrary.ensure_textures_root()
	_build_ui()


func _init_core_db() -> void:
	core_db = CoreInfoDatabase.new()
	core_db.load_from_project()


func _init_core_defaults() -> void:
	core_defaults = CoreDefaults.new()
	core_defaults.setup(CoreDefaults.default_path())
	# Platforms the installed cores serve but that have no default yet -- ones
	# a core-info update added -- get one now, not when the Cores panel is next
	# opened. _ready then makes their roms dirs with everyone else's.
	var adopted := core_defaults.adopt_missing(core_db,
		CoreDownloadManager.installed_core_names())
	if not adopted.is_empty():
		core_defaults.save()
		print("[SpawnMenu] adopted default cores for ", adopted)


## The core downloader is the Library autoload's, not this menu's: the menu
## leaves the tree on every room change, and a download must not be cancelled by
## walking through a door (LibraryServices).
func _init_download_manager() -> void:
	download_manager = Library.ensure().core_downloads


func _init_scraper() -> void:
	scraper_config = Library.ensure().scraper_config
	gamelist_manager = Library.gamelists
	scraper_client = ScreenscraperClient.new()
	scraper_client.name = "ScreenscraperClient"
	scraper_client.config = scraper_config
	add_child(scraper_client)
	scraper_client.scrape_status.connect(_update_scrape_status)
	scraper_client.media_download_started.connect(_on_media_download_started)
	scraper_client.media_download_completed.connect(_on_media_download_notice)
	scraper_client.media_download_failed.connect(_on_media_download_notice_failed)

	# One queue for every scrape in the app, the Library autoload's (it outlives
	# this menu). The client above stays for the review popup's own media
	# downloads and what they say.
	scrape_queue = Library.scrape_queue
	scrape_queue.progress.connect(_on_scrape_progress)
	scrape_queue.item_changed.connect(_say_scrape_parts)
	scrape_queue.failed.connect(_on_scrape_item_failed)
	scrape_queue.drained.connect(_on_scrape_drained)
	scrape_queue.stopped.connect(_on_scrape_stopped)

	auto_scraper = AutoScraper.new()
	auto_scraper.name = "AutoScraper"
	add_child(auto_scraper)
	auto_scraper.setup(scrape_queue, gamelist_manager, scraper_config)

	# An arcade cabinet's attract mode asks for its game's video and title through the group (it
	# cannot reach this menu), and is told when a file lands so it can swap its still for the video.
	add_to_group(&"attract_media_listener")
	scrape_queue.media_downloaded.connect(_on_attract_media_downloaded)
	# Cabinets that came back switched on, before this menu existed, have been waiting for it.
	for rom: String in ArcadeAttract.pending_media.keys():
		request_attract_media(rom, str(ArcadeAttract.pending_media[rom]))
	# A jewel case asks for its game's back, side and front the same way, and is told when one lands.
	add_to_group(RetroGameCase.PANEL_LISTENERS)
	scrape_queue.media_downloaded.connect(_on_case_art_downloaded)
	for rom: String in RetroGameCase.pending_art.keys():
		request_case_art(rom, str(RetroGameCase.pending_art[rom]))


## A cabinet with attract mode on wants this game's video and title (RetroSystem.request_attract_media).
## `missing`: what it has no file for, where the cabinet has just looked; empty has it looked up here.
func request_attract_media(rom_path: String, systemid: String, missing: Array = []) -> void:
	ArcadeAttract.pending_media.erase(rom_path)
	# Only what the game is missing (a video it already has is not fetched again for its title).
	var kinds := missing if not missing.is_empty() else ArcadeAttract.missing_media(systemid, rom_path)
	if auto_scraper != null and not kinds.is_empty():
		auto_scraper.request_media(rom_path, systemid, kinds)


func _on_attract_media_downloaded(rom_path: String, _systemid: String, media_type: String, _path: String) -> void:
	if media_type == "video" or media_type == "title":
		get_tree().call_group(&"arcade_attract", &"on_media_arrived", rom_path)


## A jewel case wants its game's three panels (RetroGameCase._want_panels): one request, for the game in hand.
func request_case_art(rom_path: String, systemid: String) -> void:
	RetroGameCase.pending_art.erase(rom_path)
	var kinds := RetroGameCase.missing_panels(systemid, rom_path)
	if auto_scraper != null and not kinds.is_empty():
		auto_scraper.request_media(rom_path, systemid, kinds)


func _on_case_art_downloaded(rom_path: String, _systemid: String, media_type: String, _path: String) -> void:
	if RetroGameCase.PANEL_KINDS.has(media_type) or media_type == "box":
		get_tree().call_group(RetroGameCase.PANEL_GROUP, &"on_panel_arrived", rom_path)


## RomM: config + client + catalog + downloader + art cache. Nothing here
## touches the network at startup — the heaviest thing
## that ever runs on launch is one /api/stats ping, and only once the user opens
## the menu with a configured server.
func _init_romm() -> void:
	# The config, the cache manifest, the catalog and the downloader are the
	# Library autoload's: a sync or a download goes on through a room change and
	# a menu built again (LibraryServices).
	romm_config = Library.ensure().romm_config

	romm_client = RommClient.new()
	romm_client.name = "RommClient"
	romm_client.setup(romm_config)
	add_child(romm_client)

	romm_cache = Library.romm_cache
	romm_catalog = Library.romm_catalog
	romm_downloader = Library.romm_downloader

	romm_art = RommArtCache.new()
	romm_art.name = "RommArtCache"
	romm_art.setup(romm_config.base_url)
	add_child(romm_art)

	scraped_art = ScrapedArtCache.new()
	scraped_art.name = "ScrapedArtCache"
	add_child(scraped_art)

	romm_firmware = RommFirmware.new()
	romm_firmware.name = "RommFirmware"
	romm_firmware.setup(romm_config)
	add_child(romm_firmware)
	# Redraw once the list lands: rows built before it arrives carry no cloud
	# button, and the tab should not block on a request to show what is on disk.
	# A failure must NOT redraw: the rebuild asks for the listing again, and the
	# toast is keyed so a server that stays down updates one bar in place.
	romm_firmware.listed.connect(func(ok: bool, _n: int, error: String) -> void:
		if not ok:
			Activity.note("BIOS List: %s" % error, ActivityLog.Tone.WARN, ActivityLog.NOTE_FAIL_SECONDS, "romm:firmware")
			return
		# Takes down Re-check's sticky "Checking RomM…"; a no-op when the listing
		# was the automatic one, which raises nothing.
		Activity.clear_note("romm:firmware")
		if _cores_view != null and _cores_view.showing_bios_tab():
			_cores_view.refresh_bios_view()
	)


## The mod browser. Its services belong to the Modio autoload, not to this menu:
## the menu leaves the tree on every room change, and a download must not be
## cancelled by walking through a door. Nothing reaches the network until the
## player opens the MODS tab.
func _init_mods() -> void:
	modio_client = Modio.client
	mod_downloader = Modio.downloader
	mod_art = Modio.art
	mod_reviews = Modio.reviews


func _init_web_server() -> void:
	if OS.get_name() != "Android":
		return
	web_server = WebFileServer.new()
	web_server.name = "WebFileServer"
	web_server.pin = scraper_config.ensure_web_server_pin()
	# Both menu controls start off until the player enables the server.
	add_child(web_server)


# ── Top-level UI ──────────────────────────────────────────────────────────────

## The console-name region changed: every grid that prints a system name redraws.
func _on_region_names_changed(_region: String) -> void:
	if _spawn_view != null:
		_spawn_view.refresh_after_core_change("")
	if _cores_view != null:
		_cores_view.refresh_after_core_change()


func _setup_server_button(button: Button) -> void:
	var refresh := func(on: bool) -> void:
		button.set_pressed_no_signal(on)
		button.tooltip_text = "Stop web file server" if on else "Start web file server"
		if on and button.is_inside_tree() and button.is_hovered():
			_show_server_address()
		else:
			Activity.clear_note("file_server:address")
	web_server.running_changed.connect(refresh)
	refresh.call(web_server.is_running())
	button.mouse_entered.connect(_show_server_address)
	button.mouse_exited.connect(func() -> void: Activity.clear_note("file_server:address"))
	button.pressed.connect(func() -> void:
		var frame := Engine.get_process_frames()
		if frame == _server_press_frame:
			button.set_pressed_no_signal(web_server.is_running())
			return
		_server_press_frame = frame
		if web_server.is_running():
			web_server.stop()
		elif not web_server.start():
			refresh.call(false)
			Activity.note("Could not start the web file server.")
	)


func _show_server_address() -> void:
	if web_server.is_running():
		Activity.note("Web file server (same Wi-Fi): %s   PIN %s" % [WebFileServer.lan_url(), web_server.pin],
			ActivityLog.Tone.INFO, 0.0, "file_server:address")


func _build_ui() -> void:
	# Scale the entire UI so it fills the same apparent physical area regardless
	# of viewport_size.  pivot_offset keeps scaling centred on the panel.
	scale = Vector2(ui_scale, ui_scale)
	anchor_right  = 1.0 / ui_scale
	anchor_bottom = 1.0 / ui_scale
	MenuStyle.fine_text(self, ui_scale)
	# Before any row exists: a sentence that never wraps widens the whole page
	# past the panel, taking the switches and dropdowns off the edge with it.
	MenuWrap.watch(self)
	_choose_theme()
	# One Theme for everything under here: how a button, a field and a slider
	# are drawn, and the variations (Chip, Tile ...) the views ask for by name.
	theme = MenuTheme.theme()

	# Content area — holds every page. The shell decides where it goes.
	var content := Control.new()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL

	# Asks whether to update, over every page. Empty and hidden unless a newer
	# release has been found (AppUpdate).
	_hint_bar = MenuHintBar.create()
	_hint_bar.visible = false
	_status_line = MenuStatusLine.new()
	_status_line.watch(Activity)
	_status_line.open_requested.connect(func() -> void: show_page("activity"))
	_shell = MenuShell.create()
	_shell.build(self, {
		"pages": _all_pages(),
		"web_server": web_server,
		"setup_server_button": _setup_server_button,
		"banner": SpawnMenuUpdateBanner.create(self),
		"content": content,
		"footer": _hint_bar,
		"status": _status_line,
		"on_page": show_page,
		"on_close": func() -> void:
			_sound("close")
			close_requested.emit(),
	})

	_spawn_view = SpawnMenuSpawnView.create(self)
	_spawn_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_spawn_view.spawn_cartridge_requested.connect(
		func(p: String, l: String, sid: String, options: Dictionary) -> void:
			spawn_cartridge_requested.emit(p, l, sid, options))
	_spawn_view.default_core_changed.connect(
		func(sid: String, cn: String) -> void: default_core_changed.emit(sid, cn))
	_spawn_view.scroll_changed.connect(func(sc: ScrollContainer) -> void:
		if _spawn_view.visible:
			_active_scroll = sc)
	# A finished sync moves the OPTIONS readout, whichever tab is on screen.
	_spawn_view.romm_state_changed.connect(func() -> void:
		if _options_view:
			_options_view.update_romm_status_label()
			_options_view.pump_romm_sync_queue())
	content.add_child(_spawn_view)

	_cores_view = SpawnMenuCoresView.create(self)
	_cores_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cores_view.scroll_changed.connect(func(s: ScrollContainer) -> void:
		if _cores_view.visible:
			_active_scroll = s)
	# Downloading a core in the Cores view makes a system playable, so the spawn
	# view's Systems and Cartridges grids both have a new tile to show. SpawnView
	# rebuilds them from ITS OWN default_core_changed, which nothing else emits —
	# so relaying this only outward left both grids stale. Cartridges appeared to
	# work because the tab-switch handler happens to repopulate it; Systems has no
	# such case and so never refreshed at all.
	_cores_view.default_core_changed.connect(
		func(sid: String, cn: String) -> void:
			if is_instance_valid(_spawn_view):
				_spawn_view.refresh_after_core_change(sid)
			default_core_changed.emit(sid, cn))
	content.add_child(_cores_view)

	_controls_view = SpawnMenuControlsView.create(core_defaults, core_db)
	_controls_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_controls_view.rebind_started.connect(
		func(action: String) -> void: rebind_started.emit(action))
	_controls_view.pad_rebind_started.connect(
		func(target: String) -> void: pad_rebind_started.emit(target))
	_controls_view.controller_bindings_changed.connect(
		func() -> void: controller_bindings_changed.emit())
	# The tab is built once and never rebuilt on a switch, so the per-platform
	# grid has to be told when a system gains a default core. Connected to the
	# menu-level signal, which both the CORES and SPAWN paths already emit — once
	# per system, so a core serving six is one refresh at the end of the frame.
	default_core_changed.connect(
		func(_sid: String, _cn: String) -> void:
			if not _controls_refresh_queued:
				_controls_refresh_queued = true
				_refresh_controls_platforms.call_deferred())
	_controls_view.visibility_changed.connect(func() -> void:
		if _controls_platforms_stale:
			_refresh_controls_platforms())
	content.add_child(_controls_view)

	_options_view = SpawnMenuOptionsView.create(self)
	_options_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_options_view.system_filter_changed.connect(_cores_view.refresh_download_systems)
	AppPrefs.region_names_changed.connect(_on_region_names_changed)
	AppPrefs.mains_region_changed.connect(_on_region_names_changed)
	_options_view.romm_platforms_requested.connect(_spawn_view.romm_fetch_platforms)
	_options_view.romm_enabled_changed.connect(_spawn_view.romm_enabled_changed)
	_options_view.scroll_changed.connect(func(s: ScrollContainer) -> void:
		if _options_view.visible:
			_active_scroll = s)
	content.add_child(_options_view)

	_graphics_view = SpawnMenuGraphicsView.create(_is_vr_mode())
	_graphics_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.add_child(_graphics_view)

	_scene_view = SpawnMenuSceneView.create()
	_scene_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Relayed rather than re-declared, so the controller's wiring is unchanged.
	_scene_view.scene_change_requested.connect(
		func(id: String) -> void: scene_change_requested.emit(id))
	_scene_view.slot_load_requested.connect(
		func(id: String, room: String) -> void: scene_slot_load_requested.emit(id, room))
	_scene_view.slot_save_requested.connect(
		func(id: String, room: String) -> void: scene_slot_save_requested.emit(id, room))
	_scene_view.slot_delete_requested.connect(
		func(id: String, room: String) -> void: scene_slot_delete_requested.emit(id, room))
	_scene_view.slot_create_requested.connect(
		func(room: String) -> void: scene_slot_create_requested.emit(room))
	_scene_view.slot_rename_requested.connect(
		func(id: String, n: String, room: String) -> void:
			scene_slot_rename_requested.emit(id, n, room))
	_scene_view.pictures_shown.connect(func() -> void: scene_pictures_shown.emit())
	_scene_view.scroll_changed.connect(func(s: ScrollContainer) -> void:
		if _scene_view.visible:
			_active_scroll = s)
	content.add_child(_scene_view)

	_net_view = SpawnMenuNetView.create(self)
	_net_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.add_child(_net_view)
	_net_view.scroll_changed.connect(func(sc: ScrollContainer) -> void:
		if _net_view.visible:
			_active_scroll = sc)

	_mods_view = SpawnMenuModsView.create(self)
	_mods_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.add_child(_mods_view)
	_mods_view.apply_requested.connect(
		func(restart: bool) -> void: mods_apply_requested.emit(restart))
	_mods_view.scroll_changed.connect(func(sc: ScrollContainer) -> void:
		if _mods_view.visible:
			_active_scroll = sc)

	_about_view = SpawnMenuAboutView.create(self)
	_about_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.add_child(_about_view)
	_about_view.welcome_requested.connect(func() -> void: welcome_requested.emit())

	_activity_view = SpawnMenuActivityView.create(Activity)
	_activity_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.add_child(_activity_view)
	# The page's button says how much is going on without being opened.
	Activity.summary_changed.connect(_show_activity_summary)
	_show_activity_summary()

	_build_mod_pages(content)
	_sounds = MenuSounds.create(self, MenuThemeCatalog.row_of(MenuTheme.active_id()))
	if _sounds != null:
		add_child(_sounds)
	_options_view.menu_theme_picked.connect(func(_id: String) -> void: theme_apply_requested.emit())
	_show_spawn_view()
	# It was built: a theme with code of its own is cleared to be used again.
	_theme_guard_clear.call_deferred()


# ── Themes and mod pages ──────────────────────────────────────────────────────

## Left on disk while a theme that brings code is being built into the menu,
## and taken away once the menu is up. Found there at the START of a build, the
## last one never finished: that theme is not used this time.
const THEME_GUARD := "user://menu_theme_pending"

## page id -> the Control shown for it: a mod's own rail page, or a theme's
## replacement for a built-in one.
var _extra_pages: Dictionary = {}


static func page_ids() -> Array:
	var out: Array = []
	for page: Dictionary in PAGES:
		out.append(str(page["id"]))
	return out


## Wear the theme the player chose, or the default where that cannot be: no
## such theme (its mod is off), or a theme with code that did not come up last time.
func _choose_theme() -> void:
	var chosen := AppPrefs.menu_theme if not AppPrefs.menu_theme.is_empty() else MenuThemeTokens.DEFAULT_ID
	if FileAccess.file_exists(THEME_GUARD):
		var failed := FileAccess.get_file_as_string(THEME_GUARD).strip_edges()
		DirAccess.remove_absolute(ProjectSettings.globalize_path(THEME_GUARD))
		if failed == chosen:
			push_warning("[MenuTheme] '%s' did not finish building the menu last time; using %s"
				% [failed, MenuThemeTokens.DEFAULT_ID])
			_theme_note = "The menu theme %s did not load, so the default is showing." \
				% MenuThemeCatalog.label_of(failed)
			chosen = MenuThemeTokens.DEFAULT_ID
	if not MenuTheme.use(chosen):
		_theme_note = "The menu theme you chose is not installed, so the default is showing."
	if MenuThemeCatalog.is_scripted(MenuTheme.active_id()):
		var f := FileAccess.open(THEME_GUARD, FileAccess.WRITE)
		if f != null:
			f.store_string(MenuTheme.active_id())
			f.close()
	print("[MenuTheme] menu built with %s (chosen: %s)" % [MenuTheme.active_id(),
		AppPrefs.menu_theme if not AppPrefs.menu_theme.is_empty() else "default"])


var _theme_note := ""
## Null under a theme with no sounds, which is every theme the game ships.
var _sounds: MenuSounds = null


func _sound(sound: String) -> void:
	if _sounds != null:
		_sounds.play(sound)


func _theme_guard_clear() -> void:
	if FileAccess.file_exists(THEME_GUARD):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(THEME_GUARD))
	if not _theme_note.is_empty():
		Activity.note(_theme_note, ActivityLog.Tone.INFO, 6.0)
		_theme_note = ""


## The built-in pages, then each page a mod put on the rail, with the foot's
## two (Activity, About) last.
func _all_pages() -> Array:
	var out: Array = []
	var foot: Array = []
	for page: Dictionary in PAGES:
		if bool(page.get("foot", false)):
			foot.append(page)
		else:
			out.append(page)
	for page_id: String in MenuPageCatalog.pages_under(""):
		var spec := MenuPageCatalog.row(page_id)
		var icon := int(spec.get("icon", 0))
		out.append({"id": page_id, "label": str(spec["label"]).to_upper(), "short": str(spec["label"]),
			"icon": icon if icon > 0 else 0xF0431, "group": "mod",
			"hint": "From the mod %s" % MenuPageCatalog.owner_of(page_id)})
	out.append_array(foot)
	return out


## Build what is shown for the pages that are not the menu's own views: each
## mod's rail page, and each built-in page the theme replaces with a scene.
func _build_mod_pages(content: Control) -> void:
	for page_id: String in MenuPageCatalog.pages_under(""):
		_add_extra_page(content, page_id, MenuPageCatalog.build(page_id, self))
	var replaced := MenuThemeCatalog.pages_of(MenuTheme.active_id())
	for page_id: String in replaced:
		var path := str(replaced[page_id])
		var packed := load(path) as PackedScene if ResourceLoader.exists(path) else null
		var node: Node = packed.instantiate() if packed != null else null
		if not (node is Control):
			if node != null:
				node.free()
			push_warning("[MenuTheme] %s: its page for '%s' (%s) is not a Control scene that loads; the built-in page is used"
				% [MenuTheme.active_id(), page_id, path])
			continue
		if node.has_method("setup_page"):
			node.call("setup_page", {"menu": self, "page_id": page_id})
		_add_extra_page(content, page_id, node as Control)
		print("[MenuTheme] %s shows its own page for '%s'" % [MenuTheme.active_id(), page_id])


func _add_extra_page(content: Control, page_id: String, page: Control) -> void:
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.visible = false
	content.add_child(page)
	_extra_pages[page_id] = page


func _is_vr_mode() -> bool:
	return MenuStyle.is_vr_mode()


## Show a page by its id (PAGES). What the shell's page buttons call.
func show_page(page_id: String) -> void:
	match page_id:
		"spawn": _show_spawn_view()
		"scene": _show_scene_view()
		"net": _show_net_view()
		"mods": _show_mods_view()
		"cores": _show_cores_view()
		"controls": _show_controls_view()
		"graphics": _show_graphics_view()
		"options": _show_options_view()
		"about": _show_about_view()
		"activity": _show_view(_activity_view, _activity_view, "activity")
		_:
			if _extra_pages.has(page_id):
				_show_view(null, _extra_pages[page_id] as ScrollContainer, page_id)
			else:
				push_warning("[SpawnMenu] no page '%s'" % page_id)


## The id of the page showing.
func current_page() -> String:
	return _page_id


## The pages as {label, button}, in menu order, for a probe that walks them.
func nav_pages() -> Array:
	var out: Array = []
	for page: Dictionary in _all_pages():
		var btn := _shell.button_of(str(page["id"]))
		if btn != null:
			out.append({"label": str(page["label"]), "button": btn})
	return out


func _show_view(view: Control, scroll: ScrollContainer, page_id: String) -> void:
	# A page of a mod's own, or a theme's scene in place of the built-in one.
	var extra := _extra_pages.get(page_id) as Control
	for v: Control in [_spawn_view, _cores_view, _controls_view, _options_view, _graphics_view, _scene_view, _net_view, _mods_view, _about_view, _activity_view]:
		v.visible = v == view and extra == null
	for id: String in _extra_pages:
		(_extra_pages[id] as Control).visible = id == page_id
	_active_scroll = scroll
	if page_id != _page_id:
		_sound("page")
	_page_id = page_id
	_shell.set_active(page_id)
	# The description bar belongs to the pages laid out as settings groups.
	# And to a mod's own page of settings rows, which are laid out the same.
	var mod_rows := not (MenuPageCatalog.row(page_id).get("settings", []) as Array).is_empty()
	_hint_bar.visible = MenuSettingGrid.enabled() and (page_id in HINT_PAGES or mod_rows)


func _show_spawn_view() -> void:
	_show_view(_spawn_view, null, "spawn")
	_spawn_view.refresh_active_scroll()


func _show_cores_view() -> void:
	_show_view(_cores_view, null, "cores")
	_active_scroll = _cores_view.active_scroll()
	_cores_view.ensure_fetched()


func _show_controls_view() -> void:
	_show_view(_controls_view, _controls_view, "controls")
	# A platform can gain or lose an override from anywhere the tab is not
	# looking, and the badges are painted from the store.
	_controls_view.refresh_platforms()


func _show_options_view() -> void:
	# The view is a tab host now, not a scroll — the live scroll is whichever
	# sub-tab is showing, exactly as the CORES view works.
	_show_view(_options_view, null, "options")
	_active_scroll = _options_view.active_scroll()


func _show_graphics_view() -> void:
	_show_view(_graphics_view, _graphics_view, "graphics")


func _show_scene_view() -> void:
	_show_view(_scene_view, null, "scene")
	# The view owns which of its two panels is up, and reports the scroll back
	# through scroll_changed — including when its own Back button switches them.
	_scene_view.show_rooms()


func _show_about_view() -> void:
	_show_view(_about_view, _about_view, "about")


## The MODS view, and a way to open it, for the NET view's refused-join panel:
## a download from there is reviewed and applied here, as any other is.
func mods_view() -> SpawnMenuModsView:
	return _mods_view


func show_mods() -> void:
	_show_mods_view()


func _show_mods_view() -> void:
	_show_view(_mods_view, _mods_view.active_scroll(), "mods")
	# The first time this tab is opened is the first time mod.io is asked for anything.
	_mods_view.ensure_fetched()


func _show_net_view() -> void:
	# The view is no longer its own ScrollContainer — it hosts sub-tabs, so the
	# scroll the thumbstick drives is whichever one is showing.
	_show_view(_net_view, _net_view.active_scroll(), "net")
	_net_view.refresh()


## The RomM platform map and the systems RomM reports that we cannot map. Owned
## here because both the OPTIONS tab and the cartridge browser read them.
func romm_platforms() -> Dictionary:
	return _spawn_view.romm_platforms() if _spawn_view else {}


func romm_unmapped() -> Array:
	return _spawn_view.romm_unmapped() if _spawn_view else []


## Refreshed when its tab is on screen, and otherwise the next time it is: a
## core is installed from the CORES tab, and this grid is 53 ms of a desktop
## frame that nobody is looking at.
func _refresh_controls_platforms() -> void:
	_controls_refresh_queued = false
	if not is_instance_valid(_controls_view):
		return
	if not _controls_view.is_visible_in_tree():
		_controls_platforms_stale = true
		return
	_controls_platforms_stale = false
	_controls_view.refresh_platforms()


## Driven by the controller's _show_menu/_hide_menu — this Control is always
## visible, it is the Viewport2Din3D node in the world that gets toggled.
func on_menu_shown() -> void:
	# Opened on the SCENE tab it was shut on: its pictures are as old as that.
	if _scene_view != null and _scene_view.visible:
		scene_pictures_shown.emit()
	_sound("open")
	if _mods_view:
		_mods_view.on_menu_shown()
	if _spawn_view:
		_spawn_view.on_menu_shown()
	# Deferred so it lands after the menu has finished appearing rather than in
	# the same frame: the first dropdown opened otherwise pays for instancing
	# its quad, SubViewport and option scene right when it is tapped.
	_prewarm_dropdowns.call_deferred()


func on_menu_hidden() -> void:
	Activity.clear_note("file_server:address")
	if _spawn_view:
		_spawn_view.on_menu_hidden()
	# The menu's quad is put away, not its controls: the Mods page lets its
	# pictures go itself.
	if _mods_view:
		_mods_view.on_menu_hidden()


## The panel every dropdown of the menu opens its list in, made now. Nothing to do after the first time.
func _prewarm_dropdowns() -> void:
	var host := get_viewport().get_parent() as XRToolsViewport2DIn3D if is_inside_tree() else null
	if host != null:
		DropdownPanel.shared_on(host).prewarm()


# ── What is going on ────────────────────────────────────────────────────────
# Background services say what they are doing on the Activity record (a job, or
# a note with no job behind it). The menu shows it: on the status line along its
# bottom edge, on the Activity page, and on the thing itself.

## What a restart now would throw away. Returns "" when ok, else the reason.
## Every downloader cancels its job when the app exits, and a mod download parked
## for the player's review is deleted by the next launch (ModManager._sweep_incoming).
func busy_reason() -> String:
	if mod_reviews != null and not mod_reviews.keys().is_empty():
		var where := _mods_view.review_place() if _mods_view != null else "Browse"
		return "A mod download is waiting for your answer under %s." % where
	for job: Variant in [mod_downloader, download_manager, romm_downloader]:
		if job != null and job.is_busy():
			return "Wait for the downloads to finish."
	if _cores_view != null and _cores_view.firmware_busy():
		return "Wait for the downloads to finish."
	return ""


## Forwarded onto the OPTIONS tab, which owns the one sync queue.
func queue_romm_sync(systemids: Array, full: bool) -> void:
	if _options_view:
		_options_view.queue_romm_sync(systemids, full)


## The review popup's own line while it works on one game (hashing it, asking
## the server): a note, and gone when it has nothing more to say.
func _update_scrape_status(msg: String) -> void:
	if msg.is_empty():
		Activity.clear_note("scrape:status")
	else:
		Activity.note(msg, ActivityLog.Tone.BUSY, 4.0, "scrape:status")


const SCRAPE_JOB := "scrape"


## The scrape queue is ONE job, however many games are in it: how many are in
## of how many, and how many are running and have failed. Its cancel drops what
## is still waiting (a scrape under way cannot be recalled).
func _on_scrape_progress(active: int, waiting: int, done: int, failed_count: int, _threads: int) -> void:
	if active == 0 and waiting == 0:
		return
	var over := done + failed_count
	var total := over + active + waiting
	var detail := "%d running" % active
	if failed_count > 0:
		detail += ", %d failed" % failed_count
	var figure := "%d / %d" % [over, total]
	var how_far := float(over) / float(maxi(total, 1))
	if not ActivityLog.is_live(Activity.job(SCRAPE_JOB)):
		Activity.begin(SCRAPE_JOB, "scrape", "Scraping", {"detail": detail, "figure": figure,
			"progress": how_far, "cancel": Callable(scrape_queue, "cancel_all")})
	else:
		Activity.update(SCRAPE_JOB, how_far, detail, figure)
	_say_scrape_parts()


## How many waiting games the opened Scraping job names.
const SCRAPE_WAITING_NAMED := 5


## The Scraping job's parts, for its Details: each game being scraped, with
## what it is doing (reading the file, asking ScreenScraper, or which of its
## files are downloading, done, waiting or failed), then what is waiting.
func _say_scrape_parts(_rom := "") -> void:
	if scrape_queue == null or not ActivityLog.is_live(Activity.job(SCRAPE_JOB)):
		return
	Activity.set_parts(SCRAPE_JOB, scrape_parts(scrape_queue.running_items(),
		scrape_queue.waiting_count(), scrape_queue.waiting_roms(SCRAPE_WAITING_NAMED)))


## `running` as ScrapeQueue.running_items gives it; `waiting` how many wait, the
## first of them `next`. Static, for the suite.
static func scrape_parts(running: Array, waiting: int, next: Array) -> Array:
	var parts: Array = []
	for item: Dictionary in running:
		var part := {"title": RomLibrary.content_stem(str(item["rom"])), "detail": "", "figure": "", "progress": -1.0}
		match str(item["stage"]):
			ScrapeQueue.STAGE_READING:
				part["detail"] = "Reading the file to identify it"
			ScrapeQueue.STAGE_ASKING:
				part["detail"] = "Looking it up on ScreenScraper"
			_:
				var by_state := {}
				var files: Dictionary = item["files"]
				for mtype: String in files:
					var state := str(files[mtype])
					if not by_state.has(state):
						by_state[state] = []
					(by_state[state] as Array).append(str(ScreenscraperClient.MEDIA_WORDS.get(mtype, mtype.capitalize())))
				var said: PackedStringArray = []
				for pair: Array in [[ScrapeQueue.FILE_LOADING, "Downloading"], [ScrapeQueue.FILE_FAILED, "Failed"],
						[ScrapeQueue.FILE_WAITING, "Next"], [ScrapeQueue.FILE_DONE, "Done"]]:
					if by_state.has(pair[0]):
						said.append("%s: %s" % [pair[1], ", ".join(PackedStringArray(by_state[pair[0]]))])
				var landed := (by_state.get(ScrapeQueue.FILE_DONE, []) as Array).size() \
					+ (by_state.get(ScrapeQueue.FILE_FAILED, []) as Array).size()
				part["detail"] = "  ·  ".join(said) if not said.is_empty() else "Nothing to download"
				if not files.is_empty():
					part["figure"] = "%d / %d" % [landed, files.size()]
					part["progress"] = float(landed) / float(files.size())
		parts.append(part)
	if waiting > 0:
		var names: PackedStringArray = []
		for rom: Variant in next:
			names.append(RomLibrary.content_stem(str(rom)))
		var more := waiting - names.size()
		parts.append({"title": "%d waiting" % waiting, "figure": "", "progress": -1.0,
			"detail": ", ".join(names) + (", and %d more" % more if more > 0 else "")})
	return parts


## Said as a note, one at a time: a batch that cannot find forty games says the
## latest, and the job counts them.
func _on_scrape_item_failed(rom_path: String, _systemid: String, error: String) -> void:
	Activity.note("%s — %s" % [rom_path.get_file().get_basename(), error], ActivityLog.Tone.FAILED, ActivityLog.NOTE_FAIL_SECONDS, "scrape:failed")


func _on_scrape_drained(done: int, failed_count: int) -> void:
	if done == 0 and failed_count == 0:
		Activity.cancelled(SCRAPE_JOB)
		return
	var msg := "%d game%s scraped" % [done, "" if done == 1 else "s"]
	if failed_count > 0:
		msg += ", %d failed" % failed_count
	if done == 0:
		Activity.fail(SCRAPE_JOB, msg)
	else:
		Activity.done(SCRAPE_JOB, msg)


func _on_scrape_stopped(reason: String) -> void:
	if ActivityLog.is_live(Activity.job(SCRAPE_JOB)):
		Activity.fail(SCRAPE_JOB, "stopped: %s" % reason)
	else:
		Activity.note("Scraping stopped: %s" % reason, ActivityLog.Tone.WARN, -1.0, "scrape:stopped")


func _on_media_download_started(media_type: String) -> void:
	Activity.note("Downloading %s…" % media_type.capitalize(), ActivityLog.Tone.BUSY, 0.0, media_type)


func _on_media_download_notice(media_type: String, _path: String) -> void:
	Activity.note("%s downloaded" % media_type.capitalize(), ActivityLog.Tone.DONE, -1.0, media_type)


func _on_media_download_notice_failed(media_type: String, _error: String) -> void:
	Activity.note("%s failed" % media_type.capitalize(), ActivityLog.Tone.FAILED, -1.0, media_type)


## Answers to rebind_started / pad_rebind_started. The capture happens in
## spawn_menu_controller, where raw input arrives; these hand the result to the
## view that asked. `event` is null, and `binding` "", when the user cancelled.
func on_rebind_complete(action: String, event: InputEvent) -> void:
	if _controls_view:
		_controls_view.on_rebind_complete(action, event)


func on_pad_rebind_complete(target: String, binding: String) -> void:
	if _controls_view:
		_controls_view.on_pad_rebind_complete(target, binding)


## The arcade's save slots, repainted after the controller has actually saved,
## loaded or deleted one. Public because that lands on SceneManager rather than
## in the menu, so nothing here knows it happened.
func rebuild_states_grid() -> void:
	if _scene_view:
		_scene_view.rebuild_states_grid()


## A slot's picture was taken: shown on whichever cards are up.
func refresh_scene_pictures() -> void:
	if _scene_view:
		_scene_view.refresh_pictures()


## Called by SpawnMenuController each frame while trigger is held.
## pixels > 0 scrolls down, < 0 scrolls up.
func scroll_active(pixels: float) -> void:
	if _active_scroll:
		_active_scroll.scroll_vertical += int(pixels)
