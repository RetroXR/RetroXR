## SpawnMenuModsView — the menu's MODS tab: what is on mod.io, and what is here.
##
## Three sub-tabs. BROWSE is this game's catalogue on mod.io as a grid of tiles,
## each with the preview image its author uploaded; PACKS is its collections
## (SpawnMenuModsPacksPage); INSTALLED is what is in the mods folder, with the
## switch that lets one run. The last used to be a page of the OPTIONS tab and
## moved here whole, so there is one place for mods.
##
## Browsing needs no account, but it does need the player's agreement to mod.io's
## terms: BROWSE and PACKS show those, and nothing else, until they are accepted.
## INSTALLED never asks -- it is the player's own folder.
##
## A download is fetched only once mod.io's scan of it has finished clean,
## checked against mod.io's checksum, and vetted by the loader as a boot would
## vet it plus the no-games rule (ModManager.vet). It then WAITS for one answer:
## a review that shows what the mod replaces. Installed, it is DISABLED unless
## the player said otherwise there. Fetching a mod is not consent to run it.
##
## What mod.io's terms ask of a game showing its catalogue is on the page too:
## its name beside the catalogue, and a way to report anything shown (the
## Report button on every mod).
##
## A mod switched on loads without a restart: Installed's Apply now rebuilds the
## room with it mounted. Switching off, updating or removing one that is RUNNING
## waits for a restart, because a mounted pack cannot be unmounted -- the same
## button then reads Restart now and the app does it itself. The page says which
## is which wherever it matters rather than pretending otherwise.
class_name SpawnMenuModsView
extends VBoxContainer

## The sub-tab changed, so the thumbstick should drive a different scroll.
signal scroll_changed(scroll: ScrollContainer)
## The player pressed the Installed page's button: apply what is waiting, by
## restarting the app (`restart`) or by loading the new mods into this room.
signal apply_requested(restart: bool)

## A tile's own size. The grids are ModTileGrids: a wider menu fits more tiles on
## a row, and what a row has left over is shared among them (never more than
## ModTileGrid.GROW times this width), so a row ends at the panel's edge.
const MOD_MANAGER := preload("res://Scripts/Mods/mod_manager.gd")
const TILE_W := 304
const TILE_H := 296
const ART_H := 164
## The compact view: a tile is one row (a small picture, two lines, its control),
## and a row is stretched to share the panel's width, two or three across.
const ROW_W := 400
const ROW_H := 76
const ROW_ART := Vector2(108, 61)
const ROW_GROW := 2.4
## How many names the apply bar spells out before "and N more".
const BAR_NAMES := 3
## A fingertip-sized target in a headset: a logical pixel is about a millimeter.
const TILE_BTN_H := 48
const TILE_BTN_W := 150
## What Browse shows of the catalogue: [id, the chip's word].
const SHOWS := [["all", "All"], ["new", "Not installed"], ["installed", "Installed"],
	["updates", "Updates"]]
## What Installed shows of the folder.
const INSTALLED_SHOWS := [["all", "All"], ["on", "On"], ["off", "Off"],
	["updates", "Updates"], ["problems", "Problems"]]
## A description longer than this many lines is folded behind "Show more".
const DESCRIPTION_LINES := 8
const UPDATE_ALL_KEY := "mods:updateall"
## The toast of a refused netplay join's Get (fetch_for_session).
const SESSION_KEY := "mods:session"
const SEARCH_DEBOUNCE := 0.6
const FETCH_KEY := "mods:fetch"

const BROWSE_TAB := 0
const PACKS_TAB := 1
const INSTALLED_TAB := 2

## Said wherever the player is about to let a mod in.
const TRUST_WARNING := "A mod is made by its author, not by RetroXR, and runs with " \
	+ "the app's full access to your ROMs, saves and network. Nothing here runs " \
	+ "until it is enabled."

var _menu: Node = null
var client: ModioClient = null
var downloader: ModDownloader = null
var art: ModArtCache = null

var _tabs: TabContainer = null
var _pages: Array[ScrollContainer] = []

# Browse
var _browse_list: VBoxContainer = null      ## toolbar + grid + pager
var _browse_detail: VBoxContainer = null    ## one mod, in place of the list
var _search_edit: LineEdit = null
var _search_timer: Timer = null
var _sort := str(ModioClient.SORTS[0][1])
var _status_lbl: Label = null
var _grid: ModTileGrid = null
var _update_all_btn: Button = null
var _install_all_btn: Button = null
## True while Update all is asking mod.io about each installed mod.
var _checking_updates := false
var _prev_btn: Button = null
var _next_btn: Button = null
var _page_lbl: Label = null
var _mods: Array[Dictionary] = []
var _total := 0
var _offset := 0
var _fetched := false
var _fetching := false
## Bumped per request, so a slow reply to a search the player has since changed
## is dropped instead of painted over the newer one.
var _request_serial := 0
var _open_mod: Dictionary = {}
## Which of SHOWS the catalogue is narrowed to.
var _show := "all"
var _show_chips: Dictionary = {}            ## SHOWS id -> its chip
## The tags chosen: a mod filed under ANY of them is listed. None = every mod.
var _tags := PackedStringArray()
var _tag_row: HFlowContainer = null
var _tag_chips: Dictionary = {}             ## tag -> its chip
var _tag_clear: Button = null
var _tags_asked := false
## Leave out mods that need other mods. Asked of the page mod.io sent, so a page
## can come up short; the status line says how many it hid.
var _standalone := false
var _standalone_chip: Button = null
var _hidden_here := 0
var _retry_btn: Button = null
## mod.io's own answer for each mod it was last asked about, by its id: what the
## Updates chips and the Installed tiles are counted from, with no request of
## their own beyond the one check a session (_check_updates).
var _latest: Dictionary = {}
var _updates_checked := false
## The frame a filter chip last took a press: one click, one change.
var _chip_frame := -1
var _browse_review: VBoxContainer = null    ## the question before a mod is installed
var _open_review := ""

# Consent. The gate stands in for the page until mod.io's terms are accepted.
var _browse_gate: VBoxContainer = null
var _packs_gate: VBoxContainer = null
var _packs_body: VBoxContainer = null
var _packs_page: SpawnMenuModsPacksPage = null
var _terms: Dictionary = {}
var _terms_error := ""
var _terms_asking := false
var _declined := false
var _terms_rechecked := false

## Downloads that are fetched and vetted and wait for the player. The Modio
## autoload's, so one that finishes while the menu is away is still here.
var reviews: ModReviews = null

## A download that brought others with it because it needs them, by its job key:
## {deps: job key -> mod, done, staged, adopted: job keys, skip: [{name, why}],
## have: [mods here already]}. Its review answers for all of them; `adopted` are
## ones that were already on their way on their own, which a Discard leaves be.
var _with_needs: Dictionary = {}
## A download asked for because another needs it: its job key -> that one's.
var _needed_for: Dictionary = {}
## Dependency downloads cancelled because the mod that needed them went: their
## cancel is not news (one toast for the mod, not one per thing it brought).
var _quiet_cancel: Dictionary = {}
## Bumped when consent is withdrawn. A mod.io answer that set off before that
## (a press's fetch_mod, what a mod needs, Update all) is dropped when it lands.
var _consent_serial := 0
## Mods installed from the browser this session that landed switched off: the
## apply bar offers to switch them on and load them (switched_off_new).
var _just_installed: Array[String] = []
var _browse_banner: VBoxContainer = null
## Tests: whether the room counts as ready to apply into (null = ask SceneManager).
## A suite has no room, so without it "applied" and "blocked" look the same.
var room_ready_override: Variant = null
## Tests: whether a download installs and switches on by itself (null = ask
## AppPrefs.mods_auto_install). A suite must not read or write the player's.
var auto_install_override: Variant = null
## The "Install and enable downloads" switches, one per page, kept in step.
var _auto_switches: Array[VRToggle] = []
var _packs_banner: VBoxContainer = null

# Installed
## What is waiting and the button that applies it, above the list AND above one
## mod's page -- the page is where the switch is, so where a change is made.
var _installed_banner: VBoxContainer = null
var _installed_list: VBoxContainer = null
## The part of the list that is rebuilt; the search box above it is not, or a
## keystroke would take the caret away.
var _installed_body: VBoxContainer = null
var _installed_search: LineEdit = null
var _installed_show := "all"
var _installed_chips: Dictionary = {}       ## INSTALLED_SHOWS id -> its chip
## Tiles as one-line rows (AppPrefs.mods_compact), on all three pages.
var compact := false
var _compact_chips: Array[Button] = []
## Installed: each multi-mod pack as one row with its mods listed under it
## (AppPrefs.mods_group_packs), in place of one plain grid.
var group_packs := true
var _group_chip: Button = null
## Pack id -> true while its list of mods is open.
var _open_groups: Dictionary = {}
## The apply bar spelled out in full (its Show all), until it is next empty.
var _bar_full := false
## A plan for the apply bar to draw in place of the loader's own (a probe's).
var bar_plan_override: Dictionary = {}
var _installed_detail: VBoxContainer = null
var _open_installed := ""
## The Installed list's parts, top to bottom: what is said over the mods, the packs
## (_pack_rows), the single mods (_single_tiles), and the files that are no mod.
var _installed_head: VBoxContainer = null
var _singles_lbl: Label = null
var _singles_grid: ModTileGrid = null
var _installed_rest: VBoxContainer = null
## What the head and the rest were last drawn for, and the packs listed.
var _head_sig := 0
var _rest_sig := 0
var _listed_packs: Array[String] = []

## The tiles of each page that is a list, kept from one redraw to the next.
var _browse_tiles: ModTileKeeper = null
var _pack_rows: ModTileKeeper = null
var _single_tiles: ModTileKeeper = null
## Pages, and apply bars, that a change has passed by because nobody could see
## them: tab -> true. Drawn when they are next shown (_draw_stale).
var _stale_pages: Dictionary = {}
var _stale_bars: Dictionary = {}
## The menu this is a page of is out. Its quad is what is put away, not its
## controls, so nothing here can tell by itself.
var _menu_out := true

## image address -> the TextureRects waiting on it.
var _art_waiters: Dictionary = {}
## Whole percent last shown per download, so a toast is not re-measured per chunk.
var _last_pct: Dictionary = {}


## `menu` is the SpawnMenu2D. Optional: the tab builds standalone in a probe.
static func create(menu: Node = null) -> SpawnMenuModsView:
	var v := SpawnMenuModsView.new()
	v._menu = menu
	v.client = _service(menu, "modio_client") as ModioClient
	v.downloader = _service(menu, "mod_downloader") as ModDownloader
	v.art = _service(menu, "mod_art") as ModArtCache
	v.reviews = _service(menu, "mod_reviews") as ModReviews
	if v.reviews == null:
		# Standalone, in a probe: the view brings its own, and wires it in. In
		# the game the autoload has already done both.
		v.reviews = ModReviews.new()
		if v.downloader != null:
			v.downloader.install_hook = v.reviews.stage
	# The player's view, in the game. Standalone (a suite) it is the default: a
	# suite must not read the player's settings.
	if menu != null:
		v.compact = AppPrefs.mods_compact
		v.group_packs = AppPrefs.mods_group_packs
	v._build()
	return v


static func _service(menu: Node, service_name: String) -> Variant:
	if menu == null or not (service_name in menu):
		return null
	return menu.get(service_name)


func _build() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_build_browse(_page("Browse"))
	_build_packs(_page("Packs"))
	_build_installed(_page("Installed"))
	_tabs.tab_changed.connect(func(_i: int) -> void:
		scroll_changed.emit(active_scroll())
		_draw_stale()
		if _tabs.current_tab == INSTALLED_TAB:
			_rescan_installed()
			restore_mod_art()
		elif _tabs.current_tab == PACKS_TAB and has_consent():
			_packs_page.ensure_fetched())
	# A mod may add a tab of its own here (ModApi.register_menu_page).
	MenuPageCatalog.add_tabs("mods", _tabs, null)
	add_child(TabStrip.wrap(_tabs))

	if art != null:
		art.art_ready.connect(_on_art_ready)
	if downloader != null:
		downloader.job_queued.connect(_on_job_queued)
		downloader.job_started.connect(_on_job_started)
		downloader.job_progress.connect(_on_job_progress)
		downloader.job_retrying.connect(_on_job_retrying)
		downloader.job_cancelled.connect(_on_job_cancelled)
		downloader.job_finished.connect(_on_job_finished)
	Mods.mods_changed.connect(_on_mods_changed)
	# The button waits on a settled room, so it is redrawn when one settles.
	SceneManager.scene_content_ready.connect(func(_id: String) -> void: _fill_banner())


func _page(title: String) -> VBoxContainer:
	var page := MenuStyle.vscroll()
	page.name = title
	var vbox := MenuStyle.vbox(10)
	page.add_child(vbox)
	_tabs.add_child(page)
	_pages.append(page)
	return vbox


## Whether the player can see page `tab` now. Outside a scene tree (a suite)
## there is nobody to ask, and every page is drawn as it is asked for.
func page_showing(tab: int) -> bool:
	if not is_inside_tree():
		return true
	return _menu_out and is_visible_in_tree() and _tabs != null and _tabs.current_tab == tab


## Draw page `tab` for a change: now if it is showing, else when it next is. A
## download can land with the menu put away, and all three pages were redrawn for
## it, a quarter of a second in the middle of whatever the player was doing.
func _page_changed(tab: int) -> void:
	_stale_pages[tab] = true
	_draw_stale()


## Draw what changed while it could not be seen, on the page showing now.
func _draw_stale() -> void:
	for tab: int in _stale_bars.keys():
		if page_showing(tab):
			_fill_banner()
			break
	for tab: int in _stale_pages.keys():
		if not page_showing(tab) or not _stale_pages.has(tab):
			continue
		_stale_pages.erase(tab)
		var cost := MenuFrameCosts.begin()
		match tab:
			BROWSE_TAB:
				_sync_install_all_btn()
				if _browse_detail.visible and not _open_mod.is_empty():
					_fill_browse_detail()
				elif _fetched and _browse_list.visible:
					_rebuild_grid(true)
			PACKS_TAB:
				_packs_page.on_mods_changed()
			INSTALLED_TAB:
				refresh_installed()
		MenuFrameCosts.end("mods page %d" % tab, cost)


func on_menu_shown() -> void:
	_menu_out = true
	if is_visible_in_tree():
		_draw_stale()
		restore_mod_art()


func on_menu_hidden() -> void:
	_menu_out = false
	drop_mod_art()


func active_scroll() -> ScrollContainer:
	if _tabs == null or _pages.is_empty():
		return null
	return _pages[clampi(_tabs.current_tab, 0, _pages.size() - 1)]


## Called when the tab is shown. Nothing reaches mod.io until the player opens
## this tab for the first time, and then only its terms until they agree to them.
func ensure_fetched() -> void:
	_rescan_installed()
	_apply_consent()
	if not has_consent():
		if _terms.is_empty() and not _declined:
			_ask_terms()
		return
	_recheck_terms()
	_ask_tags()
	_check_updates()
	if not _fetched and not _fetching:
		_fetch(0)
	if _tabs.current_tab == PACKS_TAB:
		_packs_page.ensure_fetched()


# ── Consent ───────────────────────────────────────────────────────────────────

func has_consent() -> bool:
	return client != null and client.consent.granted()


## Show the gate or the pages behind it, whichever the player's answer allows.
func _apply_consent() -> void:
	var open := has_consent() or client == null
	_browse_gate.visible = not open
	_packs_gate.visible = not open
	_packs_body.visible = open
	if open:
		_show_browse(_browse_review if not _open_review.is_empty()
			else (_browse_detail if not _open_mod.is_empty() else _browse_list))
	else:
		for panel: Control in [_browse_list, _browse_detail, _browse_review]:
			panel.visible = false
		_fill_gate(_browse_gate)
		_fill_gate(_packs_gate)


func _ask_terms() -> void:
	if client == null or _terms_asking:
		return
	_terms_asking = true
	_terms_error = ""
	_apply_consent()
	client.fetch_terms(func(ok: bool, terms: Dictionary, error: String) -> void:
		_terms_asking = false
		if ok:
			_terms = terms
		else:
			_terms_error = error
		_apply_consent())


## Once a session, for a player who has agreed: has mod.io changed the text they
## agreed to? If so they are asked again rather than held to words they never saw.
func _recheck_terms() -> void:
	if _terms_rechecked or client == null:
		return
	_terms_rechecked = true
	client.fetch_terms(func(ok: bool, terms: Dictionary, _error: String) -> void:
		if ok and client.consent.terms_changed(str(terms["text"])):
			_terms = terms
			var waiting := reviews.keys().size()
			var busy := downloader != null and downloader.is_busy()
			_withdraw()
			if waiting > 0 or busy:
				var lost := PackedStringArray()
				if waiting > 0:
					lost.append("%d downloaded mod%s waiting for review %s discarded" % [
						waiting, "" if waiting == 1 else "s", "was" if waiting == 1 else "were"])
				if busy:
					lost.append("the download in progress was stopped")
				Activity.note("mod.io's terms have changed, so %s. Agree to them again under Browse."
					% " and ".join(lost), ActivityLog.Tone.FAILED, ActivityLog.NOTE_FAIL_SECONDS, "mods:terms"))


func _fill_gate(gate: VBoxContainer) -> void:
	_clear(gate)
	gate.add_child(MenuStyle.label("Mods are hosted by mod.io", 24, MenuStyle.COLOR_TITLE))
	if _declined:
		var off := MenuStyle.label(
			"mod.io is off. Browsing and downloading mods needs your agreement to "
			+ "mod.io's terms; the mods you already have are under Installed.",
			18, MenuStyle.COLOR_LICENSE)
		off.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		gate.add_child(off)
		var again := _narrow(MenuStyle.row_button("Show mod.io's terms", 18, 280, 52, false))
		again.pressed.connect(func() -> void:
			_declined = false
			if _terms.is_empty():
				_ask_terms()
			else:
				_apply_consent())
		gate.add_child(again)
		return
	if _terms.is_empty():
		if _terms_error.is_empty():
			gate.add_child(MenuStyle.hint("Asking mod.io for its terms…"))
			return
		gate.add_child(MenuStyle.label(_terms_error, 18, MenuStyle.COLOR_BTN_UPD))
		var retry := _narrow(MenuStyle.row_button("Try again", 18, 200, 52, false))
		retry.pressed.connect(_ask_terms)
		gate.add_child(retry)
		return

	# mod.io's own words, buttons and links, as its terms endpoint gave them.
	var text := MenuStyle.label(str(_terms["text"]), 18, MenuStyle.COLOR_LICENSE)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	gate.add_child(text)
	gate.add_child(MenuStyle.hint(
		"RetroXR does not sign you in to mod.io: browsing and downloading are "
		+ "anonymous. Nothing is asked of mod.io until you agree."))
	# A flow, not a row: mod.io sends six links, and six buttons in a row are
	# wider than the menu. A row that wide stretched the whole gate with it, so
	# the terms above wrapped at the row's width and ran off the right edge.
	var links := HFlowContainer.new()
	links.add_theme_constant_override("h_separation", 10)
	links.add_theme_constant_override("v_separation", 10)
	gate.add_child(links)
	for link: Dictionary in (_terms["links"] as Array):
		var url := str(link["url"])
		var btn := MenuStyle.row_button(str(link["text"]), 16, 220, 48, false)
		btn.pressed.connect(func() -> void: _open_link(url))
		links.add_child(btn)
	gate.add_child(HSeparator.new())
	var answers := MenuStyle.hbox(10)
	gate.add_child(answers)
	var agree := MenuStyle.row_button(str(_terms["agree"]), 20, 220, 56, false)
	agree.theme_type_variation = &"PrimaryButton"
	agree.pressed.connect(func() -> void:
		client.consent.grant(str(_terms["text"]))
		_terms_rechecked = true
		ensure_fetched())
	answers.add_child(agree)
	var decline := MenuStyle.row_button(str(_terms["disagree"]), 20, 220, 56, false)
	decline.pressed.connect(func() -> void:
		_declined = true
		_apply_consent())
	answers.add_child(decline)


