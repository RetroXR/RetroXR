## mods_view_probe — how the MODS tab LOOKS, which no suite can say: the menu
## cannot be driven headless, and the dummy renderer draws nothing anyway.
##
##   godot --path RetroXR --resolution 1100x840 --position 20,20 res://DevTools/mods/mods_view_probe.tscn
##
## WINDOWED. Builds the real view over a canned catalogue -- no network, mod.io
## is never asked -- with each logo seeded straight into ModArtCache's disk
## cache, and writes PNGs to user://mods_view_probe/: consent (mod.io's terms,
## before anything else is shown), declined, browse, detail, review (the question
## before a download is installed), browse_waiting (the list with it still
## waiting: Install all), browse_installed (one just installed, off: the apply
## bar's Enable and apply now), detail_needs and review_needs /
## review_needs_ready (a mod that needs others, while they come down and once
## they are in), packs, pack, pack_review, installed and installed_detail, plus
## the filters: browse_filtered (two tags, not installed), browse_failed (mod.io
## unreachable), browse_updates, browse_downloading, installed_updates and
## installed_search. Look at both ends of the panel's size: `--resolution 800x550`
## and `--resolution 2000x1300`. The
## Installed pages are the machine's real mods; `-- --installed=<id>` picks
## which one installed_detail shows. The
## player's own answer to mod.io's terms is not read or written: the probe keeps
## its own in its output folder.
##
## With `-- --live` it photographs the REAL catalogue instead: the real client,
## mod.io's own terms, tiles and logos, written as live_consent / live_browse /
## live_detail. It needs the network and still keeps its own answer to the terms.
##
## Every seeded logo has a hard-edged block in one corner, so a picture that is
## stretched, mirrored or cropped off-centre shows as that and not as "a
## gradient, fine".
extends Node

const OUT := "user://mods_view_probe"

## Logos written into the art cache for this run, removed again at the end.
var _seeded := PackedStringArray()


class StubClient extends ModioClient:
	var mods: Array[Dictionary] = []
	var packs: Array[Dictionary] = []

	func list_mods(_search: String, _sort: String, _offset: int, callback: Callable,
			_tag: String = "") -> void:
		if not consent.granted():
			callback.call_deferred(false, mods.slice(0, 0), 0, NEEDS_CONSENT)
			return
		callback.call_deferred(true, mods, 57, "")

	## The catalogue narrowed as mod.io would narrow it, so a filter's still shows
	## what the filter does. `fail_next` answers the next request as a dead link.
	var fail_next := false

	func list_mods_where(query: Dictionary, callback: Callable) -> void:
		if not consent.granted():
			callback.call_deferred(false, mods.slice(0, 0), 0, NEEDS_CONSENT)
			return
		if fail_next:
			fail_next = false
			callback.call_deferred(false, mods.slice(0, 0), 0, "Could not connect (no network)")
			return
		var out: Array[Dictionary] = []
		var tags: PackedStringArray = query.get("tags", PackedStringArray())
		var q := str(query.get("search", "")).strip_edges().to_lower()
		for mod: Dictionary in mods:
			if (query.get("not_ids", []) as Array).has(int(mod["id"])):
				continue
			if query.has("only_ids") and not (query["only_ids"] as Array).has(int(mod["id"])):
				continue
			if not q.is_empty() and not str(mod["name"]).to_lower().contains(q):
				continue
			var tagged := tags.is_empty()
			for tag: String in (mod["tags"] as PackedStringArray):
				tagged = tagged or tags.has(tag)
			if tagged:
				out.append(mod)
		print("[probe] mod.io would be asked: ", ModioClient.loggable(query_path(query, PAGE_SIZE)))
		callback.call_deferred(true, out, out.size() if not tags.is_empty() or query.size() > 4 else 57, "")

	## The player's real mod.io mods, the first three of them with a newer file on
	## offer, so the Updates chips and an installed tile's mark have something to say.
	func fetch_mods(ids: Array[int], callback: Callable) -> void:
		var out: Array[Dictionary] = []
		for i in ids.size():
			var rec := Mods.find_by_source("modio_id", ids[i])
			if rec == null:
				continue
			var mod: Dictionary = mods[0].duplicate()
			mod["id"] = ids[i]
			mod["name"] = rec.manifest.name
			mod["logo_small"] = ""
			mod["logo_large"] = ""
			mod["file_version"] = rec.manifest.version if i >= 3 else "9.9.9"
			mod["file_id"] = int(Mods.source(rec.id).get("file_id", 0)) + (1 if i < 3 else 0)
			out.append(mod)
		callback.call_deferred(true, out, "")

	func list_dependencies(_mod_id: int, callback: Callable) -> void:
		callback.call_deferred(true, mods.slice(2, 4), "")

	func fetch_terms(callback: Callable) -> void:
		callback.call_deferred(true, {
			"text": "This game uses mod.io to support user-generated content. By selecting "
				+ "\"I Agree\" you agree to the mod.io Terms of Use and a mod.io account will be "
				+ "created for you (using your display name, avatar and ID). Please see the "
				+ "mod.io Privacy Policy on how mod.io processes your personal data.",
			"agree": "I Agree", "disagree": "No, Thanks",
			"links": [{"text": "Terms of Use", "url": "https://mod.io/terms"},
				{"text": "Privacy Policy", "url": "https://mod.io/privacy"},
				# Six, as the real endpoint sends: enough to overflow a single row.
				{"text": "mod.io", "url": "https://mod.io"},
				{"text": "Refund Policy", "url": "https://mod.io/refund"},
				{"text": "Monetization Policy", "url": "https://mod.io/monetization"},
				{"text": "Manage Account", "url": "https://mod.io/me/account"}]}, "")

	func list_tags(callback: Callable) -> void:
		callback.call_deferred(true, PackedStringArray(
			["Cartridge", "Furniture", "Console", "Controller", "Knick Knack"]), "")

	func list_collections(_search: String, _sort: String, _offset: int, callback: Callable) -> void:
		callback.call_deferred(true, packs, packs.size(), "")

	func list_collection_mods(_id: int, callback: Callable) -> void:
		callback.call_deferred(true, mods.slice(0, 5), 5, "")


