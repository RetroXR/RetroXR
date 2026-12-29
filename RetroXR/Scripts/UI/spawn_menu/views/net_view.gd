## SpawnMenuNetView — the menu's NET tab: host or join a session, and see who
## is in it.
##
## Two ways in, and the difference is who can reach you. Hosting online claims a
## room code from the rendezvous and punches a hole; hosting on LAN is what this
## tab always did. The code path can fail in a way the LAN one cannot — some
## networks simply cannot be punched — so the failure is spelled out rather
## than left as a silence, and the LAN row never goes away.
##
## Talks only to NetworkManager, so like the graphics tab it reports nothing back
## to the menu and has no signals. The name and last-used IP persist to
## user://net_prefs.json, kept here rather than in AppPrefs because nothing else
## reads them.
##
## It used to BE its own scroll container. It now hosts three sub-tabs the way
## the options tab does — SESSION (everything this tab always did), READINESS
## (whether the people here can actually play together) and CONTENT (what the
## room needs and what is moving) — so the scroll the thumbstick drives is
## whichever sub-tab is showing, reported through scroll_changed.
##
## The keypad below was entering two digits per tap: a Viewport2Din3D delivered
## one pointer press to a Button as BOTH an InputEventScreenTouch and an
## InputEventMouseButton, and a press-mode Button fires on each. Fixed at the
## source in viewport_2d_in_3d_body.gd, which now sends the mouse pointer mouse
## events only. Release mode was never affected — the second event finds the
## button already released — which is why the rest of the menu was fine.
class_name SpawnMenuNetView
extends VBoxContainer

## The sub-tab changed, so the thumbstick should drive a different scroll.
signal scroll_changed(scroll: ScrollContainer)

const PREFS_PATH := "user://net_prefs.json"

var _tabs: TabContainer = null
var _pages: Array[ScrollContainer] = []
var _readiness: NetReadinessPage = null
var _content_page: NetContentPage = null
var _content: NetplayContent = null

var _status_lbl:   Label = null
var _name_edit:    LineEdit = null
var _ip_edit:      LineEdit = null
var _players_box:  VBoxContainer = null
var _host_btn:     Button = null
var _host_lan_btn: Button = null
var _join_btn:     Button = null
var _join_code_btn: Button = null
var _leave_btn:    Button = null
var _code_edit:    LineEdit = null
var _code_lbl:     Label = null
## The refused-join panel: what the host runs that this player does not, and
## what to do about each (ModSessionPlan). Hidden unless a host refused us.
var _mods_box:     VBoxContainer = null
## mod.io's current file version per mod.io id, once asked; and whether it was.
var _mod_versions: Dictionary = {}
var _mod_asked := false
## "code" or "ip": how the last join was made, for Join again.
var _last_join := ""


## `menu` is the SpawnMenu2D, needed only so an in-flight transfer can raise a
## toast that outlives this tab. Optional: the tab works standalone in a probe.
static func create(menu: Node = null) -> SpawnMenuNetView:
	var v := SpawnMenuNetView.new()
	v._menu = menu
	v.romm_client = _service(menu, "romm_client") as RommClient
	v.romm_downloader = _service(menu, "romm_downloader") as RommDownloader
	v.auto_scraper = _service(menu, "auto_scraper") as AutoScraper
	v._build()
	return v


## One service off the menu, or null.
##
## The `in` test is why this exists rather than a plain property read: a probe
## can build this view under a stand-in menu that carries none of them, and the
## default `create(null)` is that case too.
static func _service(menu: Node, service_name: String) -> Variant:
	if menu == null or not (service_name in menu):
		return null
	return menu.get(service_name)


var _menu: Node = null

## Read once at construction, like every sibling view, rather than fetched by
## string at the point of use -- the same services were being reached three
## different ways across these files.
var romm_client: RommClient = null
var romm_downloader: RommDownloader = null
var auto_scraper: AutoScraper = null


