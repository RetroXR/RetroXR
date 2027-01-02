## SpawnMenuSpawnView — the menu's SPAWN tab, and everything that feeds it.
##
## Ten sub-tabs of things the player can pull into the room: systems, cartridges,
## TVs, books, videos, DVDs, CDs, tapes, objects, controllers. Each one asks for
## a spawn by signal and the menu relays it out to the controller.
##
## Three subsystems live here rather than beside it, because all three exist to
## keep this list right:
##
##  * the virtualized ROM row list — a few recycled rows over a list of
##    thousands, so scrolling a big platform does not allocate;
##  * the ScreenScraper client's UI — asking the queue, showing what came back
##    (SpawnScrapeUi), and the game-detail and ROM-variants panels built from it;
##  * the RomM handlers — sync, download, cache (RommSpawnSync). They read as
##    notification code but every one of them ends by rebuilding a row, a list or
##    an index here, so they answer to this view.
class_name SpawnMenuSpawnView
extends Control

signal spawn_requested(type: String)
## A coin's row asked for as a stack in the hand: its token (its design in it, as spawn_requested has it) and how many.
signal spawn_stack_requested(type: String, count: int)
## `options` is what the hold sub-menu forced -- "shell_preset" or "shell_color",
## "body_region" -- and empty for a plain click.
signal spawn_cartridge_requested(rom_path: String, game_label: String, systemid: String,
		options: Dictionary)
signal spawn_manual_requested(pdf_path: String)
## A book from Kavita, and whether its library reads right to left (Manga).
signal spawn_server_book_requested(pdf_path: String, right_to_left: bool)
## A NAOMI GD-ROM game's key chip, for the game at `rom_path` (its row's chip button: the game itself spawns as its
## disc, and a hand holds one thing at a time).
signal spawn_key_requested(rom_path: String)
## A disc game in the case it was sold in, its discs and manual inside (its row's case button, left of the title).
signal spawn_case_requested(rom_path: String, game_label: String, systemid: String)
signal spawn_poster_requested(image_path: String)
signal spawn_video_requested(video_path: String)
signal spawn_dvd_requested(dvd_path: String)
signal spawn_cd_requested(album_path: String)
## A music CD ("cd") or a DVD ("dvd") in its case, the disc inside (its row's case button, left of the name).
signal spawn_media_case_requested(kind: String, media_path: String)
## A boxed set of discs (a season, a multi-disc album) in one case: their manifests, in order, and the set's title.
signal spawn_media_set_requested(kind: String, media_paths: PackedStringArray, label: String)
signal spawn_cassette_requested(album_path: String)
signal spawn_record_requested(album_path: String)
signal default_core_changed(systemid: String, core_name: String)
## Which scroll the thumbstick should drive — the sub-tabs each own one, and the
## two grid browsers own one per page.
signal scroll_changed(scroll: ScrollContainer)
## A RomM sync or download changed something the OPTIONS readout shows.
signal romm_state_changed

const WHEEL_BOX := Vector2i(300, 76)
## A row's scraped label, which the Cover slot draws at 72x96. Four times that
## leaves the mips room for a menu resized up and read at an angle, and keeps a
## 1000-px scan from being uploaded whole — two of those land in a frame, and a
## texture upload is the costly part of a Quest frame (books.md).
const LABEL_BOX := Vector2i(288, 384)
## Poster row thumbnails. Bounded for the same reason WHEEL_BOX is: an unbounded
## Button.icon with expand_icon draws far past its row and spills into the
## neighbours.
const POSTER_THUMB_BOX := Vector2i(96, 72)
const MAX_POSTER_THUMBS := 200
## Typing in the ROM filter rebuilds the list; this waits for a pause first.
const SEARCH_DEBOUNCE_SEC := 0.18
## The colour the cartridge panel's Custom sliders open on: a mid blue, so hue,
## saturation and brightness each visibly change it from the first drag, where a
## grey would leave the hue slider doing nothing.
## Tabs that share one chip where the theme draws tabs as a single row: what
## you read, watch or listen to; what stands in the room; what plugs in. Titles
## as the tabs carry them (SpawnCatalog.SPAWN_TABS's among them).
const TAB_GROUPS := {
	"Media": ["Books", "Videos", "DVDs", "CDs", "Tapes", "Records", "Posters"],
	"Room": ["TVs", "Furniture", "Electronics", "Objects"],
	"Gear": ["Controllers", "Power"],
}

const CUSTOM_SHELL_START := Color(0.26, 0.44, 0.65)
## The Custom colour wheel's diameter: about the height of the three sliders and
## the flake switch beside it.
const CUSTOM_SHELL_WHEEL := 340.0

## Applied to a whole row rather than its label: a server-only title with the
## server down has no working control on it, and dimming only the icon reads as
## decoration rather than as "none of this does anything".
const UNREACHABLE_DIM := Color(1.0, 1.0, 1.0, 0.45)

## Library systems with no Cartridges tile: their games are picked on an object's
## own panel, a VMU's or a PocketStation's on the card's Games tab.
const NOT_CARTRIDGE_SYSTEMS: Array[String] = [VmuCard.LIBRARY_SYSTEMID, PocketStation.LIBRARY_SYSTEMID]

## Platforms with no Systems tile: their core runs a peripheral, which is spawned
## from its console's card (the VMU from the Dreamcast's, the PocketStation
## from the PlayStation's), never on its own. And the figure shelves that are no
## machine (amiibo, Skylanders, Disney Infinity, Lego Dimensions): their figures are on
## the Games tab, and what reads them (the GamePad's NFC, the Portal of Power, the
## Infinity Base, the Toy Pad) is on the Wii U's card. Their tiles opened on a "Primitive System" (the owner,
## 2026-12-14: "they should not be on the spawn menu just like the VMU and PocketStation").
const NOT_SYSTEM_TILES: Array[String] = [VmuCard.LIBRARY_SYSTEMID, PocketStation.LIBRARY_SYSTEMID,
	FigureShelves.AMIIBO, FigureShelves.SKYLANDERS, FigureShelves.INFINITY, FigureShelves.DIMENSIONS]

var core_db: CoreInfoDatabase = null
var core_defaults: CoreDefaults = null
var gamelist_manager: GamelistManager = null
var scraper_client: ScreenscraperClient = null
var scraper_config: ScraperConfig = null
## Every scrape goes through the menu's queue; this view only asks and listens.
var scrape_queue: ScrapeQueue = null
var romm_config: RommConfig = null
var romm_client: RommClient = null
var romm_catalog: RommCatalog = null
var romm_downloader: RommDownloader = null
var romm_cache: RommCacheManifest = null
var romm_art: RommArtCache = null
## The same treatment for ScreenScraper art. Built here rather than injected:
## it needs no config, unlike romm_art which needs the server URL.
var scraped_art: ScrapedArtCache = null

## The menu, for raising notices. Typed Node so the classes do not name each
## other — same reason as SpawnMenuOptionsView.
var _menu: Node = null

## Mirrors _active_scroll on the menu; assigning it emits scroll_changed, so the
## many places below that just set it keep reading the way they did.
var _active_scroll: ScrollContainer = null:
	set(value):
		_active_scroll = value
		scroll_changed.emit(value)

# ── RomM state ────────────────────────────────────────────────────────────────
## systemid -> platform dict from /api/platforms (with "systemid" added).
var _romm_platforms: Dictionary = {}
var _romm_unmapped: Array = []
## Slug signature of the last unmapped set announced, so it is reported once.
var _romm_unmapped_announced: String = ""
## Merged local+server row model for the open Cartridges detail page.
## Each entry: {source: "local"|"server"|"both", entry: Dictionary, path, label}
var _romm_rows: Array[Dictionary] = []
var _romm_detail_systemid: String = ""
var _romm_detail_exts: Array[String] = []
var _romm_filter: String = ""
## "all" | "downloaded" | "on_disk" | "server" | "local", and a region name or "" for any.
var _romm_source_filter: String = "all"
var _romm_region_filter: String = ""
var _romm_region_drop: VRDropdown = null
var _romm_region_options: Array[String] = []
var _romm_list: VirtualRowList = null
## The games as tiles, and a game's page (SpawnGameTiles). Built with the view.
var _game_tiles: SpawnGameTiles = null
## Bakes a tile's picture of the thing itself (MenuThumbBaker).
var _thumbs: MenuThumbBaker = null
var _romm_empty_label: Label = null
## The toolbar's RETRY button, which doubles as this platform's stop button
## while it is the one syncing.
var _romm_resync_btn: Button = null
## local_path -> {game, manual_path, has_manual}; binding hits the disk otherwise.
var _romm_meta_cache: Dictionary = {}
## Row index whose delete button is armed for its second confirming tap.
var _romm_delete_armed: int = -1
## Path of the poster / video / DVD / album whose delete button is armed. A path,
## not a row index: these tabs are rebuilt from a fresh scan, and the three music
## tabs list the same albums.
var _media_delete_armed: String = ""
var _media_delete_armed_btn: Button = null
## Bumped on every arm and every commit, so a stale 3 s timer can tell it is stale.
var _media_delete_serial: int = 0
## Typing is bursty; one rebuild after the keys stop instead of one per key.
var _romm_search_timer: Timer = null
## Global game search (GameSearch): the query, the systems it covers, the worker
## running it and the page it fills. Results are re-checked against `_gs_query`
## when they land, so a slow search for an old query never overwrites a new one.
var _gs_query: String = ""
var _gs_systems: Array[Dictionary] = []
var _gs_task: int = -1
var _gs_dirty: bool = false
var _gs_timer: Timer = null
var _gs_local: Dictionary = {}
var _gs_server_rows: Array[Dictionary] = []
var _gs_server_term: String = ""
var _gs_searching: bool = false
var _gs_home_edit: LineEdit = null
var _gs_status: Label = null
var _gs_list: VBoxContainer = null
## Poster thumbnails, memoized with misses — most entries have no thumbnail.
var _poster_thumb_cache: Dictionary = {}
var _poster_thumb_order: Array[String] = []
## systemid -> {lowercase basename: rom}. A directory listing, so it is cached
## and dropped whenever something writes to a ROM dir.
var _local_scan_cache: Dictionary = {}
## systemid -> games in its ROM folders, for the corner of a tile the RomM badge
## does not cover. Counted on a worker (_request_local_counts) and kept until
## something writes to that folder.
var _local_counts: Dictionary = {}
## The WorkerThreadPool task counting now, or -1.
var _local_count_task: int = -1
## Systemids asked for while a count was running; counted once it lands.
var _local_count_pending: Dictionary = {}

# ── Tabs ──────────────────────────────────────────────────────────────────────
## Per-tab ScrollContainers, indexed by tab index. Systems and Cartridges own
## their own scroll inside a SystemGridBrowser, so their slot is null.
var _spawn_tab_scrolls: Array[ScrollContainer] = []
var _spawn_tabs: TabContainer = null
var _systems_browser: SystemGridBrowser = null
var _cartridges_browser: SystemGridBrowser = null
## Held because its tail is one row per connected gamepad, rebuilt whenever a pad
## is paired or unpaired.
var _controllers_vbox: VBoxContainer = null
var _power_vbox: VBoxContainer
var _objects_vbox: VBoxContainer
var _books_vbox: VBoxContainer = null
## What stays above the Books tab's scrolling list: the two sides' chips and
## Kavita's header, as the games' toolbar stays above the games.
var _books_head: VBoxContainer = null
## The Books tab's media-server browsers (KavitaBrowser, KomgaBrowser), one per server,
## each kept across rebuilds. Untyped on purpose: they extend MediaBrowser, which uses
## this class's constants, and a class that named them would be a loop GDScript
## cannot compile (an `extends` inside a cycle). Made from their scripts at run time.
var _kavita_browser: Node = null
var _komga_browser: Node = null
## The TVs tab's rows. Kept so a mod applied mid-session can add its cabinets.
var _tvs_vbox: VBoxContainer = null
var _videos_vbox: VBoxContainer = null
var _dvds_vbox: VBoxContainer = null
var _cds_vbox: VBoxContainer = null
var _tapes_vbox: VBoxContainer = null
var _records_vbox: VBoxContainer = null
var _posters_vbox: VBoxContainer = null

# ── Scraper / detail panels ───────────────────────────────────────────────────
## The scrape queue's outcomes and the review popup, and the RomM handlers. Built
## with the view (not in create) so a view made with new() has them too.
var _scrape_ui := SpawnScrapeUi.new(self)
var _romm_sync := RommSpawnSync.new(self)
var _game_detail_panel: PanelContainer = null
# The hold sub-menu: what to spawn an entry AS. One at a time.
var _spawn_options_panel: PanelContainer = null
var _rom_variants_panel: PanelContainer = null
## The saves-and-achievements page for one ROM, and the CartridgeOptionsPanel
## driving it — both live only as long as the page is open.
var _game_saves_panel: PanelContainer = null
var _game_saves_driver: CartridgeOptionsPanel = null
var _pack_contents_panel: PanelContainer = null

## Driven by the menu, which hears it from the controller — this Control is
## always visible, it is the Viewport2Din3D in the world that gets toggled.
var _menu_shown: bool = false

## Rebuilds owed to the menu, run once at the end of the frame that asked for
## them, and only while the menu is out; put away, they wait for on_menu_shown.
##
## A finished download reached _rebuild_romm_rows twice in one frame (the cache
## manifest's `changed`, then the downloader's `finished`). A core serving six
## systems reported each of them, and every report rebuilt both grids and the
## open page: 560 ms of one frame on a Quest 3. And all of it ran with the menu
## put away too, because _romm_detail_systemid outlives the page it names.
var _owe_systems := false
var _owe_cartridges := false
var _owe_romm_rows := false
var _owed_flush_queued := false
## Whether the owed Cartridges refresh must also re-run the open system's page:
## for a scrape that changed what its rows show, or a core change for THAT system.
## Re-running it rebuilds the whole ROM list -- 117 ms of a Quest 3 frame for a
## 3k-row platform -- and a core for some other system changes nothing on it.
var _owe_detail := false
var _owe_core_sids: Dictionary = {}

## Art that landed this frame, applied once at its end: RomM rom ids, and the
## file stems scraped art is named after. See _flush_landed_art.
var _art_landed_ids: Dictionary = {}
var _art_landed_stems: Dictionary = {}
var _art_flush_queued := false
var _cover_prune_timer: SceneTreeTimer = null

static func create(menu: Node) -> SpawnMenuSpawnView:
	var v := SpawnMenuSpawnView.new()
	v._menu = menu
	v.core_db          = menu.core_db
	v.core_defaults    = menu.core_defaults
	v.gamelist_manager = menu.gamelist_manager
	v.scraper_client   = menu.scraper_client
	v.scraper_config   = menu.scraper_config
	v.scrape_queue     = menu.scrape_queue
	v.romm_config      = menu.romm_config
	v.romm_client      = menu.romm_client
	v.romm_catalog     = menu.romm_catalog
	v.romm_downloader  = menu.romm_downloader
	v.romm_cache       = menu.romm_cache
	v.romm_art         = menu.romm_art
	v.scraped_art      = menu.scraped_art
	v._connect_romm()
	v._build()
	v.visibility_changed.connect(v._on_visibility_changed)
	return v


func _on_index_stats_ready(_sid: String) -> void:
	_owe(false, true, false)


## The RomM services are the Library autoload's, but every one of these handlers ends by
## rebuilding a row, a list or an index in this view — so the wiring lives here,
## and the handlers in RommSpawnSync and SpawnScrapeUi, which answer to it.
func _connect_romm() -> void:
	_romm_sync.connect_services()
	# The warm thread works out a platform's shown count after the grid is
	# already up, so the tile it belongs to has to be redrawn. Once however many
	# platforms it finishes in a frame.
	# A method, not a lambda: the catalog outlives this view (LibraryServices).
	romm_catalog.index_stats_ready.connect(_on_index_stats_ready)
	romm_art.art_ready.connect(_on_romm_art_ready)
	if scraped_art != null:
		scraped_art.art_ready.connect(_on_scraped_art_ready)
	if scrape_queue != null:
		scrape_queue.started.connect(_on_scrape_row_changed)
		_scrape_ui.connect_queue(scrape_queue)
	# Show last run's platforms immediately; a refresh only corrects it.
	for sid: String in romm_config.cached_platforms:
		var p: Variant = romm_config.cached_platforms[sid]
		if p is Dictionary:
			_romm_platforms[sid] = p


## Whether the RomM library is switched on at all. Everything the grid, a system's
## page and the search draw from the server -- the cached platform list and the
## synced indexes on disk -- outlives the switch, so each of those asks this first:
## turned off, a library that WAS enabled kept its isotipo and counts on every tile.
## Not is_configured(): a basic-auth library is enabled with no password after a
## restart, and its last run's platforms are meant to show.
func _romm_shown() -> bool:
	return romm_config != null and romm_config.enabled and not romm_config.base_url.is_empty()


## The switch in OPTIONS moved. On, the platforms are fetched (which repaints the
## grid if they changed); either way the grid and an open page are owed a
## repaint, paid when this tab is next on screen.
func romm_enabled_changed() -> void:
	print("[RommSync] library %s" % ("enabled" if _romm_shown() else "disabled; hiding server tiles and rows"))
	if _romm_shown():
		romm_fetch_platforms()
	_owe(false, true, true)


## Read by the OPTIONS tab, which shows what the server holds.
func romm_platforms() -> Dictionary:
	return _romm_platforms


func romm_unmapped() -> Array:
	return _romm_unmapped


## The scroll the visible sub-tab owns, re-reported after a tab switch.
func refresh_active_scroll() -> void:
	_update_spawn_active_scroll(_spawn_tabs.current_tab if _spawn_tabs else 0)


## Systems and Cartridges are SystemGridBrowsers that own their own scroll, and
## their slot in _spawn_tab_scrolls is null; every other tab is a plain
## ScrollContainer at the matching index. Keyed on title rather than position for
## the same reason the populate dispatch is.
func _update_spawn_active_scroll(tab_idx: int) -> void:
	var title := _spawn_tabs.get_tab_title(tab_idx) if _spawn_tabs != null \
		and tab_idx >= 0 and tab_idx < _spawn_tabs.get_tab_count() else ""
	if title == "Systems":
		_update_systems_inner_scroll()
	elif title == "Games":
		_update_cartridges_inner_scroll()
	elif tab_idx >= 0 and tab_idx < _spawn_tab_scrolls.size():
		_active_scroll = _spawn_tab_scrolls[tab_idx]
	else:
		_active_scroll = null


func _update_systems_inner_scroll() -> void:
	if _systems_browser:
		_active_scroll = _systems_browser.get_active_scroll()
	else:
		_active_scroll = null


func _update_cartridges_inner_scroll() -> void:
	if _cartridges_browser:
		_active_scroll = _cartridges_browser.get_active_scroll()
	else:
		_active_scroll = null



func _build() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_thumbs = MenuThumbBaker.new()
	_thumbs.name = "ThumbBaker"
	add_child(_thumbs)
	MenuTileStage.prepare_shared()
	# A picture landed: its tile is rebound the way one is when its art lands.
	_thumbs.baked.connect(func(rom_path: String) -> void:
		if rom_path.begins_with("token:"):
			_fill_spawn_tiles(rom_path.trim_prefix("token:"))
			return
		_art_landed_stems[rom_path.get_file().get_basename()] = true
		_queue_art_flush())
	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_spawn_tabs = tabs
	_spawn_tab_scrolls.clear()

	# Systems tab — drill-down browser, one title card per system (like Cores).
	# Opening a system lists its spawnable items (console model(s) + peripherals).
	_systems_browser = SystemGridBrowser.new()
	_systems_browser.name = "Systems"
	_systems_browser.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_systems_browser.empty_text = "No default cores set.\nGo to Cores ▸ Manager to configure systems."
	_systems_browser.allow_hiding = true
	_systems_browser.allow_compact = true
	_systems_browser.allow_grouping = true
	_systems_browser.set_detail_populator(_populate_systems_detail)
	# The hidden list and the compact switch both serve BOTH grids, so either one
	# changing has to repaint the other or the two disagree until you switch tabs
	# twice.
	_systems_browser.grid_prefs_changed.connect(func() -> void:
		if _cartridges_browser:
			_cartridges_browser.refresh()
	)
	_systems_browser.active_scroll_changed.connect(func(_s: ScrollContainer):
		_update_systems_inner_scroll()
	)
	tabs.add_child(_systems_browser)
	_spawn_tab_scrolls.append(null)  # index 0 handled via _update_systems_inner_scroll
	_populate_systems_tab()

	# Rebuild systems/cartridges lists whenever the user sets/changes a default
	default_core_changed.connect(func(sid: String, _cn: String): refresh_after_core_change(sid))

	# Cartridges tab — drill-down browser, one tile per system
	_cartridges_browser = SystemGridBrowser.new()
	_cartridges_browser.name = "Games"
	_cartridges_browser.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# These tiles stand for the media, not the machine, so show the cartridge.
	_cartridges_browser.use_content_art = true
	_cartridges_browser.empty_text = "No default cores set.\nGo to Cores ▸ Manager to configure systems."
	_cartridges_browser.allow_hiding = true
	_cartridges_browser.allow_compact = true
	_cartridges_browser.allow_grouping = true
	_cartridges_browser.set_detail_populator(_populate_cartridges_detail)
	_cartridges_browser.grid_prefs_changed.connect(func() -> void:
		if _systems_browser:
			_systems_browser.refresh()
	)
	_cartridges_browser.active_scroll_changed.connect(func(_s: ScrollContainer):
		_update_cartridges_inner_scroll()
		# Back at the systems: the kept tiles hold no game's art while no page shows them.
		if _cartridges_browser.current_systemid().is_empty():
			_drop_rows_job()
		if _game_tiles != null and _cartridges_browser.current_systemid().is_empty():
			_game_tiles.page_left()
			_release_covers("back at the systems")
			_covers_held_for = ""
	)
	tabs.add_child(_cartridges_browser)
	_build_global_search_bar()
	# Its own browser owns the scroll, so this slot stays empty — see
	# _update_spawn_active_scroll.
	_spawn_tab_scrolls.append(null)
	_populate_cartridges_tab()

	_add_tv_spawn_tab(tabs)
	Mods.mods_applied.connect(_on_mods_applied)

	# Books tab — lists PDFs from the books root directory
	var books_tab := VBoxContainer.new()
	books_tab.name = "Books"
	books_tab.add_theme_constant_override("separation", int(MenuTheme.metric(&"gap")))
	tabs.add_child(books_tab)
	_books_head = VBoxContainer.new()
	_books_head.name = "Head"
	_books_head.add_theme_constant_override("separation", int(MenuTheme.metric(&"gap")))
	books_tab.add_child(_books_head)
	var books_scroll := ScrollContainer.new()
	books_scroll.name = "List"
	books_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	books_tab.add_child(books_scroll)
	_spawn_tab_scrolls.append(books_scroll)
	MenuStyle.fat_vscroll_bar(books_scroll)
	_books_vbox = VBoxContainer.new()
	_books_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_books_vbox.add_theme_constant_override("separation", 10)
	books_scroll.add_child(_books_vbox)
	_populate_books_tab()

	# Videos tab — lists video files from the videos root directory
	var videos_scroll := ScrollContainer.new()
	videos_scroll.name = "Videos"
	tabs.add_child(videos_scroll)
	_spawn_tab_scrolls.append(videos_scroll)
	MenuStyle.fat_vscroll_bar(videos_scroll)
	_videos_vbox = VBoxContainer.new()
	_videos_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_videos_vbox.add_theme_constant_override("separation", 10)
	videos_scroll.add_child(_videos_vbox)
	_populate_videos_tab()

	# DVDs tab — lists DVD images (VIDEO_TS folders / .iso / .img) from the dvd root
	var dvds_scroll := ScrollContainer.new()
	dvds_scroll.name = "DVDs"
	tabs.add_child(dvds_scroll)
	_spawn_tab_scrolls.append(dvds_scroll)
	MenuStyle.fat_vscroll_bar(dvds_scroll)
	_dvds_vbox = VBoxContainer.new()
	_dvds_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dvds_vbox.add_theme_constant_override("separation", 10)
	dvds_scroll.add_child(_dvds_vbox)
	_populate_dvds_tab()

	# CDs tab — lists music albums (folders of audio files / loose files) from the
	# music root; each spawns an AudioDisc for the CD player.
	var cds_scroll := ScrollContainer.new()
	cds_scroll.name = "CDs"
	tabs.add_child(cds_scroll)
	_spawn_tab_scrolls.append(cds_scroll)
	MenuStyle.fat_vscroll_bar(cds_scroll)
	_cds_vbox = VBoxContainer.new()
	_cds_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cds_vbox.add_theme_constant_override("separation", 10)
	cds_scroll.add_child(_cds_vbox)
	_populate_cds_tab()

	# Tapes tab — same music library, each spawns an AudioCassette for the deck.
	var tapes_scroll := ScrollContainer.new()
	tapes_scroll.name = "Tapes"
	tabs.add_child(tapes_scroll)
	_spawn_tab_scrolls.append(tapes_scroll)
	MenuStyle.fat_vscroll_bar(tapes_scroll)
	_tapes_vbox = VBoxContainer.new()
	_tapes_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tapes_vbox.add_theme_constant_override("separation", 10)
	tapes_scroll.add_child(_tapes_vbox)
	_populate_tapes_tab()

	# Records tab — the same music library again, each row spawning a VinylRecord
	# for the turntable.
	var records_scroll := ScrollContainer.new()
	records_scroll.name = "Records"
	tabs.add_child(records_scroll)
	_spawn_tab_scrolls.append(records_scroll)
	MenuStyle.fat_vscroll_bar(records_scroll)
	_records_vbox = VBoxContainer.new()
	_records_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_records_vbox.add_theme_constant_override("separation", 10)
	records_scroll.add_child(_records_vbox)
	_populate_records_tab()

	# Posters tab — lists images from the posters root directory
	var posters_scroll := ScrollContainer.new()
	posters_scroll.name = "Posters"
	tabs.add_child(posters_scroll)
	_spawn_tab_scrolls.append(posters_scroll)
	MenuStyle.fat_vscroll_bar(posters_scroll)
	_posters_vbox = VBoxContainer.new()
	_posters_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_posters_vbox.add_theme_constant_override("separation", 10)
	posters_scroll.add_child(_posters_vbox)
	_populate_posters_tab()

	# Furniture, Electronics and the catch-all Objects: each tab's shipped rows, then every
	# prop a mod registered for it with a menu label, all SpawnCatalog's, as a console
	# card's rows are (items_for).
	for key: String in SpawnCatalog.SPAWN_TABS:
		if key == "objects":
			# And every case, empty, when OPTIONS > General says so: rebuilt as that is switched.
			_objects_vbox = _add_spawn_tab(tabs, str(SpawnCatalog.SPAWN_TABS[key]), _object_items())
			if not AppPrefs.cases_in_objects_changed.is_connected(_on_cases_in_objects_changed):
				AppPrefs.cases_in_objects_changed.connect(_on_cases_in_objects_changed)
			continue
		_add_spawn_tab(tabs, str(SpawnCatalog.SPAWN_TABS[key]), SpawnCatalog.tab_rows(key))

	# Mains leads, on their own tab rather than lost among the A/V ones. What
	# picks one is the shape of the socket on the back of the machine, not what
	# the machine is for, and a player hunting the right plug should not have to
	# read past the record player to find it.
	_power_vbox = _add_spawn_tab(tabs, "Power", _power_items())

	# Rebuilt at runtime, unlike the other const tabs: its tail is one row per
	# physical gamepad currently connected, which nothing knows at build time.
	_controllers_vbox = _add_spawn_tab(tabs, "Controllers", [])
	_populate_controllers_tab()
	# A pad plugged in or unplugged changes the list while the menu is open.
	Input.joy_connection_changed.connect(
		func(_device: int, _connected: bool) -> void: _populate_controllers_tab())

	# Refresh on tab switch — picks up files added to disk since last open
	# Also update _active_scroll to the current tab's ScrollContainer
	# Dispatched on the tab's title, not its index. These were index compares, and
	# reordering two tabs then meant finding every hardcoded position — four of
	# them, spread over three functions — with nothing to catch a miss but the
	# wrong list quietly refreshing.
	tabs.tab_changed.connect(func(idx: int):
		match tabs.get_tab_title(idx):
			"Systems": _populate_systems_tab()
			"Games": _populate_cartridges_tab()
			"Books": _populate_books_tab()
			"Videos": _populate_videos_tab()
			"DVDs": _populate_dvds_tab()
			"CDs": _populate_cds_tab()
			"Tapes": _populate_tapes_tab()
			"Records": _populate_records_tab()
			"Posters": _populate_posters_tab()
		_update_spawn_active_scroll(idx)
	)

	# The strip and the TabContainer come back in one VBox; it fills this view,
	# which is anchored over the whole content area.
	# A mod may add a tab of its own here (ModApi.register_menu_page).
	MenuPageCatalog.add_tabs("spawn", tabs, null)
	var wrapped := TabStrip.wrap(tabs, TAB_GROUPS)
	wrapped.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(wrapped)


func _clear_vbox(vbox: VBoxContainer) -> void:
	for child in vbox.get_children():
		child.queue_free()
	vbox.add_child(MenuStyle.spacer(10))


## A system gained (or changed) its default core, so both grids keyed off
## CoreDefaults have a tile to add or relabel. The one entry point for that,
## called from this view's own default_core_changed AND by SpawnMenu when the
## Cores view reports a download — the two grids must never refresh
## independently again, which is how Cartridges came to update while Systems
## silently did not.
##
## Owed rather than run: a core that serves several systems reports each one in
## the same frame, and the grids need rebuilding once.
func refresh_after_core_change(systemid: String = "") -> void:
	if systemid.is_empty():
		_owe_detail = true
	else:
		_owe_core_sids[systemid] = true
	_owe(true, true, false)


func _owe(systems: bool, cartridges: bool, romm_rows: bool) -> void:
	_owe_systems = _owe_systems or systems
	_owe_cartridges = _owe_cartridges or cartridges
	_owe_romm_rows = _owe_romm_rows or romm_rows
	if _can_pay() and not _owed_flush_queued:
		_owed_flush_queued = true
		_flush_owed.call_deferred()


## Out in the world AND the tab on screen. A core finishes installing while the
## player is on the CORES tab, and this view's two grids and open page are ~90 ms
## of a desktop frame that nobody could see.
func _can_pay() -> bool:
	return _menu_shown and is_visible_in_tree()


## Switching back to this tab settles what it owes before it is drawn.
func _on_visibility_changed() -> void:
	if _can_pay():
		_flush_owed()
		_refresh_media_sides()


func _flush_owed() -> void:
	_owed_flush_queued = false
	if not _can_pay():
		return
	var systems := _owe_systems
	var cartridges := _owe_cartridges
	var rows := _owe_romm_rows
	var shown_sid := _cartridges_browser.current_systemid() if _cartridges_browser != null else ""
	var detail := _owe_detail or _owe_core_sids.has(shown_sid)
	_owe_systems = false
	_owe_cartridges = false
	_owe_romm_rows = false
	_owe_detail = false
	_owe_core_sids.clear()
	if systems:
		_populate_systems_tab()
	if cartridges:
		_populate_cartridges_tab(detail)
	# Only for a page that is open: opening one builds its rows from scratch, so
	# a list nobody is looking at has nothing to catch up on. And a Cartridges
	# refresh that re-ran the open page has rebuilt its rows already.
	var open := _cartridges_browser != null and shown_sid == _romm_detail_systemid
	if rows and open and not (cartridges and detail):
		_rebuild_romm_rows()