## Take the agreement back. What was fetched under it goes too: the catalogue
## pages, the pack list, and every download in flight or waiting for an answer.
func _withdraw() -> void:
	if client == null:
		return
	client.consent.withdraw()
	_consent_serial += 1
	if downloader != null:
		downloader.cancel_all()
	reviews.discard_all()
	_with_needs.clear()
	_needed_for.clear()
	_quiet_cancel.clear()
	_checking_updates = false
	_latest.clear()
	_needs_known.clear()
	_updates_checked = false
	_sync_show_chips()
	_sync_update_all_btn()
	_sync_install_all_btn()
	_request_serial += 1
	_fetching = false
	_fetched = false
	_mods.clear()
	_total = 0
	_offset = 0
	_open_mod = {}
	_open_review = ""
	_browse_tiles.clear()
	_packs_page.forget()
	_declined = true
	_apply_consent()


# ── Browse ────────────────────────────────────────────────────────────────────

func _build_packs(vbox: VBoxContainer) -> void:
	_packs_gate = MenuStyle.vbox(12)
	_packs_gate.visible = false
	vbox.add_child(_packs_gate)
	_packs_banner = MenuStyle.vbox(8)
	_packs_banner.visible = false
	vbox.add_child(_packs_banner)
	_packs_body = MenuStyle.vbox(10)
	vbox.add_child(_packs_body)
	_packs_page = SpawnMenuModsPacksPage.new(self, _packs_body, _pages[PACKS_TAB])


## One of the Browse page's three faces: the grid, one mod, or the review.
func _show_browse(which: Control) -> void:
	for panel: Control in [_browse_list, _browse_detail, _browse_review]:
		panel.visible = panel == which


func _build_browse(vbox: VBoxContainer) -> void:
	_browse_gate = MenuStyle.vbox(12)
	_browse_gate.visible = false
	vbox.add_child(_browse_gate)
	# The same apply bar as Installed's: a mod installed here can be loaded here.
	_browse_banner = MenuStyle.vbox(8)
	_browse_banner.visible = false
	vbox.add_child(_browse_banner)
	_browse_list = MenuStyle.vbox(10)
	vbox.add_child(_browse_list)
	_browse_detail = MenuStyle.vbox(10)
	_browse_detail.visible = false
	vbox.add_child(_browse_detail)
	_browse_review = MenuStyle.vbox(8)
	_browse_review.visible = false
	vbox.add_child(_browse_review)

	# A flow, not a row: the panel can be dragged narrower than search, sort
	# and Refresh are side by side, and a row ran its last two off the edge.
	# Narrow, the search box keeps a line to itself and the rest wrap under it.
	var bar := HFlowContainer.new()
	bar.add_theme_constant_override("h_separation", 10)
	bar.add_theme_constant_override("v_separation", 8)
	bar.custom_minimum_size = Vector2(0, 56)
	_browse_list.add_child(bar)

	_search_edit = LineEdit.new()
	_search_edit.placeholder_text = "Search mods"
	_search_edit.clear_button_enabled = true
	_search_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search_edit.custom_minimum_size = Vector2(260, 52)
	_search_edit.add_theme_font_size_override("font_size", 20)
	# Every keystroke restarts the wait, so a word is one request, not one per letter.
	_search_edit.text_changed.connect(func(_t: String) -> void: _search_timer.start(SEARCH_DEBOUNCE))
	_search_edit.text_submitted.connect(func(_t: String) -> void:
		_search_timer.stop()
		_fetch(0))
	bar.add_child(_search_edit)

	_search_timer = Timer.new()
	_search_timer.one_shot = true
	_search_timer.timeout.connect(func() -> void: _fetch(0))
	add_child(_search_timer)

	# VRDropdown, never OptionButton — its popup is a Window the panel cannot hold.
	var sort_drop := VRDropdown.create("Sort", ModioClient.SORTS, _sort, 1, Vector2(220, 52), 18)
	sort_drop.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	sort_drop.item_selected.connect(func(id: Variant) -> void:
		_sort = str(id)
		_fetch(0))
	bar.add_child(sort_drop)

	var refresh_btn := MenuStyle.row_button("Refresh", 18, 130, 52, false)
	refresh_btn.pressed.connect(func() -> void:
		# Asked again too: a mod updated on mod.io since the tab was opened.
		_updates_checked = false
		_check_updates()
		_fetch(_offset))
	bar.add_child(refresh_btn)

	# What of the catalogue is shown. Chips, not a dropdown: one press, and what
	# is chosen stays in sight.
	var show_row := _chip_row("Show")
	_browse_list.add_child(show_row)
	for pair: Array in SHOWS:
		var id := str(pair[0])
		var chip := _filter_chip(str(pair[1]), func() -> void: set_show(id))
		chip.name = "Show_" + id
		_show_chips[id] = chip
		show_row.add_child(chip)
	_standalone_chip = _filter_chip("No other mods needed", func() -> void:
		_standalone = not _standalone
		print("[ModsView] filter: mods that need others %s" % ("hidden" if _standalone else "shown"))
		_sync_show_chips()
		_fetch(0))
	_standalone_chip.name = "StandaloneChip"
	_standalone_chip.tooltip_text = "Leave out mods that need other mods to run"
	show_row.add_child(_standalone_chip)
	show_row.add_child(compact_chip())
	_sync_show_chips()

	# Filled once mod.io has said which tags this game has; hidden until then.
	_tag_row = _chip_row("Tags")
	_tag_row.visible = false
	_browse_list.add_child(_tag_row)

	# Update all sits on the status line, not in the toolbar, where it squeezed the
	# search box on a narrow menu.
	var status_row := HFlowContainer.new()
	status_row.add_theme_constant_override("h_separation", 10)
	status_row.add_theme_constant_override("v_separation", 6)
	_browse_list.add_child(status_row)
	_status_lbl = MenuStyle.label("", 16, MenuStyle.COLOR_DESC)
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_lbl.custom_minimum_size = Vector2(220, 48)
	_status_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status_row.add_child(_status_lbl)
	# Shown when mod.io could not be reached: the reason is on the status line.
	_retry_btn = MenuStyle.row_button("Try again", 18, 150, 48, false)
	_retry_btn.name = "RetryButton"
	_retry_btn.visible = false
	_retry_btn.pressed.connect(func() -> void: _fetch(_offset))
	status_row.add_child(_retry_btn)
	_update_all_btn = MenuStyle.row_button("", 18, 170, 48, false)
	_update_all_btn.name = "UpdateAllButton"
	_update_all_btn.add_theme_font_override("font", MenuIcons.symbols())
	_update_all_btn.pressed.connect(update_all)
	status_row.add_child(_update_all_btn)
	_sync_update_all_btn()
	_install_all_btn = MenuStyle.row_button("", 18, 200, 48, false)
	_install_all_btn.name = "InstallAllButton"
	_install_all_btn.add_theme_font_override("font", MenuIcons.symbols())
	_install_all_btn.theme_type_variation = &"PrimaryButton"
	_install_all_btn.pressed.connect(install_all)
	status_row.add_child(_install_all_btn)
	_sync_install_all_btn()

	_grid = make_grid()
	_browse_list.add_child(_grid)
	_browse_tiles = ModTileKeeper.new(_grid, _pages[BROWSE_TAB])

	var pager := MenuStyle.hbox(10)
	pager.alignment = BoxContainer.ALIGNMENT_CENTER
	_browse_list.add_child(pager)
	_prev_btn = MenuStyle.row_button("Previous", 18, 160, 52, false)
	_prev_btn.pressed.connect(func() -> void: _fetch(maxi(0, _offset - ModioClient.PAGE_SIZE)))
	pager.add_child(_prev_btn)
	_page_lbl = MenuStyle.label("", 18, MenuStyle.COLOR_LICENSE)
	_page_lbl.custom_minimum_size = Vector2(200, 0)
	_page_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pager.add_child(_page_lbl)
	_next_btn = MenuStyle.row_button("Next", 18, 160, 52, false)
	_next_btn.pressed.connect(func() -> void: _fetch(_offset + ModioClient.PAGE_SIZE))
	pager.add_child(_next_btn)

	_browse_list.add_child(HSeparator.new())
	add_auto_install_switch(_browse_list)
	_browse_list.add_child(MenuStyle.hint("Mods are hosted by mod.io. " + TRUST_WARNING))
	var withdraw := _narrow(MenuStyle.row_button("Withdraw mod.io consent", 16, 300, 48, false))
	withdraw.pressed.connect(func() -> void:
		if withdraw.text != "Really withdraw?":
			withdraw.text = "Really withdraw?"
			return
		withdraw.text = "Withdraw mod.io consent"
		_withdraw())
	_browse_list.add_child(withdraw)
	_update_pager()


# ── Filters ───────────────────────────────────────────────────────────────────

## A row of filter chips behind a one-word caption. A flow: it wraps on a narrow
## panel rather than running off it.
func _chip_row(caption: String) -> HFlowContainer:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 6)
	var cap := MenuStyle.label(caption, 16, MenuStyle.COLOR_DESC)
	cap.custom_minimum_size = Vector2(52, ChipBar.SUB_HEIGHT)
	cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(cap)
	return row


## One filter chip, at the size of a tab bar's second row. The page says which
## chips are on (set_pressed_no_signal) from its own state; the chip only reports
## the press, once a frame -- a click in a Viewport2Din3D has arrived as two.
func _filter_chip(text: String, on_press: Callable) -> Button:
	var chip := ChipBar.plain_chip(text, null, true)
	chip.pressed.connect(func() -> void:
		var frame := Engine.get_process_frames()
		if frame == _chip_frame:
			return
		_chip_frame = frame
		on_press.call())
	return chip


## Narrow the catalogue to one of SHOWS and ask mod.io for it.
func set_show(id: String) -> void:
	if _show != id:
		print("[ModsView] show: %s -> %s" % [_show, id])
	_show = id
	_sync_show_chips()
	_fetch(0)


## Choose or drop one tag. A mod filed under any chosen tag is listed.
func toggle_tag(tag: String) -> void:
	var at := _tags.find(tag)
	if at >= 0:
		_tags.remove_at(at)
	else:
		_tags.append(tag)
	print("[ModsView] tags: %s" % (", ".join(_tags) if not _tags.is_empty() else "none"))
	_sync_tag_chips()
	_fetch(0)


func _sync_show_chips() -> void:
	var updates := updates_known().size()
	for id: String in _show_chips:
		var chip := _show_chips[id] as Button
		chip.set_pressed_no_signal(id == _show)
		if id == "updates":
			chip.text = "Updates" if updates == 0 else "Updates (%d)" % updates
	if _standalone_chip != null:
		_standalone_chip.set_pressed_no_signal(_standalone)
	for id: String in _installed_chips:
		var chip := _installed_chips[id] as Button
		chip.set_pressed_no_signal(id == _installed_show)
		if id == "updates":
			chip.text = "Updates" if updates == 0 else "Updates (%d)" % updates


func _sync_tag_chips() -> void:
	for tag: String in _tag_chips:
		(_tag_chips[tag] as Button).set_pressed_no_signal(_tags.has(tag))
	if _tag_clear != null:
		_tag_clear.visible = not _tags.is_empty()


## The tag chips, built when mod.io answers. One request a session.
func _ask_tags() -> void:
	if _tags_asked or client == null:
		return
	_tags_asked = true
	client.list_tags(func(ok: bool, tags: PackedStringArray, _error: String) -> void:
		if not ok or tags.is_empty():
			_tags_asked = ok
			return
		_fill_tag_row(tags))


func _fill_tag_row(tags: PackedStringArray) -> void:
	for chip: Variant in _tag_chips.values():
		(chip as Node).queue_free()
	_tag_chips.clear()
	if _tag_clear != null:
		_tag_clear.queue_free()
	for tag: String in tags:
		var chip := _filter_chip(tag, func() -> void: toggle_tag(tag))
		_tag_chips[tag] = chip
		_tag_row.add_child(chip)
	_tag_clear = MenuStyle.row_button("Clear", 16, 90, ChipBar.SUB_HEIGHT, false)
	_tag_clear.name = "ClearTags"
	_tag_clear.theme_type_variation = &"QuietButton"
	_tag_clear.pressed.connect(func() -> void:
		_tags.clear()
		_sync_tag_chips()
		_fetch(0))
	_tag_row.add_child(_tag_clear)
	_tag_row.visible = true
	_sync_tag_chips()


## The mod.io id of every mod here that came from mod.io and is staying. What
## "Not installed" leaves out and "Installed" and "Updates" ask for.
func installed_modio_ids() -> Array[int]:
	var out: Array[int] = []
	var m := _manager()
	for rec: ModRecord in m.all_mods():
		var mid := int((m.source(rec.id) as Dictionary).get("modio_id", 0))
		if mid > 0 and not rec.removal_staged:
			out.append(mid)
	return out


## The request for the page at `offset` as the filters stand, for
## ModioClient.list_mods_where. Empty when there is nothing to ask: a filter on
## the installed mods with none of mod.io's installed.
func browse_query(offset: int) -> Dictionary:
	var ids := installed_modio_ids()
	if _show in ["installed", "updates"] and ids.is_empty():
		return {}
	var query := {"search": _search_edit.text if _search_edit != null else "", "sort": _sort,
		"offset": offset, "tags": _tags}
	if _show == "new":
		query["not_ids"] = ids
	elif _show == "installed" or _show == "updates":
		query["only_ids"] = ids
	return query


## Remember what mod.io just said of each of `mods`: the Updates counts and the
## Installed tiles read it.
func _note_latest(mods: Array[Dictionary]) -> void:
	for mod: Dictionary in mods:
		_latest[int(mod["id"])] = mod


## The installed mods mod.io is known to hold a different file of, each as
## mod.io last described it. Known from whatever has been listed this session.
func updates_known() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var m := _manager()
	for mid: int in installed_modio_ids():
		if not _latest.has(mid):
			continue
		var key := _job_key(mid)
		var busy := downloader != null and downloader.is_queued(key)
		if browse_state(_latest[mid], busy, has_review(key), m) == "update":
			out.append(_latest[mid])
	return out


## mod.io's description of an installed mod when it holds a newer file, else {}.
func update_for(rec: ModRecord) -> Dictionary:
	var mid := int((_manager().source(rec.id) as Dictionary).get("modio_id", 0))
	if mid <= 0 or not _latest.has(mid) or rec.removal_staged:
		return {}
	var key := _job_key(mid)
	var busy := downloader != null and downloader.is_queued(key)
	return _latest[mid] if browse_state(_latest[mid], busy, has_review(key), _manager()) == "update" else {}


## Once a session, and again on Refresh: ask mod.io about every installed mod of
## its own in one request, so the Updates chips can count and an installed tile
## can say an update is waiting. Never before the terms are agreed
## (ModioClient._fetch_json refuses), and nothing is downloaded by it.
func _check_updates() -> void:
	if _updates_checked or client == null or not has_consent():
		return
	_updates_checked = true
	var ids := installed_modio_ids()
	if ids.is_empty():
		return
	var serial := _consent_serial
	client.fetch_mods(ids, func(ok: bool, mods: Array[Dictionary], error: String) -> void:
		if serial != _consent_serial:
			return
		if not ok:
			# Asked again the next time the tab is opened.
			_updates_checked = false
			print("[ModsView] update check failed: %s" % error)
			return
		_note_latest(mods)
		print("[ModsView] update check: %d installed from mod.io, %d answered, %d with an update" % [
			ids.size(), mods.size(), updates_known().size()])
		_sync_show_chips()
		if _installed_list != null and _installed_list.visible:
			refresh_installed())


## Whether `mod` passes the filters mod.io was not asked to apply: the search and
## tags, for a list fetched by id (Updates), where mod.io was told neither.
func _matches_here(mod: Dictionary) -> bool:
	var q := _search_edit.text.strip_edges().to_lower() if _search_edit != null else ""
	if not q.is_empty() and not str(mod["name"]).to_lower().contains(q):
		return false
	if _tags.is_empty():
		return true
	for tag: String in (mod["tags"] as PackedStringArray):
		if _tags.has(tag):
			return true
	return false


func _fetch(offset: int) -> void:
	if client == null:
		_status_lbl.text = "The mod browser is unavailable in this build."
		return
	_request_serial += 1
	var serial := _request_serial
	_retry_btn.visible = false
	var query := browse_query(offset)
	if query.is_empty():
		# Nothing of mod.io's is installed: the answer is known without asking.
		print("[ModsView] show=%s: no mods from mod.io are installed, nothing asked" % _show)
		_fetching = false
		_fetched = true
		_mods.clear()
		_total = 0
		_offset = 0
		_hidden_here = 0
		_rebuild_grid()
		return
	_fetching = true
	_status_lbl.text = "Asking mod.io…"
	if _mods.is_empty():
		_show_waiting_tiles()
	print("[ModsView] fetch: show=%s tags=[%s] standalone=%s offset=%d" % [
		_show, ", ".join(_tags), _standalone, offset])
	if _show == "updates":
		# Every installed mod in one request, then the ones whose file differs:
		# mod.io has no "newer than what this device has" to ask for.
		var ids: Array[int] = []
		for id: Variant in (query["only_ids"] as Array):
			ids.append(int(id))
		client.fetch_mods(ids, func(ok: bool, mods: Array[Dictionary], error: String) -> void:
			if serial != _request_serial:
				return
			_fetching = false
			if not ok:
				_fetch_failed(error)
				return
			_note_latest(mods)
			var found: Array[Dictionary] = []
			for mod: Dictionary in updates_known():
				if _matches_here(mod):
					found.append(mod)
			_take_page(found, found.size(), 0))
		return
	client.list_mods_where(query,
		func(ok: bool, mods: Array[Dictionary], total: int, error: String) -> void:
			if serial != _request_serial:
				return
			_fetching = false
			if not ok:
				_fetch_failed(error)
				return
			_note_latest(mods)
			_take_page(mods, total, offset))