func _build() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var vbox := _page("Session")
	_build_readiness_page()
	_build_content_page()

	_tabs.tab_changed.connect(func(_i: int) -> void:
		scroll_changed.emit(active_scroll())
		# Refresh the page being opened, rather than all of them on a timer.
		_refresh_pages())
	# A mod may add a tab of its own here (ModApi.register_menu_page).
	MenuPageCatalog.add_tabs("net", _tabs, null)
	add_child(TabStrip.wrap(_tabs))

	var prefs := _load_prefs()

	vbox.add_child(_experimental_banner())
	vbox.add_child(MenuStyle.header("MULTIPLAYER"))

	_status_lbl = MenuStyle.label("Not connected", 18, MenuStyle.COLOR_LICENSE)
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_status_lbl)

	# Under the status, where "rejected: mods do not match" is read.
	_mods_box = MenuStyle.vbox(8)
	_mods_box.visible = false
	vbox.add_child(_mods_box)

	# ── Player name ───────────────────────────────────────────────────────────
	var name_row := MenuStyle.hbox(10)
	name_row.custom_minimum_size = Vector2(0, 56)
	vbox.add_child(name_row)
	name_row.add_child(MenuStyle.label("Name", 20, MenuStyle.COLOR_TITLE))
	_name_edit = LineEdit.new()
	_name_edit.text = str(prefs.get("name", "Player"))
	_name_edit.max_length = 24
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.add_theme_font_size_override("font_size", 20)
	name_row.add_child(_name_edit)

	# ── Host ──────────────────────────────────────────────────────────────────
	vbox.add_child(HSeparator.new())
	_host_btn = _wide_button("Host Online")
	_host_btn.pressed.connect(_on_host_online)
	vbox.add_child(_host_btn)

	# The code, once there is one. Large because it gets read out loud off the
	# panel while the headset is on, which is the whole reason it is six
	# characters of an alphabet with no I, L, O, U, 0 or 1 in it.
	_code_lbl = MenuStyle.label("", 44, MenuStyle.COLOR_TITLE)
	_code_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_code_lbl.visible = false
	vbox.add_child(_code_lbl)

	# Kept, not replaced. A pair that cannot be punched still has a LAN, and
	# this is also the fallback when the rendezvous itself cannot be reached.
	_host_lan_btn = _wide_button("Host on LAN")
	_host_lan_btn.pressed.connect(_on_host)
	vbox.add_child(_host_lan_btn)

	# ── Join ──────────────────────────────────────────────────────────────────
	vbox.add_child(HSeparator.new())
	var code_row := MenuStyle.hbox(10)
	code_row.custom_minimum_size = Vector2(0, 56)
	vbox.add_child(code_row)
	code_row.add_child(MenuStyle.label("Room code", 20, MenuStyle.COLOR_TITLE))
	_code_edit = LineEdit.new()
	_code_edit.text = str(prefs.get("code", ""))
	_code_edit.placeholder_text = "K7MPQ4"
	_code_edit.max_length = RoomCode.LENGTH
	_code_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_code_edit.add_theme_font_size_override("font_size", 20)
	code_row.add_child(_code_edit)
	_join_code_btn = Button.new()
	_join_code_btn.text = "  Join  "
	_join_code_btn.custom_minimum_size = Vector2(120, 52)
	_join_code_btn.add_theme_font_size_override("font_size", 20)
	_join_code_btn.focus_mode = Control.FOCUS_NONE
	_join_code_btn.pressed.connect(_on_join_code)
	var code_rub := Button.new()
	code_rub.text = String.chr(MenuIcons.BACKSPACE)
	code_rub.custom_minimum_size = Vector2(64, 52)
	code_rub.add_theme_font_size_override("font_size", 22)
	code_rub.add_theme_font_override("font", MenuIcons.symbols())
	code_rub.focus_mode = Control.FOCUS_NONE
	code_rub.pressed.connect(func() -> void:
		_code_edit.text = _code_edit.text.left(_code_edit.text.length() - 1))
	code_row.add_child(code_rub)
	code_row.add_child(_join_code_btn)

	# The alphabet, not a keyboard: six columns, five square rows, and only the
	# characters a code can contain — which makes a mistyped O or 1 unreachable
	# rather than merely rejected.
	_keypad(vbox, 6, _alphabet_keys(), _code_edit)

	var join_row := MenuStyle.hbox(10)
	join_row.custom_minimum_size = Vector2(0, 56)
	vbox.add_child(join_row)
	join_row.add_child(MenuStyle.label("Host IP", 20, MenuStyle.COLOR_TITLE))
	_ip_edit = LineEdit.new()
	_ip_edit.text = str(prefs.get("ip", ""))
	_ip_edit.placeholder_text = "192.168.1.10"
	_ip_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ip_edit.add_theme_font_size_override("font_size", 20)
	join_row.add_child(_ip_edit)
	_join_btn = Button.new()
	_join_btn.text = "  Join  "
	_join_btn.custom_minimum_size = Vector2(120, 52)
	_join_btn.add_theme_font_size_override("font_size", 20)
	_join_btn.focus_mode = Control.FOCUS_NONE
	_join_btn.pressed.connect(_on_join)
	join_row.add_child(_join_btn)

	# The IP pad, unchanged in shape. Both pads are built by the same helper so
	# the fix for a Viewport2Din3D delivering two events per tap keeps covering
	# both of them.
	_keypad(vbox, 6, ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0", ".",
		String.chr(MenuIcons.BACKSPACE)], _ip_edit)

	# ── Players ───────────────────────────────────────────────────────────────
	vbox.add_child(HSeparator.new())
	vbox.add_child(MenuStyle.label("Players", 18, MenuStyle.COLOR_LICENSE))
	_players_box = MenuStyle.vbox(4, false)
	vbox.add_child(_players_box)

	# ── Disconnect ────────────────────────────────────────────────────────────
	_leave_btn = _wide_button("Disconnect")
	_leave_btn.pressed.connect(func() -> void: NetworkManager.leave_session())
	vbox.add_child(_leave_btn)

	# Live updates from the session.
	NetworkManager.status_changed.connect(func(text: String) -> void:
		if is_instance_valid(_status_lbl):
			_status_lbl.text = text
	)
	NetworkManager.room_code_changed.connect(func(code: String) -> void:
		if not is_instance_valid(_code_lbl):
			return
		_code_lbl.text = code
		_code_lbl.visible = not code.is_empty()
	)
	NetworkManager.session_started.connect(func(_h: bool) -> void:
		_refill_mods_box()
		refresh())
	# Methods, not lambdas: both autoloads outlive this view, and a method's
	# connection goes away with it.
	NetworkManager.mods_refused.connect(_on_mods_refused)
	Mods.mods_changed.connect(_refill_mods_box)
	# mods_refused lands while the session is still up; the panel shows once it
	# has ended, so the end redraws it.
	NetworkManager.session_ended.connect(func(_r: String) -> void:
		_refill_mods_box()
		refresh())
	NetworkManager.peer_registered.connect(func(_i: int, _d: Dictionary) -> void: refresh())
	NetworkManager.peer_left.connect(func(_i: int) -> void: refresh())

	# Keep ping readouts fresh while the NET view is on screen.
	var ping_timer := Timer.new()
	ping_timer.wait_time = 1.0
	ping_timer.autostart = true
	ping_timer.timeout.connect(func() -> void:
		if NetworkManager.is_active() and visible:
			refresh_session()
	)
	vbox.add_child(ping_timer)