## Rebuild the Systems home grid: one tile per system that has a default core.
## Spawnable items are listed lazily, only when a system tile is opened.
## Systemids that earn a tile from something other than a persisted default core.
##
## A tile normally exists because the Cores panel wrote a default for it, which
## for the e-Reader happens the moment mGBA is installed — it is one of mGBA's
## secondary_systemids. This is the safeguard for the case where it did not: a
## reader dump on the shelf is a machine the player owns, and it should have its
## shelf whether or not core_defaults happens to name it.
##
## Reads AdapterRoms' cached probe, so it is one directory scan per session at
## worst and nothing at all on a machine with no dump.
func _extra_systemids(seen: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for id: String in ["ereader"]:
		if seen.has(id):
			continue
		if not ExpansionCatalog.firmware_rom_path(id).is_empty():
			out.append(id)
			seen[id] = true
	# Figures (amiibo, Skylanders, Disney Infinity, Lego Dimensions) have no core of their own:
	# their shelves come with Cemu, whose GamePad and USB bases read them, or with a folder of
	# them already on disk.
	var installed := _installed_core_names()
	var have_cemu := "parallel_gx2" in installed or "cemu" in installed
	for fid: String in FigureShelves.SYSTEMIDS:
		var fdir := RomLibrary.rom_dir_for_system(fid)
		if not seen.has(fid) and (have_cemu
				or not (Array(DirAccess.get_files_at(fdir)) + Array(DirAccess.get_directories_at(fdir))).is_empty()):
			out.append(fid)
			seen[fid] = true
	# And every platform an INSTALLED core serves, for exactly the same reason.
	#
	# On a settled install this adds nothing: the Cores panel adopts a default the
	# first time it lists a core, so all_defaults() already names everything. What
	# it catches is a platform that appeared since that page was last opened —
	# `famicom` was one. fceumm had been installed here for months and only began
	# declaring famicom when the Famicom shipped, so the machine existed, its core
	# was present, and it had no tile at all until the player happened to visit
	# Cores. A platform you can play should not be waiting on a page visit.
	for core_name: String in _installed_core_names():
		var info: Dictionary = core_db.get_by_core_name(core_name) if core_db != null else {}
		if info.is_empty():
			continue
		for id: String in CoreInfoDatabase.systemids_of(info):
			# "unknown" is what a core with no systemid at all is filed under; it
			# names no machine and would open on an empty shelf.
			if id.is_empty() or id == "unknown" or seen.has(id):
				continue
			out.append(id)
			seen[id] = true
	return out


## The core_name of every library in the cores directory — the same sweep the
## Cores panel makes to build its own list, and the same cost.
func _installed_core_names() -> Array[String]:
	var names: Array[String] = []
	var dir := DirAccess.open(CoreDownloadManager.default_cores_dir())
	if dir == null:
		return names
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		var cn := "" if dir.current_is_dir() \
			else CoreDownloadManager.core_name_from_lib_filename(fname)
		if not cn.is_empty() and not (cn in names):
			names.append(cn)
		fname = dir.get_next()
	dir.list_dir_end()
	return names


## Every system the Systems tab has a tile for.
func _system_tab_ids() -> Array[String]:
	var seen: Dictionary = {}
	var ids: Array[String] = []
	for systemid: String in NOT_SYSTEM_TILES:
		seen[systemid] = true
	for systemid: String in core_defaults.all_defaults():
		if seen.has(systemid):
			continue
		ids.append(systemid)
		seen[systemid] = true
	ids.append_array(_extra_systemids(seen))
	var hardware: Array[String] = []
	for id in ids:
		# ScummVM's games run on the same PC, but it is looked for by its own name: a tile of its own, with the PC's card.
		var platform := id if id == "scummvm" else SystemIds.hardware_id(id)
		if not hardware.has(platform):
			hardware.append(platform)
	return hardware


func _populate_systems_tab() -> void:
	if not _systems_browser:
		return
	var systems: Array = []
	for systemid: String in _system_tab_ids():
		var sysname := core_db.get_systemname_for_id(systemid)
		var entry := {"systemid": systemid, "name": sysname}
		var n := _card_items(systemid).size()
		if n > 1:
			entry["badge"] = "%d items" % n
		systems.append(entry)
	_systems_browser.set_systems(systems)
	# If a system detail is open, re-run it so catalog changes appear. Detail
	# only: set_systems has just built the tiles, and refresh() built them again.
	_systems_browser.refresh_detail()


## Detail page for one system: each spawnable item — the console model(s) plus
## that system's controllers/peripherals. Tap to spawn; the menu stays open so
## several items can be spawned in a row.
## The sections of a system's page, in the order they are shown.
const SYSTEM_SECTIONS := ["Consoles", "Controllers and Accessories", "Motherboards", "Processors", "RAM", "Video Cards",
	"Sound Cards", "Drives", "Blank Floppies", "Memory", "Power", "Cables"]
## A PC part's section, by its kind (PcPartCatalog.KINDS).
const PC_PART_SECTIONS := {"board": "Motherboards", "cpu": "Processors", "ram": "RAM", "video": "Video Cards",
	"voodoo": "Video Cards", "sound": "Sound Cards", "cd": "Drives", "floppy35": "Drives", "floppy525": "Drives", "hdd": "Drives"}
## The in-line signal adapters a system's page lists under Cables (_system_section).
const SIGNAL_ADAPTERS := [Connectors.PHONO_FROM_SVIDEO, Connectors.SVIDEO_FROM_PHONO, "trs_rca_adapter",
	"scart_adapter", "f_to_iec_adapter"]
## The PocketStation's row: a PlayStation memory card that is also a handheld, so a
## card row (_on_system_memcard_pressed): pressed, the shelf of the console's cards,
## each brought in IN a PocketStation ("pocketstation:<card_id>"); a new one with
## no card on the shelf.
const POCKETSTATION_TOKEN := "pocketstation"
const POCKETSTATION_CARD := "pocketstation:"
## Its cards are the PlayStation's own (PocketStation extends MemoryCard).
const POCKETSTATION_FAMILY := "playstation"


## Which of SYSTEM_SECTIONS a row of a system's page belongs under.
static func _system_section(item: Dictionary, token: String, is_card: bool) -> String:
	var parsed := SpawnCatalog.parse_token(token)
	var kind: int = parsed["kind"]
	if kind == SpawnCatalog.TokenKind.PC_PART:
		return PC_PART_SECTIONS.get(PcPartCatalog.kind_of(str(parsed["part_id"])), "Controllers and Accessories")
	if kind == SpawnCatalog.TokenKind.PC_BLANK_FLOPPY:
		return "Blank Floppies"
	# A prebuilt PC is a machine like the tower it is built in.
	if kind == SpawnCatalog.TokenKind.MODEL or kind == SpawnCatalog.TokenKind.PC_PRESET:
		return "Consoles"
	if is_card or kind == SpawnCatalog.TokenKind.MEMCARD or kind == SpawnCatalog.TokenKind.BLANK_MEMCARD \
			or token == POCKETSTATION_TOKEN:
		return "Memory"
	if item.has("power_row") or kind == SpawnCatalog.TokenKind.POWER_BRICK \
			or kind == SpawnCatalog.TokenKind.EXTENSION_CABLE:
		return "Power"
	var text := ("%s %s" % [item.get("label", ""), token]).to_lower()
	for word: String in ["power cord", "ac adapter", "power supply"]:
		if text.contains(word):
			return "Power"
	for word: String in ["cable", "cord", "lead", "rf switch", "rf adapter"]:
		if text.contains(word):
			return "Cables"
	# Signal adapters are in-line pieces of a lead (S-Video <-> phono, 3.5 mm to phono, SCART,
	# F to Belling-Lee), not accessories; "adapter" alone would also catch a Broadband or a
	# 4 Player Adapter, so they go by token.
	if token in SIGNAL_ADAPTERS:
		return "Cables"
	# A mod's lead whose name says none of that (the Xbox's Advanced and High Definition
	# AV Packs): what its scene is decides (ConnectorScan), not its name.
	var spawn := str(item.get("spawn", ""))
	if spawn.begins_with("mod:"):
		var scene := ScenePersistence.mod_object_scene(spawn.substr(4))
		if not scene.is_empty() and ConnectorScan.of_scene(scene)["role"] == ConnectorScan.ROLE_LEAD:
			return "Cables"
	return "Controllers and Accessories"


func _populate_systems_detail(systemid: String, vbox: VBoxContainer) -> void:
	vbox.add_child(MenuStyle.spacer(4))
	var as_tiles := MenuTheme.flag(&"spawn_tiles")
	# [section, button], in the catalog's order.
	var rows: Array = []
	# Made a few a frame on a Quest too (see below): making a row is its button,
	# its overrides, its hold and its signals, and a card of 11 made at once was
	# 8 ms of the frame the page opened in.
	_populate_gen += 1
	var gen := _populate_gen
	var budget_us := 1500 if MenuThumbBaker._on_quest() and not LoadingOverlay.is_active() else 1000000
	var began := Time.get_ticks_usec()
	for item: Dictionary in _card_items(systemid):
		if Time.get_ticks_usec() - began > budget_us:
			await get_tree().process_frame
			began = Time.get_ticks_usec()
			if gen != _populate_gen or not is_instance_valid(vbox) or not vbox.is_inside_tree():
				for left: Array in rows:
					(left[1] as Node).queue_free()
				return
		var btn := Button.new()
		btn.text = "  +  " + str(item.get("label", "Console"))
		btn.set_meta(META_TILE_TITLE, str(item.get("label", "Console")))
		# Only set where a card has more than one console to choose between.
		if bool(item.get("default", false)):
			btn.text += "      default"
			btn.set_meta(META_TILE_BADGE, "default")
		btn.custom_minimum_size = Vector2(0, 80)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_font_size_override("font_size", 26)
		var token := SpawnCatalog.spawn_token(systemid, item)
		# A shelf is only offered for a console that actually takes cards — one
		# with no card_family gets the plain row, because browsing another
		# console's cards from it would be a lie about what it can hold.
		var card_fmt := CardFormats.for_system(systemid)
		# The N64's Controller Pak gets the same shelf. for_system cannot find it:
		# it plugs into a CONTROLLER, so nintendo_64 declares no card_family on
		# purpose — that field drives the console's own slots and would divert the
		# cartridge save. Resolved by family instead.
		if token == "controller_pak":
			card_fmt = CardFormats.for_family(ControllerPak.FAMILY)
		# And the Dreamcast's VMU, for exactly the same reason.
		elif token == "vmu":
			card_fmt = CardFormats.for_family(VmuCard.FAMILY)
		# And the Xbox's Memory Unit, which goes in a controller as well.
		elif token == "xbox_mu":
			card_fmt = CardFormats.for_family(XboxMuCard.FAMILY)
		# And a cartridge that is memory -- the Sega CD's Backup RAM Cartridge --
		# resolved from the unit its row names.
		var cart_memory := memory_cart_family(token)
		if not cart_memory.is_empty():
			card_fmt = CardFormats.for_family(cart_memory)
		var is_card := (token.ends_with("memory_card") or token == "controller_pak"
				or token == "vmu" or token == "xbox_mu"
				or not cart_memory.is_empty()) and card_fmt != null
		btn.set_meta(META_SPAWN_TOKEN, token)
		if is_card:
			# Pictured as THIS console's card. Every console's row is the one
			# token "memory_card", each spawning its own family's, and a picture
			# made from the token alone was a PlayStation card on the GameCube's
			# page. This is the token a press of the row spawns a new card with.
			btn.set_meta(META_SPAWN_TOKEN, "%s_memory_card" % card_fmt.id())
			# This row does one of two different things, so it says which. With
			# cards saved it opens the shelf and drops the +, because every other
			# + on this page puts something in the room on the first press.
			var cards := MemoryCardBrowser.card_count(card_fmt.id())
			if cards > 0:
				btn.text = "     %s      %d card%s" \
					% [str(item.get("label", "Memory Card")), cards, "" if cards == 1 else "s"]
				btn.set_meta(META_TILE_BADGE, "%d card%s" % [cards, "" if cards == 1 else "s"])
			var card_colors: Array = item.get("variants", [])
			if card_colors.is_empty():
				btn.pressed.connect(
					_on_system_memcard_pressed.bind(systemid, card_fmt.id(), vbox))
			else:
				# A card that comes in colors (a mod offered them on this card's row).
				# Pressed, it does what a card row does, a new card in the row's
				# default color; held, it asks which color for a new card.
				var family := card_fmt.id()
				var card_hold := HoldPress.attach(btn)
				card_hold.clicked.connect(func() -> void:
					_on_system_memcard_pressed(systemid, family, vbox,
						_row_default(_default_key(systemid, token), card_colors)))
				card_hold.held.connect(
					_show_model_spawn_options.bind(systemid, item, "%s_memory_card" % family))
				_mark_holdable(btn, _default_key(systemid, token), card_colors,
					func(v: String) -> String: return _in_color("%s_memory_card" % family, v))
		elif token == POCKETSTATION_TOKEN:
			var pocket_family := POCKETSTATION_FAMILY
			var held_cards := MemoryCardBrowser.card_count(pocket_family)
			if held_cards > 0:
				btn.text = "     %s      %d card%s" % [str(item.get("label", "PocketStation")), held_cards,
					"" if held_cards == 1 else "s"]
				btn.set_meta(META_TILE_BADGE, "%d card%s" % [held_cards, "" if held_cards == 1 else "s"])
			btn.pressed.connect(_on_system_memcard_pressed.bind(systemid, pocket_family, vbox, "",
				POCKETSTATION_TOKEN))
		elif item.has("power_row"):
			# An AC adapter or a power cord: one model per outlet region, as on the
			# Power tab (PowerSpawnRows).
			_wire_power_row(btn, item["power_row"] as Dictionary)
		elif not (item.get("variants", []) as Array).is_empty():
			# A console that comes in several colors. Pressed, it spawns as its
			# row has it; held for a second, it asks which, as a ROM's row asks
			# for a cartridge's shell.
			# Pressed, it spawns the color its held panel made its default.
			var colors: Array = item.get("variants", [])
			var hold := HoldPress.attach(btn)
			hold.clicked.connect(func() -> void:
				spawn_requested.emit(SpawnCatalog.spawn_token(systemid, item,
					_row_default(_default_key(systemid, token), colors))))
			hold.held.connect(_show_model_spawn_options.bind(systemid, item))
			_mark_holdable(btn, _default_key(systemid, token), colors,
				func(v: String) -> String: return SpawnCatalog.spawn_token(systemid, item, v))
		else:
			btn.pressed.connect(spawn_requested.emit.bind(SpawnCatalog.press_token(item) if item.has("input") else token))
		if is_coin_token(token):
			_add_stack_buttons(btn, systemid, item, token)
		# Good news, green, on top of the tile: what a press will do for the player
		# (a R.O.B. set goes straight onto the robot standing near: RobSets.spawn).
		# It can change while the page stands (a robot spawned, carried off or
		# deleted, the player walking up to one), so such a row is kept and asked
		# again while the menu is out (_refresh_good_notes).
		if ROB_SET_TOKENS.has(token):
			btn.set_meta(META_TILE_GOOD_CAN, true)
			_good_note_btns.append(btn)
			_ensure_good_note_timer()
		_set_good_note(btn, _good_note(token), as_tiles)
		# A unit whose firmware is not installed still spawns; the row says what
		# power-on will ask for, small and red under its name.
		var missing := str(item.get("missing", ""))
		if not missing.is_empty() and as_tiles:
			btn.set_meta(META_TILE_NOTE, missing)
		elif not missing.is_empty():
			btn.custom_minimum_size.y = 100
			# A second, empty line lifts the name clear of the note.
			btn.text += "\n"
			var note := Label.new()
			note.text = missing
			note.add_theme_font_size_override("font_size", 17)
			note.add_theme_color_override("font_color", MenuIcons.TINT_DELETE)
			note.mouse_filter = Control.MOUSE_FILTER_IGNORE
			note.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			note.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
			note.offset_left = 62
			note.offset_right = -16
			note.offset_top = -34
			note.offset_bottom = -8
			btn.add_child(note)
		rows.append([_system_section(item, token, is_card), btn])
	if not as_tiles:
		for row: Array in rows:
			vbox.add_child(row[1])
		vbox.add_child(MenuStyle.spacer(8))
		_filled_gen = gen
		return
	# A shelf of each kind of thing, each a run of tiles under its heading. On a
	# Quest a few rows a frame: each row entering the menu runs every node_added
	# listener for each of its nodes, and a card of 11 put in at once was the one
	# late frame in opening a system's page (5 ms). Rows are hidden until they are
	# tiles (_tile_rows_later), so it fills in as it is made tiles.
	vbox.set_meta(&"tiles_begin", true)
	began = Time.get_ticks_usec()
	for section: String in SYSTEM_SECTIONS:
		var first := true
		for row: Array in rows:
			if str(row[0]) != section:
				continue
			if Time.get_ticks_usec() - began > budget_us:
				_queue_tile_rows(vbox)
				await get_tree().process_frame
				began = Time.get_ticks_usec()
				if gen != _populate_gen or not is_instance_valid(vbox) or not vbox.is_inside_tree():
					# Opened again, or closed, meanwhile: what was not put in is let go.
					for left: Array in rows:
						var b := left[1] as Node
						if is_instance_valid(b) and not b.is_inside_tree():
							b.queue_free()
					return
			if first:
				var heading := Label.new()
				heading.theme_type_variation = &"GroupLabel"
				heading.text = section.to_upper()
				vbox.add_child(heading)
				first = false
			vbox.add_child(row[1])
	vbox.add_child(MenuStyle.spacer(8))
	_queue_tile_rows(vbox)
	_filled_gen = gen


## What a plain press of a row with colors spawns: the color its held panel made
## the default, while the row still lists it; otherwise the variant sold in the
## player's region (a Japanese player's Saturn, 32X or pad is the Japanese one);
## otherwise the row as it comes. The first color listed IS as it comes, so it
## reads as "". The answer is a concrete variant, and that is what the spawned
## object saves, so a region change later never re-dresses it.
static func _row_default(row_token: String, variants: Array) -> String:
	var id := AppPrefs.spawn_default(row_token)
	if not id.is_empty():
		for i in variants.size():
			if str((variants[i] as Dictionary).get("id", "")) == id:
				return "" if i == 0 else id
	return RegionalNames.variant_for_region(variants)


## What MAKE DEFAULT stores for the variant a spawn asks for (`""` for the first,
## the row as it comes): the first is kept by its id, not as "" -- erased, it read
## as "never chosen", and the player's region then won over their own pick.
static func _kept_default(variant: String, variants: Array) -> String:
	if variant.is_empty() and not variants.is_empty():
		return str((variants[0] as Dictionary).get("id", ""))
	return variant


## Where a row's default is kept: by card and row, since rows on different cards
## can share a token and still come in different colors (each console's
## "Memory Card" row spawns its own family's card).
static func _default_key(systemid: String, row_token: String) -> String:
	return "%s|%s" % [systemid, row_token]


## A token asking for `token`'s thing in `variant`, or `token` as it is.
static func _in_color(token: String, variant: String) -> String:
	return token if variant.is_empty() else "%s%s:%s" % [SpawnCatalog.AS, variant, token]


## The mark of a row that can be held: at its right end, a swatch of the color a
## plain press spawns, so a row with colors says so before it is held and says
## which one it will give.
##
## `token_of` gives the spawn token of a variant ("" for the row as it comes):
## with it the tile is PICTURED in the color a press gives, and can be turned to
## the next color where it stands (_turn_tile).
func _mark_holdable(btn: Button, row_token: String, variants: Array, token_of := Callable()) -> void:
	var id := _row_default(row_token, variants)
	var shown: Dictionary = variants[0]
	for variant: Dictionary in variants:
		if str(variant.get("id", "")) == id:
			shown = variant
	btn.set_meta(META_HOLD_VARIANTS, variants)
	btn.set_meta(META_HOLD_SHOWN, str(shown.get("id", "")))
	btn.set_meta(META_HOLD_KEY, row_token)
	if token_of.is_valid():
		btn.set_meta(META_HOLD_TOKEN_OF, token_of)
		btn.set_meta(META_SPAWN_TOKEN, str(token_of.call(id)))
	if btn.has_node("TileName"):
		# Already a tile: its colors are a strip in its corner.
		_lay_variant_strip(btn)
	else:
		btn.icon = _hold_icon(SystemModelRegistry.variant_color(shown))
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	btn.tooltip_text = _variant_tip(str(shown.get("label", "")), token_of.is_valid())


## What a row with colors says of itself: the one a press gives, and how to
## get another.
static func _variant_tip(label: String, turns: bool) -> String:
	if not turns:
		return "%s. Hold to choose another." % label
	return "%s. %s for the next, or hold to choose." % [label,
		"A / B" if MenuStyle.is_vr_mode() else "Q / E"]


## The colors a row comes in and the one a press gives, kept on its button
## for the tile it may become.
const META_HOLD_VARIANTS := &"hold_variants"
const META_HOLD_SHOWN := &"hold_shown"
## Where the row's default is kept (AppPrefs.spawn_default), and what gives a
## variant's spawn token.
const META_HOLD_KEY := &"hold_key"
const META_HOLD_TOKEN_OF := &"hold_token_of"

## The tile under the pointer, for a turn asked from the keyboard or a
## controller's buttons.
var _pointed_tile: Button = null


## Turn the tile being pointed at to its next (`dir` +1) or previous color.
## False when there is no such tile: the key or button is then not the menu's.
func turn_pointed_tile(dir: int) -> bool:
	if not is_instance_valid(_pointed_tile) or not _pointed_tile.is_visible_in_tree() \
			or _tiles_covered() or _on_options_card():
		return false
	return _turn_tile(_pointed_tile, dir)


## The next color of a tile, where it stands: it becomes what a press gives
## (the row's default, as MAKE DEFAULT on its held card makes it), the strip in
## its corner and its picture follow, and in its box the old one leaves through
## one wall as the new one comes in through the other.
func _turn_tile(btn: Button, dir: int) -> bool:
	var variants: Array = btn.get_meta(META_HOLD_VARIANTS, [])
	var token_of: Callable = btn.get_meta(META_HOLD_TOKEN_OF, Callable())
	var key := str(btn.get_meta(META_HOLD_KEY, ""))
	if variants.size() < 2 or not token_of.is_valid() or key.is_empty():
		return false
	var shown := str(btn.get_meta(META_HOLD_SHOWN, ""))
	var at := 0
	for i in variants.size():
		if str((variants[i] as Dictionary).get("id", "")) == shown:
			at = i
	var next := posmod(at + (1 if dir >= 0 else -1), variants.size())
	var variant: Dictionary = variants[next]
	var id := str(variant.get("id", ""))
	var label := str(variant.get("label", id))
	AppPrefs.set_spawn_default(key, id)
	btn.set_meta(META_HOLD_SHOWN, id)
	btn.tooltip_text = _variant_tip(label, true)
	if btn.has_node("TileName"):
		_lay_variant_strip(btn, 1 if dir >= 0 else -1)
		_say_on_tile(btn, label)
	var token := str(token_of.call("" if next == 0 else id))
	print("[Spawn] %s: turned to %s (%d of %d), now its default; token %s" % [
		key, label, next + 1, variants.size(), token])
	_retoken_tile(btn, token, 1 if dir >= 0 else -1)
	return true


## A tile says a word in place of its name for a moment (the color it was just
## turned to), then its name again.
func _say_on_tile(btn: Button, words: String) -> void:
	var name_lbl := btn.get_node_or_null("TileName") as Label
	if name_lbl == null:
		return
	if not btn.has_meta(&"tile_own_name"):
		btn.set_meta(&"tile_own_name", name_lbl.text)
	var turn := int(btn.get_meta(&"tile_said", 0)) + 1
	btn.set_meta(&"tile_said", turn)
	name_lbl.text = words
	name_lbl.add_theme_color_override("font_color", MenuTheme.color(&"accent").lightened(0.35))
	get_tree().create_timer(1.4).timeout.connect(func() -> void:
		if not is_instance_valid(btn) or not is_instance_valid(name_lbl) \
				or int(btn.get_meta(&"tile_said", 0)) != turn:
			return
		name_lbl.text = str(btn.get_meta(&"tile_own_name", name_lbl.text))
		name_lbl.add_theme_color_override("font_color", MenuStyle.COLOR_TITLE))


## A tile now stands for another token: its flat picture, and the thing in its box.
func _retoken_tile(btn: Button, token: String, dir: int) -> void:
	var old := str(btn.get_meta(META_SPAWN_TOKEN, ""))
	if token.is_empty() or token == old:
		return
	btn.set_meta(META_SPAWN_TOKEN, token)
	MenuThumbBaker.name_token(token, MenuThumbBaker.token_name(old))
	var art := btn.get_node_or_null("Art") as TextureRect
	if art == null or _thumbs == null:
		return
	if _spawn_tile_art.has(old):
		(_spawn_tile_art[old] as Array).erase(art)
	if not _spawn_tile_art.has(token):
		_spawn_tile_art[token] = []
	(_spawn_tile_art[token] as Array).append(art)
	# Ahead of everything else waiting to be built: this is the one being looked at.
	_thumbs.hurry(token)
	# The old picture stays until the new one has been made (_fill_spawn_tiles).
	var tex := _thumbs.get_or_request_token(token, _bake_shipped)
	if tex != null:
		art.texture = tex
	var stage := _spawn_stage_for(btn)
	if stage != null:
		stage.turn_to(btn, token, dir)


## A tile's colors: a small dark pill in its top right corner, the color a press
## gives large in its middle, the ones turning left and right give either side of
## it, and where it is in the ring ("3/35") when they do not all fit. `turned`
## (+1, -1) slides it the way a turn went.
func _lay_variant_strip(btn: Button, turned := 0) -> void:
	var old := btn.get_node_or_null("TileVariants")
	if old != null:
		btn.remove_child(old)
		old.queue_free()
	var variants: Array = btn.get_meta(META_HOLD_VARIANTS, [])
	if variants.size() < 2:
		return
	var shown_id := str(btn.get_meta(META_HOLD_SHOWN, ""))
	var at := 0
	for i in variants.size():
		if str((variants[i] as Dictionary).get("id", "")) == shown_id:
			at = i
	# A window on the ring of colors with the one a press gives in its middle: the
	# dots to its left are what turning left gives, to its right turning right
	# (_turn_tile, -1 and +1), as far as VARIANT_SIDE each way. It listed the shown
	# one first and then the rest from the top, which said nothing of either side.
	var side := mini(VARIANT_SIDE, (variants.size() - 1) / 2)
	var right := mini(VARIANT_SIDE, variants.size() - 1 - side)
	var pill := PanelContainer.new()
	pill.name = "TileVariants"
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.clip_contents = true
	var plate := MenuStyle.rounded(Color(0, 0, 0, 0.55), 11)
	plate.content_margin_left = 6
	plate.content_margin_right = 7
	plate.content_margin_top = 3
	plate.content_margin_bottom = 3
	pill.add_theme_stylebox_override("panel", plate)
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 5)
	pill.add_child(line)
	# The dots ride in a WINDOW that is not a container, so the row in it is ours
	# to slide (a container puts its children back where it wants them), and the
	# window clips: one more dot than shows stands past each edge, so a turn
	# brings the next color IN through the edge and takes the last one out.
	var step := float(VARIANT_SLOT + VARIANT_GAP)
	var shown := side + right + 1
	var window := Control.new()
	window.name = "Window"
	window.mouse_filter = Control.MOUSE_FILTER_IGNORE
	window.clip_contents = true
	window.custom_minimum_size = Vector2(shown * step - VARIANT_GAP, VARIANT_SLOT)
	window.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(window)
	var row := Control.new()
	row.name = "Dots"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# At rest the one extra dot on the left is just out of the window.
	row.position = Vector2(-step, 0.0)
	window.add_child(row)
	var dots: Array[TextureRect] = []
	for offset in range(-side - 1, right + 2):
		var variant: Dictionary = variants[posmod(at + offset, variants.size())]
		var dot := TextureRect.new()
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.texture = _hold_icon(SystemModelRegistry.variant_color(variant))
		dot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		dot.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		dot.size = Vector2(VARIANT_SLOT, VARIANT_SLOT)
		dot.position = Vector2((offset + side + 1) * step, 0.0)
		dot.pivot_offset = dot.size * 0.5
		# The one a press gives is the larger; the farther out, the fainter.
		dot.scale = Vector2.ONE * _variant_dot_scale(offset)
		dot.modulate.a = _variant_dot_alpha(offset)
		dot.set_meta(&"offset", offset)
		row.add_child(dot)
		dots.append(dot)
	if variants.size() > side + right + 1:
		var where := Label.new()
		where.mouse_filter = Control.MOUSE_FILTER_IGNORE
		where.text = "%d/%d" % [at + 1, variants.size()]
		where.add_theme_font_size_override("font_size", 12)
		where.add_theme_color_override("font_color", MenuTheme.color(&"text_soft"))
		where.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(where)
	pill.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	pill.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	pill.offset_right = -6
	pill.offset_top = 6
	btn.add_child(pill)
	if turned != 0:
		_slide_variant_strip(row, dots, turned)


## Each dot's slot and the gap after it, how many show either side of the middle
## one, and how long a turn takes (as the thing in the box takes, TURN_TIME).
const VARIANT_SIDE := 2
const VARIANT_SLOT := 16
const VARIANT_GAP := 3
const VARIANT_SLIDE_SEC := 0.24


## How large and how solid a dot is drawn `offset` places from the middle one.
static func _variant_dot_scale(offset: int) -> float:
	return 1.0 if offset == 0 else 0.75


static func _variant_dot_alpha(offset: int) -> float:
	return 1.0 if offset == 0 else (0.85 if absi(offset) == 1 else 0.55)


## The strip just turned `turned` (+1 to the next color, -1 to the one before):
## it starts as it stood (one slot the other way, the old middle still the large
## one) and slides into place, each dot growing or fading to what it now is.
func _slide_variant_strip(row: Control, dots: Array[TextureRect], turned: int) -> void:
	var step := float(VARIANT_SLOT + VARIANT_GAP)
	var rest_x := row.position.x
	row.position.x = rest_x + float(turned) * step
	var tween := row.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_parallel(true)
	tween.tween_property(row, "position:x", rest_x, VARIANT_SLIDE_SEC)
	for dot: TextureRect in dots:
		var offset := int(dot.get_meta(&"offset", 0))
		# Where this dot stood before the turn.
		var was := offset + turned
		dot.scale = Vector2.ONE * _variant_dot_scale(was)
		dot.modulate.a = _variant_dot_alpha(was)
		tween.tween_property(dot, "scale", Vector2.ONE * _variant_dot_scale(offset), VARIANT_SLIDE_SEC)
		tween.tween_property(dot, "modulate:a", _variant_dot_alpha(offset), VARIANT_SLIDE_SEC)


## Swatches drawn so far, by color: a page of rows asks for the same few.
static var _hold_icons: Dictionary = {}


## What every swatch has whatever its color, drawn once: the light ring with its
## eased edge and the clear corners round it, and where those lie (alpha 1 there,
## 0 over the disc the color fills).
static var _swatch_ring: Image = null
static var _swatch_ring_mask: Image = null
const SWATCH_SIZE := 34
const SWATCH_RING := Color(0.92, 0.94, 1.0)
const SWATCH_RING_WIDTH := 4.0


## A round swatch of `color` in a light ring, 34 px across, its edge eased.
##
## The color is a fill and the ring is laid over it, both by the engine: drawn a
## pixel at a time here (1,156 set_pixel calls a color) a swatch was about a
## millisecond, and a tile with a strip of colors shows seven, so the first tile
## with a strip took a whole frame by itself as a system's page filled (8-9 ms of
## its 14, DevTools/room/game_menu_probe --fill-time, 2026-12-05). The pixels are
## the same ones (menu_layout_tests swatch/).
static func _hold_icon(color: Color) -> Texture2D:
	var key := color.to_html()
	if _hold_icons.has(key):
		return _hold_icons[key]
	if _swatch_ring == null:
		_swatch_ring = Image.create(SWATCH_SIZE, SWATCH_SIZE, false, Image.FORMAT_RGBA8)
		_swatch_ring_mask = Image.create(SWATCH_SIZE, SWATCH_SIZE, false, Image.FORMAT_RGBA8)
		var mid := (SWATCH_SIZE - 1) * 0.5
		for y in SWATCH_SIZE:
			for x in SWATCH_SIZE:
				var d := Vector2(x - mid, y - mid).length()
				if d > mid - SWATCH_RING_WIDTH:
					_swatch_ring.set_pixel(x, y, Color(SWATCH_RING, clampf(mid + 0.5 - d, 0.0, 1.0)))
					_swatch_ring_mask.set_pixel(x, y, Color.WHITE)
	var img := Image.create(SWATCH_SIZE, SWATCH_SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(color, 1.0))
	img.blit_rect_mask(_swatch_ring, _swatch_ring_mask, Rect2i(0, 0, SWATCH_SIZE, SWATCH_SIZE), Vector2i.ZERO)
	var tex := ImageTexture.create_from_image(img)
	_hold_icons[key] = tex
	return tex


## The card family of a spawn token naming a unit that is only memory -- a Backup
## RAM Cartridge, with no bay of its own -- or "".
static func memory_cart_family(token: String) -> String:
	if not token.begins_with("expansion:"):
		return ""
	var id := token.substr("expansion:".length())
	if not ExpansionCatalog.has(id) or not ExpansionCatalog.media_of(id).is_empty():
		return ""
	return ExpansionCatalog.memory_of(id)


## A console's card shelf, opened from its own page. It takes that page over, so
## Back returns to the console you came from.
##
## Nothing saved yet means there is nothing to choose between, so the row keeps
## its plain behaviour and spawns a blank card.
##
## `variant` is the color a new blank card is spawned in (its row's default),
## "" for as it comes.
func _on_system_memcard_pressed(systemid: String, family: String,
		vbox: VBoxContainer, variant: String = "", device := "") -> void:
	var pocket := device == POCKETSTATION_TOKEN
	if not MemoryCardBrowser.has_cards(family):
		spawn_requested.emit(POCKETSTATION_TOKEN if pocket else _in_color("%s_memory_card" % family, variant))
		return
	_clear_children(vbox)
	var b := MemoryCardBrowser.new()
	b.family = family
	if pocket:
		b.card_token = func(_fam: String, card_id: String) -> String: return POCKETSTATION_CARD + card_id
		b.new_token = func(_fam: String) -> String: return POCKETSTATION_TOKEN
		b.new_noun = "PocketStation"
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_constant_override("separation", 10)
	# Deferred: both handlers tear down the browser that is emitting them.
	b.spawn_requested.connect(func(t: String) -> void:
		spawn_requested.emit(t)
		_restore_system_detail.call_deferred(systemid, vbox))
	b.closed.connect(func() -> void:
		_restore_system_detail.call_deferred(systemid, vbox))
	b.notice.connect(func(msg: String, seconds := 2.5) -> void:
		Activity.note(msg, ActivityLog.Tone.INFO, seconds))
	# One Back button for the whole trail: the shelf's pages announce themselves
	# to the console page's header rather than stacking a second one under it.
	b.page_changed.connect(func(title: String, on_back: Callable) -> void:
		if _systems_browser != null:
			_systems_browser.push_subpage(title, on_back))
	vbox.add_child(b)
	b.open()


func _restore_system_detail(systemid: String, vbox: VBoxContainer) -> void:
	if _systems_browser != null:
		_systems_browser.clear_subpage()
	_clear_children(vbox)
	_populate_systems_detail(systemid, vbox)