## A page of the catalogue has arrived: keep it and draw it.
func _take_page(mods: Array[Dictionary], total: int, offset: int) -> void:
	_fetched = true
	_hidden_here = 0
	_mods.clear()
	for mod: Dictionary in mods:
		if _standalone and bool(mod.get("dependencies", false)):
			_hidden_here += 1
			continue
		_mods.append(mod)
	_total = total
	_offset = offset
	_sync_show_chips()
	_rebuild_grid()


## mod.io did not answer. The tiles already on screen stay: a failed refresh is
## not a reason to take away a page the player was reading. The reason and a way
## to ask again are on the status line.
func _fetch_failed(error: String) -> void:
	print("[ModsView] fetch failed: %s" % error)
	if _mods.is_empty():
		_browse_tiles.clear()
	_status_lbl.text = "mod.io could not be reached: %s" % error if not error.is_empty() \
		else "mod.io could not be reached."
	_retry_btn.visible = true


## Blank tiles where the page will be, while the first answer is on its way: the
## page keeps its shape instead of jumping when the tiles arrive.
func _show_waiting_tiles() -> void:
	_browse_tiles.clear()
	for i in 6:
		var blank := Button.new()
		blank.theme_type_variation = &"Tile"
		blank.disabled = true
		blank.focus_mode = Control.FOCUS_NONE
		blank.mouse_filter = Control.MOUSE_FILTER_IGNORE
		blank.custom_minimum_size = Vector2(TILE_W, TILE_H)
		_grid.add_child(blank)


## What the filters come to, for the status line: "12 mods, not installed,
## tagged Console or TV".
func filter_summary() -> String:
	var parts := PackedStringArray()
	match _show:
		"new":       parts.append("not installed")
		"installed": parts.append("installed here")
		"updates":   parts.append("with an update")
	if not _tags.is_empty():
		parts.append("tagged " + " or ".join(_tags))
	var q := _search_edit.text.strip_edges() if _search_edit != null else ""
	if not q.is_empty():
		parts.append("matching \"%s\"" % q)
	return ", ".join(parts)


## `keep_scroll`: redrawn for a change made while the player was looking (an
## install, a switch) rather than a new page of results, so it stays where it was.
## A tile that would come out the same is the same tile (ModTileKeeper).
func _rebuild_grid(keep_scroll: bool = false) -> void:
	var scroll := _pages[0]
	var was := scroll.scroll_vertical
	var tiles: Array[Dictionary] = []
	var wanted := PackedStringArray()
	for mod: Dictionary in _mods:
		wanted.append(str(mod["logo_small"]))
		tiles.append(_browse_want(mod))
	_browse_tiles.lay(tiles)
	# A picture whose tile went is not wanted any more. One another tile still
	# waits for is, on this page or the next: that tile is kept, and asks once.
	for url: String in _art_waiters.keys():
		var waiting: Array = (_art_waiters[url] as Array).filter(func(holder: Variant) -> bool:
			return is_instance_valid(holder) and not (holder as Node).is_queued_for_deletion())
		if waiting.is_empty():
			_art_waiters.erase(url)
		else:
			_art_waiters[url] = waiting
			wanted.append(url)
	if art != null:
		art.cancel_outside(wanted)

	var narrowed := filter_summary()
	if _mods.is_empty():
		if _show == "updates":
			_status_lbl.text = "No mods from mod.io are installed." if installed_modio_ids().is_empty() \
				else "Every mod from mod.io is up to date."
		elif _show == "installed" and installed_modio_ids().is_empty():
			_status_lbl.text = "No mods from mod.io are installed."
		elif _show == "new" and narrowed == "not installed" and _hidden_here == 0:
			_status_lbl.text = "You have every mod on mod.io."
		else:
			_status_lbl.text = "Nothing on mod.io matches that." if not narrowed.is_empty() \
				else "No mods have been published yet."
	else:
		_status_lbl.text = "%d mod%s%s" % [_total, "" if _total == 1 else "s",
			" on mod.io" if narrowed.is_empty() else ", " + narrowed]
	if _hidden_here > 0:
		_status_lbl.text += "  ·  %d on this page need%s other mods and %s hidden" % [_hidden_here,
			"s" if _hidden_here == 1 else "", "is" if _hidden_here == 1 else "are"]
	_update_pager()
	if keep_scroll:
		# The new tiles have no size until the next layout pass.
		scroll.set_deferred("scroll_vertical", was)
	else:
		scroll.scroll_vertical = 0


func _update_pager() -> void:
	var pages := maxi(1, ceili(float(_total) / float(ModioClient.PAGE_SIZE)))
	@warning_ignore("integer_division")
	var page := _offset / ModioClient.PAGE_SIZE + 1
	_page_lbl.text = "Page %d of %d" % [page, pages]
	_prev_btn.disabled = _offset <= 0
	_next_btn.disabled = _offset + ModioClient.PAGE_SIZE >= _total
	var paged := pages > 1
	_prev_btn.visible = paged
	_next_btn.visible = paged
	_page_lbl.visible = paged


## The tile of one mod on this page as it stands now, for the keeper.
func _browse_want(mod: Dictionary) -> Dictionary:
	var key := _job_key(int(mod["id"]))
	var state := browse_state(mod, downloader != null and downloader.is_queued(key), has_review(key),
		_manager())
	return ModTileKeeper.want(key, [mod, state, compact], _tile_shell,
		_fill_browse_tile.bind(mod, state))


func _fill_browse_tile(tile: Button, mod: Dictionary, state: String) -> void:
	var sub := str(mod["author"])
	if int(mod["file_size"]) > 0:
		sub += ("  ·  " if not sub.is_empty() else "") + ByteSize.human(int(mod["file_size"]))
	_fill_tile(tile, str(mod["name"]), sub, state_text(state), _state_color(state),
		_tile_action(mod, state), tile_stats(mod))
	if state == "busy":
		set_tile_progress(tile, float(_last_pct.get(_job_key(int(mod["id"])), 0)))
	_bind_art(tile, str(mod["logo_small"]))
	tile.pressed.connect(func() -> void: _open_browse_detail(mod))


## The foot of a Browse tile: how many have downloaded it.
static func tile_stats(mod: Dictionary) -> String:
	var n := int(mod.get("downloads", 0))
	return "" if n <= 0 else "%s download%s" % [short_count(n), "" if n == 1 else "s"]


## The button on a Browse tile, so a mod can be fetched without opening its page:
## Download or Update, Cancel while it comes down, Review once it waits. Null for
## any other state. The same calls as the mod's own page.
func _tile_action(mod: Dictionary, state: String) -> Button:
	var key := _job_key(int(mod["id"]))
	var glyph := 0
	var caption := ""
	var on_press := Callable()
	match state:
		"", "update":
			glyph = MenuIcons.UPDATE if state == "update" else MenuIcons.DOWNLOAD
			caption = "Update" if state == "update" else "Download"
			on_press = func() -> void: _download(mod)
		"busy":
			glyph = MenuIcons.CLOSE
			caption = "Cancel"
			on_press = func() -> void: downloader.cancel(key)
		"review":
			glyph = MenuIcons.CHECK
			caption = "Review"
			on_press = func() -> void: _review_from_tile(key, mod)
		_:
			return null
	var btn := MenuStyle.row_button("%s  %s" % [String.chr(glyph), caption], 16, TILE_BTN_W,
		TILE_BTN_H, false)
	btn.name = "TileAction"
	btn.add_theme_font_override("font", MenuIcons.symbols())
	if state in ["", "update", "review"]:
		btn.theme_type_variation = &"PrimaryButton"
	# Beside the tile's small print it keeps its own width.
	btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	btn.pressed.connect(on_press)
	return btn


## Redraw the one Browse tile a download belongs to, in place.
func _refresh_tile(key: String) -> void:
	if _browse_tiles == null or not _browse_tiles.has(key):
		return
	if not page_showing(BROWSE_TAB):
		_stale_pages[BROWSE_TAB] = true
		return
	for mod: Dictionary in _mods:
		if _job_key(int(mod["id"])) == key:
			_browse_tiles.put(_browse_want(mod))
			return


## Open the question a parked download is answered in. A pack's member is
## answered by the pack's review and what a mod needs by that mod's: answering
## either on its own pulled it out from under them (the pack's install then read
## a review that was gone, mid-install, with the loader's changes held).
func _review_from_tile(key: String, mod: Dictionary = {}) -> void:
	if _packs_page.owns(key):
		_tabs.current_tab = PACKS_TAB
		_packs_page.show_review_of(key)
		return
	var owner_coming := false
	for needer: Variant in (_needed_for.get(key, []) as Array):
		if has_review(str(needer)):
			_open_single_review(str(needer))
			return
		owner_coming = owner_coming or downloader.is_queued(str(needer))
	if owner_coming:
		Activity.note("It installs with the mod that needs it, once that has downloaded", ActivityLog.Tone.BUSY, ActivityLog.NOTE_INFO_SECONDS, _toast_key(key))
		return
	# Nobody left to answer for it: it is asked about on its own, never stranded.
	if not mod.is_empty():
		_open_mod = mod
	_open_single_review(key)


## Where the downloads waiting for an answer are asked about, for the menu's
## "a restart would lose this" line.
func review_place() -> String:
	var browse := false
	var packs := false
	for key: String in reviews.keys():
		if _packs_page.owns(key):
			packs = true
		else:
			browse = true
	if browse and packs:
		return "Browse and Packs"
	return "Packs" if packs else "Browse"


## The loader the page reads: the Mods autoload, or a suite's scratch one.
func _manager() -> Node:
	if reviews != null and reviews.manager != null:
		return reviews.manager
	return Mods


## Where one mod.io mod stands on this device:
##   ""          not here
##   "nofile"    its page has no file to download yet
##   "installed" here, and the file mod.io offers is the one installed
##   "update"    here, and mod.io offers a different file
##   "staged"    an update is fetched and waits for the next launch
##   "busy"      being downloaded now
##   "review"    downloaded, and waiting for the player's answer
##   "unscanned" mod.io's scan of the file it offers has not finished clean
## `manager` is the loader to ask, the Mods autoload when null.
static func browse_state(mod: Dictionary, busy: bool = false, in_review: bool = false,
		manager: Node = null) -> String:
	if busy:
		return "busy"
	if in_review:
		return "review"
	var m: Node = manager if manager != null else Mods
	var rec := m.find_by_source("modio_id", int(mod.get("id", 0))) as ModRecord
	if rec != null and rec.removal_staged:
		# On its way out at the next restart: as far as this page goes it is gone.
		rec = null
	if rec == null:
		if int(mod.get("file_id", 0)) <= 0:
			return "nofile"
		return "unscanned" if not ModioClient.scan_problem(mod).is_empty() else ""
	if not rec.update_staged.is_empty():
		return "staged"
	if int(mod.get("file_id", 0)) > 0 \
			and int((m.source(rec.id) as Dictionary).get("file_id", 0)) != int(mod["file_id"]):
		# A newer file that is not scanned yet is not an update to offer.
		return "update" if ModioClient.scan_problem(mod).is_empty() else "installed"
	return "installed"


static func state_text(state: String) -> String:
	match state:
		"nofile":    return "No file yet"
		"installed": return "Installed"
		"update":    return "Update available"
		"staged":    return "Restart to update"
		"busy":      return "Downloading…"
		"review":    return "Review to install"
		"unscanned": return "Being scanned by mod.io"
	return ""


static func _state_color(state: String) -> Color:
	match state:
		"installed": return MenuStyle.COLOR_RECOMMENDED
		"update", "staged", "busy", "review": return MenuStyle.COLOR_WARN
	return MenuStyle.COLOR_DESC


func _open_browse_detail(mod: Dictionary) -> void:
	_open_mod = mod
	_fill_browse_detail()
	_show_browse(_browse_detail)
	_pages[BROWSE_TAB].scroll_vertical = 0


## A mod named somewhere else in the tab -- a pack's member -- on its own page.
func open_mod(mod: Dictionary) -> void:
	_tabs.current_tab = BROWSE_TAB
	_open_browse_detail(mod)


func _close_browse_detail() -> void:
	_open_mod = {}
	_show_browse(_browse_list)
	# The tiles' badges are painted when built, and a download may have finished.
	if _fetched:
		_rebuild_grid()


func _fill_browse_detail() -> void:
	_clear(_browse_detail)
	if _open_mod.is_empty():
		return
	var mod := _open_mod
	var mod_id := int(mod["id"])
	var back := _narrow(MenuStyle.row_button("←  All mods", 20, 220, 52, false))
	back.pressed.connect(_close_browse_detail)
	_browse_detail.add_child(back)

	# A flow: on a narrow panel the facts go under the picture instead of being
	# squeezed into what a 480 px picture leaves of the row.
	var head := HFlowContainer.new()
	head.add_theme_constant_override("h_separation", 16)
	head.add_theme_constant_override("v_separation", 10)
	_browse_detail.add_child(head)
	var picture := _art_panel(Vector2(480, 270))
	picture.name = "Picture"
	head.add_child(picture)
	_bind_art(picture, str(mod["logo_large"]))

	var facts := MenuStyle.vbox(6)
	facts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	facts.custom_minimum_size = Vector2(300, 0)
	head.add_child(facts)
	var title := MenuStyle.label(str(mod["name"]), 26, MenuStyle.COLOR_TITLE)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	facts.add_child(title)
	if not str(mod["author"]).is_empty():
		facts.add_child(MenuStyle.label("by " + str(mod["author"]), 18, MenuStyle.COLOR_LICENSE))
	var version := PackedStringArray()
	if not str(mod["file_version"]).is_empty():
		version.append("Version " + str(mod["file_version"]))
	if int(mod.get("date_updated", 0)) > 0:
		version.append("updated " + date_text(int(mod["date_updated"])))
	if not version.is_empty():
		facts.add_child(MenuStyle.label("  ·  ".join(version), 16, MenuStyle.COLOR_DESC))
	var lines := PackedStringArray()
	if int(mod["file_size"]) > 0:
		lines.append(ByteSize.human(int(mod["file_size"])))
	if int(mod["downloads"]) > 0:
		lines.append("%d downloads" % int(mod["downloads"]))
	if not lines.is_empty():
		facts.add_child(MenuStyle.label("  ·  ".join(lines), 16, MenuStyle.COLOR_DESC))
	# Its tags, each a way back to the catalogue narrowed to it.
	if not (mod["tags"] as PackedStringArray).is_empty():
		var tag_row := HFlowContainer.new()
		tag_row.name = "Tags"
		tag_row.add_theme_constant_override("h_separation", 8)
		tag_row.add_theme_constant_override("v_separation", 6)
		facts.add_child(tag_row)
		for tag: String in (mod["tags"] as PackedStringArray):
			var chip := _filter_chip(tag, func() -> void: show_tag(tag))
			chip.toggle_mode = false
			chip.tooltip_text = "Show every mod tagged %s" % tag
			tag_row.add_child(chip)

	var busy := downloader != null and downloader.is_queued(_job_key(mod_id))
	var state := browse_state(mod, busy, has_review(_job_key(mod_id)), _manager())
	var state_lbl := MenuStyle.label(state_text(state), 18, _state_color(state))
	state_lbl.visible = not state_lbl.text.is_empty()
	_open_state_lbl = state_lbl
	facts.add_child(state_lbl)
	_open_progress = ProgressBar.new()
	_open_progress.name = "Progress"
	_open_progress.show_percentage = false
	_open_progress.custom_minimum_size = Vector2(0, 10)
	_open_progress.visible = busy
	_open_progress.value = float(_last_pct.get(_job_key(mod_id), 0))
	facts.add_child(_open_progress)

	var actions := MenuStyle.hbox(10)
	facts.add_child(actions)
	if state == "busy":
		var cancel := MenuStyle.row_button("Cancel", 20, 200, 56, false)
		cancel.pressed.connect(func() -> void: downloader.cancel(_job_key(mod_id)))
		actions.add_child(cancel)
	elif state == "review":
		var review_btn := MenuStyle.row_button("Review and install", 20, 280, 56, false)
		review_btn.theme_type_variation = &"PrimaryButton"
		review_btn.pressed.connect(func() -> void: _review_from_tile(_job_key(mod_id)))
		actions.add_child(review_btn)
	elif state == "" or state == "update":
		var get_btn := MenuStyle.row_button(
			"Update" if state == "update" else "Download", 20, 200, 56, false)
		get_btn.theme_type_variation = &"PrimaryButton"
		get_btn.pressed.connect(func() -> void: _download(mod))
		actions.add_child(get_btn)
	if state in ["installed", "staged", "update"]:
		var manage := MenuStyle.row_button("Manage", 20, 200, 56, false)
		manage.pressed.connect(func() -> void:
			var rec := Mods.find_by_source("modio_id", mod_id)
			if rec != null:
				_tabs.current_tab = INSTALLED_TAB
				_open_installed_detail(rec.id))
		actions.add_child(manage)

	if not str(mod["summary"]).is_empty():
		var summary := MenuStyle.label(str(mod["summary"]), 18, MenuStyle.COLOR_LICENSE)
		summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_browse_detail.add_child(summary)

	# What it needs, by name: asked of mod.io when the page opens, and only for a
	# mod that says it needs something.
	if bool(mod.get("dependencies", false)):
		var needs_box := MenuStyle.vbox(2)
		needs_box.name = "Needs"
		_browse_detail.add_child(needs_box)
		needs_box.add_child(MenuStyle.label("Needs other mods, which are downloaded with it.",
			16, MenuStyle.COLOR_LICENSE))
		_fill_needs(mod_id, needs_box)

	# More pictures from its page, each shown large in the frame above on a press.
	var images: Array = mod.get("images", [])
	if not images.is_empty():
		_browse_detail.add_child(_section("Pictures"))
		var strip := HFlowContainer.new()
		strip.name = "Pictures"
		strip.add_theme_constant_override("h_separation", 8)
		strip.add_theme_constant_override("v_separation", 8)
		_browse_detail.add_child(strip)
		var shots: Array[Dictionary] = [{"thumb": str(mod["logo_small"]), "full": str(mod["logo_large"])}]
		for image: Variant in images:
			shots.append(image as Dictionary)
		for shot: Dictionary in shots:
			var thumb := Button.new()
			thumb.theme_type_variation = &"Tile"
			thumb.custom_minimum_size = Vector2(176, 104)
			thumb.clip_contents = true
			var frame := _art_panel(Vector2(160, 90))
			frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
			thumb.add_child(frame)
			_bind_art(frame, str(shot["thumb"]))
			var full := str(shot["full"])
			thumb.pressed.connect(func() -> void: _bind_art(picture, full))
			strip.add_child(thumb)

	# The author's own page text. Long ones are folded: the buttons under it
	# should not be a screen and a half away.
	var description := str(mod.get("description", ""))
	if not description.is_empty() and description != str(mod["summary"]):
		_browse_detail.add_child(_section("About this mod"))
		var body := MenuStyle.label(description, 16, MenuStyle.COLOR_LICENSE)
		body.name = "Description"
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_browse_detail.add_child(body)
		if description.length() > 600 or description.count("\n") >= DESCRIPTION_LINES:
			body.max_lines_visible = DESCRIPTION_LINES
			body.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			var more := _narrow(MenuStyle.row_button("Show more", 16, 160, 44, false))
			more.name = "ShowMore"
			more.theme_type_variation = &"QuietButton"
			more.pressed.connect(func() -> void:
				var folded := body.max_lines_visible > 0
				body.max_lines_visible = -1 if folded else DESCRIPTION_LINES
				more.text = "Show less" if folded else "Show more")
			_browse_detail.add_child(more)

	# What the author says changed in the file on offer.
	var changelog := str(mod.get("changelog", ""))
	if not changelog.is_empty():
		_browse_detail.add_child(_section("What changed in %s" % str(mod["file_version"])
			if not str(mod["file_version"]).is_empty() else "What changed"))
		var notes := MenuStyle.label(changelog, 16, MenuStyle.COLOR_LICENSE)
		notes.name = "Changelog"
		notes.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_browse_detail.add_child(notes)

	_browse_detail.add_child(HSeparator.new())
	var links := HFlowContainer.new()
	links.add_theme_constant_override("h_separation", 10)
	links.add_theme_constant_override("v_separation", 8)
	_browse_detail.add_child(links)
	if not str(mod["profile_url"]).is_empty():
		var page_btn := MenuStyle.row_button("Open on mod.io", 18, 240, 52, false)
		page_btn.pressed.connect(func() -> void: _open_link(str(mod["profile_url"])))
		links.add_child(page_btn)
	# mod.io's terms: everything a game shows must be reportable.
	var report := MenuStyle.row_button("Report this mod", 18, 240, 52, false)
	report.pressed.connect(func() -> void: _open_link(ModioClient.report_url(mod_id)))
	links.add_child(report)
	_browse_detail.add_child(MenuStyle.hint(
		"Hosted by mod.io. Reporting opens mod.io's own form in a browser."))