## Above everything on the Session tab: netplay is not finished.
func _experimental_banner() -> PanelContainer:
	var box := MenuStyle.rounded(Color(MenuIcons.TINT_WARN, 0.16), 10)
	box.border_color = MenuIcons.TINT_WARN
	box.set_border_width_all(3)
	box.set_content_margin_all(16)
	var banner := PanelContainer.new()
	banner.name = "ExperimentalBanner"
	banner.add_theme_stylebox_override("panel", box)
	var row := MenuStyle.hbox(18)
	banner.add_child(row)
	var icon := MenuStyle.label(String.chr(MenuIcons.ERROR), 56, MenuIcons.TINT_WARN)
	icon.add_theme_font_override("font", MenuIcons.symbols())
	icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(icon)
	var words := MenuStyle.vbox(2)
	row.add_child(words)
	words.add_child(MenuStyle.label("NETPLAY IS EXPERIMENTAL", 34, MenuIcons.TINT_WARN))
	var detail := MenuStyle.label("Expect bugs, dropped connections and games that go out of sync.",
		20, MenuStyle.COLOR_TITLE)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_child(detail)
	return banner


func _wide_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 56)
	b.add_theme_font_size_override("font_size", 20)
	b.focus_mode = Control.FOCUS_NONE
	return b