func _clear_children(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()


## Rebuild the Cartridges home grid: one tile per system that has a default core
## OR a mapped RomM platform. ROMs are scanned/synced lazily, only when a system
## tile is opened — a full library sync at launch would be minutes of transfer
## before the user could do anything.
func _populate_cartridges_tab(rerun_detail: bool = true) -> void:
	if not _cartridges_browser:
		return

	var seen: Dictionary = {}
	for systemid: String in NOT_CARTRIDGE_SYSTEMS:
		seen[systemid] = true
	var systems: Array = []
	for systemid: String in core_defaults.all_defaults():
		if seen.has(systemid):
			continue
		seen[systemid] = true
		systems.append({"systemid": systemid, "name": core_db.get_systemname_for_id(systemid)})

	for systemid: String in _extra_systemids(seen):
		systems.append({"systemid": systemid, "name": _system_label(systemid)})

	var romm_on := _romm_shown()
	if romm_on:
		for systemid: String in _romm_platforms:
			if not seen.has(systemid):
				systems.append({"systemid": systemid, "name": _system_label(systemid)})

	# Mark tiles backed by the server with the RomM isotipo and its ROM count.
	#
	# The server's own rom_count counts every row it holds, saves kept beside
	# their games included. Once a platform is synced its index knows what the
	# list will show, so that wins; the server count is the fallback for a
	# platform never synced, where a number that is too big still beats no
	# number at all.
	var mark: Texture2D = MenuIcons.romm_mark()
	for s: Dictionary in systems:
		var sid: String = s["systemid"]
		var remote := 0
		if romm_on and _romm_platforms.has(sid):
			remote = int((_romm_platforms[sid] as Dictionary).get("rom_count", 0))
		var shown := RommCatalog.shown_count(sid) if romm_on else -1
		if shown >= 0:
			remote = shown
		if remote > 0 and mark != null:
			s["badge_icon"] = mark
			s["badge_count"] = remote
			# What is already on this device, shown as the left half of the pair.
			#
			# From the cache manifest rather than the ROM folder: it is an
			# in-memory walk with no disk I/O, and this runs once per platform on
			# every repopulate — listing the folder would mean a synchronous
			# directory scan per tile, and it counts gamelist.json and other
			# sidecars that the detail list filters out again later.
			#
			# So the number means "downloaded from this server", not "files in the
			# folder": a ROM copied in by hand is not counted. That is the reading
			# the RomM mark above it promises.
			if romm_cache != null:
				s["badge_here"] = romm_cache.rom_ids_for_system(sid).size()
		elif int(_local_counts.get(sid, 0)) > 0:
			# No server count to pair with — RomM not set up, or this platform is
			# not on it — so the corner says what is on this device on its own.
			s["badge_local"] = int(_local_counts[sid])

	# Systems not counted yet are counted off the frame; the tiles redraw when
	# the numbers land.
	var uncounted: Array[String] = []
	for s: Dictionary in systems:
		if not _local_counts.has(str(s["systemid"])):
			uncounted.append(str(s["systemid"]))
	_request_local_counts(uncounted)

	# One directory scan, shared by both passes.
	var by_system := FirmwareRequirements.installed_cores_by_system()
	_mark_systems_without_a_core(systems, by_system)
	_mark_netplay_systems(systems, by_system)

	# Each tile also answers to its folder names and RomM slugs ("gba"), and the
	# global search covers the same list.
	_gs_systems.clear()
	for s: Dictionary in systems:
		var sid: String = s["systemid"]
		s["aliases"] = GameSearch.system_aliases(sid, _romm_platforms.get(sid, {}))
		_gs_systems.append({"systemid": sid, "name": str(s["name"])})

	_cartridges_browser.set_systems(systems)
	# If a system detail is open, re-run it so newly-added ROMs appear. Detail
	# only: set_systems has just rebuilt the tiles, and refresh() would build all
	# 68 of them again for nothing. Not when the caller knows the page is
	# unaffected (_flush_owed).
	if rerun_detail:
		_cartridges_browser.refresh_detail()

	# Pull the largest synced platforms' sidecars into the file cache while the
	# user is still looking at the grid. Opening one is disk-bound the first
	# time — 25-37 ms on desktop, considerably worse on Quest storage — and this
	# spends that on a worker thread before the tap rather than during it.
	_prewarm_top_platforms(systems)


## Purple a platform you cannot actually play yet, the same plate the Cores tab's
## Download grid uses for a system with nothing installed. The two grids answer
## the same question from opposite ends — one lists what you could install, the
## other what you could load — so a platform that is purple in one and plain in
## the other would be reading the same library two different ways.
##
## A platform counts as covered when any installed core is filed under it, or when
## the core it would actually boot is installed. Both, because a core often serves
## a platform it is not filed under: the default is what a cartridge here launches.
func _mark_systems_without_a_core(systems: Array, by_system: Dictionary) -> void:
	var installed_names: Dictionary = {}
	for sid: String in by_system:
		for e: Dictionary in (by_system[sid] as Array):
			installed_names[str(e.get("core_name", ""))] = true

	for s: Dictionary in systems:
		var sid: String = str(s.get("systemid", ""))
		var covered: bool = by_system.has(sid) and not (by_system[sid] as Array).is_empty()
		if not covered and core_defaults != null:
			var dflt := core_defaults.get_default_core(sid)
			covered = not dflt.is_empty() and installed_names.has(dflt)
		s["alt_tile"] = not covered


## The netplay mark, in the tile's top-right corner: an installed core for this
## system is vetted for online play, tinted by the strongest strategy any of them
## offers. Takes the installed map rather than fetching it, so the directory scan
## behind it runs once for the whole grid instead of once per tile.
##
## Installed, not merely known: the mark says what this device can do now, which
## is the question a cartridge tile is answering.
##
## by_system files a core under its primary systemid only, so the platforms it
## serves through `secondary_systemids` are walked here too -- the Sufami Turbo
## runs on snes9x, filed under `snes`, and would otherwise never show the mark.
func _mark_netplay_systems(systems: Array, by_system: Dictionary) -> void:
	var db := CoreInfoDatabase.shared()
	var cores_by_sid: Dictionary = {}
	for key: String in by_system:
		for e: Dictionary in (by_system[key] as Array):
			var cn := str(e.get("core_name", ""))
			var sids: Array[String] = CoreInfoDatabase.systemids_of(db.get_by_core_name(cn))
			if key not in sids:
				sids.append(key)
			for sid: String in sids:
				if not cores_by_sid.has(sid):
					cores_by_sid[sid] = []
				(cores_by_sid[sid] as Array).append(cn)
	for s: Dictionary in systems:
		var sid: String = str(s.get("systemid", ""))
		var best := -1
		for cn: String in (cores_by_sid.get(sid, []) as Array):
			var strategy := NetplayCores.listed_strategy(cn)
			if strategy < 0:
				continue
			if best < 0 or NetplayCores.STRATEGY_ORDER.find(strategy) \
					< NetplayCores.STRATEGY_ORDER.find(best):
				best = strategy
		if best < 0:
			continue
		s["corner_glyph"] = String.chr(MenuIcons.NETPLAY)
		s["corner_glyph_color"] = MenuIcons.netplay_tint(best)
		s["corner_glyph_tip"] = "Online play: %s" % NetplaySession.strategy_str(best).capitalize()



## One /api/platforms call, cached. Local systems are already on screen by the
## time this returns — server platforms just merge in.
func romm_fetch_platforms() -> void:
	if romm_config == null or not romm_config.is_configured():
		return
	romm_client.platforms(func(ok: bool, platforms: Array) -> void:
		if not ok:
			return
		var part := RommPlatforms.partition(platforms, romm_config.platform_overrides)
		var collapsed := RommPlatforms.collapse_by_systemid(part["mapped"])
		_romm_platforms = collapsed["platforms"]
		# Shadowed platforms ride the unmapped channel: both are platforms with
		# ROMs that the grid will not show, and both are fixed by the same
		# platform_overrides entry.
		_romm_unmapped = part["unmapped"]
		_romm_unmapped.append_array(collapsed["shadowed"])

		# Only announce when the set actually changes. Most unmapped platforms
		# stay unmapped forever (no systemid or 3D model exists for them), so
		# re-reporting the same list on every menu open is pure noise.
		# Worded "not shown" from here down: the list also carries platforms that
		# mapped fine and then lost their systemid to a bigger library, and
		# calling those unmapped sends you hunting for a mapping that exists.
		var signature := ""
		for p: Dictionary in _romm_unmapped:
			signature += str(p.get("slug", "")) + ","
		if not _romm_unmapped.is_empty() and signature != _romm_unmapped_announced:
			Activity.note("%d RomM platform%s not shown — see OPTIONS"
				% [_romm_unmapped.size(), "" if _romm_unmapped.size() == 1 else "s"], ActivityLog.Tone.WARN, 4.0, "romm:map")
		_romm_unmapped_announced = signature

		# Rebuilding the tab means re-deriving every tile. The platform set
		# almost never changes between launches — it is already persisted and
		# used to draw the grid at startup — so only rebuild when it actually
		# moved. This ran on the same frame as a 70 KB JSON parse, which is
		# what made opening the menu hitch.
		var changed := _romm_platforms.size() != romm_config.cached_platforms.size()
		if not changed:
			for sid: String in _romm_platforms:
				if not romm_config.cached_platforms.has(sid):
					changed = true
					break
				var was: Dictionary = romm_config.cached_platforms[sid]
				if int(was.get("rom_count", -1)) != int((_romm_platforms[sid] as Dictionary).get("rom_count", -2)):
					changed = true
					break

		if changed:
			romm_config.cached_platforms = _romm_platforms.duplicate()
			romm_config.save_config()
			_populate_cartridges_tab()
		romm_state_changed.emit()
	)


## The simple-mode toggle on an arcade system's games toolbar, and on a NAOMI page the candy cabinet its games go in.
func _add_simple_mode_controls(toolbar: Control, systemid: String) -> void:
	var simple_btn := Button.new()
	simple_btn.toggle_mode = true
	simple_btn.set_pressed_no_signal(AppPrefs.arcade_simple)
	simple_btn.text = String.chr(MenuIcons.GAMEPAD)
	simple_btn.add_theme_font_override("font", MenuIcons.symbols())
	simple_btn.add_theme_font_size_override("font_size", 24)
	simple_btn.custom_minimum_size = Vector2(64, 52)
	simple_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	if NetworkManager.is_client():
		simple_btn.disabled = true
		simple_btn.tooltip_text = "Simple mode works when you host: a guest's spawns are made by the host"
	else:
		simple_btn.tooltip_text = "On: pressing a game spawns it in its cabinet, put together and ready to plug in.\nOff: the game's board, to put in a cabinet yourself."
	toolbar.add_child(simple_btn)
	var cabinets := CabinetAssembly.naomi_cabinets() if NaomiGdRom.NAOMI_SYSTEMS.has(SystemIds.canonical(systemid)) else []
	var cab_drop: VRDropdown = null
	if cabinets.size() > 1:
		var current := AppPrefs.naomi_simple_cabinet
		if not cabinets.any(func(r: Array) -> bool: return str(r[1]) == current):
			current = str(cabinets[0][1])
		cab_drop = VRDropdown.create("", cabinets, current, 1, Vector2(240, 52), 18)
		cab_drop.size_flags_horizontal = Control.SIZE_SHRINK_END
		cab_drop.float_panel = true
		cab_drop.tooltip_text = "The cabinet a NAOMI game spawns in"
		cab_drop.visible = AppPrefs.arcade_simple
		cab_drop.item_selected.connect(func(id: Variant) -> void:
			AppPrefs.naomi_simple_cabinet = str(id)
			AppPrefs.save_prefs()
			print("[Menu] simple mode: NAOMI games spawn in %s" % str(id)))
		toolbar.add_child(cab_drop)
	simple_btn.toggled.connect(func(on: bool) -> void:
		AppPrefs.arcade_simple = on
		AppPrefs.save_prefs()
		print("[Menu] simple mode %s: a game spawns %s" % ["on" if on else "off", "in its cabinet" if on else "as its board"])
		if is_instance_valid(cab_drop):
			cab_drop.visible = on
		if is_instance_valid(_romm_list):
			_romm_list.rebind_visible())


## Detail page for one system: local ROMs and the RomM library, merged.
##
## Local files render immediately; the server list appears when its index is
## ready (syncing that platform in the background if it has never been synced).
## The rows go into a VirtualRowList, so a 100k-entry platform costs the same as
## a 12-entry one.
func _populate_cartridges_detail(systemid: String, vbox: VBoxContainer) -> void:
	if systemid == GameSearch.PAGE_ID:
		_populate_global_search(vbox)
		return
	RomLibrary.ensure_rom_dir(systemid)
	# A rebuild of the page you are already on is not a fresh open: clearing the
	# search here is what threw you back to row one of the whole library after
	# accepting a scrape, because the 12 rows you were looking at were a filtered
	# view and the restored scroll offset then indexed into all 2744.
	var keep_filters := _cartridges_browser.is_refreshing() and systemid == _romm_detail_systemid
	_romm_detail_systemid = systemid
	# A refresh keeps the rows it has until the new ones land, or its place in the list is lost.
	if not keep_filters:
		_romm_rows = []
		_romm_filter = ""
	# Opening a platform must see the disk as it is now, not as it was.
	_invalidate_local_scan(systemid)

	# Collect all supported extensions for this system across all its cores.
	#
	# Through CoreInfoDatabase rather than by walking get_by_systemid here: a
	# SECONDARY platform is indexed under its parent core's entry, whose own
	# extension list is the parent's. Walking it gave the e-Reader mGBA's
	# gba|gbc|gb, none of which a dotcode strip is, so every one of the 3217
	# cards on disk was filtered out of its own page and the platform looked
	# empty. extensions_for_systemid adds the secondary extensions the .info
	# declared, which is where "raw" lives.
	_romm_detail_exts = CoreInfoDatabase.extensions_for_systemid(systemid)

	# Search and filters live in the browser's pinned toolbar, not in the scroll
	# area — they must stay reachable however far down the list you are.
	var toolbar := _cartridges_browser.detail_toolbar()
	toolbar.visible = true

	# Local filter over the cached names: instant at 100k rows, works offline.
	var search := LineEdit.new()
	search.placeholder_text = "Search %s…" % _system_label(systemid)
	search.clear_button_enabled = true
	search.custom_minimum_size = Vector2(220, 52)
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search.add_theme_font_size_override("font_size", 20)
	# Assigning text does not emit text_changed, so this cannot re-arm the
	# debounce timer — the rows below are already built from _romm_filter.
	search.text = _romm_filter
	search.text_changed.connect(_on_romm_search_changed)
	toolbar.add_child(search)

	if not keep_filters:
		_romm_source_filter = "all"
		_romm_region_filter = ""
	# The options cache belongs to the widget, and this is a new one — a stale
	# cache matches, returns early, and leaves the fresh dropdown holding nothing
	# but "All regions".
	_romm_region_options = []

	var source_drop := VRDropdown.create("", [
		["All", "all"],
		["Downloaded", "downloaded"],
		["Downloaded + local", "on_disk"],
		["Not downloaded", "server"],
		["Local only", "local"],
	], _romm_source_filter, 1, Vector2(210, 52), 18)
	source_drop.size_flags_horizontal = Control.SIZE_SHRINK_END
	source_drop.float_panel = true
	source_drop.set_toggle_glyph(MenuIcons.FILTER, MenuIcons.symbols())
	source_drop.item_selected.connect(func(id: Variant) -> void:
		_romm_source_filter = str(id)
		_rebuild_romm_rows()
	)
	toolbar.add_child(source_drop)

	_romm_region_drop = VRDropdown.create("", [["All regions", ""]], _romm_region_filter,
		1, Vector2(210, 52), 18)
	_romm_region_drop.size_flags_horizontal = Control.SIZE_SHRINK_END
	_romm_region_drop.float_panel = true
	_romm_region_drop.set_toggle_glyph(MenuIcons.REGION, MenuIcons.symbols())
	_romm_region_drop.item_selected.connect(func(id: Variant) -> void:
		_romm_region_filter = str(id)
		_rebuild_romm_rows()
	)
	toolbar.add_child(_romm_region_drop)

	# A platform syncs on its first open and never again on its own, so without
	# this there is no way to pick up a game added to the server since.
	var resync := Button.new()
	resync.text = String.chr(MenuIcons.RETRY)
	resync.add_theme_font_override("font", MenuIcons.symbols())
	resync.add_theme_font_size_override("font_size", 22)
	resync.custom_minimum_size = Vector2(64, 52)
	resync.size_flags_horizontal = Control.SIZE_SHRINK_END
	resync.pressed.connect(_romm_sync.on_resync_pressed.bind(systemid))
	toolbar.add_child(resync)
	_romm_resync_btn = resync
	_romm_sync.update_resync_btn()

	# Tiles or rows, and for a disc system which of the two a tile's press spawns.
	var as_tiles := SpawnGameTiles.enabled()
	var view_btn := Button.new()
	view_btn.text = String.chr(MenuIcons.VIEW_LIST if as_tiles else MenuIcons.VIEW_TILES)
	view_btn.add_theme_font_override("font", MenuIcons.symbols())
	view_btn.add_theme_font_size_override("font_size", 24)
	view_btn.custom_minimum_size = Vector2(64, 52)
	view_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	view_btn.tooltip_text = "Show these games as a list" if as_tiles else "Show these games as tiles"
	view_btn.pressed.connect(func() -> void:
		AppPrefs.game_tiles = not AppPrefs.game_tiles
		AppPrefs.save_prefs()
		print("[Menu] games shown as %s" % ("tiles" if AppPrefs.game_tiles else "a list"))
		_cartridges_browser.refresh_detail())
	toolbar.add_child(view_btn)
	if as_tiles and MediaDimensions.is_disc_system(systemid) and not GameCase.NO_CASE.has(SystemIds.canonical(systemid)) and not ArcadeDiscs.applies(systemid):
		var case_btn := Button.new()
		case_btn.toggle_mode = true
		case_btn.set_pressed_no_signal(AppPrefs.tile_spawns_disc)
		case_btn.text = String.chr(MenuIcons.CASE)
		case_btn.add_theme_font_override("font", MenuIcons.symbols())
		case_btn.add_theme_font_size_override("font_size", 24)
		case_btn.custom_minimum_size = Vector2(64, 52)
		case_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
		case_btn.tooltip_text = "On: pressing a game spawns the bare disc, and the small button its case.
Off: the game in its case, and the small button the disc."
		case_btn.toggled.connect(func(on: bool) -> void:
			AppPrefs.tile_spawns_disc = on
			AppPrefs.save_prefs()
			print("[Menu] a game tile spawns %s first" % ("the disc" if on else "the case"))
			if is_instance_valid(_romm_list):
				_romm_list.rebind_visible())
		toolbar.add_child(case_btn)

	# Simple mode: an arcade game spawns in its cabinet, put together and ready to plug in (CabinetAssembly); for a
	# NAOMI game, in the candy cabinet picked beside it.
	if CabinetAssembly.applies(systemid):
		_add_simple_mode_controls(toolbar, systemid)

	var scrape_all := Button.new()
	scrape_all.text = String.chr(MenuIcons.SCRAPE_ALL)
	scrape_all.add_theme_font_override("font", MenuIcons.symbols())
	scrape_all.add_theme_font_size_override("font_size", 22)
	scrape_all.custom_minimum_size = Vector2(64, 52)
	scrape_all.size_flags_horizontal = Control.SIZE_SHRINK_END
	scrape_all.tooltip_text = "Scrape every game on this page that has not been scraped yet"
	scrape_all.pressed.connect(_scrape_ui.on_scrape_all_pressed.bind(systemid))
	toolbar.add_child(scrape_all)

	# A blank 8M Memory Pack is a thing you BUY, not a thing that exists: the
	# Satellaview downloads onto a pack and there is nowhere to put a programme
	# without one. Every other platform's media arrives as a dump, so this is the
	# one shelf that has to be able to mint a new medium — the way the memory-card
	# shelf does.
	if systemid == "satellaview":
		var new_pack := Button.new()
		new_pack.text = "  +  %s  New Memory Pack  " % String.chr(MenuIcons.BSX_MEMORY_PACK)
		# symbols() is the theme font with the glyph table BEHIND it, so the Latin
		# half of this label still renders; the Nerd Font on its own has no letters.
		new_pack.add_theme_font_override("font", MenuIcons.symbols())
		new_pack.add_theme_font_size_override("font_size", 18)
		new_pack.custom_minimum_size = Vector2(0, 52)
		new_pack.size_flags_horizontal = Control.SIZE_SHRINK_END
		new_pack.pressed.connect(_on_new_pack_pressed.bind(systemid))
		toolbar.add_child(new_pack)

	_romm_empty_label = Label.new()
	_romm_empty_label.add_theme_font_size_override("font_size", 18)
	_romm_empty_label.add_theme_color_override("font_color", MenuStyle.COLOR_DESC)
	_romm_empty_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_romm_empty_label.visible = false
	vbox.add_child(_romm_empty_label)

	if _game_tiles == null:
		_game_tiles = SpawnGameTiles.new(self)
	# The tiles' art from the page before goes whichever page this is.
	_game_tiles.page_left()
	# And the covers held for it, when this is another system's page (a refresh of the same
	# page keeps them: its tiles are about to ask for the same ones).
	if systemid != _covers_held_for:
		_release_covers("the %s page opened" % systemid)
	_covers_held_for = systemid
	if as_tiles:
		_romm_list = _tile_list_for(vbox)
	else:
		_romm_list = VirtualRowList.new()
		_romm_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_romm_list.row_height = 100
		_romm_list.set_row_builder(_build_blank_rom_row)
		_romm_list.set_row_binder(_bind_rom_row)
		_romm_list.window_moved.connect(_schedule_cover_prune)
		vbox.add_child(_romm_list)

	# Start before the first rebuild, or the empty list reads "add ROMs here"
	# while a sync is in fact already running.
	if _romm_shown() and _romm_platforms.has(systemid) and not RommCatalog.has_index(systemid):
		var pid := int((_romm_platforms[systemid] as Dictionary).get("id", 0))
		print("[RommSync] %s opened with no index at %s (platform id %d)"
			% [systemid, RommCatalog.index_path(systemid), pid])
		# Through the queue, never straight to the catalog: it syncs one platform at a time and
		# IGNORES a call made while it is busy, so a page opened during another platform's sync
		# was never synced at all (it sat empty under "Syncing from RomM...", which was the other
		# platform's, until it was opened again). Queued, it starts now when nothing is syncing
		# and otherwise waits its turn as a QUEUED job on the Activity record.
		if pid > 0 and _menu != null:
			_menu.queue_romm_sync([systemid], true)
		elif pid > 0:
			romm_catalog.sync_platform(systemid, pid, true)

	# Grouping the dotcode cards opens every strip file to learn its length —
	# 4000 opens on a full set, seconds on the main thread. Scan off it and
	# fill the page when the result lands; until then the list says so.
	if systemid == EReaderCards.SYSTEMID and not EReaderCards.is_warm():
		EReaderCards.warm_async("", _on_ereader_cards_warm.bind(systemid))
	# Each dump's header is read to keep strays off the shelf: off the main thread too.
	if FigureShelves.handles(systemid) and not FigureShelves.is_warm(systemid):
		FigureShelves.warm_async(systemid, "", _on_ereader_cards_warm.bind(systemid))

	_rebuild_romm_rows()


# ── Global game search ───────────────────────────────────────────────────────
# One query across every system: local ROM folders and synced RomM indexes on a
# worker (GameSearch.search_all), plus the server's own search for platforms this
# device never synced. The results are a short plain list, not the system page's
# VirtualRowList — they are capped, and a row here only launches or downloads.

## The search box on the Games home page. Searching on Enter or the button, not
## per key: the results are a page of their own, and swapping pages under a
## focused field would drop the keyboard mid-word.
func _build_global_search_bar() -> void:
	var bar := _cartridges_browser.home_toolbar()
	bar.add_theme_constant_override("separation", 8)
	_gs_home_edit = LineEdit.new()
	_gs_home_edit.placeholder_text = "Search games in every system…"
	_gs_home_edit.clear_button_enabled = true
	_gs_home_edit.custom_minimum_size = Vector2(0, 52)
	_gs_home_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gs_home_edit.add_theme_font_size_override("font_size", 20)
	_gs_home_edit.text_submitted.connect(_open_global_search)
	bar.add_child(_gs_home_edit)
	var go := Button.new()
	go.text = "Search"
	go.add_theme_font_size_override("font_size", 20)
	go.custom_minimum_size = Vector2(120, 52)
	go.pressed.connect(func() -> void: _open_global_search(_gs_home_edit.text))
	bar.add_child(go)


## The system whose games page the RomM cover cache was last filled for.
var _covers_held_for := ""


## The covers a games page gathered are let go when the page is left: the cache keeps the last
## 200 it showed, and kept them with nothing on screen to show them (back at the systems, on
## another system's page), 65 MiB of texture memory before they were compressed.
func _release_covers(why: String) -> void:
	if romm_art == null:
		return
	var held := romm_art.release()
	if held > 0:
		print("[Menu] %d RomM covers let go (%s)" % [held, why])


## The games pages' tile list: ONE, kept from page to page, so its tiles are built and put in
## the tree once. A page used to make its own, and with it 30 tiles of 18 nodes, each 1-1.5 ms
## to build and 2.5-4.3 ms to put in the tree: 180-300 ms in the frame after every click on a
## system, and again at every refresh of the page (a scrape or a sync landing). Kept, a page
## binds the tiles that are there (0.85 ms each). A control moved to another parent leaves the
## tree and enters it again, at the same cost, so the list stays where it is, in the browser's
## detail page (SystemGridBrowser.META_KEPT), and is hidden while a page that is not tiles is up.
## It holds no art between pages (SpawnGameTiles.page_left). performance.md, 2026-12-05.
var _tile_list: VirtualRowList = null


func _tile_list_for(vbox: VBoxContainer) -> VirtualRowList:
	if is_instance_valid(_tile_list) and _tile_list.get_parent() == vbox:
		# After what this page has put above it (its empty-page line).
		vbox.move_child(_tile_list, -1)
		# Nothing shown until this page's rows are counted: a row bound now would be the last page's.
		_tile_list.set_row_count(0)
		_tile_list.visible = true
		return _tile_list
	_tile_list = VirtualRowList.new()
	_tile_list.name = "GameTiles"
	_tile_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tile_list.set_meta(SystemGridBrowser.META_KEPT, true)
	_game_tiles.attach(_tile_list)
	_tile_list.window_moved.connect(_schedule_cover_prune)
	vbox.add_child(_tile_list)
	print("[Menu] games pages' tile list made: kept from page to page from here on")
	return _tile_list


func _open_global_search(query: String) -> void:
	_gs_query = query.strip_edges()
	_gs_local = {}
	_gs_server_rows.clear()
	_gs_server_term = ""
	print("[GameSearch] opened with query '%s' over %d systems" % [_gs_query, _gs_systems.size()])
	_cartridges_browser.open_system(GameSearch.PAGE_ID)
	_run_global_search()


func _populate_global_search(vbox: VBoxContainer) -> void:
	_romm_list = null
	var toolbar := _cartridges_browser.detail_toolbar()
	toolbar.visible = true
	var search := LineEdit.new()
	search.placeholder_text = "Search games in every system…"
	search.clear_button_enabled = true
	search.custom_minimum_size = Vector2(0, 52)
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search.add_theme_font_size_override("font_size", 20)
	search.text = _gs_query
	search.text_changed.connect(_on_global_search_changed)
	toolbar.add_child(search)

	_gs_status = Label.new()
	_gs_status.add_theme_font_size_override("font_size", 18)
	_gs_status.add_theme_color_override("font_color", MenuStyle.COLOR_DESC)
	_gs_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_gs_status)
	_gs_list = VBoxContainer.new()
	_gs_list.add_theme_constant_override("separation", 6)
	_gs_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_child(_gs_list)

	_cartridges_browser.push_subpage("Search all games",
		func() -> void: _cartridges_browser.show_home())
	_render_global_results()


func _on_global_search_changed(text: String) -> void:
	_gs_query = text.strip_edges()
	if _gs_timer == null:
		_gs_timer = Timer.new()
		_gs_timer.one_shot = true
		_gs_timer.timeout.connect(_run_global_search)
		add_child(_gs_timer)
	_gs_timer.start(SEARCH_DEBOUNCE_SEC)


func _run_global_search() -> void:
	var term := _gs_query
	if SearchFold.fold(term).length() < GameSearch.MIN_QUERY:
		_gs_local = {}
		_gs_server_rows.clear()
		_gs_searching = false
		_render_global_results()
		return
	_gs_searching = true
	_render_global_results()
	_global_search_local(term)
	_global_search_server(term)


## The folders and indexes are resolved HERE, on the main thread: RomLibrary's
## folder cache and the core database are not the worker's to touch.
func _global_search_local(term: String) -> void:
	if _gs_task >= 0:
		_gs_dirty = true
		return
	var jobs: Array = []
	for sys: Dictionary in _gs_systems:
		var sid: String = sys["systemid"]
		# Not a ternary: its `[]` branch is an untyped Array, which an
		# Array[String] refuses at run time.
		var exts: Array[String] = []
		if sid != EReaderCards.SYSTEMID:
			exts = CoreInfoDatabase.extensions_for_systemid(sid)
		var info := SystemInfo.for_system(sid)
		jobs.append({
			"systemid": sid,
			"name": sys["name"],
			"index_dir": RommCatalog.index_dir(sid) if _romm_shown() and RommCatalog.has_index(sid) else "",
			"local_dirs": RomLibrary.rom_dirs_for_system(sid),
			"exts": exts,
			"folders": info != null and info.folder_content,
			"cached": romm_cache.cached_paths_for_system(sid) if romm_cache != null else {},
		})
	_gs_task = BackgroundTask.add(func() -> void:
		var found := GameSearch.search_all(jobs, term)
		_on_global_search_local_done.call_deferred(term, found)
	, false, "Global game search")


func _on_global_search_local_done(term: String, found: Dictionary) -> void:
	_finish_global_search()
	if _gs_dirty:
		_gs_dirty = false
		_global_search_local(_gs_query)
		return
	if term != _gs_query:
		return
	_gs_local = found
	_gs_searching = false
	print("[GameSearch] '%s': %d local/index rows%s" % [term,
		(found["rows"] as Array).size(), " (truncated)" if found["truncated"] else ""])
	_render_global_results()


## RomM's own search, for platforms this device never synced. Only when RomM is
## set up; a failure just leaves the local half on its own.
func _global_search_server(term: String) -> void:
	if romm_config == null or not romm_config.is_configured() or romm_client == null:
		return
	romm_client.search_roms(term, GameSearch.RESULT_LIMIT, func(ok: bool, rows: Array) -> void:
		if not is_instance_valid(self) or term != _gs_query:
			return
		if not ok:
			print("[GameSearch] RomM search for '%s' failed; local results only" % term)
			return
		_gs_server_term = term
		_gs_server_rows.assign(rows)
		print("[GameSearch] RomM answered '%s' with %d rows" % [term, rows.size()])
		_render_global_results()
	)


func _finish_global_search() -> void:
	if _gs_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_gs_task)
		_gs_task = -1


## The worker's rows plus whatever the server found that they do not already
## hold, as one list. A server row is matched to its system through the platform
## id the sync recorded; one on a platform with no systemid here is dropped.
func _global_result_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var have: Dictionary = {}
	for r: Dictionary in (_gs_local.get("rows", []) as Array):
		rows.append(r)
		if int(r["rom_id"]) > 0:
			have[int(r["rom_id"])] = true
	if _gs_server_term == _gs_query:
		var by_platform: Dictionary = {}
		for sid: String in _romm_platforms:
			by_platform[int((_romm_platforms[sid] as Dictionary).get("id", 0))] = sid
		for e: Dictionary in _gs_server_rows:
			var rid := int(e.get("id", 0))
			var sid := str(by_platform.get(int(e.get("platform_id", 0)), ""))
			if rid == 0 or sid.is_empty() or have.has(rid) \
					or RommCatalog._is_save_ext(str(e.get("fs_extension", "")).to_lower()):
				continue
			have[rid] = true
			var path := ""
			if romm_cache != null:
				path = str(romm_cache.cached_paths_for_system(sid).get(rid, ""))
			rows.append({
				"systemid": sid, "system_name": _system_label(sid),
				"label": str(e.get("name", "")), "path": path,
				"source": "both" if not path.is_empty() else "server",
				"rom_id": rid, "entry": e, "regions": PackedStringArray(),
			})
		GameSearch.sort_rows(rows, _gs_query)
	return rows


func _render_global_results() -> void:
	if not is_instance_valid(_gs_list):
		return
	for c in _gs_list.get_children():
		c.queue_free()
	if SearchFold.fold(_gs_query).length() < GameSearch.MIN_QUERY:
		_gs_status.text = "Type at least %d letters to search every system." % GameSearch.MIN_QUERY
		return
	var rows := _global_result_rows()
	var shown := mini(rows.size(), GameSearch.RESULT_LIMIT)
	if rows.is_empty():
		_gs_status.text = "Searching…" if _gs_searching \
			else "No games match \"%s\"." % _gs_query
		return
	_gs_status.text = ("%d games" % shown) if rows.size() <= GameSearch.RESULT_LIMIT \
		and not bool(_gs_local.get("truncated", false)) \
		else "First %d games — narrow the search to see more." % shown
	for i in shown:
		_gs_list.add_child(_make_global_row(rows[i]))


func _make_global_row(hit: Dictionary) -> Control:
	var sid: String = hit["systemid"]
	var path: String = hit["path"]
	var label: String = hit["label"]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)

	var main := Button.new()
	main.text = "  " + label
	main.alignment = HORIZONTAL_ALIGNMENT_LEFT
	main.clip_text = true
	main.custom_minimum_size = Vector2(0, 68)
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.add_theme_font_size_override("font_size", 20)
	if not path.is_empty():
		main.tooltip_text = "Spawn this game"
		main.pressed.connect(func() -> void:
			if romm_cache != null:
				romm_cache.touch(sid, RommCacheManifest.relative_path(sid, path))
			spawn_cartridge_requested.emit(path, label, sid, {}))
	elif romm_client != null and romm_client.is_reachable():
		main.tooltip_text = "Download from RomM (%s)" % ByteSize.human(
			int((hit["entry"] as Dictionary).get("fs_size_bytes", 0)))
		main.pressed.connect(func() -> void:
			romm_downloader.enqueue(hit["entry"], sid)
			Activity.note("Downloading %s" % label))
	else:
		main.disabled = true
		main.tooltip_text = "RomM is unreachable — this title is on the server only"
	row.add_child(main)

	var state := Label.new()
	state.add_theme_font_size_override("font_size", 16)
	state.add_theme_color_override("font_color", MenuStyle.COLOR_DESC)
	state.text = {"both": "Downloaded", "local": "On device", "server": "RomM"}.get(hit["source"], "")
	state.custom_minimum_size = Vector2(110, 0)
	state.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	state.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(state)

	# The system's proper name, and one press to its own page.
	var sys_btn := Button.new()
	sys_btn.text = str(hit["system_name"])
	sys_btn.clip_text = true
	sys_btn.custom_minimum_size = Vector2(230, 68)
	sys_btn.add_theme_font_size_override("font_size", 18)
	sys_btn.tooltip_text = "Open %s" % hit["system_name"]
	sys_btn.pressed.connect(func() -> void: _cartridges_browser.open_system(sid))
	row.add_child(sys_btn)
	return row


func _on_ereader_cards_warm(systemid: String) -> void:
	if _romm_detail_systemid != systemid:
		return
	if not is_instance_valid(_romm_list):
		return
	_invalidate_local_scan(systemid)
	_rebuild_romm_rows()


## Build the merged row model: every local file, plus every server entry, with
## entries that are both collapsed into one row.
##
## Dedupe is by filename first — cheap and correct for the overwhelmingly common
## case. Hashing 361 GiB to build a list is not an option, so MD5 is only
## consulted when a local hash happens to be cached already.
##
## Run on a worker (GameRowModel): the page opens on the rows it last had, if any, and takes the
## new ones when they land. `now` makes them here instead, for a caller that reads them next.
func _rebuild_romm_rows(now := false) -> void:
	var cost := MenuFrameCosts.begin()
	_start_rows(now)
	MenuFrameCosts.end("games page rows", cost)


## The rows of pages opened before, newest last: {key, stamp, rows, regions}. A page shows its own
## at once and the walk only confirms them. Bounded by ROWS_KEPT rows in all: a row is a
## Dictionary, and PlayStation alone is ten thousand.
var _rows_kept: Array[Dictionary] = []
const ROWS_KEPT := 20000
## Bumped by every rebuild, and as a page is left: a walk that lands under an old number is dropped.
var _rows_serial := 0
## The walk whose rows the page is waiting for, or null.
var _rows_job: GameRowModel = null
## Pool task -> true, for the view to wait on before it goes.
var _rows_tasks: Dictionary = {}
## What the rows on the page were made from: RommCatalog.stamp. Their `index` means nothing in another.
var _rows_stamp := 0
## Bumped by _invalidate_local_scan: a listing begun before it is not kept.
var _scan_epoch := 0
## How long a page waits for its rows before it says so.
const ROWS_SAY_AFTER_SEC := 0.3


func _rows_key() -> String:
	return "|".join([_romm_detail_systemid, str(_romm_shown()), _romm_source_filter, _romm_region_filter, _romm_filter])


func _start_rows(now: bool) -> void:
	var systemid := _romm_detail_systemid
	if systemid.is_empty():
		return
	_rows_serial += 1
	_rows_job = null

	var job := GameRowModel.new()
	job.serial = _rows_serial
	job.systemid = systemid
	job.key = _rows_key()
	job.filter = _romm_filter
	job.source_filter = _romm_source_filter
	job.region_filter = _romm_region_filter
	job.exts = _romm_detail_exts.duplicate()

	# Everything the worker needs is resolved here: RomLibrary's folder cache, the download
	# manifest and the gamelist are not the worker's to touch.
	#
	# Local files, keyed by lowercase basename. A directory listing, so it is cached until something
	# writes there (_invalidate_local_scan): a rebuild happens on every filter change.
	job.rom_root = RomLibrary.rom_dir_for_system(systemid)
	job.scan_epoch = _scan_epoch
	if _local_scan_cache.has(systemid):
		job.local_by_name = _local_scan_cache[systemid]
	elif systemid == EReaderCards.SYSTEMID or FigureShelves.handles(systemid):
		job.local_by_name = _shelf_by_name(systemid)
	else:
		job.scan = true
		job.dirs = RomLibrary.rom_dirs_for_system(systemid)
		job.core_exts = CoreInfoDatabase.extensions_for_systemid(systemid)
		var info := SystemInfo.for_system(systemid)
		if info != null and info.folder_content:
			job.markers = job.core_exts
		job.adapters = AdapterRoms.scanned(systemid)
	# Switched off, a synced index on disk still lists the server's games; only the
	# local files are this page's then.
	if _romm_shown() and romm_catalog.load_index(systemid):
		job.index = romm_catalog.columns()
		job.stamp = romm_catalog.stamp()
	if romm_cache != null:
		# rom_id -> local path for everything this system has downloaded, resolved once.
		job.cached_by_rom = romm_cache.cached_paths_for_system(systemid)
		job.owned = romm_cache.owned_files(systemid)
	if gamelist_manager != null:
		job.variant_sets = gamelist_manager.variant_sets(systemid)

	# An index from before the sidecars is read through the catalog's own file, a row at a time.
	if not job.index.is_empty() and not bool(job.index["fast"]):
		job.slow_row = romm_catalog.row
		now = true
	if _romm_rows.is_empty():
		var kept := _kept_rows(job.key, job.stamp)
		if not kept.is_empty():
			_show_rows(kept["rows"], kept["regions"], job.stamp)
	elif job.stamp != _rows_stamp:
		# The index under the rows on the page was replaced (a sync landed): a tile bound from one of
		# them now would be some other game's, so they may not stand while the walk runs.
		now = true
	job.shown = _romm_rows

	if now:
		job.build()
		_take_rows(job)
		return
	# What the page has stands meanwhile, drawn afresh: a rebuild is also how a row whose download
	# was stopped is drawn again, and a page just opened may be wearing another system's tiles.
	if is_instance_valid(_romm_list):
		_romm_list.set_row_count(_romm_rows.size())
	_rows_job = job
	job.task = BackgroundTask.add(func() -> void:
		job.build()
		_on_rows_built.call_deferred(job), true, "games page rows")
	_rows_tasks[job.task] = true
	_romm_update_empty_label()
	if _romm_rows.is_empty() and is_inside_tree():
		get_tree().create_timer(ROWS_SAY_AFTER_SEC).timeout.connect(func() -> void:
			if _rows_job == job:
				_romm_update_empty_label(true))


## The rows of the page as it stands, for a caller about to read them all: the walk under way, if
## there is one, is waited for.
func settle_rows() -> void:
	if _rows_job != null:
		_on_rows_built(_rows_job)


func _on_rows_built(job: GameRowModel) -> void:
	if not _rows_tasks.has(job.task):
		return  # settle_rows or _finish_rows_tasks had it first
	WorkerThreadPool.wait_for_task_completion(job.task)
	_rows_tasks.erase(job.task)
	if job.serial != _rows_serial:
		return
	# The index was replaced under the walk: its rows number another list's.
	if not job.index.is_empty() and job.stamp != romm_catalog.stamp():
		print("[Menu] %s: the index changed during the walk, listed again" % job.systemid)
		_start_rows(true)
		return
	var cost := MenuFrameCosts.begin()
	_take_rows(job)
	MenuFrameCosts.end("games page rows landed", cost)


func _take_rows(job: GameRowModel) -> void:
	_rows_job = null
	if not job.index.is_empty():
		romm_catalog.adopt(job.stamp, job.hidden, job.discs, job.folded)
	if job.scan and job.scan_epoch == _scan_epoch:
		_local_scan_cache[job.systemid] = job.local_by_name
		AdapterRoms.adopt(job.systemid, job.adapters)
	print("[Menu] %s: %d rows in %.0f ms (%.0f of it the files)%s" % [job.systemid, job.rows.size(), job.took_ms, job.scan_ms,
		", as shown" if job.same else ""])
	if job.same:
		_romm_refresh_region_options(job.regions)
		_romm_update_empty_label()
	else:
		_show_rows(job.rows, job.regions, job.stamp)
	_keep_rows(job.key, job.stamp, _romm_rows, job.regions)
	# A region the platform no longer has was let go of: the rows it emptied come back.
	if _romm_region_filter != job.region_filter:
		_start_rows(true)


func _show_rows(rows: Array[Dictionary], regions: Array[String], stamp: int) -> void:
	_romm_rows = rows
	_rows_stamp = stamp
	_romm_refresh_region_options(regions)
	if is_instance_valid(_romm_list):
		_romm_list.set_row_count(_romm_rows.size())
	_romm_update_empty_label()


func _kept_rows(key: String, stamp: int) -> Dictionary:
	for entry: Dictionary in _rows_kept:
		if entry["key"] == key and int(entry["stamp"]) == stamp:
			return entry
	return {}


func _keep_rows(key: String, stamp: int, rows: Array[Dictionary], regions: Array[String]) -> void:
	_rows_kept = _rows_kept.filter(func(e: Dictionary) -> bool: return e["key"] != key)
	_rows_kept.append({"key": key, "stamp": stamp, "rows": rows, "regions": regions})
	var held := 0
	for i in range(_rows_kept.size() - 1, -1, -1):
		held += (_rows_kept[i]["rows"] as Array).size()
		if held > ROWS_KEPT and i < _rows_kept.size() - 1:
			_rows_kept = _rows_kept.slice(i + 1)
			break


## The walk under way is for a page that is gone.
func _drop_rows_job() -> void:
	_rows_serial += 1
	_rows_job = null


func _finish_rows_tasks() -> void:
	_drop_rows_job()
	for id: int in _rows_tasks:
		WorkerThreadPool.wait_for_task_completion(id)
	_rows_tasks.clear()


## Split out of the rebuild so a reachability transition can correct the wording
## without rebuilding every row.
func _romm_update_empty_label(waited := false) -> void:
	if not is_instance_valid(_romm_empty_label):
		return
	_romm_empty_label.visible = _romm_rows.is_empty()
	if not _romm_rows.is_empty():
		return
	if _rows_job != null:
		# Not known yet whether it is empty. Said only once it has been a moment: a line that
		# flashes for three frames at every page opened reads as a fault.
		_romm_empty_label.visible = waited
		_romm_empty_label.text = "Listing the games…"
		return
	if _romm_detail_systemid == EReaderCards.SYSTEMID and not EReaderCards.is_warm():
		var p := EReaderCards.scan_progress()
		_romm_empty_label.text = "Scanning cards…" if p.y == 0 			else "Scanning cards… %d / %d" % [p.x, p.y]
		# Tick the count until the scan lands; the rebuild it triggers stops this.
		get_tree().create_timer(0.25).timeout.connect(_romm_update_empty_label)
	elif FigureShelves.handles(_romm_detail_systemid) and not FigureShelves.is_warm(_romm_detail_systemid):
		_romm_empty_label.text = "Scanning figures…"
	elif not _romm_filter.is_empty():
		_romm_empty_label.text = "No games match “%s”." % _romm_filter
	elif not romm_client.is_reachable():
		# Ahead of the sync check: a sync that is still "running" against a dead
		# server is not news the player can use.
		_romm_empty_label.text = "RomM is unreachable — only local files are listed."
	elif romm_catalog.is_syncing() and romm_catalog.syncing_systemid() == _romm_detail_systemid:
		_romm_empty_label.text = "Syncing from RomM…"
	elif int(Activity.job("romm:sync:" + _romm_detail_systemid).get("state", -1)) == ActivityLog.State.QUEUED:
		# Its turn has not come: RomM is asked for one platform at a time.
		_romm_empty_label.text = "Waiting to sync from RomM: %s is syncing first." 			% _system_label(romm_catalog.syncing_systemid())
	else:
		_romm_empty_label.text = "Add ROMs to %s/ to see them here." \
			% RomLibrary.rom_dir_for_system(_romm_detail_systemid)


## Warm the sidecars for the platforms most likely to be opened next.
##
## Biggest first, because cost scales with row count and those are the ones that
## stutter. Capped: the warm worker handles one platform at a time and a long
## queue would still be running when the user taps.
func _prewarm_top_platforms(systems: Array) -> void:
	if romm_catalog == null:
		return
	var sized: Array = []
	for s: Dictionary in systems:
		var sid: String = s["systemid"]
		if int(s.get("badge_count", 0)) > 0:
			sized.append([int(s["badge_count"]), sid])
	sized.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) > int(b[0]))
	# Every synced platform, not just the first few: the worker also backfills
	# missing sidecars, which is a one-time repair worth doing for all of them
	# rather than only the ones that happen to be biggest.
	for e: Array in sized:
		romm_catalog.prewarm_index(str(e[1]))


## GameRowModel.by_name for the shelves that are not a folder of games: the e-Reader's cards and the
## figures, each grouped by a scan of its own that is warm by now or not listed yet.
func _shelf_by_name(systemid: String) -> Dictionary:
	# A card scan still running is not waited for here: the page shows nothing
	# yet and is rebuilt when it lands (_on_ereader_cards_warm). Not cached, so
	# the next rebuild asks again.
	if systemid == EReaderCards.SYSTEMID and not EReaderCards.is_warm():
		return {}
	# By label, not stem: "Donkey Kong.bin" is a Smash figure and five Mario Sports cards.
	if FigureShelves.handles(systemid):
		if not FigureShelves.is_warm(systemid):
			return {}
		var figs: Dictionary = {}
		for rom: Dictionary in RomLibrary.scan_roms(systemid, [] as Array[String]):
			figs[str(rom["label"]).to_lower()] = rom
		_local_scan_cache[systemid] = figs
		return figs
	var cards := GameRowModel.by_name(systemid, RomLibrary.scan_roms(systemid, [] as Array[String]),
		CoreInfoDatabase.extensions_for_systemid(systemid))
	_local_scan_cache[systemid] = cards
	return cards


## The local file a server entry `stem`.`ext` is: by its kind as well as its name on a system
## whose games are more than one kind (MediaForm.match_key). A server file no row names (a
## .zip, unpacked here to Game.d64) takes the local file of its name of whatever kind.
static func _local_for(systemid: String, local_by_name: Dictionary, stem: String, ext: String) -> Dictionary:
	var key := MediaForm.match_key(systemid, stem, ext)
	if local_by_name.has(key) or key == stem.to_lower() and not MediaForm.has_rows(systemid):
		return local_by_name.get(key, {})
	if key != stem.to_lower():
		return {}
	for kind: String in MediaForm.kinds_of(systemid):
		var hit: Dictionary = local_by_name.get("%s|%s" % [stem.to_lower(), kind], {})
		if not hit.is_empty():
			return hit
	return local_by_name.get(stem.to_lower(), {})