## A heading inside a mod's page.
static func _section(text: String) -> Label:
	var l := MenuStyle.label(text, 18, MenuStyle.COLOR_TITLE)
	l.theme_type_variation = &"HeaderLabel"
	return l


## "9 Dec 2026", from a Unix time as mod.io gives it.
static func date_text(unix: int) -> String:
	var d := Time.get_date_dict_from_unix_time(unix)
	var months := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
	return "%d %s %d" % [int(d["day"]), months[clampi(int(d["month"]) - 1, 0, 11)], int(d["year"])]


## Back to the catalogue, narrowed to one tag: a tag on a mod's page is a way to
## find the others like it.
func show_tag(tag: String) -> void:
	_tags = PackedStringArray([tag])
	print("[ModsView] tag from a mod's page: %s" % tag)
	_sync_tag_chips()
	_open_mod = {}
	_show_browse(_browse_list)
	_fetch(0)


## Name what mod `mod_id` needs, and say where each stands here, under `box`.
## mod.io's answers are kept for the session: a page opened twice asks once.
var _needs_known: Dictionary = {}


func _fill_needs(mod_id: int, box: VBoxContainer) -> void:
	if _needs_known.has(mod_id):
		_write_needs(_needs_known[mod_id], box)
		return
	if client == null:
		return
	var serial := _consent_serial
	client.list_dependencies(mod_id, func(ok: bool, mods: Array[Dictionary], error: String) -> void:
		if serial != _consent_serial:
			return
		if not ok:
			# The page is still true without the names; the download asks again.
			print("[ModsView] mod %d: mod.io did not say what it needs (%s)" % [mod_id, error])
			return
		_needs_known[mod_id] = mods
		if is_instance_valid(box):
			_write_needs(mods, box))


func _write_needs(mods: Array, box: VBoxContainer) -> void:
	for need: Variant in mods:
		var dep := need as Dictionary
		var key := _job_key(int(dep["id"]))
		var busy := downloader != null and downloader.is_queued(key)
		var state := browse_state(dep, busy, has_review(key), _manager())
		var where := "not installed"
		match state:
			"installed", "staged": where = "installed"
			"update":              where = "installed, an update is available"
			"busy":                where = "downloading"
			"review":              where = "downloaded"
			"nofile", "unscanned": where = "not available yet"
		var line := MenuStyle.label("    • %s — %s" % [str(dep["name"]), where], 16,
			MenuStyle.COLOR_LICENSE if state in ["installed", "staged", "update"] else MenuStyle.COLOR_DESC)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(line)


## A browser on a desktop, the headset's own on a Quest. The address goes in a
## toast as well, because a browser that opens BEHIND a headset's app is easy to
## miss and the player may want to type it somewhere else.
func _open_link(url: String) -> void:
	OS.shell_open(url)
	Activity.note(url, ActivityLog.Tone.DONE, ActivityLog.NOTE_FAIL_SECONDS, "mods:link")


static func _job_key(mod_id: int) -> String:
	return ModReviews.job_key(mod_id)


static func _toast_key(job_key: String) -> String:
	return "mods:dl:" + job_key


func _download(mod: Dictionary) -> void:
	var mod_id := int(mod["id"])
	var key := _job_key(mod_id)
	# is_queued is the double-press guard: one press must be one download.
	if client == null or downloader == null or downloader.is_queued(key):
		return
	Activity.note("Asking mod.io for %s…" % str(mod["name"]), ActivityLog.Tone.BUSY, 0.0, _toast_key(key))
	var serial := _consent_serial
	# Asked again rather than taken from the listing: mod.io signs a download
	# address and lets it expire, and the page may have been open for a while.
	client.fetch_mod(mod_id, func(ok: bool, fresh: Dictionary, error: String) -> void:
		if serial != _consent_serial:
			Activity.clear_note(_toast_key(key))
			return
		if not ok:
			Activity.note(error, ActivityLog.Tone.FAILED, ActivityLog.NOTE_FAIL_SECONDS, _toast_key(key))
			return
		_download_fresh(key, fresh))


## Install the download parked under `key` as the review's Install does: what it
## needs first, switched as the player says with it (ModManager.set_enabled takes
## them along), then the mod itself. Returns ModManager.install's answer plus
## `also_failed`, the needs that would not go in.
func _install_reviewed(key: String, enable: bool) -> Dictionary:
	var m := _manager()
	var parked: Dictionary = review(key)
	var manifest: ModManifest = parked["manifest"]
	var source: Dictionary = parked["source"]
	m.hold_changes()
	var also_failed := PackedStringArray()
	var entry: Dictionary = _with_needs.get(key, {})
	for dkey: String in (entry.get("staged", []) as Array):
		if not has_review(dkey):
			continue
		var dep: Dictionary = (entry["deps"] as Dictionary)[dkey]
		var dm: ModManifest = review(dkey)["manifest"]
		var dout := finish_review(dkey, _source_for(dm.id, int(dep["id"]), int(dep["file_id"]),
			str(dep["profile_url"])), false)
		if not bool(dout.get("ok", false)):
			also_failed.append("%s (%s)" % [dm.name, str(dout.get("error", ""))])
	_drop_needs(key, false)
	var out := finish_review(key, _source_for(manifest.id, int(source.get("modio_id", 0)),
		int(source.get("file_id", 0)), str(source.get("profile_url", ""))), enable)
	m.release_changes()
	out["also_failed"] = also_failed
	return out


## Where a single install records the mod came from: a mod here already takes an
## update (who wanted it stays as it was), a new one is wanted on its own.
func _source_for(id: String, modio_id: int, file_id: int, profile_url: String) -> Dictionary:
	var m := _manager()
	if m.mod(id) != null:
		return ModCollectionPlan.source_after_update(m.source(id), modio_id, file_id, profile_url)
	return ModCollectionPlan.source_after_single(m.source(id), modio_id, file_id, profile_url)


# ── Install and enable as soon as it lands ────────────────────────────────────

## Whether a finished download skips its review: installed straight away, and
## switched on when it is new (an update keeps whatever the player chose for it).
func auto_installs() -> bool:
	if auto_install_override != null:
		return bool(auto_install_override)
	return AppPrefs.mods_auto_install


## Install the download parked under `key` as the review's Install would, with
## Enable on for a new mod, and say how it went.
func _auto_install(key: String) -> void:
	var id := (review(key)["manifest"] as ModManifest).id
	_report_install(key, _install_reviewed(key, _manager().mod(id) == null))
	_refresh_tile(key)
	if _open_review == key:
		_close_single_review()
	else:
		_refresh_open_mod(key)


## The toast after one mod's install, by review or by itself.
func _report_install(key: String, out: Dictionary) -> void:
	var also_failed: PackedStringArray = out.get("also_failed", PackedStringArray())
	if not bool(out.get("ok", false)):
		Activity.note("Not installed: %s" % str(out.get("error", "")), ActivityLog.Tone.FAILED, ActivityLog.NOTE_FAIL_SECONDS, _toast_key(key))
	elif not also_failed.is_empty():
		Activity.note("Installed, but not what it needs: %s" % ", ".join(also_failed), ActivityLog.Tone.FAILED, ActivityLog.NOTE_FAIL_SECONDS, _toast_key(key))
	else:
		var step := next_step()
		Activity.note("Installed" + ("" if step.is_empty() else " — " + step), ActivityLog.Tone.DONE, ActivityLog.NOTE_FAIL_SECONDS, _toast_key(key))


## The switch for AppPrefs.mods_auto_install, under `parent`. Every page that
## has one shows the same answer.
func add_auto_install_switch(parent: Container) -> VRToggle:
	var sw := MenuStyle.switch_row(parent, "Install and enable downloads", auto_installs(), 18, 56,
		"On: a mod installs and switches on as soon as it downloads. Off: each one waits "
		+ "for you to review what it replaces and what it needs, and lands switched off.")
	sw.name = "AutoInstallSwitch"
	_auto_switches.append(sw)
	sw.toggled.connect(func(on: bool) -> void:
		if auto_install_override != null:
			auto_install_override = on
		else:
			AppPrefs.mods_auto_install = on
			AppPrefs.save_prefs()
		for other: VRToggle in _auto_switches:
			if other != sw and is_instance_valid(other):
				other.set_pressed_no_signal(on))
	return sw


# ── Install all ───────────────────────────────────────────────────────────────

## The downloads Install all would install: each one parked for its review, ready
## (nothing it needs still coming down), and answered for by no one else -- a
## pack's members by the pack's question, a mod's needs by that mod's.
func installable_reviews() -> Array[String]:
	var out: Array[String] = []
	for key: String in reviews.keys():
		if (_packs_page != null and _packs_page.owns(key)) or _needed_for.has(key) \
				or _needs_waiting(key) > 0:
			continue
		out.append(key)
	out.sort()
	return out


## Install every download that waits for its review, each as its own Install
## would. They land switched OFF unless the mod was already on -- so the Enable
## switch under Installed is still the player's say -- except that with
## auto_installs a new one goes in on, as it would have had it not waited.
func install_all() -> void:
	var keys := installable_reviews()
	if keys.is_empty():
		return
	var m := _manager()
	m.hold_changes()
	var done := 0
	var failed := PackedStringArray()
	for key: String in keys:
		var manifest: ModManifest = review(key)["manifest"]
		var label := manifest.name
		var out := _install_reviewed(key, auto_installs() and m.mod(manifest.id) == null)
		Activity.clear_note(_toast_key(key))
		if not bool(out.get("ok", false)):
			failed.append("%s (%s)" % [label, str(out.get("error", ""))])
			continue
		done += 1
		for need: String in (out.get("also_failed", PackedStringArray()) as PackedStringArray):
			failed.append("%s, needed by %s" % [need, label])
	m.release_changes()
	if _browse_review.visible and not reviews.has(_open_review):
		_close_single_review()
	_sync_install_all_btn()
	if not failed.is_empty():
		Activity.note("Installed %d; not installed: %s" % [done, ", ".join(failed)], ActivityLog.Tone.FAILED, ActivityLog.NOTE_FAIL_SECONDS, "mods:installall")
	else:
		var step := next_step(done != 1)
		Activity.note("Installed %d mod%s%s" % [done,
			"" if done == 1 else "s", "" if step.is_empty() else " — " + step], ActivityLog.Tone.DONE, ActivityLog.NOTE_FAIL_SECONDS, "mods:installall")


func _sync_install_all_btn() -> void:
	if _install_all_btn == null:
		return
	var n := installable_reviews().size()
	_install_all_btn.visible = n > 0
	_install_all_btn.text = "%s  Install all (%d)" % [String.chr(MenuIcons.CHECK), n]


## The rest of a download, once mod.io has just answered for the mod (`fresh`):
## the checks, what it needs, and the queue. Update all comes in here too, with
## the answer it asked for itself.
func _download_fresh(key: String, fresh: Dictionary) -> void:
	var mod_id := int(fresh["id"])
	if downloader.is_queued(key):
		return
	if has_review(key):
		# Fetched already and waiting for its answer (it may have landed while
		# Update all was asking mod.io): a second copy would only replace it.
		Activity.note("%s is downloaded already — review it to install" % str(fresh["name"]), ActivityLog.Tone.DONE, ActivityLog.NOTE_INFO_SECONDS, _toast_key(key))
		return
	if int(fresh["file_id"]) <= 0 or str(fresh["download_url"]).is_empty():
		Activity.note("%s has no file to download yet" % str(fresh["name"]), ActivityLog.Tone.FAILED, ActivityLog.NOTE_FAIL_SECONDS, _toast_key(key))
		return
	# Asked of the FRESH reply: a file can be flagged after the page was listed.
	var scan := ModioClient.scan_problem(fresh)
	if not scan.is_empty():
		Activity.note("%s: %s" % [str(fresh["name"]), scan], ActivityLog.Tone.FAILED, ActivityLog.NOTE_FAIL_SECONDS, _toast_key(key))
		return
	if not bool(fresh.get("dependencies", false)):
		_enqueue(key, fresh)
		_refresh_tile(key)
		if int(_open_mod.get("id", 0)) == mod_id:
			_fill_browse_detail()
		return
	# It needs other mods: they come down with it, or it would arrive unable
	# to run (ModManager.dependency_problem).
	Activity.note("Asking mod.io what %s needs…" % str(fresh["name"]), ActivityLog.Tone.BUSY, 0.0, _toast_key(key))
	fetch_needs([fresh], func(nok: bool, needs: Array[Dictionary], nerror: String) -> void:
		if not nok:
			Activity.note("%s: mod.io did not say what it needs (%s)" % [
				str(fresh["name"]), nerror], ActivityLog.Tone.FAILED, ActivityLog.NOTE_FAIL_SECONDS, _toast_key(key))
			return
		if downloader.is_queued(key):
			return
		_fetch_with_needs(key, fresh, needs)
		_refresh_tile(key))


# ── A refused netplay join ────────────────────────────────────────────────────
# The NET view's panel (ModSessionPlan) asks here: the versions mod.io holds, and
# Get. Both go through the client, so the terms gate holds; a download is the
# tile's Download -- asked fresh, scanned, its needs with it, parked for review.

## What mod.io holds of these mods now, in ONE request:
## on_done(ok, versions: modio_id -> its file's version, error). Nothing is sent
## before the player has agreed to mod.io's terms; ok is false then.
func session_versions(ids: Array[int], on_done: Callable) -> void:
	if client == null or not has_consent():
		on_done.call(false, {}, "mod.io's terms are not agreed yet")
		return
	var serial := _consent_serial
	client.fetch_mods(ids, func(ok: bool, mods: Array[Dictionary], error: String) -> void:
		if serial != _consent_serial:
			on_done.call(false, {}, "mod.io consent was withdrawn")
			return
		var out := {}
		if ok:
			for m: Dictionary in mods:
				out[int(m["id"])] = str(m["file_version"])
		print("[ModsView] a refused join asked mod.io for %d mods: %d answered%s" % [
			ids.size(), out.size(), "" if ok else " (%s)" % error])
		on_done.call(ok, out, error))


## Get what a refused join is missing. `wanted` is modio_id -> the HOST'S version;
## a mod whose file on mod.io is another version is left alone (the panel already
## says the host must update), one stating no version is fetched and the review
## shows what came. Each lands as any download does: waiting for its review,
## then OFF until switched on.
func fetch_for_session(wanted: Dictionary) -> void:
	if client == null or downloader == null or not has_consent() or wanted.is_empty():
		return
	var ids: Array[int] = []
	for id: Variant in wanted:
		ids.append(int(id))
	Activity.note("Asking mod.io for the host's %d mod%s…" % [
		ids.size(), "" if ids.size() == 1 else "s"], ActivityLog.Tone.BUSY, 0.0, SESSION_KEY)
	var serial := _consent_serial
	client.fetch_mods(ids, func(ok: bool, mods: Array[Dictionary], error: String) -> void:
		if serial != _consent_serial:
			Activity.clear_note(SESSION_KEY)
			return
		if not ok:
			Activity.note("Could not ask mod.io for the host's mods: %s" % error, ActivityLog.Tone.FAILED, ActivityLog.NOTE_FAIL_SECONDS, SESSION_KEY)
			return
		var started := 0
		for fresh: Dictionary in mods:
			var have := str(fresh["file_version"])
			var want := str(wanted.get(int(fresh["id"]), ""))
			if not have.is_empty() and have != want:
				print("[ModsView] host's %s is %s, mod.io has %s: not fetched" % [
					str(fresh["name"]), want, have])
				continue
			_download_fresh(_job_key(int(fresh["id"])), fresh)
			started += 1
		Activity.note("Getting %d of the host's mods — review them here to install" % started
			if started > 0 else "None of the host's versions are on mod.io", ActivityLog.Tone.BUSY if started > 0 else ActivityLog.Tone.FAILED, MenuToasts.DWELL_INFO if started > 0 else MenuToasts.DWELL_FAIL, SESSION_KEY))


# ── Update all ────────────────────────────────────────────────────────────────

## Every installed mod that came from mod.io, asked about in ONE request
## (ModioClient.fetch_mods), and each whose file mod.io has changed downloaded at
## once, as its tile's Update would. Each still waits for its own review. Mods
## with an update already staged, coming down or waiting are left out. It asked
## fetch_mod for each mod in turn once, which took a request's round trip per mod
## before the first download began.
func update_all() -> void:
	if client == null or downloader == null or _checking_updates:
		return
	var ids := modio_installed()
	if ids.is_empty():
		Activity.note("No mods from mod.io to update", ActivityLog.Tone.DONE, ActivityLog.NOTE_INFO_SECONDS, UPDATE_ALL_KEY)
		return
	_checking_updates = true
	_sync_update_all_btn()
	Activity.note("Checking %d mod%s for updates…" % [
		ids.size(), "" if ids.size() == 1 else "s"], ActivityLog.Tone.BUSY, 0.0, UPDATE_ALL_KEY)
	var serial := _consent_serial
	client.fetch_mods(ids, func(ok: bool, mods: Array[Dictionary], error: String) -> void:
		if serial != _consent_serial:
			Activity.clear_note(UPDATE_ALL_KEY)
			return
		_checking_updates = false
		_sync_update_all_btn()
		if not ok:
			Activity.note("Could not ask mod.io for updates: %s" % error, ActivityLog.Tone.FAILED, ActivityLog.NOTE_FAIL_SECONDS, UPDATE_ALL_KEY)
			return
		var found: Array[Dictionary] = []
		for fresh: Dictionary in mods:
			if browse_state(fresh, false, false, _manager()) == "update":
				found.append(fresh)
		_finish_update_all(found, ids.size() - mods.size()))