## Every key a code can contain. Built from RoomCode.ALPHABET so the pad cannot
## drift from what the validator accepts: a key that types a character the gate
## refuses is a trap with no way out on a panel that has no other keyboard.
##
## The rubout is deliberately not in here. Thirty keys make five rows of six;
## a thirty-first left it orphaned on a row of its own, so it sits next to the
## field it edits instead.
func _alphabet_keys() -> Array:
	var keys: Array = []
	for c in RoomCode.ALPHABET:
		keys.append(c)
	return keys


## One on-panel pad. Press mode, one event per tap.
func _keypad(parent: Node, columns: int, keys: Array, target: LineEdit) -> void:
	var pad := GridContainer.new()
	pad.columns = columns
	pad.add_theme_constant_override("h_separation", 6)
	pad.add_theme_constant_override("v_separation", 6)
	parent.add_child(pad)
	var rub := String.chr(MenuIcons.BACKSPACE)
	for key: String in keys:
		var kb := Button.new()
		kb.text = key
		kb.custom_minimum_size = Vector2(0, 52)
		kb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		kb.add_theme_font_size_override("font_size", 22)
		kb.add_theme_font_override("font", MenuIcons.symbols())
		kb.focus_mode = Control.FOCUS_NONE
		var captured := key
		kb.pressed.connect(func() -> void:
			if not is_instance_valid(target):
				return
			if captured == rub:
				target.text = target.text.left(target.text.length() - 1)
			else:
				target.text += captured
		)
		pad.add_child(kb)


func _on_host_online() -> void:
	NetworkManager.player_name = _name_edit.text.strip_edges()
	_save_prefs()
	_set_busy(true)
	var err: Error = await NetworkManager.host_online(NetworkManager.player_name)
	_set_busy(false)
	# NetworkManager has already said what went wrong through status_changed,
	# and it says it better than this view can: it knows whether the rendezvous
	# was unreachable or the punch simply failed. Repeating it here would only
	# overwrite the specific message with a vaguer one.
	if err == OK:
		refresh()


func _on_join_code() -> void:
	var code := RoomCode.normalize(_code_edit.text)
	if not RoomCode.is_valid(code):
		if is_instance_valid(_status_lbl):
			_status_lbl.text = "A room code is %d characters, like K7MPQ4." % RoomCode.LENGTH
		return
	_code_edit.text = code
	NetworkManager.player_name = _name_edit.text.strip_edges()
	_save_prefs()
	_last_join = "code"
	_set_busy(true)
	var err: Error = await NetworkManager.join_by_code(code)
	_refill_mods_box()
	_set_busy(false)
	if err == OK:
		refresh()


## A punch takes seconds, not frames. Without this the panel looks idle while it
## works and the player presses the button again.
func _set_busy(busy: bool) -> void:
	for b: Button in [_host_btn, _host_lan_btn, _join_btn, _join_code_btn]:
		if is_instance_valid(b):
			b.disabled = busy


func _on_host() -> void:
	NetworkManager.player_name = _name_edit.text.strip_edges()
	_save_prefs()
	NetworkManager.host_game()


func _on_join() -> void:
	var ip := _ip_edit.text.strip_edges()
	if not ip.is_valid_ip_address():
		if is_instance_valid(_status_lbl):
			_status_lbl.text = "Invalid IP address: '%s'" % ip
		return
	NetworkManager.player_name = _name_edit.text.strip_edges()
	_save_prefs()
	_last_join = "ip"
	NetworkManager.join_game(ip)
	_refill_mods_box()