## Mint a blank pack into the broadcast folder and show it straight away.
##
## It lands beside the channel packets on purpose: snes9x reads its broadcast
## directory from the loaded ROM's own folder, so a pack kept anywhere else boots
## perfectly and receives nothing.
func _on_new_pack_pressed(systemid: String) -> void:
	var path := BsxPack.create_blank(RomLibrary.rom_dir_for_system(systemid))
	if path.is_empty():
		push_warning("[SpawnView] could not create a memory pack in %s" % systemid)
		return
	print("[SpawnView] new memory pack: %s" % path)
	_invalidate_local_scan(systemid)
	if _cartridges_browser:
		_cartridges_browser.refresh_detail()


## Drop the cached listing after anything that writes to a ROM directory —
## a download landing, an eviction, a scrape, a manual refresh.
func _invalidate_local_scan(systemid: String = "") -> void:
	_scan_epoch += 1
	if systemid.is_empty():
		_local_scan_cache.clear()
	else:
		_local_scan_cache.erase(systemid)
	# The tile counts go stale with the listing. Recounted rather than dropped, so
	# a tile keeps its old number until the new one lands instead of blinking.
	if systemid.is_empty():
		var all: Array[String] = []
		all.assign(_local_counts.keys())
		_request_local_counts(all)
	elif _local_counts.has(systemid):
		_request_local_counts([systemid] as Array[String])
	# The adapter probe is a scan of the same folders and goes stale with them:
	# a reader dump copied in has to stop being a game and start being a machine
	# on the same refresh, not on the next launch.
	AdapterRoms.invalidate()


## Count these systems' local games on a worker, then redraw the tiles that
## changed. A listing per system is too slow for the frame on Quest storage, and
## the grid is rebuilt often — so this runs once per system per session, and again
## only for a folder something wrote to.
##
## Everything the worker needs is resolved here first: RomLibrary's folder cache
## and the core database are not the worker's to touch.
func _request_local_counts(systemids: Array[String]) -> void:
	for sid: String in systemids:
		_local_count_pending[sid] = true
	if _local_count_task >= 0 or _local_count_pending.is_empty():
		return
	var jobs: Array[Dictionary] = []
	for sid: String in _local_count_pending:
		# The e-Reader's shelf is cards, grouped by name off a scan of its own —
		# not a folder of games to count.
		if sid == EReaderCards.SYSTEMID:
			continue
		if FigureShelves.handles(sid):
			if FigureShelves.is_warm(sid):
				_local_counts[sid] = FigureShelves.figures(sid).size()
			continue
		var exts := CoreInfoDatabase.extensions_for_systemid(sid)
		if exts.is_empty():
			_local_counts[sid] = 0
			continue
		var info := SystemInfo.for_system(sid)
		jobs.append({
			"systemid": sid,
			"dirs": RomLibrary.rom_dirs_for_system(sid),
			"exts": exts,
			"folders": info != null and info.folder_content,
		})
	_local_count_pending.clear()
	if jobs.is_empty():
		return
	_local_count_task = BackgroundTask.add(func() -> void:
		var counts: Dictionary = {}
		for job: Dictionary in jobs:
			counts[job["systemid"]] = _count_local_games(
				job["dirs"], job["exts"], job["folders"])
		_on_local_counts_ready.call_deferred(counts)
	, false, "Local ROM counts")


func _on_local_counts_ready(counts: Dictionary) -> void:
	if _local_count_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_local_count_task)
		_local_count_task = -1
	var changed := false
	for sid: String in counts:
		if int(_local_counts.get(sid, -1)) != int(counts[sid]):
			_local_counts[sid] = int(counts[sid])
			changed = true
	if changed:
		_owe(false, true, false)
	# Whatever was asked for while this one ran.
	_request_local_counts([] as Array[String])


## Games in a system's ROM folders, counted the way its page lists them: one per
## file stem with an extension a core loads, so a .cue and its .bin are one game
## and the gamelist and scraped media beside them are none. A folder-content
## system (ScummVM) also counts each subfolder holding a file it loads.
##
## Pure DirAccess and nothing shared, so it is safe on a worker. It does not ask
## AdapterRoms, so a reader's own dump on the Game Boy Advance shelf is counted
## as a game here; one too many is the price of keeping that probe off the thread.
static func _count_local_games(dirs: PackedStringArray, exts: Array[String],
		folders: bool) -> int:
	var stems: Dictionary = {}
	var games := 0
	for dir_path: String in dirs:
		var dir := DirAccess.open(dir_path)
		if not dir:
			continue
		dir.list_dir_begin()
		var f := dir.get_next()
		while f != "":
			if f.begins_with("."):
				pass
			elif dir.current_is_dir():
				if folders and _folder_has_game(dir_path.path_join(f), exts):
					games += 1
			elif f.get_extension().to_lower() in exts:
				stems[f.get_basename().to_lower()] = true
			f = dir.get_next()
		dir.list_dir_end()
	return games + stems.size()


static func _folder_has_game(path: String, exts: Array[String]) -> bool:
	var dir := DirAccess.open(path)
	if not dir:
		return false
	dir.list_dir_begin()
	var f := dir.get_next()
	while f != "":
		if not dir.current_is_dir() and not f.begins_with(".") \
				and f.get_extension().to_lower() in exts:
			dir.list_dir_end()
			return true
		f = dir.get_next()
	dir.list_dir_end()
	return false


func _exit_tree() -> void:
	_finish_rows_tasks()
	_finish_local_count()
	_finish_global_search()


## A view freed without ever entering the tree (spawn_menu_tests builds one
## bare) gets no _exit_tree, and the count's worker then calls back into a
## freed object: a segfault at quit.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_finish_rows_tasks()
		_finish_local_count()
		_finish_global_search()


func _finish_local_count() -> void:
	if _local_count_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_local_count_task)
		_local_count_task = -1


## Rebuild the region list from what the platform actually contains, keeping the
## current selection if it survives.
func _romm_refresh_region_options(names: Array[String]) -> void:
	if names == _romm_region_options:
		return
	_romm_region_options = names.duplicate()

	# A selection that no longer exists on this platform would silently empty
	# the list.
	if not _romm_region_filter.is_empty() and _romm_region_filter not in names:
		_romm_region_filter = ""

	if not is_instance_valid(_romm_region_drop):
		return
	var opts: Array = [["All regions", ""]]
	for r: String in names:
		var flag := MenuIcons.region_flag(r)
		opts.append([r if flag.is_empty() else "%s %s" % [flag, r], r])
	_romm_region_drop.set_options(opts, _romm_region_filter)


## Debounced: a rebuild scans the ROM dir, runs the filter over every server
## row and rebuilds the model, which is tens of milliseconds on a 3k platform
## on Quest. Doing that per keystroke made typing stutter; typing is bursty, so
## coalescing to one rebuild once the keys stop costs nothing in responsiveness.
func _on_romm_search_changed(text: String) -> void:
	_romm_filter = text.strip_edges().to_lower()
	if _romm_search_timer == null:
		_romm_search_timer = Timer.new()
		_romm_search_timer.one_shot = true
		_romm_search_timer.wait_time = SEARCH_DEBOUNCE_SEC
		_romm_search_timer.timeout.connect(_rebuild_romm_rows)
		add_child(_romm_search_timer)
	_romm_search_timer.start(SEARCH_DEBOUNCE_SEC)


# ── Virtualized ROM rows ──────────────────────────────────────────────────────
# Glyph codepoints verified present in RetroXR/fonts/SymbolsNerdFont-Regular.ttf.
# Two different delete glyphs is deliberate: the pictogram encodes whether the
# file can be got back. (At row size the two trash cans look near-identical, so
# the confirm text carries the real distinction — the glyph is a support cue.)


## Allocate one blank recyclable row. Called ~12 times total, not once per ROM.
func _build_blank_rom_row() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)

	var state := Button.new()
	state.name = "State"
	state.custom_minimum_size = Vector2(76, 100)
	state.add_theme_font_override("font", MenuIcons.symbols())
	state.add_theme_font_size_override("font_size", 40)
	row.add_child(state)

	var pct := Label.new()
	pct.name = "Pct"
	pct.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pct.add_theme_font_size_override("font_size", 15)
	pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pct.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	pct.offset_top = -32
	pct.offset_bottom = -14
	pct.visible = false
	state.add_child(pct)

	var cover := TextureRect.new()
	cover.name = "Cover"
	cover.custom_minimum_size = Vector2(72, 96)
	# IGNORE_SIZE: FIT_HEIGHT_PROPORTIONAL reports a minimum height of
	# width * aspect, which pushes a portrait cover's row past row_height.
	cover.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cover.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(cover)

	# A pack this room minted, marked before the title. Its own Label rather than
	# a prefix on the title: MarqueeButton draws through an internal label and
	# clips to its own width, so a glyph put in the text scrolls away with it.
	var pack_mark := Label.new()
	pack_mark.name = "PackMark"
	pack_mark.add_theme_font_override("font", MenuIcons.symbols())
	pack_mark.add_theme_font_size_override("font_size", 26)
	pack_mark.add_theme_color_override("font_color", MenuIcons.TINT_OK)
	pack_mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pack_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pack_mark.text = String.chr(MenuIcons.BSX_MEMORY_PACK)
	pack_mark.visible = false
	row.add_child(pack_mark)

	var main := MarqueeButton.create("", 22)
	main.name = "Main"
	HoldPress.attach(main)
	main.custom_minimum_size = Vector2(0, 100)
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(main)

	# What a dotcode card's strips are — "L", "S", "L+S", "L+L" — under the title
	# it belongs to, in the description grey so it reads as an annotation rather
	# than part of the name. A child of the title button for the same reason Pct
	# is a child of State: a Control's children draw over it, where a prefix put
	# in the text would scroll away with the marquee.
	var strips := Label.new()
	strips.name = "Strips"
	strips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strips.add_theme_font_size_override("font_size", 15)
	strips.add_theme_color_override("font_color", MenuStyle.COLOR_DESC)
	strips.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	strips.offset_left = 10
	strips.offset_top = -30
	strips.offset_bottom = -10
	strips.visible = false
	main.add_child(strips)

	# The disc's numeral and the region's flag, in the title's bottom-right corner
	# for the same reason. One box for the pair: a row can carry several flags, so
	# only a container knows where "left of the flag" is, and a hidden badge
	# takes no room in one.
	var badges := HBoxContainer.new()
	badges.name = "Badges"
	badges.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badges.add_theme_constant_override("separation", 8)
	badges.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	badges.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	badges.grow_vertical = Control.GROW_DIRECTION_BEGIN
	badges.offset_left = -12
	badges.offset_right = -12
	badges.offset_top = -8
	badges.offset_bottom = -8
	main.add_child(badges)

	var disc := Label.new()
	disc.name = "Disc"
	disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	disc.add_theme_font_override("font", MenuIcons.symbols())
	disc.add_theme_font_size_override("font_size", 30)
	disc.add_theme_color_override("font_color", MenuStyle.COLOR_TITLE)
	disc.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	disc.visible = false
	badges.add_child(disc)

	var region_flag := Label.new()
	region_flag.name = "RegionFlag"
	region_flag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	region_flag.add_theme_font_override("font", MenuIcons.flags_font())
	region_flag.add_theme_font_size_override("font_size", 30)
	region_flag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	region_flag.visible = false
	badges.add_child(region_flag)

	# How many variants a folded row stands for, top-right.
	var variants := Label.new()
	variants.name = "Variants"
	variants.mouse_filter = Control.MOUSE_FILTER_IGNORE
	variants.add_theme_font_size_override("font_size", 17)
	variants.add_theme_color_override("font_color", MenuStyle.COLOR_DESC)
	variants.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	variants.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	variants.offset_left = -12
	variants.offset_right = -12
	variants.offset_top = 8
	variants.offset_bottom = 8
	variants.visible = false
	main.add_child(variants)

	# "Pack" is last and shows only for a .bs: what is written on a Satellaview
	# memory pack, which the row itself can only summarise.
	for n: String in ["Detail", "Saves", "Manual", "Scrape", "Key", "Pack", "Case"]:
		var b := Button.new()
		b.name = n
		b.custom_minimum_size = Vector2(66, 100)
		b.add_theme_font_override("font", MenuIcons.symbols())
		b.add_theme_font_size_override("font_size", 26)
		b.add_theme_color_override("font_color", Color(0.72, 0.72, 0.86))
		row.add_child(b)
	# The key chip leads, just right of the delete (the owner, 2026-11-13): it is the first thing a GD-ROM game needs.
	row.move_child(row.get_node("Key"), row.get_node("State").get_index() + 1)
	# The case sits just left of the title (the owner, 2026-11-20): the game as it came off the shelf.
	row.move_child(row.get_node("Case"), row.get_node("Main").get_index())
	var case_btn := row.get_node("Case") as Button
	case_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	case_btn.add_theme_constant_override("icon_max_width", 26)
	case_btn.add_theme_color_override("icon_normal_color", Color(0.72, 0.72, 0.86))

	return row


## Fill a recycled row for `index`. Runs on every scroll, so it must be cheap
## and must disconnect anything it connected last time.
func _bind_rom_row(row: Control, index: int) -> void:
	if index < 0 or index >= _romm_rows.size():
		return
	var model: Dictionary = _romm_rows[index]
	# Read on demand: this is the only place a row's JSON is parsed.
	var cat_index := int(model.get("index", -1))
	var entry: Dictionary = romm_catalog.row(cat_index) if cat_index >= 0 else {}
	var systemid := _romm_detail_systemid
	var source := str(model["source"])
	var label := str(model["label"])
	var rom_id := int(entry.get("id", 0))
	var local_path := str(model["path"])
	# An arcade game with a disc: the server's folder for it (hidden from the list), and the image
	# on disk. The row stands for the board AND the disc.
	var disc_index := int(model.get("disc_index", -1))
	var disc_entry: Dictionary = romm_catalog.row(disc_index) if disc_index >= 0 else {}
	# A folder RomM lists with nothing in it is no disc (ArcadeDiscs.server_holds_disc): it is neither
	# fetched nor waited for, so the board is an ordinary row and can be deleted.
	var disc_id := int(disc_entry.get("id", 0)) if ArcadeDiscs.server_holds_disc(disc_entry) else 0
	var local_disc := ""
	if ArcadeDiscs.applies(systemid) and not local_path.is_empty():
		local_disc = ArcadeDiscs.disc_for(local_path)
	var disc_missing := disc_id > 0 and local_disc.is_empty()

	var state := row.get_node("State") as Button
	var pct := state.get_node("Pct") as Label
	var cover := row.get_node("Cover") as TextureRect
	var main := row.get_node("Main") as MarqueeButton
	var detail := row.get_node("Detail") as Button
	var saves := row.get_node("Saves") as Button
	var manual := row.get_node("Manual") as Button
	var scrape := row.get_node("Scrape") as Button
	var pack := row.get_node("Pack") as Button
	var key := row.get_node("Key") as Button
	var case_btn := row.get_node("Case") as Button

	_disconnect_all(state.pressed)
	_disconnect_all(main.pressed)
	# The pool's sweep above took HoldPress's own listener with it.
	var hold := main.get_node("HoldPress") as HoldPress
	hold.reset()
	hold.ensure_connected()
	hold.hold_enabled = false
	_disconnect_all(hold.clicked)
	_disconnect_all(hold.held)
	_disconnect_all(detail.pressed)
	_disconnect_all(saves.pressed)
	_disconnect_all(manual.pressed)
	_disconnect_all(scrape.pressed)
	_disconnect_all(pack.pressed)
	_disconnect_all(key.pressed)
	_disconnect_all(case_btn.pressed)
	# A disc game on this device: the case it was sold in, with its discs and manual (RetroGameCase).
	var has_case := not local_path.is_empty() and MediaDimensions.is_disc_system(systemid) \
		and not ArcadeDiscs.applies(systemid) and not NaomiGdRom.NAOMI_SYSTEMS.has(SystemIds.canonical(systemid))
	# The case's own picture: square or tall as the case is, two discs when it holds several; the glyph without one.
	case_btn.icon = MenuIcons.case_icon(GameCase.icon_of(systemid, local_path)) if has_case else null
	case_btn.text = "" if case_btn.icon != null else String.chr(MenuIcons.CASE)
	case_btn.visible = has_case
	case_btn.tooltip_text = "This game in its case, with its discs and manual"
	if has_case:
		case_btn.pressed.connect(spawn_case_requested.emit.bind(local_path, label, systemid))
	# A NAOMI GD-ROM game (its zip with its disc image beside it): its key chip, its own button.
	# In simple mode the cabinet comes with it, so no button.
	var gd_game := not local_path.is_empty() and NaomiGdRom.is_gd_game(systemid, local_path) \
		and not (AppPrefs.arcade_simple and CabinetAssembly.applies(systemid))
	key.text = String.chr(MenuIcons.CHIP)
	key.visible = gd_game
	key.tooltip_text = "This game's key chip, for the DIMM board"
	if gd_game:
		key.pressed.connect(spawn_key_requested.emit.bind(local_path))

	# Rows are pooled, so anything a branch below only sets conditionally has to
	# be cleared here — otherwise one dead-server row leaves every title it later
	# recycles into greyed out and unpressable.
	row.modulate = Color(1.0, 1.0, 1.0, 1.0)
	state.disabled = false
	main.disabled = false

	# Rows are pooled, so this is set on EVERY bind and not only when true --
	# otherwise one pack leaves its mark on every title it later recycles into.
	var pack_mark := row.get_node("PackMark") as Label
	pack_mark.visible = BsxPack.is_own_pack_path(local_path)
	pack_mark.tooltip_text = "A memory pack made here — the Satellaview writes downloads to this one"

	# Set on every bind for the same reason, and off any platform but the cards.
	var strips := main.get_node("Strips") as Label
	strips.text = ""
	if systemid == EReaderCards.SYSTEMID and not local_path.is_empty():
		strips.text = EReaderCards.strip_summary(EReaderCards.card_for_path(local_path))
	strips.visible = not strips.text.is_empty()

	var region_flag := main.get_node("Badges/RegionFlag") as Label
	region_flag.text = MenuIcons.region_flags(_row_regions(cat_index, systemid, local_path))
	region_flag.visible = not region_flag.text.is_empty()

	# The file's own name where there is a file, else the name the server holds
	# it under. A folded row shows its starred copy's, the disc a tap spawns.
	var disc := main.get_node("Badges/Disc") as Label
	disc.text = MenuIcons.disc_badge(MenuIcons.disc_number(_row_filename(local_path, entry)))
	disc.visible = not disc.text.is_empty()

	var variants := main.get_node("Variants") as Label
	var variant_count := int(model.get("variants", 0))
	variants.text = "%d variants" % variant_count
	variants.visible = variant_count > 1

	# A scraped wheel logo replaces the title text entirely; otherwise the title
	# scrolls. MarqueeButton extends Button, so it carries the icon itself.
	var wheel: Texture2D = null
	if not local_path.is_empty():
		wheel = scraped_art.get_or_request(systemid, local_path.get_file(), "wheel", WHEEL_BOX)
	if wheel != null:
		main.icon = wheel
		main.expand_icon = false
		main.add_theme_constant_override("icon_max_width", WHEEL_BOX.x)
		main.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		main.set_marquee_text("")
	else:
		main.icon = null
		main.expand_icon = false
		# MarqueeButton keeps its own `text` empty and draws via an internal
		# label — setting `text` directly would fight its width clipping.
		main.set_marquee_text("  " + label)

	# ── Leading state icon ──────────────────────────────────────────────────
	var current_dl := romm_downloader.current_rom_id()
	var downloading := current_dl != 0 and (current_dl == rom_id or current_dl == disc_id)
	pct.visible = false

	if downloading:
		state.text = String.chr(MenuIcons.BUSY)
		state.add_theme_color_override("font_color", MenuIcons.TINT_BUSY)
		state.tooltip_text = "Cancel download"
		pct.visible = true
		pct.add_theme_color_override("font_color", MenuIcons.TINT_BUSY)
		pct.text = "%d%%" % _romm_sync.progress_pct(current_dl)
		state.pressed.connect(func() -> void: romm_downloader.cancel_current())
	elif _romm_sync.is_waiting(rom_id) or _romm_sync.is_waiting(disc_id):
		# Asked for and behind another download: its own mark, and a press takes
		# it out of the queue.
		state.text = String.chr(MenuIcons.PAUSED)
		state.add_theme_color_override("font_color", MenuTheme.color(&"pending"))
		state.tooltip_text = "Waiting to download. Press to take it out of the queue."
		pct.visible = true
		pct.add_theme_color_override("font_color", MenuTheme.color(&"pending"))
		pct.text = "waiting"
		var waiting_id := rom_id if _romm_sync.is_waiting(rom_id) else disc_id
		state.pressed.connect(func() -> void: romm_downloader.cancel(waiting_id))
	elif source == "server":
		# The cloud glyph is visually lighter than the trash glyphs at the same
		# size — a small bump evens the weight out.
		state.add_theme_font_size_override("font_size", 44)
		if romm_client.is_reachable():
			state.text = String.chr(MenuIcons.DOWNLOAD)
			state.add_theme_color_override("font_color", MenuIcons.TINT_DOWNLOAD)
			state.tooltip_text = "Download from RomM (%s)" % ByteSize.human(
				int(entry.get("fs_size_bytes", 0)) + (int(disc_entry.get("fs_size_bytes", 0)) if disc_id > 0 else 0))
			state.pressed.connect(_enqueue_game.bind(entry, disc_entry, systemid))
		else:
			# The index is on disk, so these keep listing with the server down.
			# The row is the only place that can say so: the unreachable toast is
			# long gone by the time you have scrolled to the one you wanted.
			state.text = String.chr(MenuIcons.SYNC_OFF)
			state.add_theme_color_override("font_color", MenuIcons.TINT_MUTED)
			state.tooltip_text = "RomM is unreachable — this title is on the server only"
			state.disabled = true
			row.modulate = UNREACHABLE_DIM
	elif disc_missing and romm_client.is_reachable():
		# The board is here and its disc is not (evicted for space, or the first run stopped between
		# the two): the game cannot start, so the row offers what is missing and not the delete.
		state.add_theme_font_size_override("font_size", 44)
		state.text = String.chr(MenuIcons.DOWNLOAD)
		state.add_theme_color_override("font_color", MenuIcons.TINT_DOWNLOAD)
		state.tooltip_text = "Download the disc (%s)" % ByteSize.human(int(disc_entry.get("fs_size_bytes", 0)))
		state.pressed.connect(func() -> void: romm_downloader.enqueue(disc_entry, systemid))
	else:
		state.add_theme_font_size_override("font_size", 40)
		var forever := source == "local"
		state.text = String.chr(MenuIcons.DELETE_FOREVER if forever else MenuIcons.DELETE)
		state.add_theme_color_override("font_color", MenuIcons.TINT_DELETE)
		state.tooltip_text = "Delete permanently" if forever else "Delete local copy"
		state.pressed.connect(_on_rom_delete_pressed.bind(index, state))

	# ── Cover ───────────────────────────────────────────────────────────────
	# A scraped label beats RomM's cover, which is a screenshot on most servers;
	# the cover fills in until the label is scraped or while it is decoding.
	cover.texture = null
	if not local_path.is_empty():
		# Mipmapped: these are photographic scans read at a glancing angle in VR.
		# Was MediaDimensions.load_label_texture, which decoded and generated mips
		# inline with no cache at all — 4.1 ms per row on every scroll step.
		cover.texture = scraped_art.get_or_request(
			systemid, local_path, "label", LABEL_BOX, true)
	if cover.texture == null and rom_id > 0:
		cover.texture = romm_art.get_or_request(rom_id, str(entry.get("cover_small", "")), systemid)
	cover.visible = cover.texture != null

	# ── Launch ──────────────────────────────────────────────────────────────
	if not local_path.is_empty():
		var spawn := func(options: Dictionary) -> void:
			if romm_cache != null:
				romm_cache.touch(systemid,
					RommCacheManifest.relative_path(systemid, local_path))
			spawn_cartridge_requested.emit(local_path, label, systemid, options)
		if not local_disc.is_empty():
			# Two things to take out of the box: the board and its disc.
			hold.clicked.connect(_show_arcade_game_choice.bind(label, spawn, local_disc, systemid))
		else:
			hold.clicked.connect(spawn.bind({}))
		# Held for a second: choose the shell and the body before it spawns.
		hold.hold_enabled = _has_spawn_options(systemid)
		hold.held.connect(_show_cart_spawn_options.bind(systemid, label, spawn, local_path))
	elif romm_client.is_reachable():
		# Not downloaded yet — tapping the title fetches it, same as the icon.
		main.pressed.connect(_enqueue_game.bind(entry, disc_entry, systemid))
	else:
		main.disabled = true

	# ── Trailing cluster ────────────────────────────────────────────────────
	# A Satellaview memory pack is a MEDIUM, not a game, and half this cluster is
	# about games. Worked out before the buttons rather than beside each one,
	# because more than one of them asks.
	var is_pack: bool = systemid == "satellaview" and not local_path.is_empty() \
			and BsxPack.is_pack_path(local_path)
	var is_medium := is_pack and BsxPack.is_medium_path(local_path)

	var meta := _romm_row_meta(systemid, local_path)
	var game: Dictionary = meta["game"]
	detail.text = String.chr(MenuIcons.GAMEPAD)
	# Not for a pack: there is no game to describe. A pack whose filename happens
	# to match a catalog entry would otherwise offer that game's page, which is a
	# different thing than the medium in front of you.
	detail.visible = not game.is_empty() and not is_medium
	if detail.visible:
		detail.pressed.connect(_show_game_detail_panel.bind(game, systemid, local_path))

	# The game's saves and achievements, the same page the cartridge's own menu
	# shows — reachable here so you can look before you spawn anything. Needs a
	# local ROM: a save is keyed by the file's path, and a title that is still only
	# on the server has none on this device.
	saves.text = String.chr(MenuIcons.CARD_SAVES)
	saves.visible = not local_path.is_empty()
	saves.tooltip_text = "Saves and achievements"
	if not local_path.is_empty():
		saves.pressed.connect(
			_show_game_saves_panel.bind(systemid, local_path, label))

	# ── Memory packs ────────────────────────────────────────────────────────
	# A pack is called by what is WRITTEN ON IT, read out of its own header, not
	# by its filename. The two are unrelated: a pack downloaded from the server
	# arrives named for the broadcast that filled it, and one minted here is named
	# whatever kept it unique on disk. An unused pack says so rather than showing
	# the placeholder title a blank carries.
	# A pack is named by EVERY programme written on it, not by the first: several
	# live on one medium, and naming it after block 0 leaves the rest invisible.
	if is_medium:
		main.set_marquee_text("  " + BsxPack.display_name(local_path))
	# Set on every bind, not only when true: rows are pooled, and a pack's button
	# left visible would offer a pack's contents for whatever title recycles here.
	pack.text = String.chr(MenuIcons.BSX_PACK_CONTENTS)
	pack.visible = is_pack
	pack.tooltip_text = "What is written on this pack"
	if is_pack:
		pack.pressed.connect(_show_pack_contents_panel.bind(local_path))

	var has_manual: bool = meta["has_manual"]
	var manual_path: String = meta["manual_path"]
	manual.text = String.chr(MenuIcons.BOOK)
	manual.visible = has_manual
	if has_manual:
		manual.pressed.connect(spawn_manual_requested.emit.bind(manual_path))

	# Scraping hashes the local file, so it needs one on disk. Not for a .bs pack:
	# ScreenScraper has no entry for a medium, and a pack's hash changes every
	# time the player downloads onto it, so there is nothing stable to match.
	# disabled is reset here or a mid-scrape scroll leaves it stuck on whichever
	# row later reuses this pooled button.
	scrape.visible = not local_path.is_empty() and not is_medium
	var queued := scrape.visible and scrape_queue != null and scrape_queue.is_queued(local_path)
	if queued:
		scrape.text = "⏳"
		scrape.tooltip_text = "Waiting in the scrape queue"
	elif ScrapeQueue.is_scraped(meta["game"]):
		scrape.text = String.chr(MenuIcons.RESCRAPE)
		scrape.tooltip_text = "Scraped already. Scrape again from ScreenScraper"
	else:
		scrape.text = String.chr(MenuIcons.SCRAPE)
		scrape.tooltip_text = "Scrape artwork and details from ScreenScraper"
	scrape.disabled = queued
	if scrape.visible and not queued:
		scrape.pressed.connect(_scrape_ui.on_scrape_pressed.bind(local_path, systemid))


## Two-stage delete: the first press arms it, the second within 3 s commits.
## A single mis-tap must never delete a 4 GB download, and every
## Viewport2Din3D click already fires twice.
func _on_rom_delete_pressed(index: int, state: Button) -> void:
	if index < 0 or index >= _romm_rows.size():
		return
	var model: Dictionary = _romm_rows[index]
	var local_path := str(model["path"])
	if local_path.is_empty():
		return

	if _romm_delete_armed != index:
		_romm_delete_armed = index
		if state != null:
			state.text = String.chr(MenuIcons.ERROR)
		var forever := str(model["source"]) == "local"
		Activity.note("Tap again to %s" % ("delete permanently" if forever else "delete local copy"), ActivityLog.Tone.INFO, 3.0)
		get_tree().create_timer(3.0).timeout.connect(func() -> void:
			if _romm_delete_armed == index:
				_romm_delete_armed = -1
				if is_instance_valid(_romm_list):
					_romm_list.rebind_visible()
		)
		return

	_romm_delete_armed = -1
	var systemid := _romm_detail_systemid
	var fname := local_path.get_file()
	var relative := RommCacheManifest.relative_path(systemid, local_path)

	# Read BEFORE the ROM goes, because the artwork lookup keys on the ROM's own
	# basename and the RomM cover on the server id. A hand-copied ROM has no
	# catalog row and yields 0, which matches no cover — correct, it has none.
	var catalog_index := int(model.get("index", -1))
	var rom_id := romm_catalog.rom_id_at(catalog_index) if \
		romm_catalog != null and catalog_index >= 0 else 0
	var metadata := StorageCleanup.metadata_for_rom(systemid, relative, rom_id)

	var removed_group := romm_cache != null \
		and romm_cache.remove_for_file(systemid, relative) >= 0
	if not removed_group and FileAccess.file_exists(local_path):
		DirAccess.remove_absolute(local_path)
	# An arcade game's disc goes with its board: the cache's group for the folder, then the folder.
	var had_disc := false
	if ArcadeDiscs.applies(systemid):
		var disc_path := ArcadeDiscs.disc_for(local_path)
		had_disc = not disc_path.is_empty()
		if had_disc and romm_cache != null:
			romm_cache.remove_for_file(systemid, RommCacheManifest.relative_path(systemid, disc_path))
		ArcadeDiscs.delete_for(local_path)

	# Library row and artwork go with it. Saves deliberately do not: a game can be
	# fetched again and a save cannot, so orphaned saves are surfaced by the
	# Clean up sweep as their own explicitly-confirmed category instead.
	var freed := StorageCleanup.purge_rom_metadata(systemid, relative, rom_id)
	# The purge edited gamelist.json through its own manager, so this view's
	# cached copy is now a frame behind the disk.
	if gamelist_manager != null:
		gamelist_manager.invalidate(systemid)

	Activity.note("Deleted %s%s%s" % [fname, " and its disc" if had_disc else "",
		"" if metadata.is_empty() else " and %d metadata file%s (%s)" % [
			metadata.size(), "" if metadata.size() == 1 else "s",
			ByteSize.human(freed)]], ActivityLog.Tone.INFO, 2.5)
	_romm_meta_cache.clear()
	_invalidate_local_scan(systemid)
	_rebuild_romm_rows()


## Gamelist entry and manual path for a row. Memoized because the raw form is a
## linear scan of gamelist.json plus two file_exists calls, run per row on every
## bind — which is every scroll step and, previously, every download progress tick.
func _romm_row_meta(systemid: String, local_path: String) -> Dictionary:
	if local_path.is_empty():
		return {"game": {}, "manual_path": "", "has_manual": false}
	if _romm_meta_cache.has(local_path):
		return _romm_meta_cache[local_path]

	var manual_path := RomLibrary.scraped_manual_path(systemid, local_path.get_file())
	var meta := {
		"game": gamelist_manager.get_game_for_rom(systemid, local_path),
		"manual_path": manual_path,
		"has_manual": FileAccess.file_exists(manual_path),
	}
	_romm_meta_cache[local_path] = meta
	return meta


## A row's regions: RomM's for a server row, else the region the gamelist holds
## for that file — the only source a local-only file has.
func _row_regions(cat_index: int, systemid: String, local_path: String) -> PackedStringArray:
	var regions: PackedStringArray = romm_catalog.regions_at(cat_index) \
		if cat_index >= 0 else PackedStringArray()
	if not regions.is_empty() or local_path.is_empty():
		return regions
	var game: Dictionary = _romm_row_meta(systemid, local_path)["game"]
	var region := str(_rom_entry_for(game, local_path).get("region", ""))
	if not region.is_empty():
		regions.append(region)
		return regions
	# Nothing scraped says (a game never scraped, a disc its entry does not list):
	# the file's own name, "Crash Bandicoot 3 (Japan).chd".
	return MenuIcons.regions_in_name(_row_filename(local_path, {}))


## The name a row's disc number is read off: the local file's where there is one,
## with its folder, since a disc nested as "Game (Disc 1)/Game.cue" is numbered
## there and not on the leaf; else the name RomM holds the ROM under.
static func _row_filename(local_path: String, entry: Dictionary) -> String:
	if local_path.is_empty():
		return str(entry.get("fs_name", ""))
	return local_path.get_base_dir().get_file().path_join(local_path.get_file())


## The entry in a game's "roms" for one file, or {} when the game does not list it.
static func _rom_entry_for(game: Dictionary, local_path: String) -> Dictionary:
	for rom: Dictionary in game.get("roms", []):
		if str(rom.get("path", "")).get_file() == local_path.get_file():
			return rom
	return {}


## Rows are recycled, so every connection from the previous bind must go.
static func _disconnect_all(sig: Signal) -> void:
	for c: Dictionary in sig.get_connections():
		sig.disconnect(c["callable"])


## The Books tab's servers, in chip order: the pref that names the side, its name,
## its mark, the browser's script. A server's config says whether it is set up.
func _book_servers() -> Array[Dictionary]:
	return [
		{"source": AppPrefs.BOOKS_KAVITA, "name": "Kavita", "mark": MenuIcons.kavita_mark(),
			"script": "res://Scripts/UI/spawn_menu/kavita_browser.gd", "config": KavitaConfig.new()},
		{"source": AppPrefs.BOOKS_KOMGA, "name": "Komga", "mark": MenuIcons.komga_mark(),
			"script": "res://Scripts/UI/spawn_menu/komga_browser.gd", "config": KomgaConfig.new()},
	]


func _browser_of(source: String) -> Node:
	return _kavita_browser if source == AppPrefs.BOOKS_KAVITA else _komga_browser


func _set_browser_of(source: String, browser: Node) -> void:
	if source == AppPrefs.BOOKS_KAVITA:
		_kavita_browser = browser
	else:
		_komga_browser = browser


func _populate_books_tab() -> void:
	if not _books_vbox:
		return
	var servers := _book_servers()
	# Kept across rebuilds, so a download carries on while the tab repopulates.
	for server: Dictionary in servers:
		var kept := _browser_of(str(server.source))
		if is_instance_valid(kept) and kept.get_parent() == _books_vbox:
			_books_vbox.remove_child(kept)
	# Out now, not at the frame's end: the new row is found by this name.
	# Above the list where the tab has a head (a suite's bare list has none).
	var head: Control = _books_head if is_instance_valid(_books_head) else _books_vbox
	var old_chips := head.get_node_or_null("BookSources")
	if old_chips != null:
		head.remove_child(old_chips)
		old_chips.queue_free()
	_clear_vbox(_books_vbox)
	# With a server set up (Kavita, Komga) the tab has a side for each, picked on
	# a row of chips under the media's own: the books folder, and the servers. Each
	# has the page to itself (Kavita was under every book of the folder, a long
	# scroll away).
	var sides: Array[Dictionary] = []
	for server: Dictionary in servers:
		server.config.load_config()
		if server.config.is_configured():
			sides.append(server)
	var two_sides := not sides.is_empty()
	# The side shown: the last one picked, if it is still set up, else the folder.
	var shown_source := AppPrefs.BOOKS_LOCAL
	for server: Dictionary in sides:
		if AppPrefs.books_source == str(server.source):
			shown_source = str(server.source)
	if two_sides:
		var chips := HBoxContainer.new()
		chips.name = "BookSources"
		chips.add_theme_constant_override("separation", int(MenuTheme.metric(&"gap")))
		var chip_rows: Array = [[AppPrefs.BOOKS_LOCAL, "On this device", null]]
		for server: Dictionary in sides:
			chip_rows.append([server.source, server.name, server.mark])
		for side: Array in chip_rows:
			var chip := ChipBar.plain_chip(str(side[1]), side[2] as Texture2D, true)
			chip.name = str(side[0])
			chip.set_pressed_no_signal(str(side[0]) == shown_source)
			chip.pressed.connect(func() -> void:
				# Pressed again on the side showing: it stays on, nothing is built again.
				if AppPrefs.books_source == str(side[0]):
					chip.set_pressed_no_signal(true)
					return
				AppPrefs.set_books_source(str(side[0]))
				_populate_books_tab.call_deferred())
			chips.add_child(chip)
		head.add_child(chips)
		head.move_child(chips, 0)
	var books: Array[Dictionary] = []
	if shown_source == AppPrefs.BOOKS_LOCAL:
		books = RomLibrary.scan_books()
	if shown_source != AppPrefs.BOOKS_LOCAL:
		pass
	elif books.is_empty():
		var hint := Label.new()
		hint.text = "No books found in the books folder."
		hint.add_theme_color_override("font_color", MenuStyle.COLOR_DESC)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_books_vbox.add_child(hint)
	elif _media_as_tiles():
		_add_media_tiles(_books_vbox, books, MediaTokens.BOOK, "")
	else:
		for book: Dictionary in books:
			var btn := Button.new()
			btn.text = "  📖  " + book["label"]
			btn.custom_minimum_size = Vector2(0, 72)
			btn.add_theme_font_size_override("font_size", 24)
			btn.pressed.connect(spawn_manual_requested.emit.bind(book["path"]))
			_books_vbox.add_child(btn)
	# Each server's side. A browser is in the tree on either side (hidden on the
	# folder's and on another server's), so a download and its covers carry on;
	# hidden too while its server is not set up.
	for server: Dictionary in servers:
		var source := str(server.source)
		var on_it := source == shown_source
		var browser := _browser_of(source)
		if not is_instance_valid(browser):
			browser = (load(str(server.script)) as GDScript).new() as Node
			_set_browser_of(source, browser)
			# A book downloaded from a server stands in its tile as a book of this tab does.
			browser.set("tile_host", self)
			browser.connect("book_selected", spawn_server_book_requested.emit)
			browser.set("shown", on_it)
			_books_vbox.add_child(browser)
		else:
			browser.set("shown", on_it)
			_books_vbox.add_child(browser)
			browser.call("refresh")
		if is_instance_valid(_books_head):
			browser.call("pin_head", _books_head)
	print("[SpawnView] Books: %s" % (("%s's side" % shown_source.capitalize()) if shown_source != AppPrefs.BOOKS_LOCAL else
		("the books folder, a server on the other chips" if two_sides else "the books folder")))