class StubMenu extends Node:
	var modio_client: ModioClient = null
	var mod_downloader: ModDownloader = null
	var mod_art: ModArtCache = null

	## What the view says is on the Activity record now; its lines are in the log
	## as "[Activity] note ..." and "[Activity] <state> ...".


func _ready() -> void:
	get_tree().create_timer(60.0).timeout.connect(func() -> void:
		print("[probe] TIMEOUT"); get_tree().quit(1))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	# Off a headset the start-up loading screen is a 2D layer over everything,
	# and with no room ever loaded here nothing would take it down: every shot
	# would be the loading panel. Its owners are registered a frame in.
	await get_tree().process_frame
	for owner: Variant in LoadingOverlay.owners():
		LoadingOverlay.end(owner)

	var bg := ColorRect.new()
	bg.color = MenuStyle.COLOR_BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var menu := StubMenu.new()
	add_child(menu)
	if OS.get_cmdline_user_args().has("--live"):
		await _live(menu)
		return
	var client := StubClient.new()
	client.consent.state_path = OUT.path_join("consent.json")
	client.consent.withdraw()
	menu.add_child(client)
	menu.modio_client = client
	menu.mod_art = ModArtCache.new()
	menu.add_child(menu.mod_art)
	menu.mod_downloader = ModDownloader.new()
	menu.add_child(menu.mod_downloader)

	var names := ["PlayStation 2", "Super Nintendo", "Arcade Cabinet", "Bedroom, 1998",
		"Sega Saturn", "CRT Shelf Pack", "Neo Geo Pocket"]
	var hues := [0.62, 0.08, 0.95, 0.35, 0.55, 0.15, 0.78]
	for i in range(names.size()):
		var url := "https://probe.invalid/logo_%d.png" % i
		if i != 5:      # one mod with no picture at all
			_seed_logo(url, hues[i], names[i])
		client.mods.append({
			"id": 100 + i, "name": names[i], "summary": "A %s for the room, with its pad and leads. " % names[i]
				+ "This is the text an author writes on the mod's mod.io page.",
			"author": "xenu", "profile_url": "https://mod.io/g/retroxr/m/x%d" % i,
			"logo_small": url if i != 5 else "", "logo_large": url if i != 5 else "",
			"tags": PackedStringArray([["Console", "Console", "Furniture", "Scene", "Console",
				"Furniture", "Console"][i]]), "downloads": [48200, 12900, 1500, 1050, 600, 450, 12][i],
			"rating": "Very Positive" if i < 4 else "Unrated", "date_updated": 1796000000 - i * 864000,
			"description": ("The console, its controller and its leads, modelled from the real "
				+ "thing.\n\nIncluded:\n- the console, with every port on its back\n- one pad\n"
				+ "- the AV lead and the mains lead\n\nSwitch it on under Installed, then find it "
				+ "on the spawn menu under its maker. It replaces the stand-in box the game ships. "
				+ "It needs nothing else, and it works on a Quest and on a desktop alike.\n\n"
				+ "Thanks to everybody who measured theirs.") if i == 0 else "",
			"images": [{"thumb": "https://probe.invalid/logo_1.png", "full": "https://probe.invalid/logo_1.png"},
				{"thumb": "https://probe.invalid/logo_2.png", "full": "https://probe.invalid/logo_2.png"}] if i == 0 else [],
			"changelog": "The disc tray opens, and the pad's sticks click." if i == 0 else "",
			"dependencies": false,
			"file_id": 0 if i == 6 else 500 + i, "file_name": "pack.zip",
			"file_size": (34 - i * 4) * 1048576, "file_md5": "", "file_version": "1.%d.0" % i,
			"download_url": "https://probe.invalid/dl/%d" % i,
			# One mod.io has not finished scanning: no download is offered for it.
			"virus_status": 0 if i == 4 else 1, "virus_positive": 0,
		})
	for i in range(3):
		client.packs.append({"id": 30 + i, "name": ["Sony shelf", "A 1998 bedroom", "Handhelds"][i],
			"summary": "Every console on one shelf, with the pads and leads each one needs.",
			"author": "xenu", "profile_url": "https://mod.io/g/retroxr/c/p%d" % i,
			"logo_small": "https://probe.invalid/logo_%d.png" % i,
			"logo_large": "https://probe.invalid/logo_%d.png" % i,
			"file_size": (90 - i * 20) * 1048576, "downloads": 400 - i * 90,
			"date_updated": 0, "incomplete": i == 2})

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["margin_top", "margin_bottom", "margin_left", "margin_right"]:
		margin.add_theme_constant_override(side, 14)
	# The menu's own Theme, as SpawnMenu2D sets it on itself: without it no type
	# variation (Tile, PrimaryButton, Chip, Badge) is drawn and the stills are not
	# what the game shows. `-- --theme=<id>` picks another (retroxr_classic).
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--theme="):
			MenuTheme.use(a.trim_prefix("--theme="))
	margin.theme = MenuTheme.theme()
	add_child(margin)
	var view := SpawnMenuModsView.create(menu)
	view.set_compact(OS.get_cmdline_user_args().has("--compact"), false)
	margin.add_child(view)
	view.ensure_fetched()

	# Before the player has answered: mod.io's terms and nothing else.
	await get_tree().create_timer(1.0).timeout
	print("[probe] before consent: tiles=", view._grid.get_child_count(),
		" gate=", view._browse_gate.visible, " list=", view._browse_list.visible)
	await _shot("consent")
	view._declined = true
	view._apply_consent()
	await get_tree().create_timer(0.4).timeout
	await _shot("declined")
	view._declined = false
	client.consent.grant(str(view._terms["text"]))
	view.ensure_fetched()

	await get_tree().create_timer(2.0).timeout
	print("[probe] tiles=", view._grid.get_child_count(), " first tile size=",
		(view._grid.get_child(0) as Control).size)
	await _shot("browse")
	# Narrowed: two tags at once, and only what is not here yet.
	view.toggle_tag("Furniture")
	view.toggle_tag("Scene")
	view.set_show("new")
	await get_tree().create_timer(0.8).timeout
	print("[probe] filtered: tiles=", view._grid.get_child_count(), " status='", view._status_lbl.text, "'")
	await _shot("browse_filtered")
	# mod.io unreachable: the page that was there stays, with the reason and a way back.
	client.fail_next = true
	view._fetch(0)
	await get_tree().create_timer(0.6).timeout
	print("[probe] failed: retry=", view._retry_btn.visible, " status='", view._status_lbl.text, "'")
	await _shot("browse_failed")
	view._tags.clear()
	view._sync_tag_chips()
	# What mod.io holds a newer file of, of the player's own mods.
	view.set_show("updates")
	await get_tree().create_timer(0.8).timeout
	print("[probe] updates: tiles=", view._grid.get_child_count(), " status='", view._status_lbl.text, "'")
	await _shot("browse_updates")
	view.set_show("all")
	await get_tree().create_timer(0.8).timeout
	# One coming down: the bar along its picture.
	view._last_pct[SpawnMenuModsView._job_key(101)] = 40
	SpawnMenuModsView.set_tile_badge(view._grid.get_child(1) as Control, "Downloading 40%")
	SpawnMenuModsView.set_tile_progress(view._grid.get_child(1) as Control, 40.0)
	await get_tree().create_timer(0.3).timeout
	await _shot("browse_downloading")
	view._last_pct.clear()
	view._rebuild_grid()
	view._open_browse_detail(client.mods[0])
	await get_tree().create_timer(0.6).timeout
	await _shot("detail")

	# The question before a download is installed, over a pack that claims a
	# shipped file. Parked by hand: no file is fetched and none is installed.
	var manifest := ModManifest.parse({"id": "xenu.ps2", "name": "PlayStation 2 (SCPH-30001 R)",
		"version": "0.2.0", "author": "xenu", "api_version": 1,
		"entry": "res://mods/xenu.ps2/mod_main.gd",
		"claims": ["res://Scripts/Mods/retro_mod.gd", "res://Textures/SystemIcons/ps2_gold.svg"]})
	var key := SpawnMenuModsView._job_key(100)
	view.reviews._parked[key] = {"staged": OUT.path_join("none.zip"), "manifest": manifest, "thumbnail": null,
		"source": {"modio_id": 100, "file_id": 500, "profile_url": ""}}
	view._open_single_review(key)
	await get_tree().create_timer(0.6).timeout
	await _shot("review")
	# Back on the list with it still waiting: Install all says how many.
	view._close_single_review()
	view._close_browse_detail()
	view._sync_install_all_btn()
	await get_tree().create_timer(0.3).timeout
	await _shot("browse_waiting")
	view.reviews._parked.erase(key)
	view._sync_install_all_btn()

	# Installed from here and landed off: the bar offers to load it right here.
	# Into a scratch loader in OUT -- the player's own mods are never touched.
	var scratch: Node = load("res://Scripts/Mods/mod_manager.gd").new()
	scratch.mods_root_override = OUT.path_join("scratch_mods")
	scratch.state_path_override = OUT.path_join("scratch_mods.json")
	DirAccess.make_dir_recursive_absolute(scratch.incoming_dir())
	var zip_path: String = scratch.incoming_dir().path_join("probe.zip")
	var zip := ZIPPacker.new()
	zip.open(zip_path)
	zip.start_file("mods/probe.saturn/mod.json")
	zip.write_file(JSON.stringify({"id": "probe.saturn", "api_version": 1, "version": "1.0.0",
		"name": "Sega Saturn", "entry": "res://mods/probe.saturn/m.gd"}).to_utf8_buffer())
	zip.close_file()
	zip.start_file("mods/probe.saturn/m.gd")
	zip.write_file("extends RetroMod".to_utf8_buffer())
	zip.close_file()
	zip.close()
	view.reviews.manager = scratch
	var saturn_key := SpawnMenuModsView._job_key(101)
	view.reviews.stage(zip_path, {"modio_id": 101, "file_id": 501, "profile_url": ""})
	view.finish_review(saturn_key, {"modio_id": 101, "file_id": 501, "profile_url": ""}, false)
	await get_tree().create_timer(0.3).timeout
	await _shot("browse_installed")
	view.reviews.manager = null
	view._just_installed.clear()
	view._fill_banner()
	scratch.free()

	# A mod that needs others: its page says so, and its review answers for them
	# -- one in, one still coming down, one mod.io will not give -- and holds the
	# Install button until the last download ends.
	var needy: Dictionary = client.mods[1].duplicate()
	needy["dependencies"] = true
	view._open_browse_detail(needy)
	await get_tree().create_timer(0.6).timeout
	await _shot("detail_needs")
	var gun := ModManifest.parse({"id": "xenu.guncon2", "name": "GunCon 2", "version": "0.4.0",
		"author": "xenu", "api_version": 1, "entry": "res://mods/xenu.guncon2/mod_main.gd",
		"dependencies": ["xenu.usba"]})
	var plug := ModManifest.parse({"id": "xenu.usba", "name": "USB-A Plug", "version": "0.1.0",
		"author": "xenu", "api_version": 1, "entry": "res://mods/xenu.usba/mod_main.gd"})
	var gun_key := SpawnMenuModsView._job_key(110)
	var plug_key := SpawnMenuModsView._job_key(111)
	var cable_key := SpawnMenuModsView._job_key(112)
	view.reviews._parked[gun_key] = {"staged": "", "manifest": gun, "thumbnail": null,
		"source": {"modio_id": 110, "file_id": 510, "profile_url": ""}}
	view.reviews._parked[plug_key] = {"staged": "", "manifest": plug, "thumbnail": null,
		"source": {"modio_id": 111, "file_id": 511, "profile_url": ""}}
	view._with_needs[gun_key] = {"deps": {plug_key: {"id": 111, "name": "USB-A Plug"},
			cable_key: {"id": 112, "name": "USB Extension Cable"}},
		"done": [plug_key], "staged": [plug_key], "adopted": [],
		"skip": [{"name": "GunCon 2 Pedal", "why": "mod.io has not finished scanning this file"}],
		"have": [{"id": 113, "name": "PlayStation 2 (SCPH-30001 R)"}]}
	view._open_single_review(gun_key)
	await get_tree().create_timer(0.6).timeout
	await _shot("review_needs")
	(view._with_needs[gun_key]["done"] as Array).append(cable_key)
	(view._with_needs[gun_key]["skip"] as Array).append(
		{"name": "USB Extension Cable", "why": "the download was cancelled"})
	view._fill_single_review()
	await get_tree().create_timer(0.6).timeout
	await _shot("review_needs_ready")
	view._with_needs.clear()
	view.reviews._parked.clear()
	view._close_single_review()

	view._tabs.current_tab = SpawnMenuModsView.PACKS_TAB
	await get_tree().create_timer(1.0).timeout
	await _shot("packs")
	var page := view._packs_page
	page._open(client.packs[0])
	await get_tree().create_timer(1.0).timeout
	await _shot("pack")
	# The one question for a whole pack: two members after the same file, and
	# one that could not be fetched.
	var second := ModManifest.parse({"id": "xenu.psx", "name": "PlayStation", "version": "1.1.0",
		"author": "xenu", "api_version": 1, "entry": "res://mods/xenu.psx/mod_main.gd",
		"claims": ["res://Scripts/Mods/retro_mod.gd"]})
	var key2 := SpawnMenuModsView._job_key(101)
	view.reviews._parked[key] = {"staged": "", "manifest": manifest, "thumbnail": null, "source": {}}
	view.reviews._parked[key2] = {"staged": "", "manifest": second, "thumbnail": null, "source": {}}
	page._reviewing = {"id": 30, "name": "Sony shelf", "cancelled": false, "keys": {key: client.mods[0], key2: client.mods[1]},
		"done": [key, key2], "staged": [key, key2], "have": [client.mods[2]],
		"skip": [{"name": "Sega Saturn", "why": "mod.io has not finished scanning this file"}]}
	page._fill_review()
	page._show(page._review)
	await get_tree().create_timer(0.6).timeout
	await _shot("pack_review")
	page._reviewing = {}
	view.reviews._parked.clear()

	view._tabs.current_tab = SpawnMenuModsView.INSTALLED_TAB
	await get_tree().create_timer(0.6).timeout
	await _shot("installed")
	# The apply bar with a long plan: every part of the first few packs to load.
	var many: Array = []
	for rec: ModRecord in Mods.all_mods().slice(0, 6):
		many.append(rec)
		many.append_array(Mods.members_of(rec.id))
	view.bar_plan_override = {"live": many, "unload": [], "update": [], "restart": false, "blocked": ""}
	view._fill_banner()
	await get_tree().create_timer(0.4).timeout
	await _shot("apply_bar")
	view._bar_full = true
	view._fill_banner()
	await get_tree().create_timer(0.4).timeout
	await _shot("apply_bar_full")
	view._bar_full = false
	view.bar_plan_override = {}
	view._fill_banner()
	view._installed_show = "updates"
	view._fill_installed_body()
	await get_tree().create_timer(0.6).timeout
	await _shot("installed_updates")
	view._installed_show = "all"
	view._installed_search.text = "atari"
	view._fill_installed_body()
	await get_tree().create_timer(0.6).timeout
	await _shot("installed_search")
	view._installed_search.text = "dualshock"
	view._fill_installed_body()
	await get_tree().create_timer(0.6).timeout
	await _shot("installed_member_search")
	view._installed_search.text = ""
	var some: Array = Mods.all_mods().filter(func(r: ModRecord) -> bool: return r.manifest.is_pack())
	if some.size() > 1:
		view._open_groups[(some[1] as ModRecord).id] = true
	view._fill_installed_body()
	await get_tree().create_timer(0.6).timeout
	await _shot("installed_group_open")
	view._open_groups.clear()
	view._fill_installed_body()
	var first: Array = Mods.all_mods()
	var pick := ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--installed="):
			pick = a.trim_prefix("--installed=")
	if not first.is_empty():
		view._open_installed_detail(pick if Mods.mod(pick) != null else (first[0] as ModRecord).id)
		await get_tree().create_timer(0.6).timeout
		await _shot("installed_detail")
	for path: String in _seeded:
		DirAccess.remove_absolute(path)
	client.consent.withdraw()
	get_tree().quit(0)