# ── A host refused us for our mods ────────────────────────────────────────────
# The host sends only its list; packs are never passed between players. What
# each difference needs is ModSessionPlan's; a download goes through the MODS
# tab's own path (scan, needs, review) and is applied from its bar.

func _on_mods_refused(_host_mods: Array) -> void:
	_mod_versions = {}
	_mod_asked = false
	_refill_mods_box()
	_ask_modio()


## Ask mod.io which versions it holds of the host's mods, so the panel can tell
## a download that will match from one the host has to update for.
func _ask_modio() -> void:
	var mv := _mods_view()
	var ids: Array[int] = []
	for m: Dictionary in NetworkManager.mod_refusal:
		if int(m["modio_id"]) > 0 and not ids.has(int(m["modio_id"])):
			ids.append(int(m["modio_id"]))
	if mv == null or ids.is_empty() or not mv.has_consent():
		return
	mv.session_versions(ids, func(ok: bool, versions: Dictionary, _error: String) -> void:
		if not is_instance_valid(self):
			return
		if ok:
			_mod_versions = versions
			_mod_asked = true
		_refill_mods_box())


func _mods_view() -> SpawnMenuModsView:
	return _menu.call("mods_view") if _menu != null and _menu.has_method("mods_view") else null


func _open_mods() -> void:
	if _menu != null and _menu.has_method("show_mods"):
		_menu.call("show_mods")


## The plan as it stands now: the host's list against what is installed here,
## so the rows shrink as mods come in and are switched.
func _mod_plan() -> Array[Dictionary]:
	return ModSessionPlan.rows(NetworkManager.mod_refusal, Mods.installed_detail(),
		_mod_versions, _mod_asked)