## The Videos / DVDs / Cassettes / CDs tabs when a media server is set up (OPTIONS > Connectors):
## a row of chips (On this device | Jellyfin | Subsonic) picks the side, as the Books tab does for
## Kavita and Komga. A browser is kept in the tree on either side, hidden when not showing, so a
## download carries on; with no server set up the tab is its folder alone, as it was.
## `local` fills the folder's list (it clears the tab's box first).
var _media_browsers: Dictionary = {}


func _media_servers(kind: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = [{"side": "jellyfin", "name": "Jellyfin", "mark": MenuIcons.jellyfin_mark(),
		"config": JellyfinConfig.new()}]
	# Subsonic is music only; the Posters tab takes its covers too.
	if RemoteDownloads.is_audio(kind) or kind == MediaServerBrowser.POSTER:
		out.append({"side": "subsonic", "name": "Subsonic", "mark": MenuIcons.navidrome_mark(),
			"config": SubsonicConfig.new()})
	# The Posters tab also takes the comic and book servers' covers (their own browsers, in poster mode).
	if kind == MediaServerBrowser.POSTER:
		for book_server: Dictionary in _book_servers():
			out.append({"side": str(book_server.source), "name": book_server.name, "mark": book_server.mark,
				"config": book_server.config, "script": book_server.script})
		# RomM's game covers: the live connection (its password is not kept on disk, so it is never reloaded here) and the
		# synced indexes; a switch and an address are all it needs, covers are served with no sign-in.
		if romm_config != null:
			out.append({"side": "romm", "name": "RomM", "mark": MenuIcons.romm_mark(), "config": romm_config,
				"script": "res://Scripts/UI/spawn_menu/romm_poster_browser.gd", "live": true})
	return out


## What each media tab last showed of the servers (which were set up): "tab" -> "jellyfin,subsonic".
var _media_sig: Dictionary = {}


## The servers of `kind` that are set up (OPTIONS > Connectors), read from their files afresh.
func _servers_set_up(kind: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for server: Dictionary in _media_servers(kind):
		if bool(server.get("live", false)):
			if _romm_shown() and _offers_posters(kind, server):
				out.append(server)
			continue
		server.config.load_config()
		if server.config.is_configured() and _offers_posters(kind, server):
			out.append(server)
	return out


func _media_signature(kind: String) -> String:
	var names: Array[String] = []
	for server: Dictionary in _servers_set_up(kind):
		names.append(str(server.side))
	return ",".join(names)


## The tab is on screen again (the player was in OPTIONS): a server switched on or off there is not seen by a tab that is
## already the one showing (tab_changed does not fire for it), so each media tab whose servers changed is built again. Only
## then: a rebuild lists the folder again.
func _refresh_media_sides() -> void:
	for row: Array in [["videos", MediaSplitter.VHS, _populate_videos_tab], ["dvds", MediaSplitter.DVD, _populate_dvds_tab],
			["cds", MediaSplitter.CD, _populate_cds_tab], ["cassettes", MediaSplitter.CASSETTE, _populate_tapes_tab],
			["records", MediaSplitter.RECORD, _populate_records_tab], ["posters", MediaServerBrowser.POSTER, _populate_posters_tab]]:
		var sig := _media_signature(str(row[1]))
		if _media_sig.get(str(row[0]), sig) != sig:
			print("[SpawnView] %s: the servers set up changed (%s -> %s), the tab is built again" % [row[0], _media_sig[row[0]], sig])
			(row[2] as Callable).call()


func _populate_media_tab(vbox: VBoxContainer, tab: String, kind: String, local: Callable) -> void:
	if not vbox:
		return
	for key: Variant in _media_browsers:
		var kept: Variant = _media_browsers[key]
		if is_instance_valid(kept) and (kept as Node).get_parent() == vbox:
			vbox.remove_child(kept as Node)
	# Out now, not at the frame's end: the new row takes the name.
	var old_chips := vbox.get_node_or_null("MediaSources")
	if old_chips != null:
		vbox.remove_child(old_chips)
		old_chips.queue_free()
	var old_hint := vbox.get_node_or_null("MediaHint")
	if old_hint != null:
		vbox.remove_child(old_hint)
		old_hint.queue_free()
	var sides: Array[Dictionary] = _servers_set_up(kind)
	_media_sig[tab] = _media_signature(kind)
	# Switched on but with nothing to sign in with: the server would silently not appear, so say why.
	var unsigned: Array[String] = []
	for server: Dictionary in _media_servers(kind):
		if bool(server.get("live", false)):
			continue
		server.config.load_config()
		if bool(server.config.enabled) and not server.config.is_configured() and _offers_posters(kind, server):
			unsigned.append(str(server.name))
			print("[SpawnView] %s: %s is switched on but has no sign-in (server %s, token %s)" % [tab, server.name,
				"set" if not str(server.config.base_url).is_empty() else "empty", "set" if server.config.is_configured() else "empty"])
	var hint: Control = null
	if not unsigned.is_empty():
		hint = MenuStyle.hint("%s switched on but not signed in: OPTIONS > Connectors, enter the server and sign in." % " and ".join(unsigned))
		hint.name = "MediaHint"
	var shown_side := AppPrefs.MEDIA_SIDE_LOCAL
	for server: Dictionary in sides:
		if AppPrefs.media_side(tab) == str(server.side):
			shown_side = str(server.side)
	if shown_side == AppPrefs.MEDIA_SIDE_LOCAL:
		local.call()
	else:
		_clear_vbox(vbox)
	if hint != null:
		vbox.add_child(hint)
		vbox.move_child(hint, 0)
	# A server no longer set up: a browser kept from when it was is let go (out of the tree as the rest were).
	var live: Array[String] = []
	for server: Dictionary in sides:
		live.append("%s|%s" % [tab, server.side])
	for key: Variant in _media_browsers.keys():
		if str(key).begins_with(tab + "|") and not live.has(str(key)):
			var stale: Variant = _media_browsers[key]
			if is_instance_valid(stale):
				(stale as Node).queue_free()
			_media_browsers.erase(key)
	if sides.is_empty():
		return
	var chips := HBoxContainer.new()
	chips.name = "MediaSources"
	chips.add_theme_constant_override("separation", int(MenuTheme.metric(&"gap")))
	var chip_rows: Array = [[AppPrefs.MEDIA_SIDE_LOCAL, "On this device", null]]
	for server: Dictionary in sides:
		chip_rows.append([server.side, server.name, server.get("mark")])
	for side: Array in chip_rows:
		var chip := ChipBar.plain_chip(str(side[1]), side[2] as Texture2D, true)
		chip.name = str(side[0])
		chip.set_pressed_no_signal(str(side[0]) == shown_side)
		chip.pressed.connect(func() -> void:
			if AppPrefs.media_side(tab) == str(side[0]):
				chip.set_pressed_no_signal(true)
				return
			AppPrefs.set_media_side(tab, str(side[0]))
			_populate_media_tab.call_deferred(vbox, tab, kind, local))
		chips.add_child(chip)
	vbox.add_child(chips)
	vbox.move_child(chips, 0)
	if hint != null:
		vbox.move_child(hint, 0)
	for server: Dictionary in sides:
		var key := "%s|%s" % [tab, server.side]
		var on_it := str(server.side) == shown_side
		var browser: Node = _media_browsers.get(key) as Node
		if not is_instance_valid(browser):
			if server.has("script"):
				# Kavita / Komga on the Posters tab: the Books tab's browser, in poster mode.
				browser = (load(str(server.script)) as GDScript).new() as Node
				browser.set("poster_mode", true)
				if bool(server.get("live", false)):
					browser.set("config", romm_config)
					browser.set("art", romm_art)
				browser.connect("poster_requested", spawn_poster_requested.emit)
				browser.set("shown", on_it)
			else:
				var typed := MediaServerBrowser.new()
				typed.server = str(server.side)
				typed.kind = kind
				typed.shown = on_it
				typed.carriers_requested.connect(_on_media_carriers)
				typed.poster_requested.connect(spawn_poster_requested.emit)
				browser = typed
			_media_browsers[key] = browser
			vbox.add_child(browser)
		else:
			browser.set("shown", on_it)
			vbox.add_child(browser)
			browser.call("refresh")
	print("[SpawnView] %s: %s" % [tab, "the folder" if shown_side == AppPrefs.MEDIA_SIDE_LOCAL else shown_side.capitalize() + "'s side"])


## A title streamed from a server: each carrier of it (a film is one, a season several) is spawned
## as the tab's object. The manifest is the carrier's file, so everything after is as for a local one.
func _on_media_carriers(kind: String, carriers: Array) -> void:
	# Discs of a set share a case (a box each when there are more than one holds).
	if MediaSets.capacity(kind) > 0 and carriers.size() > 1:
		var boxes := MediaSets.boxes(kind, carriers)
		for i in boxes.size():
			var paths := PackedStringArray()
			for carrier: Dictionary in boxes[i]:
				paths.append(str(carrier.path))
			var title := MediaSets.box_title(str((boxes[i][0] as Dictionary).get("set_title", "")), i + 1, boxes.size())
			spawn_media_set_requested.emit(kind, paths, title)
		return
	for carrier: Dictionary in carriers:
		var path := str(carrier.path)
		match kind:
			MediaSplitter.VHS:
				spawn_video_requested.emit(path)
			MediaSplitter.DVD:
				spawn_media_case_requested.emit("dvd", path)
			MediaSplitter.CD:
				spawn_media_case_requested.emit("cd", path)
			MediaSplitter.CASSETTE:
				spawn_cassette_requested.emit(path)
			MediaSplitter.RECORD:
				spawn_record_requested.emit(path)


func _populate_videos_tab() -> void:
	_populate_media_tab(_videos_vbox, "videos", MediaSplitter.VHS, _populate_videos_local)


func _populate_videos_local() -> void:
	if not _videos_vbox:
		return
	_clear_vbox(_videos_vbox)
	var videos := RomLibrary.scan_videos()
	if videos.is_empty():
		var hint := Label.new()
		hint.text = "No videos found in videos folder."
		hint.add_theme_color_override("font_color", MenuStyle.COLOR_DESC)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_videos_vbox.add_child(hint)
		return
	_add_media_list(_videos_vbox, videos, "📼", spawn_video_requested, RomLibrary.default_videos_root(), "",
		MediaTokens.VIDEO)
	_videos_vbox.add_child(MenuStyle.spacer(8))


func _populate_dvds_tab() -> void:
	_populate_media_tab(_dvds_vbox, "dvds", MediaSplitter.DVD, _populate_dvds_local)


func _populate_dvds_local() -> void:
	if not _dvds_vbox:
		return
	_clear_vbox(_dvds_vbox)
	var dvds := RomLibrary.scan_dvds()
	if dvds.is_empty():
		var hint := Label.new()
		hint.text = "No DVD images found in dvd folder."
		hint.add_theme_color_override("font_color", MenuStyle.COLOR_DESC)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_dvds_vbox.add_child(hint)
		return
	_add_media_list(_dvds_vbox, dvds, "💿", spawn_dvd_requested, RomLibrary.default_dvd_root(), "dvd",
		MediaTokens.DVD)
	_dvds_vbox.add_child(MenuStyle.spacer(8))


func _populate_cds_tab() -> void:
	_populate_media_tab(_cds_vbox, "cds", MediaSplitter.CD, func() -> void:
		_populate_music_vbox(_cds_vbox, "💿", spawn_cd_requested, "cd", MediaTokens.CD))


func _populate_tapes_tab() -> void:
	_populate_media_tab(_tapes_vbox, "cassettes", MediaSplitter.CASSETTE, func() -> void:
		_populate_music_vbox(_tapes_vbox, "🎵", spawn_cassette_requested, "", MediaTokens.CASSETTE))


func _populate_records_tab() -> void:
	_populate_media_tab(_records_vbox, "records", MediaSplitter.RECORD, func() -> void:
		_populate_music_vbox(_records_vbox, "🎶", spawn_record_requested, "", MediaTokens.RECORD))


## Shared list builder for the CDs / Tapes / Records tabs — all three list the same
## music albums, differing only in the icon and which spawn signal a row fires.
func _populate_music_vbox(vbox: VBoxContainer, icon: String, sig: Signal, case_kind := "", medium := "") -> void:
	if not vbox:
		return
	_clear_vbox(vbox)
	var albums := RomLibrary.scan_music()
	if albums.is_empty():
		var hint := Label.new()
		hint.text = "No music found in music folder."
		hint.add_theme_color_override("font_color", MenuStyle.COLOR_DESC)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vbox.add_child(hint)
		return
	_add_media_list(vbox, albums, icon, sig, RomLibrary.default_music_root(), case_kind, medium)
	vbox.add_child(MenuStyle.spacer(8))


## Height of one pooled media row: the 72 px button plus the tab's 14 px separation.
const MEDIA_ROW_HEIGHT := 86

## A library tab's rows as ONE pooled list (VirtualRowList): a few dozen rows bound to whatever is on screen, however many
## files the folder holds. Building a Control row per file (three Controls each, rebuilt on every visit) froze and then
## crashed a Quest on a videos folder of 1000+ files once the render thread was separate (v0.14.0); 10 files and 10 000
## now cost the same. Each row reads its item from meta when pressed, as a pooled row is re-bound to another file.
## `case_kind` ("cd", "dvd") gives each row a case button: the thing in the case it comes in (MediaCaseArt).
func _add_media_list(vbox: VBoxContainer, items: Array, icon: String, sig: Signal, root: String,
		case_kind := "", medium := "") -> void:
	if not medium.is_empty() and _media_as_tiles():
		_add_media_tiles(vbox, items, medium, root)
		return
	print("[SpawnView] %s: %d item(s), pooled" % [root.get_file(), items.size()])
	var list := VirtualRowList.new()
	list.row_height = MEDIA_ROW_HEIGHT
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.set_row_builder(func() -> Control: return _build_blank_media_row(sig, root, case_kind))
	list.set_row_binder(func(row: Control, i: int) -> void:
		_bind_media_row(row, items[i] as Dictionary, icon))
	vbox.add_child(list)
	list.set_row_count(items.size())


# ── Media as tiles ────────────────────────────────────────────────────────────
#
# In a theme with `spawn_tiles` a book, a tape, a disc, a record and a poster are
# tiles as a game is: its picture until the thing itself stands in the tile's
# box, and pressed, the thing flies out to the room. Each tile stands for a
# MediaTokens token, so everything a spawn tile does (its baked picture, the
# thing in its box, the copy kept of it, the flight) is the same code. The grid
# is pooled, as the rows were: a few dozen tiles bound to what is on screen.

const MEDIA_TILE_GAP := 10
const META_MEDIA_PATH := &"path"


func _media_as_tiles() -> bool:
	return MenuTheme.flag(&"spawn_tiles") and _thumbs != null


## The kind of thing a medium's tile shows and a press on it gives. A CD or a
## DVD is in its case, unless the player's games give the bare disc
## (AppPrefs.tile_spawns_disc, the games toolbar's button): one rule for both.
static func media_tile_kind(medium: String) -> String:
	var cased := MediaTokens.case_of(medium)
	return medium if cased.is_empty() or AppPrefs.tile_spawns_disc else cased


## The other form of the same medium, on the tile's corner button, or "".
static func media_other_kind(medium: String) -> String:
	var cased := MediaTokens.case_of(medium)
	if cased.is_empty():
		return ""
	return cased if AppPrefs.tile_spawns_disc else medium


func _add_media_tiles(vbox: VBoxContainer, items: Array, medium: String, root: String) -> void:
	print("[SpawnView] %s: %d item(s), as tiles" % [medium, items.size()])
	var list := VirtualRowList.new()
	list.gap = Vector2(MEDIA_TILE_GAP, MEDIA_TILE_GAP)
	list.row_height = int(SPAWN_TILE.y) + MEDIA_TILE_GAP
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.set_row_builder(func() -> Control: return _build_media_tile(medium, root))
	list.set_row_binder(func(tile: Control, i: int) -> void:
		_bind_media_tile(tile as Button, items[i] as Dictionary, medium))
	var fit := func() -> void:
		if is_instance_valid(list) and list.size.x > 0.0:
			list.columns = maxi(1, int(floor((list.size.x + MEDIA_TILE_GAP) / (SPAWN_TILE.x + MEDIA_TILE_GAP))))
	list.resized.connect(fit)
	# Only what is on screen is asked for: a folder of a thousand tapes scrolled
	# through must not leave a thousand pictures waiting to be made.
	list.window_moved.connect(func() -> void:
		if not is_instance_valid(list) or _thumbs == null:
			return
		var wanted: Array = []
		for i: int in list.visible_indices():
			if i >= 0 and i < items.size():
				var path := str((items[i] as Dictionary).get("path", ""))
				wanted.append("token:" + MediaTokens.make(media_tile_kind(medium), path))
		_thumbs.keep_only(wanted))
	vbox.add_child(list)
	fit.call()
	list.set_row_count(items.size())


## One blank tile of a media grid: what it shows is bound later, and bound again
## as the list scrolls (_bind_media_tile).
func _build_media_tile(medium: String, root: String) -> Control:
	var btn := Button.new()
	btn.pressed.connect(func() -> void:
		var token := str(btn.get_meta(META_SPAWN_TOKEN, ""))
		if not token.is_empty():
			spawn_requested.emit(token))
	if not root.is_empty():
		var del := Button.new()
		del.name = "Delete"
		del.theme_type_variation = &"QuietButton"
		del.focus_mode = Control.FOCUS_NONE
		del.custom_minimum_size = Vector2(38, 38)
		del.add_theme_font_override("font", MenuIcons.symbols())
		del.add_theme_font_size_override("font_size", 24)
		del.add_theme_color_override("font_color", MenuIcons.TINT_DELETE)
		del.text = String.chr(MenuIcons.DELETE_FOREVER)
		del.tooltip_text = "Delete permanently"
		del.pressed.connect(func() -> void:
			_on_media_delete_pressed(str(btn.get_meta(META_MEDIA_PATH, "")), root, del))
		btn.set_meta(&"media_delete", del)
	if not media_other_kind(medium).is_empty():
		var other := Button.new()
		other.name = "Other"
		other.theme_type_variation = &"QuietButton"
		other.focus_mode = Control.FOCUS_NONE
		other.custom_minimum_size = Vector2(38, 38)
		var bare := media_other_kind(medium) == medium
		if bare:
			other.add_theme_font_override("font", MenuIcons.symbols())
			other.add_theme_font_size_override("font_size", 24)
			other.text = String.chr(MenuIcons.CASE)
			other.tooltip_text = "The disc by itself"
		else:
			other.icon = MenuIcons.case_icon("tall" if medium == MediaTokens.DVD else "square")
			other.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			other.add_theme_constant_override("icon_max_width", 24)
			other.tooltip_text = "In its case"
		# What flies out of this tile is then a copy of the other form, and the
		# tile keeps what stands in it (MenuTileStage.note_press, same = false).
		other.button_down.connect(func() -> void:
			var stage := _spawn_stage_for(btn)
			if stage != null:
				stage.note_press(btn, false))
		other.pressed.connect(func() -> void:
			var path := str(btn.get_meta(META_MEDIA_PATH, ""))
			if not path.is_empty():
				spawn_requested.emit(MediaTokens.make(media_other_kind(medium), path)))
		btn.set_meta(&"media_other", other)
	return btn


## Show `item` on a pooled tile: the first time, the tile is made a spawn tile
## for its token; after that only what it stands for changes.
func _bind_media_tile(btn: Button, item: Dictionary, medium: String) -> void:
	var path := str(item.get("path", ""))
	var label := str(item.get("label", path.get_file()))
	var token := MediaTokens.make(media_tile_kind(medium), path)
	var old := str(btn.get_meta(META_SPAWN_TOKEN, ""))
	btn.set_meta(META_MEDIA_PATH, path)
	btn.set_meta(META_SPAWN_TOKEN, token)
	MenuThumbBaker.name_token(token, label)
	if not btn.has_node("TileName"):
		btn.set_meta(META_TILE_TITLE, label)
		btn.tooltip_text = label
		_as_spawn_tile(btn)
		_place_media_corner(btn, (btn.get_meta(&"media_delete") as Button if btn.has_meta(&"media_delete") else null), Control.PRESET_BOTTOM_LEFT)
		_place_media_corner(btn, (btn.get_meta(&"media_other") as Button if btn.has_meta(&"media_other") else null), Control.PRESET_BOTTOM_RIGHT)
	else:
		(btn.get_node("TileName") as Label).text = label
		btn.tooltip_text = label
		var art := btn.get_node("Art") as TextureRect
		if old != token:
			if _spawn_tile_art.has(old):
				(_spawn_tile_art[old] as Array).erase(art)
			if not _spawn_tile_art.has(token):
				_spawn_tile_art[token] = []
			(_spawn_tile_art[token] as Array).append(art)
		art.texture = _thumbs.get_or_request_token(token, false)
		var blank := btn.get_node_or_null("Blank") as Control
		if blank != null:
			blank.visible = art.visible and art.texture == null
		var stage := _spawn_stage_for(btn)
		if stage != null:
			stage.assign_token(btn, btn.get_node("Hole") as Control, art, token)
	# A pooled tile scrolled onto another file must not keep (or lose) the armed
	# warning glyph of the one it showed.
	var del := (btn.get_meta(&"media_delete") as Button if btn.has_meta(&"media_delete") else null)
	if del != null:
		if _media_delete_armed == path and not path.is_empty():
			del.text = String.chr(MenuIcons.ERROR)
			_media_delete_armed_btn = del
		else:
			del.text = String.chr(MenuIcons.DELETE_FOREVER)
			if _media_delete_armed_btn == del:
				_media_delete_armed_btn = null


## A tile of another list on this view's pages (Kavita's books) that stands one
## of the player's media while `token` names one, and shows only its flat picture
## while it is "": the thing stands in the tile's box as on a media tile, and its
## baked picture lands on `art` when it is made (_fill_spawn_tiles). The picture
## there is now is returned, null until one is made. The tile is pooled: called
## at every bind, with whatever the tile stands for now.
func stand_on_tile(tile: Control, hole: Control, art: TextureRect, token: String) -> Texture2D:
	var old := str(tile.get_meta(META_SPAWN_TOKEN, ""))
	tile.set_meta(META_SPAWN_TOKEN, token)
	if old != token:
		if _spawn_tile_art.has(old):
			(_spawn_tile_art[old] as Array).erase(art)
		if not token.is_empty():
			if not _spawn_tile_art.has(token):
				_spawn_tile_art[token] = []
			(_spawn_tile_art[token] as Array).append(art)
	if not art.has_meta(&"_stands_watched"):
		art.set_meta(&"_stands_watched", true)
		art.tree_exiting.connect(func() -> void:
			var mine := str(tile.get_meta(META_SPAWN_TOKEN, ""))
			if _spawn_tile_art.has(mine):
				(_spawn_tile_art[mine] as Array).erase(art))
	# A tile that stood nothing and stands nothing asks for no stage.
	if not (old.is_empty() and token.is_empty()):
		var stage := _spawn_stage_for(tile)
		if stage != null:
			stage.assign_token(tile, hole, art, token)
		else:
			art.visible = true
			hole.visible = false
	if token.is_empty() or _thumbs == null:
		return null
	return _thumbs.get_or_request_token(token, false)


## The stage standing things in the tiles of the list `tile` scrolls in, for a
## tile of another list on this view's pages; null in a flat scene or with live
## 3D off.
func tile_stage(tile: Control) -> MenuTileStage:
	return _spawn_stage_for(tile)


## A tile's small button in a corner of its picture, over the box.
func _place_media_corner(btn: Button, corner_btn: Button, preset: int) -> void:
	if corner_btn == null or corner_btn.get_parent() != null:
		return
	btn.add_child(corner_btn)
	corner_btn.set_anchors_and_offsets_preset(preset as Control.LayoutPreset, Control.PRESET_MODE_MINSIZE, 6)
	corner_btn.offset_top -= SPAWN_TILE_NAME
	corner_btn.offset_bottom -= SPAWN_TILE_NAME


func _build_blank_media_row(sig: Signal, root: String, case_kind := "") -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var spawn_btn := Button.new()
	spawn_btn.name = "Spawn"
	spawn_btn.custom_minimum_size = Vector2(0, 72)
	spawn_btn.add_theme_font_size_override("font_size", 24)
	spawn_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spawn_btn.clip_text = true
	spawn_btn.pressed.connect(func() -> void:
		var path := str(row.get_meta(&"path", ""))
		if not path.is_empty():
			sig.emit(path))
	var del := Button.new()
	del.name = "Delete"
	del.custom_minimum_size = Vector2(76, 72)
	del.add_theme_font_override("font", MenuIcons.symbols())
	del.add_theme_font_size_override("font_size", 40)
	del.add_theme_color_override("font_color", MenuIcons.TINT_DELETE)
	del.tooltip_text = "Delete permanently"
	del.pressed.connect(func() -> void:
		_on_media_delete_pressed(str(row.get_meta(&"path", "")), root, del))
	row.add_child(del)
	if not case_kind.is_empty():
		# The case sits just left of the name, as a game's does on its row.
		var case_btn := Button.new()
		case_btn.name = "Case"
		case_btn.custom_minimum_size = Vector2(66, 72)
		case_btn.icon = MenuIcons.case_icon("tall" if MediaCaseArt.family_of(case_kind) == "keep" else "square")
		case_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		case_btn.add_theme_constant_override("icon_max_width", 26)
		case_btn.add_theme_color_override("icon_normal_color", Color(0.72, 0.72, 0.86))
		case_btn.tooltip_text = "Spawn in its case"
		case_btn.pressed.connect(func() -> void:
			var path := str(row.get_meta(&"path", ""))
			if not path.is_empty():
				spawn_media_case_requested.emit(case_kind, path))
		row.add_child(case_btn)
	row.add_child(spawn_btn)
	return row


func _bind_media_row(row: Control, item: Dictionary, icon: String) -> void:
	var path := str(item.get("path", ""))
	row.set_meta(&"path", path)
	(row.get_node("Spawn") as Button).text = "  %s  %s" % [icon, str(item.get("label", path.get_file()))]
	var del := row.get_node("Delete") as Button
	# A pooled row scrolled onto another file must not keep (or lose) the armed warning glyph of the one it showed.
	if _media_delete_armed == path and not path.is_empty():
		del.text = String.chr(MenuIcons.ERROR)
		_media_delete_armed_btn = del
	else:
		del.text = String.chr(MenuIcons.DELETE_FOREVER)
		if _media_delete_armed_btn == del:
			_media_delete_armed_btn = null


## One library row: the delete button leading, where a ROM row keeps its own, then
## the spawn button taking the rest of the width.
func _add_media_row(vbox: VBoxContainer, spawn_btn: Button, path: String, root: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)

	var del := Button.new()
	del.name = "Delete"
	del.custom_minimum_size = Vector2(76, spawn_btn.custom_minimum_size.y)
	del.add_theme_font_override("font", MenuIcons.symbols())
	del.add_theme_font_size_override("font_size", 40)
	del.add_theme_color_override("font_color", MenuIcons.TINT_DELETE)
	# A rebuild inside the arm window (the CDs tab, armed, then over to Records)
	# must not quietly hand back an innocent-looking trash can — and the new
	# button is the one the timer has to stand down.
	del.text = String.chr(MenuIcons.DELETE_FOREVER)
	if _media_delete_armed == path:
		del.text = String.chr(MenuIcons.ERROR)
		_media_delete_armed_btn = del
	del.tooltip_text = "Delete permanently"
	del.pressed.connect(_on_media_delete_pressed.bind(path, root, del))
	row.add_child(del)

	spawn_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spawn_btn.clip_text = true
	row.add_child(spawn_btn)
	vbox.add_child(row)


## Same two-stage confirm as _on_rom_delete_pressed. Nothing here can be fetched
## again — there is no server copy of a poster or an album — so it is always the
## "permanently" wording and always the DELETE_FOREVER glyph.
##
## Objects already in the room are left alone, as a deleted ROM leaves its
## cartridge: a poster keeps the texture it has loaded, and a tape whose file is
## gone simply will not play. The StorageBox is the verb for removing those.
func _on_media_delete_pressed(path: String, root: String, del: Button) -> void:
	if path.is_empty():
		return

	if _media_delete_armed != path:
		# Arming a second row stands the first one down at once, so there is never
		# more than one warning glyph on screen claiming to be one tap from gone.
		if is_instance_valid(_media_delete_armed_btn):
			_media_delete_armed_btn.text = String.chr(MenuIcons.DELETE_FOREVER)
		_media_delete_armed = path
		_media_delete_armed_btn = del
		_media_delete_serial += 1
		var serial := _media_delete_serial
		del.text = String.chr(MenuIcons.ERROR)
		Activity.note("Tap again to delete permanently", ActivityLog.Tone.INFO, 3.0)
		# The serial, not the path: A armed, B armed, A armed again must not have
		# A's FIRST timer cut its second arm short.
		get_tree().create_timer(3.0).timeout.connect(func() -> void:
			if _media_delete_serial == serial:
				_disarm_media_delete()
		)
		return

	_media_delete_armed = ""
	_media_delete_armed_btn = null
	_media_delete_serial += 1
	var fname := path.get_file()
	if RomLibrary.delete_library_entry(path, root):
		Activity.note("Deleted %s" % fname, ActivityLog.Tone.INFO, 2.5)
	else:
		# A file the player has open elsewhere, or a read-only folder on the card.
		Activity.note("Could not delete %s" % fname, ActivityLog.Tone.INFO, 3.0)

	if _poster_thumb_cache.erase(path):
		_poster_thumb_order.erase(path)
	_refresh_media_tabs(root)


func _disarm_media_delete() -> void:
	if is_instance_valid(_media_delete_armed_btn):
		_media_delete_armed_btn.text = String.chr(MenuIcons.DELETE_FOREVER)
	_media_delete_armed = ""
	_media_delete_armed_btn = null


## Rebuild whichever tabs list `root`. Music is three tabs over one folder, so an
## album deleted from CDs has to leave Tapes and Records too.
func _refresh_media_tabs(root: String) -> void:
	if root == RomLibrary.default_videos_root():
		_populate_videos_tab()
	elif root == RomLibrary.default_dvd_root():
		_populate_dvds_tab()
	elif root == RomLibrary.default_posters_root():
		_populate_posters_tab()
	elif root == RomLibrary.default_music_root():
		_populate_cds_tab()
		_populate_tapes_tab()
		_populate_records_tab()


## Returns the vbox, so a tab whose contents change at runtime can keep hold of
## it and repopulate. The const tabs ignore the return.
func _add_spawn_tab(tabs: TabContainer, tab_title: String, items: Array) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = tab_title
	tabs.add_child(scroll)
	_spawn_tab_scrolls.append(scroll)
	MenuStyle.fat_vscroll_bar(scroll)
	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 14)
	scroll.add_child(vbox)
	# Its rows become tiles whenever it is filled, by whichever function fills it.
	vbox.child_entered_tree.connect(func(_n: Node) -> void: _queue_tile_rows(vbox))
	vbox.add_child(MenuStyle.spacer(10))
	for item: Variant in items:
		vbox.add_child(_spawn_item_button(item))
	return vbox


# ── Spawn rows as tiles ───────────────────────────────────────────────────────
# A tab of things to spawn was a column of 80 px rows of text: "+ Armchair",
# "+ Power Cord (C13)". In a theme with `spawn_tiles` each row is a tile with a
# picture of the thing (MenuThumbBaker builds it the way a press would and
# takes its picture once). The row is still the SAME button, with whatever it
# was wired to do on a press and on a hold: it is restyled and moved into a
# flow, never rebuilt, so every row's behavior is the one it already had.

const SPAWN_TILE := Vector2(176, 178)
const SPAWN_TILE_NAME := 46
const META_SPAWN_TOKEN := &"spawn_token"

## spawn token -> the picture rects of the tiles showing it.
var _spawn_tile_art: Dictionary = {}
## Bake every token's picture here even where the game ships one: only for
## the probe that MAKES the shipped pictures.
var _bake_shipped := false
## Bumped each time a system's card is filled: a fill spread over frames stops
## when its card is filled again.
var _populate_gen := 0
## The last fill that finished (a page is filled when it equals _populate_gen).
var _filled_gen := 0
## The columns waiting to have their rows made into tiles this frame.
var _tile_rows_due: Array[VBoxContainer] = []


## systemid -> SpawnCatalog.items_for(systemid), as last made: 2 ms on a desk for a
## card of 11, 8 on a Quest, in the frame the card opened. Made for every system
## when the Systems tab is filled (its tiles' "N items" badges), before any card
## can be opened, and dropped when the catalog (SpawnCatalog.revision), a mod or
## the outlet region changes what a card reads. A copy is handed out: a page may
## change what it is given.
var _card_items_cache: Dictionary = {}
var _card_items_watched := false
var _card_items_revision := -1


func _card_items(systemid: String) -> Array:
	if not _card_items_watched:
		_card_items_watched = true
		var forget := func(_a: Variant = null) -> void: _card_items_cache.clear()
		Mods.mods_ready.connect(forget)
		Mods.mods_changed.connect(forget)
		Mods.mods_applied.connect(forget)
		AppPrefs.mains_region_changed.connect(forget)
	if _card_items_revision != SpawnCatalog.revision:
		_card_items_revision = SpawnCatalog.revision
		_card_items_cache.clear()
	if not _card_items_cache.has(systemid):
		_card_items_cache[systemid] = SpawnCatalog.items_for(systemid)
	return (_card_items_cache[systemid] as Array).duplicate(true)


## The menu's things are shipped with the game (MenuThumbBaker.SHIPPED_COPIES,
## made by DevTools/room/menu_look_probe --ship --copies), so a headset has a
## copy of each to stand on its tile from the first launch. What it does not ship
## (a mod's things) is built behind the next loading curtain once a tile has
## asked for it: never a walk of every page, which a player paid for whether they
## opened those pages or not (it was 8 s on a Quest, and a minute or more to build).
func _prepare_menu() -> void:
	# On a headset (nothing built in front of the player), the shipped things a
	# running mod changes are built in its look behind this curtain, not left as
	# the shipped primitive until a tile asks and the NEXT launch builds them.
	var headset := MenuThumbBaker.headset_rules()
	# Held through the builds: the room's own curtain lifts as soon as the room is in
	# (a second, on a desk), and prebuild builds only behind one.
	var held := headset and LoadingOverlay.is_active()
	if held:
		LoadingOverlay.begin(MENU_PREP_OWNER, "Building menu preview", 0.5)
	if headset:
		_thumbs.want_changed_things()
		# What a pack with no previews ADDS (a console's model, a GunCon) is on no
		# list: its tile asks for it the first time it is shown, and it is built
		# behind the next curtain. The pages are not walked for it at boot any more
		# (2026-11-29): that walk built a whole menu's worth behind the curtain once
		# per mod list, for one legacy pack's tile, and ran a Quest out of memory.
		var unbaked := ModPreviews.unbaked()
		if not unbaked.is_empty():
			print("[SpawnView] %d running mod(s) ship no previews (%s): their things are built when a tile first asks"
				% [unbaked.size(), ", ".join(unbaked)])
	await _thumbs.prebuild()
	if held:
		LoadingOverlay.end(MENU_PREP_OWNER)


const MENU_PREP_OWNER := &"menu_prep"


## Every token the menu's pages stand for, with every color a tile turns to:
## walks the spawn tabs and each system's page as a player would open them.
## For the ship step (menu_look_probe --copies) and the preview bake
## (DevTools/mods/bake_previews --tokens=walk); never at a player's boot.


## Rows only a headset's menu has: shipped too, though a desk never shows them.
const HEADSET_ONLY_ROWS := [["Keyboard Receiver", "keyboard_receiver"], ["Mouse Receiver", "mouse_receiver"]]


func collect_page_tokens() -> Array:
	var began := Time.get_ticks_msec()
	var tokens := {}
	for row: Array in HEADSET_ONLY_ROWS:
		tokens[str(row[1])] = true
	# A machine that is one game is on no page: its game's tile draws it.
	for token: String in SystemModelRegistry.one_game_tokens():
		tokens[token] = true
	await _until_tiled()
	_collect_tile_tokens(tokens)
	var ids := _system_tab_ids()
	if _systems_browser != null:
		for id: String in ids:
			# The page fills after it opens (a frame or more later): wait for its
			# fill to START before waiting for it to end, or this reads the page
			# before it (34 of 82 system pages were missed that way, NES among them).
			var gen := _populate_gen
			_systems_browser.open_system(id)
			for i in 120:
				if _populate_gen != gen:
					break
				await get_tree().process_frame
			await _until_tiled()
			var before := tokens.size()
			_collect_tile_tokens(tokens)
			print("[SpawnView] collect: %s page, %d things new (populate %s)" % [id, tokens.size() - before,
				"started" if _populate_gen != gen else "NEVER STARTED"])
		_systems_browser.show_home()
	print("[SpawnView] the menu's pages stand for %d things (%d systems, colors included), found in %d ms"
		% [tokens.size(), ids.size(), Time.get_ticks_msec() - began])
	return tokens.keys()


## The tokens of the rows on the pages now built, and every color each can turn
## to. Read off the ROWS (every spawn row carries its token, tile or not): a
## page whose rows were still waiting to be made tiles said nothing when this
## read the tiles (the NES page's, one walk).
func _collect_tile_tokens(into: Dictionary) -> void:
	for node: Node in find_children("*", "Button", true, false):
		var btn := node as Button
		if btn.is_queued_for_deletion():
			continue
		var token := str(btn.get_meta(META_SPAWN_TOKEN, ""))
		# A medium's token names a file of the player's own: never shipped.
		if token.is_empty() or MediaTokens.is_token(token):
			continue
		into[token] = true
		# A power row shows the player's region's model: every region's is shipped.
		for v: Variant in (btn.get_meta(META_POWER_ROW, {}) as Dictionary).get("variants", []):
			var region_token := str((v as Dictionary).get("token", ""))
			if not region_token.is_empty():
				into[region_token] = true
		var variants: Array = btn.get_meta(META_HOLD_VARIANTS, [])
		var token_of: Callable = btn.get_meta(META_HOLD_TOKEN_OF, Callable())
		if not token_of.is_valid():
			continue
		for v in variants.size():
			var other := str(token_of.call("" if v == 0 else str((variants[v] as Dictionary).get("id", ""))))
			if not other.is_empty():
				into[other] = true


## Until the page being filled is filled and its rows are all tiles (10 s at most).
func _until_tiled() -> void:
	var guard := 0
	while (_filled_gen != _populate_gen or not _tile_rows_due.is_empty()) and guard < 720:
		await get_tree().process_frame
		guard += 1
	await get_tree().process_frame


## The baker is told how a spawn token is built (the 3D controller's own code).
## Whether the set `token` pressed now goes onto a R.O.B.: one stands near enough to
## the spot the menu spawns at (RobSets.spawn) with its slots and hands free for it
## (RobSets.fits_on). The controller's, which knows the spot. (token: String) -> bool.
var _rob_near: Callable


func set_rob_near(fn: Callable) -> void:
	_rob_near = fn


## The R.O.B. set tokens: pressed whole, each set keys into a robot nearby.
const ROB_SET_TOKENS: Array[String] = ["rob_gyro_set", "rob_block_set", "rob_gyro_set_hvc", "rob_block_set_hvc"]


## The green line a row's tile carries, or "" (asked as the page is built, and
## again for a R.O.B. set's row while the menu is out: _refresh_good_notes).
func _good_note(token: String) -> String:
	if ROB_SET_TOKENS.has(token) and _rob_near.is_valid() and bool(_rob_near.call(token)):
		return "Goes onto the R.O.B."
	return ""


## Rows whose green line can change while their page stands (the R.O.B. sets').
var _good_note_btns: Array[Button] = []
var _good_note_timer: Timer = null
## How often an open menu asks again (a scan of the robots' group: nothing).
const GOOD_NOTE_POLL := 0.5


func _ensure_good_note_timer() -> void:
	if _good_note_timer != null:
		return
	_good_note_timer = Timer.new()
	_good_note_timer.name = "GoodNoteTimer"
	_good_note_timer.wait_time = GOOD_NOTE_POLL
	_good_note_timer.timeout.connect(_refresh_good_notes)
	add_child(_good_note_timer)
	_good_note_timer.start()


## Give `btn` the green line `good` ("" takes it away): the meta the tile is built
## from, its tooltip, the tile's label once it is a tile, or the row's text.
func _set_good_note(btn: Button, good: String, as_tiles: bool) -> void:
	var was := str(btn.get_meta(META_TILE_GOOD_NOTE, ""))
	if not was.is_empty() and not as_tiles and btn.text.ends_with("      " + was):
		btn.text = btn.text.left(btn.text.length() - ("      " + was).length())
	if good.is_empty():
		if btn.has_meta(META_TILE_GOOD_NOTE):
			btn.remove_meta(META_TILE_GOOD_NOTE)
		if btn.tooltip_text == was:
			btn.tooltip_text = ""
	else:
		btn.set_meta(META_TILE_GOOD_NOTE, good)
		btn.tooltip_text = good
		if not as_tiles:
			btn.text += "      " + good
	var label := btn.get_node_or_null("TileGoodNote") as Label
	if label != null:
		label.text = good
		label.visible = not good.is_empty()
	if good != was:
		var token := str(btn.get_meta(META_SPAWN_TOKEN, btn.name))
		if good.is_empty():
			print("[SpawnMenu] %s: no R.O.B. near the spawn spot with room for the set; the tile's green line is off" % token)
		else:
			print("[SpawnMenu] %s: a R.O.B. is near the spawn spot; the tile says the set goes onto it" % token)


## Ask each R.O.B. set's row again (only while the menu is out and drawn).
func _refresh_good_notes() -> void:
	if not _can_pay():
		return
	var kept: Array[Button] = []
	for btn: Button in _good_note_btns:
		if not is_instance_valid(btn) or btn.is_queued_for_deletion():
			continue
		kept.append(btn)
		if not btn.is_visible_in_tree():
			continue
		var token := str(btn.get_meta(META_SPAWN_TOKEN, ""))
		if token.is_empty():
			continue
		# The same test the page was built with (_populate's as_tiles).
		_set_good_note(btn, _good_note(token), MenuTheme.flag(&"spawn_tiles"))
	_good_note_btns = kept


func set_token_builder(builder: Callable) -> void:
	if _thumbs != null:
		_thumbs.token_builder = builder
		# The room has wired its menu, under the loading curtain where there is one:
		# the first time, every page's things are found and built behind it; after
		# that, what the last session left wanted (no copy yet).
		_prepare_menu.call_deferred()


func _queue_tile_rows(vbox: VBoxContainer) -> void:
	if not MenuTheme.flag(&"spawn_tiles") or _tile_rows_due.has(vbox):
		return
	# Not at the end of THIS frame, which is the one the page was built in (on a
	# Quest that frame, its rows and a first tile was the one late frame left in
	# opening a system's page): its rows hidden, made tiles from the next frame on.
	_tile_rows_later.call_deferred(vbox)


## Gather each run of row buttons in `vbox` into a flow of tiles. A heading, a
## rule or a line of text ends a run, so a tab's sections stay sections.
func _tile_rows(vbox: VBoxContainer) -> void:
	_tile_rows_due.erase(vbox)
	if not is_instance_valid(vbox):
		return
	var began := Time.get_ticks_usec()
	var tiled := 0
	# A page's rows become tiles a few a frame: an 11-tile page was a 70 ms frame
	# on a Quest, where a frame has only a millisecond or two to spare. Rows still
	# waiting are hidden, so the list never shows them as rows. A tile measured
	# 3-3.5 ms on a desk (2026-12-05, an editor build, 295 mods running: its
	# picture's lookup 1, its three controls 0.8, the move into the flow 0.7, a
	# color strip 1-2.5; performance.md), not the 0.6 this once said.
	var budget_us := _tile_budget_us()
	var flow: HFlowContainer = null
	for child: Node in vbox.get_children():
		# A tab that was just cleared still holds what it is about to lose:
		# rows put into a flow that is on its way out would go with it.
		if child.is_queued_for_deletion():
			continue
		if child is HFlowContainer and child.has_meta(&"spawn_tile_flow"):
			flow = child
			continue
		var btn := child as Button
		if btn == null:
			# A bare spacer is only air; anything else is a section's edge.
			if not (child.get_class() == "Control" and child.get_child_count() == 0):
				flow = null
			continue
		if flow == null:
			flow = HFlowContainer.new()
			flow.set_meta(&"spawn_tile_flow", true)
			flow.add_theme_constant_override("h_separation", 10)
			flow.add_theme_constant_override("v_separation", 10)
			# A page of short sections under headings reads from the left; a
			# tab that is one run of tiles sits in the middle.
			flow.alignment = FlowContainer.ALIGNMENT_BEGIN if vbox.has_meta(&"tiles_begin") 				else FlowContainer.ALIGNMENT_CENTER
			flow.last_wrap_alignment = FlowContainer.LAST_WRAP_ALIGNMENT_BEGIN
			flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			vbox.add_child(flow)
			vbox.move_child(flow, btn.get_index())
		if tiled > 0 and Time.get_ticks_usec() - began > budget_us:
			_tile_rows_later(vbox)
			break
		vbox.remove_child(btn)
		flow.add_child(btn)
		_as_spawn_tile(btn)
		if btn.has_meta(META_TILE_WAITING):
			btn.remove_meta(META_TILE_WAITING)
			btn.visible = true
		tiled += 1
	MenuFrameCosts.end("tile rows (%d)" % tiled, began if MenuFrameCosts.on else 0)


## How long one frame may spend making rows into tiles: a quarter of the display's own frame,
## so the frame still fits with everything else it draws (the things arriving on their tiles,
## the room). It was a flat 8 ms on a desk, which is more than a WHOLE frame at 144 Hz and most
## of one at 72: every frame of a page's fill was late (8 to 12 frames of 18-35 ms on each open
## of a system's page, measured 2026-12-05), whatever else was fixed. Behind a loading curtain
## nobody is looking, and it takes what it needs.
func _tile_budget_us() -> int:
	if LoadingOverlay.is_active():
		return 8000
	if MenuThumbBaker._on_quest():
		return 2000
	var hz := DisplayServer.screen_get_refresh_rate()
	if hz <= 1.0:
		hz = 60.0
	return clampi(int(250000.0 / hz), 1500, 4000)


## Rows of `vbox` not made tiles yet: hidden until they are, on the next frame.
const META_TILE_WAITING := &"_tile_waiting"


func _tile_rows_later(vbox: VBoxContainer) -> void:
	for child: Node in vbox.get_children():
		var btn := child as Button
		if btn != null and btn.visible and not child.is_queued_for_deletion():
			btn.set_meta(META_TILE_WAITING, true)
			btn.visible = false
	if _tile_rows_due.has(vbox):
		return
	if not is_inside_tree():
		return
	_tile_rows_due.append(vbox)
	await get_tree().process_frame
	# The menu may have gone in that frame (a room change, a suite's teardown).
	if not is_inside_tree():
		_tile_rows_due.erase(vbox)
		return
	if is_instance_valid(vbox):
		_tile_rows(vbox)


## Restyle one row's button as a tile: its picture, and its name under it.
## A tile's name where the row's text is more than a name ("PlayStation
## default", "Memory Card      52 cards"), the small print for its corner, and
## a red line across the foot of its picture.
const META_TILE_TITLE := &"tile_title"
const META_TILE_BADGE := &"tile_badge"
const META_TILE_NOTE := &"tile_note"
## A green line on top of a tile: what its press will do for the player (_good_note).
const META_TILE_GOOD_NOTE := &"tile_good_note"
## The row's green line can come and go while its page stands (_refresh_good_notes).
const META_TILE_GOOD_CAN := &"tile_good_can"

## scroll (instance id) -> the stage standing its tiles' things in their boxes.
var _spawn_stages: Dictionary = {}


## Is something drawn over the tiles IN the panel: the options page for a thing
## being spawned (a cable's length and color), a dropdown's list where it has no
## quad of its own? The things standing in their boxes are in the room, behind
## the menu, and a page laid over their tiles does not hide them by itself: they
## showed through it as the outlines of their boxes. A list or card on its own
## quad in front of the panel (DropdownPanel) hides what is behind it by standing
## there, and is not counted.
func _tiles_covered() -> bool:
	# The page over the menu covers every tile; the card is a quad of its own
	# in front of them and covers what is behind it by standing there.
	if is_instance_valid(_spawn_options_panel) and _spawn_options_panel.is_visible_in_tree() \
			and not _on_options_card():
		return true
	# A dropdown's list drawn in the panel; not one on a quad of its own in front of it.
	if VRDropdown.open_in_panel():
		return true
	return _game_tiles != null and _game_tiles._covered()


## The stage for the list `btn` scrolls in, made the first time a tile there
## asks; null in a flat scene or with live 3D off.
func _spawn_stage_for(btn: Control) -> MenuTileStage:
	if not MenuTileStage.enabled() or _thumbs == null:
		return null
	var scroll: Node = btn.get_parent()
	while scroll != null and not (scroll is ScrollContainer):
		scroll = scroll.get_parent()
	if scroll == null:
		return null
	var held := _spawn_stages.get(scroll.get_instance_id()) as MenuTileStage
	if is_instance_valid(held):
		return held
	var host := SpawnGameTiles._host_of(btn)
	if host == null or (scroll as ScrollContainer).get_child_count() == 0:
		return null
	var stage := MenuTileStage.new()
	stage.name = "SpawnTileStage"
	stage.drop_when_hidden = true
	host.add_child(stage)
	# The scroll's own content: what is visible exactly while this list is.
	stage.setup(host, scroll.get_child(0) as Control, _thumbs)
	stage.covered = _tiles_covered
	_spawn_stages[scroll.get_instance_id()] = stage
	return stage


## A tile that is HELD for more but has no colors to show in a strip (a speaker
## cable's length and plugs, a cord's or an adapter's region, an extension
## cable's length) wears the palette a game's tile wears for the same, in the
## picture's corner. Without it nothing said the tile could be held.
func _mark_hold(btn: Button) -> void:
	var hold := btn.get_node_or_null("HoldPress") as HoldPress
	if hold == null or not hold.hold_enabled or btn.has_node("HoldMark"):
		return
	var mark := Label.new()
	mark.name = "HoldMark"
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.text = String.chr(MenuIcons.PALETTE)
	mark.add_theme_font_override("font", MenuIcons.symbols())
	mark.add_theme_font_size_override("font_size", 22)
	mark.add_theme_color_override("font_color", MenuTheme.color(&"text_soft"))
	mark.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	mark.add_theme_constant_override("outline_size", 5)
	mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	mark.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	mark.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	mark.offset_left = -40
	mark.offset_top = -SPAWN_TILE_NAME - 34
	mark.offset_right = -8
	mark.offset_bottom = -SPAWN_TILE_NAME - 4
	btn.add_child(mark)
	if not btn.tooltip_text.contains("Hold") and not btn.tooltip_text.contains("hold"):
		btn.tooltip_text = (btn.tooltip_text + ". " if not btn.tooltip_text.is_empty() else "") + "Hold for more choices."


func _as_spawn_tile(btn: Button) -> void:
	var title := btn.text.strip_edges().trim_prefix("+").strip_edges()
	if btn.has_meta(META_TILE_TITLE):
		title = str(btn.get_meta(META_TILE_TITLE))
	btn.text = ""
	btn.theme_type_variation = &"Tile"
	btn.custom_minimum_size = SPAWN_TILE
	btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	btn.clip_contents = true
	btn.focus_mode = Control.FOCUS_NONE
	if btn.tooltip_text.is_empty():
		btn.tooltip_text = title

	# Until its picture is made, and for a thing no picture is made of.
	var blank := Label.new()
	blank.name = "Blank"
	blank.mouse_filter = Control.MOUSE_FILTER_IGNORE
	blank.add_theme_font_override("font", MenuIcons.symbols())
	blank.add_theme_font_size_override("font_size", 44)
	blank.add_theme_color_override("font_color", MenuTheme.color(&"muted"))
	blank.text = String.chr(MenuIcons.PLUS)
	blank.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	blank.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	blank.clip_text = true
	blank.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	blank.offset_bottom = -SPAWN_TILE_NAME
	btn.add_child(blank)
	btn.move_child(blank, 0)

	var art := TextureRect.new()
	art.name = "Art"
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	art.offset_bottom = -SPAWN_TILE_NAME
	btn.add_child(art)
	btn.move_child(art, 1)

	var name_lbl := Label.new()
	name_lbl.name = "TileName"
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_lbl.text = title
	name_lbl.add_theme_font_size_override("font_size", 15)
	name_lbl.add_theme_constant_override("line_spacing", -2)
	name_lbl.add_theme_color_override("font_color", MenuStyle.COLOR_TITLE)
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_lbl.max_lines_visible = 2
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_lbl.custom_minimum_size.x = 1
	name_lbl.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	name_lbl.offset_top = -SPAWN_TILE_NAME
	name_lbl.offset_left = 6
	name_lbl.offset_right = -6
	btn.add_child(name_lbl)

	# The colors it comes in (a row that is held for others): a strip of them
	# in the corner. A row wears one swatch as its icon, which on a tile was a
	# lone circle over the picture that said nothing about there being more.
	if btn.has_meta(META_HOLD_VARIANTS):
		btn.icon = null
		_lay_variant_strip(btn)
	else:
		_mark_hold(btn)
	# The outlet region a cord or adapter comes in: along the tile's top edge,
	# not across its picture.
	var region := btn.get_node_or_null("RegionMark") as Label
	if region != null:
		region.add_theme_font_size_override("font_size", 17)
		region.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		region.clip_text = true
		region.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		region.offset_left = 8
		region.offset_right = -8
		region.offset_top = 6
		region.offset_bottom = 30
	var badge_text := str(btn.get_meta(META_TILE_BADGE, ""))
	if not badge_text.is_empty():
		# On a plate of its own: it lies over the picture, or over the box the
		# thing stands in, and is read against neither.
		var badge := Label.new()
		badge.name = "TileBadge"
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.text = badge_text
		badge.add_theme_font_size_override("font_size", 13)
		badge.add_theme_color_override("font_color", MenuTheme.color(&"text_soft"))
		var badge_plate := MenuStyle.rounded(Color(0, 0, 0, 0.55), 11)
		badge_plate.content_margin_left = 8
		badge_plate.content_margin_right = 8
		badge_plate.content_margin_top = 2
		badge_plate.content_margin_bottom = 3
		badge.add_theme_stylebox_override("normal", badge_plate)
		badge.position = Vector2(6, 6)
		btn.add_child(badge)
	var good_text := str(btn.get_meta(META_TILE_GOOD_NOTE, ""))
	# A row whose line can come later (a R.O.B. set's) gets the label now, hidden.
	if not good_text.is_empty() or btn.has_meta(META_TILE_GOOD_CAN):
		var good := Label.new()
		good.visible = not good_text.is_empty()
		good.name = "TileGoodNote"
		good.mouse_filter = Control.MOUSE_FILTER_IGNORE
		good.text = good_text
		good.add_theme_font_size_override("font_size", 13)
		good.add_theme_color_override("font_color", MenuIcons.TINT_OK)
		good.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		good.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		good.clip_text = true
		# On the badge's plate, so it reads over the picture.
		var good_plate := MenuStyle.rounded(Color(0, 0, 0, 0.55), 11)
		good_plate.content_margin_left = 8
		good_plate.content_margin_right = 8
		good_plate.content_margin_top = 2
		good_plate.content_margin_bottom = 3
		good.add_theme_stylebox_override("normal", good_plate)
		good.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		# Under the top line, which the badge and the colour strip have.
		good.offset_top = 34
		good.offset_bottom = 56
		good.offset_left = 6
		good.offset_right = -6
		btn.add_child(good)
	var note_text := str(btn.get_meta(META_TILE_NOTE, ""))
	if not note_text.is_empty():
		var note := Label.new()
		note.name = "TileNote"
		note.mouse_filter = Control.MOUSE_FILTER_IGNORE
		note.text = note_text
		note.add_theme_font_size_override("font_size", 13)
		note.add_theme_color_override("font_color", MenuIcons.TINT_DELETE)
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.max_lines_visible = 2
		note.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		note.custom_minimum_size.x = 1
		note.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		note.offset_top = -SPAWN_TILE_NAME - 36
		note.offset_bottom = -SPAWN_TILE_NAME
		note.offset_left = 6
		note.offset_right = -6
		btn.add_child(note)
		btn.tooltip_text = note_text

	var token := str(btn.get_meta(META_SPAWN_TOKEN, ""))
	# (here as well as at the end: a tile with no picture to make is finished here)
	_place_stack_buttons(btn)
	if token.is_empty() or _thumbs == null:
		return
	# What the loading screen calls it while its preview is baked (prebuild).
	MenuThumbBaker.name_token(token, title)

	# The tile's window into its box (MenuTileStage), where the thing itself
	# stands. Under the name, the badge and the swatch, which are drawn after.
	var hole := ColorRect.new()
	hole.name = "Hole"
	hole.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hole.material = SpawnGameTiles._hole_material()
	hole.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	hole.offset_bottom = -SPAWN_TILE_NAME
	hole.visible = false
	btn.add_child(hole)
	btn.move_child(hole, art.get_index() + 1)
	art.visibility_changed.connect(func() -> void:
		if is_instance_valid(blank):
			blank.visible = art.visible and art.texture == null)
	# The token is read when it is asked for, never kept: a tile that comes in
	# colors is turned to another where it stands (_turn_tile).
	var now := func() -> String: return str(btn.get_meta(META_SPAWN_TOKEN, ""))
	var stand := func() -> void:
		var stage := _spawn_stage_for(btn)
		if stage != null:
			stage.assign_token(btn, hole, art, now.call())
	stand.call_deferred()
	btn.mouse_entered.connect(func() -> void:
		_pointed_tile = btn
		var stage := _spawn_stage_for(btn)
		if stage != null:
			stage.hover(btn, true))
	# Pressed down on: if it is let go of over the tile, what stands in it is
	# what the spawn flies out. Said on button_down because a button says
	# `pressed` BEFORE `button_up` (BaseButton::on_action_event): said on the way
	# up, it was heard after the spawn and the NEXT thing spawned flew out of this
	# tile. Let go of elsewhere there is no spawn, and the tile is forgotten.
	btn.button_down.connect(func() -> void:
		var stage := _spawn_stage_for(btn)
		if stage != null:
			stage.note_press(btn))
	btn.button_up.connect(func() -> void:
		if not btn.is_hovered():
			MenuTileStage.forget_press(btn))
	btn.mouse_exited.connect(func() -> void:
		if _pointed_tile == btn:
			_pointed_tile = null
		var stage := _spawn_stage_for(btn)
		if stage != null:
			stage.hover(btn, false))
	if not _spawn_tile_art.has(token):
		_spawn_tile_art[token] = []
	(_spawn_tile_art[token] as Array).append(art)
	art.tree_exiting.connect(func() -> void:
		var mine: String = now.call()
		if _spawn_tile_art.has(mine):
			(_spawn_tile_art[mine] as Array).erase(art))
	art.texture = _thumbs.get_or_request_token(token, _bake_shipped)
	blank.visible = art.texture == null
	# Asked again when its tab comes into view: a picture is only made for
	# what was asked for, and the builder may not have been known yet.
	art.visibility_changed.connect(func() -> void:
		if art.is_visible_in_tree() and art.texture == null:
			art.texture = _thumbs.get_or_request_token(now.call(), _bake_shipped)
			blank.visible = art.texture == null)
	_place_stack_buttons(btn)


## The sizes a coin's row offers as a stack in the hand, and the node each button is ("Stack5", "Stack10").
const COIN_STACKS: Array[int] = [5, 10]
const STACK_BUTTON := Vector2(46, 34)


## A coin's row (SpawnCatalog: the token, the quarter, the 100 yen coin, a mod's "coin:<kind>").
static func is_coin_token(token: String) -> bool:
	return token == "arcade_token" or token == "coin_us_quarter" or token == "coin_jp_100yen" \
		or token.begins_with(ArcadeCoins.MOD_SPAWN_PREFIX)


## "5" and "10" at the bottom of a coin's row: that many of it, stacked, in the hand (the owner, 2026-12-08: "add a button
## label 5 and 10 on the bottom of coins to spawn 5 or 10 coins in stack thag are held"). Buttons of their own INSIDE the
## row's: a press on one is theirs and never the row's (a child that stops the pointer), so the row still gives one coin
## and, held, its designs. The stack is of the design the row shows.
func _add_stack_buttons(btn: Button, systemid: String, item: Dictionary, token: String) -> void:
	var i := 0
	for n: int in COIN_STACKS:
		var b := Button.new()
		b.name = "Stack%d" % n
		b.text = str(n)
		b.tooltip_text = "A stack of %d in your hand" % n
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = STACK_BUTTON
		b.add_theme_font_size_override("font_size", 20)
		var plate := MenuStyle.rounded(Color(0.05, 0.055, 0.07, 0.72), 8)
		var lit := MenuStyle.rounded(MenuTheme.color(&"accent"), 8)
		b.add_theme_stylebox_override("normal", plate)
		b.add_theme_stylebox_override("hover", lit)
		b.add_theme_stylebox_override("pressed", lit)
		btn.add_child(b)
		# As a row (no tiles): at its right-hand end, side by side. _as_spawn_tile moves them. By offsets from the
		# anchors, not a position: the row has no size yet, and a position is turned into offsets against the size it has.
		b.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
		b.offset_right = -18.0 - (STACK_BUTTON.x + 10.0) * (COIN_STACKS.size() - 1 - i)
		b.offset_left = b.offset_right - STACK_BUTTON.x
		b.offset_top = -STACK_BUTTON.y * 0.5
		b.offset_bottom = STACK_BUTTON.y * 0.5
		# What stands in the tile flies out to the hand, as for a press on the tile itself.
		b.button_down.connect(func() -> void:
			var stage := _spawn_stage_for(btn)
			if stage != null:
				stage.note_press(btn))
		b.button_up.connect(func() -> void:
			if not b.is_hovered():
				MenuTileStage.forget_press(btn))
		b.pressed.connect(func() -> void:
			var colors: Array = item.get("variants", [])
			var asked := token if colors.is_empty() \
				else SpawnCatalog.spawn_token(systemid, item, _row_default(_default_key(systemid, token), colors))
			spawn_stack_requested.emit(asked, n))
		i += 1


## The stack buttons of a row that is now a tile: in the picture's bottom corners, on the name's top edge, over everything
## else in the tile.
func _place_stack_buttons(btn: Button) -> void:
	var i := 0
	for n: int in COIN_STACKS:
		var b := btn.get_node_or_null("Stack%d" % n) as Button
		if b == null:
			continue
		btn.move_child(b, -1)
		var right := i == COIN_STACKS.size() - 1
		b.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT if right else Control.PRESET_BOTTOM_LEFT)
		b.offset_left = -8.0 - STACK_BUTTON.x if right else 8.0
		b.offset_right = b.offset_left + STACK_BUTTON.x
		b.offset_bottom = -SPAWN_TILE_NAME - 2.0
		b.offset_top = b.offset_bottom - STACK_BUTTON.y
		i += 1