## The mod.io id of each installed mod an update could be fetched for now.
func modio_installed() -> Array[int]:
	var out: Array[int] = []
	var m := _manager()
	for rec: ModRecord in m.all_mods():
		var mid := int((m.source(rec.id) as Dictionary).get("modio_id", 0))
		# Being removed: updating it would install it again and undo the removal.
		if mid <= 0 or not rec.update_staged.is_empty() or rec.removal_staged:
			continue
		var key := _job_key(mid)
		if (downloader != null and downloader.is_queued(key)) or has_review(key):
			continue
		out.append(mid)
	return out


## `missing`: how many mod.io did not return (removed, or hidden from the game).
func _finish_update_all(found: Array[Dictionary], missing: int) -> void:
	for fresh: Dictionary in found:
		_download_fresh(_job_key(int(fresh["id"])), fresh)
	var tail := "" if missing == 0 else " (%d no longer on mod.io)" % missing
	if found.is_empty():
		Activity.note("Every mod from mod.io is up to date%s" % tail, ActivityLog.Tone.DONE if missing == 0 else ActivityLog.Tone.FAILED, MenuToasts.DWELL_INFO if missing == 0 else MenuToasts.DWELL_FAIL, UPDATE_ALL_KEY)
	else:
		Activity.note("Updating %d mod%s%s" % [found.size(),
			"" if found.size() == 1 else "s", tail], ActivityLog.Tone.BUSY, ActivityLog.NOTE_INFO_SECONDS, UPDATE_ALL_KEY)


func _sync_update_all_btn() -> void:
	if _update_all_btn == null:
		return
	_update_all_btn.disabled = _checking_updates
	_update_all_btn.text = "%s  %s" % [String.chr(MenuIcons.UPDATE),
		"Checking…" if _checking_updates else "Update all"]


func _enqueue(key: String, mod: Dictionary) -> void:
	if client != null and not has_consent():
		return
	downloader.enqueue(key, str(mod["name"]), str(mod["download_url"]),
		int(mod["file_size"]), str(mod["file_md5"]),
		{"modio_id": int(mod["id"]), "file_id": int(mod["file_id"]),
			"profile_url": str(mod["profile_url"])})


## Everything `mods` need, all the way down, asked of mod.io one mod at a time
## and gathered without repeats (ModCollectionPlan.with_needs). Only a mod mod.io
## says has dependencies is asked about. Used by a single download and a pack.
## callback(ok: bool, needs: Array[Dictionary], error: String)
func fetch_needs(mods: Array, callback: Callable) -> void:
	var asking := mods.filter(func(m: Dictionary) -> bool: return bool(m.get("dependencies", false)))
	var none: Array[Dictionary] = []
	var serial := _consent_serial
	_fetch_needs_from(asking, 0, none,
		func(ok: bool, needs: Array[Dictionary], error: String) -> void:
			# Withdrawn while mod.io was answering: whatever this was for is gone.
			if serial == _consent_serial:
				callback.call(ok, needs, error))


func _fetch_needs_from(mods: Array, i: int, so_far: Array[Dictionary], callback: Callable) -> void:
	if i >= mods.size():
		callback.call(true, so_far, "")
		return
	client.list_dependencies(int((mods[i] as Dictionary)["id"]),
		func(ok: bool, deps: Array[Dictionary], error: String) -> void:
			if not ok:
				callback.call(false, so_far, error)
				return
			_fetch_needs_from(mods, i + 1, ModCollectionPlan.with_needs(so_far, deps), callback))


## Download `mod` and every one of `needs` that is not here at mod.io's file.
## Those it brings in are answered for in its review rather than one by one.
func _fetch_with_needs(key: String, mod: Dictionary, needs: Array) -> void:
	var plan := ModCollectionPlan.plan_install(needs, SpawnMenuModsPacksPage.installed_files())
	var entry := {"deps": {}, "done": [], "staged": [], "adopted": [],
		"skip": (plan["skip"] as Array).duplicate(true),
		"have": (plan["have"] as Array).duplicate(true)}
	for dep: Dictionary in (plan["fetch"] as Array):
		var dkey := _job_key(int(dep["id"]))
		if dkey == key:
			continue
		if _packs_page.owns(dkey):
			# On its way in a pack, which answers for it.
			(entry["skip"] as Array).append({"name": str(dep["name"]),
				"why": "it is being installed with a pack; install that too"})
			continue
		(entry["deps"] as Dictionary)[dkey] = dep
		var needers: Array = _needed_for.get(dkey, [])
		if not needers.has(key):
			needers.append(key)
		_needed_for[dkey] = needers
		if has_review(dkey):
			# Fetched already, on its own, and waiting: this review answers for it.
			(entry["done"] as Array).append(dkey)
			(entry["staged"] as Array).append(dkey)
			(entry["adopted"] as Array).append(dkey)
		elif downloader.is_queued(dkey):
			(entry["adopted"] as Array).append(dkey)
		else:
			_enqueue(dkey, dep)
	_with_needs[key] = entry
	_enqueue(key, mod)
	if int(_open_mod.get("id", 0)) == int(mod["id"]):
		_fill_browse_detail()


## One of the downloads mods brought with them ended; `staged` when it was fetched
## and vetted and now waits in their reviews. EVERY mod that needs it is told: it
## used to be recorded against the last one only, and the first then waited on it
## for ever ("Downloading what it needs…").
func _need_done(dkey: String, staged: bool, error: String) -> void:
	# A copy: installing an owner here drops it from this very list.
	for needer: Variant in (_needed_for.get(dkey, []) as Array).duplicate():
		var key := str(needer)
		var entry: Dictionary = _with_needs.get(key, {})
		if entry.is_empty() or (entry["done"] as Array).has(dkey):
			continue
		(entry["done"] as Array).append(dkey)
		if staged:
			(entry["staged"] as Array).append(dkey)
		else:
			(entry["skip"] as Array).append({"name": str(((entry["deps"] as Dictionary)[dkey] as Dictionary)["name"]),
				"why": error if not error.is_empty() else "the download was cancelled"})
		if auto_installs() and has_review(key) and _needs_waiting(key) == 0 \
				and not _packs_page.owns(key) and not _needed_for.has(key):
			_auto_install(key)
		elif _open_review == key:
			_fill_single_review()
	_sync_install_all_btn()


## How many of what `key` brought with it are still coming down.
func _needs_waiting(key: String) -> int:
	var entry: Dictionary = _with_needs.get(key, {})
	if entry.is_empty():
		return 0
	return (entry["deps"] as Dictionary).size() - (entry["done"] as Array).size()


## Forget what `key` brought with it. What is still coming down is cancelled, and
## with `discard` what came down and waits is thrown away -- all but what was
## already on its way on its own, and what another mod still needs.
func _drop_needs(key: String, discard: bool) -> void:
	var entry: Dictionary = _with_needs.get(key, {})
	_with_needs.erase(key)
	for dkey: String in (entry.get("deps", {}) as Dictionary):
		var needers: Array = _needed_for.get(dkey, [])
		needers.erase(key)
		if not needers.is_empty():
			continue
		_needed_for.erase(dkey)
		if (entry["adopted"] as Array).has(dkey):
			continue
		if not (entry["done"] as Array).has(dkey):
			if downloader.is_queued(dkey):
				_quiet_cancel[dkey] = true
				downloader.cancel(dkey)
		elif discard and (entry["staged"] as Array).has(dkey):
			discard_review(dkey)


## A download waiting behind another (Update all, a mod's needs) is on the
## Activity page from the moment it is asked for, as a core's is, not only once
## its turn comes. A pack's members are the pack's one job, as below.
func _on_job_queued(key: String, label: String) -> void:
	if _packs_page.owns(key):
		return
	Activity.queue(_toast_key(key), "download", label, {"group": "mods", "detail": "Waiting",
		"cancel": Callable(downloader, "cancel").bind(key)})
	_refresh_tile(key)


func _on_job_started(key: String, label: String, _job_total: int) -> void:
	# A new run of it: whatever quiet cancel was meant for the last one is spent.
	_quiet_cancel.erase(key)
	_refresh_tile(key)
	_last_pct.erase(key)
	# A pack's members are one job, the pack's (ModsPacksPage); any other
	# download is its own.
	if not _packs_page.owns(key):
		Activity.begin(_toast_key(key), "download", label, {"group": "mods", "detail": "Downloading",
			"progress": 0.0, "cancel": Callable(downloader, "cancel").bind(key)})
	_refresh_open_mod(key)
	_packs_page.on_job_started(key)


func _on_job_progress(key: String, received: int, total: int) -> void:
	if total <= 0:
		return
	var pct := clampi(int(100.0 * float(received) / float(total)), 0, 100)
	if int(_last_pct.get(key, -1)) == pct:
		return
	_last_pct[key] = pct
	Activity.update(_toast_key(key), float(pct) / 100.0,
		"Downloading · %s of %s" % [ByteSize.human(received), ByteSize.human(total)], "%d%%" % pct)
	_say_download_pct(key, pct)


## The page of the mod that is open says how far its download is, as its tile does.
var _open_state_lbl: Label = null
var _open_progress: ProgressBar = null


## How far a download has got, on its tile and on its page if that is the one
## open: the label alone is written, at each new percent. Building the tile
## again for it would be a hundred tiles a download.
func _say_download_pct(key: String, pct: int) -> void:
	var words := "Downloading %d%%" % pct
	var tile := _browse_tiles.tile(key) if _browse_tiles != null else null
	if tile != null:
		set_tile_badge(tile, words)
		set_tile_progress(tile, float(pct))
	if not _open_mod.is_empty() and _job_key(int(_open_mod["id"])) == key and is_instance_valid(_open_state_lbl):
		_open_state_lbl.text = words
		if is_instance_valid(_open_progress):
			_open_progress.visible = true
			_open_progress.value = float(pct)


func _on_job_retrying(key: String, attempt: int, max_attempts: int, reason: String) -> void:
	Activity.update(_toast_key(key), float(Activity.job(_toast_key(key)).get("progress", -1.0)),
		"Retry %d of %d" % [attempt, max_attempts])
	Activity.note("%s. Trying again (%d of %d)." % [reason, attempt, max_attempts], ActivityLog.Tone.WARN)


func _on_job_cancelled(key: String) -> void:
	Activity.cancelled(_toast_key(key))
	_refresh_tile(key)
	if _quiet_cancel.has(key):
		_quiet_cancel.erase(key)
		Activity.clear_note(_toast_key(key))
		return
	if _packs_page.owns(key):
		Activity.clear_note(_toast_key(key))
		_packs_page.on_job_done(key, false, "")
		return
	if _needed_for.has(key):
		Activity.clear_note(_toast_key(key))
		_need_done(key, false, "")
		# A dependency can need mods of its own: they go with it, or they are left
		# parked under an owner that is gone, unanswerable, holding off a restart.
		_drop_needs(key, true)
		_packs_page.drop_tags_for(key)
		return
	# What it was bringing with it goes with it.
	_drop_needs(key, true)
	Activity.note("Download cancelled", ActivityLog.Tone.FAILED, ActivityLog.NOTE_INFO_SECONDS, _toast_key(key))
	_refresh_open_mod(key)


func _on_job_finished(key: String, ok: bool, error: String, result: Dictionary) -> void:
	if client != null and not has_consent():
		# It finished after consent was withdrawn: nothing of it is kept, or it
		# would wait for an answer behind the terms gate and hold off a restart.
		if has_review(key):
			reviews.discard(key)
		Activity.clear_note(_toast_key(key))
		Activity.cancelled(_toast_key(key))
		_refresh_tile(key)
		return
	if _quiet_cancel.has(key):
		# Cancelled because nothing needs it any more, but the transfer had already
		# ended (cancel only stops one still running): what landed is not wanted.
		_quiet_cancel.erase(key)
		if has_review(key):
			reviews.discard(key)
		Activity.clear_note(_toast_key(key))
		Activity.cancelled(_toast_key(key))
		_refresh_tile(key)
		return
	var waiting := ok and bool(result.get("review", false))
	# One about to be installed below is drawn once, as what it then is.
	if not (waiting and auto_installs()) or _packs_page.owns(key) or _needed_for.has(key) \
			or _needs_waiting(key) > 0:
		_refresh_tile(key)
	_sync_install_all_btn.call_deferred()
	if not ok:
		Activity.fail(_toast_key(key), error)
	else:
		Activity.done(_toast_key(key), "downloaded, waiting for your answer" if waiting else "downloaded")
	# A pack's members are answered for together, by the pack, and what a mod
	# needs by that mod's review.
	if _packs_page.owns(key):
		Activity.clear_note(_toast_key(key))
		_packs_page.on_job_done(key, waiting, error)
		return
	if _needed_for.has(key):
		Activity.clear_note(_toast_key(key))
		_need_done(key, waiting, error)
		if not waiting:
			_drop_needs(key, true)
			_packs_page.drop_tags_for(key)
		return
	if not waiting:
		_drop_needs(key, true)
		_packs_page.drop_tags_for(key)
	if not ok:
		# The loader's own sentence when it refused the pack, the transfer's
		# otherwise. Either way the player learns why nothing was installed.
		Activity.note("Not installed: %s" % error, ActivityLog.Tone.FAILED, ActivityLog.NOTE_FAIL_SECONDS, _toast_key(key))
	elif waiting and auto_installs():
		if _needs_waiting(key) == 0:
			_auto_install(key)
			return
		# _need_done installs it when the last of what it needs lands.
		Activity.note("Downloaded — installing once what it needs is here", ActivityLog.Tone.BUSY, ActivityLog.NOTE_INFO_SECONDS, _toast_key(key))
	elif waiting:
		Activity.note("Downloaded — review it to install", ActivityLog.Tone.DONE, ActivityLog.NOTE_FAIL_SECONDS, _toast_key(key))
		# Straight to the question when the player is looking at this very mod.
		if not _open_mod.is_empty() and _job_key(int(_open_mod["id"])) == key \
				and _browse_detail.visible:
			_open_single_review(key)
			return
	_refresh_open_mod(key)


# ── Review: the one question before a download is installed ───────────────────

# The parking itself is ModReviews.stage, the downloader's install hook.

func has_review(key: String) -> bool:
	return reviews.has(key)


func review(key: String) -> Dictionary:
	return reviews.parked(key)


func finish_review(key: String, source: Dictionary, enable: bool) -> Dictionary:
	var parked := reviews.parked(key)
	var id := (parked["manifest"] as ModManifest).id if not parked.is_empty() else ""
	var new := not id.is_empty() and _manager().mod(id) == null
	var out := reviews.finish(key, source, enable)
	if bool(out.get("ok", false)) and not id.is_empty():
		# A NEW mod that landed off is offered to the apply bar; an update keeps
		# whatever the player chose for it.
		if new and not _manager().is_enabled(id) and not _just_installed.has(id):
			_just_installed.append(id)
		_packs_page.tag_pending()
	_sync_install_all_btn()
	# Held (an install and what it needs, a pack, Install all), the loader says so
	# once at the end, and the bar is drawn on that.
	if not _manager().is_holding():
		_fill_banner()
	return out


func discard_review(key: String) -> void:
	reviews.discard(key)
	_packs_page.drop_tags_for(key)
	_refresh_tile(key)
	_sync_install_all_btn()


## name -> the shipped paths each installed mod replaces, for spotting two mods
## that want the same file.
static func installed_claims() -> Dictionary:
	var out := {}
	for rec: ModRecord in Mods.all_mods():
		if rec.status != Mods.Status.REFUSED and not rec.removal_staged:
			var claims := Array(rec.manifest.shadowing_claims())
			if not claims.is_empty():
				out[rec.manifest.name] = claims
	return out


func _open_single_review(key: String) -> void:
	if not reviews.has(key):
		return
	_open_review = key
	_fill_single_review()
	_show_browse(_browse_review)
	_pages[BROWSE_TAB].scroll_vertical = 0


func _close_single_review() -> void:
	_open_review = ""
	if _open_mod.is_empty():
		_show_browse(_browse_list)
		if _fetched:
			_rebuild_grid()
	else:
		_fill_browse_detail()
		_show_browse(_browse_detail)


func _fill_single_review() -> void:
	_clear(_browse_review)
	var key := _open_review
	if not reviews.has(key):
		return
	var parked: Dictionary = reviews.parked(key)
	var manifest: ModManifest = parked["manifest"]
	var old: ModRecord = _manager().mod(manifest.id)

	var back := _narrow(MenuStyle.row_button("←  Decide later", 20, 240, 52, false))
	back.pressed.connect(_close_single_review)
	_browse_review.add_child(back)
	var title := MenuStyle.label("Install %s %s?" % [manifest.name, manifest.version],
		26, MenuStyle.COLOR_TITLE)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_browse_review.add_child(title)
	var by := manifest.author if not manifest.author.is_empty() else "unknown author"
	_browse_review.add_child(MenuStyle.label("%s — %s" % [manifest.id, by], 15, MenuStyle.COLOR_DESC))
	_browse_review.add_child(MenuStyle.hint(TRUST_WARNING))
	if old != null:
		_browse_review.add_child(MenuStyle.label(
			"Replaces the %s you have." % old.manifest.version
			+ (" It is running, so the new one takes over at the next restart." if old.mounted else ""),
			16, MenuStyle.COLOR_LICENSE))

	# What it writes outside its own folder. The shadowing list is the one that
	# matters: those replace files the game ships.
	for path: String in manifest.shadowing_claims():
		_browse_review.add_child(MenuStyle.label("    Replaces " + path, 15, MenuStyle.COLOR_BTN_UPD))
	for path: String in manifest.adding_claims():
		_browse_review.add_child(MenuStyle.hint("    Adds file " + path))
	var claims := installed_claims()
	claims[manifest.name] = Array(manifest.shadowing_claims())

	# What it needs, and what becomes of each: installed with it, here already,
	# still coming down, or not to be had -- in which case it will not run.
	var needs: Dictionary = _with_needs.get(key, {})
	if not needs.is_empty():
		_browse_review.add_child(MenuStyle.label("It needs:", 18, MenuStyle.COLOR_LICENSE))
		for dkey: String in (needs["deps"] as Dictionary):
			var dep: Dictionary = (needs["deps"] as Dictionary)[dkey]
			if (needs["staged"] as Array).has(dkey) and has_review(dkey):
				var dm: ModManifest = review(dkey)["manifest"]
				claims[dm.name] = Array(dm.shadowing_claims())
				_browse_review.add_child(MenuStyle.label("    %s %s, installed with it" % [dm.name, dm.version],
					16, MenuStyle.COLOR_LICENSE))
				for path: String in dm.shadowing_claims():
					_browse_review.add_child(MenuStyle.label("        Replaces " + path, 15, MenuStyle.COLOR_BTN_UPD))
			elif not (needs["done"] as Array).has(dkey):
				_browse_review.add_child(MenuStyle.hint("    %s, downloading…" % str(dep["name"])))
		for dep: Dictionary in (needs["have"] as Array):
			_browse_review.add_child(MenuStyle.hint("    %s, installed already" % str(dep["name"])))
		for entry: Dictionary in (needs["skip"] as Array):
			_browse_review.add_child(MenuStyle.label("    %s cannot be installed: %s. It will not run without it." % [
				str(entry["name"]), str(entry["why"])], 15, MenuStyle.COLOR_BTN_UPD))
	for line: String in ModCollectionPlan.conflicts(claims):
		_browse_review.add_child(MenuStyle.label("! " + line, 16, MenuStyle.COLOR_BTN_UPD))

	_browse_review.add_child(HSeparator.new())
	# An update keeps whatever the player already chose for this mod.
	var enable: VRToggle = null
	if not _manager().is_enabled(manifest.id):
		enable = MenuStyle.switch_row(_browse_review, "Enable", false)
	var actions := MenuStyle.hbox(10)
	_browse_review.add_child(actions)
	var waiting := _needs_waiting(key)
	var install := MenuStyle.row_button("Install" if waiting == 0
		else "Downloading what it needs…", 20, 220 if waiting == 0 else 360, 56, false)
	install.disabled = waiting > 0
	install.theme_type_variation = &"PrimaryButton"
	install.pressed.connect(func() -> void:
		_report_install(key, _install_reviewed(key, enable != null and enable.button_pressed))
		_close_single_review())
	actions.add_child(install)
	var discard := MenuStyle.row_button("Discard", 20, 200, 56, false)
	discard.pressed.connect(func() -> void:
		_drop_needs(key, true)
		discard_review(key)
		Activity.note("Download discarded", ActivityLog.Tone.FAILED, ActivityLog.NOTE_INFO_SECONDS, _toast_key(key))
		_close_single_review())
	actions.add_child(discard)