## The real mod.io, through the real client and art cache.
func _live(menu: StubMenu) -> void:
	var client := ModioClient.new()
	client.consent.state_path = OUT.path_join("consent.json")
	client.consent.withdraw()
	menu.add_child(client)
	menu.modio_client = client
	menu.mod_art = ModArtCache.new()
	menu.add_child(menu.mod_art)
	menu.mod_downloader = ModDownloader.new()
	menu.add_child(menu.mod_downloader)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["margin_top", "margin_bottom", "margin_left", "margin_right"]:
		margin.add_theme_constant_override(side, 14)
	# The menu's own Theme, as SpawnMenu2D sets it on itself: without it no type
	# variation (Tile, PrimaryButton, Chip, Badge) is drawn and the stills are not
	# what the game shows. `-- --theme=<id>` picks another (retroxr_classic).
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--theme="):
			MenuTheme.use(a.trim_prefix("--theme="))
	margin.theme = MenuTheme.theme()
	add_child(margin)
	var view := SpawnMenuModsView.create(menu)
	view.set_compact(OS.get_cmdline_user_args().has("--compact"), false)
	margin.add_child(view)
	view.ensure_fetched()
	await get_tree().create_timer(4.0).timeout
	print("[probe] live terms fetched=", not view._terms.is_empty(), " error='", view._terms_error, "'")
	await _shot("live_consent")
	if view._terms.is_empty():
		get_tree().quit(1)
		return
	client.consent.grant(str(view._terms["text"]))
	view.ensure_fetched()
	await get_tree().create_timer(6.0).timeout
	print("[probe] live tiles=", view._grid.get_child_count(), " status='", view._status_lbl.text, "'")
	await _shot("live_browse")
	if not view._mods.is_empty():
		view._open_browse_detail(view._mods[0])
		await get_tree().create_timer(4.0).timeout
		var large := str(view._mods[0]["logo_large"])
		print("[probe] live large logo: in memory=", menu.mod_art._textures.has(large),
			" dead=", menu.mod_art._dead.has(large), " waiting=", view._art_waiters.has(large))
		await _shot("live_detail")
	client.consent.withdraw()
	get_tree().quit(0)


func _seed_logo(url: String, hue: float, text: String) -> void:
	var img := Image.create(640, 360, false, Image.FORMAT_RGB8)
	for y in range(360):
		for x in range(640):
			var v := 0.35 + 0.4 * float(x + y) / 1000.0
			img.set_pixel(x, y, Color.from_hsv(hue, 0.55, v))
	# A hard-edged block, so a stretched or mis-cropped picture is visible.
	img.fill_rect(Rect2i(40, 40, 120 + text.length() * 6, 120), Color.from_hsv(hue, 0.25, 0.95))
	var path := ProjectSettings.globalize_path(ModArtCache.disk_path(url))
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	img.save_png(path)
	_seeded.append(path)


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := ProjectSettings.globalize_path(OUT.path_join(name + ".png"))
	img.save_png(path)
	print("[probe] wrote ", path, " ", img.get_size())