## A token's picture was baked: show it on every tile that stands for it.
func _fill_spawn_tiles(token: String) -> void:
	var tex := _thumbs.get_or_request_token(token, _bake_shipped)
	if tex == null:
		return
	for art: TextureRect in _spawn_tile_art.get(token, []):
		if not is_instance_valid(art):
			continue
		art.texture = tex
		var blank := art.get_parent().get_node_or_null("Blank") as Control
		if blank != null:
			blank.visible = false


## A spawn tab's row: an [label, token(, variants)] row, or a PowerSpawnRows row (a
## cord or an adapter in one model per outlet region).
func _spawn_item_button(item: Variant) -> Button:
	if item is Dictionary:
		return _power_row_button(item as Dictionary)
	return _spawn_tab_button(item as Array)


## The Power tab: a row per kind of power cord and per AC adapter, each spawning the
## model for the Options outlet region (held: another region's, PowerSpawnRows), the
## strip and the travel adapter sold where the room is, and the cells.
func _power_items() -> Array:
	var all: Array = []
	all.append_array(PowerSpawnRows.cord_rows())
	# More sockets on a 3 ft cord, the strip sold where the room is --
	# including, if you like, for its own plug.
	all.append(["%d-Outlet Power Strip" % MainsRegions.strip_outlets(AppPrefs.mains_region),
		"power_strip"])
	# And any wall plug into this room's wall: the region's prongs, a universal
	# socket.
	all.append(["Universal Travel Adapter", "travel_adapter"])
	# One of this room's outlets on a cord; held, its length.
	all.append(["Extension Cable", "extension_cable"])
	all.append_array(PowerSpawnRows.brick_rows())
	# The Virtual Boy's: on its controller's back, not the console (VbPowerUnit).
	all.append(["Virtual Boy Battery Pack (VUE-007)", "vb_battery_pack"])
	all.append(["Virtual Boy AC Adapter Tap (VUE-011)", "vb_ac_tap"])
	# And the cells a handheld, a printer, a Wii Remote or a Rumble Pak runs on,
	# whatever the region: they go in a battery bay (CellSlots). Each comes in
	# BatteryCell's labels, picked by holding its row.
	return all + [["AA Battery", "battery_aa", BatteryCell.variants_for("AA")],
		["AAA Battery", "battery_aaa", BatteryCell.variants_for("AAA")],
		["C Battery", "battery_c", BatteryCell.variants_for("C")],
		["D Battery", "battery_d", BatteryCell.variants_for("D")],
		["9V Battery", "battery_9v", BatteryCell.variants_for("9V")],
		["CR2032 Coin Cell", "battery_cr2032", BatteryCell.variants_for("CR2032")],
		["CR2025 Coin Cell", "battery_cr2025", BatteryCell.variants_for("CR2025")],
		["LR44 Button Cell", "battery_lr44", BatteryCell.variants_for("LR44")],
		["LR43 Button Cell", "battery_lr43", BatteryCell.variants_for("LR43")],
		["BL-5C Phone Battery", "battery_bl5c", BatteryCell.variants_for("BL5C")],
		["BL-6C Phone Battery", "battery_bl6c", BatteryCell.variants_for("BL6C")]]


## What a press of a region row spawns: the row's MAKE DEFAULT pick while it lists
## it, else the model for the Options outlet region.
func _power_row_default(row: Dictionary) -> Dictionary:
	var key := _default_key(POWER_CARD, str(row.get("key", "")))
	return PowerSpawnRows.default_of(row, AppPrefs.spawn_default(key), AppPrefs.mains_region)


## A region row: pressed, the default model; held a second, the region picker. At its
## right end, the outlet glyph of the region whose model a press gives -- the glyph
## the Outlet Region dropdown leads that region with.
func _power_row_button(row: Dictionary) -> Button:
	var btn := Button.new()
	btn.text = "  +  " + str(row.get("label", ""))
	btn.custom_minimum_size = Vector2(0, 80)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.add_theme_font_size_override("font_size", 26)
	_wire_power_row(btn, row)
	return btn


## A power row's own row (PowerSpawnRows): every model it comes in, a region's each.
const META_POWER_ROW := &"power_row"


func _wire_power_row(btn: Button, row: Dictionary) -> void:
	btn.set_meta(META_POWER_ROW, row)
	var hold := HoldPress.attach(btn)
	hold.clicked.connect(func() -> void:
		var chosen := _power_row_default(row)
		if not chosen.is_empty():
			print("[Spawn] %s: %s" % [row.get("label", ""), chosen.get("label", "")])
			spawn_requested.emit(str(chosen["token"])))
	hold.held.connect(_show_region_spawn_options.bind(row))
	_mark_region_row(btn, row)
	# Its tile's picture is of the model a press gives: this region's.
	var pictured := _power_row_default(row)
	if not pictured.is_empty():
		btn.set_meta(META_SPAWN_TOKEN, str(pictured["token"]))


## The region glyph at the row's right end, and what it says.
func _mark_region_row(btn: Button, row: Dictionary) -> void:
	var chosen := _power_row_default(row)
	if chosen.is_empty():
		return
	var mark := btn.get_node_or_null("RegionMark") as Label
	if mark == null:
		mark = Label.new()
		mark.name = "RegionMark"
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mark.add_theme_font_override("font", MenuIcons.symbols())
		mark.add_theme_font_size_override("font_size", 34)
		mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		mark.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
		mark.offset_left = -120
		mark.offset_right = -18
		btn.add_child(mark)
	# The flag of where the model was sold and the outlet its plug goes in.
	mark.text = PowerSpawnRows.mark_of(chosen)
	btn.tooltip_text = "%s. Hold to choose another." % PowerSpawnRows.words_of(chosen)


## Which region's model to spawn: a tile per model, each led by its region's outlet
## glyph, MAKE DEFAULT (what a plain press gives from then on) and SPAWN. Opens on the
## row's default.
func _show_region_spawn_options(row: Dictionary) -> void:
	var vbox := _open_spawn_options_panel(str(row.get("label", "")))
	var key := _default_key(POWER_CARD, str(row.get("key", "")))
	var chosen := {"v": _power_row_default(row)}
	vbox.add_child(MenuStyle.header("Outlet Region"))
	var group := ButtonGroup.new()
	# On the card each model is a picture of it; on the page over the menu, a row.
	var pictures := _card_pictures()
	var list: Container = _picture_flow("Variants") if pictures else MenuStyle.vbox(8)
	list.name = "Variants"
	vbox.add_child(list)
	var make_default := MenuStyle.row_button("  MAKE DEFAULT", 22, 0, 64, false)
	make_default.name = "MakeDefault"
	var show_default := func() -> void:
		var picked := str((chosen["v"] as Dictionary).get("id", ""))
		var is_default: bool = picked == str(_power_row_default(row).get("id", ""))
		make_default.disabled = is_default
		make_default.text = "  DEFAULT FOR THIS ROW" if is_default else "  MAKE DEFAULT"
	for v: Dictionary in row.get("variants", []):
		var tile: Button = null
		var kind := MainsRegions.plug_type(str(v.get("plug", "")))
		if pictures:
			# The region's outlet glyph leads the name, as it does on the row.
			var shown := _picture_choice("%s %s%s" % [PowerSpawnRows.mark_of(v), str(v["label"]),
				" (%s)" % kind if not kind.is_empty() else ""], str(v.get("token", "")),
				Color(0, 0, 0, 0), group, "%s (%s)" % [str(row.get("label", "")), str(v["label"])])
			(shown.get_node("Caption") as Label).add_theme_font_override("font", MenuIcons.symbols())
			tile = shown
		else:
			tile = Button.new()
			tile.text = "  %s    %s%s" % [PowerSpawnRows.mark_of(v), str(v["label"]),
				"  (%s)" % kind if not kind.is_empty() else ""]
			tile.custom_minimum_size = Vector2(0, 64)
			tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tile.alignment = HORIZONTAL_ALIGNMENT_LEFT
			tile.add_theme_font_override("font", MenuIcons.symbols())
			tile.add_theme_font_size_override("font_size", 22)
			tile.toggle_mode = true
			tile.button_group = group
		tile.button_pressed = str(v["id"]) == str((chosen["v"] as Dictionary).get("id", ""))
		tile.pressed.connect(func() -> void:
			chosen["v"] = v
			show_default.call())
		list.add_child(tile)
	# In the card's foot, never scrolled out of sight under the models.
	var foot := _spawn_options_foot(vbox)
	if foot == vbox:
		vbox.add_child(MenuStyle.spacer(6))
	show_default.call()
	make_default.pressed.connect(func() -> void:
		AppPrefs.set_spawn_default(key, str((chosen["v"] as Dictionary).get("id", "")))
		show_default.call()
		# The rows behind the panel show the new default's glyph.
		refresh_power_tab()
		if _systems_browser != null:
			_systems_browser.refresh_detail())
	foot.add_child(make_default)
	var go := MenuStyle.row_button("  +  SPAWN", 26, 0, 80, false)
	go.name = "SpawnVariant"
	go.add_theme_stylebox_override("normal", MenuStyle.rounded(MenuStyle.COLOR_BTN_DL, 8))
	go.pressed.connect(func() -> void:
		var v: Dictionary = chosen["v"]
		print("[Menu] region card SPAWN: %s -> %s" % [key, v.get("token", "")])
		_close_spawn_options_panel()
		if not v.is_empty():
			spawn_requested.emit(str(v["token"])))
	foot.add_child(go)


## The Objects tab's rows: its own and the mods', then every case when the option is on.
func _object_items() -> Array:
	var rows := SpawnCatalog.tab_rows("objects")
	if AppPrefs.cases_in_objects:
		rows.append_array(SpawnCatalog.case_rows())
	return rows


func _on_cases_in_objects_changed(_on: bool) -> void:
	refresh_objects_tab()


func refresh_objects_tab() -> void:
	if not is_instance_valid(_objects_vbox):
		return
	_clear_vbox(_objects_vbox)
	for item: Variant in _object_items():
		_objects_vbox.add_child(_spawn_item_button(item))


## Re-sort the Power tab after the region changed.
func refresh_power_tab() -> void:
	if not is_instance_valid(_power_vbox):
		return
	_clear_vbox(_power_vbox)
	for item: Variant in _power_items():
		_power_vbox.add_child(_spawn_item_button(item))


## The Power tab's own name for the defaults its rows keep (_default_key), as a
## console card's are kept under its systemid.
const POWER_CARD := "power"


## One `[label, token]` row of a plain spawn tab, or `[label, token, variants]`
## for a thing that comes in several looks.
func _spawn_tab_button(item: Array) -> Button:
	var btn := Button.new()
	btn.text = "  +  " + item[0]
	btn.set_meta(META_SPAWN_TOKEN, str(item[1]))
	btn.custom_minimum_size = Vector2(0, 80)
	btn.add_theme_font_size_override("font_size", 26)
	if item[1] == "speaker_cable":
		# Held for a second: choose its length and the colour of its plugs.
		var hold := HoldPress.attach(btn)
		hold.clicked.connect(spawn_requested.emit.bind(item[1]))
		hold.held.connect(_show_lead_spawn_options.bind(item[0], item[1]))
	elif item[1] == "extension_cable":
		_wire_extension_row(btn, item[0])
	elif item.size() > 2 and not (item[2] as Array).is_empty():
		# A thing that comes in several looks (a battery's labels), as a console
		# card's row does: pressed, the look its held panel made the default; held,
		# it asks which. Kept on the "power" card's key.
		var row := {"kind": "peripheral", "label": item[0], "spawn": item[1], "variants": item[2]}
		var looks: Array = item[2]
		var key := _default_key(POWER_CARD, item[1])
		var hold := HoldPress.attach(btn)
		hold.clicked.connect(func() -> void:
			spawn_requested.emit(SpawnCatalog.spawn_token(POWER_CARD, row, _row_default(key, looks))))
		hold.held.connect(_show_model_spawn_options.bind(POWER_CARD, row))
		_mark_holdable(btn, key, looks,
			func(v: String) -> String: return SpawnCatalog.spawn_token(POWER_CARD, row, v))
	else:
		btn.pressed.connect(spawn_requested.emit.bind(item[1]))
	return btn


## The extension cable row: pressed, the default length; held, the length picker.
## At its right end, the room's outlet and the length a press gives.
func _wire_extension_row(btn: Button, label: String) -> void:
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var hold := HoldPress.attach(btn)
	hold.clicked.connect(func() -> void:
		spawn_requested.emit("extension_cable:%s" % str(_extension_length())))
	hold.held.connect(_show_extension_spawn_options.bind(label))
	_mark_extension_row(btn)


## What a plain press of the extension row gives: its MAKE DEFAULT length, else 3 m.
func _extension_length() -> float:
	var picked := AppPrefs.spawn_default(_default_key(POWER_CARD, "extension_cable")).to_float()
	for row: Array in ExtensionCable.SPAWN_LENGTHS:
		if is_equal_approx(float(row[0]), picked):
			return picked
	return ExtensionCable.SHIPPED_LENGTH


## "🇺🇸 <outlet>  Type B · 3 m" at the row's right end.
func _mark_extension_row(btn: Button) -> void:
	var region := AppPrefs.mains_region
	var strip: Dictionary = MainsRegions.of(region).get("strip", {})
	var mark := btn.get_node_or_null("RegionMark") as Label
	if mark == null:
		mark = Label.new()
		mark.name = "RegionMark"
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mark.add_theme_font_override("font", MenuIcons.symbols())
		mark.add_theme_font_size_override("font_size", 26)
		mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		mark.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
		mark.offset_left = -360
		mark.offset_right = -18
		btn.add_child(mark)
	var length := ExtensionCable.length_label(_extension_length())
	var kind := ExtensionCable.outlet_type(region)
	mark.text = "%s %s  %s · %s" % [MainsRegions.flag_of(region),
		String.chr(MainsRegions.plug_glyph(str(strip.get("plug", "")), region)), kind, length]
	btn.tooltip_text = "%s, %s outlet, %s. Hold to choose another length." % [
		str(MainsRegions.of(region).get("label", region)), kind, length]