func _refresh_open_mod(key: String) -> void:
	if _open_mod.is_empty() or _job_key(int(_open_mod["id"])) != key:
		return
	if page_showing(BROWSE_TAB):
		_fill_browse_detail()
	else:
		_stale_pages[BROWSE_TAB] = true


# ── Installed ─────────────────────────────────────────────────────────────────

func _build_installed(vbox: VBoxContainer) -> void:
	_installed_banner = MenuStyle.vbox(8)
	_installed_banner.visible = false
	vbox.add_child(_installed_banner)
	_installed_list = MenuStyle.vbox(10)
	vbox.add_child(_installed_list)

	# Built once, above the part that is redrawn: a search box rebuilt on every
	# keystroke would drop the caret each time.
	var bar := HFlowContainer.new()
	bar.name = "InstalledBar"
	bar.add_theme_constant_override("h_separation", 10)
	bar.add_theme_constant_override("v_separation", 8)
	_installed_list.add_child(bar)
	_installed_search = LineEdit.new()
	_installed_search.placeholder_text = "Search installed mods"
	_installed_search.clear_button_enabled = true
	_installed_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_installed_search.custom_minimum_size = Vector2(260, 52)
	_installed_search.add_theme_font_size_override("font_size", 20)
	_installed_search.text_changed.connect(func(_t: String) -> void: _fill_installed_body())
	bar.add_child(_installed_search)
	var show_row := _chip_row("Show")
	_installed_list.add_child(show_row)
	for pair: Array in INSTALLED_SHOWS:
		var id := str(pair[0])
		var chip := _filter_chip(str(pair[1]), func() -> void:
			_installed_show = id
			print("[ModsView] installed show: %s" % id)
			_fill_installed_body())
		chip.name = "InstalledShow_" + id
		_installed_chips[id] = chip
		show_row.add_child(chip)
	show_row.add_child(compact_chip())
	_group_chip = _filter_chip("Group by pack", func() -> void: set_group_packs(not group_packs))
	_group_chip.name = "GroupChip"
	_group_chip.tooltip_text = "List each pack with the mods it carries under it"
	_group_chip.set_pressed_no_signal(group_packs)
	show_row.add_child(_group_chip)
	_installed_body = MenuStyle.vbox(10)
	_installed_list.add_child(_installed_body)
	# Its parts are made once and redrawn each by itself, so that a change to one
	# mod touches that mod's row and not fifty.
	_installed_head = MenuStyle.vbox(10)
	_installed_body.add_child(_installed_head)
	var pack_box := MenuStyle.vbox(10)
	pack_box.name = "Packs"
	_installed_body.add_child(pack_box)
	_pack_rows = ModTileKeeper.new(pack_box, _pages[INSTALLED_TAB])
	_singles_lbl = MenuStyle.label("", 18, MenuStyle.COLOR_TITLE)
	_installed_body.add_child(_singles_lbl)
	_singles_grid = make_grid()
	_installed_body.add_child(_singles_grid)
	_single_tiles = ModTileKeeper.new(_singles_grid, _pages[INSTALLED_TAB])
	_installed_rest = MenuStyle.vbox(10)
	_installed_body.add_child(_installed_rest)
	_installed_body.add_child(HSeparator.new())
	_installed_body.add_child(MenuStyle.hint(
		"A mod runs with the app's full access to your ROMs, saves and network, "
		+ "so nothing loads until you enable it. Mods from mod.io have been "
		+ "through its scan; a file you copy in yourself has been through nothing."))
	_installed_body.add_child(MenuStyle.hint("Folder: " + RomLibrary.default_mods_root()))

	_installed_detail = MenuStyle.vbox(8)
	_installed_detail.visible = false
	vbox.add_child(_installed_detail)


func _on_mods_changed() -> void:
	for tab: int in [BROWSE_TAB, PACKS_TAB, INSTALLED_TAB]:
		_stale_pages[tab] = true
		_stale_bars[tab] = true
	_draw_stale()


## A pack dropped into the folder since boot shows up when the page does. The
## rescan announces what it found (mods_changed), which repaints the page; when
## it finds nothing the page is repainted here.
func _rescan_installed() -> void:
	if Mods.rescan() == 0:
		refresh_installed()


func refresh_installed() -> void:
	if _installed_list == null:
		return
	_fill_banner()
	if not page_showing(INSTALLED_TAB):
		_stale_pages[INSTALLED_TAB] = true
		return
	_stale_pages.erase(INSTALLED_TAB)
	if not _open_installed.is_empty() and Mods.mod(_open_installed) == null:
		_open_installed = ""
	_installed_list.visible = _open_installed.is_empty()
	_installed_detail.visible = not _open_installed.is_empty()
	if not _open_installed.is_empty():
		_fill_installed_detail()
		return

	_fill_installed_body()


## Whether an installed mod is one of what the Installed page is showing now.
func installed_matches(rec: ModRecord, show: String, search: String) -> bool:
	var q := search.strip_edges().to_lower()
	if not q.is_empty() and not rec.manifest.name.to_lower().contains(q) \
			and not rec.manifest.author.to_lower().contains(q) and not rec.id.to_lower().contains(q):
		return false
	match show:
		"on":       return _manager().is_enabled(rec.id)
		"off":      return not _manager().is_enabled(rec.id)
		"updates":  return not update_for(rec).is_empty() or not rec.update_staged.is_empty()
		"problems": return has_problem(rec)
	return true


## installed_matches, and a pack also when the search names a mod it carries:
## looking for "DualShock" finds the pack it came in.
func installed_shows(rec: ModRecord, show: String, search: String) -> bool:
	if installed_matches(rec, show, search):
		return true
	return not member_hits(rec, search).is_empty() and installed_matches(rec, show, "")


## The ids of the mods pack `rec` carries whose name or id `search` names.
func member_hits(rec: ModRecord, search: String) -> PackedStringArray:
	var out := PackedStringArray()
	var q := search.strip_edges().to_lower()
	if q.is_empty() or not rec.manifest.is_pack():
		return out
	for id: String in rec.manifest.members:
		var used: ModRecord = _manager().mod(id)
		if id.to_lower().contains(q) or (used != null and used.manifest.name.to_lower().contains(q)):
			out.append(id)
	return out


## Installed as one grid, or with each pack's mods under it.
func set_group_packs(on: bool, remember: bool = true) -> void:
	if on == group_packs:
		return
	group_packs = on
	print("[ModsView] installed: %s" % ("grouped by pack" if on else "one list"))
	if remember:
		AppPrefs.set_mods_view("mods_group_packs", on)
	if _group_chip != null:
		_group_chip.set_pressed_no_signal(on)
	_fill_installed_body()


## One pack on the grouped Installed page: its row (always a row, the page's
## whole width, with the pack's switch) and, opened, the mods it carries. A
## search that names one of them opens it and lists only those.
func _pack_group(rec: ModRecord, search: String) -> VBoxContainer:
	var group := _pack_shell(rec.id)
	_fill_pack_group(group, rec, search)
	return group


## A pack's row as the keeper wants it: everything _fill_pack_group draws.
func _pack_want(rec: ModRecord, search: String) -> Dictionary:
	var hits := member_hits(rec, search)
	var open := _open_groups.has(rec.id) or not hits.is_empty()
	var members: Array = []
	if open:
		for member: String in rec.manifest.members:
			var used: ModRecord = _manager().mod(member)
			members.append([member, "" if used == null else used.manifest.name, _member_said(rec, member)])
	return ModTileKeeper.want(rec.id, [_installed_sig(rec), open, hits, members],
		_pack_shell.bind(rec.id), _fill_pack_group.bind(rec, search))


## Everything the row or tile of an installed mod says about it.
func _installed_sig(rec: ModRecord) -> Array:
	return [rec.get_instance_id(), rec.manifest.name, rec.manifest.version, rec.manifest.author,
		_manager().is_enabled(rec.id), rec.status, rec.removal_staged, rec.update_staged,
		installed_status_text(rec), update_for(rec).is_empty(), compact]


func _pack_shell(id: String) -> VBoxContainer:
	var group := MenuStyle.vbox(4)
	group.name = "Group_" + id.replace(".", "_")
	group.custom_minimum_size = Vector2(0, ROW_H)
	return group


func _fill_pack_group(group: VBoxContainer, rec: ModRecord, search: String) -> void:
	var id := rec.id
	var hits := member_hits(rec, search)
	var open := _open_groups.has(id) or not hits.is_empty()
	var members: Array = Array(rec.manifest.members)
	var count := members.size()

	var acts := MenuStyle.hbox(10)
	var fold := MenuStyle.row_button("%d mods  %s" % [count, String.chr(MenuIcons.EXPAND)], 16, 130,
		TILE_BTN_H, false)
	fold.name = "FoldButton"
	fold.theme_type_variation = &"QuietButton"
	fold.add_theme_font_override("font", MenuIcons.symbols())
	fold.toggle_mode = true
	fold.set_pressed_no_signal(open)
	fold.tooltip_text = "Hide its mods" if open else "Show the mods it carries"
	fold.pressed.connect(func() -> void:
		if _open_groups.has(id):
			_open_groups.erase(id)
		else:
			_open_groups[id] = true
		_fill_installed_body())
	acts.add_child(fold)
	var sw := _tile_switch(rec)
	if sw != null:
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		acts.add_child(sw)
	var by := rec.manifest.author if not rec.manifest.author.is_empty() else rec.id
	var sub := by if rec.manifest.version.is_empty() else "Version %s  ·  %s" % [rec.manifest.version, by]
	var newer := update_for(rec)
	var row := _make_row(rec.manifest.name, sub, "" if newer.is_empty() else "Update available",
		MenuStyle.COLOR_WARN, acts, installed_status_text(rec), _status_color(rec.status))
	row.name = "PackRow"
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mod_art(row, rec)
	row.pressed.connect(func() -> void: _open_installed_detail(id))
	group.add_child(row)
	if not open:
		return

	var inset := MarginContainer.new()
	inset.add_theme_constant_override("margin_left", 28)
	inset.add_theme_constant_override("margin_bottom", 6)
	group.add_child(inset)
	var flow := HFlowContainer.new()
	flow.name = "Members"
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 6)
	inset.add_child(flow)
	for member: String in members:
		if not hits.is_empty() and not hits.has(member):
			continue
		var used: ModRecord = _manager().mod(member)
		var chip := ChipBar.plain_chip(member if used == null else used.manifest.name, null, true)
		chip.toggle_mode = false
		# Only what is NOT simply running with its pack is said: forty "Loaded"s
		# say nothing.
		var line := str(_member_said(rec, member)[0]).strip_edges().trim_prefix("• ")
		chip.tooltip_text = line
		if used == null or used.pack != id or used.status == Mods.Status.FAILED \
				or used.status == Mods.Status.REFUSED:
			chip.add_theme_color_override("font_color", MenuStyle.COLOR_WARN)
		chip.pressed.connect(func() -> void: _open_installed_detail(id))
		flow.add_child(chip)


## A mod that is not doing what its switch says: refused, failed, held back by a
## mod it needs, or a pack some of whose parts did not load.
static func has_problem(rec: ModRecord) -> bool:
	if rec.status == Mods.Status.FAILED or rec.status == Mods.Status.REFUSED \
			or rec.blocked_by_dependency:
		return true
	if rec.status == Mods.Status.LOADED and rec.manifest.is_pack():
		for member: ModRecord in Mods.members_of(rec.id):
			if member.status == Mods.Status.FAILED or member.status == Mods.Status.REFUSED:
				return true
	return false


## The list under the Installed page's search box and chips, as they stand.
func _fill_installed_body() -> void:
	if _installed_body == null:
		return
	var mods: Array = _manager().all_mods()
	var unreadable: Array = _manager().unreadable()
	var bar := _installed_list.get_node_or_null("InstalledBar") as Control
	var has_any := not mods.is_empty()
	if bar != null:
		bar.visible = has_any
		(_installed_chips["all"] as Control).get_parent().visible = has_any
	# Counted over every mod, not the ones in view: a chip says what pressing it
	# would show.
	var counts := {}
	for pair: Array in INSTALLED_SHOWS:
		counts[pair[0]] = 0
	for rec: ModRecord in mods:
		for pair: Array in INSTALLED_SHOWS:
			if installed_matches(rec, str(pair[0]), ""):
				counts[pair[0]] = int(counts[pair[0]]) + 1
	for pair: Array in INSTALLED_SHOWS:
		var chip := _installed_chips[pair[0]] as Button
		var n := int(counts[pair[0]])
		chip.text = str(pair[1]) if n == 0 and pair[0] != "all" else "%s (%d)" % [str(pair[1]), n]
		chip.set_pressed_no_signal(pair[0] == _installed_show)

	var search := _installed_search.text
	var packs: Array[Dictionary] = []
	var singles: Array[Dictionary] = []
	_listed_packs.clear()
	for rec: ModRecord in mods:
		if not installed_shows(rec, _installed_show, search):
			continue
		if group_packs and rec.manifest.is_pack() and not rec.manifest.members.is_empty():
			packs.append(_pack_want(rec, search))
			_listed_packs.append(rec.id)
		else:
			singles.append(ModTileKeeper.want(rec.id, _installed_sig(rec), _tile_shell,
				_fill_installed_tile.bind(rec)))
	_fill_installed_head(mods.is_empty() and unreadable.is_empty())
	var remade := _pack_rows.lay(packs)
	_singles_lbl.text = "Single mods (%d)" % singles.size()
	_singles_lbl.visible = not packs.is_empty() and not singles.is_empty()
	remade += _single_tiles.lay(singles)
	_singles_grid.visible = not singles.is_empty()
	(_pack_rows.box() as Control).visible = not packs.is_empty()
	_fill_installed_rest(packs.is_empty() and singles.is_empty() and not mods.is_empty(), unreadable)
	if remade > 0:
		print("[ModsView] installed: %d of %d rows remade" % [remade, packs.size() + singles.size()])


## What stands over the installed mods: that there are none, two that replace the
## same file, Enable all, and the packs' heading. Drawn again only when it says
## something else.
func _fill_installed_head(nothing: bool) -> void:
	# Two mods replacing the same shipped file: only one of them wins, and
	# which is not something either tile can say.
	var clashes := ModCollectionPlan.conflicts(installed_claims())
	var off: Array = _manager().switchable_off()
	var all_open := _listed_packs.all(func(id: String) -> bool: return _open_groups.has(id))
	var sig := hash([nothing, clashes, off.size(), _listed_packs.size(), all_open])
	if sig == _head_sig:
		return
	_head_sig = sig
	_clear(_installed_head)
	if nothing:
		_installed_head.add_child(MenuStyle.hint(
			"No mods installed. Get one from the Browse tab, or drop a .zip or "
			+ ".pck in the folder below."))
	for line: String in clashes:
		var clash := MenuStyle.label("! " + line, 16, MenuStyle.COLOR_WARN)
		clash.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_installed_head.add_child(clash)
	# Every mod that is off and could run, switched on at once. The banner
	# then offers to apply them, as it does after one switch.
	if not off.is_empty():
		var enable_all := MenuStyle.row_button("Enable all (%d)" % off.size(), 20, 260, 56, false)
		enable_all.name = "EnableAllButton"
		enable_all.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		enable_all.pressed.connect(func() -> void:
			_manager().enable_all()
			refresh_installed())
		_installed_head.add_child(enable_all)
	if not _listed_packs.is_empty():
		var head := MenuStyle.hbox(10)
		_installed_head.add_child(head)
		var title := MenuStyle.label("Packs (%d)" % _listed_packs.size(), 18, MenuStyle.COLOR_TITLE)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(title)
		var fold := MenuStyle.row_button("Collapse all" if all_open else "Expand all", 16, 150, 42, false)
		fold.name = "FoldAllButton"
		fold.theme_type_variation = &"QuietButton"
		fold.pressed.connect(func() -> void:
			for id: String in _listed_packs:
				if all_open:
					_open_groups.erase(id)
				else:
					_open_groups[id] = true
			_fill_installed_body())
		head.add_child(fold)
	_installed_head.visible = _installed_head.get_child_count() > 0


## What stands under them: that nothing matched, and the files that are no mod.
func _fill_installed_rest(no_match: bool, unreadable: Array) -> void:
	var said := ""
	if no_match:
		said = "Every installed mod is up to date." \
			if _installed_show == "updates" and _installed_search.text.strip_edges().is_empty() \
			else "No installed mod matches that."
	var sig := hash([said, unreadable])
	if sig == _rest_sig:
		return
	_rest_sig = sig
	_clear(_installed_rest)
	if not said.is_empty():
		_installed_rest.add_child(MenuStyle.hint(said))
	for u: Dictionary in unreadable:
		_build_unreadable_card(_installed_rest, u)
	_installed_rest.visible = _installed_rest.get_child_count() > 0