func _refill_mods_box() -> void:
	if not is_instance_valid(_mods_box):
		return
	for c in _mods_box.get_children():
		c.queue_free()
	var refused: bool = not NetworkManager.mod_refusal.is_empty() and not NetworkManager.is_active()
	_mods_box.visible = refused
	if not refused:
		return
	var plan := _mod_plan()
	_mods_box.add_child(MenuStyle.header("THE HOST'S MODS DIFFER"))
	var said := MenuStyle.label(ModSessionPlan.summary(plan) if not plan.is_empty()
		else "Your mods match the host's now.", 18, MenuStyle.COLOR_TITLE)
	said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mods_box.add_child(said)

	# The buttons come BEFORE the detail: a player with a large collection can be
	# running dozens the host is not, and listing them first pushed every button
	# off the page.
	var mv := _mods_view()
	var fetch := ModSessionPlan.fetchable(plan)
	if not fetch.is_empty():
		if mv != null and not mv.has_consent():
			var agree := _wide_button("Agree to mod.io's terms in MODS to get them")
			agree.pressed.connect(_open_mods)
			_mods_box.add_child(agree)
		else:
			var wanted := {}
			for row: Dictionary in plan:
				if row["kind"] == ModSessionPlan.GET:
					wanted[int(row["modio_id"])] = str(row["host_version"])
			var get_btn := _wide_button("Get %d from mod.io" % fetch.size())
			get_btn.disabled = mv == null
			get_btn.pressed.connect(func() -> void:
				if mv != null:
					print("[NetView] getting the host's mods from mod.io: %s" % str(wanted.keys()))
					mv.fetch_for_session(wanted)
					_open_mods())
			_mods_box.add_child(get_btn)
	var switches: Array[Dictionary] = []
	for row: Dictionary in plan:
		if row["kind"] in [ModSessionPlan.SWITCH_ON, ModSessionPlan.SWITCH_OFF]:
			switches.append(row)
	if not switches.is_empty():
		# Says which way: switching off dozens of the player's own mods is not a
		# button to press by mistake. They come back from MODS > Installed.
		var n_on := switches.filter(func(r: Dictionary) -> bool:
			return r["kind"] == ModSessionPlan.SWITCH_ON).size()
		var n_off := switches.size() - n_on
		var sw := _wide_button("Switch %s to match the host" % (
			"on %d" % n_on if n_off == 0 else ("off %d" % n_off if n_on == 0
			else "on %d and off %d" % [n_on, n_off])))
		sw.pressed.connect(func() -> void:
			for row: Dictionary in switches:
				Mods.set_enabled(str(row["id"]), row["kind"] == ModSessionPlan.SWITCH_ON)
			print("[NetView] switched %d mods to match the host" % switches.size())
			# Applied from the MODS tab's bar, which knows whether it needs a restart.
			_open_mods())
		_mods_box.add_child(sw)
	if not ModSessionPlan.joiner_can_fix(plan):
		var note := MenuStyle.label(
			"The orange ones are the host's to change: ask them to update, or to switch those off.",
			16, MenuStyle.COLOR_LICENSE)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_mods_box.add_child(note)
	if not _last_join.is_empty():
		var again := _wide_button("Join again")
		again.pressed.connect(_join_again)
		_mods_box.add_child(again)

	# Then each kind with its first few names.
	for group: Array in ModSessionPlan.grouped(plan):
		var kind: String = group[0]
		var rows_of: Array = group[1]
		var host_side := kind in [ModSessionPlan.HOST_UPDATE, ModSessionPlan.NOT_ON_MODIO,
			ModSessionPlan.BY_HAND]
		_mods_box.add_child(MenuStyle.label("%s (%d)" % [ModSessionPlan.TITLES[kind], rows_of.size()],
			18, Color(1.0, 0.72, 0.2) if host_side else MenuStyle.COLOR_LICENSE))
		for i in mini(rows_of.size(), MOD_ROWS_SHOWN):
			var line := MenuStyle.label("    " + ModSessionPlan.describe(rows_of[i]), 16,
				MenuStyle.COLOR_TITLE)
			line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_mods_box.add_child(line)
		if rows_of.size() > MOD_ROWS_SHOWN:
			_mods_box.add_child(MenuStyle.label("    …and %d more" % (rows_of.size() - MOD_ROWS_SHOWN),
				16, MenuStyle.COLOR_DESC))


## Names shown per kind in the refused-join panel before "…and N more".
const MOD_ROWS_SHOWN := 4


func _join_again() -> void:
	match _last_join:
		"code":
			_on_join_code()
		"ip":
			_on_join()


## Re-read the session and repaint.
## Everything, including the two sub-pages. For opening the tab, changing
## sub-tab, and session events -- NOT for the ping timer.
func refresh() -> void:
	_refresh_pages()
	refresh_session()


## The sub-pages, which cost real work: the content page stats files and walks a
## ROM folder, and both rebuild their rows. Only called when something actually
## changed.
func _refresh_pages() -> void:
	if is_instance_valid(_readiness):
		_readiness.refresh()
	if is_instance_valid(_content_page):
		_content_page.refresh()