## The extension cable's length: a button per length, MAKE DEFAULT and SPAWN.
## Opens on the row's default.
func _show_extension_spawn_options(label: String) -> void:
	var vbox := _open_spawn_options_panel(label)
	var key := _default_key(POWER_CARD, "extension_cable")
	var chosen := {"m": _extension_length()}
	var region := AppPrefs.mains_region
	vbox.add_child(MenuStyle.header("Length  (%s outlet)" % ExtensionCable.outlet_type(region)))
	var lengths := MenuStyle.hbox(10)
	lengths.name = "Lengths"
	vbox.add_child(lengths)
	var make_default := MenuStyle.row_button("  MAKE DEFAULT", 22, 0, 64, false)
	make_default.name = "MakeDefault"
	var show_default := func() -> void:
		var is_default := is_equal_approx(float(chosen["m"]), _extension_length())
		make_default.disabled = is_default
		make_default.text = "  DEFAULT FOR THIS ROW" if is_default else "  MAKE DEFAULT"
	var group := ButtonGroup.new()
	var plain := Color(0.18, 0.18, 0.35)
	for row: Array in ExtensionCable.SPAWN_LENGTHS:
		var b := _swatch_button(row[1], plain, group)
		b.button_pressed = is_equal_approx(float(row[0]), float(chosen["m"]))
		b.pressed.connect(func() -> void:
			chosen["m"] = float(row[0])
			show_default.call())
		lengths.add_child(b)
	vbox.add_child(MenuStyle.spacer(6))
	show_default.call()
	make_default.pressed.connect(func() -> void:
		var m := float(chosen["m"])
		AppPrefs.set_spawn_default(key,
			"" if is_equal_approx(m, ExtensionCable.SHIPPED_LENGTH) else str(m))
		show_default.call()
		refresh_power_tab())
	vbox.add_child(make_default)
	var go := MenuStyle.row_button("  +  SPAWN", 26, 0, 80, false)
	go.name = "SpawnVariant"
	go.add_theme_stylebox_override("normal", MenuStyle.rounded(MenuStyle.COLOR_BTN_DL, 8))
	go.pressed.connect(func() -> void:
		var m := float(chosen["m"])
		_close_spawn_options_panel()
		spawn_requested.emit("extension_cable:%s" % str(m)))
	vbox.add_child(go)


## Keep the stock TVs, then offer every registered cabinet using the same
## "tv:<shell>" token as the plain monitor. The mods mounted at boot have
## registered by the time the menu is built; one mounted later is added by
## _populate_tvs_tab.
func _add_tv_spawn_tab(tabs: TabContainer) -> VBoxContainer:
	_tvs_vbox = _add_spawn_tab(tabs, "TVs", _tv_items())
	return _tvs_vbox


func _tv_items() -> Array:
	# "TV" is the RETRO XR set; the original box stays spawnable as "Debug TV" (rooms author it).
	var items: Array = [["TV", "tv:retroxr_crt"], ["27-inch TV", "tv:retroxr_crt27"], ["Debug TV", "tv"], ["Plain Monitor", "tv:crt_plain"]]
	for shell_id: String in RetroTV.SHELL_LABELS:
		items.append([str(RetroTV.SHELL_LABELS[shell_id]), "tv:" + shell_id])
	for shell: Dictionary in RetroTV.mod_shells():
		items.append([str(shell["label"]), "tv:" + str(shell["id"])])
	return items


func _populate_tvs_tab() -> void:
	if not is_instance_valid(_tvs_vbox):
		return
	_clear_vbox(_tvs_vbox)
	for item: Array in _tv_items():
		_tvs_vbox.add_child(_spawn_tab_button(item))


## Mods were mounted after the menu was built (ModManager.apply_live). The TVs
## tab was built once; the two grids and an open card are owed a rebuild, which
## pays when the tab is next on screen; and a mod's SystemInfo can change what a
## ROM folder scan finds.
##
## A mod can also put a platform on an installed core
## (ModApi.register_core_system), after the menu adopted its defaults at boot,
## so it is given its default core here or its tile has nothing to boot.
func _on_mods_applied() -> void:
	if core_defaults != null and core_db != null:
		var adopted := core_defaults.adopt_missing(core_db,
			CoreDownloadManager.installed_core_names())
		if not adopted.is_empty():
			core_defaults.save()
			for sid: String in adopted:
				RomLibrary.ensure_rom_dir(sid)
			print("[SpawnView] adopted default cores for ", adopted)
	_populate_tvs_tab()
	_invalidate_local_scan()
	refresh_after_core_change("")


## The virtual controllers, then a receiver per connected physical pad.
##
## A receiver is how a real gamepad reaches a console: plug one into a controller
## port and that port is driven by its pad, with nothing held. So the list has to
## follow what is actually paired right now, which is why this tab is rebuilt
## rather than authored like the others.
func _populate_controllers_tab() -> void:
	if not is_instance_valid(_controllers_vbox):
		return
	_clear_vbox(_controllers_vbox)
	_controllers_vbox.add_child(MenuStyle.spacer(10))
	for item: Array in [
			["Primitive Controller", "retro_controller"],
			["Light Gun",          "light_gun"],
			["Mouse",              "retro_mouse"],
			["Keyboard",           "retro_keyboard"],
			["Wiimote",            "wiimote"],
			["Nunchuk",            "nunchuk"],
			["Wii MotionPlus",     "motion_plus"],
			["Wii Wheel",          "wii_wheel"],
			["Wii Zapper",         "wii_zapper"],
			["Wii Remote Wrist Strap", "wii_wrist_strap"],
			["Wii Remote Jacket",  "wii_remote_jacket"]]:
		_controllers_vbox.add_child(_spawn_row(str(item[0]), str(item[1])))

	# The keyboard and mouse dongles, VR only. On desktop the real keyboard and
	# mouse ARE the player — WASD walks and mouse-look drags the virtual mouse —
	# so a dongle quietly forwarding them to a core would fight the controls you
	# are standing on, and there is nothing to gain: the point of a receiver is to
	# free the Quest controllers, and a desktop player has none.
	if MenuStyle.is_vr_mode():
		for row: Array in HEADSET_ONLY_ROWS:
			_controllers_vbox.add_child(_spawn_row(str(row[0]), str(row[1])))

	_controllers_vbox.add_child(HSeparator.new())
	_controllers_vbox.add_child(MenuStyle.header("DETECTED PADS", 20))
	var pads := GamepadBindings.usable_pads()
	if pads.is_empty():
		_controllers_vbox.add_child(MenuStyle.hint(
			"No gamepad connected. Pair one and it appears here."))
		return
	for device: int in pads:
		var id := GamepadBindings.identify_device(device)
		var label := "%s Receiver" % str(id["name"])
		var token := "pad_receiver:%s:%d" % [str(id["guid"]), int(id["ordinal"])]
		_controllers_vbox.add_child(_pad_receiver_row(label, token,
			str(id["guid"]), int(id["ordinal"])))


## The row for a pad's receiver. On a desktop the first pad is the PLAYER's (DesktopPad): a
## receiver for it makes it an external controller, so the first press asks before it spawns.
func _pad_receiver_row(label: String, token: String, guid: String, ordinal: int) -> Control:
	var box := VBoxContainer.new()
	var btn := _spawn_row(label, token)
	box.add_child(btn)
	var warn := VBoxContainer.new()
	warn.visible = false
	warn.add_child(MenuStyle.hint(
		"This is the controller you play with. A receiver for it treats it as an EXTERNAL "
		+ "controller: it stops moving you and working your hand until the receiver is put "
		+ "away. The keyboard does that meanwhile."))
	var buttons := HBoxContainer.new()
	var go := Button.new()
	go.text = "  Continue  "
	go.custom_minimum_size = Vector2(0, 64)
	go.add_theme_font_size_override("font_size", 24)
	var cancel := Button.new()
	cancel.text = "  Cancel  "
	cancel.custom_minimum_size = Vector2(0, 64)
	cancel.add_theme_font_size_override("font_size", 24)
	buttons.add_child(go)
	buttons.add_child(cancel)
	warn.add_child(buttons)
	box.add_child(warn)
	# Replaces the plain row's own press: it spawns at once only when nothing is at stake.
	for c in btn.pressed.get_connections():
		btn.pressed.disconnect(c["callable"])
	btn.pressed.connect(func() -> void:
		if DesktopPad.would_go_external(guid, ordinal):
			btn.visible = false
			warn.visible = true
		else:
			spawn_requested.emit(token))
	go.pressed.connect(func() -> void:
		warn.visible = false
		btn.visible = true
		spawn_requested.emit(token))
	cancel.pressed.connect(func() -> void:
		warn.visible = false
		btn.visible = true)
	return box


func _spawn_row(label: String, token: String) -> Button:
	var btn := Button.new()
	btn.text = "  +  " + label
	btn.set_meta(META_SPAWN_TOKEN, token)
	btn.custom_minimum_size = Vector2(0, 80)
	btn.add_theme_font_size_override("font_size", 26)
	btn.pressed.connect(spawn_requested.emit.bind(token))
	return btn


# ── Scraper ──────────────────────────────────────────────────────────────────
# The queue's outcomes and the review popup are SpawnScrapeUi's.

## A row's button reads the queue at bind time, so a change of state is a
## repaint of what is on screen and nothing more.
## One ROM's row, at the end of the frame, with any art that landed in it.
func _on_scrape_row_changed(rom_path: String, _systemid: String) -> void:
	_art_landed_stems[rom_path.get_file().get_basename()] = true
	_queue_art_flush()


# ── RomM notifications ────────────────────────────────────────────────────────
# The handlers are RommSpawnSync's; what is left here is when the menu is out,
# and the art that lands in the rows.

## Called when the menu panel becomes visible in the world.
func on_menu_shown() -> void:
	_menu_shown = true
	# Whatever changed while the menu was away, settled NOW rather than at the
	# end of the frame: a sync that finished meanwhile rewrote the index, and no
	# row may be bound against the old one's offsets first.
	_flush_owed()
	_romm_sync.on_menu_shown()
	_refresh_good_notes()



func on_menu_hidden() -> void:
	_menu_shown = false
	# A card left standing would be standing in the air where the menu was.
	if _on_options_card():
		_close_spawn_options_panel()


func _on_romm_art_ready(rom_id: int, _texture: Texture2D) -> void:
	_art_landed_ids[rom_id] = true
	_queue_art_flush()


## A wheel or label finished decoding. The key is the art's own file,
## <rom dir>/media/<kind>/<rom stem>.<ext>, and the stem is what finds its row.
func _on_scraped_art_ready(key: String, _texture: Texture2D) -> void:
	_art_landed_stems[key.get_file().get_basename()] = true
	_queue_art_flush()


## Once the list has stopped moving, drop the cover fetches queued for rows that
## scrolled past. A fling through a platform binds every row it crosses, each
## bind queues its cover, and they would otherwise keep arriving — and keep being
## applied — long after the rows they were for were gone.
func _schedule_cover_prune() -> void:
	if _cover_prune_timer != null or not is_inside_tree():
		return
	_cover_prune_timer = get_tree().create_timer(0.3)
	_cover_prune_timer.timeout.connect(func() -> void:
		_cover_prune_timer = null
		if not is_instance_valid(_romm_list) or romm_art == null or romm_catalog == null:
			return
		var keep := PackedInt32Array()
		for i: int in _romm_list.visible_indices():
			if i < _romm_rows.size():
				var cat_index := int((_romm_rows[i] as Dictionary).get("index", -1))
				if cat_index >= 0:
					keep.append(romm_catalog.rom_id_at(cat_index))
		romm_art.cancel_outside(keep)
	)


## A game's art changed: what the tiles remembered about it is asked again.
func _game_tiles_forget(rom_name: String) -> void:
	if _game_tiles != null:
		_game_tiles.forget(rom_name)


func _queue_art_flush() -> void:
	if _art_flush_queued:
		return
	_art_flush_queued = true
	_flush_landed_art.call_deferred()


## Re-bind the rows on screen whose art landed this frame, and only those.
##
## The caches promote up to six textures a frame, and each one used to re-bind
## the whole window: ~100 row binds in one frame, each parsing its row's JSON
## and probing the disk for scraped art. 19 ms of a Quest 3 frame.
func _flush_landed_art() -> void:
	_art_flush_queued = false
	var ids := _art_landed_ids
	var stems := _art_landed_stems
	_art_landed_ids = {}
	_art_landed_stems = {}
	if not is_instance_valid(_romm_list) or romm_catalog == null:
		return
	for i: int in _romm_list.visible_indices():
		if i >= _romm_rows.size():
			continue
		var model: Dictionary = _romm_rows[i]
		# What _bind_rom_row asks the caches for: scraped art by the local
		# file's name, RomM covers by the row's rom id.
		var local_path := str(model.get("path", ""))
		var hit := not stems.is_empty() and not local_path.is_empty() \
			and stems.has(local_path.get_file().get_basename())
		if not hit and not ids.is_empty():
			var cat_index := int(model.get("index", -1))
			hit = cat_index >= 0 and ids.has(romm_catalog.rom_id_at(cat_index))
		if hit:
			# Tiles take the art alone; a row of the classic list is bound whole.
			if _game_tiles == null or not _game_tiles.refresh_art(i):
				_romm_list.rebind_index(i)


func _system_label(systemid: String) -> String:
	var sysname := core_db.get_systemname_for_id(systemid)
	return sysname if not sysname.is_empty() else systemid


func _show_game_detail_panel(game: Dictionary, systemid: String, local_path: String) -> void:
	_close_game_detail_panel()

	_game_detail_panel = PanelContainer.new()
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(MenuTheme.color(&"page"), 0.98)
	for k in ["corner_radius_top_left","corner_radius_top_right",
			  "corner_radius_bottom_left","corner_radius_bottom_right"]:
		bg.set(k, 8)
	_game_detail_panel.add_theme_stylebox_override("panel", bg)
	_game_detail_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var margin := MarginContainer.new()
	for side in ["margin_top","margin_bottom","margin_left","margin_right"]:
		margin.add_theme_constant_override(side, 14)
	_game_detail_panel.add_child(margin)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(scroll)
	MenuStyle.fat_vscroll_bar(scroll)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 8)
	scroll.add_child(vbox)

	# Title
	var title := Label.new()
	title.text = game.get("name", "Unknown")
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", MenuStyle.COLOR_TITLE)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(title)
	vbox.add_child(HSeparator.new())

	# Metadata
	SpawnScrapeUi.info_row(vbox, "Developer", game.get("developer", ""))
	SpawnScrapeUi.info_row(vbox, "Publisher", game.get("publisher", ""))
	SpawnScrapeUi.info_row(vbox, "Genre", game.get("genre", ""))
	SpawnScrapeUi.info_row(vbox, "File", local_path)
	# The FILE's region, not the game's: a game's variants differ in exactly this.
	var region := str(_rom_entry_for(game, local_path).get("region", ""))
	var flag := MenuIcons.region_flag(region)
	var region_lbl := SpawnScrapeUi.info_row(vbox, "Region",
		region if flag.is_empty() else "%s  %s" % [flag, region])
	if region_lbl != null:
		region_lbl.add_theme_font_override("font", MenuIcons.symbols())

	vbox.add_child(HSeparator.new())

	# Description
	var desc: String = game.get("desc", "")
	if not desc.is_empty():
		var desc_lbl := Label.new()
		desc_lbl.text = desc
		desc_lbl.add_theme_font_size_override("font_size", 16)
		desc_lbl.add_theme_color_override("font_color", MenuStyle.COLOR_LICENSE)
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vbox.add_child(desc_lbl)
		vbox.add_child(HSeparator.new())

	# ROM variants button (if game has more than 1 ROM)
	var roms: Array = game.get("roms", [])
	if roms.size() > 1:
		var variants_btn := Button.new()
		variants_btn.text = "  ROM Variants (%d)  " % roms.size()
		variants_btn.custom_minimum_size = Vector2(0, 56)
		variants_btn.add_theme_font_size_override("font_size", 20)
		variants_btn.pressed.connect(_show_rom_variants_panel.bind(game, systemid))
		vbox.add_child(variants_btn)

	# Close button
	var close_btn := Button.new()
	close_btn.text = "  CLOSE  "
	close_btn.custom_minimum_size = Vector2(0, 56)
	close_btn.add_theme_font_size_override("font_size", 20)
	close_btn.pressed.connect(_close_game_detail_panel)
	vbox.add_child(close_btn)

	get_parent().add_child(_game_detail_panel)


func _close_game_detail_panel() -> void:
	_close_rom_variants_panel()
	if _game_detail_panel and is_instance_valid(_game_detail_panel):
		_game_detail_panel.queue_free()
	_game_detail_panel = null


# ── Hold sub-menu: what to spawn an entry AS ─────────────────────────────────
#
# A press held for a second (HoldPress) opens one of these instead of
# spawning. A full-rect overlay like the panels above and for the same reason:
# a PopupMenu is an embedded Window, and the second VR press dismisses it.


## Whether this platform's ROM rows open a sub-menu when held.
static func _has_spawn_options(systemid: String) -> bool:
	# A system with added bodies always has a body to pick.
	if ModCartShells.has_added(systemid):
		return true
	# A mod's shells: only when there is something to choose between.
	if ModCartShells.has(systemid):
		return ModCartShells.bodies(systemid).size() > 1 or ModCartShells.tintable(systemid)
	if systemid in ["n64", GbaCartShell.SYSTEMID, SnesCartShell.SYSTEMID, NesCartShell.SYSTEMID]:
		return true
	return GbCartShell.is_shell(systemid)


## The overlay's shell: a title with a close button, and the column to fill.
const OPTIONS_CARD := preload("res://Scenes/UI/spawn_options_card.tscn")

## The card a held tile's question is put on (SpawnOptionsCard), where the menu
## is on a 3D panel; and the tile it was opened from, in the panel's pixels.
var _options_popout: DropdownPanel = null
var _options_anchor := Rect2()
## With live 3D on, a held card's picture choices stand their things in boxes
## behind holes in the card (MenuTileStage), so the card stands this far off the
## menu and its boxes go at most this deep: a box behind the card ran into the
## menu at the usual 3.5 cm, and a console's needs about 6 (a choice's picture
## is 9 cm across). The menu tile's own thing, lifted toward the eye as it is
## pointed at, also stops short of the card there instead of poking through it.
const CARD_3D_Z := 0.09
const CARD_3D_DEPTH := 0.075
var _card_stage: MenuTileStage = null


## Where a held tile's question goes: a card in front of the tile, on a 3D
## panel in a theme of tiles; the page laid over the menu otherwise (a flat
## scene, the old theme). Either way the caller fills what this returns.
func _open_spawn_options_panel(title: String) -> VBoxContainer:
	_close_spawn_options_panel()
	var host := SpawnGameTiles._host_of(self)
	if host != null and MenuTheme.flag(&"spawn_tiles"):
		if not is_instance_valid(_options_popout):
			_options_popout = DropdownPanel.new()
			_options_popout.name = "SpawnOptionsPopout"
			_options_popout.options_scene = OPTIONS_CARD
			host.add_child(_options_popout)
		var card := _options_popout.card_ui() as SpawnOptionsCard
		if card != null:
			var live := MenuTileStage.enabled() and _thumbs != null
			_options_popout.z_offset = CARD_3D_Z if live else DropdownPanel.Z_OFFSET
			_options_popout.set_see_through(live)
			# The held tile was pointed at, so its thing is lifted out of the panel,
			# where the card's boxes now stand: back into its own box with it.
			for node: Node in host.get_children():
				if node is MenuTileStage:
					(node as MenuTileStage).clear_hover()
			if not card.close_requested.is_connected(_close_spawn_options_panel):
				card.close_requested.connect(_close_spawn_options_panel)
				card.content_resized.connect(func() -> void: _fit_options_card.call_deferred())
			_options_anchor = _held_tile_rect()
			_spawn_options_panel = card.panel()
			var rows := card.open(title)
			print("[Menu] options card: %s, over %s" % [title, _options_anchor])
			_fit_options_card.call_deferred()
			return rows
	_spawn_options_panel = PanelContainer.new()
	var bg := MenuStyle.rounded(MenuTheme.color(&"page"), 8)
	_spawn_options_panel.add_theme_stylebox_override("panel", bg)
	_spawn_options_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var margin := MarginContainer.new()
	for side in ["margin_top", "margin_bottom", "margin_left", "margin_right"]:
		margin.add_theme_constant_override(side, 14)
	_spawn_options_panel.add_child(margin)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(scroll)
	MenuStyle.fat_vscroll_bar(scroll)

	var vbox := MenuStyle.vbox(10)
	scroll.add_child(vbox)
	var row := MenuStyle.title_row(vbox, title, 24)
	MenuStyle.close_button(row, _close_spawn_options_panel)
	vbox.add_child(HSeparator.new())

	get_parent().add_child(_spawn_options_panel)
	return vbox


func _close_spawn_options_panel() -> void:
	if is_instance_valid(_card_stage):
		_card_stage.put_away()
	_card_stage = null
	# The card's panel is the card's own: it is emptied and put away, not freed.
	if _on_options_card():
		_options_popout.hide_panel()
		(_options_popout.card_ui() as SpawnOptionsCard).clear()
	elif _spawn_options_panel and is_instance_valid(_spawn_options_panel):
		_spawn_options_panel.queue_free()
	_spawn_options_panel = null


## Is the open options panel the card (and not the page over the menu)?
func _on_options_card() -> bool:
	if not is_instance_valid(_options_popout) or not is_instance_valid(_spawn_options_panel):
		return false
	var card := _options_popout.card_ui() as SpawnOptionsCard
	return card != null and card.panel() == _spawn_options_panel


## Size the card to what it holds and stand it over the tile it is about.
func _fit_options_card() -> void:
	if not _on_options_card():
		return
	var host := SpawnGameTiles._host_of(self)
	if host == null:
		return
	var card := _options_popout.card_ui() as SpawnOptionsCard
	_dress_options_card(card.content())
	# What stands at the card's foot (SPAWN) is dressed as what is on it.
	var foot := card.panel().find_child("Foot", true, false) as Control
	if foot != null and foot.visible:
		_dress_options_card(foot)
	_options_popout.show_card_for(host, _options_anchor, card.wanted_px(host.viewport_size.y - 80.0))


## The color wheel's width on the card, and the room a slider's value is given.
const CARD_WHEEL := 190.0
const CARD_VALUE := 42.0