## The changes that have not taken effect, and ONE button for all of them.
##
## New mods that can be mounted now (ModManager.apply_plan's `live`) are loaded
## into this room, which is rebuilt behind the loading curtain with everything in
## it carried across. Anything a running pack stands in the way of -- switching
## one off, updating or removing it, or a mod that replaces a shipped file --
## takes a restart, which the app does itself; that button applies the lot.
##
## Each page has the bar. Only the one showing is drawn; another catches up when
## it is shown (_draw_stale).
func _fill_banner() -> void:
	var bars := {BROWSE_TAB: _browse_banner, PACKS_TAB: _packs_banner, INSTALLED_TAB: _installed_banner}
	var showing: Array[int] = []
	for tab: int in bars:
		if page_showing(tab):
			showing.append(tab)
			_stale_bars.erase(tab)
		else:
			_stale_bars[tab] = true
	if showing.is_empty():
		return
	var cost := MenuFrameCosts.begin()
	var off := switched_off_new()
	var plan: Dictionary = _manager().apply_plan() if bar_plan_override.is_empty() else bar_plan_override
	for tab: int in showing:
		_fill_banner_into(bars[tab], off, plan)
	MenuFrameCosts.end("mods bar", cost)


## Mods installed from the browser this session that are still off and could be
## switched on. One the player has switched on since is dropped for good.
func switched_off_new() -> Array[String]:
	var m := _manager()
	var off: Array = m.switchable_off()
	var keep: Array[String] = []
	var out: Array[String] = []
	for id: String in _just_installed:
		if m.mod(id) == null or m.is_enabled(id):
			continue
		keep.append(id)
		if off.has(id):
			out.append(id)
	_just_installed = keep
	return out


## What the apply bar says to do next, for the toast after an install: "" when
## nothing waits. Read off the same plan the bar is drawn from, so the two agree.
func next_step(many: bool = false) -> String:
	var it := "them" if many else "it"
	if not switched_off_new().is_empty():
		return "enable and apply %s from the bar above" % it
	var plan: Dictionary = _manager().apply_plan()
	if not str(plan["blocked"]).is_empty():
		return "see the bar above"
	if bool(plan["restart"]):
		return "restart to finish from the bar above"
	if _plan_is_live(plan):
		return "apply %s from the bar above" % it
	return ""


func _fill_banner_into(box: VBoxContainer, off: Array[String], plan: Dictionary) -> void:
	if box == null:
		return
	_clear(box)
	var m := _manager()
	var restart := bool(plan["restart"])
	box.visible = not off.is_empty() or restart or _plan_is_live(plan)
	if not box.visible:
		_bar_full = false
		return
	if not off.is_empty():
		# A download lands OFF, and an off mod is not in the plan: without this the
		# player had to find each one under Installed and switch it on before
		# there was anything to apply.
		var names := off.map(func(id: String) -> String: return str(m.mod(id).manifest.name))
		var one := off.size() == 1
		var head := MenuStyle.label("%s %s installed and switched off. Enable %s to load %s into this room." % [
			name_list(names, 0 if _bar_full else BAR_NAMES), "is" if one else "are",
			"it" if one else "them", "it" if one else "them"], 18, MenuStyle.COLOR_RECOMMENDED)
		head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(head)
		var row := MenuStyle.hbox(10)
		box.add_child(row)
		var go := MenuStyle.row_button("Enable and apply now", 20, 300, 56, false)
		go.name = "EnableApplyButton"
		go.theme_type_variation = &"PrimaryButton"
		go.pressed.connect(func() -> void: _enable_and_apply(off))
		row.add_child(go)
		var later := MenuStyle.row_button("Leave off", 20, 200, 56, false)
		later.pressed.connect(func() -> void:
			_just_installed.clear()
			_fill_banner())
		row.add_child(later)
		_add_show_all(row, names.size())
		box.add_child(HSeparator.new())
		return
	var text := "Some of your changes need RetroXR to restart."
	if not restart:
		# Short by default: a pack is named once, not part by part, and a long
		# list stops at BAR_NAMES. Forty names here pushed the page off the panel.
		text = "%s. The room reloads with everything where it was." \
			% live_summary(plan, 0 if _bar_full else BAR_NAMES)
	var head2 := MenuStyle.label(text, 18, MenuStyle.COLOR_RECOMMENDED)
	head2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(head2)
	var blocked := str(plan["blocked"])
	if not blocked.is_empty():
		box.add_child(MenuStyle.hint(blocked))
		box.add_child(HSeparator.new())
		return
	var why := _apply_blocker(restart)
	var acts := MenuStyle.hbox(10)
	box.add_child(acts)
	var button := _narrow(MenuStyle.row_button(
		"Restart now" if restart else "Apply now", 20, 260, 56, false))
	button.name = "ApplyButton"
	button.theme_type_variation = &"PrimaryButton"
	button.disabled = not why.is_empty()
	button.pressed.connect(_on_apply_pressed)
	acts.add_child(button)
	if not restart:
		_add_show_all(acts, plan_count(plan))
	if not why.is_empty():
		box.add_child(MenuStyle.hint(why))
	box.add_child(HSeparator.new())


## True when applying would change something in this room without a restart.
static func _plan_is_live(plan: Dictionary) -> bool:
	return not (plan["live"] as Array).is_empty() or not (plan.get("unload", []) as Array).is_empty() \
		or not (plan.get("update", []) as Array).is_empty()


## The bar's Show all / Show less, when there is more than the bar spells out.
func _add_show_all(row: Control, count: int) -> void:
	if count <= BAR_NAMES:
		return
	var more := MenuStyle.row_button("Show less" if _bar_full else "Show all %d" % count, 18, 170, 56, false)
	more.name = "BarShowAll"
	more.theme_type_variation = &"QuietButton"
	more.pressed.connect(func() -> void:
		_bar_full = not _bar_full
		_fill_banner())
	row.add_child(more)


## "A, B, C and 9 more": at most `limit` names spelled out (0 = all of them).
static func name_list(names: Array, limit: int = 0) -> String:
	if limit <= 0 or names.size() <= limit:
		return ", ".join(names)
	return "%s and %d more" % [", ".join(names.slice(0, limit)), names.size() - limit]


## The names of `recs` as the player knows them: a pack's parts are the pack,
## named once, where the pack is itself installed.
func _top_names(recs: Array) -> Array:
	var out: Array = []
	for r: ModRecord in recs:
		var top: ModRecord = _manager().mod(r.pack) if not r.pack.is_empty() else r
		var label := (top if top != null else r).manifest.name
		if not out.has(label):
			out.append(label)
	return out


## The most names one part of the apply bar's sentence holds.
func plan_count(plan: Dictionary) -> int:
	var unload: Array = plan.get("unload", [])
	return maxi(_top_names(plan["live"]).size(), _top_names(unload).size())


## What Apply now will do, for the bar: "Load A; update B to 2.0; switch off C".
## With `limit`, a list longer than that is counted: "Load 9 mods (A, B, C and 6
## more)".
func live_summary(plan: Dictionary, limit: int = 0) -> String:
	var parts := PackedStringArray()
	var names := func(recs: Array) -> String:
		var tops := _top_names(recs)
		if limit > 0 and tops.size() > limit:
			return "%d mods (%s)" % [tops.size(), name_list(tops, limit)]
		return ", ".join(tops)
	if not (plan["live"] as Array).is_empty():
		parts.append("load " + names.call(plan["live"]))
	for r: ModRecord in (plan.get("update", []) as Array):
		if r.pack.is_empty() or _manager().mod(r.pack) == null:
			parts.append("update %s to %s" % [r.manifest.name, r.update_staged])
	var off: Array = (plan.get("unload", []) as Array).filter(func(r: ModRecord) -> bool:
		return not r.removal_staged)
	var gone: Array = (plan.get("unload", []) as Array).filter(func(r: ModRecord) -> bool:
		return r.removal_staged)
	if not off.is_empty():
		parts.append("switch off " + names.call(off))
	if not gone.is_empty():
		parts.append("remove " + names.call(gone))
	var text := "; ".join(parts)
	return text.substr(0, 1).to_upper() + text.substr(1)


## Switch on what was just installed, then apply as the bar's Apply does.
func _enable_and_apply(ids: Array[String]) -> void:
	var m := _manager()
	m.hold_changes()
	for id: String in ids:
		m.set_enabled(id, true)
	m.release_changes()
	_just_installed.clear()
	_fill_banner()
	var plan: Dictionary = m.apply_plan()
	# Switched on but unable to run (a mod it needs is missing): there is nothing
	# to load, and the bar would just vanish. Say why instead.
	var cannot := PackedStringArray()
	for id: String in ids:
		var rec: ModRecord = m.mod(id)
		var why: String = m.dependency_problem(rec) if rec != null else ""
		if not why.is_empty():
			cannot.append("%s: %s" % [rec.manifest.name, why])
	if not cannot.is_empty():
		Activity.note("Switched on, but cannot load — %s" % "; ".join(cannot), ActivityLog.Tone.FAILED, ActivityLog.NOTE_FAIL_SECONDS, "mods:apply")
		if not bool(plan["restart"]) and not _plan_is_live(plan):
			return
	if bool(plan["restart"]):
		# The bar said "load it into this room"; a restart is a different promise
		# (it replaces a shipped file, or another change is waiting). It is now
		# the bar's own Restart now, for the player to press.
		Activity.note("Switched on — it needs RetroXR to restart: press Restart now", ActivityLog.Tone.BUSY, ActivityLog.NOTE_FAIL_SECONDS, "mods:apply")
		return
	_on_apply_pressed()


## Asked again at the press: the banner was drawn a while ago, and a download may
## have started or the room begun to change since.
func _on_apply_pressed() -> void:
	var plan: Dictionary = _manager().apply_plan()
	var restart := bool(plan["restart"])
	if not restart and not _plan_is_live(plan):
		_fill_banner()
		return
	var why := str(plan["blocked"])
	if why.is_empty():
		why = _apply_blocker(restart)
	if not why.is_empty():
		Activity.note(why, ActivityLog.Tone.FAILED, ActivityLog.NOTE_FAIL_SECONDS, "mods:apply")
		_fill_banner()
		return
	apply_requested.emit(restart)


## Why the button may not be pressed now. Returns "" when ok, else the reason.
## Either way the room is rebuilt or carried, so it has to have finished arriving; a restart also loses
## whatever is downloading, and the downloads parked for review (the next launch
## sweeps those away).
func _apply_blocker(restart: bool) -> String:
	var room_ready: bool = bool(room_ready_override) if room_ready_override != null \
		else SceneManager.is_scene_content_ready(SceneManager.current_scene_id)
	if not room_ready:
		return "Wait for the room to finish loading."
	if restart and _menu != null and _menu.has_method("busy_reason"):
		return str(_menu.busy_reason())
	return ""


func _fill_installed_tile(tile: Button, rec: ModRecord) -> void:
	# The version is the line under the name, ahead of who made it.
	var by := rec.manifest.author if not rec.manifest.author.is_empty() else rec.id
	var sub := by if rec.manifest.version.is_empty() \
		else "Version %s  ·  %s" % [rec.manifest.version, by]
	var id := rec.id
	# The switch is on the tile: switching a mod on or off is the commonest thing
	# done here, and it took opening the mod's page. A refused mod and one being
	# removed get none (the page's own rule: a switch that does nothing is worse
	# than none).
	var sw := _tile_switch(rec)
	var newer := update_for(rec)
	_fill_tile(tile, rec.manifest.name, sub,
		"" if newer.is_empty() else "Update available", MenuStyle.COLOR_WARN, sw,
		installed_status_text(rec), _status_color(rec.status))
	_mod_art(tile, rec)
	tile.pressed.connect(func() -> void: _open_installed_detail(id))


func _tile_switch(rec: ModRecord) -> VRToggle:
	if rec.status == Mods.Status.REFUSED or rec.removal_staged:
		return null
	var id := rec.id
	var sw := VRToggle.create(_manager().is_enabled(id))
	sw.name = "TileSwitch"
	sw.toggled.connect(func(on: bool) -> void:
		print("[ModsView] installed tile: %s switched %s" % [id, "on" if on else "off"])
		_manager().set_enabled(id, on)
		refresh_installed())
	return sw


## The one line under an installed mod's name. What is WAITING comes before what
## is: a mod on its way out reads as that, not as "Loaded".
static func installed_status_text(rec: ModRecord) -> String:
	if rec.removal_staged:
		# Unloaded live: nothing of it runs now, only its file is left to delete.
		return "Removed — its file goes at the next launch" if not rec.loaded \
			else "Removed at next restart"
	if not rec.update_staged.is_empty():
		# The same version number again is a new copy, not an update to it: a
		# re-download, or an author who re-uploaded without bumping the number.
		if rec.update_staged == rec.manifest.version:
			return "A new copy of %s installs at next restart" % rec.update_staged
		return "Updates to %s at next restart" % rec.update_staged
	if rec.blocked_by_dependency:
		return "Needs another mod"
	if rec.status == Mods.Status.LOADED and rec.manifest.is_pack():
		var bad := Mods.members_of(rec.id).filter(func(m: ModRecord) -> bool:
			return m.status == Mods.Status.FAILED or m.status == Mods.Status.REFUSED).size()
		if bad > 0:
			return "Loaded — %d of %d parts did not" % [bad, rec.manifest.members.size()]
	return MOD_MANAGER.status_text(rec.status)


## One line per mod `rec` needs, {text, ok}: which, at least which version, and
## what that mod is doing now -- the first thing to read when it did not load.
## `ok` is false where that mod stands in its way: missing, too old, going, or
## unable to run itself. Switched off is not that, since switching `rec` on
## switches it on too.
static func dependency_lines(rec: ModRecord) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for dep: Dictionary in Mods.needs_of(rec):
		var dep_id := str(dep["id"])
		var other := Mods.mod(dep_id)
		var named := dep_id if other == null else other.manifest.name
		if not str(dep["min"]).is_empty():
			named += " %s or newer" % str(dep["min"])
		var state := "not installed"
		var ok := false
		if other != null:
			if other.removal_staged:
				state = "being removed"
			elif not ModManifest.version_at_least(other.manifest.version, str(dep["min"])):
				state = "%s is installed" % other.manifest.version
			elif other.loaded:
				state = "running"
				ok = true
			elif Mods.is_enabled(dep_id):
				state = installed_status_text(other).to_lower()
				ok = other.status != Mods.Status.FAILED and other.status != Mods.Status.REFUSED
			else:
				state = "switched off"
				ok = other.status != Mods.Status.REFUSED
		out.append({"text": "Needs %s — %s" % [named, state], "ok": ok})
	return out


## The picture for an installed mod: the pack that is waiting to take over when
## there is one and it has a picture, else the pack that is here.
static func picture_of(rec: ModRecord) -> Texture2D:
	if not rec.update_staged.is_empty() and rec.update_thumbnail != null:
		return rec.update_thumbnail
	return rec.thumbnail


func _open_installed_detail(id: String) -> void:
	_open_installed = id
	refresh_installed()
	_pages[INSTALLED_TAB].scroll_vertical = 0


## What one installed mod is and does, so that enabling it is an informed choice
## -- and, when it did not load, why. The second matters more: a mod that
## silently does nothing is the worst outcome of this system.
##
## What a mod "adds" is OBSERVED, not declared: ModApi records each registration
## as it happens, so this reports what the mod actually did rather than what its
## manifest claimed.
func _fill_installed_detail() -> void:
	_clear(_installed_detail)
	var rec := Mods.mod(_open_installed)
	if rec == null:
		return
	var vbox := _installed_detail
	var manifest := rec.manifest
	var status := rec.status

	var back := _narrow(MenuStyle.row_button("←  Installed mods", 20, 260, 52, false))
	back.pressed.connect(func() -> void:
		_open_installed = ""
		refresh_installed())
	vbox.add_child(back)

	var head := MenuStyle.hbox(16)
	vbox.add_child(head)
	var picture := _art_panel(Vector2(320, 180))
	head.add_child(picture)
	_mod_art(picture, rec)
	var titles := MenuStyle.vbox(4)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(titles)
	var title := MenuStyle.label(manifest.name, 24, MenuStyle.COLOR_TITLE)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	titles.add_child(title)
	if not manifest.version.is_empty():
		titles.add_child(MenuStyle.label("Version " + manifest.version, 16, MenuStyle.COLOR_DESC))
	var by := manifest.author if not manifest.author.is_empty() else "unknown author"
	titles.add_child(MenuStyle.label("%s — %s" % [manifest.id, by], 15, MenuStyle.COLOR_DESC))
	titles.add_child(MenuStyle.label(installed_status_text(rec), 16, _status_color(status)))
	titles.add_child(MenuStyle.hint("%s%s  ·  %s  ·  %d files" % [
		"Running now: " if not rec.update_staged.is_empty() else "",
		rec.path.get_file(), ByteSize.human(rec.size), rec.files]))
	if not rec.update_staged.is_empty() and rec.update_size > 0:
		titles.add_child(MenuStyle.hint("Waiting: %s  ·  %s  ·  %d files" % [
			rec.update_staged, ByteSize.human(rec.update_size), rec.update_files]))
	if not Mods.source(rec.id).is_empty():
		var packs := ModCollectionPlan.collections_of(Mods.source(rec.id)).size()
		titles.add_child(MenuStyle.hint("From mod.io" if packs == 0
			else "From mod.io, with %d pack%s" % [packs, "" if packs == 1 else "s"]))

	var newer := update_for(rec)
	if not newer.is_empty():
		var update_row := MenuStyle.hbox(10)
		vbox.add_child(update_row)
		var update_btn := MenuStyle.row_button("Update to %s" % str(newer["file_version"])
			if not str(newer["file_version"]).is_empty() else "Update", 20, 260, 56, false)
		update_btn.name = "UpdateButton"
		update_btn.theme_type_variation = &"PrimaryButton"
		update_btn.pressed.connect(func() -> void: _download(newer))
		update_row.add_child(update_btn)
		var note := str(newer.get("changelog", ""))
		if not note.is_empty():
			var changed := MenuStyle.label("What changed: " + note, 16, MenuStyle.COLOR_LICENSE)
			changed.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			vbox.add_child(changed)

	if not manifest.description.is_empty():
		var desc := MenuStyle.label(manifest.description, 16, MenuStyle.COLOR_LICENSE)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vbox.add_child(desc)

	# What it actually registered, taken from ModApi rather than the manifest.
	var api := rec.api
	if api != null:
		var adds := api.summary()
		# A part other mods use registers nothing, and "nothing" reads as broken.
		if adds == "nothing" and not Mods.needed_by(rec.id).is_empty():
			adds = "nothing to the room by itself; the mods that need it use what it carries"
		vbox.add_child(MenuStyle.label("Adds: " + adds, 16, MenuStyle.COLOR_LICENSE))
		var contributions: Dictionary = api.contributions()
		for kind: String in ModApi.KINDS:
			for label: String in (contributions.get(kind, []) as Array):
				vbox.add_child(MenuStyle.hint("    • " + label))
		for problem: String in api.problems():
			vbox.add_child(MenuStyle.label("    ! " + problem, 15, MenuStyle.COLOR_BTN_UPD))

	# A pack: what it carries, each as it is doing now.
	if manifest.is_pack():
		vbox.add_child(MenuStyle.label("Carries %d mods:" % manifest.members.size(), 16,
			MenuStyle.COLOR_LICENSE))
		for member: String in manifest.members:
			vbox.add_child(_member_line(rec, member))

	# A mod a dependency stops says so on that dependency's own line, below.
	if not rec.reason.is_empty() and not rec.blocked_by_dependency:
		var reason := MenuStyle.label(rec.reason, 16,
			MenuStyle.COLOR_BTN_UPD if status == Mods.Status.REFUSED
			or status == Mods.Status.FAILED else MenuStyle.COLOR_DESC)
		reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vbox.add_child(reason)

	# What it needs and what needs it: the mods that go on and off with this one.
	for line: Dictionary in dependency_lines(rec):
		var dep_label := MenuStyle.label(str(line["text"]), 16,
			MenuStyle.COLOR_LICENSE if bool(line["ok"]) else MenuStyle.COLOR_BTN_UPD)
		dep_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vbox.add_child(dep_label)
	var users: Array[String] = Mods.needed_by(rec.id)
	if not users.is_empty():
		vbox.add_child(MenuStyle.hint("Needed by " + ", ".join(PackedStringArray(
			users.map(func(other: String) -> String: return Mods.mod(other).manifest.name)))))

	# Paths outside its own folder. The shadowing list is the one that matters:
	# those replace files the game ships.
	for path: String in manifest.shadowing_claims():
		vbox.add_child(MenuStyle.label("    Replaces " + path, 15, MenuStyle.COLOR_BTN_UPD))
	for path: String in manifest.adding_claims():
		vbox.add_child(MenuStyle.hint("    Adds file " + path))

	vbox.add_child(HSeparator.new())
	var id := rec.id
	# A refused mod gets no switch: enabling it would change nothing, and a
	# toggle that does nothing is worse than none. Nor does one being removed.
	if status != Mods.Status.REFUSED and not rec.removal_staged:
		var sw := MenuStyle.switch_row(vbox, "Enabled", Mods.is_enabled(id))
		sw.toggled.connect(func(on: bool) -> void:
			Mods.set_enabled(id, on)
			refresh_installed())
		# Said before it happens: the switch takes these with it.
		var with_it: Array[String] = Mods.switched_off_with(id) if Mods.is_enabled(id) \
			else Mods.switched_on_with(id)
		if not with_it.is_empty():
			var way := "off" if Mods.is_enabled(id) else "on"
			vbox.add_child(MenuStyle.hint("Switching it %s also switches %s %s." % [way, way,
				", ".join(PackedStringArray(with_it.map(
					func(other: String) -> String: return Mods.mod(other).manifest.name)))]))

	if not rec.removal_staged:
		# Two presses, the second on a button that says what it will do: this
		# deletes a file, and one stray trigger pull should not.
		var remove := _narrow(MenuStyle.row_button("Remove this mod", 18, 260, 52, false))
		remove.pressed.connect(func() -> void:
			if remove.text != "Really remove?":
				remove.text = "Really remove?"
				remove.theme_type_variation = &"DangerButton"
				return
			var out: Dictionary = Mods.remove(id)
			if not bool(out["ok"]):
				Activity.note(str(out["error"]), ActivityLog.Tone.FAILED, ActivityLog.NOTE_FAIL_SECONDS, "mods:remove")
			elif bool(out["restart"]):
				Activity.note("Removed at the next restart", ActivityLog.Tone.DONE, ActivityLog.NOTE_SECONDS, "mods:remove")
			else:
				Activity.note("Mod removed", ActivityLog.Tone.DONE, ActivityLog.NOTE_SECONDS, "mods:remove"))
		vbox.add_child(remove)