## Just the cheap parts: button states, the room code, the player list and its
## ping readouts.
##
## Split out because the 1 s timer below drives it. Running the whole refresh at
## 1 Hz meant re-statting every file in the room, re-walking a ROM directory and
## kicking a background hash sweep once a second, for the sake of a ping number.
func refresh_session() -> void:
	if not is_instance_valid(_players_box):
		return
	var active: bool = NetworkManager.is_active()
	_host_btn.disabled = active
	_host_lan_btn.disabled = active
	_join_btn.disabled = active
	_join_code_btn.disabled = active
	_leave_btn.disabled = not active
	_name_edit.editable = not active
	# The code belongs to a live session. Leaving one has to take it off the
	# panel, or the next player reads out a code that resolves to nothing.
	var code: String = NetworkManager.room_code()
	_code_lbl.text = code
	_code_lbl.visible = not code.is_empty()

	for child in _players_box.get_children():
		child.queue_free()
	var self_id: int = NetworkManager.multiplayer.get_unique_id() if active else -1
	# Which pad each player is actually holding. _owners is the map the input
	# scheduler samples from, so it cannot drift from what is being played, and
	# a peer holding no port at all is a spectator.
	var ports := _ports_by_peer()
	for id: int in NetworkManager.peers:
		var info: Dictionary = NetworkManager.peers[id]
		var row := MenuStyle.hbox(10)
		var swatch := ColorRect.new()
		swatch.color = NetworkManager.PLAYER_COLORS[int(info.get("color_idx", 0)) % NetworkManager.PLAYER_COLORS.size()]
		swatch.custom_minimum_size = Vector2(26, 26)
		row.add_child(swatch)
		var suffix := ""
		if id == 1:
			suffix += "  (host)"
		if id == self_id:
			suffix += "  (you)"
		if NetworkManager.netplay_running():
			var held: Array = ports.get(id, [])
			suffix += "  --  %s" % ("spectator" if held.is_empty()
				else ", ".join(PackedStringArray(held)))
		var ping: int = NetworkManager.ping_ms(id)
		if ping > 0:
			suffix += "  %d ms" % ping
		row.add_child(MenuStyle.label("%s%s" % [info.get("name", "?"), suffix],
			18, MenuStyle.COLOR_TITLE))
		_players_box.add_child(row)


## peer_id -> ["Port 1", "Machine 2 Port 1", ...].
##
## The machine is named only when there is more than one, because a cabled pair
## is one session over two machines and "Port 1" alone would be ambiguous there
## while being noise everywhere else.
func _ports_by_peer() -> Dictionary:
	var out: Dictionary = {}
	var owners := NetworkManager.netplay_owners()
	var machines: Dictionary = {}
	for global_port: int in owners:
		machines[NetworkManager.netplay_machine_of(global_port)] = true
	var many := machines.size() > 1
	for global_port: int in owners:
		var peer := int(owners[global_port])
		var port := NetworkManager.netplay_port_of(global_port) + 1
		var text := "Port %d" % port
		if many:
			text = "Machine %d Port %d" % [
				NetworkManager.netplay_machine_of(global_port) + 1, port]
		if not out.has(peer):
			out[peer] = []
		(out[peer] as Array).append(text)
	return out


## A scrolling sub-tab. The TabContainer titles each tab after its child, so the
## node name IS the label.
func _page(title: String) -> VBoxContainer:
	var page := MenuStyle.vscroll()
	page.name = title
	var vbox := MenuStyle.vbox(10)
	page.add_child(vbox)
	_tabs.add_child(page)
	_pages.append(page)
	return vbox


func _build_readiness_page() -> void:
	_readiness = NetReadinessPage.create()
	_page("Readiness").add_child(_readiness)


## The content page needs the RomM client and downloader, which the menu owns.
## Without a menu it still builds and simply has no RomM route -- a missing ROM
## then reads as missing rather than as fetchable, which is the truth.
func _build_content_page() -> void:
	_content = NetplayContent.new()
	_content.name = "NetplayContent"
	add_child(_content)
	_content.setup(NetworkManager, romm_client, romm_downloader, auto_scraper)
	_content_page = NetContentPage.create(_content, _menu)
	_page("Content").add_child(_content_page)


## The scroll the thumbstick should drive, i.e. whichever sub-tab is showing.
func active_scroll() -> ScrollContainer:
	if _tabs == null or _pages.is_empty():
		return null
	return _pages[clampi(_tabs.current_tab, 0, _pages.size() - 1)]


func _load_prefs() -> Dictionary:
	return JsonStore.read_dict(PREFS_PATH, "NetView")


## Through JsonStore, like every other player-facing store: it stages a .part
## and only then replaces the file, so a crash mid-write cannot leave a
## half-written prefs file that reads back as no prefs at all.
func _save_prefs() -> void:
	JsonStore.write_dict(PREFS_PATH, {
		"name": _name_edit.text.strip_edges(),
		"ip": _ip_edit.text.strip_edges(),
		"code": RoomCode.normalize(_code_edit.text),
	}, "NetView")