## The same rows on a card a third the menu's width. Every question was built
## for a page as wide as the menu: four swatches across in 72 px bars, an 80 px
## bar to spawn. Here they are three across so a color's name is read whole,
## the height of a row, and the two buttons at the foot are the theme's own
## (the one that acts, and the quiet one). Done to whatever is on the card, a
## mod's rows included, each time it is fitted; it changes nothing twice.
func _dress_options_card(content: Control) -> void:
	for node: Node in content.find_children("*", "GridContainer", true, false):
		var grid := node as GridContainer
		if grid.columns > 3:
			grid.columns = 3
		# Names that are a sentence ("Yellow (Pokemon Yellow, Donkey Kong
		# Land)") are read two across, not cut short three across.
		var longest := 0
		for child: Node in grid.get_children():
			if child is Button:
				longest = maxi(longest, (child as Button).text.length())
		if longest > 22 and grid.columns > 2:
			grid.columns = 2
	# The color mixer was laid out for the whole menu: a 340 px wheel beside
	# its sliders is wider than the card, and what is wider than the card
	# pushes every row on it off the card's right edge. A smaller wheel, with
	# the sliders beside it taking what is left.
	var wheel := content.find_child("ShellWheel", true, false) as Control
	if wheel != null and wheel.custom_minimum_size.x > CARD_WHEEL:
		wheel.custom_minimum_size = Vector2(CARD_WHEEL, CARD_WHEEL)
		var mixer := wheel.get_parent() as BoxContainer
		if mixer != null:
			mixer.add_theme_constant_override("separation", 14)
			for part: Node in mixer.get_children():
				if part != wheel and part is Control:
					(part as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
					# The sliders' names, which share one width (_add_custom_shell): the
					# width of the longest at the card's smaller text, so the sliders
					# beside them get what that gives back.
					var named: Array[Label] = []
					var name_width := 0.0
					for label: Node in part.find_children("*", "Label", true, false):
						var shown := label as Label
						shown.add_theme_font_size_override("font_size", 15)
						if shown.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT and shown.custom_minimum_size.x > CARD_VALUE:
							# A slider's value ("212°", "100%"): the room that takes at this size.
							shown.custom_minimum_size.x = CARD_VALUE
						elif shown.custom_minimum_size.x > 90.0:
							named.append(shown)
							name_width = maxf(name_width, shown.get_theme_font("font").get_string_size(
								shown.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 6.0)
					for shown: Label in named:
						shown.custom_minimum_size.x = minf(name_width, 90.0)
					for slider: Node in part.find_children("*", "HSlider", true, false):
						(slider as Control).custom_minimum_size.x = 90.0
	for node: Node in content.find_children("*", "Button", true, false):
		var btn := node as Button
		# Drawn by themselves at a size of their own: not a row to be made a card's height.
		if btn is CartBodyTile or btn is ShellSwatch:
			continue
		if btn.name == &"SpawnVariant":
			for state: String in ["normal", "hover", "pressed"]:
				btn.remove_theme_stylebox_override(state)
			btn.theme_type_variation = &"PrimaryButton"
			btn.custom_minimum_size.y = 54
			btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
			btn.add_theme_font_size_override("font_size", 20)
		elif btn.name == &"MakeDefault":
			btn.theme_type_variation = &"QuietButton"
			btn.custom_minimum_size.y = 44
			btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
			btn.add_theme_font_size_override("font_size", 15)
		elif btn.custom_minimum_size.y >= 60.0:
			btn.custom_minimum_size.y = 40
			if btn.get_theme_font_size("font_size") > 16:
				btn.add_theme_font_size_override("font_size", 15)
			if btn.tooltip_text.is_empty():
				btn.tooltip_text = btn.text.strip_edges()


## The tile under the pointer, in the panel's pixels: what was held to ask. The
## middle of the menu where there is none (a card opened from a button on a page).
func _held_tile_rect() -> Rect2:
	var at: Node = get_viewport().gui_get_hovered_control() if is_inside_tree() else null
	while at != null and at != self:
		var tile := at as Button
		if tile != null and (tile.has_node("HoldPress") or tile.has_node("TileName")):
			var frame := tile.get_global_transform()
			return Rect2(frame.origin, tile.size * frame.get_scale())
		at = at.get_parent()
	var whole := get_global_transform()
	var middle := Rect2(whole.origin, size * whole.get_scale())
	return Rect2(middle.get_center(), Vector2.ZERO)


## Are a held card's choices pictures of what each gives? On the pop-out card,
## where a tile was held to ask; the page laid over the menu (Classic, a flat
## scene) keeps its painted bars.
func _card_pictures() -> bool:
	return _thumbs != null and _on_options_card()


## One choice on a held tile's card, as a picture of what it gives: the spawn
## token's own picture, the one its menu tile wears (shipped, a mod's, or baked
## here), landing through _fill_spawn_tiles like any tile's. Until there is one,
## and for a thing none is made of, a square of `color`. `said` is what the
## loading screen calls the thing if it has to be built.
func _picture_choice(label: String, token: String, color: Color, group: ButtonGroup, said := "") -> CartBodyTile:
	var tile := CartBodyTile.create(label, group)
	tile.plain(color)
	if token.is_empty():
		return tile
	if not said.is_empty() and MenuThumbBaker.token_name(token) != said:
		MenuThumbBaker.name_token(token, said)
	var art := tile.picture()
	if not _spawn_tile_art.has(token):
		_spawn_tile_art[token] = []
	(_spawn_tile_art[token] as Array).append(art)
	art.tree_exiting.connect(func() -> void:
		if _spawn_tile_art.has(token):
			(_spawn_tile_art[token] as Array).erase(art))
	var tex := _thumbs.get_or_request_token(token, _bake_shipped)
	tile.show_texture(tex)
	if tex == null:
		print("[Menu] options card: %s (%s) has no picture yet, asked for" % [label, token])
	_stand_on_choice(tile, art, token)
	return tile


## The stage standing the card's picture choices' things, made with its first
## choice; null off the card, in a flat scene or with live 3D off.
func _card_stage_for() -> MenuTileStage:
	if is_instance_valid(_card_stage):
		return _card_stage
	if not _card_pictures() or not MenuTileStage.enabled():
		return null
	var screen := _options_popout.screen()
	var card := _options_popout.card_ui() as SpawnOptionsCard
	if screen == null or card == null:
		return null
	_card_stage = MenuTileStage.new()
	_card_stage.name = "CardTileStage"
	_card_stage.depth_cap = CARD_3D_DEPTH
	screen.add_child(_card_stage)
	_card_stage.setup(screen, card.content(), _thumbs)
	print("[Menu] options card: its choices stand in 3D (boxes up to %.3f m deep, card %.3f m off the menu)"
		% [CARD_3D_DEPTH, _options_popout.z_offset])
	return _card_stage


## A picture choice on the card is a tile of its own: its thing stands in a box
## behind a hole where its picture is, and comes forward when pointed at, as a
## menu tile's does. The picture stays until the thing has been made.
func _stand_on_choice(tile: CartBodyTile, art: TextureRect, token: String) -> void:
	var stage := _card_stage_for()
	if stage == null:
		return
	var hole := ColorRect.new()
	hole.name = "Hole"
	hole.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hole.material = SpawnGameTiles._hole_material()
	hole.position = art.position
	hole.size = art.size
	hole.visible = false
	tile.add_child(hole)
	tile.move_child(hole, art.get_index() + 1)
	stage.assign_token(tile, hole, art, token)
	tile.mouse_entered.connect(func() -> void:
		if is_instance_valid(_card_stage):
			_card_stage.hover(tile, true))
	tile.mouse_exited.connect(func() -> void:
		if is_instance_valid(_card_stage):
			_card_stage.hover(tile, false))


## The box a card's picture choices wrap in.
static func _picture_flow(p_name: String) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.name = p_name
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 8)
	return flow


## A button painted in the colour it stands for. `group` makes it one of a set
## of which the chosen one wears a bright border.
static func _swatch_button(text: String, color: Color, group: ButtonGroup = null) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(0, 72)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_font_size_override("font_size", 20)
	btn.clip_text = true
	_paint_swatch(btn, color)
	if group != null:
		btn.toggle_mode = true
		btn.button_group = group
	return btn


## A swatch's fill, chosen border and ink, which is black or white by how light
## the fill is. Split out so a swatch can follow a colour being mixed.
static func _paint_swatch(btn: Button, color: Color) -> void:
	var ink := Color.BLACK if color.get_luminance() > 0.45 else Color.WHITE
	for state in ["font_color", "font_hover_color", "font_pressed_color",
			"font_hover_pressed_color", "font_focus_color"]:
		btn.add_theme_color_override(state, ink)
	var chosen := MenuStyle.rounded(color, 8)
	chosen.set_border_width_all(5)
	chosen.border_color = Color(0.55, 0.75, 1.0)
	for state in ["normal", "hover", "focus"]:
		btn.add_theme_stylebox_override(state, MenuStyle.rounded(color, 8))
	for state in ["pressed", "hover_pressed"]:
		btn.add_theme_stylebox_override(state, chosen)


## What the Shell heading reads while nothing else is chosen or pointed at.
const AUTO_SHELL_NAME := "Auto (from the ROM)"
## Between a palette's standard, released and never-used shells, beside the
## swatches' own spacing.
const SHELL_GROUP_GAP := 6.0
## The box the shell's heading, swatches and mixer are in.
const SHELL_SECTION := &"ShellSection"


## Shell, and for an N64, Super NES or Game Boy the body, of a cartridge (an NES
## cartridge has one body, so only its shell: grey, or the Zelda gold). Picked
## and then SPAWN is pressed; `spawn` takes the options dictionary. The swatches are
## the colors of what `rom_path` will spawn as (_shell_palettes) -- the system's own
## CartridgeColor palette, a Game Boy or Game Boy Color cartridge both shells', the
## Game Boy Camera only its own -- and a color the player mixes.
##
## Bodies are chips in a row that wraps, so a system may have any number of them.
## Shells are squares of their plastic (ShellSwatch), the name of the one chosen
## or pointed at read beside the heading; Custom's wheel and sliders open under
## its swatch only while it is the choice. SPAWN is at the card's foot, under the
## scroll: it was the last row of fourteen, below the fold.
func _show_cart_spawn_options(systemid: String, label: String, spawn: Callable, rom_path := "") -> void:
	var vbox := _open_spawn_options_panel(label)
	var chosen := {"shell_preset": "", "shell_color": "", "shell_flake": false, "body_region": ""}

	# A mod's shells are only offered colors when it said what they go on. Made
	# before the Body row, whose choice can turn a cartridge into a camera and so
	# refill the swatches.
	var shell_group := ButtonGroup.new()
	var auto_shell: ShellSwatch = null
	var swatches: VBoxContainer = null
	var shell_name: Label = null
	if not ModCartShells.has(systemid) or ModCartShells.tintable(systemid) 			or ModCartShells.added_tintable(systemid):
		auto_shell = ShellSwatch.create(AUTO_SHELL_NAME, Color.BLACK, shell_group, ShellSwatch.Kind.AUTO)
		auto_shell.name = "ShellAuto"
		auto_shell.button_pressed = true
		auto_shell.pressed.connect(_pick_shell.bind(chosen, "", "", false))
		swatches = MenuStyle.vbox(6)
		swatches.name = "ShellSwatches"
		shell_name = MenuStyle.label(AUTO_SHELL_NAME, MenuTheme.metric(&"hint_font"), MenuTheme.color(&"text_soft"))
		shell_name.name = "ShellName"
		shell_name.set_meta(ShellSwatch.CHOSEN_NAME, AUTO_SHELL_NAME)
		shell_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		shell_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		shell_name.clip_text = true
		auto_shell.name_on(shell_name)

	# With Live 3D tiles on, every body is a picture of the cartridge in it and
	# in the shell chosen so far; a system with one body gets that one picture.
	var pictures: CartBodyPictures = null
	if CartBodyPictures.wanted(_thumbs) and ExpansionCatalog.adapter_for_rom(rom_path).is_empty():
		pictures = CartBodyPictures.new()
		pictures.setup(_thumbs, systemid, rom_path, label)
		add_child(pictures)
		chosen["on_shell"] = func() -> void:
			if is_instance_valid(pictures):
				pictures.set_shell(str(chosen["shell_preset"]), str(chosen["shell_color"]), bool(chosen["shell_flake"]))
	print("[Menu] cart hold card: %s %s, bodies as %s" % [systemid, rom_path.get_file(),
		"pictures" if pictures != null else "chips"])

	# The first body is the default, and leaves body_region empty.
	var body_options: Array = []
	if ModCartShells.has(systemid):
		var mod_bodies := ModCartShells.bodies(systemid)
		if mod_bodies.size() > 1:
			body_options = [["Auto", ""]]
			for mod_body: Dictionary in mod_bodies:
				body_options.append([str(mod_body["label"]), str(mod_body["id"])])
	elif systemid == "n64":
		body_options = [["Auto", ""],
				["USA / PAL", N64CartShell.REGION_USA], ["Japan", N64CartShell.REGION_JPN]]
	elif systemid == SnesCartShell.SYSTEMID:
		body_options = [["Auto", ""],
				["Type A (groove)", SnesCartShell.TYPE_A], ["Type B (recess)", SnesCartShell.TYPE_B],
				["Super Famicom / PAL", SnesCartShell.SFC]]
	elif GbCartShell.is_shell(systemid):
		body_options = [["Auto", ""], ["Game Boy", GbcCartShell.BODY_GB],
				["Game Boy Color (clear)", GbcCartShell.BODY_GBC],
				["Game Boy Camera", GbCameraShell.BODY_CAMERA]]
	# Added bodies are listed after the defaults. A system with a single default body
	# gets a Standard button, so the player can still choose that body for a ROM that
	# a mod claims.
	var added_bodies := ModCartShells.added_bodies(systemid)
	if not added_bodies.is_empty():
		if body_options.is_empty():
			body_options = [["Auto", ""], ["Standard", ModCartShells.STANDARD_BODY]]
		for added: Dictionary in added_bodies:
			body_options.append([str(added["label"]), str(added["id"])])
	if not body_options.is_empty():
		vbox.add_child(MenuStyle.header("Body"))
		var bodies := HFlowContainer.new()
		bodies.name = "Bodies"
		bodies.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bodies.add_theme_constant_override("h_separation", 8)
		bodies.add_theme_constant_override("v_separation", 8)
		vbox.add_child(bodies)
		var body_group := ButtonGroup.new()
		for body: Array in body_options:
			var body_btn: Button = null
			if pictures != null:
				var tile := CartBodyTile.create(body[0], body_group)
				pictures.add(tile, body[1])
				body_btn = tile
			else:
				body_btn = Button.new()
				body_btn.text = body[0]
				body_btn.theme_type_variation = &"Chip"
				body_btn.custom_minimum_size.y = MenuTheme.metric(&"chip_height")
				body_btn.toggle_mode = true
				body_btn.button_group = body_group
			body_btn.button_pressed = body[1] == ""
			if body[1] == "":
				body_btn.tooltip_text = "The body this ROM's cartridge came in"
			body_btn.pressed.connect(func() -> void:
				chosen["body_region"] = body[1]
				if swatches != null:
					_fill_shell_swatches(swatches, systemid, rom_path, chosen, auto_shell, shell_name))
			bodies.add_child(body_btn)
	elif pictures != null:
		# One body: no choice to make, and still the picture the colors are tried on.
		var only := CartBodyTile.create("")
		only.name = "ShellPreview"
		only.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		vbox.add_child(only)
		pictures.add(only, "")

	if swatches != null:
		# Everything about the shell in one box, shown while the chosen body takes
		# a color (_fill_shell_swatches).
		var section := MenuStyle.vbox(10)
		section.name = SHELL_SECTION
		vbox.add_child(section)
		var shell_head := MenuStyle.hbox(12)
		shell_head.add_child(MenuStyle.header("Shell"))
		shell_head.add_child(shell_name)
		section.add_child(shell_head)
		var own := HFlowContainer.new()
		own.name = "ShellOwn"
		own.add_theme_constant_override("h_separation", 6)
		own.add_theme_constant_override("v_separation", 6)
		section.add_child(own)
		own.add_child(auto_shell)
		_add_custom_shell(section, own, shell_group, chosen, shell_name)
		section.add_child(swatches)
		_fill_shell_swatches(swatches, systemid, rom_path, chosen, auto_shell, shell_name)

	var foot := _spawn_options_foot(vbox)
	if foot == vbox:
		vbox.add_child(MenuStyle.spacer(6))
	var go := MenuStyle.row_button("  +  SPAWN", 26, 0, 80, false)
	go.name = "SpawnVariant"
	go.add_theme_stylebox_override("normal", MenuStyle.rounded(MenuStyle.COLOR_BTN_DL, 8))
	go.pressed.connect(func() -> void:
		var options := {}
		for key: String in chosen:
			var value: Variant = chosen[key]
			if (value is bool and value) or (value is String and not value.is_empty()):
				options[key] = value
		_close_spawn_options_panel()
		spawn.call(options))
	foot.add_child(go)


## Where an options panel's SPAWN goes: the card's foot, which does not scroll
## with the choices, or the end of the rows on the page that covers the menu
## (the Classic theme, and a menu with no panel to hang a card on).
func _spawn_options_foot(rows: VBoxContainer) -> Container:
	if _on_options_card():
		return (_options_popout.card_ui() as SpawnOptionsCard).foot()
	return rows


## The palettes a hold menu offers, [title, palette] each: the Game Boy Camera's
## own colors on a camera, and on a cartridge the system's, which for the game's
## Game Boy shells are both shells' (a swatch brings its shell's body). Never the
## camera's on a cartridge or a cartridge's on the camera.
static func _shell_palettes(systemid: String, camera: bool, model := "") -> Array:
	if camera:
		return [["Game Boy Camera", CartridgeColor.get_palette(GbCameraShell.PALETTE)]]
	# An added body offers only its row's colours.
	if ModCartShells.is_added_body(systemid, model):
		var added := CartridgeColor.get_palette(ModCartShells.palette_key(systemid, model))
		return [["", added]] if added != null else []
	if GbCartShell.is_shell(systemid) and not ModCartShells.has(systemid):
		return [["Game Boy", CartridgeColor.get_palette(GbCartShell.SYSTEMID)],
				["Game Boy Color", CartridgeColor.get_palette(GbcCartShell.PALETTE)]]
	# Null for a mod's shells that came with no colors of their own.
	var own := CartridgeColor.get_palette(systemid)
	return [["", own]] if own != null else []


## Whether a Game Boy ROM's hold menu spawns the camera with `body_region` forced:
## the camera's ROM left on Auto, or the camera's body chosen, the game's or a mod's.
static func _spawns_camera(systemid: String, rom_path: String, body_region: String) -> bool:
	if not GbCartShell.is_shell(systemid):
		return false
	var model := RetroCartridge.body_model_for(systemid, rom_path, body_region, &"")
	return model == GbCameraShell.BODY or model == RetroCartridge.camera_body_for(systemid)


## A hold menu's shell swatches, into `box`, for what `chosen` spawns. Asked again
## on every Body pick, and refilled only when the palette changes: a cartridge
## turns into the camera or back, or the pick moves to or from a body that a mod
## added. A swatch that goes with the old ones gives the choice back to Auto.
## `readout` is the label beside the Shell heading, which each swatch names itself on.
static func _fill_shell_swatches(box: VBoxContainer, systemid: String, rom_path: String,
		chosen: Dictionary, auto_shell: Button, readout: Label = null) -> void:
	# The colors go with the body: one that would not be painted is offered none,
	# and a color picked for the body before it is dropped.
	var section := box.get_parent() as Control
	if section != null and section.name == SHELL_SECTION:
		var takes := _body_takes_color(systemid, rom_path, str(chosen["body_region"]))
		if section.visible != takes:
			print("[Menu] cart hold card: %s body '%s' %s" % [systemid, str(chosen["body_region"]),
				"takes a color" if takes else "takes no color, the shell choices are put away"])
		section.visible = takes
		if not takes and not (str(chosen["shell_preset"]).is_empty() and str(chosen["shell_color"]).is_empty()):
			auto_shell.button_pressed = true
			_pick_shell(chosen, "", "", false)
		# And the player's own color with it: a body whose mod said its palette is
		# all it comes in has no Custom swatch, and a color mixed before is dropped.
		var custom := section.find_child("ShellCustom", true, false) as Button
		if custom != null:
			var mixes := _body_mixes(systemid, rom_path, str(chosen["body_region"]))
			if custom.visible != mixes:
				print("[Menu] cart hold card: %s body '%s' %s" % [systemid, str(chosen["body_region"]),
					"takes a mixed color" if mixes else "comes in its palette only, the mixer is put away"])
			custom.visible = mixes
			if not mixes and not str(chosen["shell_color"]).is_empty():
				auto_shell.button_pressed = true
				_pick_shell(chosen, "", "", false)
	var camera := _spawns_camera(systemid, rom_path, str(chosen["body_region"]))
	# The swatches change when the pick moves to a body with a different palette.
	var model := RetroCartridge.body_model_for(systemid, rom_path, str(chosen["body_region"]), &"")
	var key := "camera" if camera else ModCartShells.palette_key(systemid, model)
	if box.has_meta(&"palette") and str(box.get_meta(&"palette")) == key:
		return
	box.set_meta(&"palette", key)
	if not str(chosen["shell_preset"]).is_empty():
		auto_shell.button_pressed = true
		_pick_shell(chosen, "", "", false)
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()
	for entry: Array in _shell_palettes(systemid, camera, model):
		var palette: CartridgeShellPalette = entry[1]
		# Titled only where there are several to tell apart (a Game Boy's two shells).
		if not str(entry[0]).is_empty():
			box.add_child(MenuStyle.hint(entry[0]))
		# One wrapping run of a palette's shells: the standard plastic, the ones a
		# release used, then those offered by Nintendo and never used, a gap between
		# each. A line and a caption for each was three rows to hold one grey square.
		var row := HFlowContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("h_separation", 6)
		row.add_theme_constant_override("v_separation", 6)
		box.add_child(row)
		for availability: CartridgeShellPreset.Availability in [
				CartridgeShellPreset.Availability.STANDARD,
				CartridgeShellPreset.Availability.RELEASED,
				CartridgeShellPreset.Availability.OFFERED_ONLY]:
			var presets := palette.with_availability(availability)
			if presets.is_empty():
				continue
			if row.get_child_count() > 0:
				var gap := Control.new()
				gap.custom_minimum_size = Vector2(SHELL_GROUP_GAP, ShellSwatch.SIDE)
				gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
				row.add_child(gap)
			for preset: CartridgeShellPreset in presets:
				var swatch := ShellSwatch.of_preset(preset, palette, auto_shell.button_group)
				swatch.pressed.connect(_pick_shell.bind(chosen, String(preset.id), "", false))
				swatch.name_on(readout)
				row.add_child(swatch)


## Whether the body `body_region` gives this ROM is painted in a shell color at
## all, asked the way the cartridge itself decides (RetroCartridge._paint_model):
## the camera wears its own colors, and any other body the finish
## ModCartShells.shell_finish names for its model, which is none for a mod's
## body that said nothing of its plastic.
static func _body_takes_color(systemid: String, rom_path: String, body_region: String) -> bool:
	if _spawns_camera(systemid, rom_path, body_region):
		return true
	var model := RetroCartridge.body_model_for(systemid, rom_path, body_region, &"")
	return not ModCartShells.shell_finish(systemid, rom_path, model, "").is_empty()


## Whether the body `body_region` gives this ROM is offered a color of the
## player's own mixing beside its palette (ModCartShells.mixes). The camera is the
## game's whoever holds the system, and always is.
static func _body_mixes(systemid: String, rom_path: String, body_region: String) -> bool:
	if _spawns_camera(systemid, rom_path, body_region):
		return true
	return ModCartShells.mixes(systemid, RetroCartridge.body_model_for(systemid, rom_path, body_region, &""))


## One shell choice replaces the last: a preset id, or a mixed "#rrggbb" and
## whether it is metal flake. Empty preset and color is Auto. `chosen`'s
## "on_shell", where the card has pictures of its bodies, is told.
static func _pick_shell(chosen: Dictionary, preset: String, color: String, flake: bool) -> void:
	chosen["shell_preset"] = preset
	chosen["shell_color"] = color
	chosen["shell_flake"] = flake
	if chosen.has("on_shell"):
		(chosen["on_shell"] as Callable).call()


## A color of the player's own: a swatch in the shell group, beside Auto in
## `own`, wearing the color inside a ring of hues, and under that row a color
## wheel with the hue, saturation and brightness sliders and a Metal flakes
## switch beside it. The mixer is there only while Custom is the choice: open on
## every card it was most of the card's height, for the one player in ten who
## mixes. The wheel shows hue and saturation at a glance and picks both in one
## drag; the sliders set each exactly, and the two follow each other. Not Godot's
## ColorPicker, whose wheel and fields are sized for a mouse, whose hex field
## wants a keyboard, and whose eyedropper cannot see out of a headset. Touching
## any of them picks the swatch; so does pressing it.
func _add_custom_shell(vbox: VBoxContainer, own: Container, shell_group: ButtonGroup,
		chosen: Dictionary, readout: Label) -> void:
	var swatch := ShellSwatch.create("", CUSTOM_SHELL_START, shell_group, ShellSwatch.Kind.CUSTOM)
	swatch.name = "ShellCustom"
	own.add_child(swatch)
	swatch.name_on(readout)
	var mixer := MenuStyle.hbox(28)
	mixer.name = "ShellMixer"
	mixer.visible = false
	vbox.add_child(mixer)
	var wheel := HsvWheel.create(CUSTOM_SHELL_WHEEL)
	wheel.name = "ShellWheel"
	mixer.add_child(wheel)
	var controls := MenuStyle.vbox(10)
	mixer.add_child(controls)
	var sliders: Array[HSlider] = []
	var readouts: Array[Label] = []
	var names: Array[Label] = []
	for row: Array in [["Hue", "ShellHue", 359.0, CUSTOM_SHELL_START.h * 360.0],
			["Saturation", "ShellSaturation", 100.0, CUSTOM_SHELL_START.s * 100.0],
			["Brightness", "ShellBrightness", 100.0, CUSTOM_SHELL_START.v * 100.0]]:
		var parts := MenuStyle.menu_slider_row(controls, row[0], 0.0, row[2], 1.0)
		var slider: HSlider = parts[0]
		slider.name = row[1]
		slider.value = row[3]
		sliders.append(slider)
		readouts.append(parts[1])
		if parts.size() > 2:
			names.append(parts[2])
	# Where a row is name, slider, value on one line, the SLIDER takes the room
	# the row has and the names are one width, so the three sliders line up: the
	# name took it before and left a short slider beside a gap.
	var name_width := 0.0
	for shown: Label in names:
		# By its text: a label that may wrap says its least width is no width.
		name_width = maxf(name_width, shown.get_theme_font("font").get_string_size(shown.text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, shown.get_theme_font_size("font_size")).x + 4.0)
	for shown: Label in names:
		shown.size_flags_horizontal = Control.SIZE_FILL
		shown.custom_minimum_size.x = name_width
	if not names.is_empty():
		for slider in sliders:
			slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var flake := MenuStyle.switch_row(controls, "Metal flakes", false, 22, 56)
	flake.name = "ShellFlake"

	var refresh := func(pick: bool) -> void:
		var c := Color.from_hsv(sliders[0].value / 360.0, sliders[1].value / 100.0,
			sliders[2].value / 100.0)
		var hex := "#" + c.to_html(false)
		swatch.color = c
		swatch.flakes = flake.button_pressed
		swatch.say("Custom  %s%s" % [hex, "  metal flakes" if flake.button_pressed else ""])
		wheel.set_hsv(sliders[0].value / 360.0, sliders[1].value / 100.0, sliders[2].value / 100.0)
		readouts[0].text = "%d°" % int(sliders[0].value)
		readouts[1].text = "%d%%" % int(sliders[1].value)
		readouts[2].text = "%d%%" % int(sliders[2].value)
		if pick:
			# Setting button_pressed moves the group's choice without emitting
			# `pressed`, so the choice is recorded here too.
			swatch.button_pressed = true
			_pick_shell(chosen, "", hex, flake.button_pressed)
	refresh.call(false)
	swatch.toggled.connect(func(on: bool) -> void: mixer.visible = on)
	for slider in sliders:
		slider.value_changed.connect(func(_v: float) -> void: refresh.call(true))
	flake.toggled.connect(func(_on: bool) -> void: refresh.call(true))
	swatch.pressed.connect(func() -> void: refresh.call(true))
	# The wheel sets the two sliders it covers. A pick that leaves both where they
	# were changes neither, so it picks the swatch itself.
	wheel.picked.connect(func(h: float, s: float) -> void:
		sliders[0].value = h * 360.0
		sliders[1].value = s * 100.0
		refresh.call(true))


## Fetch a game: its board, and the disc folder RomM lists beside it when there is one. The
## downloader works one at a time, so the disc follows the board.
func _enqueue_game(entry: Dictionary, disc_entry: Dictionary, systemid: String) -> void:
	romm_downloader.enqueue(entry, systemid)
	if disc_entry.is_empty():
		return
	if ArcadeDiscs.server_holds_disc(disc_entry):
		print("[RomM] %s: board (rom %d) and disc folder (rom %d) queued" % [str(entry.get("name", "")),
				int(entry.get("id", 0)), int(disc_entry.get("id", 0))])
		romm_downloader.enqueue(disc_entry, systemid)
	else:
		# Said, not skipped in silence: the game will run without its disc and the player should know why.
		var said := "%s: RomM lists a disc folder for it but holds no files in it. Rescan the platform in RomM." % str(entry.get("name", "This game"))
		push_warning("[RomM] %s (board rom %d, disc folder rom %d)" % [said, int(entry.get("id", 0)), int(disc_entry.get("id", 0))])
		Activity.note(said, ActivityLog.Tone.WARN, ActivityLog.NOTE_FAIL_SECONDS, "romm:disc:%d" % int(entry.get("id", 0)))


## An arcade game that has a disc: spawn the board or the disc. They are two objects, and the
## cabinet's bay wants both.
func _show_arcade_game_choice(label: String, spawn_board: Callable, disc_path: String,
		systemid: String) -> void:
	var vbox := _open_spawn_options_panel(label)
	vbox.add_child(MenuStyle.hint("This game runs from a board and a disc. A cabinet needs both in its bay."))
	var board_btn := MenuStyle.row_button("  +  Spawn %s" % ArcadeDiscs.BOARD_NAME, 26, 0, 80, false)
	board_btn.add_theme_stylebox_override("normal", MenuStyle.rounded(MenuStyle.COLOR_BTN_DL, 8))
	board_btn.pressed.connect(func() -> void:
		_close_spawn_options_panel()
		spawn_board.call({}))
	vbox.add_child(board_btn)
	var disc_btn := MenuStyle.row_button("  +  Spawn %s" % ArcadeDiscs.DISC_NAME, 26, 0, 80, false)
	disc_btn.add_theme_stylebox_override("normal", MenuStyle.rounded(MenuStyle.COLOR_BTN_DL, 8))
	disc_btn.pressed.connect(func() -> void:
		_close_spawn_options_panel()
		spawn_cartridge_requested.emit(disc_path, label, systemid, {}))
	vbox.add_child(disc_btn)


## Which of its colors to spawn a console in: one swatch for each of the
## `variants` its row lists (SystemModelRegistry), painted in that variant's own
## color. It opens on the first, which is the console as a plain press spawns
## it, and picking that one asks for nothing: the token then names no color, so
## the save records none.
##
## It opens on the row's default, and MAKE DEFAULT makes the color picked what a
## plain press of the row spawns from then on. `base` is the token a color is
## asked of when it is not the row's own: a card row's is "memory_card", and a
## new card is its console's family's, "<family>_memory_card".
func _show_model_spawn_options(systemid: String, item: Dictionary, base: String = "") -> void:
	var vbox := _open_spawn_options_panel(str(item.get("label", "Console")))
	var variants: Array = item.get("variants", [])
	var row_token := _default_key(systemid, SpawnCatalog.spawn_token(systemid, item))
	var chosen := {"variant": _row_default(row_token, variants)}

	# What the choices are: a console's colors, or what a row names (a set's pieces).
	vbox.add_child(MenuStyle.header(str(item.get("variants_heading", "Color"))))
	var group := ButtonGroup.new()
	# On the card each color is a picture of the thing in it; on the page over
	# the menu, a bar painted that color.
	var pictures := _card_pictures()
	var grid: Container = null
	if pictures:
		grid = _picture_flow("Variants")
	else:
		var bars := GridContainer.new()
		bars.name = "Variants"
		bars.columns = 4
		bars.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bars.add_theme_constant_override("h_separation", 10)
		bars.add_theme_constant_override("v_separation", 10)
		grid = bars
	vbox.add_child(grid)
	print("[Menu] color card: %s, %d colors as %s" % [row_token, variants.size(),
		"pictures" if pictures else "bars"])
	for i in variants.size():
		var variant: Dictionary = variants[i]
		var id := str(variant.get("id", ""))
		var asked := "" if i == 0 else id
		var named := str(variant.get("label", id))
		var swatch: Button = null
		if pictures:
			swatch = _picture_choice(named, _in_color(base, asked) if not base.is_empty()
				else SpawnCatalog.spawn_token(systemid, item, asked),
				SystemModelRegistry.variant_color(variant), group,
				"%s (%s)" % [str(item.get("label", "")), named])
		else:
			swatch = _swatch_button(named, SystemModelRegistry.variant_color(variant), group)
		swatch.button_pressed = asked == chosen["variant"]
		grid.add_child(swatch)

	# MAKE DEFAULT and SPAWN in the card's foot, under the colors and never
	# scrolled away with them: on a card of 34 DS Lite colors they were at the end
	# of the list, out of sight, and the wheel scrolled the menu behind the card.
	var foot := _spawn_options_foot(vbox)
	if foot == vbox:
		vbox.add_child(MenuStyle.spacer(6))
	var make_default := MenuStyle.row_button("  MAKE DEFAULT", 22, 0, 64, false)
	make_default.name = "MakeDefault"
	var show_default := func() -> void:
		var is_default: bool = chosen["variant"] == _row_default(row_token, variants)
		make_default.disabled = is_default
		make_default.text = "  DEFAULT FOR THIS ROW" if is_default else "  MAKE DEFAULT"
	show_default.call()
	for i in grid.get_child_count():
		var asked := "" if i == 0 else str((variants[i] as Dictionary).get("id", ""))
		(grid.get_child(i) as Button).pressed.connect(func() -> void:
			chosen["variant"] = asked
			show_default.call())
	make_default.pressed.connect(func() -> void:
		AppPrefs.set_spawn_default(row_token, _kept_default(chosen["variant"], variants))
		show_default.call()
		# The row behind the panel shows the new default's swatch.
		if _systems_browser != null:
			_systems_browser.refresh_detail())
	foot.add_child(make_default)
	var go := MenuStyle.row_button("  +  SPAWN", 26, 0, 80, false)
	go.name = "SpawnVariant"
	go.add_theme_stylebox_override("normal", MenuStyle.rounded(MenuStyle.COLOR_BTN_DL, 8))
	go.pressed.connect(func() -> void:
		var variant: String = chosen["variant"]
		var token := _in_color(base, variant) if not base.is_empty() \
			else SpawnCatalog.spawn_token(systemid, item, variant)
		print("[Menu] color card SPAWN: %s -> %s" % [row_token, token])
		_close_spawn_options_panel()
		spawn_requested.emit(token))
	foot.add_child(go)


## How long a lead is and what colour its plugs are. Two choices, so they are
## picked and then SPAWN is pressed -- the same shape as the cartridge panel above,
## and the reason this one no longer spawns on the first tap.
##
## Both groups OPEN ON WHAT THE LEAD ALREADY IS (3 m, grey plugs) and picking
## those forces nothing. There is no "Default" button in either group: it would be
## a second button for an outcome already on screen, differing only in whether the
## save records a field, which a player cannot see and should not be asked about.
func _show_lead_spawn_options(label: String, token: String) -> void:
	var vbox := _open_spawn_options_panel(label)
	var chosen := {"color": String(CompositeCable.SHIPPED_PLUG_COLOR),
		"length": CompositeCable.SHIPPED_LENGTH}
	var plain := Color(0.18, 0.18, 0.35)

	vbox.add_child(MenuStyle.header("Length"))
	var lengths := MenuStyle.hbox(10)
	vbox.add_child(lengths)
	var length_group := ButtonGroup.new()
	for row: Array in CompositeCable.SPAWN_LENGTHS:
		var length_btn := _swatch_button(row[1], plain, length_group)
		length_btn.button_pressed = row[0] == CompositeCable.SHIPPED_LENGTH
		length_btn.pressed.connect(func() -> void: chosen["length"] = row[0])
		lengths.add_child(length_btn)

	vbox.add_child(MenuStyle.header("Plug color"))
	var color_group := ButtonGroup.new()
	var grid := GridContainer.new()
	grid.columns = 4
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	vbox.add_child(grid)
	for id: StringName in RcaJack.PLUG_COLORS:
		var swatch := _swatch_button(RcaJack.PLUG_COLORS[id][0], RcaJack.PLUG_COLORS[id][1],
			color_group)
		swatch.button_pressed = id == CompositeCable.SHIPPED_PLUG_COLOR
		swatch.pressed.connect(func() -> void: chosen["color"] = String(id))
		grid.add_child(swatch)

	var foot := _spawn_options_foot(vbox)
	if foot == vbox:
		vbox.add_child(MenuStyle.spacer(6))
	var go := MenuStyle.row_button("  +  SPAWN", 26, 0, 80, false)
	go.add_theme_stylebox_override("normal", MenuStyle.rounded(MenuStyle.COLOR_BTN_DL, 8))
	go.pressed.connect(func() -> void:
		# An empty field is "the lead's own" at the other end, so the two choices the
		# menu opened on send nothing rather than pinning a value that merely happens
		# to match the scene -- a player who only changed the colour does not also
		# fix the length.
		var metres: float = chosen["length"]
		var colour: String = chosen["color"]
		_close_spawn_options_panel()
		spawn_requested.emit("%s:%s:%s" % [token,
			"" if colour == CompositeCable.SHIPPED_PLUG_COLOR else colour,
			"" if is_equal_approx(metres, CompositeCable.SHIPPED_LENGTH) else str(metres)]))
	foot.add_child(go)


## A game's saves and achievements, without going and finding the cartridge.
##
## The page IS the cartridge menu's — an embedded CartridgeOptions2D driven by a
## CartridgeOptionsPanel — so save recovery, RomM sync and the achievement list
## behave here exactly as they do there, and are written once.
##
## What it is pointed at depends on the room: the actual cartridge when one for
## this ROM has been spawned, so choosing a save binds it the way it always did;
## otherwise a CartridgeSaveTarget standing in for the ROM, which reads and syncs
## but has nothing to bind to.
func _show_game_saves_panel(systemid: String, rom_path: String, label: String) -> void:
	_close_game_saves_panel()

	_game_saves_panel = PanelContainer.new()
	var bg := StyleBoxFlat.new()
	# Opaque: a list of save timestamps with the library's rows showing through it
	# is unreadable, and this page covers the whole content area.
	bg.bg_color = MenuTheme.color(&"page")
	for k in ["corner_radius_top_left", "corner_radius_top_right",
			  "corner_radius_bottom_left", "corner_radius_bottom_right"]:
		bg.set(k, 8)
	_game_saves_panel.add_theme_stylebox_override("panel", bg)
	_game_saves_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var margin := MarginContainer.new()
	for side in ["margin_top", "margin_bottom", "margin_left", "margin_right"]:
		margin.add_theme_constant_override(side, 14)
	_game_saves_panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	margin.add_child(vbox)

	var ui := CartridgeOptions2D.create_embedded()
	vbox.add_child(ui)

	var close_btn := Button.new()
	close_btn.text = "  CLOSE  "
	close_btn.custom_minimum_size = Vector2(0, 56)
	close_btn.add_theme_font_size_override("font_size", 20)
	close_btn.pressed.connect(_close_game_saves_panel)
	vbox.add_child(close_btn)

	get_parent().add_child(_game_saves_panel)

	# The driver goes in the page, so closing the page takes it with it. It is a
	# bare CartridgeOptionsPanel — no quad of its own, external UI only.
	_game_saves_driver = CartridgeOptionsPanel.new()
	_game_saves_panel.add_child(_game_saves_driver)
	var target: Object = _spawned_cartridge_for(rom_path)
	if target == null:
		target = CartridgeSaveTarget.create(systemid, rom_path, label)
	_game_saves_driver.adopt_external_ui(ui, target)


## The cartridge in the room holding this ROM, or null.
func _spawned_cartridge_for(rom_path: String) -> RetroCartridge:
	if rom_path.is_empty():
		return null
	for n: Node in get_tree().get_nodes_in_group("cartridge"):
		var cart := n as RetroCartridge
		if cart != null and cart.rom_path == rom_path:
			return cart
	return null


func _close_game_saves_panel() -> void:
	if _game_saves_panel and is_instance_valid(_game_saves_panel):
		_game_saves_panel.queue_free()
	_game_saves_panel = null
	_game_saves_driver = null


## What is written on a memory pack, without spawning it first.
##
## The same BsxPackContents2D the in-world panel floats beside the pack, embedded
## here — one list, two ways of reaching it. No driver object: unlike the saves
## page, which needs a CartridgeOptionsPanel to act on a real cartridge, a pack
## listing is read straight out of the file and acts on nothing.
func _show_pack_contents_panel(pack_path: String) -> void:
	_close_pack_contents_panel()

	_pack_contents_panel = PanelContainer.new()
	var bg := StyleBoxFlat.new()
	bg.bg_color = MenuTheme.color(&"page")
	_pack_contents_panel.add_theme_stylebox_override("panel", bg)
	_pack_contents_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	_pack_contents_panel.add_child(margin)

	var col := MenuStyle.vbox(10)
	margin.add_child(col)

	var ui := BsxPackContents2D.create_embedded()
	ui.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(ui)

	var close := MenuStyle.row_button("  CLOSE  ", 22, 0, 56, false)
	close.pressed.connect(_close_pack_contents_panel)
	col.add_child(close)

	get_parent().add_child(_pack_contents_panel)

	# After the tree add: populate() walks the node it built in _ready().
	var data := FileAccess.get_file_as_bytes(pack_path)
	ui.populate(pack_path.get_file().get_basename(),
		BsxPack.programmes_of(data),
		BsxPack.free_blocks(data),
		BsxPack.BLOCK_COUNT)


func _close_pack_contents_panel() -> void:
	if _pack_contents_panel and is_instance_valid(_pack_contents_panel):
		_pack_contents_panel.queue_free()
	_pack_contents_panel = null


func _show_rom_variants_panel(game: Dictionary, systemid: String) -> void:
	_close_rom_variants_panel()

	_rom_variants_panel = PanelContainer.new()
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.12, 0.12, 0.22, 0.98)
	for k in ["corner_radius_top_left","corner_radius_top_right",
			  "corner_radius_bottom_left","corner_radius_bottom_right"]:
		bg.set(k, 8)
	_rom_variants_panel.add_theme_stylebox_override("panel", bg)
	_rom_variants_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var margin := MarginContainer.new()
	for side in ["margin_top","margin_bottom","margin_left","margin_right"]:
		margin.add_theme_constant_override(side, 14)
	_rom_variants_panel.add_child(margin)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(scroll)
	MenuStyle.fat_vscroll_bar(scroll)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 8)
	scroll.add_child(vbox)

	vbox.add_child(MenuStyle.label("ROM VARIANTS", 22, MenuStyle.COLOR_TITLE))
	vbox.add_child(HSeparator.new())

	var game_id: String = game.get("game_id", "")
	var roms: Array = game.get("roms", [])

	for rom: Dictionary in roms:
		var row := HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.custom_minimum_size = Vector2(0, 64)

		# Star (preferred) button
		var is_preferred: bool = rom.get("preferred", false)
		var star_btn := Button.new()
		star_btn.text = "⭐" if is_preferred else "☆"
		star_btn.custom_minimum_size = Vector2(56, 56)
		star_btn.add_theme_font_size_override("font_size", 22)
		var rom_path_rel: String = rom.get("path", "")
		star_btn.pressed.connect(func():
			gamelist_manager.set_preferred_rom(systemid, game_id, rom_path_rel)
			gamelist_manager.save_gamelist(systemid)
			gamelist_manager.invalidate(systemid)
			var updated_game := _find_game_by_id(systemid, game_id)
			if not updated_game.is_empty():
				# The info page underneath describes the starred FILE, so it is
				# rebuilt too, and first: showing it closes this panel, and the
				# later child is the one drawn on top.
				if _game_detail_panel != null:
					_show_game_detail_panel(updated_game, systemid,
						GamelistManager.to_absolute_path(systemid, rom_path_rel))
				_show_rom_variants_panel(updated_game, systemid)
			_populate_cartridges_tab()
		)
		row.add_child(star_btn)

		# ROM name / wheel
		var rom_btn := Button.new()
		rom_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rom_btn.custom_minimum_size = Vector2(0, 56)
		rom_btn.add_theme_font_size_override("font_size", 18)

		var romname: String = rom.get("romname", "")
		var wheel_tex := _load_wheel_texture(systemid, romname)
		if wheel_tex:
			rom_btn.icon = wheel_tex
			rom_btn.text = ""
			rom_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			rom_btn.expand_icon = true
		else:
			rom_btn.text = romname.get_basename()

		var abs_path := GamelistManager.to_absolute_path(systemid, rom.get("path", ""))
		var rom_label := romname.get_basename()
		var rom_spawn := func(options: Dictionary) -> void:
			spawn_cartridge_requested.emit(abs_path, rom_label, systemid, options)
		var rom_hold := HoldPress.attach(rom_btn)
		rom_hold.hold_enabled = _has_spawn_options(systemid)
		rom_hold.clicked.connect(rom_spawn.bind({}))
		rom_hold.held.connect(_show_cart_spawn_options.bind(systemid, rom_label, rom_spawn, abs_path))

		# Which disc this file is, in the title's bottom-right corner: a game's
		# discs share one wheel, so the rows are otherwise identical.
		var disc_text := MenuIcons.disc_badge(MenuIcons.disc_number(romname))
		if not disc_text.is_empty():
			var disc_lbl := Label.new()
			disc_lbl.name = "Disc"
			disc_lbl.text = disc_text
			disc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			disc_lbl.add_theme_font_override("font", MenuIcons.symbols())
			disc_lbl.add_theme_font_size_override("font_size", 28)
			disc_lbl.add_theme_color_override("font_color", MenuStyle.COLOR_TITLE)
			disc_lbl.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
			disc_lbl.grow_horizontal = Control.GROW_DIRECTION_BEGIN
			disc_lbl.grow_vertical = Control.GROW_DIRECTION_BEGIN
			disc_lbl.offset_left = -10
			disc_lbl.offset_right = -10
			disc_lbl.offset_top = -4
			disc_lbl.offset_bottom = -4
			rom_btn.add_child(disc_lbl)

		row.add_child(rom_btn)

		# Region: its flag, or the word for a region that has none
		var region_str: String = rom.get("region", "")
		if not region_str.is_empty():
			var region_lbl := Label.new()
			var flag := MenuIcons.region_flag(region_str)
			if flag.is_empty():
				region_lbl.text = region_str
				region_lbl.add_theme_font_size_override("font_size", 14)
				region_lbl.add_theme_color_override("font_color", MenuStyle.COLOR_LICENSE)
			else:
				region_lbl.text = flag
				region_lbl.add_theme_font_override("font", MenuIcons.flags_font())
				region_lbl.add_theme_font_size_override("font_size", 30)
			region_lbl.custom_minimum_size = Vector2(50, 0)
			region_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			region_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			row.add_child(region_lbl)

		# Manual button
		if _has_scraped_manual(systemid, romname):
			var manual_btn := Button.new()
			manual_btn.text = "📖"
			manual_btn.custom_minimum_size = Vector2(56, 56)
			manual_btn.add_theme_font_size_override("font_size", 22)
			var pdf_path := RomLibrary.scraped_manual_path(systemid, romname)
			manual_btn.pressed.connect(spawn_manual_requested.emit.bind(pdf_path))
			row.add_child(manual_btn)

		# A NAOMI GD-ROM game's key chip, its own button: the game spawns as its disc.
		if NaomiGdRom.is_gd_game(systemid, abs_path):
			var key_btn := Button.new()
			key_btn.name = "Key"
			key_btn.text = String.chr(MenuIcons.CHIP)
			key_btn.tooltip_text = "This game's key chip, for the DIMM board"
			key_btn.custom_minimum_size = Vector2(56, 56)
			key_btn.add_theme_font_override("font", MenuIcons.symbols())
			key_btn.add_theme_font_size_override("font_size", 24)
			key_btn.pressed.connect(spawn_key_requested.emit.bind(abs_path))
			row.add_child(key_btn)
			row.move_child(key_btn, 0)          # leading the row, as on a library row (right of its delete)

		# Spawn, last so it lines up down the right edge whatever a row lacks.
		# The title spawns too, but nothing about a logo says so.
		var spawn_btn := Button.new()
		spawn_btn.name = "Spawn"
		spawn_btn.text = " SPAWN "
		spawn_btn.custom_minimum_size = Vector2(110, 56)
		spawn_btn.add_theme_font_size_override("font_size", 18)
		var spawn_hold := HoldPress.attach(spawn_btn)
		spawn_hold.hold_enabled = _has_spawn_options(systemid)
		spawn_hold.clicked.connect(rom_spawn.bind({}))
		spawn_hold.held.connect(_show_cart_spawn_options.bind(systemid, rom_label, rom_spawn, abs_path))
		row.add_child(spawn_btn)

		vbox.add_child(row)

	vbox.add_child(HSeparator.new())

	var close_btn := Button.new()
	close_btn.text = "  CLOSE  "
	close_btn.custom_minimum_size = Vector2(0, 56)
	close_btn.add_theme_font_size_override("font_size", 20)
	close_btn.pressed.connect(_close_rom_variants_panel)
	vbox.add_child(close_btn)

	get_parent().add_child(_rom_variants_panel)


func _close_rom_variants_panel() -> void:
	if _rom_variants_panel and is_instance_valid(_rom_variants_panel):
		_rom_variants_panel.queue_free()
	_rom_variants_panel = null


func _load_wheel_texture(systemid: String, romname: String) -> Texture2D:
	if romname.is_empty():
		return null
	var base := romname.get_basename()
	var media_dir := RomLibrary.rom_dir_for_system(systemid).path_join("media/wheel")
	# Try common image extensions
	for ext in [".png", ".jpg", ".jpeg", ".webp"]:
		var path := media_dir.path_join(base + ext)
		if FileAccess.file_exists(path):
			var img := Image.load_from_file(path)
			if img:
				_fit_within(img, WHEEL_BOX)
				return ImageTexture.create_from_image(img)
	return null


## Scale an image down to fit a box, preserving aspect.
##
## Wheel logos are full-res (600x300 is typical) and were drawn via expand_icon,
## which scales them to a button far wider than it is tall — so the logo rendered
## much larger than its 100 px row and spilled across the boundary into the rows
## either side. Bounding the texture keeps it inside the row whatever its aspect;
## icon_max_width alone caps width only, which cannot bound a square-ish logo.
## (Measured: expand_icon does NOT inflate the button's minimum height, so this
## was a drawing-size problem, not a layout one.)
static func _fit_within(img: Image, box: Vector2i) -> void:
	var w := img.get_width()
	var h := img.get_height()
	if w <= 0 or h <= 0 or (w <= box.x and h <= box.y):
		return
	var factor: float = minf(float(box.x) / float(w), float(box.y) / float(h))
	img.resize(maxi(1, int(round(w * factor))), maxi(1, int(round(h * factor))),
		Image.INTERPOLATE_LANCZOS)


## Every other tab takes a server that is set up; the Posters tab only one whose "Show on the Posters tab" switch is on
## (each connector's `posters_enabled`, OPTIONS > Connectors, off by default).
func _offers_posters(kind: String, server: Dictionary) -> bool:
	if kind != MediaServerBrowser.POSTER:
		return true
	return bool(server.config.get("posters_enabled"))


## The Posters tab: the posters folder, and a side for each server set up (Jellyfin, Subsonic, Kavita, Komga),
## whose pictures a row hangs as a poster (the media tabs' chips; `MediaServerBrowser.POSTER`).
func _populate_posters_tab() -> void:
	_populate_media_tab(_posters_vbox, "posters", MediaServerBrowser.POSTER, _populate_posters_local)


func _populate_posters_local() -> void:
	if not _posters_vbox:
		return
	_clear_vbox(_posters_vbox)
	var posters := RomLibrary.scan_posters()
	if posters.is_empty():
		var hint := Label.new()
		hint.text = "No images found in posters folder."
		hint.add_theme_color_override("font_color", MenuStyle.COLOR_DESC)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_posters_vbox.add_child(hint)
		return
	if _media_as_tiles():
		_add_media_tiles(_posters_vbox, posters, MediaTokens.POSTER, RomLibrary.default_posters_root())
		_posters_vbox.add_child(MenuStyle.spacer(8))
		return
	for poster: Dictionary in posters:
		var btn := Button.new()
		btn.text = "  " + str(poster["label"])
		btn.custom_minimum_size = Vector2(0, 84)
		btn.add_theme_font_size_override("font_size", 24)
		var thumb := _cached_poster_thumb(str(poster["path"]))
		if thumb != null:
			btn.icon = thumb
			btn.add_theme_constant_override("icon_max_width", POSTER_THUMB_BOX.x)
		else:
			btn.text = "  🖼  " + str(poster["label"])
		btn.pressed.connect(spawn_poster_requested.emit.bind(poster["path"]))
		_add_media_row(_posters_vbox, btn, poster["path"], RomLibrary.default_posters_root())
	_posters_vbox.add_child(MenuStyle.spacer(8))


## Memoized, misses included — a folder of large images would otherwise be decoded
## again on every tab entry.
func _cached_poster_thumb(path: String) -> Texture2D:
	if _poster_thumb_cache.has(path):
		return _poster_thumb_cache[path]
	var tex := _load_poster_thumb(path)
	_poster_thumb_cache[path] = tex
	_poster_thumb_order.append(path)
	while _poster_thumb_order.size() > MAX_POSTER_THUMBS:
		_poster_thumb_cache.erase(_poster_thumb_order.pop_front())
	return tex


## No mipmaps: this is a 2D icon drawn at one size, not print art on a wall.
func _load_poster_thumb(path: String) -> Texture2D:
	if not FileAccess.file_exists(path):
		return null
	var img := Image.load_from_file(path)
	if img == null:
		return null
	_fit_within(img, POSTER_THUMB_BOX)
	return ImageTexture.create_from_image(img)


func _has_scraped_manual(systemid: String, romname: String) -> bool:
	if romname.is_empty():
		return false
	return FileAccess.file_exists(RomLibrary.scraped_manual_path(systemid, romname))


func _find_game_by_id(systemid: String, game_id: String) -> Dictionary:
	var gamelist := gamelist_manager.load_gamelist(systemid)
	for g: Dictionary in gamelist.get("games", []):
		if g.get("game_id", "") == game_id:
			return g
	return {}