## One line of a pack's detail: a mod it carries, and what it is doing. A copy
## another pack's is used in place of says so.
static func _member_line(pack: ModRecord, member: String) -> Label:
	var said := _member_said(pack, member)
	var line := MenuStyle.label(str(said[0]), 15, said[1])
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return line


## That line's words and color.
static func _member_said(pack: ModRecord, member: String) -> Array:
	var used := Mods.mod(member)
	var text := "    • %s" % member
	var color := MenuStyle.COLOR_DESC
	if used != null:
		text = "    • %s — " % used.manifest.name
		if used.pack != pack.id:
			var other := Mods.mod(used.pack)
			text += "the copy in %s is used" % (used.pack if other == null else other.manifest.name)
		else:
			text += installed_status_text(used).to_lower()
			if not used.reason.is_empty() and (used.status == Mods.Status.FAILED
					or used.status == Mods.Status.REFUSED):
				text += ": " + used.reason
				color = MenuStyle.COLOR_BTN_UPD
	return [text, color]


func _build_unreadable_card(vbox: VBoxContainer, unreadable: Dictionary) -> void:
	vbox.add_child(MenuStyle.spacer(8))
	vbox.add_child(MenuStyle.label(str(unreadable["path"]).get_file(), 20, MenuStyle.COLOR_TITLE))
	vbox.add_child(MenuStyle.label("Now part of a pack" if unreadable.has("superseded_by")
		else "Not loadable", 15, MenuStyle.COLOR_BTN_UPD))
	var why := MenuStyle.label(str(unreadable["reason"]), 16, MenuStyle.COLOR_DESC)
	why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(why)
	var path := str(unreadable["path"])
	var delete := _narrow(MenuStyle.row_button("Delete this file", 18, 260, 52, false))
	delete.pressed.connect(func() -> void:
		if not Mods.remove_unreadable(path):
			Activity.note("Cannot delete %s" % path.get_file(), ActivityLog.Tone.FAILED, ActivityLog.NOTE_FAIL_SECONDS, "mods:remove"))
	vbox.add_child(delete)


static func _status_color(status: int) -> Color:
	match status:
		Mods.Status.LOADED:  return MenuStyle.COLOR_RECOMMENDED
		Mods.Status.PENDING: return MenuStyle.COLOR_BTN_UPD
		Mods.Status.REFUSED: return MenuStyle.COLOR_BTN_UPD
		Mods.Status.FAILED:  return MenuStyle.COLOR_BTN_UPD
	return MenuStyle.COLOR_DESC


# ── Tiles ─────────────────────────────────────────────────────────────────────

## The grid every page of this tab lays its tiles in.
static func tile_grid() -> ModTileGrid:
	return ModTileGrid.new(TILE_W, TILE_H, ART_H)


## A grid in the view the player chose: picture tiles, or rows.
func make_grid() -> ModTileGrid:
	var grid := tile_grid()
	_shape_grid(grid)
	return grid


func _shape_grid(grid: ModTileGrid) -> void:
	if grid == null:
		return
	if compact:
		grid.set_shape(ROW_W, ROW_H, 0, ROW_GROW)
	else:
		grid.set_shape(TILE_W, TILE_H, ART_H)


## The Compact chip of a page's toolbar. All three are one setting.
func compact_chip() -> Button:
	var chip := _filter_chip("Compact", func() -> void: set_compact(not compact))
	chip.name = "CompactChip"
	chip.tooltip_text = "List mods as rows, to see more at once"
	chip.set_pressed_no_signal(compact)
	_compact_chips.append(chip)
	return chip


## Switch every page between picture tiles and rows. `remember` is false for a
## caller that must not write the player's settings (a suite).
func set_compact(on: bool, remember: bool = true) -> void:
	if on == compact:
		return
	compact = on
	print("[ModsView] view: %s" % ("compact rows" if on else "picture tiles"))
	if remember:
		AppPrefs.set_mods_view("mods_compact", on)
	for chip: Button in _compact_chips:
		if is_instance_valid(chip):
			chip.set_pressed_no_signal(on)
	_shape_grid(_grid)
	_shape_grid(_packs_page._grid)
	_shape_grid(_singles_grid)
	if _fetched and _grid.get_child_count() > 0:
		_rebuild_grid(true)
	_packs_page.redraw_tiles()
	if _installed_list != null:
		_page_changed(INSTALLED_TAB)


## One tile: a 16:9 picture, a name, a line of small print, and a foot with a
## line of its own beside the tile's one control. Where the thing stands
## ("Installed", "Update available") is a pill on the picture's corner, and a
## download's progress a bar along the picture's foot.
##
## A Button, so the whole tile is the target -- everything inside ignores the
## pointer and lets it through, but `action` (a button or a switch), which takes
## its own press before the tile does.
func _make_tile(title: String, subtitle: String, badge: String, badge_color: Color,
		action: Control = null, foot: String = "", foot_color: Color = MenuStyle.COLOR_DESC) -> Button:
	var tile := _tile_shell()
	_fill_tile(tile, title, subtitle, badge, badge_color, action, foot, foot_color)
	return tile


## A tile with nothing in it, at its own size; a ModTileGrid widens it to fill a row.
func _tile_shell() -> Button:
	return _button_shell(Vector2(ROW_W, ROW_H) if compact else Vector2(TILE_W, TILE_H))


static func _button_shell(tile_size: Vector2) -> Button:
	var tile := Button.new()
	tile.theme_type_variation = &"Tile"
	tile.custom_minimum_size = tile_size
	tile.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	tile.clip_contents = true
	return tile


func _fill_tile(tile: Button, title: String, subtitle: String, badge: String, badge_color: Color,
		action: Control = null, foot: String = "", foot_color: Color = MenuStyle.COLOR_DESC) -> void:
	if compact:
		_fill_row(tile, title, subtitle, badge, badge_color, action, foot, foot_color)
		return

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["margin_top", "margin_bottom", "margin_left", "margin_right"]:
		margin.add_theme_constant_override(side, 8)
	tile.add_child(margin)

	var box := MenuStyle.vbox(3)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(box)

	var picture := _art_panel(Vector2(0, ART_H))
	box.add_child(picture)
	tile.set_meta("art", picture.get_meta("art"))
	tile.set_meta("picture", picture)

	# Over the picture: the pill in its top left corner, the bar along its foot.
	var corner := MarginContainer.new()
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["margin_top", "margin_left", "margin_right"]:
		corner.add_theme_constant_override(side, 6)
	picture.add_child(corner)
	var pill := PanelContainer.new()
	pill.name = "Badge"
	pill.theme_type_variation = &"Badge"
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	pill.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	corner.add_child(pill)
	var badge_lbl := MenuStyle.label(badge, 15, badge_color)
	badge_lbl.name = "State"
	pill.add_child(badge_lbl)
	pill.visible = not badge.is_empty()
	var bar := ProgressBar.new()
	bar.name = "Progress"
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.custom_minimum_size = Vector2(0, 8)
	bar.size_flags_vertical = Control.SIZE_SHRINK_END
	bar.visible = false
	picture.add_child(bar)

	var name_lbl := MenuStyle.label(title, 18, MenuStyle.COLOR_TITLE)
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_lbl.clip_text = true
	box.add_child(name_lbl)
	var sub_lbl := MenuStyle.label(subtitle, 15, MenuStyle.COLOR_DESC)
	sub_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	sub_lbl.clip_text = true
	box.add_child(sub_lbl)
	var row := MenuStyle.hbox(6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.custom_minimum_size = Vector2(0, TILE_BTN_H)
	box.add_child(row)
	var foot_lbl := MenuStyle.label(foot, 15, foot_color)
	foot_lbl.name = "Foot"
	foot_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	foot_lbl.clip_text = true
	foot_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# A line too long for the tile is still readable: aim at it.
	foot_lbl.tooltip_text = foot
	row.add_child(foot_lbl)
	# Its own press, not the tile's: a control inside the tile takes the click first.
	if action != null:
		row.add_child(action)


## The same tile in the compact view: one row, with the picture small at its
## left, the name over one line of small print, and the control at its right.
## Every part keeps the name it has on a picture tile (Badge, State, Progress,
## Foot), so what redraws a tile in place does not care which it is.
func _make_row(title: String, subtitle: String, badge: String, badge_color: Color,
		action: Control, foot: String, foot_color: Color) -> Button:
	var tile := _button_shell(Vector2(ROW_W, ROW_H))
	_fill_row(tile, title, subtitle, badge, badge_color, action, foot, foot_color)
	return tile


func _fill_row(tile: Button, title: String, subtitle: String, badge: String, badge_color: Color,
		action: Control, foot: String, foot_color: Color) -> void:
	tile.tooltip_text = title

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["margin_top", "margin_bottom", "margin_left"]:
		margin.add_theme_constant_override(side, 6)
	margin.add_theme_constant_override("margin_right", 10)
	tile.add_child(margin)
	var row := MenuStyle.hbox(10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(row)

	var picture := _art_panel(ROW_ART)
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	(picture.get_meta("none") as Label).text = ""
	row.add_child(picture)
	tile.set_meta("art", picture.get_meta("art"))
	var bar := ProgressBar.new()
	bar.name = "Progress"
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.custom_minimum_size = Vector2(0, 6)
	bar.size_flags_vertical = Control.SIZE_SHRINK_END
	bar.visible = false
	picture.add_child(bar)

	var text := MenuStyle.vbox(2)
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(text)
	var name_lbl := MenuStyle.label(title, 18, MenuStyle.COLOR_TITLE)
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_lbl.clip_text = true
	text.add_child(name_lbl)
	var small := MenuStyle.hbox(8)
	small.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_child(small)
	# The pill leads the small print and stands in for the foot line while it
	# shows. Beside the control at the row's right, "Update available" and an
	# Update button were wider together than the row, and the button hung out
	# of the tile.
	tile.set_meta("row", true)
	var pill := PanelContainer.new()
	pill.name = "Badge"
	pill.theme_type_variation = &"Badge"
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	small.add_child(pill)
	var badge_lbl := MenuStyle.label(badge, 15, badge_color)
	badge_lbl.name = "State"
	pill.add_child(badge_lbl)
	pill.visible = not badge.is_empty()
	var foot_lbl := MenuStyle.label(foot, 15, foot_color)
	foot_lbl.name = "Foot"
	foot_lbl.tooltip_text = foot
	foot_lbl.visible = not foot.is_empty() and badge.is_empty()
	small.add_child(foot_lbl)
	var sub_lbl := MenuStyle.label(subtitle, 15, MenuStyle.COLOR_DESC)
	sub_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	sub_lbl.clip_text = true
	sub_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	small.add_child(sub_lbl)

	if action != null:
		action.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(action)


## What a tile's pill says. Empty hides it.
static func set_tile_badge(tile: Control, text: String) -> void:
	var pill := tile.find_child("Badge", true, false) as Control
	var lbl := tile.find_child("State", true, false) as Label
	if pill == null or lbl == null:
		return
	lbl.text = text
	pill.visible = not text.is_empty()
	if tile.has_meta("row"):
		var foot := tile.find_child("Foot", true, false) as Label
		if foot != null:
			foot.visible = text.is_empty() and not foot.text.is_empty()


## How far a tile's download has got, 0-100; negative hides the bar.
static func set_tile_progress(tile: Control, pct: float) -> void:
	var bar := tile.find_child("Progress", true, false) as ProgressBar
	if bar == null:
		return
	bar.visible = pct >= 0.0
	bar.value = clampf(pct, 0.0, 100.0)


## 1234 -> "1.2k", 2500000 -> "2.5M": a count a tile has room for.
static func short_count(n: int) -> String:
	if n >= 1000000:
		return "%.1fM" % (n / 1000000.0)
	if n >= 10000:
		return "%dk" % int(n / 1000.0)
	if n >= 1000:
		return "%.1fk" % (n / 1000.0)
	return str(n)


## The picture frame: a dark plate that shows until the image arrives, and
## stays for a mod that has none. The TextureRect is its meta "art".
func _art_panel(min_size: Vector2) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = min_size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.clip_contents = true
	panel.theme_type_variation = &"ArtFrame"

	var none := MenuStyle.label("No preview", 15, MenuStyle.COLOR_DESC)
	none.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	none.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	panel.add_child(none)

	var rect := TextureRect.new()
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(rect)
	panel.set_meta("art", rect)
	panel.set_meta("none", none)
	return panel


## Show the image at `url` in a tile or picture frame, now if it is in memory
## and when it arrives otherwise.
func _bind_art(holder: Control, url: String) -> void:
	if art == null or url.is_empty():
		return
	var tex := art.get_or_request(url)
	if tex != null:
		_set_art(holder, tex)
		return
	if not _art_waiters.has(url):
		_art_waiters[url] = []
	(_art_waiters[url] as Array).append(holder)


## An installed mod's picture on `holder`: at once when it has one, else read off its
## pack on a worker and set when it lands. Kept in _mod_arts, to be let go when the
## page is put away and asked again when it is shown (_notification).
func _mod_art(holder: Control, rec: ModRecord) -> void:
	_mod_arts[holder] = rec.id
	var tex := picture_of(rec)
	if tex == null:
		tex = Mods.thumbnail_of(rec, _on_mod_thumb.bind(rec.id))
	if tex != null:
		_set_art(holder, tex)


## A thumbnail read off its pack has landed. Asked by mod, not by tile: the tile
## it was wanted for may have been made again while it was being read, and a
## callback holding the old one is an error in the log and a tile left blank.
func _on_mod_thumb(tex: Texture2D, id: String) -> void:
	if tex == null:
		return
	for holder: Variant in _mod_arts.keys():
		if not is_instance_valid(holder):
			_mod_arts.erase(holder)
		elif str(_mod_arts[holder]) == id:
			_set_art(holder as Control, tex)


## Tile or picture panel -> the mod id it shows.
var _mod_arts: Dictionary = {}


## Shown, the pictures are asked for again; put away (another page, or the menu
## closed: SpawnMenu.on_menu_hidden), they are let go, here and in the manager.
func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		if is_visible_in_tree():
			_draw_stale()
			restore_mod_art()
		else:
			drop_mod_art()


func drop_mod_art() -> void:
	for holder: Variant in _mod_arts.keys():
		if is_instance_valid(holder):
			_set_art(holder as Control, null)
		else:
			_mod_arts.erase(holder)
	Mods.release_thumbnails()


func restore_mod_art() -> void:
	if not page_showing(INSTALLED_TAB):
		return
	for holder: Variant in _mod_arts.keys():
		if not is_instance_valid(holder):
			_mod_arts.erase(holder)
			continue
		var rec: ModRecord = Mods.mod(str(_mod_arts[holder]))
		if rec != null:
			_mod_art(holder as Control, rec)


func _set_art(holder: Control, tex: Texture2D) -> void:
	var rect := holder.get_meta("art") as TextureRect
	if rect != null:
		rect.texture = tex


func _on_art_ready(url: String, tex: Texture2D) -> void:
	if not _art_waiters.has(url):
		return
	for holder: Variant in (_art_waiters[url] as Array):
		if is_instance_valid(holder):
			_set_art(holder as Control, tex)
	_art_waiters.erase(url)


## A fixed-width button in a column keeps its width. A VBoxContainer stretches
## its children across by default, which turns a 220 px Back button into a bar.
static func _narrow(btn: Button) -> Button:
	btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return btn


static func _clear(box: Node) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()
